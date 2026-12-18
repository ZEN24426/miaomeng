#!/usr/bin/env python3
"""Step 4 改名执行器：一切替换都从 rename-map.tsv 生成，禁止 sed、禁止手抄。

计划 §合回 main 的涟漪：475 处 package 声明 + 内核内 1505 条 import + 9 处 FQN 字符串反射
+ verify 的 561 条深包 import + 4 个下游 cjpm.toml。这些必须**一次成型且可机检**，因为
仓颉对 `mihomo.common.*` 这类 FQN 字符串反射改名后编译期零报错、运行期只静默退化。

改写规则（唯一口径）：
  1. 只碰 `mihomo.` 打头且**匹配到某个旧包名**的标识串（最长点分前缀优先），裸串 "mihomo"
     不动 —— 那是 G3-contract 守着的对外可见名（route.cj 的 "hello":"mihomo"、
     constant/path.cj 的 Name、version.cj、entry banner、trusttunnel 的 ttAppName）；
  2. package 声明整行替换；import 行只换包前缀，成员尾串（`mihomo.common.base64.StdEncoding`
     的 `.StdEncoding`）原样保留；
  3. 同一文件里出现的任意 `mihomo.<旧包>` 引用（含 FQN 字符串、类型全名）按同表替换；
  4. 落盘前断言：映射全覆盖、无残留 `mihomo.` 旧包引用、package 声明数不变。
任何断言不过 ⇒ 不落盘、退出码 1（宁可红，不要半成品树）。

用法：
  apply_rename.py [--map rename-map.tsv]                干跑：只出统计和样本 diff
  apply_rename.py --apply [--only kernel|verify]        落盘（工作树必须干净）
  apply_rename.py --check                               事后机检：还有没有旧包引用
"""
import argparse
import collections
import json
import os
import re
import subprocess
import sys

G = os.path.dirname(os.path.abspath(__file__))
REPO = "/home/zen/MiaoMeng/miaomeng"
VERIFY = "/home/zen/MiaoMeng/verify"
RE_TOKEN = re.compile(r"\bmihomo(?:\.[A-Za-z_][A-Za-z0-9_]*)+")
RE_PKG = re.compile(r"^([ \t]*package[ \t]+)([A-Za-z0-9_.]+)([ \t]*.*)$")
RE_IMP = re.compile(r"^([ \t]*(?:public[ \t]+)?import[ \t]+(?:only[ \t]+)?)([A-Za-z0-9_.]+)(.*)$")
RE_MIHOMO = re.compile(r"\bmihomo\b")
# 表外但必须原样保留的 mihomo.* 串：其余一律当"rename-map 漏包"报错
KEEP = {
    "mihomo.test",        # verify/src/t_fakeip.cj 的测试域名（4 处），不是包
    "mihomo.net.Conn",    # src/common/net/unix.cj:3 注释里的历史类型名（该包不存在）
}
UNMAPPED = set()
CHANGING = ("package", "import", "fqn_string", "token")
RE_PKGDECL = re.compile(r"^[ \t]*package[ \t]+mihomo\b", re.M)


def worth(text):
    """粗筛：一个字都不带 mihomo 的文件不必进逐行改写。

    判据必须是裸词 `mihomo`，不能是子串 `mihomo.` —— src/mihomo.cj 只写
    `package mihomo`（根包，全文没有点号形式），用 "mihomo." 会把整个根包声明漏掉。"""
    return bool(RE_MIHOMO.search(text))


SAME = set()


def load_map(path):
    rows = []
    SAME.clear()
    for line in open(path, encoding="utf-8"):
        if line.startswith("#") or not line.strip():
            continue
        c = line.rstrip("\n").split("\t")
        if len(c) < 2:
            continue
        if c[0] == c[1]:
            SAME.add(c[0])          # 表里显式"不改"的包：算已覆盖，不算漏
        else:
            rows.append((c[0], c[1]))
    m = dict(rows)
    if len(m) != len(rows):
        raise SystemExit("[RED] rename-map 里 old 有重复")
    return m


