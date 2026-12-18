#!/bin/bash
# 任务 #118：批 175（#117① /logs 断连摘订阅）的性能栏 —— 证「#80 的无订阅者零锁短路重新可用」。
#
# 为什么这条腿必须新造一条臂：#80 的短路条件是「订阅者数 == 0」。修前 /logs 客户端断连后订阅
# 永久留在列表里 ⇒ 订阅者数从此 ≥1 ⇒ 短路**永久失效**，每条日志都回到持锁 + 序列化 + 发帧。
# 所以观测点既不是"有订阅者"（ws 臂，修前修后一样慢）也不是"从没订阅者"（none 臂，修前修后一样快），
# 而是「来过并已硬断开」这个中间态 = ghost 臂。ghost 在修前应退化到 ws 附近、修后应回到 none。
#
# 对照形态（同一个仓的两种树态各编一个二进制，不是两个不同 commit 的二进制）：
#   fix118 = 当前树（含 finally 摘订阅）      brk118 = inj179.py A（收尾移出 finally，= 修前语义）
# 为什么不用 artifacts/beta1 当 base：beta1 与本次树之间还夹着批 173/174 的改动，
# 拿它做 A/B 测到的是"一批改动的合力"而不是这一刀的因果（坑 454 同族）。
#
# 纪律：坑 435 不与全量/NC 并发（开头等 + flock）；坑 468/475 构建一律 zen；坑 469 只认 success 恰 1；
#      坑 489/536 两相都必须出非零读数，brk 相若无差 ⇒ 判据空洞，整腿作废不得记绿；
#      坑 499 前置没做齐不许跑判据；坑 528 基线件只读、候选件只落 cand；
#      坑 541 注入件必须 zen 可写；坑 542 改完要验到场；坑 543 本腿注入态下禁止 commit/写文档。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
K=/home/zen/MiaoMeng/miaomeng
RT=$K/src/hub/route/route.cj
OBS=$K/src/common/observable/observable.cj
LG=$K/src/log/log.cj
CANDDIR=/home/zen/cjtmp/cand
BAK=$O/src118.bak
FIX=$CANDDIR/miaomengcli.fix118
BRK=$CANDDIR/miaomengcli.brk118
SRCBIN=/home/zen/MiaoMeng/mihomo-cli/target/release/bin/main
N=${N:-3}
KREQ=${KREQ:-600}          # 每臂请求数：1000 时单臂 ~136s，600 → ~82s，够算单价
IDLE=${IDLE:-8}
LEVELS=${LEVELS:-debug}     # 短路成本与级别无关，只跑 debug 把腿时长砍一半
GP=${GP:-300}               # ghost 探针请求数：必须 > 0，否则服务端不知道对端已断
GS=${GS:-4}
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative:${LD_LIBRARY_PATH:-}; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
run "true" >/dev/null 2>&1 || { echo "FATAL runuser -u zen 通道不通（坑 529）"; exit 1; }
exec 9>"$O/g10ghost.lock"
flock -n 9 || { echo "FATAL 已有另一条 g10ghost 持锁 ⇒ 坑 435 不许并发"; exit 1; }

echo "== 0) 前置闸（缺一即停，坑 499）=="
miss=""
# 收盘链没跑完就起本腿 = 和全量套跑抢 CPU，它的读数和本腿的读数一起作废
grep -q '^STEP179: OK' "$O/step179.log" 2>/dev/null || miss="$miss step179.log 无 STEP179: OK"
# NC 注入态残留：本腿要在这棵树上编 fix118，脏树编出来的"修后件"名不副实
[ -e /tmp/nc179.lock ] && miss="$miss /tmp/nc179.lock 仍在（NC179 未收）"
for f in "$RT" "$OBS" "$LG"; do
  grep -q '// NC-' "$f" && miss="$miss $f 带注入残留(坑 543)"
done
python3 "$G/fix118.py" check >/dev/null 2>&1 || miss="$miss glog.py 缺 ghost 臂（先跑 fix118.py apply）"
[ -x "$SRCBIN" ] || miss="$miss 找不到 CLI 产物 $SRCBIN"
for f in "$RT" "$OBS" "$LG"; do
  run "test -w $f" || miss="$miss $f zen 侧不可写(坑 541)"
done
if [ -n "$miss" ]; then echo "ABORT：前置未就绪 ⇒$miss"; exit 1; fi
echo "  前置齐：STEP179 OK / 树无注入残留 / ghost 臂在场 / 三件可写"

