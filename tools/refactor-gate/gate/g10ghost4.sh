#!/bin/bash
# 任务 #121 第三条腿：把 ghostnw 的断连次数累起来测 —— 找 #117① 真正的病灶形态。
#
# 前两条腿留下的问题：
#   腿一（g10ghost2.sh）证明批 175 的 ghost 残差 +3.64% 有 87% 是**探针副作用混淆**，真残差带内；
#   腿二（g10ghost3.sh，R=1）证明即便换到非 WS 分支，brk118 的 ghostnw 也只比 probe 贵 +1.99%（带内）
#   ⇒ 单客户端断连在 CPU 上量不出牙。原因（读码已定，见 glog.py 注释）：非 WS 分支抛出后
#   **读纤程本身死了**，于是 json.Marshal 和写 socket 都不再发生，每行只剩 Iterable.Add 的锁 +
#   process() 往无人 Take 的 buffer 里 append。⇒ 病灶不是每行单价，而是"每断连一次永久多一个 listener"。
#   冒烟已给方向性读数：brk118 上 R=8 时 ghostnw 1066.7 vs probe 957.6（+11.4%），随 R 单调上升。
#
# 本腿因此用 R=${R}（默认 24）把滞留的 listener 累起来，两侧各跑 N 轮同臂对照：
#   预期 brk118：ghostnw(R=$R) ≫ probe ⇒ 有牙，且给出「每滞留 1 个 listener 的每行边际代价」；
#   预期 fix118：ghostnw(R=$R) ≈ probe（带内）⇒ finally 摘除把这条累积路径整段消掉。
# 若 fix 侧也超带 ⇒ 摘除没到场，#117① 要重开；若 brk 侧仍在带内 ⇒ 才是真·判据空洞。
#
# 纪律：坑 435 不与全量/NC/其他性能腿并发（flock + 等前序）；坑 469 本腿不 build，只复用既有件；
#      坑 454 受测件须等于出货件；坑 489/536 每相每臂必须出非零读数；口径不成立（got200≠True）
#      的轮次整腿作废（腿二第一版就是栽在"作废了还继续算结论"，裁档见 records/GHOSTNW-VOID121.md）；
#      坑 504/510/550 噪声带内不得记账；坑 543 开头验树无 NC 残留。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
K=/home/zen/MiaoMeng/miaomeng
RT=$K/src/hub/route/route.cj
OBS=$K/src/common/observable/observable.cj
LG=$K/src/log/log.cj
FIX=/home/zen/cjtmp/cand/miaomengcli.fix118
BRK=/home/zen/cjtmp/cand/miaomengcli.brk118
ART=/home/zen/MiaoMeng/artifacts/beta1/miaomeng-cli-linux-x86_64
N=${N:-3}
R=${R:-24}
KREQ=${KREQ:-600}
IDLE=${IDLE:-8}
LEVELS=${LEVELS:-debug}
GP=${GP:-300}
GS=${GS:-4}
ARMS="probe,ghostnw"
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative:${LD_LIBRARY_PATH:-}; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
run "true" >/dev/null 2>&1 || { echo "FATAL runuser -u zen 通道不通（坑 529）"; exit 1; }
exec 9>"$O/g10ghost4.lock"
flock -n 9 || { echo "FATAL 已有另一条 g10ghost4 持锁 ⇒ 坑 435 不许并发"; exit 1; }

echo "== 0) 前置闸（缺一即停，坑 499）=="
miss=""
for f in "$RT" "$OBS" "$LG"; do
  grep -q '// NC-' "$f" && miss="$miss $f 带注入残留(坑 543)"
done
[ -x "$FIX" ] || miss="$miss 找不到 $FIX"
[ -x "$BRK" ] || miss="$miss 找不到 $BRK"
if [ -x "$FIX" ] && [ -f "$ART" ]; then
  s1=$(sha256sum "$FIX" | cut -d' ' -f1); s2=$(sha256sum "$ART" | cut -d' ' -f1)
  [ "$s1" = "$s2" ] || miss="$miss fix118 与出货件不同 sha（${s1:0:12} vs ${s2:0:12}，坑 454）"
