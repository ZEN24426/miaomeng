#!/usr/bin/env python3
# jlint.py（批 196 立，挂账 #214 的静态半）——判定行「三账同数」的秒级干跑尺。
#
# 为什么需要它（不是又一件装饰）：链件的判定行有三处必须同长的东西——
#   JTMPL 的 %s 位数、SPECS 槽位表长度、DJ 样板词元长度。批 194/195 的实测事故是这三处
#   在**改写判定行**时各改各的：58 项名表配 61 槽模板（死于 S2A）、66 槽配 13 段。
#   链件自己虽有开局往返自校，但那条腿排在守卫④与一堆重建之后 ⇒ 坏在几十分钟后才炸。
#   本尺只做**不跑被测件**的静态三账，秒级，用来在 fork/改锚后立刻验收。
#
# 不做什么：不执行目标脚本（执行有副作用与重建），不做跨脚本一致性（那是 close19x 的活）。
# 用法：jlint.py <链件.sh> [...]；任何一条不成立即非零退出，且消息里带实测值（坑 655/648②）。
import re
import sys

TYPES = set("dhcpkgs")


def grab_array(src, name):
    """抽 NAME=( ... ) 的数组体（支持行末续行与多行），返回词元表；找不到返回 None。"""
    m = re.search(r'^\s*' + re.escape(name) + r'=\(', src, re.M)
    if not m:
        return None
    i = m.end() - 1
    depth = 0
    while i < len(src):
        c = src[i]
        if c == "(":
            depth += 1
        elif c == ")":
            depth -= 1
            if depth == 0:
                break
        i += 1
    else:
        return None
    body = src[m.end():i]
    body = re.sub(r"\\\n", " ", body)          # 续行
    body = re.sub(r"\$\([^)]*\)", " TOKEN ", body)   # 数组里的命令替换不是常量词元
    body = re.sub(r'"([^"\n]*)"', r"\1", body)  # 去引号，词元数不变
    return [t for t in body.split() if t]


def shell_words(s):
    """把一段 shell 词表切成顶层词：引号内、$(…) 内、${…} 内的空格不切分（坑 711 的尺
    必须按"实参个数"计，粗 scale 的 body.split() 会把 "a b" 拆成两词而 $(f x) 拆成三词）。
    引号不匹配或括号不平衡时返回 None——宁可说读不到，不许记成某个数（坑 646）。"""
    out, cur, i, depth, q = [], "", 0, 0, None
    while i < len(s):
        c = s[i]
        if q:
            cur += c
            if c == "\\" and q == '"' and i + 1 < len(s):
                cur += s[i + 1]
                i += 2
                continue
            if c == q:
                q = None
            i += 1
            continue
        if c in "\"'":
            q = c
            cur += c
            i += 1
            continue
        if c == "\\" and i + 1 < len(s):
            cur += c + s[i + 1]
            i += 2
            continue
        if c in "([{":
            depth += 1
        elif c in ")]}":
            depth -= 1
            if depth < 0:
                return None
        if c.isspace() and depth == 0:
            if cur:
                out.append(cur)
                cur = ""
            i += 1
            continue
        cur += c
        i += 1
    if q or depth:
        return None
    if cur:
        out.append(cur)
    return out


def array_body(src, name):
    """抽 NAME=( … ) 的数组体原文（平衡括号扫描，跳注释与字符串）；找不到返回 None。"""
    m = re.search(r"^\s*" + re.escape(name) + r"=\(", src, re.M)
    if not m:
        return None
    i, depth, q = m.end() - 1, 0, None
    while i < len(src):
        c = src[i]
        if q:
            if c == "\\" and q == '"':
                i += 2
                continue
            if c == q:
                q = None
            i += 1
            continue
        if c in "\"'":
            q = c
        elif c == "(":
            depth += 1
        elif c == ")":
            depth -= 1
            if depth == 0:
                return src[m.end():i]
        elif c == "#" and (i == 0 or src[i - 1] in " \t\n"):
            j = src.find("\n", i)
            i = len(src) - 1 if j < 0 else j
        i += 1
    return None


