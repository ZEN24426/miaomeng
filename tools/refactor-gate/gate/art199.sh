#!/bin/bash
# 批 196 工件腿（脚本号 = 批号 + 3 ⇒ 199）：**重建腿**——重建三工程 → 落 artifacts/beta1 →
#   重算 SHA256SUMS → 包体账（#25）→ 台架回灌 → 出可填 BUILDINFO/README 的新 sha。
#
# 为什么本批是重建而不是沿用：src 动了**一件**（`src/transport/ssh/transport.cj`，
#   +70/−14 净 +56，行数 906→962，sha12 83fa80c7ea7b→72e38d75d0df；工单号由 close199 判定痕现取，
#   本头注不写死），且本批新增行为面 199A（verify/src/t_cursor199.cj，328 行 / sha12 44edfbc19d5d /
#   执行态 21 条）⇒ AGENTS 出货口径「工件必须重建」。绝不许沿用批 195 的三枚旧 sha 充数。
#   全量断言数 15756→15777（+21）这把账在 step/close 腿，本腿不判、也不写进判定行（一律现取）。
#   门禁三账零动（lock_total 730 / tunnel.lock 25 / lockdial 0）、src/tunnel/tunnel.cj 本批零改
#   （1337 行 / sha12 581983240380）——以上均为业主批 196 工单核实值，仅作物种叙事，判定量一律运行时实测。
#
# fork 自 gate/art198.sh（667 行，批 195 重建腿）。相对 art198 的变更点（逐条带出处，
#   别把批 195 的历史叙事当本批证据）：
#   K1 同 art198：动了逻辑 ⇒ **零漂即 FATAL**，单侧漂离允许但必须逐侧归因并写进判定行。
#      本批另保留 **wrapper 零漂硬闸**：build-core-cj.sh 只出 core、cli 工程另建，
#      miaomeng-cli（550 B 壳自批 178 未换）不在重建范围 ⇒ 它必须逐字撞平起点锚，漂了要单独归因。
#   K2 前置三腿换家族号：STEP199 + REBASE199 + CLOSE199 各恰 1 条判定行、兜底/ABORT 痕 0。
#   K3 起点盘改 records/tree199.manifest（close199 §8 新建固化），条数现取（不写死 89/91 之类），
#      断言它 ⊇ tree198（批 195 固化，现盘 89 条量级——运行时以 grep -c . 实测为准）且含本批 src 单件与新面 199A。
#   K4 **锚源换形**（批 196 现取，坑 651/653）：批 195 的 art198.log 已含本腿三通道要吃的全部痕形
#      （写本件前实测：§5 箭头行 nch=2 一枚、§7 两行包体账、「唯一出处」64 位 sha 行、wrapper 锚撞平行各恰 1）
#      ⇒ ART_PREV 与 ART_WRAPLOG **都默认指 $O/art198.log**，不再像 art198 那样把 wrapper 锚外指 art196.log。
#      本腿的旧锚与 close199 §7 用**同一套三通道**（坑 640 同口径）：
#        A  §5 箭头行 `^  漂移实测 nch=[0-9]+ `：枚数 + core/cli 新旧 sha12（词元实计 vs 自报字段互撞）
#        B  「BUILDINFO/README 要抄的唯一出处」行：按件名取 64 位 sha，前 12 必须撞平 A
#        C  §7 包体账行 `^  name 旧=… 新=… Δ=…$`：新列 = 批 195 出货字节，且痕内 Δ == 新 − 旧（痕自证）
#      本腿也照印 wrapper 锚撞平行与「唯一出处」行，好让批 197 的腿能把锚源指向 art199.log（锚源跟上批次）。
#      三通道之外还有一条对常量的闸（ARTSHA_PRE/ARTCLI_PRE/ARTWRAP_PRE 与 close199 §0 同名同值：
#      core d0cb51ad552b / cli 0f4213d501b0 / wrapper 329280dcb2f1，均为批 195 收盘锚），
#      以及一条**跨腿对撞**：close199.log 的「工件起点账」行里印的起点三锚必须与本腿 §2 现取逐字同值
#      （两条腿独立量同一份痕 ⇒ 任一侧改文案不改实测会当场红，坑 668 的反向用法）。
#   K5 台账 Δ 允许非零，但必须与 stat -c%s 实差逐枚等值 + 段差不许 NA + record 前置零命中 /
#      后置恰 $NART 行（坑 667 幂等）+ 链核清单里批 196 词元必须转 0（坑 625/666）。
#   K6 §8b 的在用链件清单**按批重列**（坑 666）：本批清单 = 八件 shell 尺件（step199/rebase199/close199/
#      art199/teeth199a/sweep199/sweep199b/order191），且每条必须能在 close199.sh 的 PAIRS 数组里找到同名项
#      （两份清单分叉就是覆盖账的洞）。闸词换**两形并查**（`落点越界` 或 `落点不在台架`）——
#      teeth199a.sh 用的是等值形 die（写本件实测命中 3 行），只查前者会把它记成缺闸（假红）。
#   K7 台架回灌清单**由 close199.sh 的 PAIRS 数组现取**并与本腿 SYNC 逐名对撞（不再手抄一份历史清单）；
#      枚数由实测计数，判定行件数不写死；回灌前后各记 sha12、逐件 cmp -s 验等值。
#   K8（本批新形）src 改动集由 art198 的**两件点名**收敛为**单件点名**：WANT_NSRC 默认 1、
#      EXPECT_SRC2 整条删除，判定行 numstat 槽只剩一组 +/-，词元 30→27；起点 lines 不再手写常量，
#      改由 `git ls-tree HEAD` 现取（坑 651「固化串的出处只在写它的那一批有效」的正面处置）。
#
# 三条红线一条不省：
#   ① 绝不碰在线 harbor.service / build-linux/harbor-core ⇒ build-core-cj.sh 传显式输出目录 +
#      readlink 校验落点 + 在线件 sha|mtime 指纹开工/收盘双验（真正有牙的是收盘那次，坑 621）。
#   ② SHA256SUMS 是整份清单：只替换变更件行、余行逐行保留，改完 sha256sum -c 全过 + 行数不变 +
#      行数差 == 2 × 重建枚数（随批现取，不写死）。
#   ③ 包体账对照侧先 cp 到 artifacts/pre199（已存在即验不覆盖，坑 528）；size -A 逐段对比，NA 即 FATAL。
# 纪律：sha12 = sha256sum|cut -c1-12 且取完验形（坑 655）；计数一律现取（坑 648①）；整行锚定 +
#   单值断言（坑 648②）；判定行开局往返自校 + 打印前反抽与现取撞平（坑 672/662/668）；守卫先于副作用
#   （root → 落点越界 → flock → 才 mkdir/:>LOG，坑 656/179）；构建成功只认 cjpm build success 恰 1（坑 469）；
#   root 启动、构建经 runuser zen（坑 529），输出目录必须 zen 可写（坑 541）；编译过而落盘失败分开报（坑 593）；
#   版本旗标是 -v（坑 591）；多流比较禁双 here-string（坑 660）；正则字符类内不出现非 ASCII（坑 664）；
#   带 die 的函数一律**同壳回传**、禁 $(…) 吸收（art198 §2 的 art_bytes 形，坑 703）；
#   文案里不得引用后节才定义的变量（坑 704）。
set -u
export LC_ALL=C
[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
EXPECT=${ART199_EXPECT:-/home/zen/cjtmp}
G=${G:-/home/zen/cjtmp/gate}
O=${O:-$G/out}
case "$O" in
  "$EXPECT"/*) : ;;
  *) echo "FATAL 落点越界（坑 656）O=$O 不在前缀 $EXPECT 内；要换台架请同行前缀赋值 G=/tmp/…（本腿产物全由 \$O 派生）"; exit 1 ;;
esac
exec 9>/tmp/art199.lock
flock -n 9 || { echo "FATAL 已有另一条 art199 持锁 ⇒ 坑 435 不许并发"; exit 1; }
mkdir -p "$O"; LOG=$O/art199.log; : > "$LOG"
say(){ printf '%s\n' "$*" | tee -a "$LOG"; }
die(){ say "ART199: FAIL $*"; DONE=1; exit 1; }
chknum(){ local nm=$1 v=$2
  [ -n "$v" ] || die "抽取值 $nm 为空 ⇒ 上游实印形变了（坑 646）"
  [ "$(printf '%s\n' "$v" | grep -c .)" = 1 ] || die "抽取值 $nm=[$v] 多行 ⇒ 没整行锚定（坑 648②）"
  case "$v" in (*[!-0-9]*) die "抽取值 $nm=[$v] 含非数字/非负号 ⇒ 抽取错位（坑 648②）";; esac
}
chkhex(){ local nm=$1 v=$2
  [ -n "$v" ] || die "抽取值 $nm 为空（坑 646）"
  [ "$(printf '%s\n' "$v" | grep -c .)" = 1 ] || die "抽取值 $nm=[$v] 多行（坑 648②）"
  [ "${#v}" = 12 ] || die "抽取值 $nm=[$v] 长度 ${#v} ≠ 12（坑 655）"
  case "$v" in (*[!0-9a-f]*) die "抽取值 $nm=[$v] 含非 16 进制字符（坑 655）";; esac
}
hex12(){ local v; v=$(sha256sum "$1" 2>/dev/null | cut -c1-12) || return 1
  case "$v" in ????????????) : ;; *) echo "sha12 取到长度 ${#v}（须 12）件=$1（尺=sha256sum|cut -c1-12）" >&2; return 2 ;; esac
  printf '%s' "$v"; }
# 尾项 #202（坑 677h）：本腿 `export LC_ALL=C` ⇒ `${串:0:N}` 按**字节**切，含中文的诊断串会切成非法
#   UTF-8（批 193 实测 art196.log:7 一处）。诊断串不进判据，但坏一次要重跑一轮才能定位（坑 619 同族）
#   ⇒ 换 awk 字符形，并带**前提断言**：字节形若不坏说明本机不按字节切、这条尺空转，当场点名不假绿。
cslice(){ [ -n "${1:-}" ] || return 0; printf '%s' "$1" | LC_ALL=C.utf8 awk -v n="$2" '{print substr($0,1,n)}'; }
_cs_probe="整行差 8 行 = 2×4 件"
if printf '%s' "${_cs_probe:0:5}" | iconv -f utf-8 -t utf-8 >/dev/null 2>&1; then
  die "cslice 前提断言红：本机 \${串:0:N} 在 N=5 处仍切出合法 UTF-8 ⇒ 坑 677h 的字节切前提在本机不成立，这条尺空转（尺=iconv 回环）"
fi
_cs_good=$(cslice "$_cs_probe" 5)
printf '%s' "$_cs_good" | iconv -f utf-8 -t utf-8 >/dev/null 2>&1 \
  || die "cslice 仍切出非法 UTF-8 ⇒ 本机无 C.utf8 locale（尺=iconv 回环 + locale -a 现查）"
[ "$_cs_good" = "整行差 8" ] || die "cslice 取 5 字符实测 [$_cs_good] ≠ 期望 [整行差 8]（尺=awk substr 字符形）⇒ 截断尺本身坏了"
say "  开局自证（尺=iconv 回环）：字节形在 N=5 处非法 UTF-8 前提在位、字符形取满 5 字符且回环合法"
DONE=0
trap 'rc=$?; [ "$DONE" = 1 ] || say "ART199: NEEDS-LOOK（收尾未通过，红因见上方 FAIL/FATAL 行，坑 561）rc=$rc"' EXIT
T0=$(date +%s)

MM=${MM:-/home/zen/MiaoMeng}
REPO=$MM/miaomeng
GG=$REPO/tools/refactor-gate/gate
REC=$REPO/tools/refactor-gate/records
ART=$MM/artifacts/beta1
LEDGER=$MM/tracking/SIZES.csv
LEDGER_TOOL=$MM/tracking/tools/sizeledger.py
ISSF=$MM/tracking/ISSUES.md
PRE=$MM/artifacts/pre199
BUILD=${BUILD:-$O/art199}          # 显式输出目录（绝不用 build-core-cj.sh 的默认 build-linux，红线①）
MAN199=${MAN199:-$REC/tree199.manifest}
MAN198=${MAN198:-$REC/tree198.manifest}
ART_PREV=${ART_PREV:-$O/art198.log}     # 旧锚三通道的锚源（批 195 出货痕；K4 已实测三通道痕形齐备）
ART_WRAPLOG=${ART_WRAPLOG:-$O/art198.log}   # wrapper 锚源（批 195 腿已自印「wrapper 锚撞平」行 ⇒ 不必外指 art196）
CLOSELOG199=${CLOSELOG199:-$O/close199.log}
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }
# 起点三枚锚：与 close199 §0 同名同值（坑 640 跨腿同口径）。这里是**批 195 出货态**，本腿要换掉前两枚。
ARTSHA_PRE=${ARTSHA_PRE:-d0cb51ad552b}
ARTCLI_PRE=${ARTCLI_PRE:-0f4213d501b0}
ARTWRAP_PRE=${ARTWRAP_PRE:-329280dcb2f1}
# src 改动集现取（坑 648①：件名与 numstat 一律不许写死——写死的值是"上一批的锚"，换批不报错就是假锚）。
#   尺名=git diff --numstat HEAD -- src 的行数与逐行三列；binary 行的加减列是 "-"，被数字校验当场拦下。
#   件序由 git 的字母序给出（本批只有一件；WANT_NSRC 默认 1，多一件当场红，不会静默漏件）。
NUMSRC=$(git -C "$REPO" diff --numstat HEAD -- src)
NSRC=$(printf '%s\n' "$NUMSRC" | grep -c .)
SRC1=$(printf '%s\n' "$NUMSRC" | awk 'NR==1{print $3}')
ADD1=$(printf '%s\n' "$NUMSRC" | awk 'NR==1{print $1}')
DEL1=$(printf '%s\n' "$NUMSRC" | awk 'NR==1{print $2}')
NNET=$((ADD1 - DEL1))
[ "$NSRC" = "${WANT_NSRC:-1}" ] || die "src 改动件实测 $NSRC ≠ 期望 ${WANT_NSRC:-1}（尺=git diff --numstat HEAD -- src 行数）⇒ 本腿的单件点名前提断了，先回填 WANT_NSRC 再跑（坑 648①）"
[ "$SRC1" = "${EXPECT_SRC1:-src/transport/ssh/transport.cj}" ] || die "src 首件现取 [$SRC1] ≠ 锚 ${EXPECT_SRC1:-src/transport/ssh/transport.cj} ⇒ 工件/包体账按这件点名，换件必须先改尺（坑 651）"
[ -n "$SRC1" ] || die "numstat 首行取不到件名（实测 [$(cslice "$NUMSRC" 120)]）⇒ 改动集为空，本批不该走重建腿"
for _v in ADD1 DEL1; do
  case "${!_v}" in ""|*[!0-9]*) die "numstat 列非数字 $_v=[${!_v}]（尺=awk 首行第 1/2 列，binary 行会是 '-'）";; esac
done
# 净额与 lines 账当场撞一次：起点 lines **不再写死上一批常量**（坑 651 换批锚过期形），改由 git 在 HEAD
#   现取（运行时 HEAD==起点提交 $BASE，若批前另有提交，numstat 与 lines 同以 HEAD 为尺 ⇒ 同源不漂）。
#   两把尺仍不同源（numstat 来自 git diff、lines 来自 find src + cat + wc -l），等值才是并账闭。
LINES0=${LINES0:-$(git -C "$REPO" ls-tree -r --name-only HEAD -- src | grep -E '\.cj$' | while read -r f; do git -C "$REPO" show "HEAD:$f"; done | wc -l)}
chknum LINES0 "$LINES0"
LINES1=$(find "$REPO/src" -name '*.cj' -print0 | xargs -0 cat | wc -l)
chknum LINES1 "$LINES1"
[ $((LINES1 - LINES0)) = "$NNET" ] || die "lines 现算 $LINES1 − 起点(HEAD 现取) $LINES0 = $((LINES1 - LINES0)) ≠ numstat 净额 $NNET（尺=+$ADD1/-$DEL1）⇒ 要么还有第二件没进改动集，要么 wc -l 口径漂了（坑 637/648①）"
BASE=${ART199_BASE:-2f0ed7c}       # 批 196 起点（批 195 收盘提交，AGENTS 批 195 锚段）
VFACEROOT=${VFACEROOT:-/home/zen/MiaoMeng/verify}
FACE199=$VFACEROOT/src/t_cursor199.cj
SHA_TR=${SHA_TR:-72e38d75d0df}     # 批 196 终点形 transport/ssh/transport.cj（962 行；起点形 83fa80c7ea7b 已入 tree199 盘验）
SHA199=${SHA199:-44edfbc19d5d}     # 新面 199A（328 行 / 执行态 21 条；条数账在 step/close 腿，本腿只钉 sha）

# ---- 判定行：单一模板 + 开局往返自校（坑 672，与 step199/close199/rebase199/teeth199a 同构）----
# 词元序（27 个，全由后面各节现取值填入；样板里两两不同值 ⇒ 任何错位/漏位都会被抓，坑 648②；
#   除 §6 那对天然等值的 OK 行/总行（110/110）外；art198 的 30 词元形随 src 单件化收敛为 27，K8）：
#   1..5  src 件数/件名/加减/净额          6   兜底痕
#   7,8   tree199 条数 / tree198 条数      9   harbor-core 落点
#   10    比锚枚数  11 nch  12 通道A nch  13 通道B 64位枚数  14 通道C 字节行数
#   15    wrapper sha12  16 wrapper 字节   17,18,19 SUMS OK 行/总行/行数差
#   20,21 两枚 Δ         22,23 台账前后行 24 链核 RED
#   25 回灌件数          26 在用 shell 链件 27 缺闸件
JTMPL='ART199: OK 重建腿（src 动了 %s 件 = %s，numstat +%s/-%s 净额 %s）｜前置三腿判定行各 1 条（STEP199/REBASE199/CLOSE199，兜底痕 %s）｜起点盘 tree199 %s 条逐字节吻合且含本批 src 件与新面（对照 tree198 %s 条）｜三工程重建 success 各 1（harbor-core 落 %s）｜工件 core/cli 逐枚比锚（实测 %s 枚）漂离 nch=%s（旧锚三通道：A nch=%s B 64位 %s 枚 C 字节 %s 行）｜wrapper 零漂 %s 字节现取 %s｜SUMS 整份 %s:%s 行数差 %s==2*nch｜包体账 core Δ=%s cli Δ=%s 台账 %s->%s 行 链核 RED %s｜台架回灌 %s 件 cmp 全等｜落点越界闸 %s 件缺 %s 件'
jbuild(){ printf "$JTMPL" "$@"; }
# 坑 669：sed 替换段只认 \1..\9 ⇒ 二十七组必须分段抽（六把尺），段内重叠靠行首锚定。
Q1='s/^ART199: OK 重建腿（src 动了 ([0-9]+) 件 = ([^，]+)，numstat \+([0-9]+)\/-([0-9]+) 净额 (-?[0-9]+)）｜.*/\1 \2 \3 \4 \5/p'
Q2='s/^ART199: OK .*，兜底痕 ([0-9]+)）｜起点盘 tree199 ([0-9]+) 条逐字节吻合且含本批 src 件与新面（对照 tree198 ([0-9]+) 条）｜.*/\1 \2 \3/p'
Q3='s/^ART199: OK .*｜三工程重建 success 各 1（harbor-core 落 ([^)]+)）｜工件 core\/cli 逐枚比锚（实测 ([0-9]+) 枚）漂离 nch=([0-9]+)（旧锚三通道：A nch=([0-9]+) B 64位 ([0-9]+) 枚 C 字节 ([0-9]+) 行）｜.*/\1 \2 \3 \4 \5 \6/p'
Q4='s/^ART199: OK .*｜wrapper 零漂 ([0-9a-f]{12}) 字节现取 ([0-9]+)｜.*/\1 \2/p'
Q5='s/^ART199: OK .*｜SUMS 整份 ([0-9]+):([0-9]+) 行数差 ([0-9]+)==2\*nch｜包体账 core Δ=(-?[0-9]+) cli Δ=(-?[0-9]+) 台账 ([0-9]+)->([0-9]+) 行 链核 RED ([0-9]+)｜.*/\1 \2 \3 \4 \5 \6 \7 \8/p'
Q6='s/^ART199: OK .*｜台架回灌 ([0-9]+) 件 cmp 全等｜落点越界闸 ([0-9]+) 件缺 ([0-9]+) 件$/\1 \2 \3/p'
jextract(){ local L=$1
  { sed -nE "$Q1" <<<"$L"; sed -nE "$Q2" <<<"$L"; sed -nE "$Q3" <<<"$L"; sed -nE "$Q4" <<<"$L"; sed -nE "$Q5" <<<"$L"; sed -nE "$Q6" <<<"$L"; } | tr '\n' ' ' | sed 's/ *$//'
}
# 样板 27 词元 = 模板 %s 位数；词元 9（落点）取一个不含右括号的假路径，因为锚是 ([^)]+)；
# 数值槽除 §6 那对天然等值的 OK 行/总行（110/110）外两两不同值（21/9/12、61/59、2/1/4/3…）
# ⇒ 错位/漏位既破坏整串等值、也破坏"互不相同"这条旁尺（art198 同款纪律，词元随 K8 收敛）。
DJF=(1 "src/transport/ssh/transport.cj" 21 9 12 0 61 59 \
     "/tmp/art199bin/harbor-core" 2 1 4 3 2 e1b6d1592344 550 110 110 4 -12 30 65 67 0 6 8 1)
NPCT=$(printf '%s' "$JTMPL" | grep -o '%s' | wc -l)
[ "$NPCT" = "${#DJF[@]}" ] || die "模板 %s 位数实测 $NPCT ≠ 样板词元 ${#DJF[@]} ⇒ 判定行漏位或多位（坑 672/648②）"
for w in "${DJF[@]}"; do case "$w" in *%*) die "样板词元含百分号（[$w]）⇒ 污染 printf 格式串";; esac; done
GOTF=$(jextract "$(jbuild "${DJF[@]}")")
[ "$GOTF" = "${DJF[*]}" ] || die "判定行往返自校不过：抽出 [$GOTF] ≠ 样板 ${#DJF[@]} 词元 ⇒ 尺与文案脱钩，本腿不配开跑（坑 672/648②）"
NSEGD=$(awk -F'｜' '{print NF}' <<<"$(jbuild "${DJF[@]}")")
[ "$NSEGD" = 10 ] || die "样板段数实测 $NSEGD ≠ 10（尺=awk -F 全角竖线 NF）⇒ 有段被并入（坑 648②）"
say "落点 O=$O LOG=$LOG 前缀=$EXPECT 起点提交=$BASE 仓=$REPO 工件目录=$ART 输出目录=$BUILD｜判定行往返自校 ${#DJF[@]} 词元/$NSEGD 段 通过（坑 672）"

