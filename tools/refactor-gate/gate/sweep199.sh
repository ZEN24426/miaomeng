#!/bin/bash
# sweep199：批 196（挂账 #218）反证扫测——**只测不判**，取每条臂的实测红集合，喂 teeth199a.sh 的
#   必红/不许塌名单（坑 685：名单必须是测出来的，推演值入判据 = 给自己造白名单）。
#
# 两把尺、两类臂（与 teeth198a 同形制）：
#   行为面臂：改 transport.cj 的 Cursor ⇒ 必须重建两工程再跑 199A（21 条），红集合 = 判定 FAIL 行；
#   源形尺臂：改 transport.cj 的**副本** ⇒ 不重建，秒级，红集合 = vshape199 的 [BAD] 行。
#
# 探针臂 R5_lower_bound 说明：want() 去掉 n<0 后，str() 会走到 Array<Byte>(-1)。本机内存 14G/可用 6G，
#   负长度多半直接触发不可捕获的运行时中止 ⇒ 这一臂**只记录落点**（红/中止/构建失败三态都印出来），
#   不进 teeth199a 的判定表。下限主张由 vshape199.want-lower-bound 静态钉（面 199A 的
#   c199/edge.neg_len_from_u32_fail 另钉"这条路径确实从公开入口可达"）。
#
# 纪律：坑 435/563 改产品树前必须无 cjpm 在飞；坑 529/693 构建与跑测一律 zen 经 runuser、写完立刻 chown；
#   坑 528 还原件已存在即 FATAL；坑 656 落点越界闸先于任何副作用；坑 684 每臂先验 RESULT 行存在；
#   坑 648① 臂数与基数一律现取；坑 700 基数尺与面构造同源（本面是字面 check，尺=grep -c 'check("c199/'）；
#   坑 619 源码不留字面反引号。
set -u
export LC_ALL=C
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }
sha12(){ sha256sum "$1" | cut -c1-12; }

