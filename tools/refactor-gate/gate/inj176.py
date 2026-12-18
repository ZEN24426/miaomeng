import sys

# 176A 面的注入器（三条反向对照各打在一个**可观测**失误上）。
# 独立成文件的原因（坑 516/526）：注入源码若穿过外层 bash 的双引号串，反引号/$/引号都是 payload，
# "注入没落地"会被下游读成"面没牙"。本件自检锚点计数，任何一条不唯一就非零退出并出声。
# 用法：inj176.py <A|B|C> <log.cj 路径>
arm, p = sys.argv[1], sys.argv[2]
s = open(p, encoding='utf-8').read()

# A) 删掉缓存 ⇒ 退回"每条日志一次 getenv"。176A.cache-ignores-* 三条必须红。
A_OLD = '''    if (cached != 0) {
        return cached == 1
    }
'''
A_NEW = '''    if (cached == 0 && false) {
        return cached == 1
    }
'''
# B) 短路掉显式开关通道 ⇒ 176A.set-true-wins / set-true-beats-force-0 必须红。
B_OLD = '''    if (colorsRef.load()) {
        return true
    }
'''
B_NEW = '''    if (colorsRef.load() && false) {
        return true
    }
'''
# C) 未决时的兜底写反（2=关 → 1=开）⇒ 176A.env-absent-default-off 必须红。
C_OLD = '''    var resolved: UInt32 = 2
'''
C_NEW = '''    var resolved: UInt32 = 1
'''

cases = {'A': (A_OLD, A_NEW), 'B': (B_OLD, B_NEW), 'C': (C_OLD, C_NEW)}
if arm not in cases:
    print('inj176: 未知臂 %r（只认 A/B/C）' % arm)
    sys.exit(2)
old, new = cases[arm]
n = s.count(old)
if n != 1:
    print('inj176: 臂 %s 的锚点出现 %d 次（须恰为 1）⇒ 拒绝注入，别把"没改到"当成"没变红"' % (arm, n))
    sys.exit(3)
open(p, 'w', encoding='utf-8').write(s.replace(old, new))
print('inj176: 臂 %s 已落地' % arm)