def callsite(src):
    """找判定行的**调用位**：JLINE=$(jbuild …) 或 JLINE=$(printf "$JTMPL" …)，含行末续行。
    返回 (行号, 实参表, 形态说明)；没有则 (None, None, 原因)。"""
    lines = src.splitlines()
    start = None
    pat = re.compile(r'^\s*(?:local\s+)?JLINE=\$\(\s*(?:jbuild|printf\s+"?\$JTMPL"?)\b')
    for i, l in enumerate(lines):
        if pat.match(l):
            start = i
            break
    if start is None:
        return None, None, "盘上没有 ^JLINE=$(jbuild …) 也没有 JLINE=$(printf \"$JTMPL\" …)"
    buf = ""
    i = start
    while i < len(lines):
        l = lines[i]
        buf += (" " if buf else "") + l
        if not l.rstrip().endswith("\\"):
            break
        buf = re.sub(r"\\\s*$", "", buf)
        i += 1
        if i - start > 40:
            return start + 1, None, f"调用行续行超 40 行未闭合（{start + 1} 起）⇒ 本尺不猜"
    m = re.search(r'JLINE=\$\(\s*(?:jbuild|printf\s+"?\$JTMPL"?)\b', buf)
    body = buf[m.end():]
    depth, q, end = 1, None, None
    j = 0
    while j < len(body):
        c = body[j]
        if q:
            if c == "\\" and q == '"':
                j += 2
                continue
            if c == q:
                q = None
            j += 1
            continue
        if c in "\"'":
            q = c
        elif c in "([{":
            depth += 1
        elif c in ")]}":
            depth -= 1
            if depth == 0:
                end = j
                break
        j += 1
    if end is None:
        return start + 1, None, f"调用位 括号未平衡闭合（起 {start + 1} 行、到 {i + 1} 行）⇒ 本尺不猜"
    if q:
        return start + 1, None, f"调用位引号未闭合（起 {start + 1} 行）⇒ 本尺不猜"
    words = shell_words(body[:end])
    if words is None:
        return start + 1, None, f"调用位词表切分不平衡（起 {start + 1} 行）⇒ 本尺不猜"
    return start + 1, words, "JLINE=$(jbuild …)"


def _cut_call_args(src, start):
    """从函数名之后截本次调用的参数段：遇未加引号的 ';' 或换行即止。返回 (参数段, 提示或空)。"""
    seg, q, i, multi = "", None, start, 0
    while i < len(src):
        c = src[i]
        if q:
            seg += c
            if c == "\\" and q == '"' and i + 1 < len(src):
                seg += src[i + 1]
                i += 2
                continue
            if c == q:
                q = None
            i += 1
            continue
        if c in "\"'":
            q = c
            seg += c
            i += 1
            continue
        if c in ";\n":
            break
        if c == "(":
            return "", "定义点"
        if c == "\\" and i + 1 < len(src):
            seg += c + src[i + 1]
            i += 2
            continue
        seg += c
        i += 1
    if q:
        return "", "引号未闭合"
    return seg, ""


