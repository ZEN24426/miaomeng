#!/bin/bash
# 批 197 工件腿（脚本号 = 批号 + 3 ⇒ 200）：**沿用证明腿，不是重建腿**。
#
# 定性（本批与批 196 的根本差别）：
#   批 197 的产品面（`src/`）**零字节**——改动全在 ① 仓外面树的 200A 假服务端面 + main 注册位，
#   ② 仓内 `tools/refactor-gate/` 之下的台架链件（§2 双尺现验，不抄本头注的说法）。
#   AGENTS 出货口径「工件必须重建」的前提是**动了数据面**；本批没动 ⇒ 重建只会产出与批 196 逐字节同的
#   两枚二进（批 189 记录件 §11 已证：注释既不进 .text 也不进 .cjmetadata ⇒ 同 SDK 同串），
#   所以本腿的职责是"用现取的证据说明**沿用成立**"，而不是"跑一遍构建再抄一次 sha"。
#
# fork 自 gate/art199.sh（679 行，批 196 **重建腿**）＋ gate/art194.sh（批 191 沿用腿）的两把尺。
#   相对 art199 的变更点（逐条带出处，别把批 196 的历史叙事当本批证据）：
#   M1 删掉整条重建链（§3 三工程 cjpm build / §4 落 beta1 / §5 漂离 nch>0 硬闸 / §6 SUMS 换行）——
#      art199 §5 的「零漂即 FATAL」与 art200 的主张恰好相反：**本批零漂才合格**。art194.sh:130 那条
#      「改动集里出现 src/ 或 verify/ 路径即 die」的反向闸被保留并加强（§2 三把尺），因为 src 一动
#      本件就必须换回 art199.sh 的形——**不合法的动作要当场红，不许静默沿用**（坑 651）。
#   M2 起点三锚的通道与 close200 §7 **不同源但同口径**（坑 640）：
#      痕侧（通道 T）＝ art199.log 的箭头行新锚 + wrapper 锚行（批 196 是重建腿 ⇒ 有箭头行；
#        沿用腿没有，所以本腿的锚源只能是重建腿那一轮的痕，这是"锚源跟上批次"的分型例外，写死在头注）；
#      跨腿侧（通道 X）＝ close200.log 的「^  工件起点账（尺=」行的 起点 core=／cli=／wrapper= 三枚；
#      清单侧（通道 S）＝ $ART/SHA256SUMS 的 awk 现读；盘侧（通道 D）＝ hex12 现算；
#      再加对常量（ARTSHA_PRE／ARTCLI_PRE／ARTWRAP_PRE）一路 ⇒ **四路同串**才许记沿用。
#      照抄 art199 的三通道路径会漏掉「盘上工件被换过而 SUMS 没改」这一形（坑 668 的第二通道缺位）。
#   M3 SHA256SUMS **只读**（红线②）：腿前后各取一次清单 sha12，末段必须 UNCHANGED；
#      art199 §6 的 awk 换行 + 行数差 ==2*nch 整段删除（本批 nch=0 ⇒ 那条尺会恒真，是假白名单，坑 638）。
#   M4 包体账从「Δ 与 stat 实差逐枚等值」升级为「**Δ 必须 0**」：台账 Δ 反读非 0 即红；
#      对照侧 pre200 由 §5 在**验完盘上实算==批 196 锚之后**才建（先验后拷，否则是给自己造恒等式，坑 528）。
#   M5 台架对拍**删掉 cp**（坑 668 的自证形修正）：art199 §8 是 `cp -p "$GG/$f" "$G/$f"` 之后紧接
#      `cmp -s` ⇒ 那句 cmp 恒真，"回灌 N 件 cmp 全等"其实是"我刚拷完"。本件改成**只撞不拷**：
#      两侧任一缺失或不同字节即 FATAL 并点名哪侧漂了；真正的回灌由收盘提交前的人工 `cp -p` 完成
#      （AGENTS 口径），腿只验不问方向。
#   M6 判定行接坑 711/692/713 的**四侧同数 + 单表形制**（挂账 #208/#219 在 art 家族落地）：
#      art199 是手抄 27 个实参、P 尺只有一条 Q1..Q6 与名表无关；本件用 SPECS（名:类型单表）+ DJ 样板 +
#      P1..P13 整行锚定抽取尺 + apj 推入函数，开局跑往返自校，终局把判定行**反抽回来**与现值逐槽对撞，
#      恒等式在反抽串上再算一遍（坑 662）。jlint.py 第五把尺（调用位⇄槽）靠的就是 apj 推入点现计。
#   M7 在用链件清单**按批重列**（坑 666/挂账 #212）：本批十件 shell 尺件全部必须在 close200 的 PAIRS 里
#      出现；两份清单分叉当场红。SYNC 与 PAIRS 的名单对撞走 comm -3 + 现取 rc + 非空断言（坑 660）。
#
# 三条红线一条不省：
#   ① 绝不碰在线 harbor.service / build-linux/harbor-core ⇒ 本腿零构建，但仍开工/收盘双验在线件
#      sha|mtime 指纹（真正有牙的是收盘那次，坑 621）；另加一条**零构建自证**：本腿不得留下
#      任何 cjpm 构建痕（$O/art200-*.log 与 $O/art200/ 实测必须 0 件）——谁往本件里塞重建就当场红。
#   ② SHA256SUMS 只读：整份 sha256sum -c 全过 ＋ 逐枚「SUMS 记录 == 盘上实算」＋ 腿前后清单 sha12 不变。
#   ③ 包体台账唯一 $LEDGER 由 sizeledger.py record 追加（本批是 Δ=0 锚点行），chain 走独立证据源（坑 625）。
# 纪律：sha12=sha256sum|cut -c1-12 且取完验形（坑 655）；计数一律现取（坑 648①）；整行锚定 + 单值断言
#   （坑 648②）；sed 替换段 ≤9 组（坑 669，本件最大 5 组）；正则字符类只放 ASCII（坑 664/739）；
#   判定行里的斜杠一律全角（ASCII / 会打断 s///）；守卫先于副作用（root → 落点前缀 → flock → 才
#   mkdir/:>LOG，坑 656/179）；带 die 的函数同壳回传、禁 $(…) 吸收（坑 703）；文案不引用后节变量（坑 704）；
#   root 启动、版本探针经 runuser zen（坑 529/591：旗标是 -v 不是 --version）。
set -u
export LC_ALL=C
[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
EXPECT=${ART200_EXPECT:-/home/zen/cjtmp}
G=${G:-/home/zen/cjtmp/gate}
O=${O:-$G/out}
case "$O" in
  "$EXPECT"/*) : ;;
  *) echo "FATAL 落点越界（坑 656）O=$O 不在前缀 $EXPECT 内；要换台架请同行前缀赋值 G=/tmp/…（本腿产物全由 \$O 派生）"; exit 1 ;;
esac
exec 9>/tmp/art200.lock
flock -n 9 || { echo "FATAL 已有另一条 art200 持锁 ⇒ 坑 435 不许并发"; exit 1; }
mkdir -p "$O"; LOG=$O/art200.log; : > "$LOG"
say(){ printf '%s\n' "$*" | tee -a "$LOG"; }
die(){ say "ART200: FAIL $*"; DONE=1; exit 1; }
chknum(){ local nm=$1 v=$2
  [ -n "$v" ] || die "抽取值 $nm 为空 ⇒ 上游实印形变了（坑 646）"
  [ "$(printf '%s\n' "$v" | grep -c .)" = 1 ] || die "抽取值 $nm=[$v] 多行 ⇒ 没整行锚定（坑 648②）"
  case "$v" in (*[!-0-9]*) die "抽取值 $nm=[$v] 含非数字/非负号 ⇒ 抽取错位（坑 648②）";; esac
}
chkhex(){ local nm=$1 v=$2
  [ -n "$v" ] || die "抽取值 $nm 为空（坑 646）"
  [ "${#v}" = 12 ] || die "抽取值 $nm=[$v] 长度 ${#v} ≠ 12（坑 655）"
  case "$v" in (*[!0-9a-f]*) die "抽取值 $nm=[$v] 含非 16 进制字符（坑 655）";; esac
}
hex12(){ local v; v=$(sha256sum "$1" 2>/dev/null | cut -c1-12) || return 1
  case "$v" in ????????????) : ;; *) echo "sha12 取到长度 ${#v}（须 12）件=$1（尺=sha256sum|cut -c1-12）" >&2; return 2 ;; esac
  printf '%s' "$v"; }
# 字节截断的尺必须先自证前提（art199 尾项 #202／坑 677h）：本腿 LC_ALL=C ⇒ ${串:0:N} 按字节切，
#   含中文的诊断串会切成非法 UTF-8；若本机不按字节切，这条尺就是空转 ⇒ 当场点名而不是假绿。
cslice(){ [ -n "${1:-}" ] || return 0; printf '%s' "$1" | LC_ALL=C.utf8 awk -v n="$2" '{print substr($0,1,n)}'; }
_cs_probe="整行差 8 行 = 2×4 件"
if printf '%s' "${_cs_probe:0:5}" | iconv -f utf-8 -t utf-8 >/dev/null 2>&1; then
  die "cslice 前提断言红：本机在 N=5 处仍切出合法 UTF-8 ⇒ 字节切前提不成立，这条尺空转（尺=iconv 回环）"
fi
_cs_good=$(cslice "$_cs_probe" 5)
printf '%s' "$_cs_good" | iconv -f utf-8 -t utf-8 >/dev/null 2>&1 \
  || die "cslice 仍切出非法 UTF-8 ⇒ 本机无 C.utf8 locale（尺=iconv 回环）"
[ "$_cs_good" = "整行差 8" ] || die "cslice 取 5 字符实测 [$_cs_good] ≠ 期望 [整行差 8]（尺=awk substr 字符形）⇒ 截断尺本身坏了"
say "  开局自证（尺=iconv 回环）：字节形在 N=5 处非法 UTF-8 前提在位、字符形取满 5 字符且回环合法"
DONE=0
trap 'rc=$?; [ "$DONE" = 1 ] || say "ART200: NEEDS-LOOK（收尾未通过，红因见上方 FAIL/FATAL 行，坑 561）rc=$rc"' EXIT
T0=$(date +%s)

MM=${MM:-/home/zen/MiaoMeng}
REPO=$MM/miaomeng
GG=$REPO/tools/refactor-gate/gate
REC=$REPO/tools/refactor-gate/records
ARTDIR=${ARTDIR:-$MM/artifacts/beta1}
SUMS="$ARTDIR/SHA256SUMS"
LEDGER=$MM/tracking/SIZES.csv
LEDGER_TOOL=$MM/tracking/tools/sizeledger.py
ISSF=$MM/tracking/ISSUES.md
PRE=${PRE:-$MM/artifacts/pre200}
VFACEROOT=${VFACEROOT:-$MM/verify}
MAN200=${MAN200:-$REC/tree200.manifest}
MAN199=${MAN199:-$REC/tree199.manifest}
FACE200=$VFACEROOT/src/t_sshwire200.cj
TR1=src/transport/ssh/transport.cj
ART199LOG=${ART199LOG:-$O/art199.log}     # 通道 T：上一批是**重建腿** ⇒ 只有它的痕里有箭头行（M2 的分型例外）
CLOSELOG=${CLOSELOG:-$O/close200.log}     # 通道 X：跨腿锚（close200 §7 尾行的 起点 core=／cli=／wrapper=）
BENCH_CLOSE=${BENCH_CLOSE:-$G/close200.sh}
BASE=${ART200_BASE:-afc4574}              # 批 196 收盘锚＝本批起点（改动集下界）
BATCH=${ART200_BATCH:-197}
# 起点三枚常量：与 close200 §0 同名同值（坑 640 跨腿同口径）——批 196 出货态。
ARTSHA_PRE=${ARTSHA_PRE:-4409a64e3457}
ARTCLI_PRE=${ARTCLI_PRE:-f863e9a19150}
ARTWRAP_PRE=${ARTWRAP_PRE:-329280dcb2f1}
SHA_TR=${SHA_TR:-72e38d75d0df}            # 批 196 终点形 transport.cj（962 行），本批必须**零动**
SHA200=${SHA200:-f070c70eca56}           # 新面 200A（937 行／执行态 23 条），条数账在 step/close 腿
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

# ---- 判定行：模板 + 槽位表 + 样板 + 抽取尺，四侧同数，开局先往返自校（坑 662/672/692/711/713）----
# 形制取自 close200/step200（单表 + tcheck + apj 推入），M6。**首段是标题段、没有槽** ⇒
#   抽取尺把数＝段数−1（照抄 close199 的「尺数＝段数」那条锚在本批恒红，坑 646 的反面）。
# 段内槽数最大 7（§8 包体账）：sed 替换段只认 \1..\9（坑 669），留两槽余量。
# 模板里的分隔一律全角（／ ＋ ↔ ⇒ →）：ASCII 斜杠在 s/// 里要转义，漏一处就把整条尺打断。
JTMPL='ART200: OK 沿用腿（产品面 src 零字节 ⇒ 不重建、不落 beta1、SHA256SUMS 只读）｜前置两腿判定行各 1 条（STEP200／CLOSE200，兜底痕 %s）排他等待 %s 轮｜改动集现取 %s 件（尺=git diff 区间 %s..HEAD 并集去重）src 侧 %s 件（主张 0）未提交态 src 侧 %s 件｜起点盘 tree200 %s 条复验 %s 件不符 %s 处（含 200A %s 与 transport %s 两枚锚撞平）｜工件 %s 枚四路同串（盘上实算／SUMS 记录／跨腿撞平 %s 枚）三锚 core %s cli %s wrapper %s｜mtime 早于起表 %s 枚 本腿零构建痕 %s 条（主张 0）｜SHA256SUMS 只读 整份 %s:%s 全过 腿前后清单 %s｜包体账 Δ=0 二进 %s 枚 core %s cli %s wrapper %s 字节 台账 %s→%s 非注释行 Δ 现取 0 的 %s 条｜链核 RED %s 条 批 197 缺锚词元 %s 处 清单行 %s 条｜版本串与批 196 痕 %s｜台架↔仓内对拍 %s／%s 件同字节 回灌清单实测 %s 件｜落点越界闸 shell 链件 %s 件缺 %s 件｜在线件双验 %s｜SYNC 与 close200 PAIRS 现取 %s 件同名单 差集 %s 项'
jbuild(){ printf "$JTMPL" "$@"; }
HTITLE='ART200: OK 沿用腿（产品面 src 零字节 ⇒ 不重建、不落 beta1、SHA256SUMS 只读）'
P1='s/^'"$HTITLE"'｜前置两腿判定行各 1 条（STEP200／CLOSE200，兜底痕 ([0-9]+)）排他等待 ([0-9]+) 轮｜.*/\1 \2/p'
P2='s/^.*｜改动集现取 ([0-9]+) 件（尺=git diff 区间 ([0-9a-f]{7})\.\.HEAD 并集去重）src 侧 ([0-9]+) 件（主张 0）未提交态 src 侧 ([0-9]+) 件｜.*/\1 \2 \3 \4/p'
P3='s/^.*｜起点盘 tree200 ([0-9]+) 条复验 ([0-9]+) 件不符 ([0-9]+) 处（含 200A ([0-9a-f]{12}) 与 transport ([0-9a-f]{12}) 两枚锚撞平）｜.*/\1 \2 \3 \4 \5/p'
P4='s/^.*｜工件 ([0-9]+) 枚四路同串（盘上实算／SUMS 记录／跨腿撞平 ([0-9]+) 枚）三锚 core ([0-9a-f]{12}) cli ([0-9a-f]{12}) wrapper ([0-9a-f]{12})｜.*/\1 \2 \3 \4 \5/p'
P5='s/^.*｜mtime 早于起表 ([0-9]+) 枚 本腿零构建痕 ([0-9]+) 条（主张 0）｜.*/\1 \2/p'
P6='s/^.*｜SHA256SUMS 只读 整份 ([0-9]+):([0-9]+) 全过 腿前后清单 ([A-Z]+)｜.*/\1 \2 \3/p'
P7='s/^.*｜包体账 Δ=0 二进 ([0-9]+) 枚 core ([0-9]+) cli ([0-9]+) wrapper ([0-9]+) 字节 台账 ([0-9]+)→([0-9]+) 非注释行 Δ 现取 0 的 ([0-9]+) 条｜.*/\1 \2 \3 \4 \5 \6 \7/p'
P8='s/^.*｜链核 RED ([0-9]+) 条 批 197 缺锚词元 ([0-9]+) 处 清单行 ([0-9]+) 条｜.*/\1 \2 \3/p'
P9='s/^.*｜版本串与批 196 痕 ([A-Z]+)｜.*/\1/p'
P10='s/^.*｜台架↔仓内对拍 ([0-9]+)／([0-9]+) 件同字节 回灌清单实测 ([0-9]+) 件｜.*/\1 \2 \3/p'
P11='s/^.*｜落点越界闸 shell 链件 ([0-9]+) 件缺 ([0-9]+) 件｜.*/\1 \2/p'
P12='s/^.*｜在线件双验 ([A-Z]+)｜.*/\1/p'
P13='s/^.*｜SYNC 与 close200 PAIRS 现取 ([0-9]+) 件同名单 差集 ([0-9]+) 项$/\1 \2/p'
jextract(){ local L=$1
  { sed -nE "$P1" <<<"$L"; sed -nE "$P2" <<<"$L"; sed -nE "$P3" <<<"$L"; sed -nE "$P4" <<<"$L"
    sed -nE "$P5" <<<"$L"; sed -nE "$P6" <<<"$L"; sed -nE "$P7" <<<"$L"; sed -nE "$P8" <<<"$L"
    sed -nE "$P9" <<<"$L"; sed -nE "$P10" <<<"$L"; sed -nE "$P11" <<<"$L"; sed -nE "$P12" <<<"$L"
    sed -nE "$P13" <<<"$L"; } | tr '\n' ' ' | sed 's/ *$//'
}
# 槽位表：一张表同时给变量名与类型，顺序就是 JTMPL 的 %s 顺序（坑 692）。
# 类型码：d=纯数字 h=sha12 c=提交界 7 位 s=非空串（其余码位本批没有槽，jlint 仍认全表）。
SPECS=(
  NFB:d NWAIT:d
  NCHG:d BASEC:c CSRC:d CWT:d
  MAN_N:d MAN_RE:d MAN_BAD:d F200A:h TRSHA:h
  NART:d NXL:d CORE12:h CLI12:h WRAP12:h
  NMT:d NBUILD:d
  SUMS_OK:d SUMS_LN:d SUMS_ST:s
  NARTBIN:d BYT_C:d BYT_L:d BYT_W:d LED_G0:d LED_G1:d LED_Z:d
  CHAIN_RED:d CHAIN_GAP:d CHAIN_LIST:d
  VER_ST:s
  PAIR_OK:d PAIR_WANT:d SYNC_N:d
  GATE_N:d GATE_MISS:d
  ONLINE_ST:s
  SYNCDECL:d SYNCDIFF:d
)
VNAMES=(); VTYPES=()
for _sp in "${SPECS[@]}"; do VNAMES+=("${_sp%%:*}"); VTYPES+=("${_sp##*:}"); done
NSPC=${#SPECS[@]}
tcheck(){   # tcheck <词元数组名> <出处说明>：逐槽验形，错位会当场在这里红而不是留给下游
  local -n _arr=$1; local why=$2 i=0 v ty bad
  [ "${#_arr[@]}" = "$NSPC" ] || { say "FATAL $why 词元实测 ${#_arr[@]} ≠ 槽位表 $NSPC（坑 692）"; return 1; }
  for ty in "${VTYPES[@]}"; do
    v=${_arr[$i]}; bad=0
    case $ty in
      d) [[ $v =~ ^[0-9]+$ ]] || bad=1;;
      h) [[ $v =~ ^[0-9a-f]{12}$ ]] || bad=1;;
      c) [[ $v =~ ^[0-9a-f]{7}$ ]] || bad=1;;
      p) [[ $v =~ ^[A-Za-z0-9_./-]+$ ]] || bad=1;;
      k) [[ $v =~ ^[A-Za-z0-9_]+(,[A-Za-z0-9_]+)*$ ]] || bad=1;;
      g) [[ $v =~ ^[0-9]+(/[0-9]+)+$ ]] || bad=1;;
      s) [ -n "$v" ] || bad=1;;
      *) say "FATAL 未知类型码 [$ty]（槽 $((i + 1))）⇒ 槽位表本身写坏（坑 646）"; return 1;;
    esac
    [ "$bad" = 0 ] || { say "FATAL $why 第 $((i + 1)) 槽 [$(cslice "$v" 24)] 不合类型 $ty（尺=tcheck 逐槽正则，坑 646/692）"; return 1; }
    i=$((i + 1))
  done
  return 0
}
# 样板 40 词元＝模板 %s 槽数：数值槽两两递增（错位即整串不等），hex 槽用真锚形，
#   词形槽用值形枚举里的真词（UNCHANGED／SAME）。
DJ=(1 2
    3 abcdef1 4 5
    6 7 8 aff532c3dbb6 59634405ec69
    9 10 756aa1daa8a8 63851cb005cf 5f0768c231d8
    11 12
    13 14 UNCHANGED
    15 16 17 18 19 20 21
    22 23 24
    SAME
    25 26 27
    28 29
    SAME
    30 31)
