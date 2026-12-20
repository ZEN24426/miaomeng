#!/bin/bash
# 批 191 入树链（脚本号 = 批号 + 3 ⇒ 194）：**取证批的轻链**（src/verify 零字节，改动全落 tools/refactor-gate/）。
#
# ── 分型理由（为什么沿用批 190 的轻链而不是 step192.sh 的重链）──
# 重链服务「有 src 改动的批」；批 191 交付的是**尺子与工单**：
#   ① 取证四件入仓（gate/edges71.py、gate/scen71.py、gate/mv71.py、gate/move_tag194.py）；
#   ② 有牙腿 gate/nc194.sh（六臂）+ 工单 stage/BOUND-194.md + 记录件 records/BOUND-194-71.md；
#   ③ 194 链三件（step194/close194/art194）。
# 数据面一行没动：**#71 的 Tag 归位会撞红线② 的 R2 双红（实测 contract +2 对/+3 边），放宽或重定棘轮须业主裁决**
# （工单 §8 三选项），所以本批**不入树**；本链要证的是「确实没漂」+「取证件本身自洽」。
#
# ── 保留的重链闸 ──
#   root 守卫先于一切副作用（坑 179③/529）、落点自证（坑 656）、flock + busy 互斥（坑 435/454）、
#   [SELFTEST] 拒采信（坑 489）、判定行逐行 tee + 落盘验（坑 561/580）、三账/三面/面树双尺、
#   order191 九臂 + 牙串、全量三轮 + 基数现取（PLUS=0）、单面冒烟恒等式、归档不覆盖（坑 528）、
#   判定行「先冻结再反抽」（坑 662）。
# ── 本批新增的一条重链没有的闸 ──
#   §4 消费 nc194.log 时**先验落点串**：日志首行印的是 `落点 O=<目录>`，必须等于本轮 $O，
#   否则就是把批 191 沙箱轮（G=/tmp/nc194s）的痕当成台架正式痕（坑 656 的收盘侧正面）。
#
# 纪律（全程有效）：sha12 = sha256sum | cut -c1-12，**不是 sha1sum**（坑 655）；判定行计数一律现取插值
#   （坑 648①）；从自己印的行里再抽数 = 整行锚定捕获组 + 单值断言 + 判定行单行断言（坑 648②/654）；
#   零字节/缺件即 FATAL 并说明读不到，不许记成 0（坑 536）；前置不齐不许空跑全量记绿（坑 499/649）；
#   多流比较一律用 <(...)，禁双 here-string（坑 660）；源码里不留字面反引号（坑 619）。
set -u
export LC_ALL=C

# ---- 守卫①：root（本腿自带 runuser，必须 root 启动；先于一切副作用，坑 179/529）----
[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }

