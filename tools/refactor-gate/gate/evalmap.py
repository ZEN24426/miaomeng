#!/usr/bin/env python3
"""把 mapsearch 给的"割更小"候选逐条过一遍语义闸——裁决用，不是拿来改 map 的清单生成器。

为什么要有这件（mapsearch.py 的 docstring 里承诺过"候选要人工裁决"，但没给可机检的判据）：
  * 割数单看会挑出**假便宜**：把 `mihomo.listener.config` 划进 `mutsumi-inbound`，
    那 16 条 `→ listener.config` 越界边立刻变成同模块边 —— 数好看，但那是"把配置件划进
    实现层"，债务一分没还，只是尺子挪了位置（坑 549 同族）。
  * 另一半假便宜是**腾空一层**：把 `dns` / `component.geodata` 全搬进 core，resolve/geo 两层
    名存实亡，规范里的分层意图（解析层、地理层可独立替换）就没了。
  ⇒ 所以本件对每个候选同时报：割、跨模块包边、G1 越界边，外加三个红旗
    （腾空层 / 靠"被引包搬家"消越界 / 跨模块边反而变多）。

口径：
  * 割函数直接 import mapsearch.cut（同一份 DP，别在这儿再写一遍，坑 547）；
  * 越界判定 import bound.compute（CTL_SIDE 的唯一权威在 gate.py，见坑 549）；
  * 起跑自检：按 facts 件的 pkg_module 解析出的（割, 越界）必须与现值件一致，否则 FATAL。

用法：
  evalmap.py [facts.json]                     只跑自检并列出候选文件 mapsearch.json 里前若干条
  evalmap.py [facts.json] "pkg→mod" "…"      手工指定一条候选（可多段）单独评
  evalmap.py [facts.json] --top 6             评 mapsearch.json 的前 6 条
输出 evalmap.json。
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bound
import gate
import mapsearch

MODULE_FLOOR = 1          # 一个模块至少要留几个包（低于即"腾空一层"）
SAME_MOD_FLAG = 3         # 靠"把被引包搬过来"消掉几条越界就该警觉（listener.config 实测 16）


def solo_scan(E, base, mods, p):
    """单把 p 一个包移走、逐个目标层算割：区分"割真的指向这一层"和"割谁都行"。
    跳过跨 CTL_SIDE 的目标（那是换尺子，与不换尺子的读数不可比）。"""
    out = {}
    for m in mods:
        if m == base[p] or ((base[p] in gate.CTL_SIDE) != (m in gate.CTL_SIDE)):
            continue
        out[m] = mapsearch.cut(E, dict(base, **{p: m}), mods)[1]
    return out


def evaluate(E, base, mods, mods_pkgs, moves):
    trial = dict(base)
    for p, m in moves:
        if m not in mods:
            sys.exit("FATAL：候选里的模块名 %r 不在现模块集合（%s）" % (m, mods))
        trial[p] = m
    _, c0 = mapsearch.cut(E, base, mods)
    tot, c = mapsearch.cut(E, trial, mods)
    solo = {}
    for p, m in moves:
        s = solo_scan(E, base, mods, p)
        lo = min(s.values())
        solo[p] = {"cut": s.get(m), "best": lo, "ties": sorted(k for k in s if s[k] == lo),
                   "gain_alone": c0 - s.get(m, c0)}
    viol, _, _ = bound.compute({"pkg_module": trial, "pkg_edge_list": [(a, b, 1) for a, b in E]})
    bviol, _, _ = bound.compute({"pkg_module": base, "pkg_edge_list": [(a, b, 1) for a, b in E]})
    moved_targets = {m for _, m in moves}
    moved_pkgs = {p for p, _ in moves}
    # 越界边消失的两类机制，必须分开数（混在一起就会把"挪尺子"读成"还债"）：
    #   A 尺子搬家：被引包 b 被搬出 ctl 侧 ⇒ 所有 a→b 不再算越界，与 a 属哪层无关；
    #   B 同模块化：b 被搬进 a 所在模块 ⇒ 只有那一对消掉，别的引用方仍算越界。
    by_side_exit = [k for k in set(bviol) - set(viol)
                    if bviol[k]["to"] in moved_pkgs
                    and bviol[k]["mod_to"] in gate.CTL_SIDE and trial[bviol[k]["to"]] not in gate.CTL_SIDE]
    by_target = [k for k in set(bviol) - set(viol)
                 if bviol[k]["to"] in moved_pkgs and trial[bviol[k]["to"]] == trial[bviol[k]["from"]]
                 and k not in by_side_exit]
    counts = {m: sum(1 for p, q in trial.items() if q == m) for m in mods}
    emptied = [m for m in mods if counts[m] < MODULE_FLOOR and sum(1 for q in base.values() if q == m) >= MODULE_FLOOR]
    return {"moves": ["%s→%s" % (p, m) for p, m in moves], "cut": c, "cross": tot,
            "viol": len(viol), "pkg_moved": len(moved_pkgs), "solo": solo,
            "solo_zero": sorted(p for p in solo if solo[p]["gain_alone"] <= 0),
            "ambiguous": sorted(p for p in solo if len(solo[p]["ties"]) > 1),
            "viol_gone_by_target_move": len(by_target) + len(by_side_exit),
            "viol_gone_by_side_exit": len(by_side_exit), "viol_gone_by_coaxis": len(by_target),
            "emptied": emptied,
            "red": (len(emptied) > 0) or (len(by_target) >= SAME_MOD_FLAG)}


def main():
    args = sys.argv[1:]
    top = 0
    if "--top" in args:
        i = args.index("--top")
        top = int(args[i + 1])
        args.pop(i + 1)
        args.pop(i)
    fp = args[0] if args else "facts.full.json"
    manual = [(seg.split("→", 1)[0].strip(), seg.split("→", 1)[1].strip())
              for seg in args[1:]]
    for seg in args[1:]:
        if "→" not in seg:
            sys.exit("FATAL：候选写法应为 \"pkg→module\"，收到 %r" % seg)

    d = json.load(open(fp))
    E = [(a, b) for a, b, _ in d["pkg_edge_list"]]
    base = dict(d["pkg_module"])
    mods = sorted(set(base.values()))
    mods_pkgs = {m: [p for p, q in base.items() if q == m] for m in mods}

    # 自检：现 map 的读数必须与件内值一致（割、越界两条都验，任一漂了就作废）
    tot0, c0 = mapsearch.cut(E, base, mods)
    v0, _, _ = bound.compute(d)
    filed = set(d.get("boundary_violations", []))
    if c0 != d.get("min_cut", c0) or set(v0) != filed:
        sys.exit("FATAL：自检未过（本件割=%d 越界=%d，件内割=%s 越界=%d）⇒ facts 与 map/CTL_SIDE 漂了"
                 % (c0, len(v0), d.get("min_cut"), len(filed)))
    print("自检通过：现 map 下 跨模块包边 %d、最小割 %d、G1 越界 %d 条（与 facts 件逐条一致）"
          % (tot0, c0, len(v0)))
    print("模块规模：%s\n" % {m.replace("mutsumi-", "").replace("mortis-", ""): len(v)
                          for m, v in sorted(mods_pkgs.items(), key=lambda x: -len(x[1]))})

    cands = []
    if manual:
        cands = [manual]
    else:
        ms = json.load(open("mapsearch.json"))
        cands = []
        for r in ms["better"][:top or 10**9]:
            cands.append([tuple(x.split("→", 1)) for x in r["moves"]])
        print("读 mapsearch.json：候选 %d 条（基线 割 %d / 越界 %d）" % (len(cands), ms["baseline_cut"], len(v0)))

    print("%-6s %-58s %5s %8s %6s %-14s %-22s %s"
          % ("割", "候选（只改 map，不动代码）", "跨边Δ", "越界", "越界Δ", "腾空层",
             "单移各自能减几割", "红旗"))
    rows = []
    for moves in cands:
        r = evaluate(E, base, mods, mods_pkgs, moves)
        flags = []
        if r["emptied"]:
            flags.append("腾空 %s" % ",".join(r["emptied"]))
        if r["viol_gone_by_target_move"] >= SAME_MOD_FLAG:
            flags.append("消越界 %d 条里 %d 条是%s"
                         % (r["viol_gone_by_target_move"], r["viol_gone_by_side_exit"],
                            "挪尺子(被引包离开 ctl 侧)" if r["viol_gone_by_side_exit"] else "同模块化"))
        if r["cross"] > tot0:
            flags.append("跨模块边 +%d" % (r["cross"] - tot0))
        if r["solo_zero"]:
            flags.append("单移不减割：%s（只在叠加中起作用）"
                         % ",".join(x.replace("mihomo.", "").replace("mutsumi-", "")
                                    for x in [p for p in r["solo_zero"]]))
        amb = [p for p in r["ambiguous"]]
        if amb:
            flags.append("归属歧义：%s（%d 个层并列最小）"
                         % (",".join(p.replace("mihomo.", "") for p in amb[:2]),
                            max(len(r["solo"][p]["ties"]) for p in amb)))
        rows.append(dict(r, flags=flags))
        print("%-6d %-58s %+5d %8d %+6d %-14s %-22s %s"
              % (r["cut"], "  ".join(x.replace("mihomo.", "") for x in r["moves"]),
                 r["cross"] - tot0, r["viol"], r["viol"] - len(v0),
                 ",".join(r["emptied"])[:14] or "-",
                 " ".join("%s:%+d" % (p.replace("mihomo.", "").replace("mihomo.component.", "c/"),
                                       r["solo"][p]["gain_alone"]) for p, _ in moves)[:22] or "-",
                 "；".join(flags) or "无"))
    clean = [r for r in rows if not r["flags"]]
    print("\n候选 %d 条：无红旗 %d 条、有红旗 %d 条。"
          % (len(rows), len(clean), len(rows) - len(clean)))
    print("⇒ 判据：**割小不等于归属对**。有红旗的候选必须先回答「消掉的越界边是不是靠把被引包划进引用方」")
    print("   与「resolve/geo 这几层还在不在」，再谈要不要采纳；本件不替人做这个决定。")
    print("   「单移Δ=0」与「归属歧义」两列是**判据盲区**：割数只说明组合有效，不指出该放哪一层，")
    print("   也不说明每一行各自还债了多少——那要拿该包的出边集合单独证（工单 §六 逐条给了）。")
    json.dump({"baseline": {"cut": c0, "cross": tot0, "viol": len(v0)},
               "module_sizes": mods_pkgs, "rows": rows},
              open("evalmap.json", "w"), ensure_ascii=False, indent=1)
    print("evalmap.json 已写")


if __name__ == "__main__":
    main()
