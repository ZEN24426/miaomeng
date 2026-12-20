#!/bin/bash
# 批 193 收盘自证腿（脚本号 = 批号 + 3 ⇒ 196）。上游：step196.sh（入树链）→ rebase196.sh（基线重定）；
#   下游：art196.sh（工件**沿用**腿）。
# 本批与批 192 的方向差（全部来自「src 零字节」这一个前提，三处）：
#   ① §7 工件账只有 pre 态合法：K1 未触发 ⇒ 现盘三枚必须撞平批 192 痕；post 态在本批是**归因入口**
#      而不是放行口（批 192 的两态状态机保留，方向反过来，坑 649）；
#   ② §8 的 lines 由批 192 的「!=（带 numstat 出处）」换成「==（三向恒等）」；
#   ③ §4 台架↔仓内对拍不含 order191.sh 的"改了守卫"前提（本批只验现盘），点名扩到五件链件。
# 锚源独立性（坑 651：固化串的出处只在写它的那一批有效）：§7 的 core/cli 锚取 $O/art195.log
#   （批 192 重建腿痕），wrapper 锚取 $O/art194.log（批 191 配对痕，本批未换）；两枚痕先互撞——
#   art195 的「旧值」必须等于 art194 的「现值」——再撞现盘。任何一侧被回填，先在第①撞红。
# 纪律：sha256 前 12（坑 655，取完验形）；判定行计数现取（坑 648①）；整行锚定 + 单值断言（坑 648②）；
#   模板与抽取尺单源 + 开局往返自校（坑 672）；归档只建不改（坑 528）；多流比较一律 <(...)（坑 660）；
#   C locale 下字符类只放 ASCII、全角括号内不写排除类（坑 664 第五形），尾槽一律值形枚举。
set -u
export LC_ALL=C
[ "$(id -u)" = 0 ] || { echo "FATAL 本腿必须以 root 启动（内部自带 runuser，坑 529）uid=$(id -u)"; exit 1; }
G=${G:-/home/zen/cjtmp/gate}
O=$G/out
EXPECT=${CLOSE196_EXPECT:-/home/zen/cjtmp}
LOG=$O/close196.log
case "$O" in
  "$EXPECT"/*) : ;;
  *) echo "FATAL 落点越界（坑 656）O=$O 不在前缀 $EXPECT 内；沙箱跑请同行前缀赋值 G=… 或 CLOSE196_EXPECT=…"; exit 1 ;;
esac
exec 9>/tmp/close196.lock
flock -n 9 || { echo "FATAL 已有另一条 close196 持锁（坑 435）"; exit 1; }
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
RID="c$(date +%Y%m%d%H%M%S)-$$"; echo "$RID" > "$O/close196.rid"
DONE=0
trap 'rc=$?; [ "$DONE" = 1 ] || say "CLOSE196: NEEDS-LOOK rid=$RID（收尾未通过，红因见上方 FATAL 行，坑 561）"' EXIT
REPO=${REPO:-/home/zen/MiaoMeng/miaomeng}
GG=$REPO/tools/refactor-gate/gate
REC=$REPO/tools/refactor-gate/records
GST=$REPO/tools/refactor-gate/stage
VFACEROOT=${VFACEROOT:-/home/zen/MiaoMeng/verify}
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }
BASE=${CLOSE196_BASE:-c869fc9}            # 批 192 收盘提交 = 本批起点
SRC1=src/adapter/outbound/ssh.cj          # 本批的"注入件"（teeth196a 用，须还原净）
FACE196=$VFACEROOT/src/t_sshsess196.cj
MAIN196=$VFACEROOT/src/main.cj
TUN=$REPO/src/tunnel/tunnel.cj
WANT_TLSHA=${WANT_TLSHA:-581983240380}; WANT_TLINES=${WANT_TLINES:-1337}; WANT_NPUB=${WANT_NPUB:-6}
WANT_LOCK=${WANT_LOCK:-730}; WANT_TLOCK=${WANT_TLOCK:-25}; WANT_LD=${WANT_LD:-0}
SHA185=${SHA185:-aff532c3dbb6}; SHA189=${SHA189:-59634405ec69}; SHA190=${SHA190:-756aa1daa8a8}
SHA195=${SHA195:-63851cb005cf}; SHA196=${SHA196:-5f0768c231d8}
WANT_SSH_SHA=${WANT_SSH_SHA:-e99405d5895e}; WANT_SSH_LINES=${WANT_SSH_LINES:-244}
WANT196=${WANT196:-12}; WANT_GROUPS=${WANT_GROUPS:-3/4/2/3}
ORDER_N=${ORDER_N:-9}; TE_N=${TE_N:-8}; TE_SHA_WANT=${TE_SHA_WANT:-c180609b2f4e}
WANT_LINES=${WANT_LINES:-128090}          # 批 192 收盘 lines 锚（本批 src 零字节 ⇒ 三向恒等）
# §2 三臂红条数的字面预期（工单 SSH-196 §5；红集互异与恒等式基数在 step196 §4 已钉，本腿独立复读）
WANT_R1=${WANT_R1:-8}; WANT_R2=${WANT_R2:-6}; WANT_R3=${WANT_R3:-3}
MAN0=${MAN0:-$REC/tree195.manifest}; WANT_MAN0=${WANT_MAN0:-52}
MAN1=${MAN1:-$REC/tree196.manifest}
FACES0=${FACES0:-$O/faces.pre195.txt}; FACES1=${FACES1:-$O/faces.pre196.txt}
ART_PREV=${ART_PREV:-$O/art195.log}       # 批 192 重建腿痕（core/cli 起点锚）
ART_WRAP_LOG=${ART_WRAP_LOG:-$O/art194.log}   # 批 191 配对痕（wrapper 起点锚，批 192 未换）
ARTDIR=${ARTDIR:-/home/zen/MiaoMeng/artifacts/beta1}
CLOSE196_MKMAN=${CLOSE196_MKMAN:-1}
SELF=${CLOSE196_SELFTEST:-0}
case "$SELF" in 0|1) : ;; *) die "CLOSE196_SELFTEST=[$SELF] 只许 0/1（坑 489/659）" ;; esac
T0=$(date +%s)
fsha(){ sha256sum < "$1" | cut -d' ' -f1; }

# ---- 判定行模板 + 抽取尺：单源，开局先往返自校（坑 672）----
JTMPL='CLOSE196: OK 轻链入树已自证（src 零字节 + 新面 196A 一张）｜改动集现取 %s 件（仓内 %s 件 / 面树归因 %s 件）交付件点名 %s/%s｜step196 反抽 %s 段与现盘再算逐位等值（复算 %s 把尺）｜三账 %s/%s/%s，tunnel 零动 %s 行 %s，注入件零改 %s｜四面 sha %s/%s/%s/%s + 196A %s 执行态 %s 条｜面↔痕交叉 三臂红判据名合计 %s 条全部在面文件、零命中 parse-config｜order191 %s 臂 %s/%s/%s 牙串 %s 条 %s 五件台架==仓内｜全量三轮 %s/轮 fail=0 且比 196A/main 新｜起点盘 tree195 %s 条漂离实测 %s 件＝改动集内 %s ＋ 例外归因 %s（未登记 0）、新盘 tree196 %s 条（%s）｜工件态 %s 三枚旧锚 %s/%s/%s 现盘逐枚撞平（Δ字节 %s/%s/%s）'
jbuild(){ printf "$JTMPL" "$@"; }
P0='s/^CLOSE196: OK 轻链入树已自证（src 零字节 \+ 新面 196A 一张）｜改动集现取 ([0-9]+) 件（仓内 ([0-9]+) 件 \/ 面树归因 ([0-9]+) 件）交付件点名 ([0-9]+)\/([0-9]+)｜step196 反抽 ([0-9]+) 段与现盘再算逐位等值（复算 ([0-9]+) 把尺）｜.*/\1 \2 \3 \4 \5 \6 \7/p'
P1='s/^.*｜三账 ([0-9]+)\/([0-9]+)\/([0-9A-Za-z]+)，tunnel 零动 ([0-9]+) 行 ([0-9a-f]{12})，注入件零改 ([0-9a-f]{12})｜.*/\1 \2 \3 \4 \5 \6/p'
P2='s/^.*｜四面 sha ([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12}) \+ 196A ([0-9a-f]{12}) 执行态 ([0-9]+) 条｜.*/\1 \2 \3 \4 \5 \6/p'
P3='s/^.*面↔痕交叉 三臂红判据名合计 ([0-9]+) 条全部在面文件、零命中 parse-config｜.*/\1/p'
P4='s/^.*｜order191 ([0-9]+) 臂 ([0-9]+)\/([0-9]+)\/([0-9]+) 牙串 ([0-9]+) 条 ([0-9a-f]{12}) 五件台架==仓内｜.*/\1 \2 \3 \4 \5 \6/p'
P5='s/^.*｜全量三轮 ([0-9]+)\/轮 fail=0 且比 196A\/main 新｜.*/\1/p'
P6='s/^.*｜起点盘 tree195 ([0-9]+) 条漂离实测 ([0-9]+) 件＝改动集内 ([0-9]+) ＋ 例外归因 ([0-9]+)（未登记 0）、新盘 tree196 ([0-9]+) 条（(新建固化|SAME)）｜.*/\1 \2 \3 \4 \5 \6/p'
P7='s/^.*｜工件态 (pre|post) 三枚旧锚 ([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12}) 现盘逐枚撞平（Δ字节 ([0-9]+)\/([0-9]+)\/([0-9]+)）$/\1 \2 \3 \4 \5 \6 \7/p'
jextract(){ local L=$1
  { sed -nE "$P0" <<<"$L"; sed -nE "$P1" <<<"$L"; sed -nE "$P2" <<<"$L"; sed -nE "$P3" <<<"$L"
    sed -nE "$P4" <<<"$L"; sed -nE "$P5" <<<"$L"; sed -nE "$P6" <<<"$L"; sed -nE "$P7" <<<"$L"; } | tr '\n' ' ' | sed 's/ *$//'
}
DJ=(8 8 2 7 7 9 7 730 25 0 1337 581983240380 e99405d5895e \
    aff532c3dbb6 59634405ec69 756aa1daa8a8 63851cb005cf 5f0768c231d8 12 \
    17 9 9 9 0 8 c180609b2f4e 15691 52 3 2 1 60 新建固化 \
    pre e1b6d1592344 2467ce90adaf 329280dcb2f1 0 0 0)
[ "$(printf '%s' "$JTMPL" | grep -o '%s' | wc -l)" = "${#DJ[@]}" ] \
  || die "模板 %s 位数实测 $(printf '%s' "$JTMPL" | grep -o '%s' | wc -l) ≠ 样板词元 ${#DJ[@]} ⇒ 判定行会漏位（坑 648②）"
