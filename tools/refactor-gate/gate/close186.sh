#!/bin/bash
# 批 183 收盘腿：链前置 → 注入态双尺自证 → 面锚点原位（含两处头注订正已落）→ 树指纹 → 出 tree186.manifest。
#
# 与批 182 的 close185 的**根本差别**（别照抄，坑 588）：本批 **动了 src**（src/common/yaml/yaml.cj +51/−1），
# 所以 close185 那把"src 对 HEAD 零差异"的尺子在本批**失效**——它会把合法的修复当成注入态残留。
# 本批的注入态自证因此换成**双尺**（两条链互相独立，任一条断都不算自证）：
#   ① 与工作树被注入前的备份 out/src186.bak/yaml.cj 逐字节 cmp（台架侧）；
#   ② `git diff -- src/common/yaml/yaml.cj` 的内容哈希 == out/nc186.pinned（git 侧走对象库，不经过 nc186 的 cp）；
#   ③ 再加一条形状尺：改动集恰等于 yaml.cj 一件，且注入痕 NC-186- 命中 0。
#
# 树指纹：PREV=out/tree185.manifest 的 **18 条**（close185 头注就把这个数交给批 183，照数断，坑 549/578），
#        本批在清单内**只必然变 main.cj**（挂了 VERIFY_ONLY=185A 与全量面表）
#        ⇒ 17 条沿用件须逐条同 sha；**yaml.cj 也在沿用集之外**——它是本批新登记的 src 件，
#          它的"没回到注入态"由上面双尺管，不靠 sha 沿用。
# 新盘：17 沿用 + 变了的 main.cj + 新登记 yaml.cj + 新面 t_realnest185.cj = **20 条**
#      ⇒ **批 184 的 PREV 计数按 20 写**；本批动了 src ⇒ 工件不能沿用而必须重建，但重建是 **art186 腿**的活
#        （顺序照批 181：step → close → art）。所以本腿只验"收盘起点工件仍是批 181/182 出货值 + SHA256SUMS 自洽"，
#        art186 再验"core/cli 漂离旧值"——两侧合起来才证明出货件里真有本批修复。
#
# 纪律：坑 499 前置不齐不许记绿（STEP186 + NC186 两条都得先 OK）；坑 528 归档不覆盖；
#      坑 536 零字节读数即 FATAL；坑 542 台架件与仓内副本逐字节一致（本批新入库 inj186/nc186/step186/close186）；
#      坑 549 起点只按内容比；坑 561/580 判定行自己 tee 落盘；坑 587 期望值只引已固化原件。
set -u
O=/home/zen/cjtmp/gate/out
G=/home/zen/cjtmp/gate
K=/home/zen/MiaoMeng/miaomeng
V=/home/zen/MiaoMeng/verify
ART=/home/zen/MiaoMeng/artifacts/beta1
FACE=$V/src/t_realnest185.cj
MAIN=$V/src/main.cj
Y=$K/src/common/yaml/yaml.cj
BAK=$O/src186.bak/yaml.cj
PIN=$O/nc186.pinned
MAN=$O/tree186.manifest
PREV=$O/tree185.manifest          # 批 182 收盘件（18 条）——本批起点
PREV_N=18
NEW_N=20
WANT_FULL=15597                   # 批 182 实测 15558 + 新面 39（出处 out/g0.log 的 roundN 行，非记忆值）
# 批 181/182 的出货 sha（close185 §5 逐字验过的那一对）：本批动了 src ⇒ 必须与之**不同**
OLD_CORE=f59fac24861e85028a12393d3a61eef00c6e36b00f808510ca5cd01d50085ad8
OLD_CLI=515a7996f2185ac78299b37005b3a663414543d0b2e0b7560a7607782a4bc3a2

exec > >(tee "$O/close186.log") 2>&1
DONE=0
trap 'rc=$?; [ "$DONE" = 1 ] || echo "CLOSE186: FAIL (异常退出 rc=$rc @$(date +%T)，判定行由 trap 兜底，坑 561/580)"' EXIT

# 0) 链条前置（坑 499：NC 与入树链都得先绿）
# T8-F3/F4 处置：① 死等改为**有上限**（被 SIGKILL 的 step186 不会留判定行，原先会永久挂住）；
# ② 只认带本轮 rid 的判定行（rid 由 step186.sh 写进 $O/step186.rid），上一批遗留的 OK 不再算数。
RID=$(cat "$O/step186.rid" 2>/dev/null)
[ -n "$RID" ] || { echo "STOP186 读不到 $O/step186.rid ⇒ 无法判定 step186 是否本轮跑过（先跑 step186.sh）"; exit 1; }
wt=0
until grep -q "^STEP186: .*$RID" "$O/step186.log" 2>/dev/null; do
  sleep 20; wt=$((wt + 20))
  [ "$wt" -lt 18000 ] || { echo "STOP186 等 step186 判定行超 5h（rid=$RID）⇒ 它多半被硬杀/没起，不收盘"; exit 1; }
