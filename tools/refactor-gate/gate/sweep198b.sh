#!/bin/bash
# sweep198b：向量补牙（坑 701）之后**只重扫五条行为面臂**，取实测红集合喂 teeth198a 的必红/不许塌名单。
#
# 为什么不复用 sweep198.log：面从 44 条扩到 45 条、且 sigblob.*/blob.* 的宿主 blob 从 ecdsa-p521
# 换成合法 ed25519 入参 ⇒ 旧日志的红集合是被"后备门"遮过的测量，作废（坑 489：绿必须带牙，
# 这里同理——名单必须来自有牙的那次测量）。源形尺五臂只吃 transport.cj 的副本，本轮 src 未动，
# 结论仍有效，故本腿不重跑（省五轮重建）。
#
# 纪律同 sweep198：坑 435/563 改产品树前必须无 cjpm 在飞；坑 529/693 构建与跑测一律 zen 经 runuser；
#   坑 528 还原件已存在即 FATAL；坑 684 每臂先验 RESULT 行存在；坑 700 基数尺与面构造同源。
set -u
export LC_ALL=C
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }
G=${G:-/home/zen/cjtmp/gate}
O=$G/out
# 落点越界闸（坑 656）：本腿产物全由 $O 派生（LOG/: >/BK/W=），只 cd 到沙箱不等于落点在沙箱
EXPECT=${SWEEP198B_EXPECT:-/home/zen/cjtmp}
case "$O" in
  "$EXPECT"/*) : ;;
  *) echo "FATAL 落点越界（坑 656）O=$O 不在前缀 $EXPECT 内 ⇒ 产物会盖到收盘现盘；沙箱跑请同行前缀赋值 G=/tmp/…" >&2; exit 1 ;;
esac
MM=${MM:-/home/zen/MiaoMeng/miaomeng}
VF=${VF:-/home/zen/MiaoMeng/verify}
K=$MM/src/transport/ssh/key.cj
F=$VF/src/t_hostkey198.cj
BK=$O/key.cj.pre198bsweep
LOG=$O/sweep198b.log

say(){ echo "$@" | tee -a "$LOG"; }
die(){ say "FATAL $*"; exit 1; }

# 基数尺：面由 gen198face.py 从 vec198.json 编出，向量行是表驱动（动态名）⇒ 字面 check( 只有 6 处，
# 拿 grep 'check("hk198/' 当基数会得 6（坑 700 的原始事故）。同源尺 = HkVec 行数 + 前提 3 + 表自洽 2。
[ -f "$F" ] || die "面不在盘：$F"
N_ROWS=$(grep -c '^    HkVec(' "$F")
[ "$N_ROWS" -ge 1 ] || die "HkVec 行数现取为 $N_ROWS ⇒ 面形制变了，基数尺要重问"
WANT=$((N_ROWS + 5))

[ -e "$BK" ] && die "还原件已存在：$BK（上次扫测没还原净，先手工核对再跑）"
pgrep -x cjpm >/dev/null && die "有 cjpm 在飞，不许改产品树做扫测（坑 435）"
cp -p "$K" "$BK"
: > "$LOG"
say "起点：key.cj sha12=$(sha256sum "$K" | cut -c1-12) 面 sha12=$(sha256sum "$F" | cut -c1-12)"
say "基数尺 WANT=$WANT = HkVec 行 $N_ROWS + 前提 3 + 表自洽 2（尺=对 $F 的 grep -c '^    HkVec('，非写死）"

restore(){ cp -p "$BK" "$K"; chown zen:zen "$K"; }

patch_k() {
  MODE=$1 python3 - "$K" <<'PY'
import os, sys
mode = os.environ["MODE"]
k = sys.argv[1]
MARK = "SWEEP198B " + mode

def rep(s, old, new, n=1):
    if s.count(old) != n:
        print("FATAL %s 锚点计数 %d != %d（锚前 40 字=%r）" % (mode, s.count(old), n, old[:40]))
        sys.exit(2)
    return s.replace(old, new)

s = open(k).read()
if mode == "A_bytes32":
    s = rep(s, "        let pubOpt = hc.str()\n",
            "        let pubOpt = hc.bytes(32) // " + MARK + " 缺陷复刻\n")
elif mode == "B_oid":
    s = rep(s, "let oidSecp384r1: Array<Byte> = [0x2b, 0x81, 0x04, 0x00, 0x22]",
            "let oidSecp384r1: Array<Byte> = [0x2b, 0x84, 0x04, 0x00, 0x22] // " + MARK)
    s = rep(s, "let oidSecp521r1: Array<Byte> = [0x2b, 0x81, 0x04, 0x00, 0x23]",
            "let oidSecp521r1: Array<Byte> = [0x2b, 0x84, 0x04, 0x00, 0x23] // " + MARK)
elif mode == "C1_sigtrail":
    s = rep(s, '    if (sc.off != sigBlob.size) { return Some(Exception("ssh: signature blob has trailing data")) }\n', "")
elif mode == "C2_hktrail":
    s = rep(s, "if (pubOpt.isNone() || hc.off != hostKey.size) {", "if (pubOpt.isNone()) { // " + MARK + " ed")
    s = rep(s, "if (eOpt.isNone() || nOpt.isNone() || hc.off != hostKey.size) {",
            "if (eOpt.isNone() || nOpt.isNone()) { // " + MARK + " rsa")
    s = rep(s, "if (idOpt.isNone() || pointOpt.isNone() || hc.off != hostKey.size) {",
            "if (idOpt.isNone() || pointOpt.isNone()) { // " + MARK + " ec")
elif mode == "E_decoy":
    s = rep(s, "public func VerifyHostKey(hostKey: Array<Byte>, sigBlob: Array<Byte>,\n",
            "// " + MARK + " 只加一行注释，判定逻辑一字不动。\n"
            "public func VerifyHostKey(hostKey: Array<Byte>, sigBlob: Array<Byte>,\n")
else:
    print("FATAL 未知 mode=%s" % mode); sys.exit(2)
open(k, "w").write(s)
print("inject %s ok" % mode)
PY
  local irc=$?
  chown zen:zen "$K"
  return $irc
}

face_arm() {
  local tag=$1
  restore
  patch_k "$tag" || { say "$tag: INJECT-FAIL"; return 1; }
  local b v out summ red n
  b=$(run "cd $MM && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
  v=$(run "cd $VF && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
  [ "$b" = 1 ] && [ "$v" = 1 ] || { say "$tag: BUILD-FAIL main=$b verify=$v"; return 1; }
  out=$(run "cd $VF && VERIFY_ONLY=198A timeout 300 ./target/release/bin/main 2>&1" | sed 's/\x1b\[[0-9;]*m//g')
  echo "$out" | grep -qE '^RESULT' || { say "$tag: FATAL 无判定行（坑 684，红集合作废）"; return 1; }
  summ=$(echo "$out" | grep -E '^pass=' | tail -1)
  red=$(echo "$out" | grep -E '^FAIL' | sed -E 's/^FAIL[[:space:]]*:?[[:space:]]*//' | sort)
  n=$(printf '%s\n' "$red" | grep -c .)
  printf '%s\n' "$red" > "$O/sweep198b.$tag.red"
  say "$tag: $summ 红计 $n 行（尺=同名 .red 的 grep -c .；WANT=$WANT）"
  printf '%s\n' "$red" | sed 's/^/    红: /' | tee -a "$LOG"
}

for a in E_decoy A_bytes32 B_oid C1_sigtrail C2_hktrail; do face_arm "$a"; done
restore
say "[RESTORE] key.cj 还原后 sha12=$(sha256sum "$K" | cut -c1-12)（须等于起点）"
say "SWEEP198B: DONE 行为面臂 $(printf '%s\n' E_decoy A_bytes32 B_oid C1_sigtrail C2_hktrail | grep -c .) 条｜WANT=$WANT"
