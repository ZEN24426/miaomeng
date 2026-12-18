#!/bin/bash
# Step 1 收口第二段（接 step1_requeue.sh）：动态腿 NC + S2–S5 哨兵按修好的判据重出一遍，
# 让「完整 NC 记录」的三段（静态 7/7、动态 5、哨兵）出自同一版脚本，而不是新旧混拼。
# 纪律：坑 435 —— 等第一段队列释放 out/.requeue.lock 后才动手；全程串行。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
L=$O/requeue2.log
say(){ echo "[$(date +%H:%M:%S)] $*" | tee -a "$L"; }

mkdir "$O/.requeue2.lock" 2>/dev/null || { echo "FATAL 第二段已在跑"; exit 1; }
trap 'rmdir "$O/.requeue2.lock" 2>/dev/null' EXIT

say "===== requeue2 start（等第一段队列收工）====="
while [ -d "$O/.requeue.lock" ]; do sleep 30; done
[ -d "$O/.baseline.lock" ] && { say "FATAL 基线链又回来了，坑 435"; exit 1; }
pgrep -f 'gate/(gperf|gload|gctl|gstorm|glog|goracle)[.]' >/dev/null && \
    { say "WARN 仍有门禁腿进程在跑，再等 120s"; sleep 120; }

: > "$O/nc_dynamic.log"
step(){ key=$1; want=$2; shift 2
  say "--- START $key"
  # run_gate.sh 的各 ncg* 只 tee 到自己的 nc.g*.log，NC 结论行在 stdout 里；
  # 这里统一收集成一份 nc_dynamic.log，并**按文案断言留痕**（坑 484：只看 rc 会把静默失败记成通过）
  "$@" > "$O/$key.nc.out" 2>&1; local rc=$?
  cat "$O/$key.nc.out" >> "$L"
  grep -E '^NC |^SENTINEL NC|VERDICT:' "$O/$key.nc.out" >> "$O/nc_dynamic.log"
  if grep -q "$want" "$O/nc_dynamic.log"; then
      touch "$O/.done.$key"; say "--- DONE $key rc=$rc"
  else
      say "--- FAIL $key rc=$rc：找不到「$want」（NC 没变红 = 判据没牙，或步骤静默失败）"
  fi
}

# 每条动态 NC 的"必须留痕"断言（坑 484：只看 rc 会把静默失败记成通过）
step ncg7  "NC g7 OK"   "$G/run_gate.sh" ncg7
step ncg8  "NC g8-"     "$G/run_gate.sh" ncg8
step ncg10 "NC g10 OK"  "$G/run_gate.sh" ncg10
step ncg12 "NC g12 OK"  "$G/run_gate.sh" ncg12
step ncsent "SENTINEL NC: OK" "$G/run_gate.sh" ncsent

say "===== requeue2 end  DONE=$(grep -c '^--- DONE' "$L") FAIL=$(grep -c '^--- FAIL' "$L") ====="
# 静态 7/7 已在第一段验过（run_gate.sh ncall 带硬断言），这里只重出最终报告
python3 "$G/gate_report.py" >> "$L" 2>&1; say "gate_report rc=$?"
grep -hE '^--- (DONE|FAIL)' "$L" | tail -12
