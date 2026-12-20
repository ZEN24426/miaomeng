#!/bin/bash
# 批 193 工件腿（脚本号 = 批号 + 3 ⇒ 196）：**沿用证明腿，不是重建腿**。
#
# 定性（本批与批 192 的根本差别）：
#   批 192 动了 src 一件（src/hub/route/proxies.cj）⇒ 工件必须重建（art195.sh 是重建腿）；
#   批 193 动的是**仓外面树**两件（新增 verify/src/t_sshsess196.cj + main.cj 注册），仓内 src 零字节
#   ⇒ 工件**不重建**，本腿职责 = 用现取证据证明"沿用建立在真算过之上，而不是抄批 192 的旧 sha"。
#
# 与 art193.sh（批 190 沿用腿）的三处形状差（逐条带理由，不是照抄改号）：
#   A1 本批**不是双零改动**：面树动了 ⇒ §1 多两把尺（面树漂动逐条归因 + 构建输入闭包不含面树），
#      否则"工件不重建"只是引用了 art193 的结论。闭包尺的证据是**工程拓扑**：
#      harbor-core 由 $MM/harbor-core-cj 构建，其 cjpm.toml 只依赖 path=../miaomeng；
#      面树 $MM/verify 同样只**消费** ../miaomeng（单向）⇒ 三处配置里 "verify" 命中必须全 0。
#   A2 art193 §3 的"对照侧必须逐字节同"在本批**反向**：pre195 是批 191 出货态，批 192 重建过
#      （core/cli 各 Δ=-16）⇒ 本批现盘与 pre195 **必须不等**，等值链是"现盘 == SUMS == 批 192 双源固化锚"。
#      把 art193 的 cmp 直接改号搬过来会当批永红（方向错，不是阈nt值错），故这里显式写成"不等 + 归因"。
#   A3 固化锚双源（坑 651：出处只在该串所属批次的原件里有效）：
#      源① records/DELAY-195-68.md 的"三枚工件现值"段（批 192 收盘固化，含 64hex 与带千分位的字节数）；
#      源② out/art195.log 的 BUILDINFO 行（批 192 出货现印，core/cli 各一枚 64hex）；
#      第三枚 wrapper 的锚在 out/art194.log 的"配对块"（sha12 行 + 完整 sha256 行，批 192 未换 wrapper）。
#      每个出处各自"恰 N 命中"断言 + 双源互等 + 与盘上实算等值，任一环取不到即 FATAL，不许凭空补 sha。
#   A4 起点盘用**本批**的 records/tree196.manifest（close196 固化），不用 tree195：
#      tree195 里 baseline.json / main.cj / 链件在批 193 都漂了 ⇒ 拿它做逐字节复验会假红（坑 652），
#      art195 §1 同样是验自己那批的新盘并对照上一盘报净增。
#
# 三条红线沿用（一条不省）：
#  ① 绝不碰在线 harbor.service / build-linux/harbor-core ⇒ 本腿零构建，但开工/收盘双验在线件 sha|mtime；
#  ② SHA256SUMS 只读不改：整份 sha256sum -c 全过 + 每枚工件"SUMS 记录 == 盘上实算"逐条断言；
#  ③ 台账唯一 $LEDGER 由 sizeledger.py record 追加（本批是 Δ=0 锚点行），chain 走独立证据源（坑 625）。
# 纪律：坑 435 开头等互斥；坑 468/529 root 启动、版本探针 runuser zen（坑 591：旗标 -v）；
#      坑 536 零字节/缺件即 FATAL；坑 561/580 判定行自己 tee 落盘；坑 648 计数一律现取；
#      坑 655 印计数带尺名；坑 656 先问落点；坑 662 判定行反抽 + 独立出处；坑 667 record 不幂等。
set -u
export LC_ALL=C
G=${G:-/home/zen/cjtmp/gate}
O=${O:-$G/out}
LOG=$O/art196.log
EXPECT=${ART196_EXPECT:-/home/zen/cjtmp}
MM=${MM:-/home/zen/MiaoMeng}
REPO=$MM/miaomeng
GG=$REPO/tools/refactor-gate/gate
REC=$REPO/tools/refactor-gate/records
ISSF=$MM/tracking/ISSUES.md
ART=$MM/artifacts/beta1
LEDGER=$MM/tracking/SIZES.csv
LEDGER_TOOL=$MM/tracking/tools/sizeledger.py
VFACEROOT=${VFACEROOT:-$MM/verify}
FACE196=$VFACEROOT/src/t_sshsess196.cj
MAIN196=$VFACEROOT/src/main.cj
PREBK=$O/main.cj.b193pre
PRE195=$MM/artifacts/pre195
MAN0=$REC/tree195.manifest
MAN1=$REC/tree196.manifest
FACES0=$O/faces.pre195.txt        # 对照侧=批 193 开工前指纹（135 件）；写成 pre196 是"拿现盘比现盘"⇒ 新增尺恒 0（坑 677i：对照侧写成 pre196 = 拿现盘比现盘）
DELAY=$REC/DELAY-195-68.md
ART195LOG=$O/art195.log
ART194LOG=$O/art194.log
STEPLOG=$O/step196.log
BASE=${ART196_BASE:-c869fc9}
HB=$MM/harbor-core-cj
CORETOML=$HB/cjpm.toml
CORELOCK=$HB/cjpm.lock
VTOML=$VFACEROOT/cjpm.toml
MLOCK=$REPO/cjpm.lock                          # 工件侧第三处：出货库自己的依赖锁
VDEP_RE='path = "\.\./[A-Za-z][A-Za-z0-9_-]*"'   # 同一形状的正则，用在"已知有依赖"的文件上必须命中
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }
hex12(){ sha256sum < "$1" 2>/dev/null | cut -c1-12; }
chknum(){ case "${2:-}" in ''|*[!0-9]*) die "变量 $1=[$2] 非纯数字（尺=case 值形枚举，坑 664）";; esac; }
chkhex(){ case "${2:-}" in ''|*[!0-9a-f]*) die "变量 $1=[$2] 非纯 16 进制串（尺=case 值形枚举，坑 664）";; esac; }

