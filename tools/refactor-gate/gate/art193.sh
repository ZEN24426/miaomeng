#!/bin/bash
# 批 190 工件腿（脚本号 = 批号 + 3 ⇒ 193）：**沿用证明腿，不是重建腿**。
#
# 定性（本批与批 188/189 的根本差别）：
#   批 190 的全部改动都在 tools/refactor-gate/ 之下（一条守卫顺序修复 + 一批微基准证据件），
#   src/ 与 verify/ 两棵树零字节改动（git diff 7f64c8c..HEAD 现验，见 §1）。
#   批 189 的 TODO-M2 已闭（ORDTEETH-192-177.md §11：注释既不进 .text 也不进 .cjmetadata
#   ⇒ 同 SDK 下注释-only 重建产出同字节工件），本批连注释都没动 ⇒ 工件必然与批 188/189
#   出货的两枚 sha 同字节。所以本腿的职责不是"重建 + 重算 SUMS"，而是用**现取的证据**
#   说明"沿用建立在真跑过/真验过之上，而不是抄旧 sha"。
#
# 保留 art192.sh:16-17 那句对应的告诫（批 189 记录件 §11 原话大意）：
#   "有人跳过重建直接把旧 sha 抄进 SUMS ⇒ 当场红"。本腿的对应形状是反向的：
#   "有人跳过现算直接把批 189 的旧 sha 抄进判定行 ⇒ 当场红"——本件**不写死任何 sha 字面量**，
#   三方（盘上实算 / SHA256SUMS 记录 / 批 189 固化锚双源）必须逐条现场对拍才许记等值。
#
# fork 自 /home/zen/cjtmp/gate/art192.sh（280 行）。相对 art192 的变更点（逐条带出处）：
#   H1 守卫段升级为 mb193.sh:32-50 形状：id → 落点前缀自证（坑 656）→ flock → 才 mkdir/:>LOG/say；
#      两条 FATAL 走裸 echo 不走 say（此刻 $LOG 还不存在，走 tee 会把判定痕丢进 stderr，坑 179③/649）。
#   H2 不做重建、不落 beta1、不改 SUMS 内容（§2 只做只读现验）；art192 §2/§3/§4/§5 的重建与
#      SUMS 换行逻辑整段删除——src 一动就必须改回重建腿（art192.sh 的语义），本件不许夹带重建逻辑。
#   H3 固化锚双源现取（坑 651：出处只在该串所属批次的原件里有效）：
#      源① records/ORDTEETH-192-177.md §11 表行（批 189 收盘固化，含 sha 与字节数两列）；
#      源② out/art192.log 判定区 sha256 行（批 189 出货现印，格式同 art192.sh:85-89 的 G3 锚）。
#      两源各自"恰一命中"断言 + 互等断言，任一环取不到即 FATAL，不许凭空补 sha。
#   H4 坑 655 处置落地（批 189 只记不改，因为改 art192.sh 会让它与自己的日志失去同源；
#      本件是新件，必须带上）：凡是往日志里印"行数/条数/件数"的每一条，文案一律形如
#      "<数字>（尺名：<口径>）"。三把已知的尺：sizeledger.py:111 印的是 python csv 数据行数
#      （len(rows)，不含表头）、grep -vc '^#' 是含表头的非注释行数、wc -l 是含 3 行 # 头的总行数。
#   H5 包体账从"趋势观察"改为"等值断言"（§3）：本批 src 零改 ⇒ 现取字节必须与批 189 台账行、
#      pre192 对照侧、§11 表内字节锚三方全等；随后 sizeledger record --batch 190 补 Δ=0 锚点行
#      （链核现盘已把 190 列进"需锚点"，sizeledger.py:182 自证"补锚点行即可闭合跳批账"），
#      record 之后 chain 复跑，断言 190 从两份清单里消失且 RED 0。
#   H6 FAIL/die 消息一律带现取实测值（坑 654）；判定行数字全部插值自现取变量，末尾单行落盘自检。
#   H7 主审修正三条（写本件的 agent 自报的偏离之外，逐行审出来的）：
#      ① 判定行/§2 收尾行的"工件 3 枚"原是写死的 ⇒ 改由 §2 循环实测计数 $NA 插值（坑 648①）；
#      ② §3 的"批 190 已退出缺锚清单"原探针是 grep -c '\[190\]'，而链核打的是 python 列表
#         （[190] / [188, 190] 两种形）⇒ 多位列表上静默漏检＝假白名单，改独立词元计数 + 先断清单行本身在盘（坑 638/653）；
#      ③ §0 缺前置时是裸 `exit 1`（不出判定行，trap 只会打通用异常痕）⇒ 改走 die，红因带 bad 实测计数。
#
# 三条红线沿用 art191/192（一条不省）：
#  ① 绝不碰在线 harbor.service / build-linux/harbor-core ⇒ 本腿零构建，但仍开工/收盘双验在线件
#     sha|mtime 指纹（真正有牙的是后者，坑 621 同源）。
#  ② SHA256SUMS 只读不改：整份 sha256sum -c 全过 + 每枚工件"SUMS 记录 == 盘上实算"逐条断言。
#  ③ 台账唯一 $LEDGER 由 sizeledger.py record 追加（本批是 Δ=0 锚点行），chain 走独立证据源（坑 625）。
# 纪律：坑 435 开头等；坑 468/529 root 启动、版本探针一律 runuser zen（坑 591：旗标是 -v 不是 --version）；
#      坑 536 零字节/缺件即 FATAL；坑 561/580 判定行自己 tee 落盘；坑 611/649 只记不改仅限既有件，
#      新件必须带上当批处置；坑 656 先问落点再动手。
set -u
export LC_ALL=C
G=${G:-/home/zen/cjtmp/gate}
O=${O:-$G/out}
LOG=$O/art193.log
EXPECT=${ART193_EXPECT:-/home/zen/cjtmp}
MM=${MM:-/home/zen/MiaoMeng}
MMREPO=$MM/miaomeng
ART=$MM/artifacts/beta1
LEDGER=$MM/tracking/SIZES.csv
LEDGER_TOOL=$MM/tracking/tools/sizeledger.py
PRE192=$MM/artifacts/pre192            # 批 189 的对照侧（= 批 188 出货态）；本腿只读，不建 pre193
MAN192=$O/tree192.manifest             # 批 189 收盘固化指纹盘（28 条，AGENTS"批 189 起的新锚"段）
REC=$MMREPO/tools/refactor-gate/records/ORDTEETH-192-177.md   # §11 固化锚（H3 源①）
BASE=${ART193_BASE:-7f64c8c}           # 批 190 改动集下界（"批 190 预备"提交，AGENTS 口径）
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

