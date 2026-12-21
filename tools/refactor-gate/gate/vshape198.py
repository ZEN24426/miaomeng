#!/usr/bin/env python3
# vshape198.py（批 195 / 挂账 #205）—— 「主机密钥验签**无条件**且**先于 HostKey 比对**」的源形尺。
#
# 为什么这条主张不能只靠 198A 面：面测的是 VerifyHostKey 这个**纯函数**认不认签名，
# 它测不到调用点。若有人把调用搬回 `if (hostKeys.size > 0)` 之内、或改成
# `if !InsecureIgnoreHostKey { … }`、或把第三实参从 h 换成别的串，198A 整张面依旧全绿
# （#205 的原缺陷正是"解析完就丢"，函数在而没人用 ⇒ 行为面看不见）。所以顺序主张进尺子。
#
# 形制约束（沿用 order191.py 定稿口径）：
#   · 词法一律 strip_cj（坑 640/647）：注释里的 `VerifyHostKey(` 不得计入站点，
#     且 assert 剥离前后行数不变（行数一变，所有行号锚静默错位）；
#   · 计数现取（坑 648①）：判据条数由 RULES 实测，判定行文案随 $N 插值；
#   · 每条消息带尺名与实测值（坑 655 / 裸 assert 禁令）：红时必须能直接看出红因；
#   · 行号回显用**原文件行号**，判定用 stripped 口径。
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lex_strip import strip_cj  # noqa: E402  与 nc188/190/191/order191 同一把剥离器（坑 640）

TREE = sys.argv[1] if len(sys.argv) > 1 else "/home/zen/MiaoMeng/miaomeng"
TARGET = os.path.join(TREE, "src/transport/ssh/transport.cj")
# 锚：本批改动后的现值。换批复核由 close198 现取，写死在此只作**当批**起点自证（坑 668）。
EXPECT_SHA = os.environ.get("EXPECT_TRANSPORT_SHA", "83fa80c7ea7b")
EXPECT_LINES = int(os.environ.get("EXPECT_LINES", "906"))

# 声明头必须允许**缩进**：类方法在这棵树是 `    func handshake(): Option<Exception> {`，
# 早先写 `^(?:\w+ )*...` 时缩进行一条都不匹配 ⇒ func_of 一路向上撞到文件里第一个顶层 func
# （nameList:128）⇒ inside-handshake 恒红（尺子缺陷，非 src 缺陷）。
RE_FN = re.compile(r'^\s*(?:(?:public|private|internal|protected)\s+)*'
                   r'(?:abstract\s+|open\s+|final\s+|static\s+|const\s+)*'
                   r'(?:func|method)\s+([A-Za-z_][A-Za-z0-9_]*)\s*(?:\[|\()')


def load():
    if not os.path.isfile(TARGET):
        raise SystemExit(f"FATAL 被测件不在盘：{TARGET}")
    blob = open(TARGET, "rb").read()
    raw = blob.decode("utf-8").splitlines()
    # 行数口径钉死（新认坑，批 195 立账）：本仓 619 件 .cj 里有 97 件**无末行换行**
    # （transport.cj 即其一：wc -l=906 而 splitlines=907）。历史上所有行数锚都是 `wc -l`
    # 口径 ⇒ 尺子必须同口径比，否则换批复核把"末行没换行"读成"#205 回归"（假红）。
    nl = blob.count(b"\n")
    stripped, _ = strip_cj("\n".join(raw))
    st = stripped.splitlines()
    # 坑 647：行数必须逐行对齐，否则"用 stripped[i-1] 判定 + 用 i 回显行号"的整个前提作废。
    if len(st) != len(raw):
        raise SystemExit(f"FATAL strip_cj 行数漂移：原 {len(raw)} 行 / 剥离后 {len(st)} 行"
                         f"（坑 647：行号锚全部失准 ⇒ 本尺作废，不许降级继续）")
    return raw, st, nl


def sha12():
    import hashlib
    return hashlib.sha256(open(TARGET, "rb").read()).hexdigest()[:12]


def func_of(st, idx):
    """idx（0 基）所在函数名：向上找最近的 func 头。"""
    for k in range(idx, -1, -1):
        m = RE_FN.match(st[k])
        if m:
            return m.group(1)
    return "<顶层>"


def one_line(lines, pat, name):
    """恰一处命中：返回 (命中下标, 判定消息)。零处或多处都是红——多处的语义是"调用点被复制"。"""
    hits = [i for i, l in enumerate(lines) if re.search(pat, l)]
    if len(hits) == 1:
        return hits[0], f"{name} 恰 1 处（原文件行 {hits[0] + 1}）"
    return None, f"{name} 命中 {len(hits)} 处（期望恰 1）：{[h + 1 for h in hits[:6]]}"


