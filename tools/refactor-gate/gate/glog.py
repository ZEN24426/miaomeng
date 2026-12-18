#!/usr/bin/env python3
"""G10 日志路径开销 + 空载 CPU：无订阅者时每条日志仍拿锁（observable.cj:18-26）、
level 是普通 var（log.cj:13），debug 相对 info 的额外代价现在无人记账。

量法（同机同轮，四臂）：log-level ∈ {info, debug} × 订阅者 ∈ {无, 开 WS 但不读}。
日志量由「K 次连到死端口的拨号失败」驱动，条数可从 core 自己的日志文件数出来 ⇒
每臂记录：空载 CPU、burst CPU(core-s)/wall、日志行数、每行代价、VmRSS 变化。
「开 WS 不读」这一臂专测订阅者不消费时事件队列是否无界堆积。

用法（一律 zen 运行）：
  glog.py --bin B --tag cur [--idle 25] [--k 2000] [--arms none,ws]
"""
import argparse
import base64
import json
import os
import socket
import struct
import subprocess
import sys
import threading
import time

G = os.path.dirname(os.path.abspath(__file__))
O = os.path.join(G, "out")
CFGD = os.path.join(G, "cfg")
HTTP, EC, DEAD = 18999, 19090, 18990
READY = "proxy listening"
HZ = os.sysconf("SC_CLK_TCK")

env = dict(os.environ)
env["LD_LIBRARY_PATH"] = "/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative:" + env.get("LD_LIBRARY_PATH", "")
env["TMPDIR"] = "/home/zen/cjtmp"
kids = []


def spawn(args, log):
    fh = open(log, "wb")
    p = subprocess.Popen(args, stdout=fh, stderr=subprocess.STDOUT, env=env)
    kids.append((p, fh))
    return p


def stop_all():
    for p, fh in kids:
        try:
            p.kill()
        except OSError:
            pass
        fh.close()
    kids.clear()


def port_free(p):
    with socket.socket() as s:
        s.settimeout(0.3)
        return s.connect_ex(("127.0.0.1", p)) != 0


def wait_log(path, needle, timeout=60):
    t0 = time.time()
    while time.time() - t0 < timeout:
        try:
            if needle.encode() in open(path, "rb").read():
                return True
        except OSError:
            pass
        time.sleep(0.2)
    return False


def ticks(pid):
    try:
        f = open(f"/proc/{pid}/stat").read().split()
        return int(f[13]) + int(f[14])
    except (OSError, IndexError):
        return 0


def rss_mb(pid):
    try:
        for line in open(f"/proc/{pid}/status"):
            if line.startswith("VmRSS:"):
                return int(line.split()[1]) // 1024
    except OSError:
        return -1
    return -1


def fds(pid):
    try:
        return len(os.listdir(f"/proc/{pid}/fd"))
    except OSError:
        return -1


def open_ws_logs():
    """手工 WS 握手到 /logs，之后**永不 recv**（制造订阅者存在但不消费的形态）。"""
    s = socket.create_connection(("127.0.0.1", EC), timeout=10)
    key = base64.b64encode(os.urandom(16)).decode()
    s.sendall(("GET /logs HTTP/1.1\r\nHost: 127.0.0.1:19090\r\nUpgrade: websocket\r\n"
               "Connection: Upgrade\r\nSec-WebSocket-Key: " + key +
               "\r\nSec-WebSocket-Version: 13\r\n\r\n").encode())
    time.sleep(0.6)
    try:
        head = s.recv(4096)
    except OSError:
        head = b""
    return s, b"101" in head.split(b"\r\n", 1)[0]


def burst(k, workers):
    """K 次经 http 入站、目标为死端口的请求：每次都产生拨号失败日志。"""
    ok = [0]
    lock = threading.Lock()

    def one(i):
        try:
            s = socket.create_connection(("127.0.0.1", HTTP), timeout=10)
            s.sendall(f"GET http://127.0.0.1:{DEAD}/x{i} HTTP/1.1\r\nHost: x\r\n\r\n".encode())
            s.recv(64)
            s.close()
            with lock:
                ok[0] += 1
        except OSError:
            pass

    per = (k + workers - 1) // workers
    ths = [threading.Thread(target=lambda w=w: [one(i) for i in
          range(w * per, min(k, (w + 1) * per))]) for w in range(workers)]
    t0 = time.perf_counter()
    for t in ths:
        t.start()
    for t in ths:
        t.join(timeout=240)
    return round(time.perf_counter() - t0, 2), ok[0]


