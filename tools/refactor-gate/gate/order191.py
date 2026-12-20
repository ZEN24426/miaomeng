#!/usr/bin/env python3
# order191.py —— 批 188（#174）「锁内拍快照、出锁后发布」这条主张的**顺序哨兵**（纯源码形状，不编译）。
#
# 为什么另开一件（本批自己审出来的主盲点，票 26 第 6 项问的正是这个）：本批 src 的主张有两句——
#   ①「六处写侧都补了发布」        ⇒ teeth190a 六臂逐个删发布点，行为面必须红（已证，有牙）；
#   ②「拍快照在锁内、发布在 unlock 之后」⇒ 此前**没有任何机器判据**撑着。
# 行为面对 ② 天然没牙：把 publishSnapshot(snap) 整行搬回 unlock 之前，快照内容一字不变 ⇒ 面 35 条照样绿；
#   而 ② 才是本处置的全部意义——锁区间里只剩纯内存扫描，`AtomicReference.swap` 与后续 retire 都在锁外，
#   读侧才真的"永不排在发布后面"。主张写在注释与记录件里而尺子测不到 = 下批随手一搬就悄悄退化（坑 489 反面：
#   绿证明不了正确）。⇒ 只能用源码形状钉：函数体内 lock < snapNowLocked < unlock < publish，
#   且 unlock 与 publish 之间不得再出现 lock()（重新持锁发布同样是退化）。
#
# 口径：只按顶层 `func` 切函数体，不做 AST；注释行（strip 后以 // 开头）不计入站点——
#   这是**诱饵臂**（order191 C）成立的前提：写一行提到 publishSnapshot 的注释不许把哨兵弄红（票 24 F6 同族）。
import re
import sys

FN = re.compile(r'^(?:public |private |internal |abstract )?func ([A-Za-z_][A-Za-z0-9_]*)')
WANT = {"SetSniffing", "UpdateRules", "UpdateProxies", "UpdateListeners", "UpdateSniffer", "SetMode"}


def funcs(path):
    out, name, start, body = [], None, 0, []
    with open(path, errors="replace") as fh:
        for i, line in enumerate(fh.read().splitlines(), 1):
            m = FN.match(line)
            if m:
                if name:
                    out.append((name, start, body))
                name, start, body = m.group(1), i, []
            if name is not None:
                body.append((i, line))
    if name:
        out.append((name, start, body))
    return out


def code(body, k):
    return body[k][1].strip().startswith("//")


def check(path):
    bad, sites = [], {}
    for name, ln, body in funcs(path):
        idx = [k for k, (i, l) in enumerate(body) if "publishSnapshot(snap)" in l and not code(body, k)]
        if not idx:
            continue
        sites[name] = body[idx[0]][0]
        if len(idx) != 1:
            bad.append("%s: 一个函数里出现 %d 处 publishSnapshot(snap) ⇒ 每处写侧应恰一处，多则锚点歧义" % (name, len(idx)))
            continue
        p = idx[0]
        lk = [k for k, (i, l) in enumerate(body) if "configMux.lock()" in l and not code(body, k)]
        sn = [k for k, (i, l) in enumerate(body) if "snapNowLocked(" in l and not code(body, k)]
        uk = [k for k, (i, l) in enumerate(body) if "configMux.unlock()" in l and not code(body, k)]
        s = max([k for k in sn if k < p], default=None)
        if s is None:
            bad.append("%s:%d publish 之前没有 snapNowLocked ⇒ 发布的 snap 来源不明（对拍锚断了）" % (name, body[p][0]))
            continue
        if not any(k < s for k in lk):
            bad.append("%s:%d snapNowLocked 之前没有 configMux.lock() ⇒ 拍快照不在锁内（撕裂读）" % (name, body[s][0]))
        u = min([k for k in uk if k > s], default=None)
        if u is None:
            if any(k < s for k in uk):
                bad.append("%s:%d snapNowLocked 落在 configMux.unlock() 之后 ⇒ 拍快照在锁外（撕裂读，锁内拍这条不成立）" % (name, body[s][0]))
            else:
                bad.append("%s:%d 函数体内 snap 之后没有 configMux.unlock() ⇒ 持锁发布（锁区间含 swap）" % (name, body[p][0]))
            continue
        if u > p:
            bad.append("%s: publish(行%d) 落在 unlock(行%d) 之前 ⇒ 发布搬回锁内，锁区间含 swap" % (name, body[p][0], body[u][0]))
            continue
        if any(u < k < p for k in lk):
            bad.append("%s: unlock(行%d) 与 publish(行%d) 之间又出现 configMux.lock() ⇒ 重新持锁发布" % (name, body[u][0], body[p][0]))
    missing = sorted(WANT - set(sites))
    extra = sorted(set(sites) - WANT)
    if missing:
        bad.append("缺发布站点 %s ⇒ 六处写侧少了一处（teeth 的对应臂会静默没落点，坑 638）" % " ".join(missing))
    if extra:
        bad.append("多出发布站点 %s ⇒ 有新写侧没进臂账/期望集" % " ".join(extra))
    for n in sorted(sites):
        print("  site %-16s tunnel.cj:%d 顺序 lock < snapNowLocked < unlock < publish 成立" % (n, sites[n]))
    for b in bad:
        print("[BAD] " + b)
    print("发布站点 %d/%d 顺序断链 %d 处（期望集 %s）" % (len(sites), len(WANT), len(bad), " ".join(sorted(WANT))))
    return len(bad)


if __name__ == "__main__":
    if len(sys.argv) != 2:
        print("用法: order191.py <tunnel.cj>"); sys.exit(2)
    sys.exit(1 if check(sys.argv[1]) else 0)
