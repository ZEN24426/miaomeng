#!/usr/bin/env bash
# jlintchain.sh（批 196 立，#214 + #219 的落地件）——把"判定行"的两把秒级尺接到链腿开局。
#
# 为什么要这么早跑：坑 662 的代价形态是"判据全绿而判定行是假话"（少一槽 / 文案与尺脱钩 /
# 数字是上一批的）。链腿一跑是小时级（全量三轮 + 重建三工程），等收盘才发现判定行不对就白跑一轮；
# 而这两把尺都只吃文本，秒级 ⇒ 开局一次就能拦住。
#   尺 A＝静态（jlint.py 逐件）：三账同数、判定行单行、引用名在赋值集内、槽⇄调用位同数（#219 新尺）；
#          jlint 自己报 SKIP（形制不认识）的件**单列一桶**并进判定行，且分类分支带夹具自证（§2b）
#          —— 把 SKIP 混进"全绿"就是一条没有落点的绿（坑 646/662）。
#   尺 B＝有牙（jlintself.sh 五臂）：删调用位 / 加调用位 / 加槽 / 注释诱饵 / 下界超槽，
#          四条红臂必须各钉不同主张、诱饵不许红（坑 489：绿必须带牙）。
# 两把尺都不够 ⇒ 本件不许记 OK：尺 A 绿而尺 B 缺 ⇒ 新尺没证明自己有牙（坑 489）；
# 尺 B 绿而尺 A 有红 ⇒ 有链件的判定行压根没落点。
#
# 纪律：只吃台架件与副本，不碰产品树 / 面树 / 工件（坑 693/709）；
#       产物落点由 $JC 显式给并开局自证（坑 656）；旧痕带轮次归档、绝不覆盖（坑 528）；
#       判定行里的计数一律现取（坑 648①），跨节变量带节序前缀（坑 662）。
#
# 用法：bash jlintchain.sh                       # 默认审本批（199 家族）在用链件
#       bash jlintchain.sh a.sh b.sh ...         # 显式给清单（清单本身也现取计数）
#       JC=/tmp/x bash jlintchain.sh             # 换沙箱落点（坑 656）
set -euo pipefail
# 本件的判定行反抽尺要吃中文分隔符，必须先钉住字符口径（坑 664/723）：C locale 下按字节取补会截在字符中间。
export LC_ALL=C.UTF-8

G=${G:-/home/zen/cjtmp/gate}
JC=${JC:-$G/out/jlintchain}
JL=$G/jlint.py
JSELF=$G/jlintself.sh
BATCH=${BATCH:-199}
LOG=$JC/log
RUN=$JC/run

die(){ printf 'JLINTCHAIN: FATAL %s\n' "$*" >&2; exit 1; }
say(){ printf '%s\n' "$*" | tee -a "$LOG"; }
# 尺A 的分类口径单独成函数：§2 与 §2b 的自证臂吃**同一个**函数，否则自证的是另一段代码（坑 489）。
jca_class(){ case "$1" in 'JLINT SKIP'*) echo skip ;; *) echo green ;; esac; }