# ---- 守卫先于一切副作用（坑 656/179③）：三条 FATAL 走裸 echo，此刻 $LOG 尚不存在 ----
[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
case "$O" in
  "$EXPECT"/*) : ;;
  *) echo "FATAL 落点越界（坑 656）O=$O 不在前缀 $EXPECT 内；沙箱干跑请同行前缀赋值 O=… 或 ART196_EXPECT=…"; exit 1 ;;
esac
exec 9>/tmp/art196.lock
flock -n 9 || { echo "FATAL 已有另一条 art196 持锁 ⇒ 坑 435 不许并发"; exit 1; }
mkdir -p "$O"; : > "$LOG"
say(){ printf '%s\n' "$*" | tee -a "$LOG"; }
die(){ say "ART196: FAIL $*"; DONE=1; exit 1; }
DONE=0
trap 'rc=$?; [ "$DONE" = 1 ] || say "ART196: FAIL (异常退出 rc=$rc @$(date +%T)，判定行由 trap 兜底，坑 561/580)"' EXIT
T0=$(date +%s)

# ---- 判定行模板 + 抽取尺：单源，开局先往返自校（坑 672/648②）----
JTMPL='ART196: OK 沿用腿（批 193 src 零字节而面树动 %s 件）｜改动集现取 %s 件（提交界 src %s／未提交 src %s）全落 tools/refactor-gate/｜面树归因 新增 %s 张=%s、main %s->%s 行（对照侧 %s 行）｜构建闭包 verify 命中 %s/%s/%s 全 0（尺=grep -c 工件侧 core.toml/core.lock/miaomeng.lock + 形状对照须 1 + 反向路径依赖求和须 0）｜工件 %s 枚 sha 撞平批 192 锚 %s/%s/%s Δ字节 %s/%s/%s｜SUMS 整份 %s:%s 只读｜包体三方等值 core=%s cli=%s｜台账 %s->%s 含表头非注释行 链核 RED %s 批 193 残留 %s｜对照侧 pre195 不等值 core %s->%s cli %s->%s（Δ 归批 192）｜版本串锚 %s 行｜台架==仓内 %s 件 cmp 全等｜起点盘 tree196 %s 条逐字节同（对照 tree195 %s 条净增 %s）'
jbuild(){ printf "$JTMPL" "$@"; }
A0='s/^ART196: OK 沿用腿（批 193 src 零字节而面树动 ([0-9]+) 件）｜改动集现取 ([0-9]+) 件（提交界 src ([0-9]+)／未提交 src ([0-9]+)）全落 tools\/refactor-gate\/｜.*/\1 \2 \3 \4/p'
A1='s/^.*｜面树归因 新增 ([0-9]+) 张=([A-Za-z0-9_.-]+)、main ([0-9]+)->([0-9]+) 行（对照侧 ([0-9]+) 行）｜.*/\1 \2 \3 \4 \5/p'
A2='s/^.*｜构建闭包 verify 命中 (-?[0-9]+)\/(-?[0-9]+)\/(-?[0-9]+) 全 0（尺=grep -c 工件侧 .*/\1 \2 \3/p'
A3='s/^.*｜工件 ([0-9]+) 枚 sha 撞平批 192 锚 ([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12}) Δ字节 (-?[0-9]+)\/(-?[0-9]+)\/(-?[0-9]+)｜.*/\1 \2 \3 \4 \5 \6 \7/p'
A4='s/^.*｜SUMS 整份 ([0-9]+):([0-9]+) 只读｜包体三方等值 core=([0-9]+) cli=([0-9]+)｜.*/\1 \2 \3 \4/p'
A5='s/^.*｜台账 ([0-9]+)->([0-9]+) 含表头非注释行 链核 RED ([0-9]+) 批 193 残留 ([0-9]+)｜对照侧 pre195 不等值 core ([0-9a-f]{12})->([0-9a-f]{12}) cli ([0-9a-f]{12})->([0-9a-f]{12})（Δ 归批 192）｜版本串锚 ([0-9]+) 行｜.*/\1 \2 \3 \4 \5 \6 \7 \8 \9/p'
A6='s/^.*｜台架==仓内 ([0-9]+) 件 cmp 全等｜起点盘 tree196 ([0-9]+) 条逐字节同（对照 tree195 ([0-9]+) 条净增 ([0-9]+)）$/\1 \2 \3 \4/p'
jextract(){ local L=$1
  { sed -nE "$A0" <<<"$L"; sed -nE "$A1" <<<"$L"; sed -nE "$A2" <<<"$L"; sed -nE "$A3" <<<"$L"
    sed -nE "$A4" <<<"$L"; sed -nE "$A5" <<<"$L"; sed -nE "$A6" <<<"$L"; } | tr '\n' ' ' | sed 's/ *$//'
}
DJ=(2 9 0 0 1 t_sshsess196.cj 1232 1246 1232 0 0 0 3 e1b6d1592344 2467ce90adaf 329280dcb2f1 0 0 0 \
    10 10 25463120 25628416 69 71 0 0 30c493075f97 e1b6d1592344 b039fc82c120 2467ce90adaf 1 6 60 52 8)
NSLOT=$(printf '%s' "$JTMPL" | grep -o '%s' | wc -l)
[ "$NSLOT" = "${#DJ[@]}" ] \
  || die "模板 %s 位数实测 $NSLOT ≠ 样板 ${#DJ[@]} 词元 ⇒ 判定行会漏位（坑 648②）"
for w in "${DJ[@]}"; do case "$w" in *%*) die "样板词元含百分号（[$w]）⇒ 污染 printf 格式串";; esac; done
GOT=$(jextract "$(jbuild "${DJ[@]}")")
[ "$GOT" = "${DJ[*]}" ] || die "判定行往返自校不过：抽出 [${GOT:0:260}] ≠ 样板 [${DJ[*]:0:260}] ⇒ 尺与文案脱钩，本腿不配开跑（坑 672/648②）"
NSEGD=$(awk -F'｜' '{print NF}' <<<"$(jbuild "${DJ[@]}")")
[ "$NSEGD" = 12 ] || die "样板段数实测 $NSEGD ≠ 12（尺=awk -F'｜' NF）⇒ 段数锚与模板结构脱钩（坑 648②）"
say "落点 O=$O LOG=$LOG 前缀要求=$EXPECT 基线提交=$BASE 起点盘=$MAN1｜判定行往返自校：模板 %s 位数=$NSLOT、样板 ${#DJ[@]} 词元经 jbuild->jextract 逐字回环（段数 $NSEGD/$NSEGD）（坑 672）"

ONLINE=/home/zen/MihomoHarbor/build-linux/harbor-core
online_fp(){ printf '%s|%s' "$(sha256sum "$ONLINE" 2>/dev/null | cut -c1-16)" "$(stat -c %Y "$ONLINE" 2>/dev/null)"; }
ON0=$(online_fp)
say "  在线件指纹（开工前）$ONLINE -> ${ON0:-空}"
MYPG=$(ps -o pgid= -p $$ | tr -d ' ')
busy(){ local p g; for p in $(pgrep -f "$1"); do g=$(ps -o pgid= -p "$p" 2>/dev/null | tr -d ' '); [ -z "$g" ] && continue; [ "$g" = "$MYPG" ] && continue; return 0; done; return 1; }

say "== 0) 前置原件逐件查 + 互斥等待 =="
bad=0; nmust=0
for must in "$MAN0" "$MAN1" "$FACES0" "$DELAY" "$ART195LOG" "$ART194LOG" "$STEPLOG" "$PREBK" \
            "$ART/SHA256SUMS" "$ART/harbor-core-linux-x86_64" "$ART/miaomeng-cli-linux-x86_64" "$ART/miaomeng-cli" \
            "$PRE195/harbor-core-linux-x86_64" "$PRE195/miaomeng-cli-linux-x86_64" \
            "$CORETOML" "$CORELOCK" "$VTOML" "$LEDGER" "$LEDGER_TOOL" "$FACE196" "$MAIN196"; do
  nmust=$((nmust + 1))
  [ -s "$must" ] || { say "  FATAL 缺前置原件 $must（坑 536/587：沿用腿的每枚锚都要有原件可引）"; bad=$((bad + 1)); }
done
[ "$bad" = 0 ] || die "缺前置原件 $bad 处 / 应查 $nmust 件（尺名=上面逐件 [ -s ] 自增计数）⇒ 拒绝在缺件下记绿（坑 536）"
say "  前置 $nmust 件（尺名=for 列表实测计数）齐"
BUSY_PATS=( 'run_gate\.sh g0$' 'step[0-9]+[a-z]*\.sh$' 'close[0-9]+[a-z]*\.sh$' 'rebase[0-9]+[a-z]*\.sh$'
            'teeth[0-9]+[a-z]*\.sh$' 'nc[a-z]*[0-9]+\.sh$' 'order191\.sh$' 'mb19[0-9]+\.sh$' 'bench19[0-9]+[.]bin$'
            'chain1[0-9][0-9]perf\.sh$' 'load1[0-9a-z]*\.sh$' 'quiet1[0-9]+\.sh$' )
anybusy(){ local p; for p in "${BUSY_PATS[@]}"; do busy "$p" && return 0; done; return 1; }
nw=0
while anybusy; do sleep 15; nw=$((nw + 1)); [ $((nw % 4)) -eq 0 ] && say "  仍在等 $((nw * 15))s"; done
say "  前序已退出 $(date +%T)（等了 $((nw * 15))s，尺=pgrep -f × BUSY_PATS 实测）"

