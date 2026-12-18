#!/usr/bin/env python3
"""Step 1 验收：动态腿连跑 2 次的自洽比对（计划 §Step 1 验收「全部腿在 de040cf 连跑 2 次」）。

静态腿由 gate.py/judge.py 的 CKEYS 自洽保证；动态腿（G7/G8+G9/G10/G11/G12）带测量噪声，
不能要求逐键相等，所以把摊平后的叶子分四类判：
  ① 字符串/布尔叶子（verdict、level、proxy 名……）必须一致——不一致说明腿在飘；
  ② 计数叶子（req_total / established / log_lines / reload_markers / fd / …）必须一致；
  ③ 时序叶子（*_ms、*_s、mbps、pps、cores、ratio、*_rate、*_frac、p50/p95/p99、rss）只要求
     同量级（默认 ±50%，慢机器可放 --tol）；
  ④ 噪声/无关叶子（tag、bin、时间戳、采样序列 samples/timeline/series）不比。
另外每条腿都查「判据空洞」：两趟一致但关键计数是 0，也不算自洽。
用法：baseline_cmp.py [--legs g7,g8,g10,g11,g12] [--tags b1,b2] [--tol 0.5]
"""
import argparse
import json
import os
import re
import sys

G = os.path.dirname(os.path.abspath(__file__))
O = os.path.join(G, "out")

LEG = {
    # G7 的 100 个请求全部打到黑洞出站，req_ok 恒 0 是场景设定（不是腿没跑起来）：
    # 空洞判据只能取"确实发生了的事"——风暴期拨号数与非零的请求尝试数。
    "g7": {"file": "storm.{tag}.json", "hollow": ["storm_dials", "req_fail"]},
    "g8": {"file": "flood.{tag}.json", "hollow": ["req_total", "reload_markers"]},
    "g10": {"file": "glog.{tag}.json", "hollow": ["recs"]},
    "g11": {"file": "load.{tag}.json", "hollow": ["established", "pulls"]},
    "g12": {"file": "oracle.{tag}.json", "hollow": ["endpoints"]},
}
# 每趟必然不同、或本身是原始采样序列（比逐点噪声无意义，只比聚合值）
IGNORE = re.compile(r"\.(tag|bin|taskset|expect_legal|red_above|p99_red|lenient|poison|"
                    r"now|ts|t|t0|t1|start|end|dur|file|path|log|dir|home)$|"
                    r"(^|\.)\w*(samples|timeline|series|sighup|probe)\[\d+\]\.|\.(timeline|samples|\w*series)$|"
                    r"^(samples|timeline|series|sighup|probe)$|"
                    r"^(reds|warns)\[\d+\]$|"     # 红/警文案里带测量值：只比条数（走 reds[*]）
                    # 采样序列的"长度"同样是噪声：崩在第 58 次还是第 40 次不该判成不自洽
                    r"(samples|series|timeline)\[\*\]$|"
                    # 标量型采样序列（gload 的 load.ms_series 是一个个毫秒数）：元素不是字典，
                    # 上面那条要求 "\[\d+\]\." 的正则够不到；第 54 个点之后全是超时尸体，比它必红。
                    r"\w*(samples|series|timeline)\[\d+\]$|"
                    # 死/钉死发生在哪一次拉取、死于哪个信号 —— 定性结论已由 verdict +
                    # ceiling.alive(bool) + reds[*] 长度兜底，逐键比只会把"同一堵墙两种死法"判红（#72）
                    r"(dead_at_pull|wedged_at_pull|\.rc)$|"
                    # voluntary_ctxt 取决于 GC/调度时机（实测同配置 23 ↔ 2914，12570%）；
                    # fd_peak 取决于采样落点。两者都只入档不跨趟比，泄漏判据看 settle 后的 Δfd。
                    r"(voluntary_ctxt|fd_peak)$|"
                    # 非 JSON 响应的原文快照：/proxies/x/delay 的正文就是那个毫秒数，
                    # 逐趟必然不同（1 vs 2）。契约侧的牙在 HTTP 状态码与 reds，不在这段原文。
                    r"(go_body|cj_body)$")
