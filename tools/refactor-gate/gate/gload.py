#!/usr/bin/env python3
"""G11 面板 API 高水位抖动：满载 N 条活跃连接下反复 GET /connections 的延迟分布。

规范 §3.3 / §1 红线④：`statistic.cj:125 MakeSnapshot` 是 O(活跃连接) 持锁 Range ⇒
满载轮询会把热路径钉住。基线要如实记下抖动形状（Step 2/3 只准改善，不准变差）。

拓扑：origin(:18911) + core(:18999 http 入站 / :19090 面板)，规则 MATCH,DIRECT。
长连接用「绝对 URI GET 打到只收不回的黑洞端口」维持——连接在整个测量窗口里保持 ESTABLISHED。

两段式口径（批 169 基线实测：5000 条时核心被运行时 OOM 打断，延迟全是 120s 客户端超时）：
  ① 抖动窗口 `--conns`（默认 2000，必须活着）⇒ 量 p50/p95/p99、fd/常驻峰值、拆连后回落；
  ② 容量探针 `--ceiling`（默认 5000）⇒ 只判存活与常驻，崩了就红（#72），不污染①的读数。
进程一旦死亡，后续 GET 不再计入延迟样本（否则基线记的是超时值而不是面板抖动）。

用法（一律 zen 运行；坑 468/475）：
  gload.py --bin B --tag cur [--conns 2000] [--ceiling 5000] [--pulls 60] [--empty-seconds 20]
  gload.py --bin B --tag nc --conns 200 --pulls 10 --ceiling-off --p99-red -1   # NC：红线即红
"""
import argparse
import http.client
import json
import os
import resource
import socket
import statistics
import subprocess
import sys
import threading
import time

G = os.path.dirname(os.path.abspath(__file__))
O = os.path.join(G, "out")
CFGD = os.path.join(G, "cfg")
HTTP, EC, ORIGIN, BLACK = 18999, 19090, 18911, 18981
READY = "proxy listening"

env = dict(os.environ)
env["LD_LIBRARY_PATH"] = "/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative:" + env.get("LD_LIBRARY_PATH", "")
env["TMPDIR"] = "/home/zen/cjtmp"
kids = []


def raise_nofile(soft=200000):
    hard = resource.getrlimit(resource.RLIMIT_NOFILE)[1]
    want = min(soft, hard if hard != resource.RLIM_INFINITY else 200000, 200000)
    resource.setrlimit(resource.RLIMIT_NOFILE, (want, hard))
    return want


def spawn(args, log):
    fh = open(log, "wb")
    p = subprocess.Popen(args, stdout=fh, stderr=subprocess.STDOUT, env=env, preexec_fn=raise_nofile)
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


def wait_port(p, timeout=60):
    t0 = time.time()
    while time.time() - t0 < timeout:
        if not port_free(p):
            return True
        time.sleep(0.2)
    return False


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


class Blackhole(threading.Thread):
    """只 accept、永不写字：让上游连接一直挂着，制造稳定的活跃连接数。"""

    def __init__(self, port):
        super().__init__(daemon=True)
        self.srv = socket.socket()
        self.srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        self.srv.bind(("127.0.0.1", port))
        self.srv.listen(8192)
        self.held = []
        self.n = 0
        self.lock = threading.Lock()
        self.stop = threading.Event()

    def run(self):
        while not self.stop.is_set():
            try:
                c, _ = self.srv.accept()
            except OSError:
                return
            with self.lock:
                self.held.append(c)
                self.n += 1

    def total(self):
        with self.lock:
            return self.n


def pull(path="/connections", cap=0):
    c = http.client.HTTPConnection("127.0.0.1", EC, timeout=120)
    t0 = time.perf_counter()
    try:
        c.request("GET", path)
        r = c.getresponse()
        data = r.read()
        ms = round((time.perf_counter() - t0) * 1000, 1)
        return r.status, ms, (data if cap == 0 else data[:cap])
    except Exception as e:  # noqa: BLE001
        return -1, round((time.perf_counter() - t0) * 1000, 1), f"EXC {type(e).__name__}: {e}".encode()
    finally:
        c.close()


def pct(xs, p):
    if not xs:
        return 0.0
    xs = sorted(xs)
    return xs[min(len(xs) - 1, int(round(p / 100.0 * (len(xs) - 1))))]


