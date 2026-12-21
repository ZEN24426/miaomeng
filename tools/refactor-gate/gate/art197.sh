#!/bin/bash
# 批 194 工件腿（脚本号 = 批号 + 3 ⇒ 197）：**重建腿**——重建三工程 → 落 artifacts/beta1 →
#   重算 SHA256SUMS → 包体账（#25）→ 台架回灌 → 出可填 BUILDINFO/README 的新 sha。
#
# 为什么本批是重建而不是沿用：src 动了**两件**（挂账 #176 补牙 C 档：ssh.cj 的会话生命周期 seam 改宽
#   numstat +15/-9、transport.cj 的 IsClosed 侧 +18/-5，合计净 +19 行 = lines 128090->128109），
#   且改的是可执行形状不是注释 ⇒ AGENTS 出货口径「工件必须重建」。批 190/191/193 那三条沿用腿
#   （art193/art194/art196）的前提是 src 零字节，本批前提不成立，绝不许沿用批 193 的三枚旧 sha 充数。
#
# fork 自 gate/art192.sh（280 行，批 189 重建腿）+ 借 gate/art196.sh（批 193 沿用腿）的两把尺：
#   工件区两行配对状态机（art196.sh:178）与 §5b 落点越界闸覆盖账（art196.sh:352）。
# 相对 art192 的变更点（逐条带出处，别把批 189 的历史叙事当本批证据）：
#   K1 方向判据换向：批 189 是注释-only ⇒ 漂/不漂两向合法（art192.sh:12 的 G4）；本批动了逻辑 ⇒
#      **零漂即 FATAL**（工件没吃到改动 = 构建没真跑或落点错），单侧漂离允许但必须逐侧归因并写进判定行。
#   K2 前置三件：STEP197 + REBASE197 + CLOSE197 各恰 1 条判定行，且 abrt/NEEDS-LOOK 计数为 0
#      （rebase 腿是批 192 起链序里的基线重定腿，坑 636；它排在 close 之前，坑 649）。
#   K3 起点指纹盘改用**本批 close197 §6 新建的 records/tree197.manifest**：条数由现取（不得写死 44），
#      并断言它 ⊇ tree196（批 193 固化，现盘 59 条）且含本批全部改动件（挂账 #179 的覆盖账口径；
#      art192 当年写死 28 条，本件不抄；本批改动件是两件 src + 一面 + 一份 main.cj 注册，逐件点名）。
#   K4 出货锚一律现取（坑 587/651）：批 193 的三枚 sha 不抄进本件，从 $O/art196.log 的配对区现抽，
#      且验"自报 sha12 == 完整 sha256 前 12 位"的自洽闸（防拼行，坑 561）。
#   K5 台账 Δ 允许非零（本批动了代码），但必须与 stat -c%s 实差逐枚等值 + 段差不许 NA +
#      record 前置零命中 / 后置恰 2 行（坑 667 幂等）+ chain 清单里批 194 词元必须转 0（坑 625/666）。
#   K6 §5b 的在用链件清单**按批重列**（坑 666）：批 193 清单里的 nc196.sh 在本批根本不存在（本批没有 nc
#      腿，反证腿叫 teeth197a），照抄就是拿不存在的件当覆盖。清单逐件 [ -f ] 现取，
#      缺闸件必须能在坑账里 grep 到点名，且点名落在坑 666 节内。
#   K7 台架回灌列**本批真改动的五件链**（step197/rebase197/close197/art197/teeth197a），外加 order191.sh
#      作零改动旁证——它本批一字未动，列进来是为了让它换 sha 时当场红（而不是"没列所以没人管"）；
#      枚数由清单实测计数，判定行里的件数不许写死。回灌前后各记一次 sha12，逐件 cmp -s 验等值。
#
# 三条红线一条不省：
#   ① 绝不碰在线 harbor.service / build-linux/harbor-core ⇒ build-core-cj.sh 传显式输出目录 +
#      readlink 校验落点 + 在线件 sha|mtime 指纹开工/收盘双验（真正有牙的是收盘那次，坑 621）。
#   ② SHA256SUMS 是整份清单：只替换变更件行、余行逐行保留，改完 sha256sum -c 全过 + 行数不变 +
#      行数差 == 2 × 变更件数（G5 口径，随批现取，不写死 4）。
#   ③ 包体账对照侧先 cp 到 artifacts/pre197（已存在即拒开工，坑 528）；size -A 逐段对比，NA 即 FATAL。
# 纪律：sha12 = sha256sum|cut -c1-12 且取完验形（坑 655）；计数一律现取（坑 648①）；整行锚定 +
#   单值断言（坑 648②）；判定行开局往返自校 + 打印前反抽与现取撞平（坑 672/662/668）；守卫先于副作用
#   （root → 落点越界 → flock → 才 mkdir/:>LOG，坑 656/179）；构建成功只认 cjpm build success 恰 1（坑 469）；
#   root 启动、构建经 runuser zen（坑 529），输出目录必须 zen 可写（坑 541）；编译过而落盘失败分开报（坑 593）；
#   版本旗标是 -v（坑 591）；多流比较禁双 here-string（坑 660）；正则字符类内不出现非 ASCII（坑 664）。
set -u
export LC_ALL=C
[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
EXPECT=${ART197_EXPECT:-/home/zen/cjtmp}
G=${G:-/home/zen/cjtmp/gate}
O=${O:-$G/out}
case "$O" in
  "$EXPECT"/*) : ;;
  *) echo "FATAL 落点越界（坑 656）O=$O 不在前缀 $EXPECT 内；要换台架请同行前缀赋值 G=/tmp/…（本腿产物全由 \$O 派生）"; exit 1 ;;
esac
exec 9>/tmp/art197.lock
flock -n 9 || { echo "FATAL 已有另一条 art197 持锁 ⇒ 坑 435 不许并发"; exit 1; }
mkdir -p "$O"; LOG=$O/art197.log; : > "$LOG"
say(){ printf '%s\n' "$*" | tee -a "$LOG"; }
die(){ say "ART197: FAIL $*"; DONE=1; exit 1; }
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
trap 'rc=$?; [ "$DONE" = 1 ] || say "ART197: NEEDS-LOOK（收尾未通过，红因见上方 FAIL/FATAL 行，坑 561）rc=$rc"' EXIT
T0=$(date +%s)

MM=${MM:-/home/zen/MiaoMeng}
REPO=$MM/miaomeng
GG=$REPO/tools/refactor-gate/gate
REC=$REPO/tools/refactor-gate/records
GST=$REPO/tools/refactor-gate/stage
ART=$MM/artifacts/beta1
LEDGER=$MM/tracking/SIZES.csv
LEDGER_TOOL=$MM/tracking/tools/sizeledger.py
ISSF=$MM/tracking/ISSUES.md
PRE=$MM/artifacts/pre197
BUILD=${BUILD:-$O/art197}          # 显式输出目录（绝不用 build-core-cj.sh 的默认 build-linux，红线①）
MAN197=${MAN197:-$REC/tree197.manifest}
MAN196=${MAN196:-$REC/tree196.manifest}
ART196LOG=$O/art196.log
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }
# src 改动集现取（坑 648①：件名与 numstat 一律不许写死——写死的值是"上一批的锚"，换批不报错就是假锚）。
#   尺名=git diff --numstat HEAD -- src 的行数与逐行三列；binary 行的加减列是 "-"，被数字校验当场拦下。
#   本批动了**两件**（#176 补牙 C 档：seam 改宽要同时动适配器与 transport），故逐件点名而非只取首行；
#   件序由 git 的字母序给出（adapter/… 在 transport/… 之前），换序即锚不匹配当场红，不会静默换位。
NUMSRC=$(git -C "$REPO" diff --numstat HEAD -- src)
NSRC=$(printf '%s\n' "$NUMSRC" | grep -c .)
SRC1=$(printf '%s\n' "$NUMSRC" | awk 'NR==1{print $3}')
SRC2=$(printf '%s\n' "$NUMSRC" | awk 'NR==2{print $3}')
ADD1=$(printf '%s\n' "$NUMSRC" | awk 'NR==1{print $1}')
DEL1=$(printf '%s\n' "$NUMSRC" | awk 'NR==1{print $2}')
ADD2=$(printf '%s\n' "$NUMSRC" | awk 'NR==2{print $1}')
DEL2=$(printf '%s\n' "$NUMSRC" | awk 'NR==2{print $2}')
NADD=$((ADD1 + ADD2)); NDEL=$((DEL1 + DEL2)); NNET=$((NADD - NDEL))
[ "$NSRC" = "${WANT_NSRC:-2}" ] || die "src 改动件实测 $NSRC ≠ 期望 ${WANT_NSRC:-2}（尺=git diff --numstat HEAD -- src 行数）⇒ 本腿的按件点名前提断了，先回填 WANT_NSRC 再跑（坑 648①）"
[ "$SRC1" = "${EXPECT_SRC1:-src/adapter/outbound/ssh.cj}" ] || die "src 首件现取 [$SRC1] ≠ 锚 ${EXPECT_SRC1:-src/adapter/outbound/ssh.cj} ⇒ 工件/包体账按这件点名，换件必须先改尺（坑 651）"
[ "$SRC2" = "${EXPECT_SRC2:-src/transport/ssh/transport.cj}" ] || die "src 次件现取 [$SRC2] ≠ 锚 ${EXPECT_SRC2:-src/transport/ssh/transport.cj}（尺同上，坑 651）"
[ -n "$SRC1" ] && [ -n "$SRC2" ] || die "numstat 前两行取不到件名（实测 [$NUMSRC]）⇒ 改动集不足两件，本批不该走两件点名形"
for _v in ADD1 DEL1 ADD2 DEL2; do
  case "${!_v}" in ""|*[!0-9]*) die "numstat 列非数字 $_v=[${!_v}]（尺=awk 逐行第 1/2 列，binary 行会是 '-'）";; esac
done
# 净额与 lines 账当场撞一次：起点 lines 是 AGENTS 批 193 锚，两把尺不同源（numstat 来自 git、lines 来自 cat|wc）。
LINES0=${LINES0:-128090}
LINES1=$(find "$REPO/src" -name '*.cj' -print0 | xargs -0 cat | wc -l)
chknum LINES1 "$LINES1"
[ $((LINES1 - LINES0)) = "$NNET" ] || die "lines 现算 $LINES1 − 起点 $LINES0 = $((LINES1 - LINES0)) ≠ numstat 净额 $NNET（尺=+$ADD1/-$DEL1 与 +$ADD2/-$DEL2）⇒ 要么还有第三件没进改动集，要么 wc -l 口径漂了（坑 637/648①）"
BASE=${ART197_BASE:-19b4e6b}       # 批 194 起点（批 193 收盘提交 19b4e6b，AGENTS 批 193 锚段）
VFACEROOT=${VFACEROOT:-/home/zen/MiaoMeng/verify}
FACE197=$VFACEROOT/src/t_sshsess197.cj
SHA_SSH=${SHA_SSH:-dcd49fda299e}   # 批 194 终点形 ssh.cj（250 行）
SHA_TR=${SHA_TR:-20277c90e98b}     # 批 194 终点形 transport/ssh/transport.cj
SHA197=${SHA197:-d637fd3fa2b2}     # 新面 197A（506 行 / 20 条 / 分组 3-4-3-4-3-3）

# ---- 判定行：单一模板 + 开局往返自校（坑 672，与 step197/close197/rebase197/teeth197a 同构）----
JTMPL='ART197: OK 重建腿（src 动了 %s 件 = %s + %s，numstat +%s/-%s 与 +%s/-%s，净额 %s）｜前置三腿判定行各 1 条（STEP197/REBASE197/CLOSE197，兜底痕 %s）｜起点盘 tree197 %s 条逐字节吻合且含两件 src 与新面（对照 tree196 %s 条）｜三工程重建 success 各 1（harbor-core 落 %s）｜工件 core/cli 逐枚比锚（实测 %s 枚）漂离 nch=%s（旧锚现取自 art196.log 配对 %s 枚）｜SUMS 整份 %s:%s 行数差 %s==2*nch｜包体账 core Δ=%s cli Δ=%s 台账 %s->%s 行 链核 RED %s｜版本串命中｜台架回灌 %s 件 cmp 全等｜落点越界闸 %s 件缺 %s 件'
jbuild(){ printf "$JTMPL" "$@"; }
# 坑 669：sed 替换段只认 \1..\9 ⇒ 二十六组必须分段抽，段内重叠靠行首锚定；首段一次吃满 8 组，
#   前置/起点盘另开一把 P1B（把它并回 P1 就是第 9、10 组 ⇒ 静默当字面量，step197 同批踩过）。
P1='s/^ART197: OK 重建腿（src 动了 ([0-9]+) 件 = ([^ ]+) \+ ([^，]+)，numstat \+([0-9]+)\/-([0-9]+) 与 \+([0-9]+)\/-([0-9]+)，净额 (-?[0-9]+)）｜.*/\1 \2 \3 \4 \5 \6 \7 \8/p'
P1B='s/^ART197: OK .*，兜底痕 ([0-9]+)）｜起点盘 tree197 ([0-9]+) 条逐字节吻合且含两件 src 与新面（对照 tree196 ([0-9]+) 条）｜.*/\1 \2 \3/p'
P2='s/^ART197: OK .*｜三工程重建 success 各 1（harbor-core 落 ([^)]+)）｜工件 core\/cli 逐枚比锚（实测 ([0-9]+) 枚）漂离 nch=([0-9]+)（旧锚现取自 art196\.log 配对 ([0-9]+) 枚）｜.*/\1 \2 \3 \4/p'
P3='s/^ART197: OK .*｜SUMS 整份 ([0-9]+):([0-9]+) 行数差 ([0-9]+)==2\*nch｜包体账 core Δ=(-?[0-9]+) cli Δ=(-?[0-9]+) 台账 ([0-9]+)->([0-9]+) 行 链核 RED ([0-9]+)｜.*/\1 \2 \3 \4 \5 \6 \7 \8/p'
P4='s/^ART197: OK .*｜台架回灌 ([0-9]+) 件 cmp 全等｜落点越界闸 ([0-9]+) 件缺 ([0-9]+) 件$/\1 \2 \3/p'
jextract(){ local L=$1
  { sed -nE "$P1" <<<"$L"; sed -nE "$P1B" <<<"$L"; sed -nE "$P2" <<<"$L"; sed -nE "$P3" <<<"$L"; sed -nE "$P4" <<<"$L"; } | tr '\n' ' ' | sed 's/ *$//'
}
# 样板 26 词元 = 模板 %s 位数；词元 12（落点）取一个不含右括号的假路径，因为锚是 ([^)]+)；
# 数值槽两两不同值（15/9/18/5/19、61/59、3/2/4…）⇒ 任何错位/漏位都会被抓（坑 648②）。
DJF=(2 "src/adapter/outbound/ssh.cj" "src/transport/ssh/transport.cj" 15 9 18 5 19 0 61 59 \
     "/tmp/art197bin/harbor-core" 3 2 4 110 110 4 -12 30 65 67 0 6 15 0)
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
declare -A NLABEL=( [step197]=STEP197 [rebase197]=REBASE197 [close197]=CLOSE197 )
nbad=0
for k in step197 rebase197 close197; do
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
for k in step197 rebase197 close197; do NFB=$((NFB + $(grep -cE "^${NLABEL[$k]}: NEEDS-LOOK|^${NLABEL[$k]}: FAIL|ABORT" "$O/$k.log"))); done
nw=0
while anybusy; do
  sleep 15; nw=$((nw + 1)); [ $((nw % 4)) -eq 0 ] && say "  仍在等 $((nw * 15))s：$(pgrep -af 'step1[0-9]+.*\.sh$|close1[0-9]+.*\.sh$|rebase197\.sh$|teeth1[0-9]+.*\.sh$' | grep -v "$MYPG" | head -2 | tr '\n' ' ')"
done
say "  三腿齐（判定行各 1、兜底痕合计 $NFB 须 0）、前序已退出 $(date +%T)（等了 $((nw * 15))s，尺名=pgrep -f × BUSY_PATS）"

say "== 1) 起点指纹盘现验（K3：条数现取，且必须 ⊇ tree196 并含本批改动件）=="
[ -s "$MAN197" ] || die "缺 $MAN197（close197 §6 应新建固化）⇒ 本批起点盘断了（坑 528/536）"
NM5=$(grep -c . "$MAN197"); NM4=$(grep -c . "$MAN196")
chknum NM5 "$NM5"; chknum NM4 "$NM4"
[ "$NM5" -gt "$NM4" ] || die "起点盘 tree197 实测 $NM5 条 ≤ 上一批 tree196 $NM4 条 ⇒ 本批改动件没并进来，覆盖账没闭（挂账 #179）"
LOST=$(comm -23 <(LC_ALL=C awk '{print $2}' "$MAN196" | LC_ALL=C sort) <(LC_ALL=C awk '{print $2}' "$MAN197" | LC_ALL=C sort) | grep -c .)
[ "$LOST" = 0 ] || die "tree197 弄丢了 tree196 的 $LOST 行（尺=comm -23 路径列 + 现取 rc）⇒ 新盘不是旧盘的超集（坑 528/660）"
grep -qF "$REPO/$SRC1" "$MAN197" || die "起点盘不含本批 src 首件 $SRC1 ⇒ 构建前的树没被钉住（挂账 #179）"
grep -qF "$REPO/$SRC2" "$MAN197" || die "起点盘不含本批 src 次件 $SRC2 ⇒ 两件改动只钉了一件，覆盖账没闭（挂账 #179）"
grep -qF "$FACE197" "$MAN197" || die "起点盘不含新面 $(basename "$FACE197") ⇒ 面侧改动没进盘（挂账 #179）"
nman=0; bad=0
while read -r s f; do
  [ -n "${s:-}" ] || continue
  nman=$((nman + 1))
  [ -s "$f" ] || { say "  FATAL 盘内第 $nman 条 $f 不在盘/零字节（坑 536）"; bad=$((bad + 1)); continue; }
  cur=$(hex12 "$f") || { say "  FATAL 盘内第 $nman 条取 sha12 失败 $f"; bad=$((bad + 1)); continue; }
  [ "$cur" = "${s:0:12}" ] || { say "  FATAL $f 与 $MAN197 不符（实测 $cur 期望 ${s:0:12}）"; bad=$((bad + 1)); }
done < "$MAN197"
[ "$bad" = 0 ] || die "起点盘逐字节复验 $bad 处不符（尺名=循环内 hex12 现算）⇒ 构建会在没被验过的树上出货（坑 636/652）"
[ "$nman" = "$NM5" ] || die "盘内实读 $nman 条 ≠ 计数尺 $NM5 条 ⇒ 有行没进循环（坑 648①）"
SSHNOW=$(hex12 "$REPO/$SRC1"); TRNOW=$(hex12 "$REPO/$SRC2"); F197=$(hex12 "$FACE197")
[ "$SSHNOW" = "$SHA_SSH" ] || die "$SRC1 现取 $SSHNOW ≠ 锚 $SHA_SSH ⇒ 修复件在 close197 之后又被动过（坑 651/662）"
[ "$TRNOW" = "$SHA_TR" ] || die "$SRC2 现取 $TRNOW ≠ 锚 $SHA_TR ⇒ seam 件在收盘之后又被动过（坑 651）"
[ "$F197" = "$SHA197" ] || die "新面 197A 现取 $F197 ≠ 锚 $SHA197 ⇒ 面件在收盘之后又被动过（坑 651）"
say "  起点盘 ok：$nman 条（尺名=grep -c . 实测，非写死）逐字节吻合，⊇ tree196 $NM4 条且含 ssh.cj=$SSHNOW transport.cj=$TRNOW 197A=$F197（三枚锚现取现撞）"
# 把"刚验过、且马上要拿它出货"的这张盘另存一份（存在即跳过并印 sha，坑 674②）：收盘腿若在 art 之后重跑，
#   它面对的是终盘（文档已改），拿构建时盘对撞才能证明"漂的只有文本件、出货内容没动"（坑 676e）。
BM=$O/tree197.manifest.build
if [ -e "$BM" ]; then
  [ -s "$BM" ] || die "$BM 已存在却零字节（坑 536）"
  cmp -s "$BM" "$MAN197" && BMTAG="沿用（与现盘逐字节同）" || BMTAG="沿用（与终盘已分叉，见 close 的构建时盘对照尺）"
  say "  构建时盘已存在 $BM sha12=$(hex12 "$BM") ⇒ 不覆盖：$BMTAG"
else
  cp -p "$MAN197" "$BM" || die "构建时盘归档失败（$(ls -ld "$O" 2>&1)）"
  say "  构建时盘已固化 $BM sha12=$(hex12 "$BM")（尺=hex12，与 $MAN197 逐字节同：$(cmp -s "$BM" "$MAN197" && echo SAME || echo DIFF)）"
fi

say "== 2) 旧件留档（包体账对照侧，已存在即拒，坑 528）+ 批 193 锚现取（K4）=="
[ -s "$ART196LOG" ] || die "缺 $ART196LOG（坑 536）⇒ 上一批出货态没有原件可引（坑 587）"
PAIR=$(awk '
  /^  [^ ]+  sha12=[0-9a-f]{12}  mtime=/ { if (m) { print "PROMISCUOUS"; exit }
      n=$1; s12=$0; sub(/^.*sha12=/,"",s12); sub(/ .*$/,"",s12)
      b=$0; sub(/^.*字节=/,"",b); sub(/（.*$/,"",b); m=1; next }
  /^    完整 sha256 [0-9a-f]{64}$/ { if (!m) { print "ORPHAN"; exit } print n "|" s12 "|" $3 "|" b; m=0 }
  END { if (m) print "DANGLING" }' "$ART196LOG")
case "$PAIR" in
  ""|*PROMISCUOUS*|*ORPHAN*|*DANGLING*) die "从 $ART196LOG 配不出工件对（实测 [$(cslice "$PAIR" 80)]，尺名=awk 两行状态机）⇒ 痕形变了，先怀疑尺（坑 653）";;
esac
NPAIR=$(printf '%s\n' "$PAIR" | grep -c .)
[ "$NPAIR" = 3 ] || die "批 193 痕配到 $NPAIR 枚 ≠ 3 枚（core/cli/wrapper）⇒ 工件清单换了（坑 651）"
declare -A O12 OFULL OBYTES
while IFS='|' read -r nm s12 full bb; do
  [ -n "${nm:-}" ] || continue
  [ "${#full}" = 64 ] || die "$nm 痕内完整 sha 长度 ${#full} ≠ 64（尺名=字符串长度）⇒ 抽取错位（坑 646）"
  [ "${full:0:12}" = "$s12" ] || die "$nm 痕自相矛盾：sha12=$s12 vs 完整 sha 前 12 ${full:0:12}（尺名=串前缀）⇒ 这条痕不可信，本腿停（坑 561）"
  O12[$nm]=$s12; OFULL[$nm]=$full; OBYTES[$nm]=$bb
done <<<"$PAIR"
mkdir -p "$PRE" || die "建 $PRE 失败（$(ls -ld "$PRE" 2>&1)）"
declare -A PREST
for f in harbor-core-linux-x86_64 miaomeng-cli-linux-x86_64; do
  if [ -e "$PRE/$f" ]; then
    # 重跑分支（批 194 实测）：上一轮 art197 已把旧件搬到 $PRE 并把新件落到 $ART，此时"现盘撞批 193 痕"必红。
    #   对照侧**只能验不能换**——一旦拿本批新件覆盖，Δ 就恒 0，§5 的 K1「零漂即 FATAL」会被自己喂绿。
    [ -s "$PRE/$f" ] || die "$PRE/$f 零字节 ⇒ 包体账对照侧坏了（坑 536），本腿不许在坏对照上算 Δ"
    p12=$(hex12 "$PRE/$f") || die "$PRE/$f 取 sha12 失败（尺=sha256sum|cut -c1-12）"
    [ "$p12" = "${O12[$f]}" ] || die "$PRE/$f sha12=$p12 ≠ 批 193 痕 ${O12[$f]} ⇒ 对照侧被上一轮填错（装的是本批新件）；先归因再来（坑 528/649）"
    PREST[$f]=沿用已验
  else
    [ -s "$ART/$f" ] || die "缺旧件 $ART/$f（坑 536）"
    cur12=$(hex12 "$ART/$f") || die "$f 现盘取 sha12 失败（尺=sha256sum|cut -c1-12）"
    [ "$cur12" = "${O12[$f]}" ] || die "$f 现盘 sha12=$cur12 ≠ 批 193 痕 ${O12[$f]} ⇒ 盘上工件在 close197 之后被换过（坑 649 顺序耦合）"
    cp -p "$ART/$f" "$PRE/$f" && PREST[$f]=新建留档
  fi
done
PRESTR=$(for f in harbor-core-linux-x86_64 miaomeng-cli-linux-x86_64; do printf '%s=%s ' "$(basename "$f" | cut -c1-4)" "${PREST[$f]}"; done)
say "  对照侧 $PRE（= 批 193 出货态，core=${O12[harbor-core-linux-x86_64]} cli=${O12[miaomeng-cli-linux-x86_64]}，锚现取自 $ART196LOG）｜两枚形态 ${PRESTR% }（尺=逐枚 [ -e ] 分支，沿用侧必须撞痕等值）"

say "== 3) 重建三工程（坑 469 只认 cjpm build success 恰 1；坑 541 输出目录须 zen 可写）=="
rm -rf "$BUILD"
run "mkdir -p $BUILD && test -w $BUILD" || die "$BUILD 没能建成 zen 可写（$(ls -ld "$BUILD" 2>&1)）⇒ 落盘必失败（坑 541）"
COREOUT=$(readlink -f "$BUILD")
case "$COREOUT" in
  */MihomoHarbor/build-linux*) die "输出目录解析到在线 build-linux（实测 $COREOUT）⇒ 撞红线①，立刻停";;
