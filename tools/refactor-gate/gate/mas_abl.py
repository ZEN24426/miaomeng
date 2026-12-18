#!/usr/bin/env python3
"""modules.map 单行改判的割归因：每改一行，最小割降几条？

为什么要有这件：STEP3-cut-edges.md 的第一节把 8 个包列成"改 map 即消 9 条边"，那是逐行的
局部估算相加；整体复跑 mas.py 只给出合力数。两者不等 —— 相加会重复计数（一条边可能被两行
改判同时消掉），而挪包也会**新增**跨模块边（第一版本工具就是按"前缀覆盖"瞎挪，把
mihomo.adapter.inbound 也一并划进出站，算出 11 条；而真实 map 靠最长前缀把它留在入站，
mas.py 实测是 13 条）。所以这里**必须复用 gate.load_map 的最长前缀语义**，不许自己另写一套匹配。

用法：mas_abl.py [基线facts.json]      默认读 CWD/facts.full.json
输入件需含 pkg_edge_list / pkg_module / packages（由 gate.py 采集）。
基线 = 当前 modules.map 减去 ROWS 里的 8 行改判；末行自检要求"八行全落"与基线件里的
实际归属逐包一致，不一致说明 map 或本表漂了，读数作废。
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gate  # 只用它的 load_map（最长前缀语义的唯一权威），不跑采集

# (动作, 包前缀, 基线目标模块或 None=无此行, 新目标模块)
ROWS = [
    ("mod", "mihomo.adapter", "mortis-ctl", "mutsumi-outbound"),
    ("mod", "mihomo.component.resource", "mortis-ctl", "mutsumi-core"),
    ("mod", "mihomo.component.profile", "mortis-ctl", "mutsumi-core"),
    ("mod", "mihomo.component.memory", "mortis-ctl", "mutsumi-base"),
    ("add", "mihomo.listener.auth", None, "mutsumi-core"),
    ("mod", "mihomo.ntp", "mutsumi-resolve", "mutsumi-core"),
    ("add", "mihomo.common.callback", None, "mutsumi-contract"),
    ("add", "mihomo.common.convert", None, "mortis-ctl"),
]


def resolve(pairs, pkg):
    for prefix, mod in pairs:          # load_map 已按前缀长度降序排好
        if pkg == prefix or pkg.startswith(prefix + "."):
            return mod
    return "UNMAPPED"


def cut(E, mod):
    """mas.py 同款 DP：给定模块划分，返回（跨模块包边总数，最小需切断/换向数）。"""
    mods = sorted(set(mod.values()))
    I = {m: i for i, m in enumerate(mods)}
    n = len(mods)
    w = [[0] * n for _ in range(n)]
    for a, b in E:
        ma, mb = mod[a], mod[b]
        if ma != mb:
            w[I[ma]][I[mb]] += 1
    tot = sum(sum(r) for r in w)
    best = [-1] * (1 << n)
    best[0] = 0
    for S in range(1 << n):
        if best[S] < 0:
            continue
        for m in range(n):
            if S >> m & 1:
                continue
            gain = sum(w[m][k] for k in range(n) if S >> k & 1)
            T = S | 1 << m
            if best[S] + gain > best[T]:
                best[T] = best[S] + gain
    return tot, tot - best[(1 << n) - 1]


def assign(pairs, names):
    return {p: resolve(pairs, p) for p in names}


def main():
    d = json.load(open(sys.argv[1] if len(sys.argv) > 1 else "facts.full.json"))
    E = [(a, b) for a, b, _ in d["pkg_edge_list"]]
    base_mod = dict(d["pkg_module"])
    names = sorted(base_mod)

    cur = gate.load_map(os.path.join(os.path.dirname(os.path.abspath(gate.__file__)),
                                     "modules.map"))
    # 基线 map = 现 map 里把 8 行的目标改回去 / 删掉新加的行
    pairs = []
    for prefix, mod in cur:
        hit = [r for r in ROWS if r[1] == prefix]
        if not hit:
            pairs.append((prefix, mod))
            continue
        act, _p, old, new = hit[0]
        if mod != new:
            sys.exit("FATAL：map 里 %s 的目标是 %s，与本表的新目标 %s 不符 ⇒ 表漂了，读数作废"
                     % (prefix, mod, new))
        if act == "mod":
            pairs.append((prefix, old))
    if not pairs:
        sys.exit("FATAL：还原出的基线 map 为空")
    base_pairs = sorted(pairs, key=lambda x: -len(x[0]))

    bmod = assign(base_pairs, names)
    drift = {p: (base_mod[p], bmod[p]) for p in names if base_mod[p] != bmod[p]}
    if drift:
        sys.exit("FATAL：基线 map 解析与 facts 件里的 pkg_module 不一致（%d 包，例 %s）"
                 "⇒ facts 件不是这份 map 采的，别拿本表归因" % (len(drift), list(drift.items())[:3]))
    tot0, c0 = cut(E, bmod)
    print("基线（8 行改判之前）：跨模块包边 %d，最小割 %d" % (tot0, c0))

    print("\n单行归因（各自独立，从同一基线出发）：")
    for act, prefix, old, new in ROWS:
        vp = [x for x in base_pairs if x[0] != prefix] + [(prefix, new)]
        vp.sort(key=lambda x: -len(x[0]))
        tot, c = cut(E, assign(vp, names))
        moved = [p for p in names if resolve(vp, p) != bmod[p]]
        print("   %-26s %-14s→%-15s 割 %+d（跨模块边 %+d）  实际挪动 %d 包：%s"
              % (prefix.replace("mihomo.", ""), old or "(无此行)", new, c - c0, tot - tot0,
                 len(moved), ",".join(x.replace("mihomo.", "") for x in moved)))

    tot, c = cut(E, assign(cur, names))
    print("\n八行合并落地（基线边集）：跨模块边 %d（%+d），最小割 %d（%+d）" % (tot, tot - tot0, c, c - c0))
    if len(sys.argv) > 2:
        # 现 map 的采集件：两件事要同时对上 —— 归属逐包一致（map 与本表未漂）、
        # 割数一致（基线边集与现树边集对本批改动不敏感，批 174/175 已实测零增删）。
        d2 = json.load(open(sys.argv[2]))
        full = assign(cur, sorted(d2["pkg_module"]))
        E2 = [(a, b) for a, b, _ in d2["pkg_edge_list"]]
        bad = [p for p in full if full[p] != d2["pkg_module"][p]]
        if bad:
            print("自检 FAIL：现 map 解析与现 map 采集件差 %d 包 %s" % (len(bad), bad[:5]))
            sys.exit(1)
        t2, c2 = cut(E2, full)
        print("自检 OK：现 map 解析 == 现 map 采集件（逐包）；按现树边集 跨模块边 %d、最小割 %d"
              % (t2, c2))
    print("⇒ 单行归因相加 ≠ 合并数：一条边可被两行同时消掉，挪包还会新增跨模块边，账以合并数为准。")


if __name__ == "__main__":
    main()
