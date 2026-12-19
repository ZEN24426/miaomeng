#!/bin/bash
# 批 179（#70 FQN 反射向量面）收盘腿：等 step182 链绿 → **自证 src 逐字节未变** → 工件自证 → 出判定行。
#
# 本批与批 178 的收盘形状不同：**没有工件腿**（一个 src 字节都不改 ⇒ 不重建三工程、不落新 harbor-core）。
# 于是"收盘"要证明的是另外两件事，而它们都比"跑一次构建"更容易被无声破坏：
#
#  ① **NC182 注入态必须已还原**。四臂会把 `marshal.cj:495/:575` 与 `structure.cj:365/:377` 的 FQN 字面量
#     改成 Step 4 的目标名再回滚（`nc182.sh` 用 out/src182.bak）。#70 立档的核心事实正是：这类字面量
#     被改坏的坏法是**静默退化**（输出变胖 / 值丢失），不是崩溃 ⇒ 编译过、冒烟绿都可能照样留着坏树。
#     只有逐字节比对能证明树回到出货态，所以这里用 `git hash-object` 对 HEAD blob 比，而不是 `git status`
#     （status 看的是索引，索引本身可能被上一批的 RM 状态弄脏，坑 549 同族：只按内容判）。
#  ② **出货工件必须仍是批 178 那一套**。本批不重建 ⇒ 若有人顺手重建过（或 beta1 被动过），
#     台账里的批 179 "无工件变化"就成了假话。所以工件自证要**跑出来**：`sha256sum -c` 全过
#     + 两件 sha256 等 BUILDINFO 记录值，读数落 out/artcheck182.log（坑 561：判定行不进 md 等于没留证，
#     import.sh 已补 close1*/artcheck* 通配把它灌进 records/NC.md）。
#
# 另外复算批 178 的树指纹：`tree181.manifest` 里那 10 个 src 件必须逐条同 sha。
# 少了这一步，"本批不改 src"这句话只由 step182.sh 的 facts 不退化断言撑着，
# 而 facts 看的是**包图**（files/packages/pkg_edges/越界）——改一行函数体而不改 import，包图是察觉不到的。
# 两份尺子合起来才把"只加面"钉死（坑 466：判据要咬在缺口上）。
set -u
O=/home/zen/cjtmp/gate/out
K=/home/zen/MiaoMeng/miaomeng
V=/home/zen/MiaoMeng/verify
ART=/home/zen/MiaoMeng/artifacts/beta1
MAN=$O/tree182.manifest
PREV=$O/tree181.manifest
CHK=$O/artcheck182.log
# 批 178 收盘的出货 sha256（同源：artifacts/beta1/BUILDINFO 与 SHA256SUMS）
EXPECT_CORE=1b9563db2c6e730fa9fb98e1228d6dd6a34631393ea3468f5d9786e789d5f033
EXPECT_CLI=79a61103915027c4309b6029d40bb731e2287c17b4816dcac444525b257b9ae6

# 判定行必须**自己**落盘（坑 555/561 的又一形）：本件原先只往 stdout 打 `CLOSE182: OK`，
# 靠调用侧重定向才有 out/close182.log —— 于是"被 snap 点名的证据"取决于当时谁怎么敲的命令。
# 首跑就是这么丢的：out/close182.log 不存在，snap182.sh 第 0 步直接 FATAL（证据在，只是没落盘）。
exec > >(tee "$O/close182.log") 2>&1

while ! grep -q '^STEP182: ' "$O/step182.log" 2>/dev/null; do sleep 15; done
grep -q '^STEP182: OK$' "$O/step182.log" || { echo "STOP182 step182 未绿：$(grep -a '^STEP182: ' "$O/step182.log")"; exit 1; }
while pgrep -f 'step182\.sh$' >/dev/null; do sleep 5; done
grep -q '^NC182: OK$' "$O/nc182.log" 2>/dev/null \
  || { echo "STOP182 nc182.log 无 NC182: OK ⇒ 反向对照没闭合，不许收盘（坑 499）"; exit 1; }
echo "chain ok $(date +%T)（step182 进程已退出、NC182 已绿）"

# 1) 注入态自证：三处带 FQN 字面量的件必须与 HEAD blob 逐字节相同
fail=0
cd "$K"
for f in src/common/json/marshal.cj src/common/structure/structure.cj src/config/rawconfig.cj; do
  a=$(git rev-parse "HEAD:$f"); b=$(git hash-object "$f")
  [ "$a" = "$b" ] && echo "  原位 $f（blob $a）" \
    || { echo "  FATAL $f 与 HEAD 不同 ⇒ NC182 注入态残留（blob HEAD=$a 现=$b）"; fail=1; }
done
[ "$fail" = 0 ] || { echo "CLOSE182: FAIL 注入态未还原 ⇒ 本批不许出货，先 restore 再重跑 182A 冒烟"; exit 1; }

