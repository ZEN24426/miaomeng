# mb193 的判定尺（从 mb193.sh 抽出成独立件）：反证腿 teeth193.sh 必须复用同一把尺，
# 否则「牙是在另一把尺上试的」，正式腿的绿没有对照（坑 640 同族：判定口径必须同源）。
# 用法：mb193judge.py <逐臂读数日志>；退出码 0=绿、1=红（判定行一律以 MB193: 起头）。
import io, re, statistics, sys
RESOLVE = 3.0
lines = [l.strip() for l in io.open(sys.argv[1], encoding='utf-8')]
arms, sinks = {}, []
for l in lines:
    m = re.match(r'arm=(\w+) r=(\d+) conns=(-?\d+) nsconn=(-?\d+) pub=(-?\d+) acc=(-?\d+)$', l)
    if m:
        # 每读 = (nsconn, acc, pub, rep, conns)
        arms.setdefault(m.group(1), []).append(
            (int(m.group(4)), int(m.group(6)), int(m.group(5)), int(m.group(2)), int(m.group(3))))
    elif l.startswith('SINK='):
        sinks.append(l.split('=')[1])
bad = []
kinds = ['lock5', 'load1', 'walklock', 'walksnap', 'crowdl5', 'crowdl1']
missing = [k for k in kinds if k not in arms]
if missing:
    print("MB193: FAIL 缺臂 %s（六臂齐了才有配对差）" % missing)
    sys.exit(1)

def perconn(k):
    # 竞争臂每轮完成的连接数不同 ⇒ 累加值必须除以连接数才是"每连接读数"
    return [r[1] / r[4] for r in arms[k]]

for k in kinds:
    rows = arms[k]
    n = len(rows)
    seq = [r[3] for r in rows]
    if seq != list(range(1, n + 1)):
        bad.append("%s:轮号不连续 %s" % (k, seq))
    if n < 2:
        bad.append("%s:轮数 %d <2 ⇒ 算不出轮间散布" % (k, n))
    if any(r[0] <= 0 for r in rows):
        bad.append("%s:出现 nsconn<=0" % k)
    pc = sorted(set(round(x, 3) for x in perconn(k)))
    if len(pc) != 1:
        bad.append("%s:每连接累加值逐轮不一 %s ⇒ 疑 hoist/序列不稳（坑 500）" % (k, pc))
if not sinks or sinks[0] == '0':
    bad.append("SINK 异常 %s" % sinks)

PAIRS = (('lock5', 'load1', 'plain'), ('walklock', 'walksnap', 'walk'),
         ('crowdl5', 'crowdl1', 'crowd'))
diffs = {}
for a, b, tag in PAIRS:
    qa = round(perconn(a)[0], 3)
    qb = round(perconn(b)[0], 3)
    if qa != qb:
        bad.append("%s:两臂每连接读数不等 %s vs %s ⇒ 比的不是同一件事，配对作废" % (tag, qa, qb))
    else:
        print("  同值 %s: 每连接 acc=%s（两臂一致 ⇒ 只换『怎么拿』，没换『拿到什么』）" % (tag, qa))
    if len(arms[a]) != len(arms[b]):
        bad.append("%s:两臂轮数不等，配对作废" % tag)
        continue
    d = [x[0] - y[0] for x, y in zip(arms[a], arms[b])]
    md, sp = statistics.median(d), max(d) - min(d)
    diffs[tag] = (md, sp)
    verdict = "可测（差 > 轮间极差）" if abs(md) > sp else "未超过噪声底（不显著）"
    print("闸A[%s] 配对差中位 %+.1f ns/连接 vs 轮间极差 %d ⇒ %s；逐轮差 %s"
          % (tag, md, sp, verdict, [round(x, 1) for x in d]))

if 'walk' in diffs and 'plain' in diffs:
    wk = max(statistics.median([r[0] for r in arms['walklock']]),
             statistics.median([r[0] for r in arms['walksnap']]))
    share = 100.0 * abs(diffs['walk'][0]) / wk if wk else 0.0
    print("闸B walk 对：差值占取表读数 %.2f%%（%.0f/%.0f ns/连接）轮间极差 %d ⇒ 含遍历的读路径分辨不出取锁差"
          % (share, abs(diffs['walk'][0]), wk, diffs['walk'][1]))
    if share > 10.0:
        bad.append("闸B:walk 对差值占单臂读数 %.1f%% >10%% ⇒ 尺子分不清取表与取锁，需重做" % share)

for k in ('crowdl5', 'crowdl1'):
    pubs = [r[2] for r in arms[k]]
    conns = [r[4] for r in arms[k]]
    if any(p <= 0 or p == -2 for p in pubs):
        bad.append("%s:pub=%s ⇒ 发布线程没起来或没退净，竞争档作废（不许记成无差异）" % (k, pubs))
    elif min(pubs) < 200:
        bad.append("%s:pub=%s <200 ⇒ 发布节奏没建立，竞争档两臂不可比" % (k, pubs))
    print("  %s 发布次数 %s 完成连接 %s（定速 200µs 档 = 现树最不利的竞争上界）" % (k, pubs, conns))

print("  读数 ns/连接：" + "  ".join(
    "%s=%.1f(极差%d)" % (k, statistics.median([r[0] for r in arms[k]]),
                         max(r[0] for r in arms[k]) - min(r[0] for r in arms[k]))
    for k in kinds))
if not diffs:
    print("MB193: FAIL 三对配对全作废，算不出上界")
    sys.exit(1)
best = max(md for md, sp in diffs.values())
for T, lab in ((10000, '10µs(最乐观)'), (100000, '100µs'), (1000000, '1ms')):
    print("  占比档 T=%s/连接（假设值，本腿无实测出处）⇒ 最多省 %.3f%%" % (lab, 100.0 * best / T))
pct10 = 100.0 * best / 10000
gate = "低于 gperf 分辨力 ⇒ 本批不动数据面（红线① 前提不成立）" if pct10 < RESOLVE \
    else "最乐观档已超 gperf 分辨力 ⇒ 可按工单 §4 施工"
print("闸门：上界 %.0f ns/连接 在 T=10µs 档 = %.3f%% vs 门限 %.1f%% ⇒ %s" % (best, pct10, RESOLVE, gate))
if bad:
    print("MB193: FAIL " + " | ".join(bad))
    sys.exit(1)
print("MB193: OK 六臂齐、每连接同值自证通过、上界 %.0f ns/连接（%s）" % (best, gate))
