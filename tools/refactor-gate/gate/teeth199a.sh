#!/bin/bash
# 批 196 面+尺有牙反证（199A / vshape199 / 挂账 #218）：证明「SSH 字节游标越界不抛、且不先分配后读」
# 这套覆盖不是恒绿的，并且钉住**两层不同层面的主张**。
#
# 为什么要两把尺（#218 与批 195 #205 是同一形状，但盲区位置不同）：
#   · 行为面 199A 直接吃 transport.ssh.Cursor 这个类，钉的是**游标自身的边界语义**（越界返回哨兵、
#     置位粘滞、off 不推进）与 strText/VerifyHostKey 的收尾结果。它**看不见调用点**：
#     本腿 §1 用词法口径把这句话变成实测（面件 strip_cj 剥注释后 handshake / recvLoop / failSession
#     命中必须各为 0）⇒ 「三处收尾判定有没有被搬走/删掉」结构上不在面的覆盖面里。
#   · 源形尺 vshape199 钉的正是这一层（判定次序、判定先于验签、游标不自带锁），外加面也测不到的
#     「判界先于分配」——想从行为侧证它，就得让畸形包真去分配 4 GB（本机 6 GB 可用 ⇒ 只会 OOM 中止，
#     拿不到判定红，坑 489/716）⇒ 只能静态钉。
#   ⇒ 面臂（改 transport.cj 的 Cursor 本体 ⇒ 必须重建两工程）打第一层；尺臂（改 transport.cj 的
#     **副本** ⇒ 不重建，秒级）打第二层。臂名与 sweep199.sh 一一对应。
#
# 红集合**不是推出来的**，是扫测实测（$G/sweep199.sh 定形，痕 out/sweep199.<臂>.red；
# 坑 685：名单必须是测出来的，推演值入判据 = 给自己造白名单 ⇒ 表里留 TBD 时本腿直接拒跑）。
# 探针臂 R5_lower_bound 不在本腿表内：删 want() 的 n<0 后 str() 会走到 Array<Byte>(-1)，
#   运行期多半是不可捕获的中止而非判定红（坑 716）⇒ 只在 sweep 里记录落点三态，下限主张由
#   vshape199.want-lower-bound（尺）与 c199/edge.neg_len_from_u32_fail（面，可达性）两侧钉。
#
# 每臂三关（坑 489/622/685）：①必红判据全在红集合里；②该臂「不许塌」清单逐条不塌；
#   ③恒等式 pass+fail==$WANT（面）或 条数==$NV（尺），且红臂 fail>=1、诱饵臂零红
#   （面诱饵 E_decoy 与尺诱饵 S6_shape_decoy 各一条——尺诱饵的合格态是 rc=0 全绿，与红臂方向相反，
#    所以 shape_arm 也吃 zerored 位，不能沿用 teeth198a 里"尺臂注入后仍全绿即 NEEDS-LOOK"的无条件写法）。
#   $WANT 由面文件现取 grep -c 'check("c199/'——本面判据名是**字面串**（不像 198A 的循环模板），
#   所以这条尺与面构造同源（坑 700）；若哪天改成模板展开，这条尺会静默失配 ⇒ 开局断言 WANT>=1。
# 臂间另核：红集合 sha256-12 两两不同（同集 ⇒ 注入没分开，一条判定供养两臂）。
# 收尾 restore：还原、两工程重建 success=1、transport.cj 与 199A 两件 sha12 撞起点、无注入痕、
#   复跑 pass=$WANT fail=0、vshape 复跑 $NV 条全绿（条数在腿内不许漂，坑 651）。
#
# 纪律：坑 435/563 本腿会把产品树临时改形，跑前必须确认没有套跑/入树/NC/扫测在飞（含 sweep199 自己）；
#   坑 529/693 root 启动、构建与跑测一律 zen 经 runuser，写完立刻 chown；
#   坑 528 还原件已存在即 FATAL；坑 638 注入锚不唯一即 INJECT-FAIL（不许静默没落点）；
#   坑 640 must∩never 非空即 FATAL；坑 648① 臂数与条数一律现取，坑 648② 两处红计数互撞；
#   坑 655 sha12=sha256sum|cut -c1-12 且计数带尺名；坑 656 落点越界闸先于任何副作用；
#   坑 662/668 判定行先冻结再逐段反抽；坑 684 每臂先验 RESULT 行存在、timeout 只 exec 外部命令；
#   坑 714 面的红不许直接归因到产品；坑 719 尺臂第一步必须 restore 再建副本；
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
EXPECT=${TEETH199_EXPECT:-/home/zen/cjtmp}
# ---- 守卫②：落点越界闸（坑 656）——必须早于 mkdir / :> / cp ----
case "$O" in
  "$EXPECT"/*) : ;;
  *) echo "FATAL 落点越界（坑 656）O=$O 不在前缀 $EXPECT 内 ⇒ 判定痕会盖到收盘现盘；沙箱跑请同行前缀赋值 G=/tmp/…" >&2; exit 1 ;;
esac
MM=${MM:-/home/zen/MiaoMeng/miaomeng}
VF=${VF:-/home/zen/MiaoMeng/verify}
T=$MM/src/transport/ssh/transport.cj
F=$VF/src/t_cursor199.cj
BK=$O/transport.cj.post196pre
LOG=$O/teeth199a.log

say(){ printf '%s\n' "$*" | tee -a "$LOG"; }
die(){ say "TEETH199A: FATAL $*"; exit 1; }

# ---- §0 落点自证 + 前置件齐（坑 656/536）----
mkdir -p "$O"
# 归档名带轮次号（坑 528 + 批 195 §七"同名重定向覆盖失败轮痕"）：固定名 .b196 会被第二轮覆盖掉第一轮的痕
if [ -f "$LOG" ]; then
  np=1
  while [ -e "$LOG.b196p$np" ]; do np=$((np + 1)); done
  cp -p "$LOG" "$LOG.b196p$np" || { echo "FATAL 上一轮痕归档失败：$LOG → $LOG.b196p$np（坑 528）" >&2; exit 1; }
fi
: > "$LOG"
say "[落点自证] LOG=$LOG  O=$O  尺=teeth199a"
for f in "$T" "$F" "$G/vshape199.py" "$G/lex_strip.py"; do
  [ -s "$f" ] || die "前置件不在盘或零字节：$f（坑 536）"
done
[ -e "$BK" ] && die "还原件已存在：$BK（上次没还原净，先核对 sha 再手工处置，坑 528）"
SWEEP_LOG=$O/sweep199.log
[ -s "$SWEEP_LOG" ] || die "扫测痕不在盘：$SWEEP_LOG ⇒ 必红名单没有出处，本腿不许跑（坑 685）"
grep -q '^SWEEP199: DONE' "$SWEEP_LOG" || die "扫测没跑到 DONE（$(basename "$SWEEP_LOG") 里缺判定行）⇒ 红集合不完整，别拿半截入表（坑 684）"
INFLIGHT=$(pgrep -x cjpm 2>/dev/null | tr '\n' ' ')
[ -z "$INFLIGHT" ] || die "有 cjpm 在飞（pid: $INFLIGHT）⇒ 本腿要临时改产品树，必须等它结束（坑 435/563）"
busy(){ local p g; for p in $(pgrep -f "$1"); do g=$(ps -o pgid= -p "$p" 2>/dev/null | tr -d ' '); [ -z "$g" ] && continue; [ "$g" = "$(ps -o pgid= -p $$ | tr -d ' ')" ] && continue; return 0; done; return 1; }
busy 'sweep199\.sh$' && die "sweep199 还在飞 ⇒ 产品树此刻是别人的对照态（坑 435/563）"

# ---- §1 起点、基数与面盲区自证（全部现取，坑 648①/655）----
SH_T0=$(sha12 "$T"); SH_F0=$(sha12 "$F")
[ -n "$SH_T0" ] && [ "${#SH_T0}" = 12 ] || die "sha12 取形不对：transport.cj=[$SH_T0]（坑 655）"
say "起点 sha12：transport.cj=$SH_T0 行数=$(wc -l < "$T") / t_cursor199.cj=$SH_F0 行数=$(wc -l < "$F")"

WANT=$(grep -c 'check("c199/' "$F")
[ "$WANT" -ge 1 ] || die "基数尺现取为 $WANT ⇒ 面形制变了（判据名不再是字面串），本腿的尺要重问（坑 700）"
say "面基数 WANT=$WANT（尺=对 $F 现取 grep -c 'check(\"c199/'，与面构造同源，非写死）"

# 面盲区自证：调用点层看不见是**词法事实**而非运气——剥注释后必须各 0 处，
# 否则"调用点归 vshape199 不归 199A"这条臂划分失效（坑 640 同口径用同一把剥离器）。
BLIND=$(TEG="$G" python3 -c '
import os, sys
sys.path.insert(0, os.environ["TEG"])
from lex_strip import strip_cj
raw = open(sys.argv[1]).read()
st, _ = strip_cj(raw)
lines = st.splitlines()
if len(lines) != len(raw.splitlines()):
    print("FATAL 剥离前后行数不等"); sys.exit(2)
print(" ".join("%s=%d" % (w, sum(1 for l in lines if w in l))
              for w in ("handshake", "recvLoop", "failSession", "VerifyHostKey")))
' "$F")
[ $? = 0 ] || die "面盲区自证跑不起来（词法口径失配？）：$BLIND"
case " $BLIND " in *" handshake=0 "*|"* recvLoop=0 "*|"* failSession=0 "*) : ;;
  *) die "面盲区自证不成立：[$BLIND] ⇒ 199A 里出现了调用点代码，「调用点层只能由源形尺钉」这条前提作废，臂划分要重问" ;;
esac
say "面盲区自证（尺=lex_strip 剥离后现数）：$BLIND ⇒ 三处收尾判定不在面里，归 vshape199"

NV_=$(python3 "$G/vshape199.py" "$MM" 2>&1 | grep -oE '^条数 [0-9]+' | grep -oE '[0-9]+')
[ -n "$NV_" ] || die "读不到源形尺条数（起点尺子不绿时本腿无从归因）"
say "源形尺条数 $NV_（尺=vshape199 自印计数；本腿只吃 BAD 名单）"

cp -p "$T" "$BK"
restore_clean(){ cp -p "$BK" "$T"; chown zen:zen "$T"; }

# ---- §2 基线自洽腿：注入前先确认两把尺都绿（否则每臂的"红"都无法归因）----
b=$(run "cd $MM && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
v=$(run "cd $VF && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
[ "$b" = 1 ] && [ "$v" = 1 ] || die "基线重建失败 main=$b verify=$v（只认 success 恰 1）"
base_out=$(run "cd $VF && VERIFY_ONLY=199A timeout 300 ./target/release/bin/main 2>&1" | sed 's/\x1b\[[0-9;]*m//g')
echo "$base_out" | grep -qE '^RESULT' || die "基线面没判定行（坑 684）"
base_sum=$(echo "$base_out" | grep -E '^pass=' | tail -1)
[ "$base_sum" = "pass=$WANT fail=0" ] || die "基线面非全绿：现取 [$base_sum] 而基数尺算出 [$WANT] ⇒ 基数口径或面注册漂了"
say "基线面：$base_sum OK"
python3 "$G/vshape199.py" "$MM" > "$O/teeth199a.baseline.vshape" 2>&1 \
  || { sed 's/^/    /' "$O/teeth199a.baseline.vshape" | tee -a "$LOG"; die "基线源形尺非全绿"; }
NV=$(grep -oE '^条数 [0-9]+' "$O/teeth199a.baseline.vshape" | grep -oE '[0-9]+')
[ "$NV" = "$NV_" ] || die "源形尺条数两次现取不等：$NV_ vs $NV（尺子不稳定，后面的红无法归因）"
say "基线源形尺：$NV 条全绿（尺=vshape199 自印计数，非写死）"

# ---- §3 注入器（面臂改产品树；尺臂改副本——两份锚不同，不是重复代码，坑 718）----
# 面臂第一步必须 restore_clean：本腿的注入是**叠在产品树上的**，不还原就会把上一臂的形状带进下一臂。
# p4 轮实测（本坑的出处）：R2 臂红 **12** 条 = R1(5) ∪ R2(11)，多出的恰是 `c199/rand.no_throw_240ops`
# ——它是 R1 的"删判界 ⇒ 抛"证据，被当成 R2 的红；当时现盘上五条 `TEETH199A <臂名>` 标记同时在位
# （E_decoy/R1/R2/R3 叠加）。红集合被污染成并集后，"必红全中"照样绿 ⇒ **无牙的绿**（坑 489），
# 只有 NEVER 那条偶然拦住。处置除补还原，另加**残留闸**：副本上只许出现本臂的 MARK。
inject_face() {
  restore_clean
  MODE=$1 python3 - "$T" <<'PY'
import os, sys
mode = os.environ["MODE"]
t = sys.argv[1]
MARK = "TEETH199A " + mode

def rep(s, old, new, n=1):
    if s.count(old) != n:
        print("FATAL %s 锚点计数 %d != %d（锚前 40 字=%r）" % (mode, s.count(old), n, old[:40]))
        sys.exit(2)
    return s.replace(old, new, n)

WANT8 = "        if (!want(1)) { return 0 }\n"
WANT32 = "        if (!want(4)) { return -1 }\n"
GUARD = "    public func overflowed(): Bool {\n        return over\n    }\n"
BOUND = "        if (n < 0 || off + n > data.size) {\n            over = true\n            return false\n"

s = open(t).read()
if mode == "E_decoy":
    s = rep(s, "public class Cursor {\n",
            "// " + MARK + " 只加一行注释，判定逻辑一字不动。\npublic class Cursor {\n")
elif mode == "R1_unguarded_read":
    # 改前形状的可达子集：u8/u32 直接取字节 ⇒ 越界又变成抛（面应记 "throw" 而红）
    s = rep(s, WANT8, "        // " + MARK + " u8 判界被删\n")
    s = rep(s, WANT32, "        // " + MARK + " u32 判界被删\n")
elif mode == "R2_overflowed_lie":
    s = rep(s, GUARD, "    public func overflowed(): Bool {\n        return false // " + MARK + " 粘滞位恒报未越界\n    }\n")
elif mode == "R3_overfix_ge":
    s = rep(s, BOUND, "        if (n < 0 || off + n >= data.size) { // " + MARK + " 过修\n            over = true\n            return false\n")
elif mode == "R4_advance_on_fail":
    s = rep(s, BOUND, "        if (n < 0 || off + n > data.size) {\n            over = true\n            off = data.size // " + MARK + " 失败即吞剩余\n            return false\n")
else:
    print("FATAL 未知 mode=%s" % mode); sys.exit(2)
open(t, "w").write(s)
print("inject %s ok（transport.cj）" % mode)
PY
  local irc=$?
  chown zen:zen "$T"
  [ "$irc" = 0 ] || return "$irc"
  # 残留闸（坑 724）：副本上只许出现**本臂**的 MARK。出现他臂标记 ⇒ 本臂是叠在上一臂上跑的，
  # 拿到的红集合是并集，"必红全中"会假绿（p4 实测 R2 = R1∪R2 = 12 条）。尺=grep 现取去重。
  local marks
  marks=$(grep -o 'TEETH199A [A-Za-z0-9_]*' "$T" | sort -u | tr '\n' ' ')
  [ "$marks" = "TEETH199A $1 " ] \
    || { say "$1: INJECT-FAIL 注入痕有他臂残留 [$marks]（须恰为 \"TEETH199A $1\"）⇒ 红集合不作数（坑 724）"; return 1; }
  return 0
}

inject_shape() {
  local d=$1
  # 副本必须从**还原态**建（坑 719：上一条面臂可能把产品树留在改形态）
  restore_clean
  rm -rf "$d"; mkdir -p "$d/src/transport/ssh"
  cp -p "$BK" "$d/src/transport/ssh/transport.cj"
  MODE=$2 python3 - "$d/src/transport/ssh/transport.cj" <<'PY'
import os, sys
mode = os.environ["MODE"]
t = sys.argv[1]
MARK = "TEETH199A " + mode

def rep(s, old, new, n=1):
    if s.count(old) != n:
        print("FATAL %s 锚点计数 %d != %d（锚前 40 字=%r）" % (mode, s.count(old), n, old[:40]))
        sys.exit(2)
    return s.replace(old, new, n)

KEXG = "        if (rc.overflowed()) {\n            return Some(Exception(\"ssh: malformed KEX_ECDH_REPLY\"))\n        }\n"
RECVG = "            if (c.overflowed()) {\n                failSession()\n                return\n            }\n"

s = open(t).read()
if mode == "S1_alloc_first":
    s = rep(s, "        if (!want(n)) { return Array<Byte>(0, repeat: 0) }\n        let out = Array<Byte>(n, repeat: 0)\n",
            "        let out = Array<Byte>(n, repeat: 0) // " + MARK + " 先分配后判界\n        if (!want(n)) { return Array<Byte>(0, repeat: 0) }\n")
elif mode == "S2_drop_recvloop_guard":
    s = rep(s, RECVG, "            // " + MARK + " 链尾判定被删\n")
elif mode == "S3_verify_before_guard":
    # 批 196 修形（坑 720）：sweep199 里写成把判定插到 verifyErr **之前** ⇒ 顺序未变、尺恒绿。
    #   另外注意 guard 与 verify **不相邻**（现取 641 与 655，中间隔 x25519Shared/k/h 计算），
    #   所以"整段互换"那种拼接锚点计数为 0；正确形制是原位删除 + 插到 verify 行之后。
    s = rep(s, KEXG, "")
    # 标记写成独立整行注释：verifyErr 那一行必须逐字节不变，否则尺对"验签行"的锚可能整条找不到
    #   ⇒ 红的是"锚没了"而不是"次序反了"（红因不纯，坑 657）。
    s = rep(s, "        let verifyErr = VerifyHostKey(hostKey, sigBlob, h)\n",
            "        let verifyErr = VerifyHostKey(hostKey, sigBlob, h)\n        // " + MARK + " 判定搬到验签之后\n" + KEXG)
elif mode == "S4_over_reset":
    s = rep(s, "        let v = data[off]\n        off += 1\n",
            "        let v = data[off]\n        off += 1\n        over = false // " + MARK + " 成功读取清粘滞\n")
elif mode == "S5_cursor_lock":
    s = rep(s, "    func want(n: Int64): Bool {\n",
            "    func want(n: Int64): Bool {\n        mon.lock() // " + MARK + " 游标自带锁\n")
elif mode == "S6_shape_decoy":
    s = rep(s, "    func want(n: Int64): Bool {\n",
            "    // " + MARK + " 只加注释\n    func want(n: Int64): Bool {\n")
else:
    print("FATAL 未知 mode=%s" % mode); sys.exit(2)
open(t, "w").write(s)
print("inject %s ok（副本）" % mode)
PY
  local irc=$?
  [ $irc = 0 ] || { say "$2: INJECT-FAIL（尺臂）"; return 1; }
  return 0
}

# ---- §4 两跑器 ----
FACE=""; SHAPE=""; BADTAG=""

face_arm() {                       # 面臂：注入 → 重建 → 跑面 → 对撞红集合
  local tag=$1 desc=$2 mustred=$3 never=$4 zerored=$5
  local m nn red n ff pp out summ
  local -a mustarr=()
  read -ra mustarr <<<"$mustred"
  # 非诱饵臂必须带必红名单：名单为空时"红集合非空"这条闸会静默退化成"只要红就算过"（坑 638 家族）
  if [ "$zerored" != 1 ]; then
    [ "${#mustarr[@]}" -ge 1 ] || die "$tag: 必红名单为空 ⇒ 本臂没有主张可钉（诱饵臂才允许空名单）"
    for m in "${mustarr[@]}"; do
      for nn in $never; do
        case "$m" in *"$nn"*) die "$tag: must∩never 非空（must=$m ∩ never=$nn）⇒ 本臂永不合格（坑 640）";; esac
        case "$nn" in *"$m"*) die "$tag: must∩never 非空（never=$nn ∩ must=$m）⇒ 本臂永不合格（坑 640）";; esac
      done
    done
  fi
  inject_face "$tag" || { say "$tag: INJECT-FAIL"; BADTAG="$BADTAG $tag"; return 1; }
  local b v
  b=$(run "cd $MM && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
  [ "$b" = 1 ] || { say "$tag: BUILD-FAIL main=$b（$desc）"; BADTAG="$BADTAG $tag"; return 1; }
  v=$(run "cd $VF && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
  [ "$v" = 1 ] || { say "$tag: BUILD-FAIL verify=$v（$desc）"; BADTAG="$BADTAG $tag"; return 1; }
  out=$(run "cd $VF && VERIFY_ONLY=199A timeout 300 ./target/release/bin/main 2>&1" | sed 's/\x1b\[[0-9;]*m//g')
  printf '%s\n' "$out" > "$O/teeth199a.$tag.runlog"
  echo "$out" | grep -qE '^RESULT' || { say "$tag: FATAL 无判定行 ⇒ 红集合作废不记零红（坑 684）"; BADTAG="$BADTAG $tag"; return 1; }
  summ=$(echo "$out" | grep -E '^pass=' | tail -1)
  echo "$summ" | grep -qE '^pass=[0-9]+ fail=[0-9]+$' || { say "$tag: FATAL 判定行畸形 [$summ]"; BADTAG="$BADTAG $tag"; return 1; }
  pp=${summ%% *}; pp=${pp#pass=}; ff=${summ##*fail=}
  [ $((pp + ff)) -eq "$WANT" ] || { say "$tag: FATAL 恒等式不成立 [$summ]（须 pass+fail==$WANT）"; BADTAG="$BADTAG $tag"; return 1; }
  red=$(echo "$out" | grep -E '^FAIL' | sed -E 's/^FAIL[[:space:]]*:?[[:space:]]*//' | sort)
  n=$(printf '%s\n' "$red" | grep -c .)
  printf '%s\n' "$red" > "$O/teeth199a.$tag.red"
  [ "$ff" = "$n" ] || { say "$tag: FATAL 两处红计数不一致：判定行 fail=$ff 而 .red 实计 $n 行（坑 648②）"; BADTAG="$BADTAG $tag"; return 1; }
  if [ "$zerored" = 1 ]; then
    [ "$n" = 0 ] || { say "$tag: NEEDS-LOOK 诱饵臂竟红 $n 条（首条 $(printf '%s\n' "$red" | head -1)）⇒ 面把无谓变动放大成红（坑 714 的反面）"; BADTAG="$BADTAG $tag"; return 1; }
  else
    [ "$n" -ge 1 ] || { say "$tag: NEEDS-LOOK 红集合为空 ⇒ 这条缺陷形状没被面钉住（面没牙）"; BADTAG="$BADTAG $tag"; return 1; }
  fi
  for m in "${mustarr[@]}"; do
    grep -qxF "$m" "$O/teeth199a.$tag.red" || { say "$tag: NEEDS-LOOK 必红判据没红 -> $m"; BADTAG="$BADTAG $tag"; return 1; }
  done
  for nn in $never; do
    grep -qxF "$nn" "$O/teeth199a.$tag.red" && { say "$tag: NEEDS-LOOK 不许塌的位塌了 -> $nn"; BADTAG="$BADTAG $tag"; return 1; }
  done
  say "$tag: 面臂合格 $desc 红 $n 条（必红 ${#mustarr[@]} 条全中、不许塌 $(printf '%s\n' $never | grep -c .) 条未塌、$(echo "$summ" | grep -oE 'fail=[0-9]+')）"
  FACE="$FACE $tag=$n"
  return 0
}

