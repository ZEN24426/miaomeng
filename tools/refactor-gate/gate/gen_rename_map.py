#!/usr/bin/env python3
"""生成 cjtmp/gate/rename-map.tsv —— Step 4 改名的唯一真相。

规矩（不靠 sed、不靠手抄）：
  1. 包归属来自 `modules.map`（最长点分前缀匹配），本脚本只负责把归属变成新包名；
  2. 新包名 = 模块根名 + 「旧包去掉 mihomo. 与模块别名段后的尾巴」；
  3. 尾巴被剥空时落到模块根名（如 mihomo.adapter.outbound -> mutsumi.outbound）；
  4. 三条 override 处理语义重叠的包（见 OVERRIDES 注释），除此之外全部机械生成；
  5. 出表前断言：包全覆盖（条数随树变，批 178 收盘态 142 个）、新名两两不同（可逆映射）、
     verify 深包 import 涉及的包全部在表内（批 178 收盘态实测 594 条 / 103 个包，#112 早先
     认的「127」是成员级切分前的原始串口径）—— 任何一条不成立就退出码 1，禁止留半成品表进 Step 4。
     表头会打印实测数，别拿注释里的数当尺子（坑 528 同族：读数须来自本次运行）。

用法：gen_rename_map.py [--root /home/zen/MiaoMeng/miaomeng] [--verify /home/zen/MiaoMeng/verify]
"""
import argparse
import collections
import os
import re
import sys

G = os.path.dirname(os.path.abspath(__file__))

# 模块 -> 新包根名
ROOTS = {
    "mutsumi-base": "mutsumi.base",
    "mutsumi-log": "mutsumi.log",
    "mutsumi-schema": "mutsumi.schema",
    "mutsumi-contract": "mutsumi.contract",
    "mutsumi-proto": "mutsumi.proto",
    "mutsumi-outbound": "mutsumi.outbound",
    "mutsumi-inbound": "mutsumi.inbound",
    "mutsumi-resolve": "mutsumi.resolve",
    "mutsumi-geo": "mutsumi.geo",
    "mutsumi-core": "mutsumi",
    "mortis-ctl": "mortis.ctl",
}
# 模块 -> 尾巴里要剥掉的别名段（旧命名层的冗余前缀）
ALIASES = {
    "mutsumi-base": ["common"],
    "mutsumi-schema": ["common"],
    "mutsumi-log": ["log"],
    "mutsumi-proto": ["transport"],
    "mutsumi-outbound": ["adapter"],
    "mutsumi-inbound": ["listener"],
    "mutsumi-resolve": ["component", "common"],
    "mutsumi-geo": ["component"],
    "mutsumi-contract": [],
    "mutsumi-core": [],
    "mortis-ctl": [],
}
# 机械规则会起同一个新名的两处，显式定名并说明理由（其余 140 条全是机械生成）
OVERRIDES = {
    # mihomo.adapter.inbound 是入站适配层契约（ListenConfig/auth/socket/ipfilter），
    # mihomo.listener.inbound 是 18 个入站的实现体 —— 都剥成 mutsumi.inbound 会撞车。
    "mihomo.adapter.inbound": "mutsumi.inbound.api",
    "mihomo.listener.inbound": "mutsumi.inbound.impl",
    # #122 复算时新撞出的一条（不是笔误，是 map 改判的连带成本）：批 173 把 `mihomo.adapter`
    # 从 mortis-ctl 改判进 mutsumi-outbound 之后，机械规则里
    # `len(tail)==1 and tail[0]==leaf`（"与模块同名的子包即模块主包"）这条特例让
    # mihomo.adapter（出站 Proxy 抽象 + ParseProxy 工厂，2 文件）与
    # mihomo.adapter.outbound（23 个协议实现体）**同时**剥成 mutsumi.outbound。
    # 定名：实现体占模块根名（文件数与语义都是主体），抽象/工厂取 .api —— 与 mutsumi.inbound.api
    # 同形，机检时"api = 契约层"只有一种读法。
    "mihomo.adapter": "mutsumi.outbound.api",
}
RE_PKG = re.compile(r"^package\s+([A-Za-z0-9_.]+)\s*$")
RE_IMPORT = re.compile(r"^\s*(?:public\s+)?import\s+(?:only\s+)?([A-Za-z0-9_.]+)")


def load_map(path):
    """modules.map -> [(前缀, 模块)]，按前缀长度降序保证最长匹配。"""
    out = []
    for line in open(path, encoding="utf-8"):
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        mod, _, pref = line.partition("\t")
        if pref:
            out.append((pref.strip(), mod.strip()))
    return sorted(out, key=lambda x: -len(x[0]))


def walk_packages(root):
    """旧包名 -> 声明它的 .cj 文件数；顺带收集包名拼写不一致的文件。"""
    files = collections.Counter()
    odd = []
    for dirpath, dirnames, names in os.walk(os.path.join(root, "src")):
        dirnames[:] = [d for d in dirnames if d not in ("target", ".git", "build")]
        for n in names:
            if not n.endswith(".cj"):
                continue
            p = os.path.join(dirpath, n)
            try:
                with open(p, encoding="utf-8", errors="replace") as f:
                    body = f.read()
            except OSError:
                continue
            pkgs = {RE_PKG.match(l).group(1) for l in body.splitlines() if RE_PKG.match(l)}
            if len(pkgs) != 1:
                odd.append((p, sorted(pkgs)))
            for pk in pkgs:
                files[pk] += 1
    return files, odd


