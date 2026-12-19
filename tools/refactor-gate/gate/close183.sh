#!/bin/bash
# 批 180（#70 结转：NC183 六臂反向对照）收盘腿：等 step183 链绿 → 注入态自证 → 树指纹自证 → 工件自证 → 出判定行。
#
# 本批原口径是"三连零改"（src 0 字节、面 0 张、工件 0 个），**#148 收盘前必修把它改窄了**：
# src 仍 0 字节、工件仍 0 个，但 verify 面动了 1 张——`t_signal152.cj` 的 152-A 加固（判据 66→67、全量基线 15526→15527）。
# 于是收盘要证的事是"除这一张面之外什么都没动"，而这类断言最容易被无声破坏（坑 536 的反面：
# 一条永真的判据比没有判据更危险，因为它会在台账里替脏树签字）：
#
#  ⓪ **改动必须登记**：批 179 的清单里没有 `t_signal152.cj`，若照旧只比那 12 条，"零改"就成了一条
#     碰不到本批唯一改动的判据 ⇒ 本批把它作为第 13 条登记进 tree183.manifest，并逐字 pin 加固后的 sha。
#     为什么值得单独 pin 而不是"取现场值写进去"：现场值自证等于没证（把任何脏态都记成事实）；
#     这个 sha 的出处是 records/SIG152-RELOADS-148.md 里那批读数（20+30 趟新面 + NC184 两臂）⇒ 尺子跟着改动同批收紧（坑 549）。

#  ① **NC183 注入态必须已还原**。六臂会动 marshal.cj / rawconfig.cj / structure.cj 三件（`nc183.sh` 用
#     out/src183.bak）。#70 立档的核心事实是这类改动的坏法是**静默退化**（键失配 → 兜底 / 值丢失 / 输出变胖），
#     不崩溃 ⇒ 编译过、冒烟绿都可能照样留着坏树。所以比的是 `git hash-object` 对 HEAD blob 的内容，
#     不是 `git status`（status 看索引，索引会被上一批的 RM 状态弄脏，坑 549：只按内容判）；
#     再加一条"注入痕 grep 须 0 命中"——blob 相等只能证明"和 HEAD 一样"，若 HEAD 本身被污染的提交带上，
#     两条尺子就一起瞎 ⇒ grep 找的是 inj183.py 每臂留下的唯一注释串，与 HEAD 无关。
#  ② **树指纹**：批 179 的 `tree182.manifest` 有 12 条（src 10 + verify/src/main.cj + t_fqn182.cj）。
#     批 179 收盘时要摘掉 main.cj 再比，因为它本批必然变（登记 182A）；**批 180 那 12 条仍须逐条同 sha**
#     （一条都不摘），另加第 13 条 = 本批唯一的面改动 `t_signal152.cj`（见 ⓪）。
#     口径收紧是白拿的：13 条里任何一条漂了都是"有人顺手改了面或 src"。
#     这条与 step183 的 facts 比对是两把不同的尺子：facts 看包图，改函数体不改 import 时包图无感（坑 466）。
#  ③ **出货工件仍是批 178 那一套**：`sha256sum -c` 全过 + 两件 sha256 逐字等 EXPECT 值。
#     本批不重建 ⇒ 若有人顺手重建过（或 beta1 被动过），台账里"批 180 无工件变化"就是假话。
#
# 另加坑 581 的处置：`facecheck.sh` 在收盘态再跑一次双向自洽（登记表 ↔ 面件）。
# 收盘腿是快照腿的前置，这里绿了才谈得上"从下一次快照复原仍能编译"。
#
# 纪律：坑 499 前置不齐不许记绿；坑 529 自带 runuser ⇒ root 启动；坑 549 起点只按内容比；
#      坑 558/561 判定行既落 log 又进 md（import.sh 的 close1*/artcheck* 通配把它灌进 records/NC.md）；
#      坑 580 判定行由本件自己 tee 落盘，不靠调用侧重定向。
set -u
O=/home/zen/cjtmp/gate/out
G=/home/zen/cjtmp/gate
K=/home/zen/MiaoMeng/miaomeng
V=/home/zen/MiaoMeng/verify
ART=/home/zen/MiaoMeng/artifacts/beta1
MAN=$O/tree183.manifest
PREV=$O/tree182.manifest          # 批 179 收盘件（12 条）——本批的起点
# #148 加固后 t_signal152.cj 的指纹（出处：records/SIG152-RELOADS-148.md 的 20+30 趟读数与 NC184 两臂）
FACE148=$V/src/t_signal152.cj
EXPECT_FACE148=99f92f84443095a0854050ce03d65ff4bfc8601f894191cee28ba1ef3565cfb1
CHK=$O/artcheck183.log
# 批 178 收盘的出货 sha256（同源：artifacts/beta1/BUILDINFO 与 SHA256SUMS）；批 179/180 都不重建 ⇒ 沿用
EXPECT_CORE=1b9563db2c6e730fa9fb98e1228d6dd6a34631393ea3468f5d9786e789d5f033
EXPECT_CLI=79a61103915027c4309b6029d40bb731e2287c17b4816dcac444525b257b9ae6