shape_arm() {                      # 尺臂：还原 → 副本注入 → vshape199 → 对撞 BAD 名单
  local tag=$1 desc=$2 mustred=$3 never=$4 zerored=$5
  local d="$O/teeth199a.$tag.tree"
  local red n m nn printed failprinted
  if [ "$zerored" != 1 ]; then
    [ -n "$mustred" ] || die "$tag: 尺臂必红名单为空 ⇒ 本臂没有主张可钉（诱饵臂才允许空）"
  fi
  inject_shape "$d" "$tag" || { BADTAG="$BADTAG $tag"; return 1; }
  # 搬移形臂的**落点自证**（坑 720）：坏注入的 diff 也非空（只多一行注释）却恒绿，所以"搬成了"必须
  #   由现取两个锚的行号比大小来证，而不是由 diff 非空来证。自证不过即 INJECT-FAIL，不许记零红。
  if [ "$tag" = "S3_verify_before_guard" ]; then
    local gl vl
    read -r gl vl < <(python3 - "$d/src/transport/ssh/transport.cj" <<'PY'
import re, sys
ls = open(sys.argv[1], encoding="utf-8").read().splitlines()
g = [i + 1 for i, x in enumerate(ls) if re.search(r'if\s*\(\s*rc\.overflowed\s*\(\s*\)\s*\)', x)]
v = [i + 1 for i, x in enumerate(ls) if re.search(r'\bVerifyHostKey\s*\(hostKey', x)]
print((g[0] if len(g) == 1 else -1), (v[0] if len(v) == 1 else -1))
PY
)
    [ "$gl" -gt 0 ] && [ "$vl" -gt 0 ] && [ "$gl" -gt "$vl" ] \
      || { say "$tag: INJECT-FAIL 落点自证不过（guard=$gl verify=$vl；各须恰 1 处且 guard 在后）⇒ 没搬成，不许记零红（坑 720）"; BADTAG="$BADTAG $tag"; return 1; }
    say "$tag: 落点自证 guard=$gl > verify=$vl ⇒ 判定确已搬到验签之后（尺=对副本现取行号）"
  fi
  local sh lines
  sh=$(sha12 "$d/src/transport/ssh/transport.cj")
  lines=$(wc -l < "$d/src/transport/ssh/transport.cj")
  # 起点闸跟着改动件走：否则尺子在 FATAL 处退出，"主张"一条都没跑（假绿，坑 638 家族）
  EXPECT_TRANSPORT_SHA="$sh" EXPECT_LINES="$lines" python3 "$G/vshape199.py" "$d" > "$O/teeth199a.$tag.vshape" 2>&1
  local rc=$?
  if [ "$zerored" = 1 ]; then
    [ "$rc" = 0 ] || { say "$tag: NEEDS-LOOK 尺诱饵臂（只加注释）竟判红 ⇒ 尺把无谓变动放大成红（坑 647 的土办法口径形）"; BADTAG="$BADTAG $tag"; return 1; }
  else
    [ "$rc" = 0 ] && { say "$tag: NEEDS-LOOK 注入后源形尺仍全绿 ⇒ 该形状没被尺钉住（尺没牙）"; BADTAG="$BADTAG $tag"; return 1; }
  fi
  red=$(grep -oE '^\[BAD\] vshape199\.[a-z0-9-]+' "$O/teeth199a.$tag.vshape" | sed 's/^\[BAD\] //' | sort)
  n=$(printf '%s\n' "$red" | grep -c .)
  printf '%s\n' "$red" > "$O/teeth199a.$tag.red"
  for m in $mustred; do
    grep -qxF "vshape199.$m" "$O/teeth199a.$tag.red" || { say "$tag: NEEDS-LOOK 必红判据没红 -> vshape199.$m"; BADTAG="$BADTAG $tag"; return 1; }
  done
  for nn in $never; do
    grep -qxF "vshape199.$nn" "$O/teeth199a.$tag.red" && { say "$tag: NEEDS-LOOK 不许塌的位塌了 -> $nn"; BADTAG="$BADTAG $tag"; return 1; }
  done
  printed=$(grep -oE '^条数 [0-9]+ 通过 [0-9]+ 失败 [0-9]+' "$O/teeth199a.$tag.vshape")
  failprinted=$(printf '%s' "$printed" | grep -oE '失败 [0-9]+' | grep -oE '[0-9]+')
  [ "$failprinted" = "$n" ] \
    || { say "$tag: FATAL 尺子自印失败数与 .red 实计不一致：[$printed] vs $n（坑 648②）"; BADTAG="$BADTAG $tag"; return 1; }
  [ "$(printf '%s' "$printed" | grep -oE '^条数 [0-9]+' | grep -oE '[0-9]+')" = "$NV" ] \
    || { say "$tag: FATAL 尺子条数在腿内漂了：起点 $NV 而本臂 $(printf '%s' "$printed" | grep -oE '^条数 [0-9]+' | grep -oE '[0-9]+')（坑 651）"; BADTAG="$BADTAG $tag"; return 1; }
  say "$tag: 尺臂$([ "$zerored" = 1 ] && echo 诱饵 || echo 合格) $desc 红 $n 条（$printed，副本 sha12=$sh 行数=$lines）"
  SHAPE="$SHAPE $tag=$n"
  return 0
}

