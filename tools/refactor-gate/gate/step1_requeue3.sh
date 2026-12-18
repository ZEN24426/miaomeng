#!/bin/bash
# Step 1 收口第三段（接 step1_requeue2.sh）：用「修好的脚本」重出仍带旧口径的三条腿，
# 再自洽比对 + 汇总报告。这一段的存在理由：
#   ① gload.py 的分位改成「只取进程死亡前的健康段」（旧 b2 把超时样本计入 ⇒ p99 1663ms 假漂移）；
#   ② goracle.py 不再把「本轮在写基线」这条步骤元信息塞进 warns（首趟 3 条 / 次趟 2 条 ⇒ 假红）；
#   ③ gperf.sh 补上缺失的 alive() helper（上一版每条 dl/up 腿都假报「origin 秒退」）+
#      udp 腿先清自家孤儿再判端口（坑 486/477）。
# 纪律：坑 435 等前两段队列释放；坑 454 全程串行；坑 484 开工前 root 属主必须为 0。
# 用法：bash step1_requeue3.sh   （由 root 经 runuser -u zen 启动）
set -u
G=/home/zen/cjtmp/gate
O=$G/out
L=$O/requeue3.log

say(){ echo "[$(date +%H:%M:%S)] $*" | tee -a "$L"; }

mkdir "$O/.requeue3.lock" 2>/dev/null || { echo "FATAL 第三段已在跑"; exit 1; }
trap 'rmdir "$O/.requeue3.lock" 2>/dev/null' EXIT

say "===== requeue3 start（等前两段队列收工）====="
while [ -d "$O/.requeue.lock" ] || [ -d "$O/.requeue2.lock" ] || [ -d "$O/.baseline.lock" ]; do sleep 30; done
pgrep -f 'gate/(gperf|gload|gctl|gstorm|glog|goracle)[.]' >/dev/null && \
    { say "WARN 仍有门禁腿进程，再等 120s"; sleep 120; }

# 清场：台架孤儿既包括 out/ 下的核心，也包括不带 out/ 的辅助进程（udpprobe echo、
# origin_put169、http.server 189xx）。方括号防 pkill -f 自匹配（坑 477）。
clean(){
  local key=$1 busy pid i
  pkill -9 -f 'udpprobe[.]py echo --port 189' 2>/dev/null
  pkill -9 -f 'origin_put169[.]py' 2>/dev/null
  for i in $(seq 1 30); do
    busy=$(ss -ltnp 2>/dev/null | grep -oE ':(1909[0-9]|1890[2-9]|1891[0-9]|1896[0-9])\b' | sort -u | tr '\n' ' ')
    [ -z "$busy" ] && return 0
    for pid in $(ss -ltnp 2>/dev/null | grep -E ':(1909[0-9]|1890[2-9]|1891[0-9]|1896[0-9])\b' \
                 | grep -oP 'pid=\K[0-9]+' | sort -u); do
      if tr '\0' ' ' < "/proc/$pid/cmdline" 2>/dev/null | grep -q 'cjtmp/gate'; then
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

# 有产物的步骤：rc!=0 是「腿判红＝发现」，产物在就算跑成；无产物的步骤只看退出码。
run(){ key=$1; shift
# 坑 529 处置：本腿自带 runuser ⇒ 必须 root 启动，非 root 时 run() 只吐
# `runuser: may not be used by non-root users`（无 error 字样），会被下游判据读成假裁决。
if [ "$(id -u)" != 0 ]; then
  echo "FATAL 本脚本内部自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1
fi
run "true" >/dev/null 2>&1 || { echo "FATAL runuser -u zen 通道不通（坑 529）"; exit 1; }
  local art=$1; shift
  clean "$key" || say "WARN $key 开工前端口未清空"
  say ">>> START $key  cmd: $*"
  "$@" >> "$L" 2>&1; local rc=$?
  if [ -n "$art" ] && [ ! -f "$O/$art" ]; then
      say ">>> FAIL $key rc=$rc 且缺产物 $art"; return 1
  fi
  [ -z "$art" ] && [ "$rc" -ne 0 ] && { say ">>> FAIL $key rc=$rc（该步无产物，按退出码认定）"; return 1; }
  touch "$O/.done3.$key"
  say ">>> DONE $key rc=$rc ${art:+产物 $art}"
  return 0
}

# 旧 .done 记的是旧口径读数，作废，免得 report SKIP
rm -f "$O"/.done.g11b1 "$O"/.done.g11b2 "$O"/.done.g12b1 "$O"/.done.g12b2 \
      "$O"/.done.gperf "$O"/.done.bcmp "$O"/.done.report
say "作废旧 .done 标记（g11/g12/gperf/bcmp/report）"

run g11b1 load.b1.json  "$G/run_gate.sh" g11 b1
run g11b2 load.b2.json  "$G/run_gate.sh" g11 b2
run g12b1 oracle.b1.json "$G/run_gate.sh" g12w b1
run g12b2 oracle.b2.json "$G/run_gate.sh" g12 b2
run gperf perf.baseline.json bash "$G/gperf.sh" baseline
run bcmp "" python3 "$G/baseline_cmp.py" --legs g7,g8,g10,g11,g12 --tags b1,b2
run report STEP1_REPORT.md python3 "$G/gate_report.py"

say "===== requeue3 end  DONE=$(grep -c '>>> DONE' "$L") FAIL=$(grep -c '>>> FAIL' "$L") ====="
grep -hE '>>> (DONE|FAIL)|SELF-CHECK|PERF 自洽|HOLLOW|ABORT' "$L" | tail -20