# ---- 守卫②：落点自证（坑 656）----
G=${G:-/home/zen/cjtmp/gate}
S=${S:-/home/zen/cjtmp/stage}
O=$G/out
LOG=$O/step194.log
EXPECT=${STEP194_EXPECT:-/home/zen/cjtmp}
case "$O" in
  "$EXPECT"/*) : ;;
  *) echo "FATAL 落点越界（坑 656）O=$O 不在前缀 $EXPECT 内；沙箱跑请同行前缀赋值 G=… 或 STEP194_EXPECT=…"; exit 1 ;;
esac
# ---- 守卫③：并发互斥（flock 与 busy 双闸，坑 435）----
exec 9>/tmp/step194.lock
flock -n 9 || { echo "FATAL 已有另一条 step194 持锁 ⇒ 坑 435 不许并发"; exit 1; }
mkdir -p "$O"
: > "$LOG"
say(){ printf '%s\n' "$*" | tee -a "$LOG"; }
die(){ say "FATAL $*"; exit 1; }

RID="r$(date +%Y%m%d%H%M%S)-$$"
echo "$RID" > "$O/step194.rid"
DONE=0
trap 'rc=$?; [ "$DONE" = 1 ] || echo "STEP194: NEEDS-LOOK rid=$RID (异常退出 rc=$rc @$(date +%T)，判定行由 trap 兜底，坑 561/580)"' EXIT

REPO=${REPO:-/home/zen/MiaoMeng/miaomeng}
GG=$REPO/tools/refactor-gate/gate
REC=$REPO/tools/refactor-gate/records
GST=$REPO/tools/refactor-gate/stage
VFACEROOT=${VFACEROOT:-/home/zen/MiaoMeng/verify}
TUNREL=src/tunnel/tunnel.cj
TUN=$REPO/$TUNREL
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }   # 构建与跑测一律 zen 经 runuser（坑 468/475/529）
sha12_of(){ [ -s "$1" ] && sha256sum "$1" | cut -c1-12 || echo MISSING; }   # sha12 = sha256 前 12 位
chknum(){ # 单值数字断言（坑 648②：整行锚定抽出的值须恰一行且全数字）
  local nm=$1 v=$2
  [ -n "$v" ] || { die "抽取值 $nm 为空 ⇒ 上游实印形状变了（坑 646）"; }
  [ "$(printf '%s\n' "$v" | grep -c .)" = 1 ] || { die "抽取值 $nm=[$v] 多行 ⇒ 抽取没整行锚定（坑 648）"; }
  case "$v" in ''|*[!0-9]*) die "抽取值 $nm=[$v] 非纯数字 ⇒ 抽取式带出了别列（坑 646)";; esac
}
chkhex(){ local nm=$1 v=$2; [ "${#v}" = 12 ] || die "抽取值 $nm=[$v] 非 12hex（尺名：字符串长度）⇒ 抽取错位（坑 646）"; case "$v" in *[!0-9a-f]*) die "抽取值 $nm=[$v] 含非 16 进制字符（坑 646)";; esac; }

# ---- 期望锚（每条注明出处；判定行只插值实测值，坑 648①）----
BASE=${STEP194_BASE:-7c738d8}           # 批 190 收盘提交（git log 实测 HEAD 即此，本批改动的起点）
WANT_TLSHA=${WANT_TLSHA:-581983240380}  # tunnel.cj sha256-12（AGENTS 批 189 收盘锚，批 190 复读未漂）
WANT_TLINES=${WANT_TLINES:-1337}        # 同上（行数）
WANT_NPUB=${WANT_NPUB:-6}               # 发布点行级 6（out/order191.log 的 GUARD 行 + AGENTS）
WANT_LOCK=${WANT_LOCK:-730}            # 全树 .lock()（baseline.json 与 facts 两路同值，step193:78）
WANT_TLOCK=${WANT_TLOCK:-25}           # tunnel.cj 自身 .lock()
WANT_LD=${WANT_LD:-0}                  # S_lockdial 基线 0（批 187 起站点账空）
SHA185=${SHA185:-aff532c3dbb6}         # 185A 面 sha（批 183 起不换）
SHA189=${SHA189:-59634405ec69}         # 189A 面 sha（批 187 立）
SHA190=${SHA190:-756aa1daa8a8}         # 190A 面 sha（批 188 立）
WANT190=${WANT190:-35}                 # 190A 判据数（§6 冒烟恒等式右端，此处为交叉）
TEETH_SHA_WANT=${TEETH_SHA_WANT:-c180609b2f4e}   # 牙串 sha（AGENTS 批 189 收盘锚）
TEETH_N_WANT=${TEETH_N_WANT:-8}                  # 牙串条数（冻结 5 + 追加 3）
EXPECT_FULL=${EXPECT_FULL:-15659}      # 全量基线（AGENTS 批 188 起；只做交叉，判定用现取值）
PLUS=0                                 # 本批没碰 verify ⇒ 面净增 0
# nc194 六臂判定行的期望锚（出处 = 工单 stage/BOUND-194.md §4/§5，本批现取）
BV0=${BV0:-30}; BV1=${BV1:-28}         # G1 越界条数 现账→Tag 归位后
LI0=${LI0:-93}; LI1=${LI1:-48}         # G1 越界 import 行 同上
R2P=${R2P:-2}; R2W=${R2W:-3}           # R2 contract 新增包对 / 边权增量
SELF=${STEP194_SELFTEST:-0}
case "$SELF" in 0|1) : ;; *) die "STEP194_SELFTEST=[$SELF] 只许 0/1（设 1 跳互斥等待并给日志打 [SELFTEST] 标，坑 489）" ;; esac

# ---- 落点自证的正式判定痕（开跑第一动作印 $O，坑 656）----
say "落点 O=$O LOG=$LOG 前缀要求=$EXPECT RID=$RID selftest=$SELF 仓=$REPO 面树=$VFACEROOT"
say "机器 nproc=$(nproc) 负载 $(cat /proc/loadavg) uid=$(id -u)"

# ---- 守卫④：与全量/性能腿互斥（busy 列表与 step193.sh:100-101 逐字对齐，坑 435/454/563）----
MYPG=$(ps -o pgid= -p $$ | tr -d ' ')
busy(){ local p g; for p in $(pgrep -f "$1"); do [ "$p" = "$$" ] && continue; g=$(ps -o pgid= -p "$p" 2>/dev/null | tr -d ' '); [ -z "$g" ] && continue; [ "$g" = "$MYPG" ] && continue; return 0; done; return 1; }
BUSY_PATS=( 'run_gate\.sh g0$' 'step[0-9]+[a-z]*\.sh$' 'close[0-9]+[a-z]*\.sh$' 'chain1[0-9][0-9]perf\.sh$'
            'load1[0-9a-z]*\.sh$' 'quiet1[0-9]+\.sh$' 'teeth[0-9]+[a-z]*\.sh$' 'nc[a-z]*[0-9]+\.sh$' 'order191\.sh$' )
anybusy(){ local p; for p in "${BUSY_PATS[@]}"; do busy "$p" && return 0; done; return 1; }
say "== 守卫) 互斥等待 =="
if [ "$SELF" = 1 ]; then
  say "[SELFTEST] 本轮跳过互斥等待（台架语境自检）⇒ 本日志不得作为入树收盘证据，close 腿据此拒绝采信（坑 489）"
else
  nw=0
  while anybusy; do
    sleep 15; nw=$((nw + 1))
    [ $((nw % 4)) -eq 0 ] && say "  仍在等 $((nw * 15))s：占用者 $(pgrep -af 'run_gate\.sh g0$|nc[a-z]*[0-9]+\.sh$|step1[0-9]+.*\.sh$|close1[0-9]+.*\.sh$|teeth.*\.sh$|order191\.sh$' | grep -v "$MYPG" | head -3 | tr '\n' ' ')"
  done
  say "  前序已退出 $(date +%T)（等了 $((nw * 15))s，尺子=pgrep -f × BUSY_PATS 实测）"
fi

miss=""   # §0–§4 的失败账；非空 ⇒ ABORT，不进 §5 全量（坑 499/649）

# ============================================================================
say "== 0) 改动集现取 + 本批交付件点名（尺子：git diff --name-only $BASE..HEAD 并 status --porcelain，去重）=="
git -C "$REPO" rev-parse --verify HEAD >/dev/null 2>&1 \
  || die "$REPO 里 git 读不到 HEAD ⇒ 改动集尺是空转的（坑 588）"
git -C "$REPO" cat-file -e "$BASE^{commit}" 2>/dev/null \
  || die "改动集起点 $BASE 在该仓不存在 ⇒ diff 尺空转（坑 646：先怀疑尺而不是数）"
HEAD7=$(git -C "$REPO" rev-parse --short=7 HEAD)
say "  HEAD=$HEAD7 起点=$BASE（批 190 收盘提交）"
CHGLIST=$( { git -C "$REPO" diff --name-only "$BASE"..HEAD
             git -C "$REPO" status --porcelain | sed -E 's/^.{3}//; s/.* -> //'
           } | sed '/^$/d' | sort -u )
NCHG=$(printf '%s\n' "$CHGLIST" | grep -c .)
N_SRCV=$(printf '%s\n' "$CHGLIST" | grep -cE '^(src|verify)/')
N_OUT=$(printf '%s\n' "$CHGLIST" | grep -cv '^tools/refactor-gate/')
say "  改动件数（尺=git diff 并 status 去重实测计数）$NCHG 件，其中非 tools/refactor-gate/ 前缀 $N_OUT 件，src//verify/ 前缀 $N_SRCV 件"
[ "$NCHG" -gt 0 ] || die "改动集实测 0 件 ⇒ 要么批 191 没落盘，要么尺空转（坑 646），本腿没有验收对象"
[ "$N_SRCV" = 0 ] || die "改动集里出现 src/ 或 verify/ 前缀 $N_SRCV 件：$(printf '%s\n' "$CHGLIST" | grep -E '^(src|verify)/' | tr '\n' ' ')⇒「取证批不入树」的前提塌了（工单 §7），本链不适用，改走重链"
[ "$N_OUT" = 0 ] || die "改动集有 $N_OUT 件不在 tools/refactor-gate/ 下：$(printf '%s\n' "$CHGLIST" | grep -v '^tools/refactor-gate/' | tr '\n' ' ')"
# 交付件点名：**缺一条即红**（否则「四把尺入仓」这句话可以只对三件成立，坑 646 的"静默漏检"一族）
DELIV=( tools/refactor-gate/gate/edges71.py tools/refactor-gate/gate/scen71.py
        tools/refactor-gate/gate/mv71.py tools/refactor-gate/gate/move_tag194.py
        tools/refactor-gate/gate/nc194.sh tools/refactor-gate/stage/BOUND-194.md
        tools/refactor-gate/records/BOUND-194-71.md )
NDEL=0; DMISS=""
for f in "${DELIV[@]}"; do
  if ! grep -qxF "$f" <<<"$CHGLIST"; then DMISS="$DMISS $f"; continue; fi
  NDEL=$((NDEL + 1))
done
NDLV=${#DELIV[@]}
[ "$NDEL" = "$NDLV" ] || die "本批交付件在改动集里只点名到 $NDEL/$NDLV，缺：$DMISS（尺=grep -qxF 整行于 git 并集）⇒ 有件没入仓或有件没登记"
say "  交付件点名 $NDEL/$NDLV（尺=grep -qxF 整行于改动集；数组长度实测，勿写死，坑 648①）"
printf '%s\n' "$CHGLIST" | sed 's/^/    /' | tee -a "$LOG"

# ============================================================================
say "== 1) 数据面三账零动 + 三面 sha 不换 + 面树双尺（全部现取；期望值出处见头部锚）=="
[ -s "$TUN" ] || die "读不到 $TUN（坑 536）⇒ 三账没有被测对象"
TLINES_GOT=$(wc -l < "$TUN")
TSHA_GOT=$(sha12_of "$TUN")
[ "$TLINES_GOT" = "$WANT_TLINES" ] || miss="$miss tunnel.cj 行数实测 $TLINES_GOT ≠ 锚 $WANT_TLINES（尺=wc -l 现取）⇒ 本批主张 src 零字节"
[ "$TSHA_GOT" = "$WANT_TLSHA" ] || miss="$miss tunnel.cj sha256-12 实测 $TSHA_GOT ≠ 锚 $WANT_TLSHA（AGENTS 批 189 收盘锚）⇒ src 动了"
LOCK_GOT=$(grep -rn --include='*.cj' -o '\.lock()' "$REPO/src" | wc -l)   # 与 gate.py lock_total 同尺（树侧复核）
TLOCK_GOT=$(grep -o '\.lock()' "$TUN" | wc -l)
[ "$LOCK_GOT" = "$WANT_LOCK" ] || miss="$miss lock_total 实测 $LOCK_GOT ≠ 锚 $WANT_LOCK（尺=grep -rn --include='*.cj' -o '.lock()' 于 src 现取）"
[ "$TLOCK_GOT" = "$WANT_TLOCK" ] || miss="$miss tunnel.cj .lock() 实测 $TLOCK_GOT ≠ 锚 $WANT_TLOCK"
say "  三账树侧现取（尺=wc -l / sha256sum / grep -rno '.lock()' 于 $REPO/src）：tunnel.cj ${TLINES_GOT}行/$TSHA_GOT lock_total=$LOCK_GOT tunnel.lock=$TLOCK_GOT"
FACTS192=$O/facts.192.ld.json
[ -s "$FACTS192" ] || die "读不到 $FACTS192（step192 用的现采件，坑 536）⇒ lockdial 哨兵读数没有出处，不许记成 0"
[ -s "$O/baseline.json" ] || die "读不到 $O/baseline.json（坑 536）⇒ 哨兵第二路读数断了"
[ "$FACTS192" -nt "$TUN" ] || miss="$miss facts.192.ld.json（$(stat -c %y "$FACTS192" | cut -d. -f1)）不比 $TUNREL（$(stat -c %y "$TUN" | cut -d. -f1)）新 ⇒ 采集件与现树不同批（坑 631），先重采再跑本腿"
LD_GOT=$(python3 - "$FACTS192" "$O/baseline.json" "$WANT_LD" "$LOCK_GOT" 2>"$O/step194.ld.err" <<'PY'
import json, sys
f = json.load(open(sys.argv[1], encoding="utf-8"))
b = json.load(open(sys.argv[2], encoding="utf-8"))
want_ld, want_lock = int(sys.argv[3]), int(sys.argv[4])
for src, d in (("facts", f), ("baseline", b)):
    assert "lockdial_total" in d and "lockdial_sites" in d, "%s 缺 lockdial 键 ⇒ 不是 50 键口径的采集件" % src
assert f["lockdial_total"] == b["lockdial_total"] == want_ld, \
    "lockdial_total 两路实测 facts=%s baseline=%s ≠ 锚 %s" % (f["lockdial_total"], b["lockdial_total"], want_ld)
assert f["lockdial_sites"] == [] and b["lockdial_sites"] == [], \
    "站点账非空 facts=%s baseline=%s ⇒ 批 187 归零的账被改动（新增即红）" % (f["lockdial_sites"], b["lockdial_sites"])
assert f["lock_total"] == b["lock_total"] == want_lock, \
    "lock_total 三向不等 树侧实测=%s facts=%s baseline=%s" % (want_lock, f["lock_total"], b["lock_total"])
print(f["lockdial_total"])
PY
) || { [ -s "$O/step194.ld.err" ] && sed 's/^/    /' "$O/step194.ld.err" | tee -a "$LOG"; die "lockdial/lock_total 两路现取交叉不过（断言原文见上，$O/step194.ld.err）"; }
LD_GOT=${LD_GOT:-NONE}
say "  S_lockdial 现取（尺=facts.192.ld.json×baseline.json 两路 python 交叉）：total=$LD_GOT 站点账空"
FACE_PATHS=(); FACE_GOT=()
for pair in "t_realnest185.cj:$SHA185" "t_matchlock189.cj:$SHA189" "t_snapshot190.cj:$SHA190"; do
  fn=${pair%%:*}; want=${pair##*:}
  fp=$(find "$VFACEROOT" -name "$fn" -not -path '*/.git/*' -not -path '*/target/*' | head -1)
  [ -n "$fp" ] && [ -s "$fp" ] || die "在 $VFACEROOT 下找不到/读不到面件 $fn（坑 536）⇒「sha 不换」这条没有被测对象"
  got=$(sha12_of "$fp")
  [ "$got" = "$want" ] || miss="$miss 面 $fn sha 实测 $got ≠ 锚 $want ⇒ 本批主张面零字节"
  FACE_PATHS+=("$fp"); FACE_GOT+=("$got")
done
say "  三面 sha 现取（尺=sha256sum 前 12 位，find 定位于 $VFACEROOT）：185A=${FACE_GOT[0]} 189A=${FACE_GOT[1]} 190A=${FACE_GOT[2]}（逐面与锚比对见 miss 账）"
# ---- 面树整体零改动（双尺：时间尺 + 指纹盘；口径抄 step193.sh:183-215）----
VROOT_SRC=$VFACEROOT/src
[ -d "$VROOT_SRC" ] || die "面树目录 $VROOT_SRC 不存在（坑 536）⇒「面零增减」没有被测对象"
FT0=$(git -C "$REPO" log -1 --format=%ct "$BASE")   # 尺=起点提交的 commit 时刻（epoch），不是工作区 mtime
[ -n "${FT0:-}" ] || die "从 $REPO 取不到 $BASE 的 commit 时刻（实测 rc=$?）⇒ 时间尺空转（坑 646）"
VFILES=$(find "$VROOT_SRC" -name '*.cj' | wc -l)
VFACE=$(find "$VROOT_SRC" -name 't_*.cj' | wc -l)
VDRIFT=$(find "$VROOT_SRC" -name '*.cj' -newermt "@$FT0" | wc -l)
VLAST=$(find "$VROOT_SRC" -name '*.cj' -printf '%TY-%Tm-%Td_%TH:%TM %p\n' | sort -r | head -1)
[ "$VFILES" -gt 0 ] && [ "$VFACE" -gt 0 ] || miss="$miss 面树件数实测 .cj=$VFILES / t_*.cj=$VFACE（尺=find|wc -l 于 $VROOT_SRC）⇒ 数不出东西说明 find 口径漂了，不是树空了（坑 646）"
[ "$VDRIFT" = 0 ] || miss="$miss 面树在起点提交 $BASE（$(date -d "@$FT0" '+%F %T')）之后有 $VDRIFT 件 .cj 被动过（最新一条 [$VLAST]，尺=find -newermt @epoch）⇒ PLUS=0 的前提塌了"
# 指纹盘：批 190 是「新建固化」（判定行写 cmp=新建固化，对照侧要到本批才有）⇒ 本批是**第一次有真对照**（坑 652 点名）
VFP=$O/faces.pre194.txt
VTMP=$O/faces.step194.now
NOW193=$O/faces.step193.now
PRE193=$O/faces.pre193.txt
: > "$VTMP"
while read -r f; do
  printf '%s  %s\n' "$(sha256sum < "$f" | cut -c1-12)" "$f" >> "$VTMP"
done < <(find "$VROOT_SRC" -name '*.cj' | LC_ALL=C sort)
X193=缺件
if [ -s "$NOW193" ] && [ -s "$PRE193" ]; then
  X193=$(cmp -s "$NOW193" "$PRE193" && echo SAME || echo DIFF)
  [ "$X193" = SAME ] || miss="$miss 批 190 现盘（faces.step193.now）与批 190 起点锚（faces.pre193.txt）不符 ⇒ 上一批的「面零改动」读数作废，本批没有资格建起点盘（坑 652）"
elif [ ! -s "$VFP" ]; then
  die "既无 $VFP 又无批 190 两侧现盘（now=$([ -s "$NOW193" ] && echo 有 || echo 无) pre193=$([ -s "$PRE193" ] && echo 有 || echo 无)）⇒ 面树指纹对照断了（坑 536），不许只靠时间尺记绿"
fi
if [ ! -s "$VFP" ]; then
  [ "$VDRIFT" = 0 ] || die "$VFP 不存在而时间尺已红（$VDRIFT 件漂动）⇒ 没有资格固化本批起点锚（坑 528/646）"
  cp -p "$NOW193" "$VFP"
  VST=新建固化
  # 固化源是**批 190 的现盘**，不是本批现取盘 ⇒ 必须当场比一次：两者不等说明"时间尺说没动、字节却在动"，
  #   直接固化等于把差异写进下批锚（假白名单，坑 528/646 同族）。
  cmp -s "$VTMP" "$VFP" \
    || die "$VFP 由 $NOW193 固化，却与本批现取盘 $VTMP 不等（现取 $(grep -c . "$VTMP") 件 vs 固化 $(grep -c . "$VFP") 件，差异 $(cmp -l "$VTMP" "$VFP" 2>/dev/null | wc -l) 字节，尺=cmp -l）⇒ 时间尺绿而字节漂，先归因再固化"
else
  cmp -s "$VTMP" "$VFP" || miss="$miss 面树指纹与起点锚 $VFP 不符（现取 $(grep -c . "$VTMP") 件 vs 锚 $(grep -c . "$VFP") 件，差异 $(cmp -l "$VTMP" "$VFP" 2>/dev/null | wc -l) 字节，尺=cmp -s）⇒ 三面之外的面动了"
  VST=$(cmp -s "$VTMP" "$VFP" && echo SAME || echo DIFF)
fi
say "  面树账（双尺现取，锚 $VFP $VST；源=批 190 现盘，与批 190 起点锚交叉 cmp=$X193）：.cj $VFILES 件 / 面件 t_*.cj $VFACE 件（尺=find|wc -l）｜起点 $BASE 之后漂动 $VDRIFT 件（尺=find -newermt @$FT0）｜锚 $(grep -c . "$VFP") 件 vs 现取 $(grep -c . "$VTMP") 件｜最新改动 [$VLAST]"

# ============================================================================
say "== 2) 顺序哨兵现盘自洽（消费 $O/order191.log，批 190 已以 root 重跑，判定痕有效）=="
OL=$O/order191.log
TE=$O/order191.teeth.txt
[ -s "$OL" ] || die "缺 $OL 或零字节（坑 536）⇒「锁内拍快照、出锁后发布」退回纯文字主张"
[ -s "$TE" ] || die "缺 $TE 或零字节（坑 536）⇒ 牙串账断了"
# SELFTEST 探针必须**行首锚**（坑 659）：本件 :261 的账行自己写着「[SELFTEST]=无」，宽松串会命中
#   "声明自己没有"的说明行 ⇒ 假红。两路并报数留痕，红分支只由行首锚触发。
nSelfLoose=$(grep -acF '[SELFTEST]' "$OL")
nSelf=$(grep -acE '^\[SELFTEST\]' "$OL")
if [ "$nSelf" != 0 ]; then
  die "order191.log 含行首 [SELFTEST] 标记 $nSelf 行（尺名：grep -cE 行首锚）⇒ 自检轮不得作为入树证据（坑 489），请实跑 order191.sh 再来"
fi
[ "$nSelfLoose" = "$nSelf" ] || say "  注：宽松串 [SELFTEST] 在 order191.log 命中 $nSelfLoose 行而行首锚标记 0 行 ⇒ 命中的是说明行不是标记本体（坑 659），采信行首锚"
PAT_GUARD="^\[GUARD\] 现树 tunnel\.cj sha12=$TSHA_GOT 期望=$WANT_TLSHA 行数=$TLINES_GOT 发布点行级=$WANT_NPUB$"
n1=$(grep -cE "$PAT_GUARD" "$OL")
[ "$n1" = 1 ] || miss="$miss order191.log 的 GUARD 锚整行命中数=$n1 ≠ 1（模式=$PAT_GUARD）⇒ 日志与本批不同树或行形变了（坑 646）"
oline=$(sed -nE 's/^臂数 ([0-9]+) 通过 ([0-9]+) 失败 ([0-9]+)$/\1 \2 \3/p' "$OL" | tail -1)
read -r ON OP OF <<<"$oline"
case "${ON:-x}${OP:-x}${OF:-x}" in ''|*[!0-9]*)
  miss="$miss ORDER191 臂账抽取失败（[$oline]）⇒ 是汇总行形状变了，不是臂数不对（坑 646）"; ON="";; *)
  [ "$ON" = "$OP" ] && [ "$OF" = 0 ] && [ "$ON" -gt 0 ] \
    || miss="$miss ORDER191 臂账 [$oline] 不自洽（须 通过=臂数、失败=0、臂数>0）";;
esac
NDRV=$(awk '/^ARMS=\(/{f=1} f{print} f && /\)$/{f=0}' "$G/order191.sh" | grep -oE '"[A-Z][A-Za-z0-9_]*:' | wc -l)
[ "$NDRV" -gt 0 ] || miss="$miss 从 $G/order191.sh 数不出 ARMS 臂数（驱动形状变了，抽取式失效，坑 646）"
[ -z "${ON:-}" ] || [ "$ON" = "$NDRV" ] || miss="$miss ORDER191 臂账 $ON ≠ 驱动实测臂数 $NDRV ⇒ 尺子改过没重跑（坑 499）"
n3=$(grep -cE '^ORDER191: OK ' "$OL")
[ "$n3" = 1 ] || miss="$miss order191.log 判定行 ORDER191: OK 命中数=$n3 ≠ 1 ⇒ 顺序臂未闭合或判定痕被截（坑 489/561）"
[ "$OL" -nt "$G/order191.sh" ] || miss="$miss order191.log 不比台架 order191.sh 新 ⇒ 驱动改过没重跑（坑 499）"
[ "$OL" -nt "$G/order191.py" ] || miss="$miss order191.log 不比 order191.py 新 ⇒ 尺子改过没重跑（坑 499）"
TE_SHA=$(sha12_of "$TE"); TEN=$(grep -c . "$TE")
[ "$TE_SHA" = "$TEETH_SHA_WANT" ] || miss="$miss 牙串现盘 sha $TE_SHA ≠ 锚 $TEETH_SHA_WANT（AGENTS 批 189 收盘）⇒ 牙串被改（硬约束：既有牙串不许改）"
[ "$TEN" = "$TEETH_N_WANT" ] || miss="$miss 牙串条数实测 $TEN ≠ 锚 $TEETH_N_WANT（尺=grep -c .）"
TEH=$REC/order191.teeth.188.txt
if [ -s "$TEH" ]; then
  FROZEN_N=$(grep -c . "$TEH"); APPEND_N=$((TEN - FROZEN_N))
  [ "$APPEND_N" = 3 ] || miss="$miss 牙串 $TEN 条 − 冻结锚 $FROZEN_N 条 = $APPEND_N ≠ 3（step192 C7 的 +3 追加账）"
else
  APPEND_N=NONE
  say "  !! 冻结锚 $TEH 不在盘（records 侧）⇒ 追加数交叉降级为只核锚值 $TEETH_N_WANT（不进 miss）"
fi
say "  order191 现盘账（尺=sed 整行锚定 + 驱动 ARMS 实测 + sha256/grep -c .）：臂账 ${ON:-?}/${OP:-?}/${OF:-?}=驱动实测 $NDRV、GUARD 锚命中 $n1、判定行命中 $n3、牙串 $TEN 条（冻结差 $APPEND_N）sha=$TE_SHA、[SELFTEST]=无"

# ============================================================================
say "== 3) 取证四件 台架↔仓内同字节（cmp -s；件数由数组实测长度）=="
PAIRS=( "$G/edges71.py|$GG/edges71.py|gate/edges71.py"
        "$G/scen71.py|$GG/scen71.py|gate/scen71.py"
        "$G/mv71.py|$GG/mv71.py|gate/mv71.py"
        "$G/move_tag194.py|$GG/move_tag194.py|gate/move_tag194.py" )
NPAIR=${#PAIRS[@]}
NOK=0
for pr in "${PAIRS[@]}"; do
  IFS='|' read -r bp rp nm <<<"$pr"
  [ -s "$bp" ] || { miss="$miss 缺台架件 $bp（坑 536）"; continue; }
  [ -s "$rp" ] || { miss="$miss 缺仓内件 $rp（坑 536）⇒ 本批交付没入仓"; continue; }
  bs=$(sha12_of "$bp"); rs=$(sha12_of "$rp")
  if cmp -s "$bp" "$rp"; then NOK=$((NOK + 1)); else
    miss="$miss $nm 台架($bs)≠仓内($rs)（尺=cmp -s，sha256-12 双侧现取）⇒ 跑的不是入仓件（坑 542）"
  fi
  say "  [$nm] 台架 sha12=$bs 仓内 sha12=$rs cmp=$(cmp "$bp" "$rp" >/dev/null 2>&1 && echo SAME || echo DIFF)"
done
say "  同字节对数（尺=cmp -s 实测）$NOK/$NPAIR（数组长度实测，勿写死，坑 648①）"
[ "$NOK" = "$NPAIR" ] || miss="$miss 台架↔仓内 $NOK/$NPAIR 同字节 ⇒ §3 未闭合"
# nc194.sh 只在仓内（本批在仓内起稿）⇒ 没有台架对照侧，改钉「在盘 + 语法过 + 臂表可读」三件
[ -s "$GG/nc194.sh" ] || die "缺仓内件 $GG/nc194.sh（坑 536）⇒ §4 的判定痕没有出处尺"
bash -n "$GG/nc194.sh" || miss="$miss nc194.sh 语法不过（尺=bash -n）⇒ 本批交付件是坏的"
NC_ARMS_DRV=$(sed -n 's/^ARMS="\(.*\)"/\1/p' "$GG/nc194.sh" | tr ' ' '\n' | grep -c .)
[ "$NC_ARMS_DRV" -gt 0 ] || miss="$miss 从 nc194.sh 抽不出 ARMS 臂表（抽取式与实印不同源，坑 646）"
say "  nc194.sh 单侧账（尺=sha256-12 现取 $(sha12_of "$GG/nc194.sh")/$(wc -l < "$GG/nc194.sh") 行 + bash -n + 臂表实测 $NC_ARMS_DRV 条）：无台架对照侧（本批在仓内起稿），故只钉在盘/语法/臂表三件"

# ============================================================================
say "== 4) nc194 六臂判定串只读现盘（不重跑；先验落点串 = 本轮 $O，坑 656）=="
NL=$O/nc194.log
[ -s "$NL" ] || die "缺现盘证据件 $NL 或零字节（坑 536）⇒ 六臂有牙腿没有痕，本批取证主张退回纯文字"
L0LINE=$(sed -nE 's/^\[NC194\] 落点 O=([^ ]+) .*/\1/p' "$NL" | head -1)
[ -n "$L0LINE" ] || die "nc194.log 抽不出落点行（首行形变了，坑 646）⇒ 无法证明这份痕属于本轮台架"
case "$L0LINE" in
  # 落点判据是**等值**而不是前缀：nc194 的产物全由 `$G/out` 派生，落点行印的就是 $O 本身；
  #   写成 "$O"/* 会把"等值"这一档漏掉（本件首轮实测：两侧同串仍走 die 分支）。
  "$O") : ;;
  *) die "nc194.log 的落点是 [$L0LINE] 而本轮 \$O 是 [$O]（尺名：sed 整行锚定 + 等值 case）⇒ 这是别处（多半是沙箱 G=/tmp/nc194s）的痕，不得作为正式证据（坑 656）";;