for w in "${DJ[@]}"; do case "$w" in *%*) die "样板词元含百分号（[$w]）⇒ 污染 printf 格式串";; esac; done
GOT=$(jextract "$(jbuild "${DJ[@]}")")
[ "$GOT" = "${DJ[*]}" ] || die "判定行往返自校不过：抽出 [${GOT:0:240}] ≠ 样板 [${DJ[*]:0:240}] ⇒ 尺子与文案脱钩，本腿不配开跑（坑 672/648②）"
NSEGD=$(awk -F'｜' '{print NF}' <<<"$(jbuild "${DJ[@]}")")
[ "$NSEGD" = 10 ] || die "样板段数实测 $NSEGD ≠ 10（尺=awk -F'｜' NF）⇒ 段数锚与模板结构脱钩（坑 648②）"
say "落点 O=$O LOG=$LOG 前缀=$EXPECT RID=$RID 起点=$BASE 仓=$REPO 面树=$VFACEROOT｜判定行往返自校 ${#DJ[@]} 词元/$NSEGD 段 通过（坑 672）"

miss=""
say "== 0) step196 判定行现取复读 + 逐段与本腿再算值撞平 =="
SL=$O/step196.log
[ -s "$SL" ] || die "缺 $SL 或零字节（坑 536）⇒ 入树腿没跑，本腿没有对象"
nAB=$(grep -cE '^STEP196 ABORT' "$SL"); [ "$nAB" = 0 ] || die "step196.log 含 ABORT 痕 $nAB 行 ⇒ 前置未齐就没跑全量，本腿不得替它记绿（坑 499）"
nOKs=$(grep -cE '^STEP196: OK ' "$SL"); [ "$nOKs" = 1 ] || miss="$miss step196 判定行命中 $nOKs ≠ 1（坑 561）"
nNLs=$(grep -cE '^STEP196: NEEDS-LOOK' "$SL"); [ "$nNLs" = 0 ] || miss="$miss step196.log 含 NEEDS-LOOK 兜底痕 $nNLs 行 ⇒ 与判定行并存，作废（坑 561）"
nSelf=$(grep -cE '^\[SELFTEST\]' "$SL"); [ "$nSelf" = 0 ] || miss="$miss step196.log 行首 SELFTEST 标记 $nSelf 行（坑 489/659）"
S0L0=$(sed -nE 's/^落点 O=([^ ]+) .*/\1/p' "$SL" | head -1)
[ "$S0L0" = "$O" ] || die "step196.log 落点 [$S0L0] ≠ 本腿 \$O [$O]（尺=整行锚定 + 等值）⇒ 沙箱痕不作正式证据（坑 656/660）"
SJ=$(grep -m1 '^STEP196: OK ' "$SL")
NSEGJ=$(awk -F'｜' '{print NF}' <<<"$SJ"); chknum NSEGJ "$NSEGJ"
# 段数尺钉上游自己的往返自校串（与批 192 同法，坑 676c）：拿本腿模板段量上游是伪耦合。
SELT=$(sed -nE 's/.*（段数 ([0-9]+)\/([0-9]+)、.*/\1 \2/p' "$SL" | head -1)
[ -n "$SELT" ] || die "step196.log 里抽不出自校声明的「段数 A/B」（尺=sed 行内锚，首行实测 [$(head -1 "$SL" | cut -c1-70)]）⇒ 上游腿的自校串形变了，先怀疑尺（坑 653）"
read -r SA SB <<<"$SELT"
[ "$SA" = "$SB" ] || die "step196 自校声明段数 $SA/$SB 两侧不等（尺=同一行反向抽取）⇒ 它自己的段锚就不自洽（坑 648②）"
[ "$NSEGJ" = "$SA" ] || die "step196 判定行实测段数 $NSEGJ ≠ 它自校声明的 $SA（出处=step196.log 首行与判定行两处，非本腿模板）⇒ 上游腿判定行与模板脱钩（坑 646）"
# 本腿自己再算一遍（日志的数只有被独立复算才有意义，坑 668）。复算尺清单由数组实测计数（坑 648①）。
RECAL=(lock_total tunnel.lock tunnel.lines/sha lockdial 196A.sha 196A.条数 ssh.cj.sha)
NRECAL=${#RECAL[@]}
LOCK_GOT=$(grep -rn --include='*.cj' -o '\.lock()' "$REPO/src" | wc -l)
TLOCK_GOT=$(grep -o '\.lock()' "$TUN" | wc -l)
TLINES_GOT=$(wc -l < "$TUN"); TSHA_GOT=$(hex12 "$TUN") || die "tunnel.cj sha12 取形失败"
LD_GOT=$(python3 -c "import json;print(json.load(open('$O/facts.196.json'))['lockdial_total'])" 2>/dev/null)
[ -n "${LD_GOT:-}" ] || die "从 $O/facts.196.json 取不出 lockdial_total ⇒ §0 的复算断了（坑 536）"
[ "$LD_GOT" = "$WANT_LD" ] || miss="$miss facts.196 的 lockdial_total=$LD_GOT ≠ 锚 $WANT_LD（站点账基线 0，新增即红）"
NPUB_GOT=$(grep -c '^[[:space:]]*publishSnapshot(snap)$' "$TUN")
[ "$NPUB_GOT" = "$WANT_NPUB" ] || miss="$miss tunnel.cj 发布点实测 $NPUB_GOT ≠ 锚 $WANT_NPUB（批 188 六处，尺=行首锚 grep -c）⇒ 快照面被动过而 step 腿没抓到"
[ "$TLINES_GOT" = "$WANT_TLINES" ] && [ "$TSHA_GOT" = "$WANT_TLSHA" ] \
  || miss="$miss tunnel.cj 现盘 ${TLINES_GOT}行/$TSHA_GOT ≠ 锚 ${WANT_TLINES}行/$WANT_TLSHA（热路径本批零改动主张作废）"
SHA196_GOT=$(hex12 "$FACE196") || die "196A sha12 取形失败"
N_STATIC=$(grep 'check("ssh196/' "$FACE196" | grep -vc 'parse-config')
[ -s "$REPO/$SRC1" ] || die "读不到 $REPO/$SRC1（坑 536）⇒ 注入件还原自证没有被测件"
SSH_GOT=$(hex12 "$REPO/$SRC1"); SSH_LN=$(wc -l < "$REPO/$SRC1")
SJLINE=$(printf '%s\n' "$SJ")
J0=$(sed -nE 's/^STEP196: OK 改动集现取 ([0-9]+) 件（src 侧 ([0-9]+) 件，提交界 ([0-9a-f]{7})／未提交在算）｜.*/\1 \2 \3/p' <<<"$SJLINE" | tail -1)
J1=$(sed -nE 's/^.*三把尺 \+([0-9]+)\/-([0-9]+) 且 [A-Za-z0-9_./-]+ 现盘 ([0-9a-f]{12}) 撞锚 lines ([0-9]+)->([0-9]+)（漂动集合 [A-Za-z0-9_,]+ 各自带归因）｜三账 ([0-9]+)\/([0-9]+)\/([0-9A-Za-z]+) 零动｜.*/\1 \2 \3 \4 \5 \6 \7 \8/p' <<<"$SJLINE" | tail -1)
J2=$(sed -nE 's/^.*｜四面 sha 不换 ([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})｜新面 196A ([0-9a-f]{12}) 执行态 ([0-9]+) 条 分组 ([0-9]+\/[0-9]+\/[0-9]+\/[0-9]+).*/\1 \2 \3 \4 \5 \6 \7/p' <<<"$SJLINE" | tail -1)
J3=$(sed -nE 's/^.*｜工件起点未漂 ([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})｜全量.*/\1 \2 \3/p' <<<"$SJLINE" | tail -1)
J4=$(sed -nE 's/^.*｜全量三轮 pass=([0-9]+)\/轮 fail=0（基数 ([0-9]+)\+净增 ([0-9]+)）$/\1 \2 \3/p' <<<"$SJLINE" | tail -1)
for v in J0 J1 J2 J3 J4; do [ "$(printf '%s\n' "${!v}" | grep -c .)" = 1 ] || miss="$miss step196 判定行抽取 $v 多行/空（坑 648②）"; done
read -r xNCHG xNSRC xHEAD <<<"$J0"
read -r xADD xSUB xSSHX xLB xLN xLOCK xTLOCK xLD <<<"$J1"
read -r x185 x189 x190 x195 x196 xN196 xGRP <<<"$J2"
read -r xACORE xACLI xAWRAP <<<"$J3"
read -r xFULL xBASEF xPLUS <<<"$J4"
for v in xNCHG xNSRC xADD xSUB xLB xLN xLOCK xFULL xBASEF xPLUS; do chknum "$v" "${!v}"; done
for v in x185 x189 x190 x195 x196 xSSHX xACORE xACLI xAWRAP; do chkhex "$v" "${!v}"; done
[ "${xLOCK:-}" = "$LOCK_GOT" ] || miss="$miss step196 印 lock_total=${xLOCK:-空} 而本腿再算 $LOCK_GOT（尺=grep -rn --include='*.cj' -o '.lock()'）⇒ 两把尺不同源"
[ "${xTLOCK:-}" = "$TLOCK_GOT" ] || miss="$miss step196 印 tunnel.lock=${xTLOCK:-空} 而本腿再算 $TLOCK_GOT"
[ "${xLD:-}" = "$WANT_LD" ] || miss="$miss step196 印 lockdial=${xLD:-空} ≠ 锚 $WANT_LD（站点账基线 0，新增即红）"
[ "${x196:-}" = "$SHA196_GOT" ] || miss="$miss step196 印 196A sha=${x196:-空} 而本腿再算 $SHA196_GOT ⇒ 面在入树腿之后又改过（坑 631）"
[ "${xN196:-}" = "$N_STATIC" ] || miss="$miss step196 印 196A 执行态 ${xN196:-空} 条而面文件实计 $N_STATIC（尺=check(\"ssh196/ 去 parse-config）"
[ "${xSSHX:-}" = "$SSH_GOT" ] || miss="$miss step196 印注入件现盘 ${xSSHX:-空} 而本腿再算 $SSH_GOT ⇒ teeth 注入没还原净或 step 之后又动过 src（坑 561）"
{ [ "${xADD:-1}" = 0 ] && [ "${xSUB:-1}" = 0 ]; } || miss="$miss step196 印 src numstat +${xADD:-?}/-${xSUB:-?} ≠ 0/0 ⇒「src 零字节」是假话（净额 0 不算，+6/-6 也是 0 的假形，坑 637 换向）"
[ "${xLB:-}" = "${xLN:-}" ] && [ "${xLB:-x}" = "$WANT_LINES" ] \
  || miss="$miss step196 印 lines ${xLB:-?}->${xLN:-?}，须两侧相等且撞锚 $WANT_LINES（本批走恒等式，批 192 是带出处的漂量）"
[ "${xGRP:-}" = "$WANT_GROUPS" ] || miss="$miss step196 印分组尺 ${xGRP:-空} ≠ 锚 $WANT_GROUPS（工单 §2 写死的口径，漂了说明面被改，坑 631）"
[ "$((xBASEF + xPLUS))" = "$xFULL" ] || miss="$miss step196 全量恒等式断：${xBASEF:-?} + ${xPLUS:-?} ≠ ${xFULL:-?}（坑 662）"
[ "${xPLUS:-}" = "$N_STATIC" ] || miss="$miss step196 净增 ${xPLUS:-空} ≠ 196A 执行态判据 $N_STATIC ⇒ 全量涨了但不是这张面涨的（坑 648①）"
say "  step196 现盘账（本腿再算 ${NRECAL} 把尺：${RECAL[*]}）：判定行 1 条 / $NSEGJ 段｜改动集 ${xNCHG:-?} 件 src 侧 ${xNSRC:-?} 件 提交界 ${xHEAD:-?}｜三账 ${xLOCK:-?}/${xTLOCK:-?}/${xLD:-?}｜196A ${x196:-?}/${xN196:-?} 条 分组 ${xGRP:-?}｜工件锚 ${xACORE:-?}/${xACLI:-?}/${xAWRAP:-?}"

say "== 1) 改动集双尺（仓内 git ∪ 面树时间尺）+ 交付件点名 + dirty 键印证 =="
git -C "$REPO" cat-file -e "$BASE^{commit}" 2>/dev/null || die "起点 $BASE 不存在（坑 646）"
CHG_R=$( { git -C "$REPO" diff --name-only "$BASE"..HEAD; git -C "$REPO" diff --name-only HEAD
           git -C "$REPO" status --porcelain | sed -E 's/^.{3}//; s/.* -> //'; } | sed '/^$/d' | LC_ALL=C sort -u )
NR=$(printf '%s\n' "$CHG_R" | grep -c .); [ "$NR" -gt 0 ] || die "仓内改动集实测 0 件（尺=git diff/status 并集）⇒ 本批没落盘"
NSRC_R=$(printf '%s\n' "$CHG_R" | grep -c '^src/')
[ "$NSRC_R" = 0 ] || die "仓内改动集里出现 ^src/ 件 $NSRC_R 条（尺=grep -c 前缀于 git 并集）：$(printf '%s\n' "$CHG_R" | grep '^src/' | tr '\n' ' ')⇒ 本批主张 src 零字节，工件必须重建、轻链分型作废（坑 637）"
NUNTRACK=$(git -C "$REPO" status --porcelain | grep -c '^??')
DIRTYKEY=$(python3 -c "import json;print(json.load(open('$O/baseline.json'))['dirty'])" 2>/dev/null)
[ -n "${DIRTYKEY:-}" ] || miss="$miss 基线里没有 dirty 键（坑 661 要求它作为环境快照键存在并回显）"
[ "$DIRTYKEY" != 0 ] || miss="$miss 基线 dirty=$DIRTYKEY 而仓内未跟踪实测 $NUNTRACK 件 ⇒ 环境快照键与真盘不一致，回显会撒谎（坑 661 的印证腿）"
FT0=$(git -C "$REPO" log -1 --format=%ct "$BASE")
CHG_V=$(find "$VFACEROOT/src" -name '*.cj' -newermt "@$FT0" | LC_ALL=C sort)
NV=$(printf '%s\n' "$CHG_V" | grep -c .); [ "$NV" -gt 0 ] || miss="$miss 面树时间尺漂动 0 件（尺=find -newermt @$FT0）⇒ 本批新增了面件，0 说明尺坏了（假白名单，坑 638）"
VF_DEL=( "src/main.cj" "src/t_sshsess196.cj" )
HITV=0; VNM=""
for rel in "${VF_DEL[@]}"; do grep -qxF "$VFACEROOT/$rel" <<<"$CHG_V" && HITV=$((HITV+1)) || VNM="$VNM $rel"; done
[ "$HITV" = "${#VF_DEL[@]}" ] || miss="$miss 面树归因清单有件未被时间尺抓到：$VNM（命中 $HITV/${#VF_DEL[@]}）"
NDELIV=0; DMISS=""
for f in tools/refactor-gate/gate/teeth196a.sh tools/refactor-gate/gate/rebase196.sh \
         tools/refactor-gate/gate/close196.sh tools/refactor-gate/records/SSHSESS-196-176.md; do
  NDELIV=$((NDELIV+1)); grep -qxF "$f" <<<"$CHG_R" || DMISS="$DMISS $f"
done
NREC=$(printf '%s\n' "$CHG_R" | grep -c '^tools/refactor-gate/gate/step196.sh$')
[ "$NREC" = 1 ] || DMISS="$DMISS tools/refactor-gate/gate/step196.sh"
[ -z "$DMISS" ] || miss="$miss 交付件在改动集里缺点名：$DMISS（尺=grep -qxF 整行于 git 并集，点名 $NDELIV 件）"
# 工单件是批 192 入仓的（本批不该再动它）——反向点名：它必须**不在**改动集，且现值撞平起点盘。
WO=$GST/SSH-196.md
[ -s "$WO" ] || die "读不到工单 $WO（坑 536）⇒ #176 的处置口径没有出处"
grep -qxF "tools/refactor-gate/stage/SSH-196.md" <<<"$CHG_R" \
  && miss="$miss 工单 SSH-196.md 出现在本批改动集 ⇒ 收盘批回填工单＝给已定案的预期改形（坑 651/662）"
WOROW=$(grep -F "$WO" "$MAN0" | head -1); WOSHA=${WOROW%% *}
[ "${#WOSHA}" = 64 ] || die "起点盘 $MAN0 里没有工单行或其 sha 非 64 位（实测 [$WOROW]）⇒「工单未回填」这条没有对照侧（坑 536/676a）"
[ "$(fsha "$WO")" = "$WOSHA" ] || miss="$miss 工单现值 $(fsha "$WO" | cut -c1-12) ≠ 起点盘登记 ${WOSHA:0:12} ⇒ 定案口径被改过，本批预期作废"
say "  双尺现取：仓内 $NR 件（src 侧 $NSRC_R 件须 0，未跟踪 $NUNTRACK，基线 dirty=$DIRTYKEY 非零印证通过）／面树归因 $NV 件（清单 ${#VF_DEL[@]} 件逐条命中 $HITV）｜交付件点名 $NDELIV 齐 + step196 在盘｜工单反点名通过（${WOSHA:0:12} 未回填）"

say "== 2) 面↔痕交叉（三臂红判据名必须真实存在于面文件；teeth 的红不是恒红的另一种证法）=="
NTOT=0; BADN=0; NPC=0; RCNT=""
for t in R1 R2 R3; do
  rf=$O/teeth196a.$t.red
  [ -s "$rf" ] || { miss="$miss 缺 $rf 或零字节（坑 536）⇒ 该臂红集合没有读数"; continue; }
  n=$(grep -c . "$rf"); NTOT=$((NTOT + n)); RCNT="$RCNT $t=$n"
  while read -r nm; do
    [ -n "$nm" ] || continue
    grep -qF "check(\"$nm\"" "$FACE196" || BADN=$((BADN+1))
  done < "$rf"
  c=$(grep -c 'parse-config' "$rf"); NPC=$((NPC + c))
done
[ "$(printf '%s\n' $RCNT | grep -c .)" = 3 ] || die "可读的红集合只有 $(printf '%s\n' $RCNT | grep -c .) 个 ≠ 3（尺=grep -c . 逐臂）⇒ 有臂没落盘（坑 536）"
read -r a1 a2 a3 <<<"$RCNT"
r1=${a1#*=}; r2=${a2#*=}; r3=${a3#*=}
[ "$r1" = "$WANT_R1" ] || miss="$miss R1（删早退）红条数实测 $r1 ≠ 工单 §5 预期 $WANT_R1（尺=grep -c . 同名 .red）⇒ 红集合形状变了，先归因再入库"
[ "$r2" = "$WANT_R2" ] || miss="$miss R2（假 conn）红条数实测 $r2 ≠ 工单 §5 预期 $WANT_R2（同上）"
[ "$r3" = "$WANT_R3" ] || miss="$miss R3（多一轮重试）红条数实测 $r3 ≠ 工单 §5 预期 $WANT_R3（同上）"
[ "$BADN" = 0 ] || miss="$miss 三臂红集合里有 $BADN 条判据名在面文件里找不到（尺=逐条 grep -qF check(\"名\")）⇒ 红因不在被测面上（坑 638/657）"
[ "$NPC" = 0 ] || miss="$miss 三臂红集合含不可达的 parse-config 守卫腿 $NPC 条 ⇒ 恒等式基数会把面判成畸形（面侧早退腿不入分母）"
say "  面↔痕交叉：三臂红 $RCNT 合计 $NTOT 条，逐条在面文件命中（对不上 $BADN 条）、parse-config 命中 $NPC 条（须 0）"

say "== 3) teeth196a 现盘（与 step196 §4 同尺但独立读，不互抄）=="
TL=$O/teeth196a.log
[ -s "$TL" ] || die "缺 $TL（坑 536）"
[ "$(sed -nE 's/^落点 O=([^ ]+) .*/\1/p' "$TL" | head -1)" = "$O" ] || miss="$miss teeth196a.log 落点与本腿 \$O 不等（坑 656）"
[ "$(grep -cE '^TEETH196A: OK ' "$TL")" = 1 ] || miss="$miss teeth 判定行不是恰 1 条（坑 561）"
[ "$(grep -cE '^TEETH196A: NEEDS-LOOK' "$TL")" = 0 ] || miss="$miss teeth 含 NEEDS-LOOK 兜底痕 ⇒ 作废（坑 561）"
[ "$(grep -cE '^\[RESTORE\] FATAL' "$TL")" = 0 ] || miss="$miss teeth 含 [RESTORE] FATAL ⇒ 还原自证本身红着（坑 655）"
NTARM=$(sed -nE "s/^ARMS='([^']*)'/\1/p" "$GG/teeth196a.sh" | tr ' ' '\n' | grep -c .)
NTK=$(ls "$O"/teeth196a.R*.ok 2>/dev/null | wc -l | tr -d ' ')
[ "$NTK" = "$NTARM" ] || miss="$miss teeth 合格标记 $NTK ≠ 驱动臂数 $NTARM（尺=ls 计数 × 臂表实测）⇒ 有臂没走完"
[ "$NTARM" = 4 ] || miss="$miss teeth 臂表实测 $NTARM ≠ 4（工单 §5 四臂 + R5 探针另计）⇒ 尺子数不出臂（坑 646）"
[ "$(grep -cE '^R5: 探针 .*红条数=[0-9]+' "$TL")" = 1 ] || miss="$miss teeth 缺 R5 落点探针行（尺=grep -cE 行首锚）⇒ #176 的"非牙项分型"没有读数（坑 536）"
M5=$(sed -nE 's/^R5: 探针 .*红条数=([0-9]+).*/\1/p' "$TL" | tail -1)
chknum M5 "$M5"
[ "$M5" = 0 ] || die "R5 落点探针红 $M5 条 ⇒ 工单 §3 的 R3 在本面**有**落点：本批的四臂分型作废且 #176 该闭账，须改 teeth196a 判定行再来收盘（不许静默记绿，坑 638 反向）"
RS=$(sed -nE 's/^\[RESTORE\] sha12 ssh=([0-9a-f]{12}) face196=([0-9a-f]{12})（.*/\1 \2/p' "$TL" | tail -1)
read -r rsp rsf <<<"${RS:-NONE NONE}"
NOWP=$(hex12 "$REPO/$SRC1") || die "现盘 ssh.cj sha12 取形失败"
chkhex rsp "$rsp"; chkhex rsf "$rsf"
[ "$rsp" = "$NOWP" ] || miss="$miss teeth 还原后 ssh=$rsp ≠ 本腿现盘 $NOWP ⇒ 产品树带着注入痕进了后续腿（坑 561/668）"
[ "$rsf" = "$SHA196_GOT" ] || miss="$miss teeth 还原后 face196=$rsf ≠ 现盘 $SHA196_GOT"
[ "$NOWP" = "$WANT_SSH_SHA" ] || miss="$miss $SRC1 现盘 $NOWP ≠ 批 192 收盘锚 $WANT_SSH_SHA ⇒ 本批声称 src 零字节而注入件自己漂了（先核 numstat）"
[ "$SSH_LN" = "$WANT_SSH_LINES" ] || miss="$miss $SRC1 现盘 $SSH_LN 行 ≠ 锚 $WANT_SSH_LINES 行（尺=wc -l）"
[ "$(grep -cE '^\[RESTORE\] 还原后复跑 196A：pass='"$WANT196"' fail=0 RESULT: PASS' "$TL")" = 1 ] \
  || miss="$miss teeth 缺『还原后复跑 pass=$WANT196 fail=0』串（尺=grep -cE 整行锚）⇒ 还原态下面不绿"
[ "$TL" -nt "$GG/teeth196a.sh" ] || miss="$miss teeth196a.log 不比仓内 teeth196a.sh 新 ⇒ 臂表改过没重跑（坑 499）"
say "  teeth 现盘：臂 $NTARM（标记 $NTK）｜R5 探针 $M5（须 0）｜还原 sha $rsp/$rsf == 现盘 $NOWP/$SHA196_GOT == 起点锚 $WANT_SSH_SHA/$SHA196（${SSH_LN}行）"

say "== 4) 顺序哨兵 + 台架↔仓内对拍（本批未改 order191.sh 守卫，只验现盘；对拍点名五件）=="
OL=$O/order191.log; TEF=$O/order191.teeth.txt
[ -s "$OL" ] && [ -s "$TEF" ] || die "缺 order191 现盘或牙串（坑 536）⇒ 形状主张退回纯文字"
[ "$(grep -cE '^\[SELFTEST\]' "$OL")" = 0 ] || miss="$miss order191.log 行首 SELFTEST $(( $(grep -cE '^\[SELFTEST\]' "$OL") )) 行（坑 489/659）"
oline=$(sed -nE 's/^臂数 ([0-9]+) 通过 ([0-9]+) 失败 ([0-9]+)$/\1 \2 \3/p' "$OL" | tail -1)
read -r ON OP OF <<<"$oline"
[ -n "${ON:-}" ] || miss="$miss order191 臂账抽取失败（[$oline]）（坑 646）"
[ "$(( ${OP:-0} + ${OF:-0} ))" = "${ON:-0}" ] && [ "${OF:-0}" = 0 ] || miss="$miss order191 臂账 [$oline] 不自洽"
[ "${ON:-}" = "$ORDER_N" ] || miss="$miss order191 臂账 ${ON:-?} ≠ 锚 $ORDER_N（批 189 九臂）"
[ "$OL" -nt "$GG/order191.sh" ] || miss="$miss order191.log 不比仓内 order191.sh 新 ⇒ 改了守卫没重跑九臂（坑 499）"
[ "$(grep -cE '^ORDER191: OK' "$OL")" = 1 ] || miss="$miss order191.log 判定行命中 $(grep -cE '^ORDER191: OK' "$OL") ≠ 1（坑 561）"
# GUARD 锚取实盘原文（坑 677b：照抄脑内文案 `^\[GUARD\] sha12=` ⇒ 永不命中、本腿第一条即 die）
GRD=$(grep -cE '^\[GUARD\] 现树 tunnel\.cj sha12=' "$OL"); [ "$GRD" = 1 ] || miss="$miss order191.log 的 [GUARD] 锚行命中 $GRD ≠ 1（尺=grep -cE 行首锚）⇒ 起点守卫没跑或被灌了第二遍（坑 648②）"
TE_SHA=$(hex12 "$TEF") || die "牙串 sha12 取形失败"; TEN=$(grep -c . "$TEF")
[ "$TE_SHA" = "$TE_SHA_WANT" ] || miss="$miss 牙串 sha $TE_SHA ≠ 锚 $TE_SHA_WANT（批 189 收盘锚，冻结件不许改）"
[ "$TEN" = "$TE_N" ] || miss="$miss 牙串条数 $TEN ≠ 锚 $TE_N"
NPAIR=0; PAIRMISS=""
for f in order191.sh teeth196a.sh step196.sh rebase196.sh close196.sh; do
  NPAIR=$((NPAIR+1))
  [ -s "$G/$f" ] || { PAIRMISS="$PAIRMISS $f(台架缺)"; continue; }
  [ -s "$GG/$f" ] || { PAIRMISS="$PAIRMISS $f(仓内缺)"; continue; }
  cmp -s "$G/$f" "$GG/$f" || PAIRMISS="$PAIRMISS $f(不同字节)"
done
[ "$NPAIR" = 5 ] || die "对拍循环实测 $NPAIR 件 ≠ 清单 5 件（尺=循环自计数）⇒ 清单与循环不同源（坑 648①）"
[ -z "$PAIRMISS" ] || miss="$miss 台架↔仓内对拍红：$PAIRMISS（尺=cmp -s，点名 $NPAIR 件）⇒ 跑的不是入仓件（坑 542）"
say "  order191 ${ON:-?}/${OP:-?}/${OF:-?} 锚 $ORDER_N｜GUARD $GRD 判定行 1｜牙串 $TEN 条 $TE_SHA｜五件台架==仓内（$NPAIR 件）"

say "== 5) 全量三轮现盘自洽（读 $O/g0.log，锚件 g0.log.pre196 只作对照）=="
[ -s "$O/g0.log" ] || die "缺 $O/g0.log（坑 536）"
N3=$(grep -cE '^round[0-9]+ rc=0 exc=0 pass=[0-9]+ fail=0 [0-9]{2}:[0-9]{2}:[0-9]{2}$' "$O/g0.log")
[ "$N3" = 3 ] || miss="$miss g0.log 合格轮 $N3 ≠ 3（整行锚定）"
UP=$(sed -nE 's/^round[0-9]+ rc=0 exc=0 pass=([0-9]+) fail=0 .*$/\1/p' "$O/g0.log" | sort -u)
[ "$(printf '%s\n' "$UP" | grep -c .)" = 1 ] || miss="$miss g0 三轮 pass 数不唯一（$(tr '\n' ' ' <<<"$UP")）⇒ 面数自己在漂（坑 648②）"
FULLGOT=$(head -1 <<<"$UP"); chknum FULLGOT "$FULLGOT"
[ "$(sed -nE 's/^round[0-9]+ rc=0 exc=0 pass=[0-9]+ fail=0 ([0-9:]{8})$/\1/p' "$O/g0.log" | wc -l)" = 3 ] || miss="$miss 时刻串抽取不齐 3 行（坑 648②）"
[ "$O/g0.log" -nt "$FACE196" ] || miss="$miss g0.log 不比 196A 新 ⇒ 全量跑在面落盘之前（坑 499）"
[ "$O/g0.log" -nt "$MAIN196" ] || miss="$miss g0.log 不比 main.cj（注册件）新 ⇒ 全量跑在注册落盘之前"
[ "$O/g0.log" -nt "$REPO/$SRC1" ] || miss="$miss g0.log 不比 $SRC1 新（本批 src 零字节，该件应是批 192 还原态）⇒ 全量之后 src 又被动过（坑 561）"
[ -s "$O/g0.log.pre196" ] || die "缺起点锚 $O/g0.log.pre196（坑 528/536）⇒ 跨批对照没有对照侧（坑 652）"
[ "$(grep -cE '^round[0-9]+ rc=0 exc=0 pass=[0-9]+ fail=0 [0-9]{2}:[0-9]{2}:[0-9]{2}$' "$O/g0.log.pre196")" = 3 ] \
  || miss="$miss g0.log.pre196 合格轮不是 3（对照侧本身不合格）"
BASEGOT=$(sed -nE 's/^round1 rc=0 exc=0 pass=([0-9]+) fail=0 .*$/\1/p' "$O/g0.log.pre196" | head -1)
chknum BASEGOT "$BASEGOT"
[ "$((BASEGOT + N_STATIC))" = "$FULLGOT" ] || miss="$miss 全量恒等式断：起点 $BASEGOT + 面 $N_STATIC ≠ 现盘 $FULLGOT（坑 662）"
[ "${xBASEF:-}" = "$BASEGOT" ] || miss="$miss step196 印基数 ${xBASEF:-空} ≠ 本腿从 g0.log.pre196 再算 $BASEGOT（两把尺不同源，坑 652）"
say "  全量现盘：三轮 $FULLGOT/轮 fail=0｜对照 g0.log.pre196 = $BASEGOT/轮 ⇒ 净增 $((FULLGOT - BASEGOT)) == 196A 执行态 $N_STATIC"

say "== 6) 起点盘对照 + 新建本批盘（覆盖账：改动件逐条在盘，缺一条即 FATAL）=="
[ -s "$MAN0" ] || die "缺起点盘 $MAN0（坑 536）"
NM0=$(grep -c . "$MAN0"); MAN0SHA=$(hex12 "$MAN0") || die "起点盘 sha12 取形失败"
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
# 坑 660（多流操作数）：comm 的两侧一律 <(...)，且先断言输入非空、再断言退出码。
[ -n "$CHG_ABS" ] || die "改动集仓内侧绝对路径串为空 ⇒ 差集尺没有输入（坑 660 的输入非空断言）"
NOTON=$(LC_ALL=C comm -23 <(printf '%s\n' "$CHG_ABS" | LC_ALL=C sort) <(awk '{print $2}' "$MAN0" | LC_ALL=C sort))
NTRC=$?
[ "$NTRC" = 0 ] || die "comm 退出码 $NTRC ≠ 0（尺=现取 rc）⇒ 差集算子坏了，不许拿它的空输出当「改动件都在盘上」（坑 660）"
NNT=$(printf '%s\n' "$NOTON" | grep -c .)
# 「改动件必须逐条在起点盘上」要分开两事：既有件缺盘＝覆盖不足（点名，且必须进新盘）；新增件不在起点盘＝合法。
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
# 漂离的合法解释集＝仓内 ∪ 面树两侧改动件。本批预期：面树两件（main.cj 注册 + 新面）+ 仓内 baseline.json
#   （§8 的重定件，rebase 先于本腿 ⇒ 已在改动集里）。减数为空 = 假白名单，必须先断非空。
ALLCHG=$( { printf '%s\n' "$CHG_ABS"; printf '%s\n' "$CHG_V"; } | LC_ALL=C grep -v '^$' | LC_ALL=C sort -u )
NALL=$(printf '%s\n' "$ALLCHG" | grep -c .)
[ "$NALL" -gt 0 ] || die "漂离减数为 0 件（尺=仓内∪面树并集计数）⇒ 空减数会让本尺恒真（假白名单，坑 660）"
OFFN=$(LC_ALL=C comm -23 <(printf '%s\n' "$DRIFT" | LC_ALL=C sort) <(printf '%s\n' "$ALLCHG" | LC_ALL=C sort))
OFF=$(printf '%s\n' "$OFFN" | grep -c .)
NDR_IN=$(LC_ALL=C comm -12 <(printf '%s\n' "$DRIFT" | LC_ALL=C sort) <(printf '%s\n' "$ALLCHG" | LC_ALL=C sort) | grep -c .)
[ "$((NDR_IN + OFF))" = "$NDR" ] || die "漂离分账自相矛盾：改动集内 $NDR_IN ＋ 改动集外 $OFF ≠ 漂离 $NDR（尺=comm -12/-23 同两侧）⇒ 分箱漏件（坑 648②）"
# 起点盘漂离的**第二类合法解释**（批 193 首跑实测，坑 677c）：上一批在 close 固化盘**之后**又补了记录件正文，
#   并随同一个收盘提交入库 ⇒ 本批起点盘对该件天然落后（实测 DELAY-195-68.md 盘上 cb93d7a830f3 vs 现值 d8b4eb6b58c3）。
#   这不是本批偷改，但**不许裸豁免**：逐件必须同时过三把硬锚——工作区干净、末次提交恰为本批起点、
#   `git show HEAD:<rel>` 的 sha 与现盘逐字节等值。另加反白名单闸：清单里没真漂的件必须点名（豁免过期即红）。
ATTR_LATE=${ATTR_LATE:-tools/refactor-gate/records/DELAY-195-68.md}
OFF_ATTR=""; NATTR=0
while read -r pp; do
  [ -n "$pp" ] || continue
  rel=${pp#"$REPO/"}
  grep -qxF "$rel" <<<"$ATTR_LATE" || continue
  git -C "$REPO" diff --quiet HEAD -- "$rel" || die "归因例外件 $rel 工作区不干净 ⇒ 是本批改动而不是上一批收盘后补记，豁免不适用（不许放宽判据凑绿）"
  BH=$(git -C "$REPO" rev-parse "$BASE"); LH=$(git -C "$REPO" log -1 --format=%H -- "$rel")
  [ "$LH" = "$BH" ] || die "归因例外件 $rel 末次提交 ${LH:0:7} ≠ 本批起点 $BASE ⇒ 改动不来自起点提交，豁免失效（坑 651）"
  GS=$(git -C "$REPO" show "HEAD:$rel" | sha256sum | cut -d' ' -f1); NS=$(fsha "$pp")
  [ "$GS" = "$NS" ] || die "归因例外件 $rel 的 HEAD 值 ${GS:0:12} ≠ 现值 ${NS:0:12} ⇒ 现盘被改而未提交（假豁免，坑 668）"
  OFF_ATTR="$OFF_ATTR $rel"; NATTR=$((NATTR + 1))
done <<<"$OFFN"
STALE_ATTR=0
while read -r al; do
  [ -n "$al" ] || continue
  grep -qxF "$REPO/$al" <<<"$OFFN" || STALE_ATTR=$((STALE_ATTR + 1))
done <<<"$ATTR_LATE"
[ "$STALE_ATTR" = 0 ] || miss="$miss 归因例外清单有 $STALE_ATTR 件本轮并未漂离 ⇒ 豁免过期，下一次真偷改会被它静默放行，删掉（假白名单，坑 638/668）"
OFF_REAL=$((OFF - NATTR))
[ "$OFF_REAL" = 0 ] || miss="$miss 起点盘上有 $OFF_REAL 件漂离既不在改动集也不在归因例外清单（尺=comm -23 漂离集 减 仓内∪面树 $NALL 件；例外已核 $NATTR 件）⇒ 有件被偷改而没登记（假白名单）"
say "  起点盘 $MAN0：$NM0 条 $MAN0SHA（盘形制现取 sha 列宽 $M0W）｜漂离实测 $NDR 件（尺=join 同宽全 sha 逐值不等，现采 $NDISK 条对撞）＝改动集内 $NDR_IN ＋ 改动集外 $OFF，后者归因例外 $NATTR 件${OFF_ATTR:+（$(printf '%s' "$OFF_ATTR")）}、未登记 $OFF_REAL（尺=comm -23 减 仓内∪面树 $NALL 件 + 三把硬锚：工作区干净／末次提交=$BASE／HEAD 值撞现值）｜本批改动件不在起点盘 $NDRO 件＝既有缺盘 $OLDN ＋ 新增 $NEWN（尺=comm -23 <(...) 后逐件 git ls-files 分类，rc=$NTRC）"
[ "$OLDN" = 0 ] || say "    既有缺盘点名（起点盘覆盖不足处，本腿要求它们必须进新盘）：$NNT_OLD"
if [ "$CLOSE196_MKMAN" = 1 ]; then
  if [ -s "$MAN1" ]; then
    say "  新盘已存在 ⇒ 只复验不重建（坑 528 只建不改）"
    NMD=$(grep -c . "$MAN1")
    [ "$NMD" -gt "$NM0" ] || miss="$miss 新盘条数 $NMD ≤ 起点 $NM0 ⇒ 改动件没并进来（覆盖账破了，挂账 #179）"
    SELFR=${MAN1#"$REPO/"}
    MISS2=0; MISS2S=0
    while read -r f; do
      [ -n "$f" ] || continue
      if [ "$f" = "$SELFR" ]; then MISS2S=$((MISS2S+1)); continue; fi
      grep -qF "$REPO/$f" "$MAN1" || MISS2=$((MISS2+1))
    done <<<"$CHG_R"
    [ "$MISS2S" = 1 ] || miss="$miss 新盘自指剔除实测 $MISS2S 件 ≠ 1（尺=CHG_R 中等于 $SELFR 的件数）⇒ 要么新盘路径已不在改动集（豁免空转），要么改动集里冒出第二个同名件（坑 653）"
    [ "$MISS2" = 0 ] || miss="$miss 新盘缺仓内改动件 $MISS2 条（尺=逐件 grep -F 绝对路径，自指那件已按上条豁免）"
    MISS2V=0
    while read -r pv; do [ -n "$pv" ] && { grep -qF "$pv" "$MAN1" || MISS2V=$((MISS2V+1)); }; done <<<"$CHG_V"
    [ "$MISS2V" = 0 ] || miss="$miss 新盘缺面树改动件 $MISS2V 条（尺=逐件 grep -F $VFACEROOT 现取路径）⇒ 盘没盖住仓外面树（挂账 #179）"
    KEEPOK=$(comm -23 <(LC_ALL=C sort <<<"$(awk '{print $2}' "$MAN0")") <(LC_ALL=C sort <<<"$(awk '{print $2}' "$MAN1")") | grep -c .)
    [ "$KEEPOK" = 0 ] || miss="$miss 起点盘有 $KEEPOK 行没被新盘保留（尺=comm -23 路径列）⇒ 违反只建不改（坑 528）"
    say "  新盘复验（尺=路径列 grep -F + comm）：$NMD 条对起点 $NM0 条，缺仓内 $MISS2 条 / 缺面树 $MISS2V 条 / 起点漏保留 $KEEPOK 条，自指剔除 $MISS2S 件（=新盘自身）"
    M1ST=SAME
  else
    # 路径全集 = 起点盘 ∪ 仓内改动 ∪ 面树改动，**sha 一律现取**（批 193 首跑实测，坑 677d）：
    #   旧写法拿 `cat "$MAN0"` 打底再追加新行，配 `awk '!seen[$2]++'` 按路径去重保留**首次出现**
    #   ⇒ 起点盘的旧行胜出，新盘里 baseline.json / main.cj / 归因例外件三行仍是旧 sha
    #   ⇒ 本腿自己的「新盘↔现盘对撞」当场红（3 件），而这条尺的用途恰恰是"固化之后树没再动"。
    PATHS1=$( { awk '{print $2}' "$MAN0"
                while read -r f; do printf '%s\n' "$REPO/$f"; done <<<"$CHG_R"
                while read -r pv; do [ -n "$pv" ] && printf '%s\n' "$pv"; done <<<"$CHG_V"
              } | LC_ALL=C grep -v '^$' | LC_ALL=C sort -u )
    NPR=$(printf '%s\n' "$PATHS1" | grep -c .)
    MISSP=0
    while read -r pp; do [ -f "$pp" ] || MISSP=$((MISSP + 1)); done <<<"$PATHS1"
    [ "$MISSP" = 0 ] || die "候选盘路径全集里有 $MISSP 件不在盘 ⇒ 采不到 sha，不许固化半张盘（坑 536）"
    TMPM=$O/tree196.candidate
    while read -r pp; do printf '%s  %s\n' "$(fsha "$pp")" "$pp"; done <<<"$PATHS1" > "$TMPM"
    [ "$(grep -c . "$TMPM")" = "$NPR" ] || die "候选盘条数与路径全集不等（$(grep -c . "$TMPM") vs $NPR）⇒ 采集循环漏件（坑 648①）"
    NCND=$(grep -c . "$TMPM")
    LOST=$(comm -23 <(LC_ALL=C sort <<<"$(awk '{print $2}' "$MAN0")") <(LC_ALL=C sort <<<"$(awk '{print $2}' "$TMPM")") | grep -c .)
    [ "$LOST" = 0 ] || die "候选盘弄丢了起点盘 $LOST 行 ⇒ 不许固化（坑 528）"
    MISS3=0
    while read -r f; do grep -qF "$REPO/$f" "$TMPM" || MISS3=$((MISS3+1)); done <<<"$CHG_R"
    [ "$MISS3" = 0 ] || die "候选盘缺仓内改动件 $MISS3 条 ⇒ 覆盖账没闭合，固化了也是假白名单（挂账 #179）"
    MISS3V=0
    while read -r pv; do [ -n "$pv" ] && { grep -qF "$pv" "$TMPM" || MISS3V=$((MISS3V+1)); }; done <<<"$CHG_V"
    [ "$MISS3V" = 0 ] || die "候选盘缺面树改动件 $MISS3V 条（尺=逐件 grep -F 现取路径）⇒ 新面没进盘，art196 §1 必红（挂账 #179）"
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
  [ -s "$MAN1" ] || die "CLOSE196_MKMAN=0 且 $MAN1 不存在 ⇒ 本批起点盘断了（坑 528）"
  M1ST=SAME
fi
[ -s "$FACES1" ] || die "缺 $FACES1（step196 §2 应已固化）⇒ 面树起点盘断了（坑 528）"
NF1=$(grep -c . "$FACES1"); NF0=$(grep -c . "$FACES0")
[ "$((NF0 + 1))" = "$NF1" ] || miss="$miss 面树盘条数 $FACES0=$NF0 → $FACES1=$NF1 不是 +1（本批恰好新增 1 个面件）"

say "== 7) 工件起点账（本批 K1 未触发 ⇒ pre 态是唯一合法态，post 即 FATAL；锚源两枚痕互撞后再撞现盘）=="
for f in "$ART_PREV" "$ART_WRAP_LOG"; do [ -s "$f" ] || die "缺工件痕 $f（坑 528/536）⇒ 起点没对照侧"; done
# 锚 1：批 192 重建腿的 §5 漂移行（core/cli 旧值→新值）。尺名=先取整行、再两次 sed，避免全角括号里的数字混进字符类（坑 664）。
L75=$(grep -m1 '^  漂移实测 nch=' "$ART_PREV")
[ -n "$L75" ] || die "从 $ART_PREV 取不到『  漂移实测 nch=』行（尺名=grep -m1 行首锚）⇒ 上批 art 腿的痕形变了，先怀疑尺（坑 653）"
NCH7=$(sed -nE 's/^  漂移实测 nch=([0-9]+).*/\1/p' <<<"$L75"); chknum NCH7 "$NCH7"
[ "$NCH7" = 2 ] || die "$ART_PREV 实测漂离枚数 $NCH7 ≠ 2（批 192 只换 core/cli）⇒ 对照侧不是批 192 的重建腿痕（坑 651）"
read -r OLD_C NEW_C OLD_S NEW_S <<<"$(sed -nE 's/.*：core ([0-9a-f]{12})[^0-9a-f]+([0-9a-f]{12}) cli ([0-9a-f]{12})[^0-9a-f]+([0-9a-f]{12}).*/\1 \2 \3 \4/p' <<<"$L75")"
for v in OLD_C NEW_C OLD_S NEW_S; do chkhex "$v" "${!v}"; done
# 锚 2：批 191 配对痕（两行状态机），提供 wrapper 三值 + 与锚 1 的「旧值」互撞。
PAIRW=$(awk '
  /^  [^ ]+  sha12=[0-9a-f]{12}  mtime=/ { if (m) { print "PROMISCUOUS"; exit }
      n=$1; s12=$0; sub(/^.*sha12=/,"",s12); sub(/ .*$/,"",s12)
      b=$0; sub(/^.*字节=/,"",b); sub(/（.*$/,"",b); m=1; next }
  /^    完整 sha256 [0-9a-f]{64}$/ { if (!m) { print "ORPHAN"; exit } print n "|" s12 "|" $3 "|" b; m=0 }
  END { if (m) print "DANGLING" }' "$ART_WRAP_LOG")
case "$PAIRW" in
  ""|*PROMISCUOUS*|*ORPHAN*|*DANGLING*) die "从 $ART_WRAP_LOG 配不出工件对（实测 [${PAIRW:0:90}]，尺名=awk 两行状态机）⇒ 痕形变了，先怀疑尺而不是树（坑 653）";;
esac
NW7=$(printf '%s\n' "$PAIRW" | grep -c .)
[ "$NW7" = 3 ] || die "$ART_WRAP_LOG 配到 $NW7 枚 ≠ 3 枚（core/cli/wrapper，尺名=awk 输出行数）⇒ 工件清单换了，本腿的起点锚断（坑 651）"
WROW=$(awk -F'|' '$1=="miaomeng-cli"{print $2"|"$3"|"$4}' <<<"$PAIRW")
[ -n "$WROW" ] || die "配对痕里没有 miaomeng-cli 行（尺名=awk -F 首列整词）⇒ wrapper 锚没落点（坑 638）"
IFS='|' read -r WR_SHA WR_FULL WR_BSZ <<<"$WROW"
chkhex WR_SHA "$WR_SHA"
[ "${#WR_FULL}" = 64 ] || die "wrapper 痕内完整 sha 长度 ${#WR_FULL} ≠ 64（尺名=字符串长度）⇒ 抽取错位（坑 646）"
[ "${WR_FULL:0:12}" = "$WR_SHA" ] || die "wrapper 痕自相矛盾：sha12=$WR_SHA 而完整 sha 前 12 位是 ${WR_FULL:0:12}（尺名=串前缀，坑 561）"
chknum WR_BSZ "$WR_BSZ"
# 两枚痕互撞：art195 的「旧值」必须等于 art194 的「现值」——这一步在任何现盘读取之前，回填即红。
CROW194=$(awk -F'|' '$1=="harbor-core-linux-x86_64"{print $2"|"$3"|"$4}' <<<"$PAIRW")
SROW194=$(awk -F'|' '$1=="miaomeng-cli-linux-x86_64"{print $2"|"$3"|"$4}' <<<"$PAIRW")
IFS='|' read -r C194_SHA C194_FULL C194_BSZ <<<"$CROW194"
IFS='|' read -r S194_SHA S194_FULL S194_BSZ <<<"$SROW194"
[ "$C194_SHA" = "$OLD_C" ] || die "两枚痕互撞红：$ART_PREV 记 core 旧值 $OLD_C 而 $ART_WRAP_LOG 记 $C194_SHA ⇒ 有一侧被回填过，起点锚不可信（坑 651）"
[ "$S194_SHA" = "$OLD_S" ] || die "两枚痕互撞红：cli 旧值 $OLD_S ≠ 批 191 痕 $S194_SHA（同上）"
[ "${C194_FULL:0:12}" = "$C194_SHA" ] && [ "${S194_FULL:0:12}" = "$S194_SHA" ] || die "批 191 痕内 sha12 与完整 sha 前缀不一致（core/cli，坑 561）"
# 锚 3：批 192 出货字节 + 完整 sha（BUILDINFO 行），并做 Δ 自洽（新-旧==Δ）。
read -r OC0 NC0 DC0 <<<"$(grep -m1 '^  harbor-core-linux-x86_64 旧=' "$ART_PREV" | sed -nE 's/^  harbor-core-linux-x86_64 旧=([0-9]+) 新=([0-9]+) Δ=(-?[0-9]+)$/\1 \2 \3/p')"
read -r OS0 NS0 DS0 <<<"$(grep -m1 '^  miaomeng-cli-linux-x86_64 旧=' "$ART_PREV" | sed -nE 's/^  miaomeng-cli-linux-x86_64 旧=([0-9]+) 新=([0-9]+) Δ=(-?[0-9]+)$/\1 \2 \3/p')"
for v in OC0 NC0 DC0 OS0 NS0 DS0; do case "${!v:-}" in ''|*[!0-9-]*) die "字节账抽取值 $v=[$v] 非数（坑 646）";; esac; done
[ $((NC0 - OC0)) = "$DC0" ] || die "批 192 core 字节 Δ 自洽不过：$NC0 - $OC0 = $((NC0 - OC0)) ≠ 痕内 $DC0（尺=同侧三个抽取值互算，坑 662）"
[ $((NS0 - OS0)) = "$DS0" ] || die "批 192 cli 字节 Δ 自洽不过：$NS0 - $OS0 = $((NS0 - OS0)) ≠ 痕内 $DS0（同上）"
FULLS=$(grep -m1 '^  （BUILDINFO/README 要抄的唯一出处：' "$ART_PREV" | sed -nE 's/^.*harbor-core-linux-x86_64 sha256 ([0-9a-f]{64})；.*miaomeng-cli-linux-x86_64 sha256 ([0-9a-f]{64})；.*/\1 \2/p')
[ -n "$FULLS" ] || die "从 $ART_PREV 取不到两条完整 sha256（尺名=grep -m1 + sed 行内锚）⇒ 全宽对照断（坑 653）"
read -r FULL_C FULL_S <<<"$FULLS"
[ "${#FULL_C}" = 64 ] && [ "${#FULL_S}" = 64 ] || die "完整 sha 长度不齐（core=${#FULL_C} cli=${#FULL_S}，须 64/64）⇒ 抽取错位（坑 646）"
[ "${FULL_C:0:12}" = "$NEW_C" ] || die "$ART_PREV 内部不一致：BUILDINFO 完整 sha 前 12=${FULL_C:0:12} ≠ §5 新值 $NEW_C（尺=同痕两处对撞）⇒ 痕被改过（坑 561/651）"
[ "${FULL_S:0:12}" = "$NEW_S" ] || die "同上（cli）：${FULL_S:0:12} ≠ $NEW_S"
# 组三枚起点锚（core/cli 取批 192 新值，wrapper 取批 191 值且要求批 192 未换——由现盘撞平来证）。
PAIR7=$(printf '%s\n' "harbor-core-linux-x86_64|$NEW_C|$FULL_C|$NC0" \
                     "miaomeng-cli-linux-x86_64|$NEW_S|$FULL_S|$NS0" \
                     "miaomeng-cli|$WR_SHA|$WR_FULL|$WR_BSZ")
N7=$(printf '%s\n' "$PAIR7" | grep -c .)
[ "$N7" = 3 ] || die "起点锚组装出 $N7 枚 ≠ 3 枚（尺=组装输出行数）⇒ 组装段漏件（坑 648①）"
# 态判定由**盘上实测**决定，不看任何日志文字（恒真的"日志说没换"不算尺）。
NOWC0=$(hex12 "$ARTDIR/harbor-core-linux-x86_64") || die "现盘 core 取 sha12 失败（坑 536）"
ART_STATE=${ART_STATE:-auto}
if [ "$ART_STATE" = auto ]; then
  if [ "$NOWC0" = "$NEW_C" ]; then ART_STATE=pre; else ART_STATE=post; fi
  say "  工件态自动判定=$ART_STATE（尺=现盘 core $NOWC0 vs 批 192 痕 $NEW_C，非日志文字）"
fi
case "$ART_STATE" in pre|post) : ;; *) die "ART_STATE=$ART_STATE 不是 pre/post/auto 之一 ⇒ 这条闸空转（坑 653）";; esac
[ "$ART_STATE" = pre ] || die "本批 src 零字节（§0 反抽 +$0/-$0 与 §1 的 ^src/ 计数 $NSRC_R 已钉）而工件已换（$NEW_C → $NOWC0）⇒ 与 K1 未触发矛盾：要么有人偷重建，要么 step196 §1e 的锚是假的。先归因再来收盘（坑 649）"
ARTDESC="仍等批 192 出货态（K1 未触发 ⇒ art196 是沿用腿，本批不许换工件）"
A12=""; ACLI2=""; AW12=""; DT=""; nP7=0
while IFS='|' read -r nm s12 full bb; do
  [ -n "${nm:-}" ] || continue
  nP7=$((nP7 + 1))
  [ -s "$ARTDIR/$nm" ] || die "现盘缺工件 $ARTDIR/$nm 或零字节（坑 536）"
  mt=$(stat -c %Y "$ARTDIR/$nm")
  [ "$mt" -lt "$T0" ] || die "$nm 的 mtime（$mt）不早于本腿起表（$T0）⇒ 盘上工件在本腿期间被动过，读到的不再是批 192 出货态"
  real=$(hex12 "$ARTDIR/$nm"); realf=$(fsha "$ARTDIR/$nm")
  [ "$real" = "$s12" ] || die "$nm 现盘 sha12=$real ≠ 起点锚 $s12（出处 $ART_PREV/$ART_WRAP_LOG）⇒ 本腿跑在 art196 之后或工件被换过（坑 649）"
  [ "$realf" = "$full" ] || die "$nm 现盘全宽 sha 与痕不等（前 12 同为 $s12 而全宽 ${realf:0:12}…/…${full:0:12}）⇒ 只撞 12 位太弱，本腿要求逐枚全宽（坑 655）"
  rb=$(stat -c%s "$ARTDIR/$nm")
  [ "$rb" = "$bb" ] || die "$nm 现盘字节 $rb ≠ 痕字节 $bb（尺名=stat -c%s vs 痕内数值）⇒ sha 同而字节不同是自相矛盾，先查尺（坑 646）"
  DT="$DT $((rb - bb))"
  case "$nm" in
    harbor-core*) A12=$s12 ;; miaomeng-cli-linux*) ACLI2=$s12 ;; *) AW12=$s12 ;;
  esac
