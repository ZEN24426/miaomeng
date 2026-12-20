#!/bin/bash
# 批 192 入树链（脚本号 = 批号 + 3 ⇒ 195）：**重链**（src 改 1 件 + verify 新面 1 张 + 台架 2 件）。
#
# ── 分型理由（为什么是重链而不是批 191 的取证轻链）──
# 本批动 `src/hub/route/proxies.cj`（挂账 #68 修复，numstat 净额现取）并在面树**新增** 195A（20 条）
# ⇒ 三件"轻链不需要、重链必须"的账同时变了：
#   ① `lines` 必漂 ⇒ 只能用带 numstat 出处的**归因放行**，"零并账"那把尺换批不复用（坑 637）；
#   ② 面树时间尺与指纹盘的漂动件**不再是 0**（本批 = main.cj 注册 + t_delay195.cj 新增）⇒ 判据改成
#      "漂动件集逐条在归因清单内"，而不是"漂动数=0"（照抄批 191 会把合法批次判成 ABORT）；
#   ③ 工件必须重建（坑 649 的顺序耦合在 art195 侧处理，本腿只钉"起点工件未换"）。
#
# ── 保留的纪律闸 ──
#   root 守卫先于一切副作用（坑 179③/529）、落点自证（坑 656）、flock + busy 互斥（坑 435/454/563）、
#   [SELFTEST] 行首锚拒采信（坑 489/659）、判定行逐行 tee + 落盘验（坑 561/580）、
#   三账/三面/面树双尺、order191 九臂现盘自洽 + 牙串、全量三轮基数现取、单面冒烟恒等式、
#   归档不覆盖（坑 528）、判定行「先冻结再逐段反抽」（坑 662/669：一条 sed 最多 9 组）。
#
# ── 本批新立的两条闸（写它的理由）──
#   A. §1c facts 重采后**逐键比对基线**：允许漂的键集合由尺子实测，且 `lines` 的漂量必须恰等于
#      `git diff --numstat` 的净额（不是"看起来差不多"）；多漂一键即 FATAL（坑 637/661）。
#   B. §4 消费 teeth195a.log 时钉「还原后 sha 与**现盘**等值」：只核日志自己印的两个 sha 相等，
#      是恒真的（同一变量印两次）；必须拿日志串去撞本腿现算的 sha12（坑 668：反抽两侧同刻同源＝恒真）。
#
# 纪律（全程有效）：sha12 = sha256sum | cut -c1-12（坑 655）；判定行计数一律现取插值（坑 648①）；
#   整行锚定捕获组 + 单值断言（坑 648②/654）；零字节/缺件即 FATAL 并说明读不到，不许记成 0（坑 536）；
#   前置不齐不许空跑全量记绿（坑 499/649）；多流比较一律 <(...)，禁双 here-string（坑 660）；
#   C locale 下正则字符类只放 ASCII（坑 664）；源码里不留字面反引号（坑 619）。
set -u
export LC_ALL=C

# ---- 守卫①：root（本腿自带 runuser，先于一切副作用，坑 179/529）----
[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }

# ---- 守卫②：落点自证（坑 656）----
G=${G:-/home/zen/cjtmp/gate}
O=$G/out
LOG=$O/step195.log
EXPECT=${STEP195_EXPECT:-/home/zen/cjtmp}
case "$O" in
  "$EXPECT"/*) : ;;
  *) echo "FATAL 落点越界（坑 656）O=$O 不在前缀 $EXPECT 内；沙箱跑请同行前缀赋值 G=… 或 STEP195_EXPECT=…"; exit 1 ;;
esac
# ---- 守卫③：并发互斥（flock + busy 双闸，坑 435）----
exec 9>/tmp/step195.lock
flock -n 9 || { echo "FATAL 已有另一条 step195 持锁 ⇒ 坑 435 不许并发"; exit 1; }
mkdir -p "$O"
: > "$LOG"
say(){ printf '%s\n' "$*" | tee -a "$LOG"; }
die(){ say "FATAL $*"; exit 1; }
chknum(){ local nm=$1 v=$2
  [ -n "$v" ] || { die "抽取值 $nm 为空 ⇒ 上游实印形状变了（坑 646）"; }
  [ "$(printf '%s\n' "$v" | grep -c .)" = 1 ] || { die "抽取值 $nm=[$v] 多行 ⇒ 抽取没整行锚定（坑 648②）"; }
  case "$v" in ''|*[!0-9]*) die "抽取值 $nm=[$v] 非纯数字 ⇒ 抽取式带出了别列（坑 646）";; esac
}
chkhex(){ local nm=$1 v=$2
  [ "${#v}" = 12 ] || { die "抽取值 $nm=[$v] 非 12hex（尺名：字符串长度）⇒ 抽取错位（坑 646）"; }
  case "$v" in *[!0-9a-f]*) die "抽取值 $nm=[$v] 含非 16 进制字符（坑 646）";; esac
}
sha12_of(){ [ -s "$1" ] && sha256sum "$1" | cut -c1-12 || echo MISSING; }

RID="r$(date +%Y%m%d%H%M%S)-$$"
echo "$RID" > "$O/step195.rid"
DONE=0
trap 'rc=$?; [ "$DONE" = 1 ] || echo "STEP195: NEEDS-LOOK rid=$RID (异常退出 rc=$rc @$(date +%T)，判定行由 trap 兜底，坑 561/580)"' EXIT

REPO=${REPO:-/home/zen/MiaoMeng/miaomeng}
GG=$REPO/tools/refactor-gate/gate
REC=$REPO/tools/refactor-gate/records
GST=$REPO/tools/refactor-gate/stage
VFACEROOT=${VFACEROOT:-/home/zen/MiaoMeng/verify}
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

# ---- 期望锚（出处逐条注明；判定行只插值实测值，坑 648①）----
BASE=${STEP195_BASE:-178f329}              # 批 191 收盘提交 = 本批改动起点（AGENTS 批 191 收盘锚）
TUN=$REPO/src/tunnel/tunnel.cj
WANT_TLSHA=${WANT_TLSHA:-581983240380}     # tunnel.cj sha256-12（批 189 起未漂）
WANT_TLINES=${WANT_TLINES:-1337}
WANT_NPUB=${WANT_NPUB:-6}
WANT_LOCK=${WANT_LOCK:-730}
WANT_TLOCK=${WANT_TLOCK:-25}
WANT_LD=${WANT_LD:-0}                       # S_lockdial 基线 0（批 187 起）⇒ 新增即红
SHA185=${SHA185:-aff532c3dbb6}
SHA189=${SHA189:-59634405ec69}
SHA190=${SHA190:-756aa1daa8a8}
FACE195=$VFACEROOT/src/t_delay195.cj        # 新面（本批唯一新面件）
MAIN195=$VFACEROOT/src/main.cj              # 注册位
SHA195_WANT=${SHA195_WANT:-63851cb005cf}    # 195A sha256-12（本批 00:0x 现取；改面必换）
WANT195=${WANT195:-20}                      # 195A 执行态判据数（§1d 与面文件实计撞一次）
WANT_COVVEC=${WANT_COVVEC:-netip.Addr}      # 本批唯一允许漂移的 FQN 覆盖向量（§1c 现算复算）
WANT_COVD=${WANT_COVD:-1}                   # 该向量允许的文件数漂量 == 本批新增面件数
WANT_KEYS=${WANT_KEYS:-"fqn_vector_verify_coverage head lines"}   # 基线漂键白名单（§1c 实测撞一次）
SRC1=src/hub/route/proxies.cj               # 本批唯一 src 改动件
ORDER_N=${ORDER_N:-9}                       # order191 臂数（§3 与驱动实测交叉）
TE_N=${TE_N:-8}                             # 牙串条数（冻结 5 + 追加 3）
TE_SHA_WANT=${TE_SHA_WANT:-c180609b2f4e}
EXPECT_FULL=${EXPECT_FULL:-15679}           # 15659 + 20；只做交叉，判定用现取
SELF=${STEP195_SELFTEST:-0}
case "$SELF" in 0|1) : ;; *) die "STEP195_SELFTEST=[$SELF] 只许 0/1（设 1 跳互斥等待并给日志打 [SELFTEST] 标，坑 489）" ;; esac

# ---- 判定行模板与抽取尺：单一出处 + 开局自校（新认坑 672，批 192 r2 实测）------------------
# 反抽尺写坏的方向是「恒红」，而本腿的重活排在后面（重建 + 全量三轮），坏到最后 30 分钟才炸。
# 所以：判定行由 $JTMPL 一处 printf 生成，抽取式 P0..P8 一处定义，开局就用**同一组占位值**把
# 「jbuild 出样板行 -> jextract 抽回来」跑一遍往返，抽出串必须与入参逐字相等；不等即 FATAL，
# 两秒钟红掉。这样改文案必然同时改到样本（样本由同一模板生成），自校不会退化成测旧尺（坑 640）。
JTMPL='STEP195: OK 改动集现取 %s 件（src 恰 %s 件 = %s，提交界 %s／未提交在算）｜net +%s/-%s 归因 lines %s->%s（尺=基线 50 键逐键，漂动集合 %s 各自带归因）｜三账 %s/%s/%s 零动｜三面 sha 不换 %s/%s/%s｜新面 195A %s 执行态 %s 条 分组 %s｜面树 %s 件时间尺漂动 %s 件全归因、指纹新增 %s 改面 %s、起点盘 %s｜order191 %s 臂 %s/%s/%s 两侧同字节 牙串 %s 条 %s｜teeth195a %s 臂 红条数 %s/%s/%s/%s 互异 %s/4 还原撞现盘｜全量三轮 pass=%s/轮 fail=0（基数 %s+净增 %s）'
jbuild(){ printf "$JTMPL" "$@"; }
P0='s/^STEP195: OK 改动集现取 ([0-9]+) 件（src 恰 ([0-9]+) 件 = ([^，]+)，提交界 ([0-9a-f]{7})／未提交在算）｜.*/\1 \2 \3 \4/p'
P1='s/^.*net \+([0-9]+)\/-([0-9]+) 归因 lines ([0-9]+)->([0-9]+)（尺=基线 50 键逐键，漂动集合 ([A-Za-z0-9_,]+) 各自带归因）｜三账 .*/\1 \2 \3 \4 \5/p'
P2='s/^.*｜三账 ([0-9]+)\/([0-9]+)\/([0-9A-Za-z]+) 零动｜.*/\1 \2 \3/p'
P3='s/^.*｜三面 sha 不换 ([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})｜.*/\1 \2 \3/p'
P4='s/^.*｜新面 195A ([0-9a-f]{12}) 执行态 ([0-9]+) 条 分组 ([0-9]+\/[0-9]+\/[0-9]+\/[0-9]+\/[0-9]+\/[0-9]+)｜.*/\1 \2 \3/p'
P5='s/^.*｜面树 ([0-9]+) 件时间尺漂动 ([0-9]+) 件全归因、指纹新增 ([0-9]+) 改面 ([0-9]+)、起点盘 (SAME|新建固化)｜.*/\1 \2 \3 \4 \5/p'
P6='s/^.*｜order191 ([0-9]+) 臂 ([0-9]+)\/([0-9]+)\/([0-9]+) 两侧同字节 牙串 ([0-9]+) 条 ([0-9a-f]{12})｜.*/\1 \2 \3 \4 \5 \6/p'
P7='s/^.*｜teeth195a ([0-9]+) 臂 红条数 ([0-9]+)\/([0-9]+)\/([0-9]+)\/([0-9]+) 互异 ([0-9]+)\/4 还原撞现盘｜.*/\1 \2 \3 \4 \5 \6/p'
P8='s/^.*｜全量三轮 pass=([0-9]+)\/轮 fail=0（基数 ([0-9]+)\+净增 ([0-9]+)）$/\1 \2 \3/p'
jextract(){ local L=$1
  { sed -nE "$P0" <<<"$L"; sed -nE "$P1" <<<"$L"; sed -nE "$P2" <<<"$L"; sed -nE "$P3" <<<"$L"
    sed -nE "$P4" <<<"$L"; sed -nE "$P5" <<<"$L"; sed -nE "$P6" <<<"$L"; sed -nE "$P7" <<<"$L"
    sed -nE "$P8" <<<"$L"; } | tr '\n' ' ' | sed 's/ *$//'
}
# 样板入参：38 个无空格、无百分号的词元（有 % 会撞 printf 的格式位）
DJ=(8 1 src/hub/route/proxies.cj 178f329 11 5 128084 128090 fqn_vector_verify_coverage,head,lines \
    730 25 0 aff532c3dbb6 59634405ec69 756aa1daa8a8 63851cb005cf 20 3/4/3/3/4/3 \
    135 2 1 1 SAME 9 9 9 0 8 c180609b2f4e 5 10 2 3 3 4 15679 15659 20)