NDJ=${#DJ[@]}
[ "$NDJ" = "$NSPC" ] || die "样板词元实测 $NDJ ≠ 槽位表 $NSPC（尺=两侧数组长度）⇒ 名表与样板脱钩（坑 692）"
NPCT=$(printf '%s' "$JTMPL" | grep -o '%s' | wc -l)
[ "$NPCT" = "$NDJ" ] || die "模板 %s 位数实测 $NPCT ≠ 样板词元 $NDJ ⇒ 判定行会漏位（坑 648②）"
NOCT=$(printf '%s' "$JTMPL" | grep -oE '%[^s%]' | grep -c .)
[ "$NOCT" = 0 ] || die "模板含非 %s 的百分号格式位 $NOCT 处 ⇒ printf 会吃掉参数（坑 669 同族）"
for w in "${DJ[@]}"; do case "$w" in *'%'*) die "样板词元含百分号（[$w]）⇒ 污染 printf 格式串";; esac; done
DLINE=$(jbuild "${DJ[@]}")
DGOT=$(jextract "$DLINE")
[ "$DGOT" = "${DJ[*]}" ] || {
  say "  样板行：$DLINE"
  die "判定行往返自校不过：抽出 [$(cslice "$DGOT" 240)] ≠ 样板 [$(cslice "${DJ[*]}" 240)]（首个差异位 $(python3 -c "
a='${DJ[*]}'.split(); b='$DGOT'.split()
i=0
while i<min(len(a),len(b)) and a[i]==b[i]: i+=1
print(i+1)")）⇒ 尺与文案脱钩，本腿不配开跑（坑 672/648②）"; }
NSEGD=$(awk -F'｜' '{print NF}' <<<"$DLINE")
[ "$NSEGD" = 14 ] || die "样板段数实测 $NSEGD ≠ 14（尺=awk -F 全角竖线 NF）⇒ 有段被并入（坑 648②）"
[ "$(printf '%s' "$JTMPL" | grep -o '｜' | wc -l)" = "$((NSEGD - 1))" ] || die "模板分隔符数与样板段数不吻合（尺=grep -o 计数，不是 grep -c 行数）（坑 648②）"
read -r -a DSAMP <<<"$DGOT"
tcheck DSAMP "样板行反抽" || die "槽位表在样板上不成立 ⇒ 表与抽取尺有一侧坏了，本腿不配开跑（坑 672/692）"
# 逐尺词元数自校：只断"恰一行"不够，少捕一槽时 read 会把后面的槽整体左移（坑 711）。
PSLOTS="P1:2 P2:4 P3:5 P4:5 P5:2 P6:3 P7:7 P8:3 P9:1 P10:3 P11:2 P12:1 P13:2"
PSUM=0; PRULN=0
for pair in $PSLOTS; do
  _p=${pair%%:*}; _w=${pair##*:}
  eval "_txt=\$$_p"
  [ -n "${_txt:-}" ] || die "抽取尺 $_p 没定义（坑 536）"
  _g=$(printf '%s' "$_txt" | grep -oE '\\[1-9]$|\\[1-9][^0-9]' | tr -d '\\' | grep -v '^ *$' | LC_ALL=C sort -n -u | grep -c .)
  [ "$_g" = "$_w" ] || die "抽取尺 $_p 的替换段组号实测 $_g 个 ≠ 声明 $_w 槽（尺=组号去重现取）⇒ 尺与槽位表不同源（坑 711/648②）"
  [ "$_g" -le 9 ] || die "抽取尺 $_p 捕获组 $_g > 9 ⇒ 第 10 组起被 sed 当字面量（坑 669）"
  PSUM=$((PSUM + _w)); PRULN=$((PRULN + 1))
done
[ "$PSUM" = "$NDJ" ] || die "$PRULN 把抽取尺合计槽数 $PSUM ≠ 模板槽数 $NDJ（尺=逐尺现取相加）⇒ 有槽反抽不到＝假白名单（坑 672）"
[ "$PRULN" = "$((NSEGD - 1))" ] || die "抽取尺把数 $PRULN ≠ 判定行段数−1（$NSEGD−1）⇒ 首段是标题段没有槽，别按段数记账（坑 672/648①）"
say "落点 O=$O LOG=$LOG 前缀=$EXPECT 起点提交=$BASE 仓=$REPO 面树=$VFACEROOT 工件目录=$ARTDIR 对照侧=$PRE｜判定行四侧同数 $NPCT/$NSPC/$NDJ/$PSUM 通过（$NSEGD 段、$PRULN 把尺，坑 672/692/711）"

# ---- 台架↔仓内同源清单（M7；本行行首串是 close200 §4 的跨腿锚，改形必须同步改那条腿）----
SYNC=${ART200_SYNC:-"order191.sh teeth200a.sh step200.sh close200.sh art200.sh snap200.sh chglist.sh sweep200.sh canary200.sh probe200.sh copycheck.py jlint.py jlintself.sh jlintchain.sh"}

MYPG=$(ps -o pgid= -p $$ | tr -d ' ')
busy(){ local p g; for p in $(pgrep -f "$1"); do [ "$p" = "$$" ] && continue; g=$(ps -o pgid= -p "$p" 2>/dev/null | tr -d ' '); [ -z "$g" ] && continue; [ "$g" = "$MYPG" ] && continue; return 0; done; return 1; }
BUSY_PATS=( 'run_gate\.sh g0$' 'step[0-9]+[a-z]*\.sh$' 'close[0-9]+[a-z]*\.sh$' 'rebase[0-9]+[a-z]*\.sh$'
            'teeth[0-9]+[a-z]*\.sh$' 'sweep[0-9]+[a-z]*\.sh$' 'canary[0-9]+[a-z]*\.sh$' 'probe[0-9]+[a-z]*\.sh$'
            'order191\.sh$' 'nc[a-z]*[0-9]+\.sh$' 'snap[0-9]+[a-z]*\.sh$' )
anybusy(){ local p; for p in "${BUSY_PATS[@]}"; do busy "$p" && return 0; done; return 1; }

ONLINE=/home/zen/MihomoHarbor/build-linux/harbor-core
online_fp(){ printf '%s|%s' "$(sha256sum "$ONLINE" 2>/dev/null | cut -c1-16)" "$(stat -c %Y "$ONLINE" 2>/dev/null)"; }
ON0=$(online_fp)
say "  在线件指纹（开工前）$ONLINE -> ${ON0:-空}"

say "== 0) 前置两腿 + 排他（M1：本腿的前置是 step200 与 close200，没有重建腿也没有 rebase 腿）=="
declare -A NLABEL=( [step200]=STEP200 [close200]=CLOSE200 )
nbad=0
for k in step200 close200; do
  lf=$O/$k.log
  [ -s "$lf" ] || { say "  FATAL 缺 $lf 或零字节（坑 536）"; nbad=$((nbad + 1)); continue; }
  okr=$(grep -cE "^${NLABEL[$k]}: OK " "$lf")
  nlc=$(grep -cE "^${NLABEL[$k]}: NEEDS-LOOK|^${NLABEL[$k]}: FAIL|ABORT" "$lf")
  [ "$okr" = 1 ] || { say "  FATAL $k.log 判定行实测 $okr 条 ≠ 1（尺=grep -cE 行首锚）"; nbad=$((nbad + 1)); }
  [ "$nlc" = 0 ] || { say "  FATAL $k.log 兜底/ABORT 痕 $nlc 行 ⇒ 与判定行并存即作废（坑 561）"; nbad=$((nbad + 1)); }
  [ "$lf" -ot "$LOG" ] || { say "  FATAL $k.log 不比本腿日志旧 ⇒ 那条腿的绿是本轮之后写的（坑 499）"; nbad=$((nbad + 1)); }
done
[ -s "$ART199LOG" ] || { say "  FATAL 缺 $ART199LOG（通道 T 的锚源，坑 536/587）"; nbad=$((nbad + 1)); }
[ -s "$BENCH_CLOSE" ] || { say "  FATAL 缺 $BENCH_CLOSE（PAIRS 现取的对照侧，坑 536）"; nbad=$((nbad + 1)); }
[ "$nbad" = 0 ] || die "前置有 $nbad 处不合格（尺名=上面逐腿计数）⇒ 沿用腿拒绝在断链上出货（坑 499/536）"
NFB=0
for k in step200 close200; do NFB=$((NFB + $(grep -cE "^${NLABEL[$k]}: NEEDS-LOOK|^${NLABEL[$k]}: FAIL|ABORT" "$O/$k.log"))); done
nw=0
while anybusy; do
  sleep 15; nw=$((nw + 1)); [ $((nw % 4)) -eq 0 ] && say "  仍在等 $((nw * 15))s：$(pgrep -af 'step[0-9]+.*\.sh$|close[0-9]+.*\.sh$|teeth[0-9]+.*\.sh$' | head -2 | tr '\n' ' ')"
done
say "  前置齐（判定行各 1、兜底痕合计 $NFB 须 0）、前序已退出 $(date +%T)（等了 $((nw * 15))s，尺名=pgrep -f × BUSY_PATS）"

say "== 1) 产品面零改动前提现验（M1：本腿存在的正当性全靠这三把尺，src 一动就必须换回 art199 的形）=="
git -C "$REPO" cat-file -e "${BASE}^{commit}" 2>/dev/null || die "起点提交 $BASE 在 $REPO 不可达（实测 rc=$?）⇒ 改动集没有下界"
BASEC=$(git -C "$REPO" rev-parse --short "$BASE")
case "$BASEC" in ???????) : ;; *) die "起点提交短号 [$BASEC] 长度 ${#BASEC} ≠ 7（尺=git rev-parse --short）⇒ 判定行那一槽没有合法取值（坑 655/646）";; esac
[ "$BASEC" = "${BASE:0:7}" ] || die "短号 $BASEC ≠ 传入起点 ${BASE:0:7}（尺=同一提交的两种短写口径）⇒ $BASE 不是 7 位前缀，本腿的账会指错提交（坑 651）"
CHG_R=$( { git -C "$REPO" diff --name-only "${BASE}"..HEAD; git -C "$REPO" diff --name-only HEAD
           git -C "$REPO" status --porcelain | sed -E 's/^.{3}//; s/.* -> //'; } | sed '/^$/d' | LC_ALL=C sort -u )
