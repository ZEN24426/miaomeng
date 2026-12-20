#!/bin/bash
# 批 192 收盘自证腿（脚本号 = 批号 + 3 ⇒ 195）。上游：step195.sh（入树链）；下游：art195.sh（工件腿）。
# 顺序耦合（坑 649）：本腿读上一批工件痕（art194.log）判"起点未漂"，而 art195 会在本腿之后换工件
#   ⇒ §7 只在 art195 之前有效；本批换了工件，所以 §7 的语义是"起点 = 批 191 出货态"，不是"现在没换"。
# 本腿干三件事（都不重算 step195 的重活，只**独立复读 + 与现盘再算撞平**）：
#   §0 step195 判定行现取逐段反抽，且抽出的值必须由本腿**自己再算一遍**（不是拿日志自比，坑 668）；
#   §2 面↔痕交叉：teeth 的红集合里每条判据名必须在 195A 源文件里真实存在，且不含不可达的 parse-config
#      （红因若落在别条判据的分母上就是坑 657；名字对不上就是坑 638 的注入没落点）；
#   §6 起点盘 tree194 漂离逐件归因 + 新建 tree195（覆盖账：本批改动件必须逐条在盘，否则"起点未漂"恒真，
#      这是批 189 立的挂账 #179，批 191 已把盘扩到 38 条）。
# 纪律：sha256 前 12（坑 655，且取完验形）；判定行计数现取（坑 648①）；整行锚定 + 单值断言（坑 648②）；
#   判定行模板与抽取尺单源 + 开局往返自校（坑 672，本批 r2 实测坏尺白烧 20 分钟）；归档只建不改（坑 528）；
#   多流比较一律 <(...)（坑 660）；C locale 字符类只放 ASCII（坑 664）。
set -u
export LC_ALL=C
[ "$(id -u)" = 0 ] || { echo "FATAL 本腿必须以 root 启动（内部自带 runuser，坑 529）uid=$(id -u)"; exit 1; }
G=${G:-/home/zen/cjtmp/gate}
O=$G/out
EXPECT=${CLOSE195_EXPECT:-/home/zen/cjtmp}
LOG=$O/close195.log
case "$O" in
  "$EXPECT"/*) : ;;
  *) echo "FATAL 落点越界（坑 656）O=$O 不在前缀 $EXPECT 内；沙箱跑请同行前缀赋值 G=… 或 CLOSE195_EXPECT=…"; exit 1 ;;
esac
exec 9>/tmp/close195.lock
flock -n 9 || { echo "FATAL 已有另一条 close195 持锁（坑 435）"; exit 1; }
mkdir -p "$O"; : > "$LOG"
say(){ printf '%s\n' "$*" | tee -a "$LOG"; }
die(){ say "FATAL $*"; exit 1; }
chknum(){ local nm=$1 v=$2
  [ -n "$v" ] || die "抽取值 $nm 为空 ⇒ 抽取式与实印形状不符（坑 646）"
  [ "$(printf '%s\n' "$v" | grep -c .)" = 1 ] || die "抽取值 $nm=[$v] 多行（坑 648②）"
  case "$v" in ''|*[!0-9]*) die "抽取值 $nm=[$v] 非纯数字（坑 646）";; esac
}
chkhex(){ local nm=$1 v=$2
  [ "${#v}" = 12 ] || die "抽取值 $nm=[$v] 长度 ${#v} ≠ 12（坑 655）"
  case "$v" in *[!0-9a-f]*) die "抽取值 $nm=[$v] 含非 16 进制字符（坑 655）";; esac
}
hex12(){ local v; v=$(sha256sum "$1" | cut -c1-12) || return 1
  case "$v" in ????????????) : ;; *) echo "hex12 长度 ${#v}≠12 值=[$v] 件=$1" >&2; return 2 ;; esac
  case "$v" in *[!0-9a-f]*) echo "hex12 值=[$v] 非 16hex 件=$1" >&2; return 2 ;; esac
  printf '%s\n' "$v"; }
RID="c$(date +%Y%m%d%H%M%S)-$$"; echo "$RID" > "$O/close195.rid"
DONE=0
trap 'rc=$?; [ "$DONE" = 1 ] || say "CLOSE195: NEEDS-LOOK rid=$RID（收尾未通过，红因见上方 FATAL 行，坑 561）"' EXIT
REPO=${REPO:-/home/zen/MiaoMeng/miaomeng}
GG=$REPO/tools/refactor-gate/gate
REC=$REPO/tools/refactor-gate/records
GST=$REPO/tools/refactor-gate/stage
VFACEROOT=${VFACEROOT:-/home/zen/MiaoMeng/verify}
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }
BASE=${CLOSE195_BASE:-178f329}
SRC1=src/hub/route/proxies.cj
FACE195=$VFACEROOT/src/t_delay195.cj
MAIN195=$VFACEROOT/src/main.cj
TUN=$REPO/src/tunnel/tunnel.cj
WANT_TLSHA=${WANT_TLSHA:-581983240380}; WANT_TLINES=${WANT_TLINES:-1337}; WANT_NPUB=${WANT_NPUB:-6}
WANT_LOCK=${WANT_LOCK:-730}; WANT_TLOCK=${WANT_TLOCK:-25}; WANT_LD=${WANT_LD:-0}
SHA185=${SHA185:-aff532c3dbb6}; SHA189=${SHA189:-59634405ec69}; SHA190=${SHA190:-756aa1daa8a8}
SHA195=${SHA195:-63851cb005cf}
SHA_PROXY=${SHA_PROXY:-a350446be9c7}     # 批 192 现取（纠正先前记录的中间态串，坑 651）
WANT195=${WANT195:-20}; ORDER_N=${ORDER_N:-9}; TE_N=${TE_N:-8}; TE_SHA_WANT=${TE_SHA_WANT:-c180609b2f4e}
MAN0=${MAN0:-$REC/tree194.manifest}; WANT_MAN0=${WANT_MAN0:-38}
# T0＝本腿起表时刻（§7 用它证"盘上工件在本腿期间没被动过"）。批 192 首跑死在此处：set -u 下 §7 引用
#   T0 而全件从未定义 ⇒ line 327 unbound variable（坑 676b，属"尺没跑就红"的第三形：变量名没接上）。
T0=$(date +%s)
# 全 sha 尺（盘形制用 64 位）：与 hex12 并列而不同用，混用就是把漂离尺改成"宽度不等"（坑 676a）。
fsha(){ sha256sum < "$1" | cut -d' ' -f1; }
FACES0=${FACES0:-$O/faces.pre194.txt}; FACES1=${FACES1:-$O/faces.pre195.txt}
ART_PREV=${ART_PREV:-$O/art194.log}      # 上一批工件痕（本腿在它之前跑，坑 649）
MKMAN=${CLOSE195_MKMAN:-1}
SELF=${CLOSE195_SELFTEST:-0}
case "$SELF" in 0|1) : ;; *) die "CLOSE195_SELFTEST=[$SELF] 只许 0/1（坑 489/659）" ;; esac

# ---- 判定行模板 + 抽取尺：单源，开局先往返自校（坑 672）----
JTMPL='CLOSE195: OK 重链入树已自证（src 1 件 + 新面 1 张）｜改动集现取 %s 件（仓内 %s 件 / 面树归因 %s 件）交付件点名 %s/%s｜step195 反抽 %s 段与现盘再算逐位等值｜三账 %s/%s/%s，tunnel 零动 %s 行 %s｜四面 sha %s/%s/%s + 195A %s｜面↔痕交叉 红判据名 %s 条全部在面文件、零命中 parse-config｜order191 %s 臂 %s/%s/%s 牙串 %s 条 %s 三件台架==仓内｜全量三轮 %s/轮 fail=0 且比本批 src 新｜起点盘 tree194 %s 条漂离实测 %s 件全归因、新盘 tree195 %s 条（%s）｜工件态 %s 三枚 旧锚 %s 新锚 %s'
jbuild(){ printf "$JTMPL" "$@"; }
P0='s/^CLOSE195: OK 重链入树已自证（src 1 件 \+ 新面 1 张）｜改动集现取 ([0-9]+) 件（仓内 ([0-9]+) 件 \/ 面树归因 ([0-9]+) 件）交付件点名 ([0-9]+)\/([0-9]+)｜step195 反抽 ([0-9]+) 段与现盘再算逐位等值｜.*/\1 \2 \3 \4 \5 \6/p'
P1='s/^.*｜三账 ([0-9]+)\/([0-9]+)\/([0-9A-Za-z]+)，tunnel 零动 ([0-9]+) 行 ([0-9a-f]{12})｜.*/\1 \2 \3 \4 \5/p'
P2='s/^.*｜四面 sha ([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12}) \+ 195A ([0-9a-f]{12})｜.*/\1 \2 \3 \4/p'
P3='s/^.*面↔痕交叉 红判据名 ([0-9]+) 条全部在面文件、零命中 parse-config｜.*/\1/p'
P4='s/^.*｜order191 ([0-9]+) 臂 ([0-9]+)\/([0-9]+)\/([0-9]+) 牙串 ([0-9]+) 条 ([0-9a-f]{12}) 三件台架==仓内｜.*/\1 \2 \3 \4 \5 \6/p'
P5='s/^.*｜全量三轮 ([0-9]+)\/轮 fail=0 且比本批 src 新｜.*/\1/p'
P6='s/^.*｜起点盘 tree194 ([0-9]+) 条漂离实测 ([0-9]+) 件全归因、新盘 tree195 ([0-9]+) 条（(新建固化|SAME)）｜.*/\1 \2 \3 \4/p'
P7='s/^.*｜工件态 (pre|post) 三枚 旧锚 ([0-9a-f]{8}) 新锚 (未换|[0-9a-f]{8})$/\1 \2 \3/p'
jextract(){ local L=$1
  { sed -nE "$P0" <<<"$L"; sed -nE "$P1" <<<"$L"; sed -nE "$P2" <<<"$L"; sed -nE "$P3" <<<"$L"
    sed -nE "$P4" <<<"$L"; sed -nE "$P5" <<<"$L"; sed -nE "$P6" <<<"$L"; sed -nE "$P7" <<<"$L"; } | tr '\n' ' ' | sed 's/ *$//'
}
DJ=(11 11 5 4 4 9 730 25 0 1337 581983240380 aff532c3dbb6 59634405ec69 756aa1daa8a8 63851cb005cf \
    10 9 9 9 0 8 c180609b2f4e 15679 38 1 44 新建固化 pre 30c49307 未换)