NDJ=${#DJ[@]}
[ "$NDJ" = 38 ] || die "样板词元实测 $NDJ ≠ 38（尺=数组长度）⇒ 与模板的 %s 位数不一致"
[ "$(printf '%s' "$JTMPL" | grep -o '%s' | wc -l)" = "$NDJ" ] \
  || die "模板 %s 位数实测 $(printf '%s' "$JTMPL" | grep -o '%s' | wc -l) ≠ 样板词元 $NDJ ⇒ 判定行会漏位（坑 648②）"
for w in "${DJ[@]}"; do case "$w" in *'%'*) die "样板词元含 %%（[$w]）⇒ 会污染 printf 格式串（坑 669 同族）";; esac; done
DLINE=$(jbuild "${DJ[@]}")
DGOT=$(jextract "$DLINE")
[ "$DGOT" = "${DJ[*]}" ] || {
  say "  样板行：$DLINE"
  die "判定行抽取尺开局自校不过：抽出 [$(printf '%s' "$DGOT" | cut -c1-260)] 而样板 [$(printf '%s' "${DJ[*]}" | cut -c1-260)]（首个差异词元位 $(python3 -c "
a='${DJ[*]}'.split(); b='$DGOT'.split()
i=0
while i<min(len(a),len(b)) and a[i]==b[i]: i+=1
print(i+1)")）⇒ 尺子与文案模板脱钩，本腿不配开跑（坑 672/648②）"; }
NSEGD=$(awk -F'｜' '{print NF}' <<<"$DLINE")
[ "$NSEGD" = 9 ] || die "样板行段数实测 $NSEGD ≠ 9（尺=awk -F'｜' NF）⇒ 段数锚与判定行结构脱钩（坑 648②）"
say "  判定行往返自校：模板 %s 位数=$NDJ、样板 38 词元经 jbuild->jextract 逐字回环（段数 $NSEGD/9、首个差异位无）（坑 672）"

say "落点 O=$O LOG=$LOG 前缀要求=$EXPECT RID=$RID selftest=$SELF 仓=$REPO 面树=$VFACEROOT 起点=$BASE"
say "机器 nproc=$(nproc) 负载 $(cat /proc/loadavg) uid=$(id -u)"

# ---- 守卫④：与全量/性能/反证腿互斥（BUSY_PATS 与 step194.sh:102-103 同形，坑 435/454/563）----
MYPG=$(ps -o pgid= -p $$ | tr -d ' ')
busy(){ local p g; for p in $(pgrep -f "$1"); do [ "$p" = "$$" ] && continue; g=$(ps -o pgid= -p "$p" 2>/dev/null | tr -d ' '); [ -z "$g" ] && continue; [ "$g" = "$MYPG" ] && continue; return 0; done; return 1; }
BUSY_PATS=( 'run_gate\.sh g0$' 'step[0-9]+[a-z]*\.sh$' 'close[0-9]+[a-z]*\.sh$' 'chain1[0-9][0-9]perf\.sh$'
            'load1[0-9a-z]*\.sh$' 'quiet1[0-9]+\.sh$' 'teeth[0-9]+[a-z]*\.sh$' 'nc[a-z]*[0-9]+\.sh$' 'order191\.sh$' )
say "== 守卫) 互斥等待 =="
if [ "$SELF" = 1 ]; then
  say "[SELFTEST] 本轮跳过互斥等待（台架语境自检）⇒ 本日志不得作为入树收盘证据，close 腿据此拒绝采信（坑 489）"
else
  nw=0
  while true; do
    hit=0
    for p in "${BUSY_PATS[@]}"; do busy "$p" && { hit=1; break; }; done
    [ "$hit" = 1 ] || break
    sleep 15; nw=$((nw + 1))
    [ $((nw % 4)) -eq 0 ] && say "  仍在等 $((nw * 15))s：$(pgrep -af 'run_gate\.sh g0$|teeth[0-9]+[a-z]*\.sh$|nc[a-z]*[0-9]+\.sh$|order191\.sh$' | grep -v "^$MYPG " | head -3 | tr '\n' ' ')"
  done
  say "  前序已退出 $(date +%T)（等了 $((nw * 15))s，尺=pgrep -f × BUSY_PATS 实测）"
fi

miss=""

# ============================================================================
say "== 0) 改动集现取 + 重链分型断言 + 交付件点名（尺=git diff --name-only HEAD 并 status --porcelain 去重）=="
git -C "$REPO" rev-parse --verify HEAD >/dev/null 2>&1 || die "$REPO 里 git 读不到 HEAD ⇒ 改动集尺空转（坑 588）"
git -C "$REPO" cat-file -e "$BASE^{commit}" 2>/dev/null || die "起点 $BASE 在仓内不存在 ⇒ diff 尺空转（坑 646）"
HEAD7=$(git -C "$REPO" rev-parse --short=7 HEAD)
CHGLIST=$( { git -C "$REPO" diff --name-only "$BASE"..HEAD
             git -C "$REPO" diff --name-only HEAD
             git -C "$REPO" status --porcelain | sed -E 's/^.{3}//; s/.* -> //'
           } | sed '/^$/d' | sort -u )