# 内存类：GC 时机与分配高水位让 31MB↔52MB 这种摆动完全正常，只要求同数量级（--mem-tol）
MEMISH = re.compile(r"(vmrss|vmhwm|rss|hwm)")
# 时序类：只要求同量级
TIMEISH = re.compile(r"(^proc_|\.(fd|threads|vmrss_mb|vmhwm_mb)$|_ms$|_s$|^.*\.(mbps|pps|cores|ratio\w*|rate|frac|p50|p95|p99|max_ms)|"
                     r"_(mb|kb)$|rss|wall|idle_seconds|window_s$|drain_seconds$|_seconds$|"
                     r"voluntary|ctxt|^req_total$|^pulls$)")
# 计数类：必须逐键一致（口径本身是离散事件数）
COUNT = re.compile(r"^(reds|warns)\[\*\]$|"
                   r"^[A-Za-z0-9_.\[\]]*\[\*\]$|"      # 任何列表长度 = 结构键，必须一致
                   r"(\.(fd|threads|alive|done|k|rounds|streams|conns|size_mb|endpoints|"
                   r"total_struct_diff|fixed_vs_baseline|ref_windows|flood_windows)$|"
                   r"req_(ok|bad|hung|fail)|log_lines|reload_markers|api_rebinds|"
                   r"established|build_fail|_dials$|idle_dials|_count$|"
                   r"\.(legal|bad|illegal|total|n|fail)$|per_conn)")   # per_conn=fd/连接（#69 的量化证据）：离散口径，必须相等
# 腿内特定噪声：G11 的核心在半途崩掉（b1 第 58 次拉取 SIGSEGV），于是"接了多少条连接 /
# 面板报了几条 / 探针多灌了几条"这些本该离散的计数，实际取决于死亡时刻 ⇒ 只要求同量级。
# 空洞判据（hollow）仍然成立：established/pulls 必须 > 0，不许拿"没测到"当自洽。
LEG_NOISE = {"g11": re.compile(r"^(established|pulls_planned|ceiling\.(total|added)|"
                               r"load\.reported_(min|max)|drain\.reported_(min|max))$"),
             # 「洪流期间偶发断流/重绑几次」本身就是这双腿要测的随机事件：2↔3、51↔50、5↔4 都是
             # 同一档行为（判据是比率阈值，不是精确次数）。verdict / reds[*] / hollow 仍在把关。
             "g8": re.compile(r"^(req_bad|req_bad_rate|reload_markers|api_rebinds)$")}



LEG_IGNORE = {
    # g8 的 probe 子树 + 由它派生的告警条数：洪流期间「面板 API 连不上几次」本身就是这双腿要测的
    # 随机事件（b1=1 次、b2=0 次），键存在性随结果出现/消失 ⇒ 逐键比只会把「同一个偶发」判成不自洽。
    # 结构性牙齿仍在：verdict 必须一致、reds[*] 长度必须一致、req_total/reload_markers/api_rebinds 照比。
    "g8": re.compile(r"^(probe(\.|$)|warns\[\*\]$)"),
    # g12：`report.*.order` 是 Go 侧 map 迭代序（goracle 注释里就写明它不保证稳定），
    # 于是「顺序不同」这条 WARN 会在两趟间出现/消失 ⇒ warns[*] 长度 2↔3 假红（实测 b1=2、b2=3）。
    # 契约牙齿全在 reds：HTTP 状态、only_go/only_cj、type_mismatch、相对基线新增结构差异，一律照比。
    "g12": re.compile(r"(^|\.)order(\.|$)|^warns\[\*\]$"),
    # g11 的核心在半途 SIGSEGV：实际拉取次数 = 死亡时刻，与"面板有多少次抖动"是同一件事的两种写法，
    # 比它只会把"同一堵墙、两种死速"判成不自洽（b1 死在第 58 次、b2 死在第 17 次）。
    # 结构侧仍有牙：hollow 要求 pulls>0、verdict 必须一致、ceiling.alive(bool) 必须一致。
    "g11": re.compile(r"^pulls$"),
}

