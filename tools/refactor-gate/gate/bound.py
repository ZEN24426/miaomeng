#!/usr/bin/env python3
"""G1 越界边（数据面 → 控制面/schema）的逐条归因：#71 的证据件，也是改判 modules.map 后的"判据副作用"盘查。

为什么要有这件：
  * `gate.py` 只给 `boundary_violations` 这个字符串清单（34 条），既不分组也不带 import 行数，
    照着它没法派单；而 #71 的"34 条分四组"当初是手数的，换了 map 就没人知道变成几条。
  * 更要紧的是：**改 modules.map 会改变 G1 的判据本身**。越界与否取决于包属哪个模块，
    所以归属改判之后，`judge.py` 拿旧 map 的 baseline.json 一比就可能报出"新增越界"——
    那不是代码退步，是尺子变了。这类账必须单独算清楚再重定基线，否则要么假红、
    要么为了过闸偷偷重定基线把真退步也一起抹掉（坑 466/499 同族）。

用法：
  bound.py [facts.json]                    列现图（默认 CWD/facts.full.json）
  bound.py --against old_facts.json        两份 facts（同边集、不同 map）做越界增减归因
自校：本件重算的越界集必须与 facts 件里的 `boundary_violations` 逐条一致，
      不一致说明 ctl 侧定义（gate.CTL_SIDE）或 map 与采集时漂了 ⇒ 读数作废。
"""
import collections
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gate  # CTL_SIDE 的唯一权威，别在这儿再抄一份 {"mortis-ctl","mutsumi-schema"}


def compute(d):
    mod = dict(d["pkg_module"])
    cnt = {}
    for a, b, c in d["pkg_edge_list"]:
        cnt[(a, b)] = c
    viol = {}
    for (a, b), c in cnt.items():
        if mod[a] not in gate.CTL_SIDE and mod[b] in gate.CTL_SIDE:
            viol["%s -> %s" % (a, b)] = {"from": a, "to": b, "mod_from": mod[a],
                                         "mod_to": mod[b], "import_lines": c}
    return viol, mod, cnt


def main():
    args, against = sys.argv[1:], None
    if "--against" in args:
        i = args.index("--against")
        if i + 1 >= len(args):
            sys.exit("FATAL：--against 后面要跟一份 facts 件")
        against = args.pop(i + 1)
        args.pop(i)
    cur = json.load(open(args[0] if args else "facts.full.json"))
    viol, mod, _ = compute(cur)
    filed = set(cur.get("boundary_violations", []))
    if set(viol) != filed:
        sys.exit("FATAL：本件重算 %d 条，与 facts 件的 boundary_violations(%d) 不一致；"
                 "差集 %s ⇒ map/CTL_SIDE 与采集时漂了，读数作废"
                 % (len(viol), len(filed), sorted(set(viol) ^ filed)[:4]))
    print("越界边（数据面/非 ctl 侧 → mortis-ctl|mutsumi-schema）= %d 条，"
          "涉及 import 语句 %d 行" % (len(viol), sum(v["import_lines"] for v in viol.values())))

    by_tgt = collections.Counter()
    by_srcmod = collections.Counter()
    by_srccnt = collections.Counter()
    for k, v in viol.items():
        by_tgt[v["to"]] += 1
        by_srcmod[v["mod_from"]] += 1
        by_srccnt[v["from"]] += 1
    print("\n被引的控制面/schema 包（拆这些就能一次消掉一批）：")
    for p, c in by_tgt.most_common():
        print("   %-40s %d" % (p.replace("mihomo.", ""), c))
    print("按源模块：%s" % dict(by_srcmod.most_common()))
    print("按源包（前 10）：%s" % [(p.replace("mihomo.", ""), c) for p, c in by_srccnt.most_common(10)])

    out = {"head": cur.get("head"), "packages": cur.get("packages"),
           "viol_total": len(viol), "viol_lines": sum(v["import_lines"] for v in viol.values()),
           "by_target_pkg": dict(by_tgt.most_common()), "by_source_module": dict(by_srcmod.most_common()),
           "rows": [dict(v, key=k) for k, v in sorted(viol.items())]}

    if against:
        old = json.load(open(against))
        oviol, omod, _ = compute(old)
        same_pairs = ({(a, b) for a, b, _ in old["pkg_edge_list"]}
                      == {(a, b) for a, b, _ in cur["pkg_edge_list"]})
        same_lines = [tuple(x) for x in old["pkg_edge_list"]] == [tuple(x) for x in cur["pkg_edge_list"]]
        new = sorted(set(viol) - set(oviol))
        gone = sorted(set(oviol) - set(viol))
        print("\n== 与另一份 facts 对比（越界增减归因）==")
        print("   旧 %d 条 → 新 %d 条（净 %+d）；包点对%s、逐边行数%s"
              % (len(oviol), len(viol), len(viol) - len(oviol),
                 "一致" if same_pairs else "不一致", "一致" if same_lines else "不一致"))
        if not same_pairs:
            print("   注意：包点对不同 ⇒ 有代码级增删边，增减里混了改动，不是纯 map 效应")
        elif not same_lines:
            print("   包点对相同、只是若干边的 import 行数变了（本批代码改动的正常现象）"
                  "⇒ 下面的增减可当作纯 map 效应读")
        print("   新增 %d 条：" % len(new))
        for k in new:
            v = viol[k]
            print("      + %-52s 归属 %s→%s（改判前 %s→%s）"
                  % (k, v["mod_from"], v["mod_to"], omod[v["from"]], omod[v["to"]]))
        print("   消除 %d 条：" % len(gone))
        for k in gone:
            v = oviol[k]
            print("      - %-52s 改判前 %s→%s" % (k, omod[v["from"]], omod[v["to"]]))
        out["diff"] = {"against_head": old.get("head"), "against_total": len(oviol),
                       "added": new, "removed": gone,
                       "pkg_pairs_identical": same_pairs, "edge_lines_identical": same_lines}
        if new:
            print("\n⇒ 判据副作用：judge.py 拿旧 baseline.json 一比会把这 %d 条报成\"新增越界\"（尺子变了，"
                  "不是代码退步）。要重定 baseline，且重定前必须像这样逐条写清理由。" % len(new))

    json.dump(out, open("bound.json", "w"), ensure_ascii=False, indent=1)
    print("\nbound.json 已写")


if __name__ == "__main__":
    main()