mkdir -p "$BAK" "$CANDDIR" || exit 1
cp -p "$RT" "$OBS" "$LG" "$BAK/" || { echo "FATAL 备份失败"; exit 1; }
chown -R zen:zen "$BAK"
restore(){ run "cp -p $BAK/route.cj $RT; cp -p $BAK/observable.cj $OBS; cp -p $BAK/log.cj $LG"; chown zen:zen "$RT" "$OBS" "$LG"; }
trap 'restore; echo "  trap 已还原三件"' EXIT

build(){   # build <tag>
  local tag=$1 n
  run "cd $K && cjpm build" 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' \
    | tee "$CANDDIR/build-miaomeng.$tag.log" >/dev/null
  n=$(grep -c 'cjpm build success' "$CANDDIR/build-miaomeng.$tag.log")
  [ "$n" = 1 ] || { echo "BUILD-FAIL 内核库 success=$n（坑 469）"
                    grep -A6 'error:' "$CANDDIR/build-miaomeng.$tag.log" | head -30; return 1; }
  run "cd /home/zen/MiaoMeng/mihomo-cli && cjpm build" 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' \
    | tee "$CANDDIR/build-cli.$tag.log" >/dev/null
  n=$(grep -c 'cjpm build success' "$CANDDIR/build-cli.$tag.log")
  [ "$n" = 1 ] || { echo "BUILD-FAIL CLI success=$n（坑 469）"
                    grep -A6 'error:' "$CANDDIR/build-cli.$tag.log" | head -30; return 1; }
}

echo "== 1) 编 fix118（当前树 = 含修复）=="
build fix118 || { echo "ABORT：修后件构建失败"; exit 1; }
cp -p "$SRCBIN" "$FIX" || { echo "FATAL 取件失败"; exit 1; }
chown zen:zen "$FIX"

echo "== 2) 注入 A 臂（收尾移出 finally = 修前语义）并编 brk118 =="
run "python3 $G/inj179.py A $RT $OBS" || { echo "ABORT：注入器锚点没落到地上（坑 499）"; exit 1; }
chown zen:zen "$RT"
grep -qF '// NC-A: 收尾移出 finally' "$RT" || { echo "ABORT 注入未到场（坑 542）"; exit 1; }
build brk118 || { echo "FATAL：注入态构建失败 ⇒ 立刻查树"; exit 1; }
cp -p "$SRCBIN" "$BRK" || { echo "FATAL 取件失败"; exit 1; }
chown zen:zen "$BRK"

echo "== 3) 还原三件并逐字节自证（后面几十分钟都在干净树上跑）=="
restore
for f in route.cj observable.cj log.cj; do
  p="$RT"; case $f in observable.cj) p="$OBS";; log.cj) p="$LG";; esac
  cmp -s "$BAK/$f" "$p" || { echo "FATAL 还原后 $p 与备份不一致 ⇒ 树处于半改状态，人工介入"; exit 1; }
  grep -q '// NC-' "$p" && { echo "FATAL $p 仍有注入字样"; exit 1; }
done
echo "  三件还原自证通过（与备份逐字节一致、零 NC 残留）"
sf=$(sha256sum "$FIX" | cut -c1-16); sb=$(sha256sum "$BRK" | cut -c1-16)
echo "  fix118=$sf  brk118=$sb"
[ "$sf" != "$sb" ] || { echo "ABORT 两相二进制逐字节相同 ⇒ 注入没进产物，A/B 必自欺（坑 489）"; exit 1; }

echo "== 4) 等待全量/NC/性能腿退出后开测（坑 435；匹配式不含本腿名）=="
while pgrep -f 'run_gate\.sh g0$' >/dev/null || pgrep -f '(nc17[0-9]|step1[0-9][0-9])\.sh$' >/dev/null \
   || pgrep -f 'gate/(gperf|glog|gctl|gstorm)[.]' >/dev/null || pgrep -f 'g10ab\.sh$' >/dev/null; do
  sleep 15
done
echo "  前序已退出 $(date +%T)；开测 N=$N k=$KREQ idle=$IDLE levels=$LEVELS arms=none,ghost,ws"

for side in fix118 brk118; do
  [ "$side" = fix118 ] && bin="$FIX" || bin="$BRK"
  for r in $(seq 1 "$N"); do
    echo "  — $side r$r $(date +%T)"
    run "python3 $G/glog.py --bin $bin --tag gh118-$side-r$r --idle $IDLE --k $KREQ \
         --levels $LEVELS --arms none,ghost,ws --ghost-probe $GP --ghost-settle $GS" \
      > "$O/g10.gh118-$side-r$r.log" 2>&1
    echo "    rc=$? $(grep -oE 'LOG VERDICT: [A-Z]+.*' "$O/g10.gh118-$side-r$r.log" | tail -1)"
  done
done

