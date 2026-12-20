#!/bin/bash
# order191.sh —— 批 188（#174）「锁内拍快照、出锁后发布」这条主张的**顺序哨兵驱动**（纯源码形状，不编译）。
#
# 为什么要有这一件（本批自审出的主盲点，票 26 第 6 项问的正是它）：本批 src 的主张有两句——
#   ①「六处写侧都补了发布」        ⇒ teeth190a 八臂逐个删发布点，行为面必须红（已证，有牙）；
#   ②「拍快照在锁内、发布在 unlock 之后」⇒ 此前**没有任何机器判据**撑着。
# 行为面对 ② 天然没牙：把 publishSnapshot(snap) 整行搬回 unlock 之前，快照内容一字不变 ⇒ 面 35 条照样绿。
# 而 ② 才是本处置的全部意义（锁区间只剩纯内存扫描，swap 与 retire 都在锁外，读侧才真的"永不排在发布后面"）。
# ⇒ 只能用源码形状钉：order191.py 逐函数核 lock < snapNowLocked < unlock < publish，
#   且 unlock↔publish 之间不得再出现 lock()。本件给这把尺**验牙**。
#
# 六臂（每臂都在 $WORK 的副本上改形，产品树只读；期望红/绿的**理由各不相同**）：
#   A_clean        原样             ⇒ 绿（主证锚）
#   B_inlock       UpdateProxies 的 publish 搬回 unlock 之前 ⇒ 红，点名"发布搬回锁内"（②的反证主臂）
#   C_decoy        SetMode 里加一行**提到 publishSnapshot 的注释** ⇒ 不许红（票 24 F6 同族：注释不是站点）
#   D_nounlock     SetSniffing 删掉 unlock()                 ⇒ 红，点名"持锁发布（锁区间含 swap）"
#   E_snapoutside  UpdateListeners 把 snapNowLocked 搬到 unlock 之后 ⇒ 红，点名"拍快照在锁外"
#   F_commented    SetSniffing 注掉 publishSnapshot(snap)     ⇒ 红，点名"缺发布站点"
#      ⇒ F 同时是本件的**对照态探测器**：teeth190a 的 A1–A6 就是这个形状，若哪天有腿在 teeth 窗口里
#        采"现树账"，这把尺会立刻把"少一处发布"报出来（坑 435/563 的第二道闸）。
#
# 纪律（沿用 nc191.sh，逐条都有代价在先）：
#   坑 435/563 必须等套跑/入树腿/改形状反证腿退出——本件 A 臂的期望是"现树恰好六处正确形状"，
#     在 teeth 改形窗口里跑会把对照态当基线（故另有下面的形状闸 + F 臂兜底）；
#   坑 489 绿必须带牙 ⇒ 四关：F==0、P+F==N、N==WANT_ARMS、rc==0；且**每个红臂还要核点名的函数与文案**，
#     只核 rc=1 会把"红错了地方"读成合格（坑 638 的静默没落点是同一种病）；
#   坑 508 判定/中止行的退出码不得被管道吃掉 ⇒ 一律 PIPESTATUS；
#   坑 536 零字节读数 FATAL；坑 542 台架与仓内件逐字节一致；坑 561/580 判定行 tee 落盘；
#   坑 631 本轮性锚：A 臂跑前核现树 sha12 == $EXPECT_SHA（本批工件锚），不符即 FATAL——
#     否则"上批的绿日志 + 这批的树"或反过来都能把这条链糊过去；
#   票 24 F6 牙串清单 $O/order191.teeth.txt 由本件**机器抽取**（不是手抄），close191 §2 逐字回查。
set -u
export LC_ALL=C
G=${G:-/home/zen/cjtmp/gate}
REPO=${REPO:-/home/zen/MiaoMeng/miaomeng}
O=$G/out
LOG=$O/order191.log
TE=$O/order191.teeth.txt
SRC=$REPO/src/tunnel/tunnel.cj
REPO_PY=$REPO/tools/refactor-gate/gate/order191.py
BENCH_PY=$G/order191.py
WORK=${WORK:-$G/work191o}
WANT_ARMS=${WANT_ARMS:-6}
# 本批固化锚（与 close191 §2、AGENTS 基线同源；改 src 必须同步改这里，否则本件直接 FATAL 而不是悄悄绿）。
EXPECT_SHA=${EXPECT_TUNNEL_SHA:-813d359817cf}
EXPECT_PUB=${EXPECT_PUB:-6}

mkdir -p "$O" "$WORK"; : > "$LOG"
say(){ printf '%s\n' "$*" | tee -a "$LOG"; }
die(){ say "FATAL $*"; exit 1; }
fail(){ say "$*"; exit 1; }