# ---- 守卫先于一切副作用（H1）：三条 FATAL 全是裸 echo + exit，此刻 $LOG 尚不存在 ----
[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
case "$O" in
  "$EXPECT"/*) : ;;
  *) echo "FATAL 落点越界（坑 656）O=$O 不在前缀 $EXPECT 内；沙箱跑请同行前缀赋值 O=… 或 ART193_EXPECT=…" ; exit 1 ;;
esac
exec 9>/tmp/art193.lock
flock -n 9 || { echo "FATAL 已有另一条 art193 持锁 ⇒ 坑 435 不许并发"; exit 1; }
mkdir -p "$O"; : > "$LOG"
say(){ printf '%s\n' "$*" | tee -a "$LOG"; }
die(){ say "ART193: FAIL $*"; DONE=1; exit 1; }   # die 自带判定行 ⇒ DONE=1 抑制 trap 兜底双打
DONE=0
trap 'rc=$?; [ "$DONE" = 1 ] || say "ART193: FAIL (异常退出 rc=$rc @$(date +%T)，判定行由 trap 兜底，坑 561/580)"' EXIT
T0=$(date +%s)
# 开跑第一动作：把落点印出来并断言过前缀（坑 656 的正式判定痕）
say "落点 O=$O LOG=$LOG 前缀要求=$EXPECT 基线提交=$BASE 记录件=$REC"

ONLINE=/home/zen/MihomoHarbor/build-linux/harbor-core
online_fp(){ printf '%s|%s' "$(sha256sum "$ONLINE" 2>/dev/null | cut -c1-16)" "$(stat -c %Y "$ONLINE" 2>/dev/null)"; }
ON0=$(online_fp)
say "  在线件指纹（开工前）$ONLINE -> ${ON0:-空}"

MYPG=$(ps -o pgid= -p $$ | tr -d ' ')
busy(){ local p g; for p in $(pgrep -f "$1"); do g=$(ps -o pgid= -p "$p" 2>/dev/null | tr -d ' '); [ -z "$g" ] && continue; [ "$g" = "$MYPG" ] && continue; return 0; done; return 1; }

say "== 0) 前置与排他 =="
say "  前置（只读原件盘）逐件查"
bad=0
for must in "$MAN192" "$REC" "$O/art192.log" "$ART/SHA256SUMS" "$PRE192/harbor-core-linux-x86_64" "$PRE192/miaomeng-cli-linux-x86_64" "$LEDGER" "$LEDGER_TOOL"; do
  [ -s "$must" ] || { say "  FATAL 缺前置原件 $must（坑 536：沿用腿的每一枚锚都必须有原件可引，坑 587）"; bad=1; }
done
[ "$bad" = 0 ] || die "缺前置原件 $bad 处（尺名：上面逐件查的 bad 自增实测计数）⇒ 沿用腿的每一枚锚都必须有原件可引，拒绝在缺件下记绿（坑 536/587）"
# 与全量/性能腿互斥：busy 列表抄 art192.sh:74-75（含 pgid 自排除，MYPG 过滤 ⇒ 本腿不会被自己的名字 pgrep 进去），
# 另加批 190 的 CPU 密集件 mb193/bench193（坑 435/454：性能腿在跑时不得插编译/重算）。
BUSY_PATS=( 'run_gate\.sh g0$' 'step[0-9]+[a-z]*\.sh$' 'close[0-9]+[a-z]*\.sh$' 'chain1[0-9][0-9]perf\.sh$'
            'load1[0-9a-z]*\.sh$' 'quiet1[0-9]+\.sh$' 'teeth[0-9]+[a-z]*\.sh$' 'nc[a-z]*[0-9]+\.sh$'
            'order191\.sh$' 'mb193\.sh$' 'bench193[.]bin$' )
anybusy(){ local p; for p in "${BUSY_PATS[@]}"; do busy "$p" && return 0; done; return 1; }
nw=0
while anybusy; do
  sleep 15; nw=$((nw + 1)); [ $((nw % 4)) -eq 0 ] && say "  仍在等 $((nw * 15))s"
done
say "  前序已退出 $(date +%T)（等了 $((nw * 15))s）"

say "== 1) src 零改动前提现验（本腿存在的正当性全靠这条）=="
git -C "$MMREPO" cat-file -e "${BASE}^{commit}" 2>/dev/null \
  || die "基线提交 $BASE 在 $MMREPO 不可达（实测 git cat-file rc=$?）⇒ 改动集没有下界"
say "  基线现取：$(git -C "$MMREPO" log --format='%h %s' -n 1 "$BASE" | cut -c1-88)…"
files=$(git -C "$MMREPO" diff --name-only "${BASE}..HEAD")
if [ -n "$files" ]; then
  N=$(printf '%s\n' "$files" | wc -l)
else
  N=0
fi
[ "$N" -gt 0 ] || die "改动集 $BASE..HEAD 实测 $N 件 ⇒ 批 190 的台架提交不在界内，本腿『台架改动批』前提没有承载体"
SRC_CNT=$(printf '%s\n' "$files" | grep -cE '^(src|verify)/' || true)
GATE_CNT=$(printf '%s\n' "$files" | grep -cE '^tools/refactor-gate/' || true)
OTHER_CNT=$((N - SRC_CNT - GATE_CNT))
say "  改动集现取 $N 件（尺名：git diff --name-only ${BASE}..HEAD 行数，一行 = 一件）"
while read -r f; do
  [ -n "$f" ] || continue
  say "    $f"
done <<<"$files"
[ "$SRC_CNT" = 0 ] || { printf '%s\n' "$files" | grep -E '^(src|verify)/' | sed 's/^/    /' | tee -a "$LOG"; \
  die "改动集里出现 src/ 或 verify/ 路径 $SRC_CNT 件（尺名：过滤后行数）⇒ 本件是零改动批的沿用腿，src 一动就必须改回重建腿（art192.sh 的语义），不许在本件里塞重建逻辑"; }
[ "$OTHER_CNT" = 0 ] || say "  注意：另有 $OTHER_CNT 件（尺名：同上行数口径）不在 tools/refactor-gate/ 下，本腿不拦截，收盘文档须点名归因"
# 第二把尺：工作区未提交态也必须 src/verify 零改（提交界干净 ≠ 盘上干净）
wt_files=$(git -C "$MMREPO" status --porcelain)
if [ -n "$wt_files" ]; then
  WT_SRC=$(printf '%s\n' "$wt_files" | sed -E 's/^.{3}//; s#.* -> ##' | grep -cE '^(src|verify)/' || true)
else
  WT_SRC=0
fi
[ "$WT_SRC" = 0 ] || die "工作区未提交态里 src/ 或 verify/ 有 $WT_SRC 件（尺名：git status --porcelain 路径过滤行数）⇒ 盘上树 ≠ 提交态，沿用前提破了"
say "  src/verify 零改双尺皆绿：提交界内 $SRC_CNT 件、未提交态 $WT_SRC 件（尺名各自随文，均须为 0）"
# 第三把尺：批 189 固化指纹盘逐字节复验（git 口径之外的字节口径，两把尺互相解释才算"现验"）
nman=0
while read -r s f; do
  [ -n "${s:-}" ] || continue
  nman=$((nman + 1))
  cmp -s <(sha256sum < "$f" | cut -d' ' -f1) <(echo "$s") || die "指纹盘第 $nman 条 $f 与 $MAN192 不符（实测 sha12=$(sha256sum < "$f" | cut -c1-12) 期望 ${s:0:12}）⇒ 被验树动过，沿用不成立"
done < "$MAN192"
[ "$nman" = 28 ] || say "  提示：指纹盘实测 $nman 件（尺名：$MAN192 全行数，该盘无注释行），批 189 固化口径为 28——不等只提示不拦截，换盘属下一批的账"
say "  指纹 ok：$nman 件（尺名：$MAN192 全行数）逐字节吻合 ⇒ src 零改动由 git + 字节双口径现验成立"

say "== 2) 工件起点未漂（盘上实算 + SUMS + 批 189 固化锚三方对拍，全现取）=="
# 三枚工件（artifacts/beta1 出货盘上件；照 art192.sh 的实际路径写法，主工件 harbor-core + cli 二进 + 启动包装）
ARTS='harbor-core-linux-x86_64 miaomeng-cli-linux-x86_64 miaomeng-cli'
declare -A SHA12 FULL MT_E
NA=0   # 工件枚数由循环实测计数（坑 648①：判定行不许写死"3 枚"）
for f in $ARTS; do
  NA=$((NA + 1))
  [ -s "$ART/$f" ] || die "工件 $ART/$f 缺失或零字节（实测 $(ls -ld "$ART/$f" 2>&1)，坑 536）"
  s=$(sha256sum "$ART/$f" | cut -d' ' -f1)
  SHA12[$f]=${s:0:12}; FULL[$f]=$s
  mt=$(stat -c %y "$ART/$f"); mte=$(stat -c %Y "$ART/$f"); MT_E[$f]=$mte
  [ "$mte" -lt "$T0" ] || die "$f 的 mtime（$mt / $mte）不早于本腿起表（$T0）⇒ 本腿期间盘上工件被动过，读到的不再是批 189 出货态"
  say "  $f  sha12=${SHA12[$f]}  mtime=$mt  字节=$(stat -c%s "$ART/$f")（尺名：stat -c%s）"
  say "    完整 sha256 ${FULL[$f]}"
  # 只认 ELF 的仍是两枚二进制；启动包装是 sh 脚本（art192.sh:170 的 ELF 检只适用于二进件）
  case "$f" in
    *-linux-x86_64) head -c 4 "$ART/$f" | grep -q 'ELF' || die "$f 前 4 字节不是 ELF（实测 [$(head -c 4 "$ART/$f" | tr -d '\0')]）⇒ 拷错了产物";;
  esac
  # SUMS 记录行逐条对拍（H2：只读不改；awk 精确匹配 $2，SUMS 口径是 "hash␣␣name"）
  hits=$(awk -v F="$f" '$2==F' "$ART/SHA256SUMS" | wc -l)
  [ "$hits" = 1 ] || die "$f 在 SHA256SUMS 里命中 $hits 行（尺名：awk \$2 精确匹配行数，须恰 1，坑 648）"
  got=$(awk -v F="$f" '$2==F{print $1}' "$ART/SHA256SUMS")
  [ "$got" = "$s" ] || die "$f SUMS 记录[${got:0:12}] ≠ 盘上实算[${s:0:12}] ⇒ 记录与实际不联动"
done
say "  工件 $NA 枚（尺名：本腿 ARTS 循环实测计数）sha 与 SUMS 记录逐条等值"
# 整份清单校验（art192.sh:208-212 的既有做法，只读版）
lnsums=$(wc -l < "$ART/SHA256SUMS")
(cd "$ART" && sha256sum -c SHA256SUMS > "$O/artcheck193.log" 2>&1) \
  || die "SHA256SUMS 整份 sha256sum -c 不过（见 $O/artcheck193.log，实测 tail：$(tail -2 "$O/artcheck193.log" | tr '\n' ' ')）⇒ 包体账作废，别沿用"
okc=$(grep -c ': OK$' "$O/artcheck193.log")
[ "$okc" = "$lnsums" ] || die "sha256sum -c 的 OK 行 $okc（尺名：grep -c ': OK\$'）≠ SUMS 行数 $lnsums（尺名：wc -l）⇒ 清单有行没被校验到或日志截半（坑 648）"
say "  SUMS 整份 ok：$okc 行 : OK（尺名：grep -c ': OK\$'）== 清单 $lnsums 行（尺名：wc -l）"
# H3 固化锚双源现取——源① §11 表行（sha + 字节数两列一起抽）
hc=$(grep -cE '^\| `harbor-core-linux-x86_64` \| `[0-9a-f]{64}`（[0-9]+ B' "$REC")
cc=$(grep -cE '^\| `miaomeng-cli-linux-x86_64` \| `[0-9a-f]{64}`（[0-9]+ B' "$REC")
{ [ "$hc" = 1 ] && [ "$cc" = 1 ]; } \
  || die "从 $REC §11 表抽固化锚：core 命中 $hc 行、cli 命中 $cc 行（尺名：grep -cE 整行锚，各须恰 1）⇒ 取不到批 189 出货两枚 sha，沿用腿拒绝凭空补值（坑 587）"
REC_CORE=$(sed -nE 's/^\| `harbor-core-linux-x86_64` \| `([0-9a-f]{64})`（([0-9]+) B.*/\1/p' "$REC")
REC_CLI=$(sed -nE 's/^\| `miaomeng-cli-linux-x86_64` \| `([0-9a-f]{64})`（([0-9]+) B.*/\1/p' "$REC")
REC_CB=$(sed -nE 's/^\| `harbor-core-linux-x86_64` \| `([0-9a-f]{64})`（([0-9]+) B.*/\2/p' "$REC")
REC_CLIB=$(sed -nE 's/^\| `miaomeng-cli-linux-x86_64` \| `([0-9a-f]{64})`（([0-9]+) B.*/\2/p' "$REC")
[ ${#REC_CORE} = 64 ] && [ ${#REC_CLI} = 64 ] || die "§11 捕获串长度不合法：core=[${#REC_CORE}] cli=[${#REC_CLI}]（须各 64hex，坑 646）"
# H3 固化锚——源② out/art192.log 判定区（格式沿 art192.sh:85-89 的 G3 整行锚）
L192_CORE=$(sed -nE 's/^  harbor-core-linux-x86_64 sha256 ([0-9a-f]{64})$/\1/p' "$O/art192.log" | tail -1)
L192_CLI=$(sed -nE 's/^  miaomeng-cli-linux-x86_64 sha256 ([0-9a-f]{64})$/\1/p' "$O/art192.log" | tail -1)
lc=$(grep -cE '^  (harbor-core|miaomeng-cli)-linux-x86_64 sha256 [0-9a-f]{64}$' "$O/art192.log")
[ "$lc" = 2 ] || die "art192.log 的 sha 判定行实测 $lc 行（尺名：grep -cE 整行锚，须恰 2）⇒ 判定区被改过或日志截半（坑 648）"
[ ${#L192_CORE} = 64 ] && [ ${#L192_CLI} = 64 ] || die "从 art192.log 抽 64hex 失败：core=[${#L192_CORE}] cli=[${#L192_CLI}]（坑 646）"
[ "$REC_CORE" = "$L192_CORE" ] || die "固化锚双源互斥：§11 core[${REC_CORE:0:12}] ≠ art192.log core[${L192_CORE:0:12}] ⇒ 至少一个出处不可信，本腿停"
[ "$REC_CLI" = "$L192_CLI" ] || die "固化锚双源互斥：§11 cli[${REC_CLI:0:12}] ≠ art192.log cli[${L192_CLI:0:12}] ⇒ 至少一个出处不可信，本腿停"
say "  批 189 固化锚双源等值：core=${REC_CORE:0:12}… cli=${REC_CLI:0:12}…（源① §11 表行各恰 1 命中／源② art192.log 恰 2 行，尺名：grep -cE 整行锚）"
[ "${FULL[harbor-core-linux-x86_64]}" = "$REC_CORE" ] || die "盘上实算 core[${FULL[harbor-core-linux-x86_64]:0:12}] ≠ 批 189 固化[${REC_CORE:0:12}] ⇒ 工件被换过，沿用证伪"
[ "${FULL[miaomeng-cli-linux-x86_64]}" = "$REC_CLI" ] || die "盘上实算 cli[${FULL[miaomeng-cli-linux-x86_64]:0:12}] ≠ 批 189 固化[${REC_CLI:0:12}] ⇒ 工件被换过，沿用证伪"
say "  与批 189 固化两枚等值（实算 == SUMS == §11 == art192.log 四方同串）"
# 旁证：批 189 构建侧同产物落盘件若还在，必须与出货态逐字节同（构建真实性由批 189 的 art192 腿已证，这里只防换件）
if [ -s "$O/art192/harbor-core" ]; then
  cmp -s "$O/art192/harbor-core" "$ART/harbor-core-linux-x86_64" \
    || die "批 189 构建输出 $O/art192/harbor-core 与出货态 cmp 不同 ⇒ 出货件非该轮构建物，沿用证伪（实测 sha12 构建侧=$(sha256sum < "$O/art192/harbor-core" | cut -c1-12) 出货侧=${SHA12[harbor-core-linux-x86_64]}）"
  say "  旁证 ok：$O/art192/harbor-core 与出货 core 逐字节同（尺名：cmp 静默通过）"
else
  say "  旁证缺位：$O/art192/harbor-core 不在（可能被清理）⇒ 沿用只剩 mtime+SUMS+双源固化锚支撑"
fi
# 第三枚路径照 art192.sh:159-162：产物名不硬编码，先 ls 过滤非目标文件再取
CLIBIN=$(ls -1 "$MM/mihomo-cli/target/release/bin/" 2>/dev/null | grep -vE '\.(cjo|o|a)$' | head -1)
if [ -n "${CLIBIN:-}" ] && [ -s "$MM/mihomo-cli/target/release/bin/$CLIBIN" ]; then
  cmp -s "$MM/mihomo-cli/target/release/bin/$CLIBIN" "$ART/miaomeng-cli-linux-x86_64" \
    || die "mihomo-cli 构建输出（产物名 $CLIBIN）与出货 cli cmp 不同 ⇒ 出货件非该轮构建物（实测 sha12 构建侧=$(sha256sum < "$MM/mihomo-cli/target/release/bin/$CLIBIN" | cut -c1-12) 出货侧=${SHA12[miaomeng-cli-linux-x86_64]}）"
  say "  旁证 ok：mihomo-cli 产物名 $CLIBIN（不硬编码）与出货 cli 逐字节同（尺名：cmp 静默通过）"
else
  say "  旁证缺位：mihomo-cli target/release/bin 无产物（实测 $(ls "$MM/mihomo-cli/target/release/bin" 2>&1)）⇒ 同上只剩三源支撑"
fi

say "== 3) 包体账（H5：等值断言而非趋势观察；Δ=0 锚点行由 sizeledger record 现算现写）=="
# 对照侧：pre192（批 189 腿立的"绝不覆盖"旧件）逐字节比 —— 批 189 nch=0 ⇒ pre192 == 现盘 是传递闭包，
# 本腿若在这里漂了，说明 §2 之外还有东西动过盘上工件。
for f in harbor-core-linux-x86_64 miaomeng-cli-linux-x86_64; do
  cmp -s "$PRE192/$f" "$ART/$f" \
    || die "$f 与对照侧 $PRE192/$f cmp 不同（实测 旧 sha12=$(sha256sum < "$PRE192/$f" | cut -c1-12) 新 sha12=${SHA12[$f]}）⇒ 沿用腿的『包体账与上一批逐字节同』前提破了"
done
say "  对照侧 ok：两枚与 $PRE192 逐字节同（尺名：cmp 静默通过）"
# 台账现取批 189 行的 bytes/delta（尺名：awk 按 , 分列，\$2=批号 \$3=工件 \$4=bytes \$5=delta，取末次命中）
lv(){ awk -F, -v B="$1" -v A="$2" '$2==B && $3==A{b=$4; d=$5} END{print b"_"d}' "$LEDGER"; }
G189C=$(lv 189 core); G189L=$(lv 189 cli)
[ -n "${G189C#_}" ] && [ "${G189C#_}" != "_" ] || die "台账里取不到批 189 core 行（实测 [$G189C]）⇒ 上一批的包体账断了，没有对照值可等值"
[ -n "${G189L%_}" ] || die "台账里取不到批 189 cli 行（实测 [$G189L]）⇒ 上一批的包体账断了，没有对照值可等值"
B189C=${G189C%_*}; B189L=${G189L%_*}
ONC=$(stat -c%s "$ART/harbor-core-linux-x86_64"); ONL=$(stat -c%s "$ART/miaomeng-cli-linux-x86_64")
{ [ "$B189C" = "$ONC" ] && [ "$B189L" = "$ONL" ]; } \
  || die "包体等值不过：台账批 189 core[$B189C]/cli[$B189L]（尺名：awk -F, \$4）vs 盘上实测 core[$ONC]/cli[$ONL]（尺名：stat -c%s）"
{ [ "$REC_CB" = "$ONC" ] && [ "$REC_CLIB" = "$ONL" ]; } \
  || die "§11 表内字节锚与盘上实测不等：core 表[$REC_CB] 盘[$ONC]，cli 表[$REC_CLIB] 盘[$ONL]（尺名：§11 表行括号内 N B 捕获）"
say "  三方等值：台账批 189 行 == §11 表字节锚 == 盘上实算（core $ONC / cli $ONL，尺名：stat -c%s）⇒ 包体账与上一批逐字节同"
# Δ=0 锚点行：由 record 现场 stat 现算，本件不手写数字（沿用 ≠ 抄数）
g0=$(grep -vc '^#' "$LEDGER"); w0=$(wc -l < "$LEDGER")
NOTE="批 190 src/verify 零改动沿用腿（非重建）：改动集现取 $N 件（尺名：git diff --name-only ${BASE}..HEAD 行数）全落 tools/refactor-gate/；工件沿用批 189 出货态，盘上实算 core=${ONC} cli=${ONL}（尺名：stat -c%s）与台账批 189 行、§11 字节锚、pre192 对照侧三方等值；Δ=0 锚点行"
python3 "$LEDGER_TOOL" record --batch 190 --dir "$ART" --note "$NOTE" --strict \
  || die "sizeledger record --batch 190 失败（rc=$?）⇒ 包体账锚点没落地（#25），不许出货"
g1=$(grep -vc '^#' "$LEDGER"); w1=$(wc -l < "$LEDGER")
# +2 是台账既有形状（core/cli 各一行，出处：SIZES.csv 批 185–189 每批恰两行 + sizeledger.py record 循环）
[ "$g1" = $(( g0 + 2 )) ] || die "台账非注释行从 $g0 变到 $g1（尺名：grep -vc '^#'，含表头；应 +2）⇒ 工具没按预期追加"
[ "$w1" = $(( w0 + 2 )) ] || die "台账总行数从 $w0 变到 $w1（尺名：wc -l，含 3 行 # 头；应 +2）⇒ record 顺手重排了头部"
say "  已追加 $LEDGER：$g0 → $g1 行（尺名：grep -vc '^#' 含表头）／$w0 → $w1 行（尺名：wc -l 含 # 头，坑 655：record 自印的『已写 N 行』是 python csv 数据行尺，三把尺互差表头与 # 头，不许混引）"
# record 写进去的批 190 行必须当场反读等值（防"记了但记错"）
G190C=$(lv 190 core); G190L=$(lv 190 cli)
[ "${G190C%_*}" = "$ONC" ] && [ "${G190C#*_}" = "0" ] \
  || die "批 190 core 行反读不等值：bytes[${G190C%_*}] delta[${G190C#*_}] 期望 [$ONC/0]（尺名：awk -F, \$4/\$5）"
[ "${G190L%_*}" = "$ONL" ] && [ "${G190L#*_}" = "0" ] \
  || die "批 190 cli 行反读不等值：bytes[${G190L%_*}] delta[${G190L#*_}] 期望 [$ONL/0]（尺名：awk -F, \$4/\$5）"
say "  批 190 反读 ok：core ${G190C%_*}/Δ${G190C#*_}，cli ${G190L%_*}/Δ${G190L#*_}（尺名：awk -F, 现抽）"
# 链核复跑（坑 625 独立证据源；批 190 的"该批没动 src"由 git 侧自证，与本腿 §1 互证）
python3 "$LEDGER_TOOL" chain > "$O/art193.chain.log" 2>&1
crc=$?
sed 's/^/    /' "$O/art193.chain.log" | tee -a "$LOG"
[ "$crc" = 0 ] || die "sizeledger chain 退出码 $crc（实测 tail：$(tail -2 "$O/art193.chain.log" | tr '\n' ' ')）⇒ 台账有漏记（RED），先补批再谈沿用（坑 625）"
grep -q '^链核结论：无漏记（RED 0 条）$' "$O/art193.chain.log" \
  || die "chain 输出里没有『链核结论：无漏记（RED 0 条）』整行（实测末行 [$(tail -1 "$O/art193.chain.log")]）⇒ 工具输出形状变了，本腿判据失锚（坑 653：先怀疑尺再怀疑树）"
# 注意（坑 638 同族，本件首版写的是 grep -c '\[190\]'）：链核把清单打成 python 列表，
# 单元素时是 "[190]"、多元素时是 "[188, 190]" ⇒ 只锚 '\[190\]' 在多位列表上**静默漏检**（假白名单）。
# 改为"190 的独立词元计数"，并先断言两条清单行本身在盘（探针没有落点时不许记成 0）。
LIST_PAT='未重建工件而台账无行（合法，但建议补 Δ=0 锚点）：|需锚点（该批工件未变却没有零变化行'
nl=$(grep -cE "$LIST_PAT" "$O/art193.chain.log")
[ "$nl" = 2 ] || die "链核输出的缺锚清单行实测 $nl 行（尺名：grep -cE 两条行首段锚，须恰 2）⇒ 工具文案漂了，190 的探测会静默恒真（坑 638/653）"
gapc=$(grep -E "$LIST_PAT" "$O/art193.chain.log" | grep -oE '(^|[^0-9])190([^0-9]|$)' | wc -l)
[ "$gapc" = 0 ] || die "record 之后链核仍把批 190 列进缺锚清单（实测 190 词元 $gapc 处，尺名：清单行内独立词元计数）⇒ 锚点行没被链核认账（坑 625）"
say "  链核 ok：RED 0 条｜缺锚清单行 $nl 条在盘（尺名：grep -cE 行首段锚）｜批 190 已退出清单（尺名：190 独立词元计数，实测 $gapc）"

say "== 4) 版本串现取比对（旗标是 -v 不是 --version，坑 591）=="
VER=$(run "\"$ART/miaomeng-cli-linux-x86_64\" -v 2>&1 | head -1")
case "$VER" in
  "Mihomo Meta "*) : ;;
  *) die "版本串读数异常：[$VER]（须以 \"Mihomo Meta \" 开头）⇒ 工件被换或 -v 行为变了";;
esac
vhits=$(grep -cE '^  版本串 Mihomo Meta ' "$O/art192.log")
[ "$vhits" = 1 ] || die "art192.log 里『版本串』行实测 $vhits 行（尺名：grep -cE 行首锚，须恰 1）⇒ 批 189 的版本锚没有原件可引（坑 587）"
VER189=$(sed -nE 's/^  版本串 (.*)$/\1/p' "$O/art192.log" | tail -1)
[ "$VER" = "$VER189" ] || die "版本串与批 189 记录不等：现取[$VER] vs 批 189 实印[$VER189]（出处 $O/art192.log 恰 1 命中行）⇒ 同一枚 sha 却换了版本串，串与件对不上，沿用证伪"
say "  版本串命中且与批 189 等值：$VER"

# 在线件收盘复验（红线①：本腿零构建，双验只是自证"没碰"）
ON1=$(online_fp)
[ "$ON1" = "$ON0" ] || die "在线 $ONLINE 在本腿期间变了（$ON0 → $ON1）⇒ 撞红线：绝不碰在线 harbor-core"
say "  在线件指纹复验 OK（$ON1，与开工前逐字同）"

DONE=1
say "== 判定 =="
# 判定行：全部数字现取插值（坑 648①：判定行里的计数禁止写死），单行
say "ART193: OK 改动集现取 $N 件（尺名：git diff --name-only 行数）且 src/verify 零改（提交界 $SRC_CNT／未提交 $WT_SRC）｜工件 $NA 枚（尺名：§2 循环实测计数）sha 与 SUMS 等值（整份清单 $okc:$lnsums，尺名随 §2）｜与批 189 固化两枚等值（§11+art192.log 双源互等）｜包体账与上一批同（实测 core=$ONC cli=$ONL，尺名：stat -c%s；台账 $g0→$g1 含表头非注释行）｜版本串命中"
grep -q '^ART193: ' "$LOG" || { echo "FATAL 判定行没落盘（坑 179③：逐行 tee 后仍要现盘复核）LOG=$LOG"; exit 1; }
say "  （core=${FULL[harbor-core-linux-x86_64]} cli=${FULL[miaomeng-cli-linux-x86_64]}——沿用态即批 189 出货两枚，出处仍是 out/art192.log 判定区，别凭记忆填）"
chown zen:zen "$LOG" "$O/artcheck193.log" "$O/art193.chain.log" "$LEDGER" 2>/dev/null
echo done