# 2) 9 处字面量仍在台账说的位置（它是 FQN-VECTORS-70.md 第五节的对照起点，漂了就得先改台账）
n425=$(grep -c 'if (qn == "mihomo.common.json.JsonNull") {' src/common/json/marshal.cj)
n429=$(grep -c 'if (qn == "mihomo.common.json.RawJson") {' src/common/json/marshal.cj)
nOptM=$(grep -c 'if (qn.startsWith("mihomo.common.structure.OptVal<")) {' src/common/json/marshal.cj)
nOptS=$(grep -c 'if (qn.startsWith("mihomo.common.structure.OptVal<") || qn.startsWith("OptVal<")) {' src/common/structure/structure.cj)
nOM=$(grep -c 'if (qn.startsWith("mihomo.common.orderedmap.OrderedMap<") || qn.startsWith("OrderedMap<")) {' src/common/structure/structure.cj)
nReg=$(grep -c 'structure.RegisterTextDecoder("mihomo\.common\.netip\.' src/config/rawconfig.cj)
echo "  字面量原位：JsonNull=$n425(须2) RawJson=$n429(须1) OptVal/marshal=$nOptM(须2) OptVal/structure=$nOptS(须1) OrderedMap=$nOM(须1) netip FQN 键=$nReg(须2)"
[ "$n425" = 2 ] && [ "$n429" = 1 ] && [ "$nOptM" = 2 ] && [ "$nOptS" = 1 ] && [ "$nOM" = 1 ] && [ "$nReg" = 2 ] \
  || { echo "CLOSE182: FAIL 9 处字面量计数与 FQN-VECTORS-70.md 不符"; exit 1; }

# 3) 复算批 178 的树指纹：src 那 10 件必须逐条同 sha（包图看不见的函数体改动，这里能看见）
# ⚠ 过滤口径必须是 /miaomeng/src/，不能只写 /src/：批 178 的清单里还含 verify/src/main.cj，
#   而 main.cj 本批必然变了（要登记 182A 面），拿它比会红成"src 变了"这种误导读数。
[ -f "$PREV" ] || { echo "CLOSE182: FAIL 缺 $PREV ⇒ 没有批 178 收盘态可比，本批的 src 未变无法自证"; exit 1; }
awk '$2 ~ /\/miaomeng\/src\// {print $2}' "$PREV" | sort > "$O/src182.list"
nlist=$(wc -l < "$O/src182.list")
[ "$nlist" = 10 ] || { echo "CLOSE182: FAIL 批 178 清单里 src 件数=$nlist（应是 10）⇒ 指纹件本身不完整，先查 tree181.manifest"; exit 1; }
miss=0
while read -r f; do [ -f "$f" ] || { echo "  FATAL src 件已不存在：$f"; miss=1; }; done < "$O/src182.list"
[ "$miss" = 0 ] || { echo "CLOSE182: FAIL 有 src 件不在树上"; exit 1; }
awk '$2 ~ /\/miaomeng\/src\//' "$PREV" | sort -k2 > "$O/tree182.src.prev"
while read -r f; do sha256sum "$f"; done < "$O/src182.list" | sort -k2 > "$O/tree182.src.now"
if ! diff -u "$O/tree182.src.prev" "$O/tree182.src.now" > "$O/tree182.src.diff" 2>&1; then
  echo "CLOSE182: FAIL src 与批 178 收盘态有 sha 差异（全文 $O/tree182.src.diff）"
  sed -n '1,8p' "$O/tree182.src.diff" | sed 's/^/    /'
  exit 1
fi
# 快照件：src 10 条（已证同 sha）+ 本批面件 2 条（main.cj 登记 + 新面），给下批复算留起点
{ cat "$O/tree182.src.now"; for f in "$V/src/main.cj" "$V/src/t_fqn182.cj"; do sha256sum "$f"; done; } > "$MAN"
echo "  src 未变自证：10 件与 tree181.manifest 逐条同 sha（面件 2 件另行入册，本批新增 t_fqn182.cj）"

# 4) 工件自证（替代工件腿）
( cd "$ART" && sha256sum -c SHA256SUMS ) > "$CHK" 2>&1
rc=$?
nok=$(grep -c ': OK$' "$CHK"); nsu=$(grep -c '^[0-9a-f]\{64\}  ' "$ART/SHA256SUMS")
c=$(sha256sum "$ART/harbor-core-linux-x86_64" | cut -d' ' -f1)
m=$(sha256sum "$ART/miaomeng-cli-linux-x86_64" | cut -d' ' -f1)
echo "  SHA256SUMS rc=$rc，OK $nok/$nsu 行" | tee -a "$CHK"
[ "$rc" = 0 ] && [ "$nok" = "$nsu" ] || { echo "CLOSE182: FAIL SHA256SUMS 校验不过（$CHK）"; exit 1; }
[ "$c" = "$EXPECT_CORE" ] && [ "$m" = "$EXPECT_CLI" ] \
  || { echo "CLOSE182: FAIL 工件 sha 与批 178 收盘值不符 core=$c cli=$m ⇒ 本批不改 src 就不该有新二进制"; exit 1; }
echo "  工件自证：harbor-core/cli sha256 与批 178 逐字相同（本批无工件腿，出货态未动）" | tee -a "$CHK"

chown zen:zen "$O/close182.log" "$MAN" "$CHK" "$O/tree182.src.diff" "$O/tree182.src.prev" "$O/tree182.src.now" \
        "$O/src182.list" 2>/dev/null
echo "CLOSE182: OK 注入态还原 + 9 处字面量原位 + src 10 件同 sha + 工件 sha 不变 $(date +%T)"
echo done