def proc_sample(pid):
    st = {}
    for line in open(f"/proc/{pid}/status"):
        k, _, v = line.partition(":")
        st[k.strip()] = v.strip()
    return {"fd": len(os.listdir(f"/proc/{pid}/fd")),
            "threads": int(st.get("Threads", "-1")),
            "vmrss_mb": round(int(st.get("VmRSS", "0 kB").split()[0]) / 1024),
            "voluntary_ctxt": int(st.get("voluntary_ctxt_switches", "-1"))}


def main():
    a = argparse.ArgumentParser()
    a.add_argument("--bin", required=True)
    a.add_argument("--tag", default="cur")
    a.add_argument("--conns", type=int, default=2000,
                   help="面板抖动窗口的连接数：必须低于容量上限，否则量到的是超时不是抖动（批 169 实测 5000 会崩，见 #72）")
    a.add_argument("--ceiling", type=int, default=5000,
                   help="容量探针目标连接数：抖动窗口跑完后冲到这个数，只判存活/常驻，不参与延迟判据")
    a.add_argument("--ceiling-hold", type=float, default=10.0,
                   help="容量探针建完后保持多少秒再判存活")
    a.add_argument("--ceiling-off", action="store_true", help="关掉容量探针（NC/快速回归用）")
    a.add_argument("--pulls", type=int, default=60)
    a.add_argument("--empty-seconds", type=float, default=20.0)
    a.add_argument("--p99-red", type=float, default=3000.0, help="NC/红线：GET /connections p99 上限 ms")
    a.add_argument("--pull-stall-ms", type=float, default=15000.0,
                   help="早停：单次 /connections 超过这个 ms 就判挂死，停止拉取（否则 N 次超时把 3 分钟的腿拖成 2 小时）")
    a.add_argument("--threads", type=int, default=16, help="建连并发线程")
    a.add_argument("--drain-seconds", type=float, default=25.0,
                   help="拆完连接后的等待秒：区分「不回收」与「延迟回收」")
    a.add_argument("--fd-keep-frac", type=float, default=0.75,
                   help="红线：拆完后允许残留的 fd 占峰值增量的比例（上游 Go 约放掉一半 ⇒ 0.5）")
    args = a.parse_args()

    os.makedirs(O, exist_ok=True)
    raise_nofile()
    tag = args.tag
    W = os.path.join(O, "load", tag)
    if os.path.exists(W):
        subprocess.run(["rm", "-rf", W], check=False)
    os.makedirs(os.path.join(W, "home"), exist_ok=True)
    os.makedirs(os.path.join(W, "www"), exist_ok=True)
    with open(os.path.join(W, "www", "index.html"), "w") as f:
        f.write("gate")
    for p in (HTTP, EC, ORIGIN, BLACK):
        if not port_free(p):
            print(f"FATAL 端口 {p} 被占")
            return 2

    bh = Blackhole(BLACK)
    bh.start()
    spawn([sys.executable, "-m", "http.server", str(ORIGIN), "--bind", "127.0.0.1",
           "--directory", os.path.join(W, "www")], os.path.join(W, "origin.log"))
    logf = os.path.join(W, "core.log")
    core = spawn([args.bin, "-d", os.path.join(W, "home"), "-f", os.path.join(CFGD, "load.yaml")], logf)
    if not wait_log(logf, READY) or not (wait_port(HTTP) and wait_port(EC)):
        print("FATAL core 未就绪：\n" + open(logf, "rb").read()[-800:].decode("utf-8", "replace"))
        stop_all()
        return 2
    time.sleep(1.0)

    # ---- 空载基线（同时给 G10 留一份 idle CPU 证据）----
    base_ms, empty_samples = [], []
    t0 = time.time()
    while time.time() - t0 < args.empty_seconds:
        st, ms, _ = pull()
        base_ms.append(ms)
        empty_samples.append(dict(proc_sample(core.pid), t=round(time.time() - t0, 1)))
        time.sleep(max(0.0, 1.0 - ms / 1000.0))
    empty_pid = proc_sample(core.pid)

    # ---- 建 N 条长连接 ----
    socks, slock = [], threading.Lock()
    fail = [0]

    def make(i):
        try:
            s = socket.create_connection(("127.0.0.1", HTTP), timeout=15)
            s.sendall(f"GET http://127.0.0.1:{BLACK}/hang{i} HTTP/1.1\r\n"
                      f"Host: 127.0.0.1:{BLACK}\r\nConnection: keep-alive\r\n\r\n".encode())
            with slock:
                socks.append(s)
        except OSError:
            with slock:
                fail[0] += 1

    tc0 = time.time()
    per = (args.conns + args.threads - 1) // args.threads

    def batch(k):
        for i in range(k * per, min(args.conns, (k + 1) * per)):
            make(i)

    ths = [threading.Thread(target=batch, args=(k,)) for k in range(args.threads)]
    for t in ths:
        t.start()
    for t in ths:
        t.join(timeout=180)
    build_s = round(time.time() - tc0, 2)
    time.sleep(3)

    # ---- 满载轮询 ----
    load_ms, reported, samples = [], [], []
    dead_at_pull = -1
    wedged_at_pull = -1
    for k in range(args.pulls):
        st, ms, body = pull(cap=0)
        load_ms.append(ms)
        try:
            reported.append(len(json.loads(body).get("connections", [])))
        except (ValueError, TypeError):
            reported.append(-1)
        if core.poll() is not None:
            # 进程已死：后面的 pull 全是客户端超时值（120s×N），既不是面板延迟也拖长腿时间
            dead_at_pull = k
            break
        if ms > args.pull_stall_ms:
            # 活着但被钉住（b2 实测 /connections 超时而 /version 0.6ms 返回）：
            # 继续拉只是把同一个超时值乘 N 次，腿时间从 3 分钟变 2 小时
            wedged_at_pull = k
            break
        samples.append(dict(proc_sample(core.pid), t=round(time.time() - tc0, 1)))
        time.sleep(0.5)
    alive = core.poll() is None
    peak = max(samples, key=lambda s: s["vmrss_mb"]) if samples else empty_pid

    # ---- 拆连接后再测一次（回落能力）----
    for s in socks:
        try:
            s.close()
        except OSError:
            pass
    socks.clear()
    def snaps(n):
        """连续 n 次 GET /connections：返回（面板自报条数, 耗时 ms, /proc 采样）。"""
        rep, ms, prc = [], [], []
        for _ in range(n):
            if core.poll() is not None:
                break                    # 死了就别再把超时值当面板延迟
            st, m, body = pull()
            ms.append(m)
            if m > args.pull_stall_ms:
                break                    # 挂死就别再乘 N 次超时（snaps 同样受早停保护）
            try:
                rep.append(len(json.loads(body).get("connections", [])))
            except (ValueError, TypeError):
                rep.append(-1)
            prc.append(proc_sample(core.pid))
            time.sleep(0.5)
        return rep, ms, prc

    time.sleep(5)
    after_reported, after_ms, after_proc = snaps(10)
    time.sleep(args.drain_seconds)
    late_reported, late_ms, late_proc = snaps(5)

    # bh.total() 是累计 accept 数，必须在容量探针之前取，否则 established 被探针灌水
    est = bh.total()

    # ---- 容量探针：冲到 --ceiling 看核心是否活着（不参与任何延迟判据）----
    # 抖动窗口必须在能被活着的连接数下量（批 169 实测 5000 直接 OOM 崩，量到的全是 120s 超时）；
    # 但"崩"本身是红线，所以单独跑一段只判存活/常驻。
    ceil_add = 0
    ceil_rc = core.returncode
    ceil_rss = -1
    if not args.ceiling_off and core.poll() is None and dead_at_pull < 0 and args.ceiling > args.conns:
        base = bh.total()
        csocks = []
        cfail = [0]

        def cmake(i):
            try:
                s = socket.create_connection(("127.0.0.1", HTTP), timeout=15)
                s.sendall(f"GET http://127.0.0.1:{BLACK}/ceil{i} HTTP/1.1\r\n"
                          f"Host: 127.0.0.1:{BLACK}\r\nConnection: keep-alive\r\n\r\n".encode())
                csocks.append(s)
            except OSError:
                cfail[0] += 1

        per = (args.ceiling - args.conns + args.threads - 1) // args.threads

        def cbatch(k):
            for i in range(args.conns + k * per, min(args.ceiling, args.conns + (k + 1) * per)):
                cmake(i)

        cth = [threading.Thread(target=cbatch, args=(k,)) for k in range(args.threads)]
        for t in cth:
            t.start()
        for t in cth:
            t.join(timeout=180)
        time.sleep(args.ceiling_hold)
        ceil_add = bh.total() - base
        if core.poll() is None:
            ceil_rss = proc_sample(core.pid)["vmrss_mb"]
        ceil_rc = core.returncode
        for s in csocks:
            try:
                s.close()
            except OSError:
                pass
    stop_all()
    time.sleep(1)

    reds, warns = [], []
    # 分位只统计「进程还健康」的那段：死亡/钉死当次及其后的拉取要么是客户端超时、要么是残骸，
    # 计入分位就是把超时当面板延迟（坑 483）；更要命的是两趟死在不同次数（b1 第 58 次、b2 第 17 次），
    # 拿全量算 p99 必然漂移 345↔1663ms —— 那不是腿在飘，是判据在数尸体。
    cut = dead_at_pull if dead_at_pull >= 0 else (wedged_at_pull if wedged_at_pull >= 0 else len(load_ms))
    load_ok = load_ms[:cut]
    p50, p95, p99 = pct(load_ok, 50), pct(load_ok, 95), pct(load_ok, 99)
    if not alive:
        reds.append(f"抖动窗口第 {dead_at_pull} 次拉取前后进程退出（rc={core.returncode}，"
                    f"黑洞已收 {est} 条）⇒ 分位只取前 {len(load_ok)} 次健康读数，其后全是客户端超时")
    if wedged_at_pull >= 0:
        reds.append(f"面板挂死：第 {wedged_at_pull + 1} 次 GET /connections 用时 "
                    f"{load_ms[wedged_at_pull]}ms > 早停线 {args.pull_stall_ms:.0f}ms，"
                    f"而进程仍活着（RSS {peak.get('vmrss_mb')}MB、fd {peak.get('fd')}、"
                    f"黑洞已收 {est} 条）⇒ /connections 把控制面钉死（#72 的 b2 形态）")
    if est < 0.9 * args.conns and alive:
        reds.append(f"只建成 {est}/{args.conns} 条长连接（建连失败 {fail[0]}，{build_s}s）——腿不成立")
    if alive and wedged_at_pull < 0 and p99 > args.p99_red:
        reds.append(f"GET /connections p99={p99}ms > {args.p99_red}ms")
    if alive and not args.ceiling_off and args.ceiling > args.conns and ceil_rc not in (None, 0):
        reds.append(f"容量探针：{est}+{ceil_add}≈{est + ceil_add} 条连接（目标 {args.ceiling}）时进程退出 "
                    f"rc={ceil_rc}，峰值常驻 {ceil_rss if ceil_rss > 0 else peak.get('vmrss_mb')}MB "
                    f"≈ 每连接 {(peak.get('vmrss_mb', 0) * 1024) // max(1, est + ceil_add)}KB ⇒ #72")
    good = [r for r in reported if r >= 0]
    if good and abs(max(good) - est) > 0.05 * max(1, est):
        warns.append(f"面板自报连接数 {min(good)}~{max(good)} 与实际 {est} 偏差 >5%")
    after_good = [r for r in after_reported if r >= 0]
    late_good = [r for r in late_reported if r >= 0]
    fd_empty = empty_pid["fd"]
    fd_peak = peak.get("fd", fd_empty)
    fd_late = late_proc[-1]["fd"] if late_proc else -1
    per_conn = round((fd_peak - fd_empty) / max(1, est), 2)
    # 上游 Go 的口径（同参数实测）：拆完客户端只放掉入站那半侧 fd，出站侧等对端关。
    # 因此「面板仍自报 N 条」只记 WARN（与上游一致），fd 一侧不放才是我方独有的洞。
    if fd_late > 0 and (fd_late - fd_empty) > args.fd_keep_frac * (fd_peak - fd_empty):
        reds.append(f"拆完客户端 {args.drain_seconds:.0f}s 后仍占 {fd_late - fd_empty} 个 fd，"
                    f"超过峰值 {fd_peak - fd_empty} 的 {args.fd_keep_frac:.0%}"
                    f"（每连接约 {per_conn} 个）⇒ 入站 EOF 没释放隧道半侧")
    if late_good and max(late_good) > 0.1 * max(1, est):
        warns.append(f"拆完 {args.drain_seconds:.0f}s 面板仍自报 {max(late_good)}/{est} 条"
                     f"（上游 Go 同参数也停在 {max(late_good)}/{est}：出站侧未关就不计回收）")
    if late_ms and pct(late_ms, 95) > 3 * max(1.0, pct(base_ms, 95)):
        warns.append(f"拆连接后 p95={pct(late_ms, 95)}ms 未回落到空载 {pct(base_ms, 95)}ms"
                     f"（面板自报 {min(late_good) if late_good else '-'}~{max(late_good) if late_good else '-'} 条，"
                     f"fd {fd_late}）")

    fact = {
        "leg": "G11", "tag": tag, "bin": args.bin, "target_conns": args.conns,
        "established": est, "build_fail": fail[0], "build_s": build_s,
        "pulls": len(load_ms),
        "empty": {"p50_ms": pct(base_ms, 50), "p95_ms": pct(base_ms, 95), "p99_ms": pct(base_ms, 99),
                  "proc": empty_pid, "samples": empty_samples},
        "load": {"p50_ms": p50, "p95_ms": p95, "p99_ms": p99,
                 "max_ms": round(max(load_ok), 1) if load_ok else -1,
                 "stddev_ms": round(statistics.pstdev(load_ok), 1) if len(load_ok) > 1 else 0,
                 "n_valid": len(load_ok), "n_planned": len(load_ms),
                 "ms_series": [round(x, 1) for x in load_ms],
                 "reported_min": min(good) if good else -1, "reported_max": max(good) if good else -1,
                 "proc_peak": peak, "samples": samples},
        "after_teardown": {"p50_ms": pct(after_ms, 50), "p95_ms": pct(after_ms, 95),
                           "p99_ms": pct(after_ms, 99),
                           "reported_min": min(after_good) if after_good else -1,
                           "reported_max": max(after_good) if after_good else -1,
                           "proc": (after_proc[-1] if after_proc else {})},
        "drain": {"seconds": args.drain_seconds,
                  "p50_ms": pct(late_ms, 50), "p95_ms": pct(late_ms, 95),
                  "reported_min": min(late_good) if late_good else -1,
                  "reported_max": max(late_good) if late_good else -1,
                  "proc": (late_proc[-1] if late_proc else {}),
                  "proc_peak": (max(late_proc, key=lambda s: s["fd"]) if late_proc else {}),
                  "fd": {"empty": fd_empty, "peak": fd_peak, "late": fd_late,
                         "per_conn": per_conn, "keep_frac": args.fd_keep_frac,
                         "series": [s["fd"] for s in late_proc]}},
        "ratio_p99": round(p99 / max(1.0, pct(base_ms, 99)), 2),
        "ceiling": {"target": args.ceiling, "added": ceil_add, "total": est + ceil_add,
                    "rc": ceil_rc, "alive": ceil_rc in (None, 0),
                    "vmrss_mb": ceil_rss if ceil_rss > 0 else peak.get("vmrss_mb", -1),
                    "off": bool(args.ceiling_off)},
        "dead_at_pull": dead_at_pull, "wedged_at_pull": wedged_at_pull,
        "pulls_planned": args.pulls, "pull_stall_ms": args.pull_stall_ms,
        "p99_red": args.p99_red, "reds": reds, "warns": warns,
        "verdict": "RED" if reds else "GREEN",
    }
    json.dump(fact, open(os.path.join(O, f"load.{tag}.json"), "w"), ensure_ascii=False, indent=2)
    print(f"空载 p50={pct(base_ms, 50)} p95={pct(base_ms, 95)} p99={pct(base_ms, 99)}ms  proc={empty_pid}")
    print(f"建连 {est}/{args.conns} 用 {build_s}s（失败 {fail[0]}）")
    print(f"满载 p50={p50} p95={p95} p99={p99} max={max(load_ms)}ms 抖动σ={fact['load']['stddev_ms']}  "
          f"面板自报 {fact['load']['reported_min']}~{fact['load']['reported_max']}")
    print(f"满载峰值 proc={peak}")
    print(f"容量探针：目标 {args.ceiling} → 黑洞累计收到 {est + ceil_add} 条，"
          f"存活={fact['ceiling']['alive']} rc={ceil_rc} 常驻={fact['ceiling']['vmrss_mb']}MB")
    print(f"拆完 p50={fact['after_teardown']['p50_ms']} p95={fact['after_teardown']['p95_ms']}ms  "
          f"面板自报 {fact['after_teardown']['reported_min']}~{fact['after_teardown']['reported_max']}  "
          f"p99 放大倍数={fact['ratio_p99']}")
    print(f"再等 {args.drain_seconds:.0f}s：面板自报 {fact['drain']['reported_min']}~{fact['drain']['reported_max']}  "
          f"fd={fact['drain']['proc'].get('fd', '-')}  p95={fact['drain']['p95_ms']}ms")
    for w in warns:
        print(f"[WARN] {w}")
    for r in reds:
        print(f"[RED] {r}")
    print(f"LOAD VERDICT: {fact['verdict']}  red={len(reds)} warn={len(warns)} -> {O}/load.{tag}.json")
    return 1 if reds else 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    finally:
        stop_all()