NCHG=$(printf '%s\n' "$CHGLIST" | grep -c .)
[ "$NCHG" -gt 0 ] || die "改动集实测 0 件 ⇒ 要么本批没落盘，要么尺空转（坑 646）"
N_SRC=$(printf '%s\n' "$CHGLIST" | grep -c '^src/')
SRC1_IN=$(printf '%s\n' "$CHGLIST" | grep -cxF "$SRC1")
TUN_IN=$(printf '%s\n' "$CHGLIST" | grep -c '^src/tunnel/tunnel.cj$')
[ "$N_SRC" = 1 ] || die "src 侧改动件实测 $N_SRC 件（尺=^src/ 前缀计数）≠ 1 ⇒ 本批主张「src 只动 proxies.cj」塌了：$(printf '%s\n' "$CHGLIST" | grep '^src/' | tr '\n' ' ')"
[ "$SRC1_IN" = 1 ] || die "改动集里没有 $SRC1（尺=grep -cxF 整行）⇒ 修复没落盘，下面的账全没有对象（坑 536）"
[ "$TUN_IN" = 0 ] || die "改动集里出现 tunnel.cj ⇒ 本批不动热路径的主张作废，须重跑 order191 与快照盘"
DELIV=( "$SRC1" tools/refactor-gate/gate/teeth195a.sh tools/refactor-gate/gate/order191.sh
        tools/refactor-gate/stage/DELAY-195.md )
NDEL=0; DMISS=""
for f in "${DELIV[@]}"; do
  grep -qxF "$f" <<<"$CHGLIST" || DMISS="$DMISS $f"
  NDEL=$((NDEL + 1))
done
NDLV=${#DELIV[@]}
[ -z "$DMISS" ] || die "本批交付件在改动集里缺点名：$DMISS（尺=grep -qxF 整行于 git 并集；数组长度实测 $NDLV）"
say "  HEAD=$HEAD7 起点=$BASE｜改动集 $NCHG 件（src 侧 $N_SRC 件 = $SRC1）｜交付件点名 $NDEL/$NDLV"
printf '%s\n' "$CHGLIST" | sed 's/^/    /' | tee -a "$LOG"
NUMSTAT=$(git -C "$REPO" diff --numstat HEAD -- "$SRC1")
NADD=$(awk 'NR==1{print $1}' <<<"$NUMSTAT"); NSUB=$(awk 'NR==1{print $2}' <<<"$NUMSTAT")
case "${NADD:-x}${NSUB:-x}" in ''|*[!0-9]*) die "从 numstat 抽不出 proxies.cj 的增删行数（[$NUMSTAT]）⇒ 归因放行断链（坑 637/646）";; esac
NET=$((NADD - NSUB))
say "  src 归因出处（尺=git diff --numstat HEAD -- $SRC1 首行）：+$NADD / -$NSUB，净额 $NET"
[ "$NET" -gt 0 ] || say "  注：净额 $NET 非正 ⇒ 下面的 lines 归因仍按实测走，只是少见的收缩形"