# ---------- §0 守卫：一切副作用之前 ----------
CMAP=$(locale charmap 2>/dev/null || echo 读不到)
[ "$CMAP" = "UTF-8" ] || die "locale charmap 实测 [$CMAP] ≠ UTF-8 ⇒ 反抽尺与全角分隔符会按字节取补（坑 664/723），先修环境再跑"
[ -f "$JL" ]    || die "前置件不在盘：$JL（坑 536：读不到要说，不许记 0）"
[ -f "$JSELF" ] || die "前置件不在盘：$JSELF ⇒ 尺 B 没处取，本件不许退化成只跑尺 A（坑 489）"
python3 -c 'import sys;sys.exit(0)' >/dev/null 2>&1 || die "python3 不在 PATH ⇒ 两把尺都跑不起来（坑 536）"
case "$JC" in
  "$G"/out/jlintchain*) : ;;
  /tmp/*) : ;;
  *) die "沙箱落点越界：$JC（只允许 $G/out/jlintchain* 或 /tmp/*，坑 656）" ;;
esac
mkdir -p "$JC" "$RUN"
# 归档名先找**空位**再 mv：写死 `log.round$((JCROUND-1))` 会让每轮算回同一个号，`mv -f` 直接把上一轮痕吃掉（坑 528）。
# 轮次号在归档**之后**由盘上既有归档实测推出（不写死，坑 648①）。
# `|| true` 不是装饰：零匹配时 `grep -c` 退 1，而"命令替换嵌在 $(( )) 里的赋值"会继承这个退出码
# ⇒ set -e 在第一条 say 之前静默早退（RC=1、stdout/stderr 全空，首跑就是这么死的）。
JCAR=0
if [ -f "$LOG" ]; then
  JCAR=1
  while [ -e "$JC/log.round$JCAR" ]; do JCAR=$((JCAR + 1)); done
  mv -f "$LOG" "$JC/log.round$JCAR"
  [ ! -e "$LOG" ] || die "$LOG 仍在盘 ⇒ 归档没挪走（坑 528）"
fi
JCROUND=$(( $(find "$JC" -maxdepth 1 -name 'log.round[0-9]*' 2>/dev/null | grep -c . || true) + 1 ))
[ ! -e "$LOG" ] || die "$LOG 仍在盘 ⇒ 上一轮没归档净（坑 528）"
: > "$LOG"
say "[落点自证] JC=$JC  LOG=$LOG  RUN=$RUN  轮次 $JCROUND（尺=find 现数 + while 探空位归档，不覆盖）"
[ "$JCAR" = 0 ] || say "  [归档] 上一轮判定痕 → $JC/log.round$JCAR"

# ---------- §1 链件清单：一律现取，缺件即 FATAL ----------
FILES=()
if [ "$#" -gt 0 ]; then
  for f in "$@"; do FILES+=("$f"); done
else
  for f in "$G/step$BATCH.sh" "$G/rebase$BATCH.sh" "$G/close$BATCH.sh" "$G/art$BATCH.sh" \
           "$G/teeth${BATCH}a.sh" "$G/sweep$BATCH.sh" "$G/sweep${BATCH}b.sh"; do
    [ -f "$f" ] || continue
    FILES+=("$f")
  done
fi
NFILES=${#FILES[@]}
[ "$NFILES" -gt 0 ] || die "清单为空（默认批号 $BATCH 下一件都没找到）⇒ 空清单会让两把尺双双恒绿（坑 638）"
MISS=""
for f in "${FILES[@]}"; do [ -r "$f" ] || MISS="$MISS $f"; done
[ -z "$MISS" ] || die "清单里有不可读件：$MISS（坑 536）"
say "链件清单现取 $NFILES 件：$(printf '%s ' "${FILES[@]##*/}")（尺=\$@ 长度；默认取 $BATCH 家族在盘件，缺件不进清单）"

# ---------- §2 尺 A：静态逐件 ----------
# SKIP（本尺不认识这个形制）不许并进"全绿"：那是一条没有落点的绿（坑 646/662）。
# 因此三账分开数：真绿 / 无判定行而跳过 / 清单总数，且必须绿+跳==总数。
JCA_BAD=""; JCA_OK=0; JCA_SKIP=0
declare -a JCA_MSG
for f in "${FILES[@]}"; do
  b=$(basename "$f")
  if JCA_OUT=$(python3 "$JL" "$f" 2>&1); then
    JCA_OK=$((JCA_OK + 1))
    JCA_CLS=$(jca_class "$(printf '%s\n' "$JCA_OUT" | head -1)")
    if [ "$JCA_CLS" = skip ]; then JCA_SKIP=$((JCA_SKIP + 1)); JCA_TAG=SKIP; else JCA_TAG=OK; fi
    JCA_MSG+=("$b|$JCA_TAG|$(printf '%s\n' "$JCA_OUT" | head -1)")
  else
    JCA_BAD="$JCA_BAD $b"
    JCA_MSG+=("$b|RED|$(printf '%s\n' "$JCA_OUT" | head -1)")
  fi
done
for m in "${JCA_MSG[@]}"; do say "  尺A ${m%%|*}：${m#*|*}"; done
JCA_RED_N=$(printf '%s\n' $JCA_BAD | grep -c . || true)
[ "$JCA_RED_N" = 0 ] || die "尺A 红 $JCA_RED_N 件：$JCA_BAD（逐件理由见上，尺=jlint 退出码）⇒ 判定行没落点，链腿不许开跑（坑 662）"
[ "$JCA_OK" = "$NFILES" ] || die "尺A 绿件 $JCA_OK ≠ 清单 $NFILES ⇒ 有件既没记绿也没记红（坑 648②）"
JCA_REAL=$((JCA_OK - JCA_SKIP))
[ "$((JCA_REAL + JCA_SKIP))" = "$NFILES" ] || die "尺A 三账不撞平：真绿 $JCA_REAL + 跳过 $JCA_SKIP ≠ 清单 $NFILES（尺=首串前缀现分类）"
say "尺A 静态逐件：真绿 $JCA_REAL、无判定行而跳过 $JCA_SKIP（合计 $NFILES 件；尺=jlint.py 退出码 + jca_class 现分类，逐件现计）"