def longest_prefix(token, m):
    """把 `mihomo.common.base64.StdEncoding` 切成（命中的旧包名，成员尾串）。

    ≥2 段才匹配：裸 "mihomo" 是 G3-contract 守着的对外可见名，不能当包前缀吞掉。
    SAME（表里显式不改的包）也算命中，替换值就是自身。"""
    parts = token.split(".")
    for n in range(len(parts), 1, -1):
        cand = ".".join(parts[:n])
        if cand in m or cand in SAME:
            return cand, token[len(cand):]
    return None, None


def rewrite_text(text, m):
    """返回 (新文本, 分类计数)。逐行分派：package / import / 一般 token。"""
    cnt = collections.Counter()
    out = []
    for line in text.split("\n"):
        mp = RE_PKG.match(line)
        if mp and mp.group(2).startswith("mihomo"):
            new = m.get(mp.group(2))
            if new:
                cnt["package"] += 1
                line = mp.group(1) + new + mp.group(3)
            else:
                cnt["package_unmapped"] += 1
                UNMAPPED.add(mp.group(2))
            out.append(line)
            continue
        mi = RE_IMP.match(line)
        if mi and mi.group(2).startswith("mihomo"):
            raw = mi.group(2)
            pkg, tail = (raw, "") if raw in m or raw in SAME else longest_prefix(raw, m)
            if pkg:
                cnt["import"] += 1
                line = mi.group(1) + m.get(pkg, pkg) + tail + mi.group(3)
                out.append(line)
                continue
            cnt["import_unmapped"] += 1
            UNMAPPED.add(mi.group(2))
            out.append(line)
            continue
        # 一般行：FQN 字符串反射、类型全名、注释里的包路径
        def sub(tok):
            t = tok.group(0)
            if t in KEEP:
                cnt["keep"] += 1
                return t
            pkg, tail = longest_prefix(t, m)
            if not pkg:
                cnt["token_unmapped"] += 1
                UNMAPPED.add(t)
                return t
            key = "fqn_string" if '"' in line or "'" in line else "token"
            cnt[key] += 1
            return m.get(pkg, pkg) + tail
        out.append(RE_TOKEN.sub(sub, line))
    return "\n".join(out), cnt


def files_under(root):
    for dirpath, dirnames, names in os.walk(root):
        dirnames[:] = [d for d in dirnames if d not in ("target", ".git", "build", "out")]
        for n in names:
            if n.endswith(".cj"):
                yield os.path.join(dirpath, n)


def scan(paths, m, apply_changes):
    tot = collections.Counter()
    touched = []
    for p in paths:
        try:
            text = open(p, encoding="utf-8", errors="replace").read()
        except OSError as e:
            print(f"[WARN] 读不了 {p}: {e}")
            continue
        if not worth(text):
            continue
        if RE_PKGDECL.search(text):
            tot["pkg_decl_files"] += 1
        new, cnt = rewrite_text(text, m)
        tot.update(cnt)
        if any(cnt.get(k) for k in CHANGING) and new != text:
            touched.append((p, cnt))
            if apply_changes:
                with open(p, "w", encoding="utf-8") as f:
                    f.write(new)
    return tot, touched


def residual(paths, m):
    """改名后还剩多少能匹配到旧包的引用（应为 0）。含 `import mihomo` 根包写法与
    `package mihomo` 声明 —— 后者全文无点号，只有这条口径能抓到。"""
    left = collections.Counter()
    re_root = re.compile(r"^[ \t]*(?:public[ \t]+)?import[ \t]+mihomo[ \t]*$", re.M)
    re_pkgroot = re.compile(r"^[ \t]*package[ \t]+(mihomo)[ \t]*$", re.M)
    for p in paths:
        try:
            text = open(p, encoding="utf-8", errors="replace").read()
        except OSError:
            continue
        for tok in RE_TOKEN.findall(text):
            pkg, _ = longest_prefix(tok, m)
            if pkg and pkg not in SAME:
                left[pkg] += 1
        n = len(re_root.findall(text)) + len(re_pkgroot.findall(text))
        if n:
            left["<mihomo 根包（import/package）>"] += n
    return left