# ============================================================================
say "== 1) 三账零动 + tunnel.cj 零改 + 三面 sha 不换（全部现取）=="
[ -s "$TUN" ] || die "读不到 $TUN（坑 536）⇒ 三账没有被测对象"
TLINES_GOT=$(wc -l < "$TUN"); TSHA_GOT=$(sha12_of "$TUN")
[ "$TLINES_GOT" = "$WANT_TLINES" ] || miss="$miss tunnel.cj 行数 $TLINES_GOT ≠ 锚 $WANT_TLINES（尺=wc -l）"
[ "$TSHA_GOT" = "$WANT_TLSHA" ] || miss="$miss tunnel.cj sha256-12 $TSHA_GOT ≠ 锚 $WANT_TLSHA ⇒ 本批不该动热路径"
LOCK_GOT=$(grep -rn --include='*.cj' -o '\.lock()' "$REPO/src" | wc -l)
TLOCK_GOT=$(grep -o '\.lock()' "$TUN" | wc -l)
[ "$LOCK_GOT" = "$WANT_LOCK" ] || miss="$miss lock_total $LOCK_GOT ≠ 锚 $WANT_LOCK（尺=grep -rn --include='*.cj' -o '.lock()' 于 src）"
[ "$TLOCK_GOT" = "$WANT_TLOCK" ] || miss="$miss tunnel.cj .lock() $TLOCK_GOT ≠ 锚 $WANT_TLOCK"
NPUB_GOT=$(grep -c '^[[:space:]]*publishSnapshot(snap)$' "$TUN")
[ "$NPUB_GOT" = "$WANT_NPUB" ] || miss="$miss 发布点行级 $NPUB_GOT ≠ 锚 $WANT_NPUB ⇒ 现树处于改形态（坑 435/563）"
FACE_GOT=()
for pair in "t_realnest185.cj:$SHA185" "t_matchlock189.cj:$SHA189" "t_snapshot190.cj:$SHA190"; do
  fn=${pair%%:*}; want=${pair##*:}
  fp=$(find "$VFACEROOT/src" -name "$fn" | head -1)
  [ -n "$fp" ] && [ -s "$fp" ] || die "面树找不到 $fn（坑 536）⇒「sha 不换」没有被测对象"
  got=$(sha12_of "$fp")
  [ "$got" = "$want" ] || miss="$miss 旧面 $fn sha $got ≠ 锚 $want ⇒ 本批主张旧面零字节"
  FACE_GOT+=("$got")
done
say "  三账现取：lock_total=$LOCK_GOT tunnel.lock=$TLOCK_GOT 发布点=$NPUB_GOT｜tunnel.cj ${TLINES_GOT}行/$TSHA_GOT"
say "  三面 sha 现取（尺=sha256sum 前 12）：185A=${FACE_GOT[0]} 189A=${FACE_GOT[1]} 190A=${FACE_GOT[2]}"

say "== 1b) S_lockdial 两路现取（facts 重采 × baseline.json；站点账基线 0 ⇒ 新增即红）=="
FR=$O/facts.195.json
bash "$G/run_gate.sh" facts 195 >"$O/step195.facts.out" 2>&1 || die "facts 重采失败（$(tail -2 "$O/step195.facts.out" | tr '\n' ' ')）⇒ §1b 没有读数"
[ -s "$FR" ] || die "facts.195.json 缺失/零字节（坑 536）"
[ -s "$O/baseline.json" ] || die "读不到 $O/baseline.json（坑 536）⇒ 基线对照断了"
chown zen:zen "$FR" "$O/facts.195.err" 2>/dev/null
LD_GOT=$(python3 - "$FR" "$O/baseline.json" "$WANT_LD" "$LOCK_GOT" "$NET" 2>"$O/step195.ld.err" <<'PY'
import json, sys
f = json.load(open(sys.argv[1], encoding="utf-8"))
b = json.load(open(sys.argv[2], encoding="utf-8"))
want_ld, want_lock, net = int(sys.argv[3]), int(sys.argv[4]), int(sys.argv[5])
for src, d in (("facts195", f), ("baseline", b)):
    assert "lockdial_total" in d and "lockdial_sites" in d and "lock_total" in d and "lines" in d, \
        "%s 缺 lockdial/lock_total/lines 键 ⇒ 不是 50 键口径的采集件（坑 636）" % src
assert f["lockdial_total"] == b["lockdial_total"] == want_ld, \
    "lockdial_total 两路 facts=%s baseline=%s ≠ 锚 %s" % (f["lockdial_total"], b["lockdial_total"], want_ld)
assert f["lockdial_sites"] == [] and b["lockdial_sites"] == [], \
    "站点账非空 facts=%s ⇒ S_lockdial 基线 0，新增即红（AGENTS 批 187 起）" % (f["lockdial_sites"],)
assert f["lock_total"] == b["lock_total"] == want_lock, \
    "lock_total 三向不等 树侧=%s facts=%s baseline=%s" % (want_lock, f["lock_total"], b["lock_total"])
assert f["lines"] - b["lines"] == net, \
    "lines 漂量 facts=%s - baseline=%s = %s ≠ numstat 净额 %s ⇒ 归因放行不成立（坑 637）" % (
        f["lines"], b["lines"], f["lines"] - b["lines"], net)
print(f["lockdial_total"])
PY
) || { [ -s "$O/step195.ld.err" ] && sed 's/^/    /' "$O/step195.ld.err" | tee -a "$LOG"; die "§1b 断言不过（原文见上，$O/step195.ld.err）"; }
LINES_NEW=$(python3 -c "import json,sys;print(json.load(open(sys.argv[1]))['lines'])" "$FR")
LINES_BASE=$(python3 -c "import json,sys;print(json.load(open(sys.argv[1]))['lines'])" "$O/baseline.json")
say "  S_lockdial total=$LD_GOT 站点账空（尺=facts.195×baseline 两路 python 交叉）｜lines 归因 $LINES_BASE +$NET = $LINES_NEW（尺=基线键 × numstat 首行）"

say "== 1c) 逐键比对：基线 50 键只许三条漂，且**每条自带归因**（白名单不等于豁免，坑 637/661）=="
# 三条各自的主张：lines 漂量==numstat 净额（§1b 已钉）；head 是环境快照键，只许与现取 HEAD 等值
# （#182/TODO-M1 口径未拍板 ⇒ 只回显不并账，坑 661）；fqn_vector_verify_coverage 的漂必须由**本批新增面件**
# 供养，且用 gate.py:377 的同一个 token 在现盘复算撞平（坑 640：换口径的尺不算同一把尺）。
C1=$(python3 - "$FR" "$O/baseline.json" "$NET" "$HEAD7" "$FACE195" "$WANT_COVVEC" "$WANT_COVD" 2>"$O/step195.keys.err" <<'PY'
import json, os, re, sys
f = json.load(open(sys.argv[1], encoding="utf-8"))
b = json.load(open(sys.argv[2], encoding="utf-8"))
net, head, face195 = int(sys.argv[3]), sys.argv[4], sys.argv[5]
vec, vecd = sys.argv[6], int(sys.argv[7])
ALLOW = {"lines", "head", "fqn_vector_verify_coverage"}
diff = sorted(k for k in b if f.get(k) != b[k])
extra = [k for k in diff if k not in ALLOW]
assert not extra, "白名单外还在漂：%s（尺=基线 %d 键逐键比对 facts.195）⇒ src 只动一件而图账动了别的键，先归因再入库" % (extra, len(b))
assert "lines" in diff and f["lines"] - b["lines"] == net, \
    "lines 漂量 facts=%s - baseline=%s ≠ numstat 净额 %s（坑 637）" % (f["lines"], b["lines"], f["lines"] - b["lines"])
assert f["head"] == head, "facts.head=%s ≠ 现取 git rev-parse --short HEAD=%s ⇒ head 键只在与真 HEAD 等值时才许漂（坑 661）" % (f["head"], head)
cf, cb = f["fqn_vector_verify_coverage"], b["fqn_vector_verify_coverage"]
assert "_error" not in cf, "coverage 采集成 _error（verify src 没找到）⇒ g3 会退回 WARN，这条键的绿作废"
moved = sorted(k for k in (set(cf) | set(cb)) if cf.get(k, {}).get("files") != cb.get(k, {}).get("files"))
assert moved == [vec], "漂的向量实测 %s ≠ [%s]（尺=按向量比 files 计数）⇒ 与本批主张不一致" % (moved, vec)
assert cf[vec]["files"] - cb[vec]["files"] == vecd, \
    "%s 向量漂量 %s ≠ %s（尺=files 计数差）" % (vec, cf[vec]["files"] - cb[vec]["files"], vecd)
vdir = os.path.dirname(os.path.abspath(face195))
pat = re.compile(r"\b%s\b" % vec.split(".")[-1])           # gate.py:377 的 token 口径（末段词 + 词边界）
hits = sorted(fn for fn in os.listdir(vdir) if fn.endswith(".cj")
              and pat.search(open(os.path.join(vdir, fn), encoding="utf-8", errors="replace").read()))
assert len(hits) == cf[vec]["files"], \
    "复算命中 %d 件 ≠ facts 报的 %d 件 ⇒ 尺与采集层脱钩（坑 640）" % (len(hits), cf[vec]["files"])
assert os.path.basename(face195) in hits, "本批新增面件 %s 没被该 token 命中 ⇒ +1 不是它带来的，归因断链" % face195
ks = " ".join(sorted(diff))                          # 打印形必须与 $WANT_KEYS 同（空格串），list repr 会让 §1c 自撞
print("漂键集合实测 %s（白名单三条各自带归因）｜head 现取等值 %s｜%s 向量 %s->%s 由新增面件 %s 供养（复算 %d 件同值）" % (
    ks, head, vec, cb[vec]["files"], cf[vec]["files"], os.path.basename(face195), len(hits)))
PY
) || { [ -s "$O/step195.keys.err" ] && sed 's/^/    /' "$O/step195.keys.err" | tee -a "$LOG"; die "§1c 归因不过（原文见上，$O/step195.keys.err）"; }
KB=$(python3 -c "import json;print(len(json.load(open('$O/baseline.json'))))")
[ "$KB" = 50 ] || die "基线键数实测 $KB ≠ 50（尺=json 键计数）⇒ 入库形制破了（坑 636）"
[ "$(printf '%s\n' "$C1" | grep -c .)" = 1 ] || die "§1c 摘要多行（实测 $(printf '%s\n' "$C1" | grep -c .) 行）⇒ 判定串会错位（坑 648②）"
KEYDIF=$(sed -nE 's/^漂键集合实测 ([A-Za-z0-9_ ]+)（白名单.*/\1/p' <<<"$C1")
[ -n "$KEYDIF" ] || die "§1c 摘要抽不出漂键集合（[$C1]）⇒ 摘要形与尺脱钩（坑 648②）"
[ "$KEYDIF" = "$WANT_KEYS" ] || die "漂键集合实测 [$KEYDIF] ≠ 本批声明 [$WANT_KEYS]（尺=python sorted 空格拼接 + sed 整行锚）⇒ 白名单自己漂了，先归因再入库（坑 661）"
say "  $C1"

say "== 1d) 新面 195A 登记：sha12 + 执行态判据数 + 分组尺 3/4/3/3/4/3 =="
[ -s "$FACE195" ] || die "新面件 $FACE195 缺失/零字节（坑 536）⇒ PLUS 没有出处"
SHA195_GOT=$(sha12_of "$FACE195")
[ "$SHA195_GOT" = "$SHA195_WANT" ] || miss="$miss 195A sha12 现取 $SHA195_GOT ≠ 锚 $SHA195_WANT ⇒ 面在本腿开跑后又改过，判定串作废（坑 631）"
N_STATIC=$(grep 'check("delay195/' "$FACE195" | grep -vc 'parse-config')
N_TOTAL=$(grep -c 'check("delay195/' "$FACE195")
[ "$N_STATIC" = "$WANT195" ] || die "195A 执行态判据实计 $N_STATIC ≠ 锚 $WANT195（尺=grep 'check(delay195/' 剔 parse-config）⇒ 恒等式基数与面不一致（坑 648①）"
G0N=$(grep -c 'check("delay195/premise-' "$FACE195")
G1N=$(grep -c 'check("delay195/success-' "$FACE195")
G2N=$(grep -c 'check("delay195/timeout-' "$FACE195")
G3N=$(grep -c 'check("delay195/fail-' "$FACE195")
G4N=$(( $(grep -c 'check("delay195/bad-timeout-400"' "$FACE195") + $(grep -c 'check("delay195/no-timeout-400"' "$FACE195") + $(grep -c 'check("delay195/bad-expected-400"' "$FACE195") + $(grep -c 'check("delay195/empty-url-503"' "$FACE195") ))
G5N=$(( $(grep -c 'check("delay195/after-timeout-still-200"' "$FACE195") + $(grep -c 'check("delay195/repeat-success-200"' "$FACE195") + $(grep -c 'check("delay195/unknown-proxy-404"' "$FACE195") ))
GSUM=$((G0N + G1N + G2N + G3N + G4N + G5N))
{ [ "$G0N" = 3 ] && [ "$G1N" = 4 ] && [ "$G2N" = 3 ] && [ "$G3N" = 3 ] && [ "$G4N" = 4 ] && [ "$G5N" = 3 ]; } \
  || miss="$miss 分组尺实测 $G0N/$G1N/$G2N/$G3N/$G4N/$G5N ≠ 锚 3/4/3/3/4/3（尺=按判据名前缀 grep -c）"
[ "$GSUM" = "$N_STATIC" ] || miss="$miss 六组合计 $GSUM ≠ 执行态判据 $N_STATIC ⇒ 有判据没落进任何组（尺=前缀计数求和）"
# 注册位：冒烟块 1 处 + 全量尾巴 1 处；只写冒烟块而漏全量尾巴 = 面在套跑里根本没跑（假绿账）
N_SMOKE=$(grep -cF 'VERIFY_ONLY") == "195A"' "$MAIN195")
N_CALL=$(grep -cF '    tDelay195()' "$MAIN195")
[ "$N_SMOKE" = 1 ] || miss="$miss main.cj 的 195A 冒烟块实测 $N_SMOKE ≠ 1（尺=grep -cF 字面锚）"
[ "$N_CALL" = 2 ] || miss="$miss main.cj 里 tDelay195() 调用点实测 $N_CALL ≠ 2（冒烟块 + 全量尾巴各 1，尺=grep -cF 行首缩进锚）"
say "  195A 账（尺全现取）：sha12=$SHA195_GOT 行数=$(wc -l < "$FACE195") 静态 $N_TOTAL 条／执行态 $N_STATIC 条 分组 $G0N/$G1N/$G2N/$G3N/$G4N/$G5N 合计 $GSUM｜注册 冒烟块 $N_SMOKE 调用点 $N_CALL"

# ============================================================================
say "== 2) 面树双尺（本批漂动非零 ⇒ 判据改成漂动件逐条归因，不是漂动数=0）=="
VROOT_SRC=$VFACEROOT/src
[ -d "$VROOT_SRC" ] || die "面树目录不存在（坑 536）"
FT0=$(git -C "$REPO" log -1 --format=%ct "$BASE")
[ -n "${FT0:-}" ] || die "取不到 $BASE 的 commit 时刻 ⇒ 时间尺空转（坑 646）"
VFILES=$(find "$VROOT_SRC" -name '*.cj' | wc -l)
VFACE=$(find "$VROOT_SRC" -name 't_*.cj' | wc -l)
DRIFTLIST=$(find "$VROOT_SRC" -name '*.cj' -newermt "@$FT0" | LC_ALL=C sort)
NDRIFT=$(printf '%s\n' "$DRIFTLIST" | grep -c .)
[ "$NDRIFT" -gt 0 ] || miss="$miss 时间尺漂动实测 0 件（尺=find -newermt @$FT0）⇒ 本批新增了面件，0 说明尺子或口径坏了（假白名单，坑 638）"
VF_DEL=( "src/main.cj" "src/t_delay195.cj" )
NDV=${#VF_DEL[@]}
HIT=0; VMISS=""
for rel in "${VF_DEL[@]}"; do
  grep -qxF "$VFACEROOT/$rel" <<<"$DRIFTLIST" && HIT=$((HIT + 1)) || VMISS="$VMISS $rel"
done
[ "$HIT" = "$NDV" ] || miss="$miss 归因清单里有件没被时间尺抓到：$VMISS（命中 $HIT/$NDV，尺=清单逐条 grep -qxF 于漂动件集）⇒ 它 mtime 没跟上批 = 改动没落盘"
EXTRA=$(comm -23 <(printf '%s\n' "$DRIFTLIST") <(printf '%s\n' "${VF_DEL[@]/#/$VFACEROOT/}" | LC_ALL=C sort))
NEXTRA=$(printf '%s\n' "$EXTRA" | grep -c .)
[ "$NEXTRA" = 0 ] || miss="$miss 时间尺抓到 $NEXTRA 件**未登记**的漂动：$(echo "$EXTRA" | tr '\n' ' ')（尺=comm -23 漂动集 减 归因清单）⇒ 清单不全 = 起点盘漏件（假白名单）"
VTMP=$O/faces.step195.now
: > "$VTMP"
while read -r f; do printf '%s  %s\n' "$(sha256sum < "$f" | cut -c1-12)" "$f" >> "$VTMP"; done < <(find "$VROOT_SRC" -name '*.cj' | LC_ALL=C sort)
VFP=$O/faces.pre194.txt
[ -s "$VFP" ] || die "缺批 191 起点盘 $VFP（坑 528/536）⇒ 指纹尺没有对照侧，不许只靠时间尺记绿"
NEWONLY=$(comm -13 <(awk '{print $2}' "$VFP" | LC_ALL=C sort) <(awk '{print $2}' "$VTMP" | LC_ALL=C sort))
NN=$(printf '%s\n' "$NEWONLY" | grep -c .)
CHANGED=$(join -1 2 -2 2 <(LC_ALL=C sort -k2 "$VFP") <(LC_ALL=C sort -k2 "$VTMP") | awk '$2!=$3{print $1}' | LC_ALL=C sort)
NC=$(printf '%s\n' "$CHANGED" | grep -c .)
ALLOWED=$(printf '%s\n' "${VF_DEL[@]/#/$VFACEROOT/}" | LC_ALL=C sort)
OFFDISK=$(comm -23 <( { printf '%s\n' "$NEWONLY"; printf '%s\n' "$CHANGED"; } | LC_ALL=C sort ) <<<"$ALLOWED")
NOFF=$(printf '%s\n' "$OFFDISK" | grep -c .)
[ "$NOFF" = 0 ] || miss="$miss 指纹盘有 $NOFF 件漂离不在归因清单：$(echo "$OFFDISK" | tr '\n' ' ')（尺=comm 现取，新增 $NN / 改面 $NC）"
[ "$NN" = 1 ] && [ "$NC" = 1 ] || miss="$miss 指纹盘漂离实测 新增 $NN 件／改面 $NC 件 ≠ 1/1（尺=comm -13 与 join 后按 sha 列不等计数）⇒ 与本批主张（新增 t_delay195 + 改 main）不符"
V195=$O/faces.pre195.txt
if [ -s "$V195" ]; then
  cmp -s "$VTMP" "$V195" || miss="$miss 本批起点盘 $V195 与现取盘不等（差异 $(cmp -l "$VTMP" "$V195" 2>/dev/null | wc -l) 字节）⇒ 起点盘被中途改过（坑 528 只建不改）"
  VST=SAME
else
  VDRIFT_OK=0; [ "$NOFF" = 0 ] && [ "$NDRIFT" = "$NDV" ] && VDRIFT_OK=1
  [ "$VDRIFT_OK" = 1 ] || die "两把尺已红（漂动 $NDRIFT 件 / 未登记漂离 $NOFF 件）而起点盘缺失 ⇒ 没有资格固化本批锚（坑 528/646）"
  cp -p "$VTMP" "$V195"; VST=新建固化
fi
say "  面树账（双尺现取）：.cj $VFILES 件／面件 $VFACE 件｜时间尺自 $BASE（$(date -d "@$FT0" '+%F %T')）漂动 $NDRIFT 件，逐条命中归因清单 $HIT/$NDV，未登记 $NEXTRA"
say "  指纹尺（锚 $VFP $(grep -c . "$VFP") 件 vs 现取 $(grep -c . "$VTMP") 件）：新增 $NN（$NEWONLY）／sha 漂离 $NC（$CHANGED）／未登记 $NOFF｜$V195=$VST"

# ============================================================================
say "== 3) 顺序哨兵现盘自洽（$O/order191.log）+ order191.sh 台架↔仓内同字节（本批改了守卫）=="
OL=$O/order191.log
TEF=$O/order191.teeth.txt
[ -s "$OL" ] || die "缺 $OL 或零字节（坑 536）⇒「锁内拍快照、出锁发布」退回纯文字主张"
[ -s "$TEF" ] || die "缺 $TEF 或零字节（坑 536）"
nSelfLoose=$(grep -acF '[SELFTEST]' "$OL")
nSelf=$(grep -acE '^\[SELFTEST\]' "$OL")
[ "$nSelf" = 0 ] || die "order191.log 含行首 [SELFTEST] 标记 $nSelf 行（尺=grep -cE 行首锚）⇒ 自检轮不作入树证据（坑 489/659）"
[ "$nSelfLoose" = "$nSelf" ] || say "  注：宽松串命中 $nSelfLoose 行而行首锚 0 行 ⇒ 那是说明行不是标记本体（坑 659），采信行首锚"
PAT_GUARD="^\[GUARD\] 现树 tunnel\.cj sha12=$TSHA_GOT 期望=$WANT_TLSHA 行数=$WANT_TLINES 发布点行级=$NPUB_GOT$"
n1=$(grep -cE "$PAT_GUARD" "$OL")
[ "$n1" = 1 ] || miss="$miss order191.log 的 GUARD 锚整行命中 $n1 ≠ 1（模式见上）⇒ 日志与本批不同树（坑 646/631）"
oline=$(sed -nE 's/^臂数 ([0-9]+) 通过 ([0-9]+) 失败 ([0-9]+)$/\1 \2 \3/p' "$OL" | tail -1)
read -r ON OP OF <<<"$oline"
case "${ON:-x}${OP:-x}${OF:-x}" in ''|*[!0-9]*) miss="$miss ORDER191 臂账抽取失败（[$oline]）⇒ 汇总行形变了（坑 646）"; ON="";; *)
  [ "$((OP + OF))" = "$ON" ] && [ "$OF" = 0 ] && [ "$ON" -gt 0 ] || miss="$miss ORDER91 臂账 [$oline] 不自洽（须 通过+失败==臂数、失败=0）";; esac