def push_sites(src, nm):
    """数组由 ap(){ NAME+=("$1"); } 一类推入函数逐条填时，调用位数只能从**推入点**现计
    （坑 711：step19x/rebase19x 的 NOWL、close19x 的 JA 都是这个形制，且一行里用 ';' 串多次）。"""
    defs = re.findall(r'([A-Za-z_][A-Za-z0-9_]*)\s*\(\)\s*\{\s*' + re.escape(nm) +
                      r'\+=\((?:"\$1"|\$1|"\$[@*]")\)\s*;?\s*\}', src)
    if not defs:
        return 0, [], [], ["盘上找不到向 " + nm + " 推入的函数（既非 +=(\"$1\") 也非 +=(\"$@\") 形）"]
    lines = src.splitlines()
    offs, o = [], 0
    for l in lines:
        offs.append(o)
        o += len(l) + 1

    def line_of(pos):
        lo, hi = 0, len(offs) - 1
        while lo < hi:
            mid = (lo + hi + 1) // 2
            if offs[mid] <= pos:
                lo = mid
            else:
                hi = mid - 1
        return lo

    def in_comment(pos):
        l = line_of(pos)
        pre = lines[l][:pos - offs[l]]
        q = None
        i = 0
        while i < len(pre):
            c = pre[i]
            if q:
                if c == q:
                    q = None
            elif c in "\"'":
                q = c
            elif c == "#":
                return True
            i += 1
        return False

    total, dyn, multi = 0, [], []
    for h in defs:
        for m in re.finditer(r'(?<![A-Za-z0-9_])' + re.escape(h) + r'(?=[ \t]*["\'$])', src):
            if in_comment(m.start()):
                continue
            ln = line_of(m.start()) + 1
            seg, why = _cut_call_args(src, m.end())
            if why == "定义点":
                continue
            if why:
                multi.append(f"{h} 推入点 :{ln} {why}")
                continue
            w = shell_words(seg)
            if w is None:
                multi.append(f"{h} 推入点 :{ln} 词表切分不平衡")
                continue
            if not w:
                multi.append(f"{h} 推入点 :{ln} 零实参")
                continue
            if len(w) > 1:
                multi.append(f"{h} :{ln} 一次写 {len(w)} 词但推入函数只吃 $1 ⇒ 后 {len(w) - 1} 词被丢")
            if re.search(r'\b(for|while|until|if|elif|else|then|do|done|case| esac)\b', src.splitlines()[ln - 1]):
                dyn.append(ln)                 # 循环/分支里的推入 ⇒ 静态只能给下界（坑 646）
            total += 1
    return total, defs, dyn, multi


def expand_callsite(src, words):
    """把调用位折成"实参个数"：单一名 ${ARR[@]} 展开 ⇒ 取数组体现计；否则逐词计。
    返回 (个数, 出处串, 可疑提示或空, 是否只是下界)。"""
    splat = re.compile(r'\$\{?([A-Za-z_][A-Za-z0-9_]*\[[@*]\])\}?$')
    hits = [w for w in words if splat.search(w.replace('"', ""))]
    if len(words) == 1 and hits:
        m = re.fullmatch(r'\$?\{?([A-Za-z_][A-Za-z0-9_]*)\[([@*])\]\}?', words[0].replace('"', ""))
        if m:
            nm = m.group(1)
            body = array_body(src, nm)
            if body is None:
                return None, f"{nm}[@] 单一名展开", f"数组 {nm} 抽不到体（坑 536：读不到要说）", False
            toks = shell_words(re.sub(r"\\\s*\n\s*", " ", body))
            if toks is None:
                return None, f"{nm}[@] 单一名展开", f"数组 {nm} 词表切分不平衡 ⇒ 本尺不猜", False
            npush, helpers, dyn, pbad = push_sites(src, nm)
            if pbad:
                return None, f"{nm}[@] 定义体 {len(toks)} 词 + 推入 {npush} 词", "；".join(pbad[:2]), False
            app = len(re.findall(r"^\s*" + re.escape(nm) + r"\+=\(", src, re.M))
            tot = len(toks) + npush
            how = f"{nm}[@] 现计：定义体 {len(toks)} 词"
            if npush:
                how += f" + 推入函数 {'/'.join(helpers)} 调用点 {npush} 处"
            note = f"另有 {app} 处裸 {nm}+= 写法未被推入函数尺吃到 ⇒ 静态数可能少计" if app else ""
            if dyn:
                note = (note + "；" if note else "") + f"含 {len(dyn)} 处循环/分支内推入（:{dyn[0]} 起）⇒ 静态只给下界"
            return tot, how, note, bool(dyn)
        return None, f"单词实参 {words[0]} 含数组展开但不是 ${{ARR[@]}} 形", "形制不认 ⇒ 本尺不猜（坑 646）", False
    if hits:
        return None, f"混有 {len(hits)} 处数组展开与逐词实参", "静态不可定数（不许按词数凑，坑 646）", False
    return len(words), f"{len(words)} 个实参逐词现计", "", False


