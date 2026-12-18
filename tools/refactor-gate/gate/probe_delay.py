#!/usr/bin/env python3
"""G12 归因探针：/proxies/{name}/delay 恒 504 的根因分离（状态码 × keep-alive 四组合）。

背景：goracle 里 DIRECT 打本机可达的 http.server（200 + keep-alive）我方仍 504、Go 侧 200。
候选根因：① 默认只认 204；② 读到 EOF 才返回（keep-alive 不关就挂到超时）；③ 请求没发出去。
四组合各自把两个变量单独掰开，一次跑完直接定位。

用法：probe_delay.py --cj <bin> [--go <bin>]
"""
import http.client
import json
import os
import socket
import subprocess
import sys
import threading
import time

G = os.path.dirname(os.path.abspath(__file__))
O = os.path.join(G, "out")
CFGD = os.path.join(G, "cfg")
PORTS = {"200-ka": 18931, "204-ka": 18932, "200-close": 18933, "204-close": 18934}
CJ_EC, GO_EC = 19090, 19091
READY = {"cj": "proxy listening", "go": "listening at"}

env = dict(os.environ)
env["LD_LIBRARY_PATH"] = "/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative:" + env.get("LD_LIBRARY_PATH", "")
env["TMPDIR"] = "/home/zen/cjtmp"


def raw_server(port, status, keepalive):
    srv = socket.socket()
    srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    srv.bind(("127.0.0.1", port))
    srv.listen(64)
    while True:
        try:
            c, _ = srv.accept()
        except OSError:
            return
        threading.Thread(target=serve, args=(c, status, keepalive), daemon=True).start()


def serve(c, status, keepalive):
    try:
        c.recv(4096)
        reason = "OK" if status == 200 else "No Content"
        body = "gate\n" if status == 200 else ""
        hdr = (f"HTTP/1.1 {status} {reason}\r\nContent-Length: {len(body)}\r\n"
               f"Connection: {'keep-alive' if keepalive else 'close'}\r\n\r\n")
        c.sendall(hdr.encode() + body.encode())
        if keepalive:
            c.settimeout(1.0)
            try:
                while True:
                    if not c.recv(4096):
                        break
            except (socket.timeout, OSError):
                pass
    except OSError:
        pass
    finally:
        try:
            c.close()
        except OSError:
            pass


def get(ec_port, path, timeout=25):
    c = http.client.HTTPConnection("127.0.0.1", ec_port, timeout=timeout)
    t0 = time.perf_counter()
    try:
        c.request("GET", path)
        r = c.getresponse()
        b = r.read()[:160]
        return r.status, round((time.perf_counter() - t0) * 1000), b.decode("utf-8", "replace")
    except Exception as e:  # noqa: BLE001
        return -1, round((time.perf_counter() - t0) * 1000), f"EXC {type(e).__name__}: {e}"
    finally:
        c.close()


def main():
    cj = sys.argv[sys.argv.index("--cj") + 1]
    go = sys.argv[sys.argv.index("--go") + 1] if "--go" in sys.argv else None
    W = os.path.join(O, "probedelay")
    subprocess.run(["rm", "-rf", W], check=False)
    for sub in ("cj", "go"):
        os.makedirs(os.path.join(W, sub), exist_ok=True)
    ts = [threading.Thread(target=raw_server, args=(p, s.split("-")[0], s.endswith("ka")), daemon=True)
          for s, p in PORTS.items()]
    for t in ts:
        t.start()
    time.sleep(0.5)

    procs = []
    log_cj = os.path.join(W, "cj.log")
    p = subprocess.Popen([cj, "-d", os.path.join(W, "cj"), "-f", os.path.join(CFGD, "oracle_cj.yaml")],
                         stdout=open(log_cj, "wb"), stderr=subprocess.STDOUT, env=env)
    procs.append(("cj", p, log_cj))
    if go:
        log_go = os.path.join(W, "go.log")
        p = subprocess.Popen([go, "-d", os.path.join(W, "go"), "-f", os.path.join(CFGD, "oracle_go.yaml")],
                             stdout=open(log_go, "wb"), stderr=subprocess.STDOUT, env=env)
        procs.append(("go", p, log_go))
    for name, _, lg in procs:
        t0 = time.time()
        while time.time() - t0 < 40:
            if READY[name].encode() in open(lg, "rb").read():
                break
            time.sleep(0.2)

    rows = []
    for name, _, _ in procs:
        ec = CJ_EC if name == "cj" else GO_EC
        for combo, port in PORTS.items():
            for proxy in ("DIRECT", "G1"):
                st, ms, body = get(ec, f"/proxies/{proxy}/delay?timeout=3000&url=http://127.0.0.1:{port}/x")
                rows.append({"side": name, "combo": combo, "proxy": proxy, "status": st,
                             "ms": ms, "body": body})
                print(f"{name:3} {combo:10} {proxy:6} -> {st} {ms}ms {body[:60]}")
        # 顺带看一眼对照组：直连 origin 本身肯定通
        st, ms, body = get(ec, f"/version")
        print(f"{name:3} 自检 /version -> {st} {ms}ms")
    for _, p, _ in procs:
        p.kill()
    json.dump(rows, open(os.path.join(O, "probedelay.json"), "w"), ensure_ascii=False, indent=2)
    print("-> out/probedelay.json")


if __name__ == "__main__":
    main()
