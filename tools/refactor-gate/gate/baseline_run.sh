#!/bin/bash
# Step 1 验收编排：全部腿在 de040cf 上连跑 2 次出基线 JSON（计划 §Step 1 验收）。
# 纪律：整条链必须串行（坑 435 绝不并发套跑；坑 454 只认同轮配对）；
#      单腿 RED 是"发现"不是"跑挂了"——只要落出 JSON 就算这步完成，红由汇总判读决定。
# 用法：baseline_run.sh            顺序跑完（已完成的步自动跳过）
#      FORCE=1 baseline_run.sh     无视 .done.* 重跑
#      G0=1 baseline_run.sh        末尾追加全量 verify 3 轮（最长，独占机器）
#      baseline_run.sh status      看进度
set -u
G=/home/zen/cjtmp/gate
O=$G/out
L=$O/baseline_run.log
LOCK=$O/.baseline.lock

if [ "${1:-run}" = status ]; then
    tail -30 "$L" 2>/dev/null
    echo "-- done 标记: $(ls "$O"/.done.* 2>/dev/null | wc -l)"; exit 0
fi

mkdir "$LOCK" 2>/dev/null || { echo "FATAL 已有基线串跑在跑（$LOCK）"; exit 1; }
trap 'rmdir "$LOCK" 2>/dev/null' EXIT
pgrep -f 'verify/target/release/bin/main|gate/out/g0-cli' >/dev/null && \
    { echo "FATAL 检测到套跑进程，坑 435 禁止并发"; exit 1; }

[ -f "$L" ] || : > "$L"
echo "########## baseline_run start $(date -Is) head=$(git -C /home/zen/MiaoMeng/miaomeng rev-parse --short HEAD 2>/dev/null)" | tee -a "$L"

step(){ key=$1; shift
    if [ "${FORCE:-0}" != 1 ] && [ -f "$O/.done.$key" ]; then
        echo "--- SKIP $key（已完成 $(stat -c %y "$O/.done.$key" | cut -d. -f1)）" | tee -a "$L"; return 0
    fi
    echo "--- START $key $(date -Is)  cmd: $*" | tee -a "$L"
    "$@" 2>&1 | tee -a "$L"
    rc=${PIPESTATUS[0]}
    art=$(cat "$O/.art.$key" 2>/dev/null)
    verdict=$(tail -80 "$L" | grep -oE '[A-Z]+ VERDICT: [A-Z]+|VERDICT: [A-Z]+' | tail -1)
    if [ -n "$art" ] && [ -f "$art" ]; then
        touch "$O/.done.$key"
        echo "--- DONE $key rc=$rc ${verdict:-无verdict} $(date -Is)" | tee -a "$L"
    elif [ -z "$art" ] && [ "$rc" -eq 0 ]; then
        touch "$O/.done.$key"
        echo "--- DONE $key rc=0（无 JSON 产物，按退出码认定）${verdict:+$verdict} $(date -Is)" | tee -a "$L"
    else
        echo "--- FAIL $key rc=$rc 且缺产物 ${art:-（该步无产物声明）} $(date -Is)" | tee -a "$L"
        return 1
    fi
}

art(){ echo "$1" > "$O/.art.$2"; }

# ---- 动态腿：连跑 2 次自洽 ----
art "$O/storm.b1.json"    g7b1; art "$O/storm.b2.json"    g7b2
art "$O/flood.b1.json"    g8b1; art "$O/flood.b2.json"    g8b2
art "$O/glog.b1.json"     g10b1; art "$O/glog.b2.json"    g10b2
art "$O/load.b1.json"     g11b1; art "$O/load.b2.json"    g11b2
art "$O/oracle.b1.json"   g12b1; art "$O/oracle.b2.json"  g12b2

step g7b1  "$G/run_gate.sh" g7 b1
step g7b2  "$G/run_gate.sh" g7 b2
step g8b1  "$G/run_gate.sh" g8 b1
step g8b2  "$G/run_gate.sh" g8 b2
step g10b1 "$G/run_gate.sh" g10 b1
step g10b2 "$G/run_gate.sh" g10 b2
step g11b1 "$G/run_gate.sh" g11 b1
step g11b2 "$G/run_gate.sh" g11 b2
# G12 第一趟写基线（差异清单入档），第二趟必须与基线自洽
step g12b1 "$G/run_gate.sh" g12w b1
step g12b2 "$G/run_gate.sh" g12 b2

# ---- 两次基线自洽：结构键一致、时序同量级、verdict 不骑墙、判据非空洞 ----
art "" bcmp
step bcmp python3 "$G/baseline_cmp.py" --legs g7,g8,g10,g11,g12 --tags b1,b2

# ---- 静态腿 + 哨兵：自洽 2 次 + NC ----
art "$O/baseline.json" sb1
step sb1   "$G/run_gate.sh" baseline
art "" sb2
step sb2   "$G/run_gate.sh" ncall
art "" snc
step snc   "$G/run_gate.sh" ncsent

# ---- 性能腿 G4/G5/G6 ----
art "$O/perf.baseline.json" gperf
step gperf "$G/gperf.sh" baseline

# ---- 全量 verify 3 轮（默认不跑，G0=1 追加；机器独占）----
if [ "${G0:-0}" = 1 ]; then
    art "$O/g0.log" g0
    step g0 "$G/run_gate.sh" g0
fi

echo "########## baseline_run end $(date -Is)  done=$(ls "$O"/.done.* 2>/dev/null | wc -l)" | tee -a "$L"
grep -hE '^--- (DONE|FAIL|SKIP)' "$L" | tail -25
