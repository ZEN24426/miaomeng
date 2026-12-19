#!/bin/bash
# 批 183 诊断腿：把 inj186.py 的 D 臂注到工作树上、只建主工程、抓 Cangjie 报错的**行列原文**，然后立刻还原。
#
# 为什么要这条腿：NC-186 首跑里 NC-D 报 `error: unclosed delimiter: '('` 而 BUILD-FAIL，
# 但 nc186.build-core.log 已被后续臂覆盖 ⇒ 手里只有报错文本、没有位置，没法归因。
# D 臂是五臂里唯一证明"插入序语义"的一段，注入件建不起来 ≠ 判据红（坑 489），所以必须先让它建得起来。
#
# 纪律（照 nc186.sh 口径）：root 启动、构建一律 runuser zen（坑 468/529）；只认 `cjpm build success` 恰 1（坑 469）；
#   还原自证用双尺——与 out/src186.bak/yaml.cj 逐字节 cmp + git 侧差异哈希 == out/nc186.pinned（坑 588）；
#   trap 里必须还原（本腿会短暂把树留在注入态，异常退出也不许留给下一腿，坑 435/529）；
#   判定行自己 tee 落盘（坑 561/580）；flock 防并发（坑 435）。
set -u
O=/home/zen/cjtmp/gate/out
G=/home/zen/cjtmp/gate
K=/home/zen/MiaoMeng/miaomeng
Y=$K/src/common/yaml/yaml.cj
BAK=$O/src186.bak/yaml.cj
PIN=$O/nc186.pinned
ARM=${1:-D}
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

exec > >(tee "$O/diag186.log") 2>&1
[ "$(id -u)" = 0 ] || { echo "FATAL 必须以 root 启动（坑 529）"; exit 1; }
exec 9>/tmp/diag186.lock
flock -n 9 || { echo "FATAL 已有另一条 diag186 持锁 ⇒ 坑 435"; exit 1; }
[ -s "$BAK" ] || { echo "FATAL 缺备份件 $BAK（坑 536）⇒ 没有还原对照，不许动树"; exit 1; }
[ -s "$PIN" ] || { echo "FATAL 缺钉值件 $PIN（坑 536）"; exit 1; }

restored=0
restore(){
  local rc=0 now
  run "cp -p '$BAK' '$Y'" || { echo "  FATAL 还原 cp 失败"; rc=1; }
  cmp -s "$BAK" "$Y" || { echo "  FATAL 还原后与备份不同"; rc=1; }
  now=$( cd "$K" && git diff -- src/common/yaml/yaml.cj | sha256sum | cut -c1-16 )
  [ "$now" = "$(cat "$PIN")" ] || { echo "  FATAL 还原后差异哈希=$now ≠ 钉值=$(cat "$PIN")"; rc=1; }
  [ "$rc" = 0 ] && { echo "  还原已自证（cmp + 哈希 $now）"; restored=1; } || echo "  !! 还原自证失败 ⇒ 人工核对 $Y"
}
trap 'rc=$?; if [ "$restored" = 0 ]; then echo "DIAG186: 异常退出 rc=$rc ⇒ 兜底还原"; restore; fi; [ "$rc" = 0 ] || echo "DIAG186: FAIL (rc=$rc)"' EXIT

echo "== 0) 起点必须是修后态（注入痕 0、哈希相符）=="
n=$(grep -c 'NC-186-' "$Y"); echo "  注入痕=$n(须0)"
[ "$n" = 0 ] || { echo "FATAL 起点就是注入态 ⇒ 先跑 nc186 的还原，别在脏树上诊断"; exit 1; }

echo "== 1) 注入 $ARM 臂 =="
run "python3 $G/inj186.py $ARM $Y" || { echo "DIAG186: FAIL 注入件自身报错（见上）"; exit 1; }
cp -p "$Y" "$O/diag186.injected.$ARM.cj"
echo "  注入件留档 $O/diag186.injected.$ARM.cj（$(wc -c <"$O/diag186.injected.$ARM.cj")B）"
echo "  --- 注入件与修后态的差异（只看改了哪几行）---"
diff "$BAK" "$Y" | head -24
echo "  --- 追加的辅助函数原文 ---"
awk '/NC-186-D 注入件：把 AnyMap/,0' "$Y" | head -24

echo "== 2) 只建主工程，抓报错原文 =="
run "cd $K && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' > $O/diag186.build.$ARM.log"
ns=$(grep -c 'cjpm build success' "$O/diag186.build.$ARM.log")
echo "  cjpm build success=$ns（1=注入件其实建得起来，0=确实坏了）"
grep -nE 'error|warning.*unreachable|unclosed|expected' "$O/diag186.build.$ARM.log" | head -20

echo "== 3) 还原 =="
restore
[ "$restored" = 1 ] || exit 1
DONE=1
echo "DIAG186: OK（$ARM 臂构建标记数=$ns，报错原文见 $O/diag186.build.$ARM.log）"
echo done