esac
build_one(){ # build_one <工程目录> <日志名>
  local n
  n=$(run "cd $1 && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' > $O/art197-$2.log; grep -c 'cjpm build success' $O/art197-$2.log")
  [ "$n" = 1 ] || { grep -E 'error|ERROR|Killed|No space' "$O/art197-$2.log" | tail -6 | sed 's/^/    /' | tee -a "$LOG"
    die "构建 $1 的 success 标记实测 $n ≠ 1（尺名=grep -c cjpm build success，坑 469）⇒ 不看日志尾巴就出货是假绿"; }
  say "  built $(basename "$1") $(date +%T)"
}
build_one "$REPO" core || exit 1
build_one "$MM/mihomo-cli" cli || exit 1
run "sh /home/zen/MihomoHarbor/app/tools/linux-host/build-core-cj.sh $BUILD > $O/art197-harbor.log 2>&1" \
  || { if grep -q 'cjpm build success' "$O/art197-harbor.log" && [ ! -s "$BUILD/harbor-core" ]; then
         grep -aE 'Permission denied|cp:|cannot create' "$O/art197-harbor.log" | tail -3 | sed 's/^/    /' | tee -a "$LOG"
         die "harbor-core 编译已过但 $BUILD/harbor-core 没落地 ⇒ 落盘/权限问题，不是构建问题（坑 593）"
       else
         tail -12 "$O/art197-harbor.log" | sed 's/^/    /' | tee -a "$LOG"
         die "harbor-core 构建失败（全文 $O/art197-harbor.log，坑 469）"
       fi; }