[ "$(printf '%s' "$JTMPL" | grep -o '%s' | wc -l)" = "${#DJ[@]}" ] \
  || die "模板 %s 位数实测 $(printf '%s' "$JTMPL" | grep -o '%s' | wc -l) ≠ 样板词元 ${#DJ[@]} ⇒ 判定行会漏位（坑 648②）"
for w in "${DJ[@]}"; do case "$w" in *%*) die "样板词元含百分号（[$w]）⇒ 污染 printf 格式串";; esac; done
GOT=$(jextract "$(jbuild "${DJ[@]}")")
[ "$GOT" = "${DJ[*]}" ] || die "判定行往返自校不过：抽出 [${GOT:0:240}] ≠ 样板 [${DJ[*]:0:240}] ⇒ 尺子与文案脱钩，本腿不配开跑（坑 672/648②）"
NSEGD=$(awk -F'｜' '{print NF}' <<<"$(jbuild "${DJ[@]}")")
[ "$NSEGD" = 10 ] || die "样板段数实测 $NSEGD ≠ 10（尺=awk -F'｜' NF）"
say "落点 O=$O LOG=$LOG 前缀=$EXPECT RID=$RID 起点=$BASE 仓=$REPO 面树=$VFACEROOT｜判定行往返自校 ${#DJ[@]} 词元/$NSEGD 段 通过（坑 672）"

miss=""
say "== 0) step195 判定行现取复读 + 逐段与本腿再算值撞平 =="
SL=$O/step195.log
[ -s "$SL" ] || die "缺 $SL 或零字节（坑 536）⇒ 入树腿没跑，本腿没有对象"
nAB=$(grep -cE '^STEP195 ABORT' "$SL"); [ "$nAB" = 0 ] || die "step195.log 含 ABORT 痕 $nAB 行 ⇒ 前置未齐就没跑全量，本腿不得替它记绿（坑 499）"
nOKs=$(grep -cE '^STEP195: OK ' "$SL"); [ "$nOKs" = 1 ] || miss="$miss step195 判定行命中 $nOKs ≠ 1（坑 561）"
nNLs=$(grep -cE '^STEP195: NEEDS-LOOK' "$SL"); [ "$nNLs" = 0 ] || miss="$miss step195.log 含 NEEDS-LOOK 兜底痕 $nNLs 行 ⇒ 与判定行并存，作废（坑 561）"
nSelf=$(grep -cE '^\[SELFTEST\]' "$SL"); [ "$nSelf" = 0 ] || miss="$miss step195.log 行首 SELFTEST 标记 $nSelf 行（坑 489/659）"
S0L0=$(sed -nE 's/^落点 O=([^ ]+) .*/\1/p' "$SL" | head -1)
[ "$S0L0" = "$O" ] || die "step195.log 落点 [$S0L0] ≠ 本腿 \$O [$O]（尺=整行锚定 + 等值）⇒ 沙箱痕不作正式证据（坑 656/660）"
SJ=$(grep -m1 '^STEP195: OK ' "$SL")
NSEGJ=$(awk -F'｜' '{print NF}' <<<"$SJ"); chknum NSEGJ "$NSEGJ"
# 段数尺换钉（批 192 实测）：旧写法拿**本腿**模板段数（10）去量 **step195** 的段数（9）——两条腿的
#   判定行本来就该有各自的段数，这是伪耦合，且它把"上游腿文案改了"误报成"段锚不同源"（红因在尺，坑 676c）。
#   新尺钉 step195 **自己首行的往返自校串**（它声明"段数 A/B"）：A==B 证它自校自洽，NSEGJ==A 证它的
#   判定行与它自己的模板同形；出处是 step195.log，与本腿模板无关，且属"更早的冻结出处"（坑 668）。
SELT=$(sed -nE 's/.*（段数 ([0-9]+)\/([0-9]+)、.*/\1 \2/p' "$SL" | head -1)
[ -n "$SELT" ] || die "step195.log 里抽不出自校声明的「段数 A/B」（尺=sed 行内锚，首行实测 [$(head -1 "$SL" | cut -c1-70)]）⇒ 上游腿的自校串形变了，先怀疑尺（坑 653）"
read -r SA SB <<<"$SELT"
[ "$SA" = "$SB" ] || die "step195 自校声明段数 $SA/$SB 两侧不等（尺=同一行反向抽取）⇒ 它自己的段锚就不自洽（坑 648②）"
[ "$NSEGJ" = "$SA" ] || die "step195 判定行实测段数 $NSEGJ ≠ 它自校声明的 $SA（出处=step195.log 首行与判定行两处，非本腿模板）⇒ 上游腿判定行与模板脱钩（坑 646）"
# 本腿自己再算一遍 step195 的四把尺（日志的数只有被独立复算才有意义，坑 668）
LOCK_GOT=$(grep -rn --include='*.cj' -o '\.lock()' "$REPO/src" | wc -l)
TLOCK_GOT=$(grep -o '\.lock()' "$TUN" | wc -l)
TLINES_GOT=$(wc -l < "$TUN"); TSHA_GOT=$(hex12 "$TUN") || die "tunnel.cj sha12 取形失败"
LD_GOT=$(python3 -c "import json;print(json.load(open('$O/facts.195.json'))['lockdial_total'])" 2>/dev/null)
[ -n "${LD_GOT:-}" ] || die "从 $O/facts.195.json 取不出 lockdial_total ⇒ §0 的复算断了（坑 536）"
[ "$LD_GOT" = "$WANT_LD" ] || miss="$miss facts.195 的 lockdial_total=$LD_GOT ≠ 锚 $WANT_LD（站点账基线 0，新增即红）"
NPUB_GOT=$(grep -c '^[[:space:]]*publishSnapshot(snap)$' "$TUN")
SHA195_GOT=$(hex12 "$FACE195") || die "195A sha12 取形失败"
N_STATIC=$(grep 'check("delay195/' "$FACE195" | grep -vc 'parse-config')
SJLINE=$(printf '%s\n' "$SJ")
J0=$(sed -nE 's/^STEP195: OK 改动集现取 ([0-9]+) 件（src 恰 ([0-9]+) 件 .*/\1 \2/p' <<<"$SJLINE" | tail -1)
J1=$(sed -nE 's/^.*｜三账 ([0-9]+)\/([0-9]+)\/([0-9A-Za-z]+) 零动｜.*/\1 \2 \3/p' <<<"$SJLINE" | tail -1)
J2=$(sed -nE 's/^.*三面 sha 不换 ([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})｜新面 195A ([0-9a-f]{12}) 执行态 ([0-9]+) 条.*/\1 \2 \3 \4 \5/p' <<<"$SJLINE" | tail -1)
J3=$(sed -nE 's/^.*｜全量三轮 pass=([0-9]+)\/轮 fail=0（基数 ([0-9]+)\+净增 ([0-9]+)）$/\1 \2 \3/p' <<<"$SJLINE" | tail -1)
for v in J0 J1 J2 J3; do [ "$(printf '%s\n' "${!v}" | grep -c .)" = 1 ] || miss="$miss step195 判定行抽取 $v 多行/空（坑 648②）"; done
read -r x0NCHG x0SRC <<<"$J0"; read -r xLOCK xTLOCK xLD <<<"$J1"; read -r x185 x189 x190 x195 xN195 <<<"$J2"
read -r xFULL xBASEF xPLUS <<<"$J3"
[ "${xLOCK:-}" = "$LOCK_GOT" ] || miss="$miss step195 印 lock_total=${xLOCK:-空} 而本腿再算 $LOCK_GOT（尺=grep -rn --include='*.cj' -o '.lock()'）⇒ 两把尺不同源"
[ "${xTLOCK:-}" = "$TLOCK_GOT" ] || miss="$miss step195 印 tunnel.lock=${xTLOCK:-空} 而本腿再算 $TLOCK_GOT"
[ "${xLD:-}" = "$WANT_LD" ] || miss="$miss step195 印 lockdial=${xLD:-空} ≠ 锚 $WANT_LD（站点账基线 0，新增即红）"
[ "${x195:-}" = "$SHA195_GOT" ] || miss="$miss step195 印 195A sha=${x195:-空} 而本腿再算 $SHA195_GOT ⇒ 面在入树腿之后又改过（坑 631）"
[ "${xN195:-}" = "$N_STATIC" ] || miss="$miss step195 印 195A 执行态 ${xN195:-空} 条而面文件实计 $N_STATIC"
[ "$((xBASEF + xPLUS))" = "$xFULL" ] || miss="$miss step195 全量恒等式断：${xBASEF:-?} + ${xPLUS:-?} ≠ ${xFULL:-?}（坑 662）"
[ "${xPLUS:-}" = "$N_STATIC" ] || miss="$miss step195 净增 ${xPLUS:-空} ≠ 195A 执行态判据 $N_STATIC ⇒ 全量涨了但不是这张面涨的（坑 648①）"
NRECAL=5
say "  step195 现盘账（本腿再算）：判定行 1 条 / $NSEGJ 段｜撞平项 lock_total、tunnel.lock、lockdial、195A sha、195A 条数、全量恒等式（复算 $NRECAL 把尺 + 2 条恒等式）｜改动集 ${x0NCHG:-?} 件 src ${x0SRC:-?} 件"