NDRV=$(awk '/^ARMS=\(/{f=1} f{print} f && /\)$/{f=0}' "$GG/order191.sh" | grep -oE '"[A-Z][A-Za-z0-9_]*:' | wc -l)
[ "$NDRV" -gt 0 ] || miss="$miss 从仓内 order191.sh 数不出 ARMS 臂数（驱动形状变了，坑 646）"
[ -z "${ON:-}" ] || [ "$ON" = "$NDRV" ] || miss="$miss ORDER191 臂账 $ON ≠ 驱动实测 $NDRV ⇒ 尺子改过没重跑（坑 499）"
[ "$NDRV" = "$ORDER_N" ] || miss="$miss 驱动实测臂数 $NDRV ≠ 锚 $ORDER_N（尺=ARMS 数组行内大写名计数）"
n3=$(grep -cE '^ORDER191: OK ' "$OL")
[ "$n3" = 1 ] || miss="$miss order191.log 判定行命中 $n3 ≠ 1（坑 561）"
# 新鲜度：本批给 order191.sh 补了落点闸（+8 行）⇒ 日志必须比**两侧**的驱动都新，否则是改闸前的旧痕（坑 499）
[ "$OL" -nt "$GG/order191.sh" ] || miss="$miss order191.log 不比仓内 order191.sh 新 ⇒ 本批改了守卫却没重跑九臂（坑 499）"
[ -s "$G/order191.sh" ] || die "缺台架件 $G/order191.sh（坑 536）⇒ 台架↔仓内对拍没有对照侧，先回灌再跑本腿"
cmp -s "$G/order191.sh" "$GG/order191.sh" || miss="$miss order191.sh 台架($(sha12_of "$G/order191.sh"))≠仓内($(sha12_of "$GG/order191.sh"))（尺=cmp -s）⇒ 跑的不是入仓件（坑 542）"
[ "$OL" -nt "$G/order191.sh" ] || miss="$miss order191.log 不比台架 order191.sh 新（坑 499）"
for c in "$G/order191.sh" "$GG/order191.sh"; do
  cg=$(grep -c '落点越界' "$c")
  [ "$cg" -ge 1 ] || miss="$miss $c 的落点越界闸实测 $cg = 0 ⇒ #188 的处置没回灌到这一侧（坑 666）"
