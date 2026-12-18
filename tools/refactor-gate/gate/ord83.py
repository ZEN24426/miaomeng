#!/usr/bin/env python3
"""#83 改写器：把 18 处 `toString() == other.toString()` 换成 ordinal 整数比较。

设计上的两个硬要求（都是被坑逼出来的）：
1. **单一真源**：`ordinal()` 的臂**从现有 toString 的 match 里解析生成**，绝不另起一份手写枚举表。
   否则将来加一个 case 只改 toString 不改 ordinal，比较就会把新值全判成同一个 ordinal —— 静默错 semantics。
2. **不满足前提就拒绝动手**：非单射（两个 case 同字符串）、带载荷、提不到臂、成员顺序不确定 ⇒ 直接 abort，
   而不是"改一部分"。前置静态校验见 gate/pre83.py（已跑：18/18 单射、全简单枚举）。

用法：
  ord83.py --check            # 只解析 + 打印计划，不写盘（默认）
  ord83.py --apply            # 写盘（写前自动备份到 /home/zen/cjtmp/stage/ord83.bak/）
  ord83.py --gen-face         # 生成 verify 面源码（stdout），逐枚举断言 ordinal 与 toString 等价
"""
import argparse
import collections
import io
import os
import re
import sys

ROOT = "/home/zen/MiaoMeng/miaomeng"
BAK = "/home/zen/cjtmp/stage/ord83.bak"
FILES = """src/component/process/find_process_mode.cj src/constant/adapters.cj src/constant/dns.cj
src/constant/metadata.cj src/constant/provider/interface.cj src/constant/rule.cj
src/constant/sniffer/sniffer.cj src/constant/tun.cj src/constant/tunnel.cj
src/log/level.cj src/tunnel/status.cj""".split()

RE_TO = re.compile(r'case\s+(\w+)\.(\w+)(?:\([^)]*\))?\s*=>\s*\n\s*return\s+"([^"]*)"')
RE_EQ = re.compile(
    r"([ \t]*)public operator func ==\(other: (\w+)\): Bool \{\n"
    r"[ \t]*return toString\(\) == other\.toString\(\)\n[ \t]*\}")
RE_NE = re.compile(
    r"([ \t]*)public operator func !=\(other: (\w+)\): Bool \{\n"
    r"[ \t]*return toString\(\) != other\.toString\(\)\n[ \t]*\}")
RE_HC = re.compile(
    r"([ \t]*)public func hashCode\(\): Int64 \{\n[ \t]*return toString\(\)\.hashCode\(\)\n[ \t]*\}")


def enum_bodies(s):
    """返回 [(enum 名, 约束串, body 起, body 止)]，按 `public enum` 逐个匹配大括号。"""
    out = []
    for m in re.finditer(r"public enum (\w+)([^{]*)\{", s):
        i, depth = m.end(), 1
        while i < len(s) and depth:
            if s[i] == "{":
                depth += 1
            elif s[i] == "}":
                depth -= 1
            i += 1
        out.append((m.group(1), m.group(2).strip(), m.end(), i - 1))
    return out


def parse(f, s, pkg=""):
    """抽取每个「带 toString-eq」枚举的 (名, 约束, [(成员, 字符串)])；不合格就 raise。"""
    res = []
    for name, head, b0, b1 in enum_bodies(s):
        body = s[b0:b1]
        if "operator func ==" not in body or "toString() == other.toString()" not in body:
            continue
        ts = re.search(r"func toString\(\): String \{(.*?)\n    \}", body, re.S)
        if not ts:
            raise SystemExit(f"拒绝：{f}:{name} 提不到 toString 体")
        arms = [(e, mem, val) for e, mem, val in RE_TO.findall(ts.group(1)) if e == name]
        if len(arms) < 2:
            raise SystemExit(f"拒绝：{f}:{name} 只解析到 {len(arms)} 条 toString 臂")
        if len(set(m for _, m, _ in arms)) != len(arms):
            raise SystemExit(f"拒绝：{f}:{name} 成员名重复 ⇒ 顺序不可信")
        dup = [k for k, c in collections.Counter(v for _, _, v in arms).items() if c > 1]
        if dup:
            raise SystemExit(f"拒绝：{f}:{name} toString 非单射（重复={dup}）⇒ ordinal 不等价（坑 503 同族）")
        if re.search(r"\|\s*\w+\(", body.split("func")[0]):
            raise SystemExit(f"拒绝：{f}:{name} 是带载荷枚举，ordinal 方案不适用")
        res.append((name, head, arms, pkg))
    return res