fi
python3 -c "import ast;ast.parse(open('$G/glog.py').read())" 2>/dev/null || miss="$miss glog.py 语法不通"
grep -q '"nw_repeat": args.nw_repeat' "$G/glog.py" || miss="$miss glog.py 未把 nw_repeat 计入读数（坑 542）"
grep -q 'for i in range(args.nw_repeat)' "$G/glog.py" || miss="$miss glog.py 的 ghostnw 还没支持累加"
[ -n "$miss" ] && { echo "ABORT：前置未就绪 ⇒$miss"; exit 1; }
echo "  前置齐：树干净 / 两相件在场 / fix118==出货件 / ghostnw 累加臂到场（R=$R）"

echo "== 1) 等前序腿退出后开测（坑 435）=="
while pgrep -f 'run_gate\.sh g0$' >/dev/null || pgrep -f '(nc17[0-9]|step1[0-9][0-9])\.sh$' >/dev/null \
   || pgrep -f 'gate/(gperf|glog|gctl|gstorm)[.]' >/dev/null || pgrep -f 'g10ab\.sh$' >/dev/null \
   || pgrep -f 'g10ghost[23]\.sh$' >/dev/null; do
  sleep 15
done
echo "  开测 $(date +%T) N=$N R=$R k=$KREQ idle=$IDLE probe=$GP settle=$GS arms=$ARMS"

bad=0
for side in fix118 brk118; do
  [ "$side" = fix118 ] && bin="$FIX" || bin="$BRK"
  for r in $(seq 1 "$N"); do
    echo "  — $side r$r $(date +%T)"
    run "python3 $G/glog.py --bin $bin --tag gh121c-$side-r$r --idle $IDLE --k $KREQ \
         --levels $LEVELS --arms $ARMS --ghost-probe $GP --ghost-settle $GS --nw-repeat $R" \
      > "$O/g10.gh121c-$side-r$r.log" 2>&1
    grc=$?
    v=$(grep -oE 'LOG VERDICT: [A-Z]+.*' "$O/g10.gh121c-$side-r$r.log" | tail -1)
    if [ "$grc" != 0 ] || ! grep -q 'LOG VERDICT: GREEN' "$O/g10.gh121c-$side-r$r.log"; then
      bad=$((bad + 1))
      echo "    !! 口径不成立/rc=$grc ⇒ 本轮作废：$v"
      grep -oE '\[RED\].*|未 200.*' "$O/g10.gh121c-$side-r$r.log" | head -3 | sed 's/^/       /'
    else
      echo "    rc=0 $v"
    fi
  done
done
[ "$bad" -gt 0 ] && { echo "G10GHOST4 ABORT：$bad/$((N * 2)) 轮口径不成立 ⇒ 整腿作废（不得拿无效读数出结论）"; exit 3; }

python3 - "$O" "$N" "$LEVELS" "$R" <<'PY'
import json, os, statistics, sys
O, N, level, R = sys.argv[1], int(sys.argv[2]), sys.argv[3].split(",")[0], int(sys.argv[4])
data = {}
for side in ("fix118", "brk118"):
    for r in range(1, N + 1):
        p = os.path.join(O, f"glog.gh121c-{side}-r{r}.json")
        if not os.path.exists(p):
            print(f"  缺产物 {p} ⇒ 该轮不入库（不得当 0）")
            continue
        for rec in json.load(open(p)).get("recs", []):
            if rec["level"] != level:
                continue
            if rec["sub"] == "ghostnw" and (rec.get("got200") is not True
                                            or rec.get("nw_repeat") != R):
                print(f"  {side} r{r} ghostnw 口径不符（got200={rec.get('got200')} "
                      f"R={rec.get('nw_repeat')}）⇒ 该轮不进统计")
                continue
            data.setdefault((side, rec["sub"]), {})[r] = rec
