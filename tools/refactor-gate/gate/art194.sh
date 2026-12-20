#!/bin/bash
# 批 191 工件腿（脚本号 = 批号 + 3 ⇒ 194）：**沿用证明腿，不是重建腿**。
#
# 定性：批 191 是取证批、不入树——src/ 与仓外面树 /home/zen/MiaoMeng/verify 两棵树零字节改动
#   （§1 双尺 + 指纹盘现验），全部改动落 tools/refactor-gate/ 之下（四把新尺 + nc194 六臂 +
#   step194 链件 + 工单/记录件）。证据 = records/BOUND-194-71.md，裁决票在 stage/BOUND-194.md §8。
#   与批 190 同形（那一批也是零改动沿用批），所以本腿职责仍是"用现取证据说明沿用建立在真验过之上"，
#   而不是抄旧 sha：本件**不写死任何 sha 字面量**，三方（盘上实算 / SHA256SUMS 记录 / 批 190 出货痕
#   out/art193.log 判定区）逐条现场对拍才许记等值。
#
# fork 自 gate/art193.sh（302 行，批 190 沿用腿；该件本身 fork 自台架 art192.sh 280 行）。
# 相对 art193 的变更点（逐条带出处，别把批 190 的历史叙事当本批证据）：
#   J1 锚件号全换：BASE 7f64c8c → 7c738d8（批 190 ④d 收盘提交 = 批 191 起点）；固化锚双源从
#      "ORDTEETH §11 表行 + art192.log" 换成 **"art193.log 判定区 + SHA256SUMS"**（本批记录件
#      BOUND-194-71.md 不含工件表——它只登记四把尺的 sha12，工件账不在它的射程内）；
#      台账对照行 189 → 190；sizeledger record --batch 190 → 191。
#   J2 抽取式随实印形重写（坑 653：探针先在盘单跑看命中数）。art193.log 的工件区不是 art192.log 的
#      "name sha256 <64hex>" 单行形，而是两行配对：
#        "  <name>  sha12=<12>  mtime=<…>  字节=<N>（尺名：stat -c%s）" + "    完整 sha256 <64hex>"
#      ⇒ 本件按"sha12 行取 (name,sha12,字节)、紧跟的完整 sha256 行取 64hex"配对，并加三条单值闸：
#      枚数由配对实测计数、sha12 必须等于完整 sha256 的前 12 位（防日志被拼接/截半，坑 561/648②）。
#   J3 版本串锚随 art193 实印形改（art193.sh:286 那条 "^  版本串 Mihomo Meta " 在 art193.log 上恒 0
#      命中——它是给 art192.log 写的；本批现盘实印是 "  版本串命中且与批 189 等值：Mihomo Meta …"）
#      ⇒ 整行锚到 "：" 后取值，命中数须恰 1（坑 651：固化串的出处只在写它的那一批有效）。
#   J4 沿用 close193/art193 的坑 664 新口径：**正则字符类内不出现非 ASCII 字节**（LC_ALL=C 下取补类
#      按字节 ⇒ 共享首字节的全角被一并排除、抽取静默不中）；跨全角段只用字面量锚 + greedy 前缀。
#      本件的自扫腿（§5）扫**全部** $GG/*.sh（与 close194 §13 同范围），命中非 ASCII 或反引号即 die，
#      并把三数落 $O/static.art194.txt 与 close194 的 $O/static.close194.txt **逐值交叉**（两把独立实现）。
#   J5 互斥列表去批 190 的 CPU 密集件（mb193/bench193），加本批证据腿 nc194（坑 435：取证腿在跑时
#      不得插编译/重算）。
#   J6 三条红线一条不省：不碰在线 harbor-core（开工/收盘双验，真正有牙的是后者）；SHA256SUMS 只读；
#      台账唯一由 sizeledger record 追加、chain 走独立证据源（坑 625）。
#   J7 art193 §1 的"另有 N 件不在 tools/ 下只提示不拦截"降级保留，但本批另加一把**方向相反的尺**：
#      主仓 src/common/tag/tag.cj 必须**不存在**（Tag 真搬属工单 §8 待裁决项，若哪天它悄悄进了树，
#      本腿的"取证批"前提就破了）——这条在 step194 §1/close194 §2 各有一把，这里是第三把。
#
# 纪律：sha12 = sha256sum | cut -c1-12，不是 sha1sum（坑 655）；判定行计数全现取（坑 648①）；
#   印计数必带尺名（坑 655）；"命中须为 0"的探针先断言探针有落点（坑 638）；多流比较禁双 here-string
#   （坑 660）；零字节/缺件即 FATAL 且走 die 不走裸 exit（坑 536/649：裸 exit 只留 trap 通用痕）；
#   root 启动、跑测经 runuser zen（坑 468/529/591：版本旗标是 -v）；判定行自己 tee 落盘后现盘复核
#   （坑 179③/561）；绿必须带牙（坑 489）；先问落点再动手（坑 656）。
set -u
export LC_ALL=C
G=${G:-/home/zen/cjtmp/gate}
O=${O:-$G/out}
LOG=$O/art194.log
EXPECT=${ART194_EXPECT:-/home/zen/cjtmp}
MM=${MM:-/home/zen/MiaoMeng}
MMREPO=$MM/miaomeng
GG=$MMREPO/tools/refactor-gate/gate
REC=$MMREPO/tools/refactor-gate/records
ART=$MM/artifacts/beta1
LEDGER=$MM/tracking/SIZES.csv
LEDGER_TOOL=$MM/tracking/tools/sizeledger.py
PRE192=$MM/artifacts/pre192            # 批 189 对照侧（批 190 已证 == 出货态 ⇒ 传递闭包旁证）
MAN192=${ART194_MAN:-$REC/tree192.manifest}   # 28 条起点盘（AGENTS"批 189 起的新锚"段；本批 src 零改 ⇒ 仍是全绿起点）
BASE=${ART194_BASE:-7c738d8}           # 批 190 ④d 收盘提交 = 批 191 起点（坑 652：这是"批 191 开工前"）
ART193LOG=$O/art193.log                # 批 190 出货腿的痕（本腿固化锚的唯二原件之一）
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }   # 坑 468/529：探针也一律 uid 1000 经 runuser

