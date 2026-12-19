#!/bin/bash
# 批 187 面有牙反证：189A 面在"改前形状（matchRules 全程持锁跨拨号）"下必须红，
# 且红的恰是两条主证（拨号窗口内探针 / 拨号窗口内重载），反证臂（扫描窗口内拿不到）不许变。
# 跑完必须把 tunnel.cj 还原并重建，否则产品树留在改前态。
set -u
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
O=/home/zen/cjtmp/gate/out
MM=/home/zen/MiaoMeng/miaomeng
VF=/home/zen/MiaoMeng/verify
T=$MM/src/tunnel/tunnel.cj
mkdir -p "$O"
[ -s "$O/tunnel.cj.post190" ] && { echo "SKIP/ABORT：$O/tunnel.cj.post190 已存在（坑 528 不覆盖对照件）"; exit 1; }

cp -p "$T" "$O/tunnel.cj.post190"
chown zen:zen "$O/tunnel.cj.post190"
restore() {
  cp -p "$O/tunnel.cj.post190" "$T"
  chown zen:zen "$T"
  runuser -u zen -- bash -c "$ENV; cd $VF && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success'" \
    | xargs -I{} echo "[RESTORE] verify 重建 success 行数={}（须为 1）"
  runuser -u zen -- bash -c "$ENV; cd $MM && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success'" \
    | xargs -I{} echo "[RESTORE] 主工程重建 success 行数={}（须为 1）"
  echo "[RESTORE] sha $(sha256sum "$T" | cut -c1-12) == $(sha256sum "$O/tunnel.cj.post190" | cut -c1-12)"
}
trap restore EXIT

git -C "$MM" show HEAD:src/tunnel/tunnel.cj > "$T"
chown zen:zen "$T"
echo "== 改前形状：锁数/站点账 =="
python3 /home/zen/cjtmp/gate/gate.py --root "$MM" > /tmp/pre190.json 2>/dev/null
python3 -c "
import json;d=json.load(open('/tmp/pre190.json'))
print('lockdial_total',d['lockdial_total'],'sites',d['lockdial_sites'],'lock_total',d['lock_total'])
"
echo "== 改前形状重建 verify 并跑 189A 三轮 =="
for r in 1 2 3; do
  runuser -u zen -- bash -c "$ENV; cd $VF && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success'" > /tmp/b$r.n
  bn=$(cat /tmp/b$r.n)
  out=$(runuser -u zen -- bash -c "$ENV; cd $VF && VERIFY_ONLY=189A timeout 300 ./target/release/bin/main 2>&1")
  echo "round$r build_success=$bn $(echo "$out" | grep -E '^pass=' | tail -1) $(echo "$out" | grep -E '^RESULT' | tail -1)"
  echo "$out" | grep -E '^FAIL' | sed 's/^/  红: /'
done