NCHG=$(printf '%s\n' "$CHG_R" | grep -c .)
[ "$NCHG" -gt 0 ] || die "改动集实测 0 件（尺=git diff/status 并集去重）⇒ 本批没落盘，沿用腿与空白批无从分辨（假白名单，坑 638）"
CSRC=$(printf '%s\n' "$CHG_R" | grep -c '^src/')
SRCLIST=$(printf '%s\n' "$CHG_R" | grep '^src/' | LC_ALL=C sort | paste -sd, -)
[ "$CSRC" = 0 ] || { printf '%s\n' "$CHG_R" | grep '^src/' | sed 's/^/    /' | tee -a "$LOG"
  die "改动集里 src/ 前缀件实测 $CSRC 件 [$SRCLIST]（尺=前缀过滤现取）⇒ 动了数据面却不走重建腿，AGENTS 口径『工件必须重建』被绕过（红线①，坑 651）"; }
WT_R=$(git -C "$REPO" status --porcelain | sed -E 's/^.{3}//; s/.* -> //')
CWT=$(printf '%s\n' "$WT_R" | grep -c '^src/')
[ "$CWT" = 0 ] || die "工作区未提交态里 src/ 有 $CWT 件（尺=git status --porcelain 路径过滤）⇒ 盘上树 ≠ 提交态，沿用前提破了（坑 637）"
# 第二把尺：仓外面树。本批**只允许**面件 + 注册件两件漂动，且必须包含 200A（面侧改动不等于产品面改动）。
#   **必须走双尺**（坑 736/744，批 197 台架首核定案）：时间尺 find -newermt 本批实测只抓到 main.cj 一件
#   （200A 面件的 mtime 早于 $BASE 的 commit 时刻 ⇒ 对它先天失明），旧的「时间尺 == 清单」写法会把
#   尺子失明读成"漏登记"而 die ⇒ art 腿到 §1 必炸。口径与 step200 §2 / close200 §1 同形而**独立取数**。
FT0=$(git -C "$REPO" log -1 --format=%ct "$BASE")
CHG_V=$(find "$VFACEROOT/src" -name '*.cj' -newermt "@$FT0" | LC_ALL=C sort)
NV=$(printf '%s\n' "$CHG_V" | grep -c .)
VF_DEL=( "src/main.cj" "src/t_sshwire200.cj" )
FPRE=${ART200_FACES_PRE:-$O/faces.pre199.txt}
[ -s "$FPRE" ] || die "缺面树起点盘 $FPRE（批 196 固化，close200 §6 的 FACES0 同源）⇒ 指纹尺没有对照侧，不许只靠时间尺记绿（坑 528/736）"
FVNOW=$O/faces.art200.now
: > "$FVNOW"
while read -r fn; do printf '%s  %s\n' "$(sha256sum < "$fn" | cut -c1-12)" "$fn" >> "$FVNOW"; done < <(find "$VFACEROOT/src" -name '*.cj' | LC_ALL=C sort)
NVALL=$(find "$VFACEROOT/src" -name '*.cj' | grep -c .)
NFVN=$(grep -c . "$FVNOW")
[ "$NFVN" = "$NVALL" ] || die "指纹现采 $NFVN 条 ≠ find .cj 总数 $NVALL（尺=两把独立计数）⇒ 盘是半截件（坑 536/646）"
FVADD=$(LC_ALL=C comm -13 <(awk '{print $2}' "$FPRE" | LC_ALL=C sort) <(awk '{print $2}' "$FVNOW" | LC_ALL=C sort))
NFVA=$(printf '%s\n' "$FVADD" | grep -c .)
# join 的键与序同源（坑 654/745）：写死 LC_ALL=C join ＋ sort -k2,2。
FVJ=$(LC_ALL=C join -1 2 -2 2 <(LC_ALL=C sort -k2,2 "$FPRE") <(LC_ALL=C sort -k2,2 "$FVNOW"))
NFVJ=$(printf '%s\n' "$FVJ" | grep -c .); NFVP=$(grep -c . "$FPRE")
[ "$NFVJ" = "$NFVP" ] || die "指纹 join 输出 $NFVJ 行 ≠ 起点盘 $NFVP 行（尺=同一 join 的行数）⇒ 有路径没配上对，漂离数会少算（坑 648②/745）"
FVCHG=$(printf '%s\n' "$FVJ" | awk '$2!=$3{print $1}' | LC_ALL=C sort)
NFVC=$(printf '%s\n' "$FVCHG" | grep -c .)
FVLEFT=$( { printf '%s\n' "$FVADD"; printf '%s\n' "$FVCHG"; } | LC_ALL=C sort )
NFVL=$(printf '%s\n' "$FVLEFT" | grep -c .)
[ "$NFVL" = "$((NFVA + NFVC))" ] || die "指纹左列实测 $NFVL 条 ≠ 新增 $NFVA ＋ 漂离 $NFVC（尺=两集相加）⇒ 有重件或有条目被吞（坑 691）"
VFVABS=$(for rel in "${VF_DEL[@]}"; do printf '%s\n' "$VFACEROOT/$rel"; done | LC_ALL=C sort)
XVVA=$(LC_ALL=C comm -23 <(printf '%s\n' "$CHG_V" | LC_ALL=C sort) <(printf '%s\n' "$VFVABS")); rcxvv=$?
[ "$rcxvv" = 0 ] || die "时间尺越界 comm -23 rc=$rcxvv ≠ 0（尺=现取 rc）⇒ 差集算子坏了，读数不许记 0（坑 660/691）"
NXVV=$(printf '%s\n' "$XVVA" | grep -c .)
[ "$NXVV" = 0 ] || die "面树时间尺抓到 $NXVV 件未登记漂动：$(printf '%s\n' "$XVVA" | tr '\n' ' ')（尺=comm -23 时间尺 减 归因清单，rc=$rcxvv）⇒ 清单不全（坑 637/736）"
XVVF=$(LC_ALL=C comm -23 <(printf '%s\n' "$FVLEFT") <(printf '%s\n' "$VFVABS")); rcxvf=$?
[ "$rcxvf" = 0 ] || die "指纹尺越界 comm -23 rc=$rcxvf ≠ 0（尺=现取 rc，坑 660/691）"
NXVF=$(printf '%s\n' "$XVVF" | grep -c .)
[ "$NXVF" = 0 ] || die "面树指纹尺抓到 $NXVF 件未登记漂离：$(printf '%s\n' "$XVVF" | tr '\n' ' ')（尺=comm -23 「新增∪漂离」减归因清单，起点盘 $FPRE，rc=$rcxvf）⇒ 有仓外件被顺手改了没登记（坑 637）"
FVUNION=$( { printf '%s\n' "$CHG_V"; printf '%s\n' "$FVLEFT"; } | LC_ALL=C sort -u )
NFVU=$(printf '%s\n' "$FVUNION" | grep -c .)
HITV=0; VNM=""
for rel in "${VF_DEL[@]}"; do
  abs=$VFACEROOT/$rel; ct=0; cf=0
  grep -qxF "$abs" <<<"$CHG_V" && ct=1
  grep -qxF "$abs" <<<"$FVLEFT" && cf=1
  if [ "$((ct + cf))" -gt 0 ]; then HITV=$((HITV + 1)); else VNM="$VNM $rel(时间尺失明·指纹尺未漂)"; fi
