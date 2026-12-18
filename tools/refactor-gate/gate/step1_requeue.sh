#!/bin/bash
# Step 1 收口补跑队列（工单 #73）：串跑里被判据/参数缺陷污染的腿按新口径重跑，再自洽比对 + 出报告。
# 纪律：坑 435 —— 绝不与 baseline_run.sh 并发，故先等 out/.baseline.lock 释放再动手；
#      坑 454 —— 全部串行，同一时刻只有一条腿在测；
#      坑 484 —— 开工前必须 root 属主文件为 0（run_gate.sh 的 ncall/nc 已硬断言）。
# 用法：step1_requeue.sh [start|status]
set -u
G=/home/zen/cjtmp/gate
O=$G/out
L=$O/requeue.log
LOCK=$O/.baseline.lock
RROOT=/home/zen/MiaoMeng/miaomeng

say(){ echo "[$(date +%H:%M:%S)] $*" | tee -a "$L"; }
if [ "${1:-run}" = status ]; then tail -25 "$L" 2>/dev/null; exit 0; fi

mkdir "$O/.requeue.lock" 2>/dev/null || { echo "FATAL 补跑队列已在跑（$O/.requeue.lock）"; exit 1; }
trap 'rmdir "$O/.requeue.lock" 2>/dev/null' EXIT

say "===== requeue start（等基线链释放锁）====="
while [ -d "$LOCK" ]; do sleep 30; done
pgrep -f 'gate/run_gate.sh g0|verify/target/release/bin/main' >/dev/null && \
    { say "FATAL 仍有套跑/g0 在跑，坑 435 禁止并发"; exit 1; }
nroot=$(find "$RROOT" -xdev -user root -not -path '*/.git/*' -not -path '*/target/*' 2>/dev/null | wc -l)
[ "$nroot" = 0 ] || { say "FATAL 内核树有 $nroot 个 root 属主文件（坑 484）"; exit 1; }
say "锁已释放，root 属主文件=0，开工"

# 步间清场：上一腿留下的孤儿会把下一腿的端口占掉——g12 两轮全废（"FATAL 端口 19090 被占"）、
# gperf 六条下载腿全成 404，都是同一个成因（坑 486）。
# 只杀命令行里带 cjtmp/gate/out 的门禁台架进程：绝不碰在线 harbor.service / build-linux/harbor-core。
clean(){
  local key=$1 busy pid i
  for i in $(seq 1 30); do
    busy=$(ss -ltnp 2>/dev/null | grep -oE ':(1909[0-9]|1890[2-9]|1891[0-9]|1896[0-9])\b' | sort -u | tr '\n' ' ')
    [ -z "$busy" ] && return 0
    for pid in $(ss -ltnp 2>/dev/null | grep -E ':(1909[0-9]|1890[2-9]|1891[0-9]|1896[0-9])\b' \
                 | grep -oP 'pid=\K[0-9]+' | sort -u); do
      if tr '\0' ' ' < "/proc/$pid/cmdline" 2>/dev/null | grep -q 'cjtmp/gate/out'; then
        say "  清场（$key）：杀台架孤儿 $pid $(tr '\0' ' ' <"/proc/$pid/cmdline" | cut -c1-64)"
        kill -9 "$pid" 2>/dev/null
      fi
    done
    sleep 1
  done
  busy=$(ss -ltnp 2>/dev/null | grep -oE ':(1909[0-9]|1890[2-9]|1891[0-9]|1896[0-9])\b' | sort -u | tr '\n' ' ')
  [ -z "$busy" ] || { say "  端口仍被非台架进程占着：$busy"; return 1; }
  return 0
}

run(){ key=$1; shift
  local art=$1; shift
  clean "$key" || say "WARN $key 开工前端口未清空，可能踩到上一腿孤儿"
  say "--- START $key  cmd: $*"
  "$@" >> "$L" 2>&1; local rc=$?
  if [ -n "$art" ] && [ ! -f "$O/$art" ]; then
      say "--- FAIL $key rc=$rc 且缺产物 $art"; return 1
  fi
  # 无产物的步骤（ncall/bcmp…）只能看退出码；有产物的步骤 rc!=0 是"腿判红"，属发现而非跑挂
  [ -z "$art" ] && [ "$rc" -ne 0 ] && { say "--- FAIL $key rc=$rc（该步无产物，按退出码认定）"; return 1; }
  touch "$O/.done.$key"
  say "--- DONE $key rc=$rc ${art:+产物 $art}"
  return 0
}

# 旧 .done 标记记的是被坑 480/483/486 污染过的读数，先作废，免得后续链 SKIP
rm -f "$O"/.done.g11b1 "$O"/.done.g11b2 "$O"/.done.g12b1 "$O"/.done.g12b2 \
      "$O"/.done.g8b1 "$O"/.done.g8b2 "$O"/.done.gperf "$O"/.done.bcmp "$O"/.done.sb2
say "作废旧 .done 标记（g11/g12/g8/gperf/bcmp/ncall）"

# 1) G11 两段式新口径（conns=抖动窗口 2000，ceiling=容量探针 5000；崩溃/钉死必须留 RED）
run g11b1 load.b1.json "$G/run_gate.sh" g11 b1
run g11b2 load.b2.json "$G/run_gate.sh" g11 b2
# 2) G12 对拍：第一趟写基线，第二趟必须自洽（上一轮两趟都因 19090 被占而没跑）
run g12b1 oracle.b1.json "$G/run_gate.sh" g12w b1
run g12b2 oracle.b2.json "$G/run_gate.sh" g12 b2
# 3) G8+G9 用「静置后残留」判据重跑（旧 b1=1 绿 / b2=3 红 是取峰值造成的骑墙，坑 480）
run g8b1 flood.b1.json "$G/run_gate.sh" g8 b1
run g8b2 flood.b2.json "$G/run_gate.sh" g8 b2
# 4) 静态 NC 必须真出 7/7（本批加了硬断言 + root 属主预检）
run ncall "" "$G/run_gate.sh" ncall
run ncg11 "" "$G/run_gate.sh" ncg11
# 5) 性能腿：端口预检 / 实收字节聚合 / waitpids 防空挂（坑 485/486 修完重采）
run gperf perf.baseline.json "$G/gperf.sh" baseline
# 6) 全腿自洽 + 汇总报告
run bcmp "" python3 "$G/baseline_cmp.py" --legs g7,g8,g10,g11,g12 --tags b1,b2
run report STEP1_REPORT.md python3 "$G/gate_report.py"

say "===== requeue end  DONE=$(grep -c '^--- DONE' "$L") FAIL=$(grep -c '^--- FAIL' "$L") ====="
grep -hE '^--- (DONE|FAIL)' "$L" | tail -20
