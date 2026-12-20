#!/usr/bin/env python3
"""#71 的**逐符号搬家账**：把"某个符号从 schema 包挪去契约层"这一动作，换算成
两个数——**G1 能减几行几条边**、**R2 要涨几包对几条边**。scen71.py 算的是"整包改判/整符号搬"
的场景组合，本件算的是**汇率**（每个符号单独的性价比），因为处置只能逐符号做。

为什么必须逐符号（而不是按包一句话）：
  * edges71 实测：同一个越界包 `mihomo.common.json` 里，`Tag` 占 45 行、`JsonMapping` 占 4 行、
    `Marshal`/`Parse` 各 1 行——它们**该不该搬家是完全不同的问题**（Tag 是注解词汇，Marshal 是引擎本身）。
  * R2 的代价也逐符号不同：Tag 有 2 个控制面引入者（hub.route、config），而 `structure.OptVal`
    控制面**零引入**（实测）⇒ 同样是搬去契约层，OptVal 的 R2 汇率是 0。

用法：
  mv71.py <facts.json> <edges71.json> --root REPO [--json OUT]
自校：
  1) 两份读数的 head 必须同源（坑 652）；
  2) 逐符号"越界行"合计必须等于 edges71 的 import_lines 合计（= bound 的 93）——
     对不上说明 written 分解漏形或有重复计数（坑 648①）；
  3) 每个符号的控制面引入者数必须由**现树**扫出，不得由越界行推（越界表里没有控制面侧的账）。
"""
import collections
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lex_strip import strip_cj          # 与 edges71/bound/judge 同词法口径（坑 640/647）

CTL = {"mortis-ctl", "mutsumi-schema"}
CTL_MODULE_OF = "mortis-ctl"
RE_PKG = re.compile(r"^\s*package\s+([A-Za-z_][\w.]*)\s*$")
# 与 edges71.py 同一张 import 尺（裸引 / 别名 / 大括号三形），换形必须两边同改
RE_IMP = re.compile(
    r"^import\s+((?:[\w_]+\.)*[\w_]+)"
    r"(?:\s+as\s+([\w_]+))?"
    r"(?:\s*\{([^}]*)\})?\s*$")


