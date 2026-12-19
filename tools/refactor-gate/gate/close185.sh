#!/bin/bash
# 批 182 收盘腿：链前置 → 注入态自证 → 面锚点原位 → 树指纹 → 出 tree185.manifest → 工件沿用自证。
#
# 与批 181 的 close184 的**根本差别**（别照抄）：本批 src **零改动**（只动 verify 面与台架），
# 所以"对 HEAD 零差异"这把尺子重新有效——批 181 因为它失效才换成 NC 备份比对（坑 588）。
# 本批的注入态自证因此是**双尺**：
#   ① `git diff --name-only HEAD -- src` 必须为空（产品树整棵干净，含 signal.cj / entry.cj 两件注入件）；
#   ② 注入痕 grep：NC184 / NCSTRAND / NCPUMP 各须 0 命中。
#
# 树指纹：PREV=out/tree184.manifest 的 **17 条**，本批必变的只有 `verify/src/t_signal152.cj`
#        ⇒ 16 条沿用件须逐条同 sha。**signal.cj 也在沿用集里**：NC 的 D1 臂刚注入过它，
#        这一条正是"还原真的回到被验过的那棵树"的机器证据，不许当装饰删掉。
#        （批 181 收盘腿把 PREV 计数写成 13 而实际 17，是坑 549/578 那一族；本件按 17 断言。）
# 新盘：16 沿用 + 新 t_signal152.cj + **新增 hub/entry/entry.cj**（本批 D2 臂的注入件，第一次进清单）= **18 条**
#      ⇒ **批 183 的 PREV 计数按 18 写**，且它若有 src 改动要像批 181 那样改用 NC 备份尺子。
# 工件：本批不重建（src 零改）⇒ 沿用批 181 出货 sha 并**逐字比对**（照 close183 的第 ③ 条口径），
#      而不是像 close184 那样"只验自洽"。漂了就是有人在本批里偷偷重建了工件却没记账。
#
# 纪律：坑 499 前置不齐不许记绿；坑 528 归档不覆盖；坑 549 起点只按内容比；坑 561/580 判定行自己 tee 落盘；
#      坑 587 期望值只引已固化原件（WANT_FULL/工件 sha 的出处写在下面，不靠记忆）。
set -u
O=/home/zen/cjtmp/gate/out
G=/home/zen/cjtmp/gate
K=/home/zen/MiaoMeng/miaomeng
V=/home/zen/MiaoMeng/verify
ART=/home/zen/MiaoMeng/artifacts/beta1
FACE=$V/src/t_signal152.cj
MAN=$O/tree185.manifest
PREV=$O/tree184.manifest          # 批 181 收盘件（17 条）——本批起点
PREV_N=17
NEW_N=18
INJ="src/common/signal/signal.cj src/hub/entry/entry.cj"

# 工件 sha 出处：artifacts/beta1/SHA256SUMS（批 181 art184.sh 落的盘），本批不该动它
EXPECT_CORE=f59fac24861e85028a12393d3a61eef00c6e36b00f808510ca5cd01d50085ad8
EXPECT_CLI=515a7996f2185ac78299b37005b3a663414543d0b2e0b7560a7607782a4bc3a2

exec > >(tee "$O/close185.log") 2>&1

# 0) 链条前置（坑 499：NC 与入树链都得先绿）
while ! grep -q '^STEP185: ' "$O/step185.log" 2>/dev/null; do sleep 15; done
grep -q '^STEP185: OK' "$O/step185.log" || { echo "STOP185 step185 未绿：$(grep -a '^STEP185: ' "$O/step185.log")"; exit 1; }
while pgrep -f 'step185\.sh$' >/dev/null; do sleep 5; done
grep -q '^NCPUMP185: OK' "$O/ncpump185.log" 2>/dev/null \
  || { echo "STOP185 ncpump185.log 无 NCPUMP185: OK ⇒ D1/D2 反向对照没闭合（PROBE 不算），不许收盘（坑 499/592）"; exit 1; }
echo "chain ok $(date +%T)（step185 已绿且进程退出、NCPUMP185 已 OK）"

