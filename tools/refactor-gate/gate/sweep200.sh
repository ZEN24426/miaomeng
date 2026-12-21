#!/bin/bash
# 批 197 前置（200A / 挂账 #216）扫测腿：逐臂给产品副本或面副本注入缺陷，实测红集合。
# 产物只用于回填 teeth200a 的必红名单（坑 685：红集合必须来自实测，不许推演）。
#
# 落点纪律（坑 656）：本腿只改 $SB 之下的**沙箱副本**，产品树 $MM 与仓外面树 $VF 一个字都不碰；
#   开局先印 $SB 并断言它落在 /home/zen/cjtmp 之内，否则 FATAL。
# 构建/跑测一律 zen 经 runuser（坑 529）；timeout 写进 runuser 的内层串（坑 684）。
# 每臂四关：①待改件命中数恰为期望（零命中或多命中即 FATAL，坑 536）；
#   ②构建必须出现 "cjpm build success" 恰 1 次（坑 469）；
#   ③RESULT 行必须存在，否则整臂作废（坑 684 的假绿形）；
#   ④还原后必须与 pre 盘 cmp 全等，否则下一臂带着上一臂的残渣跑。
set -u
export LC_ALL=C

SB=${SB:-/home/zen/cjtmp/stage200}
O=$SB/sweep
TR=$SB/build/miaomeng/src/transport/ssh/transport.cj
FA=$SB/build/verify/src/t_sshwire200.cj
PRE=$SB/sweep/pre
WANT=/home/zen/MiaoMeng/miaomeng/src/transport/ssh/transport.cj

ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
runz(){ runuser -u zen -- bash -c "$ENV; $1"; }
say(){ printf '%s\n' "$1" | tee -a "$LOG"; }
die(){ printf 'FATAL %s\n' "$1" | tee -a "$LOG"; exit 1; }
sha12(){ sha256sum "$1" | cut -c1-12; }

# ---- 落点自证（先于任何副作用）----
mkdir -p "$O" "$PRE" || die "无法创建 $O"
: > "$O/sweep200.log"; LOG=$O/sweep200.log
case "$SB" in
  /home/zen/cjtmp/*) : ;;
  *) die "落点越界：SB=$SB 不在 /home/zen/cjtmp 之内" ;;
esac
say "落点 SB=$SB O=$O"

[ -f "$TR" ] || die "沙箱产品副本缺失：$TR"
[ -f "$FA" ] || die "沙箱面副本缺失：$FA"
[ -f "$WANT" ] || die "产品树基准缺失：$WANT"

# 沙箱副本必须与产品树同形（不同形 ⇒ 测的不是入树的那份）
cmp -s "$TR" "$WANT" || die "沙箱 transport.cj 与产品树不同形 $(sha12 "$TR") vs $(sha12 "$WANT")"
cp -p "$TR" "$PRE/transport.cj"
cp -p "$FA" "$PRE/t_sshwire200.cj"
TR0=$(sha12 "$TR"); FA0=$(sha12 "$FA")
say "起点 sha12 transport=$(TR0) 行数=$(wc -l < "$TR") face=$(FA0) 行数=$(wc -l < "$FA")"

# 三态口径（批 196 收盘后新认，坑 733 的正面对策）：
#   RED  有 RESULT 行 ⇒ 红集合 = FAIL 行名单；
#   DEAD 无 RESULT 行 ⇒ 进程级失败（panic / OOM / 挂死被 timeout 杀）。
#        DEAD 必须计为"该臂有牙"，绝不许当 0 红——把判界删掉后 #218 的后果正是
#        "按对端长度分配"把进程打爆（实测 Out of memory、日志仅 2 行），记成 0 红就是假绿。
#   PASS 有 RESULT: PASS 且红 0 条。
base_run(){
  runz "cd $SB/build/verify && VERIFY_ONLY=200A timeout 240 ./target/release/bin/main" > "$1" 2>&1
  local rc=$?
  if ! grep -q '^RESULT: ' "$1"; then
    : > "$O/$2.red"
    printf 'DEAD rc=%s tail=%s\n' "$rc" "$(tail -2 "$1" | tr '\n' '|')" > "$O/$2.state"
    printf 'DEAD'
    return 0
  fi
  grep '^FAIL ' "$1" | sed -E 's/^FAIL ([^ ]+).*/\1/' | sort > "$O/$2.red"
  printf 'RED %s\n' "$(wc -l < "$O/$2.red")" > "$O/$2.state"
  [ -s "$O/$2.red" ] || printf 'PASS 0\n' > "$O/$2.state"
  paste -sd, "$O/$2.red"
}
if [ "${SKIPBASE:-0}" != "1" ]; then
  runz "cd $SB/build/verify && cjpm build" > "$O/build.base.log" 2>&1
  grep -c 'cjpm build success' "$O/build.base.log" | grep -qx 1 || die "基线构建未见 success 恰 1 次"
  BR=$(base_run "$O/run.base.log" base)
  NF=$(wc -l < "$O/base.red")
  [ "$NF" -eq 0 ] || die "基线不绿（红 $NF 条：$BR）——先修面再扫测"
  grep -qx 'RESULT: PASS' "$O/run.base.log" || die "基线未见 RESULT: PASS"
  say "基线 pass=$(grep -oP '^pass=\K[0-9]+' "$O/run.base.log") 红 0 条"
fi

# mut <file> <old> <new> <want_hits>
mut(){
  python3 - "$@" <<'PY'
import sys
p, old, new, want = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4])
s = open(p, encoding='utf-8').read()
n = s.count(old)
if n != want:
    print("HITMISMATCH %s 期望 %d 命中 %d" % (p, want, n)); sys.exit(3)
