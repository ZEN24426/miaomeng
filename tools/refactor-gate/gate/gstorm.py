#!/usr/bin/env python3
"""G7 测速风暴（规范 §4.3）：50 个 url-test/fallback 组 + 100 并发连接，数 DialContext 尝试次数。

现 `outboundgroup/groupbase.cj:307-330` 每代理 spawn 一次测速、`:333-370 onDialFailed` 再 spawn，
**无 singleflight** ⇒ 基线要如实记下「雪崩系数」（每请求引发的出站拨号次数），后续 Step 3/4 只能降不能升。

量法：所有代理指向 127.0.0.1:18981 的 accept-counter（黑洞：握手即关），
      它每 accept 一次记一条时间戳 ⇒ 出站拨号尝试数 = 窗口内行数，无需读日志、无口径歧义。

用法（一律 zen 运行）：
  gstorm.py --bin B --tag cur [--conns 100] [--idle 6] [--stall 0.2]
  gstorm.py --bin B --tag ncS --red-above 0     # NC：阈值压到 0 -> 必须红
"""
import argparse
import json
import os
import socket
import statistics
import subprocess
import sys
import threading
import time

G = os.path.dirname(os.path.abspath(__file__))
O = os.path.join(G, "out")
CFGD = os.path.join(G, "cfg")
MIX, EC, ORIGIN, BLACK = 18902, 19090, 18911, 18981
READY = "proxy listening"

env = dict(os.environ)
env["LD_LIBRARY_PATH"] = "/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative:" + env.get("LD_LIBRARY_PATH", "")
env["TMPDIR"] = "/home/zen/cjtmp"
kids = []


def spawn(args, log, cwd=None):
    fh = open(log, "wb")
    p = subprocess.Popen(args, stdout=fh, stderr=subprocess.STDOUT, cwd=cwd, env=env)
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
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
        s.settimeout(0.2)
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


def wait_port(p, timeout=40):
    t0 = time.time()
    while time.time() - t0 < timeout:
        if not port_free(p):
            return True
        time.sleep(0.2)
    return False


class Blackhole(threading.Thread):
    """黑洞 accept-counter：接受即记时间戳，挂 stall 秒后关掉（模拟能连上但协议错）。"""

    def __init__(self, port, stall):
        super().__init__(daemon=True)
        self.srv = socket.socket()
        self.srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        self.srv.bind(("127.0.0.1", port))
        self.srv.listen(512)
        self.stall = stall
        self.hits = []
        self.lock = threading.Lock()
        self.stop = threading.Event()

    def run(self):
        while not self.stop.is_set():
            try:
                c, _ = self.srv.accept()
            except OSError:
                return
            with self.lock:
                self.hits.append(round(time.time(), 3))
            t = threading.Thread(target=self.hold, args=(c,), daemon=True)
            t.start()

    def hold(self, c):
        time.sleep(self.stall)
        try:
            c.close()
        except OSError:
            pass

    def count(self, lo, hi):
        with self.lock:
            return sum(1 for t in self.hits if lo <= t <= hi)

    def total(self):
        with self.lock:
            return len(self.hits)


def fd_threads(pid):
    st = {}
    for line in open(f"/proc/{pid}/status"):
        k, _, v = line.partition(":")
        st[k.strip()] = v.strip()
    return len(os.listdir(f"/proc/{pid}/fd")), int(st.get("Threads", "-1"))