done
[ "$HITV" = "${#VF_DEL[@]}" ] || die "面树交付件只有 $HITV/${#VF_DEL[@]} 件被任一尺抓到，缺：$VNM（尺=时间尺 find -newermt ∪ 指纹尺 comm/join vs $FPRE）⇒ 改动没落盘，或起点盘漏登记把洞藏成双绿（坑 736/646）"
[ "$NFVU" = "${#VF_DEL[@]}" ] || die "面树双尺并集实测 $NFVU 件 ≠ 归因清单 ${#VF_DEL[@]} 件（时间尺 $NV／指纹尺 $NFVL 条＝新增 $NFVA＋漂离 $NFVC）⇒ 并集里混进清单外件（坑 637）"
say "  产品面零改双尺皆绿：仓内 src $CSRC 件／未提交 src $CWT 件（均须 0）；面树 .cj $NVALL 件，时间尺漂动 $NV 件／指纹差 $NFVL 条（新增 $NFVA＋漂离 $NFVC）／双尺并集 $NFVU 件＝200A 入面 ＋ main 注册（尺名=find -newermt × comm -13/join vs $FPRE）"

say "== 2) 起点盘 tree200 逐字节复验（M2 的第三路：出货内容必须 == 收盘被验内容）=="
[ -s "$MAN200" ] || die "缺 $MAN200（close200 §6 应新建固化）⇒ 本批起点盘断了（坑 528/536）"
[ -s "$MAN199" ] || die "缺对照盘 $MAN199（批 196 固化）⇒ 超集这条尺没对照侧（坑 536）"
MAN_N=$(grep -c . "$MAN200"); MAN8=$(grep -c . "$MAN199")
chknum MAN_N "$MAN_N"; chknum MAN8 "$MAN8"
[ "$MAN_N" -gt "$MAN8" ] || die "起点盘 tree200 实测 $MAN_N 条 ≤ 上一批 tree199 $MAN8 条 ⇒ 本批改动件没并进来，覆盖账没闭（挂账 #179）"
LOST=$(comm -23 <(LC_ALL=C awk '{print $2}' "$MAN199" | LC_ALL=C sort) <(LC_ALL=C awk '{print $2}' "$MAN200" | LC_ALL=C sort) | grep -c .); rxl=$?
[ "$rxl" = 0 ] || die "comm 退出码 $rxl（尺=双 <(…) 操作数）⇒ 超集对撞没跑成，不许拿空输出当「没丢行」（坑 660/691）"
[ -n "$(LC_ALL=C awk '{print $2}' "$MAN199")" ] || die "对照盘路径列为空（实测 $MAN199 $MAN8 行）⇒ 抽取式没落点（坑 660）"
[ "$LOST" = 0 ] || die "tree200 弄丢了 tree199 的 $LOST 行（尺=comm -23 路径列 + 现取 rc）⇒ 新盘不是旧盘的超集（坑 528/660）"
grep -qxF "$REPO/$TR1" "$MAN200" || die "起点盘不含 transport.cj ⇒ 本批点名要零动的件没被钉住（挂账 #179）"
grep -qxF "$FACE200" "$MAN200" || die "起点盘不含 200A 面件 ⇒ 面侧改动没进盘（挂账 #179）"
MAN_RE=0; MAN_BAD=0
while read -r s f; do
  [ -n "${s:-}" ] || continue
  MAN_RE=$((MAN_RE + 1))
  [ -s "$f" ] || { say "  FATAL 盘内第 $MAN_RE 条 $f 不在盘/零字节（坑 536）"; MAN_BAD=$((MAN_BAD + 1)); continue; }
  cur=$(hex12 "$f") || { say "  FATAL 盘内第 $MAN_RE 条取 sha12 失败 $f"; MAN_BAD=$((MAN_BAD + 1)); continue; }
  [ "$cur" = "${s:0:12}" ] || { say "  FATAL $f 与 $MAN200 不符（实测 $cur 期望 ${s:0:12}）"; MAN_BAD=$((MAN_BAD + 1)); }
done < "$MAN200"
[ "$MAN_BAD" = 0 ] || die "起点盘逐字节复验 $MAN_BAD 处不符（尺名=循环内 hex12 现算，实读 $MAN_RE 条）⇒ 沿用腿在没被验过的树上记绿（坑 636/652）"
[ "$MAN_RE" = "$MAN_N" ] || die "盘内实读 $MAN_RE 条 ≠ 计数尺 $MAN_N 条 ⇒ 有行没进循环（坑 648①）"
TRSHA=$(hex12 "$REPO/$TR1") || die "transport.cj 现盘取 sha12 失败（尺=hex12）"
F200A=$(hex12 "$FACE200") || die "200A 面件现盘取 sha12 失败（尺=hex12）"
chkhex TRSHA "$TRSHA"; chkhex F200A "$F200A"
[ "$TRSHA" = "$SHA_TR" ] || die "transport.cj 现取 $TRSHA ≠ 批 196 锚 $SHA_TR ⇒ 产品在收盘之后又被动过，本批的零改动主张是假话（坑 651/662）"
[ "$F200A" = "$SHA200" ] || die "200A 现取 $F200A ≠ 本批锚 $SHA200 ⇒ 面件在 close200 之后又被改形（坑 631）"
say "  起点盘 ok：$MAN_N 条（尺名=grep -c . 实测，非写死）逐字节吻合，⊇ tree199 $MAN8 条且含 transport=$TRSHA 200A=$F200A（两枚锚现取现撞）"
# 构建时盘：本腿零构建 ⇒ 只钉"出货态起点"一份，存在即验不覆盖（坑 528/674②）。
BM=$O/tree200.manifest.art
if [ -e "$BM" ]; then
  [ -s "$BM" ] || die "$BM 已存在却零字节（坑 536）"
  cmp -s "$BM" "$MAN200" && BMTAG="沿用（与现盘逐字节同）" || BMTAG="沿用（与终盘已分叉，见 close 腿的构建时盘对照尺）"
  say "  出货时盘已存在 $BM sha12=$(hex12 "$BM") ⇒ 不覆盖：$BMTAG"
else
  cp -p "$MAN200" "$BM" || die "出货时盘归档失败（$(ls -ld "$O" 2>&1)）"
  say "  出货时盘已固化 $BM sha12=$(hex12 "$BM")（尺=hex12，与 $MAN200 逐字节同：$(cmp -s "$BM" "$MAN200" && echo SAME || echo DIFF)）"
fi

say "== 3) 工件四路同串（M2：痕／跨腿／清单／盘上，加对常量一路；先验后拷）=="
[ -s "$SUMS" ] || die "缺 $SUMS 或零字节（尺=-s）⇒ 清单通道断了（坑 536）"
SS0=$(hex12 "$SUMS") || die "SHA256SUMS 开工 sha12 取形失败（尺=hex12）"
# ---- 通道 T：上一批（重建腿）痕的箭头行新锚 ＋ wrapper 锚行 ----
NARR=$(grep -cE '^  漂移实测 nch=[0-9]+ ' "$ART199LOG")
[ "$NARR" = 1 ] || die "通道 T 命中 $NARR 行 ≠ 1（尺=grep -cE 两空格行首锚 + nch= 整词）于 $ART199LOG ⇒ 锚源不是重建腿痕，先问分型（坑 653/648②）"
ALINE=$(grep -m1 -E '^  漂移实测 nch=[0-9]+ ' "$ART199LOG")
NCHT=$(printf '%s\n' "$ALINE" | sed -nE 's/^  漂移实测 nch=([0-9]+)( .*)?$/\1/p')
case "${NCHT:-x}" in ''|*[!0-9]*) die "通道 T 抽不出 nch 数值（抽取式与实印不同源，坑 646）：[$(cslice "$ALINE" 90)]";; esac
ATPAIRS=$(printf '%s\n' "${ALINE#*core }" | tr -c '0-9a-f\n' '\n' | grep -E '^[0-9a-f]{12}$')
NAT=$(printf '%s\n' "$ATPAIRS" | grep -c .)
[ "$NAT" = "$((NCHT * 2))" ] || die "通道 T 抽出 $NAT 枚 12 位 sha ≠ 行内自报 nch $NCHT × 2（尺=词元实计 vs 枚数字段）⇒ 该行枚数与串脱钩（坑 648①）"
read -r T_COLD T_CNEW T_SOLD T_SNEW <<<"$(printf '%s\n' "$ATPAIRS" | tr '\n' ' ')"   # 单 here-string：read 只吃第一行（坑 648②）
for v in T_COLD T_CNEW T_SOLD T_SNEW; do t=${!v}; [ "${#t}" = 12 ] || die "通道 T 的 $v=[$t] 长度 ${#t} ≠ 12（尺=变量间接取长）（坑 646）"; done
NUB=$(grep -cE 'BUILDINFO/README 要抄的唯一出处：' "$ART199LOG")
[ "$NUB" = 1 ] || die "通道 T 的「唯一出处」行命中 $NUB ≠ 1（尺=grep -cE 整词锚）于 $ART199LOG（坑 648②）"
pick64(){ printf '%s\n' "$(grep -m1 -E 'BUILDINFO/README 要抄的唯一出处：' "$ART199LOG")" | sed -nE "s/.*$1 sha256 ([0-9a-f]{64}).*/\1/p"; }
T_BFULL=$(pick64 harbor-core-linux-x86_64); T_LFULL=$(pick64 miaomeng-cli-linux-x86_64)
for v in T_BFULL T_LFULL; do t=${!v}; [ "${#t}" = 64 ] || die "通道 T 的 $v 长度 ${#t} ≠ 64（实测 [${t:0:16}]，尺=按件名捕获）⇒ 该件名在出处行里没有唯一落点（坑 638/646）"; done
[ "${T_BFULL:0:12}" = "$T_CNEW" ] || die "通道 T 内部不等：箭头行 core=$T_CNEW vs 出处行前 12=${T_BFULL:0:12} ⇒ 上一批的痕自己有两套值（坑 561）"
[ "${T_LFULL:0:12}" = "$T_SNEW" ] || die "通道 T 内部不等：箭头行 cli=$T_SNEW vs 出处行前 12=${T_LFULL:0:12}（尺同上）"
[ -s "$ART199LOG" ] || die "缺 wrapper 锚源（坑 536）"
NWR=$(grep -cE '^  wrapper 锚撞平：[0-9a-f]{12} 字节[= ]*[0-9]+ == 现盘[= ]*[0-9]+' "$ART199LOG")
[ "$NWR" = 1 ] || die "wrapper 锚行命中 $NWR ≠ 1（尺=grep -cE 行首 + 值形整行锚定）于 $ART199LOG ⇒ 锚没落点（坑 638/648②）"
WLINE=$(grep -m1 -E '^  wrapper 锚撞平：' "$ART199LOG")
W12T=$(printf '%s\n' "$WLINE" | sed -nE 's/^  wrapper 锚撞平：([0-9a-f]{12}).*/\1/p')
WB0=$(printf '%s\n' "$WLINE" | sed -nE 's/^  wrapper 锚撞平：[0-9a-f]{12} 字节[= ]*([0-9]+) == 现盘[= ]*([0-9]+).*/\1/p')
WB1=$(printf '%s\n' "$WLINE" | sed -nE 's/^  wrapper 锚撞平：[0-9a-f]{12} 字节[= ]*([0-9]+) == 现盘[= ]*([0-9]+).*/\2/p')
chkhex W12T "$W12T"; chknum WB0 "$WB0"; chknum WB1 "$WB1"
[ "$WB0" = "$WB1" ] || die "wrapper 痕自相矛盾：锚记字节 $WB0 而行内「== 现盘」侧写 $WB1（尺=同一行两处抽值）⇒ 上一批这条痕本身就假（坑 561）"
# ---- 通道 X：close200 §7 的跨腿锚（与本腿完全独立的另一份实现，坑 668 反向用法）----
[ -s "$CLOSELOG" ] || die "缺 $CLOSELOG（坑 536）⇒ 跨腿对撞没有对照侧"
NCL=$(grep -cE '^  工件起点账（尺=' "$CLOSELOG")
[ "$NCL" = 1 ] || die "close200 的工件起点账行命中 $NCL ≠ 1（尺=grep -cE 两空格行首 + 全角括号锚）于 $CLOSELOG ⇒ 那条腿没跑或印了多轮（坑 648②/649）"
CLLINE=$(grep -m1 -E '^  工件起点账（尺=' "$CLOSELOG")
read -r X_C X_S X_W <<<"$(printf '%s\n' "$CLLINE" | sed -nE 's/.*起点 core=([0-9a-f]{12}) cli=([0-9a-f]{12}) wrapper=([0-9a-f]{12}).*/\1 \2 \3/p' | tr '\n' ' ')"
for v in X_C X_S X_W; do t=${!v}; [ "${#t}" = 12 ] || die "从 close200 痕里抽出的 $v=[$t] 长度 ${#t} ≠ 12（实测 [$(cslice "$CLLINE" 90)]，尺=整行锚定三枚捕获组）⇒ 那条腿的判定痕文案漂了（坑 653/646）"; done
# ---- 常量一路 ----
[ "$T_CNEW" = "$ARTSHA_PRE" ] || die "通道 T 的 core 起点锚 $T_CNEW ≠ 常量 ARTSHA_PRE=$ARTSHA_PRE（尺=痕现取 vs 常量）⇒ 常量过期或痕换批（坑 651）"
[ "$T_SNEW" = "$ARTCLI_PRE" ] || die "通道 T 的 cli 起点锚 $T_SNEW ≠ 常量 ARTCLI_PRE=$ARTCLI_PRE（尺同上）"
[ "$W12T" = "$ARTWRAP_PRE" ] || die "wrapper 锚 $W12T ≠ 常量 ARTWRAP_PRE=$ARTWRAP_PRE（尺同上）⇒ 起点 wrapper 有两套账（坑 651）"
X_CSTATE=$(printf '%s\n' "$CLLINE" | sed -nE 's/.*｜态=([a-z]+)（.*/\1/p')
case "${X_CSTATE:-x}" in pre|post) : ;; *) die "close200 痕里的工件态 [${X_CSTATE:-空}] 不是 pre/post（尺=整行锚定词形捕获）⇒ 那条腿的态机形变了（坑 653）";; esac
# 沿用批的态**两种都合法**（与重建腿相反）：pre＝本轮正常顺序（close200 先跑、本腿后跑）；
#   post＝勘误轮里 close200 在本腿之后又跑了一次。批 196 之所以把 post 当红线，是因为重建腿一换工件
#   就让 close 腿的「起点未漂」当批永红（坑 649）；本腿**一个字节都不写出货盘**（零构建闸 §9 实测 0 痕）
#   ⇒ post 只说明腿序被重排，不污染任何锚。所以这里只留痕不作废，作废交给 §3 的 mtime 与四路撞平。
case "$X_CSTATE" in
  pre)  say "  跨腿态=pre（正常轮序：close200 → art200）" ;;
  post) say "  跨腿态=post ⇒ 本腿在 close200 的重跑之后执行（沿用腿零写盘，态不影响锚值；三枚起点锚仍按现取四路对撞）" ;;