esac
grep -qaF 'NC194: SKIP' "$NL" && die "nc194.log 记的是 SKIP 分支（仓内 map 已含 tag 行 ⇒ 改前/改后对照作废）⇒ 本腿不能把 SKIP 当绿引用（工单 §9 第 8 条）"
nOK=$(grep -cE '^\[NC194\] NC194: OK' "$NL")   # 锚带 say 前缀（实印形，坑 653；旧写法 ^NC194: OK 在现盘上恒 0＝该闸空转）
[ "$nOK" = 1 ] || miss="$miss nc194.log 判定行 OK 命中 $nOK ≠ 1（尺=grep -cE 行首锚）⇒ 判定痕被截或被复跑污染（坑 561/648②）"
NARMTRACE=$(grep -cE '^\[NC194\] A_[a-z]+ ⇒' "$NL")
[ "$NARMTRACE" = "$NC_ARMS_DRV" ] || miss="$miss nc194 臂痕实测 $NARMTRACE ≠ 驱动 ARMS $NC_ARMS_DRV（尺=grep -cE 行首锚 × sed 抽臂表）⇒ 六臂没跑齐或臂表改过没重跑"
VNC=$(sed -nE 's/^\[NC194\] NC194: OK 臂数 ([0-9]+)（.*/\1/p' "$NL" | head -1)
case "${VNC:-x}" in ''|*[!0-9]*) miss="$miss nc194 判定行臂数抽取失败（[$VNC]）⇒ 汇总行形状变了（坑 646）";; *)
  [ "$VNC" = "$NC_ARMS_DRV" ] || miss="$miss nc194 判定行臂数 $VNC ≠ 驱动实测 $NC_ARMS_DRV ⇒ 尺子改过没重跑（坑 499）";;