# ---- §5 臂表（必红名单逐条来自扫测实测红集合，坑 685；未填即拒跑）----
#   出处：面臂与 S1/S2/S4/S5 取 out/sweep199.<臂>.red；**S3 取 out/sweep199b.S3_verify_before_guard.red**
#   （坑 720：sweep199 的 S3 注入器没把判定搬成 ⇒ 它的零红痕不是证据，已归档为 .red.b196nop）。
#   NEVER_* 一律取同一次测量里**未红**的判据，作用是钉"红因是这个形状本身"而不是"整张面被改崩"（坑 657）。
# 面臂（$WANT 条，名单用**全名**）
MUST_E_decoy=''
NEVER_E_decoy=''
MUST_R1_unguarded_read='c199/bound.sticky_after_over c199/bound.u32.short c199/bound.u8.empty c199/edge.neg_len_from_u32_fail c199/rand.no_throw_240ops'
NEVER_R1_unguarded_read='c199/prem.u8_seq c199/bound.str.len_over c199/kexinit.full_not_killed c199/dual.msgs13_same_shape'
MUST_R2_overflowed_lie='c199/bound.sticky_after_over c199/bound.str.len_huge c199/bound.str.len_over c199/bound.u32.short c199/bound.u8.empty c199/dual.msgs13_same_shape c199/dual.verifyhostkey_rejects c199/edge.neg_len_from_u32_fail c199/edge.off_by_one_is_over c199/huge.same_branch_as_trunc c199/strtext.trunc_empty'
NEVER_R2_overflowed_lie='c199/prem.u8_seq c199/prem.u32_be_max c199/rand.no_throw_240ops c199/kexinit.full_not_killed'
MUST_R3_overfix_ge='c199/bound.sticky_after_over c199/bound.str.len_huge c199/edge.exhausted_not_over c199/edge.zero_len_then_byte c199/huge.same_branch_as_trunc c199/kexinit.full_not_killed c199/prem.str_wire c199/prem.u32_be_max'
NEVER_R3_overfix_ge='c199/bound.u8.empty c199/bound.u32.short c199/rand.no_throw_240ops c199/dual.msgs13_same_shape'
MUST_R4_advance_on_fail='c199/bound.sticky_after_over c199/bound.str.len_over c199/bound.u32.short c199/edge.neg_len_from_u32_fail c199/edge.off_by_one_is_over c199/huge.same_branch_as_trunc'
NEVER_R4_advance_on_fail='c199/bound.u8.empty c199/prem.u8_seq c199/kexinit.full_not_killed c199/rand.overflow_monotone'
# 尺臂（$NV 条，名单用**去 vshape199. 前缀**的名——shape_arm 自己拼前缀）
MUST_S6_shape_decoy=''
NEVER_S6_shape_decoy=''
MUST_S1_alloc_first='alloc-after-bound'
NEVER_S1_alloc_first='want-lower-bound want-no-advance cursor-class-public'
MUST_S2_drop_recvloop_guard='recvloop-guard-present'
NEVER_S2_drop_recvloop_guard='recvloop-exists failsession-shape kexreply-guard-before-verify'
MUST_S3_verify_before_guard='kexreply-guard-before-verify'
NEVER_S3_verify_before_guard='recvloop-guard-present kexinit-guard-after-reads want-no-advance'
MUST_S4_over_reset='sticky-no-reset'
NEVER_S4_over_reset='want-sets-sticky cursor-no-throw u8-guarded'
MUST_S5_cursor_lock='cursor-lockfree'
NEVER_S5_cursor_lock='want-exists cursor-no-throw ruler-premise'