say "== 1) 改动集双尺（仓内 git ∪ 面树时间尺）+ 交付件点名 + dirty 键印证 =="
git -C "$REPO" cat-file -e "$BASE^{commit}" 2>/dev/null || die "起点 $BASE 不存在（坑 646）"
CHG_R=$( { git -C "$REPO" diff --name-only "$BASE"..HEAD; git -C "$REPO" diff --name-only HEAD
           git -C "$REPO" status --porcelain | sed -E 's/^.{3}//; s/.* -> //'; } | sed '/^$/d' | LC_ALL=C sort -u )
NR=$(printf '%s\n' "$CHG_R" | grep -c .); [ "$NR" -gt 0 ] || die "仓内改动集实测 0 件（尺=git diff/status 并集）⇒ 本批没落盘"
NUNTRACK=$(git -C "$REPO" status --porcelain | grep -c '^??')
DIRTYKEY=$(python3 -c "import json;print(json.load(open('$O/baseline.json'))['dirty'])" 2>/dev/null)
[ -n "${DIRTYKEY:-}" ] || miss="$miss 基线里没有 dirty 键（坑 661 要求它作为环境快照键存在并回显）"
[ "$DIRTYKEY" != 0 ] || miss="$miss 基线 dirty=$DIRTYKEY 而仓内未跟踪实测 $NUNTRACK 件 ⇒ 环境快照键与真盘不一致，回显会撒谎（坑 661 的印证腿）"
FT0=$(git -C "$REPO" log -1 --format=%ct "$BASE")
CHG_V=$(find "$VFACEROOT/src" -name '*.cj' -newermt "@$FT0" | LC_ALL=C sort)
NV=$(printf '%s\n' "$CHG_V" | grep -c .); [ "$NV" -gt 0 ] || miss="$miss 面树时间尺漂动 0 件（尺=find -newermt @$FT0）⇒ 本批新增了面件，0 说明尺坏了（假白名单，坑 638）"
VF_DEL=( "src/main.cj" "src/t_delay195.cj" )
HITV=0; VNM=""
for rel in "${VF_DEL[@]}"; do grep -qxF "$VFACEROOT/$rel" <<<"$CHG_V" && HITV=$((HITV+1)) || VNM="$VNM $rel"; done
[ "$HITV" = "${#VF_DEL[@]}" ] || miss="$miss 面树归因清单有件未被时间尺抓到：$VNM（命中 $HITV/${#VF_DEL[@]}）"
NDELIV=0; DMISS=""
for f in "$SRC1" tools/refactor-gate/gate/teeth195a.sh tools/refactor-gate/gate/order191.sh tools/refactor-gate/stage/DELAY-195.md; do
  NDELIV=$((NDELIV+1)); grep -qxF "$f" <<<"$CHG_R" || DMISS="$DMISS $f"
done
NREC=$(printf '%s\n' "$CHG_R" | grep -c '^tools/refactor-gate/gate/step195.sh$')
[ "$NREC" = 1 ] || DMISS="$DMISS tools/refactor-gate/gate/step195.sh"
[ -z "$DMISS" ] || miss="$miss 交付件在改动集里缺点名：$DMISS（尺=grep -qxF 整行于 git 并集，点名 $NDELIV 件）"
NCHAIN=$(( $(printf '%s\n' "$CHG_R" | grep -c '^tools/refactor-gate/') + 0 ))
say "  双尺现取：仓内 $NR 件（未跟踪 $NUNTRACK，基线 dirty=$DIRTYKEY 非零印证通过）／面树归因 $NV 件（清单 ${#VF_DEL[@]} 件逐条命中 $HITV）｜交付件点名 $NDELIV 齐 + step195 在盘"

say "== 2) 面↔痕交叉（红判据名必须真实存在于面文件；teeth 的红不是恒红的另一种证法）=="
[ -s "$O/teeth195a.A1.red" ] || die "缺 $O/teeth195a.A1.red（坑 536）⇒ 主证臂没有读数"
NRD=$(wc -l < "$O/teeth195a.A1.red")
BADN=0
while read -r nm; do
  [ -n "$nm" ] || continue
  grep -qF "check(\"$nm\"" "$FACE195" || BADN=$((BADN+1))
done < "$O/teeth195a.A1.red"
[ "$BADN" = 0 ] || miss="$miss A1 红集合里有 $BADN 条判据名在面文件里找不到（尺=逐条 grep -qF check(\"名\")）⇒ 红因不在被测面上（坑 638/657）"
NPC=$(grep -c 'parse-config' "$O/teeth195a.A1.red")
[ "$NPC" = 0 ] || miss="$miss A1 红集合含不可达的 parse-config 守卫腿 $NPC 条 ⇒ 恒等式基数会把面判成畸形（面侧早退腿不入分母）"
[ "$NRD" = 10 ] || miss="$miss A1 红条数实测 $NRD ≠ 10（尺=wc -l，工单 DELAY-195 §5 的字面预期）⇒ 红集合形状变了，先归因再入库"
say "  面↔痕交叉：A1 红 $NRD 条，逐条在面文件命中（对不上 $BADN 条）、parse-config 命中 $NPC 条（须 0）"

say "== 3) teeth195a 现盘（与 step195 §4 同尺但独立读，不互抄）=="
TL=$O/teeth195a.log
[ -s "$TL" ] || die "缺 $TL（坑 536）"
[ "$(sed -nE 's/^落点 O=([^ ]+) .*/\1/p' "$TL" | head -1)" = "$O" ] || miss="$miss teeth195a.log 落点与本腿 \$O 不等（坑 656）"
[ "$(grep -cE '^TEETH195A: OK ' "$TL")" = 1 ] || miss="$miss teeth 判定行不是恰 1 条（坑 561）"
[ "$(grep -cE '^TEETH195A: NEEDS-LOOK' "$TL")" = 0 ] || miss="$miss teeth 含 NEEDS-LOOK 兜底痕 ⇒ 作废（坑 561）"
[ "$(grep -cE '^\[RESTORE\] FATAL' "$TL")" = 0 ] || miss="$miss teeth 含 [RESTORE] FATAL ⇒ 还原自证本身红着（坑 655）"
NTARM=$(sed -nE "s/^ARMS='([^']*)'/\1/p" "$GG/teeth195a.sh" | tr ' ' '\n' | grep -c .)
NTK=$(ls "$O"/teeth195a.A*.ok 2>/dev/null | wc -l | tr -d ' ')
[ "$NTK" = "$NTARM" ] || miss="$miss teeth 合格标记 $NTK ≠ 驱动臂数 $NTARM（尺=ls 计数 × 臂表实测）⇒ 有臂没走完"
[ "$NTARM" = 5 ] || miss="$miss teeth 臂表实测 $NTARM ≠ 5（工单 §5 五臂）⇒ 尺子数不出臂（坑 646）"
RS=$(sed -nE 's/^\[RESTORE\] sha12 proxies=([0-9a-f]{12}) face195=([0-9a-f]{12})（.*/\1 \2/p' "$TL" | tail -1)
read -r rsp rsf <<<"${RS:-NONE NONE}"
NOWP=$(hex12 "$REPO/$SRC1") || die "现盘 proxies sha12 取形失败"
chkhex rsp "$rsp"; chkhex rsf "$rsf"
[ "$rsp" = "$NOWP" ] || miss="$miss teeth 还原后 proxies=$rsp ≠ 本腿现盘 $NOWP ⇒ 产品树带着注入痕进了后续腿（坑 561/668）"
[ "$rsf" = "$SHA195_GOT" ] || miss="$miss teeth 还原后 face195=$rsf ≠ 现盘 $SHA195_GOT"
[ "$NOWP" = "$SHA_PROXY" ] || miss="$miss proxies.cj 现盘 $NOWP ≠ 本批起点锚 $SHA_PROXY ⇒ 修复件被中途改形（先核 numstat）"
[ "$(grep -cE '^\[RESTORE\] 还原后复跑 195A：pass='"$WANT195"' fail=0 RESULT: PASS' "$TL")" = 1 ] \
  || miss="$miss teeth 缺『还原后复跑 pass=$WANT195 fail=0』串（尺=grep -cE 整行锚）⇒ 还原态下面不绿"
say "  teeth 现盘：臂 $NTARM（标记 $NTK）｜还原 sha $rsp/$rsf == 现盘 $NOWP/$SHA195_GOT == 起点锚 $SHA_PROXY/$SHA195"

