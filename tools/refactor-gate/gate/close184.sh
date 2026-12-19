#!/bin/bash
# 批 181（#36/#147 两处装载期修复 + 新面 184A）收盘腿：链前置 → 注入态自证 → 锚点原位 → 树指纹 → 出 tree184.manifest。
#
# 与批 180 的 close183 有一处**根本不同**，别照抄：批 180 是"src 零改"，收盘可以拿 `git hash-object` 对 HEAD blob 自证；
# 本批 src **就是要改**（两处 IsAnyMap），批内改动又尚未提交 ⇒ "对 HEAD 零差异"根本不成立（坑 588 的同一个坑，
# 首跑 ncsmux184 就是被这条误判成"静默留在注入态"）。所以本腿的注入态自证换成两把与 HEAD 无关的尺子：
#   ① 逐字节比 **NC 备份**（out/src_smux184.bak/ 是四臂开工那一刻的"修复在位"现场，sha 已在 ncsmux184.log 里量过）；
#   ② `git diff --name-only HEAD` 必须**恰为本批声明的那几件** ⇒ 既证明没留注入态，也证明没顺手改到别处。
# 再叠一条与 HEAD 无关的注入痕 grep（NC184 / NCSTRAND 各须 0 命中）。
#
# ③ 树指纹：批 180 收盘件 tree183.manifest 的 13 条里，本批必变的是 verify/src/main.cj（登记 184A）；
#    若 #149 同批（WITH_STRAND=1）再加 t_signal152.cj。其余逐条须同 sha——**一条都不许"顺手"漂**。
# ④ 本批改动面 pin 成 sha 落入 tree184.manifest，作为批 182 的起点（不登记 ⇒ 下一批的"零改"判据碰不到本批改动，坑 536 反面）。
#    为什么 pin 而不是"取现场值写进去"：现场值自证等于没证（任何脏态都会被记成事实）；
#    这里的 sha 出处是 NC 四臂验收后的现场（四臂全过 + Z 腿还原全绿 ⇒ 现场就是被验过的那棵树）。
# ⑤ 工件：本批**要重建**，故不沿用批 178 的 EXPECT sha；只验 `sha256sum -c` 全过 + BUILDINFO 里的 sha 与盘上一致，
#    真正的"新 sha 进台账"由 art184.sh 与文档四件负责（顺序：step → art → close 的工件段，别在 close 里凭记忆填数）。
#
# 纪律：坑 499 前置不齐不许记绿；坑 529 root 启动；坑 549 起点只按内容比（stamp 不可信）；
#      坑 558/561 判定行既落 log 又进 md（import.sh 的 close1*/artcheck* 通配灌进 records/NC.md）；坑 580 判定行自己 tee 落盘。
#      本件首跑自曝一条：**比对两侧的集合要同形**——摘件只摘了 now 侧，13 条对 11 条 ⇒ diff 永红、树却被误判成漂移
#      （见 §3 的 awk 与条数断言）。这类"判据永假"和"判据永真"一样危险：它报错，但报错的原因是尺子而不是现场。
set -u
O=/home/zen/cjtmp/gate/out
G=/home/zen/cjtmp/gate
K=/home/zen/MiaoMeng/miaomeng
V=/home/zen/MiaoMeng/verify
ART=/home/zen/MiaoMeng/artifacts/beta1
BAK=$O/src_smux184.bak
MAN=$O/tree184.manifest
PREV=$O/tree183.manifest           # 批 180 收盘件（13 条）——本批起点
WITH_STRAND=${WITH_STRAND:-1}

# 本批声明的改动集（相对 HEAD=批 180 收盘提交 004efe8）
SRC_CHG="src/adapter/parser.cj src/adapter/provider/parser.cj"
FACE_CHG="src/main.cj src/t_smux184.cj"
[ "$WITH_STRAND" = 1 ] && FACE_CHG="$FACE_CHG src/t_signal152.cj"

exec > >(tee "$O/close184.log") 2>&1

# 0) 链条前置
while ! grep -q '^STEP184: ' "$O/step184.log" 2>/dev/null; do sleep 15; done
grep -q '^STEP184: OK' "$O/step184.log" || { echo "STOP184 step184 未绿：$(grep -a '^STEP184: ' "$O/step184.log")"; exit 1; }
while pgrep -f 'step184\.sh$' >/dev/null; do sleep 5; done
grep -q '^NCSMUX184: OK' "$O/ncsmux184.log" 2>/dev/null \
  || { echo "STOP184 ncsmux184.log 无 NCSMUX184: OK ⇒ 四臂反向对照没闭合，不许收盘（坑 499）"; exit 1; }
if [ "$WITH_STRAND" = 1 ]; then
  grep -q '^NCSTRAND184: OK' "$O/ncstrand184.log" 2>/dev/null \
    || { echo "STOP184 ncstrand184.log 无 NCSTRAND184: OK ⇒ #149 三臂没闭合（若本批不做搁浅腿，改 WITH_STRAND=0 重跑）"; exit 1; }
fi
echo "chain ok $(date +%T)（step184 已绿且进程退出、NC 腿已 OK）"