esac
# 判定行三组数（越界两读、R2 两增量）整行锚定现取，并与工单 §4/§5 的锚交叉
# 口径（坑 664，本轮实测）：本件 :26 是 `export LC_ALL=C`，而 **C locale 下正则的字符类按字节取补**——
#   旧写法 `（[^｜]*｜` 把与 `｜` 共享首字节 0xEF 的全角（`（`/`）`/…）一并排除 ⇒ 抽取静默不中（首轮 rc=1 的死因）。
#   新规矩：**字符类里只放 ASCII**；跨全角段改用 `.*`，另用「该段在本行只出现一次」的结构闸保住单值性（坑 648②）。
NSEG194=$(grep -aoF '｜三把尺同值：越界 ' "$NL" | wc -l)
[ "$NSEG194" = 1 ] || die "nc194.log 里『｜三把尺同值：越界』段实测 $NSEG194 次 ≠ 1（尺=grep -aoF 出现次数 | wc -l，不是 grep -c 行次 ⇒ 同行重复也能抓）⇒ 判定行有重复段，抽取无法单值（坑 648②）"
QV=$(sed -nE 's/^\[NC194\] NC194: OK 臂数 [0-9]+（.*｜三把尺同值：越界 ([0-9]+)→([0-9]+) 条 \/ ([0-9]+)→([0-9]+) 行、R2 contract \+([0-9]+) 对\/\+([0-9]+) 边｜.*$/\1 \2 \3 \4 \5 \6/p' "$NL" | head -1)
read -r Q0 Q1 QL0 QL1 QDP QDW <<<"$QV"
[ "$QV" ] || die "nc194 判定行的三把尺段抽取失败（尺=sed 整行锚定；不中 ⇒ 文案形变了，坑 646/648②）"
[ "$Q0" = "$BV0" ] && [ "$Q1" = "$BV1" ] || miss="$miss 越界条数现取 $Q0→$Q1 ≠ 工单锚 $BV0→$BV1（尺=判定行整行锚定 sed）"
[ "$QL0" = "$LI0" ] && [ "$QL1" = "$LI1" ] || miss="$miss 越界行数现取 $QL0→$QL1 ≠ 工单锚 $LI0→$LI1"
[ "$QDP" = "$R2P" ] && [ "$QDW" = "$R2W" ] || miss="$miss R2 contract 增量现取 +$QDP 对/+$QDW 边 ≠ 工单锚 +$R2P/+$R2W ⇒ §8 裁决票的数字作废"
[ "$Q1" -lt "$Q0" ] || miss="$miss 判定行自己说越界没降（$Q0→$Q1）却记 OK ⇒ 假话（坑 662）"
# A_mapteeth 那条臂的串必须点名两层兜底（否则它退回成"map 行是文书"的旧误读）
grep -qE '^\[NC194\] A_mapteeth ⇒ .*红落点守恒 .*unmapped .*坑 663' "$NL" \
  || miss="$miss nc194.log 的 A_mapteeth 串不含「红落点守恒」与「坑 663」两段（尺=grep -E 行首锚）⇒ 本批新认账没进判定痕"
