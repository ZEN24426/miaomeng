#!/usr/bin/env python3
# order191.py（批 189 补牙版 v2）—— 「锁内拍快照、出锁后发布」顺序哨兵的**有牙定稿**。
#
# 相对批 188 旧尺（/home/zen/cjtmp/gate/order191.py，只读对照）的三处根因修复（工单 ORDER191-FIX-189 §1）：
#   ① 词法口径统一：删 code() 土办法，check() 入口一次性 stripped = strip_cj(raw)[0].splitlines()，
#      站点判定一律用 stripped[i-1]，行号回显仍用原文件行号 i；并 assert 行数不变（坑 647，复用 nc188/190/191
#      同一把 lex_strip，坑 640）。⇒ 消「块注释伪装 unlock」「行尾注释冒充 unlock」两洞。
#   ② 深度配平锁窗取代"历史上 lock 过"：判据 = 存在**唯一**窗口 (o,c) 使 o < s < c；p 必须 > c；
#      (c,p) 之间不得再有 lock；同一窗口内 snap 恰一个。⇒ 消「早开早关」洞。
#   ③ FN 放宽为 ^(?:\w+ )*func\b（多修饰符如 public static func 不再漏切）。批 189 实测：放宽前后
#      命中集合与六处站点行号逐字节不变（52 处 func 头，集合全等），故 body 边界无漂移。
#
# 硬约束：旧 5 条牙串文案逐字保留（close191 §2b 的历史证据锚 c7d57804b0c8）——
#   "发布站点 6/6 顺序断链 0 处" / "发布搬回锁内" / "持锁发布（锁区间含 swap）" / "拍快照在锁外" / "缺发布站点"
#   均原样出现在下面的消息里；新增串只追加不改动旧串。
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lex_strip import strip_cj  # noqa: E402  与 nc190.py:35 同一把剥离器（坑 640）

FN = re.compile(r'^(?:\w+ )*func ([A-Za-z_][A-Za-z0-9_]*)')
WANT = {"SetSniffing", "UpdateRules", "UpdateProxies", "UpdateListeners", "UpdateSniffer", "SetMode"}


def windows(lk, uk):
    """深度配平 ⇒ ([(open_idx, close_idx), …], 未闭合深度, 孤儿 unlock 数)。
    同一行既 lock 又 unlock 视为 no-op（净 0），不计入任何窗口。"""
    lks, uks = set(lk), set(uk)
    both = lks & uks
    depth, op, wins, orphans = 0, None, [], 0
    for k in sorted((lks | uks) - both):
        if k in lks:
            if depth == 0:
                op = k
            depth += 1
        else:
            if depth == 0:
                orphans += 1
                continue
            depth -= 1
            if depth == 0:
                wins.append((op, k))
    return wins, depth, orphans


