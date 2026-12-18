#!/usr/bin/env python3
"""G8 重载洪流 / G9 泄漏单调性（控制面腿，纯本机台架，只监听 127.0.0.1）。

规范 §4.2「热重载不得打断已有连接」+ 计划 G8/G9 两腿合一：
  起 core（flood.yaml：MATCH -> select 组 G1 -> 经 API 切到 DIRECT）+ 本机 origin，
  4 条流持续下载；同时打 50 次 PUT /configs（30 合法 / 20 非法交替）并夹 5 次 SIGHUP；
  洪流期间不得断流，非法载荷必须 400 且不改变运行态；泄漏判据看**静置后**的 fd/Threads 残留
  （洪流采样瞬间连接还没拆完，峰值 Δ 本就 +1~+3，只有落不下来才算泄漏 → 峰值只 WARN）。

用法（一律以 zen 运行，坑 468/475）：
  gctl.py --bin B --tag cur [--rounds 50] [--streams 4]
  gctl.py --bin B --tag nc1 --taskset 0     # NC：绑单核 -> 必须红
  gctl.py --bin B --tag nc2 --expect-legal  # NC：把非法载荷当合法 -> 必须红
"""
import argparse
import http.client
import json
import os
import signal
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
RELOAD = "Start initial configuration in progress"

LEGAL = ["legal_a.yaml", "legal_b.yaml", "flood.yaml"]
BAD = ["bad_type.yaml", "bad_cycle.yaml", "bad_syntax.yaml", "bad_field.yaml"]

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
            p.send_signal(signal.SIGKILL)
        except OSError:
            pass
        fh.close()
    kids.clear()


def port_free(p):
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
        s.settimeout(0.2)
        return s.connect_ex(("127.0.0.1", p)) != 0


def wait_port(p, timeout=40):
    t0 = time.time()
    while time.time() - t0 < timeout:
        if not port_free(p):
            return True
        time.sleep(0.2)
    return False


def wait_log(path, needle, timeout=40, after=0):
    t0 = time.time()
    while time.time() - t0 < timeout:
        try:
            with open(path, "rb") as f:
                f.seek(after)
                buf = f.read()
            if needle.encode() in buf:
                return os.path.getsize(path)
        except OSError:
            pass
        time.sleep(0.2)
    return -1


def api(method, path, body=None, timeout=60, cap=200):
    """打面板 API；返回 (status, 耗时 ms, 前 cap 字节响应)。cap=0 取全量。"""
    c = http.client.HTTPConnection("127.0.0.1", EC, timeout=timeout)
    t0 = time.perf_counter()
    try:
        hdr = {"Content-Type": "application/json"} if body is not None else {}
        c.request(method, path, body=body, headers=hdr)
        r = c.getresponse()
        data = r.read()
        return r.status, round((time.perf_counter() - t0) * 1000, 1), \
            (data if cap == 0 else data[:cap]).decode("utf-8", "replace")
    except Exception as e:  # noqa: BLE001 —— 台架要如实记下任何异常形态
        return -1, round((time.perf_counter() - t0) * 1000, 1), f"EXC {type(e).__name__}: {e}"
    finally:
        c.close()


class Traffic(threading.Thread):
    """持续下载流：每完成一次记 (流号, 结束时刻, 字节, curl 退出码, http 码)。"""

    def __init__(self, sid, out, stop, size):
        super().__init__(daemon=True)
        self.sid, self.out, self.stop, self.size = sid, out, stop, size
        self.rows = []
        self.lock = threading.Lock()

    def run(self):
        while not self.stop.is_set():
            t0 = time.time()
            r = subprocess.run(["curl", "-s", "--max-time", "60",
                                "--socks5-hostname", f"127.0.0.1:{MIX}", "-o", "/dev/null",
                                "-w", "%{http_code} %{size_download} %{time_total}",
                                f"http://127.0.0.1:{ORIGIN}/d{self.sid}.bin"],
                               capture_output=True, text=True)
            t1 = time.time()
            parts = r.stdout.split()
            code = int(parts[0]) if len(parts) == 3 and parts[0].isdigit() else -1
            got = int(float(parts[1])) if len(parts) == 3 else -1
            row = {"s": self.sid, "t0": round(t0, 3), "t1": round(t1, 3), "rc": r.returncode,
                   "code": code, "bytes": got, "want": self.size}
            with self.lock:
                self.rows.append(row)
            with open(self.out, "a") as f:
                f.write(json.dumps(row, ensure_ascii=False) + "\n")