[ "$(grep -c 'cjpm build success' "$O/art197-harbor.log")" = 1 ] || die "harbor-core 的 success 标记实测 $(grep -c 'cjpm build success' "$O/art197-harbor.log") ≠ 1（尺名=grep -c，坑 469）"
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

say "== 5) 漂移方向（K1：本批动了逻辑 ⇒ 零漂即 FATAL，单侧漂离须点名归因）=="
CORESHA=$(sha256sum "$ART/harbor-core-linux-x86_64" | cut -d' ' -f1)
CLISHA=$(sha256sum "$ART/miaomeng-cli-linux-x86_64" | cut -d' ' -f1)
nch=0; NCOMP=0; drift_txt=""
NCOMP=$((NCOMP + 1))
[ "${CORESHA:0:12}" = "${O12[harbor-core-linux-x86_64]}" ] || { nch=$((nch + 1)); drift_txt="${drift_txt}core ${O12[harbor-core-linux-x86_64]}→${CORESHA:0:12} "; }
NCOMP=$((NCOMP + 1))
[ "${CLISHA:0:12}" = "${O12[miaomeng-cli-linux-x86_64]}" ] || { nch=$((nch + 1)); drift_txt="${drift_txt}cli ${O12[miaomeng-cli-linux-x86_64]}→${CLISHA:0:12} "; }
[ "$nch" -gt 0 ] || die "两枚工件 sha 与批 193 完全同（nch=0 现计）而本批 src 动了判定逻辑 ⇒ 构建没吃到改动（输出目录/缓存/落点之一错了），K1 硬闸（坑 528 之外的正面证据）"
[ "$nch" = "$NCOMP" ] || say "  注意：单侧漂离（$drift_txt）⇒ 另一侧没吃到本批改动，收盘文档必须单独归因（批 189 的 TODO-M2 同族），本腿不拦截但点名"
say "  漂移实测 nch=$nch / 比锚 $NCOMP 枚（尺名=§5 逐枚前 12 位比对）：$drift_txt"

