#!/usr/bin/env python3
"""G5b UDP 腿：SOCKS5 UDP ASSOCIATE → HY2 隧道 → 本机 UDP echo。

subcmd:
  echo  --port P                     回显 origin（只监听 127.0.0.1，纯本机台架）
  probe --socks 127.0.0.1:18902 --target 127.0.0.1:18961
        --n 2000 --size 512 --streams 4 --timeout 2.0 --out JSONL --tag TAG
"""
import argparse
import json
import socket
import statistics
import struct
import sys
import threading
import time
from http.server import ThreadingHTTPServer  # noqa: F401 (kept out of hot path)


def enc_addr(host, port):
    try:
        socket.inet_aton(host)
        return b"\x01" + socket.inet_aton(host) + struct.pack("!H", port)
    except OSError:
        return b"\x03" + bytes([len(host)]) + host.encode() + struct.pack("!H", port)


def dec_addr(buf, i):
    atyp = buf[i]
    if atyp == 1:
        return socket.inet_ntoa(buf[i + 1:i + 5]), struct.unpack("!H", buf[i + 5:i + 7])[0], i + 7
    if atyp == 3:
        ln = buf[i + 1]
        return buf[i + 2:i + 2 + ln].decode(), struct.unpack("!H", buf[i + 2 + ln:i + 4 + ln])[0], i + 4 + ln
    if atyp == 4:
        return socket.inet_ntop(socket.AF_INET6, buf[i + 1:i + 17]), struct.unpack("!H", buf[i + 17:i + 19])[0], i + 19
    raise ValueError(f"bad ATYP {atyp}")


def associate(socks_host, socks_port):
    """返回 UDP 中继 (addr, port)；失败抛异常。

    注意 tc 不能被 with 关掉：socket 的 __exit__ 会 close，等于刚 ASSOCIATE 完就拆隧道，
    中继那侧的 UDP 映射随时失效 ⇒ 调用方负责 tc.close()（关联必须活着，探针才有意义）。
    """
    tc = socket.create_connection((socks_host, socks_port), timeout=5)
    try:
        tc.sendall(b"\x05\x01\x00")
        h = tc.recv(2)
        if h != b"\x05\x00":
            raise RuntimeError(f"socks greeting rejected: {h!r}")
        tc.sendall(b"\x05\x03\x00\x01\x00\x00\x00\x00\x00\x00")  # UDP ASSOCIATE, 0.0.0.0:0
        r = tc.recv(32)
        if len(r) < 10 or r[1] != 0x00:
            raise RuntimeError(f"UDP ASSOCIATE failed: {r!r}")
        host, port, _ = dec_addr(r, 3)
    except Exception:
        tc.close()
        raise
    return host, port, tc


def do_echo(port):
    srv = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    srv.bind(("127.0.0.1", port))
    print(f"echo listening 127.0.0.1:{port}", flush=True)
    while True:
        data, addr = srv.recvfrom(65536)
        srv.sendto(data, addr)


def probe(args):
    thost, tport = args.target.split(":")
    tport = int(tport)
    shost = args.socks.split(":")[0]
    sport = int(args.socks.split(":")[1])
    hdr = b"\x00\x00\x00" + enc_addr(thost, tport)
    per_stream = args.n // args.streams
    results = []
    lock = threading.Lock()

    def worker(sid):
        # 每流一次 ASSOCIATE：SOCKS5 的一条 UDP association 只对应一个「客户端↔中继」通道，
        # 把 4 个源端口塞进同一条 association，中继无法把回包分派回对应 socket —— 
        # udpdiag 四臂已实测（out/udpdiag.json：echo 侧 1200 收 1200 回，零丢零串话，
        # 而共隧道那臂 300 包只有 106 正确）⇒ 旧口径记下的 50% “丢包”是探针造出来的假红。
        try:
            relay_host, relay_port, tc = associate(shost, sport)
        except Exception as e:
            with lock:
                results.append({"stream": sid, "sent": 0, "ok": 0, "loss": 0,
                                "rtts": [], "associate_fail": f"{type(e).__name__}: {e}"})
            return
        sk = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        sk.settimeout(args.timeout)
        sk.connect((relay_host, relay_port))
        rtts, loss, to, mis = [], 0, 0, 0
        seq = 0
        while seq < per_stream:
            payload = bytes([sid]) + seq.to_bytes(8, "big") + b"x" * max(0, args.size - 9)
            t0 = time.perf_counter()
            try:
                sk.send(hdr + payload)
                got = sk.recv(65536)
                t1 = time.perf_counter()
                body = got[len(hdr):] if got[:len(hdr)] == hdr else got
                if body != payload:
                    loss += 1
                    mis += 1            # 串话/截短：不是丢包，处置方向完全不同，必须分开入档
                else:
                    rtts.append((t1 - t0) * 1000.0)
            except socket.timeout:
                loss += 1
                to += 1
            except OSError:
                loss += 1
            seq += 1
        with lock:
            results.append({"stream": sid, "sent": per_stream, "ok": len(rtts),
                            "loss": loss, "timeout": to, "mismatch": mis, "rtts": rtts})
        sk.close()
        tc.close()

    t0 = time.perf_counter()
    ts = [threading.Thread(target=worker, args=(i,)) for i in range(args.streams)]
    for t in ts:
        t.start()
    for t in ts:
        t.join()
    wall = time.perf_counter() - t0
    allr = [r for s in results for r in s["rtts"]]
    sent = sum(s["sent"] for s in results)
    loss = sum(s["loss"] for s in results)

    def pct(p):
        if not allr:
            return 0.0
        xs = sorted(allr)
        return xs[min(len(xs) - 1, int(round(p / 100.0 * (len(xs) - 1))))]

    rec = {"arm": args.tag, "packets": sent, "ok": len(allr), "loss": loss,
           "loss_pct": round(100.0 * loss / max(1, sent), 3) if sent else -1.0,
           "timeout": sum(s.get("timeout", 0) for s in results),
           "mismatch": sum(s.get("mismatch", 0) for s in results),
           "associate_fail": [s["associate_fail"] for s in results if "associate_fail" in s],
           "pps": round(len(allr) / wall, 1), "mbps": round(len(allr) * args.size * 8 / wall / 1e6, 2),
           "size": args.size, "streams": args.streams,
           "p50_ms": round(pct(50), 3), "p95_ms": round(pct(95), 3), "p99_ms": round(pct(99), 3),
           "mean_ms": round(statistics.mean(allr), 3) if allr else 0.0,
           "wall_s": round(wall, 3)}
    # 空洞自查（坑 482/488）：一条 association 都没建起来时 loss=0，读起来和「零丢包」一模一样
    rec["hollow"] = bool(sent == 0 or rec["associate_fail"])
    line = json.dumps(rec, ensure_ascii=False)
    print(line)
    if args.out:
        with open(args.out, "a") as f:
            f.write(line + "\n")
    return 0 if (rec["loss"] == 0 and not rec["hollow"]) else 1


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["echo", "probe"])
    ap.add_argument("--port", type=int, default=18961)
    ap.add_argument("--socks", default="127.0.0.1:18902")
    ap.add_argument("--target", default="127.0.0.1:18961")
    ap.add_argument("--n", type=int, default=2000)
    ap.add_argument("--size", type=int, default=512)
    ap.add_argument("--streams", type=int, default=4)
    ap.add_argument("--timeout", type=float, default=2.0)
    ap.add_argument("--out", default="")
    ap.add_argument("--tag", default="arm")
    a = ap.parse_args()
    if a.cmd == "echo":
        do_echo(a.port)
    else:
        sys.exit(probe(a))
