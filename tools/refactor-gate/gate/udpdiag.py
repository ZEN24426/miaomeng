#!/usr/bin/env python3
"""UDP 腿 50% 丢包定性：把「丢包」拆成 超时 / 内容不符 / 长度不符，并加一条不经代理的直连对照臂。

为什么必须做：b1/b2 两趟 udp-r1-base/cand 都报 丢包=46.9%~50.7%，而 p50 只有 34ms。
udpprobe.probe() 的 loss 计数把「2s 超时」和「回包内容 != 发包内容」混成同一个数，
两者含义完全相反：超时 = 真丢，内容不符 = 串话/截断（多流共用一次 ASSOCIATE 时的典型症状）。
而且按 loss=50%×timeout=2s 反推，每条流应耗 1000s，实测 wall 只有 ~190s ⇒
**大头必然不是超时**，直接拿这个数当「代理 UDP 转发丢包」就是假红。

六臂对照（同一进程、同一 echo 组、同一发送逻辑，只换是否经代理 / 流数 / 隧道是否共用）：
  direct-1  直连 echo，1 流      —— 台架/内核 UDP 栈的底噪
  direct-4  直连 echo，4 流      —— 多 socket 并发本身的底噪
  via-1     经 SOCKS5 UDP，1 流
  via-4     经 SOCKS5 UDP，4 流  —— 基线腿用的口径（4 流共用一次 ASSOCIATE）
  via-4-each  经 SOCKS5 UDP，4 流各握一次手、共用同一个 echo 目标 —— 判别臂①
  via-4-split 经 SOCKS5 UDP，4 流各握一次手、各打不同 echo 口(18971-74) —— 判别臂②
判定：直连也掉 ⇒ 台架/echo 问题（改基线口径）；直连 0% 而 via 掉 ⇒ 代理 UDP 转发真丢（开新工单）。
     via-1 干净而 via-4 掉 ⇒ 多流共用一次 ASSOCIATE 的串话，属探针口径而非内核。
     via-4-each / via-4-split 仍脏 ⇒ 与隧道共用、与目标都无关 ⇒ 会话号在客户端就撞了（#77）。

用法（zen 身份）：udpdiag.py [--n 300] [--timeout 0.6] [--bin <harbor 二进制>]
"""
import argparse
import json
import os
import statistics
import socket
import struct
import subprocess
import sys
import threading
import time

G = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, G)
from udpprobe import associate, enc_addr  # noqa: E402  复用握手，不碰它的 loss 口径

ECHO_PORT = 18971          # 另起一口，绝不与基线腿的 18961 抢
SOCKS_PORT = 18902


class Echo:
    """带双向计数的 echo：收到的 / 回出的 / 丢弃的（rcvbuf 溢出在 recvfrom 之前，看不到，
    但 received 计数能证明「包到底到没到本机」，从而把丢包分给 上游 还是 回包。」"""

    def __init__(self, port):
        self.sk = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        self.sk.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        self.sk.bind(("127.0.0.1", port))
        self.rx = 0
        self.tx = 0
        self.by_sid = {}
        self.stop = False
        self.th = threading.Thread(target=self.loop, daemon=True)
        self.th.start()

    def loop(self):
        while not self.stop:
            try:
                data, addr = self.sk.recvfrom(65536)
            except (socket.timeout, OSError):
                continue
            self.rx += 1
            sid = data[0] if data else -1
            self.by_sid[sid] = self.by_sid.get(sid, 0) + 1
            self.sk.sendto(data, addr)
            self.tx += 1

    def close(self):
        self.stop = True
        self.sk.close()


