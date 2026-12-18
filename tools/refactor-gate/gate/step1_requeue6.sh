#!/bin/bash
# Step 1 第六段：把 gperf v2（sha256 内容校验 + GC 列）先短腿自证、再重出正式基线。
# 为什么排在 udpdiag 之后：短腿要占 18902/18903/18911，和 UDP 四臂定性台架同一批端口（坑 486）。
# 纪律：坑 435 不并发套跑；坑 484 root 属主必须为 0；一律 zen 运行（坑 468/475）；
#       短腿不通过就不许跑正式基线（否则又是一轮 40 分钟拿不到 sha/GC 列的废产物）。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
L=$O/requeue6.log
say(){ echo "[$(date +%H:%M:%S)] $*" | tee -a "$L"; }

mkdir "$O/.requeue6.lock" 2>/dev/null || { echo "FATAL 第六段已在跑"; exit 1; }
trap 'rmdir "$O/.requeue6.lock" 2>/dev/null' EXIT

say "===== requeue6 start ====="
while [ -d "$O/.udpdiag.lock" ] || [ -d "$O/.requeue4.lock" ] || [ -d "$O/.baseline.lock" ] || \
      pgrep -f 'gate/(gperf|g6_lat|gload|gctl|gstorm|glog|goracle|udpdiag)[.]' >/dev/null; do
  say "等前段让端口"; sleep 30
done
nroot=$(find "$G" -xdev -user root | wc -l)
[ "$nroot" = 0 ] || { say "FATAL 门禁目录有 $nroot 个 root 属主文件（坑 484）"; exit 1; }
[ -f "$G/gcspy.so" ] || { say "FATAL 缺 gcspy.so（GC 列会全 '?'）"; exit 1; }

# 清场：只杀 cmdline 含自家门禁目录的台架残留，绝不碰 harbor.service / harbor-core / charon
for pid in $(ss -ltnup 2>/dev/null | grep -E ':(1909[0-9]|1890[2-9]|1891[0-9]|1896[0-9]|18971)\b' \
             | grep -oP 'pid=\K[0-9]+' | sort -u); do
  if tr '\0' ' ' < "/proc/$pid/cmdline" 2>/dev/null | grep -q 'cjtmp/gate'; then
    say "  清场：杀台架孤儿 $pid $(tr '\0' ' ' <"/proc/$pid/cmdline" | cut -c1-64)"
    kill -9 "$pid" 2>/dev/null
  fi
done
sleep 2

say ">>> START smoke（单臂 dl，验 sha256 与 GC 列真落数）"
LEGS=dl NS=1 ROUNDS=1 bash "$G/gperf.sh" collect smoke >> "$L" 2>&1; rc=$?
S=$O/dlup.smoke.out
say ">>> DONE smoke rc=$rc"
[ -s "$S" ] || { say "FATAL 无 $S，正式基线不跑"; exit 1; }
grep -E '^(dl-|HOLLOW|GCLINE|GC |GC$|COLLECT|档位)' "$S" | sed 's/^/  smoke: /' | tee -a "$L"
# 三条硬自证：① sha 列出现且被实际校验（校 N 个，N>0）② GC 列是数字而非 '?'
# ③ 探针过正向对照（至少一根臂 count>0）——否则 GC=0 会被下游读成「本腿无 GC」
oksha=$(grep -cE '长度不符=[0-9]+ sha不符=[0-9]+' "$S")
okgc=$(grep -cE '客户端GC=[0-9]+ 服务端GC=[0-9]+' "$S")
gcpos=$(grep -oE '客户端GC=[0-9]+ 服务端GC=[0-9]+' "$S" | grep -cE 'GC=[1-9]')
gcbad=$(grep -cE "客户端GC=\?|GC 自证 BAD|GC 自证 未挂" "$S")
say "smoke 自证：sha列=$oksha GC列=$okgc（count>0 的臂=$gcpos）GC断线=$gcbad"
[ "$oksha" -ge 1 ] && [ "$okgc" -ge 1 ] && [ "$gcbad" = 0 ] || \
  { say "FATAL smoke 未过自证 ⇒ v2 的 sha/GC 口径没真跑起来，先修脚本再重采"; exit 1; }
[ "$gcpos" -ge 1 ] || say "NOTE smoke 无 count>0 的臂：短腿流量小属正常，正式基线再看这条"

# 第二段自证：udpprobe 改成「每流一次 ASSOCIATE + 隧道不提前关」后，先花 1 分钟确认
# UDP 腿不再是探针造出来的假丢包，再决定要不要花 40 分钟采正式基线（旧口径 via-4 丢 64.67%）。
say ">>> START udpchk（200 包 / 4 流，验新 ASSOCIATE 口径）"
LEGS=udp UDP_N=200 UDP_STREAMS=4 ROUNDS=1 bash "$G/gperf.sh" collect udpchk >> "$L" 2>&1; rc=$?
U=$(ls -t "$O"/udp.udpchk.jsonl 2>/dev/null | head -1)
if [ -n "$U" ]; then
  python3 - "$U" >> "$L" 2>&1 <<'PY'
import json, sys
for ln in open(sys.argv[1], encoding="utf-8"):
    if not ln.strip():
        continue
    r = json.loads(ln)
    print(f"udpchk arm={r['arm']} pkts={r['packets']} 丢={r['loss_pct']}% "
          f"超时={r.get('timeout')} 串话={r.get('mismatch')} 空洞={r.get('hollow')} "
          f"p50={r['p50_ms']}ms p99={r['p99_ms']}ms ASSOCIATE失败={r.get('associate_fail')}")
PY
else
  say "FATAL udpchk 无采样（$O/udp.udpchk.jsonl 空）⇒ UDP 腿口径未跑通，先修再采基线"; exit 1
fi
grep -E '^udp-' "$O/dlup.udpchk.out" 2>/dev/null | sed 's/^/  udpchk: /' | tee -a "$L"

say ">>> START gperf v2 baseline（b1+b2 重采，含 sha256+GC）"
bash "$G/gperf.sh" baseline >> "$L" 2>&1; rc=$?
[ -f "$O/perf.baseline.json" ] || { say ">>> FAIL gperf rc=$rc 缺产物 perf.baseline.json"; exit 1; }
say ">>> DONE gperf rc=$rc 产物 perf.baseline.json"
touch "$O/.done6.gperf"

say ">>> START bcmp（全腿自洽）"
python3 "$G/baseline_cmp.py" --legs g7,g8,g10,g11,g12 --tags b1,b2 >> "$L" 2>&1
say ">>> DONE bcmp rc=$?（非零=腿不自洽，报告照出）"
touch "$O/.done6.bcmp"

say ">>> START report"
python3 "$G/gate_report.py" >> "$L" 2>&1; say ">>> DONE report rc=$?"
touch "$O/.done6.report"
say "===== requeue6 end  DONE=$(grep -c '>>> DONE' "$L") FAIL=$(grep -c '>>> FAIL' "$L") ====="
grep -hE '>>> (DONE|FAIL)|HOLLOW|GCLINE|GC |PERF 自洽|ABORT|requeue6 end' "$L" | tail -16