def enclosing_guards(st, idx, after):
    """idx 行被哪些"控制结构块"包着，返回其中**行号 > after** 的 if/else 守卫行。

    为什么必须这样算（批 195 扫测实测，坑 685 的正面）：主张一只查"调用行同行有没有 if/&&/||"，
    于是把整条调用**搬进** `if (hostKeys.size > 0) { ... }` 里时，调用行本身干干净净 ⇒ 尺子全绿，
    而这正是 #205 的原形状（fail-open）。所以"无条件"必须用**括号配平的锁窗**看嵌套关系
    （沿用 order191/#178 定稿口径：成对关系用配平栈，不许 `any(在前面)` 那种土办法，坑 647）。
    after=i_sig ⇒ 只追究"取出签名之后新开的守卫"，调用点原本所在的循环/前置 if 不算（那是既有结构）。
    """
    stack = []          # [(行号, 该块的头部文本)]
    late = []
    for k in range(0, idx + 1):
        head = ""
        for ch in st[k]:
            if ch == "{":
                stack.append((k, head))
                head = ""
            elif ch == "}":
                if stack:
                    stack.pop()
                head = ""
            else:
                head += ch
        if k == idx:
            for (li, hdr) in stack:
                if li > after and re.search(r'\bif\b|\belse\b', hdr):
                    late.append((li, hdr.strip()[:60]))
    return late