open(p, 'w', encoding='utf-8').write(s.replace(old, new))
print("HITOK %d" % n)
PY
}

# arm <名字> <文件:TR|FA> <old> <new> <want_hits>
arm(){
  local nm=$1 tgt=$2 old=$3 new=$4 wh=${5:-1}
  local f=$TR; [ "$tgt" = "FA" ] && f=$FA
  say "--- $nm （改 $(basename "$f")，期望命中 $wh）"
  local r
  r=$(mut "$f" "$old" "$new" "$wh") || die "$nm：注入失败 $r"
  say "$nm $r 注入后 sha12=$(sha12 "$f")"
  runz "cd $SB/build/verify && cjpm build" > "$O/build.$nm.log" 2>&1
  grep -c 'cjpm build success' "$O/build.$nm.log" | grep -qx 1 || {
    cp -p "$PRE/transport.cj" "$TR"; cp -p "$PRE/t_sshwire200.cj" "$FA"
    die "$nm：构建未见 success 恰 1 次（注入不合法，红集合不可用）"; }
  local reds; reds=$(base_run "$O/run.$nm.log" "$nm")
  local cnt; cnt=$(wc -l < "$O/$nm.red"); [ -f "$O/$nm.state" ] || die "$nm：状态文件缺失"
  say "$nm 态=$(cat "$O/$nm.state") 红 $cnt 条 sha12=$(sha12 "$O/$nm.red") 名单=$reds"
  cp -p "$PRE/transport.cj" "$TR"; cp -p "$PRE/t_sshwire200.cj" "$FA"
  [ "$(sha12 "$TR")" = "$TR0" ] || die "$nm：transport 还原后 sha 漂"
  [ "$(sha12 "$FA")" = "$FA0" ] || die "$nm：face 还原后 sha 漂"
  say "$nm 还原 cmp 全等"
}

# T1 验签结果被丢弃（#205 缺陷复刻）
arm T1 TR 'if (verifyErr.isSome()) { return verifyErr }' 'if (verifyErr.isSome() && false) { return verifyErr }' 1
# T2 pin 比较失效（pin 不是替代品的反证）
arm T2 TR '            if (!matched) {' '            if (!matched && false) {' 1
# T3 Cursor.want 恒真（#218 缺陷复刻：判界整体失效）
arm T3 TR '        if (n < 0 || off + n > data.size) {' '        if (false) {' 1
# T4 只废 KEX_ECDH_REPLY 那一处收尾判定（三段各自的牙）
arm T4 TR '        if (rc.overflowed()) {' '        if (rc.overflowed() && false) {' 1
# T5 只废 KEXINIT 那一处收尾判定
arm T5 TR '        if (cur.overflowed()) {' '        if (cur.overflowed() && false) {' 1
# T6 废 kex 协商判定
arm T6 TR '        if (!listContains(serverKex, "curve25519-sha256") &&' '        if (!listContains(serverKex, "curve25519-sha256") && false &&' 1
# T7 废 auth 失败分支
arm T7 TR '            if (pkt[0] == msgUserAuthFailure) {' '            if (pkt[0] == msgUserAuthFailure && false) {' 1
# T8 面侧缺陷复刻：服务端明文分支把 pad_len 留在 payload 头部（本轮真因）
arm T8 FA '            out[i] = body[1 + i]' '            out[i] = body[i]' 1
# T9 注释诱饵：语义一字未动，必须零红（只加一行注释，不走 arm 的注入通道）
python3 - "$TR" <<'PY' || die "T9 注释诱饵注入失败"
import sys
p=sys.argv[1]
s=open(p,encoding='utf-8').read()
i=s.index("        let verifyErr = VerifyHostKey(hostKey, sigBlob, h)")
s2=s[:i]+"        // 批 197 扫测 T9：注释诱饵，只加一行说明，不改任何语义\n"+s[i:]
open(p,'w',encoding='utf-8').write(s2)
PY
say "--- T9 （注释诱饵，期望零红）"
say "T9 注入后 sha12=$(sha12 "$TR") 行数=$(wc -l < "$TR")"
runz "cd $SB/build/verify && cjpm build" > "$O/build.T9.log" 2>&1
grep -c 'cjpm build success' "$O/build.T9.log" | grep -qx 1 || die "T9：构建未见 success 恰 1 次"
R9=$(base_run "$O/run.T9.log" T9)
say "T9 红 $(wc -l < "$O/T9.red") 条 名单=$R9"
cp -p "$PRE/transport.cj" "$TR"; cp -p "$PRE/t_sshwire200.cj" "$FA"
[ "$(sha12 "$TR")" = "$TR0" ] || die "T9：还原后 sha 漂"

# 收尾：还原态复跑一次必须回到全绿（证明改形没有残留）
say "--- 还原复跑"
runz "cd $SB/build/verify && cjpm build" > "$O/build.restore.log" 2>&1
grep -c 'cjpm build success' "$O/build.restore.log" | grep -qx 1 || die "还原构建未见 success 恰 1 次"
RR=$(base_run "$O/run.restore.log" restore)
say "还原复跑 pass=$(grep -oP '^pass=\K[0-9]+' "$O/run.restore.log") 红 $(wc -l < "$O/restore.red") 条 名单=$RR"
say "SWEEP200: OK 臂数 $(ls "$O"/*.red | grep -vc 'base\|restore')（红条数逐臂现取，名单见 $O/*.red 与上方各臂行）"