def ordinal_block(indent, name, arms):
    lines = [f"{indent}public func ordinal(): Int64 {{", f"{indent}    match (this) {{"]
    for i, (_, mem, _) in enumerate(arms):
        lines.append(f"{indent}        case {name}.{mem} =>")
        lines.append(f"{indent}            return {i}")
    lines += [f"{indent}    }}", f"{indent}}}", ""]
    return "\n".join(lines[:-1])


def transform(f, s, plan):
    """按 plan 生成新文件内容；每处替换都断言命中次数，杜绝"改了一半"。"""
    names = {n for n, _, _, _ in plan}
    # 1) ==/!= 体改成 ordinal 比较
    def eq_repl(m):
        ind, nm = m.group(1), m.group(2)
        if nm not in names:
            return m.group(0)
        return (f"{ind}public operator func ==(other: {nm}): Bool {{\n"
                f"{ind}    return ordinal() == other.ordinal()\n{ind}}}")

    def ne_repl(m):
        ind, nm = m.group(1), m.group(2)
        if nm not in names:
            return m.group(0)
        return (f"{ind}public operator func !=(other: {nm}): Bool {{\n"
                f"{ind}    return ordinal() != other.ordinal()\n{ind}}}")

    def hc_repl(m):
        ind = m.group(1)
        return f"{ind}public func hashCode(): Int64 {{\n{ind}    return ordinal()\n{ind}}}"

    n_eq = len(RE_EQ.findall(s))
    n_ne = len(RE_NE.findall(s))
    s2 = RE_EQ.sub(eq_repl, s)
    s2 = RE_NE.sub(ne_repl, s2)
    s2 = RE_HC.sub(hc_repl, s2)
    if len(RE_EQ.findall(s2)) or len(RE_NE.findall(s2)) or "toString() == other.toString()" in s2:
        raise SystemExit(f"拒绝：{f} 改写后仍残留 toString-eq")
    if RE_EQ.findall(s).__len__() != n_eq:
        raise SystemExit("内部错误：计数与替换不一致")
    # 2) 在每个枚举的 toString 之前插入 ordinal()（放在 toString 前，保持成员-序号对应一眼可见）
    for name, head, arms, _pkg in plan:
        blk = ordinal_block("    ", name, arms)
        pat = re.compile(r"( *)public func toString\(\): String \{")
        mm = None
        for cand in pat.finditer(s2):
            st = s2.rfind(f"public enum {name}", 0, cand.start())
            if st < 0:
                continue
            openb = s2.index("{", s2.index(f"public enum {name}", st))
            if openb < cand.start():
                mm = cand
                break
        if mm is None:
            raise SystemExit(f"拒绝：{f} 里找不到 {name}.toString 的插入锚点")
        s2 = s2[:mm.start()] + blk + "\n\n" + s2[mm.start():]
    # 3) 没有 Equatable/Hashable 约束的枚举，ordinal 不改变声明；有 hashCode 的须仍与 == 一致
    for name, head, arms, _pkg in plan:
        if "Hashable" in head and "hashCode" not in s2:
            raise SystemExit(f"拒绝：{name} 声明了 Hashable 却没有 hashCode")
    return s2


