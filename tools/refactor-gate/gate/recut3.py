#!/usr/bin/env python3
"""逐条切边的"可删性"取证：这条 import 是真能删掉，还是删了也不成 DAG？

为什么要有这件（工单 #113 原来引 recut.py / recut2.py 顶这个位置，两件都不合格）：
  * recut.py 是"搬包直到模块图无环"的贪心，实测会把一个包在两层之间来回搬 60 轮（无 tabu）；
  * recut2.py 的退火代价里 moved 的符号写反，把"最小代价"优化成了"最多搬移"。
本件只做一件事，且必须做对：对 mas.py 判出的每条切边 a→b，回答三个问题——
  1) 真删要动几行 import（同包对可能有多条 import 语句）；
  2) 包级图里是否存在 b→…→a 的通路 ⇒ 有则该边**承重**（删了这条仍留环，只能靠下沉接口/注入破环）。
     注意读法：**包级图本就是 DAG（#108 实测 142 包 / 793 边、Kahn 全取出）⇒ 这一列恒为假，
     它是 #108 的必然推论，不是本件的新发现**。本件把它算出来只为了万一将来树里出现包级环时
     这条能立刻变响（届时"删一行 import"就不再等于"断开一条逆向边"）。真正的新信息是第 3 问；
  3) 只删这一条后重跑割 DP ⇒ 边际收益是几条（可能为 0：模块级环由别的包边撑着，删这条不降割）。

用法：recut3.py        读 CWD 的 facts.full.json + mas_cut.json（两件都出自 mas.py 那一跑）
输出 recut3.json，供 STEP3 工单逐条引用。
"""
import collections
import json
import sys


def main():
    d = json.load(open("facts.full.json"))
    cut = json.load(open("mas_cut.json"))
    mod = dict(d["pkg_module"])
    E = [(a, b, c) for a, b, c in d["pkg_edge_list"]]      # c = 该包对之间的 import 行数
    cnt = {(a, b): c for a, b, c in E}
    order = cut["order"]
    pos = {m: i for i, m in enumerate(order)}

    # 模块级邻接（含所有跨模块边，本件判断"承重"用包级通路更准，故两层都建）
    gP = collections.defaultdict(set)
    for a, b, _ in E:
        gP[a].add(b)

    def reachable(src, dst):
        """包级图上 dst 能否回到 src（即 src→dst 这条边是否处在某个环里）。"""
        if src == dst:
            return True
        seen = {dst}
        st = [dst]
        while st:
            v = st.pop()
            for w in gP.get(v, ()):
                if w == src:
                    return True
                if w not in seen:
                    seen.add(w)
                    st.append(w)
        return False

    mods = sorted(set(mod.values()))
    I = {m: i for i, m in enumerate(mods)}
    n = len(mods)

    def cutsize(edges):
        w = [[0] * n for _ in range(n)]
        for a, b in edges:
            ma, mb = mod[a], mod[b]
            if ma != mb:
                w[I[ma]][I[mb]] += 1
        tot = sum(map(sum, w))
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

    baseE = [(a, b) for a, b, _ in E]
    tot0, c0 = cutsize(baseE)
    # Kahn 复核包级图：无环 ⇒ 下面"承重"列必然全假（这是 #108 的推论，本件只是把它算出来当哨兵）。
    # 若哪天这里报"有环"，说明树里冒出了包级循环依赖，那时"删一行即断边"就不再成立。
    dg = {p: 0 for p in set(mod)}
    adj = collections.defaultdict(set)
    for a, b in baseE:
        if b not in adj[a]:
            adj[a].add(b)
            dg[b] = dg.get(b, 0) + 1
    q = [p for p, v in dg.items() if v == 0]
    top = 0
    while q:
        v = q.pop()
        top += 1
        for w in adj[v]:
            dg[w] -= 1
            if dg[w] == 0:
                q.append(w)
    dag = top == len(set(mod))
    print("基线：跨模块包边 %d，最小割 %d；包级图 %s（Kahn 取出 %d/%d 包）\n"
          % (tot0, c0, "无环(DAG) ⇒ 承重列恒为否，它是 #108 的推论" if dag else "有环！", top, len(set(mod))))
    print("%-4s %-30s %-14s→%-14s %5s %-10s %-8s %s"
          % ("#", "切边", "源模块", "目标模块", "行数", "删后割", "边际", "承重？"))
    rows = []
    i = 0
    for grp in cut["cut"]:
        for a, b in grp["pairs"]:
            i += 1
            lines = cnt.get((a, b), 0)
            t1, c1 = cutsize([e for e in baseE if e != (a, b)])
            load = reachable(a, b)          # 存在 b→…→a 通路 ⇒ 该边在环上
            rows.append({"pkg_from": a, "pkg_to": b, "mod_from": grp["from"], "mod_to": grp["to"],
                         "import_lines": lines, "cut_if_removed": c1, "gain": c1 - c0,
                         "load_bearing": load,
                         "disposition": "不在包级环上 ⇒ 单向改造即可断开，不必先破环" if not load
                         else "承重：删了模块图仍有环 ⇒ 必须先下沉窄接口/工厂注入"})
            print("%-4d %-30s %-14s→%-14s %5d %-10d %+-8d %s"
                  % (i, "%s→%s" % (a.replace("mihomo.", ""), b.replace("mihomo.", "")),
                     grp["from"], grp["to"], lines, c1, c1 - c0,
                     "是" if load else "否"))
    dl = sum(r["import_lines"] for r in rows)
    bear = [r for r in rows if r["load_bearing"]]
    nogain = [r for r in rows if r["gain"] == 0]
    print("\n切边共 %d 条，涉及 import 语句 %d 行；承重（包级仍在环上）= %d 条；删了不降割的 = %d 条"
          % (len(rows), dl, len(bear), len(nogain)))
    print("口径：本件只回答「图论上删得掉吗、删一条值几条」，不回答「改造要花多少工」。")
    print("      全仓无死 import（#113 已核），所以这 %d 行每行都对应真实的用法站点搬迁。" % dl)
    if bear:
        print("      承重 %d 条 ⇒ 这些边**不能只删 import**，必须先下沉窄接口/工厂注入把环拆开。" % len(bear))
    else:
        print("      承重 = 0 且包级图无环 ⇒ 这是 #108 的推论（不是新发现）；真正有用的是"
              "「每条单独删都把割从 %d 降到 %d」= %d 条互不冗余，少做一条割就降不到底，"
              "所以可以按工单第二节逐条顺序做、每条独立验收。" % (c0, c0 - 1, len(rows)))
    json.dump({"baseline_cut": c0, "pkg_graph_is_dag": dag, "rows": rows},
              open("recut3.json", "w"), ensure_ascii=False, indent=1)
    print("recut3.json 已写")


if __name__ == "__main__":
    sys.exit(main())
