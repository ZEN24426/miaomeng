#!/usr/bin/env python3
"""一次性复核（不进仓、不动 order191.log）：用 lock/unlock 配平扫描验六函数的
snap 是否落在同一锁窗口内、publish 是否落在窗口外。补 order191.py 的 F1/F2/F3 三个洞。"""
import re
import sys

sys.path.insert(0, "/home/zen/MiaoMeng/miaomeng/tools/refactor-gate/gate")
from lex_strip import strip_cj  # 与 nc190/nc191 同一把剥离器（消 F1/F2）

FN = re.compile(r'^(?:\w+ )*func ([A-Za-z_][A-Za-z0-9_]*)')  # 任意修饰符序列（消 F8）
WANT = {"SetSniffing", "UpdateRules", "UpdateProxies", "UpdateListeners", "UpdateSniffer", "SetMode"}
path = sys.argv[1]

raw = open(path, errors="replace").read()
lines = raw.splitlines()
# 剥离注释后逐行对齐（strip_cj 返回 (文本, ...)），保证"是否真代码"用剥离口径、"行号回显"用原文件口径
stripped = strip_cj(raw)[0].splitlines()
assert len(stripped) == len(lines), f"剥离后行数漂移 {len(stripped)} vs {len(lines)}"

out, name, start, body = [], None, 0, []
for i, line in enumerate(lines, 1):
    if FN.match(line):
        if name:
            out.append((name, start, body))
        name, start, body = FN.match(line).group(1), i, []
    if name is not None:
        body.append((i, stripped[i - 1]))
if name:
    out.append((name, start, body))

bad, sites = [], {}
for name, ln, body in out:
    pub = [k for k, (i, l) in enumerate(body) if "publishSnapshot(snap)" in l]
    if not pub:
        continue
    sites[name] = ln + body[pub[0]][0] - ln
    if len(pub) != 1:
        bad.append(f"{name}: publish x{len(pub)}")
        continue
    p = pub[0]
    lk = [k for k, (i, l) in enumerate(body) if "configMux.lock()" in l]
    uk = [k for k, (i, l) in enumerate(body) if "configMux.unlock()" in l]
    sn = [k for k, (i, l) in enumerate(body) if "snapNowLocked(" in l]
    s = max([k for k in sn if k < p], default=None)
    if s is None:
        bad.append(f"{name}: publish 前无 snap")
        continue
    # 配平扫描：深度 1 的锁窗口 [open, close)，snap 必须在窗口内、publish 必须在窗口外
    depth, wins = 0, []
    for k in sorted([x for x in lk + uk]):
        if k in lk:
            if depth == 0:
                op = k
            depth += 1
        else:
            depth -= 1
            if depth == 0:
                wins.append((op, k))
    win = [(o, c) for o, c in wins if o < s < c]
    if not win:
        bad.append(f"{name}: snap(行{body[s][0]}) 不在任何 lock/unlock 配平窗口内 ⇒ 锁外拍快照")
        continue
    o, c = win[0]
    later = [x for x in wins if x[0] > c and x[0] < p]
    if p <= c:
        bad.append(f"{name}: publish(行{body[p][0]}) 在 unlock(行{body[c][0]}) 之前 ⇒ 持锁发布")
    if any(o < k < c for k in sn if k != s):
        bad.append(f"{name}: 同一锁窗口内有多个 snap")
    print(f"  {name:16s} tunnel.cj lock={body[o][0]} snap={body[s][0]} unlock={body[c][0]} "
          f"publish={body[p][0]}  锁窗数={len(wins)} 窗口后到 publish 前的 lock 数="
          f"{len([k for k in lk if c < k < p])}  后续锁窗={len(later)}")

print(f"站点 {len(sites)}/6 缺失={sorted(WANT - set(sites))} 多出={sorted(set(sites) - WANT)} 断链={len(bad)}")
for b in bad:
    print("[BAD] " + b)
sys.exit(1 if bad or len(sites) != 6 else 0)