def arm(level, sub, args, W):
    logf = os.path.join(W, f"core-{level}-{sub}.log")
    for p in (HTTP, EC):
        if not port_free(p):
            print(f"FATAL 端口 {p} 被占")
            return None
    if not port_free(DEAD):
        print(f"FATAL 死端口 {DEAD} 竟然有人监听")
        return None
    core = spawn([args.bin, "-d", os.path.join(W, "home"), "-f",
                  os.path.join(CFGD, f"log_{level}.yaml")], logf)
    if not wait_log(logf, READY):
        print(f"[{level}/{sub}] FATAL 未就绪")
        stop_all()
        return None
    time.sleep(1.5)
    # 空载：什么都不干，纯看常驻 CPU
    c0, t0 = ticks(core.pid), time.perf_counter()
    time.sleep(args.idle)
    idle_cores = (ticks(core.pid) - c0) / HZ / max(1e-6, time.perf_counter() - t0)
    rss_idle = rss_mb(core.pid)
    ws = None
    if sub in ("ws", "ghost"):
        ws, hs = open_ws_logs()
        if not hs:
            print(f"[{level}/{sub}] WARN WS 握手未 101，这一臂口径不成立")
    if sub == "ghost" and ws is not None:
        # 硬关闭：SO_LINGER(1,0) ⇒ 发 RST 而非 FIN，贴近面板掉线；随后必须把写失败"叫醒"，
        # 因为服务端只有在下一次向该连接写的时候才知道对端已死（见模块 docstring）。
        ws.setsockopt(socket.SOL_SOCKET, socket.SO_LINGER, struct.pack("ii", 1, 0))
        ws.close()
        ws = None
        burst(args.ghost_probe, args.workers)
        time.sleep(args.ghost_settle)
    lines0 = sum(1 for _ in open(logf, "rb"))
    fd0 = fds(core.pid)
    c1, t1 = ticks(core.pid), time.perf_counter()
    wall, done = burst(args.k, args.workers)
    time.sleep(2.0)
    c2, t2 = ticks(core.pid), time.perf_counter()
    lines = sum(1 for _ in open(logf, "rb")) - lines0
    rec = {
        "level": level, "sub": sub, "k": args.k, "done": done, "wall_s": wall,
        "ghost_probe": args.ghost_probe if sub == "ghost" else 0,
        "ghost_settle": args.ghost_settle if sub == "ghost" else 0.0,
        "idle_cores": round(idle_cores, 4), "idle_seconds": args.idle,
        "burst_cores": round((c2 - c1) / HZ, 3), "burst_wall_s": round(t2 - t1, 2),
        "burst_load_cores": round((c2 - c1) / HZ / max(1e-6, t2 - t1), 3),
        "log_lines": lines,
        "us_per_log_line": round((c2 - c1) / HZ * 1e6 / max(1, lines), 1),
        "rss_idle_mb": rss_idle, "rss_after_mb": rss_mb(core.pid),
        "fd_before": fd0, "fd_after": fds(core.pid),
        "alive": core.poll() is None,
    }
    if ws:
        ws.close()
    stop_all()
    time.sleep(1.5)
    return rec


