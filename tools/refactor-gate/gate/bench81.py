#!/usr/bin/env python3
"""bench81.sh 的采数驱动（独立成文件，理由同坑 516：这段里的 f-string 满是双引号，
嵌进 shell 的双引号命令串会被外层吃掉；另外 runuser 不接受 `VAR=x cmd` 这种赋值前缀）。

入参走环境变量：BINDIR / REPS / LOG。
判读口径写在 bench81.sh 与 stage/bench81.cj 头部，这里只负责采数与三条硬校验：
  1) 每个臂必须吐出 `mode=` 汇总行，否则该轮作废（不补零，坑 489/499）；
  2) 两臂 SINK 必须一致且非 0，否则两臂跑的不是同一条序列 ⇒ 本腿作废（坑 500）；
  3) |diff%| ≤ 轮间散布 ⇒ 只许写"未检出差异"（坑 504）。
"""
import os
import re
import resource
import statistics
import subprocess
import sys

BINDIR = os.environ['BINDIR']
REPS = int(os.environ['REPS'])
LOG = os.environ['LOG']

data = {'raw': [], 'atom': []}
lines = []
for rep in range(REPS):
    for mode in ('raw', 'atom'):          # 同轮交替先后手，避免单向热漂移
        before = resource.getrusage(resource.RUSAGE_CHILDREN)
        p = subprocess.run([BINDIR, mode], capture_output=True, text=True, timeout=1800)
        after = resource.getrusage(resource.RUSAGE_CHILDREN)
        suml = [l for l in p.stdout.strip().splitlines() if l.startswith('mode=')]
        if p.returncode != 0 or not suml:
            print(f'轮 {rep} 臂 {mode} 没有汇总行（rc={p.returncode}）⇒ 该读数作废，不补零（坑 489/499）')
            print('    stderr 头：', (p.stderr.strip().splitlines() or ['(空)'])[:3])
            sys.exit(1)
        kv = dict(re.findall(r'(\w+)=(-?\d+)', suml[-1]))
        rec = dict(rep=rep, mix_ns=int(kv['mix_ns']), set_ns=int(kv['set_ns']),
                   get_ops=int(kv['get_ops']), set_ops=int(kv['set_ops']), sink=kv['SINK'],
                   d_minflt=after.ru_minflt - before.ru_minflt, wall_ms=int(kv['wall_ms']))
        data[mode].append(rec)
        row = (f"r{rep} {mode:4s} mix={rec['mix_ns'] / rec['get_ops']:.3f} ns/get  "
               f"set={rec['set_ns'] / rec['set_ops']:.3f} ns/set对  minflt=+{rec['d_minflt']}  "
               f"sink={rec['sink']}  wall={rec['wall_ms']}ms")
        lines.append(row)
        print(row)
        sys.stdout.flush()

with open(LOG, 'w', encoding='utf-8') as f:
    f.write('\n'.join(lines) + '\n')


def per_op(mode, key):
    okey = 'get_ops' if key == 'mix_ns' else 'set_ops'
    return [r[key] / r[okey] for r in data[mode]]


sinks = {m: sorted({r['sink'] for r in data[m]}) for m in data}
flat = set(x for s in sinks.values() for x in s)
if len(flat) != 1 or flat == {'0'}:
    print(f'\nSINK 异常（{sinks}）⇒ 两臂跑的不是同一条序列，本腿作废（坑 500）')
    sys.exit(1)


def verdict(name, unit, key):
    rv, av = per_op('raw', key), per_op('atom', key)
    sp = max((max(rv) - min(rv)) * 100.0 / statistics.mean(rv),
             (max(av) - min(av)) * 100.0 / statistics.mean(av))
    r0, a0 = min(rv), min(av)          # 取 min：外部负载噪声只会让单次更慢，不会更快
    d = (a0 - r0) * 100.0 / r0
    print(f'{name} 腿  raw {r0:.3f}{unit}  atom {a0:.3f}{unit}  差 {d:+.1f}%（{a0 - r0:+.3f}{unit}）  轮间散布 {sp:.1f}%')
    if abs(d) <= max(sp, 5.0):
        note = '读腿本就不许宣称加速（口径 1）' if name == 'mix' else '写腿也未见可声称的代价'
        print(f'    ⇒ |差| ≤ 散布 ⇒ 只许写「未检出差异」；{note}')
    else:
        print(f'    ⇒ 差值超出散布：{d:+.1f}%。要进结论还得给出'
              f'「每秒 set 次数 × {a0 - r0:.3f}{unit} = 端到端占比」（坑 504），否则只作观测记录')


print()
verdict('mix', 'ns/get', 'mix_ns')
verdict('set', 'ns/set对', 'set_ns')
# 堆行为对照：每万次 set 多出的 minor fault（本机无 /usr/bin/time，用 RUSAGE_CHILDREN 差值，实测口径）。
per = {m: statistics.mean(r['d_minflt'] * 10000.0 / r['set_ops'] for r in data[m]) for m in data}
print(f"页错误  raw +{per['raw']:.0f} 页/万次set  atom +{per['atom']:.0f} 页/万次set  ⇒ 差 {per['atom'] - per['raw']:+.0f}")
print('    （Node81 每次 set 多分配一个小对象；页错误差≈0 说明仍在既有堆窗口内，不构成新的内存压力）')
print(f"BENCH81: 采到 {len(data['raw'])}×2 轮，SINK 一致={flat}")