MYPG=$(ps -o pgid= -p $$ | tr -d ' ')
[ "$(id -u)" = 0 ] || die "本件自带 runuser/属主兜底，必须以 root 启动（坑 529）uid=$(id -u)"
exec 9>/tmp/order191.lock
flock -n 9 || die "已有另一条 order191 持锁 ⇒ 坑 435 不许并发"
busy(){ local p g; for p in $(pgrep -f "$1"); do g=$(ps -o pgid= -p "$p" 2>/dev/null | tr -d ' '); [ -z "$g" ] && continue; [ "$g" = "$MYPG" ] && continue; return 0; done; return 1; }
# ORDER191_SELFTEST=1 只用于**副本树**上的台架自检（真树正被别的腿改形时验尺子本身）。
# 它会把 [SELFTEST] 打进日志，而 close191 的 2b 节一见该串即 FATAL ⇒ 自检轮不可能被当成入树证据。
if [ "${ORDER191_SELFTEST:-0}" = 1 ]; then
  say "[SELFTEST] 本轮跳过互斥等待（坑 435/563 的互斥由调用方负责：请只在副本树上跑）⇒ 本日志不得作为收盘证据"
else
while busy 'run_gate\.sh g0$' || busy 'step[0-9]+[a-z]*\.sh$' || busy 'close[0-9]+[a-z]*\.sh$' \
   || busy 'chain1[0-9][0-9]perf\.sh$' || busy 'load1[0-9a-z]*\.sh$' || busy 'quiet1[0-9]+\.sh$' \
   || busy 'teeth[0-9]+[a-z]*\.sh$' || busy 'nc1[0-9]+\.sh$'; do
  say "  仍在等套跑/入树腿/收盘腿/改形状反证腿退出（坑 435/563）$(date +%T)"; sleep 15
done
fi

# ---- 前置：件齐 + 台架↔仓内逐字节一致（坑 542）----
[ -s "$SRC" ] || die "缺产品树件 $SRC（坑 536）"
[ -s "$REPO_PY" ] || die "缺仓内件 gate/order191.py（坑 542）"
[ -s "$BENCH_PY" ] || die "缺台架件 $BENCH_PY（坑 536）⇒ 先 cp -p 回灌再跑"
cmp -s "$BENCH_PY" "$REPO_PY" || die "order191.py 台架与仓内不一致（坑 542）⇒ 先定谁是对的再跑"

# ---- 本轮性 / 形状闸（坑 631 + 坑 435）----
sha12=$(sha256sum "$SRC" | cut -c1-12)
say "[GUARD] 现树 tunnel.cj sha12=$sha12 期望=$EXPECT_SHA 行数=$(wc -l < "$SRC") 发布点行级=$(grep -c '^[[:space:]]*publishSnapshot(snap)$' "$SRC")"
[ "$sha12" = "$EXPECT_SHA" ] || die "现树 sha12=$sha12 ≠ 本批锚 $EXPECT_SHA ⇒ 要么树被改过、要么本件常数没跟上批（坑 631）"
NPUB=$(grep -c '^[[:space:]]*publishSnapshot(snap)$' "$SRC")
[ "$NPUB" = "$EXPECT_PUB" ] || die "发布点行级 $NPUB ≠ 期望 $EXPECT_PUB ⇒ 现树正处于改形/对照态（坑 435/563），本件全部期望值失效"
nMark=$(grep -c 'TEETH190A\|__nc191_' "$SRC")
[ "${nMark:-1}" = 0 ] || die "现树还留着反证注入痕 $nMark 处（坑 620）⇒ 有腿没还原，别在这棵树上采基线"

# ---- 改形器：只在 $WORK 副本上动，锚点命中数 != 1 直接退出码 2（坑 638 不许静默没落点）----
cat > "$WORK/mut191.py" <<'PY'
import re, sys
FN = re.compile(r'^(?:public |private |internal |abstract )?func ([A-Za-z_][A-Za-z0-9_]*)')
src, dst, fn, op = sys.argv[1:5]
lines = open(src, errors="replace").read().split("\n")
heads = [(i, FN.match(l).group(1)) for i, l in enumerate(lines) if FN.match(l)]
body = None
if fn == "":            # A_clean：纯副本，不找落点（改形是 no-op）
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
idx = lambda s: [i for i in range(lo, hi) if s in lines[i]]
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
        print("FATAL unlock(%d) 与 publish(%d) 不相邻 ⇒ 形状与本件假设不符，先确认改动" % (u + 1, p + 1)); sys.exit(2)
    lines[u], lines[p] = lines[p], lines[u]
elif op == "nounlock":
    u = one(["configMux.unlock()"], "unlock")
    lines[u] = ""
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
else:
    print("FATAL 未知 op %s" % op); sys.exit(2)
open(dst, "w").write("\n".join(lines))
print("mut %s op=%s -> %s%s" % (fn or "-", op, dst, "" if p < 0 else " (publish 行 %d)" % (p + 1)))
PY
[ -s "$WORK/mut191.py" ] || die "$WORK/mut191.py 零字节（坑 536）"