MYPG=$(ps -o pgid= -p $$ | tr -d ' ')
busy(){ local p g; for p in $(pgrep -f "$1"); do [ "$p" = "$$" ] && continue; g=$(ps -o pgid= -p "$p" 2>/dev/null | tr -d ' '); [ -z "$g" ] && continue; [ "$g" = "$MYPG" ] && continue; return 0; done; return 1; }
BUSY_PATS=( 'run_gate\.sh g0$' 'step[0-9]+[a-z]*\.sh$' 'close[0-9]+[a-z]*\.sh$' 'rebase[0-9]+[a-z]*\.sh$'
            'teeth[0-9]+[a-z]*\.sh$' 'order191\.sh$' 'nc[a-z]*[0-9]+\.sh$' 'mb19[0-9]\.sh$' 'bench19[0-9][.]bin$' )
anybusy(){ local p; for p in "${BUSY_PATS[@]}"; do busy "$p" && return 0; done; return 1; }

ONLINE=/home/zen/MihomoHarbor/build-linux/harbor-core
online_fp(){ printf '%s|%s' "$(sha256sum "$ONLINE" 2>/dev/null | cut -c1-16)" "$(stat -c %Y "$ONLINE" 2>/dev/null)"; }
ON0=$(online_fp)
say "  在线件指纹（开工前）$ONLINE -> ${ON0:-空}"

