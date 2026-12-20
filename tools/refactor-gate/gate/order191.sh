#!/bin/bash
# order191.sh（批 189 回灌定稿版 v3）—— 「锁内拍快照、出锁后发布」顺序哨兵驱动，六臂扩到**九臂**。
# 来源 /home/zen/cjtmp/o191v2/order191.sh（两轮验收过的候选件）；本版按工单 §5c 完成回灌适配：
#   ① 产物落**入树口径**（$O=$G/out、LOG=$O/order191.log、TE=$O/order191.teeth.txt、WORK=$G/work191o）；
#   ② 假绿自证腿的旧尺锚**冻结成独立件** $G/order191.legacy188.py（批 188 六臂尺，逐字节 = 回灌前仓内件），
#      并加"锚 ≠ 新尺"硬闸：回灌后若还拿 $G/order191.py 当旧尺，三臂旧尺会当场变红 ⇒ 该腿静默恒红（坑 638 同族）；
#   ③ 默认 ORDER191_SELFTEST=0（入树版必须走互斥等待），显式设 1 才跳，且日志仍打 [SELFTEST] 标；
#   ④ 坑 542 由"留痕"改回**硬对拍**：仓内 gate/order191.py 与台架 $G/order191.py 不一致直接 FATAL；
#   ⑤ 本轮性锚 EXPECT_SHA 随 #177 落盘更新（tunnel.cj 只改注释、行数不变，sha 必换）。
#
# 相对批 188 驱动的变更：
#   ① 九臂：沿用 A–F 六臂臂名与文案，新增
#      G_blockcmt(SetSniffing 真 unlock 换块注释) / H_trailing(UpdateSniffer unlock 挪成 publish 行尾注释)
#      / I_earlyclose(UpdateProxies 早开早关+另起一对锁)，三臂各钉一条独立主张、故意选不同函数使红集合两两可区分。
#   ② #179②③：N 由臂列表**实测计数**（不再 N=$WANT_ARMS 双双恒真），再单独断言 N==WANT_ARMS；
#      判定行文案随 $N 插值（step191/close191 消费端只 grep 静态前缀 ORDER191: OK，勿改成含数字全串，坑 645）。
#   ③ #179①：开局 rm -f "$O"/order191.*.out "$O"/order191.*.mut；每臂 mutate 前先 : > "$O/order191.$tag.out"。
#   ④ busy 正则对齐 step191（nc[a-z]*[0-9]+\.sh$）；#179⑤ 的 nc191.sh 侧补 order191\.sh$ **未在本件做**
#      （产品仓只读纪律），记入 NOTES 待回灌。
#   ⑤ 双向假绿自证（工单 §2 末条）：G/H/I 三副本各同时喂 **冻结的六臂旧尺** $OLD_PY(只读) 与新尺，
#      把「原尺 rc / 新尺 rc」对照表落进本日志，证明这把尺曾经没牙、现在有了。
#   ⑥ 牙串：旧 5 条逐字保留（close191 §2b 历史锚 c7d57804b0c8），只追加 3 条新串 ⇒ teeth sha 必须换。
set -u
export LC_ALL=C
G=${G:-/home/zen/cjtmp/gate}                      # 台架根：尺子 + lex_strip + 冻结锚
EXPECT=${ORDER191_EXPECT:-/home/zen/cjtmp}        # 落点前缀（坑 656/666，挂账 #188 处置）
REPO=${REPO:-/home/zen/MiaoMeng/miaomeng}
O=$G/out
LOG=$O/order191.log
TE=$O/order191.teeth.txt
SRC=$REPO/src/tunnel/tunnel.cj
REPO_PY=$REPO/tools/refactor-gate/gate/order191.py
BENCH_PY=${BENCH_PY:-$G/order191.py}              # 新尺（九臂版）
OLD_PY=${OLD_PY:-$G/order191.legacy188.py}        # 冻结的批 188 六臂尺，只读对照
TEHIST=${TEHIST:-$G/out/order191.teeth.188.txt}   # 冻结的批 188 牙串（旧 5 条历史锚）
WORK=${WORK:-$G/work191o}
WANT_ARMS=${WANT_ARMS:-9}
EXPECT_SHA=${EXPECT_TUNNEL_SHA:-581983240380}     # 批 189 #177 落盘后现测（行数仍 1337）
EXPECT_PUB=${EXPECT_PUB:-6}
OLD_TEETH_SHA12=${OLD_TEETH_SHA12:-c7d57804b0c8}  # 批 188 历史锚，用于「旧 5 条逐字未动」核对