say "== 6) SHA256SUMS 只换变更件行，余行保留（红线②；行数差 == 2 × nch）=="
# 重跑分支：$O/SHA256SUMS.before197 是上一轮 cp 的**真改前态**，无条件再 cp 会把已更新的 SUMS 当改前 ⇒
#   §6 尾行 `行数差 d == 2×nch` 会算出 d=0 而红（红因在尺，坑 649 顺序耦合的另一面）。
if [ -e "$O/SHA256SUMS.before197" ]; then
  [ -s "$O/SHA256SUMS.before197" ] || die "$O/SHA256SUMS.before197 零字节 ⇒ 改前基线坏了（坑 536）"
  OB_C=$(awk -v F=harbor-core-linux-x86_64 '$2==F{print substr($1,1,12)}' "$O/SHA256SUMS.before197")
  [ "$OB_C" = "${O12[harbor-core-linux-x86_64]}" ] \
    || die "改前 SUMS 里 core 记的是 ${OB_C:-空} ≠ 批 193 痕 ${O12[harbor-core-linux-x86_64]} ⇒ 这份归档是重跑期污染的，删掉它才允许重算（坑 528/667）"
  SUMSPRE=沿用已验
else
  cp -p "$ART/SHA256SUMS" "$O/SHA256SUMS.before197" || die "归档改前 SUMS 失败（$(ls -ld "$O" 2>&1)）"
  SUMSPRE=新建留档