def callsite_audit(path, src, n_pct, bad):
    """第五把尺（挂账 #219）：**判定行调用位 ⇄ 模板槽**。
    坑 711 的教训是"开局往返自校只钉 模板%s==DJF 词元，从不看 JLINE 调用位"⇒
    art198 模板 41 槽只被 30 个参数喂到第 30 槽、后 11 槽恒空，判定行说假话却满盘皆绿。
    本尺把调用位数与模板 %s 位数直接对撞，且只读不跑（秒级）。"""
    ln, words, why = callsite(src)
    if ln is None:
        bad.append(f"判定行调用位抽不到：{why} ⇒ 形制变了要改尺，不许记成『读不到＝0 红』（坑 646）")
        return "调用位 缺"
    if words is None:
        bad.append(f"判定行调用位（起 :{ln}）{why} ⇒ 无法与模板槽 {n_pct} 对撞（坑 646）")
        return f"调用位 不可判(:{ln})"
    n_arg, how, note, lower = expand_callsite(src, words)
    if n_arg is None:
        bad.append(f"判定行调用位（起 :{ln}）{note} ⇒ 无法与模板槽 {n_pct} 对撞（坑 646）")
        return f"调用位 不可判(:{ln})"
    if lower:
        # 循环/分支里的推入点静态不可定数 ⇒ 只钉"下界不得超槽"，等值交给运行时 NNOW 自印（坑 646/655）
        if n_arg > n_pct:
            bad.append(f"判定行调用位下界 {n_arg}（:{ln}，{how}）已超模板 %s 槽位 {n_pct} ⇒ "
                       f"至少 {n_arg - n_pct} 个实参被 printf 丢弃（判定行说假话，坑 711）")
        if note and "裸" in note:
            bad.append(f"判定行调用位（起 :{ln}）{note} ⇒ 静态下界还可能少计，请人看一眼")
        return f"调用位 下界 {n_arg}(:{ln})≤{n_pct} 槽｜{how}｜{note}"
    if n_arg != n_pct:
        gap = (f"后 {n_pct - n_arg} 槽恒空" if n_arg < n_pct else f"多出的 {n_arg - n_pct} 个实参被 printf 丢弃")
        bad.append(f"判定行调用位 {n_arg}（:{ln}，{how}）≠ 模板 %s 槽位 {n_pct} ⇒ {gap}"
                   f"（判定行说假话，坑 711）")
    if note:
        bad.append(f"判定行调用位（起 :{ln}）{note} ⇒ 静态数可能少计，请人看一眼")
    return f"调用位 {n_arg}(:{ln})/{n_pct} 槽 {'同数' if n_arg == n_pct else '不等'}"


def grab_tmpl(src):
    m = re.search(r"^JTMPL='(.*)'\s*$", src, re.M)
    return m.group(1) if m else None