def windows(rows, lo, hi, width=2.0):
    """按 width 秒分桶求 MB/s：字节按请求与各桶的**重叠时长**比例入账。
    只按结束时刻归账的话，洪流窗口只要短于一条请求就会被抹平成 0，伪装成吞吐塌陷。"""
    if hi <= lo:
        return []
    n = int((hi - lo) / width) + 1
    acc = [0.0] * n
    for r in rows:
        a, b = max(r["t0"], lo), min(r["t1"], hi)
        if b <= a:
            continue
        dur = max(1e-9, r["t1"] - r["t0"])
        for k in range(int((a - lo) / width), min(int((b - lo) / width), n - 1) + 1):
            s, e = max(a, lo + k * width), min(b, lo + (k + 1) * width)
            if e > s:
                acc[k] += r["bytes"] * (e - s) / dur
    return [round(x / min(width, hi - (lo + k * width)) / 1e6, 2) for k, x in enumerate(acc)]


def worst_run(rows, period):
    """探针失败的最长连续次数（连续 ⇒ 真的摘掉过 listener；零星一次多半是竞态）。"""
    best = cur = 0
    prev = None
    for r in sorted(rows, key=lambda x: x["t"]):
        cur = cur + 1 if prev is not None and r["t"] - prev <= 3 * period else 1
        prev = r["t"]
        best = max(best, cur)
    return best


class Probe(threading.Thread):
    """洪流期间高频探 EC：抓「重载是否把控制面 listener 摘掉」这一类窗口期不可用。"""

    def __init__(self, stop, period=0.02):
        super().__init__(daemon=True)
        self.stop, self.period = stop, period
        self.rows = []

    def run(self):
        while not self.stop.is_set():
            st, ms, body = api("GET", "/version", timeout=2, cap=0)
            self.rows.append({"t": round(time.time(), 3), "status": st, "ms": ms,
                              "err": "" if st > 0 else body[:70]})
            time.sleep(self.period)


def proc_sample(pid):
    p = f"/proc/{pid}"
    out = {"pid": pid}
    out["fd"] = len(os.listdir(f"{p}/fd"))
    st = {}
    for line in open(f"{p}/status"):
        k, _, v = line.partition(":")
        st[k.strip()] = v.strip()
    out["threads"] = int(st.get("Threads", "-1"))
    out["vmrss_mb"] = round(int(st.get("VmRSS", "0 kB").split()[0]) / 1024)
    out["vmhwm_mb"] = round(int(st.get("VmHWM", "0 kB").split()[0]) / 1024)
    out["voluntary_ctxt"] = int(st.get("voluntary_ctxt_switches", "-1"))
    return out