def main():
    raw, st, nl = load()
    sh = sha12()
    res, msgs = [], []

    def rule(name, ok, detail):
        res.append(bool(ok))
        msgs.append(f"[{'OK ' if ok else 'BAD'}] {name}: {detail}")

    # 起点自证（不计入判定条数：换批必然漂，它是**闸**不是**主张**；漂了直接 FATAL 而非记红，
    # 否则下批复核会把"尺子没跟上"误读成"#205 回归"）。
    # 行数用 nl（=\b.count("\\n")=wc -l 口径），**不用 len(raw)**：后者把"无末行换行"多数一行，
    # 与仓内台账（批 194 记 900、本批记 906）不同口径 ⇒ 首跑即假红（新认坑，批 195 立账）。
    if sh != EXPECT_SHA or nl != EXPECT_LINES:
        raise SystemExit(f"FATAL 起点漂移：sha12 {sh} vs 期望 {EXPECT_SHA} / "
                         f"行数(wc 口径) {nl} vs 期望 {EXPECT_LINES}（坑 651：固化串只在写它的那一批有效"
                         f"⇒ 换批先改锚再跑，别把尺子作废当回归）")

    # ---- 站点现取 ----
    i_call, m_call = one_line(st, r'\bVerifyHostKey\s*\(', "VerifyHostKey 调用")
    rule("vshape198.callsite-exists", i_call is not None, m_call)
    if i_call is None:
        verdict(res, msgs, sh, nl)
        return 1

    i_h, m_h = one_line(st, r'\blet\s+h\s*=\s*sha256Parts\s*\(', "H 构造（let h = sha256Parts）")
    rule("vshape198.hash-built", i_h is not None, m_h)
    i_g = [i for i, l in enumerate(st) if re.search(r'\bif\s*\(\s*hostKeys\.size\s*>\s*0\s*\)', l)]
    rule("vshape198.hostkeys-gate-present", len(i_g) == 1,
         f"hostKeys 比对闸命中 {len(i_g)} 处（期望恰 1）：{[x + 1 for x in i_g[:6]]}")
    i_sig, m_sig = one_line(st, r'\blet\s+sigBlob\s*=\s*rc\.str\(\)', "sigBlob 取出")
    rule("vshape198.sigblob-read", i_sig is not None, m_sig)
    i_sess = [i for i, l in enumerate(st) if re.search(r'\blet\s+sessionId\s*=\s*h\b', l)]
    rule("vshape198.sessionid-anchor", len(i_sess) == 1,
         f"sessionId 锚命中 {len(i_sess)} 处（期望恰 1）：{[x + 1 for x in i_sess[:6]]}")

    # ---- 主张一：无条件——调用点不得嵌在任何 if 守卫里，且不得被取反门控 ----
    # 判据：调用行本身不含条件关键字，且**同一行**没有 `&&`/`||` 把结果与配置位相连；
    # 真正的门是下一行的 isSome() ⇒ return（见主张二），不是调用前的守卫。
    line = st[i_call]
    guard = re.search(r'\bif\b|&&|\|\||!\s*VerifyHostKey', line)
    rule("vshape198.unconditional", guard is None,
         f"调用行原样：{line.strip()[:80]}"
         + ("" if guard is None else f" ⇒ 出现守卫词元 {guard.group(0)!r}（#205 要求无条件）"))

    # ---- 主张一b：调用点不得被"取出签名之后新开的守卫"包着（D_gate 那类搬闸缺陷） ----
    late = enclosing_guards(st, i_call, i_sig)
    rule("vshape198.not-in-late-guard", late == [],
         f"调用行 {i_call + 1} 之外、且开在 sigBlob({i_sig + 1}) 之后的守卫块 {len(late)} 层"
         + ("" if not late else " ⇒ 验签被搬进条件体内＝fail-open 复刻：" +
            "; ".join(f"行{li + 1} {h!r}" for li, h in late)))

    # ---- 主张二：返回值必须被消费（失败即终止握手，不得只记日志） ----
    win = "\n".join(st[i_call:i_call + 4])
    m_ret = re.search(r'(\w+)\s*\.isSome\(\)\s*\)\s*\{\s*return\s+(\w+)\s*\}', win)
    consumed = m_ret is not None
    rule("vshape198.result-consumed", consumed,
         f"调用后 4 行内 isSome(){{return}} 配对：{bool(consumed)}"
         + ("" if consumed else f"；窗口原文 {win.strip().splitlines()[:3]}"))

    # ---- 主张三：顺序单调（取签名 < 造 H < 验签 < hostKeys 比对） ----
    order = [("sigBlob", i_sig), ("h", i_h), ("call", i_call)]
    seq_ok = all(x is not None for _, x in order)
    seq_txt = " ".join(f"{n}={x + 1}" for n, x in order)
    if i_g:
        seq_ok = seq_ok and i_sig < i_h < i_call < i_g[0]
        seq_txt += f" hostKeys闸={i_g[0] + 1}"
    rule("vshape198.order-monotonic", seq_ok,
         f"要求 sigBlob < h < VerifyHostKey < hostKeys 闸；现取 {seq_txt}")

    # ---- 主张四：第三实参必须是 H（写成 sessionId/其它串即"验了个别的"） ----
    args = re.search(r'VerifyHostKey\s*\(([^)]*)\)', line)
    argv = [a.strip() for a in args.group(1).split(",")] if args else []
    rule("vshape198.third-arg-is-h", len(argv) == 3 and argv[2] == "h",
         f"实参 {len(argv)} 个 {argv}（期望 3 个且第三个恰为 h）")

    # ---- 主张五：调用点必须在握手函数体内（搬到别处即脱离数据面） ----
    fn = func_of(st, i_call)
    # 声明头计数现取并回显（坑 648①/655）：RE_FN 若被改坏成"缩进行永不匹配"，本条会一路
    # 向上撞到文件里第一个顶层 func（恒红且红因看起来像 src 问题）⇒ 头数 0 或个位数就是尺子红。
    n_hdr = len([l for l in st if RE_FN.match(l)])
    rule("vshape198.inside-handshake", fn == "handshake",
         f"调用点所在函数 = {fn!r}（期望 'handshake'）")
    rule("vshape198.ruler-premise", n_hdr >= 10,
         f"全文件声明头现取 {n_hdr} 处（期望 ≥10）⇒ 低于 10 说明 RE_FN 失配，"
         f"此时 above 那条的红因在尺不在 src（尺子前提必须独立成条，不许只写在文案里）")

    # ---- 主张六：旧的 fail-open 写法必须归零（`let _sig = rc.str()` 即"解析完就丢"） ----
    dropped = [i + 1 for i, l in enumerate(st) if re.search(r'\blet\s+_sig\b', l)]
    rule("vshape198.no-discarded-sig", dropped == [],
         f"残留 `let _sig` {len(dropped)} 处 {[x for x in dropped[:5]]}（期望 0 处）")

    # ---- 主张七：验签不得排在 sessionId 之后（sessionId = h 之后再验即"已认可"） ----
    if i_sess:
        rule("vshape198.before-sessionid", i_call < i_sess[0],
             f"VerifyHostKey={i_call + 1} vs sessionId={i_sess[0] + 1}（要求前者更小）")
    else:
        rule("vshape198.before-sessionid", False, "sessionId 锚缺失，次序无从判定")

    # ---- 主张八：全仓 VerifyHostKey 声明与实现同处一包（防"改了个同名副本"） ----
    dec = os.path.join(TREE, "src/transport/ssh/key.cj")
    if os.path.isfile(dec):
        dlines = strip_cj(open(dec, encoding="utf-8").read())[0].splitlines()
        n_def = len([l for l in dlines if re.search(r'public func VerifyHostKey\s*\(', l)])
        rule("vshape198.def-in-key-cj", n_def == 1,
             f"key.cj 里 public func VerifyHostKey 定义 {n_def} 处（期望恰 1）")
    else:
        rule("vshape198.def-in-key-cj", False, f"key.cj 不在盘：{dec}")

    verdict(res, msgs, sh, nl)
    return 0 if all(res) else 1


def verdict(res, msgs, sh, nlines):
    n = len(res)
    npass = sum(res)
    for m in msgs:
        print(m)
    print()
    print(f"条数 {n} 通过 {npass} 失败 {n - npass}  ⇒ 恒等式 pass+fail=={n}: {npass + (n - npass) == n}"
          f"（尺=vshape198 实测计数，非写死）")
    print(f"被测件 sha12={sh} 行数={nlines}")
    tag = "OK" if all(res) else "RED"
    print(f"VSHAPE198: {tag} {n} 条｜无条件+先于 hostKeys 比对（#205）")


if __name__ == "__main__":
    sys.exit(main())