fail=0
cd "$K" || exit 1
# 1) 注入态自证（备份逐字节 + 注入痕 grep + 改动集恰等）
for pair in "adapter_parser.cj src/adapter/parser.cj" "provider_parser.cj src/adapter/provider/parser.cj"; do
  set -- $pair
  [ -s "$BAK/$1" ] || { echo "  FATAL 缺 NC 备份 $BAK/$1 ⇒ 尺子断了（四臂是否被中断？）"; fail=1; continue; }
  cmp -s "$BAK/$1" "$K/$2" && echo "  原位 $2（对 NC 备份逐字节一致）" \
    || { echo "  FATAL $2 与 NC 备份不一致 ⇒ 现场不在被验过的那棵树上"; fail=1; }
done
nhit=$(grep -rn 'NC184' src/adapter/parser.cj src/adapter/provider/parser.cj 2>/dev/null | wc -l)
shit=$(grep -c 'NCSTRAND' src/common/signal/signal.cj 2>/dev/null)
echo "  注入痕 grep：NC184=$nhit NCSTRAND=${shit:-0}（均须 0）"
[ "$nhit" = 0 ] && [ "${shit:-0}" = 0 ] || fail=1
[ -d "$BAK" ] || echo "  WARN $BAK 已被删 ⇒ 本腿的 ① 尺子失效，先确认是不是上一腿手工清的"
cd "$K" || exit 1
# 只在 src/ 范围比：tools/refactor-gate（台架与记录本批必然新增）与 verify/（另一棵非 git 树）不算 src 改动集
changed=$(git diff --name-only HEAD -- src | sort | tr '\n' ' ')
want=$(printf '%s\n' $SRC_CHG | sort | tr '\n' ' ')
echo "  git 侧 src 改动集：现=[$changed]  声明=[$want]"
[ "$changed" = "$want" ] || { echo "  FATAL src 改动集与声明不符 ⇒ 有顺手改动或修复丢失"; fail=1; }
[ "$fail" = 0 ] || { echo "CLOSE184: FAIL 注入态/改动集自证不过 ⇒ 不许出货"; exit 1; }

# 2) 锚点原位（本批两处修复的唯一"接线在装载期"证据，计数写死）
nA=$(grep -c 'utils\.IsAnyMap(smuxRaw.getOrThrow())' src/adapter/parser.cj)
nB=$(grep -c 'utils\.IsAnyMap' src/adapter/provider/parser.cj)
nC=$(grep -c 'utils\.AnyMapContains' src/adapter/provider/parser.cj)
nD=$(grep -c 'HashMap<String, Any>).isSome()' src/adapter/parser.cj)
nE=$(grep -c 'NewSingMux' src/adapter/parser.cj)
echo "  锚点：P/IsAnyMap(smux)=$nA(须1) Q/IsAnyMap=$nB(须1) Q/AnyMapContains=$nC(须1) P/旧硬cast=$nD(须0) P/NewSingMux=$nE(须≥1)"
[ "$nA" = 1 ] && [ "$nB" = 1 ] && [ "$nC" = 1 ] && [ "$nD" = 0 ] && [ "$nE" -ge 1 ] \
  || { echo "CLOSE184: FAIL 修复锚点与 SMUX-184.md 口径不符"; exit 1; }

# 3) 树指纹：批 180 的 13 条，摘掉本批必变的（main.cj [+ t_signal152.cj]），其余逐条同 sha
[ -f "$PREV" ] || { echo "CLOSE184: FAIL 缺 $PREV ⇒ 没有批 180 收盘态可比，"零改"无法自证"; exit 1; }
[ "$(wc -l < "$PREV")" = 13 ] || { echo "CLOSE184: FAIL 批 180 清单条目数=$(wc -l < "$PREV")（应是 13）"; exit 1; }
awk '{print $2}' "$PREV" | grep -v "/main.cj$" > "$O/src184.raw"
[ "$WITH_STRAND" = 1 ] && { grep -v "/t_signal152.cj$" "$O/src184.raw" > "$O/src184.list"; } || cp "$O/src184.raw" "$O/src184.list"
sort -o "$O/src184.list" "$O/src184.list"
nkeep=$(wc -l < "$O/src184.list")
echo "  沿用比对 $nkeep 条（13 − 本批必变 $( [ "$WITH_STRAND" = 1 ] && echo 2 || echo 1 )）"
while read -r f; do [ -f "$f" ] || { echo "  FATAL 清单里的件已不存在：$f"; exit 1; }; done < "$O/src184.list"
sort -k2 "$PREV" > "$O/tree184.keep.prev"
# 两侧的**集合必须同形**：prev 若直接沿用 PREV 全 13 条，而 now 只算筛选后的 11 条，
# 那两条被摘掉的件（main.cj / t_signal152.cj）会以"被删除行"的身份永远出现在 diff 里 ⇒ 判据永假
# （首跑就是这么红了一次，而树本身零漂移——同集合复核 11 条实测 sha 全等）。
awk 'NR==FNR{k[$0]=1;next} ($2 in k)' "$O/src184.list" "$PREV" | sort -k2 > "$O/tree184.keep.prev"
[ "$(wc -l < "$O/tree184.keep.prev")" = "$nkeep" ] \
  || { echo "CLOSE184: FAIL 对照侧条数=$(wc -l < "$O/tree184.keep.prev") ≠ $nkeep ⇒ PREV 里有清单外的路径写法，尺子断了"; exit 1; }
