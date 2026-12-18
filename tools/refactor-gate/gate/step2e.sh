#!/bin/bash
# 重构 Step 2 性能腿收口链（任务 #79/#80/#81 的「不退化」凭据）。串行独占，绝不与全量/NC 并发（坑 435）。
# 为什么另起一条腿：上一轮 step2c 的 relcmp 用「n=1 + 零容差严格变好」判 g10.us_per_log_line ⇒ 假红（坑 504）。
#   本腿改认同轮交替多轮配对（g10ab.sh）+ 补齐 gperf 的四腿与轮次，判定权交给差值与噪声带，不交给单轮读数。
# 纪律：坑 454 性能只认同轮配对差值；坑 468/475 一律 zen 跑；坑 484 root 侧产物交回 zen；
#      坑 489/496 判据未执行/缺读数不得记绿；基线件 artifacts/beta1 只读，候选件只落 /home/zen/cjtmp/cand。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
BASE=${BASE:-/home/zen/MiaoMeng/artifacts/beta1/miaomeng-cli-linux-x86_64}
CAND=${CAND:-/home/zen/cjtmp/cand/miaomengcli.step2}
N_G10=${N_G10:-3}
ROUNDS=${ROUNDS:-3}

echo "==== step2e 开始 $(date +%F' '%T) ===="
[ -x "$BASE" ] && [ -x "$CAND" ] || { echo "FATAL 缺件 base=$BASE cand=$CAND"; exit 1; }
echo "  基线件 sha=$(sha256sum "$BASE" | cut -c1-16) mtime=$(stat -c %y "$BASE" | cut -d. -f1)"
echo "  候选件 sha=$(sha256sum "$CAND" | cut -c1-16) mtime=$(stat -c %y "$CAND" | cut -d. -f1)"

echo "== 等待前序腿退出（坑 435）=="
while pgrep -f 'run_gate\.sh g0$' >/dev/null || pgrep -f '(nc17[0-9]|step2[abcd])\.sh$' >/dev/null \
   || pgrep -f 'gate/(gperf|glog|gload|gctl|gstorm)[.]' >/dev/null || pgrep -f 'cjpm build' >/dev/null; do sleep 20; done
echo "前序已退出 $(date +%T)"

echo "== 1) G10 无订阅者臂 同轮交替配对 A/B（N=$N_G10，arms=none）=="
N="$N_G10" BASE="$BASE" CAND="$CAND" TAG=ab bash "$G/g10ab.sh" > "$O/g10ab.run.log" 2>&1
rc_g10=$?
tail -14 "$O/g10ab.run.log" | sed 's/^/  /'
echo "  ⇒ g10ab rc=$rc_g10"

echo "== 2) G4/G5/G6 补齐：ROUNDS=$ROUNDS，UP_NS=1（n4 腿两侧同坏，是 #62 既有缺陷不是本批回归）=="
BASE="$BASE" CAND="$CAND" ROUNDS="$ROUNDS" UP_NS=1 LEGS="dl up udp lat" \
  bash "$G/gperf.sh" check step2b > "$O/gperf.step2b.run.log" 2>&1
rc_perf=$?
echo "  ⇒ gperf rc=$rc_perf $(date +%T)"
tail -34 "$O/gperf.step2b.run.log" | sed 's/^/  /'

echo "== 3) 汇总 =="
grep -E 'HOLLOW|GCLINE|COLLECT' "$O/dlup.step2b.out" 2>/dev/null | sed 's/^/  /'
grep -E '^(VERDICT|\[RED\]|\[WARN\]|AMBER|GREEN|RED)' "$O/gperf.step2b.run.log" 2>/dev/null | tail -20 | sed 's/^/  /'
echo "STEP2E: g10ab_rc=$rc_g10 gperf_rc=$rc_perf $(date +%T)"
chown zen:zen "$O"/g10.ab-r*.json "$O"/g10.ab-r*.log "$O"/g10ab.*.json "$O"/g10ab.run.log \
  "$O"/*.step2b.* "$O"/gperf.step2b.run.log "$O/perf.step2b.json" 2>/dev/null
echo done