done
# 判定行形状是「STEP186: OK rid=<RID>  (…)」——模式里必须带 "rid="，
# 只写 "OK $RID" 会把绿读成未绿（首跑实踩：等待那条用 .*$RID 匹配上了，判定这条没匹配）。
grep -q "^STEP186: OK rid=$RID" "$O/step186.log" \
  || { echo "STOP186 step186 本轮未绿：$(grep -a "^STEP186: .*$RID" "$O/step186.log")"; exit 1; }
while pgrep -f 'step186\.sh$' >/dev/null; do sleep 5; done
grep -q '^NC186: OK' "$O/nc186.log" 2>/dev/null \
  || { echo "STOP186 nc186.log 无 NC186: OK ⇒ 五臂反向对照没闭合（PROBE 不算），不许收盘（坑 499/592）"; exit 1; }
echo "chain ok $(date +%T)（step186 已绿且进程退出、NC186 已 OK）"

fail=0
cd "$K" || exit 1
# 1) 注入态自证：双尺 + 形状尺
changed=$(git diff --name-only HEAD -- src | tr '\n' ' ')
echo "  git 侧 src 改动集=[$changed]（本批须恰 yaml.cj 一件）"
[ "$changed" = "src/common/yaml/yaml.cj " ] || { echo "  FATAL src 改动集不是「仅 yaml.cj」⇒ 混进了别的改动"; fail=1; }
n=$(grep -c 'NC-186-' "$Y")
echo "  注入痕 NC-186-=$n（须 0）"
[ "$n" = 0 ] || fail=1
[ -s "$BAK" ] || { echo "  FATAL 备份件 $BAK 缺失/零字节 ⇒ 尺①断（坑 536）"; fail=1; }
cmp -s "$BAK" "$Y" || { echo "  FATAL 尺①不过：工作树 yaml.cj 与注入前备份不同"; fail=1; }
[ -s "$PIN" ] || { echo "  FATAL 钉值件 $PIN 缺失/零字节 ⇒ 尺②断（坑 536）"; fail=1; }
now=$(git diff -- src/common/yaml/yaml.cj | sha256sum | cut -c1-16)
echo "  尺②：差异哈希=$now 钉值=$(cat "$PIN" 2>/dev/null)"
[ "$now" = "$(cat "$PIN" 2>/dev/null)" ] || { echo "  FATAL 尺②不过：现场不是 NC 验过的那份修复"; fail=1; }
[ "$fail" = 0 ] || { echo "CLOSE186: FAIL 注入态自证不过 ⇒ 不许出货"; exit 1; }
echo "  双尺自证通过（备份逐字节一致 + git 侧差异哈希相符）"