def lint(path):
    bad = []
    src = open(path, encoding="utf-8").read()
    tmpl = grab_tmpl(src)
    if tmpl is None:
        print(f"JLINT SKIP {path}: 没找到 ^JTMPL='…'$ 行（判定行模板形制变了 ⇒ 本尺的尺要重问）")
        return 0
    specs = grab_array(src, "SPECS")
    dj = grab_array(src, "DJ")
    if specs is None or dj is None:
        print(f"JLINT RED {path}: SPECS={'缺' if specs is None else len(specs)} "
              f"DJ={'缺' if dj is None else len(dj)} ⇒ 槽位表或样板不在盘（坑 646：读不到要说，不许记 0）")
        return 1

    n_pct = len(re.findall(r"%s", tmpl))
    other = re.findall(r"%(?![s%])", tmpl)
    n_spec, n_dj = len(specs), len(dj)

    def chk(cond, msg):
        (bad if not cond else []).append(msg)

    # 三账同数
    chk(n_pct == n_dj, f"模板 %s 位数 {n_pct} ≠ 样板词元 {n_dj}（判定行会漏位，坑 648②）")
    chk(n_pct == n_spec, f"模板 %s 位数 {n_pct} ≠ 槽位表 {n_spec}（名表与 %s 脱钩，坑 692）")
    # 模板里除了 %s 不许有别的格式位
    chk(not other, f"模板含非 %s 的百分号格式位 {len(other)} 处 ⇒ printf 会吃掉参数（坑 669 同族）")
    # 样板词元不许含空格/百分号（空格会撞 read -a，% 会撞 printf）
    ws = [t for t in dj if "%" in t]
    chk(not ws, f"样板词元含百分号 {len(ws)} 个 {ws[:3]} ⇒ 污染 printf 格式串")
    # 槽位名合法且不重名（重名 = 后一个把前一个的断言静默盖掉，坑 662）
    names, tys = [], []
    for s in specs:
        if ":" not in s or s.count(":") != 1:
            bad.append(f"槽位项 [{s}] 不是 NAME:类型 形（坑 646）")
            continue
        nm, ty = s.split(":")
        names.append(nm)
        tys.append(ty)
        if not re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", nm):
            bad.append(f"槽位名 [{nm}] 非法标识符")
        if ty not in TYPES:
            bad.append(f"槽位 [{s}] 类型码不在 {sorted(TYPES)} 内")
    dup = sorted({x for x in names if names.count(x) > 1})
    chk(not dup, f"槽位名重复 {len(dup)} 个 {dup[:5]}（尺=计数现取）")
    # 段数（｜ 分隔）与 P-正则条数不必等，但段数必须能在样板行上稳定测得
    nseg = tmpl.count("｜") + 1
    # 抽 P<n>='…' 的正则，检查每条 sed 的捕获组数 <= 9（坑 669）
    ptexts = re.findall(r"^P[0-9A-Z]+='(.*)'$", src, re.M)
    over = [(p[:24], len(re.findall(r"\(", p)) - p.count("\\(")) for p in ptexts]
    over = [o for o in over if o[1] > 9]
    chk(not over, f"有 sed 抽取尺捕获组 >9：{over[:2]} ⇒ 第 10 组起被当字面量（坑 669）")

    line = tmpl
    for t in dj:
        line = line.replace("%s", t, 1)
    seg = line.count("｜") + 1
    chk(seg == nseg, f"样板行段数 {seg} ≠ 模板段数 {nseg}（某词元里带了分隔符）")
    cs = callsite_audit(path, src, n_pct, bad)

    if bad:
        print(f"JLINT RED {path}: 模板 {n_pct} 槽｜槽位表 {n_spec}｜样板 {n_dj}｜段数 {seg}｜P 尺 {len(ptexts)} 条｜{cs}")
        for b in bad:
            print("    - " + b)
        return 1
    print(f"JLINT OK {path}: 三账同数 {n_pct}/{n_spec}/{n_dj}｜段数 {seg}｜P 尺 {len(ptexts)} 条且无 >9 组｜{cs}（尺=jlint 静态现取）")
    return 0


