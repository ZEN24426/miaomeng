#!/usr/bin/env bash
set -eu
source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1
export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/cjnative/std/lib/linux-x86_64:/home/zen/cangjie/cangjie/cjnative/stdlib/lib/linux-x86_64:${LD_LIBRARY_PATH:-}
export TMPDIR=/home/zen/cjtmp
cd /home/zen/MiaoMeng/verify
cjpm build 2>&1 | tail -6
cp -f target/release/bin/main /home/zen/cjtmp/gate/out/g0-cli184
sha256sum /home/zen/cjtmp/gate/out/g0-cli184
echo BUILD184: OK
