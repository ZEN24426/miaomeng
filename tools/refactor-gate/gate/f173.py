#!/usr/bin/env python3
"""批 173 取证汇总：把链日志/NC/静态门禁/工件数字一次性打出来，供文档四件直接抄（避免手抄错数）。
只读，不改任何文件。用法：python3 f173.py
"""
import json
import os
import re
import subprocess

O = '/home/zen/cjtmp/gate/out'
A = '/home/zen/MiaoMeng/artifacts'


def read(p):
    try:
        with open(p, encoding='utf-8', errors='replace') as f:
            return f.read()
    except FileNotFoundError:
        return ''


def line(*a):
    print(*a)


# 1) 全量三轮
g0 = read(O + '/g0.log')
rounds = re.findall(r'^(round\d+) rc=(-?\d+) exc=(\d+) pass=(\d+) fail=(\d+) (\d\d:\d\d:\d\d)', g0, re.M)
line('== 全量 g0 ==')
for r in rounds:
    line('  ', ' '.join(r))
line('  g0.log 里的 FAIL 摘录行数 =', len([l for l in g0.splitlines() if l.startswith('FAIL')]))

# 2) NC177 三臂
nc = read(O + '/nc177.log')
line('== NC177 ==')
for blk in re.split(r'^== NC-', nc, flags=re.M)[1:]:
    arm = blk[0]
    passes = re.findall(r'pass=(\d+) fail=(\d+)\s+fail行=(\d+)', blk)
    red = [p for p in passes if int(p[1]) > 0]
    line('  臂 %s：趟数=%d 红趟=%d 首趟读数=%s' % (arm, len(passes), len(red), passes[:1]))
line('  标记行：', re.findall(r'^NC177: \w+', nc, re.M))
line('  还原自证次数 =', nc.count('还原已自证'), 'FATAL 行数 =', len(re.findall(r'^FATAL', nc, re.M)))

# 3) 链自身
st = read(O + '/step177.log')
line('== 链 step177 ==')
line('  标记行：', re.findall(r'^STEP177: .*', st, re.M))
for l in st.splitlines():
    if '全量面' in l or 'G1' in l or 'G2' in l or 'G3' in l or 'lock' in l.lower():
        line('  |', l.strip())

# 4) 静态门禁数字
#    ⚠ 口径：G1 的 734→730 那 −4 来自批 170 的 #79，不是本批——本批要证的是「零增减」，
#    凭据是改动件自身（log.cj 两态 .lock() 皆 0）+ `git diff` 里 lock/Mutex 命中 0，而不是跨批抄数。
try:
    b = json.load(open(O + '/baseline.json'))
    c = json.load(open(O + '/facts.177.json'))
    note = {'lock_total': '（差值来自批 170 #79，本批零增减另见下方 diff 自证）',
            'mutex_total': '（差值来自批 170 #79，本批零增减另见下方 diff 自证）'}
    for k in ('lock_total', 'mutex_total', 'files', 'lines', 'packages', 'fqn_reflection_sites'):
        v = c.get(k)
        n = len(v) if isinstance(v, list) else v
        bv = len(b.get(k)) if isinstance(b.get(k), list) else b.get(k, 0) or 0
        line('  %-22s 本批实测 %s（Step1 基线 %s，差 %+d）%s' % (k, n, bv, n - bv, note.get(k, '')))
    line('  boundary_violations  本批实测 %d 条（Step1 基线 %d 条，#71 未变）'
         % (len(c.get('boundary_violations', [])), len(b.get('boundary_violations', []))))
except FileNotFoundError as e:
    line('  缺 facts 件：', e)
K = '/home/zen/MiaoMeng/miaomeng'
d = subprocess.run(['git', '-C', K, 'diff', '-U0', '--', 'src/log/log.cj'],
                   capture_output=True, text=True).stdout
line('  本批 diff 里 lock/Mutex 命中 =', len(re.findall(r'(?i)lock|mutex', d)),
     '（0 ⇒ G1 零增减的直接证明）')
old = subprocess.run(['git', '-C', K, 'show', 'HEAD:src/log/log.cj'], capture_output=True, text=True).stdout
new = read(K + '/src/log/log.cj')
line('  log.cj 两态 .lock() = %d → %d；行数 %d → %d（净 %+d，全仓 lines 同此增量）'
     % (old.count('.lock()'), new.count('.lock()'), len(old.splitlines()), len(new.splitlines()),
        len(new.splitlines()) - len(old.splitlines())))

# 5) 工件
line('== 工件 ==')
for pair in ('harbor-core-linux-x86_64', 'miaomeng-cli-linux-x86_64'):
    new = os.path.join(A, 'beta1', pair)
    old = os.path.join(A, 'pre173', pair)
    if not (os.path.exists(new) and os.path.exists(old)):
        line('  %s：工件或 pre173 档缺失' % pair)
        continue
    ns, os_ = os.path.getsize(new), os.path.getsize(old)
    h = subprocess.check_output(['sha256sum', new]).split()[0].decode()
    m = subprocess.check_output(['md5sum', new]).split()[0].decode()
    line('  %s  %d -> %d (%+d)  sha256 %s  md5 %s' % (pair, os_, ns, ns - os_, h, m))

    def secs(p):
        d = {}
        out = subprocess.check_output(['size', '-A', p], text=True)
        for ln in out.splitlines():
            t = ln.split()
            if len(t) >= 2 and t[1].isdigit():
                d[t[0]] = int(t[1])
        return d
    so, sn = secs(old), secs(new)
    diff = [(k, sn.get(k, 0) - so.get(k, 0)) for k in set(so) | set(sn)]
    diff = [(k, v) for k, v in diff if v]
    diff.sort(key=lambda x: -abs(x[1]))
    line('    段差：', ', '.join('%s %+d' % (k, v) for k, v in diff[:8]) or '（无段间差异）')

# 6) bench95 归因（配对差值，按坑 454 同轮）
line('== bench95 配对差值 ==')
b = read(O + '/bench95.172.log').splitlines()
legs = []
cur = []
for l in b:
    if l.startswith('round='):
        cur.append(dict(kv.split('=') for kv in l.split()[1:]))
    elif l.startswith('# ---') and cur:
        legs.append(cur)
        cur = []
if cur:
    legs.append(cur)
for i, leg in enumerate(legs):
    def pair(a, c):
        return [int(r[c]) - int(r[a]) for r in leg if a in r and c in r]
    d1 = pair('padto', 'tabint')
    line('  腿%d tabint-padto：%s（同号=%s）' % (i, d1, len(set(x > 0 for x in d1)) == 1))
    if 'colorint' in leg[0]:
        line('     colorint-colorcur：%s（同号=%s）' % (pair('colorcur', 'colorint'),
                                              len(set(x > 0 for x in pair('colorcur', 'colorint'))) == 1))
        line('     color1p-colorcur：%s（同号=%s）' % (pair('colorcur', 'color1p'),
                                             len(set(x > 0 for x in pair('colorcur', 'color1p'))) == 1))
        line('     flush-noflush：%s' % pair('noflush', 'flush'))
line('== 面计数 ==')
line('  177A 冒烟读数：', re.findall(r'177A pass=\d+ fail=\d+', st))
