#!/bin/bash
# 批 193 入树链（脚本号 = 批号 + 3 ⇒ 196）：**轻链**（src 零字节 + verify 新面 1 张 + 台架链件若干）。
#
# ── 分型理由（为什么与批 192 的重链方向相反）──
# 本批只动面树：新增 196A（verify/src/t_sshsess196.cj，执行态 12 条）+ main.cj 两处注册；
# src 侧**零字节**（挂账 #176 的 ssh 会话行为面，工单 stage/SSH-196.md §5）。三条尺由此换向：
#   ① lines **不许漂**——批 192 走"带 numstat 出处的归因放行"（坑 637），本批改成**恒等式**
#      （facts.lines == baseline.lines == 锚）；src 只要动一行这条就当场上红，这正是本批要的闸。
#   ② 基线漂键白名单从三条收缩到两条（head + fqn_vector_verify_coverage）；lines 出现即 FATAL。
#   ③ 工件**不重建**（K1 未触发）⇒ 本腿钉"起点工件未漂"三枚现值撞批 192 收盘锚，而不是重建后的 Δ。
# 面树时间尺与指纹盘的漂动件仍非零（本批 = main.cj 改 + t_sshsess196.cj 新增）⇒ 逐条归因那条沿用。
#
# ── 保留的纪律闸 ──
#   root 守卫先于一切副作用（坑 179③/529）、落点自证（坑 656）、flock + busy 互斥（坑 435/454/563）、
#   [SELFTEST] 行首锚拒采信（坑 489/659）、判定行逐行 tee + 落盘验（坑 561/580）、
#   三账/四面/面树双尺、order191 九臂现盘自洽 + 牙串、全量三轮基数现取、单面冒烟恒等式、
#   归档不覆盖（坑 528）、判定行「先冻结再逐段反抽」（坑 662/669：一条 sed 最多 9 组）。
#
# ── 本批新立的三条闸（写它的理由）──
#   A. §0 src 零字节**双尺**：git diff --numstat 对 src 的增、删两侧必须同时为 0（净额为 0 不够，
#      +6/-6 也是 0），再叠一把 ssh.cj 现盘 sha12 撞批 192 锚——反证腿的注入若没还原净，
#      只靠 git 一把尺时"改动集"和"锚"指向同一处，容易互相圆过去（坑 668 同族）。
#   B. §1b lines 恒等式（取代归因放行）：见上①。
#   C. §4 消费 teeth196a.log 时把 R4（注释诱饵，预期零红）与 R1/R2/R3（预期有红）**分尺**处理，
#      红条数统一用 grep -c . 而非 wc -l（诱饵臂的 .red 是一个裸换行，wc -l 会把零红数成一红）。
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
LOG=$O/step196.log
EXPECT=${STEP196_EXPECT:-/home/zen/cjtmp}
case "$O" in
  "$EXPECT"/*) : ;;
  *) echo "FATAL 落点越界（坑 656）O=$O 不在前缀 $EXPECT 内；沙箱跑请同行前缀赋值 G=… 或 STEP196_EXPECT=…"; exit 1 ;;
esac
# ---- 守卫③：并发互斥（flock + busy 双闸，坑 435）----
exec 9>/tmp/step196.lock
flock -n 9 || { echo "FATAL 已有另一条 step196 持锁 ⇒ 坑 435 不许并发"; exit 1; }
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
echo "$RID" > "$O/step196.rid"
DONE=0
trap 'rc=$?; [ "$DONE" = 1 ] || echo "STEP196: NEEDS-LOOK rid=$RID (异常退出 rc=$rc @$(date +%T)，判定行由 trap 兜底，坑 561/580)"' EXIT

REPO=${REPO:-/home/zen/MiaoMeng/miaomeng}
GG=$REPO/tools/refactor-gate/gate
REC=$REPO/tools/refactor-gate/records
GST=$REPO/tools/refactor-gate/stage
VFACEROOT=${VFACEROOT:-/home/zen/MiaoMeng/verify}
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

# ---- 期望锚（出处逐条注明；判定行只插值实测值，坑 648①）----
BASE=${STEP196_BASE:-c869fc9}              # 批 192 收盘提交④ = 本批改动起点（AGENTS 批 192 收盘锚）
TUN=$REPO/src/tunnel/tunnel.cj
WANT_TLSHA=${WANT_TLSHA:-581983240380}     # tunnel.cj sha256-12（批 189 起未漂）
WANT_TLINES=${WANT_TLINES:-1337}
WANT_NPUB=${WANT_NPUB:-6}
WANT_LOCK=${WANT_LOCK:-730}
WANT_TLOCK=${WANT_TLOCK:-25}
WANT_LD=${WANT_LD:-0}                       # S_lockdial 基线 0（批 187 起）⇒ 新增即红
SHA185=${SHA185:-aff532c3dbb6}              # 旧面 185A（批 183 起未漂）
SHA189=${SHA189:-59634405ec69}              # 旧面 189A（批 187 起未漂）
SHA190=${SHA190:-756aa1daa8a8}              # 旧面 190A（批 188 起未漂）
SHA195=${SHA195:-63851cb005cf}              # 旧面 195A（批 192 起未漂）⇒ 本批起列入四面账
FACE196=$VFACEROOT/src/t_sshsess196.cj      # 新面（本批唯一新面件）
MAIN196=$VFACEROOT/src/main.cj              # 注册位
SHA196_WANT=${SHA196_WANT:-5f0768c231d8}    # 196A sha256-12（本批现取；改面必换）
WANT196=${WANT196:-12}                      # 196A 执行态判据数（§1d 与面文件实计撞一次）
WANT_GROUPS=${WANT_GROUPS:-3/4/2/3}         # 分组尺：premise 3／fail 4／count 2／close 3
MAIN_PRE=${MAIN_PRE:-1232}                  # main.cj 注册前（对照侧 = $O/main.cj.b193pre）
MAIN_POST=${MAIN_POST:-1246}                # main.cj 注册后 = 1232 + 冒烟块 13 + 全量尾巴 1
WANT_LINES=${WANT_LINES:-128090}            # 批 192 收盘 lines 锚：本批 src 零字节 ⇒ 恒等不许漂
SRC1=src/adapter/outbound/ssh.cj            # 本批 src 侧**零改动**；该件是 teeth196a 的注入对象
WANT_SSH_SHA=${WANT_SSH_SHA:-e99405d5895e}  # ssh.cj 起点 sha12（还原自证的锚）
WANT_SSH_LINES=${WANT_SSH_LINES:-244}
WANT_COVVEC=${WANT_COVVEC:-netip.Addr}      # 本批唯一允许漂移的 FQN 覆盖向量（§1c 现算复算）
WANT_COVD=${WANT_COVD:-1}                   # 该向量允许的文件数漂量 == 本批新增面件数
WANT_KEYS=${WANT_KEYS:-"fqn_vector_verify_coverage head"}   # 两条（批 192 是三条，lines 已剔出白名单）
ART_CORE=${ART_CORE:-e1b6d1592344}          # 批 192 收盘工件锚（本批不重建 ⇒ 必须撞平）
ART_CLI=${ART_CLI:-2467ce90adaf}
ART_WRAP=${ART_WRAP:-329280dcb2f1}
ART_CORE_SZ=${ART_CORE_SZ:-25463120}        # 批 192 收盘字节数锚（Δ 必须为 0）
ART_CLI_SZ=${ART_CLI_SZ:-25628416}
ART_WRAP_SZ=${ART_WRAP_SZ:-550}
ARTDIR=${ARTDIR:-/home/zen/MiaoMeng/artifacts/beta1}
ORDER_N=${ORDER_N:-9}                       # order191 臂数（§3 与驱动实测交叉）
TE_N=${TE_N:-8}                             # 牙串条数（冻结 5 + 追加 3）
TE_SHA_WANT=${TE_SHA_WANT:-c180609b2f4e}
EXPECT_FULL=${EXPECT_FULL:-15691}           # 15679 + 12；只做交叉，判定用现取
SELF=${STEP196_SELFTEST:-0}
case "$SELF" in 0|1) : ;; *) die "STEP196_SELFTEST=[$SELF] 只许 0/1（设 1 跳互斥等待并给日志打 [SELFTEST] 标，坑 489）" ;; esac

# ---- 判定行模板与抽取尺：单一出处 + 开局自校（新认坑 672，批 192 r2 实测）------------------
# 反抽尺写坏的方向是「恒红」，而本腿的重活排在后面（重建 + 全量三轮），坏到最后 30 分钟才炸。
# 所以：判定行由 $JTMPL 一处 printf 生成，抽取式 P0..P8 一处定义，开局就用**同一组占位值**把
# 「jbuild 出样板行 -> jextract 抽回来」跑一遍往返，抽出串必须与入参逐字相等；不等即 FATAL，
# 两秒钟红掉。这样改文案必然同时改到样本（样本由同一模板生成），自校不会退化成测旧尺（坑 640）。
JTMPL='STEP196: OK 改动集现取 %s 件（src 侧 %s 件，提交界 %s／未提交在算）｜src 零字节三把尺 +%s/-%s 且 %s 现盘 %s 撞锚 lines %s->%s（漂动集合 %s 各自带归因）｜三账 %s/%s/%s 零动｜四面 sha 不换 %s/%s/%s/%s｜新面 196A %s 执行态 %s 条 分组 %s 行数 %s｜注册 冒烟 %s 调用点 %s main %s->%s 行｜面树 %s 件时间尺漂动 %s 件全归因、指纹新增 %s 改面 %s、起点盘 %s｜order191 %s 臂 %s/%s/%s 两侧同字节 牙串 %s 条 %s｜teeth196a %s 臂 红条数 %s/%s/%s 零红臂 %s 互异 %s/3 探针 %s 还原撞现盘｜工件起点未漂 %s/%s/%s｜全量三轮 pass=%s/轮 fail=0（基数 %s+净增 %s）'
jbuild(){ printf "$JTMPL" "$@"; }
P0='s/^STEP196: OK 改动集现取 ([0-9]+) 件（src 侧 ([0-9]+) 件，提交界 ([0-9a-f]{7})／未提交在算）｜.*/\1 \2 \3/p'
P1='s/^.*｜src 零字节三把尺 \+([0-9]+)\/-([0-9]+) 且 ([A-Za-z0-9_./-]+) 现盘 ([0-9a-f]{12}) 撞锚 lines ([0-9]+)->([0-9]+)（漂动集合 ([A-Za-z0-9_,]+) 各自带归因）｜三账 .*/\1 \2 \3 \4 \5 \6 \7/p'
P2='s/^.*｜三账 ([0-9]+)\/([0-9]+)\/([0-9A-Za-z]+) 零动｜.*/\1 \2 \3/p'
P3='s/^.*｜四面 sha 不换 ([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})｜.*/\1 \2 \3 \4/p'
P4='s/^.*｜新面 196A ([0-9a-f]{12}) 执行态 ([0-9]+) 条 分组 ([0-9]+\/[0-9]+\/[0-9]+\/[0-9]+) 行数 ([0-9]+)｜.*/\1 \2 \3 \4/p'
P5='s/^.*｜注册 冒烟 ([0-9]+) 调用点 ([0-9]+) main ([0-9]+)->([0-9]+) 行｜.*/\1 \2 \3 \4/p'
P6='s/^.*｜面树 ([0-9]+) 件时间尺漂动 ([0-9]+) 件全归因、指纹新增 ([0-9]+) 改面 ([0-9]+)、起点盘 (SAME|新建固化)｜.*/\1 \2 \3 \4 \5/p'
P7='s/^.*｜order191 ([0-9]+) 臂 ([0-9]+)\/([0-9]+)\/([0-9]+) 两侧同字节 牙串 ([0-9]+) 条 ([0-9a-f]{12})｜.*/\1 \2 \3 \4 \5 \6/p'
P8='s/^.*｜teeth196a ([0-9]+) 臂 红条数 ([0-9]+)\/([0-9]+)\/([0-9]+) 零红臂 ([0-9]+) 互异 ([0-9]+)\/3 探针 ([0-9]+) 还原撞现盘｜.*/\1 \2 \3 \4 \5 \6 \7/p'
P9='s/^.*｜工件起点未漂 ([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})｜全量.*/\1 \2 \3/p'
P10='s/^.*｜全量三轮 pass=([0-9]+)\/轮 fail=0（基数 ([0-9]+)\+净增 ([0-9]+)）$/\1 \2 \3/p'
jextract(){ local L=$1
  { sed -nE "$P0" <<<"$L"; sed -nE "$P1" <<<"$L"; sed -nE "$P2" <<<"$L"; sed -nE "$P3" <<<"$L"
    sed -nE "$P4" <<<"$L"; sed -nE "$P5" <<<"$L"; sed -nE "$P6" <<<"$L"; sed -nE "$P7" <<<"$L"
    sed -nE "$P8" <<<"$L"; sed -nE "$P9" <<<"$L"; sed -nE "$P10" <<<"$L"; } | tr '\n' ' ' | sed 's/ *$//'
}
# 样板入参：49 个无空格、无百分号的词元（有 % 会撞 printf 的格式位）
DJ=(14 0 c869fc9 0 0 src/adapter/outbound/ssh.cj e99405d5895e 128090 128090 fqn_vector_verify_coverage,head \
    730 25 0 aff532c3dbb6 59634405ec69 756aa1daa8a8 63851cb005cf \
    5f0768c231d8 12 3/4/2/3 275 1 2 1232 1246 \
    136 2 1 1 SAME 9 9 9 0 8 c180609b2f4e 4 8 6 3 0 3 0 \
    e1b6d1592344 2467ce90adaf 329280dcb2f1 15691 15679 12)