say "== 4) 顺序哨兵 + 台架↔仓内对拍（本批改了 order191.sh 与 teeth195a.sh）=="
OL=$O/order191.log; TEF=$O/order191.teeth.txt
[ -s "$OL" ] && [ -s "$TEF" ] || die "缺 order191 现盘或牙串（坑 536）⇒ 形状主张退回纯文字"
[ "$(grep -cE '^\[SELFTEST\]' "$OL")" = 0 ] || miss="$miss order191.log 行首 SELFTEST $(( $(grep -cE '^\[SELFTEST\]' "$OL") )) 行（坑 489/659）"
oline=$(sed -nE 's/^臂数 ([0-9]+) 通过 ([0-9]+) 失败 ([0-9]+)$/\1 \2 \3/p' "$OL" | tail -1)
read -r ON OP OF <<<"$oline"
[ -n "${ON:-}" ] || miss="$miss order191 臂账抽取失败（[$oline]）（坑 646）"
[ "$(( ${OP:-0} + ${OF:-0} ))" = "${ON:-0}" ] && [ "${OF:-0}" = 0 ] || miss="$miss order191 臂账 [$oline] 不自洽"
[ "${ON:-}" = "$ORDER_N" ] || miss="$miss order191 臂账 ${ON:-?} ≠ 锚 $ORDER_N（批 189 九臂）"
[ "$OL" -nt "$GG/order191.sh" ] || miss="$miss order191.log 不比仓内 order191.sh 新 ⇒ 改了守卫没重跑九臂（坑 499）"
TE_SHA=$(hex12 "$TEF") || die "牙串 sha12 取形失败"; TEN=$(grep -c . "$TEF")
[ "$TE_SHA" = "$TE_SHA_WANT" ] || miss="$miss 牙串 sha $TE_SHA ≠ 锚 $TE_SHA_WANT（批 189 收盘锚，冻结件不许改）"
[ "$TEN" = "$TE_N" ] || miss="$miss 牙串条数 $TEN ≠ 锚 $TE_N"
NPAIR=0; PAIRMISS=""
for f in order191.sh teeth195a.sh step195.sh; do
  NPAIR=$((NPAIR+1))
  [ -s "$G/$f" ] || { PAIRMISS="$PAIRMISS $f(台架缺)"; continue; }
  cmp -s "$G/$f" "$GG/$f" || PAIRMISS="$PAIRMISS $f(不同字节)"
done
[ -z "$PAIRMISS" ] || miss="$miss 台架↔仓内对拍红：$PAIRMISS（尺=cmp -s，点名 $NPAIR 件）⇒ 跑的不是入仓件（坑 542）"
say "  order191 ${ON:-?}/${OP:-?}/${OF:-?} 锚 $ORDER_N｜牙串 $TEN 条 $TE_SHA｜三件台架==仓内（$NPAIR 件）"

say "== 5) 全量三轮现盘自洽（读 $O/g0.log，锚件 g0.log.pre195 只作对照）=="
[ -s "$O/g0.log" ] || die "缺 $O/g0.log（坑 536）"
N3=$(grep -cE '^round[0-9]+ rc=0 exc=0 pass=[0-9]+ fail=0 [0-9]{2}:[0-9]{2}:[0-9]{2}$' "$O/g0.log")
[ "$N3" = 3 ] || miss="$miss g0.log 合格轮 $N3 ≠ 3（整行锚定）"
UP=$(sed -nE 's/^round[0-9]+ rc=0 exc=0 pass=([0-9]+) fail=0 .*$/\1/p' "$O/g0.log" | sort -u)
[ "$(printf '%s\n' "$UP" | grep -c .)" = 1 ] || miss="$miss g0 三轮 pass 数不唯一（$(tr '\n' ' ' <<<"$UP")）⇒ 面数自己在漂（坑 648②）"
FULLGOT=$(head -1 <<<"$UP"); chknum FULLGOT "$FULLGOT"
[ "$(sed -nE 's/^round[0-9]+ rc=0 exc=0 pass=[0-9]+ fail=0 ([0-9:]{8})$/\1/p' "$O/g0.log" | wc -l)" = 3 ] || miss="$miss 时刻串抽取不齐 3 行（坑 648②）"
[ "$O/g0.log" -nt "$REPO/$SRC1" ] || miss="$miss g0.log 不比 $SRC1 新 ⇒ 全量跑在修复落盘之前（坑 499）"
[ "$O/g0.log" -nt "$FACE195" ] || miss="$miss g0.log 不比 195A 新 ⇒ 全量跑在面落盘之前"
[ -s "$O/g0.log.pre195" ] || die "缺起点锚 $O/g0.log.pre195（坑 528/536）⇒ 跨批对照没有对照侧（坑 652）"
[ "$(grep -cE '^round[0-9]+ rc=0 exc=0 pass=[0-9]+ fail=0 [0-9]{2}:[0-9]{2}:[0-9]{2}$' "$O/g0.log.pre195")" = 3 ] \
  || miss="$miss g0.log.pre195 合格轮不是 3（对照侧本身不合格）"
BASEGOT=$(sed -nE 's/^round1 rc=0 exc=0 pass=([0-9]+) fail=0 .*$/\1/p' "$O/g0.log.pre195" | head -1)
chknum BASEGOT "$BASEGOT"
[ "$((BASEGOT + N_STATIC))" = "$FULLGOT" ] || miss="$miss 全量恒等式断：起点 $BASEGOT + 面 $N_STATIC ≠ 现盘 $FULLGOT（坑 662）"
say "  全量现盘：三轮 $FULLGOT/轮 fail=0｜对照 g0.log.pre195 = $BASEGOT/轮 ⇒ 净增 $((FULLGOT - BASEGOT)) == 195A 执行态 $N_STATIC"