esac
ARTS=( harbor-core-linux-x86_64 miaomeng-cli-linux-x86_64 miaomeng-cli )
declare -A SHA12 FULL BYT ANCH
ANCH[harbor-core-linux-x86_64]=$ARTSHA_PRE
ANCH[miaomeng-cli-linux-x86_64]=$ARTCLI_PRE
ANCH[miaomeng-cli]=$ARTWRAP_PRE
NART=0; NXL=0; NMT=0; NARTBIN=0
for f in "${ARTS[@]}"; do
  NART=$((NART + 1))
  [ -s "$ARTDIR/$f" ] || die "工件 $ARTDIR/$f 缺失或零字节（实测 $(ls -ld "$ARTDIR/$f" 2>&1)，坑 536）"
  s=$(sha256sum "$ARTDIR/$f" | cut -d' ' -f1) || die "$f 现盘 sha256 取失败（尺=sha256sum）"
  SHA12[$f]=${s:0:12}; FULL[$f]=$s
  mt=$(stat -c %Y "$ARTDIR/$f"); bb=$(stat -c%s "$ARTDIR/$f")
  chknum bb "$bb"
  [ "$mt" -lt "$T0" ] || die "$f 的 mtime（$mt）不早于本腿起表（$T0）⇒ 盘上工件在本腿期间被动过，读到的不是批 196 出货态（K1 的牙，M3）"
  NMT=$((NMT + 1))
  BYT[$f]=$bb
  case "$f" in
    *-linux-x86_64) NARTBIN=$((NARTBIN + 1))
      head -c 4 "$ARTDIR/$f" | grep -q 'ELF' || die "$f 前 4 字节不是 ELF（实测 [$(head -c 4 "$ARTDIR/$f" | tr -d '\0')]）⇒ 拷错了产物";;
  esac
  # 通道 S：SUMS 记录（awk 精确匹配 $2，清单口径是 hash 两空格 name）
  hits=$(awk -v F="$f" '$2==F' "$SUMS" | grep -c .)
  [ "$hits" = 1 ] || die "$f 在 SHA256SUMS 里命中 $hits 行 ≠ 1（尺=awk \$2 精确匹配计数）⇒ 清单有重复或没行，逐枚对撞没有分母（坑 648②）"
  got=$(awk -v F="$f" '$2==F{print $1}' "$SUMS")
  [ "$got" = "$s" ] || die "$f SUMS 记录[${got:0:12}] ≠ 盘上实算[${s:0:12}]（尺=同刻两读）⇒ 记录与实际不联动（红线②）"
  # 通道 D×T×X×常量：盘上实算必须同时撞平痕新锚（二进）／wrapper 痕锚／跨腿三枚／常量
  exp=${ANCH[$f]}
  nmatch=0
  [ "${SHA12[$f]}" = "$exp" ] && nmatch=$((nmatch + 1))
  [ "${SHA12[$f]}" = "$got" ] && nmatch=$((nmatch + 1))
  case "$f" in
    harbor-core-linux-x86_64) [ "${SHA12[$f]}" = "$T_CNEW" ] && [ "${SHA12[$f]}" = "$X_C" ] && nmatch=$((nmatch + 2)) ;;
    miaomeng-cli-linux-x86_64) [ "${SHA12[$f]}" = "$T_SNEW" ] && [ "${SHA12[$f]}" = "$X_S" ] && nmatch=$((nmatch + 2)) ;;
    miaomeng-cli) [ "${SHA12[$f]}" = "$W12T" ] && [ "${SHA12[$f]}" = "$X_W" ] && nmatch=$((nmatch + 2)) ;;
  esac
  [ "$nmatch" = 4 ] || die "$f 四路只撞平 $nmatch 路（盘上 ${SHA12[$f]}／常量 $exp／SUMS $got／痕与跨腿见 §3 上面三通道）⇒ 有一路在撒谎，沿用不成立（坑 668/561）"
  NXL=$((NXL + 1))
  say "  $f  sha12=${SHA12[$f]}  mtime=$(stat -c %y "$ARTDIR/$f")  字节=${BYT[$f]}（尺名：stat -c%s）"
  say "    完整 sha256 ${FULL[$f]}"
done
[ "$NART" = "${#ARTS[@]}" ] || die "工件循环实走 $NART 枚 ≠ 清单 ${#ARTS[@]} 件（尺=循环计数 vs 数组长度）⇒ 有枚没进循环（坑 648①）"
[ "$NMT" = "$NART" ] || die "mtime 通过 $NMT 枚 ≠ 清单 $NART 枚（尺=两处同环计数）⇒ 有枚的 mtime 落在本腿之后（坑 649）"
[ "$NXL" = "$NART" ] || die "四路撞平 $NXL 枚 ≠ 清单 $NART 枚（尺同上）⇒ 上面的逐枚闸数漏了（坑 648①）"
CORE12=${SHA12[harbor-core-linux-x86_64]}; CLI12=${SHA12[miaomeng-cli-linux-x86_64]}; WRAP12=${SHA12[miaomeng-cli]}
BYT_C=${BYT[harbor-core-linux-x86_64]}; BYT_L=${BYT[miaomeng-cli-linux-x86_64]}; BYT_W=${BYT[miaomeng-cli]}
# 旁证：批 196 构建侧同产物落盘件若还在，必须与出货态逐字节同（构建真实性由批 196 的重建腿已证，这里只防换件）。
P199B=$O/art199/harbor-core
if [ -s "$P199B" ]; then
  cmp -s "$P199B" "$ARTDIR/harbor-core-linux-x86_64" \
    || die "批 196 构建输出 $P199B 与出货态 cmp 不同 ⇒ 出货件非该轮构建物，沿用证伪（实测 构建侧=$(hex12 "$P199B") 出货侧=$CORE12）"
  say "  旁证 ok：$P199B 与出货 core 逐字节同（尺名=cmp 静默通过）"
else
  say "  旁证缺位：$P199B 不在（可能被清理）⇒ 沿用只剩 mtime＋四路串支撑（实话，不假装有第四路）"
fi
# 给下一批留锚：沿用腿**没有箭头行**（nch=0 那形会让下一批的通道 A 抽出零枚还自称撞平），
#   所以这里留一条自述串：三枚 12 位 sha 按 core/cli/wrapper 序、字节随文、态写 reuse。
say "  沿用出货账（尺=$0 §3 四路：痕 $ART199LOG × 跨腿 $CLOSELOG × 清单 $SUMS × 盘上实算 ＋ 常量三锚）：起点 core=$CORE12 cli=$CLI12 wrapper=$WRAP12｜字节 core=$BYT_C cli=$BYT_L wrapper=$BYT_W（尺=stat -c%s）｜态=reuse 零构建｜mtime 早于起表 $NMT／$NART 枚"
say "  配对区 ok：$NART 枚，每枚自报 sha12 == 完整 sha256 前 12 位（尺名=逐枚串前缀比对）"
NPREFX=0
for f in "${ARTS[@]}"; do
  [ "${FULL[$f]:0:12}" = "${SHA12[$f]}" ] || die "$f 的完整 sha256 前 12 位 != 自报 sha12 ⇒ 配对区两列不同源（坑 561）"
  NPREFX=$((NPREFX + 1))
done
[ "$NPREFX" = "$NART" ] || die "配对区前缀自证走了 $NPREFX 枚 ≠ $NART 枚（尺=同环计数）（坑 648①）"

say "== 4) SHA256SUMS 只读（M3：整份 -c 全过，本腿一个字节都不许改）=="
lnsums=$(wc -l < "$SUMS")
(cd "$ARTDIR" && sha256sum -c SHA256SUMS > "$O/artcheck200.log" 2>&1) \
  || die "SHA256SUMS 整份校验不过（见 $O/artcheck200.log，实测 tail：$(tail -2 "$O/artcheck200.log" | tr '\n' ' ')）⇒ 清单与盘不联动，包体账作废（红线②）"
SUMS_OK=$(grep -c ': OK$' "$O/artcheck200.log")
[ "$SUMS_OK" = "$lnsums" ] || die "校验 OK 行 $SUMS_OK（尺名=grep -c 整行锚 : OK）≠ 清单行数 $lnsums（尺名=wc -l）⇒ 有行没被校验到或日志截半（坑 648②）"
SUMS_LN=$lnsums
say "  SUMS 只读 ok：$SUMS_OK:$SUMS_LN（尺名随文；开工清单 sha12=$SS0，腿末再取一次撞平）"

say "== 5) 包体账（M4：Δ **必须** 0，不是「与 Δ 逐枚等值」；对照侧先验后拷）=="
[ -s "$LEDGER" ] || die "缺台账 $LEDGER（坑 536）"
[ -s "$LEDGER_TOOL" ] || die "缺 $LEDGER_TOOL（坑 536）⇒ record／chain 没有工具"
mkdir -p "$PRE" || die "建 $PRE 失败（$(ls -ld "$PRE" 2>&1)）"
declare -A PREST
for f in harbor-core-linux-x86_64 miaomeng-cli-linux-x86_64; do
  if [ -e "$PRE/$f" ]; then
    [ -s "$PRE/$f" ] || die "$PRE/$f 零字节 ⇒ 对照侧坏了（坑 536）"
    p12=$(hex12 "$PRE/$f") || die "$PRE/$f 取 sha12 失败（尺=hex12）"
    # 对照侧只能等于**批 196 锚**：沿用批的 pre200 与出货盘本来就同串，这里是防"上一轮把别的件拷进来"。
    [ "$p12" = "${SHA12[$f]}" ] || die "$PRE/$f sha12=$p12 ≠ 出货态 ${SHA12[$f]} ⇒ 对照侧装的不是本批沿用对象；先归因再来（坑 528/649）"
    PREST[$f]=沿用已验
  else
    cp -p "$ARTDIR/$f" "$PRE/$f" || die "对照侧归档 $f 失败"
    cmp -s "$PRE/$f" "$ARTDIR/$f" || die "$f 对照侧刚拷完就与出货盘不同（尺=cmp -s）⇒ 拷贝被中断（坑 536）"
    PREST[$f]=新建留档
  fi