say "== 0) 前置三腿 + 排他（K2）=="
declare -A NLABEL=( [step199]=STEP199 [rebase199]=REBASE199 [close199]=CLOSE199 )
nbad=0
for k in step199 rebase199 close199; do
  lf=$O/$k.log
  [ -s "$lf" ] || { say "  FATAL 缺 $lf 或零字节（坑 536）"; nbad=$((nbad + 1)); continue; }
  okr=$(grep -cE "^${NLABEL[$k]}: OK " "$lf")
  nlc=$(grep -cE "^${NLABEL[$k]}: NEEDS-LOOK|^${NLABEL[$k]}: FAIL|ABORT" "$lf")
  [ "$okr" = 1 ] || { say "  FATAL $k.log 判定行实测 $okr 条 ≠ 1（尺=grep -cE 行首锚）"; nbad=$((nbad + 1)); }
  [ "$nlc" = 0 ] || { say "  FATAL $k.log 兜底/ABORT 痕 $nlc 行 ⇒ 与判定行并存即作废（坑 561）"; nbad=$((nbad + 1)); }
  [ "$lf" -ot "$LOG" ] || { say "  FATAL $k.log 不比本腿日志旧 ⇒ 那条腿的绿是本轮之后写的（坑 499）"; nbad=$((nbad + 1)); }
done
[ "$nbad" = 0 ] || die "前置三腿有 $nbad 处不合格（尺名=上面逐腿计数）⇒ 重建腿拒绝在断链上出货（坑 499/536）"
NFB=0
for k in step199 rebase199 close199; do NFB=$((NFB + $(grep -cE "^${NLABEL[$k]}: NEEDS-LOOK|^${NLABEL[$k]}: FAIL|ABORT" "$O/$k.log"))); done
nw=0
while anybusy; do
  sleep 15; nw=$((nw + 1)); [ $((nw % 4)) -eq 0 ] && say "  仍在等 $((nw * 15))s：$(pgrep -af 'step1[0-9]+.*\.sh$|close1[0-9]+.*\.sh$|rebase199\.sh$|teeth1[0-9]+.*\.sh$' | grep -v "$MYPG" | head -2 | tr '\n' ' ')"
done
say "  三腿齐（判定行各 1、兜底痕合计 $NFB 须 0）、前序已退出 $(date +%T)（等了 $((nw * 15))s，尺名=pgrep -f × BUSY_PATS）"

say "== 1) 起点指纹盘现验（K3：条数现取，且必须 ⊇ tree198 并含本批改动件）=="
[ -s "$MAN199" ] || die "缺 $MAN199（close199 §8 应新建固化）⇒ 本批起点盘断了（坑 528/536）"
[ -s "$MAN198" ] || die "缺对照盘 $MAN198（批 195 固化）⇒ 超集这条尺没对照侧（坑 536）"
NM9=$(grep -c . "$MAN199"); NM8=$(grep -c . "$MAN198")
chknum NM9 "$NM9"; chknum NM8 "$NM8"
[ "$NM9" -gt "$NM8" ] || die "起点盘 tree199 实测 $NM9 条 ≤ 上一批 tree198 $NM8 条 ⇒ 本批改动件没并进来，覆盖账没闭（挂账 #179）"
LOST=$(comm -23 <(LC_ALL=C awk '{print $2}' "$MAN198" | LC_ALL=C sort) <(LC_ALL=C awk '{print $2}' "$MAN199" | LC_ALL=C sort) | grep -c .)
[ "$LOST" = 0 ] || die "tree199 弄丢了 tree198 的 $LOST 行（尺=comm -23 路径列 + 现取 rc）⇒ 新盘不是旧盘的超集（坑 528/660）"
grep -qF "$REPO/$SRC1" "$MAN199" || die "起点盘不含本批 src 件 $SRC1 ⇒ 构建前的树没被钉住（挂账 #179）"
grep -qF "$FACE199" "$MAN199" || die "起点盘不含新面 $(basename "$FACE199") ⇒ 面侧改动没进盘（挂账 #179）"
nman=0; bad=0
while read -r s f; do
  [ -n "${s:-}" ] || continue
  nman=$((nman + 1))
  [ -s "$f" ] || { say "  FATAL 盘内第 $nman 条 $f 不在盘/零字节（坑 536）"; bad=$((bad + 1)); continue; }
  cur=$(hex12 "$f") || { say "  FATAL 盘内第 $nman 条取 sha12 失败 $f"; bad=$((bad + 1)); continue; }
  [ "$cur" = "${s:0:12}" ] || { say "  FATAL $f 与 $MAN199 不符（实测 $cur 期望 ${s:0:12}）"; bad=$((bad + 1)); }
done < "$MAN199"
[ "$bad" = 0 ] || die "起点盘逐字节复验 $bad 处不符（尺名=循环内 hex12 现算）⇒ 构建会在没被验过的树上出货（坑 636/652）"
[ "$nman" = "$NM9" ] || die "盘内实读 $nman 条 ≠ 计数尺 $NM9 条 ⇒ 有行没进循环（坑 648①）"
TRNOW=$(hex12 "$REPO/$SRC1"); F199=$(hex12 "$FACE199")
[ "$TRNOW" = "$SHA_TR" ] || die "$SRC1 现取 $TRNOW ≠ 锚 $SHA_TR ⇒ transport 件在 close199 之后又被动过（坑 651/662；若红先查 sweep199 是否还没回滚临时形）"
[ "$F199" = "$SHA199" ] || die "新面 199A 现取 $F199 ≠ 锚 $SHA199 ⇒ 面件在收盘之后又被动过（坑 651）"
say "  起点盘 ok：$nman 条（尺名=grep -c . 实测，非写死）逐字节吻合，⊇ tree198 $NM8 条且含 transport.cj=$TRNOW 199A=$F199（两枚锚现取现撞）"
# 把"刚验过、且马上要拿它出货"的这张盘另存一份（存在即跳过并印 sha，坑 674②）：收盘腿若在 art 之后重跑，
#   它面对的是终盘（文档已改），拿构建时盘对撞才能证明"漂的只有文本件、出货内容没动"（坑 676e）。
BM=$O/tree199.manifest.build
if [ -e "$BM" ]; then
  [ -s "$BM" ] || die "$BM 已存在却零字节（坑 536）"
  cmp -s "$BM" "$MAN199" && BMTAG="沿用（与现盘逐字节同）" || BMTAG="沿用（与终盘已分叉，见 close 的构建时盘对照尺）"
  say "  构建时盘已存在 $BM sha12=$(hex12 "$BM") ⇒ 不覆盖：$BMTAG"
else
  cp -p "$MAN199" "$BM" || die "构建时盘归档失败（$(ls -ld "$O" 2>&1)）"
  say "  构建时盘已固化 $BM sha12=$(hex12 "$BM")（尺=hex12，与 $MAN199 逐字节同：$(cmp -s "$BM" "$MAN199" && echo SAME || echo DIFF)）"
fi