exec > >(tee "$O/close183.log") 2>&1

# 0) 链条前置：step183 已出判定行且为 OK、进程已退、NC183 已绿（不看这三样就收盘 = 凭空记绿，坑 499）
while ! grep -q '^STEP183: ' "$O/step183.log" 2>/dev/null; do sleep 15; done
grep -q '^STEP183: OK$' "$O/step183.log" || { echo "STOP183 step183 未绿：$(grep -a '^STEP183: ' "$O/step183.log")"; exit 1; }
while pgrep -f 'step183\.sh$' >/dev/null; do sleep 5; done
grep -q '^NC183: OK$' "$O/nc183.log" 2>/dev/null \
  || { echo "STOP183 nc183.log 无 NC183: OK ⇒ 六臂反向对照没闭合，不许收盘（坑 499）"; exit 1; }
echo "chain ok $(date +%T)（step183 进程已退出、NC183 已绿）"

# 1) 注入态自证（两条独立尺子：blob 对 HEAD + 注入痕 grep）
fail=0
cd "$K"
for f in src/common/json/marshal.cj src/common/structure/structure.cj src/config/rawconfig.cj; do
  a=$(git rev-parse "HEAD:$f"); b=$(git hash-object "$f")
  [ "$a" = "$b" ] && echo "  原位 $f（blob $a）" \
    || { echo "  FATAL $f 与 HEAD 不同 ⇒ NC183 注入态残留（blob HEAD=$a 现=$b）"; fail=1; }
done
nhit=$(grep -rn 'NC-[EFGHIJ]:' src/common/json/marshal.cj src/common/structure/structure.cj src/config/rawconfig.cj 2>/dev/null | wc -l)
echo "  注入痕 grep：NC-[EFGHIJ] 注释命中 $nhit 行（须 0）"
[ "$nhit" = 0 ] || { echo "  FATAL 树上仍有 inj183 的注入注释 ⇒ 还原没到位"; fail=1; }
[ -d "$O/src183.bak" ] && { echo "  FATAL $O/src183.bak 未删 ⇒ nc183 的 trap 没跑到，先查是谁中断的"; fail=1; }
[ "$fail" = 0 ] || { echo "CLOSE183: FAIL 注入态未还原 ⇒ 本批不许出货，先 restore 再重跑 182A 冒烟"; exit 1; }

