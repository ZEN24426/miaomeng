#!/bin/bash
# 批 197 面有牙反证（200A / 挂账 #216 A 档、#205 成功侧）：证明「假服务端链路」这张面不是恒绿的。
#
# 与 teeth199a 的差别（同一口径、不同层）：
#   · 199A 吃 Cursor 这个类本体 ⇒ 臂分两层（面臂改类、尺臂改调用点）；
#   · 200A 吃的是**整条握手链路** ⇒ 只有一层（改 transport.cj 的判定 / 改面件自身的收包形），
#     所以本腿没有"源形尺臂"，但多了 **T8 面侧自伤臂**：把面内服务端的明文剥 pad 下标改回去，
#     必须红——这一臂证的是"面自己也在被咬"，否则整张面可能只是客户端单边自说自话。
#
# 红集合**不是推出来的**，是 $G/sweep200.sh 扫测实测（痕 $SB/sweep/*.red 与 *.state；
#   坑 685：名单必须是测出来的 ⇒ 表里只要还有 TBD，本腿开局就拒跑）。
#   T2 的名单本批由 **6 条改 1 条**（只留 s200/pin.mismatch_with_good_sig）：旧 6 条来自 $SB/sweep.b197a
#   那一轮，而该轮起点锚行的两个 sha 槽是**空的**（跑的是 sweep200 修复前的版本）⇒ 出处作废（坑 737）。
#   定案链：probe200 把同一份注入件（sha12 9c315887cdea）分别走两条构建管线，实测 P1(入树)=1 红、
#   P2(沙箱)=1 红且名单同值 ⇒ "只废 pin 比较会把组三五条一起染红"是沙箱陈旧产物给的假读数，
#   重扫后的 sweep200 现盘给出 T2=RED 1 条（$SB/sweep/T2.red sha12 75c570bcc388）。
#   T2 的 NEVER 里补 pin.match_but_badsig：它属 T1 的必红项，两臂若同集就会被互异尺当场抓住（坑 489）。
#
# 判定必须三态（坑 734，本腿是这条坑的落地件）：
#   PASS 有 RESULT: PASS 且红 0；RED 有 RESULT 行、红 >=1；DEAD 无 RESULT 行（panic / OOM / timeout 杀）。
#   DEAD **计为有牙**，绝不许折成"红 0 条"再和诱饵同列——那正好把被测主张的证据形读成假绿。
#   故每臂声明 WANT 态（red / dead / zerored）而不是只声明必红名单：
#     WANT=dead 时判据写成「必须 DEAD，或红集合 ⊇ MUST」（两可形），且 MUST 非空时点名盲区；
#     WANT=zerored 只给诱饵臂（语义一字未动 ⇒ 必须零红且不得 DEAD）。
#
# 每臂三关（坑 489/622/685）：①必红判据全在红集合里（或该臂是 DEAD）；②该臂 NEVER 清单逐条不塌；
#   ③恒等式 pass+fail==$WANT（现盘面基数）——**恒等式不成立就是面基数或跑法漂了**，
#   比红集合本身更早显形（批 196 口径：pass+fail==条数 才是合格判据）。
# 臂间另核：红集合 sha256-12 两两不同（同集 ⇒ 一条判定供养两臂，注入没分开）。
# 收尾 restore：还原、两工程重建 success 恰 1、两件 sha12 撞起点、无注入痕、复跑 pass=$WANT fail=0。
#
# 纪律：坑 435/563 本腿会临时改产品树，跑前必须确认没有套跑/入树/NC/扫测在飞（含 sweep200 自己）；
#   坑 529/693 root 启动、构建与跑测一律 zen 经 runuser，写完立刻 chown；
#   坑 528 还原件已存在即 FATAL；坑 638 注入锚不唯一即 INJECT-FAIL；
#   坑 640 must∩never 非空即 FATAL；坑 648① 臂数与条数一律现取，坑 648② 判定行单行；
#   坑 655 sha12=sha256sum|cut -c1-12 且计数带尺名；坑 656 落点越界闸先于任何副作用；
#   坑 662/668 判定行先冻结再反抽；坑 684 每臂先验 RESULT 行存在、timeout 写进 runuser 内层串；
#   坑 714 面的红不许直接归因到产品；坑 724 每臂注入前先 restore_clean 并查残留 MARK；
#   源码不留字面反引号（坑 619）。
set -u
export LC_ALL=C
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }
sha12(){ sha256sum "$1" | cut -c1-12; }

