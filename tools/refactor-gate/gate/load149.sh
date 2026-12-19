#!/usr/bin/env bash
# #149 第 1 步加强臂：先把机器压满（load 稳定 >2×cores）再开始取数，趟数拉长。
# 用冻结副本 g0-cli184.b149，免得与同批 #147 的重建互相污染读数坐标系。
# 只跑 152A 单段，不是全量套跑实例（坑 435 不适用）。
set -u
source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1
export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/cjnative/std/lib/linux-x86_64:/home/zen/cangjie/cangjie/cjnative/stdlib/lib/linux-x86_64:${LD_LIBRARY_PATH:-}
export TMPDIR=/home/zen/cjtmp
cd /home/zen/MiaoMeng/verify || exit 2
BIN=${BIN:-/home/zen/cjtmp/gate/out/g0-cli184.b149}
HOGS=()
cleanup() { for p in "${HOGS[@]}"; do kill "$p" 2>/dev/null; done; }
trap cleanup EXIT INT TERM
for i in $(seq 1 "${HOGN:-48}"); do
    ( exec 1>/dev/null 2>/dev/null; timeout -s KILL "${HOGSEC:-1800}" bash -c 'while :; do :; done' ) &
    HOGS+=("$!")
done
# 预热：loadavg 是 1 分钟均值，不等饱和就开始取数等于测了个空载
for w in $(seq 1 12); do
    l=$(cut -d' ' -f1 /proc/loadavg)
    echo "== warmup $w load=$l"
    awk -v l="$l" 'BEGIN{exit !(l>32)}' && break
    sleep 5
done
for i in $(seq 1 "${ROUNDS:-150}"); do
    echo "== r$i $(date +%T) load=$(cut -d' ' -f1 /proc/loadavg)"
    VERIFY_ONLY=152A timeout 600 "$BIN" 2>&1 \
        | grep -E '^pass=|^FAIL|sig152.pump.diag|sig152.ign.diag'
done
echo "== load at end: $(cat /proc/loadavg)"