say "== 1) 「面树漂而工件不重建」的正当性：src 零改三把尺 + 面树归因 + 构建闭包尺 =="
git -C "$REPO" cat-file -e "${BASE}^{commit}" 2>/dev/null || die "基线提交 $BASE 不可达（实测 rc=$?）⇒ 改动集没有下界"
say "  基线现取：$(git -C "$REPO" log --format='%h %s' -n 1 "$BASE" | cut -c1-84)…"
NHEAD=$(git -C "$REPO" rev-parse --short HEAD)
[ "$NHEAD" = "$BASE" ] && say "  注：HEAD==$BASE（本批台架改动尚未提交）⇒ 改动集由未提交态承担，下两把尺必须都在" || true
CHG=$( { git -C "$REPO" diff --name-only "${BASE}..HEAD"; git -C "$REPO" diff --name-only HEAD; \
         git -C "$REPO" status --porcelain | sed -E 's/^.{3}//; s#.* -> ##'; } | grep -v '^$' | LC_ALL=C sort -u )
N=$(printf '%s\n' "$CHG" | grep -c .)
[ "$N" -gt 0 ] || die "改动集（提交界 ∪ 未提交）实测 $N 件 ⇒ 本批主张有交付件，尺空转即红（坑 646）"
SRC_CNT=$(printf '%s\n' "$CHG" | grep -cE '^src/' || true)
WT_SRC=$(git -C "$REPO" status --porcelain | sed -E 's/^.{3}//; s#.* -> ##' | grep -cE '^src/' || true)
GATE_CNT=$(printf '%s\n' "$CHG" | grep -cE '^tools/refactor-gate/' || true)
OTHER=$((N - SRC_CNT - GATE_CNT))
[ "$SRC_CNT" = 0 ] || { printf '%s\n' "$CHG" | grep -E '^src/' | sed 's/^/    /' | tee -a "$LOG"
  die "改动集里出现 src/ 路径 $SRC_CNT 件（尺名=过滤后行数）⇒ 本件是零改动批的沿用腿，src 一动就得改回重建腿（art195.sh 语义），不许夹带重建逻辑"; }
[ "$WT_SRC" = 0 ] || die "未提交态里 src/ 有 $WT_SRC 件（尺名=git status --porcelain 路径过滤行数）⇒ 盘上树 ≠ 提交态"
[ "$OTHER" = 0 ] || say "  注意：另有 $OTHER 件（尺名=同上）不在 tools/refactor-gate/ 下，本腿不拦截，文档须点名归因"
say "  src 零改双尺：提交界+未提交合并 $SRC_CNT 件／未提交单尺 $WT_SRC 件（均须 0）｜改动集 $N 件、台架侧 $GATE_CNT 件（尺名随文）"
# 第三把尺：本批起点盘（close196 固化）逐字节复验 + 对上一盘的净增归因
nman=0; mism=0; mislist=""
while read -r s f; do
  [ -n "${s:-}" ] || continue
  nman=$((nman + 1))
  [ -e "$f" ] || { mism=$((mism + 1)); mislist="$mislist $f(缺件)"; continue; }
  cur=$(hex12 "$f"); [ "$cur" = "${s:0:12}" ] || { mism=$((mism + 1)); mislist="$mislist $f($cur≠${s:0:12})"; }
