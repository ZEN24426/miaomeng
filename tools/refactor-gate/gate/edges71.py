#!/usr/bin/env python3
"""#71 越界边的**逐条符号取证**：bound.py 给"哪两个包之间有越界、几行 import"，本件给
"这些 import 具体是哪几个文件、起了什么别名、数据面到底用了它的哪些符号、用了几次"。

为什么要单独一件（而不是手 grep）：
  * 工单的分组口径必须由脚本产（ISSUES:1588「归因件必须由脚本产」同族）；手数一次就冻结成
    下一个批次的假现值（坑 644/648①）。
  * "消一条边"的真实工量不是 import 行数，而是**符号站点数**——STEP3-cut-edges §二·补 就是这么
    把"14 行"改成"94 站点"的。本件把同一把尺落到 #71 的 30 条边上。

用法：
  edges71.py <facts.json> <bound.json> [--root REPO_ROOT] [--json OUT.json]
自校：
  1) facts 的 head 必须等于 bound.json 的 head（两份读数不同源 ⇒ 站点归因作废，坑 652）；
  2) 本件现扫的 import 行数必须与 bound.json 每条边的 import_lines **逐条相等**
     （不等 ⇒ 词法口径或包归属漂了，读数作废）；
  3) 每条边至少有一个站点落点（0 站点的边 = 尺子没牙，坑 638/489）。
"""
import collections
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lex_strip import strip_cj

RE_PKG = re.compile(r"^\s*package\s+([A-Za-z_][\w.]*)\s*$")
# 本仓三种写法：`import a.b.c`、`import a.b.c as X`、`import a.b.c.{Name1, Name2}`
RE_IMP = re.compile(
    r"^\s*import\s+((?:[\w_]+\.)*[\w_]+)"
    r"(?:\s+as\s+([\w_]+))?"
    r"(?:\s*\{([^}]*)\})?\s*$")