def probe(name, relay, hdr, n, streams, size, timeout, relays=None, hdrs=None):
    """relay = (host, port)；hdr = 每包前置字节（直连为空，SOCKS5 为 +REQ+FRAG+ATYP 头）。
    逐包判定分四类，这是本诊断的全部意义：
      timeout  发出去没回（真丢 / 被吞）
      mismatch 回了但内容不是这一包（串话：多流共用一次 ASSOCIATE 时会互相拿对方的回包）
      short    回了但长度不对（截断）
      err      ICMP 端口不可达一类即时错误（不是丢包，是拒收）
    超时与串话的处置完全相反：前者进内核工单，后者改探针。
    """
    per = max(1, n // streams)
    results = []
    lock = threading.Lock()
    fails = []

    def worker(sid):
        try:
            run(sid)
        except Exception as e:                      # 线程里抛异常 = 这条臂一个包都没发，绝不能被读成「零丢包」
            with lock:
                fails.append(f"stream{sid}: {type(e).__name__}: {e}")

    def run(sid):
        # relays/hdrs 允许每流一条独立隧道 + 独立目标头（判别「会话表按什么键控」必须用这套）
        rl = relays[sid] if relays else relay
        hd = hdrs[sid] if hdrs else hdr
        hl = len(hd)
        sk = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        sk.settimeout(timeout)
        sk.connect(rl)
        rtts = {"to": 0, "mis": 0, "short": 0, "err": 0}
        ok = 0
        for seq in range(per):
            payload = bytes([sid]) + seq.to_bytes(8, "big") + b"x" * max(0, size - 9)
            t0 = time.perf_counter()
            try:
                sk.send(hd + payload)
                got = sk.recv(65536)
                t1 = time.perf_counter()
                body = got[hl:] if got[:hl] == hd else got
                if len(body) != len(payload):
                    rtts["short"] += 1
                elif body != payload:
                    rtts["mis"] += 1
                else:
                    ok += 1
                    rtts.setdefault("rtts", []).append((t1 - t0) * 1000.0)
            except socket.timeout:
                rtts["to"] += 1
            except OSError:
                rtts["err"] += 1
        with lock:
            results.append({"stream": sid, "sent": per, "ok": ok,
                            "timeout": rtts["to"], "mismatch": rtts["mis"],
                            "short": rtts["short"], "err": rtts["err"],
                            "rtts": rtts.get("rtts", [])})

    t0 = time.perf_counter()
    ts = [threading.Thread(target=worker, args=(i,)) for i in range(streams)]
    for t in ts:
        t.start()
    for t in ts:
        t.join()
    wall = time.perf_counter() - t0
    allr = [r for s in results for r in s["rtts"]]
    sent = sum(s["sent"] for s in results)
    lost = sent - sum(s["ok"] for s in results)

    def pct(p):
        xs = sorted(allr)
        return round(xs[min(len(xs) - 1, int(round(p / 100.0 * (len(xs) - 1))))], 2) if xs else 0.0

    rec = {"arm": name, "sent": sent, "ok": sum(s["ok"] for s in results),
           "loss_pct": round(100.0 * lost / max(1, sent), 2) if sent else -1.0,
           "thread_fail": fails,
           "timeout": sum(s["timeout"] for s in results),
           "mismatch": sum(s["mismatch"] for s in results),
           "short": sum(s["short"] for s in results),
           "err": sum(s["err"] for s in results),
           "pps": round(sum(s["ok"] for s in results) / wall, 1),
           "p50_ms": pct(50), "p99_ms": pct(99), "wall_s": round(wall, 1),
           "streams": streams, "timeout_s": timeout,
           "per_stream": [{k: v for k, v in s.items() if k != "rtts"} for s in sorted(results, key=lambda x: x["stream"])]}
    print(f"{name:<10} sent={rec['sent']} ok={rec['ok']} 丢={rec['loss_pct']}% "
          f"[超时={rec['timeout']} 串话={rec['mismatch']} 截短={rec['short']} 报错={rec['err']}] "
          f"p50={rec['p50_ms']}ms p99={rec['p99_ms']}ms wall={rec['wall_s']}s"
          + ("" if sent and not fails else
             f"  空洞=1（发包数={sent}，线程异常={fails[:2]}）⇒ 本臂读数无效"), flush=True)
    return rec


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--n", type=int, default=300)
    ap.add_argument("--size", type=int, default=512)
    ap.add_argument("--timeout", type=float, default=0.6,
                    help="单包超时：基线用 2.0 会把 wall 撑爆；0.6s 足够区分（直连 p50 是几十微秒）")
    ap.add_argument("--bin", default="/home/zen/MiaoMeng/artifacts/beta1/miaomeng-cli-linux-x86_64",
                    help="与 gperf 基线腿同一出货件，否则对照臂与被测腿不是一个二进制")
    ap.add_argument("--cfg-dir", default="/home/zen/cjtmp/perf167")
    ap.add_argument("--out", default=os.path.join(G, "out", "udpdiag.json"))
    args = ap.parse_args()

    echo = Echo(ECHO_PORT)
    # 判别臂要 4 个独立目标，另开三口（基线腿的 18961 绝不碰）
    echoes = [echo] + [Echo(ECHO_PORT + 1 + i) for i in range(3)]
    recs = []
    print(f"echo up 127.0.0.1:{ECHO_PORT}（双向计数）+ 判别臂端口 "
          f"{[ECHO_PORT + 1 + i for i in range(3)]}", flush=True)

    # ①② 直连对照臂：不经任何代理，只测台架 + 内核 UDP 栈底噪
    recs.append(probe("direct-1", ("127.0.0.1", ECHO_PORT), b"", args.n, 1, args.size, args.timeout))
    recs.append(probe("direct-4", ("127.0.0.1", ECHO_PORT), b"", args.n, 4, args.size, args.timeout))

    # ③④ 经 SOCKS5 UDP 转发：起一套台架代理（服务端 + 客户端），端口与基线腿一致
    env = dict(os.environ)
    env["LD_LIBRARY_PATH"] = "/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative:" + env.get("LD_LIBRARY_PATH", "")
    work = os.path.join(G, "out", "work", "udpdiag")
    os.makedirs(work, exist_ok=True)
    procs = []
    proxy_ok = True
    try:
        for d, f in (("sh", "s_brutal.yaml"), ("ch", "c_brutal.yaml")):
            p = subprocess.Popen([args.bin, "-d", os.path.join(work, d), "-f",
                                  os.path.join(args.cfg_dir, "cfg", f)],
                                 stdout=open(os.path.join(work, f"{d}.log"), "w"),
                                 stderr=subprocess.STDOUT, env=env)
            procs.append(p)
            time.sleep(1)
        for _ in range(80):
            try:
                with socket.create_connection(("127.0.0.1", SOCKS_PORT), timeout=0.5):
                    break
            except OSError:
                time.sleep(0.25)
        else:
            print("WARN SOCKS 18902 未就绪，跳过经代理臂（判据可以缺，不能假）", flush=True)
            proxy_ok = False

        if proxy_ok:
            hdr = b"\x00\x00\x00" + enc_addr("127.0.0.1", ECHO_PORT)
            for arm, streams in (("via-1", 1), ("via-4", 4)):
                # 每臂各做一次 ASSOCIATE：共用同一条隧道的话，via-1 的残留回包会串进 via-4，
                # 恰好就是我要测的那个「串话」，自己制造假信号。
                relay_host, relay_port, tc = associate("127.0.0.1", SOCKS_PORT)
                try:
                    recs.append(probe(arm, (relay_host, relay_port), hdr,
                                      args.n, streams, args.size, args.timeout))
                finally:
                    tc.close()
                time.sleep(1)

            # ⑤⑥ 判别臂：把「串话到底是谁的锅」钉死。两条都是 4 流、每流各一次 ASSOCIATE，
            #    唯一差别是目标端口。
            #      via-4-each  4 条独立隧道打同一个 echo —— 若仍串话 ⇒ 不是「共用 association」
            #      via-4-split 4 条独立隧道各打各的 echo —— 若这条干净 ⇒ 会话按目标键控（socks 层）
            #    代码勘察（#77/坑 492）已给出第三种预测：**两条都脏**，因为 hy2 客户端
            #    OpenUDP 的 sessionId 由 now_ms 派生、同毫秒并发必然碰撞，与目标端口无关。
            for arm, ports in (("via-4-each", [ECHO_PORT] * 4),
                               ("via-4-split", [ECHO_PORT + 1 + i for i in range(3)] + [ECHO_PORT])):
                rels, keep = [], []
                for _ in ports:
                    rh, rp, t = associate("127.0.0.1", SOCKS_PORT)
                    keep.append(t)
                    rels.append((rh, rp))
                hdrs = [b"\x00\x00\x00" + enc_addr("127.0.0.1", p) for p in ports]
                try:
                    recs.append(probe(arm, None, b"", args.n, len(ports), args.size,
                                      args.timeout, relays=rels, hdrs=hdrs))
                finally:
                    for t in keep:
                        t.close()
                time.sleep(1)
    finally:
        for p in procs:
            p.kill()
        counts = {"rx": sum(e.rx for e in echoes), "tx": sum(e.tx for e in echoes),
                  "by_sid": {str(k): v for e in echoes for k, v in e.by_sid.items()},
                  "per_port": {ECHO_PORT + i: {"rx": e.rx, "tx": e.tx}
                               for i, e in enumerate(echoes)}}
        for e in echoes:
            e.close()

    print(f"echo 计数：收到={counts['rx']} 回出={counts['tx']} 按流={counts['by_sid']} "
          f"按口={counts.get('per_port')}", flush=True)
    got = {r["arm"]: r for r in recs}

    def loss(a):
        return got[a]["loss_pct"] if a in got else -1.0

    verdict = "未定（缺臂，见 arms）"
    # 空洞优先（坑 482/487 同类）：探针自己没发包时所有臂都是 0 丢包，读起来和「全干净」一模一样
    hollow = [r["arm"] for r in recs if not r["sent"] or r["thread_fail"]]
    if hollow or counts["rx"] == 0:
        verdict = (f"空洞：无有效发包臂={hollow or '—'} echo 收到={counts['rx']} "
                   f"⇒ 探针没跑起来，本轮既不能记『各臂干净』也不能记内核丢包；先修探针再重跑")
    elif "direct-1" in got:
        if max(loss("direct-1"), loss("direct-4")) > 5:
            verdict = (f"直连就掉 direct-1={loss('direct-1')}% direct-4={loss('direct-4')}% "
                       f"⇒ 台架/本机 UDP 栈的问题，基线 udp 腿口径作废需重做（不是内核）")
        elif "via-1" in got and loss("via-1") > 5:
            verdict = (f"直连干净、单流经代理也掉 via-1={loss('via-1')}%"
                       f"（超时={got['via-1']['timeout']} 串话={got['via-1']['mismatch']}）"
                       f"⇒ 代理 UDP 转发真丢，开内核工单")
        elif "via-4-each" in got and "via-4-split" in got:
            # 判别臂优先于「共用隧道」那条结论：每流都已各做一次 ASSOCIATE，还串不串话才是分水岭
            e, s = got["via-4-each"], got["via-4-split"]
            dirty = lambda r: r["mismatch"] > max(1, 0.02 * r["sent"])
            if dirty(e) and not dirty(s):
                verdict = (f"内核缺陷（#77）：每流各一次 ASSOCIATE 后，4 流打【同一】目标仍串话 "
                           f"{e['mismatch']}/{e['sent']}（超时={e['timeout']}），而 4 流各打【不同】目标"
                           f"串话={s['mismatch']}/{s['sent']} ⇒ 客户端中继的 UDP 会话按目标键控，"
                           f"同目标并发会话互相抢回包；echo 按口={counts.get('per_port')} 证明去程无误")
            elif not dirty(e) and not dirty(s) and e["timeout"] == 0:
                verdict = ("每流独立 ASSOCIATE 后两条判别臂都干净 ⇒ 基线那 50% 全部来自"
                           "「4 流共用一次 ASSOCIATE」+ 隧道被 with 提前关闭（坑 490），改探针不改内核")
            elif dirty(s):
                verdict = (f"两条判别臂都串话（同目标={e['mismatch']}/{e['sent']}，"
                           f"异目标={s['mismatch']}/{s['sent']}）⇒ 与目标无关，排除「会话表按目标键控」；"
                           f"指向 hy2 客户端会话号碰撞（client.cj:371 用 now_ms 派生 sessionId，"
                           f"Receive 又把 TakeDatagrams 抽干的队列里号不匹配的报丢弃）——见 #77/坑 492")
            else:
                verdict = (f"同目标臂掉包但异目标臂不干净，分桶不清（e 超时={e['timeout']} "
                           f"mismatch={e['mismatch']}，s 超时={s['timeout']} mismatch={s['mismatch']}）"
                           f"⇒ 未定，按 arms 原始读数复核，别下结论")
        elif "via-4" in got and loss("via-4") > 5:
            verdict = (f"直连与 via-1 干净、只有多流共隧道时掉 via-4={loss('via-4')}%"
                       f"（串话={got['via-4']['mismatch']} 超时={got['via-4']['timeout']}）"
                       f"⇒ 基线探针「4 流共用一次 ASSOCIATE」的口径问题，改成每流一次握手")
        else:
            verdict = "六臂全干净 ⇒ 基线那 50% 来自 2s 超时 + 高 n 的探针自身节奏，按 pps 重设 UDP 腿参数"
    print(f"VERDICT: {verdict}", flush=True)
    with open(args.out, "w", encoding="utf-8") as f:
        json.dump({"arms": recs, "echo": counts, "verdict": verdict},
                  f, ensure_ascii=False, indent=2)
    print(f"-> {args.out}")
    return 1 if hollow or counts["rx"] == 0 else 0


if __name__ == "__main__":
    sys.exit(main())