# ---- 守卫先于一切副作用（J6/H1 同形）：三条 FATAL 全裸 echo + exit，此刻 $LOG 尚不存在 ----
[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
case "$O" in
  "$EXPECT"/*) : ;;
  *) echo "FATAL 落点越界（坑 656）O=$O 不在前缀 $EXPECT 内；沙箱跑请同行前缀赋值 O=… 或 ART194_EXPECT=…"; exit 1 ;;
esac
exec 9>/tmp/art194.lock
flock -n 9 || { echo "FATAL 已有另一条 art194 持锁 ⇒ 坑 435 不许并发"; exit 1; }
mkdir -p "$O"; : > "$LOG"
say(){ printf '%s\n' "$*" | tee -a "$LOG"; }
die(){ say "ART194: FAIL $*"; DONE=1; exit 1; }   # die 自带判定行 ⇒ DONE=1 抑制 trap 兜底双打
chknum(){ # 单值数字断言（close194.sh:223 同尺；坑 648②：抽出的值须恰一行且全数字）
  local nm=$1 v=$2
  [ -n "$v" ] || { die "抽取值 $nm 为空 ⇒ 上游实印形状变了（坑 646）"; }
  [ "$(printf '%s\n' "$v" | grep -c .)" = 1 ] || { die "抽取值 $nm=[$v] 多行 ⇒ 抽取没整行锚定（坑 648）"; }
  case "$v" in (*[!0-9]*) die "抽取值 $nm=[$v] 含非数字 ⇒ 抽取错位（坑 648②）";; esac
}
DONE=0
trap 'rc=$?; [ "$DONE" = 1 ] || printf "ART194: FAIL (异常退出 rc=%s @%s，判定行由 trap 兜底，坑 561/580)\n" "$rc" "$(date +%T)" | tee -a "$LOG"' EXIT
T0=$(date +%s)
say "落点 O=$O LOG=$LOG 前缀要求=$EXPECT 基线提交=$BASE 固化锚原件=$ART193LOG 指纹盘=$MAN192（尺名：$0 头部锚）"

ONLINE=/home/zen/MihomoHarbor/build-linux/harbor-core
online_fp(){ printf '%s|%s' "$(sha256sum "$ONLINE" 2>/dev/null | cut -c1-16)" "$(stat -c %Y "$ONLINE" 2>/dev/null)"; }
ON0=$(online_fp)
say "  在线件指纹（开工前）$ONLINE -> ${ON0:-空}"

MYPG=$(ps -o pgid= -p $$ | tr -d ' ')
busy(){ local p g; for p in $(pgrep -f "$1"); do [ "$p" = "$$" ] && continue; g=$(ps -o pgid= -p "$p" 2>/dev/null | tr -d ' '); [ -z "$g" ] && continue; [ "$g" = "$MYPG" ] && continue; return 0; done; return 1; }

say "== 0) 前置与排他 =="
bad=0
for must in "$MAN192" "$ART193LOG" "$ART/SHA256SUMS" "$PRE192/harbor-core-linux-x86_64" "$PRE192/miaomeng-cli-linux-x86_64" "$LEDGER" "$LEDGER_TOOL"; do
  [ -s "$must" ] || { say "  FATAL 缺前置原件 $must（坑 536：沿用腿的每一枚锚都必须有原件可引，坑 587）"; bad=$((bad + 1)); }
done
[ "$bad" = 0 ] || die "缺前置原件 $bad 处（尺名：上面逐件查的 bad 自增实测计数）⇒ 沿用腿拒绝在缺件下记绿（坑 536/587）"
say "  前置逐件在盘（尺名：$? 之前的 for 循环 bad 计数，实测 $bad 处缺失）"
BUSY_PATS=( 'run_gate\.sh g0$' 'step[0-9]+[a-z]*\.sh$' 'close[0-9]+[a-z]*\.sh$' 'chain1[0-9][0-9]perf\.sh$'
            'load1[0-9a-z]*\.sh$' 'quiet1[0-9]+\.sh$' 'teeth[0-9]+[a-z]*\.sh$' 'nc[a-z]*[0-9]+\.sh$'
            'order191\.sh$' 'mb19[0-9]\.sh$' 'bench19[0-9][.]bin$' )
anybusy(){ local p; for p in "${BUSY_PATS[@]}"; do busy "$p" && return 0; done; return 1; }
nw=0
while anybusy; do
  sleep 15; nw=$((nw + 1)); [ $((nw % 4)) -eq 0 ] && say "  仍在等 $((nw * 15))s：占用者 $(pgrep -af 'run_gate\.sh g0$|step1[0-9]+.*\.sh$|close1[0-9]+.*\.sh$|nc19[0-9]\.sh$|order191\.sh$' | grep -v "$MYPG" | head -3 | tr '\n' ' ')"
done
say "  前序已退出 $(date +%T)（等了 $((nw * 15))s，尺名：pgrep -f × BUSY_PATS 实测）"

say "== 1) src/verify 零改动前提现验（本腿存在的正当性全靠这条）=="
git -C "$MMREPO" cat-file -e "${BASE}^{commit}" 2>/dev/null \
  || die "基线提交 $BASE 在 $MMREPO 不可达（实测 git cat-file rc=$?）⇒ 改动集没有下界"
say "  基线现取：$(git -C "$MMREPO" log --format='%h %s' -n 1 "$BASE" | cut -c1-88)…"
files=$(git -C "$MMREPO" diff --name-only "${BASE}..HEAD")
if [ -n "$files" ]; then N=$(printf '%s\n' "$files" | wc -l); else N=0; fi
[ "$N" -gt 0 ] || die "提交界改动集 $BASE..HEAD 实测 $N 件 ⇒ 批 191 的台架提交不在界内，本腿『取证批』前提没有承载体"
SRC_CNT=$(printf '%s\n' "$files" | grep -cE '^(src|verify)/' || true)
GATE_CNT=$(printf '%s\n' "$files" | grep -cE '^tools/refactor-gate/' || true)
OTHER_CNT=$((N - SRC_CNT - GATE_CNT))
say "  改动集现取 $N 件（尺名：git diff --name-only ${BASE}..HEAD 行数，一行 = 一件）其中 tools/refactor-gate/ 前缀 $GATE_CNT 件、其它 $OTHER_CNT 件"
while read -r f; do [ -n "$f" ] || continue; say "    $f"; done <<<"$files"
[ "$SRC_CNT" = 0 ] || { printf '%s\n' "$files" | grep -E '^(src|verify)/' | sed 's/^/    /' | tee -a "$LOG"
  die "提交界改动集里出现 src/ 或 verify/ 路径 $SRC_CNT 件（尺名：过滤后行数）⇒ 本件是零改动批的沿用腿，src 一动就必须改回重建腿（art192.sh 的语义），不许在本件里夹带重建逻辑"; }
[ "$OTHER_CNT" = 0 ] || say "  注意：另有 $OTHER_CNT 件（尺名：同上行数口径）不在 tools/refactor-gate/ 下，本腿不拦截，收盘文档须点名归因（坑 637 归因放行口径）"
wt_files=$(git -C "$MMREPO" status --porcelain)
if [ -n "$wt_files" ]; then
  WT_SRC=$(printf '%s\n' "$wt_files" | sed -E 's/^.{3}//; s#.* -> ##' | grep -cE '^(src|verify)/' || true)
  WT_N=$(printf '%s\n' "$wt_files" | wc -l)
else
  WT_SRC=0; WT_N=0
fi
[ "$WT_SRC" = 0 ] || die "工作区未提交态里 src/ 或 verify/ 有 $WT_SRC 件（尺名：git status --porcelain 路径过滤行数）⇒ 盘上树 ≠ 提交态，沿用前提破了"
say "  src/verify 零改双尺皆绿：提交界 $SRC_CNT 件、未提交态 $WT_SRC 件（未提交共 $WT_N 件，尺名随文，前两数须为 0）"
# J7 第三把方向相反的尺：Tag 必须没进树（工单 §8 待业主裁决，本批只取证）
[ ! -e "$MMREPO/src/common/tag/tag.cj" ] \
  || die "主仓 $MMREPO/src/common/tag/tag.cj 已存在（实测 sha12=$(sha256sum < "$MMREPO/src/common/tag/tag.cj" | cut -c1-12)）⇒ Tag 已入树，但本批是取证批不入树（工单 §8 三选项尚未裁决），前提破了"
say "  Tag 未入树现证：$MMREPO/src/common/tag/tag.cj 不存在（尺名：[ ! -e ]，副本树才有的那枚在 /home/zen/cjtmp/tagmove194/）"
# 第三把字节尺：起点指纹盘逐条复验（git 口径之外的字节口径，两把尺互相解释才算现验）
nman=0
while read -r s f; do
  [ -n "${s:-}" ] || continue
  nman=$((nman + 1))
  [ -s "$f" ] || die "指纹盘第 $nman 条 $f 在盘缺失/零字节（坑 536）⇒ 起点盘指向了不存在的件"
  cmp -s <(sha256sum < "$f" | cut -d' ' -f1) <(echo "$s") \
    || die "指纹盘第 $nman 条 $f 与 $MAN192 不符（实测 sha12=$(sha256sum < "$f" | cut -c1-12) 期望 ${s:0:12}）⇒ 被验树动过，沿用不成立"
done < "$MAN192"
[ "$nman" = 28 ] || die "起点指纹盘 $MAN192 实测 $nman 条（尺名：盘内非空行计数），批 189 固化口径为 28 ⇒ 盘被换过或本腿引错了盘（坑 652：先问它是哪一批的起点）"
say "  指纹 ok：$nman 件（尺名：$MAN192 非空行实测）逐字节吻合 ⇒ src 零改动由 git + 字节双口径现验成立"

say "== 2) 工件仍等于批 190 出货态（盘上实算 + SUMS + art193.log 判定区三方对拍，全现取）=="
ARTS='harbor-core-linux-x86_64 miaomeng-cli-linux-x86_64 miaomeng-cli'
declare -A SHA12 FULL MT_E BYT
NA=0
for f in $ARTS; do
  NA=$((NA + 1))
  [ -s "$ART/$f" ] || die "工件 $ART/$f 缺失或零字节（实测 $(ls -ld "$ART/$f" 2>&1)，坑 536）"
  s=$(sha256sum "$ART/$f" | cut -d' ' -f1)
  SHA12[$f]=${s:0:12}; FULL[$f]=$s
  mt=$(stat -c %y "$ART/$f"); mte=$(stat -c %Y "$ART/$f"); MT_E[$f]=$mte; BYT[$f]=$(stat -c%s "$ART/$f")
  [ "$mte" -lt "$T0" ] || die "$f 的 mtime（$mt / $mte）不早于本腿起表（$T0）⇒ 本腿期间盘上工件被动过，读到的不再是批 190 出货态"
  say "  $f  sha12=${SHA12[$f]}  mtime=$mt  字节=${BYT[$f]}（尺名：stat -c%s）"
  say "    完整 sha256 ${FULL[$f]}"
  case "$f" in
    *-linux-x86_64) head -c 4 "$ART/$f" | grep -q 'ELF' || die "$f 前 4 字节不是 ELF（实测 [$(head -c 4 "$ART/$f" | tr -d '\0')]）⇒ 拷错了产物";;
  esac
  hits=$(awk -v F="$f" '$2==F' "$ART/SHA256SUMS" | wc -l)
  [ "$hits" = 1 ] || die "$f 在 SHA256SUMS 里命中 $hits 行（尺名：awk \$2 精确匹配行数，须恰 1，坑 648②）"
  got=$(awk -v F="$f" '$2==F{print $1}' "$ART/SHA256SUMS")
  [ "$got" = "$s" ] || die "$f SUMS 记录[${got:0:12}] ≠ 盘上实算[${s:0:12}] ⇒ 记录与实际不联动"
done
say "  工件 $NA 枚（尺名：本腿 ARTS 循环实测计数）sha 与 SUMS 记录逐条等值"
lnsums=$(wc -l < "$ART/SHA256SUMS")
(cd "$ART" && sha256sum -c SHA256SUMS > "$O/artcheck194.log" 2>&1) \
  || die "SHA256SUMS 整份 sha256sum -c 不过（见 $O/artcheck194.log，实测 tail：$(tail -2 "$O/artcheck194.log" | tr '\n' ' ')）⇒ 包体账作废，别沿用"
okc=$(grep -c ': OK$' "$O/artcheck194.log")
[ "$okc" = "$lnsums" ] || die "sha256sum -c 的 OK 行 $okc（尺名：grep -c 整行锚 : OK）≠ SUMS 行数 $lnsums（尺名：wc -l）⇒ 清单有行没被校验到或日志截半（坑 648②）"
say "  SUMS 整份 ok：$okc 行 : OK（尺名：grep -c）== 清单 $lnsums 行（尺名：wc -l）"
# ---- J2 固化锚：从 art193.log 的工件区按"sha12 行 + 紧随的完整 sha256 行"配对现取 ----
PAIRLOG=$(awk '
  /^  [^ ]+  sha12=[0-9a-f]{12}  mtime=/ {
    if (m) { print "PROMISCUOUS"; exit }
    n=$1; sub(/^  /,"",n); s12=$0; sub(/^.*sha12=/,"",s12); sub(/ .*$/,"",s12)
    b=$0; sub(/^.*字节=/,"",b); sub(/（.*$/,"",b); m=1; next
  }
  /^    完整 sha256 [0-9a-f]{64}$/ {
    if (!m) { print "ORPHAN"; exit }
    full=$3; print n "|" s12 "|" b "|" full; m=0; next
  }
  END { if (m) print "DANGLING" }
' "$ART193LOG")
[ -n "$PAIRLOG" ] || die "从 $ART193LOG 抽不出工件配对行（实测空）⇒ 批 190 出货痕的形状变了，先怀疑尺（坑 653）"
npair=$(printf '%s\n' "$PAIRLOG" | wc -l)
case "$PAIRLOG" in
  *PROMISCUOUS*|*ORPHAN*|*DANGLING*) die "art193.log 的工件区配对失败（实测 [$PAIRLOG]，尺名：awk 两行配对状态机）⇒ 判定区被改过或日志截半（坑 561）";;
esac
[ "$npair" = "$NA" ] || die "art193.log 配到 $npair 枚（尺名：配对状态机输出行数）≠ 盘上 $NA 枚（尺名：§2 循环实测）⇒ 两批的工件清单不同名，沿用没有对照对象"
declare -A L12 LFULL LBYTES
while IFS='|' read -r nm s12 bb full; do
  L12[$nm]=$s12; LFULL[$nm]=$full; LBYTES[$nm]=$bb
  # 单值闸：痕里自报的 sha12 必须等于它自己那行完整 sha256 的前 12 位（防拼行）
  [ "${full:0:12}" = "$s12" ] || die "art193.log 的 $nm 自相矛盾：sha12=$s12 但完整 sha256 前 12 位是 ${full:0:12}（尺名：awk 配对 + 串前缀）⇒ 这条痕不可信，本腿停"
  [ "${#full}" = 64 ] || die "art193.log 的 $nm 完整 sha 长度 ${#full} ≠ 64（尺名：字符串长度）⇒ 抽取错位（坑 646）"
done <<<"$PAIRLOG"
say "  批 190 痕配对 ok：$npair 枚，每枚自报 sha12 == 完整 sha256 前 12 位（尺名：awk 配对状态机 + 串前缀比对）"
for f in $ARTS; do
  [ "${FULL[$f]}" = "${LFULL[$f]}" ] || die "$f 盘上实算[${FULL[$f]:0:12}] ≠ 批 190 痕[${LFULL[$f]:0:12}]（出处 $ART193LOG）⇒ 工件被换过，沿用证伪"
  [ "${BYT[$f]}" = "${LBYTES[$f]}" ] || die "$f 盘上字节[${BYT[$f]}] ≠ 批 190 痕字节[${LBYTES[$f]}]（尺名：stat -c%s vs 痕内 字节= 捕获）⇒ sha 同而字节数不同是自相矛盾，先查尺"
done
say "  三方同串：盘上实算 == SHA256SUMS 记录 == art193.log 判定区（$NA 枚逐条，含 sha 与字节两列）"
# 旁证：批 189 对照侧（批 190 §3 已证 pre192 == 出货态，这里再走一次传递闭包）
for f in harbor-core-linux-x86_64 miaomeng-cli-linux-x86_64; do
  cmp -s "$PRE192/$f" "$ART/$f" \
    || die "$f 与对照侧 $PRE192/$f cmp 不同（实测 旧 sha12=$(sha256sum < "$PRE192/$f" | cut -c1-12) 新 sha12=${SHA12[$f]}）⇒ 沿用腿的包体同源前提破了"
done
say "  对照侧 ok：两枚二进与 $PRE192 逐字节同（尺名：cmp 静默通过）"

say "== 3) 包体账（等值断言而非趋势观察；Δ=0 锚点行由 sizeledger record 现算现写）=="
lv(){ awk -F, -v B="$1" -v A="$2" '$2==B && $3==A{b=$4; d=$5} END{print b"_"d}' "$LEDGER"; }
G190C=$(lv 190 core); G190L=$(lv 190 cli)
[ -n "${G190C#_}" ] && [ "${G190C#*_}" != "_" ] || die "台账里取不到批 190 core 行（实测 [$G190C]，尺名：awk -F, 按批号/工件双键取末次命中）⇒ 上一批的包体账断了，没有对照值可等值"
[ -n "${G190L%_}" ] || die "台账里取不到批 190 cli 行（实测 [$G190L]，尺名：同上）⇒ 上一批的包体账断了"
B190C=${G190C%_*}; B190L=${G190L%_*}
ONC=${BYT[harbor-core-linux-x86_64]}; ONL=${BYT[miaomeng-cli-linux-x86_64]}
{ [ "$B190C" = "$ONC" ] && [ "$B190L" = "$ONL" ]; } \
  || die "包体等值不过：台账批 190 core[$B190C]/cli[$B190L]（尺名：awk -F, 第 4 列）vs 盘上实测 core[$ONC]/cli[$ONL]（尺名：stat -c%s）"
{ [ "${LBYTES[harbor-core-linux-x86_64]}" = "$ONC" ] && [ "${LBYTES[miaomeng-cli-linux-x86_64]}" = "$ONL" ]; } \
  || die "art193.log 的字节列与盘上实测不等：core 痕[${LBYTES[harbor-core-linux-x86_64]}] 盘[$ONC]，cli 痕[${LBYTES[miaomeng-cli-linux-x86_64]}] 盘[$ONL]（尺名：§2 配对捕获）"
say "  三方等值：台账批 190 行 == art193.log 字节列 == 盘上实算（core $ONC / cli $ONL，尺名：stat -c%s）⇒ 包体账与上一批逐字节同"
g0=$(grep -vc '^#' "$LEDGER"); w0=$(wc -l < "$LEDGER")
NOTE="批 191 src/verify 零改动沿用腿（非重建）：改动集现取 $N 件（尺名：git diff --name-only ${BASE}..HEAD 行数）全落 tools/refactor-gate/；工件沿用批 190 出货态，盘上实算 core=${ONC} cli=${ONL}（尺名：stat -c%s）与台账批 190 行、art193.log 字节列、pre192 对照侧四方等值；Δ=0 锚点行"
# record 无幂等保护（sizeledger.py:69 起只 rows.append 再写回）⇒ 本腿若中途失败重跑，会把批 191 记成两对行。
#   前置闸：现取台账里的 191 行数必须为 0，非 0 就响亮停手（而不是静默追加一条重复账，坑 637/666 同族）。
PRE191=$(awk -F, '$2=="191"' "$LEDGER" | wc -l)
[ "$PRE191" = 0 ] || die "台账里已有批 191 行 $PRE191 条（尺名：awk -F, 第 2 列 ==191 的行数）⇒ record 会再追加一对，先把上一轮落的两行摘掉（含其 note）再来，别拿重复账充数"
python3 "$LEDGER_TOOL" record --batch 191 --dir "$ART" --note "$NOTE" --strict \
  || die "sizeledger record --batch 191 失败（rc=$?）⇒ 包体账锚点没落地（#25），不许收盘"
POST191=$(awk -F, '$2=="191"' "$LEDGER" | wc -l)
[ "$POST191" = 2 ] || die "record 之后批 191 行实测 $POST191 条 ≠ 2（尺名：同上前置闸）⇒ 追加形状与 core/cli 两工件的预期不符（坑 648①）"
g1=$(grep -vc '^#' "$LEDGER"); w1=$(wc -l < "$LEDGER")
# +2 是台账既有形状（core/cli 各一行，出处：SIZES.csv 批 185–190 每批恰两行 + sizeledger.py record 循环）
[ "$g1" = $(( g0 + 2 )) ] || die "台账非注释行从 $g0 变到 $g1（尺名：grep -vc 井号首列，含表头；应 +2）⇒ 工具没按预期追加"
[ "$w1" = $(( w0 + 2 )) ] || die "台账总行数从 $w0 变到 $w1（尺名：wc -l，含 # 头；应 +2）⇒ record 顺手重排了头部"
say "  已追加 $LEDGER：$g0 → $g1 行（尺名：grep -vc 井号首列，含表头）／$w0 → $w1 行（尺名：wc -l 含 # 头）；record 自印的是 python csv 数据行尺，三把尺互差表头与 # 头，不许混引（坑 655）"
G191C=$(lv 191 core); G191L=$(lv 191 cli)
[ "${G191C%_*}" = "$ONC" ] && [ "${G191C#*_}" = "0" ] \
  || die "批 191 core 行反读不等值：bytes[${G191C%_*}] delta[${G191C#*_}] 期望 [$ONC/0]（尺名：awk -F, 第 4/5 列）"
[ "${G191L%_*}" = "$ONL" ] && [ "${G191L#*_}" = "0" ] \
  || die "批 191 cli 行反读不等值：bytes[${G191L%_*}] delta[${G191L#*_}] 期望 [$ONL/0]（尺名：同上）"
say "  批 191 反读 ok：core ${G191C%_*}/Δ${G191C#*_}，cli ${G191L%_*}/Δ${G191L#*_}（尺名：awk -F, 现抽）"
python3 "$LEDGER_TOOL" chain > "$O/art194.chain.log" 2>&1
crc=$?
sed 's/^/    /' "$O/art194.chain.log" | tee -a "$LOG"
[ "$crc" = 0 ] || die "sizeledger chain 退出码 $crc（实测 tail：$(tail -2 "$O/art194.chain.log" | tr '\n' ' ')）⇒ 台账有漏记（RED），先补批再谈沿用（坑 625）"
grep -q '^链核结论：无漏记（RED 0 条）$' "$O/art194.chain.log" \
  || die "chain 输出里没有『链核结论：无漏记（RED 0 条）』整行（实测末行 [$(tail -1 "$O/art194.chain.log")]）⇒ 工具输出形状变了，本腿判据失锚（坑 653：先怀疑尺而不是树）"
# 缺锚清单探测**不得按位置匹配**（批 190 的 H7②：链核打的是 python 列表，多位时静默漏检＝假白名单）
LIST_PAT='未重建工件而台账无行（合法，但建议补 Δ=0 锚点）：|需锚点（该批工件未变却没有零变化行'
nl=$(grep -cE "$LIST_PAT" "$O/art194.chain.log")
[ "$nl" = 2 ] || die "链核输出的缺锚清单行实测 $nl 行（尺名：grep -cE 两条行首段锚，须恰 2）⇒ 工具文案漂了，191 的探测会静默恒真（坑 638/653）"
gapc=$(grep -E "$LIST_PAT" "$O/art194.chain.log" | grep -oE '(^|[^0-9])191([^0-9]|$)' | wc -l)
[ "$gapc" = 0 ] || die "record 之后链核仍把批 191 列进缺锚清单（实测 191 词元 $gapc 处，尺名：清单行内独立词元计数）⇒ 锚点行没被链核认账（坑 625）"
say "  链核 ok：RED 0 条｜缺锚清单行 $nl 条在盘（尺名：grep -cE 行首段锚）｜批 191 已退出清单（尺名：191 独立词元计数，实测 $gapc）"

say "== 4) 版本串现取比对（旗标是 -v 不是 --version，坑 591）=="
VER=$(run "\"$ART/miaomeng-cli-linux-x86_64\" -v 2>&1 | head -1")
case "$VER" in
  "Mihomo Meta "*) : ;;
  *) die "版本串读数异常：[$VER]（须以 Mihomo Meta 空格开头）⇒ 工件被换或 -v 行为变了";;
esac
vhits=$(grep -cE '^  版本串命中且与批 189 等值：Mihomo Meta ' "$ART193LOG")
[ "$vhits" = 1 ] || die "$ART193LOG 里『版本串命中且与批 189 等值』行实测 $vhits 行（尺名：grep -cE 行首两空格锚，须恰 1）⇒ 批 190 的版本锚没有原件可引（坑 587；J3：别用 art192 的裸形，那条在现盘上恒 0 命中）"
VER190=$(sed -nE 's/^  版本串命中且与批 189 等值：(.*)$/\1/p' "$ART193LOG" | tail -1)
[ "$VER" = "$VER190" ] || die "版本串与批 190 记录不等：现取[$VER] vs 批 190 实印[$VER190]（出处 $ART193LOG 恰 1 命中行）⇒ 同一枚 sha 却换了版本串，串与件对不上，沿用证伪"
say "  版本串命中且与批 190 等值：$VER"

say "== 5) 链件静态自证（坑 664 字符类尺 + 坑 619 反引号尺：扫**全部** gate/*.sh，并与 close194 §13 的独立实现三数交叉对拍）=="
# 批 191 改口径：首版只扫三件（本件 + step194 + close194），而 close194 §13 用**另一份实现**扫全目录
#   ⇒ 两把尺不同源，交叉腿没法比。本件改为同样扫 $GG/*.sh 全量（现盘 107 件），三数逐值对拍；
#   不抽公共件（那等于把两把尺收成一把，坑 640 的反面）。
STF4=$O/static.art194.txt
python3 - "$GG"/*.sh <<'PY' | tee "$STF4" | tee -a "$LOG"
import re,sys,os
BT = chr(96)                       # 反引号本身：用 chr 取，避免本件自证时命中自己这行（坑 619）
br = re.compile(r'\[\^?[^\]\n]*\]')   # 字符类候选（含取补）
# 候选必须是"正则字符类"而非 shell 测试括号：`[ "$(grep -cE ...` 会一路吃到行内第一个 `]`
# （批 191 首版在 close194 §5 的 lockdial 交叉那段上实测到的假号）。真字符类的成员里不会出现引号、$、空白、反引号。
legal = re.compile("""[\"'""" + BT + """$\\s]""")
bad_class = 0; bad_bt = 0; seen = 0
def code_part(l):
    # 取"真正的 shell 代码段"：剥成对引号串、再截到行尾注释的 # 之前。
    #   只 startswith('#') 判注释是不够的——行尾注释里的 markdown 反引号是假号
    #   （本批实测 6 处遗留：facecheck:36、nc181:73、nc182:91、nc183:104、nc184:58、ncsmux184:92 全是这种）。
    out = []; q = ''; i = 0
    while i < len(l):
        c = l[i]
        if q:
            # 引号串**内部**的字符一律不进 out（首版写成"仍然 append"，等于没剥——
            #   art193:185-192 的单引号正则里的 markdown 反引号因此漏网，诱饵当场抓出）
            if c == q:
                q = ''
            i += 1
            continue
        if c in ("'", '"'):
            q = c
            i += 1
            continue
        if c == '#' and (i == 0 or l[i-1] not in '$-{'):
            return ''.join(out)
        out.append(c)
        i += 1
    return ''.join(out)
for path in sys.argv[1:]:
    if not os.path.isfile(path):
        print(f"  点名：{path} 不在盘（本腿只回显，不拦截：art 可先于 close 落盘）"); continue
    seen += 1
    for i, l in enumerate(open(path, encoding='utf-8', errors='replace'), 1):
        st = l.strip()
        for m in br.finditer(l):
            s = m.group(0)
            inner = s[1:-1]
            if legal.search(inner):
                continue
            if any(ord(c) > 127 for c in s):
                # 只钉正则语境（sed/grep 的引号串里）；纯中文说明串里的方括号不是尺
                if re.search(r"(sed|grep|awk)", l):
                    print(f"  坑664 命中 {path}:{i} 字符类 {s}"); bad_class += 1
        code = code_part(l)
        if BT in code and not st.startswith('#'):
            # 口径（批 191 实测）：只钉**裸用**的反引号（命令替换），先剥掉成对的单/双引号串再找——
            #   否则 markdown 表格正则里的 ` 与 python 串里的 ` 全是假号（nc194:182、art193:185-192 实测 7 处）。
            print(f"  坑619 命中 {path}:{i} 字面反引号（剥引号串与行尾注释后仍在，非注释行）"); bad_bt += 1
print(f"  静态自证扫描（尺名：python 逐字符 ord>127 判类内成员，不用 grep 反斜杠区间）：在盘件 {seen} 个｜字符类非 ASCII {bad_class} 处｜反引号 {bad_bt} 处")
print(f"STATICART194 {seen} {bad_class} {bad_bt}")   # 机读行：与 close194 §13 的 STATIC4 行三值对拍（坑 640 双实现）
sys.exit(1 if (bad_class or bad_bt) else 0)
PY
[ "${PIPESTATUS[0]}" = 0 ] || die "链件静态自证不过（尺名：上面 python 的两个计数）⇒ 坑 664（C locale 字符类按字节）或坑 619（字面反引号）复发，本腿不收盘"
# ---- 与 close194 §13 的**独立实现**交叉（同口径两把尺必须同值，坑 640；不同源就没法互证）----
CSF4=$O/static.close194.txt
[ -s "$CSF4" ] || die "缺 close194 §13 的读数件 $CSF4 或零字节（坑 536）⇒ 交叉腿没有对照侧；本腿排在 close194 之后，缺件说明链序被跳过（坑 649）"
[ "$CSF4" -ot "$STF4" ] || die "$CSF4 不比 $STF4 旧 ⇒ close 侧读数是本轮之后写的？链序 step→close→art 被破坏（尺名：-ot，坑 649/499）"
CR4=$(awk '$1=="STATIC4"{print $2" "$3" "$4}' "$CSF4" | tail -1)
[ -n "$CR4" ] || die "从 $CSF4 抽不出 STATIC4 三数（尺名：awk 首列整词锚定）⇒ close 侧落盘形变了（坑 646）"
AR4=$(awk '$1=="STATICART194"{print $2" "$3" "$4}' "$STF4" | tail -1)
[ -n "$AR4" ] || die "从 $STF4 抽不出 STATICART194 三数（尺名：awk 首列整词锚定）⇒ 本件落盘形变了（坑 646）"
read -r C_SEEN C_CLASS C_BT <<<"$CR4"
read -r A_SEEN A_CLASS A_BT <<<"$AR4"
for v in C_SEEN C_CLASS C_BT A_SEEN A_CLASS A_BT; do chknum "$v" "${!v}"; done
[ "$A_SEEN" = "$C_SEEN" ] || die "两把尺的在盘件数不等：本件 $A_SEEN vs close194 $C_SEEN（尺名：各自机读行）⇒ 扫的不是同一目录/同一 glob（坑 640）"
[ "$A_CLASS" = "$C_CLASS" ] || die "字符类非 ASCII 计数不等：本件 $A_CLASS vs close194 $C_CLASS ⇒ 两实现口径分叉，判据作废（坑 640）"
[ "$A_BT" = "$C_BT" ] || die "反引号计数不等：本件 $A_BT vs close194 $C_BT ⇒ 两实现口径分叉，判据作废（坑 640）"
say "  静态尺双实现交叉 OK：在盘件 $A_SEEN 个、字符类非 ASCII $A_CLASS 处、反引号 $A_BT 处（本件 awk 机读行 == close194 §13 机读行，$CSF4）"

say "== 5b) 链件落点越界闸覆盖账（坑 666：覆盖数逐件现取，缺闸件必须有坑账出处）=="
# 口径：本批**在用**的十条链件逐件现取 `grep -c '落点越界'`。批 190 那次是拿"当时清单"记的枚数，
#   换批不重扫 ⇒ order191.sh 从来没闸却记在"已铺满"里（坑 666）。缺闸件不是错，**静默缺闸**才是错。
CHAIN194="step194.sh close194.sh art194.sh nc194.sh step193.sh close193.sh art193.sh mb193.sh teeth193.sh order191.sh"
TATCH=0; MISSN=0; MISSLIST=""
for f in $CHAIN194; do
  p="$GG/$f"
  [ -f "$p" ] || die "在用链件清单里的 $f 不在盘（尺名：逐件 [ -f ]）⇒ 清单与实际脱节，覆盖账无从谈起（坑 638）"
  TATCH=$((TATCH + 1))
  cg=$(grep -c '落点越界' "$p")
  [ "$cg" = 0 ] || continue
  MISSN=$((MISSN + 1)); MISSLIST="$MISSLIST $f"
done
say "  落点越界闸实测：在用链件 $TATCH 条（尺名：清单逐件 [ -f ] 计数）｜有闸 $((TATCH - MISSN)) 条｜缺闸 $MISSN 条[${MISSLIST:- 无}]"
# 缺闸件必须能在坑账里 grep 到点名，且点名要落在坑 666 那一节内（不是随便哪节提到文件名就算）
ISSF=/home/zen/MiaoMeng/tracking/ISSUES.md
[ -f "$ISSF" ] || die "坑账不在盘：$ISSF ⇒ 出处交叉没法做"
if [ "$MISSN" -gt 0 ]; then
  SEC=$(awk '/^\*\*坑 666/{f=1; next} f && /^\*\*坑 [0-9]/{f=0} f' "$ISSF")
  [ -n "$SEC" ] || die "坑账里抽不到坑 666 那一节（尺名：awk 行首 **坑 666 到下一个 **坑 数字 之间）⇒ 交叉尺没落点（坑 638）"
  for f in $MISSLIST; do
    on=$(grep -cF "$f" <<<"$SEC")
    [ "$on" -ge 1 ] || die "缺闸件 $f 在坑 666 节内零点名（尺名：节内 grep -cF 件名 = $on）⇒ 静默豁免就是假覆盖（坑 666）"
    say "  豁免出处 OK：$f 于坑 666 节命中 $on 行（尺名：awk 切片后 grep -cF）"
  done
else
  say "  缺闸 0 件 ⇒ 豁免交叉腿本轮无输入（本腿只做计数）"
fi

# 在线件收盘复验（红线①：本腿零构建，双验只是自证没碰）
ON1=$(online_fp)
[ "$ON1" = "$ON0" ] || die "在线 $ONLINE 在本腿期间变了（$ON0 → $ON1）⇒ 撞红线：绝不碰在线 harbor-core"
say "  在线件指纹复验 OK（$ON1，与开工前逐字同）"

DONE=1
say "== 判定 =="
# 判定行：先冻结成常量串（坑 662），再打印、再现盘反抽自证
JLINE="ART194: OK 改动集现取 $N 件（尺名：git diff --name-only 行数）且 src/verify 零改（提交界 $SRC_CNT／未提交 $WT_SRC）｜Tag 未入树（src/common/tag/tag.cj 不存在）｜指纹盘 $nman 件逐字节吻合（尺名：盘内非空行实测）｜工件 $NA 枚（尺名：§2 循环实测计数）sha 与 SUMS 等值（整份清单 $okc:$lnsums）｜与批 190 痕 art193.log 配对 $npair 枚等值（sha12 自洽 + 完整 sha256 + 字节三列）｜包体账与上一批同（实测 core=$ONC cli=$ONL，尺名：stat -c%s；台账 $g0→$g1 含表头非注释行）｜版本串命中｜链件静态自证 0 命中（全量 $A_SEEN 件，与 close194 §13 独立实现三数交叉 $C_SEEN/$C_CLASS/$C_BT 同值）｜落点越界闸 $TATCH 件缺 $MISSN 件（尺名：§5b 清单逐件 grep -c 落点越界，缺者逐件有坑账点名）"
# 打印前先反抽自证（坑 662：判定行必须和自己印的数一致；段数尺用字面量锚，不碰字符类）
NSEGA=$(awk -F'｜' '{print NF}' <<<"$JLINE")
# 9 段的出处 = 本件上面那行 JLINE 模板（8 个全角竖线）；这条闸本批**实测过牙**：
#   首版写成 10（模板实为 8 段）⇒ 当场红，正是它把"我以为的段数"与"模板真实段数"的偏差抓出来的（坑 648②）。
#   §5b 落账后加第 9 段，闸随模板改 9；另验过 gawk 5.4.1 在 LC_ALL=C 下多字节 FS 仍按字符切（不裂成 3 字节）。
[ "$NSEGA" = 9 ] || die "判定行段数实测 $NSEGA ≠ 9（尺名：awk -F 全角竖线 NF）⇒ 有段被并入或漏印（坑 648②）"
# 抽取锚的唯一性闸：sed 靠这几个字面量定位，若某个在判定行里出现两次，greedy 前缀会把数抽到别段上
for anc in '改动集现取 ' '指纹盘 ' '工件 ' '包体账与上一批同（实测 core=' '链件静态自证 ' '落点越界闸 '; do
  ca=$(grep -oF "$anc" <<<"$JLINE" | wc -l)
  [ "$ca" = 1 ] || die "判定行里抽取锚「$anc」实测 $ca 次 ≠ 1（尺名：grep -oF 出现次数 | wc -l，不是 grep -c 行次）⇒ 锚不唯一，逐段抽取会错位（坑 648②/664）"
done
# 坑 669：**sed 替换段只认 \1..\9**，第 10 组起 `\10` 被解析成「组1 后跟字符 0」⇒ 十二组一条 sed 抽下来
#   尾巴三值成了 110/111/112 这种假号（本腿 21:06 实测）。故拆两条互印：sed1 取前 9 组、sed2 取后段，
#   重叠的两组（close 侧三数的前两个）由两条尺各抽一次比对——顺手多一道反假闸。
RJ=$(sed -nE 's/^ART194: OK 改动集现取 ([0-9]+) 件.*｜Tag 未入树.*｜指纹盘 ([0-9]+) 件.*｜工件 ([0-9]+) 枚.*｜包体账与上一批同（实测 core=([0-9]+) cli=([0-9]+).*｜链件静态自证 ([0-9]+) 命中（全量 ([0-9]+) 件，与 close194 §13 独立实现三数交叉 ([0-9]+)\/([0-9]+)\/.*/\1 \2 \3 \4 \5 \6 \7 \8 \9/p' <<<"$JLINE" | tail -1)
read -r jN jM jA jC jL jS jAS jCS jCC <<<"$RJ"
RJ2=$(sed -nE 's/^ART194: OK .*三数交叉 ([0-9]+)\/([0-9]+)\/([0-9]+) 同值）｜落点越界闸 ([0-9]+) 件缺 ([0-9]+) 件.*$/\1 \2 \3 \4 \5/p' <<<"$JLINE" | tail -1)
read -r k2CS k2CC k2CB k2T k2MS <<<"$RJ2"
[ -n "$RJ" ] || die "判定行反抽整行锚定不中（尺名：sed 行首行尾双锚）⇒ 文案形变了，本腿拒绝在没牙的情况下记绿（坑 646/648②）。本批死过一次：§5 把静态段从「0 命中」扩成「0 命中（全量 … 三数交叉 …）」而抽取模板没跟上 ⇒ 整行锚静默不中"
[ -n "$RJ2" ] || die "判定行尾段反抽不中（尺名：sed 中段锚）⇒ 尾段文案漂了（坑 646）"
{ [ "$jCS" = "$k2CS" ] && [ "$jCC" = "$k2CC" ]; } \
  || die "同两组数被两条 sed 抽出不同值：sed1[$jCS $jCC] vs sed2[$k2CS $k2CC]（尺名：两条独立抽取互印）⇒ 有一条锚错位（坑 646/669）"
{ [ "$jN" = "$N" ] && [ "$jM" = "$nman" ] && [ "$jA" = "$NA" ] && [ "$jC" = "$ONC" ] && [ "$jL" = "$ONL" ] && [ "$jS" = 0 ] && [ "$k2T" = "$TATCH" ] && [ "$k2MS" = "$MISSN" ]; } \
  || die "判定行反抽值与现取值不等：抽[$jN $jM $jA $jC $jL $jS $k2T $k2MS] / 现[$N $nman $NA $ONC $ONL 0 $TATCH $MISSN]（坑 662）"
for v in jAS jCS jCC k2CB; do chknum "$v" "${!v}"; done
{ [ "$jAS" = "$A_SEEN" ] && [ "$jCS" = "$C_SEEN" ] && [ "$jCC" = "$C_CLASS" ] && [ "$k2CB" = "$C_BT" ]; } \
  || die "判定行里的静态尺四数抽[$jAS $jCS $jCC $k2CB] ≠ §5 现取[$A_SEEN $C_SEEN $C_CLASS $C_BT]（尺名：sed 反抽 vs 机读行）⇒ 同刻之外还有一处覆写（坑 662/668）"
# 打印前再读一次 close 侧机读盘（盘上出处 == 判定行里的数，才是"两把尺真的同值"而不是"同刻插值自己跟自己比"，坑 668）
# 本件侧也重读一次机读盘（与 close 侧对称）：判定行只印了 $A_SEEN 一个数，而 A_CLASS/A_BT 是 §5 现取值
#   ——若 §5 之后它们被覆写，判定行这一侧就只剩"同刻插值自己跟自己比"（坑 668 的形状），补上才有牙。
AR4NOW=$(awk '$1=="STATICART194"{print $2" "$3" "$4}' "$STF4" | tail -1)
read -r mSEEN mCLASS mBT <<<"$AR4NOW"
[ -n "${mSEEN:-}" ] || die "打印前重读 $STF4 抽不出 STATICART194 三数（尺名：awk 首列整词锚定）⇒ 本件侧机读盘被换形或截断（坑 536/646）"
{ [ "$jAS" = "$mSEEN" ] && [ "$A_CLASS" = "$mCLASS" ] && [ "$A_BT" = "$mBT" ]; } \
  || die "本件侧三数 判定行[$jAS]/现取[$A_CLASS/$A_BT] ≠ 机读盘 $STF4 重读[$mSEEN/$mCLASS/$mBT]（尺名：awk 重读 vs sed 反抽）⇒ §5 之后 A_* 被覆写或盘被换（坑 662/668）"
CR4NOW=$(awk '$1=="STATIC4"{print $2" "$3" "$4}' "$CSF4" | tail -1)
read -r kSEEN kCLASS kBT <<<"$CR4NOW"
[ -n "${kSEEN:-}" ] || die "打印前重读 $CSF4 抽不出 STATIC4 三数（尺名：awk 首列整词锚定）⇒ 对照侧在判定这一刻已不可用（坑 536）"
{ [ "$jCS" = "$kSEEN" ] && [ "$jCC" = "$kCLASS" ] && [ "$k2CB" = "$kBT" ]; } \
  || die "判定行里的 close 侧三数 $jCS/$jCC/$k2CB ≠ 现盘 $CSF4 重读 $kSEEN/$kCLASS/$kBT（尺名：awk 重读 vs sed 反抽）⇒ 判定行印完之后对照侧被改过（坑 662/668）"
say "$JLINE"
grep -qF "$JLINE" "$LOG" || { echo "FATAL 判定行没落盘（坑 179③：逐行 tee 后仍要现盘复核）LOG=$LOG"; exit 1; }
say "  （core=${FULL[harbor-core-linux-x86_64]} cli=${FULL[miaomeng-cli-linux-x86_64]}——沿用态即批 190 出货 $NA 枚，出处仍是 $ART193LOG 判定区，别凭记忆填）"
chown zen:zen "$LOG" "$O/artcheck194.log" "$O/art194.chain.log" "$LEDGER" 2>/dev/null
echo done