done <<<"$PAIR7"
[ "$nP7" = "$N7" ] || die "工件循环实测 $nP7 枚 ≠ 锚组装 $N7 枚 ⇒ 有行没进循环（坑 648①）"
read -r D1 D2 D3 <<<"${DT# }"
NDT=$(printf '%s\n' ${DT} | grep -c .)
[ "$NDT" = "$N7" ] || die "Δ 读数枚数实测 $NDT ≠ 组装 $N7 枚 ⇒ 循环里有件没产出 Δ（尺=词元计数）（坑 648①）"
for v in D1 D2 D3; do case "${!v:-x}" in ''|*[!0-9-]*) die "Δ 抽取值 $v=[$v] 非数（坑 646）";; esac; done
{ [ "$D1" = 0 ] && [ "$D2" = 0 ] && [ "$D3" = 0 ]; } \
  || die "Δ字节非零（$D1/$D2/$D3）⇒ pre 态下现盘与痕的字节账没闭上，本腿的 sha 等值不可信（坑 662）"
# 与 step196 §1e 的锚互撞：两条腿独立现取，同一枚工件必须同值（不同源才算对照，坑 668）。
[ "${xACORE:-NONE}" = "$A12" ] || miss="$miss step196 §1e 印 core 锚 ${xACORE:-空} ≠ 本腿从批 192 痕现取 $A12（两把尺不同源）⇒ 有一侧写死（坑 648①）"
[ "${xACLI:-NONE}" = "$ACLI2" ] || miss="$miss step196 §1e 印 cli 锚 ${xACLI:-空} ≠ 本腿现取 $ACLI2（同上）"
[ "${xAWRAP:-NONE}" = "$AW12" ] || miss="$miss step196 §1e 印 wrapper 锚 ${xAWRAP:-空} ≠ 本腿从批 191 痕现取 $AW12（同上）"
say "  工件起点账（尺=$ART_PREV §5/§7/BUILDINFO 三处 + $ART_WRAP_LOG 两行配对 + 现盘 hex12/fsha/stat -c%s；两痕先互撞旧值）：三枚 $(printf '%s\n' "$PAIR7" | awk -F'|' '{printf "%s ", $2}')全宽撞平、Δ字节 $D1/$D2/$D3、mtime 皆早于本腿起表｜态=$ART_STATE（$ARTDESC）"