[ "$NL" -nt "$GG/nc194.sh" ] || miss="$miss nc194.log 不比仓内 nc194.sh 新 ⇒ 尺子改过没重跑（坑 499）"
# 尺子新鲜度：先断言件**在盘**再比 mtime——`[ a -nt b ]` 在 b 不存在时为真，
#   缺件会让这条静默恒绿（假白名单，坑 638）。件集由数组实测，与 nc194 实际调用的尺同源。
NRBAD=0
for r in edges71.py scen71.py mv71.py bound.py gate.py move_tag194.py; do
  if [ ! -s "$GG/$r" ]; then say "  FATAL 尺子件 $GG/$r 缺/零字节（坑 536）⇒ 新鲜度判据没有对象"; NRBAD=$((NRBAD + 1)); continue; fi
  [ "$NL" -nt "$GG/$r" ] || { say "  FATAL nc194.log 不比尺子件 $r 新 ⇒ 那把尺改过没重跑（坑 499）"; NRBAD=$((NRBAD + 1)); }
done
[ "$NRBAD" = 0 ] || miss="$miss 尺子新鲜度腿失败 $NRBAD 项（尺名：上面循环实测计数）"
say "  nc194 现盘账（命中数与数值全现取）：落点=$L0LINE OK=$nOK 臂痕=$NARMTRACE 判定行臂数=$VNC 越界 $Q0→$Q1 条 / $QL0→$QL1 行 R2 +$QDP 对/+$QDW 边"