while read -r f; do sha256sum "$f"; done < "$O/src184.list" | sort -k2 > "$O/tree184.keep.now"
if ! diff -u "$O/tree184.keep.prev" "$O/tree184.keep.now" > "$O/tree184.keep.diff" 2>&1; then
  echo "CLOSE184: FAIL 树与批 180 收盘态有 sha 差异（全文 $O/tree184.keep.diff）"
  sed -n '1,10p' "$O/tree184.keep.diff" | sed 's/^/    /'
  exit 1
fi
echo "  其余件逐条同 sha（本批确实只动了声明的那几件）"

# 4) 本批改动落 manifest（sha 取"四臂验收后的现场"，出处见 ncsmux184.log 的 Z1 全绿 + 本件 ① 的逐字节比对）
#    注意清单是**累计起点**而不是"本批改动清单"：沿用件（$O/src184.list 那 11 条）必须先落进去，
#    否则批 182 拿 tree184.manifest 比"零改"时根本看不见这批没动的加固件（坑 536 的反面）。
while read -r f; do sha256sum "$f"; done < "$O/src184.list" > "$MAN"
for f in $SRC_CHG; do sha256sum "$K/$f"; done >> "$MAN"
for f in $FACE_CHG; do [ -f "$V/$f" ] && sha256sum "$V/$f" >> "$MAN" || { echo "CLOSE184: FAIL 缺 $V/$f"; exit 1; }; done
[ "$WITH_STRAND" = 1 ] && sha256sum "$K/src/common/signal/signal.cj" >> "$MAN"   # 搁浅腿若同批，注入件也要有起点
sort -k2 -o "$MAN" "$MAN"
ndup=$(awk '{print $2}' "$MAN" | sort | uniq -d | wc -l)
[ "$ndup" = 0 ] || { echo "CLOSE184: FAIL manifest 有 $ndup 个重复路径 ⇒ 沿用件与本批改动件重叠，清单不可用"; exit 1; }
wantman=$(( nkeep + $(printf '%s\n' $SRC_CHG $FACE_CHG | grep -c .) + $( [ "$WITH_STRAND" = 1 ] && echo 1 || echo 0 ) ))
[ "$(wc -l < "$MAN")" = "$wantman" ] \
  || { echo "CLOSE184: FAIL manifest 条数=$(wc -l < "$MAN") ≠ 预期 $wantman（沿用 $nkeep + 本批改动）⇒ 有件漏落"; exit 1; }
echo "  tree184.manifest $wantman 条（沿用 $nkeep + 本批 $(printf '%s\n' $SRC_CHG $FACE_CHG | grep -c .)$( [ "$WITH_STRAND" = 1 ] && echo ' + 注入件 signal.cj' )）；**批 182 的 PREV 计数按这个值写**："
sed 's|^/home/zen/MiaoMeng/|  |' "$MAN" | sed 's/\(.\{16\}\)\S*/\1…/'

# 5) 工件（本批重建 ⇒ 只验自洽，不 pin 旧 sha）
if [ -f "$ART/SHA256SUMS" ]; then
  (cd "$ART" && sha256sum -c SHA256SUMS > "$O/artcheck184.log" 2>&1) \
    && echo "  SHA256SUMS 全过（$(grep -c ': OK' "$O/artcheck184.log") 件）" \
    || { echo "CLOSE184: FAIL SHA256SUMS 校验不过，见 $O/artcheck184.log"; exit 1; }
  # 名字必须是 SHA256SUMS 里的**实际件名**（首跑填 "harbor-core"/"g0-cli" 提不到 sha，两条 WARN 是尺子没牙而不是现场不自洽）；
  # 提取走 awk 精确列匹配，别拿 grep 的 `$` 锚点猜空白布局。
  for pair in "harbor-core-linux-x86_64" "miaomeng-cli-linux-x86_64"; do
    s=$(awk -v n="$pair" '$2==n{print $1; exit}' "$ART/SHA256SUMS")
    [ -n "$s" ] || { echo "  WARN SHA256SUMS 里没有 $pair 这一行 ⇒ 清单本身缺件"; continue; }
    grep -qF "$s" "$ART/BUILDINFO" 2>/dev/null \
      && echo "  BUILDINFO 与 SHA256SUMS 自洽：$pair=${s:0:12}…" \
      || echo "  WARN $pair 的 BUILDINFO/SHA256SUMS 不自洽（盘上 sha=${s:0:12}…，BUILDINFO 里没这个值）⇒ 文档四件要补"
  done
else
  echo "CLOSE184: FAIL 缺 $ART/SHA256SUMS ⇒ 工件腿没跑（先 art184.sh）"; exit 1
fi

echo "CLOSE184: OK 注入态三层自证 + 锚点原位 + 沿用件零改 + manifest 已登记 $(date +%T)"
echo done