done
PRESTR=$(for f in harbor-core-linux-x86_64 miaomeng-cli-linux-x86_64; do printf '%s=%s ' "$(basename "$f" | cut -c1-4)" "${PREST[$f]}"; done)
DELTA_C=$(( $(stat -c%s "$ARTDIR/harbor-core-linux-x86_64") - $(stat -c%s "$PRE/harbor-core-linux-x86_64") ))
DELTA_L=$(( $(stat -c%s "$ARTDIR/miaomeng-cli-linux-x86_64") - $(stat -c%s "$PRE/miaomeng-cli-linux-x86_64") ))
[ "$DELTA_C" = 0 ] && [ "$DELTA_L" = 0 ] \
  || die "沿用批的 Δ 非 0：core=$DELTA_C cli=$DELTA_L（尺=stat -c%s 两枚各取两次）⇒ 盘上工件与对照侧不同串，本批不成立沿用（M4 硬闸）"
for f in harbor-core-linux-x86_64 miaomeng-cli-linux-x86_64; do
  echo "  $f 旧=$(stat -c%s "$PRE/$f") 新=$(stat -c%s "$ARTDIR/$f") Δ=$(( $(stat -c%s "$ARTDIR/$f") - $(stat -c%s "$PRE/$f") ))" | tee -a "$LOG"
done
# 段差留痕（#25 的可审形状）：沿用批 .text／.cjmetadata 必须逐段 0 差。
for f in harbor-core-linux-x86_64 miaomeng-cli-linux-x86_64; do
  size -A "$ARTDIR/$f" 2>/dev/null | head -40 > "$O/size.new200.$f.txt"
  size -A "$PRE/$f" 2>/dev/null | head -40 > "$O/size.old200.$f.txt"
  nz=$(join -j1 <(awk 'NR>2&&NF{print $1"\t"$2}' "$O/size.old200.$f.txt" | LC_ALL=C sort) \
              <(awk 'NR>2&&NF{print $1"\t"$2}' "$O/size.new200.$f.txt" | LC_ALL=C sort) \
        | awk '{d=$3-$2; if(d!=0) printf "    %-20s %+d\n",$1,d}' | grep -c .); rj=$?
  [ "$rj" = 0 ] || die "join 退出码 $rj（尺=双 <(…) 操作数 + 现取 rc）⇒ 段差对撞没跑成，不许把空输出记成「无漂动」（坑 660/691）"
  [ -s "$O/size.new200.$f.txt" ] || die "$f 的 size -A 现盘读数零字节 ⇒ 段差尺没有输入（坑 536）"
  [ "$nz" = 0 ] || { join -j1 <(awk 'NR>2&&NF{print $1"\t"$2}' "$O/size.old200.$f.txt" | LC_ALL=C sort) \
                        <(awk 'NR>2&&NF{print $1"\t"$2}' "$O/size.new200.$f.txt" | LC_ALL=C sort) \
                      | awk '$3!=$2{printf "    %-20s %+d\n",$1,$3-$2}' | head -6 | tee -a "$LOG"
    die "$f 段差非 0 的段有 $nz 条（尺=join 后逐段 d!=0 计数）⇒ 沿用批不该有任何段变化（M4）"; }
done
say "  对照侧 $PRE（= 批 196 出货态，两枚与出货盘逐字节同）｜形态 ${PRESTR% }（尺=逐枚 [ -e ] 分支，新建侧拷后立即 cmp）"
# 台账：批 197 只补 Δ=0 锚点行。record 只 append 不幂等（坑 667）⇒ 前置零命中、后置恰 NARTBIN 行。
NARTROWS=$(python3 -c 'import sys,os;sys.path.insert(0,sys.argv[1]);import sizeledger as S;print(sum(1 for n in S.ARTIFACTS.values() if os.path.exists(os.path.join(sys.argv[2],n))))' "$(dirname "$LEDGER_TOOL")" "$ARTDIR") \
  || die "现取工件枚数失败（尺=sizeledger.ARTIFACTS 逐件 os.path.exists，dir=$ARTDIR）"
chknum NARTROWS "$NARTROWS"
[ "$NARTROWS" -gt 0 ] || die "现取工件枚数 $NARTROWS ⇒ $ARTDIR 下没有 sizeledger 认得的件名，record 会写空表（先查 ARTDIR 是否指错）"
[ "$NARTROWS" = "$NARTBIN" ] || die "台账枚数 $NARTROWS（尺=sizeledger 名单 ∩ 落盘件）≠ §3 二进枚数 $NARTBIN（尺=按 *-linux-x86_64 计数）⇒ 两份清单分叉，Δ=0 的账没有分母（坑 666/648①）"
PRE_B=$(awk -F, -v b="$BATCH" '$2==b' "$LEDGER" | wc -l)
if [ "$PRE_B" != 0 ]; then
  BK=$O/SIZES.csv.b${BATCH}r
  [ -e "$BK" ] && die "$BK 已存在 ⇒ 备份侧不许二次覆盖（坑 528）；确要再来一轮先把它改名留轮次"
  cp -p "$LEDGER" "$BK" || die "台账备份失败"
  python3 - "$LEDGER" "$BK" "$BATCH" "$NARTROWS" <<'PYL'
import csv, sys, hashlib
led, bak, batch, want = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4])
lines = open(led, encoding='utf-8').read().split('\n')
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
if any(batch == (next(csv.reader([l]))[1] if l.strip() and not l.lstrip().startswith('#') and len(next(csv.reader([l]))) > 1 else '') for l in new):
    raise SystemExit(f"FATAL 摘后仍残留批 {batch} 行 ⇒ 摘不干净，record 会变成 {want*2} 行（坑 648①）")
print("    摘行 ok：摘 %d 条（备份 %s）；台账 sha12 备份 %s → 现 %s" % (
    len(cut), bak, hashlib.sha256(open(bak, 'rb').read()).hexdigest()[:12],
    hashlib.sha256(open(led, 'rb').read()).hexdigest()[:12]))
PYL
  [ $? = 0 ] || die "台账摘行失败 ⇒ 不许在带旧行的台账上再 record（坑 667）"
fi
CHK_B=$(awk -F, -v b="$BATCH" '$2==b' "$LEDGER" | wc -l)
[ "$CHK_B" = 0 ] || die "record 前置批 $BATCH 行实测 $CHK_B 条 ≠ 0（尺=awk -F, 第 2 列计数）⇒ 前置零命中这条闸没闭上（坑 667）"
say "  台账前置：摘除上一轮 $PRE_B 条并复核现取 0 条命中（尺名=awk -F, 第 2 列 ＋ 批号 $BATCH；首轮 $PRE_B=0 时该腿空转是预期）"
LED_G0=$(grep -vc '^#' "$LEDGER"); LED_W0=$(wc -l < "$LEDGER")
NOTE="批 197 沿用腿（非重建）：产品面 src 零字节（改动集现取 $NCHG 件，尺名=git diff/status 并集；src 侧 $CSRC／未提交 $CWT 皆 0），面树双尺并集 $NFVU 件＝200A 入面＋main 注册（时间尺 $NV 件／指纹差 $NFVL 条＝新增 $NFVA＋漂离 $NFVC，尺名=find -newermt × comm/join vs $(basename "$FPRE")）；工件四路撞平批 196 出货态 core=${BYT_C} cli=${BYT_L} wrapper=${BYT_W}（尺名=stat -c%s）；Δ=0 锚点行"
python3 "$LEDGER_TOOL" record --batch "$BATCH" --dir "$ARTDIR" --note "$NOTE" --strict \
  || die "sizeledger record --batch $BATCH 失败（rc=$?）⇒ 包体账锚点没落地（#25），不许收盘"
LED_G1=$(grep -vc '^#' "$LEDGER"); LED_W1=$(wc -l < "$LEDGER")
[ "$LED_G1" = $(( LED_G0 + NARTROWS )) ] || die "台账非注释行 $LED_G0 → $LED_G1（尺名=grep -vc 井号首列，含表头；应 +$NARTROWS）⇒ 工具没按预期追加"
[ "$LED_W1" = $(( LED_W0 + NARTROWS )) ] || die "台账总行数 $LED_W0 → $LED_W1（尺名=wc -l 含 # 头；应 +$NARTROWS）⇒ record 顺手重排了头部（坑 648①）"
lv(){ awk -F, -v B="$1" -v A="$2" '$2==B && $3==A{b=$4; d=$5} END{print b"_"d}' "$LEDGER"; }
ROW_C=$(lv "$BATCH" core); ROW_L=$(lv "$BATCH" cli)
for rowv in ROW_C ROW_L; do
  [ "${!rowv#_}" != "_" ] || die "台账里取不到批 $BATCH 的 $rowv 行（实测 [$rowv]）⇒ record 说写了而反读为空（坑 536/667）"
done
[ "${ROW_C%_*}" = "$BYT_C" ] && [ "${ROW_C#*_}" = 0 ] \
  || die "批 $BATCH core 行反读不符：bytes[${ROW_C%_*}] Δ[${ROW_C#*_}] 期望 [$BYT_C/0]（尺名=awk -F, 第 4/5 列 vs stat -c%s）"
[ "${ROW_L%_*}" = "$BYT_L" ] && [ "${ROW_L#*_}" = 0 ] \
  || die "批 $BATCH cli 行反读不符：bytes[${ROW_L%_*}] Δ[${ROW_L#*_}] 期望 [$BYT_L/0]（尺名=同上）"
LED_Z=0
for a in core cli; do
  r=$(lv "$BATCH" "$a"); [ "${r#*_}" = 0 ] && LED_Z=$((LED_Z + 1))
done
[ "$LED_Z" = "$NARTBIN" ] || die "Δ 现取为 0 的台账行 $LED_Z 条 ≠ 二进枚数 $NARTBIN（尺=逐件 awk 反读）⇒ 有枚的 Δ 没落 0（M4 硬闸，坑 648①）"
say "  台账 ok：$LED_G0 → $LED_G1 含表头非注释行（$LED_W0 → $LED_W1 总行）；Δ 逐枚 0（core ${ROW_C#*_}／cli ${ROW_L#*_}，尺名随文，三把尺互差表头／# 头，不许混引，坑 655）"
python3 "$LEDGER_TOOL" chain > "$O/art200.chain.log" 2>&1
crc=$?
sed 's/^/    /' "$O/art200.chain.log" | tee -a "$LOG"
[ "$crc" = 0 ] || die "sizeledger chain 退出码 $crc（实测 tail：$(tail -2 "$O/art200.chain.log" | tr '\n' ' ')）⇒ 台账有漏记（RED），先补批再谈沿用（坑 625）"
grep -q '^链核结论：无漏记（RED 0 条）$' "$O/art200.chain.log" \
  || die "链核输出里没有『链核结论：无漏记（RED 0 条）』整行（实测末行 [$(tail -1 "$O/art200.chain.log")]）⇒ 工具文案漂了，本腿判据失锚（坑 653：先怀疑尺）"
LIST_PAT='未重建工件而台账无行（合法，但建议补 Δ=0 锚点）：|需锚点（该批工件未变却没有零变化行'
CHAIN_LIST=$(grep -cE "$LIST_PAT" "$O/art200.chain.log")
[ "$CHAIN_LIST" = 2 ] || die "链核缺锚清单行实测 $CHAIN_LIST 行 ≠ 2（尺名=grep -cE 两条行首段锚，不是 grep -c 行数）⇒ 工具文案变了，$BATCH 的探测会静默恒真（坑 638/653）"
CHAIN_GAP=$(grep -E "$LIST_PAT" "$O/art200.chain.log" | grep -oE "(^|[^0-9])$BATCH([^0-9]|$)" | wc -l)
[ "$CHAIN_GAP" = 0 ] || die "record 之后链核仍把批 $BATCH 列进缺锚清单（实测 $BATCH 词元 $CHAIN_GAP 处，尺名=清单行内独立词元计数）⇒ 锚点行没被链核认账（坑 625）"
CHAIN_RED=$(grep -oE 'RED [0-9]+ 条' "$O/art200.chain.log" | tail -1 | grep -oE '[0-9]+' | head -1)
chknum CHAIN_RED "$CHAIN_RED"
[ "$CHAIN_RED" = 0 ] || die "链核 RED 实测 $CHAIN_RED 条 ≠ 0（尺=同一行 grep -oE 现取）⇒ 台账有断档（坑 625）"
say "  链核 ok：RED $CHAIN_RED 条｜清单行 $CHAIN_LIST 条在盘｜批 $BATCH 已退出清单（实测 $CHAIN_GAP，尺名=独立词元计数而非按位置匹配，坑 653）"