say "== 8) 基线重定账（重定腿 gate/rebase196.sh 必须已跑：链序 step196→rebase196→close196→art196，坑 636/649）=="
RBLOG=$O/rebase196.log; OLDB=$O/baseline.json.pre196
[ -s "$REC/baseline.json" ] || die "缺 $REC/baseline.json（坑 536）"
[ -s "$RBLOG" ] || die "缺 $RBLOG 或零字节（坑 536）⇒ 覆盖向量随面树漂了，基线不重定就是下批拿旧尺量新树（坑 636：本批 src 零字节仍须重定）"
nROK=$(grep -cE '^REBASE196: OK ' "$RBLOG")
[ "$nROK" = 1 ] || die "rebase196.log 的判定行实测 $nROK 条 ≠ 1（尺名=grep -cE 行首锚）⇒ 重定腿没绿或日志截半，本腿不替它记绿（坑 499/561）"
nRNL=$(grep -cE '^REBASE196: NEEDS-LOOK' "$RBLOG")
[ "$nRNL" = 0 ] || die "rebase196.log 含 NEEDS-LOOK 兜底痕 $nRNL 行 ⇒ 与判定行并存即作废（坑 561）"
[ "$RBLOG" -nt "$O/baseline.json" ] || die "$RBLOG 不比 $O/baseline.json 新 ⇒ 复验跑在重定之前（尺名=-nt，坑 649）"
[ -s "$OLDB" ] || die "缺重定前归档 $OLDB ⇒ 重定没有对照侧（坑 528：必须先 cp -p 再刷）"
FRL=$O/facts.196.json
[ -s "$FRL" ] || die "缺 $FRL（step196 §1b 应已采）⇒ facts 侧断了"
# 两侧不同刻：baseline 由 rebase196 现采写入，facts.196 由 step196 现采 ⇒ 等值断言不是同源自证（坑 668）
python3 - "$O/baseline.json" "$OLDB" "$REC/baseline.json" "$FRL" "$REPO" "$WANT_LINES" 2>&1 <<'PY' | tee -a "$LOG"
import json, subprocess, sys
new, old, rec, fa, repo, want_lines = (json.load(open(p, encoding="utf-8")) if i < 4 else p for i, p in enumerate(sys.argv[1:7]))
assert len(new) == 50, f"重定后键数 {len(new)} ≠ 50 ⇒ 基线 50 键是设计（坑 636）"
assert list(new) == list(old), "键序与重定前不同 ⇒ 须按上一批键序重排再入库（坑 636）"
raw = open(sys.argv[1], encoding="utf-8").read()
assert raw == json.dumps(new, indent=2, ensure_ascii=True) + "\n", "写法不是 indent=2+ensure_ascii=True+末尾换行（坑 636）"
assert open(sys.argv[3], encoding="utf-8").read() == raw, "records/baseline.json 与台架基线不逐字节相同 ⇒ 重定没入库（下批读旧尺，坑 636）"
exempt = {"head", "lex_stripped_files", "lex_removed_ranges"}
drift = sorted(k for k in new if k in fa and k not in exempt and new[k] != fa[k])
assert not drift, f"重定后仍有非豁免键与 step196 现采不同值（手改而非重采，或两刻之间树被动过）：{drift}"
assert new["lines"] == fa["lines"] == old["lines"] == int(want_lines), \
    f"lines 四向不等 重定后={new['lines']} facts={fa['lines']} 重定前={old['lines']} 锚={want_lines} ⇒ 本批主张 src 零字节（批 192 是允许带 numstat 出处漂，方向相反）"
