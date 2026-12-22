#!/bin/bash
# 批 197 前置：200A 扫测的**注入生效性探针**（canary 腿）。
#
# 起因（本腿的存在理由）：sweep200 的 T3（把 Cursor.want 的判界换成 `if (false)`）实测
#   PASS 0 红，而这在逻辑上说不通——组五三条判据吃的是**精确错误串**
#   `err:ssh: malformed KEX_ECDH_REPLY`，而该串全仓只出自 transport.cj:642 的
#   `if (rc.overflowed())`；判界一废，`over` 就恒 false，:642 不该再触发。
#   要么"注入没进二进制"（陈旧静态库 /  cjpm 跳过重建 ⇒ **假绿的 0 红臂**），
#   要么"越界在更早处被兜住"（那是别的结论，也得改记录件）。
#
# 单靠重跑 T3 分不出这两者，故加一条 canary：**改一个与主张无关、但一定会出现在读数里的东西**
#   ——把 :642 的错误串尾追一个 `X`。
#   · C 臂（只改串）：组五三条必须红，且 got 串必须是带 X 的新串 ⇒ 证明"这个文件的改动确实进了二进制"，
#     同时证明这三条判据确实只吃这条串（红因单一，坑 657）。
#   · C2 臂（判界废 + 同一条串改 X）：
#       若三条判据的 got 仍是"带 X 的新串"⇒ :642 在判界已废时**依然被走到** ⇒ 注入未生效（陈旧构建），
#         T3 的 0 红作废，扫测腿必须加"重建生效闸"后重跑；
#       若 got 变成别的串 / 进程 DEAD / 三条绿 ⇒ 判界确实废了，:642 没走到 ⇒ T3 的 0 红是**真无牙**，
#         记录件按"盲区"写（牙由 199A 的 R2_overflowed_lie 提供，实测 11 条）。
#
# 落点纪律（坑 656）：只改 $SB 之下的沙箱副本；开局印 $SB 并断言在 /home/zen/cjtmp 之内。
# 与在飞腿互斥（坑 435/563）：开局断言无 cjpm/sweep200 在飞。
# 构建/跑测一律 zen 经 runuser（坑 529），timeout 写内层串（坑 684）。
# 三态判定（坑 734）：RED / DEAD / PASS 分槽，DEAD 计为有牙。
set -u
export LC_ALL=C

SB=${SB:-/home/zen/cjtmp/stage200}
O=$SB/canary
TR=$SB/build/miaomeng/src/transport/ssh/transport.cj
FA=$SB/build/verify/src/t_sshwire200.cj
PRE=$SB/sweep/pre
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
runz(){ runuser -u zen -- bash -c "$ENV; $1"; }
say(){ printf '%s\n' "$1" | tee -a "$LOG"; }
die(){ printf 'FATAL %s\n' "$1" | tee -a "$LOG"; exit 1; }
sha12(){ sha256sum "$1" | cut -c1-12; }