# ---- 守卫①：root（本腿自带 runuser，先于一切副作用，坑 529/179③）----
[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)" >&2; exit 1; }

G=${G:-/home/zen/cjtmp/gate}
O=$G/out
EXPECT=${TEETH200_EXPECT:-/home/zen/cjtmp}
# ---- 守卫②：落点越界闸（坑 656）——必须早于 mkdir / :> / cp ----
case "$O" in
  "$EXPECT"/*) : ;;
  *) echo "FATAL 落点越界（坑 656）O=$O 不在前缀 $EXPECT 内 ⇒ 判定痕会盖到收盘现盘；沙箱跑请同行前缀赋值 G=/tmp/…" >&2; exit 1 ;;
esac
MM=${MM:-/home/zen/MiaoMeng/miaomeng}
VF=${VF:-/home/zen/MiaoMeng/verify}
SB=${SB:-/home/zen/cjtmp/stage200}
T=$MM/src/transport/ssh/transport.cj
F=$VF/src/t_sshwire200.cj
BK=$O/transport.cj.post197pre
FBK=$O/t_sshwire200.cj.post197pre
LOG=$O/teeth200a.log
SWEEP_LOG=$SB/sweep/sweep200.log
SWEEP_RED=$SB/sweep

say(){ printf '%s\n' "$*" | tee -a "$LOG"; }
die(){ say "TEETH200A: FATAL $*"; exit 1; }

# ---- §0 前置件齐 + 扫测出处在盘（坑 536/685）----
mkdir -p "$O"
if [ -f "$LOG" ]; then
  np=1
  while [ -e "$LOG.b197p$np" ]; do np=$((np + 1)); done
  cp -p "$LOG" "$LOG.b197p$np" || { echo "FATAL 上一轮痕归档失败：$LOG → $LOG.b197p$np（坑 528）" >&2; exit 1; }
fi
: > "$LOG"
say "[落点自证] LOG=$LOG  O=$O  尺=teeth200a  SB=$SB"
for f in "$T" "$F" "$SWEEP_LOG" "$G/sweep200.sh" "$G/lex_strip.py"; do
  [ -s "$f" ] || die "前置件不在盘或零字节：$f（坑 536；200A 未入树时 \$F 就是这条）"
done
[ -e "$BK" ] && die "还原件已存在：$BK（上次没还原净，先核对 sha 再手工处置，坑 528）"
[ -e "$FBK" ] && die "还原件已存在：$FBK（同上）"
grep -q '^SWEEP200: OK' "$SWEEP_LOG" || die "扫测没跑到判定行（$SWEEP_LOG 缺「SWEEP200: OK」）⇒ 红集合不完整，别拿半截入表（坑 684）"
INFLIGHT=$(pgrep -x cjpm 2>/dev/null | tr '\n' ' ')
[ -z "$INFLIGHT" ] || die "有 cjpm 在飞（pid: $INFLIGHT）⇒ 本腿要临时改产品树，必须等它结束（坑 435/563）"
busy(){ local p g; for p in $(pgrep -f "$1"); do g=$(ps -o pgid= -p "$p" 2>/dev/null | tr -d ' '); [ -z "$g" ] && continue; [ "$g" = "$(ps -o pgid= -p $$ | tr -d ' ')" ] && continue; return 0; done; return 1; }
busy 'sweep200\.sh$' && die "sweep200 还在飞 ⇒ 沙箱此刻是别人的对照态（坑 435/563）"

# ---- §1 起点、面基数（全部现取，坑 648①/655）----
SH_T0=$(sha12 "$T"); SH_F0=$(sha12 "$F")
[ "${#SH_T0}" = 12 ] && [ "${#SH_F0}" = 12 ] || die "sha12 取形不对：transport=[$SH_T0] face=[$SH_F0]（坑 655）"
say "起点 sha12：transport.cj=$SH_T0 行数=$(wc -l < "$T") / t_sshwire200.cj=$SH_F0 行数=$(wc -l < "$F")"
WANT=$(grep -c 'check("s200/' "$F")
[ "$WANT" -ge 1 ] || die "面基数现取为 $WANT ⇒ 判据名不再是字面串，本腿的尺要重问（坑 700）"
say "面基数 WANT=$WANT（尺=对 $F 现取 grep -c 'check(\"s200/'，与面构造同源，非写死）"

cp -p "$T" "$BK"; cp -p "$F" "$FBK"
restore_clean(){ cp -p "$BK" "$T"; chown zen:zen "$T"; cp -p "$FBK" "$F"; chown zen:zen "$F"; }
# 兜底还原（坑 561 的方向盘）：本腿中途 die、被杀或 OOM 连带退出时，产品树/面件可能停在注入态。
#   没有这道闸，下一腿只能靠"起点 sha 撞锚"把污染变成一条看不出红因的红；有这道闸才保证
#   要么还原净、要么在日志里留下 [TRAP-RESTORE] 明确痕供人工复核（不静默、不假绿）。
#   坑 738：trap 体一律提成函数、串里只放调用——本批 probe200 实测同形写法（体内嵌 printf 的引号）
#   会被 bash 拆成三段 "invalid signal specification"，还原逻辑整条没进 trap 而脚本照跑。
trap_clean(){
  local tc=$?
  if [ -f "$BK" ] && [ -f "$FBK" ] && { [ "$(sha12 "$T")" != "$SH_T0" ] || [ "$(sha12 "$F")" != "$SH_F0" ]; }; then
    restore_clean
    printf "[TRAP-RESTORE] rc=%s 退出时处于注入态，已按起点盘还原（须复核起点 sha，坑 561/528/738）\n" "$tc" >> "$LOG"
  fi
}
trap 'trap_clean' EXIT
trap -p EXIT | grep -qF 'trap_clean' \
  || die "trap 未装载（实测 trap -p EXIT=[$(trap -p EXIT)]，坑 738）⇒ 半途退出会把注入留在产品树上，只余起点锚一条看不出红因的红"

# ---- §2 必红名单：由扫测实测回填（坑 685）----
# 每臂四段：臂名|注入目标(T=transport.cj，F=面件)|期望态(red/dead/noteeth/zerored/dn)|必红|不许塌
# TBD 是硬闸：只要还有 TBD，本腿在任何注入之前就 FATAL（半截名单入判据＝给自己造白名单）。
# dn（dead-or-noteeth）只给 T3 用。本批 T3 的读数被**换过两次尺**，坑账记 735/734 的连号：
#   · 旧轮（sweep200 修复前）T3 印 "PASS"——那是把**没有 RESULT 行**折成 PASS 的假绿（坑 734 正是为此立的），
#     当时据此写过"sweep 侧是真 PASS、canary 侧是 DEAD ⇒ 同一注入两种态"，这句**已作废**；
#   · 换三态尺重扫后 sweep200/T3.state 与 canary200/C2.state **同为 DEAD**，尾串逐字一致
#     （DEAD rc=1 tail=An exception has occurred:|    Out of memory|），于是"两种态来自运行期"的说法没了证据。
#   仍然不给 T3 钉死 DEAD 的理由换一条硬的：**DEAD 的成因是进程级内存打爆**（判界一废就按对端长度分配），
#     落在 DEAD 还是"绕过 :642 后全绿"取决于运行期内存态势，不是判定尺能钉住的量（坑 658：期望值不得来自真机噪声）。
#     沙箱构建吃改动的旁证另在：canary 的 C 臂（只把 :642 错误串尾追 X）红 3 条且 got 全带 X。
#   ⇒ 本臂只钉一条可复现的主张：**绝不允许红 >=1**——红了就说明 200A 对判界有牙，那要改写记录件的盲区口径而不是静默放行。
#     DEAD 进 NDEAD、全绿进 NNOTEETH（盲区，牙在 199A 的 R2_overflowed_lie 实测 11 条）；两者都算该臂闭上。
ARMS=(
  'T1_dead_verify|T|red|s200/pin.match_but_badsig s200/verify.algspoof_rejected s200/verify.badsig_rejected s200/verify.empty_sig_rejected s200/verify.flipsig_rejected|s200/happy.connect s200/pin.match_with_good_sig s200/wire.kexinit_list_over s200/auth.failure'
  'T2_dead_pin|T|red|s200/pin.mismatch_with_good_sig|s200/happy.connect s200/pin.match_with_good_sig s200/pin.match_but_badsig s200/verify.badsig_rejected s200/wire.truncated_qs s200/auth.failure'
  'T3_dead_cursor_bound|T|dn||s200/happy.connect'
  'T4_dead_reply_guard|T|red|s200/wire.huge_hostkey_len s200/wire.truncated_qs s200/wire.truncated_sig|s200/happy.connect s200/wire.kexinit_list_over s200/verify.badsig_rejected s200/auth.failure'
  'T5_dead_kexinit_guard|T|red|s200/wire.kexinit_list_over|s200/happy.connect s200/wire.huge_hostkey_len s200/wire.truncated_sig s200/verify.badsig_rejected'
  'T6_dead_kex_pick|T|red|s200/kex.unsupported_kex|s200/happy.connect s200/kex.unsupported_cipher s200/auth.failure s200/verify.badsig_rejected'
  'T7_dead_auth_fail|T|red|s200/auth.failure|s200/happy.connect s200/auth.reached_service s200/verify.badsig_rejected s200/wire.truncated_sig'
  'T8_face_padlen|F|red|s200/happy.connect s200/happy.server_trail s200/happy.open_channel s200/happy.data_two_frames s200/happy.close_idempotent s200/verify.badsig_rejected s200/verify.flipsig_rejected s200/verify.algspoof_rejected s200/verify.empty_sig_rejected s200/pin.match_with_good_sig s200/pin.mismatch_with_good_sig s200/pin.match_but_badsig s200/wire.huge_hostkey_len s200/wire.truncated_qs s200/wire.truncated_sig s200/wire.kexinit_list_over s200/kex.unsupported_kex s200/kex.unsupported_cipher s200/auth.failure s200/auth.reached_service|s200/prem.pipe_roundtrip s200/prem.key_shape s200/prem.wire_helpers'
  'T9_comment_decoy|T|zerored||s200/happy.connect s200/verify.badsig_rejected s200/wire.truncated_qs'
)
N=${#ARMS[@]}
grep TBD <<<"${ARMS[*]}" >/dev/null && die "必红名单仍有 TBD（臂数现取 $N）⇒ 先跑完 $G/sweep200.sh 取实测红集合再回填（坑 685）"

# 名单与实测对撞：本腿写的 MUST 必须是扫测 .red 文件的子集，且条数同源（坑 668 的"两侧同刻同源"反例防治）
for spec in "${ARMS[@]}"; do
  nm=$(echo "$spec" | cut -d'|' -f1)
  want_state=$(echo "$spec" | cut -d'|' -f3)
  must=$(echo "$spec" | cut -d'|' -f4)
  never=$(echo "$spec" | cut -d'|' -f5)
  # 扫测臂名是本腿臂名按 下划线 截首段（T1_dead_verify ↔ sweep 的 T1）——约定破了由下面这条存在性闸当场抓住
  sk=${nm%%_*}
  [ -f "$SWEEP_RED/$sk.red" ] || die "扫测红集合不在盘：$SWEEP_RED/$sk.red（本腿臂名 $nm 截出 $sk）⇒ 该臂没有实测出处（坑 685）"
  if [ "$want_state" = red ]; then
    missing=""
    for c in $must; do grep -qx "$c" "$SWEEP_RED/$sk.red" || missing="$missing $c"; done
    [ -z "$missing" ] || die "$nm：本腿必红名单里的[$missing]不在扫测实测红集合里 ⇒ 名单是推演出来的（坑 685）"
    nreal=$(wc -l < "$SWEEP_RED/$sk.red")
    nmust=$(echo "$must" | wc -w)
    [ "$nreal" -ge 1 ] || die "$nm：扫测实测红 $nreal 条而本腿声明 red ⇒ 声明与实测方向相反（坑 685）"
    say "$nm 名单对撞：扫测实测红 $nreal 条 / 本腿必红 $nmust 条（尺=.red 行数与名单词数现取）"
  fi
  for c in $must; do for d in $never; do [ "$c" = "$d" ] && die "$nm：must∩never 非空（$c）（坑 640）"; done; done
done
[ -f "$SWEEP_RED/T9.red" ] || die "扫测 T9（诱饵）红集合不在盘（坑 685）"
[ -s "$SWEEP_RED/T9.red" ] && die "扫测 T9 诱饵实测非零红 ⇒ 面的基线本身不稳，先修面再跑反证（坑 489）"
say "名单与扫测同源校验通过（臂数 $N，尺=ARMS 数组实测长度）"

# ---- §3 基线自洽腿：注入前先确认面全绿（否则每臂的红都无法归因）----
b=$(run "cd $MM && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
v=$(run "cd $VF && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
[ "$b" = 1 ] && [ "$v" = 1 ] || die "基线重建失败 main=$b verify=$v（只认 success 恰 1，坑 469）"
base_out=$(run "cd $VF && VERIFY_ONLY=200A timeout 300 ./target/release/bin/main 2>&1" | sed 's/\x1b\[[0-9;]*m//g')
echo "$base_out" | grep -q '^RESULT: ' || die "基线面无 RESULT 行（坑 734 的 DEAD 形，基线就 DEAD 说明面跑不起来）"
base_sum=$(echo "$base_out" | grep -E '^pass=' | tail -1)
[ "$base_sum" = "pass=$WANT fail=0" ] || die "基线面非全绿：现取 [$base_sum] 而基数尺算出 [$WANT] ⇒ 基数口径或面注册漂了"
say "基线面：$base_sum OK（尺=面件现取 check 数与运行读数互撞）"

# ---- §4 注入器（T 臂改产品树，F 臂改面件；两份锚不同不是重复代码，坑 718）----
inject() {
  local tgt=$1 mode=$2
  restore_clean
  local f=$T; [ "$tgt" = "F" ] && f=$F
  MODE=$mode python3 - "$f" <<'PY'
import os, sys
mode = os.environ["MODE"]
p = sys.argv[1]
MARK = "TEETH200A " + mode

def rep(s, old, new, n=1):
    if s.count(old) != n:
        print("FATAL %s 锚点计数 %d != %d（锚前 40 字=%r）" % (mode, s.count(old), n, old[:40]))
        sys.exit(2)
    return s.replace(old, new, n)

# 注入形与 sweep200.sh **逐字同形**（只额外尾随一段 MARK 注释）：实测红集合是按那个形状量出来的，
#   本腿若换成"整行删除"之类的另一种废法，红集合就没有出处了（坑 685 的平移前提）。
s = open(p).read()
if mode == "T1_dead_verify":
    s = rep(s, "        if (verifyErr.isSome()) { return verifyErr }",
               "        if (verifyErr.isSome() && false) { return verifyErr } // " + MARK + " 验签结果被丢弃（#205 复刻）")
elif mode == "T2_dead_pin":
    s = rep(s, "            if (!matched) {",
               "            if (!matched && false) { // " + MARK + " pin 比较失效")
elif mode == "T3_dead_cursor_bound":
    s = rep(s, "        if (n < 0 || off + n > data.size) {",
               "        if (false) { // " + MARK + " 判界整体失效（#218 复刻）")
elif mode == "T4_dead_reply_guard":
    s = rep(s, "        if (rc.overflowed()) {",
               "        if (rc.overflowed() && false) { // " + MARK + " 废 KEX_ECDH_REPLY 收尾")
elif mode == "T5_dead_kexinit_guard":
    s = rep(s, "        if (cur.overflowed()) {",
               "        if (cur.overflowed() && false) { // " + MARK + " 废 KEXINIT 收尾")
elif mode == "T6_dead_kex_pick":
    s = rep(s, "        if (!listContains(serverKex, \"curve25519-sha256\") &&",
               "        if (!listContains(serverKex, \"curve25519-sha256\") && false && // " + MARK + " 协商判定失效")
elif mode == "T7_dead_auth_fail":
    s = rep(s, "            if (pkt[0] == msgUserAuthFailure) {",
               "            if (pkt[0] == msgUserAuthFailure && false) { // " + MARK + " auth 失败分支失效")
elif mode == "T8_face_padlen":
    s = rep(s, "            out[i] = body[1 + i]",
               "            out[i] = body[i] // " + MARK + " 明文分支把 pad_len 留在 payload 头部（本轮真因复刻）")
elif mode == "T9_comment_decoy":
    s = rep(s, "        let verifyErr = VerifyHostKey(hostKey, sigBlob, h)",
               "        // " + MARK + " 只加一行注释，语义一字未动（诱饵，必须零红）\n        let verifyErr = VerifyHostKey(hostKey, sigBlob, h)")
else:
    print("FATAL 未知 mode=%s" % mode); sys.exit(2)
open(p, "w").write(s)
print("inject %s ok（%s）" % (mode, os.path.basename(p)))
PY
  local irc=$?
  chown zen:zen "$f"
  [ "$irc" = 0 ] || return "$irc"
  # 残留闸（坑 724）：两件上只许出现本臂的 MARK；出现他臂标记 ⇒ 红集合是并集，必红全中会假绿
  local marks
  marks=$(grep -ho 'TEETH200A [A-Za-z0-9_]*' "$T" "$F" | sort -u | tr '\n' ' ')
  [ "$marks" = "TEETH200A $2 " ] \
    || { say "$2: INJECT-FAIL 注入痕有他臂残留 [$marks]（须恰为 \"TEETH200A $2\"）⇒ 红集合不作数（坑 724）"; return 1; }
  return 0
}

# ---- §5 逐臂：注入 → 重建 → 跑测 → 三关 ----
declare -A REDSHA=()
NRES=0; NRED=0; NZERO=0; NDEAD=0; NNOTEETH=0
for spec in "${ARMS[@]}"; do
  nm=$(echo "$spec" | cut -d'|' -f1)
  tgt=$(echo "$spec" | cut -d'|' -f2)
  st=$(echo "$spec" | cut -d'|' -f3)
  must=$(echo "$spec" | cut -d'|' -f4)
  never=$(echo "$spec" | cut -d'|' -f5)
  say "--- $nm（改 $( [ "$tgt" = T ] && echo transport.cj || echo t_sshwire200.cj )，期望态 $st）"
  inj=$(inject "$tgt" "$nm") || die "$nm：注入失败 $inj"
  say "$nm $inj 注入后 sha12=$(sha12 $( [ "$tgt" = T ] && echo "$T" || echo "$F" ))"
  bb=$(run "cd $MM && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
  [ "$bb" = 1 ] || { restore_clean; die "$nm：main 重建未见 success 恰 1（注入不合法，红集合不可用）"; }
  vv=$(run "cd $VF && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
  [ "$vv" = 1 ] || { restore_clean; die "$nm：verify 重建未见 success 恰 1"; }
  run "cd $VF && VERIFY_ONLY=200A timeout 300 ./target/release/bin/main 2>&1" | sed 's/\x1b\[[0-9;]*m//g' > "$O/teeth200a.$nm.run.log"
  if ! grep -q '^RESULT: ' "$O/teeth200a.$nm.run.log"; then
    # DEAD 槽：rc 与末行串一起落盘，判定行只引串（坑 734/648②）
    tail -3 "$O/teeth200a.$nm.run.log" | tr '\n' '|' > "$O/teeth200a.$nm.dead"
    : > "$O/teeth200a.$nm.red"
    say "$nm 态=DEAD 痕=$(cat "$O/teeth200a.$nm.dead")（计为有牙，不折成 0 红）"
    case "$st" in dead|dn) : ;; *) die "$nm：实测 DEAD 而本腿声明态=$st ⇒ 名单与实测方向相反，回填错了（坑 685）";; esac
    if [ "$st" = dn ]; then
      say "$nm 走 dn 的 DEAD 侧 ⇒ 判界废的后果是进程级（按对端长度分配打爆内存），200A 对它可观察到的正是这件事"
    fi
    NDEAD=$((NDEAD + 1))
  else
    grep '^FAIL ' "$O/teeth200a.$nm.run.log" | sed -E 's/^FAIL ([^ ]+).*/\1/' | sort > "$O/teeth200a.$nm.red"
    nr=$(wc -l < "$O/teeth200a.$nm.red")
    idn=$(grep -oP '^pass=\K[0-9]+' "$O/teeth200a.$nm.run.log" | tail -1)
    idf=$(grep -oP '^pass=[0-9]+ fail=\K[0-9]+' "$O/teeth200a.$nm.run.log" | tail -1)
    [ $((idn + idf)) = "$WANT" ] || die "$nm：恒等式不成立 pass=$idn fail=$idf 而面基数 $WANT ⇒ 跑法或基数漂了（合格判据是相加==$WANT）"
    case "$st" in
      red)
        [ "$nr" -ge 1 ] || die "$nm：声明 red 而实测红 0 条 ⇒ 该臂无牙，名单要重问（坑 489）"
        missing=""
        for c in $must; do grep -qx "$c" "$O/teeth200a.$nm.red" || missing="$missing $c"; done
        [ -z "$missing" ] || die "$nm：必红未落[$missing]（实测红 $nr 条）⇒ 该臂的牙不在这里"
        ;;
      zerored)
        [ "$nr" = 0 ] || die "$nm：诱饵臂实测红 $nr 条 ⇒ 语义未动却红，面在吃形状而非主张（坑 489）"
        ;;
      noteeth)
        # 已登记的**无牙臂**：语义被删而本面一条不红（红集为空）。它必须显式挂着，不许混进
        #   zerored（诱饵的零红是"证明面不吃形状"，无牙的零红是"证明覆盖面有洞"——两件事）。
        # 无牙臂不进互异比对：它与诱饵臂同为空集，若一起比就变成"同集 ⇒ 注入没分开"的假报警，
        #   真信息（盲区由哪张面兜）反而被冲掉。
        [ "$nr" = 0 ] || die "$nm：登记为无牙臂却实测红 $nr 条 ⇒ 面补牙了，本腿的盲区口径要改（坑 714）"
        NNOTEETH=$((NNOTEETH + 1))
        say "$nm 无牙自证：红 0 条 ⇒ 该主张的牙不在 200A（登记见 records/SSHWIRE-200-216.md §四 末）"
        ;;
      dn)
        # dn = DEAD 或 红 0 条（无牙/盲区）。它**不是恒真**：红了就当场死（坑 658 的"门限与噪声同量级"
        #   在这里的正面对策——不去钉 DEAD/PASS 哪一侧出现，只钉"绝不允许红>=1"这条可复现主张）。
        [ "$nr" = 0 ] || die "$nm：dn 臂实测红 $nr 条 ⇒ 200A 对判界其实有牙，记录件 §四 的盲区口径要改写而不是静默放行（坑 734/714）"
        NNOTEETH=$((NNOTEETH + 1))
        say "$nm 走 dn 的 无牙 侧：红 0 条 ⇒ 判界主张在 200A 无红可指（牙在 199A：teeth199a 的 R2_overflowed_lie 实测红 11 条）"
        ;;
      *) die "$nm：未知声明态 $st" ;;
    esac
    # 不许塌清单逐条核（塌了 = 该臂红到了不该红的地方，红因不纯，坑 657）
    for c in $never; do
      grep -qx "$c" "$O/teeth200a.$nm.red" && die "$nm：不许塌清单里的 $c 塌了（红因不止被测形状，名单要重列）"
    done
    case "$st" in noteeth|dn) : ;; *) REDSHA[$nm]=$(sha12 "$O/teeth200a.$nm.red");; esac   # dn 与 noteeth 同：空集不入互异账（坑 714）
    say "$nm 态=$st 红 $nr 条 名单=$(paste -sd, "$O/teeth200a.$nm.red") sha12=${REDSHA[$nm]:-（无牙臂不入互异账）}"
    if [ "$nr" = 0 ]; then
      case "$st" in noteeth|dn) : ;; *) NZERO=$((NZERO + 1));; esac
    else
      NRED=$((NRED + 1))
    fi
    NRES=$((NRES + 1))
  fi