assert old["head"] == new["head"], f"head 键本批不并账（TODO-M1 待业主拍板）：重定前 {old['head']} vs 重定后 {new['head']}"
cov_old, cov_new = old["fqn_vector_verify_coverage"], fa["fqn_vector_verify_coverage"]
cd = sorted(k for k in (set(cov_old) | set(cov_new))
            if cov_old.get(k, {}).get("files") != cov_new.get(k, {}).get("files"))
assert len(cd) == 1 and cov_new[cd[0]]["files"] - cov_old[cd[0]]["files"] == 1, \
    f"重定前后覆盖向量漂离实测 {[(k, cov_old.get(k, {}).get('files'), cov_new.get(k, {}).get('files')) for k in cd]} ≠ 恰一条且 +1 ⇒ 本件重定的理由（新增一张面）不成立（坑 638：零漂应跳过重定而不是空转记绿）"
assert new["fqn_vector_verify_coverage"][cd[0]]["files"] == cov_new[cd[0]]["files"], \
    f"入库基线里 {cd[0]} 没取到现采值（入库={new['fqn_vector_verify_coverage'][cd[0]]['files']} 现采={cov_new[cd[0]]['files']}）⇒ 下批的尺又是旧的（坑 636）"
anc = subprocess.run(["git", "-C", repo, "merge-base", "--is-ancestor", str(new["head"]), "HEAD"], capture_output=True).returncode
assert anc == 0, f"基线 head={new['head']} 不是 HEAD 的祖先（rc={anc}）⇒ 尺子采自另一棵树（坑 631）"
print(f"  重定自证：50 键、键序同 pre196、写法 round-trip 逐字节、records==台架、lines {old['lines']}=={new['lines']} 恒等（与 facts.196 与树侧锚四向同值）、{cd[0]} 向量 {cov_old[cd[0]]['files']}->{cov_new[cd[0]]['files']} 已并进新基线、head 沿用 {new['head']}（祖先校验过；TODO-M1 未拍板故不并账）")
print(f"REBASECHK {len(new)} {new['lines']} {old['lines']} {len(drift)}")
PY
[ "${PIPESTATUS[0]}" = 0 ] || die "§8 基线重定自证不过（尺名=上面 python 的断言链）"
RBC=$(sed -nE 's/^REBASECHK ([0-9]+) ([0-9]+) ([0-9]+) ([0-9]+)$/\1 \2 \3 \4/p' "$LOG" | tail -1)
read -r KR1 KR2 KR3 KR4 <<<"${RBC:-NONE NONE NONE NONE}"
for v in KR1 KR2 KR3 KR4; do chknum "$v" "${!v}"; done
{ [ "$KR1" = 50 ] && [ "$KR4" = 0 ] && [ "$KR2" = "$KR3" ] && [ "$KR2" = "$WANT_LINES" ]; } \
  || die "REBASECHK 四数不符形：键数 $KR1（须 50）/ 越界键 $KR4（须 0）/ lines $KR3==$KR2（须**相等**，本批 src 零字节）且须撞锚 $WANT_LINES ⇒ 重定账没闭上（坑 648②/636/637 换向）"