# 2) 9 处字面量仍在台账说的位置（FQN-VECTORS-70.md 第五节的对照起点，漂了先改台账）
n425=$(grep -c 'if (qn == "mihomo.common.json.JsonNull") {' src/common/json/marshal.cj)
n429=$(grep -c 'if (qn == "mihomo.common.json.RawJson") {' src/common/json/marshal.cj)
nOptM=$(grep -c 'if (qn.startsWith("mihomo.common.structure.OptVal<")) {' src/common/json/marshal.cj)
nOptS=$(grep -c 'if (qn.startsWith("mihomo.common.structure.OptVal<") || qn.startsWith("OptVal<")) {' src/common/structure/structure.cj)
nOM=$(grep -c 'if (qn.startsWith("mihomo.common.orderedmap.OrderedMap<") || qn.startsWith("OrderedMap<")) {' src/common/structure/structure.cj)
nReg=$(grep -c 'structure.RegisterTextDecoder("mihomo\.common\.netip\.' src/config/rawconfig.cj)
nSimple=$(grep -cE 'RegisterTextDecoder\("(Prefix|Addr)",' src/config/rawconfig.cj)
n381=$(grep -c '        if (textDecoderRegistry.contains(qn)) {' src/common/structure/structure.cj)
n386=$(grep -c '        if (textDecoderRegistry.contains(target.name)) {' src/common/structure/structure.cj)
echo "  字面量原位：JsonNull=$n425(须2) RawJson=$n429(须1) OptVal/marshal=$nOptM(须2) OptVal/structure=$nOptS(须1) OrderedMap=$nOM(须1) netip FQN 键=$nReg(须2)"
echo "  六臂锚点：rawconfig 简单名键=$nSimple(须2) structure:381=$n381(须1) structure:386=$n386(须1)"
[ "$n425" = 2 ] && [ "$n429" = 1 ] && [ "$nOptM" = 2 ] && [ "$nOptS" = 1 ] && [ "$nOM" = 1 ] && [ "$nReg" = 2 ] \
  && [ "$nSimple" = 2 ] && [ "$n381" = 1 ] && [ "$n386" = 1 ] \
  || { echo "CLOSE183: FAIL 字面量/锚点计数与 FQN-VECTORS-70.md 不符"; exit 1; }

# 3) 树指纹：批 179 的 12 条须逐条同 sha（本批 src 不改 ⇒ 一条都不摘），再钉本批唯一的面改动
[ -f "$PREV" ] || { echo "CLOSE183: FAIL 缺 $PREV ⇒ 没有批 179 收盘态可比，"零改"无法自证"; exit 1; }
awk '{print $2}' "$PREV" | sort > "$O/src183.list"
nlist=$(wc -l < "$O/src183.list")
[ "$nlist" = 12 ] || { echo "CLOSE183: FAIL 批 179 清单条目数=$nlist（应是 12：src 10 + main.cj + t_fqn182.cj）⇒ 先查 tree182.manifest"; exit 1; }
miss=0
while read -r f; do [ -f "$f" ] || { echo "  FATAL 清单里的件已不存在：$f"; miss=1; }; done < "$O/src183.list"
[ "$miss" = 0 ] || { echo "CLOSE183: FAIL 有件不在树上"; exit 1; }
sort -k2 "$PREV" > "$O/tree183.src.prev"
while read -r f; do sha256sum "$f"; done < "$O/src183.list" | sort -k2 > "$O/tree183.src.now"
if ! diff -u "$O/tree183.src.prev" "$O/tree183.src.now" > "$O/tree183.src.diff" 2>&1; then
  echo "CLOSE183: FAIL 树与批 179 收盘态有 sha 差异（全文 $O/tree183.src.diff）"
  sed -n '1,8p' "$O/tree183.src.diff" | sed 's/^/    /'
  exit 1
