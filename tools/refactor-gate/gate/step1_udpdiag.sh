#!/bin/bash
# Step 1 第五段：等前面的基线腿让出 18902/18903/18961 后，跑 UDP 六臂定性
# （direct-1/4 vs via-1/4 vs via-4-each vs via-4-split；后两条是 #77 的判别臂，
#   各 4 条独立隧道 ⇒ 剥离「共用隧道」这个放大器，看串话是否还在）。
# 为什么排在后面：udpdiag 要自己起一套台架代理，和基线腿抢同一批端口 —— 同时跑只会两边都假。
# 纪律：坑 435 不并发套跑；坑 484 门禁目录 root 属主必须为 0；一律 zen 运行（坑 468/475）。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
L=$O/udpdiag.log
say(){ echo "[$(date +%H:%M:%S)] $*" | tee -a "$L"; }

mkdir "$O/.udpdiag.lock" 2>/dev/null || { echo "FATAL 第五段已在跑"; exit 1; }
trap 'rmdir "$O/.udpdiag.lock" 2>/dev/null' EXIT

say "===== udpdiag start：等队列四让端口 ====="
while [ -d "$O/.requeue4.lock" ] || [ -d "$O/.baseline.lock" ] || \
      pgrep -f 'gate/(gperf|g6_lat|gload|gctl|gstorm|glog|goracle)[.]' >/dev/null; do
  say "等队列四让端口（gate 腿仍在跑）"; sleep 30
done
nroot=$(find "$G" -xdev -user root | wc -l)
[ "$nroot" = 0 ] || { say "FATAL 门禁目录有 $nroot 个 root 属主文件（坑 484）"; exit 1; }
ss -ltnup 2>/dev/null | grep -E ':(18902|18903|18961|18971|18972|18973|18974)\b' | \
  { grep -q . && say "WARN 端口未净，先看下面 pgrep 输出" || true; }
pgrep -af 'gate/udpprobe|origin_put169|miaomeng-cli' | head -6 | sed 's/^/  残留: /' | tee -a "$L"

say ">>> START udpdiag（六臂各 ${UDIAG_N:-300} 包，单包超时 ${UDIAG_TO:-0.6}s）"
python3 "$G/udpdiag.py" --n "${UDIAG_N:-300}" --timeout "${UDIAG_TO:-0.6}" \
  --bin "${UDIAG_BIN:-/home/zen/MiaoMeng/artifacts/beta1/miaomeng-cli-linux-x86_64}" \
  >> "$L" 2>&1; rc=$?
say ">>> DONE udpdiag rc=$rc"
grep -E '^(direct|via)-|^VERDICT|^echo 计数' "$L" | tail -16
exit $rc