def main():
    a = argparse.ArgumentParser()
    a.add_argument("--bin", required=True)
    a.add_argument("--tag", default="cur")
    a.add_argument("--conns", type=int, default=100)
    a.add_argument("--idle", type=float, default=6.0, help="静置窗口秒（量健康检查背景速率）")
    a.add_argument("--tail", type=float, default=6.0)
    a.add_argument("--stall", type=float, default=0.2, help="黑洞挂住连接的秒数")
    a.add_argument("--per-req-timeout", type=float, default=25.0)
    a.add_argument("--red-above", type=float, default=1e9, help="每请求拨号数超过此值即红（NC 用）")
    args = a.parse_args()

    tag = args.tag
    W = os.path.join(O, "storm", tag)
    if os.path.exists(W):
        subprocess.run(["rm", "-rf", W], check=False)
    os.makedirs(W, exist_ok=True)
    os.makedirs(os.path.join(W, "home"), exist_ok=True)
    for p in (MIX, EC, ORIGIN, BLACK):
        if not port_free(p):
            print(f"FATAL 端口 {p} 被占")
            return 2

    bh = Blackhole(BLACK, args.stall)
    bh.start()
    origin = spawn([sys.executable, "-m", "http.server", str(ORIGIN), "--bind", "127.0.0.1",
                    "--directory", W], os.path.join(W, "origin.log"))
    logf = os.path.join(W, "core.log")
    core = spawn([args.bin, "-d", os.path.join(W, "home"), "-f", os.path.join(CFGD, "storm.yaml")], logf)
    if not wait_log(logf, READY) or not wait_port(MIX):
        print("FATAL core 未就绪：\n" + open(logf, "rb").read()[-800:].decode("utf-8", "replace"))
        stop_all()
        return 2
    time.sleep(1.0)
    fd0, th0 = fd_threads(core.pid)

    # 静置窗口：此刻只有 50 组 × 4 代理的初始/背景测速在拨
    i0 = bh.total()
    t_i0 = time.time()
    time.sleep(args.idle)
    idle_dials = bh.count(t_i0, time.time())
    idle_rate = idle_dials / args.idle

    # 风暴窗口：100 并发连接，目标端口轮转命中 grp0..grp49
    rows = []
    rlock = threading.Lock()

    def fire(i):
        port = 7000 + (i % 50)
        t0 = time.perf_counter()
        r = subprocess.run(["curl", "-s", "--max-time", str(int(args.per_req_timeout)),
                            "--socks5-hostname", f"127.0.0.1:{MIX}", "-o", "/dev/null",
                            "-w", "%{http_code}", f"http://127.0.0.1:{port}/"],
                           capture_output=True, text=True)
        rec = {"i": i, "port": port, "rc": r.returncode, "code": r.stdout.strip(),
               "dur_s": round(time.perf_counter() - t0, 3)}
        with rlock:
            rows.append(rec)

    t_s0 = time.time()
    c0 = bh.total()
    ts = [threading.Thread(target=fire, args=(i,)) for i in range(args.conns)]
    for t in ts:
        t.start()
    for t in ts:
        t.join(timeout=args.per_req_timeout + 30)
    t_s1 = time.time()
    storm_dials = bh.count(t_s0, t_s1)
    time.sleep(args.tail)
    tail_dials = bh.count(t_s1, time.time())
    fd1, th1 = fd_threads(core.pid) if core.poll() is None else (-1, -1)
    alive = core.poll() is None
    stop_all()
    time.sleep(1)

    dur = t_s1 - t_s0
    per_req = storm_dials / max(1, args.conns)
    hung = [r for r in rows if r["dur_s"] >= args.per_req_timeout - 0.5]
    slow = sorted(r["dur_s"] for r in rows)
    reds, warns = [], []
    if not alive:
        reds.append(f"风暴后进程已退出（rc={core.returncode}）—— 测速风暴打穿核心")
    if hung:
        reds.append(f"{len(hung)}/{len(rows)} 个请求卡到超时上限（{args.per_req_timeout}s）")
    if per_req > args.red_above:
        reds.append(f"每请求拨号 {per_req:.2f} > 阈值 {args.red_above}（雪崩系数失控）")
    if tail_dials > idle_dials:
        warns.append(f"风暴后 {args.tail:.0f}s 的拨号 {tail_dials} > 静置 {args.idle:.0f}s 的 {idle_dials}（测速未收敛）")
    if fd1 - fd0 > 4:
        reds.append(f"fd 泄漏 Δ={fd1 - fd0}（风暴前 {fd0}）")
    if th1 - th0 > 4:
        warns.append(f"Threads Δ={th1 - th0}（风暴前 {th0}）—— 每代理 spawn 无回收？）")

    fact = {
        "tag": tag, "bin": args.bin, "conns": args.conns, "stall_s": args.stall,
        "idle_s": args.idle, "idle_dials": idle_dials, "idle_dial_rate": round(idle_rate, 3),
        "storm_wall_s": round(dur, 3), "storm_dials": storm_dials,
        "dials_per_req": round(per_req, 3),
        "expected_naive": args.conns * 4,
        "tail_s": args.tail, "tail_dials": tail_dials,
        "req_ok": sum(1 for r in rows if r["rc"] == 0),
        "req_fail": sum(1 for r in rows if r["rc"] != 0),
        "req_hung": len(hung),
        "dur_p50_s": round(statistics.median(slow), 3) if slow else 0,
        "dur_p95_s": round(slow[int(0.95 * (len(slow) - 1))], 3) if slow else 0,
        "dur_max_s": round(max(slow), 3) if slow else 0,
        "fd": [fd0, fd1], "threads": [th0, th1], "alive": alive,
        "red_above": args.red_above, "reds": reds, "warns": warns,
        "verdict": "RED" if reds else "GREEN",
    }
    json.dump(fact, open(os.path.join(O, f"storm.{tag}.json"), "w"), ensure_ascii=False, indent=2)
    with open(os.path.join(O, f"storm.{tag}.reqs.jsonl"), "w") as f:
        for r in rows:
            f.write(json.dumps(r, ensure_ascii=False) + "\n")
    print(f"静置 {args.idle:.0f}s 拨号 {idle_dials}（{idle_rate:.2f}/s）")
    print(f"风暴 {args.conns} 并发 / {dur:.1f}s：拨号 {storm_dials}，每请求 {per_req:.2f}"
          f"（朴素无 singleflight 上限 {args.conns * 4}）")
    print(f"风暴后 {args.tail:.0f}s 拨号 {tail_dials}")
    print(f"请求 ok={fact['req_ok']} fail={fact['req_fail']} hung={len(hung)} "
          f"p50={fact['dur_p50_s']}s p95={fact['dur_p95_s']}s max={fact['dur_max_s']}s")
    print(f"fd {fd0}->{fd1}  threads {th0}->{th1}  alive={alive}")
    for w in warns:
        print(f"[WARN] {w}")
    for r in reds:
        print(f"[RED] {r}")
    print(f"STORM VERDICT: {fact['verdict']}  red={len(reds)} warn={len(warns)} -> {O}/storm.{tag}.json")
    return 1 if reds else 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    finally:
        stop_all()
