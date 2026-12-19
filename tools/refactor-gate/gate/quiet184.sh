#!/usr/bin/env bash
set -u
source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1
export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/cjnative/std/lib/linux-x86_64:/home/zen/cangjie/cangjie/cjnative/stdlib/lib/linux-x86_64:${LD_LIBRARY_PATH:-}
export TMPDIR=/home/zen/cjtmp
cd /home/zen/MiaoMeng/verify
for i in $(seq 1 "${ROUNDS:-20}"); do
    echo "== q$i $(date +%T) load=$(cut -d' ' -f1 /proc/loadavg)"
    VERIFY_ONLY=152A timeout 300 /home/zen/cjtmp/gate/out/g0-cli184 2>&1 | grep -E '^pass=|^FAIL|sig152.pump.diag|sig152.ign.diag'
done