# ---------- §2b 分类自证：新加的分类分支必须先证它有落点（坑 489） ----------
# 只改 §2 的计数而不证 ⇒ 把 `case` 的前缀写错（或哪天 jlint 换了 SKIP 文案）就退化成"跳计恒 0、
# 真绿恒等于清单"的假白名单：那条 SKIP 件仍被算进真绿，判定行照样撞平。
FX=$RUN/jca_fixture
mkdir -p "$FX"
printf '# 空壳夹具：既无 JTMPL= 也无 JLINE= ⇒ 必须落 skip 桶\nexit 0\n' > "$FX/f_skip.sh"
printf 'JLINE="JL: OK 常量 3"\nsay "$JLINE"\n' > "$FX/f_green.sh"
for fx in skip green; do
  [ -s "$FX/f_$fx.sh" ] || die "夹具 f_$fx.sh 不在盘或零字节（尺=-s）⇒ 自证腿压根没落点（坑 646）"
  if ! fxout=$(python3 "$JL" "$FX/f_$fx.sh" 2>&1); then
    die "夹具 f_$fx.sh 上 jlint 非零退出，红因：$(printf '%s\n' "$fxout" | head -1) ⇒ 自证腿缺对照侧，不许只跑一半（坑 489）"
  fi
  fxcls=$(jca_class "$(printf '%s\n' "$fxout" | head -1)")
  if [ "$fx" = skip ]; then fxwant=skip; else fxwant=green; fi
  [ "$fxcls" = "$fxwant" ] \
    || die "分类自证红：夹具 f_$fx.sh 期望 $fxwant，jca_class 实测 [$fxcls]（尺=与 §2 同一个函数现调）⇒ 分类分支已漂，§2 的跳计不可信（坑 489）"
done
say "分类自证：两夹具经同一个 jca_class ⇒ f_skip 落 skip、f_green 落 green（尺=函数现调，不是人读输出）"