say "== 2) 旧锚三通道现取（K4）+ 跨腿对撞 + 对照侧留档（已存在即验不覆盖，坑 528）=="
[ -s "$ART_PREV" ] || die "缺 $ART_PREV（坑 536）⇒ 上一批出货态没有原件可引（坑 587）"
# ---- 通道 A：§5 箭头行（枚数与 core/cli 新旧 sha12 全由这一行现取）----
NARR=$(grep -cE '^  漂移实测 nch=[0-9]+ ' "$ART_PREV")
[ "$NARR" = 1 ] || die "通道 A 命中 $NARR 行 ≠ 1（尺=grep -cE 两空格行首锚 + nch= 整词）于 $ART_PREV ⇒ 痕形变了或有两处读数，先怀疑尺（坑 653/648②）"
ALINE=$(grep -m1 -E '^  漂移实测 nch=[0-9]+ ' "$ART_PREV")
NCHOLD=$(printf '%s\n' "$ALINE" | sed -nE 's/^  漂移实测 nch=([0-9]+)( .*)?$/\1/p')
case "${NCHOLD:-x}" in ''|*[!0-9]*) die "通道 A 抽不出 nch 数值（抽取式与实印不同源，坑 646）：[$(cslice "$ALINE" 90)]";; esac
APAIRS=$(printf '%s\n' "${ALINE#*core }" | tr -c '0-9a-f\n' '\n' | grep -E '^[0-9a-f]{12}$')
NAP=$(printf '%s\n' "$APAIRS" | grep -c .)
[ "$NAP" = "$((NCHOLD * 2))" ] || die "通道 A 抽出 $NAP 枚 12 位 sha ≠ 行内自报 nch $NCHOLD × 2（尺=词元实计 vs 枚数字段）⇒ 该行枚数与串脱钩或混进了别的 12 位串（坑 648①）"
read -r AO_C AO_CNEW AO_S AO_SNEW <<<"$(printf '%s\n' "$APAIRS" | tr '\n' ' ')"   # 单 here-string + 换行压空格：read 只吃第一行，直接喂四行会漏三枚（坑 648②）
for v in AO_C AO_CNEW AO_S AO_SNEW; do t=${!v}; [ "${#t}" = 12 ] || die "通道 A 的 $v=[$t] 长度 ${#t} ≠ 12（尺=变量间接取长）（坑 646）"; done
[ "$AO_C" != "$AO_CNEW" ] || die "通道 A 里 core 的旧锚与新锚同值（都是 $AO_CNEW）⇒ 上一批那行说自己重建换了件，却没换（坑 561）"
[ "$AO_S" != "$AO_SNEW" ] || die "通道 A 里 cli 的旧锚与新锚同值（都是 $AO_SNEW）⇒ 同上（坑 561）"
declare -A O12 OFULL OBYTES
O12[harbor-core-linux-x86_64]=$AO_CNEW
O12[miaomeng-cli-linux-x86_64]=$AO_SNEW
# ---- 通道 B：唯一出处行的 64 位 sha（按件名取，不按位置，坑 654）----
NUB=$(grep -cE 'BUILDINFO/README 要抄的唯一出处：' "$ART_PREV")
[ "$NUB" = 1 ] || die "通道 B 命中 $NUB 行 ≠ 1（尺=grep -cE 整词锚）于 $ART_PREV（坑 648②）"
ULINE=$(grep -m1 -E 'BUILDINFO/README 要抄的唯一出处：' "$ART_PREV")
NBOLD=$(printf '%s\n' "$ULINE" | grep -oE '[0-9a-f]{64}' | grep -c .)
[ "$NBOLD" = "$NCHOLD" ] || die "通道 B 抽出 $NBOLD 枚 64 位 sha ≠ 通道 A 的 $NCHOLD 枚（尺=两条通道的枚数互撞）⇒ 有一枚没进文档出处行（坑 648①）"
pick64(){ printf '%s\n' "$ULINE" | sed -nE "s/.*$1 sha256 ([0-9a-f]{64}).*/\1/p"; }
B_C=$(pick64 harbor-core-linux-x86_64)
B_S=$(pick64 miaomeng-cli-linux-x86_64)
for v in B_C B_S; do t=${!v}; [ "${#t}" = 64 ] || die "通道 B 的 $v 长度 ${#t} ≠ 64（实测 [${t:0:16}]，尺=按名捕获组）⇒ 该件名在出处行里没有唯一落点（坑 638/646）"; done
[ "${B_C:0:12}" = "$AO_CNEW" ] || die "通道 A/B 不等：箭头行 core=$AO_CNEW vs 出处行前 12=${B_C:0:12}（尺=两条独立通道同名取值）⇒ 上一批的痕自己有两套值，本腿停（坑 561）"
[ "${B_S:0:12}" = "$AO_SNEW" ] || die "通道 A/B 不等：箭头行 cli=$AO_SNEW vs 出处行前 12=${B_S:0:12}（尺同上）"
OFULL[harbor-core-linux-x86_64]=$B_C
OFULL[miaomeng-cli-linux-x86_64]=$B_S
# ---- 通道 C：包体账行的字节锚（同壳回传；$(…) 会把函数送进子壳，函数里的 die 只杀子壳、
#      FATAL 文本反被当成取值吸进变量 ⇒ 痕坏了腿照样绿，坑 703）----
art_bytes(){ local nm=$1 l oo dd dl
  [ "$(grep -cE "^  ${nm} 旧=[0-9]+ 新=[0-9]+ Δ=-?[0-9]+$" "$ART_PREV")" = 1 ] \
    || die "通道 C 的 $nm 命中 $(grep -cE "^  ${nm} 旧=[0-9]+ 新=[0-9]+ Δ=-?[0-9]+$" "$ART_PREV") 行 ≠ 1（尺=grep -cE 两空格行首 + 整行锚定）于 $ART_PREV（坑 648②）"
  l=$(grep -m1 -E "^  ${nm} 旧=[0-9]+ 新=[0-9]+ Δ=-?[0-9]+$" "$ART_PREV")
  oo=$(printf '%s\n' "$l" | sed -nE 's/^  [^ ]+ 旧=([0-9]+) 新=([0-9]+) Δ=(-?[0-9]+)$/\1/p')
  dd=$(printf '%s\n' "$l" | sed -nE 's/^  [^ ]+ 旧=([0-9]+) 新=([0-9]+) Δ=(-?[0-9]+)$/\2/p')
  dl=$(printf '%s\n' "$l" | sed -nE 's/^  [^ ]+ 旧=([0-9]+) 新=([0-9]+) Δ=(-?[0-9]+)$/\3/p')
  [ "$((dd - oo))" = "$dl" ] || die "$nm 痕内 Δ 自相矛盾：新 $dd − 旧 $oo = $((dd - oo)) 而行里写 Δ=$dl（尺=整行锚定抽三数再算）⇒ 这条痕不可信（坑 561/648②）"
  AB_NEW=$dd; AB_OLD=$oo; AB_DL=$dl
}
NCBYTE=0
art_bytes harbor-core-linux-x86_64; OBYTES[harbor-core-linux-x86_64]=$AB_NEW; NCBYTE=$((NCBYTE + 1))
art_bytes miaomeng-cli-linux-x86_64; OBYTES[miaomeng-cli-linux-x86_64]=$AB_NEW; NCBYTE=$((NCBYTE + 1))
[ "$NCBYTE" = "$NCHOLD" ] || die "通道 C 实读 $NCBYTE 行 ≠ 通道 A 的 $NCHOLD 枚（尺=两条通道的枚数互撞）⇒ 有一枚没进包体账（坑 648①）"
# ---- 起点常量对撞（三枚常量与 close199 §0 同名同值；痕与常量不等就是两套账，坑 651）----
[ "$AO_CNEW" = "$ARTSHA_PRE" ] || die "通道 A 的 core 起点锚 $AO_CNEW ≠ 本腿常量 ARTSHA_PRE=$ARTSHA_PRE（尺=痕现取 vs 常量）⇒ 常量过期或痕换批，先对齐再跑（坑 651）"
[ "$AO_SNEW" = "$ARTCLI_PRE" ] || die "通道 A 的 cli 起点锚 $AO_SNEW ≠ 常量 ARTCLI_PRE=$ARTCLI_PRE（尺同上）"
# ---- wrapper 一枚：锚源默认与 ART_PREV 同文件（批 195 的 art198 已自印锚行；仍可 ART_WRAPLOG= 另指）----
[ -s "$ART_WRAPLOG" ] || die "缺 wrapper 锚源 $ART_WRAPLOG（批 195 腿已自印 wrapper 锚撞平行 ⇒ 默认不再外指 art196；可用 ART_WRAPLOG= 换源，坑 651）"
NWR=$(grep -cE '^  wrapper 锚撞平：[0-9a-f]{12} 字节[= ]*[0-9]+ == 现盘[= ]*[0-9]+' "$ART_WRAPLOG")
[ "$NWR" = 1 ] || die "wrapper 锚行命中 $NWR ≠ 1（尺=grep -cE 行首 + 值形整行锚定）于 $ART_WRAPLOG ⇒ 锚没落点（坑 638/648②）"
WLINE=$(grep -m1 -E '^  wrapper 锚撞平：' "$ART_WRAPLOG")
W12=$(printf '%s\n' "$WLINE" | sed -nE 's/^  wrapper 锚撞平：([0-9a-f]{12}).*/\1/p')
WB0=$(printf '%s\n' "$WLINE" | sed -nE 's/^  wrapper 锚撞平：[0-9a-f]{12} 字节[= ]*([0-9]+) == 现盘[= ]*([0-9]+).*/\1/p')
WB1=$(printf '%s\n' "$WLINE" | sed -nE 's/^  wrapper 锚撞平：[0-9a-f]{12} 字节[= ]*([0-9]+) == 现盘[= ]*([0-9]+).*/\2/p')
chkhex W12 "$W12"
[ "$WB0" = "$WB1" ] || die "wrapper 痕自相矛盾：锚记字节 $WB0 而行内「== 现盘」侧写 $WB1（尺=同一行两处抽值）⇒ 上一批这条痕本身就假（坑 561）"
[ "$W12" = "$ARTWRAP_PRE" ] || die "wrapper 锚 $W12 ≠ 常量 ARTWRAP_PRE=$ARTWRAP_PRE（尺=痕现取 vs 常量）⇒ 起点 wrapper 有两套账（坑 651）"
# ---- 跨腿对撞：close199.log 的工件起点账行必须与本腿 §2 现取逐字同值（两侧独立出处，坑 668 反向用法）----
[ -s "$CLOSELOG199" ] || die "缺 $CLOSELOG199（坑 536）⇒ 跨腿对撞没有对照侧（本腿排在 close199(pre) 之后，坑 649）"
NCL=$(grep -cE '^  工件起点账（尺=' "$CLOSELOG199")
[ "$NCL" = 1 ] || die "close199 的工件起点账行命中 $NCL ≠ 1（尺=grep -cE 两空格行首 + 全角括号锚）于 $CLOSELOG199 ⇒ 那条腿没跑或印了多轮（坑 648②/649）"
CLLINE=$(grep -m1 -E '^  工件起点账（尺=' "$CLOSELOG199")
read -r CL_C CL_S CL_W <<<"$(printf '%s\n' "$CLLINE" | sed -nE 's/.*起点 core=([0-9a-f]{12}) cli=([0-9a-f]{12}) wrapper=([0-9a-f]{12}).*/\1 \2 \3/p' | tr '\n' ' ')"
for v in CL_C CL_S CL_W; do t=${!v}; [ "${#t}" = 12 ] || die "从 close199 痕里抽出的 $v=[$t] 长度 ${#t} ≠ 12（实测 [$(cslice "$CLLINE" 90)]，尺=整行锚定三枚捕获组）⇒ 那条腿的判定痕文案漂了（坑 653/646）"; done
[ "$CL_C" = "$AO_CNEW" ] && [ "$CL_S" = "$AO_SNEW" ] && [ "$CL_W" = "$W12" ] \
  || die "跨腿不等：close199 印 [$CL_C $CL_S $CL_W] vs 本腿现取 [$AO_CNEW $AO_SNEW $W12] ⇒ 两条腿量的不是同一份痕（坑 668/651）"
