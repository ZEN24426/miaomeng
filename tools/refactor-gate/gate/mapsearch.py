#!/usr/bin/env python3
"""在"只改 modules.map、不动一行代码"的前提下，看最小割还能不能压到 11 以下（以及要挪几个包）。

为什么要有这件：工单第一节的 8 行改判是按语义挑的（谁是谁的共用品），挑完复算得 11 条。
但 11 当时只是**我这组改判的终点**，不是**改判空间的终点**——不摸清后面还有没有便宜可捡，
Step 3 的 11 个接缝改造就一直背着「也许本来不用做这么多」的疑点。反过来，若搜索给出「挪 2 个包就能到 8」，
也得先看那 2 个包的语义站不站得住：把 `mihomo.listener` 整包划进 ctl 当然能消掉一圈入站边，
可那是把数据面塞回控制面，违反规范红线，比多切几条边糟糕得多。
⇒ 本件的输出是**候选清单（供工单逐条人工裁决）**，不是"照它改 map"。

口径与自校：
  * 割函数与 mas.py 同款（模块数 2^模块数 DP 求精确层序下的最小逆向边数），不另写近似；
  * 归属解析一律走 gate.load_map 的最长点分前缀语义（坑 547：自己另写一套匹配，读数就是假的）；
  * 起跑即自检：按现 map 解析出的 pkg_module 必须与 facts 件逐包一致，不一致 FATAL 退出；
  * 动作模型 = 只**加行**（把某个包单划到别的模块），不删既有行 ⇒ 每条候选都是可叠加的增量，
    报告里的 move 可以直接当 map 行用；
  * 搜索用 beam（束宽 BEAM），不用全组合：单步动作数上百，k=2 的全组合会把机器吃干（坑 435 同族）；
  * 每个候选同时记（割, 加几行, 挪几个包, 新增的跨模块边数）——只看割会挑出「把整层搬空」的假便宜。

用法：mapsearch.py [facts.json] [beam=8] [深度=3] [--keep-ctl]     默认读 CWD/facts.full.json
输出 mapsearch.json。
  --keep-ctl：禁止任何"把包移进/移出 ctl 侧（mortis-ctl、mutsumi-schema）"的动作。为什么要有这个开关：
    G1 的越界判定就是拿 CTL_SIDE 算的，把 `mihomo.listener.config` 从 ctl 挪到数据面，
    那 16 条 `-> listener.config` 越界会在**不动一行代码**的情况下凭空消失（尺子搬家，坑 549），
    割也跟着掉。不限住它，搜出来的"更优解"其实是"换了把更松的尺子"，与 #71 的还债工作无关。
    ⇒ 判"只改 map 的下限"必须带这个开关；不带它的那次跑（本批 19:5x）8/8 个割=2 候选全是挪尺子。
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gate

BEAM = 8
DEPTH = 3
KEEP_CTL = False
FACTS = "facts.full.json"


def resolve(pairs, pkg):
    for prefix, mod in pairs:          # load_map 已按前缀长度降序排好
        if pkg == prefix or pkg.startswith(prefix + "."):
            return mod
    return "UNMAPPED"


def cut(E, mod, mods):
    """mas.py 同款 DP：返回（跨模块包边数，最小需切断/换向数）。"""
    I = {m: i for i, m in enumerate(mods)}
    n = len(mods)
    w = [[0] * n for _ in range(n)]
    for a, b in E:
        ma, mb = mod[a], mod[b]
        if ma != mb:
            w[I[ma]][I[mb]] += 1
    tot = sum(map(sum, w))
    # gain[m][S] = 把 m 追加到集合 S 后面能保留的边数（S 里所有模块 k 的 w[m][k] 之和）。
    # 先按 lowbit 递推填表，DP 里就只剩一次查表——本件要评估上千个划分，
    # 少这一步每次 DP 多花 ~20 倍时间（跑在性能腿旁边还会抢 CPU，坑 435）。
    size = 1 << n
    gain = [[0] * size for _ in range(n)]
    for m in range(n):
        gm = gain[m]
        wm = w[m]
        for S in range(1, size):
            lb = S & -S
            gm[S] = gm[S ^ lb] + wm[lb.bit_length() - 1]
    best = [-1] * size
    best[0] = 0
    for S in range(size):
        if best[S] < 0:
            continue
        bs = best[S]
        for m in range(n):
            if S >> m & 1:
                continue
            T = S | 1 << m
            v = bs + gain[m][S]
            if v > best[T]:
                best[T] = v
    return tot, tot - best[size - 1]


def main():
    fp = sys.argv[1] if len(sys.argv) > 1 else FACTS
    if len(sys.argv) > 2:
        globals()["BEAM"] = int(sys.argv[2])
    if len(sys.argv) > 3:
        globals()["DEPTH"] = int(sys.argv[3])
    if "--keep-ctl" in sys.argv:
        globals()["KEEP_CTL"] = True
        sys.argv.remove("--keep-ctl")
    d = json.load(open(fp))
    E = [(a, b) for a, b, _ in d["pkg_edge_list"]]
    base = dict(d["pkg_module"])
    names = sorted(base)
    mods = sorted(set(base.values()))
    pairs = gate.load_map(os.path.join(os.path.dirname(os.path.abspath(gate.__file__)), "modules.map"))
    gmod = {p: resolve(pairs, p) for p in names}
    drift = [p for p in names if gmod[p] != base[p]]
    if drift:
        sys.exit("FATAL：现 map 解析与 facts 件的 pkg_module 差 %d 包（例 %s）⇒ facts 不是这份 map 采的，"
                 "本件读数作废" % (len(drift), drift[:3]))
    tot0, c0 = cut(E, base, mods)
    print("现 map（自检通过：逐包归属与 facts 件一致）：跨模块包边 %d，最小割 %d，模块 %d 个"
          % (tot0, c0, len(mods)))

    # 动作候选：只搜「至少挂在一条包边上的包」——挪一个孤立包既不改割也不改跨模块边，纯浪费评估。
    on_edge = {p for e in E for p in e}
    acts = [(p, m) for p in sorted(on_edge) for m in mods if m != base[p]
            and not (KEEP_CTL and (base[p] in gate.CTL_SIDE) != (m in gate.CTL_SIDE))]
    print("参与包边的包 %d 个 ⇒ 单步动作 %d 个（束宽 %d、深度 %d）"
          % (len(on_edge), len(acts), BEAM, DEPTH))

    def key_of(mod):
        return tuple(mod[p] for p in names)

    seen = {key_of(base): {"moves": (), "cut": c0, "cross": tot0}}
    frontier = [seen[key_of(base)]]
    best_rows = []
    for depth in range(DEPTH):
        nxt = []
        for st in frontier:
            mod = dict(base)
            for p, m in st["moves"]:
                mod[p] = m
            for p, m in acts:
                if mod[p] == m or any(q == p for q, _ in st["moves"]):
                    continue
                trial = dict(mod)
                trial[p] = m
                k = key_of(trial)
                if k in seen:
                    continue
                tot, c = cut(E, trial, mods)
                row = {"moves": st["moves"] + ((p, m),), "cut": c, "cross": tot,
                       "moved": sum(1 for q in names if trial[q] != base[q])}
                seen[k] = row
                nxt.append(row)
        if not nxt:
            print("   depth=%d：无新状态，停" % (depth + 1))
            break
        nxt.sort(key=lambda r: (r["cut"], len(r["moves"]), r["cross"]))
        evald = len(nxt)
        frontier = nxt[:BEAM]
        best_rows.extend(r for r in nxt if r["cut"] < c0)
        print("   depth=%d：新评估 %d 个，最好 割=%d（挪 %d 包），束留 %d"
              % (depth + 1, evald, frontier[0]["cut"], frontier[0]["moved"], len(frontier)))

    better = sorted(best_rows, key=lambda r: (r["cut"], len(r["moves"]), r["cross"]))
    print("\n割严格 < %d 的候选：%d 个（前 15，割升序/改动少优先）" % (c0, len(better)))
    for r in better[:15]:
        print("   割 %2d（%+d） 跨模块边 %+d 加 %d 行/挪 %d 包：%s"
              % (r["cut"], r["cut"] - c0, r["cross"] - tot0, len(r["moves"]), r["moved"],
                 "  ".join("%s→%s" % (p.replace("mihomo.", ""), m) for p, m in r["moves"])))
    if not better:
        print("   ⇒ 一个都没有：在本件的动作模型（只加行、深度 %d、束宽 %d）内，%d 已是"
              "「只改 map」的地板。" % (DEPTH, BEAM, c0))
    json.dump({"baseline_cut": c0, "baseline_cross": tot0, "modules": mods,
               "model": "只加行（把单包单划到别的模块），beam=%d depth=%d%s"
                        % (BEAM, DEPTH, "，CTL_SIDE 守恒" if KEEP_CTL else "，未限制 CTL_SIDE（候选可能是挪尺子）"),
               "states_evaluated": len(seen),
               "better": [{"cut": r["cut"], "cross": r["cross"],
                           "moves": ["%s→%s" % (p, m) for p, m in r["moves"]]} for r in better[:80]]},
              open("mapsearch.json", "w"), ensure_ascii=False, indent=1)
    print("mapsearch.json 已写。提醒：割小 ≠ 归属对，候选要逐条按语义裁决（规范红线优先于割数）。")


if __name__ == "__main__":
    main()