ARMS=(E_decoy R1_unguarded_read R2_overflowed_lie R3_overfix_ge R4_advance_on_fail S6_shape_decoy S1_alloc_first S2_drop_recvloop_guard S3_verify_before_guard S4_over_reset S5_cursor_lock)
N=${#ARMS[@]}
NF=0; NS=0
for a in "${ARMS[@]}"; do
  case "$a" in S*) NS=$((NS + 1));; *) NF=$((NF + 1));; esac
done
[ "$N" = 11 ] || die "臂账不符：ARMS 实测 $N（面臂 $NF / 尺臂 $NS）而声明 11 ⇒ 有人删/加了臂却没同步本件（坑 638/#179）"
[ "$((NF + NS))" = "$N" ] || die "臂分组不守恒：$NF + $NS != $N"
SWEEP_ARMS=$(grep -oE '^臂账现取：面臂 [0-9]+ 条（[^）]*）/ 尺臂 [0-9]+ 条（[^）]*）' "$SWEEP_LOG" | tail -1)
[ -n "$SWEEP_ARMS" ] || die "扫测日志里没有臂账行 ⇒ 两件的臂表无从对撞（坑 684）"
SA_NF=$(printf '%s\n' "$SWEEP_ARMS" | grep -oE '面臂 [0-9]+' | grep -oE '[0-9]+')
SA_NS=$(printf '%s\n' "$SWEEP_ARMS" | grep -oE '尺臂 [0-9]+' | grep -oE '[0-9]+')
[ "$SA_NF" = "$NF" ] && [ "$SA_NS" = "$NS" ] \
  || die "本件臂表与扫测臂账不等：teeth 面臂 $NF/尺臂 $NS vs sweep 面臂 $SA_NF/尺臂 $SA_NS ⇒ 扫测没覆盖本腿的臂（红集合没有出处，坑 685）"