# ---- 对照侧留档（只能验不能换：一旦拿本批新件覆盖，Δ 就恒 0，§5 的 K1 会被自己喂绿）----
mkdir -p "$PRE" || die "建 $PRE 失败（$(ls -ld "$PRE" 2>&1)）"
declare -A PREST
for f in harbor-core-linux-x86_64 miaomeng-cli-linux-x86_64; do
  if [ -e "$PRE/$f" ]; then
    [ -s "$PRE/$f" ] || die "$PRE/$f 零字节 ⇒ 包体账对照侧坏了（坑 536），本腿不许在坏对照上算 Δ"
    p12=$(hex12 "$PRE/$f") || die "$PRE/$f 取 sha12 失败（尺=sha256sum|cut -c1-12）"
    [ "$p12" = "${O12[$f]}" ] || die "$PRE/$f sha12=$p12 ≠ 批 195 痕 ${O12[$f]} ⇒ 对照侧被上一轮填错（装的是本批新件）；先归因再来（坑 528/649）"
    PREST[$f]=沿用已验
  else
    [ -s "$ART/$f" ] || die "缺旧件 $ART/$f（坑 536）"
    cur12=$(hex12 "$ART/$f") || die "$f 现盘取 sha12 失败（尺=sha256sum|cut -c1-12）"
    [ "$cur12" = "${O12[$f]}" ] || die "$f 现盘 sha12=$cur12 ≠ 批 195 痕 ${O12[$f]} ⇒ 盘上工件在 close199 之后被换过（坑 649 顺序耦合）"
    cp -p "$ART/$f" "$PRE/$f" && PREST[$f]=新建留档
  fi
done
PRESTR=$(for f in harbor-core-linux-x86_64 miaomeng-cli-linux-x86_64; do printf '%s=%s ' "$(basename "$f" | cut -c1-4)" "${PREST[$f]}"; done)
say "  旧锚三通道同值（尺=A 箭头行 $ART_PREV nch=$NCHOLD 枚／B 同名 64 位 sha 前 12 撞平 A（$NBOLD 枚）／C 包体账新字节逐枚（$NCBYTE 行）＋常量 ARTSHA_PRE/ARTCLI_PRE；wrapper 取 $ART_WRAPLOG 锚 $W12/$WB0 B；跨腿另撞 $CLOSELOG199）：core=${O12[harbor-core-linux-x86_64]}/${OBYTES[harbor-core-linux-x86_64]} cli=${O12[miaomeng-cli-linux-x86_64]}/${OBYTES[miaomeng-cli-linux-x86_64]}"
say "  对照侧 $PRE（= 批 195 出货态）｜两枚形态 ${PRESTR% }（尺=逐枚 [ -e ] 分支，沿用侧必须撞痕等值）"

say "== 3) 重建三工程（坑 469 只认 cjpm build success 恰 1；坑 541 输出目录须 zen 可写）=="
rm -rf "$BUILD"
run "mkdir -p $BUILD && test -w $BUILD" || die "$BUILD 没能建成 zen 可写（$(ls -ld "$BUILD" 2>&1)）⇒ 落盘必失败（坑 541）"
COREOUT=$(readlink -f "$BUILD")
case "$COREOUT" in
  */MihomoHarbor/build-linux*) die "输出目录解析到在线 build-linux（实测 $COREOUT）⇒ 撞红线①，立刻停";;
esac
build_one(){ # build_one <工程目录> <日志名>
  local n
  n=$(run "cd $1 && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' > $O/art199-$2.log; grep -c 'cjpm build success' $O/art199-$2.log")
  [ "$n" = 1 ] || { grep -E 'error|ERROR|Killed|No space' "$O/art199-$2.log" | tail -6 | sed 's/^/    /' | tee -a "$LOG"
    die "构建 $1 的 success 标记实测 $n ≠ 1（尺名=grep -c cjpm build success，坑 469）⇒ 不看日志尾巴就出货是假绿"; }
  say "  built $(basename "$1") $(date +%T)"
}
build_one "$REPO" core || exit 1
build_one "$MM/mihomo-cli" cli || exit 1
run "sh /home/zen/MihomoHarbor/app/tools/linux-host/build-core-cj.sh $BUILD > $O/art199-harbor.log 2>&1" \
  || { if grep -q 'cjpm build success' "$O/art199-harbor.log" && [ ! -s "$BUILD/harbor-core" ]; then
         grep -aE 'Permission denied|cp:|cannot create' "$O/art199-harbor.log" | tail -3 | sed 's/^/    /' | tee -a "$LOG"
         die "harbor-core 编译已过但 $BUILD/harbor-core 没落地 ⇒ 落盘/权限问题，不是构建问题（坑 593）"
       else
         tail -12 "$O/art199-harbor.log" | sed 's/^/    /' | tee -a "$LOG"
         die "harbor-core 构建失败（全文 $O/art199-harbor.log，坑 469）"
       fi; }
[ "$(grep -c 'cjpm build success' "$O/art199-harbor.log")" = 1 ] || die "harbor-core 的 success 标记实测 $(grep -c 'cjpm build success' "$O/art199-harbor.log") ≠ 1（尺名=grep -c，坑 469）"
[ -s "$BUILD/harbor-core" ] || die "$BUILD/harbor-core 不存在或零字节（坑 536）"
CLIBIN=$(ls -1 "$MM/mihomo-cli/target/release/bin/" 2>/dev/null | grep -vE '\.(cjo|o|a)$' | head -1)
[ -n "${CLIBIN:-}" ] && [ -s "$MM/mihomo-cli/target/release/bin/$CLIBIN" ] \
  || die "mihomo-cli 产物缺失/零字节（坑 536）：$(ls "$MM/mihomo-cli/target/release/bin" 2>&1)；只认 ELF，不硬编码名（bin 里有同名 .cjo）"
say "  built harbor-core $(date +%T) → $BUILD/harbor-core；cli 产物名 $CLIBIN（不硬编码）"

say "== 4) 落 beta1（mtime 必须晚于本腿起表，这是'真重建'唯一不靠 sha 的证据）=="
cp -f "$BUILD/harbor-core" "$ART/harbor-core-linux-x86_64"
cp -f "$MM/mihomo-cli/target/release/bin/$CLIBIN" "$ART/miaomeng-cli-linux-x86_64"
chmod 755 "$ART/harbor-core-linux-x86_64" "$ART/miaomeng-cli-linux-x86_64"
for f in harbor-core-linux-x86_64 miaomeng-cli-linux-x86_64; do
  [ -s "$ART/$f" ] || die "$f 落盘后零字节（坑 536）⇒ 拷错了产物（坑 593）"
  head -c 4 "$ART/$f" | grep -q 'ELF' || die "$f 前 4 字节不是 ELF（实测 [$(head -c 4 "$ART/$f" | tr -d '\0')]）⇒ 拷错了产物"
  mt=$(stat -c %Y "$ART/$f")
  [ "$mt" -ge "$T0" ] || die "$f 的 mtime（$mt）早于本腿起表（$T0）⇒ 落盘没实际发生，后面的 sha 全是旧的（K1 的牙）"
done
VER=$(run "\"$ART/miaomeng-cli-linux-x86_64\" -v 2>&1 | head -1")
case "$VER" in
  "Mihomo Meta "*) : ;;
  *) die "版本串读数异常：[$VER]（须以 Mihomo Meta 空格开头；旗标是 -v 不是 --version，坑 591）";;
esac
say "  版本串命中：$VER"

say "== 5) 漂移方向（K1：本批动了 transport 逻辑 ⇒ 零漂即 FATAL，单侧漂离须点名归因；wrapper 另钉零漂）=="
CORESHA=$(sha256sum "$ART/harbor-core-linux-x86_64" | cut -d' ' -f1)
CLISHA=$(sha256sum "$ART/miaomeng-cli-linux-x86_64" | cut -d' ' -f1)
nch=0; NCOMP=0; drift_txt=""
NCOMP=$((NCOMP + 1))
[ "${CORESHA:0:12}" = "${O12[harbor-core-linux-x86_64]}" ] || { nch=$((nch + 1)); drift_txt="${drift_txt}core ${O12[harbor-core-linux-x86_64]}→${CORESHA:0:12} "; }
NCOMP=$((NCOMP + 1))
[ "${CLISHA:0:12}" = "${O12[miaomeng-cli-linux-x86_64]}" ] || { nch=$((nch + 1)); drift_txt="${drift_txt}cli ${O12[miaomeng-cli-linux-x86_64]}→${CLISHA:0:12} "; }
[ "$nch" -gt 0 ] || die "两枚工件 sha 与批 195 完全同（nch=0 现计）而本批 src 动了 transport 判定逻辑 ⇒ 构建没吃到改动（输出目录/缓存/落点之一错了），K1 硬闸（坑 528 之外的正面证据）"
[ "$nch" = "$NCOMP" ] || say "  注意：单侧漂离（$drift_txt）⇒ 另一侧没吃到本批改动，收盘文档必须单独归因（批 189 的 TODO-M2 同族），本腿不拦截但点名"
# wrapper 零漂（K1 腿）：本腿没重建 miaomeng-cli 壳件 ⇒ 现盘必须逐字撞平起点锚与痕内字节。
WRAP=$(hex12 "$ART/miaomeng-cli") || die "wrapper 现盘 sha12 取形失败（尺=sha256sum|cut -c1-12）"
WB_NOW=$(stat -c%s "$ART/miaomeng-cli")
[ "$WRAP" = "$W12" ] || die "wrapper 现盘 sha12=$WRAP ≠ 起点锚 $W12 ⇒ 本腿没换壳件却见漂（构建副作用或人为替换），必须单独归因（坑 528/649）"
[ "$WB_NOW" = "$WB0" ] || die "wrapper 现盘字节 $WB_NOW ≠ 痕内字节 $WB0（尺=stat -c%s vs $ART_WRAPLOG 锚行）⇒ sha 同而字节不同是自相矛盾，先查尺（坑 646）"
say "  漂移实测 nch=$nch / 比锚 $NCOMP 枚（尺名=§5 逐枚前 12 位比对）：$drift_txt"
say "  wrapper 锚撞平：$WRAP 字节 $WB0 == 现盘 $WB_NOW（尺名=hex12 vs $ART_WRAPLOG 锚行；本批不重建壳件 ⇒ 零漂硬闸）"

say "== 6) SHA256SUMS 只换变更件行，余行保留（红线②；行数差 == 2 × 重建枚数）=="
# 重跑分支：$O/SHA256SUMS.before199 是上一轮 cp 的**真改前态**，无条件再 cp 会把已更新的 SUMS 当改前 ⇒
#   §6 尾行 `行数差 d == 2×nch` 会算出 d=0 而红（红因在尺，坑 649 顺序耦合的另一面）。
if [ -e "$O/SHA256SUMS.before199" ]; then
  [ -s "$O/SHA256SUMS.before199" ] || die "$O/SHA256SUMS.before199 零字节 ⇒ 改前基线坏了（坑 536）"
  OB_C=$(awk -v F=harbor-core-linux-x86_64 '$2==F{print substr($1,1,12)}' "$O/SHA256SUMS.before199")
  [ "$OB_C" = "${O12[harbor-core-linux-x86_64]}" ] \
    || die "改前 SUMS 里 core 记的是 ${OB_C:-空} ≠ 批 195 痕 ${O12[harbor-core-linux-x86_64]} ⇒ 这份归档是重跑期污染的，删掉它才允许重算（坑 528/667）"
  SUMSPRE=沿用已验
