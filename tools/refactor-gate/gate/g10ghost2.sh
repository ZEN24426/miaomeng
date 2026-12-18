#!/bin/bash
# 任务 #121：批 175 ghost 残差（+3.64 %）的归因腿 —— 不重编，只拿已有件加两条对照臂。
#
# 要分清的三件事（g10ghost.sh 那条腿分不出来，因为它只有 none/ghost/ws 三臂）：
#   ① 真残差：/logs 断连后订阅没摘干净，#80 零锁短路没恢复；
#   ② 混淆项：ghost 臂在计量前多跑了一轮 300 次探针请求（glog.py 的 burst(ghost_probe)），
#      连接表 / statistic / DNS 缓存被撑大之后每行日志就是更贵 —— 这笔账不该记在"摘订阅不彻底"上；
#   ③ 取消时机：静态读码已确认 getLogs 的 break 只由"取到 None"或"写失败"触发
#      （Subscriber.Take 阻塞在 mon.wait，全仓唯一唤醒点是 Observable.UnSubscribe 里的 Close），
#      所以断连若无后续日志，订阅永久滞留。ghost0 臂量这个上限（连上即 RST、不探针）。
#
# 新臂在 glog.py 里（probe / ghost0），默认 --arms 不含它们 ⇒ 旧腿口径一字不动（坑 528）。
# 纪律：坑 435 不与全量/NC/其他性能腿并发（开头等 + flock）；坑 469 只认既有件、本腿不 build；
#      坑 489/536 每臂必须出非零读数，否则整腿作废；坑 504/510/550 噪声带内不得记账；
#      坑 543 本腿不动树，但开头仍验一次无 NC 残留。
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
ARMS=${ARMS:-none,ghost,probe,ghost0}
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative:${LD_LIBRARY_PATH:-}; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
run "true" >/dev/null 2>&1 || { echo "FATAL runuser -u zen 通道不通（坑 529）"; exit 1; }
exec 9>"$O/g10ghost2.lock"
flock -n 9 || { echo "FATAL 已有另一条 g10ghost2 持锁 ⇒ 坑 435 不许并发"; exit 1; }

echo "== 0) 前置闸（缺一即停，坑 499）=="
miss=""
for f in "$RT" "$OBS" "$LG"; do
  grep -q '// NC-' "$f" && miss="$miss $f 带注入残留(坑 543)"
done
[ -x "$FIX" ] || miss="$miss 找不到 $FIX（本腿不 build，须先有批 118 的件）"
[ -x "$BRK" ] || miss="$miss 找不到 $BRK"
# 受测件必须就是出货件，否则归因归到别的二进制上（坑 454 同族）
if [ -x "$FIX" ] && [ -f "$ART" ]; then
  s1=$(sha256sum "$FIX" | cut -d' ' -f1); s2=$(sha256sum "$ART" | cut -d' ' -f1)
  [ "$s1" = "$s2" ] || miss="$miss fix118 与 artifacts/beta1 出货件不同 sha（${s1:0:12} vs ${s2:0:12}）"
fi
if [ ! -s "$G/glog.py" ] || ! python3 -c "import ast,sys;ast.parse(open('$G/glog.py').read())" 2>/dev/null; then
  miss="$miss glog.py 缺失或语法不通"
fi
grep -q '"probe"' "$G/glog.py" || miss="$miss glog.py 里没有 probe 臂（先落台架改动）"
grep -q '"ghost0"' "$G/glog.py" || miss="$miss glog.py 里没有 ghost0 臂"
if [ -n "$miss" ]; then echo "ABORT：前置未就绪 ⇒$miss"; exit 1; fi
echo "  前置齐：树无 NC 残留 / fix118==出货件 / brk118 在场 / 两条新臂到场"

echo "== 1) 等前序腿退出后开测（坑 435；匹配式不含本腿名）=="
while pgrep -f 'run_gate\.sh g0$' >/dev/null || pgrep -f '(nc17[0-9]|step1[0-9][0-9])\.sh$' >/dev/null \
   || pgrep -f 'gate/(gperf|glog|gctl|gstorm)[.]' >/dev/null || pgrep -f 'g10ab\.sh$' >/dev/null \
   || pgrep -f 'g10ghost\.sh$' >/dev/null; do
  sleep 15
done
echo "  开测 $(date +%T) N=$N k=$KREQ idle=$IDLE arms=$ARMS"

for r in $(seq 1 "$N"); do
  echo "  — fix118 r$r $(date +%T)"
  run "python3 $G/glog.py --bin $FIX --tag gh121-r$r --idle $IDLE --k $KREQ \
       --levels $LEVELS --arms $ARMS --ghost-probe $GP --ghost-settle $GS" \
    > "$O/g10.gh121-r$r.log" 2>&1
  echo "    rc=$? $(grep -oE 'LOG VERDICT: [A-Z]+.*' "$O/g10.gh121-r$r.log" | tail -1)"
done