# ============================================================================
if [ -n "$miss" ]; then
  say "STEP194 ABORT：前置未就绪 ⇒$miss"
  say "  未执行全量套跑，不得记绿（坑 499/649）"
  exit 1
fi
say "  前置点名通过（改动集 $NCHG 件零 src/verify｜交付件 $NDEL/$NDLV 点名齐｜三账 ${LOCK_GOT}/${TLOCK_GOT}/${LD_GOT} 零动｜三面 sha 不换｜面树 $VFILES 件起点后漂动 $VDRIFT 件、指纹盘 $VST 且批 190 两侧交叉 cmp=$X193｜order191 ${ON:-?} 臂自洽且=驱动 $NDRV｜牙串 $TEN 条 sha=$TE_SHA｜$NPAIR 对同字节 + nc194 单侧三件｜§4 串全命中）"
run "test -w $O" || die "$O zen 侧不可写（坑 541）⇒ §5 套跑会 Permission denied"

# ---- WANT_FULL 基数现取（对照件 = 批 190 收盘的 g0 读数，坑 528 只建不改）----
say "== 前置b) 全量基数现取（尺=整行锚定 sed 于 g0 对照件）=="
G0P=$O/g0.log.pre194
if [ ! -s "$G0P" ]; then
  [ -s "$O/g0.log" ] || die "既无 $G0P 又无 $O/g0.log ⇒ 面零增减的对照断了（坑 536），不许凭空记基数"
  FR0=$(grep -cE '^round[0-9]+ rc=0 exc=0 pass=[0-9]+ fail=0 [0-9]{2}:[0-9]{2}:[0-9]{2}$' "$O/g0.log")
  [ "$FR0" = 3 ] || die "现盘 g0.log 合格实印行 $FR0 ≠ 3（整行锚定）⇒ 对照侧不是三轮全绿，本腿拒绝采信"
  [ "$O/g0.log" -nt "$O/g0.log.pre193" ] || die "现盘 g0.log 不比批 190 起点锚 g0.log.pre193 新 ⇒ 它是批 189 的旧读数，不能当批 190 的收盘痕建盘（坑 652）"
  cp -p "$O/g0.log" "$G0P"; say "  固化起点 $O/g0.log -> $G0P（坑 528 只建不改）"
fi
FR=$(grep -cE '^round[0-9]+ rc=0 exc=0 pass=[0-9]+ fail=0 [0-9]{2}:[0-9]{2}:[0-9]{2}$' "$G0P")
[ "$FR" = 3 ] || die "$(basename "$G0P") 合格实印行 $FR ≠ 3（整行锚定）⇒ 对照侧不是三轮全绿"
FULL_BASE=$(sed -nE 's/^round1 rc=0 exc=0 pass=([0-9]+) fail=0 .*$/\1/p' "$G0P" | head -1)
case "${FULL_BASE:-x}" in ''|*[!0-9]*) die "从 $(basename "$G0P") 抽不出 round1 pass 数（抽取式与实印不同源，坑 646）";; esac
[ "$(sed -nE 's/^round[0-9]+ rc=0 exc=0 pass=([0-9]+) fail=0 .*$/\1/p' "$G0P" | sort -u | wc -l)" = 1 ] \
  || die "$(basename "$G0P") 三轮 pass 数不唯一 ⇒ 对照侧本身不自洽"
