#!/usr/bin/env python3
# vshape199.py（批 196 / 挂账 #218）—— 「SSH 字节游标越界不抛、且不先分配后读」的源形尺。
#
# 为什么需要第二把尺（与 199A 面的分工）：
#   · 面 199A 钉的是**游标本身的边界语义**（越界返回哨兵、置位粘滞、off 不推进）与调用点
#     收尾判定的**结果**；它看不见两件事：
#       ① 「先按线上 n 分配、再逐字节读」这条路径是否真的消失——想从行为侧证它，就得让畸形包
#          真去分配 4GB（本机内存 14G/可用 6G，反证臂跑这个形状只会 OOM 而拿不到判定红，
#          坑 489 要求的是**判定红**不是"这轮没跑完"）⇒ 只能静态钉次序；
#       ② 三处调用点（handshake 两段 + recvLoop 链尾）有没有被搬走/删掉。面 199A 里 handshake
#          出现 0 处，删掉调用点的 `if (…overflowed())` 后这张面一条都不红。
#   · 所以 #218 的完整证据是两把尺：面管"游标有牙"，本尺管"牙长在正确的位置、且分配在判界之后"。
#
# 形制约束（沿用 vshape198 / order191 定稿口径）：
#   · 词法一律 strip_cj（坑 640/647），并断言剥离前后行数一致（行号锚同口径）；
#   · 计数现取（坑 648①），判定行文案随实测条数插值；每条消息带尺名与实测值（坑 655）；
#   · 起点锚（sha12/行数）是**闸**不是**主张**：漂了直接 FATAL，不记红（否则换批会把"尺子没跟上"
#     读成"#218 回归"，坑 651）；行数用 wc 口径 = blob.count("\\n")，不用 len(splitlines)（批 195 立账）。
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lex_strip import strip_cj  # noqa: E402  与 nc188/190/191/order191/vshape198 同一把剥离器（坑 640）

TREE = sys.argv[1] if len(sys.argv) > 1 else "/home/zen/MiaoMeng/miaomeng"
TARGET = os.path.join(TREE, "src/transport/ssh/transport.cj")
# 锚：批 196 改后的现值（改前是 906 行 / 83fa80c7ea7b）。换批复核由 close199 现取。
EXPECT_SHA = os.environ.get("EXPECT_TRANSPORT_SHA", "72e38d75d0df")
EXPECT_LINES = int(os.environ.get("EXPECT_LINES", "962"))

RE_FN = re.compile(r'^\s*(?:(?:public|private|internal|protected)\s+)*'
                   r'(?:abstract\s+|open\s+|final\s+|static\s+|const\s+)*'
                   r'(?:func|method)\s+([A-Za-z_][A-Za-z0-9_]*)\s*(?:\[|\()')


def load():
    if not os.path.isfile(TARGET):
        raise SystemExit(f"FATAL 被测件不在盘：{TARGET}")
    blob = open(TARGET, "rb").read()
    raw = blob.decode("utf-8").splitlines()
    nl = blob.count(b"\n")
    stripped, _ = strip_cj("\n".join(raw))
    st = stripped.splitlines()
    if len(st) != len(raw):
        raise SystemExit(f"FATAL strip_cj 行数漂移：原 {len(raw)} 行 / 剥离后 {len(st)} 行"
                         f"（坑 647：行号锚全部失准 ⇒ 本尺作废，不许降级继续）")
    return st, nl


def sha12():
    import hashlib
    return hashlib.sha256(open(TARGET, "rb").read()).hexdigest()[:12]


def span_of(st, head_pat, name, lo=0, hi=None):
    """返回匹配 head_pat 的声明行所在**配平块**的 [start, end]（0 基，含端点）。
    成对关系用配平栈，不许"找下一个空行"那种土办法（坑 647）。"""
    hi = len(st) if hi is None else hi
    head = None
    for k in range(lo, hi):
        if re.search(head_pat, st[k]):
            head = k
            break
    if head is None:
        return None, f"{name} 声明头命中 0 处（期望恰 1）"
    dup = [k for k in range(head + 1, hi) if re.search(head_pat, st[k])]
    if dup:
        return None, f"{name} 声明头命中 {1 + len(dup)} 处 {[x + 1 for x in [head] + dup][:4]}（期望恰 1）"
    depth = 0
    seen = False
    for k in range(head, hi):
        for ch in st[k]:
            if ch == "{":
                depth += 1
                seen = True
            elif ch == "}":
                depth -= 1
        if seen and depth <= 0:
            return (head, k), f"{name} 块 = 行 {head + 1}..{k + 1}"
    return None, f"{name} 花括号未配平（起点行 {head + 1}）⇒ 本尺作废"


