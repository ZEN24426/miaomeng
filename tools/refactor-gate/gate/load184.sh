#!/usr/bin/env bash
# 负载复现臂：用**已加固**的 g0-cli 跑 152A，同时压满机器，看 sig152.pump.reloads 能否复现红。
# 只跑 152A 单段，不是全量套跑实例（坑 435 不适用）。
set -u
O=/home/zen/cjtmp/gate/out
source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1
export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/cjnative/std/lib/linux-x86_64:/home/zen/cangjie/cangjie/cjnative/stdlib/lib/linux-x86_64:${LD_LIBRARY_PATH:-}
export TMPDIR=/home/zen/cjtmp
cd /home/zen/MiaoMeng/verify || exit 2

HOGS=()
cleanup() { for p in "${HOGS[@]}"; do kill "$p" 2>/dev/null; done; }
trap cleanup EXIT INT TERM
for i in $(seq 1 40); do
    ( exec 1>/dev/null 2>/dev/null; timeout -s KILL 600 bash -c 'while :; do :; done' ) &
    HOGS+=("$!")
done
sleep 2
echo "== load after hogs: $(cat /proc/loadavg) cores=$(nproc)"
for i in $(seq 1 "${ROUNDS:-30}"); do
    echo "== r$i $(date +%T) load=$(cut -d' ' -f1 /proc/loadavg)"
    VERIFY_ONLY=152A timeout 600 /home/zen/cjtmp/gate/out/g0-cli184 2>&1 \
        | grep -E '^pass=|^FAIL|sig152.pump.diag|sig152.ign.diag'   # ign.diag 带 strands=，#149 第 1 步的缺口就在这
done
echo "== load at end: $(cat /proc/loadavg)"
