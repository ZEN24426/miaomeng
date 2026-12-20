#!/usr/bin/env python3
"""#71 处置**选项对照器**：把"某个包换个模块归属"或"某个符号搬去契约层"这两种处置，
在**同一把尺**下算出四个后果——G1 越界条数/行数、模块最小割、红线② R2 反向边增减、
以及"这条处置是消依赖还是挪依赖"。

为什么必须有这么一件（而不是照语义拍脑袋）：
  * 改判 modules.map 会同时动 **三条判据**（G1 越界、割、R2 反向边）。历史上"归属改判"翻过两次车：
    #122 要靠业主裁决、§一 的 8 行要 mas_abl 逐行实测。
  * 更要紧的是：**把 schema 包并进数据面模块，G1 立刻变绿，但控制面对它的引用会转成
    "控制面伸进数据面"（R2 新增即红）**。只看 G1 的选项表会把红线②的账遮掉（坑 489 的反面：
    判据自己没牙不算完，还得看它把红推给了谁）。

用法：
  scen71.py <facts.json> <edges71.json> [--root REPO]
自校：基线场景必须复现 bound.json 的 30 条 / 93 行（复现不了 ⇒ 本件与 bound.py 口径漂了，读数作废）。
"""
import collections
import json
import re
import os
import sys

CTL = {"mortis-ctl", "mutsumi-schema"}
# 搬符号后的落地包名（本批只在 scenarios 里虚拟，真正搬之前先跑 gen_rename_map 的漂移盘查）
NEWPKG = {"mihomo.common.json.Tag": "mihomo.common.tag",
          "mihomo.common.structure.OptVal": "mihomo.common.optval"}
RE_PKG = re.compile(r"^\s*package\s+([A-Za-z_][\w.]*)\s*$")
RE_LINE = re.compile(r"^\s*import\s+((?:[\w_]+\.)*[\w_]+)")


def importers(root, sym):
    """现树里**任何**引到 sym（精确限定名）的包 -> **引入文件的个数**（=该包边的 import 行数）。
    数据面、控制面、schema 自身都算，这样新包的入边才是全量的（只数越界那 30 条会低估割）。
    返回**计数**而不是集合：judge.py 的 R2 有两条尺（新增包对、`pkg_edges` 边权上升），
    只回集合会让本件对边权的预测恒等于包对数——批 191 副本实测边权 19→22（+3）而包对 +2，
    差的那一“边”正是 hub.route 的两个文件（首版本件把每条新包边记 1，预测不了这条）。"""
    out = collections.Counter()
    for dp, _dn, fns in os.walk(os.path.join(root, "src")):
        for fn in sorted(fns):
            if not fn.endswith(".cj"):
                continue
            pkg = None
            for line in open(os.path.join(dp, fn), encoding="utf-8"):
                if pkg is None:
                    m = RE_PKG.match(line)
                    if m:
                        pkg = m.group(1)
                        continue
                m = RE_LINE.match(line)
                if m and m.group(1) == sym:
                    out[pkg or "(no-package)"] += 1
                    break
    return out


def cut_of(mod, edges):
    """mas.py 的同一把尺：模块层序 DP，返回必须切断/换向的最少包边数。"""
    mods = sorted(set(mod.values()))
    I = {m: i for i, m in enumerate(mods)}
    n = len(mods)
    w = [[0] * n for _ in range(n)]
    for a, b in edges:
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
    return tot - best[(1 << n) - 1]


def metrics(mod, cnt):
    viol = {}
    for (a, b), c in cnt.items():
        if mod[a] not in CTL and mod[b] in CTL:
            viol[(a, b)] = c
    ctl_reach = collections.defaultdict(lambda: {"pairs": set(), "w": 0})   # 目标模块 -> {包对集合, 边权}
    for (a, b), c in cnt.items():
        if mod[a] == "mortis-ctl" and mod[b] not in CTL:
            rec = ctl_reach[mod[b]]
            rec["pairs"].add((a, b))
            rec["w"] += c
    return viol, ctl_reach


def apply_sym(cnt, rows, moved):
    """把 moved 符号（如 mihomo.common.json.Tag）从原包里"搬"到 dest 模块的新包：
    该包对的 import 行数按 edges71 的 written 分解扣减，扣到 0 就消边。"""
    cnt = dict(cnt)
    for r in rows:
        a, b = r["from"], r["to"]
        drop = sum(c for t, c in r["written"].items() if t == moved or t == moved + "." )
        if not drop:
            continue
        left = cnt.get((a, b), 0) - drop
        if left <= 0:
            cnt.pop((a, b), None)
        else:
            cnt[(a, b)] = left
    return cnt