WANT_FULL=$((FULL_BASE + PLUS))
[ "$WANT_FULL" = "$EXPECT_FULL" ] || say "  WARN 现取基数 $FULL_BASE + 净增 $PLUS = $WANT_FULL ≠ 期望常量 $EXPECT_FULL（AGENTS 批 188 基线）⇒ 判定仍用现取值，先核对照件"
say "  全量基数现取（出处 $G0P，尺=整行锚定 sed round1）：round1..3 pass=$FULL_BASE，净增 $PLUS（批 191 面零增减）⇒ WANT_FULL=$WANT_FULL"

# ============================================================================
say "== 5) 全量三轮（run_gate.sh g0 内部经 runuser 切 zen 跑测，坑 468/475；期望 pass=$WANT_FULL/轮）=="
if [ -f "$O/g0.log" ] && ! cmp -s "$O/g0.log" "$G0P"; then
  tgt="$O/g0.log.194pre"; [ -e "$tgt" ] && tgt="$O/g0.log.194pre.$(date +%H%M%S)"
  mv "$O/g0.log" "$tgt"; say "  摘走开工前读数 -> $(basename "$tgt")（不覆盖锚，坑 528）"
fi
bash "$G/run_gate.sh" g0 2>&1 | tee -a "$LOG" | tail -8; rc0=${PIPESTATUS[0]}
[ "$rc0" = 0 ] || die "run_gate.sh g0 退出码 $rc0 ⇒ 不许拿旧读数判绿（坑 499）"
[ -s "$O/g0.log" ] || die "g0 退出码 0 但 $O/g0.log 缺失/零字节（坑 536）"
bad=$(grep -cE "^round[0-9]+ rc=0 exc=0 pass=$WANT_FULL fail=0 [0-9]{2}:[0-9]{2}:[0-9]{2}$" "$O/g0.log")
PASSGOT=$(sed -nE 's/^round[0-9]+ rc=0 exc=0 pass=([0-9]+) fail=0 .*$/\1/p' "$O/g0.log" | head -1)
UNIQP=$(sed -nE 's/^round[0-9]+ rc=0 exc=0 pass=([0-9]+) fail=0 .*$/\1/p' "$O/g0.log" | sort -u | wc -l)
[ "$bad" = 3 ] || miss="$miss 全量合格轮 $bad/3 ≠ 3（整行锚定，pass 期望 $WANT_FULL 现取）"
[ "${PASSGOT:-x}" = "$WANT_FULL" ] || miss="$miss 全量实印 pass=${PASSGOT:-取不到} ≠ 现取期望 $WANT_FULL（基数 $FULL_BASE + 净增 $PLUS）"
[ "$UNIQP" = 1 ] || miss="$miss 本轮 g0 三轮 pass 数不唯一（$UNIQP 个值）⇒ 面数自己在漂（坑 648②）"
say "  全量三轮账（尺=整行锚定 sed/grep -cE 于 $O/g0.log 现取）：合格 $bad/3，实印 pass=${PASSGOT:-?}/轮，唯一值 $UNIQP 个"
chown zen:zen "$O/step194"*.log "$O/step194.rid" "$O/g0.log" "$O/g0_r"*.log "$O/g0.log.pre194" "$O/g0.log.194pre"* "$O/faces.pre194.txt" "$O/faces.step194.now" 2>/dev/null

# ============================================================================
say "== 6) 单面冒烟三轮（VERIFY_ONLY=190A；本批面未动 ⇒ 此腿只证「现树跑测仍绿」）=="
FACE190=${FACE_PATHS[2]}
N190CHK=$(grep -c 'check("190 ' "$FACE190")   # 恒等式右端现取（尺=grep -c）
[ "$N190CHK" = "$WANT190" ] || miss="$miss 190A 判据数现取 $N190CHK ≠ 锚 $WANT190 ⇒ §1 的 sha 没漂但计数尺漂了（坑 655 三把尺）"
for r in 1 2 3; do
  out=$(run "cd $VFACEROOT && VERIFY_ONLY=190A timeout 300 ./target/release/bin/main 2>&1")
  pl=$(grep -E '^pass=' <<<"$out" | tail -1)
  rs=$(grep -E '^RESULT' <<<"$out" | tail -1)
  p1=$(sed -nE 's/^pass=([0-9]+) fail=([0-9]+)$/\1/p' <<<"$pl"); f1=$(sed -nE 's/^pass=([0-9]+) fail=([0-9]+)$/\2/p' <<<"$pl")
  case "${p1:-x}${f1:-x}" in ''|*[!0-9]*) miss="$miss 冒烟第 $r 轮 pass/fail 抽取失败（[$pl]）⇒ 跑测输出形变了（坑 646）"; continue;; esac
  say "  smoke$r（尺=VERIFY_ONLY=190A 现跑实印）$pl $rs 恒等式 pass+fail=$((p1 + f1)) 判据数 $N190CHK"
  { [ "$f1" = 0 ] && [ "$((p1 + f1))" = "$N190CHK" ] && grep -q 'PASS' <<<"$rs"; } \
    || miss="$miss 190A 冒烟第 $r 轮不是 fail=0 且 pass+fail==$N190CHK（实得 [$pl] [$rs]）"
done