def main():
    a = argparse.ArgumentParser()
    a.add_argument("--bin", required=True)
    a.add_argument("--tag", default="cur")
    a.add_argument("--idle", type=float, default=25.0)
    a.add_argument("--k", type=int, default=2000)
    a.add_argument("--workers", type=int, default=24)
    a.add_argument("--arms", default="none,ws")
    # 默认值刻意不动：173ab 那条腿的口径已按 none,ws 实弹验证过，改默认等于把旧腿改成没测过的样子。
    a.add_argument("--ghost-probe", type=int, default=300,
                   help="ghost 臂：硬断开后用来叫醒服务端的探针请求数（必须 > 0，否则 WriteError 不发生）")
    a.add_argument("--ghost-settle", type=float, default=4.0,
                   help="ghost 臂：探针之后的静置秒数（等 UnSubscribe/Release 落地再计量）")
    a.add_argument("--levels", default="info,debug",
                   help="#118 只跑 debug（短路成本与级别无关，砍一半时长）；默认仍保持 info,debug")
    a.add_argument("--idle-cores-red", type=float, default=0.05, help="NC/红线：空载核数上限")
    a.add_argument("--lines-min", type=int, default=0, help="NC/红线：每臂至少要产生这么多行日志")
    args = a.parse_args()
    W = os.path.join(O, "log", args.tag)
    subprocess.run(["rm", "-rf", W], check=False)
    os.makedirs(os.path.join(W, "home"), exist_ok=True)

    recs = []
    for level in [x.strip() for x in args.levels.split(",") if x.strip()]:
        for sub in args.arms.split(","):
            r = arm(level, sub.strip(), args, W)
            if r:
                recs.append(r)
                print(json.dumps(r, ensure_ascii=False))
    reds, warns = [], []
    by = {(r["level"], r["sub"]): r for r in recs}
    for r in recs:
        if not r["alive"]:
            reds.append(f"{r['level']}/{r['sub']} 进程中途退出")
        if r["idle_cores"] > args.idle_cores_red:
            reds.append(f"{r['level']}/{r['sub']} 空载 CPU={r['idle_cores']} 核 > {args.idle_cores_red}")
        if r["log_lines"] < args.lines_min:
            reds.append(f"{r['level']}/{r['sub']} 仅产生 {r['log_lines']} 行日志 < 下限 {args.lines_min}")
        if r["done"] < 0.9 * r["k"]:
            warns.append(f"{r['level']}/{r['sub']} 只完成 {r['done']}/{r['k']} 次请求")
    if ("debug", "none") in by and ("info", "none") in by:
        d, i = by[("debug", "none")], by[("info", "none")]
        if d["log_lines"] > 0 and i["log_lines"] > 0:
            ratio = (d["burst_cores"] / d["log_lines"]) / max(1e-9, i["burst_cores"] / i["log_lines"])
            by[("debug", "none")]["cost_ratio_vs_info"] = round(ratio, 3)
    if ("debug", "ws") in by and ("debug", "none") in by:
        d, i = by[("debug", "ws")], by[("debug", "none")]
        if d["log_lines"] > 0:
            d["cores_per_line_ratio_vs_none"] = round((d["burst_cores"] / d["log_lines"]) /
                                                      max(1e-9, i["burst_cores"] / max(1, i["log_lines"])), 3)
        if d["rss_after_mb"] - d["rss_idle_mb"] > 2 * max(1, i["rss_after_mb"] - i["rss_idle_mb"]) + 20:
            warns.append(f"订阅者不消费时 RSS 多涨 {d['rss_after_mb'] - d['rss_idle_mb']}MB"
                         f"（无订阅 {i['rss_after_mb'] - i['rss_idle_mb']}MB）⇒ 事件队列无界堆积")
    if ("debug", "ghost") in by and ("debug", "none") in by:
        g, i = by[("debug", "ghost")], by[("debug", "none")]
        gg = g["rss_after_mb"] - g["rss_idle_mb"]
        ii = i["rss_after_mb"] - i["rss_idle_mb"]
        if i["burst_cores"] > 0 and i["log_lines"] > 0 and g["log_lines"] > 0:
            g["ghost_us_ratio_vs_none"] = round(
                (g["burst_cores"] / g["log_lines"]) /
                max(1e-9, i["burst_cores"] / i["log_lines"]), 3)
        if gg > 2 * max(1, ii) + 20:
            reds.append(f"ghost/debug 断连后 RSS 仍涨 {gg}MB（无订阅 {ii}MB）"
                        f"⇒ 订阅没摘，事件队列无界堆积（#117① 回归）")
    verdict = "RED" if reds else "GREEN"
    json.dump({"tag": args.tag, "arms": [f"{k[0]}/{k[1]}" for k in by], "recs": recs,
               "reds": reds, "warns": warns, "verdict": verdict},
              open(os.path.join(O, f"glog.{args.tag}.json"), "w"), ensure_ascii=False, indent=2)
    for w in warns:
        print(f"[WARN] {w}")
    for r in reds:
        print(f"[RED] {r}")
    print(f"LOG VERDICT: {verdict}  red={len(reds)} warn={len(warns)} -> {O}/glog.{args.tag}.json")
    return 1 if reds else 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    finally:
        stop_all()