# 出处闸（双向对撞）：名单里每条都必须在扫测痕里实测红，且扫测痕里每条红都必须进了名单——
#   只查单向会漏"抄漏一条"（名单少了 ⇒ 那一格的缺陷形状不再被要求红，判定行仍绿，坑 685/648②）。
#   S3 的出处**只能是重扫件** sweep199b（坑 720）；sweep199 的 S3 痕是"注入没搬成"留下的零红痕，
#   拿它当出处等于把"没测到"记成"测过"。
RESCAN_LOG="$O/sweep199b.log"
RESCAN_RED="$O/sweep199b.S3_verify_before_guard.red"
grep -q '^SWEEP199B: DONE' "$RESCAN_LOG" 2>/dev/null \
  || die "重扫腿未善终（$(basename "$RESCAN_LOG") 缺 ^SWEEP199B: DONE）⇒ S3 名单无出处，先跑 sweep199b.sh（坑 720）"
[ -s "$RESCAN_RED" ] || die "S3 重扫痕里红 0 条（$(basename "$RESCAN_RED") 实测 $(grep -c . "$RESCAN_RED")）⇒ 尺子仍无牙，不许入名单（坑 489）"
# 臂⇄名单静态对撞（坑 721）：每个臂名都必须有 MUST_/NEVER_ 两个定义。缺一条就**当场点名**而不是等
#   `eval "v=\$MUST_$a"` 跑到那一格才 unbound——那一格排在两工程重建与注入之后，炸一次白丢几十分钟。
MISSVAR=""
for a in "${ARMS[@]}"; do
  for pfx in MUST NEVER; do
    grep -qE "^${pfx}_${a}=" "$0" || MISSVAR="$MISSVAR ${pfx}_${a}"
  done