python3 - "$O" "$N" "$LEVELS" <<'PY'
import json, os, statistics, sys
O, N, levels = sys.argv[1], int(sys.argv[2]), sys.argv[3].split(",")
LEV = levels[0]
keys = ("none", "ghost", "ws")
data = {}
for side in ("fix118", "brk118"):
    for r in range(1, N + 1):
        p = os.path.join(O, f"glog.gh118-{side}-r{r}.json")
        if not os.path.exists(p):
            print(f"  缺产物 {p} ⇒ 该轮不入库（不得当 0）")
            continue
        for rec in json.load(open(p)).get("recs", []):
            if rec["level"] != LEV or rec["sub"] not in keys:
                continue
            data.setdefault((side, rec["sub"]), {})[r] = rec
bands, res = {}, {}
for side in ("fix118", "brk118"):
    nv = [x["us_per_log_line"] for k, x in sorted(data.get((side, "none"), {}).items())]
    if len(nv) < 2:
        print(f"{side}：none 臂只有 {len(nv)} 轮 ⇒ 无从定噪声带，本腿作废")
        sys.exit(2)
    bands[side] = (max(nv) - min(nv)) / statistics.mean(nv) * 100.0
    for k in keys:
        rows = data.get((side, k), {})
        vals = [rows[r]["us_per_log_line"] for r in sorted(rows)]
        if not vals or min(vals) <= 0:
            print(f"{side}/{k}：无非零读数 ⇒ 判据空洞（坑 536/489），本腿作废")
            sys.exit(2)
        res[(side, k)] = statistics.mean(vals)
worst = 0
fix = brk = None
for side in ("fix118", "brk118"):
    base, band = res[(side, "none")], bands[side]
    dg = (res[(side, "ghost")] - base) / base * 100.0
    dw = (res[(side, "ws")] - base) / base * 100.0
    rg = [x["rss_after_mb"] - x["rss_idle_mb"] for x in data[(side, "ghost")].values()]
    rn = [x["rss_after_mb"] - x["rss_idle_mb"] for x in data[(side, "none")].values()]
    print(f"{side}：none/ghost/ws 均值 = {base:.1f} / {res[(side,'ghost')]:.1f} / {res[(side,'ws')]:.1f} us/行"
          f"   噪声带 ±{band:.2f}%")
    print(f"  ghost 比 none {dg:+.2f}%   ws 比 none {dw:+.2f}%（上限参照）"
          f"   RSS 增量 ghost {statistics.mean(rg):.0f}MB vs none {statistics.mean(rn):.0f}MB")
    if side == "brk118":
        if dg <= band:
            print("  ⇒ NO-TEETH：修前态 ghost 与 none 无差 ⇒ ghost 臂根本没测到东西，整腿作废")
            worst = 2
        elif dw > 0 and dg < 0.4 * dw:
            print(f"  ⇒ TEETH-PARTIAL：ghost 只到 ws 上限的 {dg / dw * 100:.0f}%，泄漏可见但未坐满")
        else:
            print("  ⇒ TEETH-OK：修前态 ghost 退化到 ws 量级（泄漏把短路顶掉了，判据有牙）")
        brk = dg
    else:
        if abs(dg) <= band:
            print("  ⇒ CLEAN：断连后 ghost 与无订阅者同价 ⇒ #80 零锁短路确实恢复了")
        elif dg < 0.5 * dw:
            print(f"  ⇒ PARTIAL：ghost 仍比 none 慢 {dg:.2f}%（< ws 的 50%）⇒ 摘得不彻底，须回查")
            worst = max(worst, 1)
        else:
            print("  ⇒ RESIDUAL：ghost ≈ ws ⇒ 订阅没摘干净，本刀无效，不许记绿")
            worst = max(worst, 2)
        fix = dg
if fix is not None and brk is not None:
    print(f"G10GHOST 结论：本刀恢复的日志单价开销 = {brk - fix:+.2f} 个百分点"
          f"（ghost 残差 修前 {brk:+.2f}% → 修后 {fix:+.2f}%）")
json.dump({"n": N, "level": LEV, "band_pct": bands, "means": {f"{a}/{b}": v for (a, b), v in res.items()}},
          open(os.path.join(O, "g10ghost.118.json"), "w"), ensure_ascii=False, indent=1)
print("G10GHOST rc=%d" % worst)
sys.exit(worst)
PY
rc=$?
chown zen:zen "$O"/g10.gh118-*.log "$O"/glog.gh118-*.json "$O"/g10ghost.118.json 2>/dev/null
echo "G10GHOST done rc=$rc $(date +%T)　⇒ commit/写文档前再确认一次树无 NC 残留（坑 543）"
exit $rc
