#!/bin/bash
# Step 1 收口第四段：只重出性能腿 G4/G5/G6（第三段的 gperf 是我在脚本运行中改代码，
# 坑 487/488 两条修都在文件前 40 行，bash 按字节偏移惰性读取 ⇒ 那一轮的后续解析不可信，
# 我把它杀了（rc=137 已入 requeue3.log），这里从干净进程重新采一遍）。
# 之后重出汇总报告。前一段已拿到的产物不动：load.b{1,2}.json（健康段口径）、
# oracle.b{1,2}.json（goracle mode 修后）、flood/storm/glog、静态 NC 7/7、动态 NC 5/5、哨兵。
# 纪律：坑 435 不与套跑并发；坑 454 串行；坑 484 root 属主必须为 0。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
L=$O/requeue4.log

say(){ echo "[$(date +%H:%M:%S)] $*" | tee -a "$L"; }
mkdir "$O/.requeue4.lock" 2>/dev/null || { echo "FATAL 第四段已在跑"; exit 1; }
trap 'rmdir "$O/.requeue4.lock" 2>/dev/null' EXIT

say "===== requeue4 start ====="
for lk in "$O/.requeue.lock" "$O/.requeue2.lock" "$O/.requeue3.lock" "$O/.baseline.lock"; do
  while [ -d "$lk" ]; do say "等 $lk 释放"; sleep 30; done
done
pgrep -f 'gate/(gperf|gload|gctl|gstorm|glog|goracle)[.]' >/dev/null && \
    { say "WARN 仍有门禁腿进程，再等 120s"; sleep 120; }
nroot=$(find "$G" -xdev -user root | wc -l)
[ "$nroot" = 0 ] || { say "FATAL 门禁目录有 $nroot 个 root 属主文件（坑 484）"; exit 1; }

# 清场：只杀自家台架进程，绝不碰在线 harbor.service / harbor-core / charon
for pid in $(ss -ltnp 2>/dev/null | grep -E ':(1909[0-9]|1890[2-9]|1891[0-9]|1896[0-9])\b' \
             | grep -oP 'pid=\K[0-9]+' | sort -u); do
  if tr '\0' ' ' < "/proc/$pid/cmdline" 2>/dev/null | grep -q 'cjtmp/gate'; then
    say "  清场：杀台架孤儿 $pid $(tr '\0' ' ' <"/proc/$pid/cmdline" | cut -c1-64)"
    kill -9 "$pid" 2>/dev/null
  fi
done
pkill -9 -f 'udpprobe[.]py echo --port 189' 2>/dev/null
pkill -9 -f 'origin_put169[.]py' 2>/dev/null
sleep 2

say ">>> START gperf  cmd: bash $G/gperf.sh baseline"
bash "$G/gperf.sh" baseline >> "$L" 2>&1; rc=$?
[ -f "$O/perf.baseline.json" ] || { say ">>> FAIL gperf rc=$rc 缺产物 perf.baseline.json"; exit 1; }
say ">>> DONE gperf rc=$rc 产物 perf.baseline.json"
touch "$O/.done4.gperf"

say ">>> START bcmp（全腿自洽，用修好的分类器）"
python3 "$G/baseline_cmp.py" --legs g7,g8,g10,g11,g12 --tags b1,b2 >> "$L" 2>&1
say ">>> DONE bcmp rc=$?（非零=腿不自洽，报告照出）"
touch "$O/.done4.bcmp"

say ">>> START report"
python3 "$G/gate_report.py" >> "$L" 2>&1; say ">>> DONE report rc=$?"
touch "$O/.done4.report"
say "===== requeue4 end  DONE=$(grep -c '>>> DONE' "$L") FAIL=$(grep -c '>>> FAIL' "$L") ====="
grep -hE '>>> (DONE|FAIL)|HOLLOW|PERF 自洽|ABORT|requeue4 end' "$L" | tail -12