def main():
    args = sys.argv[1:]
    root = None
    if "--root" in args:
        i = args.index("--root")
        root = args[i + 1]
        del args[i:i + 2]
    facts = json.load(open(args[0]))
    e71 = json.load(open(args[1]))
    if facts.get("head") != e71.get("head"):
        sys.exit("FATAL：facts.head=%s ≠ edges71.head=%s（坑 652）" % (facts.get("head"), e71.get("head")))
    base_mod = dict(facts["pkg_module"])
    base_cnt = {(a, b): c for a, b, c in facts["pkg_edge_list"]}
    rows = e71["rows"]

    # ---- 场景表：dest=None 表示只搬符号不改判；overrides={pkg: 新模块} ----
    SCEN = [
        ("S0 基线（现账）", {}, None, None),
        ("S1 Tag 搬去 contract", {}, "mihomo.common.json.Tag", "mutsumi-contract"),
        ("S2 OptVal 搬去 contract", {}, "mihomo.common.structure.OptVal", "mutsumi-contract"),
        ("S3 listener.config 改判 inbound", {"mihomo.listener.config": "mutsumi-inbound"}, None, None),
        ("S4 listener.config 改判 contract", {"mihomo.listener.config": "mutsumi-contract"}, None, None),
        ("S5 S1 + S4", {"mihomo.listener.config": "mutsumi-contract"}, "mihomo.common.json.Tag", "mutsumi-contract"),
        ("S6 S1 + S4 + OptVal", {"mihomo.listener.config": "mutsumi-contract"}, "BOTH", "mutsumi-contract"),
        ("S7 schema 整体归 contract", {"mihomo.common.json": "mutsumi-contract",
                                     "mihomo.common.structure": "mutsumi-contract",
                                     "mihomo.common.yaml": "mutsumi-contract",
                                     "mihomo.listener.config": "mutsumi-contract"}, None, None),
    ]
    base_viol, base_reach = metrics(base_mod, base_cnt)
    if len(base_viol) != 30 or sum(base_viol.values()) != 93:
        sys.exit("FATAL：本件基线复现出 %d 条 / %d 行，与 bound.json 的 30/93 不符 ⇒ 口径漂了"
                 % (len(base_viol), sum(base_viol.values())))
    base_cut = cut_of(base_mod, base_cnt)
    base_pairs = sum(len(v["pairs"]) for v in base_reach.values())
    base_w = sum(v["w"] for v in base_reach.values())
    print("基线：G1 越界 %d 条 / %d 行；模块最小割 %d；R2 ctl→数据面包对 %d / 边权 %d（%s）"
          % (len(base_viol), sum(base_viol.values()), base_cut, base_pairs, base_w,
             {m.split("-", 1)[1]: "%d对/%d边" % (len(v["pairs"]), v["w"])
              for m, v in sorted(base_reach.items())}))
    print("\n%-34s %6s %6s %6s  %s"
          % ("场景", "越界条", "越界行", "割", "R2 ctl→数据面（新增包对 / 边权增减）"))
    out = []
    for name, overrides, moved, dest in SCEN:
        mod = dict(base_mod)
        if overrides:
            for k, v in overrides.items():
                if k in mod:
                    if v:
                        mod[k] = v
                else:
                    sys.exit("FATAL：%s 不在 pkg_module（拼错包名 ⇒ 场景静默失效，坑 638）" % k)
        cnt = base_cnt
        if moved:
            syms = ["mihomo.common.json.Tag", "mihomo.common.structure.OptVal"] if moved == "BOTH" else [moved]
            if not root:
                sys.exit("FATAL：搬符号场景要 --root（新包的引入边必须由现树算，不能凭空记 0）")
            for sym in syms:
                cnt = apply_sym(cnt, rows, sym)
                npk = NEWPKG[sym]
                imp = importers(root, sym)
                if not imp:
                    sys.exit("FATAL：%s 现扫零引入者 ⇒ 探针没落点（坑 638）" % sym)
                mod[npk] = dest
                for p in imp:
                    if p != sym.rsplit(".", 1)[0]:
                        cnt[(p, npk)] = imp[p]     # 边权 = 该包的引入文件数（与 judge 的 pkg_edges 同口径）
        viol, reach = metrics(mod, cnt)
        cut = cut_of(mod, cnt)
        newp = gonep = dw = 0
        det = []
        for m, rec in sorted(reach.items()):
            b = base_reach.get(m, {"pairs": set(), "w": 0})
            d1 = len(rec["pairs"] - b["pairs"])
            d2 = len(b["pairs"] - rec["pairs"])
            newp += d1
            gonep += d2
            dw += rec["w"] - b["w"]
            if d1 or d2 or rec["w"] != b["w"]:
                det.append("%s +%d对/-%d对/边%+d"
                           % (m.replace("mutsumi-", ""), d1, d2, rec["w"] - b["w"]))
        print("%-34s %6d %6d %6s  %d对/%d边 (+%d对/边%+d)%s"
              % (name, len(viol), sum(viol.values()), "%d(%+d)" % (cut, cut - base_cut),
                 sum(len(v["pairs"]) for v in reach.values()),
                 sum(v["w"] for v in reach.values()), newp, dw,
                 ("  " + ", ".join(det)) if det else ""))
        out.append({"name": name, "viol": len(viol), "viol_lines": sum(viol.values()),
                    "cut": cut, "ctl_pairs": sum(len(v["pairs"]) for v in reach.values()),
                    "ctl_weight": sum(v["w"] for v in reach.values()),
                    "ctl_new_pairs": newp, "ctl_gone_pairs": gonep, "ctl_weight_delta": dw,
                    "detail": det,
                    "targets": sorted({b for (_a, b) in viol})})
    json.dump({"head": facts["head"], "base": {"viol": len(base_viol), "lines": sum(base_viol.values()),
                                             "cut": base_cut, "ctl_pairs": base_pairs,
                                             "ctl_weight": base_w}, "scen": out},
              open(os.path.join(os.path.dirname(args[1]) or ".", "scen71.json"), "w"),
              ensure_ascii=False, indent=1)
    print("\nscen71.json 已写")


if __name__ == "__main__":
    main()