fi
ln_before=$(wc -l < "$O/SHA256SUMS.before197")
for f in harbor-core-linux-x86_64 miaomeng-cli-linux-x86_64; do
  s=$(sha256sum "$ART/$f" | cut -d' ' -f1)
  # OFS 必须显式两个空格：awk 重建 $0 默认单空格会把 "hash␣␣name" 挤成 "hash␣name"（art192.sh:203 同款）
  awk -v tgt="$f" -v s="$s" -v OFS="  " '$2==tgt{$1=s}1' "$ART/SHA256SUMS" > "$ART/SHA256SUMS.new" \
    && mv "$ART/SHA256SUMS.new" "$ART/SHA256SUMS"
done
(cd "$ART" && sha256sum -c SHA256SUMS > "$O/artcheck197.log" 2>&1) \
  || die "SHA256SUMS 整份校验不过（见 $O/artcheck197.log，实测 tail：$(tail -2 "$O/artcheck197.log" | tr '\n' ' ')）⇒ 包体账作废（红线②）"
ln_after=$(wc -l < "$ART/SHA256SUMS")
[ "$ln_after" = "$ln_before" ] || die "SUMS 行数 $ln_before → $ln_after ⇒ awk 误伤余行（红线②）"
oksums=$(grep -c ': OK$' "$O/artcheck197.log")
[ "$oksums" = "$ln_after" ] || die "校验 OK 行 $oksums ≠ 清单行数 $ln_after（尺名=grep -c 整行锚 : OK / wc -l）⇒ 有行没被校验到（坑 648②）"
d=$(diff "$O/SHA256SUMS.before197" "$ART/SHA256SUMS" | grep -c '^[<>]')
[ "$d" = $((2 * nch)) ] || die "SUMS 实变 $d 行 ≠ 2×变更件数 $((2 * nch))（nch 现计）⇒ 有行被误伤，或 sha 与 SUMS 不联动的假重算（坑 648①）"
for f in harbor-core-linux-x86_64 miaomeng-cli-linux-x86_64; do
  got=$(awk -v F="$f" '$2==F{print $1}' "$ART/SHA256SUMS")
  real=$(sha256sum "$ART/$f" | cut -d' ' -f1)
  [ "$got" = "$real" ] || die "$f SUMS 记录与盘上实算不符（记录 ${got:0:12} vs 实算 ${real:0:12}）⇒ 刚写的行也没对上"
  [ "$(awk -v F="$f" '$2==F' "$ART/SHA256SUMS" | wc -l)" = 1 ] || die "$f 在 SUMS 里命中多行（尺名=awk \$2 精确匹配）⇒ 清单有重复条目（坑 648②）"