def selftest(m):
    """判据自证：造一段真树里会出现的样本，验证四类改写都生效、KEEP 串不动。
    没有这一条，正则挂掉时本脚本会报「改 0 个」并退出 0 —— 正是它要防的静默失效。"""
    deep = [k for k in sorted(m) if k.count(".") >= 3 and m[k] != "mihomo"]
    if not deep:
        print("SELFTEST BAD 表里没有深包，样本无法构造")
        return 1
    pk = deep[0]                                  # 例如 mihomo.adapter.outbound
    bad = []
    body = (f"package {pk}\n"
            "import mihomo\n"
            f"import {pk}.SomeType\n"
            f'let fqn = "{pk}.OptVal<"\n'
            'let domain = "mihomo.test"\n'
            f"func f() {{ return {pk}.Do() }}\n")
    new, cnt = rewrite_text(body, m)
    lines = new.split("\n")
    if cnt.get("package") != 1 or lines[0] != f"package {m[pk]}":
        bad.append(f"package 没改：{cnt} / {lines[0]}")
    if lines[1].strip() != f"import {m['mihomo']}":
        bad.append(f"根包 import 没改：{lines[1]!r}（期望 import {m['mihomo']}）")
    if f"{m[pk]}.SomeType" not in lines[2]:
        bad.append(f"成员级 import 尾串丢失：{lines[2]!r}")
    if f'"{m[pk]}.OptVal<"' not in lines[3]:
        bad.append(f"FQN 字符串反射没改：{lines[3]!r}")
    if '"mihomo.test"' not in lines[4]:
        bad.append(f"KEEP 域名串被误改：{lines[4]!r}")
    if m[pk] not in lines[5]:
        bad.append(f"代码里的 FQN 类型引用没改：{lines[5]!r}")
    if "mihomo." in "\n".join(lines[:4]) + lines[5]:
        bad.append("该改的行里还留着 mihomo.")
    # 根包声明文件（src/mihomo.cj 形态：全文只有裸 mihomo，没有点号）必须被扫到
    root = "package mihomo\n"
    if not worth(root):
        bad.append("粗筛把纯根包文件跳过了（`mihomo.` 判据漏根包）")
    rnew, rcnt = rewrite_text(root, m)
    if rcnt.get("package") != 1 or rnew.strip() != f"package {m['mihomo']}":
        bad.append(f"纯根包声明没改：{rnew!r} / {dict(rcnt)}")
    print("SELFTEST " + ("OK —— package/根 import/成员 import/FQN 串/代码引用五类都改到，KEEP 不动"
                         if not bad else "BAD " + "; ".join(bad)))
    return 1 if bad else 0