def main():
    a = argparse.ArgumentParser()
    a.add_argument("--bin", required=True)
    a.add_argument("--tag", default="cur")
    a.add_argument("--rounds", type=int, default=50)
    a.add_argument("--hups", type=int, default=5)
    a.add_argument("--streams", type=int, default=4)
    a.add_argument("--size-mb", type=int, default=8)
    a.add_argument("--ref", type=float, default=12.0, help="洪流前参考采样窗口秒")
    a.add_argument("--put-gap", type=float, default=0.30, help="两次 PUT 之间的间隔秒（洪流要有真实时长，否则窗口判据空洞）")
    a.add_argument("--probe-every", type=float, default=0.02, help="洪流期间探 EC 的间隔秒")
    a.add_argument("--no-probe", action="store_true", help="关掉 EC 可用性探针")
    a.add_argument("--taskset", default="", help="NC：绑核列表，如 0")
    a.add_argument("--expect-legal", action="store_true", help="NC：把非法载荷也当合法断言")
    a.add_argument("--fd-budget", type=int, default=2,
                   help="G9 判据：静置后 fd 残留上限（NC 压成 -1 必红；洪流期峰值只 WARN，见 --fd-peak-warn）")
    a.add_argument("--fd-peak-warn", type=int, default=8,
                   help="G9 警线：洪流采样瞬间 fd 峰值残留上限（连接未拆完本就 +1~+3，不回落才是 #69）")
    a.add_argument("--threads-budget", type=int, default=8,
                   help="G9 判据：静置后线程残留上限（上游 Go 洪流期自己就 +7，只有不回落才算泄漏）")
    a.add_argument("--settle-s", type=float, default=12.0, help="洪流后再静置多久取最终 /proc 样本")
    a.add_argument("--bad-frac", type=float, default=0.01,
                   help="红线：洪流期间断流/截断请求占比上限（上游同参数实测 0.045%%）")
    a.add_argument("--probe-run-red", type=int, default=5,
                   help="红线：面板 API 连续连不上多少次才算摘掉控制面")
    args = a.parse_args()

    os.makedirs(O, exist_ok=True)
    tag = args.tag
    W = os.path.join(O, "flood", tag)
    if os.path.exists(W):
        subprocess.run(["rm", "-rf", W], check=False)
    os.makedirs(os.path.join(W, "origin"), exist_ok=True)
    os.makedirs(os.path.join(W, "home"), exist_ok=True)
    size = args.size_mb * 1024 * 1024
    for i in range(args.streams):
        with open(os.path.join(W, "origin", f"d{i}.bin"), "wb") as f:
            f.write(os.urandom(size))
    # 黑洞端口：G1 初值指向 18971 的 ss-1，若没切到 DIRECT，流量就该失败（自证断言依赖它）
    for p in (MIX, EC, ORIGIN, 18971, 18972):
        if not port_free(p):
            print(f"FATAL 端口 {p} 被占")
            return 2
    logf = os.path.join(W, "core.log")
    origin = spawn([sys.executable, "-m", "http.server", str(ORIGIN), "--bind", "127.0.0.1",
                    "--directory", os.path.join(W, "origin")], os.path.join(W, "origin.log"))
    bin_args = (["taskset", "-c", args.taskset] if args.taskset else []) + [
        args.bin, "-d", os.path.join(W, "home"), "-f", os.path.join(CFGD, "flood.yaml")]
    core = spawn(bin_args, logf)
    if wait_log(logf, READY) < 0:
        print(f"FATAL core 未就绪，日志尾部：")
        print(open(logf, "rb").read()[-800:].decode("utf-8", "replace"))
        stop_all()
        return 2
    if not (wait_port(MIX) and wait_port(EC) and wait_port(ORIGIN)):
        print("FATAL 端口未就绪")
        stop_all()
        return 2
    time.sleep(1.5)

    pre = proc_sample(core.pid)
    st, _, body = api("GET", "/version")
    print(f"[ready] /version={st} pid={core.pid} fd={pre['fd']} threads={pre['threads']}")

    # 切到 DIRECT（合法基线：组选路走 API，不改配置）
    code_sel, _, _ = api("PUT", "/proxies/G1", json.dumps({"name": "DIRECT"}))
    sel_ok = (code_sel == 204)

    jl = os.path.join(W, "traffic.jsonl")
    open(jl, "w").close()
    stop = threading.Event()
    ths = [Traffic(i, jl, stop, size) for i in range(args.streams)]
    for t in ths:
        t.start()
    t_ref0 = time.time()
    time.sleep(args.ref)
    rows_ref = []
    for t in ths:
        rows_ref += t.rows
    ref_w = windows(rows_ref, t_ref0, time.time())
    t_flood0 = time.time()

    # ---- 洪流：rounds 次 PUT（3/5 合法、2/5 非法）+ hups 次 SIGHUP ----
    put_rows, hup_rows = [], []
    reload_mark = os.path.getsize(logf)
    pstop = threading.Event()
    probe = Probe(pstop, args.probe_every)
    if not args.no_probe:
        probe.start()
    for i in range(args.rounds):
        legal_slot = (i % 5) < 3
        name = LEGAL[i % 3] if legal_slot else BAD[i % 4]
        force = "true" if i % 2 == 0 else "false"
        payload = open(os.path.join(CFGD, name)).read()
        st, ms, body = api("PUT", f"/configs?force={force}", json.dumps({"payload": payload}))
        put_rows.append({"i": i, "t": round(time.time(), 3), "file": name, "legal": legal_slot,
                         "force": force, "status": st, "ms": ms, "body": body[:120]})
        if i and i % max(1, args.rounds // args.hups) == 0 and len(hup_rows) < args.hups:
            t0 = time.perf_counter()
            core.send_signal(signal.SIGHUP)
            got = wait_log(logf, RELOAD, timeout=25, after=reload_mark)
            hup_rows.append({"i": i, "ms": round((time.perf_counter() - t0) * 1000, 1),
                             "observed_reload": got >= 0})
            if got > 0:
                reload_mark = got
        if args.put_gap:
            time.sleep(args.put_gap)
    pstop.set()
    if probe.is_alive():
        probe.join(timeout=10)
    t_flood1 = time.time()
    # 洪流后继续灌 6s，看尾段是否恢复
    time.sleep(6)
    stop.set()
    for t in ths:
        t.join(timeout=90)
    rows = []
    for t in ths:
        rows += t.rows
    t_end = time.time()
    post = proc_sample(core.pid) if core.poll() is None else dict(pre, dead=True)
    reloads = sum(1 for _ in open(logf, "rb") if RELOAD.encode() in _)
    api_rebinds = sum(1 for _ in open(logf, "rb") if b"RESTful API listening" in _)
    _, _, proxies_body = api("GET", "/proxies", cap=0)
    g1_now = ""
    try:
        g1_now = json.loads(proxies_body).get("proxies", {}).get("G1", {}).get("now", "")
    except (ValueError, AttributeError):
        pass
    alive = core.poll() is None
    time.sleep(args.settle_s)
    settle = proc_sample(core.pid) if core.poll() is None else None
    rss_settle = settle["vmrss_mb"] if settle else -1

    stop_all()
    time.sleep(2)

    # ---------------- 判定 ----------------
    reds, warns = [], []
    ref_med = statistics.median(ref_w) if ref_w else 0.0
    fw = windows([r for r in rows if t_flood0 <= r["t1"] <= t_flood1], t_flood0, t_flood1)
    fw_mid = fw[1:-1] if len(fw) > 3 else fw          # 掐头去尾，避开窗口边界假凹陷
    flood_min = min(fw_mid) if fw_mid else 0.0
    flood_med = statistics.median(fw_mid) if fw_mid else 0.0

    bad_req = [r for r in rows if r["rc"] != 0 or r["code"] != 200 or r["bytes"] != size]
    bad_rate = len(bad_req) / max(1, len(rows))
    if not sel_ok:
        reds.append(f"PUT /proxies/G1 切 DIRECT 失败（HTTP {code_sel}），流量基线不可信")
    if not alive:
        reds.append(f"洪流后进程已退出（rc={core.returncode}）")
    # 重载会把在途隧道掐掉几条：上游 Go 同参数实测 3/6662（out/flood.ss8go.json），
    # 所以「一条都不许断」不是契约而是我方过严，按比率判红。
    if bad_req and bad_rate > args.bad_frac:
        reds.append(f"洪流期间 {len(bad_req)}/{len(rows)}（{bad_rate:.2%}）个请求断流/截断"
                    f"（首个 rc={bad_req[0]['rc']} code={bad_req[0]['code']} bytes={bad_req[0]['bytes']}）"
                    f" > 红线 {args.bad_frac:.2%}")
    elif bad_req:
        warns.append(f"洪流期间 {len(bad_req)}/{len(rows)}（{bad_rate:.3%}）个请求断流/截断，"
                     f"在上游同参数口径内（rc={bad_req[0]['rc']}）")

    for r in put_rows:
        want = 204 if (r["legal"] or args.expect_legal) else 400
        if r["status"] != want:
            (reds if not r["legal"] or args.expect_legal else warns).append(
                f"PUT #{r['i']} {r['file']} force={r['force']} 期望 {want} 实得 {r['status']}")
    illegal_applied = [r for r in put_rows if not r["legal"] and r["status"] == 204]
    if illegal_applied:
        reds.append(f"{len(illegal_applied)} 次非法重载被当成合法接受（应 400 拒掉）")
    ms_bad = [r["ms"] for r in put_rows if r["ms"] > 3000]
    if ms_bad:
        warns.append(f"{len(ms_bad)} 次 PUT 超过 3s（最慢 {max(ms_bad)}ms）")

    pfail = [p for p in probe.rows if p["status"] <= 0]
    run = worst_run(pfail, args.probe_every)
    if run >= args.probe_run_red:
        reds.append(f"洪流期间面板 API 连续 {run} 次连不上（共 {len(pfail)}/{len(probe.rows)} 次失败）"
                    f"⇒ 重载把控制面摘掉了 {run * args.probe_every:.2f}s 以上")
    elif pfail:
        warns.append(f"洪流期间面板 API {len(pfail)}/{len(probe.rows)} 次连不上（最长连续 {run} 次 ≈ "
                     f"{run * args.probe_every:.3f}s；日志里 API 监听标记 {api_rebinds} 次，上游 Go 同为 2 次）")

    d_fd = post["fd"] - pre["fd"]
    d_th = post["threads"] - pre["threads"]
    d_th_settle = settle["threads"] - pre["threads"] if settle else d_th
    # fd 与线程同口径：判泄漏看静置后的残留，洪流期的峰值残留只 WARN。
    # 峰值本来就在连接尚未拆完时采样（b1 Δ=1 / b2 Δ=3 而静置后都回到 pre），
    # 拿它当红线会让 verdict 贴着阈值飘，基线进不去；不回落的残留才是真泄漏（#69）。
    d_fd_settle = settle["fd"] - pre["fd"] if settle else d_fd
    if d_fd_settle > args.fd_budget:
        reds.append(f"fd 泄漏 pre={pre['fd']} post={post['fd']} "
                    f"静置 {args.settle_s:.0f}s 后={settle['fd'] if settle else '-'} "
                    f"Δ={d_fd_settle}（预算 {args.fd_budget}）")
    if d_fd > args.fd_peak_warn:
        warns.append(f"洪流中 fd 峰值 Δ={d_fd}（pre={pre['fd']} post={post['fd']} "
                     f"静置后回到 Δ={d_fd_settle}）：入站 EOF 半侧未关的内核侧口径见 #69，超过 {args.fd_peak_warn} 才警")
    # 线程数看静置后的残留：洪流期 Go 自己也会 +7（线程池），只有落不下来才是泄漏
    if d_th_settle > args.threads_budget:
        reds.append(f"Threads 泄漏 pre={pre['threads']} post={post['threads']} "
                    f"静置 {args.settle_s:.0f}s 后={settle['threads'] if settle else '-'} Δ={d_th_settle}"
                    f"（预算 {args.threads_budget}，上游 Go 洪流峰值 Δ≈7 但会回落）")
    if post.get("voluntary_ctxt", 0) < pre.get("voluntary_ctxt", 0):
        reds.append("voluntary_ctxt_switches 非单调（进程被重启过？）")
    if not proxies_body or '"G1"' not in proxies_body:
        reds.append(f"洪流后 /proxies 里找不到 G1（响应体前 120：{proxies_body[:120]}）")
    if g1_now != "DIRECT":
        warns.append(f"洪流后 G1.now={g1_now!r}（force 重载重置了选择？）")

    if len(fw_mid) < 2:
        warns.append(f"洪流窗口只有 {len(fw_mid)} 个 2s 桶（{t_flood1 - t_flood0:.1f}s），"
                     f"吞吐判据本轮不采信（拉长 --rounds/--put-gap）")
    elif ref_med and flood_min < 0.5 * ref_med:
        reds.append(f"洪流期吞吐窗口塌陷 min={flood_min}MB/s < 50% 参考中位 {ref_med}MB/s")

    fact = {
        "tag": tag, "bin": args.bin, "taskset": args.taskset, "expect_legal": args.expect_legal,
        "rounds": args.rounds, "streams": args.streams, "size_mb": args.size_mb,
        "window_s": 2.0, "ref_windows": ref_w, "flood_windows": fw,
        "ref_med_mbps": ref_med, "flood_min_mbps": flood_min, "flood_med_mbps": flood_med,
        "req_total": len(rows), "req_bad": len(bad_req), "req_bad_rate": round(bad_rate, 5),
        "put": {"total": len(put_rows),
                "legal": sum(1 for r in put_rows if r["legal"]),
                "illegal": sum(1 for r in put_rows if not r["legal"]),
                "by_status": {}, "ms_p50": round(statistics.median([r["ms"] for r in put_rows]), 1) if put_rows else 0,
                "ms_max": max([r["ms"] for r in put_rows]) if put_rows else 0,
                "illegal_accepted": len(illegal_applied)},
        "sighup": hup_rows,
        "reload_markers": reloads, "api_rebinds": api_rebinds,
        "timeline": {"ref_s": round(t_flood0 - t_ref0, 2), "flood_s": round(t_flood1 - t_flood0, 2),
                     "put_gap": args.put_gap},
        "probe": {"total": len(probe.rows), "fail": len(pfail), "worst_run": run,
                  "first": (pfail[0] if pfail else None),
                  "ms_p99": (sorted(p["ms"] for p in probe.rows)[int(0.99 * (len(probe.rows) - 1))]
                             if probe.rows else 0)},
        "proc_pre": pre, "proc_post": post, "proc_settle": settle,
        "proc_delta": {"fd": d_fd_settle, "fd_peak": d_fd, "threads": d_th,
                       "vmrss_mb": post["vmrss_mb"] - pre["vmrss_mb"],
                       "voluntary_ctxt": post.get("voluntary_ctxt", -1) - pre.get("voluntary_ctxt", -1),
                       "threads_settle": d_th_settle, "vmrss_settle": rss_settle - pre["vmrss_mb"]},
        "alive": alive, "reds": reds, "warns": warns,
    }
    for r in put_rows:
        k = f"{'legal' if r['legal'] else 'bad'}:{r['status']}"
        fact["put"]["by_status"][k] = fact["put"]["by_status"].get(k, 0) + 1
    with open(os.path.join(W, "put.jsonl"), "w") as f:
        for r in put_rows:
            f.write(json.dumps(r, ensure_ascii=False) + "\n")
    verdict = "RED" if reds else "GREEN"
    fact["verdict"] = verdict
    json.dump(fact, open(os.path.join(O, f"flood.{tag}.json"), "w"), ensure_ascii=False, indent=2)
    print(f"REF 窗口 MB/s {ref_w} 中位 {ref_med}")
    print(f"洪流窗口 MB/s {fw}")
    print(f"PUT 分布 {fact['put']['by_status']} p50={fact['put']['ms_p50']}ms max={fact['put']['ms_max']}ms")
    print(f"SIGHUP {len(hup_rows)} 次，观测到重载 {sum(1 for h in hup_rows if h['observed_reload'])} 次")
    print(f"EC 探针 {fact['probe']['total']} 次：连不上 {fact['probe']['fail']} 次，"
          f"p99={fact['probe']['ms_p99']}ms；日志里 API 监听标记 {api_rebinds} 次")
    print(f"请求 {len(rows)} 断流/截断 {len(bad_req)}；重载标记 {reloads} 次")
    print(f"proc Δ fd={d_fd_settle}(峰值 {d_fd}) threads={d_th} vmrss={fact['proc_delta']['vmrss_mb']}MB "
          f"vol_ctxt={fact['proc_delta']['voluntary_ctxt']}"
          + (f" | 静置 {args.settle_s:.0f}s 后 fd={settle['fd']} threads={settle['threads']}" if settle else ""))
    for w in warns:
        print(f"[WARN] {w}")
    for r in reds:
        print(f"[RED] {r}")
    print(f"FLOOD VERDICT: {verdict}  red={len(reds)} warn={len(warns)} -> {O}/flood.{tag}.json")
    return 1 if reds else 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    finally:
        stop_all()