say "== 6) 起点盘对照 + 新建本批盘（覆盖账：改动件逐条在盘，缺一条即 FATAL）=="
[ -s "$MAN0" ] || die "缺起点盘 $MAN0（坑 536）"
NM0=$(grep -c . "$MAN0"); MAN0SHA=$(hex12 "$MAN0") || die "起点盘 sha12 取形失败"
# 盘形制现取（坑 676a）：本台架里"指纹盘"有两种——$O/faces.preNNN.txt 是 **sha12**、records/treeNNN.manifest
#   是**全 64 位 sha256**。§6 的漂离尺两侧必须同宽度，否则"每一条都漂离"（批 192 实测 38/38 全漂），
#   而那本该被下面的 OFF 尺拦下——OFF 自己又是坏的那条（见下方 comm 注），两坏相叠＝假白名单。
M0W=$(awk 'NR==1{print length($1)}' "$MAN0")
[ "${M0W:-0}" = 64 ] || die "起点盘首行 sha 列宽度 ${M0W:-取不到} ≠ 64 ⇒ 盘形制已变，本腿漂离尺须同步改（不许放宽判据凑绿，坑 676a）"
M0WD=$(awk '{ if (length($1) != 64) b++ } END { print b+0 }' "$MAN0")
[ "$M0WD" = 0 ] || die "起点盘有 $M0WD 行 sha 列非 64 位（尺=逐行 length）⇒ 混形盘（上一批固化时把两种宽度混写进去了，坑 676a）"
[ "$NM0" = "$WANT_MAN0" ] || miss="$miss 起点盘条数 $NM0 ≠ 锚 $WANT_MAN0（尺=grep -c .）⇒ 盘的形制被改过"
CHG_ABS=$(while read -r f; do printf '%s\n' "$REPO/$f"; done <<<"$CHG_R" | LC_ALL=C sort)
DISK=$(while read -r p; do [ -f "$p" ] && printf '%s  %s\n' "$(fsha "$p")" "$p"; done < <(awk '{print $2}' "$MAN0") | LC_ALL=C sort)
NDISK=$(printf '%s\n' "$DISK" | grep -c .)
[ "$NDISK" = "$NM0" ] || die "现采盘得 $NDISK 条 ≠ 起点盘 $NM0 条（尺=两把计数对撞）⇒ 有路径指向缺件/被删（坑 536/648①）"
DRIFT=$(join -1 2 -2 2 <(LC_ALL=C sort -k2 "$MAN0" | awk '{print $1" "$2}') <(LC_ALL=C sort -k2 <<<"$DISK" | awk '{print $1" "$2}') 2>/dev/null | awk '$2!=$3{print $1}' | LC_ALL=C sort)
NDR=$(printf '%s\n' "$DRIFT" | grep -c .); NDRO=0
# 坑 660 复发（第三次）：`comm -23 <<<A <<<B` 只把**最后一个** here-string 接到 stdin、命令行上一个
#   操作数都没有 ⇒ comm 报 "missing operand"、stdout 为空 ⇒ NNT 恒 0 ⇒ NDRO 恒 0，
#   即"本批改动件必须逐条在起点盘上"这条闸**从来没有生效过**（而它正是挂账 #179 立的那条）。
[ -n "$CHG_ABS" ] || die "改动集仓内侧绝对路径串为空 ⇒ 差集尺没有输入（坑 660 的输入非空断言）"
NOTON=$(LC_ALL=C comm -23 <(printf '%s\n' "$CHG_ABS" | LC_ALL=C sort) <(awk '{print $2}' "$MAN0" | LC_ALL=C sort))
NTRC=$?
[ "$NTRC" = 0 ] || die "comm 退出码 $NTRC ≠ 0（尺=现取 rc）⇒ 差集算子坏了，不许拿它的空输出当「改动件都在盘上」（坑 660）"
NNT=$(printf '%s\n' "$NOTON" | grep -c .)
# 「改动件必须逐条在起点盘上」这条闸的语义要分开两事（批 192 实测 11 件"不在盘"，其中 7 件是
#   本批新建的文件——它们不可能在上一批的盘上，硬断言恒 0 就是把尺子写成必红）：
#   ① 既有件（git tracked）却不在起点盘 ⇒ 起点盘覆盖不足，**点名**印出（这些件必须进新盘，由 MISS2 兜）；
#   ② 新增件（untracked）不在起点盘 ⇒ 合法，只计数。
#   真正 FATAL 的是"既有缺盘件没进新盘"（§6 下面的 MISS2/MISS2V 已断言），不是"既有件不在起点盘"。
NNT_OLD=""; NNT_NEW=""
while read -r pp; do
  [ -n "$pp" ] || continue
  rel=${pp#$REPO/}
  if git -C "$REPO" ls-files --error-unmatch "$rel" >/dev/null 2>&1; then NNT_OLD="$NNT_OLD $rel"
  else NNT_NEW="$NNT_NEW $rel"; fi
done <<<"$NOTON"
OLDN=$(printf '%s\n' $NNT_OLD | grep -c .); NEWN=$(printf '%s\n' $NNT_NEW | grep -c .)
[ "$((OLDN + NEWN))" = "$NNT" ] || die "不在盘件分类自相矛盾：既有缺盘 $OLDN + 新增 $NEWN ≠ 差集 $NNT（尺=逐件 git ls-files 分类计数）⇒ 分类循环漏件（坑 648②）"
[ "$NNT" = 0 ] || NDRO=$NNT
# 漂离的合法解释集＝**仓内 ∪ 面树**两侧改动件。批 192 实测真漂离恰 1 件（verify/src/main.cj，注册新面用的
#   仓外件）⇒ 只减仓内侧会把合法漂离判成"被偷改"（假红），只改宽度不改减数等于换个方向再踩一次。
ALLCHG=$( { printf '%s\n' "$CHG_ABS"; printf '%s\n' "$CHG_V"; } | LC_ALL=C grep -v '^$' | LC_ALL=C sort -u )
NALL=$(printf '%s\n' "$ALLCHG" | grep -c .)
[ "$NALL" -gt 0 ] || die "漂离减数为 0 件（尺=仓内∪面树并集计数）⇒ 空减数会让本尺恒真（假白名单，坑 660）"
OFF=$(LC_ALL=C comm -23 <(printf '%s\n' "$DRIFT" | LC_ALL=C sort) <(printf '%s\n' "$ALLCHG" | LC_ALL=C sort) | grep -c .)
[ "$OFF" = 0 ] || miss="$miss 起点盘上有 $OFF 件漂离不在改动集（尺=comm -23 漂离集 减 仓内∪面树，减数现取 $NALL 件）⇒ 有件被偷改而没登记（假白名单）"
say "  起点盘 $MAN0：$NM0 条 $MAN0SHA（盘形制现取 sha 列宽 $M0W）｜漂离实测 $NDR 件（尺=join 同宽全 sha 逐值不等，现采 $NDISK 条对撞）｜未登记漂离 $OFF 件（尺=comm -23 减 仓内∪面树 $NALL 件）｜本批改动件不在起点盘 $NDRO 件＝既有缺盘 $OLDN 件 ＋ 新增 $NEWN 件（尺=comm -23 <(...) 差集后逐件 git ls-files 分类，rc 已断言 $NTRC）"
[ "$OLDN" = 0 ] || say "    既有缺盘点名（起点盘覆盖不足处，本腿要求它们必须进新盘）：$NNT_OLD"
MAN1=${MAN1:-$REC/tree195.manifest}
if [ "$MKMAN" = 1 ]; then
  if [ -s "$MAN1" ]; then
    say "  新盘已存在 ⇒ 只复验不重建（坑 528 只建不改）"
    NMD=$(grep -c . "$MAN1")
    [ "$NMD" -gt "$NM0" ] || miss="$miss 新盘条数 $NMD ≤ 起点 $NM0 ⇒ 改动件没并进来（覆盖账破了，挂账 #179）"
    # 自指豁免必须与固化侧**同一条**：新盘写不下自己（边写边哈希取不到终值），所以改动集里的 $MAN1
    #   这一件在盘上必然没有行。旧写法只让固化侧剔除、复验侧不剔 ⇒ 本腿被自己的路径判红（批 192 实测缺 1 条
    #   恰是 records/tree195.manifest 本身，坑 676d）。豁免要显式计数并断言"剔的就是那 1 件"，否则它会顺手
    #   把别的漏盘件也遮成绿（假白名单）。
    SELF=${MAN1#"$REPO/"}
    MISS2=0; MISS2S=0
    while read -r f; do
      [ -n "$f" ] || continue
      if [ "$f" = "$SELF" ]; then MISS2S=$((MISS2S+1)); continue; fi
      grep -qF "$REPO/$f" "$MAN1" || MISS2=$((MISS2+1))
    done <<<"$CHG_R"
    [ "$MISS2S" = 1 ] || miss="$miss 新盘自指剔除实测 $MISS2S 件 ≠ 1（尺=CHG_R 中等于 $SELF 的件数）⇒ 要么新盘路径已不在改动集（豁免空转），要么改动集里冒 out 出第二个同名件（坑 653）"
    [ "$MISS2" = 0 ] || miss="$miss 新盘缺仓内改动件 $MISS2 条（尺=逐件 grep -F 绝对路径，自指那件已按上条豁免）"
    # 仓外面树同样是本批改动件（新面 t_delay195.cj 与注册用的 main.cj 都在这一侧）——
    # 漏并就是挂账 #179 立的那个洞：起点盘对没登记的件恒真 = 假白名单（art195 §1 正是拿这条当硬闸）。
    MISS2V=0
    while read -r pv; do [ -n "$pv" ] && { grep -qF "$pv" "$MAN1" || MISS2V=$((MISS2V+1)); }; done <<<"$CHG_V"
    [ "$MISS2V" = 0 ] || miss="$miss 新盘缺面树改动件 $MISS2V 条（尺=逐件 grep -F $VFACEROOT 现取路径）⇒ 盘没盖住仓外面树（挂账 #179）"
    KEEPOK=$(comm -23 <(LC_ALL=C sort <<<"$(awk '{print $2}' "$MAN0")") <(LC_ALL=C sort <<<"$(awk '{print $2}' "$MAN1")") | grep -c .)
    [ "$KEEPOK" = 0 ] || miss="$miss 起点盘有 $KEEPOK 行没被新盘保留（尺=comm -23 路径列）⇒ 违反只建不改（坑 528）"
    say "  新盘复验（尺=路径列 grep -F + comm）：$NMD 条对起点 $NM0 条，缺仓内 $MISS2 条 / 缺面树 $MISS2V 条 / 起点漏保留 $KEEPOK 条，自指剔除 $MISS2S 件（=新盘自身）"
    M1ST=SAME
  else
    TMPM=$O/tree195.candidate
    { cat "$MAN0"
      while read -r f; do p=$REPO/$f; [ -f "$p" ] && printf '%s  %s\n' "$(fsha "$p")" "$p"; done <<<"$CHG_R"
      while read -r pv; do [ -f "$pv" ] && printf '%s  %s\n' "$(fsha "$pv")" "$pv"; done <<<"$CHG_V"
    } | awk 'NF==2' | LC_ALL=C sort -k2 | awk '!seen[$2]++' > "$TMPM"
    NCND=$(grep -c . "$TMPM")
    LOST=$(comm -23 <(LC_ALL=C sort <<<"$(awk '{print $2}' "$MAN0")") <(LC_ALL=C sort <<<"$(awk '{print $2}' "$TMPM")") | grep -c .)
    [ "$LOST" = 0 ] || die "候选盘弄丢了起点盘 $LOST 行 ⇒ 不许固化（坑 528）"
    MISS3=0
    while read -r f; do grep -qF "$REPO/$f" "$TMPM" || MISS3=$((MISS3+1)); done <<<"$CHG_R"
    [ "$MISS3" = 0 ] || die "候选盘缺仓内改动件 $MISS3 条 ⇒ 覆盖账没闭合，固化了也是假白名单（挂账 #179）"
    MISS3V=0
    while read -r pv; do [ -n "$pv" ] && { grep -qF "$pv" "$TMPM" || MISS3V=$((MISS3V+1)); }; done <<<"$CHG_V"
    [ "$MISS3V" = 0 ] || die "候选盘缺面树改动件 $MISS3V 条（尺=逐件 grep -F 现取路径）⇒ 新面没进盘，art195 §1 必红（挂账 #179）"
    NADD1=$((NCND - NM0))
    NEWON=$( { while read -r f; do printf '%s\n' "$REPO/$f"; done <<<"$CHG_R"
               while read -r pv; do [ -n "$pv" ] && printf '%s\n' "$pv"; done <<<"$CHG_V"; } | LC_ALL=C sort -u \
              | comm -23 - <(LC_ALL=C sort <<<"$(awk '{print $2}' "$MAN0")") | grep -c . )
    [ "$NADD1" = "$NEWON" ] || die "候选盘净增 $NADD1 条 ≠ 改动集中不在起点盘的 $NEWON 件（尺=comm -23 路径列，坑 660）⇒ 有件静默没并进来（坑 648①）"
    [ "$NADD1" -gt 0 ] || die "候选盘零净增（$NCND==$NM0）而本批改动集实测 仓内 $NR／面树 $NV 件 ⇒ 并盘算子坏了（假白名单，坑 638）"
    cp -p "$TMPM" "$MAN1"; M1ST=新建固化
    say "  固化 $MAN1：$NCND 条（$NM0 沿用 ∪ 仓内 $NR ∪ 面树 $NV，去重按路径；净增 $NADD1 已对 comm 复算）sha12=$(hex12 "$MAN1")"
  fi
else
  [ -s "$MAN1" ] || die "CLOSE195_MKMAN=0 且 $MAN1 不存在 ⇒ 本批起点盘断了（坑 528）"
  M1ST=SAME
fi
[ -s "$FACES1" ] || die "缺 $FACES1（step195 §2 应已固化）⇒ 面树起点盘断了（坑 528）"
NF1=$(grep -c . "$FACES1"); NF0=$(grep -c . "$FACES0")
[ "$((NF0 + 1))" = "$NF1" ] || miss="$miss 面树盘条数 $FACES0=$NF0 → $FACES1=$NF1 不是 +1（本批恰好新增 1 个面件）"

say "== 7) 工件起点账（锚源 $ART_PREV 两行配对痕；pre/post 两态由下面 ART_STATE 判定，坑 649 顺序耦合）=="
[ -s "$ART_PREV" ] || die "缺上一批工件痕 $ART_PREV（坑 528/649）⇒ 起点没对照侧"
# 配对尺照 art194.log 的实印形重写（坑 653：新探针先在盘单跑看命中，别看形猜）：
#   两空格 + name + 两空格 + sha12=<12> + mtime=<...> + 字节=<N> + 全角括号说明行，紧跟四空格「完整 sha256 <64hex>」
PAIR7=$(awk '
  /^  [^ ]+  sha12=[0-9a-f]{12}  mtime=/ { if (m) { print "PROMISCUOUS"; exit }
      n=$1; s12=$0; sub(/^.*sha12=/,"",s12); sub(/ .*$/,"",s12)
      b=$0; sub(/^.*字节=/,"",b); sub(/（.*$/,"",b); m=1; next }
  /^    完整 sha256 [0-9a-f]{64}$/ { if (!m) { print "ORPHAN"; exit } print n "|" s12 "|" $3 "|" b; m=0 }
  END { if (m) print "DANGLING" }' "$ART_PREV")
case "$PAIR7" in
  ""|*PROMISCUOUS*|*ORPHAN*|*DANGLING*) die "从 $ART_PREV 配不出工件对（实测 [${PAIR7:0:90}]，尺名=awk 两行状态机）⇒ 痕形变了，先怀疑尺而不是树（坑 653）";;
esac
N7=$(printf '%s\n' "$PAIR7" | grep -c .)
[ "$N7" = 3 ] || die "批 191 痕配到 $N7 枚 ≠ 3 枚（core/cli/wrapper，尺名=awk 输出行数）⇒ 工件清单换了，本腿的起点锚断（坑 651）"
ARTDIR=${ARTDIR:-/home/zen/MiaoMeng/artifacts/beta1}
ARTSHA0=$(awk -F'|' '$1=="harbor-core-linux-x86_64"{print $2}' <<<"$PAIR7")
[ -n "$ARTSHA0" ] || die "配对痕里没有 harbor-core-linux-x86_64 行（尺名=awk -F 首列整词）⇒ 判定行的工件锚没落点（坑 638）"
chkhex ARTSHA0 "$ARTSHA0"
# 两态自动判定（坑 649 的正面解法：不是"重跑就跳过 §7"，而是"重跑必须换成 post 锚继续有牙"）。
ART_PRE=${ART_PRE:-$O/art195.log}
ART_STATE=${ART_STATE:-auto}
NEWC=""; NEWS=""
if [ "$ART_STATE" = auto ]; then
  if [ -s "$ART_PRE" ] && [ "$(grep -cE '^ART195: OK ' "$ART_PRE")" = 1 ]; then ART_STATE=post
  else ART_STATE=pre; fi
  say "  工件态自动判定=$ART_STATE（尺=grep -cE 行首锚 ^ART195: OK 于 $ART_PRE，实测 $(grep -cE '^ART195: OK ' "$ART_PRE" 2>/dev/null) 条）"
fi
case "$ART_STATE" in
  pre|post) : ;;
  *) die "ART_STATE=$ART_STATE 不是 pre/post/auto 之一 ⇒ 这条闸空转（坑 653）";;