python3 - "$O" "$N" "$LEVELS" "$ARMS" <<'PY'
import json, os, statistics, sys
O, N, levels, arms = sys.argv[1], int(sys.argv[2]), sys.argv[3].split(",")[0], sys.argv[4].split(",")
data = {}
for r in range(1, N + 1):
    p = os.path.join(O, f"glog.gh121-r{r}.json")
    if not os.path.exists(p):
        print(f"  缺产物 {p} ⇒ 该轮不入库（不得当 0）")
        continue
    for rec in json.load(open(p)).get("recs", []):
        if rec["level"] != levels or rec["sub"] not in arms:
            continue
        data.setdefault(rec["sub"], {})[r] = rec
means, missing = {}, []
for k in arms:
    v = [data.get(k, {}).get(r) for r in range(1, N + 1)]
    if any(x is None or x["us_per_log_line"] <= 0 for x in v):
        missing.append(k)
    else:
        means[k] = statistics.mean([x["us_per_log_line"] for x in v])
if missing:
    print(f"作废：臂 {missing} 缺非零读数 ⇒ 判据空洞（坑 536/489）")
    sys.exit(2)
band = None
nv = [data["none"][r]["us_per_log_line"] for r in sorted(data["none"])]
if len(nv) >= 2:
    band = (max(nv) - min(nv)) / statistics.mean(nv) * 100.0
base = means["none"]
print(f"none 均值 {base:.1f} µs/行，噪声带 ±{band:.2f}%（{N} 轮极差/均值）")
d = {}
for k in arms[1:]:
    d[k] = (means[k] - base) / base * 100.0
    print(f"  {k:7s} = {means[k]:7.1f}  比 none {d[k]:+.2f}%  {'超带' if abs(d[k]) > band else '带内'}")
rss = {k: statistics.mean([data[k][r]["rss_after_mb"] - data[k][r]["rss_idle_mb"] for r in data[k]]) for k in arms}
for k in arms:
    print(f"  RSS 增量 {k:7s} = {rss[k]:6.0f} MB")

dg, dp, dz = d.get("ghost", 0.0), d.get("probe", 0.0), d.get("ghost0")
rc = 0
if "probe" in d and abs(dp) <= band:
    print(f"⇒ 混淆项定性：probe 臂（只多跑探针、全程无订阅）落在噪声带内（{dp:+.2f}%）"
          f"⇒ 探针副作用不成立，ghost 的 {dg:+.2f}% 不能记到探针头上")
elif "probe" in d:
    share = dp / dg * 100 if dg else 0.0
    print(f"⇒ 混淆项成立：ghost 的 {dg:+.2f}% 里有 {dp:+.2f}%（{share:.0f}%）来自探针请求撑大的状态"
          f"，真残差只有 {dg - dp:+.2f}%")
    if abs(dg - dp) <= band:
        print("  ⇒ 扣掉混淆后 ghost 与 none 同价 ⇒ #117① 摘订阅应改判 CLEAN，批 175 的性能栏须重写")
        rc = 1
if dz is not None:
    if abs(dz) <= band:
        print(f"⇒ 意外：ghost0（不探针）与 none 同价（{dz:+.2f}%）⇒ 写侧触发取消的担心未被读数支持，"
              f"须回头验 WS 是否真握手成功（未 101 则本臂口径不成立）")
        rc = 2
    else:
        print(f"⇒ 上限确认：ghost0 比 none 慢 {dz:+.2f}%（ghost 只有 {dg:+.2f}%）"
              f"⇒ 取消确实由下一次写触发；有后续日志时能摘、没有时永久滞留")
# 注（首轮实跑后补）：ghost0 ≈ none 还有第二种读法，且已排掉"WS 没握手成功"（各轮日志里没有
# "WARN WS 握手未 101"，ghost0 臂 fd 9→8 说明服务端确实收到过这条连接）。正解是**自愈**：
# RST 之后没有探针，但计量用的那一轮 burst 本身会产生 debug 日志 ⇒ 服务端在第一行日志上
# 写失败就摘了订阅 ⇒ 6600 行里只有 1 行走慢路径，摊到每行自然看不出来。
# ⇒ ghost0 不是"永久滞留的上限读数"，而是"自愈速度的上限读数"；真正的永久滞留只在
# "断连后再也没有任何日志"的场景里，那种场景每行成本为零（没有行），代价在内存不在 CPU。
json.dump({"n": N, "level": levels, "arms": arms, "band_pct": band,
           "means": means, "delta_vs_none_pct": d, "rss_delta_mb": rss,
           "confound_probe_pct": dp, "ghost0_pct": dz},
          open(os.path.join(O, "g10ghost2.json"), "w"), ensure_ascii=False, indent=1)
print("G10GHOST2 rc=%d" % rc)
sys.exit(rc)
PY
rc=$?
chown zen:zen "$O"/g10.gh121-*.log "$O"/glog.gh121-*.json "$O"/g10ghost2.json 2>/dev/null
echo "G10GHOST2 done rc=$rc $(date +%T)"
exit $rc