say "== 6) 版本串现取比对（旗标是 -v 不是 --version，坑 591）=="
VER=$(run "\"$ARTDIR/miaomeng-cli-linux-x86_64\" -v 2>&1 | head -1")
case "$VER" in
  "Mihomo Meta "*) : ;;
  *) die "版本串读数异常：[$(cslice "$VER" 60)]（须以 Mihomo Meta 空格开头）⇒ 工件被换或 -v 行为变了";;
esac
NVHIT=$(grep -cE '^  版本串命中：Mihomo Meta ' "$ART199LOG")
[ "$NVHIT" = 1 ] || die "art199.log 的『版本串命中』行实测 $NVHIT 条 ≠ 1（尺=grep -cE 行首锚）⇒ 批 196 的版本锚没有原件可引（坑 587/648②）"
VER199=$(grep -m1 -E '^  版本串命中：' "$ART199LOG" | sed -E 's/^  版本串命中：//')
[ -n "$VER199" ] || die "从 art199.log 抽出的版本串为空（抽取式没落点，实测行 [$(cslice "$(grep -m1 -E '^  版本串命中：' "$ART199LOG")" 60)]）（坑 653）"
if [ "$VER" = "$VER199" ]; then VER_ST=SAME; else VER_ST=DIFF; fi
[ "$VER_ST" = SAME ] || die "版本串与批 196 不等：现取[$(cslice "$VER" 50)] vs 痕[$(cslice "$VER199" 50)] ⇒ 同一枚 sha 却换了版本串，串与件对不上，沿用证伪（坑 561）"
say "  版本串命中且与批 196 痕同串（$VER_ST，尺=runuser 现取 vs $ART199LOG 整行锚定抽取）：$VER"

say "== 7) 台架↔仓内同源对拍（M5：只撞不拷——cp 之后再 cmp 是恒真自证，坑 668）=="
CPAIRS=$(python3 -c 'import re,sys
s=open(sys.argv[1],encoding="utf-8").read()
m=re.search(r"^PAIRS=\((.*?)\)", s, re.S|re.M)
if not m: raise SystemExit("NOPAIRS")
print(" ".join(re.findall(r"[A-Za-z0-9_]+\.(?:sh|py)", m.group(1))))' "$BENCH_CLOSE") || die "从 $BENCH_CLOSE 现取 PAIRS 失败（尺=python 配对 PAIRS=(…) 段 + 词元抽取）⇒ 数组形变了（坑 653）"
[ -n "${CPAIRS:-}" ] || die "现取 PAIRS 为空 ⇒ 抽取式没落点，本腿不许退化成只信 SYNC（坑 638）"
SYNCDECL=$(printf '%s\n' $SYNC | grep -c .)
PAIR_WANT=$(printf '%s\n' $CPAIRS | grep -c .)
SYNC1=$(printf '%s\n' $SYNC | LC_ALL=C sort)
PAIRS1=$(printf '%s\n' $CPAIRS | LC_ALL=C sort)
SYNCDIFF=$(LC_ALL=C comm -3 <(printf '%s\n' "$SYNC1") <(printf '%s\n' "$PAIRS1") | grep -c .); rxc=$?
[ "$rxc" = 0 ] || die "comm 退出码 $rxc（尺=双 <(…) 操作数 + 现取 rc）⇒ 清单对撞没跑成，不许拿空输出当一致（坑 660/691）"
[ -n "$SYNC1" ] && [ -n "$PAIRS1" ] || die "清单对撞的输入为空（SYNC $SYNCDECL 条／PAIRS $PAIR_WANT 条）⇒ 抽取式没落点（坑 660）"
[ "$SYNCDIFF" = 0 ] || die "本腿 SYNC 与 close200 的 PAIRS 不同名（差集实测 $SYNCDIFF 项：$(LC_ALL=C comm -3 <(printf '%s\n' "$SYNC1") <(printf '%s\n' "$PAIRS1") | tr '\n' ' ')）⇒ 两份清单分叉，覆盖账有洞（坑 666）"
[ "$SYNCDECL" = "$PAIR_WANT" ] || die "SYNC 实测 $SYNCDECL 件 ≠ PAIRS $PAIR_WANT 件（尺=两份清单各自词元计数）⇒ 上面 comm 已过而枚数不等，说明有重名（坑 648①）"
SYNC_N=0; PAIR_OK=0; PAIRMISS=""
for f in $SYNC; do
  SYNC_N=$((SYNC_N + 1))
  [ -f "$GG/$f" ] || { PAIRMISS="$PAIRMISS $f(仓内缺)"; continue; }
  [ -f "$G/$f" ] || { PAIRMISS="$PAIRMISS $f(台架缺)"; continue; }
  if cmp -s "$GG/$f" "$G/$f"; then
    rs=$(hex12 "$GG/$f"); bs=$(hex12 "$G/$f")
    [ "$rs" = "$bs" ] || { PAIRMISS="$PAIRMISS $f(sha 不合)"; continue; }
    PAIR_OK=$((PAIR_OK + 1))
    say "  对拍 $f sha12=$bs 仓内==台架（尺名=cmp -s ＋ hex12 双验）"
  else
    PAIRMISS="$PAIRMISS $f(仓内 $(hex12 "$GG/$f")／台架 $(hex12 "$G/$f"))"
  fi
done
[ "$SYNC_N" = "$SYNCDECL" ] || die "对拍循环实走 $SYNC_N 件 ≠ 清单 $SYNCDECL 件（尺=词元计数 vs 循环计数）⇒ 有件没进循环（坑 648①）"
[ -z "$PAIRMISS" ] || die "台架↔仓内不同字节：$PAIRMISS（尺=逐件 cmp -s ＋ sha12 两侧现取）⇒ 本腿不 cp（M5），先归因哪侧是权威再来（坑 542/668）"
[ "$PAIR_OK" = "$PAIR_WANT" ] || die "同字节 $PAIR_OK 件 ≠ 清单 $PAIR_WANT 件（尺=两处独立计数）⇒ 有件静默没验（坑 648①）"
say "  对拍 ok：$PAIR_OK／$PAIR_WANT 件逐字节同（尺名=cmp -s ＋ hex12；本腿不拷，回灌由收盘提交前的人工 cp -p 完成后由 close 腿再验）"

say "== 8) 落点越界闸覆盖账（M7：清单按批重列，枚数现取，缺闸件须有坑账点名）=="
# 本批在用 shell 尺件十件：链序四件（step200／close200／art200／snap200）＋ 反证与扫测三件
#   （teeth200a／sweep200／canary200）＋ 定案与根治两件（probe200／chglist）＋ 零改动旁证 order191。
CHAINSH=${ART200_CHAINSH:-"step200.sh close200.sh art200.sh snap200.sh teeth200a.sh sweep200.sh canary200.sh probe200.sh chglist.sh order191.sh"}
inpairs(){ case " $CPAIRS " in *" $1 "*) return 0 ;; esac; return 1; }
GATE_N=0; GATE_MISS=0; MISSLIST=""; NOTP=0
for f in $CHAINSH; do
  p="$G/$f"
  [ -f "$p" ] || die "在用链件清单里的 $f 不在台架盘（尺名=逐件 [ -f ]）⇒ 清单与实有脱节，覆盖账无从谈起（坑 638）"
  inpairs "$f" || { say "  FATAL $f 在 CHAINSH 却不在 close200 的 PAIRS（现取 $PAIR_WANT 件）⇒ 两份清单分叉（坑 666）"; NOTP=$((NOTP + 1)); }
  GATE_N=$((GATE_N + 1))
  cg=$(grep -cE '落点越界|落点不在台架' "$p")
  [ "$cg" -gt 0 ] || { GATE_MISS=$((GATE_MISS + 1)); MISSLIST="$MISSLIST $f"; }
done
[ "$NOTP" = 0 ] || die "在用 shell 链件有 $NOTP 件不在 PAIRS 现取清单里（尺名=逐件 case 成员判定）⇒ 覆盖账与对拍账不同源（坑 666）"
NCHAINSH=$(printf '%s\n' $CHAINSH | grep -c .)
[ "$GATE_N" = "$NCHAINSH" ] || die "链件循环实走 $GATE_N 件 ≠ 清单词元 $NCHAINSH 件（尺=两条计数互撞）⇒ 有件静默跳过（坑 648①）"
[ "$GATE_MISS" = 0 ] || die "落点越界闸缺件 $GATE_MISS 条[$MISSLIST]（尺=逐件 grep -cE 两形并查）⇒ 先补闸再来；确要豁免须写进坑账并在下面点名（坑 666/638）"
NPYNON=$((PAIR_WANT - GATE_N))
say "  落点越界闸实测：在用 shell 链件 $GATE_N 条（尺名=清单逐件 [ -f ] 计数）｜缺 $GATE_MISS 条｜非 shell 尺件 $NPYNON 件（尺=PAIRS 现取 $PAIR_WANT − shell $GATE_N，python 尺件的落点由调用方显式传参，不设本闸）"

say "== 9) 零构建自证 + 在线件收盘复验（红线①，真正有牙的是收盘那次）=="
NBUILD=$( { ls -1 "$O"/art200-*.log 2>/dev/null; find "$O/art200" -maxdepth 1 -type f 2>/dev/null; } | grep -c .)
[ "$NBUILD" = 0 ] || die "本腿留下构建痕 $NBUILD 件（尺=ls \$O/art200-*.log ∪ find \$O/art200 计数）⇒ 沿用腿里混进了重建逻辑，分型与主张矛盾（M1，坑 651）"
ON1=$(online_fp)
[ "$ON1" = "$ON0" ] || die "在线 $ONLINE 在本腿期间变了（$ON0 → $ON1）⇒ 撞红线①：绝不碰在线 harbor-core"
ONLINE_ST=SAME
[ "$ON1" = "$ON0" ] || ONLINE_ST=CHANGED
SS1=$(hex12 "$SUMS") || die "腿末 SHA256SUMS sha12 取形失败（尺=hex12）"
[ "$SS1" = "$SS0" ] || die "SHA256SUMS 在本腿期间被改（$SS0 → $SS1，尺=hex12 两次）⇒ 红线②：本腿是只读腿（M3）"
SUMS_ST=UNCHANGED
[ "$SS1" = "$SS0" ] || SUMS_ST=CHANGED
# 树指纹复验：出货内容 == §2 验过的那棵树（构建没跑，所以这条必须零漂）。
bad=0; nchk=0
while read -r s f; do
  [ -n "${s:-}" ] || continue
  nchk=$((nchk + 1))
  cur=$(hex12 "$f") || { bad=$((bad + 1)); continue; }
  [ "$cur" = "${s:0:12}" ] || { say "  FATAL $f 与 $MAN200 不符（$cur vs ${s:0:12}）"; bad=$((bad + 1)); }
done < "$MAN200"
[ "$bad" = 0 ] || die "腿期间树被动过 $bad 处（尺名=盘内 $nchk 条逐件 hex12）⇒ 出货内容 ≠ 收盘被验内容（坑 636）"
[ "$nchk" = "$MAN_N" ] || die "复验走了 $nchk 条 ≠ 起点盘 $MAN_N 条（尺=两处独立计数）⇒ 有行没进循环（坑 648①）"
say "  零构建痕 $NBUILD 条｜在线件指纹复验 OK（$ON1 与开工前逐字同）｜SUMS 腿前后 $SS0==$SS1｜树指纹复验 ok（$nchk 条逐字节同）"

