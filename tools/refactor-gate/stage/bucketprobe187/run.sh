#!/bin/bash
# 批 184 前置探针（仓颉侧）：实测 `std.collection.HashMap` 的迭代序，为 185A 面新增判据 `marshal.order_multi` 选键集。
#
# 为什么必须实测才能落判据：票 10 给的 6 键（m,c,x,a,q,k）之所以能挡 D 臂（字典序），是它**推**出来的；
# 但它挡不挡得住 F 臂（把 AnyMap 腿改成灌 HashMap 走桶序）取决于 Cangjie HashMap 的哈希/桶扩张，
# 票 10 明说未读源码、自标 `推断:`。坑 611 的口径是**期望值必须是断言而不是预测** ⇒ 先实测三向关系再固化。
#
# 达标口径（写死在下面，第 2 轮按实测机制改写过）：
#   ① 读数必须三趟一致（坑 558 同族：桶序若有进程级随机种子，这条判据根本不能进面）；
#   ② K/R 两条腿必须配齐（组数不等即 FAIL）——只有 K 腿分不开"真按插入序迭代"与"键集侥幸有序"；
#   ③ 至少要有一组键集偏离字典序（`bucket!=lex=true`）——否则 order_multi 连 D 臂的牙都没有；
#   ④ `t10_six` 单独报一行，好让批 184 直接判票 10 的建议是否照抄。
#   实测结论（01:00 这轮）：usable=0/9 而 偏离字典序=9/9、R 腿 9/9 insertion-order
#   ⇒ 票 10 设想的"桶序"这一维不存在，**F 臂是恒等变异**（坑 614），批 184 改 F′ 臂 + order_multi 收窄为两向。
#
# 纪律：必须以 zen(uid 1000) 跑（坑 468/475）；构建只认 `cjpm build success` 恰 1（坑 469）；
#      零字节读数直接 FATAL（坑 536）；判定行自己 tee 落盘（坑 561/580）；
#      本目录**不含** `target/` 与 `cjpm.lock`（生成物，跑完清掉再入库）。
set -u
D=$(cd "$(dirname "$0")" && pwd)
O=${O:-/home/zen/cjtmp/gate/out}
TAG=${TAG:-a}
RUNS=${RUNS:-3}
[ "$(id -u)" = 1000 ] || { echo "FATAL 本腿必须以 zen(uid 1000) 跑，当前 uid=$(id -u)（坑 468）"; exit 1; }
mkdir -p "$O"
LOG="$O/bucketprobe.$TAG.log"
DONE=0
trap 'rc=$?; [ "$DONE" = 1 ] || echo "BUCKETPROBE: FAIL (异常退出 rc=$rc)（判定行由 trap 兜底，坑 561/580）"' EXIT
exec > >(tee "$LOG") 2>&1

source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1
export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative
export TMPDIR=${TMPDIR:-/home/zen/cjtmp}

BLOG="$O/bucketprobe.build.$TAG.log"
if ! (cd "$D" && cjpm build > "$BLOG" 2>&1); then
  echo "FATAL cjpm build 非零退出，全文见 $BLOG"; tail -20 "$BLOG"; exit 1
fi
nb=$(grep -c 'cjpm build success' "$BLOG")
[ "$nb" = 1 ] || { echo "FATAL 'cjpm build success' 命中 $nb 次（应恰 1，坑 469）"; exit 1; }
BIN="$D/target/release/bin/main"
[ -x "$BIN" ] || { echo "FATAL 产物不存在：$BIN"; exit 1; }

# 三趟独立进程：桶序若带进程级随机化，三趟不会一致 ⇒ 该判据直接出局
for i in 1 2 3; do
  "$BIN" > "$O/bucketprobe.$TAG.r$i.raw" 2>&1
  rc=$?
  [ "$rc" = 0 ] || { echo "FATAL 第 $i 趟 rc=$rc"; exit 1; }
  [ -s "$O/bucketprobe.$TAG.r$i.raw" ] || { echo "FATAL 第 $i 趟读数为零字节（坑 536）"; exit 1; }
done
if ! cmp -s "$O/bucketprobe.$TAG.r1.raw" "$O/bucketprobe.$TAG.r2.raw" \
   || ! cmp -s "$O/bucketprobe.$TAG.r1.raw" "$O/bucketprobe.$TAG.r3.raw"; then
  echo "BUCKETPROBE: FAIL 三趟读数不一致 ⇒ HashMap 迭代序带进程级随机化，order_multi 不能进面（须改用别的桶序注入法）"
  diff "$O/bucketprobe.$TAG.r1.raw" "$O/bucketprobe.$TAG.r2.raw" | head -8 | sed 's/^/    /'
  exit 1
fi
echo "三趟（独立进程）读数逐字一致（坑 558 同族）"
grep '^K ' "$O/bucketprobe.$TAG.r1.raw" | sed 's/^/  /'

nus=$(grep -c 'usable=true' "$O/bucketprobe.$TAG.r1.raw")
nlx=$(grep -c 'bucket!=lex=true' "$O/bucketprobe.$TAG.r1.raw")
tot=$(grep -c '^K ' "$O/bucketprobe.$TAG.r1.raw")
[ "$tot" = 9 ] || { echo "BUCKETPROBE: FAIL K 腿组数=$tot（应为 9，main.cj 被改过而 run.sh 没跟上）"; exit 1; }
rtot=$(grep -c '^R ' "$O/bucketprobe.$TAG.r1.raw")
[ "$rtot" = "$tot" ] || { echo "BUCKETPROBE: FAIL R 腿组数=$rtot ≠ K 腿 $tot（反序对照漏配）"; exit 1; }
echo "  R 腿（反序插入对照）verdict 分布："
grep '^R ' "$O/bucketprobe.$TAG.r1.raw" | sed 's/^R \([a-z0-9_]*\) .*verdict=/    \1 = /' | sort | uniq -c | sed 's/^/  /'
grep '^R ' "$O/bucketprobe.$TAG.r1.raw" | sed 's/^/  /'
nins=$(grep -c 'verdict=insertion-order' "$O/bucketprobe.$TAG.r1.raw")
nbkt=$(grep -c 'verdict=content-bucket' "$O/bucketprobe.$TAG.r1.raw")
t10=$(grep '^K t10_six' "$O/bucketprobe.$TAG.r1.raw")
echo "  票 10 原建议：${t10#K }"
[ "$nlx" -ge 1 ] || { echo "BUCKETPROBE: FAIL 无任何键集偏离字典序 ⇒ order_multi 连 D 臂的牙都没有"; exit 1; }

DONE=1
echo "BUCKETPROBE: OK 三趟一致；机制定性 insertion-order=$nins/$tot content-bucket=$nbkt/$tot；"
echo "               三向不同(usable)=$nus/$tot，仅偏离字典序=$nlx/$tot"
if [ "$nus" = 0 ]; then
  echo "  ⇒ **Cangjie HashMap 的迭代序按插入序走**（反序插入即整体反序，散列大表亦然）："
  echo "     order_multi 能挡 D 臂（字典序），但**挡不住 F 臂**（灌 HashMap 输出与插入序同形）"
  echo "     ⇒ 批 184 的 F 臂须换注入法（如显式 sortKeys 之外的另一种确定序），order_multi 仍按本日志的 lex 偏离行固化（坑 611）"
else
  echo "  ⇒ 批 184 落 order_multi 时**只能抄本日志里的桶序实测行**，不许回头抄票 10 的推断（坑 611）"
fi
echo done