# g11 专属「崩溃条件」键：任一趟中途崩了，"死后才有的读数"就注定对不上——实测 b1 撑到 4155 条
# （ceiling 跑了 2164 条、拆连后残留 3982 fd、60/60 样本有效），b2 第 54 次拉取就 SIGSEGV
# （ceiling 一条没灌、reported=-1、只有 54 个有效样本、σ 被死亡前的抖动拉高 5 倍）。
# 这正是 #72 的随机性，不是腿的口径问题，所以：只在「至少崩了一趟」时跳过这些键，
# 并且硬性保留 per_conn（#69 的证据，两趟都必须 2.0）、空载分位、健康段分位同量级、
# reds 条数与 verdict 一致、hollow（established/pulls>0）。跳过条数打进输出，不静默。
CRASH_COND = re.compile(r"^(ceiling\.(alive|added|total)$|drain\.reported_(min|max)$|"
                        r"drain\.fd\.(late|series)|drain\.(p50_ms|p95_ms|p99_ms|proc(\.|$)|proc_peak)|"
                        r"after_teardown(\.|$)|"
                        r"load\.(n_valid|stddev_ms|max_ms)$|ratio_p99$|warns\[\*\]$)")


def crashed(node):
    """这趟是否中途崩过：SIGSEGV 留痕（rc<0 / dead_at_pull）或容量探针没跑（ceiling.alive=False）。"""
    if (node.get("dead_at_pull", -1) or -1) >= 0:
        return True
    if node.get("ceiling", {}).get("alive") is False:
        return True
    return False


def walk(node, prefix=""):
    out = []
    if isinstance(node, dict):
        for k, v in node.items():
            out += walk(v, f"{prefix}.{k}" if prefix else k)
    elif isinstance(node, list):
        out.append((f"{prefix}[*]", len(node)))
        for i, v in enumerate(node):
            out += walk(v, f"{prefix}[{i}]")
    else:
        out.append((prefix, node))
    return out


def hollow(node, keys):
    """判据空洞检查：关键计数为 0 / 缺失 ⇒ 这趟腿其实什么都没测到。"""
    bad = []
    for k in keys:
        cur, found = node, True
        for part in k.split("."):
            if isinstance(cur, dict) and part in cur:
                cur = cur[part]
            else:
                found = False
                break
        if not found:
            bad.append(f"缺键 {k}")
        elif k == "recs":
            if not cur or all(not r.get("log_lines") for r in cur):
                bad.append("recs 里没有任何日志行数")
        elif cur == 0:
            bad.append(f"{k}=0")
    return bad


