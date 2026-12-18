#!/bin/bash
# 任务 #121 第二条腿（改写版）：ghostnw（非 WS 流式 /logs）双相 A/B —— 找 #117① 那一刀的"牙"。
#
# 为什么 WS 化的 ghost 臂对 A 注入天然无牙（g10ghost.sh 把 brk118 判成 NO-TEETH 的机理）：
#   inj179.py A 只把 log.UnSubscribe(sub) 从 finally 里挪到整段 try/finally 之后（= 修前语义）。
#   WS 分支的写失败是**返回 Option<Exception>** → 循环里 break → 顺序往下走 → 修前照样摘得到；
#   只有非 WS 分支的 w.WriteString/w.Flush 会**抛出 WriteError**（httpserver.cj:181-208 writeAll），
#   异常从循环中间逸出才跳过写在后面的 UnSubscribe。⇒ 漏的现场在非 WS 流式客户端上
#   （面板 curl /logs、日志采集器都走这条），必须专门做一条臂。
#
# 第一版本腿栽过的坑（2026-12-18 21:23 那轮，读数全部作废、不得引用）：
#   1) WriteHeader 只记状态，头是第一次 Flush 时由 commit() 才落盘的 ⇒ 刚连上时客户端什么都收不到，
#      于是每轮都报 "GET /logs 未 200"，臂根本没建立；
#   2) 更糟的是驱动**照样把无效读数算成了结论**（fix -2.34% / brk +6.70% 都是拿"第二个 none 臂"比出来的）。
#   ⇒ 现在 glog.py 里 got200=False 直接进 reds 让腿变红，本脚本再把「任一相任一臂口径不成立」判为整腿作废。
#   教训与坑 536/489 同族，但要新立一条：口径不成立的臂不得继续参与结论计算。
#
# 对称性（腿一学到的混淆项）：ghost 那类臂在计量前多跑一轮探针请求，探针本身会把连接表/statistic/
#   DNS 缓存撑大 ⇒ 基线必须是**同样跑过探针**的 probe 臂，而不是纯 none。本腿因此只跑 probe/ghostnw。
#
# 预期：fix118 的 ghostnw ≈ probe（带内）；brk118 的 ghostnw ≫ probe 且 RSS 明显堆积。
# 纪律：坑 435 不与全量/NC/其他性能腿并发；坑 469 本腿不 build；坑 454 受测件须等于出货件；
#      坑 489/536 每相每臂必须出非零读数；坑 504/510/550 噪声带内不得记账；坑 543 开头验树无 NC 残留。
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
exec 9>"$O/g10ghost3.lock"
flock -n 9 || { echo "FATAL 已有另一条 g10ghost3 持锁 ⇒ 坑 435 不许并发"; exit 1; }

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
grep -q 'def open_http_logs' "$G/glog.py" || miss="$miss glog.py 缺 open_http_logs（坑 542）"
grep -q 'got200' "$G/glog.py" || miss="$miss glog.py 未把 got200 计入读数/红线"
[ -n "$miss" ] && { echo "ABORT：前置未就绪 ⇒$miss"; exit 1; }
echo "  前置齐：树干净 / 两相件在场 / fix118==出货件 / ghostnw 臂 + got200 红线到场"

echo "== 1) 等前序腿退出后开测（坑 435）=="
while pgrep -f 'run_gate\.sh g0$' >/dev/null || pgrep -f '(nc17[0-9]|step1[0-9][0-9])\.sh$' >/dev/null \
   || pgrep -f 'gate/(gperf|glog|gctl|gstorm)[.]' >/dev/null || pgrep -f 'g10ab\.sh$' >/dev/null \
   || pgrep -f 'g10ghost2\.sh$' >/dev/null; do
  sleep 15
done
echo "  开测 $(date +%T) N=$N k=$KREQ idle=$IDLE probe=$GP settle=$GS arms=$ARMS"

bad=0
for side in fix118 brk118; do
  [ "$side" = fix118 ] && bin="$FIX" || bin="$BRK"
  for r in $(seq 1 "$N"); do
    echo "  — $side r$r $(date +%T)"
    run "python3 $G/glog.py --bin $bin --tag gh121b-$side-r$r --idle $IDLE --k $KREQ \
         --levels $LEVELS --arms $ARMS --ghost-probe $GP --ghost-settle $GS" \
      > "$O/g10.gh121b-$side-r$r.log" 2>&1
    grc=$?
    v=$(grep -oE 'LOG VERDICT: [A-Z]+.*' "$O/g10.gh121b-$side-r$r.log" | tail -1)
    if [ "$grc" != 0 ] || ! grep -q 'LOG VERDICT: GREEN' "$O/g10.gh121b-$side-r$r.log"; then
      bad=$((bad + 1))
      echo "    !! 口径不成立/rc=$grc ⇒ 本轮作废：$v"
      grep -oE '\[RED\].*' "$O/g10.gh121b-$side-r$r.log" | head -3 | sed 's/^/       /'
    else
      echo "    rc=0 $v"
    fi
  done