else
  cp -p "$ART/SHA256SUMS" "$O/SHA256SUMS.before199" || die "归档改前 SUMS 失败（$(ls -ld "$O" 2>&1)）"
  SUMSPRE=新建留档
fi
ln_before=$(wc -l < "$O/SHA256SUMS.before199")
for f in harbor-core-linux-x86_64 miaomeng-cli-linux-x86_64; do
  s=$(sha256sum "$ART/$f" | cut -d' ' -f1)
  # OFS 必须显式两个空格：awk 重建 $0 默认单空格会把 "hash␣␣name" 挤成 "hash␣name"（art192.sh:203 同款）
  awk -v tgt="$f" -v s="$s" -v OFS="  " '$2==tgt{$1=s}1' "$ART/SHA256SUMS" > "$ART/SHA256SUMS.new" \
    && mv "$ART/SHA256SUMS.new" "$ART/SHA256SUMS"
done
(cd "$ART" && sha256sum -c SHA256SUMS > "$O/artcheck199.log" 2>&1) \
  || die "SHA256SUMS 整份校验不过（见 $O/artcheck199.log，实测 tail：$(tail -2 "$O/artcheck199.log" | tr '\n' ' ')）⇒ 包体账作废（红线②）"
ln_after=$(wc -l < "$ART/SHA256SUMS")
[ "$ln_after" = "$ln_before" ] || die "SUMS 行数 $ln_before → $ln_after ⇒ awk 误伤余行（红线②）"
oksums=$(grep -c ': OK$' "$O/artcheck199.log")
[ "$oksums" = "$ln_after" ] || die "校验 OK 行 $oksums ≠ 清单行数 $ln_after（尺名=grep -c 整行锚 : OK / wc -l）⇒ 有行没被校验到（坑 648②）"
d=$(diff "$O/SHA256SUMS.before199" "$ART/SHA256SUMS" | grep -c '^[<>]')
[ "$d" = $((2 * nch)) ] || die "SUMS 实变 $d 行 ≠ 2×变更件数 $((2 * nch))（nch 现计）⇒ 有行被误伤，或 sha 与 SUMS 不联动的假重算（坑 648①）"
for f in harbor-core-linux-x86_64 miaomeng-cli-linux-x86_64; do
  got=$(awk -v F="$f" '$2==F{print $1}' "$ART/SHA256SUMS")
  real=$(sha256sum "$ART/$f" | cut -d' ' -f1)
  [ "$got" = "$real" ] || die "$f SUMS 记录与盘上实算不符（记录 ${got:0:12} vs 实算 ${real:0:12}）⇒ 刚写的行也没对上"
  [ "$(awk -v F="$f" '$2==F' "$ART/SHA256SUMS" | wc -l)" = 1 ] || die "$f 在 SUMS 里命中多行（尺名=awk \$2 精确匹配）⇒ 清单有重复条目（坑 648②）"
done
say "  SUMS ok：$oksums:$ln_after（改前=$SUMSPRE，前后行数 $ln_before==$ln_after，行数差 $d==2*$nch）"

say "== 7) 包体账（#25：本批动代码 ⇒ Δ 允许非零，但必须与 stat 实差逐枚等值）=="
secdelta(){ local a b
  a=$(size -A "$1" 2>/dev/null | awk -v s="$3" '$1==s{print $2; exit}')
  b=$(size -A "$2" 2>/dev/null | awk -v s="$3" '$1==s{print $2; exit}')
  [ -n "$a" ] && [ -n "$b" ] || { echo "NA NA NA"; return; }
  echo "$a $b $((b - a))"; }
read -r A1 B1 D1 <<<"$(secdelta "$PRE/harbor-core-linux-x86_64" "$ART/harbor-core-linux-x86_64" .text)"
read -r A2 B2 D2 <<<"$(secdelta "$PRE/harbor-core-linux-x86_64" "$ART/harbor-core-linux-x86_64" .cjmetadata)"
read -r A3 B3 D3 <<<"$(secdelta "$PRE/miaomeng-cli-linux-x86_64" "$ART/miaomeng-cli-linux-x86_64" .text)"
for dv in "$D1" "$D2" "$D3"; do
  [ "$dv" = NA ] && die "段差读数出现 NA ⇒ size -A 输出形变了或该段不在前 40 行，包体账没法记（票 24 F11 同尺）"
done
DELTA_C=$(( $(stat -c%s "$ART/harbor-core-linux-x86_64") - $(stat -c%s "$PRE/harbor-core-linux-x86_64") ))
DELTA_L=$(( $(stat -c%s "$ART/miaomeng-cli-linux-x86_64") - $(stat -c%s "$PRE/miaomeng-cli-linux-x86_64") ))
for f in harbor-core-linux-x86_64 miaomeng-cli-linux-x86_64; do
  echo "  $f 旧=$(stat -c%s "$PRE/$f") 新=$(stat -c%s "$ART/$f") Δ=$(( $(stat -c%s "$ART/$f") - $(stat -c%s "$PRE/$f") ))" | tee -a "$LOG"
  size -A "$ART/$f" 2>/dev/null | head -40 > "$O/size.new199.$f.txt"
  size -A "$PRE/$f" 2>/dev/null | head -40 > "$O/size.old199.$f.txt"
  join -j1 <(awk 'NR>2&&NF{print $1"\t"$2}' "$O/size.old199.$f.txt" | LC_ALL=C sort) \
           <(awk 'NR>2&&NF{print $1"\t"$2}' "$O/size.new199.$f.txt" | LC_ALL=C sort) \
    | awk '{d=$3-$2; if(d!=0) printf "    %-20s %+d\n",$1,d}' | sort -k2 -rn | head -6 | tee -a "$LOG"
done
NOTE="批 196 重建腿（工单号由 close199 判定痕现取，此处不写死，坑 648①）：src 动 $NSRC 件 = $SRC1 +$ADD1/-$DEL1（净额 +$NNET）；新面 199A（$(basename "$FACE199")）的条数、红集合逐臂出处在 close199 判定痕与 records（同样不写死）；工件 nch=$nch 现计（$drift_txt）；段差实测 core .text $D1 / .cjmetadata $D2、cli .text $D3"
# 批号必须**本批现取**，不能沿用链件的出身号（坑 651 的"换批复用链件"形）：台账上历史批号行真实存在，
#   原样跑会先把上一批的行摘掉、再用本批字节数按老批号写回去。
BATCH=${ART199_BATCH:-196}
# #199：期望枚数由「工具实际会写几行」现取（record 逐件 os.path.exists 才 append），不再写死 2（坑 648①）。
NART=$(python3 -c 'import sys,os;sys.path.insert(0,sys.argv[1]);import sizeledger as S;print(sum(1 for n in S.ARTIFACTS.values() if os.path.exists(os.path.join(sys.argv[2],n))))' "$(dirname "$LEDGER_TOOL")" "$ART") \
  || die "现取工件枚数失败（尺=sizeledger.ARTIFACTS 逐件 os.path.exists，dir=$ART）"
[ "${NART:-0}" -gt 0 ] || die "现取工件枚数 $NART ⇒ $ART 下没有 sizeledger.ARTIFACTS 认得的件名，record 会写空表（先查 $ART 是否指错）"
say "  台账口径：本批批号 $BATCH（尺=ART199_BATCH 默认现取）、record 应写 $NART 行（尺=sizeledger.ARTIFACTS ∩ $ART 存在件）"
PRE_B=$(awk -F, -v b="$BATCH" '$2==b' "$LEDGER" | wc -l)
if [ "$PRE_B" != 0 ]; then
  # record 只 append 不幂等（坑 667）⇒ 重跑必须先摘上一轮的行。摘的动作本身要可审：
  #   整份备份（存在即拒，不许覆盖上一份）+ 摘后"留下的行逐条与摘前同序等值" + 摘掉的行必须全是本批。
  BK=$O/SIZES.csv.b${BATCH}r
  [ -e "$BK" ] && die "$BK 已存在 ⇒ 备份侧不许二次覆盖（坑 528）；确要再来一轮先把它改名留轮次"
  cp -p "$LEDGER" "$BK" || die "台账备份失败"
  python3 - "$LEDGER" "$BK" "$BATCH" "$NART" <<'PYL'
import csv, sys, hashlib
led, bak, batch, want = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4])
raw = open(led, encoding='utf-8').read()
lines = raw.split('\n')
keep, cut = [], []
for i, ln in enumerate(lines):
    if not ln.strip() or ln.lstrip().startswith('#'):
        keep.append(ln); continue
    try:
        f = next(csv.reader([ln]))
    except Exception as e:
        raise SystemExit(f"FATAL 台账第 {i+1} 行解析失败：{e}")
    (cut if len(f) > 1 and f[1] == batch else keep).append(ln)
if len(cut) != want:
    raise SystemExit(f"FATAL 摘到的批 {batch} 行实测 {len(cut)} 条 ≠ 现取的 record 枚数 {want}（尺=sizeledger.ARTIFACTS ∩ 落盘件）⇒ 台账形状变了，先人工看（坑 653）")
open(led, 'w', encoding='utf-8').write('\n'.join(keep))
new = open(led, encoding='utf-8').read().split('\n')
if [l for l in new if l.strip() and not l.lstrip().startswith('#')] != [l for l in keep if l.strip() and not l.lstrip().startswith('#')]:
    raise SystemExit("FATAL 摘行后留下的内容与预期不逐条等值 ⇒ 写坏了台账（坑 667）")
if sum(1 for l in new if batch == (next(csv.reader([l]))[1] if l.strip() and not l.lstrip().startswith('#') and len(next(csv.reader([l])) )>1 else '')):
    raise SystemExit(f"FATAL 摘后仍残留批 {batch} 行 ⇒ 摘不干净，record 会变成 {want*2} 行（坑 648①）")
print(f"    摘行 ok：摘 {len(cut)} 条（备份 {bak}），留下的行逐条等值；台账 sha12 备份 {hashlib.sha256(open(bak,'rb').read()).hexdigest()[:12]} → 现 {hashlib.sha256(open(led,'rb').read()).hexdigest()[:12]}")
PYL
  [ $? = 0 ] || die "台账摘行失败 ⇒ 不许在带旧行的台账上再 record（坑 667）"