NDJ=${#DJ[@]}
[ "$NDJ" = 49 ] || die "样板词元实测 $NDJ ≠ 49（尺=数组长度）⇒ 与模板的 %s 位数不一致"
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
[ "$NSEGD" = 11 ] || die "样板行段数实测 $NSEGD ≠ 11（尺=awk -F'｜' NF）⇒ 段数锚与判定行结构脱钩（坑 648②）"
[ "$NDJ" = "$(printf "%s" "$JTMPL" | grep -o "%s" | wc -l)" ] || die "自校后再数一遍 %s 位数与样板词元数不等（$NDJ）⇒ 尺与模板在自校之后又动了（坑 648①）"
say "  判定行往返自校：模板 %s 位数=$NDJ、样板 $NDJ 词元经 jbuild->jextract 逐字回环（段数 $NSEGD/11、首个差异位无）（坑 672）"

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
say "== 0) 改动集现取 + src 零字节三把尺 + 交付件点名（尺=git diff --name-only HEAD 并 status --porcelain 去重）=="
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
[ "$N_SRC" = 0 ] || die "src 侧改动件实测 $N_SRC 件（尺=^src/ 前缀计数）≠ 0 ⇒ 本批主张「src 零字节」塌了：$(printf '%s\n' "$CHGLIST" | grep '^src/' | tr '\n' ' ')"
[ "$SRC1_IN" = 0 ] || die "改动集里出现 $SRC1（尺=grep -cxF 整行）⇒ teeth196a 的注入没还原净（坑 561），或本批真动了 src ⇒ 工件必须重建、本链轻链分型作废"
[ "$TUN_IN" = 0 ] || die "改动集里出现 tunnel.cj ⇒ 本批不动热路径的主张作废，须重跑 order191 与快照盘"
# 交付件只点名「本腿开跑时就必须在盘」的两件：反证腿与本腿。close196/art196 排在后面，
# 在这里要求它们等于拿后置件给前置腿记绿（坑 649 的顺序耦合，批 192 已认）。
DELIV=( tools/refactor-gate/gate/teeth196a.sh tools/refactor-gate/gate/step196.sh )
NDEL=0; DMISS=""
for f in "${DELIV[@]}"; do
  grep -qxF "$f" <<<"$CHGLIST" || DMISS="$DMISS $f"
  NDEL=$((NDEL + 1))
done
NDLV=${#DELIV[@]}
[ -z "$DMISS" ] || die "本批交付件在改动集里缺点名：$DMISS（尺=grep -qxF 整行于 git 并集；数组长度实测 $NDLV）"
say "  HEAD=$HEAD7 起点=$BASE｜改动集 $NCHG 件（src 侧 $N_SRC 件，本批主张 0）｜交付件点名 $NDEL/$NDLV"
printf '%s\n' "$CHGLIST" | sed 's/^/    /' | tee -a "$LOG"
# 第二把尺：src 整树的 numstat，增、删两侧**同时**为 0。只看净额会放过 +6/-6 这种搬行形
#（批 192 的归因放行是"允许漂 + 必须可归因"，本批换向成"根本不许漂"，坑 637）。
NUMSTAT=$(git -C "$REPO" diff --numstat "$BASE" -- src)
NADD=$(awk '{a+=$1} END{print a+0}' <<<"$NUMSTAT"); NSUB=$(awk '{b+=$2} END{print b+0}' <<<"$NUMSTAT")
chknum NADD "$NADD"; chknum NSUB "$NSUB"
{ [ "$NADD" = 0 ] && [ "$NSUB" = 0 ]; } || die "src 侧 numstat 实测 +$NADD/-$NSUB ≠ 0/0（尺=git diff --numstat $BASE -- src 两列分别求和）⇒ src 零字节作废，本链分型与工件账都要重写"
NET=$((NADD - NSUB))
# 第三把尺：注入件现盘撞批 192 锚。与 git 两条不同源（sha 只看内容，git 还看索引状态），
# 反证腿没还原净时第一把尺可能因为改动未提交而表现不同形（坑 668 同族）。
[ -s "$REPO/$SRC1" ] || die "读不到 $REPO/$SRC1（坑 536）⇒「注入已还原净」没有被测件"
SSH_NOW=$(sha12_of "$REPO/$SRC1"); SSH_LN=$(wc -l < "$REPO/$SRC1")
chkhex SSH_NOW "$SSH_NOW"
{ [ "$SSH_NOW" = "$WANT_SSH_SHA" ] && [ "$SSH_LN" = "$WANT_SSH_LINES" ]; } \
  || die "$SRC1 现盘 ${SSH_LN}行/$SSH_NOW ≠ 批 192 锚 ${WANT_SSH_LINES}行/$WANT_SSH_SHA（尺=sha256-12 现算 与 wc -l）⇒ 反证腿注入未还原净（坑 561）"
say "  src 零字节三把尺：改动集 ^src/ 计数 $N_SRC｜numstat +$NADD/-$NSUB 净额 $NET｜$SRC1 现盘 ${SSH_LN}行/$SSH_NOW 撞锚 ${WANT_SSH_LINES}行/$WANT_SSH_SHA"

# ============================================================================
say "== 1) 三账零动 + tunnel.cj 零改 + 四面 sha 不换（全部现取；195A 自本批起列入旧面账）=="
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
for pair in "t_realnest185.cj:$SHA185" "t_matchlock189.cj:$SHA189" "t_snapshot190.cj:$SHA190" "t_delay195.cj:$SHA195"; do
  fn=${pair%%:*}; want=${pair##*:}
  fp=$(find "$VFACEROOT/src" -name "$fn" | head -1)
  [ -n "$fp" ] && [ -s "$fp" ] || die "面树找不到 $fn（坑 536）⇒「sha 不换」没有被测对象"
  got=$(sha12_of "$fp")
  [ "$got" = "$want" ] || miss="$miss 旧面 $fn sha $got ≠ 锚 $want ⇒ 本批主张旧面零字节"
  FACE_GOT+=("$got")
done
say "  三账现取：lock_total=$LOCK_GOT tunnel.lock=$TLOCK_GOT 发布点=$NPUB_GOT｜tunnel.cj ${TLINES_GOT}行/$TSHA_GOT"
say "  四面 sha 现取（尺=sha256sum 前 12）：185A=${FACE_GOT[0]} 189A=${FACE_GOT[1]} 190A=${FACE_GOT[2]} 195A=${FACE_GOT[3]}"
[ "${#FACE_GOT[@]}" = 4 ] || die "旧面实测 ${#FACE_GOT[@]} 张 ≠ 4（尺=循环数组长度）⇒ 面数账与判定行段位不一致（坑 648②）"

say "== 1b) S_lockdial 两路现取（facts 重采 × baseline.json；站点账基线 0 ⇒ 新增即红）=="
FR=$O/facts.196.json
bash "$G/run_gate.sh" facts 196 >"$O/step196.facts.out" 2>&1 || die "facts 重采失败（$(tail -2 "$O/step196.facts.out" | tr '\n' ' ')）⇒ §1b 没有读数"
[ -s "$FR" ] || die "facts.196.json 缺失/零字节（坑 536）"
[ -s "$O/baseline.json" ] || die "读不到 $O/baseline.json（坑 536）⇒ 基线对照断了"
chown zen:zen "$FR" "$O/facts.196.err" 2>/dev/null
LD_GOT=$(python3 - "$FR" "$O/baseline.json" "$WANT_LD" "$LOCK_GOT" "$WANT_LINES" 2>"$O/step196.ld.err" <<'PY'
import json, sys
f = json.load(open(sys.argv[1], encoding="utf-8"))
b = json.load(open(sys.argv[2], encoding="utf-8"))
want_ld, want_lock, want_lines = int(sys.argv[3]), int(sys.argv[4]), int(sys.argv[5])
for src, d in (("facts196", f), ("baseline", b)):
    assert "lockdial_total" in d and "lockdial_sites" in d and "lock_total" in d and "lines" in d, \
        "%s 缺 lockdial/lock_total/lines 键 ⇒ 不是 50 键口径的采集件（坑 636）" % src
assert f["lockdial_total"] == b["lockdial_total"] == want_ld, \
    "lockdial_total 两路 facts=%s baseline=%s ≠ 锚 %s" % (f["lockdial_total"], b["lockdial_total"], want_ld)
assert f["lockdial_sites"] == [] and b["lockdial_sites"] == [], \
    "站点账非空 facts=%s ⇒ S_lockdial 基线 0，新增即红（AGENTS 批 187 起）" % (f["lockdial_sites"],)
assert f["lock_total"] == b["lock_total"] == want_lock, \
    "lock_total 三向不等 树侧=%s facts=%s baseline=%s" % (want_lock, f["lock_total"], b["lock_total"])
# 本批 src 零字节 ⇒ lines 走**恒等式**（批 192 是"漂量==numstat 净额"的归因放行，方向相反）
assert f["lines"] == b["lines"] == want_lines, \
    "lines 三向不等 树侧锚=%s facts=%s baseline=%s ⇒ 本批主张 src 零字节，图账不许漂（坑 637 换向）" % (
        want_lines, f["lines"], b["lines"])
print(f["lockdial_total"])
PY
) || { [ -s "$O/step196.ld.err" ] && sed 's/^/    /' "$O/step196.ld.err" | tee -a "$LOG"; die "§1b 断言不过（原文见上，$O/step196.ld.err）"; }
LINES_NEW=$(python3 -c "import json,sys;print(json.load(open(sys.argv[1]))['lines'])" "$FR")
LINES_BASE=$(python3 -c "import json,sys;print(json.load(open(sys.argv[1]))['lines'])" "$O/baseline.json")
say "  S_lockdial total=$LD_GOT 站点账空（尺=facts.196×baseline 两路 python 交叉）｜lines 恒等 $LINES_BASE == $LINES_NEW == 锚 $WANT_LINES（尺=基线键 × facts 键，src 零字节）"
[ "$LINES_BASE" = "$LINES_NEW" ] || die "两条 lines 读数不等（$LINES_BASE vs $LINES_NEW）⇒ 两把尺不同源，恒等式是假话（坑 668）"

say "== 1c) 逐键比对：基线 50 键只许**两条**漂，且每条自带归因（白名单收缩一条 = 本批真正的闸，坑 637/661）=="
# 两条各自的主张：head 是环境快照键，只许与现取 HEAD 等值（#182/TODO-M1 口径未拍板 ⇒ 只回显不并账，坑 661）；
# fqn_vector_verify_coverage 的漂必须由**本批新增面件**供养，且用 gate.py:377 的同一个 token 在现盘复算撞平
#（坑 640：换口径的尺不算同一把尺）。第三条 lines 在批 192 是白名单成员，本批**移出**并反向钉成恒等式。
C1=$(python3 - "$FR" "$O/baseline.json" "$HEAD7" "$FACE196" "$WANT_COVVEC" "$WANT_COVD" 2>"$O/step196.keys.err" <<'PY'
import json, os, re, sys
f = json.load(open(sys.argv[1], encoding="utf-8"))
b = json.load(open(sys.argv[2], encoding="utf-8"))
head, face196 = sys.argv[3], sys.argv[4]
vec, vecd = sys.argv[5], int(sys.argv[6])
ALLOW = {"head", "fqn_vector_verify_coverage"}
diff = sorted(k for k in b if f.get(k) != b[k])
extra = [k for k in diff if k not in ALLOW]
assert not extra, "白名单外还在漂：%s（尺=基线 %d 键逐键比对 facts.196）⇒ src 零字节而图账动了别的键，先归因再入库" % (extra, len(b))
assert "lines" not in diff and f["lines"] == b["lines"], \
    "lines 竟出现在漂动集合里（facts=%s baseline=%s）⇒ 本批主张 src 零字节（批 192 允许它带 numstat 出处漂）" % (
        f["lines"], b["lines"])
assert f["head"] == head, "facts.head=%s ≠ 现取 git rev-parse --short HEAD=%s ⇒ head 键只在与真 HEAD 等值时才许漂（坑 661）" % (f["head"], head)
cf, cb = f["fqn_vector_verify_coverage"], b["fqn_vector_verify_coverage"]
assert "_error" not in cf, "coverage 采集成 _error（verify src 没找到）⇒ g3 会退回 WARN，这条键的绿作废"
moved = sorted(k for k in (set(cf) | set(cb)) if cf.get(k, {}).get("files") != cb.get(k, {}).get("files"))
assert moved == [vec], "漂的向量实测 %s ≠ [%s]（尺=按向量比 files 计数）⇒ 与本批主张不一致" % (moved, vec)
assert cf[vec]["files"] - cb[vec]["files"] == vecd, \
    "%s 向量漂量 %s ≠ %s（尺=files 计数差）" % (vec, cf[vec]["files"] - cb[vec]["files"], vecd)
vdir = os.path.dirname(os.path.abspath(face196))
pat = re.compile(r"\b%s\b" % vec.split(".")[-1])           # gate.py:377 的 token 口径（末段词 + 词边界）
hits = sorted(fn for fn in os.listdir(vdir) if fn.endswith(".cj")
              and pat.search(open(os.path.join(vdir, fn), encoding="utf-8", errors="replace").read()))
assert len(hits) == cf[vec]["files"], \
    "复算命中 %d 件 ≠ facts 报的 %d 件 ⇒ 尺与采集层脱钩（坑 640）" % (len(hits), cf[vec]["files"])
assert os.path.basename(face196) in hits, "本批新增面件 %s 没被该 token 命中 ⇒ +1 不是它带来的，归因断链" % face196
ks = " ".join(sorted(diff))                          # 打印形必须与 $WANT_KEYS 同（空格串），list repr 会让 §1c 自撞
print("漂键集合实测 %s（白名单两条各自带归因，lines 已移出）｜head 现取等值 %s｜%s 向量 %s->%s 由新增面件 %s 供养（复算 %d 件同值）" % (
    ks, head, vec, cb[vec]["files"], cf[vec]["files"], os.path.basename(face196), len(hits)))
PY
) || { [ -s "$O/step196.keys.err" ] && sed 's/^/    /' "$O/step196.keys.err" | tee -a "$LOG"; die "§1c 归因不过（原文见上，$O/step196.keys.err）"; }
KB=$(python3 -c "import json;print(len(json.load(open('$O/baseline.json'))))")
[ "$KB" = 50 ] || die "基线键数实测 $KB ≠ 50（尺=json 键计数）⇒ 入库形制破了（坑 636）"
[ "$(printf '%s\n' "$C1" | grep -c .)" = 1 ] || die "§1c 摘要多行（实测 $(printf '%s\n' "$C1" | grep -c .) 行）⇒ 判定串会错位（坑 648②）"
KEYDIF=$(sed -nE 's/^漂键集合实测 ([A-Za-z0-9_ ]+)（白名单.*/\1/p' <<<"$C1")
[ -n "$KEYDIF" ] || die "§1c 摘要抽不出漂键集合（[$C1]）⇒ 摘要形与尺脱钩（坑 648②）"
[ "$KEYDIF" = "$WANT_KEYS" ] || die "漂键集合实测 [$KEYDIF] ≠ 本批声明 [$WANT_KEYS]（尺=python sorted 空格拼接 + sed 整行锚）⇒ 白名单自己漂了，先归因再入库（坑 661）"
say "  $C1"

say "== 1e) 工件起点未漂（本批 src 零字节 ⇒ K1 未触发，三枚现值必须撞平批 192 收盘锚）=="
for pair in "harbor-core-linux-x86_64:$ART_CORE:$ART_CORE_SZ" \
            "miaomeng-cli-linux-x86_64:$ART_CLI:$ART_CLI_SZ" \
            "miaomeng-cli:$ART_WRAP:$ART_WRAP_SZ"; do
  fn=${pair%%:*}; rest=${pair#*:}; want=${rest%%:*}; wantsz=${rest##*:}
  fp=$ARTDIR/$fn
  [ -s "$fp" ] || die "读不到工件 $fp（坑 536）⇒「起点未漂」没有被测件"
  gs=$(sha12_of "$fp"); gsz=$(stat -c%s "$fp")
  { [ "$gs" = "$want" ] && [ "$gsz" = "$wantsz" ]; } \
    || die "工件 $fn 现值 ${gsz}B/$gs ≠ 批 192 锚 ${wantsz}B/$want（尺=sha256-12 与 stat -c%s）⇒ 本批没动 src 却换了工件，先归因（坑 637/649）"
  case "$fn" in
    harbor-core*) AC_CORE=$gs ;;
    miaomeng-cli-linux*) AC_CLI=$gs ;;
    *) AC_WRAP=$gs ;;
  esac
done
say "  工件起点账（尺=sha256-12 + stat 逐枚现取）：core=$AC_CORE cli=$AC_CLI wrapper=$AC_WRAP 三枚与批 192 锚逐字撞平 ⇒ 本批不重建（K1 未触发）"

say "== 1d) 新面 196A 登记：sha12 + 执行态判据数 + 分组尺 3/4/2/3 + main.cj 注册双尺 =="
[ -s "$FACE196" ] || die "新面件 $FACE196 缺失/零字节（坑 536）⇒ PLUS 没有出处"
SHA196_GOT=$(sha12_of "$FACE196"); FLINES=$(wc -l < "$FACE196")
[ "$FLINES" = 275 ] || miss="$miss 196A 行数实测 $FLINES ≠ 锚 275（尺=wc -l；分组尺与恒等式基数都按这一版面数过）"
[ "$SHA196_GOT" = "$SHA196_WANT" ] || miss="$miss 196A sha12 现取 $SHA196_GOT ≠ 锚 $SHA196_WANT ⇒ 面在本腿开跑后又改过，判定串作废（坑 631）"
N_STATIC=$(grep 'check("ssh196/' "$FACE196" | grep -vc 'parse-config')
N_TOTAL=$(grep -c 'check("ssh196/' "$FACE196")
[ "$N_STATIC" = "$WANT196" ] || die "196A 执行态判据实计 $N_STATIC ≠ 锚 $WANT196（尺=grep 'check(ssh196/' 剔 parse-config）⇒ 恒等式基数与面不一致（坑 648①）"
G0N=$(grep -c 'check("ssh196/premise-' "$FACE196")
G1N=$(grep -c 'check("ssh196/fail-' "$FACE196")
G2N=$(grep -c 'check("ssh196/count-' "$FACE196")
G3N=$(grep -c 'check("ssh196/close-' "$FACE196")
GSUM=$((G0N + G1N + G2N + G3N))
{ [ "$G0N" = 3 ] && [ "$G1N" = 4 ] && [ "$G2N" = 2 ] && [ "$G3N" = 3 ]; } \
  || miss="$miss 分组尺实测 $G0N/$G1N/$G2N/$G3N ≠ 锚 $WANT_GROUPS（尺=按判据名前缀 grep -c）"
[ "$GSUM" = "$N_STATIC" ] || miss="$miss 四组合计 $GSUM ≠ 执行态判据 $N_STATIC ⇒ 有判据没落进任何组（尺=前缀计数求和）"
# 注册位：冒烟块 1 处 + 全量尾巴 1 处；只写冒烟块而漏全量尾巴 = 面在套跑里根本没跑（假绿账）
N_SMOKE=$(grep -cF 'VERIFY_ONLY") == "196A"' "$MAIN196")
N_CALL=$(grep -cF '    tSshSess196()' "$MAIN196")
[ "$N_SMOKE" = 1 ] || miss="$miss main.cj 的 196A 冒烟块实测 $N_SMOKE ≠ 1（尺=grep -cF 字面锚）"
[ "$N_CALL" = 2 ] || miss="$miss main.cj 里 tSshSess196() 调用点实测 $N_CALL ≠ 2（冒烟块 + 全量尾巴各 1，尺=grep -cF 行首缩进锚）"
# 注册前后两把尺：对照侧是开工前的 main.cj 备份（坑 528 只建不改）。只钉"注册后行数"会放过
# "在别处顺手删了几行、再加回来凑数"这种形（坑 662 同族）。
PREBK=$O/main.cj.b193pre
[ -s "$PREBK" ] || die "缺批 193 开工前的 main.cj 备份 $PREBK（坑 528/536）⇒ 注册尺没有对照侧"
MAIN_PRE_GOT=$(wc -l < "$PREBK"); MAIN_LN=$(wc -l < "$MAIN196")
[ "$MAIN_PRE_GOT" = "$MAIN_PRE" ] || die "对照侧实测 ${MAIN_PRE_GOT} 行 ≠ 锚 $MAIN_PRE（尺=wc -l 于备份件）⇒ 它不是开工前那一版（坑 652）"
{ [ "$MAIN_LN" = "$MAIN_POST" ] && [ "$((MAIN_PRE_GOT + 13 + 1))" = "$MAIN_LN" ]; } \
  || miss="$miss main.cj 现盘 $MAIN_LN 行 ≠ 锚 $MAIN_POST（净增须 == 冒烟块 13 + 全量尾巴 1，实测 $MAIN_PRE_GOT+14）（尺=wc -l）"
[ "$MAIN196" -nt "$PREBK" ] || miss="$miss main.cj 不比其开工前备份新（尺=-nt）⇒ 注册没落盘，两把行数尺在测同一份旧文（坑 638）"
say "  196A 账（尺全现取）：sha12=$SHA196_GOT 行数=$(wc -l < "$FACE196") 静态 $N_TOTAL 条／执行态 $N_STATIC 条 分组 $G0N/$G1N/$G2N/$G3N 合计 $GSUM｜注册 冒烟块 $N_SMOKE 调用点 $N_CALL｜main $MAIN_PRE_GOT->$MAIN_LN 行"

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
VF_DEL=( "src/main.cj" "src/t_sshsess196.cj" )
NDV=${#VF_DEL[@]}
HIT=0; VMISS=""
for rel in "${VF_DEL[@]}"; do
  grep -qxF "$VFACEROOT/$rel" <<<"$DRIFTLIST" && HIT=$((HIT + 1)) || VMISS="$VMISS $rel"
done
[ "$HIT" = "$NDV" ] || miss="$miss 归因清单里有件没被时间尺抓到：$VMISS（命中 $HIT/$NDV，尺=清单逐条 grep -qxF 于漂动件集）⇒ 它 mtime 没跟上批 = 改动没落盘"
EXTRA=$(comm -23 <(printf '%s\n' "$DRIFTLIST") <(printf '%s\n' "${VF_DEL[@]/#/$VFACEROOT/}" | LC_ALL=C sort))
NEXTRA=$(printf '%s\n' "$EXTRA" | grep -c .)
[ "$NEXTRA" = 0 ] || miss="$miss 时间尺抓到 $NEXTRA 件**未登记**的漂动：$(echo "$EXTRA" | tr '\n' ' ')（尺=comm -23 漂动集 减 归因清单）⇒ 清单不全 = 起点盘漏件（假白名单）"
VTMP=$O/faces.step196.now
: > "$VTMP"
while read -r f; do printf '%s  %s\n' "$(sha256sum < "$f" | cut -c1-12)" "$f" >> "$VTMP"; done < <(find "$VROOT_SRC" -name '*.cj' | LC_ALL=C sort)
VFP=$O/faces.pre195.txt
[ -s "$VFP" ] || die "缺批 191 起点盘 $VFP（坑 528/536）⇒ 指纹尺没有对照侧，不许只靠时间尺记绿"
NEWONLY=$(comm -13 <(awk '{print $2}' "$VFP" | LC_ALL=C sort) <(awk '{print $2}' "$VTMP" | LC_ALL=C sort))
NN=$(printf '%s\n' "$NEWONLY" | grep -c .)
CHANGED=$(join -1 2 -2 2 <(LC_ALL=C sort -k2 "$VFP") <(LC_ALL=C sort -k2 "$VTMP") | awk '$2!=$3{print $1}' | LC_ALL=C sort)
NC=$(printf '%s\n' "$CHANGED" | grep -c .)
ALLOWED=$(printf '%s\n' "${VF_DEL[@]/#/$VFACEROOT/}" | LC_ALL=C sort)
OFFDISK=$(comm -23 <( { printf '%s\n' "$NEWONLY"; printf '%s\n' "$CHANGED"; } | LC_ALL=C sort ) <<<"$ALLOWED")
NOFF=$(printf '%s\n' "$OFFDISK" | grep -c .)
[ "$NOFF" = 0 ] || miss="$miss 指纹盘有 $NOFF 件漂离不在归因清单：$(echo "$OFFDISK" | tr '\n' ' ')（尺=comm 现取，新增 $NN / 改面 $NC）"
[ "$NN" = 1 ] && [ "$NC" = 1 ] || miss="$miss 指纹盘漂离实测 新增 $NN 件／改面 $NC 件 ≠ 1/1（尺=comm -13 与 join 后按 sha 列不等计数）⇒ 与本批主张（新增 t_ssh196 + 改 main）不符"
V196=$O/faces.pre196.txt
if [ -s "$V196" ]; then
  cmp -s "$VTMP" "$V196" || miss="$miss 本批起点盘 $V196 与现取盘不等（差异 $(cmp -l "$VTMP" "$V196" 2>/dev/null | wc -l) 字节）⇒ 起点盘被中途改过（坑 528 只建不改）"
  VST=SAME
else
  VDRIFT_OK=0; [ "$NOFF" = 0 ] && [ "$NDRIFT" = "$NDV" ] && VDRIFT_OK=1
  [ "$VDRIFT_OK" = 1 ] || die "两把尺已红（漂动 $NDRIFT 件 / 未登记漂离 $NOFF 件）而起点盘缺失 ⇒ 没有资格固化本批锚（坑 528/646）"
  cp -p "$VTMP" "$V196"; VST=新建固化
fi
say "  面树账（双尺现取）：.cj $VFILES 件／面件 $VFACE 件｜时间尺自 $BASE（$(date -d "@$FT0" '+%F %T')）漂动 $NDRIFT 件，逐条命中归因清单 $HIT/$NDV，未登记 $NEXTRA"
say "  指纹尺（锚 $VFP $(grep -c . "$VFP") 件 vs 现取 $(grep -c . "$VTMP") 件）：新增 $NN（$NEWONLY）／sha 漂离 $NC（$CHANGED）／未登记 $NOFF｜$V196=$VST"

# ============================================================================
say "== 3) 顺序哨兵现盘自洽（$O/order191.log）+ order191.sh 台架↔仓内同字节（本批未改守卫，只验现盘）=="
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
say "== 4) 面有牙反证现盘（$O/teeth196a.log；本腿只读不重跑）=="
TL=$O/teeth196a.log
[ -s "$TL" ] || die "缺 $TL 或零字节（坑 536）⇒「196A 不是恒绿面」退回纯文字主张（坑 489）"
L0=$(sed -nE 's/^落点 O=([^ ]+) .*/\1/p' "$TL" | head -1)
[ -n "$L0" ] || die "teeth196a.log 抽不出落点行（首行形变了，坑 646）⇒ 无法证明这份痕属于本轮台架"
[ "$L0" = "$O" ] || die "teeth196a.log 的落点是 [$L0] 而本轮 \$O 是 [$O]（尺=整行锚定 + 等值）⇒ 沙箱痕不得作正式证据（坑 656/660）"
nOKt=$(grep -cE '^TEETH196A: OK ' "$TL")
[ "$nOKt" = 1 ] || miss="$miss teeth196a 判定行命中 $nOKt ≠ 1（坑 561）"
# 批 192 r2 实测：一份痕里同时印了「TEETH196A: OK」和「NEEDS-LOOK」，还印了「[RESTORE] FATAL」——
# 只数 OK 行会把这条作废痕记成绿。两句并存＝收尾没通过，本腿必须拒收（坑 561/489）。
nNL=$(grep -cE '^TEETH196A: NEEDS-LOOK' "$TL")
[ "$nNL" = 0 ] || miss="$miss teeth196a.log 含 NEEDS-LOOK 兜底痕 $nNL 行 ⇒ 与判定行并存，本轮作废不得采信（坑 561）"
nRF=$(grep -cE '^\[RESTORE\] FATAL' "$TL")
[ "$nRF" = 0 ] || miss="$miss teeth196a.log 含 [RESTORE] FATAL $nRF 行 ⇒ 还原自证本身红着（sha 或取形），改动集读数不可信（坑 655）"
NT_ARMS_DRV=$(sed -nE "s/^ARMS='([^']*)'/\1/p" "$GG/teeth196a.sh" | tr ' ' '\n' | grep -c .)
[ "$NT_ARMS_DRV" -gt 0 ] || miss="$miss 抽不出 teeth196a.sh 的 ARMS 臂表（坑 646）"
NK=$(ls "$O"/teeth196a.R*.ok 2>/dev/null | wc -l | tr -d ' ')
[ "$NK" = "$NT_ARMS_DRV" ] || miss="$miss 合格臂标记 $NK ≠ 驱动臂数 $NT_ARMS_DRV（尺=ls 计数 × 臂表实测）⇒ 有臂没走完"
JB=$(sed -nE 's/^TEETH196A: OK 臂数 ([0-9]+) .*R1 删早退红 ([0-9]+) 条 \/ R2 假conn红 ([0-9]+) 条 \/ R3 多一轮重试红 ([0-9]+) 条.*pass\+fail==([0-9]+) .*/\1 \2 \3 \4 \5/p' "$TL" | tail -1)
[ -n "$JB" ] || die "判定行反抽不中（尺=sed 整行锚定）⇒ 文案与尺子脱钩，本腿拒绝记绿（坑 648②）"
read -r jNA jR1 jR2 jR3 jW <<<"$JB"
for v in jNA jR1 jR2 jR3 jW; do chknum "$v" "${!v}"; done
[ "$jNA" = "$NT_ARMS_DRV" ] || miss="$miss 判定行臂数 $jNA ≠ 驱动实测 $NT_ARMS_DRV（坑 662）"
[ "$jW" = "$WANT196" ] || miss="$miss 判定行恒等式基数 $jW ≠ 面文件实计 $WANT196（坑 648①）"
# 三条红臂：红条数的**盘上实计**必须撞判定行。计数尺一律 grep -c .（与 teeth 侧同口径，坑 640），
# 不用 wc -l——诱饵臂的 .red 是一个裸换行，wc -l 会把零红数成一红（本批 §C 闸）。
RD=""; RDCNT=""
for t in R1 R2 R3; do
  rf=$O/teeth196a.$t.red
  [ -f "$rf" ] || { miss="$miss 缺 $rf（臂没走完或红集合没落盘，坑 536）"; continue; }
  n=$(grep -c . "$rf")
  [ "$n" -ge 1 ] || miss="$miss $t 红集合实计 $n 条 ⇒ 该臂压根没牙（面恒绿），而判定行说它红（坑 489）"
  RD="$RD $t=$n:$(sha256sum "$rf" | cut -c1-12)"
  RDCNT="$RDCNT $n"
done
[ "$(printf '%s\n' $RDCNT | grep -c .)" = 3 ] || miss="$miss 盘上可读的红集合只有 $(printf '%s\n' $RDCNT | grep -c .) 个 ≠ 3（尺=grep -c . 逐臂）⇒ 有臂没落盘（坑 536）"
read -r r1 r2 r3 <<<"$RDCNT"
{ [ "$r1" = "$jR1" ] && [ "$r2" = "$jR2" ] && [ "$r3" = "$jR3" ]; } \
  || miss="$miss 判定行三臂红条数 [$jR1 $jR2 $jR3] ≠ 盘上 .red 实计 [$r1 $r2 $r3]（尺=grep -c . 逐臂）⇒ 判定行是假话（坑 662/668）"
NU=$(printf '%s\n' $RD | awk '{print $1}' | cut -d: -f2 | sort -u | grep -cE '^[0-9a-f]{12}$')
[ "$NU" = 3 ] || miss="$miss 三臂红集合只有 $NU 种（须 3，尺=同名 .red 的 sha256-12 去重）⇒ 有两条臂由同一处判定供养（坑 640）"
# R4 注释诱饵：teeth 判定行只写"零红"两字（无数值槽），故它的数值预期只由盘上 .red 实计供养——
# 这条**不是**恒真不变量：诱饵臂真红时这里当场红（坑 489 的反向）。
rf4=$O/teeth196a.R4.red
[ -f "$rf4" ] || die "缺 $rf4（诱饵臂没落盘，坑 536）⇒「注释诱饵零红」没有读数，不许凭判定行的文字记绿"
r4=$(grep -c . "$rf4")
[ "$r4" = 0 ] || miss="$miss R4 注释诱饵臂红 $r4 条 ⇒ 面把无谓变动也放大成红（坑 489），四臂表须重做"
# R5 落点探针：记录性观测，但两把尺必须互撞（日志红条数 × 同名 .probe 实计），且零红是本批
# 非牙项设计的**前提**——一旦有落点，工单 §3 的 R3 就该提为恒等式臂，本链的分型要重写（不许静默）。
M5=$(sed -nE 's/^R5: 探针 .*红条数=([0-9]+).*/\1/p' "$TL" | tail -1)
[ -n "$M5" ] || die "抽不出 R5 探针读数（日志首行形变了，坑 646）⇒ 探针没跑就别写进判定行"
chknum M5 "$M5"
PR=$O/teeth196a.R5.probe
[ -f "$PR" ] || die "缺 $PR ⇒ 探针落点件没生成（坑 536）"
p5=$(grep -c . "$PR")
[ "$p5" = "$M5" ] || die "R5 探针两处不一致：日志红条数=$M5 而 .probe 实计 $p5 行（尺=同名件 grep -c .）⇒ 读数被中途改过（坑 648②）"
[ "$M5" = 0 ] || die "R5 落点探针红 $M5 条 ⇒ 工单 §3 的 R3 在本面**有**落点：它必须提为恒等式臂并改 teeth196a 判定行，本批"非牙项"分型作废（坑 638 反向）"
# B 闸：还原自证必须撞**现盘**，不是日志内部自比（坑 668）
RS=$(sed -nE 's/^\[RESTORE\] sha12 ssh=([0-9a-f]{12}) face196=([0-9a-f]{12})（.*/\1 \2/p' "$TL" | tail -1)
read -r rsp rsf <<<"${RS:-NONE NONE}"
NOW_P=$(sha12_of "$REPO/$SRC1")
chkhex rsp "$rsp"; chkhex rsf "$rsf"
[ "$rsp" = "$NOW_P" ] || miss="$miss teeth 还原后 ssh.cj sha $rsp ≠ 本腿现盘 $NOW_P（尺=sha256-12 现算）⇒ 反证腿没还原净，§0 的改动集读数被污染（坑 561/668）"
[ "$NOW_P" = "$SSH_NOW" ] || die "$SRC1 在本腿 §0（$SSH_NOW）与 §4（$NOW_P）之间自己漂了 ⇒ 本腿动了 src（轻链分型作废，坑 561）"
[ "$rsf" = "$SHA196_GOT" ] || miss="$miss teeth 还原后 196A sha $rsf ≠ 现盘 $SHA196_GOT（同上）"
nrr=$(grep -cE '^\[RESTORE\] 重建 success 行数 main=1 verify=1' "$TL")
[ "$nrr" = 1 ] || miss="$miss teeth 收尾重建行数命中 $nrr ≠ 1（尺=grep -cE 行首锚）⇒ 还原后没重建或构建不过（坑 469）"
nrp=$(grep -cE "^\[RESTORE\] 还原后复跑 196A：pass=$WANT196 fail=0 RESULT: PASS" "$TL")
[ "$nrp" = 1 ] || miss="$miss teeth 还原后复跑串命中 $nrp ≠ 1（须 pass=$WANT196 fail=0 RESULT: PASS，尺=grep -cE 整行锚）⇒ 面在还原态不绿"
[ "$TL" -nt "$GG/teeth196a.sh" ] || miss="$miss teeth196a.log 不比仓内 teeth196a.sh 新 ⇒ 臂表改过没重跑（坑 499）"
say "  teeth196a 现盘账：臂 $jNA/$NT_ARMS_DRV 合格标记 $NK｜三臂红条数 $jR1/$jR2/$jR3（盘上实计 $r1/$r2/$r3）红集互异 $NU/3｜诱饵零红 $r4｜探针 $M5（.probe 实计 $p5）｜还原 sha $rsp/$rsf == 现盘 $NOW_P/$SHA196_GOT｜重建与复跑串各 1（$nrr/$nrp）"

# ============================================================================
if [ -n "$miss" ]; then
  say "STEP196 ABORT：前置未就绪 ⇒$miss"
  say "  未执行构建与全量套跑，不得记绿（坑 499/649）"
  exit 1
fi
say "  前置点名通过（改动集 $NCHG 件且 src 侧 $N_SRC 件==0｜交付件 $NDEL/$NDLV 齐｜三账 ${LOCK_GOT}/${TLOCK_GOT}/${LD_GOT} 零动｜tunnel.cj ${TLINES_GOT}行/$TSHA_GOT｜四面 sha 不换｜工件三枚撞平批 192 锚｜196A sha=$SHA196_GOT ${FLINES}行 分组 $G0N/$G1N/$G2N/$G3N 注册 $N_SMOKE/$N_CALL main $MAIN_PRE_GOT->$MAIN_LN｜基线 50 键只漂 [$KEYDIF]（lines 恒等 $LINES_BASE）｜面树双尺漂动 $NDRIFT 件全归因、指纹新增 $NN 改面 $NC｜order191 ${ON:-?} 臂自洽且=驱动 $NDRV、两侧同字节｜teeth196a $jNA 臂红集互异 $NU/3 诱饵 $r4 探针 $M5 且还原 sha 撞现盘等值）"
run "test -w $O" || die "$O zen 侧不可写（坑 541）⇒ §6 套跑会 Permission denied"

# ============================================================================
say "== 5) 重建两工程（本批 src 零字节：verify 侧因面注册**必须**重建，main 侧只是「现树可构建」存在性腿；与 §1e 的「工件不重建」两回事，坑 649）=="
# 分隔符必须与拆解一致（旧版写 '|' 却按 ':' 拆 ⇒ d 带尾巴、cd $d 未引号被当管道，报 main: command not found）
for pair in "$REPO:main" "$VFACEROOT:verify"; do
  d=${pair%%:*}; nm=${pair##*:}
  [ -d "$d" ] || die "§5 的工程目录 [$d] 不存在（尺名=[ -d ]）⇒ 拆解又漂了（坑 646）"
  b=$(run "cd '$d' && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
  [ "$b" = 1 ] || miss="$miss $nm 工程重建 cjpm build success 行数 $b ≠ 1（尺=去色后 grep -c 字面串，坑 469）⇒ §6 用的是旧二进制"
  say "  [$nm] 重建 success 行数=$b（尺=grep -c 'cjpm build success'）"
done
[ -z "$miss" ] || { say "STEP196: NEEDS-LOOK rid=$RID 构建未过 ⇒$miss"; exit 1; }

say "== 5b) 单面冒烟三轮（VERIFY_ONLY=196A，恒等式 pass+fail==$WANT196）+ 195A 一轮旁证 =="
for r in 1 2 3; do
  out=$(run "cd $VFACEROOT && VERIFY_ONLY=196A timeout 300 ./target/release/bin/main 2>&1" | sed 's/\x1b\[[0-9;]*m//g')
  pl=$(grep -E '^pass=' <<<"$out" | tail -1); rs=$(grep -E '^RESULT' <<<"$out" | tail -1)
  p1=$(sed -nE 's/^pass=([0-9]+) fail=([0-9]+)$/\1/p' <<<"$pl"); f1=$(sed -nE 's/^pass=([0-9]+) fail=([0-9]+)$/\2/p' <<<"$pl")
  case "${p1:-x}${f1:-x}" in ''|*[!0-9]*) miss="$miss 196A 冒烟第 $r 轮 pass/fail 抽取失败（[$pl]）⇒ 跑测输出形变了（坑 646）"; continue;; esac
  say "  smoke$r（尺=VERIFY_ONLY=196A 现跑实印）$pl $rs 恒等式 pass+fail=$((p1 + f1)) 判据数 $N_STATIC"
  { [ "$f1" = 0 ] && [ "$((p1 + f1))" = "$N_STATIC" ] && grep -q 'PASS' <<<"$rs"; } \
    || miss="$miss 196A 冒烟第 $r 轮不是 fail=0 且 pass+fail==$N_STATIC（实得 [$pl] [$rs]）"
done
out190=$(run "cd $VFACEROOT && VERIFY_ONLY=195A timeout 300 ./target/release/bin/main 2>&1" | sed 's/\x1b\[[0-9;]*m//g')
pl190=$(grep -E '^pass=' <<<"$out190" | tail -1)
p2=$(sed -nE 's/^pass=([0-9]+) fail=([0-9]+)$/\1/p' <<<"$pl190"); f2=$(sed -nE 's/^pass=([0-9]+) fail=([0-9]+)$/\2/p' <<<"$pl190")
case "${p2:-x}${f2:-x}" in ''|*[!0-9]*) miss="$miss 190A 旁证抽取失败（[$pl190]）（坑 646）";; *)
  [ "$f2" = 0 ] || miss="$miss 195A 旁证 fail=$f2 ≠ 0 ⇒ 上批新面被本批伤到（红线：保留既有测试；本批 src 零字节，理论上不该动）";; esac
[ "${p2:-x}" = "20" ] || miss="$miss 195A 旁证 pass=${p2:-取不到} ≠ 20（尺=上批收盘锚 195A 执行态 20 条）⇒ 旧面条目数漂了，面被改过（坑 631）"
say "  195A 旁证一轮（尺=VERIFY_ONLY=195A 现跑）：$pl190（旧面未受动，且与 196A 同为 loopback sink 形 ⇒ 互不抢端口/串话）"

# ============================================================================
say "== 6) 全量三轮（基数现取自批 192 收盘痕 g0.log.pre196=15679/轮 + 净增由面文件实计）=="
G0P=$O/g0.log.pre196
if [ ! -s "$G0P" ]; then
  [ -s "$O/g0.log" ] || die "既无 $G0P 又无 $O/g0.log ⇒ 基数对照断了（坑 536），不许凭空记基数"
  FR0=$(grep -cE '^round[0-9]+ rc=0 exc=0 pass=[0-9]+ fail=0 [0-9]{2}:[0-9]{2}:[0-9]{2}$' "$O/g0.log")
  [ "$FR0" = 3 ] || die "现盘 g0.log 合格实印行 $FR0 ≠ 3（整行锚定）⇒ 对照侧不是三轮全绿，本腿拒绝采信"
  [ "$O/g0.log" -nt "$O/g0.log.pre195" ] || die "现盘 g0.log 不比批 191 起点锚 g0.log.pre195 新 ⇒ 它是旧批读数，不能当批 193 的起点锚建盘（坑 652）"
  cp -p "$O/g0.log" "$G0P"; say "  固化起点 $O/g0.log -> $G0P（批 192 收盘读数 15679/轮，坑 528 只建不改）"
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
  tgt="$O/g0.log.196pre"; [ -e "$tgt" ] && tgt="$O/g0.log.196pre.$(date +%H%M%S)"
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
chown zen:zen "$O/step196"*.log "$O/step196"*.err "$O/step196.rid" "$O/step196.facts.out" "$O/g0.log" "$O/g0_r"*.log \
  "$O/g0.log.pre196" "$O/g0.log.196pre"* "$O/faces.pre196.txt" "$O/faces.step196.now" 2>/dev/null
[ -z "$miss" ] || { say "STEP196: NEEDS-LOOK rid=$RID 后置未闭合 ⇒$miss"; exit 1; }

# ---- 判定行：模板一处生成（坑 672），打印前逐段反抽 + 与现取值逐位对齐（坑 662/668）----
KEYCSV=${KEYDIF// /,}
JLINE=$(jbuild "$NCHG" "$N_SRC" "$HEAD7" \
  "$NADD" "$NSUB" "$SRC1" "$SSH_NOW" "$LINES_BASE" "$LINES_NEW" "$KEYCSV" \
  "$LOCK_GOT" "$TLOCK_GOT" "$LD_GOT" "${FACE_GOT[0]}" "${FACE_GOT[1]}" "${FACE_GOT[2]}" "${FACE_GOT[3]}" \
  "$SHA196_GOT" "$N_STATIC" "$G0N/$G1N/$G2N/$G3N" "$FLINES" \
  "$N_SMOKE" "$N_CALL" "$MAIN_PRE_GOT" "$MAIN_LN" \
  "$VFILES" "$NDRIFT" "$NN" "$NC" "$VST" "$ON" "$ON" "$OP" "$OF" "$TEN" "$TE_SHA" \
  "$jNA" "$r1" "$r2" "$r3" "$r4" "$NU" "$M5" \
  "$AC_CORE" "$AC_CLI" "$AC_WRAP" "$PASSGOT" "$FULL_BASE" "$PLUS")
NSEG=$(awk -F'｜' '{print NF}' <<<"$JLINE")
[ "$NSEG" = "$NSEGD" ] || die "判定行段数实测 $NSEG ≠ 样板 $NSEGD ⇒ 有段在本腿中途被改形（坑 648②）"
read -r S0A S0B S0C S1A S1B S1C S1D S1E S1F S1G S2A S2B S2C S3A S3B S3C S3D \
  S4A S4B S4C S4D S5A S5B S5C S5D S6A S6B S6C S6D S6E S7A S7B S7C S7D S7E S7F \
  S8A S8B S8C S8D S8E S8F S8G S9A S9B S9C S10A S10B S10C <<<"$(jextract "$JLINE")"
[ "${#S0B}" -gt 0 ] && [ "${#S10C}" -gt 0 ] || die "反抽位没填满（S0B=[$S0B] S10C=[$S10C]）⇒ 字段数与模板不符（坑 648②）"
[ "${#S0C}" = 7 ] || die "抽取值 S0C（起点提交短号）=[$S0C] 非 7 位 ⇒ 抽取错位（坑 646）"
for v in S0A S0B S1A S1B S1E S1F S2A S2B S2C S4B S4D S5A S5B S5C S5D S6A S6B S6C S6D \
         S7A S7B S7C S7D S7E S8A S8B S8C S8D S8E S8F S8G S10A S10B S10C; do chknum "$v" "${!v}"; done
for v in S1D S3A S3B S3C S3D S4A S7F S9A S9B S9C; do chkhex "$v" "${!v}"; done
[ -n "${S6E:-}" ] || die "抽取值 S6E（起点盘状态词）为空 ⇒ 状态词没锚上（坑 646）"
[ -n "${S1C:-}" ] || die "抽取值 S1C（注入件路径）为空 ⇒ 路径槽没锚上（坑 646）"
{ [ "$S0A" = "$NCHG" ] && [ "$S0B" = "$N_SRC" ] && [ "$S0C" = "$HEAD7" ] \
  && [ "$S1A" = "$NADD" ] && [ "$S1B" = "$NSUB" ] && [ "$S1C" = "$SRC1" ] && [ "$S1D" = "$SSH_NOW" ] \
  && [ "$S1E" = "$LINES_BASE" ] && [ "$S1F" = "$LINES_NEW" ] && [ "$S1G" = "$KEYCSV" ] \
  && [ "$S2A" = "$LOCK_GOT" ] && [ "$S2B" = "$TLOCK_GOT" ] && [ "$S2C" = "$LD_GOT" ] \
  && [ "$S3A" = "${FACE_GOT[0]}" ] && [ "$S3B" = "${FACE_GOT[1]}" ] && [ "$S3C" = "${FACE_GOT[2]}" ] && [ "$S3D" = "${FACE_GOT[3]}" ] \
  && [ "$S4A" = "$SHA196_GOT" ] && [ "$S4B" = "$N_STATIC" ] && [ "$S4C" = "$G0N/$G1N/$G2N/$G3N" ] && [ "$S4D" = "$FLINES" ] \
  && [ "$S5A" = "$N_SMOKE" ] && [ "$S5B" = "$N_CALL" ] && [ "$S5C" = "$MAIN_PRE_GOT" ] && [ "$S5D" = "$MAIN_LN" ] \
  && [ "$S6A" = "$VFILES" ] && [ "$S6B" = "$NDRIFT" ] && [ "$S6C" = "$NN" ] && [ "$S6D" = "$NC" ] && [ "$S6E" = "$VST" ] \
  && [ "$S7A" = "$ON" ] && [ "$S7B" = "$ON" ] && [ "$S7C" = "$OP" ] && [ "$S7D" = "$OF" ] && [ "$S7E" = "$TEN" ] && [ "$S7F" = "$TE_SHA" ] \
  && [ "$S8A" = "$jNA" ] && [ "$S8B" = "$r1" ] && [ "$S8C" = "$r2" ] && [ "$S8D" = "$r3" ] && [ "$S8E" = "$r4" ] && [ "$S8F" = "$NU" ] && [ "$S8G" = "$M5" ] \
  && [ "$S9A" = "$AC_CORE" ] && [ "$S9B" = "$AC_CLI" ] && [ "$S9C" = "$AC_WRAP" ] \
  && [ "$S10A" = "$PASSGOT" ] && [ "$S10B" = "$FULL_BASE" ] && [ "$S10C" = "$PLUS" ]; } \
  || die "判定行反抽值与现取值不等：抽[$S0A $S0B $S0C|$S1A $S1B $S1C $S1D $S1E $S1F $S1G|$S2A $S2B $S2C|${S3A} ${S3B} ${S3C} ${S3D}|$S4A $S4B $S4C $S4D|$S5A $S5B $S5C $S5D|$S6A $S6B $S6C $S6D $S6E|$S7A $S7B $S7C $S7D $S7E $S7F|$S8A $S8B $S8C $S8D $S8E $S8F $S8G|$S9A $S9B $S9C|$S10A $S10B $S10C] / 现[$NCHG $N_SRC $HEAD7|$NADD $NSUB $SRC1 $SSH_NOW $LINES_BASE $LINES_NEW $KEYCSV|$LOCK_GOT $TLOCK_GOT $LD_GOT|${FACE_GOT[*]}|$SHA196_GOT $N_STATIC $G0N/$G1N/$G2N/$G3N $FLINES|$N_SMOKE $N_CALL $MAIN_PRE_GOT $MAIN_LN|$VFILES $NDRIFT $NN $NC $VST|$ON $ON $OP $OF $TEN $TE_SHA|$jNA $r1 $r2 $r3 $r4 $NU $M5|$AC_CORE $AC_CLI $AC_WRAP|$PASSGOT $FULL_BASE $PLUS]（坑 662）"
# 判定行"自己有没有说谎"闸（每条都是可假断言，不是恒真不变量，坑 662/668）
[ "$((S7C + S7D))" = "$S7B" ] || die "判定行 order191 段自相矛盾：通过 $S7C + 失败 $S7D ≠ 臂数 $S7B（坑 662）"
[ "${S4C%%/*}" = 3 ] || die "判定行分组尺首组实测 ${S4C%%/*} ≠ 3（前提组条数是工单写死的口径，漂了说明面被改，坑 631）"
[ "$((S1A + S1B))" = 0 ] || die "判定行 src numstat 增删合计 $((S1A + S1B)) ≠ 0 ⇒「src 零字节」是假话（净额 0 不算，+6/-6 也是 0 的假形，坑 637 换向）"
[ "$S1E" = "$S1F" ] || die "判定行 lines 两侧不等（$S1E vs $S1F）⇒ 本批 lines 走恒等式，出现漂量即分型作废（坑 637）"
[ "$S1E" = "$WANT_LINES" ] || die "判定行 lines=$S1E ≠ 批 192 收盘锚 $WANT_LINES（尺=锚常量 vs 反抽值，两侧不同源）⇒ 图账自己动了（坑 651）"
[ "$((S10B + S10C))" = "$S10A" ] || die "判定行全量恒等式断：基数 $S10B + 净增 $S10C ≠ pass $S10A（坑 662）"
[ "$S10C" = "$S4B" ] || die "判定行净增 $S10C ≠ 196A 执行态判据 $S4B ⇒ 全量涨了但不是这张面涨的（坑 648①）"
# 「条数账」与「文件数账」是**两把不同维度的尺**，不许互钉（批 193 首跑实测：本腿写了 S10C==WANT_COVD，
#   于是 12 条判据 对 1 个新增面件 ⇒ 当场假红，红因在尺不在树——正是坑 640 的反面用法）。
#   条数侧的第三条腿改钉这里：判定行执行态 == 面文件实计锚 == 净增（前两跳各自独立现取）。
[ "$S4B" = "$WANT196" ] || die "判定行执行态 $S4B ≠ 面文件实计锚 $WANT196（尺=§1d 按 check(\"ssh196/ 前缀现计）⇒ 条数账自己漂了（坑 631）"
[ "$S6C" = "$WANT_COVD" ] || die "指纹盘新增 $S6C 件 ≠ 覆盖向量漂量 $WANT_COVD（尺=§2 comm 实计 vs §1c facts 复算）⇒ 两条**文件数**尺对不上（坑 640/653）"
[ "$S1G" = "${WANT_KEYS// /,}" ] || die "判定行反抽出的漂键集合 [$S1G] ≠ 声明 [${WANT_KEYS// /,}] ⇒ 白名单被悄悄放宽（坑 661/668）"
{ [ "$S8B" -ge 1 ] && [ "$S8C" -ge 1 ] && [ "$S8D" -ge 1 ]; } \
  || die "判定行三条红臂任一零红（$S8B/$S8C/$S8D）⇒ 面没牙却记了互异（坑 489）"
[ "$S8E" = 0 ] || die "判定行诱饵臂印 $S8E 而本腿主张零红 ⇒ 反证腿与判定行口径不一致（坑 662）"
[ "$S8F" = 3 ] || die "判定行互异 $S8F ≠ 3（尺=三条红臂 .red 的 sha256-12 去重）⇒ 有两条臂由同一处判定供养（坑 640）"
[ "$S8G" = 0 ] || die "判定行 R5 探针 $S8G ≠ 0 ⇒ 工单 §3 的 R3 在本面有落点，非牙项分型作废、臂表须重做（不许静默记绿，坑 638 反向）"
[ "$((S5D - S5C))" = 14 ] || die "判定行 main 净增 $((S5D - S5C)) ≠ 14（冒烟块 13 + 全量尾巴 1，尺=反抽两值相减）⇒ 注册形制变了（坑 662）"
[ "$S10A" = "$EXPECT_FULL" ] || say "  注：判定行 pass=$S10A ≠ 期望常量 $EXPECT_FULL ⇒ 采信反抽值，先核对照件（坑 651）"
say "$JLINE"
grep -q '^STEP196: OK ' "$LOG" || { echo "FATAL 判定行没落盘（坑 179③：逐行 tee 后仍要现盘复核）LOG=$LOG"; exit 1; }
DONE=1
echo done