say(){ printf '%s\n' "$*" | tee -a "$LOG"; }
die(){ say "FATAL $*"; exit 1; }
fail(){ say "$*"; exit 1; }

# ---- 守卫先于一切副作用（#179 未闭项的处置，参照 art192.sh:48-51）----
# 旧版把 mkdir / : > LOG / rm -f 排在 id 守卫与 flock 之前 ⇒ 非 root 误跑先喷一串 Permission denied
# 再 FATAL（副作用先于守卫）。此处两条 FATAL 走**裸 echo**：此刻 $LOG 还不存在，
# 用 say 会把判定痕丢进 tee 的 stderr（坑 649 同族：日志得说自己怎么跑起来的）。
MYPG=$(ps -o pgid= -p $$ | tr -d ' ')
[ "$(id -u)" = 0 ] || { echo "FATAL 本件自带 chown 兜底，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
# 落点前缀闸（挂账 #188 / 坑 666）：本件产物（LOG、TE、各臂 .out/.mut、WORK 副本）全由 $G 派生 ⇒
# 只把 cwd 换到沙箱不等于落点在沙箱（坑 656）。批 191 现取：十条链件九条有这道闸，缺的恰是最早写的本件，
# 所以"闸已铺满"这类覆盖账必须逐件现取重扫，不得沿用写它那一批的枚数（坑 648① 的覆盖层版本）。
case "$O" in
  "$EXPECT"/*) : ;;
  *) echo "FATAL 落点越界（坑 656/666）O=$O 不在前缀 $EXPECT 内；沙箱跑请同行前缀赋值 G=/tmp/… 或 ORDER191_EXPECT=/tmp"; exit 1 ;;
esac
exec 9>/tmp/order191.lock
flock -n 9 || { echo "FATAL 已有另一条 order191 持锁 ⇒ 坑 435 不许并发"; exit 1; }
mkdir -p "$O" "$WORK"; : > "$LOG"
# #179①：清上轮各臂残留读数/改形痕，防"旧红充新绿/旧绿充新红"
rm -f "$O"/order191.*.out "$O"/order191.*.mut
busy(){ local p g; for p in $(pgrep -f "$1"); do g=$(ps -o pgid= -p "$p" 2>/dev/null | tr -d ' '); [ -z "$g" ] && continue; [ "$g" = "$MYPG" ] && continue; return 0; done; return 1; }
# v3 默认 SELFTEST=0（入树版必须等套跑/入树腿/反证腿退净，坑 435/563）；
# 显式设 ORDER191_SELFTEST=1 才跳等待，且日志带 [SELFTEST] 串 ⇒ close 侧据此拒绝采信（坑 489）。
if [ "${ORDER191_SELFTEST:-0}" = 1 ]; then
  say "[SELFTEST] 本轮跳过互斥等待（台架副本语境，坑 435 的互斥由调用方负责）⇒ 本日志不得作为入树收盘证据"
else
while busy 'run_gate\.sh g0$' || busy 'step[0-9]+[a-z]*\.sh$' || busy 'close[0-9]+[a-z]*\.sh$' \
   || busy 'chain1[0-9][0-9]perf\.sh$' || busy 'load1[0-9a-z]*\.sh$' || busy 'quiet1[0-9]+\.sh$' \
   || busy 'teeth[0-9]+[a-z]*\.sh$' || busy 'nc[a-z]*[0-9]+\.sh$' || busy 'order191\.sh$'; do
  say "  仍在等套跑/入树腿/收盘腿/改形状反证腿退出（坑 435/563）$(date +%T)"; sleep 15
done
fi

# ---- 前置：件齐（坑 536）+ 坑 542 硬对拍 + 冻结锚必须 ≠ 新尺 ----
[ -s "$SRC" ] || die "缺产品树件 $SRC（坑 536）"
[ -s "$BENCH_PY" ] || die "缺新尺 $BENCH_PY（坑 536）"
[ -s "$OLD_PY" ] || die "缺旧尺 $OLD_PY（对照腿要用，坑 536）"
[ -s "$G/lex_strip.py" ] || die "缺词法件 $G/lex_strip.py（坑 640：必须复用同一把）"
cmp -s "$BENCH_PY" "$REPO_PY" || die "台架尺 $BENCH_PY 与仓内 $REPO_PY 不逐字节相同（坑 542）⇒ 先同步再跑"
cmp -s "$OLD_PY" "$REPO/tools/refactor-gate/gate/order191.legacy188.py" \
  || die "冻结旧尺台架件与仓内件不逐字节相同（坑 650：回灌是单向的）⇒ 先双向对拍再跑"
cmp -s "$OLD_PY" "$BENCH_PY" && die "冻结旧尺 $OLD_PY 与新尺同值 ⇒ 假绿自证腿会静默恒红，锚已失效（坑 638）"

# ---- 本轮性 / 形状闸（坑 631 + 坑 435）----
sha12=$(sha256sum "$SRC" | cut -c1-12)
say "[GUARD] 现树 tunnel.cj sha12=$sha12 期望=$EXPECT_SHA 行数=$(wc -l < "$SRC") 发布点行级=$(grep -c '^[[:space:]]*publishSnapshot(snap)$' "$SRC")"
[ "$sha12" = "$EXPECT_SHA" ] || die "现树 sha12=$sha12 ≠ 本批锚 $EXPECT_SHA ⇒ 要么树被改过、要么本件常数没跟上批（坑 631）"
NPUB=$(grep -c '^[[:space:]]*publishSnapshot(snap)$' "$SRC")
[ "$NPUB" = "$EXPECT_PUB" ] || die "发布点行级 $NPUB ≠ 期望 $EXPECT_PUB ⇒ 现树正处于改形/对照态（坑 435/563）"
nMark=$(grep -c 'TEETH190A\|__nc191_\|ORDER191 [GHI] ' "$SRC")
[ "${nMark:-1}" = 0 ] || die "现树留着反证注入痕 $nMark 处（坑 620）⇒ 别在这棵树上采基线"

# ---- 改形器（v2 副本）：原六 op 逐字沿用 + 新三 op；锚点命中数 != 1 直接退出码 2（坑 638）----
cat > "$WORK/mut191.py" <<'PY'
import re, sys
FN = re.compile(r'^(?:\w+ )*func ([A-Za-z_][A-Za-z0-9_]*)')   # 与新尺同步放宽（§1③ 空跑已证命中集合不变）
src, dst, fn, op = sys.argv[1:5]
lines = open(src, errors="replace").read().split("\n")
heads = [(i, FN.match(l).group(1)) for i, l in enumerate(lines) if FN.match(l)]
body = None
if fn == "":
    if op != "clean":
        print("FATAL 空函数名只允许配 op=clean，实为 %s ⇒ 臂表写漏了" % op); sys.exit(2)
else:
    for k, (i, name) in enumerate(heads):
        if name == fn:
            body = (i, heads[k + 1][0] if k + 1 < len(heads) else len(lines))
            break
    if body is None:
        print("FATAL 函数 %s 不在树上 ⇒ 臂没落点（坑 638）" % fn); sys.exit(2)
lo, hi = body if body else (0, len(lines))
def one(ws, what):
    n = [i for i in range(lo, hi) if lines[i].strip() in ws]
    if len(n) != 1:
        print("FATAL %s 锚点在 %s 体内命中 %d 处（期望 1）⇒ 臂没落点（坑 638）" % (what, fn, len(n))); sys.exit(2)
    return n[0]
p = -1 if op == "clean" else one(["publishSnapshot(snap)"], "publish")
if op == "clean":
    pass
elif op == "inlock":
    u = one(["configMux.unlock()"], "unlock")
    if u + 1 != p:
        print("FATAL unlock(%d) 与 publish(%d) 不相邻 ⇒ 形状与本件假设不符" % (u + 1, p + 1)); sys.exit(2)
    lines[u], lines[p] = lines[p], lines[u]
elif op == "nounlock":
    lines[one(["configMux.unlock()"], "unlock")] = ""
elif op == "snapout":
    s = one(["let snap = snapNowLocked(state)"], "snapNowLocked")
    u = one(["configMux.unlock()"], "unlock")
    if s + 1 != u:
        print("FATAL snap(%d) 与 unlock(%d) 不相邻 ⇒ 形状与本件假设不符" % (s + 1, u + 1)); sys.exit(2)
    lines[s], lines[u] = lines[u], lines[s]
elif op == "comment":
    lines[p] = "    // publishSnapshot(snap) // ORDER191 decoy-disabled"
elif op == "decoy":
    lines.insert(p + 1, "    // 注意：publishSnapshot(snap) 之所以在这行，是因为快照必须在锁内拍（注释诱饵）")
elif op == "blockcmt":  # G：真 unlock 整行换成块注释（假 unlock：旧尺子串命中它 ⇒ 绿；新尺剥离后消失 ⇒ 红）
    u = one(["configMux.unlock()"], "unlock")
    lines[u] = " " * (len(lines[u]) - len(lines[u].lstrip())) + "/* configMux.unlock() */ ORDER191 G blockcmt"
elif op == "trailing":  # H：unlock 删行、挪成 publish 行的行尾注释（旧尺行首//判据+子串命中 ⇒ 绿；新尺 ⇒ 红）
    u = one(["configMux.unlock()"], "unlock")
    if u + 1 != p:
        print("FATAL unlock(%d) 与 publish(%d) 不相邻 ⇒ 形状与本件假设不符" % (u + 1, p + 1)); sys.exit(2)
    lines[u] = ""
    lines[p] = lines[p].rstrip() + " // configMux.unlock() ORDER191 H trailing"
elif op == "earlyclose":  # I：早开早关（swap snap/unlock）+ publish 前另起一对锁（旧尺 any(在前) 判据 ⇒ 绿；新尺 ⇒ 红）
    s = one(["let snap = snapNowLocked(state)"], "snapNowLocked")
    u = one(["configMux.unlock()"], "unlock")
    if s + 1 != u or u + 1 != p:
        print("FATAL snap(%d)/unlock(%d)/publish(%d) 不连续 ⇒ 形状与本件假设不符" % (s + 1, u + 1, p + 1)); sys.exit(2)
    lines[s], lines[u] = lines[u], lines[s]
    lines[p:p] = [" " * (len(lines[u]) - len(lines[u].lstrip())) + "configMux.lock()",
                  " " * (len(lines[u]) - len(lines[u].lstrip())) + "configMux.unlock()"]
else:
    print("FATAL 未知 op %s" % op); sys.exit(2)
open(dst, "w").write("\n".join(lines))
print("mut %s op=%s -> %s%s" % (fn or "-", op, dst, "" if p < 0 else " (publish 行 %d)" % (p + 1)))
PY
[ -s "$WORK/mut191.py" ] || die "$WORK/mut191.py 零字节（坑 536）"

arm(){ # $1=tag $2=fn $3=op $4=期望rc $5=期望点名子串 $6=期望函数名(可空)
  local tag=$1 fn=$2 op=$3 wrc=$4 pat=$5 wfn=$6
  local f="$WORK/$tag.cj"
  : > "$O/order191.$tag.out"                     # #179①：每臂读数先置空，零字节/残留当场可辨
  python3 "$WORK/mut191.py" "$SRC" "$f" "$fn" "$op" > "$O/order191.$tag.mut" 2>&1
  local mrc=${PIPESTATUS[0]}
  [ "$mrc" = 0 ] || { say "  $tag 改形失败：$(cat "$O/order191.$tag.mut")"; return 1; }
  [ -s "$f" ] || { say "  $tag 改形产物零字节（坑 536）"; return 1; }
  python3 "$BENCH_PY" "$f" > "$O/order191.$tag.out" 2>&1
  local rc=${PIPESTATUS[0]}
  [ -s "$O/order191.$tag.out" ] || { say "  $tag 读数为零字节（坑 536）"; return 1; }
  if [ "$wrc" = 0 ]; then
    [ "$rc" = 0 ] || { say "  $tag 期望绿却 rc=$rc：$(grep -E '^\[BAD\]' "$O/order191.$tag.out")"; return 1; }
  else
    [ "$rc" = 1 ] || { say "  $tag 期望红却 rc=$rc（尺子没牙 ⇒ 该形状退化不会被拦）"; return 1; }
    grep -qF "$pat" "$O/order191.$tag.out" || { say "  $tag 红了但没点名「$pat」⇒ 红的是别处，不算这条主张的牙"; return 1; }
    [ -z "$wfn" ] && : || { grep -E '^\[BAD\]' "$O/order191.$tag.out" | grep -qF -- "$wfn" \
      || { say "  $tag 的 BAD 行没落在函数 $wfn 上（锚错臂，坑 638）"; return 1; }; }
  fi
  say "  $tag $fn/$op ⇒ rc=$rc（期望 $wrc）符合：$(grep -E '^\[BAD\]' "$O/order191.$tag.out" | head -1)$( [ "$wrc" = 0 ] && echo '顺序成立，站点 6/6')"
  return 0
}

say "== ORDER191 顺序哨兵（期望 $WANT_ARMS 臂，实测 N 见臂账行） $(date +%T) =="
nOk=0
ARMS=( "A_clean::clean:0::" \
       "B_inlock:UpdateProxies:inlock:1:发布搬回锁内:UpdateProxies" \
       "C_decoy:SetMode:decoy:0::" \
       "D_nounlock:SetSniffing:nounlock:1:持锁发布:SetSniffing" \
       "E_snapoutside:UpdateListeners:snapout:1:拍快照在锁外:UpdateListeners" \
       "F_commented:SetSniffing:comment:1:缺发布站点:SetSniffing" \
       "G_blockcmt:SetSniffing:blockcmt:1:锁窗配平失败:SetSniffing" \
       "H_trailing:UpdateSniffer:trailing:1:只存在于行尾注释:UpdateSniffer" \
       "I_earlyclose:UpdateProxies:earlyclose:1:早开早关:UpdateProxies" )
for spec in "${ARMS[@]}"; do
  IFS=: read -r tag fn op wrc pat wfn <<<"$spec"
  if arm "$tag" "$fn" "$op" "$wrc" "$pat" "$wfn"; then nOk=$((nOk + 1)); else say "$tag: NEEDS-LOOK"; fi
done
N=${#ARMS[@]}                       # #179②：臂数**实测计数**，不再 N=$WANT_ARMS（那条使 nOk+F==N 与 N==WANT 双双恒真）
F=$((N - nOk))
say "臂数 $N 通过 $nOk 失败 $F"

# ---- 四关（坑 489）----
[ "$F" = 0 ] || fail "ORDER191: FAIL 失败臂 $F（详见上面 NEEDS-LOOK 行）"
[ "$((nOk + F))" = "$N" ] || fail "ORDER191: FAIL 恒等式 nOk+F=$((nOk + F)) ≠ N=$N"
[ "$N" = "$WANT_ARMS" ] || fail "ORDER191: FAIL 实测臂数 $N ≠ 期望 $WANT_ARMS ⇒ 有人增删臂却没同步本件"
grep -q '^臂数 ' "$LOG" || die "汇总行没落盘（判定行缺失 = 没跑完，不是跑绿了）"

# ---- 现树正证：六处站点 lock/snap/unlock/publish 行号逐条回显 ----
say "现树正证（A_clean 臂读数全文）:"
sed 's/^/    /' "$O/order191.A_clean.out" | tee -a "$LOG"

# ---- 双向假绿自证（工单 §2 末条 / 坑 628）：三新形副本各喂 旧尺(只读) 与 新尺，对照表落日志 ----
say "假绿自证（同一副本：旧尺=曾经没牙 / 新尺=现在有了）:"
for tag in G_blockcmt H_trailing I_earlyclose; do
  python3 "$OLD_PY" "$WORK/$tag.cj" > "$O/order191old.$tag.out" 2>&1; orc=${PIPESTATUS[0]}
  python3 "$BENCH_PY" "$WORK/$tag.cj" > "$O/order191new.$tag.out" 2>&1; nrc=${PIPESTATUS[0]}
  [ "$orc" = 0 ] || die "$tag 旧尺 rc=$orc ≠ 0 ⇒ 「旧尺恒绿」前提破了，本臂不再是有效反证（坑 628）"
  [ "$nrc" = 1 ] || die "$tag 新尺 rc=$nrc ≠ 1 ⇒ 新尺没牙（洞没补上）"
  say "  $tag 原尺 rc=$orc(绿) / 新尺 rc=$nrc(红)  新尺点名: $(grep -E '^\[BAD\]' "$O/order191new.$tag.out" | head -1 | cut -c1-96)"
done

# ---- 收尾自证：产品树一个字节没被写（改形只落 $WORK 副本，坑 489/620）----
cmp -s "$SRC" "$WORK/A_clean.cj" || die "产品树在腿执行期间被改写（本件只该读它）⇒ 本轮全部读数作废"
[ "$(sha256sum "$SRC" | cut -c1-12)" = "$EXPECT_SHA" ] || die "收尾 sha 与开头不一致 ⇒ 有并发腿在改形（坑 435）"

# ---- 牙串机器抽取（票 24 F6）：旧 5 条逐字在前（冻结锚 $TEHIST），新 3 条只追加 ⇒ sha 必须换 ----
: > "$TE"
for m in "发布站点 $EXPECT_PUB/$EXPECT_PUB 顺序断链 0 处" "发布搬回锁内" "持锁发布（锁区间含 swap）" "拍快照在锁外" "缺发布站点" \
         "只存在于块注释" "只存在于行尾注释" "早开早关"; do
  grep -qF -- "$m" "$O"/order191.*.out 2>/dev/null || die "各臂读数里找不到「$m」⇒ 尺子的文案形状变了，本件与 close 侧已不同源（票 24 F6）"
  printf '%s\n' "$m" >> "$TE"
done
nt=$(grep -c . "$TE")
[ "$nt" = 8 ] || die "牙串抽到 $nt 条 ≠ 8（旧 5 + 新 3）⇒ 期望清单被改过（坑 536）"
# 旧 5 条逐字未动核对（若旧锚文件在且可读）：前 5 行与历史 teeth.txt 必须 cmp 全等
[ "$TE" != "$TEHIST" ] || die "牙串输出路径与历史锚同文件 ⇒ 旧 5 条核对会自我确认（假白名单）"
if [ -r "$TEHIST" ]; then
  head -5 "$TE" > "$O/order191.teeth.oldpart"
  cmp -s "$O/order191.teeth.oldpart" "$TEHIST" \
    || die "前 5 条与冻结锚 $TEHIST（sha12=$OLD_TEETH_SHA12）不逐字一致 ⇒ 历史证据锚成孤儿，违硬约束"
  say "  旧 5 条逐字核对：与 $TEHIST（sha12=$(sha256sum "$TEHIST" | cut -c1-12)）cmp 全等"
else
  die "缺冻结锚 $TEHIST（批 188 牙串）⇒ 旧 5 条无从交叉核对，本腿不作数（坑 536/638）"
fi
newsha=$(sha256sum "$TE" | cut -c1-12)
[ "$newsha" != "$OLD_TEETH_SHA12" ] || die "teeth sha12 未换（=$newsha）⇒ 追加没生效（工单 §2：追加后 sha 必须换）"
say "  牙串 $TE：$nt 条（旧 5 + 新 3），新 sha12=$newsha（历史锚 $OLD_TEETH_SHA12 冻结在 $TEHIST，close192 固化清单同步 +3）"
sed 's/^/    /' "$TE" | tee -a "$LOG"

# ---- 红集合可区分性（坑 611）：G/H/I 三臂 BAD 行两两不同源即非派生红 ----
g1=$(grep -E '^\[BAD\]' "$O/order191.G_blockcmt.out" | head -1 | sed 's/[0-9]\+/N/g')
h1=$(grep -E '^\[BAD\]' "$O/order191.H_trailing.out" | head -1 | sed 's/[0-9]\+/N/g')
i1=$(grep -E '^\[BAD\]' "$O/order191.I_earlyclose.out" | head -1 | sed 's/[0-9]\+/N/g')
if [ "$g1" = "$h1" ] || [ "$g1" = "$i1" ] || [ "$h1" = "$i1" ]; then
  say "  [WARN] 三新臂归一化 BAD 行有重合 ⇒ 存在派生红，需按坑 611 复核是否合并臂"
else
  say "  三新臂红集合两两可区分（G=块注释/SetSniffing、H=行尾注释/UpdateSniffer、I=早开早关/UpdateProxies），无派生红"
fi

chown zen:zen "$LOG" "$TE" 2>/dev/null
say "ORDER191: OK $N 臂 $nOk/$N 全过（原样恒绿 / publish 搬回锁内即红 / 注释诱饵不红 / 删 unlock 即红 / 快照搬锁外即红 / 注掉发布即红 / 块注释伪装 unlock 即红 / 行尾注释冒充 unlock 即红 / 早开早关即红；三新形旧尺全绿⇒假绿自证成立），现树 sha=$sha12 未变、改形只落副本"
exit 0