def main():
    args = sys.argv[1:]
    if len(args) < 2 or "--root" not in args:
        sys.exit("FATAL：用法 mv71.py <facts.json> <edges71.json> --root REPO")
    root = args[args.index("--root") + 1]
    del args[args.index("--root"):args.index("--root") + 2]
    jsonf = None
    if "--json" in args:
        i = args.index("--json")
        jsonf = args[i + 1]
        del args[i:i + 2]
    facts = json.load(open(args[0]))
    e71 = json.load(open(args[1]))
    if facts.get("head") != e71.get("head"):
        sys.exit("FATAL：facts.head=%s ≠ edges71.head=%s（坑 652）" % (facts.get("head"), e71.get("head")))
    mod = dict(facts["pkg_module"])
    # 落点自证（坑 656）：本件**只读**，但读错树同样会出一张自洽的假账 ⇒ 先印 root 并断言 src 在盘
    print("[MV71] 落点 root=%s（只读）head=%s" % (root, facts["head"]))
    if not os.path.isdir(os.path.join(root, "src")):
        sys.exit("FATAL：%s 下没有 src ⇒ root 传错，本件拒绝出账" % root)
    # 控制面**包**集合 = mortis-ctl 模块下的包（不是 ctl_side 模块集合：mutsumi-schema 是"被越界的一方"）
    ctl_pkgs = {p for p, m in mod.items() if m == CTL_MODULE_OF}
    if not ctl_pkgs:
        sys.exit("FATAL：模块表里没有 %s 的包 ⇒ 包归属表读空，控制面引入者恒 0（坑 638）" % CTL_MODULE_OF)

    # 1a) 越界行按 written 分解（edges71 已把每条 hit 的 written 记在盘上）——必须先算，
    #     因为它定义本件的**单位集 WK**：下面的现树引入者扫描按 WK 逐单位归因。
    #     WK 取 written 路径而不是符号名：`mihomo.common.json` 与 `mihomo.common.json.Tag`
    #     是两个不同的处置单位（前者=整包引用/引擎 API，后者=注解词汇）。
    lines = collections.Counter()
    edges_touched = collections.defaultdict(set)
    for r in e71["rows"]:
        for w, c in r["written"].items():
            lines[w] += c
            edges_touched[w].add(r["key"])
    tot = sum(lines.values())
    if tot != e71["import_lines"]:
        sys.exit("FATAL：逐符号 import 行合计 %d ≠ edges71.import_lines %d ⇒ written 分解漏形/重计"
                 % (tot, e71["import_lines"]))
    WK = set(lines)
    pkgs = set(mod)
    for w in sorted(WK):
        if w not in pkgs and w.rsplit(".", 1)[0] not in pkgs:
            sys.exit("FATAL：单位 %s 既不是包也不是已知包的子符号 ⇒ pkg_module 与 edges71 不同源（坑 652）" % w)

    # 1) 现树扫：**按 import 行**归因到"被搬单位 W"（W 可以是符号，也可以是整包）。
    #    口径必须与 edges71.py / gate.py 同尺（坑 640），四条都是必需的：
    #      ① 先用 strip_cj 剥注释——块注释里的 import 行会混进账（坑 647）；
    #      ② 三种写法分开解：裸引 `import a.b.C`、别名 `import a.b as X`、大括号 `import a.b.{C, D}`；
    #      ③ **子包/子符号要点号回溯**：`import mihomo.listener.config.Tunnel` 在 facts 里归到
    #         `mihomo.listener.config` 这条包边（gate.py 的 resolve_import 是最长前缀）。首版按 written
    #         全等匹配 ⇒ listener.config 的 ctl 侧少算一行，与本件自己的 pkg_edge_list(4) 打架；
    #      ④ 单位的两种动作语义不同，本件按"该动作**实际要改写的行**"归因：
    #         整包改判 = 不需要改 import，代价按"解析到该包的 ctl 行"计；
    #         搬符号   = 必须改写引用该符号的行（裸引 + 大括号并列两种形）。
    #    ⇒ 同一行可同时落进"整包"与"包内符号"两个单位（整包动作确实要动它），**列不可相加**，
    #      本件在末行印重叠计量而不是假装互斥。
    pkgs = set(mod)

    def resolve(target):
        parts = target.split(".")
        for n in range(len(parts), 0, -1):
            cand = ".".join(parts[:n])
            if cand in pkgs:
                return cand
        return None

    def provides(path, alias, braces, W):
        """一行 import（written=path, alias, braces）是否因"对 W 做处置"而进入该动作的账。"""
        if W in pkgs:
            return resolve(path) == W
        wp, tail = W.rsplit(".", 1)
        if path == W:
            return True
        return path == wp and bool(braces) and tail in [x.strip() for x in braces.split(",")]

    ctl_lines = collections.defaultdict(collections.Counter)   # W -> {ctl 包: 行数}
    data_lines = collections.defaultdict(collections.Counter)  # W -> {数据面包: 行数}
    schema_lines = collections.defaultdict(collections.Counter)
    line_units = collections.Counter()                          # 行指纹 -> 命中单位数（重叠计量用）
    n_cj = 0
    for dp, _dn, fns in os.walk(os.path.join(root, "src")):
        for fn in sorted(fns):
            if not fn.endswith(".cj"):
                continue
            n_cj += 1
            p = os.path.join(dp, fn)
            raw = open(p, encoding="utf-8").read()
            pkg = None
            for line in raw.splitlines():
                m = RE_PKG.match(line)
                if m:
                    pkg = m.group(1)
                    break
            pkg = pkg or "(no-package)"
            code, _rm = strip_cj(raw)
            for lno, line in enumerate(code.splitlines()):
                m = RE_IMP.match(line.strip())
                if not m:
                    continue
                path, alias, braces = m.group(1), m.group(2), m.group(3)
                bucket = (ctl_lines if pkg in ctl_pkgs
                          else (schema_lines if mod.get(pkg) == "mutsumi-schema" else data_lines))
                hit = [W for W in sorted(WK) if provides(path, alias, braces, W)]
                if hit:
                    line_units[(os.path.relpath(p, root), lno)] = len(hit)
                for W in hit:
                    bucket[W][pkg] += 1
    if n_cj != facts["files"]:
        sys.exit("FATAL：现扫 .cj %d 件 ≠ facts.files %d ⇒ root 传错或树漂了" % (n_cj, facts["files"]))

        # 2) 逐单位出账：G1 收益（越界行 / 可消边）× R2 代价（该处置新增的 ctl→数据面包对与边权）
    multi = sorted(k for k, v in line_units.items() if v > 1)
    print("现扫 .cj %d 件；处置单位 %d 个（越界 import 行合计 %d == edges71 现值）"
          % (n_cj, len(WK), tot))
    print("重叠计量：同一行落进 ≥2 个单位的有 %d 行（整包动作确实含其符号动作 ⇒ **列不可相加**）"
          % len(multi))
    print("\n%-34s %5s %5s  %-14s %s"
          % ("处置单位（写入目标）", "越界行", "消边", "R2 代价", "引入者分布（行数）"))
    out = []
    for w, c in sorted(lines.items(), key=lambda kv: (-kv[1], kv[0])):
        src_pkg = w.rsplit(".", 1)[0] if w not in pkgs else w
        ctl_hit = dict(ctl_lines.get(w, {}))
        data_hit = dict(data_lines.get(w, {}))
        self_hit = dict(schema_lines.get(w, {}))
        r2_pairs, r2_w = len(ctl_hit), sum(ctl_hit.values())
        if not (ctl_hit or data_hit or self_hit):
            sys.exit("FATAL：%s 在越界表里记 %d 行，现树却扫出零引入者 ⇒ 两把尺打架（坑 653）" % (w, c))
        # 该单位处置后能消掉几条越界边：这条边的 import 行**全部**由该单位构成时才消
        gone = 0
        for k in edges_touched[w]:
            row = next(x for x in e71["rows"] if x["key"] == k)
            if sum(row["written"].values()) == row["written"].get(w, 0):
                gone += 1
        print("%-34s %5d %5d  %-14s %s"
              % (w, c, gone, "+%d对/+%d边" % (r2_pairs, r2_w),
                 "数据面 %d 包 %d 行 / ctl %d 包 %d 行 / schema 自身 %d 包 %d 行"
                 % (len(data_hit), sum(data_hit.values()), r2_pairs, r2_w,
                    len(self_hit), sum(self_hit.values()))))
        out.append({"written": w, "is_package": w in pkgs, "src_pkg": src_pkg,
                    "viol_lines": c, "edges_gone": gone,
                    "r2_new_pairs": r2_pairs, "r2_weight": r2_w,
                    "ctl_importers": sorted("%s×%d" % (k, v) for k, v in ctl_hit.items()),
                    "data_importers": sorted("%s×%d" % (k, v) for k, v in data_hit.items()),
                    "schema_self": sorted("%s×%d" % (k, v) for k, v in self_hit.items())})
    if jsonf:
        json.dump({"head": facts["head"], "viol_lines": tot, "overlapping_lines": len(multi),
                   "overlap_sample": ["%s:%d" % k for k in multi[:8]], "syms": out},
                  open(jsonf, "w"), ensure_ascii=False, indent=1)
        print("\n%s 已写" % jsonf)


if __name__ == "__main__":
    main()