done
TE_SHA=$(sha12_of "$TEF"); TEN=$(grep -c . "$TEF")
[ "$TE_SHA" = "$TE_SHA_WANT" ] || miss="$miss 牙串 sha $TE_SHA ≠ 锚 $TE_SHA_WANT（批 189 收盘锚）⇒ 既有牙串不许改"
[ "$TEN" = "$TE_N" ] || miss="$miss 牙串条数 $TEN ≠ 锚 $TE_N（尺=grep -c .）"
say "  order191 现盘账：臂账 ${ON:-?}/${OP:-?}/${OF:-?}=驱动实测 $NDRV（锚 $ORDER_N）｜GUARD 命中 $n1 判定行 $n3｜台架 sha12=$(sha12_of "$G/order191.sh") 仓内 $(sha12_of "$GG/order191.sh")｜牙串 $TEN 条 $TE_SHA"

# ============================================================================
say "== 4) 面有牙反证现盘（$O/teeth195a.log；本腿只读不重跑）=="
TL=$O/teeth195a.log
[ -s "$TL" ] || die "缺 $TL 或零字节（坑 536）⇒「195A 不是恒绿面」退回纯文字主张（坑 489）"
L0=$(sed -nE 's/^落点 O=([^ ]+) .*/\1/p' "$TL" | head -1)
[ -n "$L0" ] || die "teeth195a.log 抽不出落点行（首行形变了，坑 646）⇒ 无法证明这份痕属于本轮台架"
[ "$L0" = "$O" ] || die "teeth195a.log 的落点是 [$L0] 而本轮 \$O 是 [$O]（尺=整行锚定 + 等值）⇒ 沙箱痕不得作正式证据（坑 656/660）"
nOKt=$(grep -cE '^TEETH195A: OK ' "$TL")
[ "$nOKt" = 1 ] || miss="$miss teeth195a 判定行命中 $nOKt ≠ 1（坑 561）"
# 批 192 r2 实测：一份痕里同时印了「TEETH195A: OK」和「NEEDS-LOOK」，还印了「[RESTORE] FATAL」——
# 只数 OK 行会把这条作废痕记成绿。两句并存＝收尾没通过，本腿必须拒收（坑 561/489）。
nNL=$(grep -cE '^TEETH195A: NEEDS-LOOK' "$TL")
[ "$nNL" = 0 ] || miss="$miss teeth195a.log 含 NEEDS-LOOK 兜底痕 $nNL 行 ⇒ 与判定行并存，本轮作废不得采信（坑 561）"
nRF=$(grep -cE '^\[RESTORE\] FATAL' "$TL")
[ "$nRF" = 0 ] || miss="$miss teeth195a.log 含 [RESTORE] FATAL $nRF 行 ⇒ 还原自证本身红着（sha 或取形），改动集读数不可信（坑 655）"
NT_ARMS_DRV=$(sed -nE "s/^ARMS='([^']*)'/\1/p" "$GG/teeth195a.sh" | tr ' ' '\n' | grep -c .)
[ "$NT_ARMS_DRV" -gt 0 ] || miss="$miss 抽不出 teeth195a.sh 的 ARMS 臂表（坑 646）"
NK=$(ls "$O"/teeth195a.A*.ok 2>/dev/null | wc -l | tr -d ' ')
[ "$NK" = "$NT_ARMS_DRV" ] || miss="$miss 合格臂标记 $NK ≠ 驱动臂数 $NT_ARMS_DRV（尺=ls 计数 × 臂表实测）⇒ 有臂没走完"
JB=$(sed -nE 's/^TEETH195A: OK 臂数 ([0-9]+) .*A1 cancel 先于 Err 复刻恒 504 红 ([0-9]+) 条 \/ A2 废 504 判定红 ([0-9]+) 条 \/ A3 废 503 判定红 ([0-9]+) 条 \/ A5 hang 分支失配红 ([0-9]+) 条.*pass\+fail==([0-9]+) .*/\1 \2 \3 \4 \5 \6/p' "$TL" | tail -1)
[ -n "$JB" ] || die "判定行反抽不中（尺=sed 整行锚定）⇒ 文案与尺子脱钩，本腿拒绝记绿（坑 648②）"
read -r jNA jA1 jA2 jA3 jA5 jW <<<"$JB"
for v in jNA jA1 jA2 jA3 jA5 jW; do chknum "$v" "${!v}"; done
[ "$jNA" = "$NT_ARMS_DRV" ] || miss="$miss 判定行臂数 $jNA ≠ 驱动实测 $NT_ARMS_DRV（坑 662）"
[ "$jW" = "$WANT195" ] || miss="$miss 判定行恒等式基数 $jW ≠ 面文件实计 $WANT195（坑 648①）"
RD=""; RDCNT=""
for t in A1 A2 A3 A5; do
  rf=$O/teeth195a.$t.red
  [ -s "$rf" ] || { miss="$miss 缺 $rf 或零字节（臂没走完或红集合没落盘，坑 536）"; continue; }
  RD="$RD $t=$(wc -l < "$rf"):$(sha256sum "$rf" | cut -c1-12)"
  RDCNT="$RDCNT $(wc -l < "$rf")"
done
[ "$(printf '%s\n' $RDCNT | grep -c .)" = 4 ] || miss="$miss 盘上可读的红集合只有 $(printf '%s\n' $RDCNT | grep -c .) 个 ≠ 4（尺=wc -l 逐臂）⇒ 有臂没落盘（坑 536）"
read -r r1 r2 r3 r5 <<<"$RDCNT"
{ [ "$r1" = "$jA1" ] && [ "$r2" = "$jA2" ] && [ "$r3" = "$jA3" ] && [ "$r5" = "$jA5" ]; } \
  || miss="$miss 判定行四臂红条数 [$jA1 $jA2 $jA3 $jA5] ≠ 盘上 .red 实计 [$r1 $r2 $r3 $r5]（尺=wc -l 逐臂）⇒ 判定行是假话（坑 662/668）"