mkdir -p "$O" || die "无法创建 $O"
: > "$O/canary200.log"; LOG=$O/canary200.log
case "$SB" in
  /home/zen/cjtmp/*) : ;;
  *) die "落点越界：SB=$SB 不在 /home/zen/cjtmp 之内" ;;
esac
say "落点 SB=$SB O=$O"
[ -f "$TR" ] || die "沙箱产品副本缺失：$TR"
[ -f "$PRE/transport.cj" ] || die "扫测 pre 盘缺失：$PRE/transport.cj（本腿以它为还原基准）"
[ -f "$PRE/t_sshwire200.cj" ] || die "扫测 pre 盘缺失：$PRE/t_sshwire200.cj"
INFLIGHT=$(pgrep -x cjpm 2>/dev/null | tr '\n' ' ')
[ -z "$INFLIGHT" ] || die "有 cjpm 在飞（pid: $INFLIGHT）⇒ 必须等扫测/套跑结束（坑 435/563）"
pgrep -f 'sweep200\.sh$' >/dev/null && die "sweep200 还在飞 ⇒ 沙箱是别人的对照态（坑 435/563）"

# 起点必须是还原态（否则上一臂的残渣会混进 canary 的归因）
cp -p "$PRE/transport.cj" "$TR"; cp -p "$PRE/t_sshwire200.cj" "$FA"
TR0=$(sha12 "$TR"); FA0=$(sha12 "$FA")
[ "$TR0" = 72e38d75d0df ] || die "还原基准 sha12=$TR0 != 批 196 锚 72e38d75d0df ⇒ pre 盘不是入树形"
[ "$FA0" = f070c70eca56 ] || die "面件基准 sha12=$FA0 != 记录件锚 f070c70eca56"
say "起点（还原态）sha12 transport=$TR0 行数=$(wc -l < "$TR") face=$FA0 行数=$(wc -l < "$FA")（尺名=sha256sum 前 12）"

# 三态跑测：写 $O/<臂>.{red,state}，DEAD 不许折成 0 红（坑 734）
base_run(){
  runz "cd $SB/build/verify && VERIFY_ONLY=200A timeout 240 ./target/release/bin/main" > "$1" 2>&1
  local rc=$?
  if ! grep -q '^RESULT: ' "$1"; then
    : > "$O/$2.red"
    printf 'DEAD rc=%s tail=%s\n' "$rc" "$(tail -3 "$1" | tr '\n' '|')" > "$O/$2.state"
    printf 'DEAD'; return 0
  fi
  grep '^FAIL ' "$1" | sed -E 's/^FAIL ([^ ]+).*/\1/' | sort > "$O/$2.red"
  printf 'RED %s\n' "$(wc -l < "$O/$2.red")" > "$O/$2.state"
  [ -s "$O/$2.red" ] || printf 'PASS 0\n' > "$O/$2.state"
  paste -sd, "$O/$2.red"
}

# mut <old> <new> <want_hits> <TR|FA>：命中数不为期望即失败（坑 536/638）
mut(){
  python3 - "$TR" "$FA" "$1" "$2" "${3:-1}" "$4" <<'PY'
import sys
tr, fa, old, new, want, tgt = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4], int(sys.argv[5]), sys.argv[6]
p = tr if tgt == "TR" else fa
s = open(p, encoding='utf-8').read()
n = s.count(old)
if n != want:
    print("HITMISMATCH 期望 %d 命中 %d（锚前 40 字=%r）" % (want, n, old[:40])); sys.exit(3)
open(p, 'w', encoding='utf-8').write(s.replace(old, new))
print("HITOK %d" % n)
PY
}

# inject <臂名> <TR|FA> <old> <new> <want_hits>：改一处并回报 sha
inject(){
  local nm=$1 tgt=$2 old=$3 new=$4 wh=${5:-1} f=$TR
  [ "$tgt" = FA ] && f=$FA
  local r
  r=$(mut "$old" "$new" "$wh" "$tgt") || { printf '%s: 注入失败 %s\n' "$nm" "$r"; return 1; }
  say "$nm $r 注入后 $(basename "$f") sha12=$(sha12 "$f")"
  return 0
}

# build_run <臂名> <被改件>：构建（只认 success 恰 1，坑 469）→ 跑测（三态，坑 734）→ 抽组五 got 原文 → 还原并撞 sha
build_run(){
  local nm=$1 f=$2 reds
  runz "cd $SB/build/verify && cjpm build" > "$O/build.$nm.log" 2>&1
  grep -c 'cjpm build success' "$O/build.$nm.log" | grep -qx 1 || {
    cp -p "$PRE/transport.cj" "$TR"; cp -p "$PRE/t_sshwire200.cj" "$FA"
    die "$nm：构建未见 success 恰 1 次（注入不合法，读数不可用）"; }
  reds=$(base_run "$O/run.$nm.log" "$nm")
  say "$nm 态=$(cat "$O/$nm.state") 红 $(wc -l < "$O/$nm.red") 条 名单=$reds"
  # 关键读数：组五三条的 got 原文（canary 的全部信息量在这里；坑 648②——判定只引串）
  # FAIL 行本身只有判据名，got/want 在**紧随的两行**（r9 现盘形制：`FAIL 名` / `  got : 值` / `  want: 值`）
  grep -A2 -E '^FAIL s200/wire\.' "$O/run.$nm.log" | grep -E '^  (got |want)' | sed -E 's/^  (got |want):? /\1=/' > "$O/$nm.got"
  say "$nm 组五 got 行数=$(wc -l < "$O/$nm.got")（尺名=run 日志里 FAIL s200/wire. 的行数）内容见 $O/$nm.got"
  cp -p "$PRE/transport.cj" "$TR"; cp -p "$PRE/t_sshwire200.cj" "$FA"
  [ "$(sha12 "$TR")" = "$TR0" ] || die "$nm：transport 还原后 sha 漂"
  [ "$(sha12 "$FA")" = "$FA0" ] || die "$nm：face 还原后 sha 漂"
  : > "$O/$nm.done"
}