fi
# 3b) 本批唯一的面改动：pin 加固后的 sha，并作为第 13 条登记（不登记 ⇒ "零改"判据碰不到本批的改动）
[ -f "$FACE148" ] || { echo "CLOSE183: FAIL 缺 $FACE148 ⇒ 152-A 面不在了"; exit 1; }
gface=$(sha256sum "$FACE148" | cut -d' ' -f1)
[ "$gface" = "$EXPECT_FACE148" ] \
  || { echo "CLOSE183: FAIL $FACE148 sha=$gface ≠ 登记的加固态 $EXPECT_FACE148 ⇒ 面被后续改动过，先归因（#148）"; exit 1; }
{ cat "$PREV"; printf '%s  %s\n' "$gface" "$FACE148"; } | sort -k2 > "$MAN"
nman=$(wc -l < "$MAN")
[ "$nman" = 13 ] || { echo "CLOSE183: FAIL 收盘清单 $MAN 条目数=$nman ≠ 13"; exit 1; }
echo "  面改动自证：$FACE148 sha=$gface 与 #148 登记一致；tree183.manifest = 12 条零改 + 1 条加固 = 13"

# 4) 快照自洽（坑 581 的处置件）：登记表 ↔ 面件双向
#    读数必须**落盘**而不是丢 /dev/null——import.sh 的 facecheck*.log 通配靠文件名抓证据，
#    这里不留件，结论层那句「快照自洽」就只剩 close183 的一行 echo，而 FACECHECK 自己的计数（登记数/面件数）
#    没处可查（坑 583：通配加了不等于证据进了，还得有人在它之前把件写出来）。
#    命名 facecheck183.live.log 是刻意的：snap183 第 2b 步那份叫 facecheck183.log，对象是**快照仓**，
#    两份查的不是同一棵树，合并成一份就说不清哪侧绿了。
if [ -f "$G/facecheck.sh" ]; then
  bash "$G/facecheck.sh" /home/zen/MiaoMeng > "$O/facecheck183.live.log" 2>&1 \
    || { echo "CLOSE183: FAIL 现场 verify/src 不自洽（登记了却没定义 / 整件面没挂上），坑 581（全文 $O/facecheck183.live.log）"; exit 1; }
  tail -2 "$O/facecheck183.live.log" | sed 's/^/  /'
else
  echo "CLOSE183: FAIL 缺 $G/facecheck.sh ⇒ 坑 581 的处置件不在位"; exit 1
fi

# 5) 工件自证（替代工件腿）
( cd "$ART" && sha256sum -c SHA256SUMS ) > "$CHK" 2>&1
rc=$?
nok=$(grep -c ': OK$' "$CHK"); nsu=$(grep -c '^[0-9a-f]\{64\}  ' "$ART/SHA256SUMS")
c=$(sha256sum "$ART/harbor-core-linux-x86_64" | cut -d' ' -f1)
m=$(sha256sum "$ART/miaomeng-cli-linux-x86_64" | cut -d' ' -f1)
echo "  SHA256SUMS rc=$rc，OK $nok/$nsu 行" | tee -a "$CHK"
[ "$rc" = 0 ] && [ "$nok" = "$nsu" ] || { echo "CLOSE183: FAIL SHA256SUMS 校验不过（$CHK）"; exit 1; }
[ "$c" = "$EXPECT_CORE" ] && [ "$m" = "$EXPECT_CLI" ] \
  || { echo "CLOSE183: FAIL 工件 sha 与批 178 收盘值不符 core=$c cli=$m ⇒ 本批不改 src 就不该有新二进制"; exit 1; }
echo "  工件自证：harbor-core/cli sha256 与批 178 逐字相同（本批无工件腿，出货态未动）" | tee -a "$CHK"

chown zen:zen "$O/close183.log" "$MAN" "$CHK" "$O/tree183.src.diff" "$O/tree183.src.prev" "$O/tree183.src.now" \
        "$O/src183.list" "$O/facecheck183.live.log" 2>/dev/null
echo "CLOSE183: OK 注入态还原(含注入痕 0) + 锚点原位 + 12 件同 sha 且加固面 sha 合登记 + 快照自洽 + 工件 sha 不变 $(date +%T)"
echo done