fi
CHK_B=$(awk -F, -v b="$BATCH" '$2==b' "$LEDGER" | wc -l)
[ "$CHK_B" = 0 ] || die "摘行之后批 $BATCH 行实测 $CHK_B 条 ≠ 0 ⇒ record 前置零命中这条闸没闭上（坑 667）"
say "  台账前置：摘除上一轮 $PRE_B 条并复核现取 0 条命中（尺名=awk -F, 第 2 列 + 批号 $BATCH，重跑腿专用；首轮 $PRE_B=0 时该腿空转是预期）"
g0=$(grep -vc '^#' "$LEDGER"); w0=$(wc -l < "$LEDGER")
python3 "$LEDGER_TOOL" record --batch "$BATCH" --dir "$ART" --note "$NOTE" --strict \
  || die "sizeledger record --batch $BATCH 失败（rc=$?）⇒ 包体账锚点没落地（#25），不许收盘"
POST_B=$(awk -F, -v b="$BATCH" '$2==b' "$LEDGER" | wc -l)
[ "$POST_B" = "$NART" ] || die "record 之后批 $BATCH 行实测 $POST_B 条 ≠ 现取枚数 $NART（尺名=同上前置闸）⇒ 追加形状与落盘工件不符（坑 648①/667）"
g1=$(grep -vc '^#' "$LEDGER"); w1=$(wc -l < "$LEDGER")
[ "$g1" = $(( g0 + NART )) ] || die "台账非注释行 $g0 → $g1（尺名=grep -vc 井号首列，含表头；应 +$NART）⇒ 工具没按预期追加"
[ "$w1" = $(( w0 + NART )) ] || die "台账总行数 $w0 → $w1（尺名=wc -l 含 # 头；应 +$NART）⇒ record 顺手重排了头部"
lv(){ awk -F, -v B="$1" -v A="$2" '$2==B && $3==A{b=$4; d=$5} END{print b"_"d}' "$LEDGER"; }
ROW_B_CORE=$(lv "$BATCH" core); ROW_B_CLI=$(lv "$BATCH" cli)
[ "${ROW_B_CORE%_*}" = "$(stat -c%s "$ART/harbor-core-linux-x86_64")" ] && [ "${ROW_B_CORE#*_}" = "$DELTA_C" ] \
  || die "批 $BATCH core 行反读不符：bytes[${ROW_B_CORE%_*}] Δ[${ROW_B_CORE#*_}] 期望 [$(stat -c%s "$ART/harbor-core-linux-x86_64")/$DELTA_C]（尺名=awk -F, 第 4/5 列 vs stat -c%s）"
[ "${ROW_B_CLI%_*}" = "$(stat -c%s "$ART/miaomeng-cli-linux-x86_64")" ] && [ "${ROW_B_CLI#*_}" = "$DELTA_L" ] \
  || die "批 $BATCH cli 行反读不符：bytes[${ROW_B_CLI%_*}] Δ[${ROW_B_CLI#*_}] 期望 [$(stat -c%s "$ART/miaomeng-cli-linux-x86_64")/$DELTA_L]（尺名=同上）"
say "  台账 ok：$g0 → $g1 含表头非注释行（$w0 → $w1 总行）；Δ 与 stat 实差逐枚等值 core=$DELTA_C cli=$DELTA_L（尺名随文，三把尺互差表头/# 头，不许混引，坑 655）"
python3 "$LEDGER_TOOL" chain > "$O/art199.chain.log" 2>&1
crc=$?
sed 's/^/    /' "$O/art199.chain.log" | tee -a "$LOG"
[ "$crc" = 0 ] || die "sizeledger chain 退出码 $crc（实测 tail：$(tail -2 "$O/art199.chain.log" | tr '\n' ' ')）⇒ 台账有漏记（RED），先补批再谈出货（坑 625）"
grep -q '^链核结论：无漏记（RED 0 条）$' "$O/art199.chain.log" \
  || die "链核输出里没有『链核结论：无漏记（RED 0 条）』整行（实测末行 [$(tail -1 "$O/art199.chain.log")]）⇒ 工具文案漂了，本腿判据失锚（坑 653：先怀疑尺）"
LIST_PAT='未重建工件而台账无行（合法，但建议补 Δ=0 锚点）：|需锚点（该批工件未变却没有零变化行'
nl=$(grep -cE "$LIST_PAT" "$O/art199.chain.log")
[ "$nl" = 2 ] || die "链核缺锚清单行实测 $nl 行 ≠ 2（尺名=grep -cE 两条行首段锚，坑 648②）⇒ 工具文案变了，$BATCH 的探测会静默恒真（坑 638/653）"
gapc=$(grep -E "$LIST_PAT" "$O/art199.chain.log" | grep -oE "(^|[^0-9])$BATCH([^0-9]|\$)" | wc -l)
[ "$gapc" = 0 ] || die "record 之后链核仍把批 $BATCH 列进缺锚清单（实测 $BATCH 词元 $gapc 处，尺名=清单行内独立词元计数）⇒ 锚点行没被链核认账（坑 625）"
REDN=$(grep -oE 'RED [0-9]+ 条' "$O/art199.chain.log" | tail -1 | grep -oE '[0-9]+' | head -1)
chknum REDN "$REDN"
say "  链核 ok：RED $REDN 条｜清单行 $nl 条在盘｜批 $BATCH 已退出清单（实测 $gapc）"

say "== 8) 台架回灌（K7：清单由 close199.sh 的 PAIRS 数组现取，与本腿 SYNC 逐名对撞）=="
SYNC=${ART199_SYNC:-"order191.sh teeth199a.sh step199.sh rebase199.sh close199.sh art199.sh vshape199.py sweep199.sh sweep199b.sh copycheck.py jlint.py jlintself.sh jlintchain.sh"}
# 两份清单分叉就是覆盖账的洞（坑 666）：close199 §4 拿 PAIRS 对拍、本腿拿 SYNC 回灌，
#   若 SYNC 少一件 ⇒ 那件改了没回灌也照样绿。因此把 PAIRS 从 close199.sh 里**现取**再逐名互撞。
#   本批是 **13 件而非批 195 的 12 件**，两个方向不同的理由：
#     少两件——vec198.py / gen198face.py 是 #205 的跨实现签名向量与其面生成器，而 199A 的输入是
#       手写的任意字节序列（无外部权威向量、无编面步骤）⇒ 两件在批 196 结构上不存在，照抄会让
#       下面的 [ -f ] 逐件闸当场 FATAL（坑 638：清单与实有脱节要说出来，不许静默跳件）。
#     多三件——jlint.py / jlintself.sh / jlintchain.sh 是 #214 的判定行尺，close199 的守卫③（尺 A）
#       与开局腿 jlintchain（尺 A＋尺 B）都在吃它们；不回灌就是「跑的是台架私有件、入仓的是另一份」。
#   sweep199b.sh 保留：S3 尺臂的注入器在扫测里没搬成（详见工单 §4），名单须来自重扫。
#   若 close199 的 PAIRS 与默认不同，运行时 comm 会点名，届时以 close199 为准对齐。
CLOSESH=${CLOSESH:-$G/close199.sh}
[ -s "$CLOSESH" ] || die "缺 $CLOSESH（尺=-s）⇒ PAIRS 现取这条对照侧断了（坑 536）"
CPAIRS=$(python3 -c 'import re,sys
s=open(sys.argv[1],encoding="utf-8").read()
m=re.search(r"^PAIRS=\((.*?)\)", s, re.S|re.M)
if not m: raise SystemExit("NOPAIRS")
print(" ".join(re.findall(r"[A-Za-z0-9_]+\.(?:sh|py)", m.group(1))))' "$CLOSESH") || die "从 $CLOSESH 现取 PAIRS 失败（尺=python 配对 PAIRS=(…) 段 + 词元抽取）⇒ 数组形变了（坑 653）"
[ -n "${CPAIRS:-}" ] || die "现取 PAIRS 为空（实测 [$(cslice "$CPAIRS" 60)]）⇒ 抽取式没落点，本腿不许退化成只信 SYNC（坑 638）"
CSN=0; for w in $CPAIRS; do CSN=$((CSN + 1)); done
SSN=0; for w in $SYNC; do SSN=$((SSN + 1)); done
DIFFP=$(comm -3 <(printf '%s\n' $CPAIRS | LC_ALL=C sort) <(printf '%s\n' $SYNC | LC_ALL=C sort) | grep -c .)
[ "$DIFFP" = 0 ] || die "本腿 SYNC 与 close199 的 PAIRS 不同名（尺=comm -3 两清单，差集实测 $DIFFP 项：$(comm -3 <(printf '%s\n' $CPAIRS | LC_ALL=C sort) <(printf '%s\n' $SYNC | LC_ALL=C sort) | tr '\n' ' ')）⇒ 两份清单分叉，回灌会漏件（坑 666/660）"
[ "$CSN" = "$SSN" ] || die "PAIRS 实测 $CSN 件 ≠ SYNC 实测 $SSN 件（尺=两份清单各自词元计数）⇒ 上面 comm 已过而枚数不等，说明有重名（坑 648①）"
nsn=0; ncmp=0
for f in $SYNC; do
  [ -f "$GG/$f" ] || die "仓内链件 $GG/$f 不在盘（尺名=逐件 [ -f]）⇒ 回灌清单与实际脱节（坑 638）"
  cp -p "$GG/$f" "$G/$f"
  cmp -s "$GG/$f" "$G/$f" || die "$f 回灌后与台架副本不符（尺名=cmp -s）⇒ 拷贝被中断（坑 536）"
  rs=$(hex12 "$GG/$f"); bs=$(hex12 "$G/$f")
  [ "$rs" = "$bs" ] || die "$f 回灌两侧 sha12 不等（仓内 $rs vs 台架 $bs）⇒ cmp 通过而 sha 不同不可能并存，先怀疑尺（坑 653）"
  nsn=$((nsn + 1)); ncmp=$((ncmp + 1))
  say "  回灌 $f sha12=$bs"
done
[ "$nsn" = "$ncmp" ] || die "回灌计数 nsn=$nsn ≠ cmp 通过数 ncmp=$ncmp ⇒ 有件静默没回灌（坑 648①）"
[ "$nsn" = "$SSN" ] || die "回灌实走 $nsn 件 ≠ 清单 $SSN 件（尺=词元计数 vs 循环计数）⇒ 有件没进循环（坑 648①）"

say "== 8b) 落点越界闸覆盖账（坑 666/696：清单按批重列，枚数现取，缺闸件须有坑账点名）=="
# K6：本批在用 shell 尺件 = 七件链腿 + order191（零改动旁证）。闸词**两形并查**：
#   前者是标准文案（坑 656 立账那批起），后者是 teeth199a.sh 的等值形 die（写本件实测该文件命中 3 行），
#   只查前者会把"落点不在台架 out"这条真闸记成缺闸（假红），故两形取或。
CHAINSH=${ART199_CHAINSH:-"step199.sh rebase199.sh close199.sh art199.sh teeth199a.sh sweep199.sh sweep199b.sh order191.sh"}
# 每条 shell 尺件必须在 close199 的 PAIRS 里出现（否则"在用清单"与"对拍清单"分叉，回灌不管它）。
inpairs(){ case " $CPAIRS " in *" $1 "*) return 0 ;; esac; return 1; }
TATCH=0; MISSN=0; MISSLIST=""; NOTP=0
for f in $CHAINSH; do
  p="$GG/$f"
  [ -f "$p" ] || die "在用链件清单里的 $f 不在盘（尺名=逐件 [ -f ]）⇒ 清单与实际脱节，覆盖账无从谈起（坑 638）"
  inpairs "$f" || { say "  FATAL $f 在 CHAINSH 却不在 close199 的 PAIRS（现取 $CSN 件）⇒ 两份清单分叉（坑 666）"; NOTP=$((NOTP + 1)); }
  TATCH=$((TATCH + 1))
  cg=$(grep -cE '落点越界|落点不在台架' "$p")
  [ "$cg" -gt 0 ] || { MISSN=$((MISSN + 1)); MISSLIST="$MISSLIST $f"; continue; }