def main():
    args = sys.argv[1:]
    if not args:
        sys.exit("FATAL：要传 facts.json 与 bound.json")
    root = None
    if "--root" in args:
        i = args.index("--root")
        root = args[i + 1]
        del args[i:i + 2]
    jsonf = None
    if "--json" in args:
        i = args.index("--json")
        jsonf = args[i + 1]
        del args[i:i + 2]
    facts = json.load(open(args[0]))
    bound = json.load(open(args[1]))
    if facts.get("head") != bound.get("head"):
        sys.exit("FATAL：facts.head=%s ≠ bound.head=%s ⇒ 两份读数不同源（坑 652）"
                 % (facts.get("head"), bound.get("head")))
    root = root or os.getcwd()
    src = os.path.join(root, "src")
    files = []          # (rel, pkg, raw_lines, code_text)
    by_pkg = collections.defaultdict(list)
    for dirpath, _dn, fns in os.walk(src):
        for fn in sorted(fns):
            if not fn.endswith(".cj"):
                continue
            path = os.path.join(dirpath, fn)
            rel = os.path.relpath(path, root)
            text = open(path, encoding="utf-8").read()
            pkg = None
            for line in text.splitlines():
                m = RE_PKG.match(line)
                if m:
                    pkg = m.group(1)
                    break
            if pkg is None:
                pkg = "(no-package)"
            code, _rm = strip_cj(text)
            files.append((rel, pkg, text, code))
            by_pkg[pkg].append(rel)
    known = set(by_pkg)
    if len(files) != facts["files"]:
        sys.exit("FATAL：现扫 .cj %d 件 ≠ facts.files %d ⇒ root 传错或树漂了"
                 % (len(files), facts["files"]))

    def resolve(target):
        parts = target.split(".")
        for n in range(len(parts), 0, -1):
            cand = ".".join(parts[:n])
            if cand in known:
                return cand
        return None

    viol = {r["key"]: r for r in bound["rows"]}
    out_rows = []
    tot_sites = 0
    sym_tot = collections.Counter()          # (to_pkg, symbol) -> 站点数（数据面侧）
    for key, meta in sorted(viol.items(), key=lambda kv: (-kv[1]["import_lines"], kv[0])):
        a, b = meta["from"], meta["to"]
        hits = []          # (rel, lineno, raw, form, names, sites)
        for rel, pkg, raw, code in files:
            if pkg != a:
                continue
            raw_ls = raw.splitlines()
            code_ls = code.splitlines()
            for idx, line in enumerate(raw_ls):
                m = RE_IMP.match(line.strip())
                if not m:
                    continue
                tgt = resolve(m.group(1))
                if tgt != b:
                    continue
                alias, braces = m.group(2), m.group(3)
                form = "braced" if braces else ("alias" if alias else "bare")
                if braces:
                    names = [x.strip() for x in braces.split(",") if x.strip()]
                elif alias:
                    names = [alias]
                else:
                    names = [m.group(1).split(".")[-1]]
                # 站点：在**剥注释后**的文本里数（坑 647：注释里的 LC.Foo 不算工量）
                # 形状三类：`ALIAS.Sym`（限定点）、`@Name[...]`（注解，本仓 Tag 全靠它）、裸类型名
                #   （`OptVal<T>` / `JsonMapping` / `Name(`）——只数 `.`/`(` 会漏掉 @Tag[...] 这种
                #   最大宗的写法（首版实测：listener.inbound→common.json 17 行 import 却零站点）。
                sites, syms = 0, collections.Counter()
                for cidx, cl in enumerate(code_ls):
                    if cidx == idx:
                        continue          # import 行本身不计站点
                    for nm in names:
                        for mm in re.finditer(r"(?<![\w.])%s(?![\w])" % re.escape(nm), cl):
                            sites += 1
                            rest = cl[mm.end():]
                            if rest.startswith("."):
                                tail = re.match(r"\.([A-Za-z_]\w*)", rest)
                                syms["%s.%s" % (nm, tail.group(1) if tail else ".<非标识符>")] += 1
                            elif rest.startswith("<"):
                                syms["%s<>" % nm] += 1
                            elif rest.startswith("("):
                                syms["%s()" % nm] += 1
                            elif rest.startswith("["):
                                syms["%s[…]" % nm] += 1
                            else:
                                syms["%s(裸名)" % nm] += 1
                for s, c in syms.items():
                    sym_tot[(b, s)] += c
                hits.append({"file": rel, "line": idx + 1, "raw": line.strip(),
                             "written": m.group(1), "form": form,
                             "alias": alias or "", "names": names,
                             "sites": sites, "syms": dict(syms)})
        n_imp = len(hits)
        if n_imp != meta["import_lines"]:
            sys.exit("FATAL：%s 的 import 现扫 %d 行 ≠ bound.json %d 行 ⇒ 词法/归属漂了，读数作废"
                     % (key, n_imp, meta["import_lines"]))
        n_sites = sum(h["sites"] for h in hits)
        tot_sites += n_sites
        if n_sites == 0:
            sys.exit("FATAL：%s 有 %d 行 import 却零站点 ⇒ 尺子没牙（坑 638）" % (key, n_imp))
        top = collections.Counter()
        wk = collections.Counter()
        for h in hits:
            for s, c in h["syms"].items():
                top[s] += c
            wk[h["written"]] += 1
        out_rows.append({"key": key, "from": a, "to": b, "mod_from": meta["mod_from"],
                         "mod_to": meta["mod_to"], "import_lines": n_imp,
                         "files": len(hits), "sites": n_sites,
                         "written": dict(wk),
                         "top_syms": [x for x, _c in top.most_common(6)],
                         "hits": hits})
        print("%-2s %-34s -> %-22s %s→%s  import %d 行 / 文件 %d / 站点 %d"
              % ("", a.replace("mihomo.", ""), b.replace("mihomo.", ""),
                 meta["mod_from"], meta["mod_to"], n_imp, len(hits), n_sites))
        print("        写法：%s" % ", ".join("%s×%d" % (k.replace("mihomo.", ""), c)
                                          for k, c in wk.most_common(4)))
        for s, c in top.most_common(6):
            print("        %-34s ×%d" % (s, c))
    print("\n== 合计：越界 import %d 行、站点 %d 处（bound.json 现值 import_lines 合计 %d）"
          % (sum(r["import_lines"] for r in out_rows), tot_sites, bound["viol_lines"]))
    print("\n== 被引符号 TOP（数据面侧，按目标包分组）：")
    per = collections.defaultdict(list)
    for (b, s), c in sym_tot.items():
        per[b].append((s, c))
    for b, lst in sorted(per.items(), key=lambda kv: -sum(c for _s, c in kv[1])):
        lst.sort(key=lambda x: -x[1])
        print("   %-24s 站点合计 %d：%s"
              % (b.replace("mihomo.", ""), sum(c for _s, c in lst),
                 ", ".join("%s×%d" % (s, c) for s, c in lst[:8])))
    if jsonf:
        json.dump({"head": facts["head"], "viol_total": len(out_rows),
                   "import_lines": sum(r["import_lines"] for r in out_rows),
                   "sites_total": tot_sites,
                   "sym_by_target": {"%s|%s" % k: v for k, v in sym_tot.items()},
                   "rows": out_rows},
                  open(jsonf, "w"), ensure_ascii=False, indent=1)
        print("\n%s 已写" % jsonf)


if __name__ == "__main__":
    main()
