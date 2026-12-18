#!/bin/bash
# G10「无订阅者日志开销」的同轮交替 A/B（坑 454：性能只认同轮配对差值）。
# 为什么单独立一条腿：relcmp 用 glog.<tag>.json 的单轮读数判「严格改善」，而这条键的
# 轮间散布本身就有 3~7%（b1↔b2 同臂 info 2.9%、debug 6.6%），n=1 时红绿都是噪声（坑 504）。
# 本腿只跑 sub=none 臂（#80 只碰无订阅者路径），N 轮交替先后手，输出配对差值 + 噪声带 + 三态判定。
#   判定口径（写死，不给事后的我留余地）：
#     INCONCLUSIVE  |平均差| ≤ 基线自身 N 轮的极差 ⇒ 只能声称「未检出退化」，不得声称「改善」
#     BETTER        平均变好且超出该极差
#     REGRESSED     平均变差且超出该极差 ⇒ 必须回查，不许记绿
# 纪律：坑 435 不与全量/NC 并发；坑 468/475 一律 zen 跑；坑 484 root 侧产物交回 zen；
#      基线件 artifacts/beta1 只读，绝不覆盖。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
BASE=${BASE:-/home/zen/MiaoMeng/artifacts/beta1/miaomeng-cli-linux-x86_64}
CAND=${CAND:-/home/zen/cjtmp/cand/miaomengcli.step2}
N=${N:-3}
K=${K:-1000}
IDLE=${IDLE:-10}
TAG=${TAG:-ab}
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; cd $G && $1"; }
# 坑 529 处置：本腿自带 runuser ⇒ 必须 root 启动，非 root 时 run() 只吐
# `runuser: may not be used by non-root users`（无 error 字样），会被下游判据读成假裁决。
if [ "$(id -u)" != 0 ]; then
  echo "FATAL 本脚本内部自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1
fi
run "true" >/dev/null 2>&1 || { echo "FATAL runuser -u zen 通道不通（坑 529）"; exit 1; }

echo "== G10 配对 A/B：N=$N K=$K IDLE=$IDLE arms=none =="
[ -x "$BASE" ] && [ -x "$CAND" ] || { echo "FATAL 缺件 base=$BASE cand=$CAND"; exit 1; }
sb=$(sha256sum "$BASE" | cut -c1-16); sc=$(sha256sum "$CAND" | cut -c1-16)
echo "  base=$sb  cand=$sc"
[ "$sb" = "$sc" ] && { echo "FATAL 两侧是同一个二进制 ⇒ A/B 无意义（自欺闸）"; exit 1; }

echo "== 等待前序套跑/性能腿（坑 435）=="
# 模式里刻意不写 step2e：本腿是被 step2e.sh 调起的，把它算进「前序」就自己等自己 ⇒ 死锁。
while pgrep -f 'run_gate\.sh g0$' >/dev/null || pgrep -f '(nc17[0-9]|step2[abcd])\.sh$' >/dev/null \
   || pgrep -f 'gate/(gperf|glog|gctl|gstorm)[.]' >/dev/null; do sleep 15; done
echo "前序已退出 $(date +%T)"

for r in $(seq 1 "$N"); do
  if [ $((r % 2)) = 1 ]; then order="base cand"; else order="cand base"; fi
  for side in $order; do
    [ "$side" = base ] && bin="$BASE" || bin="$CAND"
    echo "  — r$r $side 先手=$([ $((r % 2)) = 1 ] && echo base || echo cand) $(date +%T)"
    run "python3 $G/glog.py --bin $bin --tag $TAG-r$r-$side --idle $IDLE --k $K --arms none" \
      > "$O/g10.$TAG-r$r-$side.log" 2>&1 || echo "    WARN glog rc=$?"
    python3 -c "
import json,sys
try:
    d=json.load(open('$O/glog.$TAG-r$r-$side.json'))
    print('    '+'  '.join('%s/none us=%s lines=%s idle_cores=%s'%(r['level'],r['us_per_log_line'],r['log_lines'],r['idle_cores']) for r in d['recs']))
except Exception as e:
    print('    无读数（'+repr(e)+'）⇒ 该臂不入库')
"
  done
done

python3 - "$O" "$TAG" "$N" "$K" <<'PY'
import json, os, statistics, sys
O, tag, N, K = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4])
rows = {}
for r in range(1, N + 1):
    for side in ("base", "cand"):
        p = os.path.join(O, f"glog.{tag}-r{r}-{side}.json")
        if not os.path.exists(p):
            print(f"  缺产物 {p} ⇒ 该臂不入库（不得当成 0）")
            continue
        d = json.load(open(p))
        for rec in d["recs"]:
            if rec["sub"] != "none":
                continue
            rows.setdefault((rec["level"], side), {})[r] = rec["us_per_log_line"]
            rows.setdefault((rec["level"], side + "_lines"), {})[r] = rec["log_lines"]
reds = 0
for level in ("info", "debug"):
    b, c = rows.get((level, "base"), {}), rows.get((level, "cand"), {})
    common = sorted(set(b) & set(c))
    if len(common) < 2:
        print(f"{level}/none：配对轮次只有 {len(common)} ⇒ 无从算差值，本腿作废")
        reds += 1
        continue
    bl = rows.get((level, "base_lines"), {})
    cl = rows.get((level, "cand_lines"), {})
    if len({*bl.values(), *cl.values()}) != 1:
        print(f"{level}/none：WARN 分母（log_lines）两侧/轮间不一致 {sorted(set(bl.values()))} vs {sorted(set(cl.values()))} ⇒ 比值不可比")
    pairs = [(r, (b[r] - c[r]) / b[r] * 100.0) for r in common]          # 正=候选更快
    bv, cv = [b[r] for r in common], [c[r] for r in common]
    spread_b = max(bv) - min(bv)
    spread_c = max(cv) - min(cv)
    mean = statistics.mean([g for _, g in pairs])
    band = max(spread_b, spread_c) / statistics.mean(bv) * 100.0          # 噪声带（百分点）
    verdict = "INCONCLUSIVE" if abs(mean) <= band else ("BETTER" if mean > 0 else "REGRESSED")
    if verdict == "REGRESSED":
        reds += 1
    print(f"{level}/none：base {[round(x,1) for x in bv]}  cand {[round(x,1) for x in cv]}")
    print(f"  配对差(%,正=更快) {[round(g,2) for _,g in pairs]}  均值 {mean:+.2f}%  噪声带 ±{band:.2f}%  ⇒ {verdict}")
print(f"G10AB 汇总：红/作废臂={reds}（REGRESSED 或配对不足都算）")
json.dump({"tag": tag, "n": N, "k": K, "rows": {f"{k[0]}/{k[1]}": v for k, v in rows.items()}},
          open(os.path.join(O, f"g10ab.{tag}.json"), "w"), ensure_ascii=False, indent=1)
sys.exit(1 if reds else 0)
PY
rc=$?
chown zen:zen "$O"/g10."$TAG"-r*.json "$O"/g10."$TAG"-r*.log "$O"/g10ab."$TAG".json 2>/dev/null
echo "G10AB rc=$rc $(date +%T)"
exit $rc