def lint_at(path):
    """第三种形制：JTMPL 用 @NAME@ 占位、由 sed 逐槽回填（teeth197a 家族），
    再用 JEXT/JEXTB 两把 sed 反抽尺自证。查的是同一件事的变体——**模板槽、回填表、
    反抽尺三者必须同数**：槽多了会印出字面 @X@（判定行说假话，坑 662/713），
    反抽组数对不上说明尺与文案脱钩（坑 672），组数 >9 会被 sed 当字面量（坑 669）。"""
    src = open(path, encoding="utf-8").read()
    tmpl = grab_tmpl(src)
    if tmpl is None:
        print(f"JLINT SKIP {path}: 有 %s 形 JTMPL 的匹配失败——@ 形模板也不在盘"
              f"（判定行形制又变了 ⇒ 要改尺而不是改结论，坑 646）")
        return 0
    slots = re.findall(r"@([A-Za-z_][A-Za-z0-9_]*)@", tmpl)
    if not slots:
        print(f"JLINT SKIP {path}: JTMPL 里既无 %s 也无 @NAME@ 槽 ⇒ 本尺不认这个形制（坑 646）")
        return 0
    bad = []
    # 回填表：把续行折平成一行再抽 -e "s/@X@/$k/"
    flat = re.sub(r"\\\s*\n\s*", " ", src)
    fill = {}
    for m in re.finditer(r's/@([A-Za-z_][A-Za-z0-9_]*)@/(?:\$\{(\d+)\}|\$(\d+))/', flat):
        nm = m.group(1)
        k = int(m.group(2) if m.group(2) is not None else m.group(3))
        if nm in fill and fill[nm] != k:
            bad.append(f"占位符 @{nm}@ 被回填两次且位次不同（{fill[nm]} 与 {k}）⇒ 后一条 sed 恒没落点")
        fill[nm] = k

    missing = sorted(set(slots) - set(fill))
    def chk(cond, msg):
        (bad if not cond else []).append(msg)
    chk(not missing, f"模板有 {len(missing)} 个槽没有任何回填 {missing[:5]} ⇒ 判定行会印出字面 @X@（坑 662/713）")
    extra = sorted(set(fill) - set(slots))
    chk(not extra, f"回填表有 {len(extra)} 个模板里不存在的槽 {extra[:5]} ⇒ 表与文案脱钩（坑 692 同族）")
    dup = sorted({x for x in slots if slots.count(x) > 1})
    chk(not dup, f"模板里占位符重复 {len(dup)} 个 {dup[:5]} ⇒ 一次 sed 只替换首处，第二处留字面（坑 669）")
    ks = sorted(fill.values())
    chk(ks == list(range(1, len(slots) + 1)) if not missing and not extra else True,
        f"回填位次不是 1..{len(slots)} 的连续表：实测 {ks} ⇒ $1..$9 之外须写 ${{10}} 形（坑 669）")

    exts = re.findall(r"^JEXT[A-Z]*='(.*)'$", src, re.M)
    chk(bool(exts), f"盘上找不到任何 ^JEXT…='…'$ 反抽尺 ⇒ 判定行没有反证腿（坑 672）")
    over = []
    total = 0
    for e in exts:
        # 组数 = 未转义的 "(" 数 − 非捕获组 (?: / (?= / (?! 数（尺串里有 \/ 这种转义斜杠，
        # 不能按 "/" 切段，否则抽到的"模式体"是半截——本尺自己先踩过一次）
        g = len(re.findall(r"(?<!\\)\(", e)) - len(re.findall(r"\(\?[:=!]", e))
        total += g
        if g > 9:
            over.append((e[:24], g))
    chk(not over, f"反抽尺捕获组 >9：{over[:2]} ⇒ 第 10 组起被 sed 当字面量（坑 669）")
    chk(total == len(set(slots)),
        f"槽位 {len(set(slots))} 个 vs 反抽尺总组数 {total}（{len(exts)} 把尺）不等 ⇒ "
        f"要么有槽反抽不到（假白名单），要么尺多了组（错位会被抓，坑 648②）")

    if bad:
        print(f"JLINT RED {path}: @ 形模板槽 {len(slots)}（去重 {len(set(slots))}）｜回填 {len(fill)}｜"
              f"反抽尺 {len(exts)} 把共 {total} 组")
        for b in bad:
            print("    - " + b)
        return 1
    print(f"JLINT OK {path}: @ 形三账同数 槽 {len(set(slots))}/回填 {len(fill)}/反抽 {total} 组"
          f"｜位次 1..{len(slots)} 连续（尺=jlint 静态现取）")
    return 0