done
say "  SUMS ok：$oksums:$ln_after（改前后行数 $ln_before==$ln_after，行数差 $d==2*$nch）"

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
  size -A "$ART/$f" 2>/dev/null | head -40 > "$O/size.new197.$f.txt"
  size -A "$PRE/$f" 2>/dev/null | head -40 > "$O/size.old197.$f.txt"
  join -j1 <(awk 'NR>2&&NF{print $1"\t"$2}' "$O/size.old197.$f.txt" | LC_ALL=C sort) \
           <(awk 'NR>2&&NF{print $1"\t"$2}' "$O/size.new197.$f.txt" | LC_ALL=C sort) \
    | awk '{d=$3-$2; if(d!=0) printf "    %-20s %+d\n",$1,d}' | sort -k2 -rn | head -6 | tee -a "$LOG"
done
NOTE="批 194 重建腿（挂账 #176 补牙 C 档：ssh 会话生命周期成功路径首次可测）：src 动 $NSRC 件 = $SRC1 +$ADD1/-$DEL1 与 $SRC2 +$ADD2/-$DEL2（净额 +$NNET）；新面 197A 与 teeth197a 六臂的条数、红集合逐臂出处在 records/SSHSESS-197-176.md（此处不写死，坑 648①）；工件 nch=$nch 现计（$drift_txt）；段差实测 core .text $D1 / .cjmetadata $D2、cli .text $D3"
# 批号必须**本批现取**，不能沿用链件的出身号：本段是从 art195/art196 抄来的，里面到处写死 `192`，
#   而台账上**批 192 的历史行是真的存在**（现取 `$2=="192"` 命中 2 条）⇒ 原样跑会先把批 192 的
#   core/cli 两行摘掉，再用批 194 的字节数按批号 192 写回去（出货账被改写，坑 651 的"换批复用链件"形）。
BATCH=${ART197_BATCH:-194}
# #199：期望枚数由「工具实际会写几行」现取（record 逐件 `os.path.exists` 才 append），不再写死 2（坑 648①）。
NART=$(python3 -c 'import sys,os;sys.path.insert(0,sys.argv[1]);import sizeledger as S;print(sum(1 for n in S.ARTIFACTS.values() if os.path.exists(os.path.join(sys.argv[2],n))))' "$(dirname "$LEDGER_TOOL")" "$ART") \
  || die "现取工件枚数失败（尺=sizeledger.ARTIFACTS 逐件 os.path.exists，dir=$ART）"