for pair in "nc188:NC188" "nc190:NC190" "nc191:NC191"; do
  lg=${pair%%:*}; tag=${pair##*:}
  [ -s "$O/$lg.log" ] || die "缺 $O/$lg.log 或零字节（坑 536）⇒ 尺子换了没重跑 NC 腿（旧绿作废，坑 636）"
  grep -q "^$tag: OK" "$O/$lg.log" || die "$lg.log 无 $tag: OK 判定行（实测 $tag 行 $(grep -c "^$tag" "$O/$lg.log") 条）⇒ NC 腿没绿"
  [ "$O/$lg.log" -nt "$O/baseline.json" ] || die "$lg.log 不比 $O/baseline.json 新 ⇒ 读的是旧基线的绿（重定后必须重跑）"
done
say "  重定腿与三 NC 腿时序自洽：rebase196 判定行 1 条、nc188/nc190/nc191 三件皆新于 $O/baseline.json｜lines 恒等 $KR3==$KR2==$WANT_LINES、覆盖向量 $KR4 条越界键"
# 盘↔现盘逐行等值尺（批 192 立的坑 676e）：新盘必须与本腿运行时的现值同刻，否则下一批拿它当起点盘
#   就把链件改动读成"漂离未登记"或直接恒真（假白名单）。
MISM=0; MISMN=""
while read -r msha mpath; do
  [ -n "$mpath" ] || continue
  if [ ! -f "$mpath" ]; then MISM=$((MISM+1)); MISMN="$MISMN 缺文件:${mpath##*/}"; continue; fi
  [ "${#msha}" = 64 ] || { MISM=$((MISM+1)); MISMN="$MISMN 窄行:${mpath##*/}"; continue; }
  [ "$(fsha "$mpath")" = "$msha" ] || { MISM=$((MISM+1)); MISMN="$MISMN ${mpath##*/}"; }
done < "$MAN1"
[ "$MISM" = 0 ] || miss="$miss 新盘与现盘漂离 $MISM 件（尺=逐行 64 位 sha 对撞，件名:$MISMN）⇒ 盘落后于链件改动，删 $MAN1 让本腿重建归零（坑 676e）"
BM=$O/tree196.manifest.build
if [ -s "$BM" ]; then
  BDIFF=""; BN=0; BTEXT=0
  while read -r bsha bpath; do
    [ -n "${bpath:-}" ] || continue
    nsha=$(fsha "$bpath" 2>/dev/null) || continue
    [ "$nsha" = "$bsha" ] && continue
    BN=$((BN + 1)); BDIFF="$BDIFF ${bpath##*/}"
    case "$bpath" in
      "$REPO"/tools/refactor-gate/records/*|"$REPO"/tools/refactor-gate/stage/*) BTEXT=$((BTEXT + 1)) ;;
      *) die "构建时盘对照：$bpath 在 art196 出货之后漂了（终盘 $nsha vs 构建时 $bsha）⇒ 非文本件动过，工件必须重建（坑 649/676e）";;
    esac
  done < "$BM"
  say "  构建时盘对照（尺=$BM sha12 $(hex12 "$BM") 逐行撞终盘现值）：漂离 $BN 件，全部落在 records/stage 文本件（实测文本计数尺 $BTEXT/$BN）⇒ 出货内容未动"
  [ "$BN" = "$BTEXT" ] || die "构建时盘漂离 $BN 件中文本件只 $BTEXT 件 ⇒ 分类尺漏件（坑 648②）"
else
  say "  构建时盘 $BM 不在盘 ⇒ 本腿早于 art196（首轮正常）；本批是沿用腿，该对照尺本轮不适用"
fi
NMD=$(grep -c . "$MAN1")   # 两分支都要有值：本行在 if/else 之外，NMD 只在复验分支算过（坑 662 跨节变量）
say "  新盘↔现盘逐行对撞（尺=fsha 全宽，盘 $NMD 条不含自身）：漂离 $MISM 件${MISMN:+（$MISMN）}"
if [ -n "$miss" ]; then say "CLOSE196: NEEDS-LOOK rid=$RID 前置未闭合 ⇒$miss"; exit 1; fi
say "  前置点名通过（step196 判定行 1 条 $NSEGJ 段且 $NRECAL 把尺复算撞平｜src 零字节（改动集 ^src/ = $NSRC_R，numstat +$xADD/-$xSUB，lines $xLB==$xLN==$WANT_LINES）｜改动集 仓内 $NR + 面树 $NV 交付件齐 + 工单反点名｜面↔痕 $NTOT 条全命中（$r1/$r2/$r3）｜teeth $NTARM 臂还原撞现盘、R5 探针 $M5｜order191 ${ON} 臂五件同字节｜全量三轮 $FULLGOT 恒等式闭（$BASEGOT+$N_STATIC）｜起点盘 $NM0 条漂离 $NDR（集内 $NDR_IN／例外 $NATTR／未登记 $OFF_REAL）、新盘 $NMD 条 $M1ST｜工件三枚全宽撞平批 192/批 191 痕 Δ$D1/$D2/$D3｜基线重定 lines $KR3==$KR2）"
JLINE=$(jbuild "$NR" "$NR" "$NV" "$NDELIV" "$NDELIV" "$NSEGJ" "$NRECAL" \
  "$LOCK_GOT" "$TLOCK_GOT" "$LD_GOT" "$TLINES_GOT" "$TSHA_GOT" "$SSH_GOT" \
  "$SHA185" "$SHA189" "$SHA190" "$SHA195" "$SHA196_GOT" "$N_STATIC" "$NTOT" \
  "$ON" "$ON" "$OP" "$OF" "$TEN" "$TE_SHA" "$FULLGOT" \
  "$NM0" "$NDR" "$NDR_IN" "$NATTR" "$NMD" "$M1ST" \
  "$ART_STATE" "$A12" "$ACLI2" "$AW12" "$D1" "$D2" "$D3")
read -r C0A C0B C0C C0D C0E C0F C0G C1A C1B C1C C1D C1E C1F C2A C2B C2C C2D C2E C2F C3A \
  C4A C4B C4C C4D C4E C4F C5A C6A C6B C6C C6D C6E C6F C7A C7B C7C C7D C7E C7F C7G <<<"$(jextract "$JLINE")"
[ -n "${C7G:-}" ] || die "反抽位没填满（C7G 空）⇒ 字段数与模板不符（坑 648②）"
for v in C0A C0B C0C C0D C0E C0F C0G C1A C1B C1C C1D C2F C3A C4A C4B C4C C4D C4E C5A C6A C6B C6C C6D C6E; do chknum "$v" "${!v}"; done
for v in C1E C1F C2A C2B C2C C2D C2E C4F C7B C7C C7D; do chkhex "$v" "${!v}"; done
# 尾段七槽按值形分别验（坑 676d/664 第五形：C7A 是态词、C7B–D 是 12hex、C7E–G 是可为 0 的计数）
case "$C7A" in pre|post) : ;; *) die "反抽工件态 [$C7A] 不是 pre/post（尺=P7 词形捕获）⇒ 判定行文案与尺脱钩（坑 646）";; esac
[ "$C7A" = "$ART_STATE" ] || die "判定行工件态 [$C7A] ≠ §7 现判 [$ART_STATE]（尺=同一变量两侧）⇒ 态写假了（坑 662）"
for v in C7E C7F C7G; do chknum "$v" "${!v}"; done
[ "$C7E" = 0 ] && [ "$C7F" = 0 ] && [ "$C7G" = 0 ] || die "判定行 Δ字节 $C7E/$C7F/$C7G 非全零而 §7 现取 $D1/$D2/$D3 ⇒ pre 态自相矛盾（坑 662）"
{ [ "$C0A" = "$NR" ] && [ "$C0C" = "$NV" ] && [ "$C0F" = "$NSEGJ" ] && [ "$C0G" = "$NRECAL" ] \
  && [ "$C1A" = "$LOCK_GOT" ] && [ "$C1D" = "$TLINES_GOT" ] && [ "$C1E" = "$TSHA_GOT" ] && [ "$C1F" = "$SSH_GOT" ] \
  && [ "$C2E" = "$SHA196_GOT" ] && [ "$C2F" = "$N_STATIC" ] && [ "$C3A" = "$NTOT" ] \
  && [ "$C4A" = "$ON" ] && [ "$C4E" = "$TEN" ] && [ "$C4F" = "$TE_SHA" ] && [ "$C5A" = "$FULLGOT" ] \
  && [ "$C6A" = "$NM0" ] && [ "$C6B" = "$NDR" ] && [ "$C6C" = "$NDR_IN" ] && [ "$C6D" = "$NATTR" ] \
  && [ "$C6E" = "$NMD" ] && [ "$C6F" = "$M1ST" ] \
  && [ "$C7B" = "$A12" ] && [ "$C7C" = "$ACLI2" ] && [ "$C7D" = "$AW12" ]; } \
  || die "判定行反抽与现取值不等：抽[$C0A $C0C $C0F $C0G|$C1A $C1D $C1E $C1F|$C2E $C2F|$C3A|$C4A $C4E $C4F|$C5A|$C6A $C6B $C6C $C6D $C6E $C6F|$C7A $C7B $C7C $C7D] / 现[$NR $NV $NSEGJ $NRECAL|$LOCK_GOT $TLINES_GOT $TSHA_GOT $SSH_GOT|$SHA196_GOT $N_STATIC|$NTOT|$ON $TEN $TE_SHA|$FULLGOT|$NM0 $NDR $NDR_IN $NATTR $NMD $M1ST|$ART_STATE $A12 $ACLI2 $AW12]（坑 662）"
[ "${C0D}/${C0E}" = "$NDELIV/$NDELIV" ] || die "判定行的交付件点名 $C0D/$C0E 不是自反形式（本腿点名满分才成立，坑 668）"
[ "$((C4C + C4D))" = "$C4B" ] || die "判定行 order191 段自相矛盾：通过 $C4C + 失败 $C4D ≠ 臂数 $C4B（坑 662）"
[ "$((C1B))" = "$WANT_TLOCK" ] || die "判定行 tunnel.lock 段与锚不同值（$C1B vs $WANT_TLOCK）（坑 631）"
[ "$((C6C + C6D))" = "$C6B" ] || die "判定行漂离分账自相矛盾：改动集内 $C6C ＋ 例外归因 $C6D ≠ 漂离实测 $C6B ⇒ 分箱数与判定行文案脱钩（坑 662）"
[ "$C6D" = "$NATTR" ] || die "判定行例外归因 $C6D ≠ §6 现取 $NATTR ⇒ 豁免数被写死或事后补（坑 648①）"
[ "$((C0A - C0C))" = "$((NR - NV))" ] || die "判定行的仓内/面树两把尺在打印前自己漂了（坑 662 跨节变量）"
say "$JLINE"
grep -q '^CLOSE196: OK ' "$LOG" || { echo "FATAL 判定行没落盘（坑 179③）LOG=$LOG"; exit 1; }
chown zen:zen "$LOG" "$O/close196.rid" 2>/dev/null
DONE=1
echo done