# 2) 面锚点原位：分组计数写死（15/2/7/12/3=39），外加两处头注订正确实落了
declare -a G_=("marshal=15" "rawconfig=2" "premis=7" "provider=12" "chain=3")
line="  分组："
for kv in "${G_[@]}"; do
  g=${kv%%=*}; want=${kv##*=}
  c=$(grep -c "check(\"realnest185\.$g\." "$FACE")
  [ "$c" = "$want" ] || { echo "  FATAL $g 判据数=$c ≠ $want"; fail=1; }
  line="$line $g=$c/$want"
done
tot=$(grep -c 'check("realnest185\.' "$FACE")
echo "$line  合计=$tot/39"
[ "$tot" = 39 ] || { echo "CLOSE186: FAIL 面判据总数=$tot ≠ 39"; exit 1; }
# 早退分支的 fail 计数随组递减（23 / 22），漂了就是有人动了判据顺序
e1=$(grep -c 'Stats.fail.fetchAdd(23)' "$FACE"); e2=$(grep -c 'Stats.fail.fetchAdd(22)' "$FACE")
echo "  早退计数 fetchAdd(23)=$e1(须1) fetchAdd(22)=$e2(须1)"
[ "$e1" = 1 ] && [ "$e2" = 1 ] || { echo "CLOSE186: FAIL 早退分支的 fail 计数与 §三 口径不符"; exit 1; }
# 两处头注订正（REALNEST-185.md §四）：红带读数 pass=21、可达性说法限定到 raw 形态
r1=$(grep -c 'pass=21 fail=18' "$FACE"); r0=$(grep -c 'pass=20 fail=18' "$FACE")
r3=$(grep -c '顶层/seq 腿在真链上同样可达' "$FACE")
echo "  头注订正：新红带读数=$r1(须≥1) 旧读数=$r0(须0) 旧可达性说法=$r3(须0)"
[ "$r1" -ge 1 ] && [ "$r0" = 0 ] && [ "$r3" = 0 ] \
  || { echo "CLOSE186: FAIL 面内两处被红带推翻的说法未订正 ⇒ 记录件与面件口径分叉"; exit 1; }
# main.cj 两处登记
grep -q 'VERIFY_ONLY") == "185A"' "$MAIN" || { echo "CLOSE186: FAIL main.cj 丢了 VERIFY_ONLY=185A"; exit 1; }
grep -q '^    tRealNest185()$' "$MAIN" || { echo "CLOSE186: FAIL main.cj 全量面表丢了 tRealNest185()"; exit 1; }
echo "  main.cj 两处登记在位"

# 3) 树指纹：PREV 18 条里摘掉本批必变的 main.cj ⇒ 17 条沿用逐条同 sha
[ -f "$PREV" ] || { echo "CLOSE186: FAIL 缺 $PREV ⇒ 没有批 182 收盘态可比，\"零改\"无法自证"; exit 1; }
[ "$(wc -l < "$PREV")" = "$PREV_N" ] || { echo "CLOSE186: FAIL 批 182 清单条目数=$(wc -l < "$PREV")（应是 $PREV_N，坑 549/578）"; exit 1; }
awk '{print $2}' "$PREV" | grep -v '/main.cj$' | sort > "$O/src186.list"
nkeep=$(wc -l < "$O/src186.list")
echo "  沿用比对 $nkeep 条（$PREV_N − 本批必变的 main.cj 1）"
[ "$nkeep" = $(( PREV_N - 1 )) ] || { echo "CLOSE186: FAIL 沿用条数=$nkeep ≠ $(( PREV_N - 1 )) ⇒ PREV 清单里有第二个 main.cj 或写法不齐，尺子断了"; exit 1; }
while read -r f; do [ -f "$f" ] || { echo "  FATAL 清单里的件已不存在：$f"; exit 1; }; done < "$O/src186.list"
awk 'NR==FNR{k[$0]=1;next} ($2 in k)' "$O/src186.list" "$PREV" | sort -k2 > "$O/tree186.keep.prev"
[ "$(wc -l < "$O/tree186.keep.prev")" = "$nkeep" ] \
  || { echo "CLOSE186: FAIL 对照侧条数=$(wc -l < "$O/tree186.keep.prev") ≠ $nkeep ⇒ 尺子断了"; exit 1; }
while read -r f; do sha256sum "$f"; done < "$O/src186.list" | sort -k2 > "$O/tree186.keep.now"
if ! diff -u "$O/tree186.keep.prev" "$O/tree186.keep.now" > "$O/tree186.keep.diff" 2>&1; then
  echo "CLOSE186: FAIL 树与批 182 收盘态有 sha 差异（全文 $O/tree186.keep.diff）"
  sed -n '1,10p' "$O/tree186.keep.diff" | sed 's/^/    /'
  exit 1
fi
echo "  其余 $nkeep 条逐条同 sha（含批 181/182 的注入件 signal.cj / entry.cj ⇒ 还原回到被验过的那棵树）"

# 4) 新盘 manifest：17 沿用 + 变了的 main.cj + 新登记 yaml.cj + 新面 t_realnest185.cj
while read -r f; do sha256sum "$f"; done < "$O/src186.list" > "$MAN"
for f in "$MAIN" "$Y" "$FACE"; do sha256sum "$f" >> "$MAN"; done
sort -k2 -o "$MAN" "$MAN"
ndup=$(awk '{print $2}' "$MAN" | sort | uniq -d | wc -l)
[ "$ndup" = 0 ] || { echo "CLOSE186: FAIL manifest 有 $ndup 个重复路径 ⇒ 清单不可用"; exit 1; }
[ "$(wc -l < "$MAN")" = "$NEW_N" ] \
  || { echo "CLOSE186: FAIL manifest 条数=$(wc -l < "$MAN") ≠ 预期 $NEW_N（沿用 $nkeep + main.cj + yaml.cj + 面）⇒ 有件漏落"; exit 1; }
echo "  tree186.manifest $NEW_N 条；**批 184 的 PREV 计数按这个值写**："
sed 's|^/home/zen/MiaoMeng/|  |' "$MAN" | sed 's/\(.\{16\}\)\S*/\1…/'
oldmain=$(awk '$2 ~ /verify\/src\/main.cj$/{print $1}' "$PREV")
newmain=$(awk '$2 ~ /verify\/src\/main.cj$/{print $1}' "$MAN")
[ -n "$oldmain" ] && [ -n "$newmain" ] && [ "$oldmain" != "$newmain" ] \
  || { echo "CLOSE186: FAIL main.cj 的 sha 未随本批变化（旧=${oldmain:0:12} 新=${newmain:0:12}）⇒ 登记没落盘还是抄错件"; exit 1; }
echo "  main.cj sha 已换：${oldmain:0:12}… → ${newmain:0:12}…"
for f in "$Y" "$FACE"; do
  grep -qF "  $f" "$MAN" || { echo "CLOSE186: FAIL 本批新件没进清单：$f"; exit 1; }
done
echo "  新登记两件：src/common/yaml/yaml.cj（修复）+ verify/src/t_realnest185.cj（面）"

# 5) 全量读数与面账自洽（现盘 g0 的 pass 数须等于 $WANT_FULL，且 = 15558+39）
grep -E "^round[0-9]+ rc=0 exc=0 pass=$WANT_FULL fail=0" "$O/g0.log" | tail -3 | sed 's/^/  /'
ng=$(grep -cE "^round[0-9]+ rc=0 exc=0 pass=$WANT_FULL fail=0" "$O/g0.log")
[ "$ng" = 3 ] || { echo "CLOSE186: FAIL g0.log 里合格轮=$ng（须 3 轮 pass=$WANT_FULL）"; exit 1; }
echo "  全量三轮 pass=$WANT_FULL fail=0 在盘（基线 15558 + 新面 39）"

# 6) 工件起点自证：本腿跑在 art186 **之前**（沿批 181 的 step→close→art 顺序），
#    所以此处应当还是批 181/182 出货的那一对 sha。这条不是走过场——它钉住"收盘时没人偷偷重建工件"，
#    而 art186 随后必须让 core 漂离 OLD_CORE（否则工件里没有本批修复），两侧合起来才是完整账。
[ -f "$ART/SHA256SUMS" ] || { echo "CLOSE186: FAIL 缺 $ART/SHA256SUMS"; exit 1; }
rc=0; ( cd "$ART" && sha256sum -c SHA256SUMS > "$O/artcheck186.pre.log" 2>&1 ) || rc=$?
nsu=$(grep -c '^[0-9a-f]\{64\}  ' "$ART/SHA256SUMS")
nok=$(grep -c ': OK$' "$O/artcheck186.pre.log")
echo "  SHA256SUMS rc=$rc，OK $nok/$nsu 行" | tee -a "$O/artcheck186.pre.log"
[ "$rc" = 0 ] && [ "$nok" = "$nsu" ] || { echo "CLOSE186: FAIL SHA256SUMS 校验不过（$O/artcheck186.pre.log）"; exit 1; }
c=$(awk '$2=="harbor-core-linux-x86_64"{print $1; exit}' "$ART/SHA256SUMS")
m=$(awk '$2=="miaomeng-cli-linux-x86_64"{print $1; exit}' "$ART/SHA256SUMS")
[ -n "$c" ] && [ -n "$m" ] || { echo "CLOSE186: FAIL SHA256SUMS 里取不到两件 sha（列式变了？）"; exit 1; }
if [ "$c" != "$OLD_CORE" ] || [ "$m" != "$OLD_CLI" ]; then
  echo "CLOSE186: FAIL 工件 sha 已不是批 181/182 出货值（core=${c:0:12}… cli=${m:0:12}…）"
  echo "  ⇒ 有人在收盘前重建了工件却没记账（art186 还没跑）；先归因再收盘，别把来历不明的件当出货起点"
  exit 1
fi
echo "  工件仍是批 181/182 出货值（core=${c:0:12}… cli=${m:0:12}…）⇒ 收盘起点干净，重建由 art186 落账"

# 7) 台架入库件与仓内副本对拍（坑 542，close185 头注交代给本腿复查的那一条）
for p in inj186.py nc186.sh step186.sh close186.sh art186.sh; do
  if [ -f "$K/tools/refactor-gate/gate/$p" ]; then
    cmp -s "$G/$p" "$K/tools/refactor-gate/gate/$p" \
      && echo "  台架/仓内一致：$p" \
      || { echo "  FATAL $p 台架与仓内副本不一致（坑 542）⇒ 回灌或改仓内，两边必须同 sha"; fail=1; }
  else
    echo "  未入库：$p（入库时再对拍）"
  fi
done
[ "$fail" = 0 ] || { echo "CLOSE186: FAIL 台架入库对拍不过"; exit 1; }

DONE=1
echo "CLOSE186: OK 双尺自证 + 面锚点原位（含两处头注订正）+ $nkeep 条沿用零改 + manifest $NEW_N 条 + 全量三轮 $WANT_FULL + 工件起点仍是批181/182 出货值 $(date +%T)"
echo done
