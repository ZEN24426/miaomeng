#!/bin/bash
# sweep198：批 195（挂账 #205 / 面 198A + 尺 vshape198）的**扫测腿**——只为实测每臂的红集合，
# 不做判定。理由与批 194 同（坑 685）：反证臂的"必红名单"必须由扫测得出，推演会把不相干的
# 判据也钉成预期红（T1 第一轮就因此被自己的"必红判据没红"闸抓住）。
#
# 两组臂：
#   行为面组（要重建，改 key.cj）：A_bytes32 / B_oid / C1_sigtrail / C2_hktrail / E_decoy
#   源形尺组（不重建，改 transport.cj 的副本）：D_gate / F_arg / G_drop / H_after_sessid
#
# 纪律：坑 435/563 改产品树前必须无套跑/入树在飞；坑 529 构建与跑测一律 zen 经 runuser；
#   坑 693 root 写完立刻 chown zen:zen；坑 528 还原件已存在即 ABORT。
set -u
export LC_ALL=C
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }
G=${G:-/home/zen/cjtmp/gate}
O=$G/out
# 落点越界闸（坑 656）：本腿产物全由 $O 派生（LOG/: >/BK/W=），只 cd 到沙箱不等于落点在沙箱
EXPECT=${SWEEP198_EXPECT:-/home/zen/cjtmp}
case "$O" in
  "$EXPECT"/*) : ;;
  *) echo "FATAL 落点越界（坑 656）O=$O 不在前缀 $EXPECT 内 ⇒ 产物会盖到收盘现盘；沙箱跑请同行前缀赋值 G=/tmp/…" >&2; exit 1 ;;
esac
MM=${MM:-/home/zen/MiaoMeng/miaomeng}
VF=${VF:-/home/zen/MiaoMeng/verify}
K=$MM/src/transport/ssh/key.cj
T=$MM/src/transport/ssh/transport.cj
F=$VF/src/t_hostkey198.cj
BK=$O/key.cj.pre198sweep
LOG=$O/sweep198.log
WANT=$(grep -c 'check("hk198/' "$F")

say(){ echo "$@" | tee -a "$LOG"; }
die(){ say "FATAL $*"; exit 1; }

[ -e "$BK" ] && die "还原件已存在：$BK（上次扫测没还原净，先手工核对再跑）"
pgrep -x cjpm >/dev/null && die "有 cjpm 在飞，不许改产品树做扫测（坑 435）"
cp -p "$K" "$BK"
: > "$LOG"
say "起点：key.cj sha12=$(sha256sum "$K" | cut -c1-12) transport.cj sha12=$(sha256sum "$T" | cut -c1-12)"
say "面判据基数 WANT=$WANT（尺=对 $F 的 grep -c 'check(\"hk198/'，非写死）"

restore(){ cp -p "$BK" "$K"; chown zen:zen "$K"; }

# ---- 行为面组：注入 key.cj ----
patch_k() {
  MODE=$1 python3 - "$K" <<'PY'
import os, sys
mode = os.environ["MODE"]
k = sys.argv[1]
MARK = "SWEEP198 " + mode

def rep(s, old, new, n=1):
    if s.count(old) != n:
        print("FATAL %s 锚点计数 %d != %d（锚前 40 字=%r）" % (mode, s.count(old), n, old[:40]))
        sys.exit(2)
    return s.replace(old, new)

s = open(k).read()
if mode == "A_bytes32":
    # 把 ed25519 公钥取法退回本批修掉的缺陷：bytes(32) 读到的是 4 字节长度前缀 + 前 28 字节
    s = rep(s, "        let pubOpt = hc.str()\n",
            "        let pubOpt = hc.bytes(32) // " + MARK + " 缺陷复刻\n")
elif mode == "B_oid":
    # 把 SEC G 两条 OID 的 base-128 退回算错值（132 写成 84 04 而非 81 04）
    s = rep(s, "let oidSecp384r1: Array<Byte> = [0x2b, 0x81, 0x04, 0x00, 0x22]",
            "let oidSecp384r1: Array<Byte> = [0x2b, 0x84, 0x04, 0x00, 0x22] // " + MARK)
    s = rep(s, "let oidSecp521r1: Array<Byte> = [0x2b, 0x81, 0x04, 0x00, 0x23]",
            "let oidSecp521r1: Array<Byte> = [0x2b, 0x84, 0x04, 0x00, 0x23] // " + MARK)
elif mode == "C1_sigtrail":
    # 删掉"签名 blob 尾部残料必须拒"那条闸
    s = rep(s, '    if (sc.off != sigBlob.size) { return Some(Exception("ssh: signature blob has trailing data")) }\n', "")
elif mode == "C2_hktrail":
    # 删掉 host key 的三处 off != size 闸（ed25519 / rsa / ecdsa 各一条）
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
  printf '%s\n' "$red" > "$O/sweep198.$tag.red"
  say "$tag: $summ 红计 $n 行（尺=同名 .red 的 grep -c .；WANT=$WANT，恒等式由正式腿再核）"
  printf '%s\n' "$red" | sed 's/^/    红: /' | tee -a "$LOG"
}

# ---- 源形尺组：改 transport.cj 的副本，不碰产品树、不重建 ----
shape_arm() {
  local tag=$1
  local W="$O/sweep198.$tag.tree"
  rm -rf "$W"
  mkdir -p "$W/src/transport/ssh"
  cp -p "$T" "$K" "$W/src/transport/ssh/"
  MODE=$1 python3 - "$W/src/transport/ssh/transport.cj" <<'PY'
import os, sys
mode = os.environ["MODE"]
t = sys.argv[1]
MARK = "SWEEP198 " + mode
CALL = "        let verifyErr = VerifyHostKey(hostKey, sigBlob, h)\n        if (verifyErr.isSome()) { return verifyErr }\n"
GATE = "        if (hostKeys.size > 0) {\n"

def rep(s, old, new, n=1):
    if s.count(old) != n:
        print("FATAL %s 锚点计数 %d != %d" % (mode, s.count(old), n)); sys.exit(2)
    return s.replace(old, new)

s = open(t).read()
if mode == "D_gate":
    # 把验签搬回 hostKeys 比对闸之内（= #205 的原形状：没配 HostKey 就完全不验）
    s = rep(s, CALL + GATE,
            GATE + "            // " + MARK + " 验签搬进闸内（fail-open 复刻）\n" + CALL)
elif mode == "F_arg":
    # 第三实参换成 hostKey（验了个别的串）
    s = rep(s, "let verifyErr = VerifyHostKey(hostKey, sigBlob, h)",
            "let verifyErr = VerifyHostKey(hostKey, sigBlob, hostKey) // " + MARK)
elif mode == "G_drop":
    # 调用整体删除（只留注释）⇒ callsite-exists 必须红
    s = rep(s, CALL, "        // " + MARK + " 调用被删（回到 #205 原缺陷）\n")
elif mode == "H_after_sessid":
    # 次序反了：先把 sessionId = h 定下来（= 已认可这次握手）再验签
    s = rep(s, CALL, "        // " + MARK + " 验签从原位移走（见下，落到 sessionId 之后）\n")
    s = rep(s, "        let sessionId = h\n",
            "        let sessionId = h\n" + CALL)
elif mode == "I_onlylog":
    # 失败只记日志不终止（result-consumed 的落点）
    s = rep(s, "        if (verifyErr.isSome()) { return verifyErr }\n",
            "        // " + MARK + " 失败不返回（只丢弃结果）\n")
else:
    print("FATAL 未知 mode=%s" % mode); sys.exit(2)
open(t, "w").write(s)
print("inject %s ok" % mode)
PY
  local irc=$?
  [ $irc = 0 ] || { say "$tag: INJECT-FAIL"; return 1; }
  local sh
  sh=$(sha256sum "$W/src/transport/ssh/transport.cj" | cut -c1-12)
  EXPECT_TRANSPORT_SHA="$sh" EXPECT_LINES="$(wc -l < "$W/src/transport/ssh/transport.cj")" \
    python3 "$G/vshape198.py" "$W" > "$O/sweep198.$tag.vshape" 2>&1
  local vrc=$?
  say "$tag: vshape rc=$vrc sha12=$sh（起点闸随改动件同步，否则 FATAL 会把主张遮成没跑）"
  grep -E '^\[BAD\]|^条数 ' "$O/sweep198.$tag.vshape" | sed 's/^/    /' | tee -a "$LOG"
}

say "===== 源形尺组（秒级，不重建）====="
for a in D_gate F_arg G_drop H_after_sessid I_onlylog; do shape_arm "$a"; done
say "===== 行为面组（每臂重建 MM+VF）====="
for a in E_decoy A_bytes32 B_oid C1_sigtrail C2_hktrail; do face_arm "$a"; done
restore
say "[RESTORE] key.cj 还原后 sha12=$(sha256sum "$K" | cut -c1-12)（须等于起点）"
say "SWEEP198: DONE 源形尺臂 $(printf '%s\n' D_gate F_arg G_drop H_after_sessid I_onlylog | grep -c .) 条 / 行为面臂 $(printf '%s\n' E_decoy A_bytes32 B_oid C1_sigtrail C2_hktrail | grep -c .) 条"