done
[ -z "$MISSVAR" ] || die "名单变量缺失：$MISSVAR（尺=对本件行首锚 ^MUST_/^NEVER_ 现取）⇒ 键形与臂名不同源，跑到那格才 unbound（坑 721）"
NLST=$(grep -cE '^(MUST|NEVER)_[A-Za-z0-9_]+=' "$0")
[ "$NLST" = "$((2 * N))" ] \
  || die "名单变量实计 $NLST 个 ≠ 臂数 $N × 2 ⇒ 有定义没臂或有臂没定义（尺=行首锚 grep -c，坑 638）"
say "臂⇄名单静态对撞：臂 $N 件 × 2 表 = $((2 * N)) 个定义（现取 $NLST 个）、缺失 0（尺=对本件行首锚 grep）"
# 出处闸的臂表由 ARMS 现取生成（除两条诱饵），不再手抄九条名（坑 692/711 的"三侧同源"同一族）
SRC_ARMS=()
for a in "${ARMS[@]}"; do
  case "$a" in E_decoy|S6_shape_decoy) continue ;; esac
  SRC_ARMS+=("$a")
done
NSRC_ARM=${#SRC_ARMS[@]}
[ "$NSRC_ARM" = "$((N - 2))" ] \
  || die "出处闸臂数现取 $NSRC_ARM ≠ 臂数 $N − 2 条诱饵 ⇒ 诱饵臂名变了，闸会漏掉真臂（坑 638）"
for a in "${SRC_ARMS[@]}"; do
  eval "v=\$MUST_$a"
  case "$v" in *TBD*) die "臂 $a 的必红名单还是 TBD ⇒ 先读扫测痕拿实测红集合，别拿推演值入判据（坑 685）";; esac
  src="$O/sweep199.$a.red"
  [ "$a" = "S3_verify_before_guard" ] && src="$RESCAN_RED"
  [ -f "$src" ] || die "臂 $a 缺扫测痕 ${src#$O/} ⇒ 名单无出处（坑 536/685）"
  pre=""
  case "$a" in S*) pre="vshape199.";; esac
  nsrc=$(grep -c . "$src")
  ndst=$(printf '%s\n' $v | grep -c .)
  [ "$nsrc" = "$ndst" ] \
    || die "臂 $a 名单 $ndst 条而扫测痕 ${src#$O/} 实测 $nsrc 条 ⇒ 漏抄或多写（坑 648②）"
  while read -r m; do
    [ -n "$m" ] || continue
    key="${m#$pre}"
    printf '%s\n' $v | grep -qxF "$key" \
      || die "臂 $a 的扫测痕里有红 [$m]（去前缀 [$key]）却没进名单 ⇒ 下一批它塌了也不红（坑 685）"
  done < "$src"
  # 反方向：名单里每条都必须在痕里实测红（条数相等 + 本向命中 ⇒ 两侧同集合；只查单向会漏"抄漏"）
  while read -r n; do
    [ -n "$n" ] || continue
    grep -qxF "$pre$n" "$src" \
      || die "臂 $a 名单里的 [$pre$n] 在扫测痕 ${src#$O/} 里没红 ⇒ 名单掺了推演值（坑 685/648②）"
  done < <(printf '%s\n' $v)
  nw=$(printf '%s\n' $v | grep -c .)
  nu=$(printf '%s\n' $v | LC_ALL=C sort -u | grep -c .)
  [ "$nw" = "$nu" ] || die "臂 $a 名单有重名（命中 $nw 条 / 去重 $nu 条）⇒ 集合等值会被抵消（坑 662 同族）"