def lint_djf(path):
    """第四种形制：%s 模板 + DJF 样板数组 + Q1..Qn 多把反抽尺（art19x 家族）。
    它自带开局往返自校，所以本尺只做**不跑被测件**的静态三账：%s 位数、样板词元数、
    反抽尺总组数。三者任一对不上，被测件会在几十分钟后的重建尾声才炸（坑 672/648②）。"""
    src = open(path, encoding="utf-8").read()
    tmpl = grab_tmpl(src)
    if tmpl is None:
        print(f"JLINT SKIP {path}: 声明有 %s 形 JTMPL 但抽不到单行模板（模板跨行书写 ⇒ 本尺的尺要重问，坑 646）")
        return 0
    djf = grab_array(src, "DJF")
    if djf is None:
        print(f"JLINT SKIP {path}: 无 SPECS/DJ 也无 DJF ⇒ 既不是 step19x 单表形也不是 art19x 样板形"
              f"（要改尺而不是改结论，坑 646）")
        return 0
    bad = []
    n_pct = len(re.findall(r"%s", tmpl))

    def chk(cond, msg):
        (bad if not cond else []).append(msg)

    chk(n_pct == len(djf),
        f"模板 %s 位数 {n_pct} ≠ 样板词元 {len(djf)} ⇒ 判定行漏位或多位（坑 672/648②）")
    pct = re.findall(r"%(?![s%])", tmpl)
    chk(not pct, f"模板含非 %s 的百分号格式位 {len(pct)} 处 ⇒ printf 会吃掉参数（坑 669 同族）")
    ws = [t for t in djf if "%" in t]
    chk(not ws, f"样板词元含百分号 {len(ws)} 个 {ws[:3]} ⇒ 污染 printf 格式串")

    qs = re.findall(r"^Q[0-9]+='(.*)'$", src, re.M)
    chk(bool(qs), f"盘上找不到任何 ^Q<n>='…'$ 反抽尺 ⇒ 判定行说了没人核对的话（坑 672）")
    groups, over = 0, []
    for i, q in enumerate(qs, 1):
        body = re.split(r"(?<!\\)/", q)
        pat = body[1] if len(body) >= 2 else q
        g = len(re.findall(r"(?<!\\)\(", pat)) - len(re.findall(r"\(\?[:=!]", pat))
        groups += g
        if g > 9:
            over.append((f"Q{i}", g))
    chk(not over, f"反抽尺捕获组 >9：{over[:2]} ⇒ 第 10 组起被 sed 当字面量（坑 669）")
    chk(groups == n_pct,
        f"反抽尺总组数 {groups}（{len(qs)} 把）≠ 模板槽位 {n_pct} ⇒ 有槽反抽不到＝假白名单（坑 672/648②）")
    # 段数：模板里的 ｜ 数与样板填充后应稳定（词元不得自带分隔符）
    line = tmpl
    for t in djf:
        line = line.replace("%s", t, 1)
    chk(line.count("｜") + 1 == tmpl.count("｜") + 1,
        f"样板行段数 {line.count('｜') + 1} ≠ 模板段数 {tmpl.count('｜') + 1}（某词元里带了 ｜）")
    cs = callsite_audit(path, src, n_pct, bad)

    if bad:
        print(f"JLINT RED {path}: %s 槽 {n_pct}｜DJF 词元 {len(djf)}｜Q 尺 {len(qs)} 把共 {groups} 组｜{cs}")
        for b in bad:
            print("    - " + b)
        return 1
    print(f"JLINT OK {path}: %s 槽 {n_pct}/DJF 词元 {len(djf)}/Q 尺 {len(qs)} 把 {groups} 组 三账同数"
          f"｜{cs}（尺=jlint 静态现取）")
    return 0