arm(){ # $1=tag $2=fn $3=op $4=期望rc $5=期望点名子串 $6=期望函数名(可空)
  local tag=$1 fn=$2 op=$3 wrc=$4 pat=$5 wfn=$6
  local f="$WORK/$tag.cj"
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
    # 函数名只在 BAD 行里找：末尾那行汇总带着**全部六个期望名**，不限定就会把"红错臂"读成合格（坑 638）。
    [ -z "$wfn" ] && : || { grep -E '^\[BAD\]' "$O/order191.$tag.out" | grep -qF -- "$wfn" \
      || { say "  $tag 的 BAD 行没落在函数 $wfn 上（锚错臂，坑 638）"; return 1; }; }
  fi
  say "  $tag $fn/$op ⇒ rc=$rc（期望 $wrc）符合：$(grep -E '^\[BAD\]' "$O/order191.$tag.out" | head -1)$( [ "$wrc" = 0 ] && echo '顺序成立，站点 6/6')"
  return 0
}

say "== ORDER191 顺序哨兵六臂 $(date +%T) =="
nOk=0
for spec in "A_clean::clean:0::" \
            "B_inlock:UpdateProxies:inlock:1:发布搬回锁内:UpdateProxies" \
            "C_decoy:SetMode:decoy:0::" \
            "D_nounlock:SetSniffing:nounlock:1:持锁发布:SetSniffing" \
            "E_snapoutside:UpdateListeners:snapout:1:拍快照在锁外:UpdateListeners" \
            "F_commented:SetSniffing:comment:1:缺发布站点:SetSniffing"; do
  IFS=: read -r tag fn op wrc pat wfn <<<"$spec"
  if arm "$tag" "$fn" "$op" "$wrc" "$pat" "$wfn"; then nOk=$((nOk + 1)); else say "$tag: NEEDS-LOOK"; fi
done
N=$WANT_ARMS
F=$((N - nOk))
say "臂数 $N 通过 $nOk 失败 $F"

# ---- 四关（坑 489）----
[ "$F" = 0 ] || fail "ORDER191: FAIL 失败臂 $F（详见上面 NEEDS-LOOK 行）"
[ "$((nOk + F))" = "$N" ] || fail "ORDER191: FAIL 恒等式 nOk+F=$((nOk + F)) ≠ N=$N"
[ "$N" = "$WANT_ARMS" ] || fail "ORDER191: FAIL 臂数 $N ≠ 期望 $WANT_ARMS ⇒ 有人增删臂却没同步本件"
grep -q '^臂数 ' "$LOG" || die "汇总行没落盘（判定行缺失 = 没跑完，不是跑绿了）"

# ---- 收尾自证：产品树一个字节没被写（改形只落 $WORK 副本，坑 489/620）----
cmp -s "$SRC" "$WORK/A_clean.cj" || die "产品树在腿执行期间被改写（本件只该读它）⇒ 本轮全部读数作废"
[ "$(sha256sum "$SRC" | cut -c1-12)" = "$EXPECT_SHA" ] || die "收尾 sha 与开头不一致 ⇒ 有并发腿在改形（坑 435）"

# ---- 牙串机器抽取（票 24 F6）----
# 抽的是**不含行号的稳定文案串**：BAD 行带着 tunnel.cj 行号，行号会随 src 改动漂移，
# 若把它当固化串交给 close191 §2 回查 ⇒ 下批只是多写一行注释就会红（假信号，票 26 第 7 项问的恒真串反面）。
: > "$TE"
for m in "发布站点 $EXPECT_PUB/$EXPECT_PUB 顺序断链 0 处" "发布搬回锁内" "持锁发布（锁区间含 swap）" "拍快照在锁外" "缺发布站点"; do
  grep -qF -- "$m" "$O"/order191.*.out 2>/dev/null || die "各臂读数里找不到「$m」⇒ 尺子的文案形状变了，本件与 close191 §2 已不同源（票 24 F6）"
  printf '%s\n' "$m" >> "$TE"
done
nt=$(grep -c . "$TE")
[ "$nt" = 5 ] || die "牙串抽到 $nt 条 ≠ 5 ⇒ 期望清单被改过（坑 536）"
say "  牙串 $TE：$nt 条，机器抽取自本轮各臂读数，sha12=$(sha256sum "$TE" | cut -c1-12)"
sed 's/^/    /' "$TE" | tee -a "$LOG"

chown zen:zen "$LOG" "$TE" 2>/dev/null
say "ORDER191: OK 六臂 $nOk/$N 全过（原样恒绿 / publish 搬回锁内即红 / 注释诱饵不红 / 删 unlock 即红 / 快照搬锁外即红 / 注掉发布即红=对照态可探），现树 sha=$sha12 未变、改形只落副本"
exit 0