def verify_refs(path, pkgs):
    """verify 侧深包 import：旧包名 -> 引用次数（Step 4 要按本表机械重写这些行）。

    仓颉允许 `import mihomo.common.base64.StdEncoding`，所以要先按最长包前缀把
    import 串切成「包名 + 成员路径」，否则会把成员名当成子包统计出来。"""
    raw = collections.Counter()
    for dirpath, dirnames, names in os.walk(path):
        dirnames[:] = [d for d in dirnames if d not in ("target", ".git", "build")]
        for n in names:
            if not n.endswith(".cj"):
                continue
            try:
                with open(os.path.join(dirpath, n), encoding="utf-8", errors="replace") as f:
                    for line in f:
                        m = RE_IMPORT.match(line)
                        if m and m.group(1).startswith("mihomo"):
                            raw[m.group(1)] += 1
            except OSError:
                continue
    refs, orphan = collections.Counter(), collections.Counter()
    for imp, n in raw.items():
        hit = max((p for p in pkgs if imp == p or imp.startswith(p + ".")), key=len, default=None)
        if hit is None:
            orphan[imp] += n
        else:
            refs[hit] += n
    return refs, orphan, raw


def module_of(pkg, mapping):
    best = None
    for pref, mod in mapping:          # 已按长度降序
        if pkg == pref or pkg.startswith(pref + "."):
            best = (pref, mod)
            break
    return best


def new_name(pkg, mod):
    """新名 = 模块根名 + 旧包去掉 mihomo. 后开头连续的别名段。

    剥空即该模块的主包（落根名）；只剥开头连续的别名段，中段同名不动，
    这样 mihomo.common.json（schema）与 mihomo.common（base）不会互相污染。"""
    if pkg in OVERRIDES:
        return OVERRIDES[pkg], "override"
    if pkg == "mihomo":
        return ROOTS[mod], "root"
    tail = [s for s in pkg[len("mihomo."):].split(".") if s]
    aliases = ALIASES.get(mod, [])
    while tail and tail[0] in aliases:
        tail = tail[1:]
    leaf = ROOTS[mod].rsplit(".", 1)[-1]
    if len(tail) == 1 and tail[0] == leaf:      # mihomo.adapter.outbound -> mutsumi.outbound
        tail = []
    return ".".join([ROOTS[mod]] + tail), ("root" if not tail else "prefix")


def main():
    a = argparse.ArgumentParser()
    a.add_argument("--root", default="/home/zen/MiaoMeng/miaomeng")
    a.add_argument("--verify", default="/home/zen/MiaoMeng/verify")
    a.add_argument("--out", default=os.path.join(G, "rename-map.tsv"))
    args = a.parse_args()

    mapping = load_map(os.path.join(G, "modules.map"))
    decl, odd = walk_packages(args.root)
    refs, orphan, raw = verify_refs(args.verify, set(decl))
    rows, problems, seen = [], [], {}
    for pkg in sorted(decl):
        hit = module_of(pkg, mapping)
        if not hit:
            problems.append(f"未归属：{pkg}")
            continue
        nm, rule = new_name(pkg, hit[1])
        rows.append({"old": pkg, "new": nm, "module": hit[1], "files": decl[pkg],
                     "verify_refs": refs.get(pkg, 0), "rule": rule})
        if nm in seen:
            problems.append(f"新名撞车：{pkg} 与 {seen[nm]} 都想叫 {nm}")
        seen[nm] = pkg

    if orphan:
        problems.append(f"verify 有 {len(orphan)} 条 import 落不到任何已知包："
                        f"{[k for k in orphan][:6]}")
    vpkgs = set(refs)
    print(f"verify 深包 import：{sum(raw.values())} 条 / {len(vpkgs)} 个包"
          f"（成员级切分后；原始串 {len(raw)} 种）")

    with open(args.out, "w", encoding="utf-8") as f:
        f.write("# rename-map.tsv —— Step 4 改名的唯一真相（生成物，勿手改；改规则请动 gen_rename_map.py + modules.map）\n")
        f.write("# 列: old_pkg\tnew_pkg\tmodule\tfiles_declaring\tverify_import_refs\trule\n")
        for r in rows:
            f.write(f"{r['old']}\t{r['new']}\t{r['module']}\t{r['files']}\t{r['verify_refs']}\t{r['rule']}\n")

    by_mod = collections.Counter(r["module"] for r in rows)
    v_in = sum(1 for r in rows if r["verify_refs"] > 0)
    v_lines = sum(refs.values())
    print(f"包 {len(rows)}/{len(decl)} 条，新名唯一 {len(seen)} 个，"
          f"verify 深包 {len(vpkgs)} 个（命中表内 {v_in} 个，共 {v_lines} 条 import）")
    print("模块分布：" + ", ".join(f"{k}={v}" for k, v in sorted(by_mod.items())))
    if odd:
        print(f"[WARN] {len(odd)} 个文件的 package 声明数 != 1（同文件多包/缺包）：{odd[:3]}")
    for p in problems:
        print(f"[RED] {p}")
    if problems:
        return 1
    print(f"-> {args.out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