# 坑 672 复发型：RD 的每行是「A1=10:sha12」整一个词，旧尺取 $2（不存在）⇒ 恒空 ⇒ 互异性永红。
#   现按 $1 取，且计数尺要求整行恰为 12 位十六进制（空串不再被 grep -c . 记成 1，尺坏与臂红可分）。
NU=$(printf '%s\n' $RD | awk '{print $1}' | cut -d: -f2 | sort -u | grep -cE '^[0-9a-f]{12}$')
[ "$NU" = 4 ] || miss="$miss 四臂红集合只有 $NU 种（须 4，尺=同名 .red 的 sha256-12 去重）⇒ 有两条臂由同一处判定供养（坑 640）"
# B 闸：还原自证必须撞**现盘**，不是日志内部自比（坑 668）
RS=$(sed -nE 's/^\[RESTORE\] sha12 proxies=([0-9a-f]{12}) face195=([0-9a-f]{12})（.*/\1 \2/p' "$TL" | tail -1)
read -r rsp rsf <<<"${RS:-NONE NONE}"
NOW_P=$(sha12_of "$REPO/$SRC1")
chkhex rsp "$rsp"; chkhex rsf "$rsf"
[ "$rsp" = "$NOW_P" ] || miss="$miss teeth 还原后 proxies.cj sha $rsp ≠ 本腿现盘 $NOW_P（尺=sha256-12 现算）⇒ 反证腿没还原净，§0 的改动集读数被污染（坑 561/668）"
[ "$rsf" = "$SHA195_GOT" ] || miss="$miss teeth 还原后 195A sha $rsf ≠ 现盘 $SHA195_GOT（同上）"
nrr=$(grep -cE '^\[RESTORE\] 重建 success 行数 main=1 verify=1' "$TL")
[ "$nrr" = 1 ] || miss="$miss teeth 收尾重建行数命中 $nrr ≠ 1（尺=grep -cE 行首锚）⇒ 还原后没重建或构建不过（坑 469）"
nrp=$(grep -cE "^\[RESTORE\] 还原后复跑 195A：pass=$WANT195 fail=0 RESULT: PASS" "$TL")
[ "$nrp" = 1 ] || miss="$miss teeth 还原后复跑串命中 $nrp ≠ 1（须 pass=$WANT195 fail=0 RESULT: PASS，尺=grep -cE 整行锚）⇒ 面在还原态不绿"
[ "$TL" -nt "$GG/teeth195a.sh" ] || miss="$miss teeth195a.log 不比仓内 teeth195a.sh 新 ⇒ 臂表改过没重跑（坑 499）"
say "  teeth195a 现盘账：臂 $jNA/$NT_ARMS_DRV 合格标记 $NK｜四臂红条数 $jA1/$jA2/$jA3/$jA5（盘上实计 $r1/$r2/$r3/$r5）红集互异 $NU/4｜还原 sha $rsp/$rsf == 现盘 $NOW_P/$SHA195_GOT｜重建与复跑串各 1（$nrr/$nrp）"

# ============================================================================
if [ -n "$miss" ]; then
  say "STEP195 ABORT：前置未就绪 ⇒$miss"
  say "  未执行构建与全量套跑，不得记绿（坑 499/649）"
  exit 1
fi
say "  前置点名通过（改动集 $NCHG 件且 src 恰 $N_SRC 件｜交付件 $NDEL/$NDLV 齐｜三账 ${LOCK_GOT}/${TLOCK_GOT}/${LD_GOT} 零动｜tunnel.cj ${TLINES_GOT}行/$TSHA_GOT｜三面 sha 不换｜195A sha=$SHA195_GOT 分组 $G0N/$G1N/$G2N/$G3N/$G4N/$G5N｜基线 50 键只漂 [$KEYDIF]（lines 净额 $NET）｜面树双尺漂动 $NDRIFT 件全归因、指纹新增 $NN 改面 $NC｜order191 ${ON:-?} 臂自洽且=驱动 $NDRV、两侧同字节｜teeth195a $jNA 臂红集互异 $NU/4 且还原 sha 撞现盘等值）"
run "test -w $O" || die "$O zen 侧不可写（坑 541）⇒ §6 套跑会 Permission denied"

# ============================================================================
say "== 5) 重建两工程（本批真改了 src，构建不过就没有下面的账）=="
# 分隔符必须与拆解一致（旧版写 '|' 却按 ':' 拆 ⇒ d 带尾巴、cd $d 未引号被当管道，报 main: command not found）
for pair in "$REPO:main" "$VFACEROOT:verify"; do
  d=${pair%%:*}; nm=${pair##*:}
  [ -d "$d" ] || die "§5 的工程目录 [$d] 不存在（尺名=[ -d ]）⇒ 拆解又漂了（坑 646）"
  b=$(run "cd '$d' && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
  [ "$b" = 1 ] || miss="$miss $nm 工程重建 cjpm build success 行数 $b ≠ 1（尺=去色后 grep -c 字面串，坑 469）⇒ §6 用的是旧二进制"
  say "  [$nm] 重建 success 行数=$b（尺=grep -c 'cjpm build success'）"
done
[ -z "$miss" ] || { say "STEP195: NEEDS-LOOK rid=$RID 构建未过 ⇒$miss"; exit 1; }

say "== 5b) 单面冒烟三轮（VERIFY_ONLY=195A，恒等式 pass+fail==$WANT195）+ 190A 一轮旁证 =="
for r in 1 2 3; do
  out=$(run "cd $VFACEROOT && VERIFY_ONLY=195A timeout 300 ./target/release/bin/main 2>&1" | sed 's/\x1b\[[0-9;]*m//g')
  pl=$(grep -E '^pass=' <<<"$out" | tail -1); rs=$(grep -E '^RESULT' <<<"$out" | tail -1)
  p1=$(sed -nE 's/^pass=([0-9]+) fail=([0-9]+)$/\1/p' <<<"$pl"); f1=$(sed -nE 's/^pass=([0-9]+) fail=([0-9]+)$/\2/p' <<<"$pl")
  case "${p1:-x}${f1:-x}" in ''|*[!0-9]*) miss="$miss 195A 冒烟第 $r 轮 pass/fail 抽取失败（[$pl]）⇒ 跑测输出形变了（坑 646）"; continue;; esac
  say "  smoke$r（尺=VERIFY_ONLY=195A 现跑实印）$pl $rs 恒等式 pass+fail=$((p1 + f1)) 判据数 $N_STATIC"
  { [ "$f1" = 0 ] && [ "$((p1 + f1))" = "$N_STATIC" ] && grep -q 'PASS' <<<"$rs"; } \
    || miss="$miss 195A 冒烟第 $r 轮不是 fail=0 且 pass+fail==$N_STATIC（实得 [$pl] [$rs]）"
done
out190=$(run "cd $VFACEROOT && VERIFY_ONLY=190A timeout 300 ./target/release/bin/main 2>&1" | sed 's/\x1b\[[0-9;]*m//g')
pl190=$(grep -E '^pass=' <<<"$out190" | tail -1)
p2=$(sed -nE 's/^pass=([0-9]+) fail=([0-9]+)$/\1/p' <<<"$pl190"); f2=$(sed -nE 's/^pass=([0-9]+) fail=([0-9]+)$/\2/p' <<<"$pl190")
case "${p2:-x}${f2:-x}" in ''|*[!0-9]*) miss="$miss 190A 旁证抽取失败（[$pl190]）（坑 646）";; *)
  [ "$f2" = 0 ] || miss="$miss 190A 旁证 fail=$f2 ≠ 0 ⇒ 本批 src 改动伤到旧面（红线：保留既有测试）";; esac
say "  190A 旁证一轮（尺=VERIFY_ONLY=190A 现跑）：$pl190（旧面未受动，只证现树跑测仍绿）"

# ============================================================================
say "== 6) 全量三轮（基数现取自批 191 收盘痕 + 净增由面文件实计）=="
G0P=$O/g0.log.pre195
if [ ! -s "$G0P" ]; then
  [ -s "$O/g0.log" ] || die "既无 $G0P 又无 $O/g0.log ⇒ 基数对照断了（坑 536），不许凭空记基数"
  FR0=$(grep -cE '^round[0-9]+ rc=0 exc=0 pass=[0-9]+ fail=0 [0-9]{2}:[0-9]{2}:[0-9]{2}$' "$O/g0.log")
  [ "$FR0" = 3 ] || die "现盘 g0.log 合格实印行 $FR0 ≠ 3（整行锚定）⇒ 对照侧不是三轮全绿，本腿拒绝采信"
  [ "$O/g0.log" -nt "$O/g0.log.pre194" ] || die "现盘 g0.log 不比批 190 起点锚 g0.log.pre194 新 ⇒ 它是旧批读数，不能当批 191 收盘痕建盘（坑 652）"
  cp -p "$O/g0.log" "$G0P"; say "  固化起点 $O/g0.log -> $G0P（坑 528 只建不改）"
fi
FR=$(grep -cE '^round[0-9]+ rc=0 exc=0 pass=[0-9]+ fail=0 [0-9]{2}:[0-9]{2}:[0-9]{2}$' "$G0P")
[ "$FR" = 3 ] || die "$(basename "$G0P") 合格实印行 $FR ≠ 3（整行锚定）⇒ 对照侧本身不是三轮全绿"
FULL_BASE=$(sed -nE 's/^round1 rc=0 exc=0 pass=([0-9]+) fail=0 .*$/\1/p' "$G0P" | head -1)
case "${FULL_BASE:-x}" in ''|*[!0-9]*) die "抽不出 round1 pass 数（抽取式与实印不同源，坑 646）";; esac
[ "$(sed -nE 's/^round[0-9]+ rc=0 exc=0 pass=([0-9]+) fail=0 .*$/\1/p' "$G0P" | sort -u | wc -l)" = 1 ] \
  || die "$(basename "$G0P") 三轮 pass 数不唯一 ⇒ 对照侧不自洽（坑 648②）"
