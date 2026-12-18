#!/bin/bash
# Step 2 三刀（#79 Pointer 去锁 / #80 日志零锁短路 / #81 StrategyHolder 原子化）的验收腿。
# 顺序刻意是「便宜的先、贵的后」：静态与 G10 十几分钟就能定生死，G4/G5/G6 同轮 A/B 要半小时以上。
# 纪律：坑 435 不与全量/NC 并发；坑 454 性能只认同轮配对差值 ⇒ 候选件必须由当前树编出来；
#      坑 469 构建成功只认 `cjpm build success`；坑 489/499 判据缺失或键名写错都不得记绿；
#      绝不覆盖 artifacts/beta1 的基线件（候选件只落 /home/zen/cjtmp/cand）。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
CANDDIR=/home/zen/cjtmp/cand
BASE=/home/zen/MiaoMeng/artifacts/beta1/miaomeng-cli-linux-x86_64
CAND=$CANDDIR/miaomengcli.step2
TAG=s2

while pgrep -f 'run_gate\.sh g0$' >/dev/null || pgrep -f 'nc17[0-9]\.sh$' >/dev/null \
      || pgrep -f 'step2b\.sh$' >/dev/null; do sleep 10; done
echo "前序已退出 $(date +%T)"

echo "== 1) G1 静态腿（lock_total / 越界边，扫当前树）=="
bash "$G/run_gate.sh" facts "$TAG" 2>&1 | tail -6
[ -f "$O/facts.$TAG.json" ] || { echo "FATAL facts.$TAG.json 没产出 ⇒ 判据无从执行"; exit 1; }
grep -o 'lock_total[^,]*' "$O/facts.$TAG.json" | head -1

echo "== 2) 候选件（当前树编，绝不碰基线件）=="
bash "$G/../cand_step2.sh" step2 > "$O/cand.step2.log" 2>&1
n=$(grep -c 'cjpm build success' "$O/cand.step2.log")
[ "$n" = 2 ] || { echo "FATAL 候选件构建 success 标记数=$n（应为 2：miaomeng + mihomo-cli）"; tail -25 "$O/cand.step2.log"; exit 1; }
[ -x "$CAND" ] || { echo "FATAL 找不到候选件 $CAND"; exit 1; }
sha256sum "$BASE" "$CAND" | sed 's/^/  /'

echo "== 3) G10 无订阅者日志开销（四臂，候选侧）=="
BIN="$CAND" bash "$G/run_gate.sh" g10 "$TAG" 2>&1 | tail -12
[ -f "$O/glog.$TAG.json" ] || { echo "FATAL glog.$TAG.json 没产出"; exit 1; }

echo "== 4) relcmp：只降不升 + 两条严格改善（g1.lock_total、g10 无订阅者臂）=="
python3 "$G/relcmp.py" --legs g1,g10 --base b1 --cand "$TAG" \
  --require-improve 'g1.lock_total,g10.recs[sub=none].us_per_log_line' 2>&1 | tee "$O/relcmp.$TAG.log" | tail -20
rc_rel=${PIPESTATUS[0]}

echo "== 5) G4/G5/G6 同轮 A/B（贵，放最后）=="
BASE="$BASE" CAND="$CAND" bash "$G/gperf.sh" check step2 > "$O/gperf.step2.log" 2>&1
rc_perf=$?
tail -30 "$O/gperf.step2.log"

echo "STEP2C: relcmp rc=$rc_rel, gperf rc=$rc_perf"
chown -R zen:zen "$O/facts.$TAG.json" "$O/glog.$TAG.json" "$O/cand.step2.log" "$O/gperf.step2.log" "$O/RELCMP.md" 2>/dev/null
echo done