G=${G:-/home/zen/cjtmp/gate}
O=$G/out
EXPECT=${SWEEP199_EXPECT:-/home/zen/cjtmp}
# ---- 落点越界闸（坑 656）：必须早于 mkdir/:>/cp 等任何副作用 ----
case "$O" in
  "$EXPECT"/*) : ;;
  *) echo "FATAL 落点越界（坑 656）O=$O 不在前缀 $EXPECT 内 ⇒ 产物会盖到收盘现盘；沙箱跑请同行前缀赋值 G=/tmp/…" >&2; exit 1 ;;
esac
MM=${MM:-/home/zen/MiaoMeng/miaomeng}
VF=${VF:-/home/zen/MiaoMeng/verify}
T=$MM/src/transport/ssh/transport.cj
F=$VF/src/t_cursor199.cj
BK=$O/transport.cj.pre199sweep
LOG=$O/sweep199.log

say(){ printf '%s\n' "$*" | tee -a "$LOG"; }
mkdir -p "$O"; : > "$LOG"
die(){ say "FATAL $*"; exit 1; }

[ -f "$T" ] || die "被测件不在盘：$T"
[ -f "$F" ] || die "面不在盘：$F"
[ -f "$G/vshape199.py" ] || die "源形尺不在盘：$G/vshape199.py"
[ -e "$BK" ] && die "还原件已存在：$BK（上次扫测没还原净，先核对 sha 再手工处置，坑 528）"
pgrep -x cjpm >/dev/null && die "有 cjpm 在飞，不许改产品树做扫测（坑 435）"
say "[落点自证] LOG=$LOG  O=$O  尺=sweep199"

# 基数尺（现取，坑 648①/700）：本面判据名是字面串 ⇒ 可以直接 grep
WANT=$(grep -c 'check("c199/' "$F")
[ "$WANT" -ge 1 ] || die "基数尺现取为 $WANT ⇒ 面形制变了，本腿的尺要重问"

SH_T0=$(sha12 "$T"); SH_F0=$(sha12 "$F")
say "起点：transport.cj sha12=$SH_T0 行数=$(wc -l < "$T") / t_cursor199.cj sha12=$SH_F0 行数=$(wc -l < "$F")"
say "基数尺 WANT=$WANT（尺=对 $F 现取 grep -c 'check(\"c199/，非写死）"
cp -p "$T" "$BK"
restore(){ cp -p "$BK" "$T"; chown zen:zen "$T"; }

# 基线自洽：两把尺开局都必须绿，否则后面每臂的"红"都无法归因
b=$(run "cd $MM && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
v=$(run "cd $VF && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
[ "$b" = 1 ] && [ "$v" = 1 ] || die "基线重建失败 main=$b verify=$v"
base=$(run "cd $VF && VERIFY_ONLY=199A timeout 300 ./target/release/bin/main 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -E '^pass=' | tail -1)
[ "$base" = "pass=$WANT fail=0" ] || die "基线面非全绿：[$base] 而基数尺算出 $WANT"
say "基线面：$base OK"
python3 "$G/vshape199.py" "$MM" > "$O/sweep199.baseline.vshape" 2>&1 || die "基线源形尺不绿（见 $O/sweep199.baseline.vshape）"
NV=$(grep -oE '^条数 [0-9]+' "$O/sweep199.baseline.vshape" | grep -oE '[0-9]+')
say "基线源形尺：$NV 条全绿（尺=vshape199 自印计数）"

patch_t() {
  MODE=$1 python3 - "$T" <<'PY'
import os, sys
mode = os.environ["MODE"]
t = sys.argv[1]
MARK = "SWEEP199 " + mode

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
elif mode == "R5_lower_bound":
    s = rep(s, BOUND, "        if (off + n > data.size) { // " + MARK + " 下限被删（探针，见头注）\n            over = true\n            return false\n")
else:
    print("FATAL 未知 mode=%s" % mode); sys.exit(2)
open(t, "w").write(s)
print("inject %s ok（transport.cj）" % mode)
PY
  local irc=$?
  chown zen:zen "$T"
  return $irc
}

FACE_ARMS="E_decoy R1_unguarded_read R2_overflowed_lie R3_overfix_ge R4_advance_on_fail"
SHAPE_ARMS="S6_shape_decoy S1_alloc_first S2_drop_recvloop_guard S3_verify_before_guard S4_over_reset S5_cursor_lock"
PROBE_ARMS="R5_lower_bound"
NF=$(printf '%s\n' $FACE_ARMS | grep -c .)
NS=$(printf '%s\n' $SHAPE_ARMS | grep -c .)
say "臂账现取：面臂 $NF 条（$FACE_ARMS）/ 尺臂 $NS 条（$SHAPE_ARMS）/ 探针 $(printf '%s\n' $PROBE_ARMS | grep -c .) 条"

face_arm() {
  local tag=$1
  restore
  patch_t "$tag" || { say "$tag: INJECT-FAIL"; return 1; }
  local bb vv out summ red n
  bb=$(run "cd $MM && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
  vv=$(run "cd $VF && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
  [ "$bb" = 1 ] && [ "$vv" = 1 ] || { say "$tag: BUILD-FAIL main=$bb verify=$vv"; return 1; }
  out=$(run "cd $VF && VERIFY_ONLY=199A timeout 300 ./target/release/bin/main 2>&1" | sed 's/\x1b\[[0-9;]*m//g')
  printf '%s\n' "$out" > "$O/sweep199.$tag.runlog"
  echo "$out" | grep -qE '^RESULT' || { say "$tag: FATAL 无判定行（坑 684，红集合作废不记零红）"; return 1; }
  summ=$(echo "$out" | grep -E '^pass=' | tail -1)
  red=$(echo "$out" | grep -E '^FAIL' | sed -E 's/^FAIL[[:space:]]*:?[[:space:]]*//' | sort)
  n=$(printf '%s\n' "$red" | grep -c .)
  printf '%s\n' "$red" > "$O/sweep199.$tag.red"
  say "$tag: $summ 红计 $n 行（尺=同名 .red 的 grep -c .；WANT=$WANT）"
  printf '%s\n' "$red" | sed 's/^/    红: /' | tee -a "$LOG"
}