done

# ---- §6 跑臂 ----
face_arm E_decoy "注释诱饵（游标语义一字未动）" "$MUST_E_decoy" "$NEVER_E_decoy" 1
face_arm R1_unguarded_read "删 u8/u32 判界（改前形状：越界变成抛）" "$MUST_R1_unguarded_read" "$NEVER_R1_unguarded_read" 0
face_arm R2_overflowed_lie "overflowed() 恒报未越界（粘滞位撒谎）" "$MUST_R2_overflowed_lie" "$NEVER_R2_overflowed_lie" 0
face_arm R3_overfix_ge "上界改 >=（off-by-one 型过修：满包被误杀）" "$MUST_R3_overfix_ge" "$NEVER_R3_overfix_ge" 0
face_arm R4_advance_on_fail "越界分支推进 off（失败即吞剩余）" "$MUST_R4_advance_on_fail" "$NEVER_R4_advance_on_fail" 0
shape_arm S6_shape_decoy "注释诱饵（尺侧，只加注释）" "$MUST_S6_shape_decoy" "$NEVER_S6_shape_decoy" 1
shape_arm S1_alloc_first "先分配后判界（服务端替攻击者分配）" "$MUST_S1_alloc_first" "$NEVER_S1_alloc_first" 0
shape_arm S2_drop_recvloop_guard "删 recvLoop 链尾判定（会话不摘）" "$MUST_S2_drop_recvloop_guard" "$NEVER_S2_drop_recvloop_guard" 0
shape_arm S3_verify_before_guard "KEX_REPLY 判定搬到验签之后" "$MUST_S3_verify_before_guard" "$NEVER_S3_verify_before_guard" 0
shape_arm S4_over_reset "成功读取清粘滞（越界被后一次读洗白）" "$MUST_S4_over_reset" "$NEVER_S4_over_reset" 0
shape_arm S5_cursor_lock "游标自带锁（喂 lockdial）" "$MUST_S5_cursor_lock" "$NEVER_S5_cursor_lock" 0