# ============================================================================
[ -z "$miss" ] || { say "STEP194: NEEDS-LOOK rid=$RID 后置未闭合 ⇒$miss"; exit 1; }
# ---- 判定行：先冻结常量串，再打印前反抽自证（坑 662）----
IDENT="改动集现取 $NCHG 件（src/verify 零改）｜交付件点名 $NDEL/$NDLV"
JLINE="STEP194: OK $IDENT｜三账 $LOCK_GOT/$TLOCK_GOT/$LD_GOT 零动｜三面 sha 不换 ${FACE_GOT[0]}/${FACE_GOT[1]}/${FACE_GOT[2]}｜面树 $VFILES 件（尺=find *.cj|wc -l）起点后漂动 $VDRIFT 件、指纹盘锚 $(grep -c . "$VFP") 件 cmp=$VST、批 190 两侧交叉 cmp=$X193｜order191 ${ON} 臂 ${ON}/${OP}/${OF} 牙串 ${TEN} 条 $TE_SHA｜取证件同字节 $NOK/$NPAIR + nc194 臂 $NARMTRACE/$NC_ARMS_DRV｜nc194 越界 $Q0→$Q1 条/$QL0→$QL1 行 R2 +$QDP 对/+$QDW 边｜全量三轮 pass=$PASSGOT/轮 fail=0（基数现取 $FULL_BASE+净增 $PLUS）"
# ---- 判定行打印**前**的反抽自证（坑 662）----
# GNU sed 的替换侧只认 \\1..\\9，写 \\10 会被读成"组 1 + 字面 0"（本件合成判定行实测：把 134 抽成 110
#   而锚定仍"命中"）⇒ 一条 sed 抽 30 个数是**假尺**。改成逐段抽取：每段一条带唯一字面锚的 sed，
#   组数 ≤9，抽完即 chknum/chkhex 单值断言，再与现取值逐条对。段数先做结构闸（IDENT 自带一个 ｜ ⇒ 9 段）。
NSEG=$(awk -F'｜' '{print NF}' <<<"$JLINE")
[ "$NSEG" = 9 ] || die "判定行段数实测 $NSEG ≠ 9（尺名：awk -F'｜' NF）⇒ 有段被并入或漏印，逐段抽取会错位（坑 648②）"
read -r A1 A2 A3 <<<"$(sed -nE 's/^STEP194: OK 改动集现取 ([0-9]+) 件（src\/verify 零改）｜交付件点名 ([0-9]+)\/([0-9]+)｜.*/\1 \2 \3/p' <<<"$JLINE" | tail -1)"
read -r B1 B2 B3 <<<"$(sed -nE 's/^.*｜三账 ([0-9]+)\/([0-9]+)\/([0-9A-Za-z]+) 零动｜.*/\1 \2 \3/p' <<<"$JLINE" | tail -1)"
read -r Cc1 Cc2 Cc3 <<<"$(sed -nE 's/^.*｜三面 sha 不换 ([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})｜.*/\1 \2 \3/p' <<<"$JLINE" | tail -1)"
read -r D1 D2 D3 D4 D5 <<<"$(sed -nE 's/^.*｜面树 ([0-9]+) 件（尺=find \*\.cj\|wc -l）起点后漂动 ([0-9]+) 件、指纹盘锚 ([0-9]+) 件 cmp=(SAME|新建固化)、批 190 两侧交叉 cmp=(SAME|DIFF)｜.*/\1 \2 \3 \4 \5/p' <<<"$JLINE" | tail -1)"
read -r E1 E2 E3 E4 E5 E6 <<<"$(sed -nE 's/^.*｜order191 ([0-9]+) 臂 ([0-9]+)\/([0-9]+)\/([0-9]+) 牙串 ([0-9]+) 条 ([0-9a-f]{12})｜.*/\1 \2 \3 \4 \5 \6/p' <<<"$JLINE" | tail -1)"
read -r F1 F2 F3 F4 <<<"$(sed -nE 's/^.*｜取证件同字节 ([0-9]+)\/([0-9]+) \+ nc194 臂 ([0-9]+)\/([0-9]+)｜.*/\1 \2 \3 \4/p' <<<"$JLINE" | tail -1)"
read -r G1 G2 G3 G4 G5 G6 <<<"$(sed -nE 's/^.*｜nc194 越界 ([0-9]+)→([0-9]+) 条\/([0-9]+)→([0-9]+) 行 R2 \+([0-9]+) 对\/\+([0-9]+) 边｜.*/\1 \2 \3 \4 \5 \6/p' <<<"$JLINE" | tail -1)"
read -r H1 H2 H3 <<<"$(sed -nE 's/^.*｜全量三轮 pass=([0-9]+)\/轮 fail=0（基数现取 ([0-9]+)\+净增 ([0-9]+)）$/\1 \2 \3/p' <<<"$JLINE" | tail -1)"
for v in A1 A2 A3 B1 B2 D1 D2 D3 E1 E2 E3 E4 E5 F1 F2 F3 F4 G1 G2 G3 G4 G5 G6 H1 H2 H3; do chknum "$v" "${!v}"; done
for v in B3; do chknum "$v" "${!v}"; done
for v in Cc1 Cc2 Cc3 E6; do chkhex "$v" "${!v}"; done
for v in D4 D5; do [ -n "${!v}" ] || die "抽取值 $v 为空 ⇒ 状态词没锚上（坑 646）"; done
{ [ "$A1" = "$NCHG" ] && [ "$A2" = "$NDEL" ] && [ "$A3" = "$NDLV" ] \
  && [ "$B1" = "$LOCK_GOT" ] && [ "$B2" = "$TLOCK_GOT" ] && [ "$B3" = "$LD_GOT" ] \
  && [ "$Cc1" = "${FACE_GOT[0]}" ] && [ "$Cc2" = "${FACE_GOT[1]}" ] && [ "$Cc3" = "${FACE_GOT[2]}" ] \
  && [ "$D1" = "$VFILES" ] && [ "$D2" = "$VDRIFT" ] && [ "$D3" = "$(grep -c . "$VFP")" ] \
  && [ "$D4" = "$VST" ] && [ "$D5" = "$X193" ] \
  && [ "$E1" = "$ON" ] && [ "$E2" = "$ON" ] && [ "$E3" = "$OP" ] && [ "$E4" = "$OF" ] \
  && [ "$E5" = "$TEN" ] && [ "$E6" = "$TE_SHA" ] \
  && [ "$F1" = "$NOK" ] && [ "$F2" = "$NPAIR" ] && [ "$F3" = "$NARMTRACE" ] && [ "$F4" = "$NC_ARMS_DRV" ] \
  && [ "$G1" = "$Q0" ] && [ "$G2" = "$Q1" ] && [ "$G3" = "$QL0" ] && [ "$G4" = "$QL1" ] \
  && [ "$G5" = "$QDP" ] && [ "$G6" = "$QDW" ] \
  && [ "$H1" = "$PASSGOT" ] && [ "$H2" = "$FULL_BASE" ] && [ "$H3" = "$PLUS" ]; } \
  || die "判定行反抽值与现取值不等：抽[$A1 $A2 $A3|$B1 $B2 $B3|$Cc1 $Cc2 $Cc3|$D1 $D2 $D3 $D4 $D5|$E1 $E2 $E3 $E4 $E5 $E6|$F1 $F2 $F3 $F4|$G1 $G2 $G3 $G4 $G5 $G6|$H1 $H2 $H3] / 现[$NCHG $NDEL $NDLV|$LOCK_GOT $TLOCK_GOT $LD_GOT|${FACE_GOT[*]}|$VFILES $VDRIFT $(grep -c . "$VFP") $VST $X193|$ON $ON $OP $OF $TEN $TE_SHA|$NOK $NPAIR $NARMTRACE $NC_ARMS_DRV|$Q0 $Q1 $QL0 $QL1 $QDP $QDW|$PASSGOT $FULL_BASE $PLUS]（坑 662）"
# 四条"判定行自己有没有说谎"闸：段内算术不变量 + 方向性主张 + 恒等式
#   注：旧写法 [ "$E2" = "$E1" ] 是**恒真闸**（模板 `${ON} 臂 ${ON}/${OP}/${OF}` 两处都插 $ON，
#   抽出来必然同值）——恒真的闸不算闸（坑 662），改成真不变量：通过 + 失败 == 臂数。
[ "$((E3 + E4))" = "$E2" ] || die "判定行 order191 段自相矛盾：通过 $E3 + 失败 $E4 ≠ 臂数 $E2 ⇒ 臂没跑齐却记 OK（坑 662）"
[ "$F4" = "$F3" ] || die "判定行自己说 nc194 臂痕 $F3 ≠ 驱动 $F4 却记 OK ⇒ 假话（坑 662）"
[ "$G2" -lt "$G1" ] || die "判定行越界没降（$G1→$G2）却记 OK ⇒ 假话（坑 662）"
[ "$((H2 + H3))" = "$H1" ] || die "判定行全量恒等式断：基数 $H2 + 净增 $H3 ≠ pass $H1（尺名：逐段抽取）⇒ 判定行自相矛盾（坑 662）"
[ "$H1" = "$EXPECT_FULL" ] || say "  注：判定行 pass=$H1 ≠ 期望常量 $EXPECT_FULL ⇒ 采信逐段反抽值，先核对照件（坑 651）"
say "$JLINE"
grep -q '^STEP194: ' "$LOG" || { echo "FATAL 判定行没落盘（坑 179③：tee 异步刷盘可致消费端读到半截）LOG=$LOG"; exit 1; }
DONE=1
echo done