fail=0
cd "$K" || exit 1
# 1) 注入态自证（src 零改动 + 注入痕为 0）
changed=$(git diff --name-only HEAD -- src | tr '\n' ' ')
echo "  git 侧 src 改动集=[$changed]（须空）"
[ -z "$changed" ] || { echo "  FATAL src 有未声明改动 ⇒ 现场不在被验过的那棵树上"; fail=1; }
for pat in NC184 NCSTRAND NCPUMP; do
  n=$(grep -rIl "$pat" src 2>/dev/null | tr '\n' ' ')
  echo "  注入痕 $pat=[$n]"
  [ -z "$n" ] || fail=1
done
[ -d "$O/src_pump185.bak" ] && { echo "  WARN NC 备份目录仍在 $O/src_pump185.bak ⇒ 还原腿没走到 self-rmtree（不影响判定，但要看是不是中途退出）"; }
[ "$fail" = 0 ] || { echo "CLOSE185: FAIL 注入态自证不过 ⇒ 不许出货"; exit 1; }

# 2) 面锚点原位（本批唯一改动件；计数写死，与 PUMPDEL-154.md §七 处置段同口径）
nSpin=$(grep -c 'while (pump\.WaiterThread() == UInt64(0) && spin < 40) {' "$FACE")
nObs=$(grep -c 'spinAt\.store(spin)' "$FACE")
nDiag=$(grep -c 'spin=\${spinAt\.load()}' "$FACE")
nOld=$(grep -c 'sleep(Duration\.millisecond \* 30)' "$FACE")
nDel=$(grep -c 'check("sig152\.pump\.proc\.delivered"' "$FACE")
nPrem=$(grep -c 'check("sig152\.pump\.proc\.premise"' "$FACE")
lObs=$(grep -n 'spinAt\.store(spin)' "$FACE" | head -1 | cut -d: -f1)
lSent=$(grep -n 'procSent\.store(1)' "$FACE" | head -1 | cut -d: -f1)
echo "  锚点：自旋=$nSpin(须1) spinAt.store=$nObs(须1) diag=$nDiag(须1) 旧sleep=$nOld(须0) delivered判据=$nDel(须1) premise判据=$nPrem(须1) 顺序 ${lObs:-?}<${lSent:-?}"
[ "$nSpin" = 1 ] && [ "$nObs" = 1 ] && [ "$nDiag" = 1 ] && [ "$nOld" = 0 ] && [ "$nDel" = 1 ] && [ "$nPrem" = 1 ] \
  && [ -n "$lObs" ] && [ -n "$lSent" ] && [ "$lObs" -lt "$lSent" ] \
  || { echo "CLOSE185: FAIL 面锚点与 §七 口径不符"; exit 1; }

# 3) 树指纹：PREV 17 条里摘掉本批必变的那 1 条 ⇒ 16 条沿用逐条同 sha
[ -f "$PREV" ] || { echo "CLOSE185: FAIL 缺 $PREV ⇒ 没有批 181 收盘态可比，\"零改\"无法自证"; exit 1; }
[ "$(wc -l < "$PREV")" = "$PREV_N" ] || { echo "CLOSE185: FAIL 批 181 清单条目数=$(wc -l < "$PREV")（应是 $PREV_N，坑 549/578）"; exit 1; }
awk '{print $2}' "$PREV" | grep -v '/t_signal152.cj$' | sort > "$O/src185.list"
nkeep=$(wc -l < "$O/src185.list")
echo "  沿用比对 $nkeep 条（$PREV_N − 本批必变 1）"
while read -r f; do [ -f "$f" ] || { echo "  FATAL 清单里的件已不存在：$f"; exit 1; }; done < "$O/src185.list"
# 两侧集合同形（批 181 首跑栽过的"判据永假"，坑 580 那族）：prev 侧也只取清单里那 16 条
awk 'NR==FNR{k[$0]=1;next} ($2 in k)' "$O/src185.list" "$PREV" | sort -k2 > "$O/tree185.keep.prev"
[ "$(wc -l < "$O/tree185.keep.prev")" = "$nkeep" ] \
  || { echo "CLOSE185: FAIL 对照侧条数=$(wc -l < "$O/tree185.keep.prev") ≠ $nkeep ⇒ PREV 里有清单外的路径写法，尺子断了"; exit 1; }