[ "${NART:-0}" -gt 0 ] || die "现取工件枚数 $NART ⇒ $ART 下没有 sizeledger.ARTIFACTS 认得的件名，record 会写空表（先查 $ART 是否指错）"
say "  台账口径：本批批号 $BATCH（尺=ART197_BATCH 默认现取）、record 应写 $NART 行（尺=sizeledger.ARTIFACTS ∩ $ART 存在件）"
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
python3 "$LEDGER_TOOL" chain > "$O/art197.chain.log" 2>&1
crc=$?
sed 's/^/    /' "$O/art197.chain.log" | tee -a "$LOG"
[ "$crc" = 0 ] || die "sizeledger chain 退出码 $crc（实测 tail：$(tail -2 "$O/art197.chain.log" | tr '\n' ' ')）⇒ 台账有漏记（RED），先补批再谈出货（坑 625）"
grep -q '^链核结论：无漏记（RED 0 条）$' "$O/art197.chain.log" \
  || die "链核输出里没有『链核结论：无漏记（RED 0 条）』整行（实测末行 [$(tail -1 "$O/art197.chain.log")]）⇒ 工具文案漂了，本腿判据失锚（坑 653：先怀疑尺）"
LIST_PAT='未重建工件而台账无行（合法，但建议补 Δ=0 锚点）：|需锚点（该批工件未变却没有零变化行'
nl=$(grep -cE "$LIST_PAT" "$O/art197.chain.log")
[ "$nl" = 2 ] || die "链核缺锚清单行实测 $nl 行 ≠ 2（尺名=grep -cE 两条行首段锚，坑 648②）⇒ 工具文案变了，$BATCH 的探测会静默恒真（坑 638/653）"
gapc=$(grep -E "$LIST_PAT" "$O/art197.chain.log" | grep -oE "(^|[^0-9])$BATCH([^0-9]|\$)" | wc -l)
[ "$gapc" = 0 ] || die "record 之后链核仍把批 $BATCH 列进缺锚清单（实测 $BATCH 词元 $gapc 处，尺名=清单行内独立词元计数）⇒ 锚点行没被链核认账（坑 625）"
REDN=$(grep -oE 'RED [0-9]+ 条' "$O/art197.chain.log" | tail -1 | grep -oE '[0-9]+' | head -1)
chknum REDN "$REDN"
say "  链核 ok：RED $REDN 条｜清单行 $nl 条在盘｜批 $BATCH 已退出清单（实测 $gapc）"

say "== 8) 台架回灌（K7：仓内 → 台架，逐件 cmp 验等值）=="
SYNC="step197.sh rebase197.sh close197.sh art197.sh teeth197a.sh order191.sh"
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

say "== 8b) 落点越界闸覆盖账（坑 666：清单按批重列，枚数现取，缺闸件须有坑账点名）=="
# K6：批 193 记的清单里 `nc196.sh` 压根不存在（本批没有 nc 腿，反证腿是 teeth197a），照抄会让 §8b 直接 die
#   "清单里的件不在盘"（坑 638）；本批重列为：五件链 + order191（在用）+ 批 193 三件与 teeth196a +
#   仍被引用的 nc194/批 190 三件与 mb193/teeth193。枚数由逐件 [ -f ] 现取，不写死。
CHAIN197="step197.sh rebase197.sh close197.sh art197.sh teeth197a.sh order191.sh teeth196a.sh step196.sh close196.sh art196.sh nc194.sh step193.sh close193.sh art193.sh mb193.sh teeth193.sh"
TATCH=0; MISSN=0; MISSLIST=""
for f in $CHAIN197; do
  p="$GG/$f"
  [ -f "$p" ] || die "在用链件清单里的 $f 不在盘（尺名=逐件 [ -f ]）⇒ 清单与实际脱节，覆盖账无从谈起（坑 638）"
  TATCH=$((TATCH + 1))
  cg=$(grep -c '落点越界' "$p")
  [ "$cg" = 0 ] || continue
  MISSN=$((MISSN + 1)); MISSLIST="$MISSLIST $f"
done
say "  落点越界闸实测：在用链件 $TATCH 条（尺名=清单逐件 [ -f ] 计数）｜有闸 $((TATCH - MISSN)) 条｜缺闸 $MISSN 条[${MISSLIST:- 无}]"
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
  [ "$cur" = "${s:0:12}" ] || { say "  FATAL $f 构建后与 $MAN197 不符（$cur vs ${s:0:12}）"; bad=$((bad + 1)); }
done < "$MAN197"
[ "$bad" = 0 ] || die "构建期间树被动过 $bad 处（尺名=盘内 $nchk 条逐件 hex12）⇒ 出货内容 ≠ 收盘被验内容（坑 636）"
ON1=$(online_fp)
[ "$ON1" = "$ON0" ] || die "在线 $ONLINE 在本腿期间变了（$ON0 → $ON1）⇒ 撞红线①：绝不碰在线 harbor-core"
say "  树指纹复验 ok（$nchk 条逐字节同）；在线件指纹复验 ok（$ON1 与开工前逐字同）"

DONE=1
say "== 判定 =="
# K1 的专项断言（不进反抽，但必须先于判定行落盘）：nch 与 SUMS 行数差联动
[ "$d" = $((2 * nch)) ] || die "打印前复核 SUMS 行数差 $d ≠ 2*nch（nch=$nch）⇒ §5/§6 之间被并发改写（坑 668）"
JLINE=$(jbuild "$NSRC" "$SRC1" "$SRC2" "$ADD1" "$DEL1" "$ADD2" "$DEL2" "$NNET" "$NFB" "$NM5" "$NM4" \
  "$COREOUT" "$NCOMP" "$nch" "$NPAIR" "$oksums" "$ln_after" "$d" "$DELTA_C" "$DELTA_L" "$g0" "$g1" "$REDN" \
  "$nsn" "$TATCH" "$MISSN")
NSEG=$(awk -F'｜' '{print NF}' <<<"$JLINE")
[ "$NSEG" = "$NSEGD" ] || die "判定行段数实测 $NSEG ≠ 模板段数 $NSEGD（坑 648②）"
for anc in '重建腿（src 动了 ' '起点盘 tree197 ' '工件 ' 'SUMS 整份 ' '包体账 core Δ=' '台架回灌 ' '落点越界闸 '; do
  ca=$(grep -oF "$anc" <<<"$JLINE" | wc -l)
  [ "$ca" = 1 ] || die "判定行里抽取锚「$anc」实测 $ca 次 ≠ 1（尺名=grep -oF 出现次数，不是 grep -c 行次）⇒ 锚不唯一，逐段抽取会错位（坑 648②/664）"