# ---------- §3 尺 B：有牙自证（把尺 B 的落点显式指到本沙箱，坑 656） ----------
# jlintself.sh 自己的落点闸只认 "$G"/out/jlintself* 与 /tmp/* ⇒ 沙箱名必须落在它认的形里，
# 否则尺 B 会因越界 FATAL（那是好事：说明落点没被悄悄改掉，坑 656）。
case "$JC" in
  "$G"/out/*) JCB_SELF=$G/out/jlintself.chain$JCROUND ;;
  *) JCB_SELF=$JC/self ;;
esac
mkdir -p "$JCB_SELF"
JCB_LOG=""
if JCB_OUT=$(JS_SB="$JCB_SELF" bash "$JSELF" 2>&1); then
  JCB_LOG="$JCB_SELF/log"
else
  printf '%s\n' "$JCB_OUT" | sed 's/^/    /' | tee -a "$LOG"
  die "尺B 反证腿非零退出 ⇒ 判定行调用位⇄模板槽这把尺没牙或已漂（见上，坑 489）"
fi
[ -s "$JCB_LOG" ] || die "尺B 跑完却没有判定痕 $JCB_LOG（零字节也算缺，坑 536/646）⇒ 只拿到了 stdout，不能算它绿"
JCB_NLINE=$(grep -c '^JLINTSELF: OK' "$JCB_LOG")
[ "$JCB_NLINE" = 1 ] || die "尺B 判定行实测 $JCB_NLINE 条 ≠ 1（尺=grep 行首锚）⇒ 文案被灌成多行或压根没打（坑 648②/659）"
JCB_LINE=$(sed -nE 's/^(JLINTSELF: OK .*)$/\1/p' "$JCB_LOG")
JCB_ARMS=$(sed -nE 's/^JLINTSELF: OK 臂数 ([0-9]+)（红臂 ([0-9]+) 条各自钉不同主张、诱饵 ([0-9]+) 条不红）｜.*$/\1/p' <<<"$JCB_LINE")
JCB_RED=$(sed -nE 's/^JLINTSELF: OK 臂数 ([0-9]+)（红臂 ([0-9]+) 条各自钉不同主张、诱饵 ([0-9]+) 条不红）｜.*$/\2/p' <<<"$JCB_LINE")
JCB_DECOY=$(sed -nE 's/^JLINTSELF: OK 臂数 ([0-9]+)（红臂 ([0-9]+) 条各自钉不同主张、诱饵 ([0-9]+) 条不红）｜.*$/\3/p' <<<"$JCB_LINE")
for v in JCB_ARMS JCB_RED JCB_DECOY; do
  case "${!v:-x}" in ''|*[!0-9]*) die "尺B 判定行抽不出 $v（[${!v:-空}]，值=[$JCB_LINE]）⇒ 尺 B 的文案与捕获组脱钩，不许采信它的绿（坑 662）";; esac
done
[ "$((JCB_RED + JCB_DECOY))" = "$JCB_ARMS" ] \
  || die "尺B 臂账恒等式不成立：红 $JCB_RED + 诱饵 $JCB_DECOY ≠ 臂数 $JCB_ARMS（尺=整行锚定抽回三数）⇒ 尺 B 自己的判定行就是假话（坑 648②）"
[ "$JCB_RED" -gt 0 ] || die "尺B 红臂实测 $JCB_RED 条 = 0 ⇒ 反证腿没红，这把尺此刻无牙（坑 489）"
say "尺B 反证腿：$JCB_LINE｜三数由判定行整行锚定抽回并对撞（$JCB_RED+$JCB_DECOY==$JCB_ARMS）"

# ---------- §4 判定行冻结（打印前反抽自证，坑 662） ----------
JLINE="JLINTCHAIN: OK 尺A 静态 真绿 $JCA_REAL／跳 $JCA_SKIP／共 $NFILES 件（清单现取）｜尺B 反证 $JCB_RED 红臂各钉一事 + 诱饵 $JCB_DECOY 条不红｜两把尺同腿跑，缺一不许记 OK｜沙箱 $JC 轮次 $JCROUND"
[ "$(printf '%s\n' "$JLINE" | grep -c '^JLINTCHAIN')" = 1 ] || die "判定行被灌成多行（坑 648②）"
# 反抽尺里**不用** `[^｜]`（坑 664/723：C locale 下是对全角字符的字节取补）⇒ 改用空格定界，路径里没有空格。
printf '%s\n' "$JLINE" | grep -qE '^JLINTCHAIN: OK 尺A 静态 真绿 [0-9]+／跳 [0-9]+／共 [0-9]+ 件（清单现取）｜尺B 反证 [0-9]+ 红臂各钉一事 \+ 诱饵 [0-9]+ 条不红｜两把尺同腿跑，缺一不许记 OK｜沙箱 /[^ ]+ 轮次 [0-9]+$' \
  || die "判定行整行反抽不过（文案与尺脱钩，坑 662）：$JLINE"
# 三数各由"整行锚定 + 单捕获组"抽回（坑 648②），再与现取值对撞；判定行自身还得满足 真绿+跳==共。
JA1=$(sed -nE 's/^JLINTCHAIN: OK 尺A 静态 真绿 ([0-9]+)／跳 [0-9]+／共 [0-9]+ 件.*$/\1/p' <<<"$JLINE")
JA2=$(sed -nE 's/^JLINTCHAIN: OK 尺A 静态 真绿 [0-9]+／跳 ([0-9]+)／共 [0-9]+ 件.*$/\1/p' <<<"$JLINE")
JA3=$(sed -nE 's/^JLINTCHAIN: OK 尺A 静态 真绿 [0-9]+／跳 [0-9]+／共 ([0-9]+) 件.*$/\1/p' <<<"$JLINE")
for v in JA1 JA2 JA3; do
  case "${!v:-x}" in ''|*[!0-9]*) die "判定行抽不出 $v（[${!v:-空}]，值=[$JLINE]）⇒ 文案与反抽尺脱钩（坑 648②/662）";; esac
  [ "$(printf '%s\n' "${!v}" | grep -c .)" = 1 ] || die "$v 抽出多于一行（尺=单值锚定，坑 648②）"
done
[ "$((JA1 + JA2))" = "$JA3" ] \
  || die "判定行自身三账不撞平：真绿 $JA1 + 跳 $JA2 ≠ 共 $JA3（尺=整行锚定抽回三数）⇒ 打印前反抽白做（坑 662）"
[ "$JA1" = "$JCA_REAL" ] && [ "$JA2" = "$JCA_SKIP" ] && [ "$JA3" = "$NFILES" ] \
  || die "反抽值与现取不符：$JA1/$JA2/$JA3 vs $JCA_REAL/$JCA_SKIP/$NFILES"
say "$JLINE"

# ---------- §5 归口：本沙箱与尺 B 的沙箱产物一律交还 zen:zen（坑 484/693/215） ----------
chown -R zen:zen "$JC" 2>/dev/null || die "chown $JC 失败（尺=chown -R 退出码）⇒ root 属主件会让后续 run_gate.sh 的 owncheck 拒跑（坑 484）"
[ "$JCB_SELF" = "$JC/self" ] || chown -R zen:zen "$JCB_SELF" 2>/dev/null || die "chown $JCB_SELF 失败（坑 484）"
JCR_ROOT=$(find "$JC" "$JCB_SELF" -user root 2>/dev/null | grep -c . || true)
[ "$JCR_ROOT" = 0 ] || die "归口后沙箱仍有 $JCR_ROOT 件 root 属主（尺=find -user root 现数）⇒ owncheck 会拦（坑 484）"
say "归口：$JC 与 $JCB_SELF 下 root 属主件现数 $JCR_ROOT（尺=find -user root）"