while read -r f; do sha256sum "$f"; done < "$O/src185.list" | sort -k2 > "$O/tree185.keep.now"
if ! diff -u "$O/tree185.keep.prev" "$O/tree185.keep.now" > "$O/tree185.keep.diff" 2>&1; then
  echo "CLOSE185: FAIL 树与批 181 收盘态有 sha 差异（全文 $O/tree185.keep.diff）"
  sed -n '1,10p' "$O/tree185.keep.diff" | sed 's/^/    /'
  exit 1
fi
echo "  其余 $nkeep 条逐条同 sha（含 NC 注入件 signal.cj ⇒ 还原回到被验过的那棵树）"

# 4) 新盘 manifest：16 沿用 + 本批改动的面 + 本批新登记的产品件（entry.cj）
#    清单是**累计起点**不是"本批改动清单"（坑 536 反面），沿用件必须先落进去。
while read -r f; do sha256sum "$f"; done < "$O/src185.list" > "$MAN"
sha256sum "$FACE" >> "$MAN"
for f in src/hub/entry/entry.cj; do sha256sum "$K/$f" >> "$MAN"; done
sort -k2 -o "$MAN" "$MAN"
ndup=$(awk '{print $2}' "$MAN" | sort | uniq -d | wc -l)
[ "$ndup" = 0 ] || { echo "CLOSE185: FAIL manifest 有 $ndup 个重复路径 ⇒ 清单不可用"; exit 1; }
[ "$(wc -l < "$MAN")" = "$NEW_N" ] \
  || { echo "CLOSE185: FAIL manifest 条数=$(wc -l < "$MAN") ≠ 预期 $NEW_N（沿用 $nkeep + 面 1 + 产品注入件 1）⇒ 有件漏落"; exit 1; }
echo "  tree185.manifest $NEW_N 条；**批 183 的 PREV 计数按这个值写**："
sed 's|^/home/zen/MiaoMeng/|  |' "$MAN" | sed 's/\(.\{16\}\)\S*/\1…/'
# 变动面要看得见：新 sha 与 PREV 里那条不同才算"本批确实改了它"（改了却没漂 ⇒ 抄错件）
oldface=$(awk '$2 ~ /t_signal152.cj$/{print $1}' "$PREV")
newface=$(awk '$2 ~ /t_signal152.cj$/{print $1}' "$MAN")
[ -n "$oldface" ] && [ -n "$newface" ] && [ "$oldface" != "$newface" ] \
  || { echo "CLOSE185: FAIL t_signal152.cj 的 sha 未随本批变化（旧=${oldface:0:12} 新=${newface:0:12}）"; exit 1; }
echo "  面 sha 已换：${oldface:0:12}… → ${newface:0:12}…（批 183 拿这条比零改）"

# 5) 工件：本批**不重建** ⇒ 逐字沿用批 181 的出货 sha
[ -f "$ART/SHA256SUMS" ] || { echo "CLOSE185: FAIL 缺 $ART/SHA256SUMS"; exit 1; }
rc=0; ( cd "$ART" && sha256sum -c SHA256SUMS > "$O/artcheck185.log" 2>&1 ) || rc=$?
nok=$(grep -c ': OK$' "$O/artcheck185.log"); nsu=$(grep -c '^[0-9a-f]\{64\}  ' "$ART/SHA256SUMS")
echo "  SHA256SUMS rc=$rc，OK $nok/$nsu 行" | tee -a "$O/artcheck185.log"
[ "$rc" = 0 ] && [ "$nok" = "$nsu" ] || { echo "CLOSE185: FAIL SHA256SUMS 校验不过（$O/artcheck185.log）"; exit 1; }
c=$(awk '$2=="harbor-core-linux-x86_64"{print $1; exit}' "$ART/SHA256SUMS")
m=$(awk '$2=="miaomeng-cli-linux-x86_64"{print $1; exit}' "$ART/SHA256SUMS")
[ "$c" = "$EXPECT_CORE" ] && [ "$m" = "$EXPECT_CLI" ] \
  || { echo "CLOSE185: FAIL 工件 sha 与批 181 出货不符 core=${c:0:12}… cli=${m:0:12}…（本批 src 零改，不该重建）"; exit 1; }
echo "  出货件与批 181 逐字相同（core=${c:0:12}… cli=${m:0:12}…）⇒ 本批确实没动产品树"

echo "CLOSE185: OK 注入态双尺自证 + 面锚点原位 + $nkeep 条沿用零改 + manifest $NEW_N 条 + 工件沿用相符 $(date +%T)"
echo done