done < "$MAN1"
[ "$mism" = 0 ] || die "起点盘 $MAN1 与现盘漂离 $mism 件（尺名=逐行 hex12 对撞）[$mislist] ⇒ 工件腿起表后树被动过，沿用证伪（坑 636/652）"
NM0=$(grep -c . "$MAN0")
NEWON=$(LC_ALL=C comm -13 <(awk '{print $2}' "$MAN0" | LC_ALL=C sort) <(awk '{print $2}' "$MAN1" | LC_ALL=C sort) | grep -c .)
say "  起点盘 ok：$nman 条（尺名=$MAN1 全行数）逐字节吻合；对照 tree195 $NM0 条，路径净增 $NEWON 条（尺名=comm -13 计）"
# 第四把尺：面树漂动逐条归因（对照侧 = faces.pre195.txt，批 193 开工前指纹；收工后那份是 faces.pre196.txt，
#   用它当对照侧会让"新增 1 张"恒 0 —— 本腿首跑就是死在这条上，红因在尺不在树（坑 653/677b））
NOWF=$O/faces.art196.now
: > "$NOWF"
for f in "$VFACEROOT"/src/*.cj; do printf '%s  %s\n' "$(hex12 "$f")" "$f" >> "$NOWF"; done
VV0=$(grep -c . "$FACES0"); VV1=$(grep -c . "$NOWF")
# 对照侧自证（坑 668）：对照盘必须是**开工前**那份——它不得含本批新增面件，且条数须比现盘少 1
[ "$(grep -cF "$(basename "$FACE196")" "$FACES0")" = 0 ] \
  || die "对照侧 $FACES0 已含本批新增面件 $(basename "$FACE196") ⇒ 拿的是收工后盘，新增尺恒 0（假尺，坑 677i）"
[ "$((VV0 + 1))" = "$VV1" ] || die "对照侧 $VV0 件 → 现盘 $VV1 件不是 +1（尺名=grep -c 逐盘）⇒ 面树多了没登记的东西"
VADD=$(LC_ALL=C comm -13 <(awk '{print $2}' "$FACES0" | LC_ALL=C sort) <(awk '{print $2}' "$NOWF" | LC_ALL=C sort) | grep -c .)
VCHG=$(LC_ALL=C comm -12 <(awk '{print $2}' "$FACES0" | LC_ALL=C sort) <(awk '{print $2}' "$NOWF" | LC_ALL=C sort) \
       | while read -r p; do a=$(awk -v P="$p" '$2==P{print $1}' "$FACES0"); b=$(awk -v P="$p" '$2==P{print $1}' "$NOWF"); [ "$a" != "$b" ] && printf '%s\n' "$p"; done | grep -c .)
UNREG=$(LC_ALL=C comm -13 <(awk '{print $2}' "$FACES0" | LC_ALL=C sort) <(awk '{print $2}' "$NOWF" | LC_ALL=C sort) \
        | LC_ALL=C sort > "$O/faces.art196.add"; grep -c . "$O/faces.art196.add")
FACEBASE=$(basename "$FACE196")
[ "$VADD" = 1 ] || die "面树新增实测 $VADD 件（尺名=comm -13 路径集）≠ 1 ⇒ 本批主张只新增 196A 一张（坑 648①）"
[ "$(cat "$O/faces.art196.add")" = "$FACE196" ] || die "新增件不是 $FACE196（实走 $(cat "$O/faces.art196.add")）⇒ 归因清单对不上（坑 653）"
[ "$VCHG" = 1 ] || die "面树 sha 漂离实测 $VCHG 件（尺名=同路径集内 hex12 对撞）≠ 1 ⇒ 除 main.cj 注册外还有面件在动"
{ [ "$(LC_ALL=C comm -12 <(awk '{print $2}' "$FACES0" | LC_ALL=C sort) <(awk '{print $2}' "$NOWF" | LC_ALL=C sort) \
     | while read -r p; do a=$(awk -v P="$p" '$2==P{print $1}' "$FACES0"); b=$(awk -v P="$p" '$2==P{print $1}' "$NOWF"); [ "$a" != "$b" ] && printf '%s\n' "$p"; done | head -1)" = "$MAIN196" ]; } \
  || die "唯一漂面件不是 $MAIN196 ⇒ 面树改动了没登记的东西（坑 652）"
NVDRIFT=$((VADD + VCHG))
MAIN_PRE_GOT=$(wc -l < "$PREBK"); MAIN_LN=$(wc -l < "$MAIN196")
[ "$MAIN_PRE_GOT" = 1232 ] || die "对照侧 $PREBK 实测 $MAIN_PRE_GOT 行 ≠ 批 192 收盘锚 1232（尺=wc -l）⇒ 备份件不是开工前那一版（坑 652）"
[ "$MAIN_LN" = 1246 ] || die "main.cj 现盘 $MAIN_LN 行 ≠ 锚 1246（尺=wc -l，净增须 =14）⇒ 注册形制与本腿前提不符"
say "  面树账（双尺现取）：$VV0 件 → $VV1 件，新增 $VADD 张（$FACEBASE）／改面 $VCHG 件（main.cj $MAIN_PRE_GOT->$MAIN_LN 行）⇒ 漂动 $NVDRIFT 件全归因"
# 第五把尺：构建输入闭包不含面树（这是"面树动而工件不重建"的结构证，缺它本腿只剩 mtime+sha 两腿）。
#   首版（批 193 实测，坑 677e）把 **verify/cjpm.toml 自己**也放进"命中须 0"的三处里 ⇒
#   该文件第 3 行就是 `name = "verify"`，尺子结构上永不绿（红因是尺不是树，坑 653 同族）。
#   零账只能钉**工件侧**三处：harbor-core 的 toml/lock + 出货库 miaomeng 的 lock。
#   面树那个文件不进零账，改当两个别的用途：① 同形状正则的**落点对照**（已知有一条路径依赖，命中须恰 1，
#   否则"零命中"可能只是正则坏了 = 假白名单，坑 638）；② **方向证**（verify 引 ../miaomeng，
#   不是 miaomeng 引 verify）。
for cf in "$CORETOML" "$CORELOCK" "$MLOCK"; do
  [ -f "$cf" ] || die "闭包尺缺件：$cf 不在盘 ⇒ 三处零账会退化成三条空 grep 恒 0（假绿，坑 638）"
done
CV1=$(grep -c 'verify' "$CORETOML" || true)
CV2=$(grep -c 'verify' "$CORELOCK" || true)
CV3=$(grep -c 'verify' "$MLOCK" || true)
{ [ "$CV1" = 0 ] && [ "$CV2" = 0 ] && [ "$CV3" = 0 ]; } \
  || die "工件侧构建闭包里出现 verify 字样：harbor-core-cj/cjpm.toml=$CV1 harbor-core-cj/cjpm.lock=$CV2 miaomeng/cjpm.lock=$CV3（尺名=grep -c 三处现取）⇒ 「面树不进工件」不再成立，本批必须改走重建腿"
CVPROBE=$(grep -cE "$VDEP_RE" "$VTOML" || true)
[ "$CVPROBE" = 1 ] || die "闭包尺的落点对照不符：$VTOML 里 path=../X 形状实测 $CVPROBE 行 ≠ 1（尺名=grep -cE）⇒ 正则形状失去落点，上面三个 0 可能是假绿（坑 638/653）"
DEP1=$(grep -cE 'path = "\.\./miaomeng"' "$CORETOML")
[ "$DEP1" = 1 ] || die "$CORETOML 里依赖 ../miaomeng 的行实测 $DEP1 ≠ 1（尺名=grep -cE）⇒ 工件源树拓扑变了，闭包尺失去落点（坑 653）"
DEP2=$(grep -cE 'path = "\.\./miaomeng"' "$VTOML")
[ "$DEP2" = 1 ] || die "方向证不符：$VTOML 引 ../miaomeng 实测 $DEP2 ≠ 1（尺名=grep -cE）⇒ 面树与工件的依赖方向变了，本腿的「沿用」前提不成立"
[ "$(grep -cE 'path = "\.\./verify"' "$CORETOML" "$CORELOCK" "$MLOCK" | awk -F: '{t+=$2} END{print t+0}')" = 0 ] \
  || die "工件侧出现指向上游面树的反向路径依赖（尺名=grep -cE 三处求和）⇒ 与 CV1..CV3 的 bare-word 尺互证不符"
say "  闭包 ok：工件侧三处（core.toml/core.lock/miaomeng.lock）verify 命中 $CV1/$CV2/$CV3 全 0；同形状正则对照 $CVPROBE=1 有落点；依赖方向 $DEP2=1（面树引 ../miaomeng）+ $DEP1=1（core 只经 path=../miaomeng 取源）⇒ 面树漂动不改工件字节"

say "== 2) 工件起点未漂（盘上实算 + SUMS + 批 192 双源固化锚，全现取）=="
ARTS='harbor-core-linux-x86_64 miaomeng-cli-linux-x86_64 miaomeng-cli'
declare -A SHA12 FULL BYT MT_E OLD12
NA=0
for f in $ARTS; do
  NA=$((NA + 1))
  [ -s "$ART/$f" ] || die "工件 $ART/$f 缺失或零字节（实测 $(ls -ld "$ART/$f" 2>&1)，坑 536）"
  s=$(sha256sum "$ART/$f" | cut -d' ' -f1)
  SHA12[$f]=${s:0:12}; FULL[$f]=$s; BYT[$f]=$(stat -c%s "$ART/$f")
  mt=$(stat -c %y "$ART/$f"); MT_E[$f]=$(stat -c %Y "$ART/$f")
  [ "${MT_E[$f]}" -lt "$T0" ] || die "$f 的 mtime（$mt）不早于本腿起表 $T0 ⇒ 沿用腿期间盘上工件被重写，读到的不是批 192 出货态"
  say "  $f  sha12=${SHA12[$f]}  mtime=$mt  字节=${BYT[$f]}（尺名：stat -c%s）"
  say "    完整 sha256 ${FULL[$f]}"
  case "$f" in
    *-linux-x86_64) head -c 4 "$ART/$f" | grep -q 'ELF' || die "$f 前 4 字节不是 ELF（实测 [$(head -c 4 "$ART/$f" | tr -d '\0')]）⇒ 拷错了产物";;
  esac
  hits=$(awk -v F="$f" '$2==F' "$ART/SHA256SUMS" | wc -l)
  [ "$hits" = 1 ] || die "$f 在 SHA256SUMS 命中 $hits 行（尺名=awk \$2 精确匹配行数，须恰 1，坑 648）"
  got=$(awk -v F="$f" '$2==F{print $1}' "$ART/SHA256SUMS")
  [ "$got" = "$s" ] || die "$f SUMS 记录[${got:0:12}] ≠ 盘上实算[${s:0:12}] ⇒ 记录与实际不联动（红线②）"
done
say "  工件 $NA 枚（尺名：本腿 ARTS 循环实测计数）sha 与 SUMS 记录逐条等值"
lnsums=$(wc -l < "$ART/SHA256SUMS")
(cd "$ART" && sha256sum -c SHA256SUMS > "$O/artcheck196.log" 2>&1) \
  || die "SHA256SUMS 整份 sha256sum -c 不过（见 $O/artcheck196.log，tail：$(tail -2 "$O/artcheck196.log" | tr '\n' ' ')）⇒ 清单与盘不符，别沿用"
okc=$(grep -c ': OK$' "$O/artcheck196.log")
[ "$okc" = "$lnsums" ] || die "sha256sum -c 的 OK 行 $okc（尺名=grep -c ': OK\$'）≠ 清单 $lnsums 行（尺名=wc -l）⇒ 有行没被校验到或日志截半（坑 648）"
say "  SUMS 整份 ok：$okc:$lnsums（只读，红线②）"
# 配对块自证：本腿必须为**下一批**的收盘 §7 FSM 留下落点（close196 §7 正是从 art194.log 的配对块取 wrapper 锚；
#   若本件改形而不钉这条，批 194 的 §7 会静默没落点＝坑 638 的正面用法）
NPAIR=$(grep -cE '^    完整 sha256 [0-9a-f]{64}$' "$LOG")
[ "$NPAIR" = "$NA" ] || die "本腿日志的『完整 sha256』配对行实测 $NPAIR ≠ 工件枚数 $NA（尺名=grep -cE 整行锚）⇒ 下一批收盘 §7 的锚没有出处（坑 638/648②）"
say "  配对块 ok：$NPAIR 组（尺名=grep -cE 四空格缩进行首锚）⇒ 批 194 的 §7 有落点"
# 固化锚 源①：out/art195.log 的 BUILDINFO 唯一出处行（批 192 出货现印，一行含两枚 64hex）
lB=$(grep -cE '^  （BUILDINFO/README 要抄的唯一出处：' "$ART195LOG")
[ "$lB" = 1 ] || die "art195.log 的 BUILDINFO 出处行命中 $lB ≠ 1（尺名=grep -cE 行首锚）⇒ 出货痕形状变了，双源交叉失锚（坑 648②/653）"
nh64=$(grep -m1 'BUILDINFO/README 要抄的唯一出处' "$ART195LOG" | grep -oE '[0-9a-f]{64}' | wc -l)
[ "$nh64" = 2 ] || die "BUILDINFO 行内 64hex 实测 $nh64 枚 ≠ 2（core/cli 各一，尺名=grep -oE 计数）⇒ 该行被改写，抽取会错位（坑 648②）"
B_CORE=$(grep -m1 'BUILDINFO/README 要抄的唯一出处' "$ART195LOG" | sed -nE 's/.*harbor-core-linux-x86_64 sha256 ([0-9a-f]{64}).*/\1/p')
B_CLI=$(grep -m1 'BUILDINFO/README 要抄的唯一出处' "$ART195LOG" | sed -nE 's/.*miaomeng-cli-linux-x86_64 sha256 ([0-9a-f]{64}).*/\1/p')
{ [ ${#B_CORE} = 64 ] && [ ${#B_CLI} = 64 ]; } || die "从 art195.log 抽 64hex 失败：core=[${#B_CORE}] cli=[${#B_CLI}]（坑 646）"
# 固化锚 源②：DELAY-195-68.md「三枚工件现值」段——用**整串 grep -cF 命中**做交叉，不重复解析（避免两套尺各自漂）
dc=$(grep -cF "$B_CORE" "$DELAY"); dl=$(grep -cF "$B_CLI" "$DELAY")
{ [ "$dc" -ge 1 ] && [ "$dl" -ge 1 ]; } \
  || die "批 192 固化两枚在 DELAY-195 记录件里零点名（core 命中 $dc cli 命中 $dl，尺名=grep -cF 整串）⇒ 双源不互证，本腿停（坑 651）"
[ "${FULL[harbor-core-linux-x86_64]}" = "$B_CORE" ] || die "盘上实算 core[${FULL[harbor-core-linux-x86_64]:0:12}] ≠ 批 192 固化[${B_CORE:0:12}] ⇒ 工件被换过，沿用证伪"
[ "${FULL[miaomeng-cli-linux-x86_64]}" = "$B_CLI" ] || die "盘上实算 cli[${FULL[miaomeng-cli-linux-x86_64]:0:12}] ≠ 批 192 固化[${B_CLI:0:12}] ⇒ 工件被换过，沿用证伪"
say "  批 192 固化锚双源等值且撞平现盘：core=${B_CORE:0:12} cli=${B_CLI:0:12}（源① art195.log 恰 1 行含 2 枚 64hex／源② DELAY-195 整串命中 core $dc 行、cli $dl 行，尺名随文）"
# 台账现取批 192 行（上一批账）——Δ 与 §3 的三方等值共用这一把尺
lv(){ awk -F, -v B="$1" -v A="$2" '$2==B && $3==A{b=$4; d=$5} END{print b"_"d}' "$LEDGER"; }
G192C=$(lv 192 core); G192L=$(lv 192 cli)
[ "${G192C#_}" != "_" ] && [ -n "${G192C#_}" ] || die "台账取不到批 192 core 行（实测 [$G192C]）⇒ 上一批包体账断了，没有对照值"
[ "${G192L%_}" != "_" ] && [ -n "${G192L%_}" ] || die "台账取不到批 192 cli 行（实测 [$G192L]）⇒ 同上"
B192C=${G192C%_*}; B192L=${G192L%_*}
for v in B192C B192L; do chknum "$v" "${!v}"; done
# 第三枚（wrapper）：锚取 art194.log 配对块（批 192 未换 wrapper，其唯一 64hex 出处在那儿）
WPAIR=$(awk '$1=="miaomeng-cli" && $2 ~ /^sha12=/{sha=substr($2,7); getline nx; if (nx ~ /^    完整 sha256 [0-9a-f]{64}$/){split(nx,a," "); if (substr(a[3],1,12)==sha) c++}} END{print c+0}' "$ART194LOG")
[ "$WPAIR" = 1 ] || die "art194.log 的 wrapper 配对块实测 $WPAIR 组 ≠ 1（尺名=awk sha12 行 + 紧邻完整 sha256 行前 12 位互证）⇒ 第三枚锚取不到，拒绝凭空补（坑 587）"
W_OLD=$(awk '$1=="miaomeng-cli" && $2 ~ /^sha12=/{getline nx; if (nx ~ /^    完整 sha256 [0-9a-f]{64}$/){split(nx,a," "); print a[3]; exit}}' "$ART194LOG")
W_OB=$(grep -m1 'miaomeng-cli .*字节=' "$ART194LOG" | sed -nE 's/.*字节=([0-9]+).*/\1/p')
[ ${#W_OLD} = 64 ] || die "wrapper 64hex 抽取长度异常 ${#W_OLD}（坑 646）"
[ -n "$W_OB" ] || die "art194.log 里 wrapper 行的 字节= 字段抽不到（实测 [$W_OB]，尺名=sed 整行锚定捕获组）⇒ 锚缺失，拒绝凭空补（坑 646）"
chknum W_OB "$W_OB"
[ "$W_OB" -gt 0 ] || die "wrapper 锚字节实测 $W_OB 非正（尺名=同上）⇒ 切片落空被算术吞成 0，Δ 尺没有对照值（坑 677f：gawk 在 UTF-8 下 RSTART/RLENGTH 按**字符**计，substr 的 +9/-9 字节偏移假设把「字节=」三字符当九字节，静默切空）"
wrec=$(awk -v F=miaomeng-cli '$2==F{print $1}' "$ART/SHA256SUMS")
[ "$wrec" = "$W_OLD" ] || die "wrapper SUMS 记录[${wrec:0:12}] ≠ art194.log 锚[${W_OLD:0:12}] ⇒ 记录与配对痕不联动（红线②）"
wdel=$(grep -cF "${W_OLD:0:12}" "$DELAY")
[ "$wdel" -ge 1 ] || die "wrapper sha12 在 DELAY-195 记录件里零点名（实测 $wdel，尺名=grep -cF 前 12 位）⇒ 第三枚没有双源，拒绝凭空补（坑 587）"
[ "${FULL[miaomeng-cli]}" = "$W_OLD" ] || die "wrapper 盘上实算[${FULL[miaomeng-cli]:0:12}] ≠ art194.log 锚[${W_OLD:0:12}] ⇒ 启动包装被换过，沿用证伪"
say "  wrapper 锚撞平：${W_OLD:0:12} 字节 $W_OB == 现盘 ${BYT[miaomeng-cli]}（尺名=awk 配对块 vs stat -c%s；DELAY 点名 $wdel 行）"
# Δ 字节（现盘 vs 批 192 台账/配对痕锚；本批沿用 ⇒ 三枚全须 0）
DELTA_C=$(( BYT[harbor-core-linux-x86_64] - B192C ))
DELTA_L=$(( BYT[miaomeng-cli-linux-x86_64] - B192L ))
DELTA_W=$(( BYT[miaomeng-cli] - W_OB ))
{ [ "$DELTA_C" = 0 ] && [ "$DELTA_L" = 0 ] && [ "$DELTA_W" = 0 ]; } \
  || die "工件字节数与批 192 锚不等：core Δ=$DELTA_C（台账 ${B192C}）cli Δ=$DELTA_L（台账 ${B192L}）wrapper Δ=$DELTA_W（art194 ${W_OB}）（尺名=stat -c%s 相减）⇒ 盘上件不是批 192 那一版（坑 668）"
say "  三枚 Δ字节 $DELTA_C/$DELTA_L/$DELTA_W（core/cli 锚取台账批 192 行 \$4、wrapper 取 art194.log 配对块 字节=（尺名随文，均 stat -c%s 口径））"
# 旁证：批 192 构建侧同产物落盘件若还在，必须与出货态逐字节同（构建真实性已由 art195 腿证，这里只防换件）
if [ -s "$O/art195/harbor-core" ]; then
  cmp -s "$O/art195/harbor-core" "$ART/harbor-core-linux-x86_64" \
    || die "批 192 构建输出 $O/art195/harbor-core 与出货态 cmp 不同（实测 构建侧=$(hex12 "$O/art195/harbor-core") 出货侧=${SHA12[harbor-core-linux-x86_64]}）⇒ 出货件非该轮构建物"
  say "  旁证 ok：$O/art195/harbor-core 与出货 core 逐字节同（尺名=cmp 静默通过）"
else
  say "  旁证缺位：$O/art195/harbor-core 不在盘（实测 $(ls -ld "$O/art195" 2>&1 | head -1)）⇒ 沿用只剩 mtime+SUMS+双源固化锚三腿"
fi

say "== 3) 包体账（A2：本批 Δ=0 锚点行；对照侧 pre195 必须不等值并把 Δ 归给批 192）=="
# 对照侧方向与本批相反：pre195 = 批 191 出货态，批 192 重建过 ⇒ 现盘与它必须**不同**，且差值须等于批 192 的 Δ
PRE_OK=0
for f in harbor-core-linux-x86_64 miaomeng-cli-linux-x86_64; do
  OLD12[$f]=$(hex12 "$PRE195/$f")
  if cmp -s "$PRE195/$f" "$ART/$f"; then
    die "$f 与对照侧 $PRE195/$f 逐字节相同 ⇒ pre195 是批 191 出货态而批 192 重建了工件（Δ=-16），两枚不可能同；说明对照侧被覆盖或盘上件被回滚（坑 528/652）"
  fi
  OB=$(( $(stat -c%s "$PRE195/$f") ))
  say "  $f pre195 ${OLD12[$f]}/$OB → 现盘 ${SHA12[$f]}/${BYT[$f]}（Δ 归批 192，实测 $(( ${BYT[$f]} - OB ))，尺名=stat -c%s 相减）"
  PRE_OK=$((PRE_OK + 1))
done
[ "$PRE_OK" = 2 ] || die "对照侧腿实测处理 $PRE_OK 枚 ≠ 2 枚（尺名=循环自增）⇒ 有件静默跳过（坑 648①）"
# 三方等值：台账 == §2 固化锚 == 盘上实算（G192C/G192L 由 §2 现取，本处只做等值闸）
{ [ "$B192C" = "${BYT[harbor-core-linux-x86_64]}" ] && [ "$B192L" = "${BYT[miaomeng-cli-linux-x86_64]}" ]; } \
  || die "包体等值不过：台账批 192 core[$B192C]/cli[$B192L]（尺名=awk -F, \$4）vs 盘上 core[${BYT[harbor-core-linux-x86_64]}]/cli[${BYT[miaomeng-cli-linux-x86_64]}]（尺名=stat -c%s）"
say "  三方等值：台账批 192 行 == §2 固化锚（art195.log BUILDINFO + DELAY 整串点名）== 盘上实算（core=$B192C cli=$B192L）⇒ 包体账与上一批逐字节同"
# Δ=0 锚点行：record 现场 stat 现算，本件不手写数字
PRE193=$(awk -F, '$2=="193"' "$LEDGER" | wc -l)
if [ "$PRE193" != 0 ]; then
  BK=$O/SIZES.csv.b193r
  [ -e "$BK" ] && die "$BK 已存在 ⇒ 备份侧不许二次覆盖（坑 528）；确要再来一轮先改名留轮次"
  cp -p "$LEDGER" "$BK" || die "台账备份失败（$(ls -ld "$O" 2>&1)）"
  python3 - "$LEDGER" "$BK" <<'PYL'
import csv, sys
led, bak = sys.argv[1], sys.argv[2]
lines = open(led, encoding='utf-8').read().split('\n')
keep, cut = [], []
for i, ln in enumerate(lines):
    if not ln.strip() or ln.lstrip().startswith('#'):
        keep.append(ln); continue
    try:
        f = next(csv.reader([ln]))
    except Exception as e:
        raise SystemExit(f"FATAL 台账第 {i+1} 行解析失败：{e}")
    (cut if len(f) > 1 and f[1] == '193' else keep).append(ln)
if len(cut) != 2:
    raise SystemExit(f"FATAL 摘到的批 193 行实测 {len(cut)} 条 ≠ 2（core/cli 各一）⇒ 台账形状变了，先人工看（坑 653）")
open(led, 'w', encoding='utf-8').write('\n'.join(keep))
new = open(led, encoding='utf-8').read().split('\n')
if [l for l in new if l.strip() and not l.lstrip().startswith('#')] != [l for l in keep if l.strip() and not l.lstrip().startswith('#')]:
    raise SystemExit("FATAL 摘行后留下的内容不逐条等值 ⇒ 写坏了台账（坑 667）")
print(f"    摘行 ok：摘 {len(cut)} 条（备份 {bak}）")
PYL
  [ $? = 0 ] || die "台账摘行失败 ⇒ 不许在带旧行的台账上再 record（坑 667）"
fi
CHK193=$(awk -F, '$2=="193"' "$LEDGER" | wc -l)
[ "$CHK193" = 0 ] || die "record 前置批 193 行实测 $CHK193 条 ≠ 0 ⇒ 前置零命中闸没闭上（坑 667）"
say "  台账前置：上一轮行数现取 $PRE193 条、record 前复核 $CHK193 条（尺名=awk -F, 第 2 列；首轮 $PRE193=0 时空转是预期）"
g0=$(grep -vc '^#' "$LEDGER"); w0=$(wc -l < "$LEDGER")
NOTE="批 193 src 零字节／面树动 2 件的沿用腿（非重建）：改动集现取 $N 件（尺名：git 提交界∪未提交去重行数）全落 tools/refactor-gate/，仓外新增 verify/src/$FACEBASE 与 main.cj 注册；工件沿用批 192 出货态，盘上实算 core=${BYT[harbor-core-linux-x86_64]} cli=${BYT[miaomeng-cli-linux-x86_64]}（尺名：stat -c%s）与台账批 192 行、DELAY-195 表字节锚、art195.log BUILDINFO 三方等值；构建闭包工件侧三处（core.toml/core.lock/miaomeng.lock）verify 命中 0/0/0、同形状正则对照须恰 1（防正则坏了冒充零命中）⇒ 面树不进工件；Δ=0 锚点行"
python3 "$LEDGER_TOOL" record --batch 193 --dir "$ART" --note "$NOTE" --strict \
  || die "sizeledger record --batch 193 失败（rc=$?）⇒ Δ=0 锚点没落地（#25），不许出货"
POST193=$(awk -F, '$2=="193"' "$LEDGER" | wc -l)
[ "$POST193" = 2 ] || die "record 之后批 193 行实测 $POST193 条 ≠ 2（尺名=同上前置闸）⇒ 追加形状与 core/cli 两工件不符（坑 648①/667）"
g1=$(grep -vc '^#' "$LEDGER"); w1=$(wc -l < "$LEDGER")
[ "$g1" = $(( g0 + 2 )) ] || die "台账非注释行 $g0 → $g1（尺名=grep -vc 井号首列，含表头；应 +2）⇒ 工具没按预期追加"
[ "$w1" = $(( w0 + 2 )) ] || die "台账总行数 $w0 → $w1（尺名=wc -l 含 # 头；应 +2）⇒ record 顺手重排了头部"
G193C=$(lv 193 core); G193L=$(lv 193 cli)
[ "${G193C%_*}" = "${BYT[harbor-core-linux-x86_64]}" ] && [ "${G193C#*_}" = "0" ] \
  || die "批 193 core 行反读不符：bytes[${G193C%_*}] Δ[${G193C#*_}] 期望 [${BYT[harbor-core-linux-x86_64]}/0]（尺名=awk -F, 第 4/5 列）"
[ "${G193L%_*}" = "${BYT[miaomeng-cli-linux-x86_64]}" ] && [ "${G193L#*_}" = "0" ] \
  || die "批 193 cli 行反读不符：bytes[${G193L%_*}] Δ[${G193L#*_}] 期望 [${BYT[miaomeng-cli-linux-x86_64]}/0]（尺名=同上）"
say "  已写批 193 锚点：$g0 → $g1 含表头非注释行（$w0 → $w1 总行，三把尺互差表头/# 头，坑 655）；反读 core ${G193C%_*}/Δ${G193C#*_} cli ${G193L%_*}/Δ${G193L#*_}"
python3 "$LEDGER_TOOL" chain > "$O/art196.chain.log" 2>&1
crc=$?
sed 's/^/    /' "$O/art196.chain.log" | tee -a "$LOG"
[ "$crc" = 0 ] || die "sizeledger chain 退出码 $crc（实测 tail：$(tail -2 "$O/art196.chain.log" | tr '\n' ' ')）⇒ 台账有漏记（RED），先补批再谈沿用（坑 625）"
grep -q '^链核结论：无漏记（RED 0 条）$' "$O/art196.chain.log" \
  || die "链核输出里没有『链核结论：无漏记（RED 0 条）』整行（实测末行 [$(tail -1 "$O/art196.chain.log")]）⇒ 工具文案漂了，本腿失锚（坑 653）"
LIST_PAT='未重建工件而台账无行（合法，但建议补 Δ=0 锚点）：|需锚点（该批工件未变却没有零变化行'
nl=$(grep -cE "$LIST_PAT" "$O/art196.chain.log")
[ "$nl" = 2 ] || die "链核缺锚清单行实测 $nl 行 ≠ 2（尺名=grep -cE 两条行首段锚，坑 648②）⇒ 工具文案变了，193 的探测会静默恒真（坑 638/653）"
gapc=$(grep -E "$LIST_PAT" "$O/art196.chain.log" | grep -oE '(^|[^0-9])193([^0-9]|$)' | wc -l)
[ "$gapc" = 0 ] || die "record 之后链核仍把批 193 列进缺锚清单（实测 193 词元 $gapc 处，尺名=清单行内独立词元计数）⇒ 锚点行没被认账（坑 625）"
REDN=$(grep -oE 'RED [0-9]+ 条' "$O/art196.chain.log" | tail -1 | grep -oE '[0-9]+' | head -1)
chknum REDN "$REDN"
say "  链核 ok：RED $REDN 条｜清单行 $nl 条在盘｜批 193 已退出清单（实测残留 $gapc）"

say "== 4) 版本串现取 + 与批 192 痕等值（旗标 -v，坑 591）=="
VER=$(run "\"$ART/miaomeng-cli-linux-x86_64\" -v 2>&1 | head -1")
case "$VER" in
  "Mihomo Meta "*) : ;;
  *) die "版本串读数异常：[$VER]（须以 \"Mihomo Meta \" 开头）⇒ 工件被换或 -v 行为变了";;
esac
vhits=$(grep -cE '^  版本串命中：Mihomo Meta ' "$ART195LOG")
[ "$vhits" = 1 ] || die "art195.log 里『版本串命中』行实测 $vhits ≠ 1（尺名=grep -cE 行首锚，坑 648②）⇒ 批 192 的版本锚没有原件（坑 587）"
VER192=$(sed -nE 's/^  版本串命中：(.*)$/\1/p' "$ART195LOG" | head -1)
[ "$VER" = "$VER192" ] || die "版本串与批 192 不等：现取[$VER] vs 痕[$VER192] ⇒ 同一枚 sha 却换了串，串与件对不上，沿用证伪"
say "  版本串命中且与批 192 痕等值：$VER"
say "  对照件点名（本批不改文档正文，只点名）：工单 stage/SSH-196.md、记录件 records/SSHSESS-196-176.md（$([ -s "$REC/SSHSESS-196-176.md" ] && echo 在盘 || echo 未落盘)）"

say "== 5) 台架 ↔ 仓内链件逐件对拍（本腿只验，不做回灌：回灌属批尾快照动作）=="
SYNC="step196.sh rebase196.sh close196.sh teeth196a.sh order191.sh"
nsn=0; ncmp=0
for f in $SYNC; do
  [ -f "$GG/$f" ] || die "仓内链件 $GG/$f 不在盘（尺名=逐件 [ -f ]）⇒ 台架↔仓内清单脱节（坑 638）"
  [ -f "$G/$f" ] || die "台架副本 $G/$f 不在盘（尺名=逐件 [ -f ]）⇒ 同上"
  cmp -s "$GG/$f" "$G/$f" || die "$f 台架与仓内不符（实测 仓内=$(hex12 "$GG/$f") 台架=$(hex12 "$G/$f")）⇒ 两棵树各说各话，判定痕不可追溯（坑 638）"
  nsn=$((nsn + 1))
  [ "$(hex12 "$GG/$f")" = "$(hex12 "$G/$f")" ] && ncmp=$((ncmp + 1))
done
[ "$nsn" = "$ncmp" ] || die "对拍件数 $nsn ≠ sha 等值件数 $ncmp ⇒ 有件静默没比（坑 648①）"
say "  台架==仓内：$nsn 件（尺名=SYNC 列表逐件 [ -f ] 计数）cmp 全等"
say "  本件自身：台架 $(hex12 "$G/art196.sh") / 仓内 $(hex12 "$GG/art196.sh")（回灌后须同串，此处不等只提示 ⇒ 本腿是最后写的件）"

say "== 6) 收盘复验：起点盘 + 在线件（红线①真正有牙的是这条）=="
nchk=0; bad2=0; badlist=""
while read -r s f; do
  [ -n "${s:-}" ] || continue
  nchk=$((nchk + 1))
  cur=$(hex12 "$f") || { bad2=$((bad2 + 1)); badlist="$badlist $f(不可读)"; continue; }
  [ "$cur" = "${s:0:12}" ] || { bad2=$((bad2 + 1)); badlist="$badlist $f($cur≠${s:0:12})"; }
done < "$MAN1"
[ "$bad2" = 0 ] || die "本腿期间树被动过 $bad2 处（尺名=盘内 $nchk 条逐件 hex12）[$badlist] ⇒ 出货内容 ≠ 收盘被验内容（坑 636）"
ON1=$(online_fp)
[ "$ON1" = "$ON0" ] || die "在线 $ONLINE 在本腿期间变了（$ON0 → $ON1）⇒ 撞红线①：绝不碰在线 harbor-core"
say "  起点盘复验 ok（$nchk 条逐字节同）；在线件指纹复验 ok（$ON1 与开工前逐字同）"

say "== 判定 =="
JARGS=("$NVDRIFT" "$N" "$SRC_CNT" "$WT_SRC" \
  "$VADD" "$FACEBASE" "$MAIN_PRE_GOT" "$MAIN_LN" "$MAIN_PRE_GOT" \
  "$CV1" "$CV2" "$CV3" \
  "$NA" "${SHA12[harbor-core-linux-x86_64]}" "${SHA12[miaomeng-cli-linux-x86_64]}" "${SHA12[miaomeng-cli]}" \
  "$DELTA_C" "$DELTA_L" "$DELTA_W" \
  "$okc" "$lnsums" "${BYT[harbor-core-linux-x86_64]}" "${BYT[miaomeng-cli-linux-x86_64]}" \
  "$g0" "$g1" "$REDN" "$gapc" \
  "${OLD12[harbor-core-linux-x86_64]}" "${SHA12[harbor-core-linux-x86_64]}" \
  "${OLD12[miaomeng-cli-linux-x86_64]}" "${SHA12[miaomeng-cli-linux-x86_64]}" \
  "$vhits" "$nsn" "$nman" "$NM0" "$NEWON")
JLINE=$(jbuild "${JARGS[@]}")
NSEG=$(awk -F'｜' '{print NF}' <<<"$JLINE")
[ "$NSEG" = "$NSEGD" ] || die "判定行段数实测 $NSEG ≠ 样板 $NSEGD ⇒ 有段在本腿中途被改形（坑 648②）"
for anc in '沿用腿（批 193 src 零字节而面树动 ' '改动集现取 ' '面树归因 新增 ' '构建闭包 verify 命中 ' '工件 ' 'SUMS 整份 ' '包体三方等值 ' '台账 ' '对照侧 pre195 不等值 ' '台架==仓内 ' '起点盘 tree196 '; do
  ca=$(grep -oF "$anc" <<<"$JLINE" | wc -l)
  [ "$ca" = 1 ] || die "判定行锚「$anc」实测 $ca 次 ≠ 1（尺名=grep -oF 出现次数，非 grep -c 行次）⇒ 锚不唯一，逐段抽取会错位（坑 648②/664）"
done
# 槽 36、read 表只列 12 位 + 一个吞余量位 TRE（坑 677g：read 末位吞掉全部余量 ⇒ 尾位必假红），
#   真正的逐位钉死靠下一条**全串等值**（坑 662：只钉前若干位等于给后面的位留假绿）。
read -r T1 T2 T3 T4 T5 T6 T7 T8 T9 T10 T11 T12 TRE <<<"$(jextract "$JLINE")"
XR=$(jextract "$JLINE")
[ "$XR" = "${JARGS[*]}" ] \
  || die "判定行反抽**全串** ≠ 现取值序列（槽位两侧均现取）：抽[${XR:0:200}] / 现[${JARGS[*]:0:200}] ⇒ 有段印了现值却没被尺钉住（假绿方向，坑 662/668）"
[ -n "$T1" ] && [ -n "$T12" ] || die "反抽位没填满（T1=[$T1] T12=[$T12]）⇒ 字段数与模板不符（坑 648②）"
for v in T1 T2 T3 T4 T5 T7 T8 T9 T10 T11 T12; do chknum "$v" "${!v}"; done
{ [ "$T1" = "$NVDRIFT" ] && [ "$T2" = "$N" ] && [ "$T3" = "$SRC_CNT" ] && [ "$T4" = "$WT_SRC" ] \
  && [ "$T5" = "$VADD" ] && [ "$T6" = "$FACEBASE" ] && [ "$T7" = "$MAIN_PRE_GOT" ] && [ "$T8" = "$MAIN_LN" ] \
  && [ "$T9" = "$MAIN_PRE_GOT" ] && [ "$T10" = "$CV1" ] && [ "$T11" = "$CV2" ] && [ "$T12" = "$CV3" ]; } \
  || die "判定行反抽值与现取值不等：抽[$T1 $T2 $T3 $T4 $T5 $T6 $T7 $T8 $T9 $T10 $T11 $T12] / 现[$NVDRIFT $N $SRC_CNT $WT_SRC $VADD $FACEBASE $MAIN_PRE_GOT $MAIN_LN $MAIN_PRE_GOT $CV1 $CV2 $CV3]（坑 662）"
NALL=$(tr ' ' '\n' <<<"$(jextract "$JLINE")" | grep -c .)
[ "$NALL" = "${#DJ[@]}" ] || die "反抽总词元实测 $NALL ≠ 模板槽位 ${#DJ[@]} ⇒ 有段整段没被抽到（坑 648②）"
# 有牙闸（每条都可假，不是恒真不变量；第二侧尽量走**独立出处现读**，否则同刻同源＝恒真，坑 668）
{ [ "$T3" = 0 ] && [ "$T4" = 0 ]; } \
  || die "判定行 src 两槽 [$T3/$T4] 非 0 ⇒ 沿用腿自己主张 src 动了，与『工件不重建』矛盾（坑 662）"
NNOW=$( { git -C "$REPO" diff --name-only "${BASE}..HEAD"; git -C "$REPO" diff --name-only HEAD; \
          git -C "$REPO" status --porcelain | sed -E 's/^.{3}//; s#.* -> ##'; } | grep -v '^$' | LC_ALL=C sort -u | grep -c . )
[ "$NNOW" = "$T2" ] || die "判定行改动集 $T2 件 ≠ 打印前重读 $NNOW 件（尺名=同一 git 口径现算第二次）⇒ 判定期间树被动过（坑 668）"
NOWFACE=$(for f in "$VFACEROOT"/src/*.cj; do printf '%s  %s\n' "$(hex12 "$f")" "$f"; done | grep -c .)
[ "$NOWFACE" = "$VV1" ] || die "面树件数 $VV1 ≠ 打印前重读 $NOWFACE（尺名=同一 glob 现计）⇒ §1 之后面树又动了（坑 668）"
[ "$T5" = 1 ] || die "面树新增 $T5 ≠ 1 ⇒ 本批主张只新增一张面（坑 648①）"
[ "$T5" = "$VADD" ] || die "判定行新增张数 $T5 ≠ 本腿实测 $VADD ⇒ 反抽与现取不同源（坑 662）"
[ "$((T8 - T7))" = 14 ] || die "判定行 main 净增 $((T8 - T7)) ≠ 14（冒烟块 13 + 全量尾巴 1，尺=同段两值相减）⇒ 注册形制变了（坑 662）"
[ "$NA" = 3 ] || die "工件枚数实测 $NA ≠ 3（尺名=§2 循环计数）⇒ 出货盘形状变了，包体账的两枚口径要重列"
[ "$REDN" = 0 ] || die "链核 RED $REDN 条 ≠ 0 ⇒ 台账有漏记，本腿不许在漏记上出货（坑 625）"
[ "$gapc" = 0 ] || die "批 193 残留缺锚清单 $gapc 处 ⇒ 锚点行没落地（坑 625）"
DONE=1
say "$JLINE"
grep -qF "$JLINE" "$LOG" || { echo "FATAL 判定行没落盘（坑 179③：逐行 tee 后仍要现盘复核）LOG=$LOG"; exit 1; }
say "  （BUILDINFO/README 要抄的唯一出处：harbor-core-linux-x86_64 sha256 ${FULL[harbor-core-linux-x86_64]}；  miaomeng-cli-linux-x86_64 sha256 ${FULL[miaomeng-cli-linux-x86_64]}；  miaomeng-cli sha256 ${FULL[miaomeng-cli]}——沿用态即批 192 出货三枚，出处 out/art195.log 与 out/art194.log，别凭记忆填）"
chown zen:zen "$LOG" "$O/artcheck196.log" "$O/art196.chain.log" "$O/faces.art196.now" "$O/faces.art196.add" "$LEDGER" 2>/dev/null
echo done