def defs_of(src):
    """收集"被赋值过"的名字。要覆盖同行多赋值、无等号的 local、read 目标、for 变量、
    printf -v、mapfile -t —— 少一种就会出现"未定义"假阳（批 196 用粗尺踩过一次）。"""
    d = set()
    for line in src.splitlines():
        for part in re.split(r"[;\n]|\s&&\s|\s\|\|\s", line):
            part = part.strip()
            m = re.match(r'(?:local\s+|export\s+|declare\s+(?:-[a-z]+\s+)?)?([A-Za-z_][A-Za-z0-9_]*)=', part)
            if m:
                d.add(m.group(1))
        for m in re.finditer(r"\b(?:local|export|declare|readonly)\s+(-[a-z]+\s+)?([A-Za-z_][A-Za-z0-9_ ]*)(?=\s*(?:$|;|\n))", line):
            for nm in m.group(2).split():
                if "=" not in nm:
                    d.add(nm)
        for m in re.finditer(r"\bread\s+(?:-[a-zA-Z]+\s+)*([A-Za-z_][A-Za-z0-9_ ]*)", line):
            d.update(x for x in m.group(1).split() if "=" not in x)
        for m in re.finditer(r"\bfor\s+\(\s*([A-Za-z_][A-Za-z0-9_]*)", line):
            d.add(m.group(1))
        for m in re.finditer(r"\bfor\s+([A-Za-z_][A-Za-z0-9_]*)\s+in\b", line):
            d.add(m.group(1))
        for m in re.finditer(r"\bprintf\s+-v\s+([A-Za-z_][A-Za-z0-9_]*)", line):
            d.add(m.group(1))
        for m in re.finditer(r"\bmapfile\s+(?:-[a-z]+\s+)*-t\s+([A-Za-z_][A-Za-z0-9_]*)", line):
            d.add(m.group(1))
    return d


def lint_jline(path):
    """teeth/close 一类的判定行不是 printf 模板而是 JLINE="…$VAR…"。
    这里查的是坑 662/713 的静态半：判定行/中止文案里引用的名字必须被赋过值，
    否则打印出来是空串——判定行照样"绿"，只是说了句假话。"""
    src = open(path, encoding="utf-8").read()
    js = re.findall(r'^\s*(?:local\s+)?(JLINE|JL|VERDICT)="(.*)"$', src, re.M)
    if not js:
        print(f"JLINT SKIP {path}: 既无 ^JTMPL= 模板也无 JLINE= 判定行 ⇒ 本尺不认识这个形制，"
              f"要请改尺而不是改结论（坑 646）")
        return 0
    d = defs_of(src)
    n = 0
    for nm, body in js:
        refs = set(re.findall(r"\$\{?([A-Za-z_][A-Za-z0-9_]*)", body))
        miss = sorted(refs - d - {"BASH_REMATCH", "SECONDS", "LINENO", "RANDOM"})
        if miss:
            print(f"    - {nm} 引用了从未赋值的名字 {len(miss)} 个：{miss}（打印即空串，坑 662/713）")
            n += len(miss)
        q = body.count('"') + body.count("'")
        if q:
            print(f"    - 注：{nm} 内含引号字符 {q} 处，请人看一眼是否成对（本尺不判）")
    if n:
        print(f"JLINT RED {path}: 判定行引用未定义 {n} 处（尺=jlint 对 JLINE 现抽 + defs 现扫）")
        return 1
    print(f"JLINT OK {path}: 判定行 {len(js)} 处，引用名全部在赋值集内（尺=jlint 静态现扫）")
    return 0


if __name__ == "__main__":
    rc = 0
    args = sys.argv[1:]
    if not args:
        print("用法：jlint.py <链件.sh> [...]")
        sys.exit(2)
    for p in args:
        try:
            src = open(p, encoding="utf-8").read()
            if re.search(r"^JTMPL='", src, re.M):
                if "%s" in (grab_tmpl(src) or ""):
                    rc |= lint(p) if grab_array(src, "DJ") else lint_djf(p)
                else:
                    rc |= lint_at(p)
            else:
                rc |= lint_jline(p)
        except OSError as e:
            print(f"JLINT RED {p}: 读不到（{e}）⇒ 不许记成 0 红（坑 536）")
            rc = 1
    sys.exit(rc)