# ---- §7 红集合互异（非空集两两互撞；诱饵臂的空集按设计互撞，故只断言非空侧）----
RD=""; NU=0; TOT=0; NZ=0
for tag in "${ARMS[@]}"; do
  [ -f "$O/teeth199a.$tag.red" ] || { say "NEEDS-LOOK $tag 无 .red 落盘"; BADTAG="$BADTAG $tag"; continue; }
  TOT=$((TOT + 1))
  if [ "$(grep -c . < "$O/teeth199a.$tag.red")" = 0 ]; then
    say "  空红集：$tag（诱饵臂才有；非诱饵臂已在各自跑器里判过）"
  else
    NZ=$((NZ + 1)); RD="$RD $(sha12 "$O/teeth199a.$tag.red")"
  fi
done
NU=$(printf '%s\n' $RD | sort -u | grep -c .)
[ "$NU" = "$NZ" ] || die "非空红集合有重复：$NZ 个非空集只配出 $NU 个 sha12 ⇒ 有两条注入没被分开（一条判定供养两臂）"
say "红集合互异 $NU/$NZ（尺=同名 .red 的 sha256-12 去重；臂落盘 $TOT 条、其中空集 $((TOT - NZ)) 条）"

# ---- §8 还原自证 + 复跑 ----
restore_clean
b=$(run "cd $MM && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
v=$(run "cd $VF && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
[ "$b" = 1 ] && [ "$v" = 1 ] || die "还原后重建失败 main=$b verify=$v"
[ "$(sha12 "$T")" = "$SH_T0" ] || die "还原后 transport.cj sha12 漂了：$(sha12 "$T") vs $SH_T0"
[ "$(sha12 "$F")" = "$SH_F0" ] || die "面文件被本腿动过：$(sha12 "$F") vs $SH_F0（本腿只该改 src，面是只读对照）"
grep -q 'TEETH199A' "$T" && die "还原后 transport.cj 仍留注入痕（坑 536/619）"
out=$(run "cd $VF && VERIFY_ONLY=199A timeout 300 ./target/release/bin/main 2>&1" | sed 's/\x1b\[[0-9;]*m//g')
summ=$(echo "$out" | grep -E '^pass=' | tail -1)
[ "$summ" = "pass=$WANT fail=0" ] || die "还原后复跑非全绿：[$summ]"
echo "$out" | grep -c 'An exception has occurred' > "$O/teeth199a.restore.exc"
EXC=$(cat "$O/teeth199a.restore.exc")
[ -n "$EXC" ] || die "异常行计数读不到（零字节尺输出，坑 536）"
python3 "$G/vshape199.py" "$MM" > "$O/teeth199a.shape.restore" 2>&1 || die "还原后源形尺不绿"
NP=$(grep -oE '^条数 [0-9]+' "$O/teeth199a.shape.restore" | grep -oE '[0-9]+')
[ "$NP" = "$NV" ] || die "源形尺条数在腿内漂了：起点 $NV 而还原后 $NP（坑 651）"
say "[RESTORE] 还原复跑 面 $summ / 尺 $NP 条全绿｜异常行 $EXC 条（尺=对还原后 stdout 现数）｜两件 sha12 撞起点 $SH_T0/$SH_F0"

# ---- §9 判定行（先冻结再逐段反抽，坑 662/668）----
[ -z "$BADTAG" ] || die "有臂不合格：$BADTAG"
JLINE="TEETH199A: OK 臂数 $N（面臂 $NF 条红串${FACE} / 尺臂 $NS 条红串${SHAPE}）｜恒等式面 pass+fail==$WANT 尺条数==$NV｜面盲区自证 $BLIND｜红集合互异 $NU/$NZ（落盘 $TOT 条含空集 $((TOT - NZ)) 条）｜还原两件 sha12 $SH_T0/$SH_F0 撞起点｜异常行 $EXC"
say "$JLINE"
printf '%s\n' "$JLINE" | grep -qE "^TEETH199A: OK 臂数 [0-9]+（面臂 [0-9]+ 条红串( [A-Za-z0-9_]+=[0-9]+)+ / 尺臂 [0-9]+ 条红串( [A-Za-z0-9_]+=[0-9]+)+）｜恒等式面 pass\+fail==[0-9]+ 尺条数==[0-9]+｜面盲区自证 handshake=0 recvLoop=0 failSession=0 VerifyHostKey=[0-9]+｜红集合互异 [0-9]+/[0-9]+（落盘 [0-9]+ 条含空集 [0-9]+ 条）｜还原两件 sha12 [0-9a-f]{12}/[0-9a-f]{12} 撞起点｜异常行 [0-9]+$" \
  || die "判定行反抽自证失败（模板没匹配上自己的输出，坑 662）"
[ "$(printf '%s\n' "$JLINE" | grep -c '^TEETH199A')" = 1 ] || die "判定行被灌成多行（坑 648②）"
grep -q '^TEETH199A: OK' "$LOG" || die "判定行没落盘（坑 561/580）"
exit 0