PLUS=$N_STATIC
WANT_FULL=$((FULL_BASE + PLUS))
[ "$WANT_FULL" = "$EXPECT_FULL" ] || say "  WARN 基数 $FULL_BASE + 净增 $PLUS = $WANT_FULL ≠ 期望常量 $EXPECT_FULL（AGENTS 基线）⇒ 判定用现取值，先核对照件"
if [ -f "$O/g0.log" ] && ! cmp -s "$O/g0.log" "$G0P"; then
  tgt="$O/g0.log.195pre"; [ -e "$tgt" ] && tgt="$O/g0.log.195pre.$(date +%H%M%S)"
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
chown zen:zen "$O/step195"*.log "$O/step195"*.err "$O/step195.rid" "$O/step195.facts.out" "$O/g0.log" "$O/g0_r"*.log \
  "$O/g0.log.pre195" "$O/g0.log.195pre"* "$O/faces.pre195.txt" "$O/faces.step195.now" 2>/dev/null
[ -z "$miss" ] || { say "STEP195: NEEDS-LOOK rid=$RID 后置未闭合 ⇒$miss"; exit 1; }

# ---- 判定行：模板一处生成（坑 672），打印前逐段反抽 + 与现取值逐位对齐（坑 662/668）----
KEYCSV=${KEYDIF// /,}
JLINE=$(jbuild "$NCHG" "$N_SRC" "$SRC1" "$HEAD7" "$NADD" "$NSUB" "$LINES_BASE" "$LINES_NEW" "$KEYCSV" \
  "$LOCK_GOT" "$TLOCK_GOT" "$LD_GOT" "${FACE_GOT[0]}" "${FACE_GOT[1]}" "${FACE_GOT[2]}" \
  "$SHA195_GOT" "$N_STATIC" "$G0N/$G1N/$G2N/$G3N/$G4N/$G5N" \
  "$VFILES" "$NDRIFT" "$NN" "$NC" "$VST" "$ON" "$ON" "$OP" "$OF" "$TEN" "$TE_SHA" \
  "$jNA" "$jA1" "$jA2" "$jA3" "$jA5" "$NU" "$PASSGOT" "$FULL_BASE" "$PLUS")
NSEG=$(awk -F'｜' '{print NF}' <<<"$JLINE")
[ "$NSEG" = "$NSEGD" ] || die "判定行段数实测 $NSEG ≠ 样板 $NSEGD ⇒ 有段在本腿中途被改形（坑 648②）"
read -r S0A S0B S0C S0D S1A S1B S1C S1D S1E S2A S2B S2C S3A S3B S3C S4A S4B S4C S5A S5B S5C S5D S5E \
  S6A S6B S6C S6D S6E S6F S7A S7B S7C S7D S7E S7F S8A S8B S8C <<<"$(jextract "$JLINE")"
[ "${#S0C}" -gt 0 ] && [ "${#S8C}" -gt 0 ] || die "反抽位没填满（S0C=[$S0C] S8C=[$S8C]）⇒ 字段数与模板不符（坑 648②）"
for v in S0A S0B S1A S1B S1C S1D S2A S2B S4B S5A S5B S5C S5D S6A S6B S6C S6D S6E S7A S7B S7C S7D S7E S7F S8A S8B S8C; do chknum "$v" "${!v}"; done
for v in S3A S3B S3C S4A S6F; do chkhex "$v" "${!v}"; done
case "$S2C" in ''|*[!0-9]*) die "抽取值 S2C（S_lockdial 读数）=[$S2C] 非纯数字 ⇒ 抽取错位（坑 646）";; esac
[ -n "${S5E:-}" ] || die "抽取值 S5E（起点盘状态词）为空 ⇒ 状态词没锚上（坑 646）"
{ [ "$S0A" = "$NCHG" ] && [ "$S0B" = "$N_SRC" ] && [ "$S0C" = "$SRC1" ] && [ "$S0D" = "$HEAD7" ] \
  && [ "$S1A" = "$NADD" ] && [ "$S1B" = "$NSUB" ] && [ "$S1C" = "$LINES_BASE" ] && [ "$S1D" = "$LINES_NEW" ] && [ "$S1E" = "$KEYCSV" ] \
  && [ "$S2A" = "$LOCK_GOT" ] && [ "$S2B" = "$TLOCK_GOT" ] && [ "$S2C" = "$LD_GOT" ] \
  && [ "$S3A" = "${FACE_GOT[0]}" ] && [ "$S3B" = "${FACE_GOT[1]}" ] && [ "$S3C" = "${FACE_GOT[2]}" ] \
  && [ "$S4A" = "$SHA195_GOT" ] && [ "$S4B" = "$N_STATIC" ] && [ "$S4C" = "$G0N/$G1N/$G2N/$G3N/$G4N/$G5N" ] \
  && [ "$S5A" = "$VFILES" ] && [ "$S5B" = "$NDRIFT" ] && [ "$S5C" = "$NN" ] && [ "$S5D" = "$NC" ] && [ "$S5E" = "$VST" ] \
  && [ "$S6A" = "$ON" ] && [ "$S6B" = "$ON" ] && [ "$S6C" = "$OP" ] && [ "$S6D" = "$OF" ] && [ "$S6E" = "$TEN" ] && [ "$S6F" = "$TE_SHA" ] \
  && [ "$S7A" = "$jNA" ] && [ "$S7B" = "$jA1" ] && [ "$S7C" = "$jA2" ] && [ "$S7D" = "$jA3" ] && [ "$S7E" = "$jA5" ] && [ "$S7F" = "$NU" ] \
  && [ "$S8A" = "$PASSGOT" ] && [ "$S8B" = "$FULL_BASE" ] && [ "$S8C" = "$PLUS" ]; } \
  || die "判定行反抽值与现取值不等：抽[$S0A $S0B $S0C $S0D|$S1A $S1B $S1C $S1D $S1E|$S2A $S2B $S2C|$S3A $S3B $S3C|$S4A $S4B $S4C|$S5A $S5B $S5C $S5D $S5E|$S6A $S6B $S6C $S6D $S6E $S6F|$S7A $S7B $S7C $S7D $S7E $S7F|$S8A $S8B $S8C] / 现[$NCHG $N_SRC $SRC1 $HEAD7|$NADD $NSUB $LINES_BASE $LINES_NEW $KEYCSV|$LOCK_GOT $TLOCK_GOT $LD_GOT|${FACE_GOT[*]}|$SHA195_GOT $N_STATIC $G0N/$G1N/$G2N/$G3N/$G4N/$G5N|$VFILES $NDRIFT $NN $NC $VST|$ON $ON $OP $OF $TEN $TE_SHA|$jNA $jA1 $jA2 $jA3 $jA5 $NU|$PASSGOT $FULL_BASE $PLUS]（坑 662）"
# 四条"判定行自己有没有说谎"闸（都不是恒真不变量）
[ "$((S6C + S6D))" = "$S6B" ] || die "判定行 order191 段自相矛盾：通过 $S6C + 失败 $S6D ≠ 臂数 $S6B（坑 662）"
[ "${S4C%%/*}" = 3 ] || die "判定行分组尺首组实测 ${S4C%%/*} ≠ 3（前提组条数是面 header 写死的口径，漂了说明面被改，坑 631）"
[ "$((S1C + (S1A - S1B)))" = "$S1D" ] || die "判定行 lines 归因自相矛盾：$S1C + ($S1A - $S1B) ≠ $S1D ⇒ numstat 与图账不一致（坑 637/662）"
[ "$((S8B + S8C))" = "$S8A" ] || die "判定行全量恒等式断：基数 $S8B + 净增 $S8C ≠ pass $S8A（坑 662）"
[ "$S8C" = "$S4B" ] || die "判定行净增 $S8C ≠ 195A 执行态判据 $S4B ⇒ 全量涨了但不是这张面涨的（坑 648①）"
[ "$S1E" = "${WANT_KEYS// /,}" ] || die "判定行反抽出的漂键集合 [$S1E] ≠ 声明 [${WANT_KEYS// /,}] ⇒ 白名单被悄悄放宽（坑 661/668）"
[ "$S8A" = "$EXPECT_FULL" ] || say "  注：判定行 pass=$S8A ≠ 期望常量 $EXPECT_FULL ⇒ 采信反抽值，先核对照件（坑 651）"
say "$JLINE"
grep -q '^STEP195: OK ' "$LOG" || { echo "FATAL 判定行没落盘（坑 179③：逐行 tee 后仍要现盘复核）LOG=$LOG"; exit 1; }
DONE=1
echo done
