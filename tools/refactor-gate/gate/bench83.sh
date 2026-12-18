#!/bin/bash
# #83 的定量腿：编译并跑 stage/bench83.cj，把「toString 内容比较 vs ordinal 整数比较」的单次单价摊开。
# 纪律：坑 435/454 —— 性能腿在跑时不得编译、不得插 CPU 密集进程；本腿自己也算 CPU 密集，故同样开头有闸。
# 判读口径（先写死）：
#   1) 只有 |diff_pct| 明显大于轮间散布，才允许说「省了 X ns/次」；
#   2) 说得出 ns/次 但说不出「每秒比较次数 × 单价 = 端到端占比」，就仍然不许写进性能承诺（坑 504）；
#   3) SINK 必须非 0 且各轮相同，否则说明比较被优化掉/序列不稳定，本轮作废（坑 500）。
set -u
S=/home/zen/cjtmp/stage
O=/home/zen/cjtmp/gate/out
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

if pgrep -f 'gate/(gperf|glog|gload|gctl|gstorm)[.]' >/dev/null || pgrep -f 'glog\.py --bin' >/dev/null; then
  echo "ABORT：性能腿在跑 ⇒ 本腿（含编译）不得插进去"; exit 1
fi
[ -w "$S" ] || { echo "ABORT：stage 不可写（属主 $(stat -c %U:%G "$S")）⇒ 编译必失败，与本腿要测的无关（坑 484）"; exit 1; }
# 本脚本靠 runuser 降权到 zen 去调 cjc，而 runuser 只有 root 能用。以 zen 启动时每条 run() 都返回
# 「may not be used by non-root users」，那消息里没有 'error' 字样 ⇒ 下面的分支会把它打印成
# 「编译失败 ⇒ 不可判定」，把启动方式错读成被测形状的结论（坑 489/508 同形）。
[ "$(id -u)" = 0 ] || { echo "ABORT：必须以 root 启动本脚本（内部自行 runuser 到 zen），当前 uid=$(id -u)"; exit 1; }

out=$(run "cjc $S/bench83.cj -o $S/bench83.bin" 2>&1); rc=$?
plain=$(echo "$out" | sed -e 's/\x1b\[[0-9;]*m//g')
if [ "$rc" != 0 ]; then
  echo "编译失败 ⇒ 本腿不可判定（写法/环境问题，不是被测特性）"
  echo "$plain" | grep -E 'error|runuser|permission|No such' | head -6 | sed 's/^/    /'
  echo "    （原始输出头，别只靠 grep：环境类失败常没有 'error' 字样）"
  echo "$plain" | head -4 | sed 's/^/    /'
  exit 1
fi
chown zen:zen "$S/bench83.bin" 2>/dev/null

run "$S/bench83.bin" | tee "$O/bench83.run.log" | tail -8
rc2=${PIPESTATUS[0]}
runuser -u zen -- python3 - "$O/bench83.run.log" <<'PY'
import io, re, statistics, sys
rows = [l for l in io.open(sys.argv[1], encoding='utf-8') if l.startswith('r')]
sink = [l.split('=')[1].strip() for l in io.open(sys.argv[1], encoding='utf-8') if l.startswith('SINK')]
if not rows:
    print("无逐轮读数 ⇒ 本腿作废"); sys.exit(1)
strn, ordn, diffs = [], [], []
for l in rows:
    m = re.search(r'str_nsop=(-?\d+) ord_nsop=(-?\d+) diff_pct=(-?\d+)', l)
    if not m:
        print(f"这行提不出三元组 ⇒ 作废：{l.strip()}"); sys.exit(1)
    strn.append(int(m.group(1))); ordn.append(int(m.group(2))); diffs.append(int(m.group(3)))
if len(set(sink)) != 1 or sink[0] == '0':
    print(f"SINK 异常（{sink}）⇒ 比较可能被 hoist 或序列不稳定，本腿作废（坑 500）"); sys.exit(1)
spread = max(diffs) - min(diffs)
md = statistics.mean(diffs)
print(f"轮数={len(rows)}  str {[round(x,1) for x in strn]} ns/op  ord {[round(x,1) for x in ordn]} ns/op")
print(f"配对差均值 {md:+.1f}%  轮间极差 {spread}%  ⇒ " + (
    "差值淹没在轮间散布里 ⇒ 只许说「未检出差异」，不许写加速（坑 504）" if abs(md) <= max(spread, 5)
    else f"可声称单次比较省 {(statistics.mean(strn)-statistics.mean(ordn)):.1f} ns（仍须换算成端到端占比才可进承诺）"))
PY
rc3=$?
rm -f "$S/bench83.bin"
echo "BENCH83 rc=run${rc2}/judge${rc3}"
exit $rc3