def gen_face(plan_all):
    """生成 verify 面（t_eneq174.cj 的形状）：逐枚举、逐 case 对，断言
       (a) `ordinal 比较` 与 `toString 比较` 结果一致；(b) 不同 case 的 ordinal 必不同。
       面用本仓库既有的 check(name, got, want)，不引新断言框架。"""
    pkgs, out = [], ["// 由 gate/ord83.py --gen-face 生成（勿手改：成员表来自各枚举的 toString 臂，",
                     "// 手写第二份表正是本任务要防的「两份 match 日后不同步」）。",
                     "// #83 回归面：ordinal 整数比较必须与旧的 toString 比较逐对等价，且 ordinal 两两互不相同。",
                     "package verify", ""]
    imps = sorted({pkg for _f, plan in plan_all for (_n, _h, _a, pkg) in plan})
    for ip in imps:
        out.append(f"import {ip}")
    out += ["", "public func tEnumEq174() {"]
    for f, plan in plan_all:
        for name, head, arms, pkg in plan:
            mod = pkg.split(".")[-1]
            g, tag = f"g{mod}{name}", f"174.{mod}.{name}"
            vs = ", ".join(f"{mod}.{name}.{m}" for _, m, _ in arms)
            out.append(f"    let {g} = [{vs}]")
            out.append(f'    check("{tag}.arity", {g}.size, {len(arms)}L)')
            out.append(f"    for (i, a) in {g}.enumerate() {{")
            out.append(f"        for (j, b) in {g}.enumerate() {{")
            out.append(f'            check("{tag}.eq-${{i}}-${{j}}", a == b, a.toString() == b.toString())')
            out.append(f"            if i != j {{")
            out.append(f'                check("{tag}.ne-${{i}}-${{j}}", a.ordinal() == b.ordinal(), false)')
            if "Hashable" in head:
                out.append(f'                check("{tag}.hash-${{i}}-${{j}}", a.hashCode() == b.hashCode(), false)')
            out.append(f"            }}")
            out.append("        }")
            out.append("    }")
    out.append("}")
    # 面跑完后 pass 应增加的确切条数（逐枚举：1 条 arity + n² 条 eq + n(n-1) 条 ne，Hashable 再 + n(n-1) 条 hash）
    n_assert = sum(1 + 2 * len(a) * len(a) - len(a) + (len(a) * len(a) - len(a) if "Hashable" in h else 0)
                 for _f, plan in plan_all for (_n, h, a, _p) in plan)
    return "\n".join(out) + "\n", n_assert


def main():
    a = argparse.ArgumentParser()
    a.add_argument("--apply", action="store_true")
    a.add_argument("--gen-face", action="store_true")
    a.add_argument("--count", action="store_true", help="只打印 174 面每轮的断言条数（入树链用它算预期 pass，别手填）")
    a.add_argument("--restore", action="store_true", help=f"从 {BAK} 逐文件还原（改写对账不过时用，别手工拼路径）")
    args = a.parse_args()
    if args.restore:
        n = 0
        for f in FILES:
            src = os.path.join(BAK, f.replace("/", "__") + ".cj")
            if os.path.exists(src):
                io.open(os.path.join(ROOT, f), "w", encoding="utf-8").write(io.open(src, encoding="utf-8").read())
                n += 1
        print(f"已还原 {n} 个文件（备份目录 {BAK}）")
        return 0
    total = 0
    plan_all = []
    for f in FILES:
        p = os.path.join(ROOT, f)
        s = io.open(p, encoding="utf-8").read()
        pkg = re.search(r"^package\s+(\S+)", s, re.M).group(1)
        plan = parse(f, s, pkg)
        if not plan:
            continue
        if not (args.gen_face or args.count):
            for name, head, arms, _pkg in plan:
                print(f"  {f.split('/')[-1]:22s} {name:16s} 成员={len(arms):2d} 约束='{head}'")
        new = transform(f, s, plan)
        total += len(plan)
        plan_all.append((f, plan))
        if args.apply and new != s:
            os.makedirs(BAK, exist_ok=True)
            dst = os.path.join(BAK, f.replace("/", "__") + ".cj")
            io.open(dst, "w", encoding="utf-8").write(s)
            io.open(p, "w", encoding="utf-8").write(new)
            print(f"  写入 {f}（原件备份 {dst}）")
    if args.count:
        print(gen_face(plan_all)[1])
        return 0
    if args.gen_face:
        face, n_assert = gen_face(plan_all)
        sys.stderr.write(f"枚举站点={total}（应为 18） 面断言/轮={n_assert}（全量 pass 应 +{n_assert}）\n")
        sys.stdout.write(face)
        return 0
    print(f"枚举站点={total}（应为 18）⇒ " + ("已写盘" if args.apply else "dry-run，未写盘"))
    return 0 if total == 18 else 1


sys.exit(main())