done
restore_clean

# ---- §6 臂间互异（同集 ⇒ 一条判定供养两臂）----
NPAIR=0; NDUP=0
for a in "${!REDSHA[@]}"; do
  for b in "${!REDSHA[@]}"; do
    [ "$a" \< "$b" ] || continue
    NPAIR=$((NPAIR + 1))
    [ "${REDSHA[$a]}" = "${REDSHA[$b]}" ] && NDUP=$((NDUP + 1))
  done
done
[ "$NDUP" = 0 ] || die "有 $NDUP 对臂的红集合完全相同（注入没分开，须重问锚点）"
say "互异核：红集合两两比对 $NPAIR 对、相同 0 对（尺=REDSHA 实测键数的二元组数）"

# ---- §7 收尾还原复跑 + 无注入痕 ----
[ "$(sha12 "$T")" = "$SH_T0" ] || die "还原后 transport.cj sha 漂：$(sha12 "$T") != $SH_T0"
[ "$(sha12 "$F")" = "$SH_F0" ] || die "还原后 t_sshwire200.cj sha 漂：$(sha12 "$F") != $SH_F0"
LEAK=$(grep -l 'TEETH200A' "$T" "$F" 2>/dev/null | tr '\n' ' ')
[ -z "$LEAK" ] || die "还原后仍有注入痕：$LEAK（坑 724 的残留方向）"
bb=$(run "cd $MM && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
vv=$(run "cd $VF && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
[ "$bb" = 1 ] && [ "$vv" = 1 ] || die "还原重建失败 main=$bb verify=$vv"
rout=$(run "cd $VF && VERIFY_ONLY=200A timeout 300 ./target/release/bin/main 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -E '^pass=' | tail -1)
[ "$rout" = "pass=$WANT fail=0" ] || die "还原复跑非全绿：[$rout]"
say "还原复跑：$rout（两件 sha12 撞起点、注入痕 0 件）"

# ---- §8 判定行冻结（坑 662/668），先算完再打印，并做反抽自证 ----
# 臂账四条独立计数（现取）：N=ARMS 数组实测长度、NRES=有 RESULT 行的臂、NDEAD=无 RESULT 行的臂、
#   NRED=红>=1 的臂、NZERO=红==0 的臂 ⇒ 两条闭合式 NRES+NDEAD==N 与 NRED+NZERO==NRES。
#   写成一条"NRED+NDEAD==N"会把诱饵臂（零红）漏到账外，红臂数与臂数永远差一（坑 648①）。
JLINE="TEETH200A: OK 臂数 $N（有判定行 $NRES、DEAD $NDEAD；其中红>=1 的 $NRED 臂、诱饵零红 $NZERO 臂、无牙登记 $NNOTEETH 臂）｜面基数 $WANT 恒等式逐臂成立｜名单与扫测同源对撞通过｜互异 $NPAIR 对 0 相同｜还原两件 sha12 $SH_T0/$SH_F0 撞起点、复跑 $rout"
say "$JLINE"
grep -q '^TEETH200A: OK' "$LOG" || die "判定行未落盘（坑 561/580）"
[ "$(grep -c '^TEETH200A: OK' "$LOG")" = 1 ] || die "判定行不止一行（坑 648②）"
# 反抽：从自己刚印的那行里整行锚定抽回臂账，且必须与现值同刻同源
BX=$(grep '^TEETH200A: OK' "$LOG" | grep -oE '臂数 [0-9]+（有判定行 [0-9]+、DEAD [0-9]+；其中红>=1 的 [0-9]+ 臂、诱饵零红 [0-9]+ 臂、无牙登记 [0-9]+ 臂）')
[ -n "$BX" ] || die "判定行抽不回臂账（格式漂了，坑 648②）"
[ "$BX" = "臂数 $N（有判定行 $NRES、DEAD $NDEAD；其中红>=1 的 $NRED 臂、诱饵零红 $NZERO 臂、无牙登记 $NNOTEETH 臂）" ] || die "反抽值与现值不等：[$BX]（坑 662）"
[ $((NRES + NDEAD)) = "$N" ] || die "臂账不闭合：有判定行 $NRES + DEAD $NDEAD != 臂数 $N"
[ $((NRED + NZERO + NNOTEETH)) = "$NRES" ] || die "红账不闭合：红>=1 $NRED + 诱饵零红 $NZERO + 无牙 $NNOTEETH != 有判定行 $NRES"
say "TEETH200A: 反抽自证通过 [$BX]（两条闭合式 $NRES+$NDEAD==$N、$NRED+$NZERO+$NNOTEETH==$NRES）"