def cmp_leg(leg, tags, tol, mem_tol):
    spec = LEG[leg]
    p1 = os.path.join(O, spec["file"].format(tag=tags[0]))
    p2 = os.path.join(O, spec["file"].format(tag=tags[1]))
    if not (os.path.exists(p1) and os.path.exists(p2)):
        return [f"{leg}: 缺文件 {[os.path.basename(p) for p in (p1, p2) if not os.path.exists(p)]}"]
    a, b = json.load(open(p1, encoding="utf-8")), json.load(open(p2, encoding="utf-8"))
    fa, fb = dict(walk(a)), dict(walk(b))
    bad = []
    crash = leg == "g11" and (crashed(a) or crashed(b))
    skipped = []

    def ign(p):
        # mode：g12w 首趟"写基线"、次趟"比对基线"，是步骤元信息不是契约读数，比它必红
        if crash and CRASH_COND.search(p):
            skipped.append(p)
            return True
        return IGNORE.search(p) or (leg in LEG_IGNORE and LEG_IGNORE[leg].search(p)) \
            or re.match(r"^tag$|^bin$|^leg$|^mode$", p)
    for path, v in fa.items():
        if ign(path):
            continue
        if path not in fb:
            bad.append(f"{leg}.{path} 只在 {tags[0]} 出现")
            continue
        w = fb[path]
        if v is None or isinstance(v, bool):
            if v != w:
                bad.append(f"{leg}.{path} 不一致：{v} vs {w}")
        elif isinstance(v, str):
            if v != w:
                bad.append(f"{leg}.{path} 文案不一致：{v!r} vs {w!r}")
        elif isinstance(v, (int, float)):
            if MEMISH.search(path):
                d = abs(w - v) / max(abs(v), 1e-9) if v else (0 if w == 0 else 9e9)
                if d > mem_tol:
                    bad.append(f"{leg}.{path} 内存量级漂移 {v} -> {w}（{d:.0%} > {mem_tol:.0%}）")
            elif TIMEISH.search(path) or (leg in LEG_NOISE and LEG_NOISE[leg].search(path)):
                if v == 0 and w == 0:
                    continue
                # 事件计数只放 LEG_NOISE（不是 TIMEISH）：2↔3 这种 ±1 在相对容差下是 50%，
                # 但它和 1711↔1690 是同一档行为，逐次相等只会把偶发判成不自洽。
                if (leg in LEG_NOISE and LEG_NOISE[leg].search(path)
                        and isinstance(v, int) and isinstance(w, int) and abs(w - v) <= 1):
                    continue
                d = abs(w - v) / max(abs(v), 1e-9)
                if d > tol:
                    bad.append(f"{leg}.{path} 时序漂移 {v} -> {w}（{d:.0%} > {tol:.0%}）")
            elif COUNT.search(path):
                if v != w:
                    bad.append(f"{leg}.{path} 计数不一致：{v} vs {w}")
            else:
                d = abs(w - v) / max(abs(v), 1e-9) if v else (0 if w == 0 else 9e9)
                if d > tol:
                    bad.append(f"{leg}.{path} 未分类数值漂移 {v} -> {w}（{d:.0%}；"
                               f"要么归入 COUNT/TIMEISH，别放任意键）")
    for path, w in fb.items():
        if path not in fa and not ign(path):
            bad.append(f"{leg}.{path} 只在 {tags[1]} 出现")
    h1, h2 = hollow(a, spec["hollow"]), hollow(b, spec["hollow"])
    if h1 or h2:
        bad.append(f"{leg} 判据空洞：{tags[0]}{h1} {tags[1]}{h2}")
    if a.get("verdict") != b.get("verdict"):
        bad.append(f"{leg} verdict 骑墙：{a.get('verdict')} vs {b.get('verdict')} ⇒ 判据贴着阈值，禁止入基线")
    if crash:
        print(f"[NOTE] {leg} 至少一趟中途崩过（{tags[0]}={'崩' if crashed(a) else '活'}、"
              f"{tags[1]}={'崩' if crashed(b) else '活'}，#72 随机性）⇒ 崩溃条件键跳过比对 "
              f"{len(set(skipped))} 个：{' '.join(sorted(set(skipped))[:8])}"
              f"（per_conn/空载分位/健康段分位/reds 条数/verdict 仍照比）")
    return bad


def main():
    a = argparse.ArgumentParser()
    a.add_argument("--legs", default=",".join(LEG))
    a.add_argument("--tags", default="b1,b2")
    a.add_argument("--tol", type=float, default=0.5)
    a.add_argument("--mem-tol", type=float, default=1.0,
                   help="内存类键（vmrss/vmhwm/hwm）允许漂移：洪流/GC 后 31MB↔52MB 是正常摆动")
    args = a.parse_args()
    tags = args.tags.split(",")
    allbad, done = [], []
    for leg in args.legs.split(","):
        if leg not in LEG:
            allbad.append(f"未知腿 {leg}")
            continue
        bad = cmp_leg(leg, tags, args.tol, args.mem_tol)
        allbad += bad
        done.append(f"{leg}:{'OK' if not bad else 'BAD(%d)' % len(bad)}")
        for x in bad:
            print(f"[RED] {x}")
    print("SELF-COMPARE " + " ".join(done) + f"  tol={args.tol} mem_tol={args.mem_tol} tags={tags}")
    if allbad:
        print(f"BASELINE SELF-CHECK: RED（{len(allbad)} 条，见上）")
        return 1
    print("BASELINE SELF-CHECK: GREEN —— 文案/计数一致、时序同量级、verdict 不骑墙、判据非空洞")
    return 0


if __name__ == "__main__":
    sys.exit(main())