say "== 判定行冻结与打印（M6：现值表由 apj 逐槽推入，终局反抽再撞一次）=="
[ "$NFB" = 0 ] || die "前置兜底痕 $NFB 行还在就打印判定行 ⇒ 判定行会替断链记绿（坑 561）"
[ "$CSRC" = 0 ] || die "src 侧件数 $CSRC ≠ 0（尺=§1 前缀过滤）⇒ 沿用腿的前提已破，改走重建腿"
[ "$CWT" = 0 ] || die "未提交态 src 侧 $CWT ≠ 0（尺=§1 同环）⇒ 盘上树不干净（坑 637）"
[ "$MAN_BAD" = 0 ] || die "起点盘不符 $MAN_BAD 处仍活着就打印 ⇒ §2 的闸被绕过了（假白名单，坑 638）"
NWAIT=$nw
JA=()
apj(){ JA+=("$1"); }
# 顺序**必须**与 SPECS 逐槽对齐（坑 692）：每行注释标出对应段。
# 段 2 前置（2）
apj "$NFB"; apj "$NWAIT"
# 段 3 改动集（4）
apj "$NCHG"; apj "$BASEC"; apj "$CSRC"; apj "$CWT"
# 段 4 起点盘（5）
apj "$MAN_N"; apj "$MAN_RE"; apj "$MAN_BAD"; apj "$F200A"; apj "$TRSHA"
# 段 5 工件四路（5）
apj "$NART"; apj "$NXL"; apj "$CORE12"; apj "$CLI12"; apj "$WRAP12"
# 段 6 mtime／零构建（2）
apj "$NMT"; apj "$NBUILD"
# 段 7 SUMS 只读（3）
apj "$SUMS_OK"; apj "$SUMS_LN"; apj "$SUMS_ST"
# 段 8 包体账（7）
apj "$NARTBIN"; apj "$BYT_C"; apj "$BYT_L"; apj "$BYT_W"; apj "$LED_G0"; apj "$LED_G1"; apj "$LED_Z"
# 段 9 链核（3）
apj "$CHAIN_RED"; apj "$CHAIN_GAP"; apj "$CHAIN_LIST"
# 段 10 版本串（1）
apj "$VER_ST"
# 段 11 对拍（3）
apj "$PAIR_OK"; apj "$PAIR_WANT"; apj "$SYNC_N"
# 段 12 落点闸（2）
apj "$GATE_N"; apj "$GATE_MISS"
# 段 13 在线件（1）
apj "$ONLINE_ST"
# 段 14 SYNC 同源（2）
apj "$SYNCDECL"; apj "$SYNCDIFF"
[ "${#JA[@]}" = "$NSPC" ] || die "现值表实测 ${#JA[@]} ≠ 槽位表 $NSPC（尺=数组长度）⇒ 加槽只加了一侧（坑 692/648①）"
for _a in "${JA[@]}"; do
  case "$_a" in *'%'*) die "现值表词元含百分号（[$_a]）⇒ 会污染 printf 格式串（坑 669）";; esac
  [ -n "$_a" ] || die "现值表有空词元（位 ${#JA[@]} 附近）⇒ 上游某格没赋上值，判定行会整体左移（坑 711/536）"
done
tcheck JA "判定行现值表" || die "槽位表在现值上不成立 ⇒ 判定行不配打印（坑 646/692）"
NSEGN=$(awk -F'｜' '{print NF}' <<<"$(jbuild "${JA[@]}")")
[ "$NSEGN" = "$NSEGD" ] || die "判定行段数 $NSEGN ≠ 样板 $NSEGD（尺=awk -F'｜' NF）⇒ 有段没填或被截断（坑 648②）"
JLINE=$(jbuild "${JA[@]}")
case "$JLINE" in *$'\n'*) die "判定行含换行 ⇒ 会被 grep -cE 行首锚读成两条（坑 648②）";; esac
read -r -a JT <<<"$(jextract "$JLINE")"
[ "${#JT[@]}" = "$NSPC" ] || die "判定行反抽 ${#JT[@]} 词元 ≠ 槽位表 $NSPC（尺=同一模板的抽取尺）⇒ 尺与文案脱钩（坑 711）"
tcheck JT "判定行反抽" || die "反抽出的词元不合槽形 ⇒ 抽取错位（坑 692）"
declare -A JV
for i in $(seq 0 $((NSPC - 1))); do
  [ "${JT[$i]}" = "${JA[$i]}" ] || die "反抽第 $((i + 1)) 槽（${VNAMES[$i]}）抽到 [${JT[$i]}] ≠ 现值 [${JA[$i]}] ⇒ 判定行印的与量的不是一份（坑 662/711）"
  JV[${VNAMES[$i]}]=${JT[$i]}
done
# 恒等式在**反抽串**上再算一遍（不是在被打印的变量上）：槽位错位、写死数字、整体左移都能当场抓住。
{ [ "$((JV[NFB]))" = 0 ] && [ "$((JV[CSRC]))" = 0 ] && [ "$((JV[CWT]))" = 0 ] \
  && [ "$((JV[MAN_RE]))" = "${JV[MAN_N]}" ] && [ "$((JV[MAN_BAD]))" = 0 ] \
  && [ "$((JV[NART]))" = "${JV[NXL]}" ] && [ "$((JV[NMT]))" = "${JV[NART]}" ] \
  && [ "$((JV[NBUILD]))" = 0 ] && [ "$((JV[SUMS_OK]))" = "${JV[SUMS_LN]}" ] \
  && [ "$((JV[NARTBIN] + 1))" = "${JV[NART]}" ] && [ "$((JV[LED_Z]))" = "${JV[NARTBIN]}" ] \
  && [ "$((JV[LED_G1] - JV[LED_G0]))" = "${JV[NARTBIN]}" ] \
  && [ "$((JV[CHAIN_RED]))" = 0 ] && [ "$((JV[CHAIN_GAP]))" = 0 ] && [ "${JV[CHAIN_LIST]}" = 2 ] \
  && [ "${JV[PAIR_OK]}" = "${JV[PAIR_WANT]}" ] && [ "${JV[SYNC_N]}" = "${JV[PAIR_WANT]}" ] \
  && [ "${JV[SYNCDECL]}" = "${JV[PAIR_WANT]}" ] && [ "$((JV[SYNCDIFF]))" = 0 ] \
  && [ "$((JV[GATE_MISS]))" = 0 ] && [ "$((JV[GATE_N]))" -le "${JV[PAIR_WANT]}" ] \
  && [ "${JV[VER_ST]}" = SAME ] && [ "${JV[SUMS_ST]}" = UNCHANGED ] && [ "${JV[ONLINE_ST]}" = SAME ]; } \
  || die "判定行恒等式在反抽侧不成立：兜底 ${JV[NFB]}、src ${JV[CSRC]}／${JV[CWT]}、盘 ${JV[MAN_RE]}≟${JV[MAN_N]} 不符 ${JV[MAN_BAD]}、工件 ${JV[NART]}≟跨腿 ${JV[NXL]}≟mtime ${JV[NMT]}、构建痕 ${JV[NBUILD]}、SUMS ${JV[SUMS_OK]}≟${JV[SUMS_LN]}、二进 ${JV[NARTBIN]}＋1≟${JV[NART]}、台账行差 $((JV[LED_G1] - JV[LED_G0]))≟Δ0 枚 ${JV[LED_Z]}、链核 ${JV[CHAIN_RED]}／${JV[CHAIN_GAP]}／${JV[CHAIN_LIST]}、对拍 ${JV[PAIR_OK]}／${JV[PAIR_WANT]}／${JV[SYNC_N]}／${JV[SYNCDECL]}、闸缺 ${JV[GATE_MISS]}、词形 ${JV[VER_ST]}／${JV[SUMS_ST]}／${JV[ONLINE_ST]}（坑 662/648①）"
# 反抽↔现盘再取一次（打破"印什么抽什么"的同源自证，坑 668）：下面几把都是重新落盘取值。
[ "${JV[CORE12]}" = "$(hex12 "$ARTDIR/harbor-core-linux-x86_64")" ] \
  || die "判定行 core 锚 [${JV[CORE12]}] ≠ 现盘重取（尺=hex12 二次）⇒ 出货件在判定行装配期间被换（坑 662）"
[ "${JV[CLI12]}" = "$(hex12 "$ARTDIR/miaomeng-cli-linux-x86_64")" ] \
  || die "判定行 cli 锚 [${JV[CLI12]}] ≠ 现盘重取（尺=hex12 二次）（坑 662）"
[ "${JV[WRAP12]}" = "$(hex12 "$ARTDIR/miaomeng-cli")" ] \
  || die "判定行 wrapper 锚 [${JV[WRAP12]}] ≠ 现盘重取（尺=hex12 二次）（坑 662）"
[ "${JV[BYT_C]}" = "$(stat -c%s "$ARTDIR/harbor-core-linux-x86_64")" ] || die "判定行 core 字节 [${JV[BYT_C]}] ≠ 现盘重取（尺=stat -c%s 两次）（坑 662）"
[ "${JV[BYT_L]}" = "$(stat -c%s "$ARTDIR/miaomeng-cli-linux-x86_64")" ] || die "判定行 cli 字节 [${JV[BYT_L]}] ≠ 现盘重取（坑 662）"
[ "${JV[BYT_W]}" = "$(stat -c%s "$ARTDIR/miaomeng-cli")" ] || die "判定行 wrapper 字节 [${JV[BYT_W]}] ≠ 现盘重取（坑 662）"
[ "${JV[MAN_N]}" = "$(grep -c . "$MAN200")" ] || die "判定行起点盘条数 [${JV[MAN_N]}] ≠ 落盘现取（尺=grep -c . 两次）⇒ §2 之后盘被动过（坑 528/662）"
[ "${JV[F200A]}" = "$(hex12 "$FACE200")" ] || die "判定行 200A sha [${JV[F200A]}] ≠ 现盘重取（尺=hex12）⇒ 面件在腿期间被改（坑 662）"
[ "${JV[TRSHA]}" = "$(hex12 "$REPO/$TR1")" ] || die "判定行 transport sha [${JV[TRSHA]}] ≠ 现盘重取（尺=hex12）⇒ 产品在收盘期间被动过（坑 662/668）"
[ "${JV[SUMS_ST]}" = UNCHANGED ] || die "判定行清单态 [${JV[SUMS_ST]}] ≠ UNCHANGED（尺=§9 腿末 hex12 两读）⇒ 只读腿改了 SUMS（红线②）"
RP_OK=0
for f in $SYNC; do cmp -s "$GG/$f" "$G/$f" && RP_OK=$((RP_OK + 1)); done
[ "${JV[PAIR_OK]}" = "$RP_OK" ] || die "判定行对拍枚数 [${JV[PAIR_OK]}] ≠ 打印前重跑实测 $RP_OK（尺=cmp -s 两次）⇒ §7 之后有链件被动过（坑 662/668）"
[ "$(online_fp)" = "$ON0" ] || die "判定行在线件态说 SAME 而打印前重取已变（$ON0 → $(online_fp)）⇒ 撞红线①（坑 662）"
[ "${#JV[BASEC]}" = 7 ] || die "判定行提交界词形 ${#JV[BASEC]} ≠ 7（尺=与 git rev-parse --short 同形）（坑 655）"
[ "${JV[BASEC]}" = "$(git -C "$REPO" rev-parse --short "$BASE")" ] || die "判定行提交界 [${JV[BASEC]}] ≠ 打印前 git 重取（尺=同一提交两次短写）⇒ 起点被换（坑 651）"
say "  前置点名通过（判定行四侧同数 $NPCT/$NSPC/$NDJ/$PSUM、$NSEGD 段 $PRULN 把尺｜产品面 src $CSRC 件／未提交 $CWT 件／面树 时间尺 $NV 件·双尺并集 $NFVU 件｜起点盘 $MAN_N 条复验 $MAN_RE 件不符 $MAN_BAD 处｜工件 $NART 枚四路（痕／跨腿／清单／盘上）＋常量｜Δ 现取 0 的 $LED_Z 枚｜对拍 $PAIR_OK／$PAIR_WANT 件｜闸缺 $GATE_MISS 件）"
say "$JLINE"
grep -q '^ART200: OK ' "$LOG" || { echo "FATAL 判定行没落盘（坑 179③）LOG=$LOG"; exit 1; }
NFJ=$(grep -cE '^ART200: OK ' "$LOG")
[ "$NFJ" = 1 ] || die "落盘后判定行实测 $NFJ 条 ≠ 1（尺=grep -cE 行首锚）⇒ 同一日志写了两轮（坑 648②）"
NFB9=$(grep -cE '^ART200: NEEDS-LOOK|^ART200: FAIL|ABORT' "$LOG")
[ "$NFB9" = 0 ] || die "本腿日志同时含兜底痕 $NFB9 行 ⇒ 与判定行并存即作废（坑 561）"
say "  （BUILDINFO/README 要抄的唯一出处：harbor-core-linux-x86_64 sha256 ${FULL[harbor-core-linux-x86_64]}；  miaomeng-cli-linux-x86_64 sha256 ${FULL[miaomeng-cli-linux-x86_64]}；别凭记忆填）"
say "  （下批锚源提示：本腿是沿用腿 ⇒ **没有**『漂移实测 nch=』箭头行；下一批若要读 art200.log，通道 A 得换成本腿的『沿用出货账（尺=』行（起点 core=／cli=／wrapper= 三枚）＋配对区两列，照抄重建腿那条尺会命中 0 行而永红，坑 651/653）"
chown zen:zen "$LOG" "$O/artcheck200.log" "$O/art200.chain.log" "$O/size."*200.*.txt "$O/tree200.manifest.art" "$LEDGER" "$PRE" 2>/dev/null
DONE=1
echo done