done
if [ "$bad" -gt 0 ]; then
  echo "G10GHOST3 ABORT：$bad/$((N * 2)) 轮口径不成立 ⇒ 整腿作废，先修臂再跑（不得拿无效读数出结论）"
  exit 3
fi

python3 - "$O" "$N" "$LEVELS" <<'PY'
import json, os, statistics, sys
O, N, level = sys.argv[1], int(sys.argv[2]), sys.argv[3].split(",")[0]
data = {}
for side in ("fix118", "brk118"):
    for r in range(1, N + 1):
        p = os.path.join(O, f"glog.gh121b-{side}-r{r}.json")
        if not os.path.exists(p):
            print(f"  缺产物 {p} ⇒ 该轮不入库（不得当 0）")
            continue
        for rec in json.load(open(p)).get("recs", []):
            if rec["level"] != level:
                continue
            if rec["sub"] == "ghostnw" and rec.get("got200") is not True:
                print(f"  {side} r{r} ghostnw got200={rec.get('got200')} ⇒ 该轮不进统计")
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
for side in ("fix118", "brk118"):
    base = res[(side, "probe")]
    d = (res[(side, "ghostnw")] - base) / base * 100.0
    rg = statistics.mean([data[(side, "ghostnw")][r]["rss_after_mb"] -
                          data[(side, "ghostnw")][r]["rss_idle_mb"] for r in data[(side, "ghostnw")]])
    rp = statistics.mean([data[(side, "probe")][r]["rss_after_mb"] -
                          data[(side, "probe")][r]["rss_idle_mb"] for r in data[(side, "probe")]])
    lg = statistics.mean([data[(side, "ghostnw")][r]["log_lines"] for r in data[(side, "ghostnw")]])
    lp = statistics.mean([data[(side, "probe")][r]["log_lines"] for r in data[(side, "probe")]])
    print(f"{side}：probe/ghostnw = {base:.1f} / {res[(side,'ghostnw')]:.1f} µs·行⁻¹"
          f"   噪声带 ±{band[side]:.2f}%   ghostnw 比 probe {d:+.2f}%{'（超带）' if abs(d) > band[side] else '（带内）'}")
    print(f"  行数 probe {lp:.0f} vs ghostnw {lg:.0f}（差得远说明探针/订阅改变了日志产出量，单价不可比）")
    print(f"  RSS 增量 ghostnw {rg:.0f}MB vs probe {rp:.0f}MB")
    if abs(lg - lp) > 0.05 * lp:
        print("  ⇒ 两臂日志行数不齐，单价口径不可比，本相读数不采信")
        rc = max(rc, 2)
    if side == "brk118":
        if d <= band[side]:
            print("  ⇒ 仍无牙：brk118 的 ghostnw 与 probe 无差 ⇒ A 注入在非 WS 路径上也没复现每行退化；"
                  "本刀的实测证据只剩 verify 面 t_logs179 的 SubscriberCount 回落，性能栏不得记收益")
            rc = max(rc, 2)
        else:
            print(f"  ⇒ 有牙：修前态 ghostnw 每行贵 {d:.2f}%（RSS 多涨 {rg - rp:.0f}MB）"
                  f"⇒ 非 WS 流式客户端断连确实把 #80 零锁短路顶掉了，A 臂口径成立")
    else:
        if abs(d) > band[side]:
            print("  ⇒ 修后仍有残差（非 WS 路径没摘干净），须继续回查")
            rc = max(rc, 1)
        else:
            print("  ⇒ 修后 ghostnw 与『只跑探针、无订阅』同价 ⇒ finally 摘订阅在非 WS 路径上确实到场")
dxf = (res[("fix118", "ghostnw")] - res[("fix118", "probe")]) / res[("fix118", "probe")] * 100.0
dxbr = (res[("brk118", "ghostnw")] - res[("brk118", "probe")]) / res[("brk118", "probe")] * 100.0
print(f"G10GHOST3 结论（基线已对称化 = probe 臂）：本刀在非 WS 路径上恢复的每行开销 = {dxbr - dxf:+.2f} 个百分点"
      f"（修前 {dxbr:+.2f}% → 修后 {dxf:+.2f}%）")
json.dump({"n": N, "level": level, "arms": ["probe", "ghostnw"], "band_pct": band,
           "means": {f"{a}/{b}": v for (a, b), v in res.items()},
           "delta_pct": {"fix118": dxf, "brk118": dxbr}},
          open(os.path.join(O, "g10ghost3.json"), "w"), ensure_ascii=False, indent=1)
print("G10GHOST3 rc=%d" % rc)
sys.exit(rc)
PY
rc=$?
chown zen:zen "$O"/g10.gh121b-*.log "$O"/glog.gh121b-*.json "$O"/g10ghost3.json 2>/dev/null
echo "G10GHOST3 done rc=$rc $(date +%T)"
exit $rc