def check(path):
    with open(path, errors="replace") as fh:
        raw = fh.read()
    lines = raw.splitlines()
    stripped = strip_cj(raw)[0].splitlines()
    # 尺子自检（坑 646 同族）：剥离若改变行数，锚点全线错位 ⇒ 当场报错，不许静默错位
    assert len(stripped) == len(lines), \
        "strip_cj 改变行数 %d → %d ⇒ 剥离口径与本尺逐行对齐前提破裂" % (len(lines), len(stripped))

    # 切体：FN 用 stripped 行匹配（注释里的 func 不得切体），body 存 (原行号, 剥离行)
    out, name, start, body = [], None, 0, []
    for i in range(1, len(lines) + 1):
        m = FN.match(stripped[i - 1])
        if m:
            if name:
                out.append((name, start, body))
            name, start, body = m.group(1), i, []
        if name is not None:
            body.append((i, stripped[i - 1]))
    if name:
        out.append((name, start, body))

    def hidden_unlock(body):
        """原文件行里有 configMux.unlock() 而剥离后没有 ⇒ 被注释吃掉的假 unlock。"""
        hits = []
        for (i, sl) in body:
            rl = lines[i - 1]
            if "configMux.unlock()" in rl and "configMux.unlock()" not in sl:
                hits.append((i, "块注释" if rl.strip().startswith("/*") else "行尾注释"))
        return hits

    bad, sites = [], {}
    for name, ln, body in out:
        idx = [k for k, (i, l) in enumerate(body) if "publishSnapshot(snap)" in l]
        if not idx:
            continue
        sites[name] = body[idx[0]][0]
        if len(idx) != 1:
            bad.append("%s: 一个函数里出现 %d 处 publishSnapshot(snap) ⇒ 每处写侧应恰一处，多则锚点歧义" % (name, len(idx)))
            continue
        p = idx[0]
        lk = [k for k, (i, l) in enumerate(body) if "configMux.lock()" in l]
        sn = [k for k, (i, l) in enumerate(body) if "snapNowLocked(" in l]
        uk = [k for k, (i, l) in enumerate(body) if "configMux.unlock()" in l]
        s = max([k for k in sn if k < p], default=None)
        if s is None:
            bad.append("%s:%d publish 之前没有 snapNowLocked ⇒ 发布的 snap 来源不明（对拍锚断了）" % (name, body[p][0]))
            continue
        # —— ② 配平锁窗：lock/unlock 数量不配平 ⇒ 先归因（注释伪装 vs 真删行），再谈窗口 ——
        if len(lk) != len(uk):
            hid = hidden_unlock(body)
            if hid:
                for (i, kind) in hid:
                    bad.append("%s:%d lock/unlock 不配平（lock %d / unlock %d）⇒ 锁窗配平失败："
                               "configMux.unlock() 只存在于%s（原文件行 %d）⇒ snap(行%d) 不在 lock/unlock 窗口内"
                               % (name, body[s][0], len(lk), len(uk), kind, i, body[s][0]))
            elif len(uk) < len(lk):
                bad.append("%s:%d 函数体内 snap 之后没有 configMux.unlock() ⇒ 持锁发布（锁区间含 swap）" % (name, body[p][0]))
            else:
                bad.append("%s:%d lock/unlock 不配平（lock %d / unlock %d）⇒ 锁窗配平失败（多余 unlock，配对断裂）"
                           % (name, body[s][0], len(lk), len(uk)))
            continue
        wins, unclosed, orphans = windows(lk, uk)
        if unclosed or orphans or len(wins) * 2 != len(lk) + len(uk) - 2 * len(set(lk) & set(uk)):
            bad.append("%s:%d lock/unlock 计数配平但配对断裂 ⇒ 锁窗配平失败（孤儿 unlock %d / 未闭合深度 %d）"
                       % (name, body[s][0], orphans, unclosed))
            continue
        win = [(o, c) for o, c in wins if o < s < c]
        if len(win) != 1:
            if wins and any(c < s for o, c in wins) and any(k > s for k in lk):
                bad.append("%s:%d 早开早关 ⇒ snap(行%d) 落在已闭合锁窗之外、其后又另起新锁窗（配平窗口 %d 个）"
                           "⇒ 锁外拍快照（撕裂读，旧尺 '历史上 lock 过' 判据在此形失效）" % (name, body[s][0], body[s][0], len(wins)))
            elif any(k < s for k in uk):
                bad.append("%s:%d snapNowLocked 落在 configMux.unlock() 之后 ⇒ 拍快照在锁外（撕裂读，锁内拍这条不成立）" % (name, body[s][0]))
            else:
                bad.append("%s:%d snapNowLocked 之前没有任何配平锁窗 ⇒ 拍快照不在锁内（撕裂读）" % (name, body[s][0]))
            continue
        o, c = win[0]
        if p <= c:
            bad.append("%s: publish(行%d) 落在 unlock(行%d) 之前 ⇒ 发布搬回锁内，锁区间含 swap" % (name, body[p][0], body[c][0]))
            continue
        if any(c < k < p for k in lk):
            bad.append("%s: unlock(行%d) 与 publish(行%d) 之间又出现 configMux.lock() ⇒ 重新持锁发布" % (name, body[c][0], body[p][0]))
            continue
        inside = [k for k in sn if o < k < c]
        if len(inside) != 1:
            bad.append("%s: 同一锁窗口(%d,%d)内 snap 计 %d 个 ≠ 1 ⇒ 窗内锚点歧义，'锁内拍快照' 钉不住"
                       % (name, body[o][0], body[c][0], len(inside)))
            continue
        print("  site %-16s tunnel.cj lock=%d snap=%d unlock=%d publish=%d 锁窗数=%d "
              "顺序 lock < snapNowLocked < unlock < publish 成立"
              % (name, body[o][0], body[s][0], body[c][0], body[p][0], len(wins)))
    missing = sorted(WANT - set(sites))
    extra = sorted(set(sites) - WANT)
    if missing:
        bad.append("缺发布站点 %s ⇒ 六处写侧少了一处（teeth 的对应臂会静默没落点，坑 638）" % " ".join(missing))
    if extra:
        bad.append("多出发布站点 %s ⇒ 有新写侧没进臂账/期望集" % " ".join(extra))
    for b in bad:
        print("[BAD] " + b)
    print("发布站点 %d/%d 顺序断链 %d 处（期望集 %s）" % (len(sites), len(WANT), len(bad), " ".join(sorted(WANT))))
    return len(bad)


if __name__ == "__main__":
    if len(sys.argv) != 2:
        print("用法: order191.py <tunnel.cj>"); sys.exit(2)
    sys.exit(1 if check(sys.argv[1]) else 0)