esac
ARTDESC="仍等批 191"
if [ "$ART_STATE" = post ]; then
  NEWC=$(awk -v F=harbor-core-linux-x86_64 '$2==F{print substr($1,1,12)}' "$ARTDIR/SHA256SUMS")
  NEWS=$(awk -v F=miaomeng-cli-linux-x86_64 '$2==F{print substr($1,1,12)}' "$ARTDIR/SHA256SUMS")
  [ "${#NEWC}" = 12 ] || die "post 态从 $ARTDIR/SHA256SUMS 取不到新 core 锚（实测 [$NEWC]，尺=awk \$2 精确匹配 + substr 12）⇒ 工件腿没落 SUMS 或清单形变了（坑 653）"
  [ "${#NEWS}" = 12 ] || die "post 态取不到新 cli 锚（实测 [$NEWS]，尺同上）"
  # 对照侧目录由 $ARTDIR 派生（本腿没有 art 腿的 $MM 变量——批 192 实测：照抄别腿变量名 ⇒ set -u 下
  #   line 400 unbound，且 `2>/dev/null` 把 bash 自己的报错与 die 的报错混成两条同文（坑 676f）。
  PRE195=${PRE195:-${ARTDIR%/*}/pre195}
  [ -d "$PRE195" ] || die "post 态缺对照侧目录 $PRE195（尺=${ARTDIR%/*}/pre195 派生 + -d）⇒ 换了多少没得比（坑 536）"
  PREC=$(hex12 "$PRE195/harbor-core-linux-x86_64") || die "对照侧 $PRE195/harbor-core-linux-x86_64 取 sha12 失败（尺=hex12）"
  [ "$PREC" = "${ARTSHA0:0:12}" ] || die "post 态对照侧 pre195 core=$PREC ≠ 批 191 锚 ${ARTSHA0:0:12} ⇒ 对照侧被本批新件污染（坑 528/676e）"
  NOWC=$(hex12 "$ARTDIR/harbor-core-linux-x86_64")
  [ "$NOWC" = "$NEWC" ] || die "post 态现盘 core=$NOWC ≠ SUMS 新锚 $NEWC ⇒ 工件与清单两套值（红线②）"
  ARTDESC="本批 art195 已换（对照侧撞批 191 锚 ${ARTSHA0:0:12}）"
fi
DELTA=""   # 逐枚现取（坑 648①：Δ 不许写死，post 态才有值）
nP7=0
while IFS='|' read -r nm s12 full bb; do
  [ -n "${nm:-}" ] || continue
  nP7=$((nP7 + 1))
  [ "${#full}" = 64 ] || die "$nm 痕内完整 sha 长度 ${#full} ≠ 64（尺名=字符串长度）⇒ 抽取错位（坑 646）"
  [ "${full:0:12}" = "$s12" ] || die "$nm 痕自相矛盾：sha12=$s12 而完整 sha 前 12 位是 ${full:0:12}（尺名=串前缀）⇒ 这条痕不可信，本腿停（坑 561）"
  [ -s "$ARTDIR/$nm" ] || die "现盘缺工件 $ARTDIR/$nm 或零字节（坑 536）"
  mt=$(stat -c %Y "$ARTDIR/$nm")
  [ "$mt" -lt "$T0" ] || die "$nm 的 mtime（$mt）不早于本腿起表（$T0）⇒ 盘上工件在本腿期间被动过，读到的不再是批 191 出货态"
  real=$(hex12 "$ARTDIR/$nm") || die "$nm 现盘 sha12 取形失败"
  if [ "$ART_STATE" = post ]; then
    # post 态（本腿在 art195 之后重跑，为的是重钉终盘 / 链件改动重来）：core/cli 必须已换且撞 SUMS 新锚，
    #   wrapper 一枚仍须撞批 191 痕。pre 态保持原断言。两态都不许"整条跳过"——跳了就是把起点账删掉（假白名单）。
    case "$nm" in
      harbor-core-linux-x86_64)
        [ "$real" != "$s12" ] || miss="$miss post 态 core 现盘仍等批 191 痕 $s12 ⇒ art195 判定行说换了而盘上没换（K1 假绿，坑 649）" ;;
      miaomeng-cli-linux-x86_64)
        [ "$real" != "$s12" ] || miss="$miss post 态 cli 现盘仍等批 191 痕 $s12 ⇒ cli 没吃到重建（K1）" ;;
      *)
        [ "$real" = "$s12" ] || miss="$miss $nm（wrapper）现盘 $real ≠ 批 191 痕 $s12 ⇒ 本批没动 wrapper 却漂了，须单独归因" ;;
    esac
  else
    [ "$real" = "$s12" ] || miss="$miss $nm 现盘 sha12=$real ≠ 批 191 痕 $s12（出处 $ART_PREV）⇒ 本腿跑在 art195 之后或工件被换过（坑 649 顺序耦合；重跑腿请同行前缀赋值 ART_STATE=post）"
  fi
  rb=$(stat -c%s "$ARTDIR/$nm")
  if [ "$ART_STATE" = post ]; then
    # post 态的字节账换锚（批 192 实测 Δ=-16/枚）：重建确实换了产物 ⇒ 批 191 痕的字节数在 post 态**必然**漂，
    #   沿用 pre 等值锚是自造假红；改钉两把有牙的尺——① 对照侧字节必须撞平旧痕（证对照侧没被本批污染），
    #   ② 现盘 Δ 由 stat 现取并逐枚点名（Δ 的值本身交给 art 腿 §7 包体账与 section 差对撞，本腿不写死）。
    case "$nm" in
      harbor-core-linux-x86_64|miaomeng-cli-linux-x86_64)
        [ -f "$PRE195/$nm" ] || die "post 态缺对照侧文件 $PRE195/$nm（尺=-f，目录派生自 ${ARTDIR%/*}/pre195）⇒ Δ 没得算（坑 536）"
        pb=$(stat -c%s "$PRE195/$nm")
        [ "$pb" = "$bb" ] || miss="$miss $nm 对照侧字节 $pb ≠ 批 191 痕字节 $bb ⇒ 对照侧不是批 191 出货态（坑 528/676e）"
        DELTA="$DELTA $nm=$((rb - pb))" ;;
      *)
        [ "$rb" = "$bb" ] || miss="$miss $nm（wrapper）现盘字节 $rb ≠ 痕字节 $bb ⇒ 本批没动 wrapper 却变了大小，须单独归因（坑 646）" ;;
    esac
  else
    [ "$rb" = "$bb" ] || miss="$miss $nm 现盘字节 $rb ≠ 痕字节 $bb（尺名=stat -c%s vs 痕内 字节= 捕获）⇒ sha 同而字节不同是自相矛盾，先查尺（坑 646）"
  fi
done <<<"$PAIR7"
[ "$nP7" = "$N7" ] || die "工件循环实测 $nP7 枚 ≠ 配对尺输出 $N7 枚 ⇒ 有行没进循环（坑 648①）"
if [ "$ART_STATE" = post ]; then
  BDESC="$N7 枚 mtime 早于本腿起表、wrapper 字节撞平、重建件 Δ 现取（$DELTA）"
else
  BDESC="$N7 枚逐枚字节撞平且 mtime 早于本腿起表"
fi
say "  工件起点账（尺=$ART_PREV 两行配对 + 现盘 hex12/stat -c%s；post 态另加 $ARTDIR/SHA256SUMS 新锚与 ${PRE195:-无对照侧目录} 旧件）：$BDESC｜态=$ART_STATE（$ARTDESC）｜新锚 core=${NEWC:-不适用} cli=${NEWS:-不适用}"
say "== 8) 基线重定账（重定腿 gate/rebase195.sh 必须已跑：链序 step195→rebase195→close195→art195，坑 636/649）=="
RBLOG=$O/rebase195.log; OLDB=$O/baseline.json.pre195
[ -s "$REC/baseline.json" ] || die "缺 $REC/baseline.json（坑 536）"
[ -s "$RBLOG" ] || die "缺 $RBLOG 或零字节（坑 536）⇒ 本批 src 动了 lines，基线不重定就是下批拿旧尺量新树（坑 636）"
nROK=$(grep -cE '^REBASE195: OK ' "$RBLOG")
[ "$nROK" = 1 ] || die "rebase195.log 的判定行实测 $nROK 条 ≠ 1（尺名=grep -cE 行首锚）⇒ 重定腿没绿或日志截半，本腿不替它记绿（坑 499/561）"
nRNL=$(grep -cE '^REBASE195: NEEDS-LOOK' "$RBLOG")
[ "$nRNL" = 0 ] || die "rebase195.log 含 NEEDS-LOOK 兜底痕 $nRNL 行 ⇒ 与判定行并存即作废（坑 561）"
[ "$RBLOG" -nt "$O/baseline.json" ] || die "$RBLOG 不比 $O/baseline.json 新 ⇒ 复验跑在重定之前（尺名=-nt，坑 649）"
[ -s "$OLDB" ] || die "缺重定前归档 $OLDB ⇒ 重定没有对照侧（坑 528：必须先 cp -p 再刷）"
FRL=$O/facts.195.json
[ -s "$FRL" ] || die "缺 $FRL（step195 §1b 应已采）⇒ facts 侧断了"
# 两侧不同刻：baseline 由 rebase195 现采写入，facts.195 由 step195 现采 ⇒ 等值断言不是同源自证（坑 668）
python3 - "$O/baseline.json" "$OLDB" "$REC/baseline.json" "$FRL" "$REPO" 2>&1 <<'PY' | tee -a "$LOG"
import json, subprocess, sys
new, old, rec, fa, repo = (json.load(open(p, encoding="utf-8")) if i < 4 else p for i, p in enumerate(sys.argv[1:6]))
assert len(new) == 50, f"重定后键数 {len(new)} ≠ 50 ⇒ 基线 50 键是设计（坑 636）"
assert list(new) == list(old), "键序与重定前不同 ⇒ 须按上一批键序重排再入库（坑 636）"
raw = open(sys.argv[1], encoding="utf-8").read()
assert raw == json.dumps(new, indent=2, ensure_ascii=True) + "\n", "写法不是 indent=2+ensure_ascii=True+末尾换行（坑 636）"
assert open(sys.argv[3], encoding="utf-8").read() == raw, "records/baseline.json 与台架基线不逐字节相同 ⇒ 重定没入库（下批读旧尺，坑 636）"
exempt = {"head", "lex_stripped_files", "lex_removed_ranges"}
drift = sorted(k for k in new if k in fa and k not in exempt and new[k] != fa[k])
assert not drift, f"重定后仍有非豁免键与 step195 现采不同值（手改而非重采，或两刻之间树被动过）：{drift}"
assert new["lines"] == fa["lines"], f"lines 基线 {new['lines']} ≠ facts {fa['lines']} ⇒ 本批唯一该动的值键没动"
assert old["head"] == new["head"], f"head 键本批不并账（TODO-M1 待业主拍板）：重定前 {old['head']} vs 重定后 {new['head']}"
anc = subprocess.run(["git", "-C", repo, "merge-base", "--is-ancestor", str(new["head"]), "HEAD"], capture_output=True).returncode
assert anc == 0, f"基线 head={new['head']} 不是 HEAD 的祖先（rc={anc}）⇒ 尺子采自另一棵树（坑 631）"
print(f"  重定自证：50 键、键序同 pre195、写法 round-trip 逐字节、records==台架、lines {old['lines']}->{new['lines']}（与 facts.195 同值）、head 沿用 {new['head']}（祖先校验过；TODO-M1 未拍板故不并账）")
print(f"REBASECHK {len(new)} {new['lines']} {old['lines']} {len(drift)}")
PY
[ "${PIPESTATUS[0]}" = 0 ] || die "§8 基线重定自证不过（尺名=上面 python 的断言链）"
RBC=$(sed -nE 's/^REBASECHK ([0-9]+) ([0-9]+) ([0-9]+) ([0-9]+)$/\1 \2 \3 \4/p' "$LOG" | tail -1)
read -r KR1 KR2 KR3 KR4 <<<"${RBC:-NONE NONE NONE NONE}"
for v in KR1 KR2 KR3 KR4; do chknum "$v" "${!v}"; done
{ [ "$KR1" = 50 ] && [ "$KR4" = 0 ] && [ "$KR2" != "$KR3" ]; } \
  || die "REBASECHK 四数不符形：键数 $KR1（须 50）/ 越界键 $KR4（须 0）/ lines $KR3->$KR2（须不等）⇒ 重定账没闭上（坑 648②/636）"
for pair in "nc188:NC188" "nc190:NC190" "nc191:NC191"; do
  lg=${pair%%:*}; tag=${pair##*:}
  [ -s "$O/$lg.log" ] || die "缺 $O/$lg.log 或零字节（坑 536）⇒ 尺子换了没重跑 NC 腿（旧绿作废，坑 636）"
  grep -q "^$tag: OK" "$O/$lg.log" || die "$lg.log 无 $tag: OK 判定行（实测 $tag 行 $(grep -c "^$tag" "$O/$lg.log") 条）⇒ NC 腿没绿"
  [ "$O/$lg.log" -nt "$O/baseline.json" ] || die "$lg.log 不比 $O/baseline.json 新 ⇒ 读的是旧基线的绿（重定后必须重跑）"
done
say "  重定腿与三 NC 腿时序自洽：rebase195 判定行 1 条、nc188/nc190/nc191 三件皆新于 $O/baseline.json"
# 盘↔现盘逐行等值尺（批 192 实测，坑 676e）：新盘是**上一轮**固化的，之后我又改了 close195.sh ⇒
#   盘上那一行还是旧 sha。这条尺不补，"改动件在盘"只证明路径在册、不证明值在册，
#   下一批拿它当起点盘就会把本批链件的改动读成"漂离未登记"或直接恒真。
#   判据：逐行全宽 sha 对撞，任何漂离都要求归零（删盘让本腿在同一次运行里重建，盘与现值同刻）。
MISM=0; MISMN=""
while read -r msha mpath; do
  [ -n "$mpath" ] || continue
  if [ ! -f "$mpath" ]; then MISM=$((MISM+1)); MISMN="$MISMN 缺文件:${mpath##*/}"; continue; fi
  [ "${#msha}" = 64 ] || { MISM=$((MISM+1)); MISMN="$MISMN 窄行:${mpath##*/}"; continue; }
  [ "$(fsha "$mpath")" = "$msha" ] || { MISM=$((MISM+1)); MISMN="$MISMN ${mpath##*/}"; }
done < "$MAN1"
[ "$MISM" = 0 ] || miss="$miss 新盘与现盘漂离 $MISM 件（尺=逐行 64 位 sha 对撞，件名:$MISMN）⇒ 盘落后于链件改动，删 $MAN1 让本腿重建归零（坑 676e）"
# 终盘 vs 构建时盘（坑 676e 的另一半）：art195 §1 会把它验过、并据此出货的那张盘另存 $O/tree195.manifest.build。
#   本腿若在 art 之后重跑并重钉终盘，文档件必然漂 ⇒ 漂离必须逐件归因，且**只允许文本件**；
#   一旦 src/verify/gate 侧漂了，说明出货内容在 art 之后又被动过 ⇒ 工件必须重建，本腿直接停。
BM=$O/tree195.manifest.build
if [ -s "$BM" ]; then
  BDIFF=""; BN=0; BTEXT=0
  while read -r bsha bpath; do
    [ -n "${bpath:-}" ] || continue
    nsha=$(fsha "$bpath" 2>/dev/null) || continue
    [ "$nsha" = "$bsha" ] && continue
    BN=$((BN + 1)); BDIFF="$BDIFF ${bpath##*/}"
    case "$bpath" in
      "$REPO"/tools/refactor-gate/records/*|"$REPO"/tools/refactor-gate/stage/*) BTEXT=$((BTEXT + 1)) ;;
      *) die "构建时盘对照：$bpath 在 art195 出货之后漂了（终盘 $nsha vs 构建时 $bsha）⇒ 非文本件动过，工件必须重建（坑 649/676e）";;
    esac
  done < "$BM"
  say "  构建时盘对照（尺=$BM sha12 $(hex12 "$BM") 逐行撞终盘现值）：漂离 $BN 件，全部落在 records/stage 文本件（实测文本计数尺 $BTEXT/$BN）⇒ 出货内容未动"
  [ "$BN" = "$BTEXT" ] || die "构建时盘漂离 $BN 件中文本件只 $BTEXT 件 ⇒ 分类尺漏件（坑 648②）"
else
  say "  构建时盘 $BM 不在盘 ⇒ 本腿早于 art195（正常首轮），该对照尺本轮不适用"
fi
NMD=$(grep -c . "$MAN1")   # 两分支都要有值：上一行 say 在 if/else 之外，NMD 只在复验分支里算过（坑 662 跨节变量）
say "  新盘↔现盘逐行对撞（尺=fsha 全宽，盘 $NMD 条不含自身）：漂离 $MISM 件${MISMN:+（$MISMN）}"
if [ -n "$miss" ]; then say "CLOSE195: NEEDS-LOOK rid=$RID 前置未闭合 ⇒$miss"; exit 1; fi
say "  前置点名通过（step195 判定行 1 条 $NSEGJ 段且 $NRECAL 把尺复算撞平｜改动集 仓内 $NR + 面树 $NV 交付件齐｜面↔痕 $NRD 条全命中｜teeth $NTARM 臂还原撞现盘｜order191 ${ON} 臂三件同字节｜全量三轮 $FULLGOT 恒等式闭｜起点盘 $NM0 条漂离 $NDR 未登记 $OFF｜工件 $N7 枚仍等批 191｜基线重定 lines $KR3->$KR2）"
JLINE=$(jbuild "$NR" "$NR" "$NV" "$NDELIV" "$NDELIV" "$NSEGJ" \
  "$LOCK_GOT" "$TLOCK_GOT" "$LD_GOT" "$TLINES_GOT" "$TSHA_GOT" \
  "$SHA185" "$SHA189" "$SHA190" "$SHA195_GOT" "$NRD" \
  "$ON" "$ON" "$OP" "$OF" "$TEN" "$TE_SHA" "$FULLGOT" \
  "$NM0" "$NDR" "$(grep -c . "$MAN1")" "$M1ST" \
  "$ART_STATE" "${ARTSHA0:0:8}" "$(if [ "$ART_STATE" = post ]; then printf '%s' "${NEWC:0:8}"; else printf '未换'; fi)")
read -r C0A C0B C0C C0D C0E C0F C1A C1B C1C C1D C1E C2A C2B C2C C2D C3A C4A C4B C4C C4D C4E C4F C5A C6A C6B C6C C6D C7A C7B C7C <<<"$(jextract "$JLINE")"
[ -n "${C7C:-}" ] || die "反抽位没填满（C7C 空）⇒ 字段数与模板不符（坑 648②）"
for v in C0A C0B C0C C0D C0E C0F C1A C1D C3A C4A C4B C4C C4D C4E C5A C6A C6B C6C; do chknum "$v" "${!v}"; done
# C7A 是工件 sha 的 8 位前缀（十六进制），不是计数——旧列表把它当纯数字量，判定行刚要落盘就 FATAL
#   非纯数字（批 192 实测 C7A=[30c49307]）。尺子按**值形**分类，不能按"最后一个槽"顺手塞进数字环（坑 676d）。
# 尾段三槽按**值形**分别验（坑 676d：把十六进制锚塞进纯数字环，判定行刚要落盘就 FATAL 非纯数字）。
#   C7A=工件态词（pre/post）、C7B=旧锚 8 位 hex、C7C=新锚 8 位 hex 或字面「未换」。
#   本腿 export LC_ALL=C ⇒ 字符类按**字节**取补（坑 664 第五形）：`[^｜]` 排除的是 EF BD 9C 三字节，
#     而「未」= E6 9C AA 含 9C ⇒ 该捕获组对「未换」恒不匹配、P7 静默零输出（首跑实测：自校抽出 27 词元 vs 样板 30）。
#     故尾槽一律用**值形枚举**（未换|8hex），不写全角排除。
case "$C7A" in pre|post) : ;; *) die "反抽工件态 [$C7A] 不是 pre/post（尺=P7 词形捕获）⇒ 判定行文案与尺脱钩（坑 646）";; esac
[ "$C7A" = "$ART_STATE" ] || die "判定行工件态 [$C7A] ≠ §7 现判 [$ART_STATE]（尺=同一变量两侧）⇒ 态写假了（坑 662）"
[ "${#C7B}" = 8 ] || die "抽取旧锚 C7B=[$C7B] 长度 ${#C7B} ≠ 8（尺=工件段钉 8 位前缀，坑 655）"
case "$C7B" in *[!0-9a-f]*) die "抽取旧锚 C7B=[$C7B] 含非 16 进制字符（坑 655）";; esac
[ "$C7B" = "${ARTSHA0:0:8}" ] || die "判定行旧锚 [$C7B] ≠ §7 批 191 痕 [${ARTSHA0:0:8}]（尺=同一变量两侧取法）⇒ 反抽与现值脱钩（坑 662）"
if [ "$C7A" = post ]; then
  [ "${#C7C}" = 8 ] || die "post 态新锚 C7C=[$C7C] 长度 ${#C7C} ≠ 8 ⇒ post 态印不出新锚就是假话（坑 662）"
  case "$C7C" in *[!0-9a-f]*) die "post 态新锚 C7C=[$C7C] 含非 16 进制字符（坑 655）";; esac
  [ "$C7C" = "${NEWC:0:8}" ] || die "判定行新锚 [$C7C] ≠ §7 现取 SUMS 新锚 [${NEWC:0:8}]（尺=awk 现取两侧）⇒ 出货值与判定行两套（红线②）"
else
  [ "$C7C" = "未换" ] || die "pre 态新锚槽应印「未换」而实测 [$C7C] ⇒ 态与锚自相矛盾（坑 662）"
fi
for v in C1E C2A C2B C2C C2D C4F; do chkhex "$v" "${!v}"; done
{ [ "$C0A" = "$NR" ] && [ "$C0C" = "$NV" ] && [ "$C0F" = "$NSEGJ" ] \
  && [ "$C1A" = "$LOCK_GOT" ] && [ "$C1D" = "$TLINES_GOT" ] && [ "$C1E" = "$TSHA_GOT" ] \
  && [ "$C2D" = "$SHA195_GOT" ] && [ "$C3A" = "$NRD" ] \
  && [ "$C4A" = "$ON" ] && [ "$C4E" = "$TEN" ] && [ "$C4F" = "$TE_SHA" ] && [ "$C5A" = "$FULLGOT" ] \
  && [ "$C6A" = "$NM0" ] && [ "$C6C" = "$(grep -c . "$MAN1")" ] && [ "$C6D" = "$M1ST" ]; } \
  || die "判定行反抽与现取值不等：抽[$C0A $C0C $C0F|$C1A $C1D $C1E|$C2D|$C3A|$C4A $C4E $C4F|$C5A|$C6A $C6C $C6D|$C7A] / 现[$NR $NV $NSEGJ|$LOCK_GOT $TLINES_GOT $TSHA_GOT|$SHA195_GOT|$NRD|$ON $TEN $TE_SHA|$FULLGOT|$NM0 $(grep -c . "$MAN1") $M1ST|${ARTSHA0:0:8}]（坑 662）"
[ "${C0D}/${C0E}" = "$NDELIV/$NDELIV" ] || die "判定行的交付件点名 $C0D/$C0E 不是自反形式（本腿点名满分才成立，坑 668）"
[ "$((C4C + C4D))" = "$C4B" ] || die "判定行 order191 段自相矛盾：通过 $C4C + 失败 $C4D ≠ 臂数 $C4B（坑 662）"
say "$JLINE"
grep -q '^CLOSE195: OK ' "$LOG" || { echo "FATAL 判定行没落盘（坑 179③）LOG=$LOG"; exit 1; }
chown zen:zen "$LOG" "$O/close195.rid" 2>/dev/null
DONE=1
echo done