def hits_in(st, pat, lo, hi):
    return [k for k in range(lo, hi + 1) if re.search(pat, st[k])]


def main():
    st, nl = load()
    sh = sha12()
    res, msgs = [], []

    def rule(name, ok, detail):
        res.append(bool(ok))
        msgs.append(f"[{'OK ' if ok else 'BAD'}] {name}: {detail}")

    if sh != EXPECT_SHA or nl != EXPECT_LINES:
        raise SystemExit(f"FATAL 起点漂移：sha12 {sh} vs 期望 {EXPECT_SHA} / "
                         f"行数(wc 口径) {nl} vs 期望 {EXPECT_LINES}（坑 651：换批先改锚再跑）")

    cls, m_cls = span_of(st, r'^\s*public class Cursor\s*\{', "Cursor 类")
    rule("vshape199.cursor-class-public", cls is not None, m_cls)
    if cls is None:
        verdict(res, msgs, sh, nl)
        return 1
    c0, c1 = cls

    # ---- 游标内部形状 ----
    want, m_want = span_of(st, r'^\s*func want\s*\(', "want()", c0, c1)
    rule("vshape199.want-exists", want is not None, m_want)
    if want:
        w0, w1 = want
        up = hits_in(st, r'off\s*\+\s*n\s*>\s*data\.size', w0, w1)
        rule("vshape199.want-upper-strict", len(up) == 1,
             f"want 体内 `off + n > data.size` 命中 {len(up)} 处 {[x + 1 for x in up]}（期望恰 1）")
        ge = hits_in(st, r'off\s*\*\s*n\s*>=|off\s*\+\s*n\s*>=', w0, w1)
        rule("vshape199.want-no-overfix", ge == [],
             f"want 体内 `>=` 形过修命中 {len(ge)} 处 {[x + 1 for x in ge]}（期望 0）⇒ 满包会被误杀")
        lo = hits_in(st, r'n\s*<\s*0', w0, w1)
        rule("vshape199.want-lower-bound", len(lo) == 1,
             f"want 体内 `n < 0` 下限命中 {len(lo)} 处 {[x + 1 for x in lo]}（期望恰 1）"
             f"—— u32 越界返回 -1 会原样传进 want，缺下限就是 Array<Byte>(-1)")
        adv = hits_in(st, r'off\s*(=|\+=|-=)', w0, w1)
        rule("vshape199.want-no-advance", adv == [],
             f"want 体内推进 off 的语句 {len(adv)} 处 {[x + 1 for x in adv]}（期望 0）⇒ 失败即推进=吞字节")
        flag = hits_in(st, r'over\s*=\s*true', w0, w1)
        rule("vshape199.want-sets-sticky", len(flag) == 1,
             f"want 体内置位 `over = true` {len(flag)} 处 {[x + 1 for x in flag]}（期望恰 1）")

    # 粘滞位只进不出：声明之外的 `over = false` 会把粘滞做成"下一次成功读取就清白"
    reset = [k + 1 for k in hits_in(st, r'over\s*=\s*false', c0, c1)
             if not re.search(r'var\s+over\s*:\s*Bool\s*=\s*false', st[k])]
    rule("vshape199.sticky-no-reset", reset == [],
         f"Cursor 体内 `over = false` 重置 {len(reset)} 处 {reset[:5]}（期望 0，声明行除外）")

    thr = hits_in(st, r'\bthrow\b', c0, c1)
    rule("vshape199.cursor-no-throw", thr == [],
         f"Cursor 体内 throw {len(thr)} 处 {[x + 1 for x in thr[:5]]}（期望 0）⇒ 越界又变回抛给调用方")
    lk = hits_in(st, r'\.lock\s*\(', c0, c1)
    rule("vshape199.cursor-lockfree", lk == [],
         f"Cursor 体内加锁 {len(lk)} 处 {[x + 1 for x in lk[:5]]}（期望 0）⇒ 游标自带锁会喂 lockdial")

    for fn, pat, claim in (
        ("u8", r'^\s*public func u8\s*\(', "u8-guarded"),
        ("u32", r'^\s*public func u32\s*\(', "u32-guarded"),
        ("str", r'^\s*public func str\s*\(', "str-guarded"),
        ("rest", r'^\s*public func rest\s*\(', "rest-guarded"),
    ):
        sp, m = span_of(st, pat, fn + "()", c0, c1)
        if sp is None:
            rule(f"vshape199.{claim}", False, m)
            continue
        a, b = sp
        if fn == "rest":
            head_guard = hits_in(st, r'if\s*\(\s*over\s*\)', a, a + 2)
            rule(f"vshape199.{claim}", len(head_guard) == 1,
                 f"rest() 起 3 行内判 `if (over)` {len(head_guard)} 处 {[x + 1 for x in head_guard]}（期望恰 1）")
            continue
        g = hits_in(st, r'\bwant\s*\(', a, b)
        rule(f"vshape199.{claim}", len(g) >= 1,
             f"{fn}() 内 want 调用 {len(g)} 处 {[x + 1 for x in g]}（期望 ≥1）｜{m}")

    # 主张：str() 的分配必须排在判界**之后**（这是"服务端替攻击者分配 4GB"那条路径的静态证据）
    sp, m = span_of(st, r'^\s*public func str\s*\(', "str()", c0, c1)
    if sp:
        a, b = sp
        gw = hits_in(st, r'\bwant\s*\(\s*n\s*\)', a, b)
        al = hits_in(st, r'Array<\s*Byte\s*>\s*\(\s*n\b', a, b)
        ok = bool(gw) and bool(al) and gw[0] < al[0]
        rule("vshape199.alloc-after-bound", ok,
             f"str() 内 want(n)={ [x + 1 for x in gw] } / Array<Byte>(n)={ [x + 1 for x in al] }"
             f"（要求 want 行号严格更小；空数组分配 Array<Byte>(0 不算）")
    else:
        rule("vshape199.alloc-after-bound", False, m)

    u32sp, m32 = span_of(st, r'^\s*public func u32\s*\(', "u32()", c0, c1)
    if u32sp:
        a, b = u32sp
        sent = hits_in(st, r'return\s+-1', a, b)
        rule("vshape199.u32-sentinel-neg1", len(sent) == 1,
             f"u32() 内 `return -1` 命中 {len(sent)} 处 {[x + 1 for x in sent]}（期望恰 1）"
             f"—— 与 key.cj 的 KeyCursor 同哨兵，合法值域 0..2^32-1 取不到 -1")
    else:
        rule("vshape199.u32-sentinel-neg1", False, m32)

    # ---- 调用点收尾判定（面 199A 结构上看不见这一层） ----
    hs, m_hs = span_of(st, r'^\s*func handshake\s*\(', "handshake()", 0, len(st) - 1)
    rule("vshape199.handshake-exists", hs is not None, m_hs)
    if hs:
        h0, h1 = hs
        kex, m_kex = one_span(hs, st, r'\blet\s+cur\s*=\s*Cursor\s*\(', "KEXINIT 游标")
        rd = hits_in(st, r'\bcur\.strText\s*\(', h0, h1)
        gd = hits_in(st, r'if\s*\(\s*cur\.overflowed\s*\(\s*\)\s*\)', h0, h1)
        ok = len(rd) >= 4 and len(gd) == 1 and (kex is None or gd[0] > kex)
        rule("vshape199.kexinit-guard-after-reads", ok,
             f"cur.strText 读取 {len(rd)} 处（期望 ≥4）/ cur.overflowed 判定 {len(gd)} 处 "
             f"{[x + 1 for x in gd]}（期望恰 1）｜{m_kex}")
        rp = hits_in(st, r'\blet\s+rc\s*=\s*Cursor\s*\(', h0, h1)
        rg = hits_in(st, r'if\s*\(\s*rc\.overflowed\s*\(\s*\)\s*\)', h0, h1)
        vk = hits_in(st, r'\bVerifyHostKey\s*\(', h0, h1)
        ok2 = len(rp) == 1 and len(rg) == 1 and len(vk) == 1 and rp[0] < rg[0] < vk[0]
        rule("vshape199.kexreply-guard-before-verify", ok2,
             f"rc 游标={[x + 1 for x in rp]} / rc.overflowed 判定={[x + 1 for x in rg]} / "
             f"VerifyHostKey={[x + 1 for x in vk]}（要求 1/1/1 且判定排在验签之前）")

    rl, m_rl = span_of(st, r'^\s*func recvLoop\s*\(', "recvLoop()", 0, len(st) - 1)
    rule("vshape199.recvloop-exists", rl is not None, m_rl)
    if rl:
        a, b = rl
        cg = hits_in(st, r'if\s*\(\s*c\.overflowed\s*\(\s*\)\s*\)', a, b)
        fs = hits_in(st, r'\bfailSession\s*\(', a, b)
        cp = hits_in(st, r'\blet\s+c\s*=\s*Cursor\s*\(', a, b)
        ok = len(cg) == 1 and len(cp) == 1 and len(fs) >= 1 and cg[0] > cp[0]
        rule("vshape199.recvloop-guard-present", ok,
             f"recvLoop 内 Cursor 构造={[x + 1 for x in cp]} / c.overflowed 判定={[x + 1 for x in cg]} / "
             f"failSession 调用={len(fs)} 处 {[x + 1 for x in fs]}（期望 判定恰 1 且在游标之后）")

    fs, m_fs = span_of(st, r'^\s*func failSession\s*\(', "failSession()", 0, len(st) - 1)
    rule("vshape199.failsession-exists", fs is not None, m_fs)
    if fs:
        a, b = fs
        has = {k: len(hits_in(st, p, a, b)) for k, p in (
            ("markClosed", r'\bmarkClosed\s*\('),
            ("closed=true", r'closed\s*=\s*true'),
            ("notifyAll", r'\bnotifyAll\s*\('),
            ("channels", r'\bchannels\b'))}
        ok = all(v >= 1 for v in has.values())
        rule("vshape199.failsession-shape", ok,
             f"failSession 内 markClosed={has['markClosed']} channels 引用={has['channels']} "
             f"closed=true={has['closed=true']} notifyAll={has['notifyAll']}（四项均须 ≥1，否则唤醒语义不全）｜{m_fs}")
    else:
        rule("vshape199.failsession-shape", False, m_fs)

    n_hdr = len([l for l in st if RE_FN.match(l)])
    rule("vshape199.ruler-premise", n_hdr >= 10,
         f"全文件声明头现取 {n_hdr} 处（期望 ≥10）⇒ 低于 10 说明 RE_FN 失配，"
         f"此时上面的归属类判据红因在尺不在 src（尺子前提必须独立成条，坑 638 家族）")

    verdict(res, msgs, sh, nl)
    return 0 if all(res) else 1


def one_span(win, st, pat, name):
    h0, h1 = win
    g = [k for k in range(h0, h1 + 1) if re.search(pat, st[k])]
    return (g[0] if g else None), f"{name} 命中 {len(g)} 处 {[x + 1 for x in g][:4]}"


def verdict(res, msgs, sh, nlines):
    n = len(res)
    npass = sum(res)
    for m in msgs:
        print(m)
    print()
    print(f"条数 {n} 通过 {npass} 失败 {n - npass}  ⇒ 恒等式 pass+fail=={n}: "
          f"{npass + (n - npass) == n}（尺=vshape199 实测计数，非写死）")
    print(f"被测件 sha12={sh} 行数={nlines}")
    tag = "OK" if all(res) else "RED"
    print(f"VSHAPE199: {tag} {n} 条｜判界先于分配 + 三处收尾判定在位（#218）")


if __name__ == "__main__":
    sys.exit(main())