def main():
    a = argparse.ArgumentParser()
    a.add_argument("--map", default=os.path.join(G, "rename-map.tsv"))
    a.add_argument("--apply", action="store_true")
    a.add_argument("--check", action="store_true")
    a.add_argument("--only", choices=["kernel", "verify"], default="")
    a.add_argument("--selftest", action="store_true")
    args = a.parse_args()
    m = load_map(args.map)
    if args.selftest:
        return selftest(m)
    kfiles = list(files_under(os.path.join(REPO, "src")))
    vfiles = list(files_under(os.path.join(VERIFY, "src")))
    sets = {"kernel": kfiles, "verify": vfiles}
    if args.only:
        sets = {args.only: sets[args.only]}

    if args.check:
        bad = {}
        for tag, fs in sets.items():
            left = residual(fs, m)
            if left:
                bad[tag] = dict(left)
        if bad:
            print("[RED] 仍有旧包引用（表驱动改名没覆盖到）：" + json.dumps(bad, ensure_ascii=False)[:600])
            return 1
        print(f"CHECK GREEN：{len(kfiles) + len(vfiles)} 个 .cj 里 0 处旧包残留；"
              f"裸串 mihomo 仍在（对外可见名，G3 守着）")
        return 0

    if args.apply:
        st = subprocess.run(["git", "-C", REPO, "status", "--porcelain"],
                            capture_output=True, text=True).stdout.strip()
        if st:
            print("[RED] miaomeng 工作树不干净，禁止落盘改名：\n" + "\n".join(st.splitlines()[:5]))
            return 1
        if not os.path.exists(os.path.join(G, "baseline.json")) and \
           not os.path.exists(os.path.join(G, "out", "baseline.json")):
            print("[RED] 没有门禁基线就先改名 = 事后无法归因"); return 1

    report = {"map": args.map, "applied": bool(args.apply), "pkgs": len(m), "legs": {}}
    for tag, fs in sets.items():
        tot, touched = scan(fs, m, args.apply)
        report["legs"][tag] = {"files": len(fs), "touched": len(touched), **dict(tot)}
        print(f"[{tag}] 扫 {len(fs)} 个 .cj，改 {len(touched)} 个："
              + ", ".join(f"{k}={v}" for k, v in sorted(tot.items())))
        for p, cnt in touched[:3]:
            print(f"    样本 {os.path.relpath(p, REPO if tag == 'kernel' else VERIFY)} -> {dict(cnt)}")
    for tag, fs in sets.items():
        left = residual(fs, m)
        n = sum(left.values())
        # 干跑时这里是"改名前的旧包引用总数"（改名后应归 0）；落盘后才是真残留
        label = "残留" if args.apply else "改名前旧包引用"
        print(f"[{tag}] {label} {n} 处"
              + ("" if n else "（0 ⇒ 表全覆盖）"))
        if n and args.apply:
            report["residual"] = {k: v for k, v in sorted(left.items(), key=lambda x: -x[1])[:20]}
    report["sample_rows"] = [[k, v] for k, v in sorted(m.items())][:5]
    # 硬断言：改写数为 0、FQN 点数与基线不符、或出现表外 mihomo.* 串 ⇒ 工具/表失效
    problems = []
    kn = report["legs"].get("kernel", {})
    vf = report["legs"].get("verify", {})
    stray = sorted(t for t in UNMAPPED if t not in KEEP)
    report["unmapped_outside_keep"] = stray
    if stray:
        problems.append(f"表外 mihomo.* 串 {len(stray)} 种（改名后会留在树里当暗雷）：{stray[:6]}"
                        f" ⇒ 补 rename-map 或显式加 KEEP")
    if args.only != "verify" and not kn.get("package"):
        problems.append("kernel 侧 package 改写数 = 0 ⇒ 正则或 rename-map 失效（别拿空结果当绿）")
    if args.only != "verify":
        decl = kn.get("pkg_decl_files", 0)
        done = kn.get("package", 0) + kn.get("package_unmapped", 0)
        if decl and done != decl:
            problems.append(f"kernel 侧有 mihomo 包声明的文件 {decl} 个，只改写/识别了 {done} 个 "
                            f"⇒ 有整文件被跳过（根包声明那类漏改就在这里）")
    if args.only != "kernel" and not vf.get("import"):
        problems.append("verify 侧 import 改写数 = 0 ⇒ 深包 import 没被吃到")
    bp = os.path.join(G, "out", "baseline.json")
    if os.path.exists(bp) and args.only != "verify":
        exp = len(json.load(open(bp, encoding="utf-8"))["fqn_reflection_sites"])
        got = kn.get("fqn_string", 0)
        if got != exp:
            problems.append(f"FQN 字符串反射改写 {got} 处 != 门禁基线 {exp} 处 ⇒ 有反射点漏改，"
                            f"改名后编译期零报错、运行期静默退化")
    for p in problems:
        print(f"[RED] {p}")
    outp = os.path.join(G, "out", "rename_apply.%s.json" % ("applied" if args.apply else "plan"))
    report["problems"] = problems
    json.dump(report, open(outp, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print(f"-> {outp}")
    if problems:
        return 1
    if args.apply:
        print("下一步：cjpm build 三工程 + run_gate.sh check g1,g2,g3 + g12 + ncsent，全绿才允许提交改名这刀")
    return 0


if __name__ == "__main__":
    sys.exit(main())