done
[ "$NOTP" = 0 ] || die "在用 shell 链件有 $NOTP 件不在 PAIRS 现取清单里（尺名=逐件 case 成员判定）⇒ 覆盖账与对拍账不同源（坑 666）"
NCHAINSH=$(printf '%s\n' $CHAINSH | grep -c .)
[ "$TATCH" = "$NCHAINSH" ] || die "链件循环实走 $TATCH 件 ≠ 清单词元 $NCHAINSH 件（尺=两条计数互撞）⇒ 有件静默跳过（坑 648①）"
NPYSH=$((CSN - TATCH))
say "  落点越界闸实测：在用 shell 链件 $TATCH 条（尺名=清单逐件 [ -f ] 计数）｜有闸 $((TATCH - MISSN)) 条｜缺闸 $MISSN 条[${MISSLIST:- 无}]｜非 shell 尺件 $NPYSH 件（尺=PAIRS 现取 $CSN − shell $TATCH，本批 python 尺件的落点由调用方显式传参，不设本闸）"
if [ "$MISSN" -gt 0 ]; then
  [ -s "$ISSF" ] || die "坑账不在盘：$ISSF ⇒ 出处交叉没法做（坑 536）"
  SEC=$(awk '/^\*\*坑 666/{f=1; next} f && /^\*\*坑 [0-9]/{f=0} f' "$ISSF")
  [ -n "$SEC" ] || die "坑账里抽不到坑 666 那一节（尺名=awk 行首 **坑 666 到下一个 **坑 数字）⇒ 交叉尺没落点（坑 638）"
  for f in $MISSLIST; do
    on=$(grep -cF "$f" <<<"$SEC")
    [ "$on" -ge 1 ] || die "缺闸件 $f 在坑 666 节内零点名（尺名=节内 grep -cF 件名=$on）⇒ 静默豁免就是假覆盖（坑 666）"
    say "  豁免出处 OK：$f 于坑 666 节命中 $on 行"
  done
else
  say "  缺闸 0 件 ⇒ 豁免交叉腿本轮无输入（本腿只做计数）"
fi

say "== 9) 构建不碰树 + 在线件收盘复验（红线①，真正有牙的是这条）=="
bad=0; nchk=0
while read -r s f; do
  [ -n "${s:-}" ] || continue
  nchk=$((nchk + 1))
  cur=$(hex12 "$f") || { bad=$((bad + 1)); continue; }
  [ "$cur" = "${s:0:12}" ] || { say "  FATAL $f 构建后与 $MAN199 不符（$cur vs ${s:0:12}）"; bad=$((bad + 1)); }
done < "$MAN199"
[ "$bad" = 0 ] || die "构建期间树被动过 $bad 处（尺名=盘内 $nchk 条逐件 hex12）⇒ 出货内容 ≠ 收盘被验内容（坑 636）"
ON1=$(online_fp)
[ "$ON1" = "$ON0" ] || die "在线 $ONLINE 在本腿期间变了（$ON0 → $ON1）⇒ 撞红线①：绝不碰在线 harbor-core"
say "  树指纹复验 ok（$nchk 条逐字节同）；在线件指纹复验 ok（$ON1 与开工前逐字同）"

DONE=1
say "== 判定 =="
# K1 的专项断言（不进反抽，但必须先于判定行落盘）：nch 与 SUMS 行数差联动
[ "$d" = $((2 * nch)) ] || die "打印前复核 SUMS 行数差 $d ≠ 2*nch（nch=$nch）⇒ §5/§6 之间被并发改写（坑 668）"
JLINE=$(jbuild "$NSRC" "$SRC1" "$ADD1" "$DEL1" "$NNET" "$NFB" "$NM9" "$NM8" \
  "$COREOUT" "$NCOMP" "$nch" "$NCHOLD" "$NBOLD" "$NCBYTE" "$WRAP" "$WB_NOW" \
  "$oksums" "$ln_after" "$d" "$DELTA_C" "$DELTA_L" "$g0" "$g1" "$REDN" "$nsn" "$TATCH" "$MISSN")
NSEG=$(awk -F'｜' '{print NF}' <<<"$JLINE")
[ "$NSEG" = "$NSEGD" ] || die "判定行段数实测 $NSEG ≠ 模板段数 $NSEGD（坑 648②）"
for anc in '重建腿（src 动了 ' '起点盘 tree199 ' '漂离 nch=' 'wrapper 零漂 ' 'SUMS 整份 ' '包体账 core Δ=' '台架回灌 ' '落点越界闸 '; do
  ca=$(grep -oF "$anc" <<<"$JLINE" | wc -l)
  [ "$ca" = 1 ] || die "判定行里抽取锚「$anc」实测 $ca 次 ≠ 1（尺名=grep -oF 出现次数，不是 grep -c 行次）⇒ 锚不唯一，逐段抽取会错位（坑 648②/664）"
done
R1=$(sed -nE "$Q1" <<<"$JLINE"); R2=$(sed -nE "$Q2" <<<"$JLINE"); R3=$(sed -nE "$Q3" <<<"$JLINE")
R4=$(sed -nE "$Q4" <<<"$JLINE"); R5=$(sed -nE "$Q5" <<<"$JLINE"); R6=$(sed -nE "$Q6" <<<"$JLINE")
for r in R1 R2 R3 R4 R5 R6; do
  [ -n "${!r}" ] || die "判定行反抽 $r 不中（尺名=sed 行首锚）⇒ 该段文案与尺脱钩，从来没被核对过（坑 646/648②）"
done
read -r q1 q2 q3 q4 q5 <<<"$R1"; read -r q6 q7 q8 <<<"$R2"
read -r q9 q10 q11 q12 q13 q14 <<<"$R3"
read -r q15 q16 <<<"$R4"
read -r q17 q18 q19 q20 q21 q22 q23 q24 <<<"$R5"; read -r q25 q26 q27 <<<"$R6"
# 件名与 numstat 那一组走**独立出处**：打印时刻再读一次 git（不是同刻插值，否则这条恒真——坑 668）。
NUMNOW=$(git -C "$REPO" diff --numstat HEAD -- src)
SRC1NOW=$(printf '%s\n' "$NUMNOW" | awk 'NR==1{print $3}')
[ "$SRC1NOW" = "$SRC1" ] \
  || die "判定行装配后 src 改动件从 [$SRC1] 漂到 [$SRC1NOW] ⇒ 判定期间树被动过（坑 668/676e）"
{ [ "$q1" = "$NSRC" ] && [ "$q2" = "$SRC1NOW" ] \
  && [ "$q3" = "$ADD1" ] && [ "$q4" = "$DEL1" ] && [ "$q5" = "$NNET" ] \
  && [ "$q6" = "$NFB" ] && [ "$q7" = "$NM9" ] && [ "$q8" = "$NM8" ] \
  && [ "$q9" = "$COREOUT" ] && [ "$q10" = "$NCOMP" ] && [ "$q11" = "$nch" ] && [ "$q12" = "$NCHOLD" ] \
  && [ "$q13" = "$NBOLD" ] && [ "$q14" = "$NCBYTE" ] && [ "$q15" = "$WRAP" ] && [ "$q16" = "$WB_NOW" ] \
  && [ "$q17" = "$oksums" ] && [ "$q18" = "$ln_after" ] && [ "$q19" = "$d" ] && [ "$q20" = "$DELTA_C" ] && [ "$q21" = "$DELTA_L" ] \
  && [ "$q22" = "$g0" ] && [ "$q23" = "$g1" ] && [ "$q24" = "$REDN" ] && [ "$q25" = "$nsn" ] && [ "$q26" = "$TATCH" ] \
  && [ "$q27" = "$MISSN" ]; } \
  || die "判定行反抽与现取值不等：抽[$q1 $q2 $q3 $q4 $q5|$q6 $q7 $q8|$q9 $q10 $q11 $q12 $q13 $q14 $q15 $q16|$q17 $q18 $q19 $q20 $q21 $q22 $q23 $q24|$q25 $q26 $q27] / 现[$NSRC $SRC1 $ADD1 $DEL1 $NNET|$NFB $NM9 $NM8|$COREOUT $NCOMP $nch $NCHOLD $NBOLD $NCBYTE $WRAP $WB_NOW|$oksums $ln_after $d $DELTA_C $DELTA_L $g0 $g1 $REDN|$nsn $TATCH $MISSN]（坑 662）"
# 反抽的第二侧回到**独立出处**：盘上实读（不是同刻插值），否则这条闸恒真（坑 668）
DISK_C=$(stat -c%s "$ART/harbor-core-linux-x86_64"); DISK_OLD=$(stat -c%s "$PRE/harbor-core-linux-x86_64")
[ "$((DISK_C - DISK_OLD))" = "$q20" ] || die "台账 Δ 与盘上两枚独立实测不等（$DISK_C - $DISK_OLD ≠ $q20，尺名=stat -c%s）⇒ 同刻同源假白（坑 668）"
WRAPDISK=$(sha256sum "$ART/miaomeng-cli" | cut -c1-12)
[ "$WRAPDISK" = "$q15" ] || die "wrapper 打印前重读 $WRAPDISK ≠ 判定行 $q15 ⇒ §5 之后工件被换过（坑 662/676e）"
M9NOW=$(grep -c . "$MAN199"); [ "$M9NOW" = "$q7" ] || die "起点盘条数打印前重读 $M9NOW ≠ 判定行 $q7 ⇒ §1 之后盘被改过（坑 662）"
say "$JLINE"
grep -qF "$JLINE" "$LOG" || { echo "FATAL 判定行没落盘（坑 179③：逐行 tee 后仍要现盘复核）LOG=$LOG"; exit 1; }
say "  （BUILDINFO/README 要抄的唯一出处：harbor-core-linux-x86_64 sha256 $CORESHA；  miaomeng-cli-linux-x86_64 sha256 $CLISHA；别凭记忆填）"
chown zen:zen "$LOG" "$O"/art199-*.log "$O/artcheck199.log" "$O/art199.chain.log" "$O/SHA256SUMS.before199" \
  "$O/size."*199.*.txt "$LEDGER" "$PRE" "$ART/SHA256SUMS" "$ART/harbor-core-linux-x86_64" "$ART/miaomeng-cli-linux-x86_64" 2>/dev/null
echo done