done
RA=$(sed -nE "$P1" <<<"$JLINE" | tail -1); RAB=$(sed -nE "$P1B" <<<"$JLINE" | tail -1)
RB=$(sed -nE "$P2" <<<"$JLINE" | tail -1)
RC=$(sed -nE "$P3" <<<"$JLINE" | tail -1); RD=$(sed -nE "$P4" <<<"$JLINE" | tail -1)
[ -n "$RA" ] || die "判定行反抽 P1 不中（尺名=sed 行首锚）⇒ 文案与尺脱钩（坑 646）"
[ -n "$RAB" ] || die "判定行反抽 P1B 不中（兜底痕 / 起点盘条数段）⇒ 该段从来没被核对过（坑 648②）"
# P2 的四个词元此前**根本没被消费**（批 192 实测：判定行印了、反抽漏了 ⇒ 那一段是零尺的自说自话，坑 648②）。
[ -n "$RB" ] || die "判定行反抽 P2 不中（harbor-core 落点 / 比锚枚数 / nch 段）⇒ 该段从来没被核对过"
[ -n "$RC" ] || die "判定行反抽 P3 不中 ⇒ 包体段文案漂了（坑 646）"
[ -n "$RD" ] || die "判定行反抽 P4 不中 ⇒ 尾段文案漂了（坑 646）"
read -r q1 q2 q3 q4 q5 q6 q7 q8 <<<"$RA"; read -r q9 q10 q11 <<<"$RAB"
read -r q12 q13 q14 q15 <<<"$RB"
read -r q16 q17 q18 q19 q20 q21 q22 q23 <<<"$RC"; read -r q24 q25 q26 <<<"$RD"
# 件名与 numstat 那一组走**独立出处**：打印时刻再读一次 git（不是同刻插值，否则这条恒真——坑 668）。
NUMNOW=$(git -C "$REPO" diff --numstat HEAD -- src)
SRC1NOW=$(printf '%s\n' "$NUMNOW" | awk 'NR==1{print $3}'); SRC2NOW=$(printf '%s\n' "$NUMNOW" | awk 'NR==2{print $3}')
[ "$SRC1NOW" = "$SRC1" ] && [ "$SRC2NOW" = "$SRC2" ] \
  || die "判定行装配后 src 改动件从 [$SRC1 +$SRC2] 漂到 [$SRC1NOW +$SRC2NOW] ⇒ 判定期间树被动过（坑 668/676e）"
{ [ "$q1" = "$NSRC" ] && [ "$q2" = "$SRC1NOW" ] && [ "$q3" = "$SRC2NOW" ] \
  && [ "$q4" = "$ADD1" ] && [ "$q5" = "$DEL1" ] && [ "$q6" = "$ADD2" ] && [ "$q7" = "$DEL2" ] && [ "$q8" = "$NNET" ] \
  && [ "$q9" = "$NFB" ] && [ "$q10" = "$NM5" ] && [ "$q11" = "$NM4" ] \
  && [ "$q12" = "$COREOUT" ] && [ "$q13" = "$NCOMP" ] && [ "$q14" = "$nch" ] && [ "$q15" = "$NPAIR" ] \
  && [ "$q16" = "$oksums" ] && [ "$q17" = "$ln_after" ] && [ "$q18" = "$d" ] && [ "$q19" = "$DELTA_C" ] && [ "$q20" = "$DELTA_L" ] \
  && [ "$q21" = "$g0" ] && [ "$q22" = "$g1" ] && [ "$q23" = "$REDN" ] && [ "$q24" = "$nsn" ] && [ "$q25" = "$TATCH" ] \
  && [ "$q26" = "$MISSN" ]; } \
  || die "判定行反抽与现取值不等：抽[$q1 $q2 $q3 $q4 $q5 $q6 $q7 $q8|$q9 $q10 $q11|$q12 $q13 $q14 $q15|$q16 $q17 $q18 $q19 $q20 $q21 $q22 $q23|$q24 $q25 $q26] / 现[$NSRC $SRC1 $SRC2 $ADD1 $DEL1 $ADD2 $DEL2 $NNET|$NFB $NM5 $NM4|$COREOUT $NCOMP $nch $NPAIR|$oksums $ln_after $d $DELTA_C $DELTA_L $g0 $g1 $REDN|$nsn $TATCH $MISSN]（坑 662）"
# 反抽的第二侧回到**独立出处**：盘上实读（不是同刻插值），否则这条闸恒真（坑 668）
DISK_C=$(stat -c%s "$ART/harbor-core-linux-x86_64"); DISK_OLD=$(stat -c%s "$PRE/harbor-core-linux-x86_64")
[ "$((DISK_C - DISK_OLD))" = "$q19" ] || die "台账 Δ 与盘上两枚独立实测不等（$DISK_C - $DISK_OLD ≠ $q19，尺名=stat -c%s）⇒ 同刻同源假白（坑 668）"
M5NOW=$(grep -c . "$MAN197"); [ "$M5NOW" = "$q10" ] || die "起点盘条数打印前重读 $M5NOW ≠ 判定行 $q10 ⇒ §1 之后盘被改过（坑 662）"
say "$JLINE"
grep -qF "$JLINE" "$LOG" || { echo "FATAL 判定行没落盘（坑 179③：逐行 tee 后仍要现盘复核）LOG=$LOG"; exit 1; }
say "  （BUILDINFO/README 要抄的唯一出处：harbor-core-linux-x86_64 sha256 $CORESHA；  miaomeng-cli-linux-x86_64 sha256 $CLISHA；别凭记忆填）"
chown zen:zen "$LOG" "$O"/art197-*.log "$O/artcheck197.log" "$O/art197.chain.log" "$O/SHA256SUMS.before197" \
  "$O/size."*197.*.txt "$LEDGER" "$PRE" "$ART/SHA256SUMS" "$ART/harbor-core-linux-x86_64" "$ART/miaomeng-cli-linux-x86_64" 2>/dev/null
echo done