res, band, rc = {}, {}, 0
for side in ("fix118", "brk118"):
    pv = [data.get((side, "probe"), {}).get(r) for r in range(1, N + 1)]
    if any(x is None or x["us_per_log_line"] <= 0 for x in pv):
        print(f"{side}：probe 基线缺非零读数 ⇒ 判据空洞（坑 536），本腿作废")
        sys.exit(2)
    pv = [x["us_per_log_line"] for x in pv]
    band[side] = (max(pv) - min(pv)) / statistics.mean(pv) * 100.0
    for k in ("probe", "ghostnw"):
        rows = data.get((side, k), {})
        vals = [rows[r]["us_per_log_line"] for r in sorted(rows)]
        if not vals or min(vals) <= 0:
            print(f"{side}/{k}：无非零读数 ⇒ 本腿作废")
            sys.exit(2)
        res[(side, k)] = statistics.mean(vals)
out = {}
for side in ("fix118", "brk118"):
    base = res[(side, "probe")]
    d = (res[(side, "ghostnw")] - base) / base * 100.0
    out[side] = d
    lg = statistics.mean([data[(side, "ghostnw")][r]["log_lines"] for r in data[(side, "ghostnw")]])
    lp = statistics.mean([data[(side, "probe")][r]["log_lines"] for r in data[(side, "probe")]])
    rg = statistics.mean([data[(side, "ghostnw")][r]["rss_after_mb"] -
                          data[(side, "ghostnw")][r]["rss_idle_mb"] for r in data[(side, "ghostnw")]])
    rp = statistics.mean([data[(side, "probe")][r]["rss_after_mb"] -
                          data[(side, "probe")][r]["rss_idle_mb"] for r in data[(side, "probe")]])
    print(f"{side}：probe/ghostnw(R={R}) = {base:.1f} / {res[(side,'ghostnw')]:.1f} µs·行⁻¹"
          f"   噪声带 ±{band[side]:.2f}%   差 {d:+.2f}%{'（超带）' if abs(d) > band[side] else '（带内）'}")
    print(f"  行数 probe {lp:.0f} vs ghostnw {lg:.0f}   RSS 增量 ghostnw {rg:.0f}MB vs probe {rp:.0f}MB")
    if abs(lg - lp) > 0.05 * lp:
        print("  ⇒ 两臂日志行数相差 >5%，单价不可比，本相读数不采信")
        rc = max(rc, 2)
    else:
        print(f"  每滞留 1 个 listener 的每行边际代价 ≈ {d / R:+.3f}%")
if out["brk118"] <= band["brk118"]:
    print("⇒ 累加后仍无牙：A 注入在非 WS 路径上连 24 次断连也没把每行代价顶起来"
          "⇒ 性能栏不得记收益，本刀价值只剩泄漏闭合（t_logs179 的 SubscriberCount 回落）")
    rc = max(rc, 2)
elif abs(out["fix118"]) > band["fix118"]:
    print("⇒ 修后仍超带：finally 摘除没覆盖累加场景，#117① 须重开")
    rc = max(rc, 1)
else:
    print(f"⇒ 定案：修前 R={R} 次断连使每行贵 {out['brk118']:.2f}%（每个 listener ≈ {out['brk118'] / R:.3f}%），"
          f"修后同一测法 {out['fix118']:+.2f}% 落在带内 ⇒ 本刀关掉的是**随断连次数线性累积**的常驻成本，"
          f"不是单次断连的单价；#117① 泄漏闭合，性能栏按这个口径重写")
json.dump({"n": N, "level": level, "R": R, "band_pct": band,
           "means": {f"{a}/{b}": v for (a, b), v in res.items()},
           "delta_pct": out, "marginal_pct_per_listener": {k: v / R for k, v in out.items()}},
          open(os.path.join(O, "g10ghost4.json"), "w"), ensure_ascii=False, indent=1)
print("G10GHOST4 rc=%d" % rc)
sys.exit(rc)
PY
rc=$?
chown zen:zen "$O"/g10.gh121c-*.log "$O"/glog.gh121c-*.json "$O"/g10ghost4.json 2>/dev/null
echo "G10GHOST4 done rc=$rc $(date +%T)"
exit $rc