probe_arm() {
  local tag=$1
  restore
  patch_t "$tag" || { say "$tag: INJECT-FAIL（探针）"; return 1; }
  local bb vv out summ
  bb=$(run "cd $MM && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
  vv=$(run "cd $VF && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
  [ "$bb" = 1 ] && [ "$vv" = 1 ] || { say "$tag: BUILD-FAIL main=$bb verify=$vv（探针态）"; return 1; }
  out=$(run "cd $VF && VERIFY_ONLY=199A timeout 180 ./target/release/bin/main 2>&1" | sed 's/\x1b\[[0-9;]*m//g')
  printf '%s\n' "$out" > "$O/sweep199.$tag.runlog"
  summ=$(grep -E '^pass=' <<<"$out" | tail -1)
  say "$tag: 探针落点判定行=[${summ:-无}] RESULT=$(grep -cE '^RESULT' <<<"$out") 异常行=$(grep -c 'An exception has occurred' <<<"$out") 红计=$(grep -cE '^FAIL' <<<"$out")"
}

shape_arm() {
  local tag=$1
  local d="$O/sweep199.$tag.tree"
  restore
  rm -rf "$d"; mkdir -p "$d/src/transport/ssh"
  cp -p "$BK" "$d/src/transport/ssh/transport.cj"
  MODE=$tag python3 - "$d/src/transport/ssh/transport.cj" <<'PY'
import os, sys
mode = os.environ["MODE"]
t = sys.argv[1]
MARK = "SWEEP199 " + mode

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
    s = rep(s, KEXG, "")
    s = rep(s, "        let verifyErr = VerifyHostKey(hostKey, sigBlob, h)\n",
            KEXG + "        let verifyErr = VerifyHostKey(hostKey, sigBlob, h) // " + MARK + " 判定搬到验签之后\n")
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
  [ $irc = 0 ] || { say "$tag: INJECT-FAIL（尺臂）"; return 1; }
  local sh lines rc
  sh=$(sha12 "$d/src/transport/ssh/transport.cj")
  lines=$(wc -l < "$d/src/transport/ssh/transport.cj")
  EXPECT_TRANSPORT_SHA="$sh" EXPECT_LINES="$lines" python3 "$G/vshape199.py" "$d" > "$O/sweep199.$tag.vshape" 2>&1
  rc=$?
  local red n
  red=$(grep -oE '^\[BAD\] vshape199\.[a-z0-9-]+' "$O/sweep199.$tag.vshape" | sed 's/^\[BAD\] //' | sort)
  n=$(printf '%s\n' "$red" | grep -c .)
  printf '%s\n' "$red" > "$O/sweep199.$tag.red"
  say "$tag: 尺臂 rc=$rc 红 $n 条（尺=同名 .red 的 grep -c .；起点 $NV 条，副本 sha12=$sh 行数=$lines）"
  printf '%s\n' "$red" | sed 's/^/    红: /' | tee -a "$LOG"
}

for a in $FACE_ARMS; do face_arm "$a"; done
for a in $SHAPE_ARMS; do shape_arm "$a"; done
for a in $PROBE_ARMS; do probe_arm "$a"; done

restore
[ "$(sha12 "$T")" = "$SH_T0" ] || die "还原后 transport.cj sha12 漂了：$(sha12 "$T") vs $SH_T0"
grep -q 'SWEEP199' "$T" && die "还原后仍留注入痕（坑 536/619）"
[ "$(sha12 "$F")" = "$SH_F0" ] || die "面文件被本腿动过：$(sha12 "$F") vs $SH_F0"
b=$(run "cd $MM && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
v=$(run "cd $VF && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
[ "$b" = 1 ] && [ "$v" = 1 ] || die "还原后重建失败 main=$b verify=$v"
summ=$(run "cd $VF && VERIFY_ONLY=199A timeout 300 ./target/release/bin/main 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -E '^pass=' | tail -1)
[ "$summ" = "pass=$WANT fail=0" ] || die "还原后复跑非全绿：[$summ]"
python3 "$G/vshape199.py" "$MM" > "$O/sweep199.shape.restore" 2>&1 || die "还原后源形尺不绿"
NP=$(grep -oE '^条数 [0-9]+' "$O/sweep199.shape.restore" | grep -oE '[0-9]+')
[ "$NP" = "$NV" ] || die "源形尺条数在腿内漂了：起点 $NV 而还原后 $NP（坑 651）"
say "[RESTORE] 还原复跑 面 $summ / 尺 $NP 条全绿，transport.cj 与面件 sha12 同起点"
say "SWEEP199: DONE 面臂 $NF 条 / 尺臂 $NS 条 / 探针 $(printf '%s\n' $PROBE_ARMS | grep -c .) 条｜WANT=$WANT 起点尺 $NV 条"
exit 0