# arm <名> <目标> <old> <new> <want_hits>：单处注入
arm(){
  local nm=$1 tgt=$2 old=$3 new=$4 wh=${5:-1}
  inject "$nm" "$tgt" "$old" "$new" "$wh" || die "$nm：注入失败"
  local f=$TR; [ "$tgt" = FA ] && f=$FA
  build_run "$nm" "$f"
}

# C2 用两处同时注入（判界废 + 串改 X）：必须**一次构建**，否则两次构建各自还原就分不出因果
arm2(){
  local nm=$1
  inject "$nm" TR "$BOUNDOLD" '        if (false) {' 1 || die "$nm：判界注入失败"
  inject "$nm" TR "$MSGOLD" "$MSGBEW" 1 || die "$nm：改串注入失败"
  [ "$(grep -c 'if (false) {' "$TR")" = 1 ] || die "$nm：合并态里判界形数不为 1（尺=grep -c 现取）"
  [ "$(grep -c 'KEX_ECDH_REPLYX' "$TR")" = 1 ] || die "$nm：合并态里新串数不为 1（两处注入没同时落盘）"
  say "$nm 合并注入后 transport.cj sha12=$(sha12 "$TR") 行数=$(wc -l < "$TR")（尺名=sha256sum 前 12 / wc -l）"
  build_run "$nm" "$TR"
}

MSGOLD='            return Some(Exception("ssh: malformed KEX_ECDH_REPLY"))'
MSGBEW='            return Some(Exception("ssh: malformed KEX_ECDH_REPLYX"))'
BOUNDOLD='        if (n < 0 || off + n > data.size) {'

# C 臂：只改错误串尾追 X（与主张无关，必须让组五三条红且 got 带 X）——重建生效闸
arm C TR "$MSGOLD" "$MSGBEW" 1
if grep -q 'malformed KEX_ECDH_REPLYX' "$O/C.got" && [ "$(wc -l < "$O/C.red")" = 3 ]; then
  say "C 判定：注入生效（got 出现新串）且组五三条只吃这条串 ⇒ 红因单一"
else
  say "C 判定：**异常**——got=$(cat "$O/C.got" | tr '\n' '|') 红=$(wc -l < "$O/C.red") 条 ⇒ 沙箱构建链路或判据取串处有问题，C2 的结论不可用"
fi

# C2 臂：判界废 + 同一条串改 X，**一次构建**——这样才能把"没走到 :642"和"没用上新二进制"分开
arm2 C2
if grep -q 'KEX_ECDH_REPLYX' "$O/C2.got" 2>/dev/null; then
  say "C2 判定：got 出现带 X 的新串 ⇒ :642 在判界已废时**仍被走到** ⇒ 判界注入未进二进制（陈旧构建）⇒ sweep200 的 T3 读数作废，扫测腿须加生效闸后重跑"
elif [ "$(cat "$O/C2.state")" = "PASS 0" ]; then
  say "C2 判定：全绿且 got 无 X ⇒ 三条 wire 判据既没吃到新串也没红 ⇒ 流程在到 :642 之前就返回了别的形（需再看 got 空即 want 未生效的其他路径）"
elif grep -q '^DEAD' "$O/C2.state"; then
  say "C2 判定：进程 DEAD ⇒ T3 的正确态是 DEAD 而非 0 红，扫测腿当时把无 RESULT 行折成了 PASS（坑 734）"
else
  say "C2 判定：got=$(tr '\n' '|' < "$O/C2.got") 态=$(cat "$O/C2.state") ⇒ :642 未走到，sweep200 的 T3=0 红是**真无牙**（该主张的牙在 199A：teeth199a 的 R2_overflowed_lie 实测红 11 条）"
fi

say "CANARY200: OK 两臂（C 生效闸 / C2 判界+串同注入）读数见 $O/*.got 与各臂态行（计数一律现取，见上）"
