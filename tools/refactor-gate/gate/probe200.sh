#!/bin/bash
# 批 197 T2 分歧定案探针（坑 734/685 的下游）：同一份注入件，分别走两条构建管线，看红集合是否同值。
#
# 起因：sweep200（沙箱 $SB/build，只建 verify 工程）实测 T2=6 红（T1 的五条 + pin.mismatch），
#   而 teeth200a（入树 $MM + $VF，两件都建）实测 T2=1 红（只有 pin.mismatch）。
#   两边源码**逐字节同形**（本探针独立复算注入件 sha12=9c315887cdea，与 sweep 日志里的注入后 sha 等值），
#   而"只废 pin 比较"在语义上不该让组三（不带 pin 的坏签名拒绝）变红 ⇒ 两侧必有一侧的
#   二进制没吃到这次注入（陈旧对象 / 依赖缓存）。这条探针就是把它钉成实测：
#     P1 臂：注入件 → 入树管线（建 $MM + 建 $VF）→ 跑 200A
#     P2 臂：注入件 → 沙箱管线（只建 $SB/build/verify）→ 跑 200A
#   读数与两侧历史痕对撞：1 红＝入树形（语义自洽），6 红＝沙箱形（T1 残渣 / 陈旧）。
#   **本探针实测定案（批 197）**：P1=1 且 P2=1（同值）、还原复跑 R1=0/R2=0，且修复轮 sweep 的 T2.red 与
#   入树 teeth 的 T2_dead_pin.red 逐字节 SAME（sha12 75c570bcc388）⇒ 分歧**不来自构建拓扑**，而来自旧扫测轮
#   起点锚槽为空、"还原 cmp 全等"退化成空＝空的恒真（坑 737）。故下方判定串走"两条管线同值"这一分支。
#
# 纪律：只改 $MM 与 $SB 之下各自的 transport.cj，开局备份 + 起点 sha 撞锚，收尾还原并复跑必须全绿；
#   构建/跑测一律 zen 经 runuser（坑 529），timeout 写内层串（坑 684），success 只认恰 1（坑 469）；
#   落点自证（坑 656）先于任何副作用；还原件已存在即 FATAL（坑 528）；无 cjpm 在飞（坑 435）。
set -u
export LC_ALL=C
MM=${MM:-/home/zen/MiaoMeng/miaomeng}
VF=${VF:-/home/zen/MiaoMeng/verify}
SB=${SB:-/home/zen/cjtmp/stage200}
G=${G:-/home/zen/cjtmp/gate}
O=$G/out
LOG=$O/probe200.log
T=$MM/src/transport/ssh/transport.cj
TS=$SB/build/miaomeng/src/transport/ssh/transport.cj
BK=$O/transport.cj.pro200pre
SBK=$O/transport.cj.pro200sb
ANCHOR=${PROBE_ANCHOR:-72e38d75d0df}
INJ=${PROBE_INJ:-/tmp/t2probe/A.cj}
INJ_SHA=${PROBE_INJ_SHA:-9c315887cdea}
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
runz(){ runuser -u zen -- bash -c "$ENV; $1"; }
say(){ printf '%s\n' "$*" | tee -a "$LOG"; }
die(){ printf 'FATAL %s\n' "$*" | tee -a "$LOG"; exit 1; }
sha12(){ sha256sum "$1" | cut -c1-12; }
[ "$(id -u)" = 0 ] || die "本探针自带 runuser，必须 root 启动（坑 529）"
case "$O" in /home/zen/cjtmp/*) : ;; *) die "落点越界 O=$O（坑 656）" ;; esac
mkdir -p "$O"; : > "$LOG"
say "落点 O=$O LOG=$LOG 锚=$ANCHOR 注入件=$INJ"
[ -s "$T" ] && [ -s "$TS" ] && [ -s "$INJ" ] || die "前置件缺失（坑 536）"
[ -e "$BK" ] && die "还原件已存在：$BK（坑 528）"
[ -e "$SBK" ] && die "还原件已存在：$SBK（坑 528）"
INFLIGHT=$(pgrep -x cjpm 2>/dev/null | tr '\n' ' ')
[ -z "$INFLIGHT" ] || die "有 cjpm 在飞（$INFLIGHT），等它结束（坑 435）"
[ "$(sha12 "$T")" = "$ANCHOR" ] || die "入树 transport.cj=$(sha12 "$T") != 锚 $ANCHOR ⇒ 上一腿没还原净"
[ "$(sha12 "$TS")" = "$ANCHOR" ] || die "沙箱 transport.cj=$(sha12 "$TS") != 锚 $ANCHOR ⇒ 沙箱处于残渣态"
[ "$(sha12 "$INJ")" = "$INJ_SHA" ] || die "注入件 sha=$(sha12 "$INJ") != $INJ_SHA ⇒ 本探针测的不是那份形"
cp -p "$T" "$BK"; chown zen:zen "$BK"; cp -p "$TS" "$SBK"; chown zen:zen "$SBK"
restore(){ cp -p "$BK" "$T"; chown zen:zen "$T"; cp -p "$SBK" "$TS"; chown zen:zen "$TS"; }
# 坑 738（本批实测立账）：上一版把 if/printf 全写在 trap 串里并内嵌单引号，bash 实测报三连
#   "trap: …: invalid signal specification"，整条还原逻辑一条都没进 trap（trap -p EXIT 只剩残句），
#   而脚本继续跑——即"兜底网从未装上而只有开局一行被 tail 忽略的错误痕"。本件注入的是**入树**
#   transport.cj（不是沙箱副本），半途退出会把注入留在产品树上 ⇒ 口径：还原逻辑一律提成函数，
#   trap 串只放调用，注册后立刻用 trap -p 自证装载（不是靠人眼配引号，坑 647）。
trap_exit(){
  local tc=$?
  if [ -f "$BK" ] && [ -f "$SBK" ] && { [ "$(sha12 "$T")" != "$ANCHOR" ] || [ "$(sha12 "$TS")" != "$ANCHOR" ]; }; then
    restore
    printf '[TRAP-RESTORE] rc=%s 退出时处于注入态，已还原（坑 561/528/738）\n' "$tc" >> "$LOG"
  fi
}
trap 'trap_exit' EXIT
trap -p EXIT | grep -qF 'trap_exit' \
  || die "trap 未装载（实测 trap -p EXIT=[$(trap -p EXIT)]，坑 738）⇒ 半途退出会把注入留在入树件上"

reds(){ # reds <日志> <臂名> <目标目录>：三态读数（坑 734）
  # 说明行**只写日志、不走 stdout**：本函数被 $(reds …) 取返回值，say 的 tee 会把整句话一起吸进
  #   计数槽 ⇒ N1/N2/NR 变成"R1 态=RED 红 0 条 …\n0"，末尾的等值判定与 die 闸全部失真（坑 648② 本批复发）。
  local lf=$1 nm=$2 d=$3
  runz "cd $d && VERIFY_ONLY=200A timeout 300 ./target/release/bin/main 2>&1" | sed 's/\x1b\[[0-9;]*m//g' > "$lf"
  if ! grep -q '^RESULT: ' "$lf"; then printf '%s 态=DEAD tail=%s\n' "$nm" "$(tail -2 "$lf" | tr '\n' '|')" >> "$LOG"; printf 'DEAD'; return 0; fi
  grep '^FAIL ' "$lf" | sed -E 's/^FAIL ([^ ]+).*/\1/' | sort > "$O/probe200.$nm.red"
  local n; n=$(wc -l < "$O/probe200.$nm.red")
  printf '%s 态=%s 红 %s 条 pass=%s 名单=%s\n' "$nm" "$([ "$n" = 0 ] && echo PASS || echo RED)" "$n" \
    "$(grep -oP '^pass=\K[0-9]+' "$lf" | tail -1)" "$(paste -sd, "$O/probe200.$nm.red")" >> "$LOG"
  printf '%s' "$n"
}
build(){ # build <目录> <名>
  local s; s=$(runz "cd $1 && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
  [ "$s" = 1 ] || die "$2：cjpm build success 行数 $s != 1（坑 469）"
  say "$2 构建 success=1"
}

say "== P1 入树管线：注入件 → 建 MM → 建 VF → 跑 200A =="
cp "$INJ" "$T"; chown zen:zen "$T"
[ "$(sha12 "$T")" = "$INJ_SHA" ] || die "P1 注入后 sha=$(sha12 "$T") != $INJ_SHA"
build "$MM" P1-main; build "$VF" P1-verify
N1=$(reds "$O/probe200.P1.run.log" P1 "$VF")
say "P1（入树管线）红 $N1 条"

say "== P2 沙箱管线：注入件 → 只建 verify（sweep200 的原始流程）→ 跑 200A =="
cp "$INJ" "$TS"; chown zen:zen "$TS"
[ "$(sha12 "$TS")" = "$INJ_SHA" ] || die "P2 注入后 sha=$(sha12 "$TS") != $INJ_SHA"
build "$SB/build/verify" P2-verify
N2=$(reds "$O/probe200.P2.run.log" P2 "$SB/build/verify")
say "P2（沙箱管线）红 $N2 条"

say "== 还原 + 两侧复跑必须全绿 =="
restore
build "$MM" R-main; build "$VF" R-verify
NR=$(reds "$O/probe200.R1.run.log" R1 "$VF")
build "$SB/build/verify" R-verify2
NR2=$(reds "$O/probe200.R2.run.log" R2 "$SB/build/verify")
[ "$NR" = 0 ] || die "入树还原复跑红 $NR 条 ⇒ 有残留（本探针读数作废）"
[ "$NR2" = 0 ] || die "沙箱还原复跑红 $NR2 条 ⇒ 有残留（本探针读数作废）"
[ "$(sha12 "$T")" = "$ANCHOR" ] && [ "$(sha12 "$TS")" = "$ANCHOR" ] || die "还原后 sha 漂"

# 对照痕两侧的条数**现取**（写死"6/1"会让判定痕自己说假话——本件首跑就印出
#   「sweep200 日志 T2=6 红（…sha12=75c570bcc388）」，而那个 sha 对应的文件是 1 条，坑 648①/662）
SWEET2N=$(wc -l < "$SB/sweep/T2.red" 2>/dev/null || echo -1)
TEET2N=$(wc -l < "$O/teeth200a.T2_dead_pin.red" 2>/dev/null || echo -1)
say "对照痕：sweep200 现盘 T2.red $SWEET2N 条（sha12=$(sha12 "$SB/sweep/T2.red" 2>/dev/null)）/ teeth200a 现盘 T2_dead_pin.red $TEET2N 条（sha12=$(sha12 "$O/teeth200a.T2_dead_pin.red" 2>/dev/null)）/ 旧作废轮 sweep.b197a T2.red $(wc -l < "$SB/sweep.b197a/T2.red" 2>/dev/null || echo -1) 条（sha12=$(sha12 "$SB/sweep.b197a/T2.red" 2>/dev/null)）"
if [ "$N1" = "$N2" ]; then
  say "PROBE200: 两条管线同值（红 $N1 条）⇒ 分歧不来自构建拓扑，须回查两侧源件或跑测环境"
elif [ "$N1" = 1 ] && [ "$N2" = 6 ]; then
  say "PROBE200: 入树管线复现 1 红、沙箱管线复现 6 红 ⇒ **沙箱管线在 T2 用了没吃到本次注入的陈旧产物**（6 = T1 五条 + pin.mismatch），sweep200 的红集合不可作名单出处；名单须由入树拓扑重扫供养"
elif [ "$N1" = 6 ] && [ "$N2" = 1 ]; then
  say "PROBE200: 入树管线复现 6 红、沙箱复现 1 红 ⇒ 语义模型要改写（废 pin 比较确实会连带把组三染红），teeth200a 的 T2 读数 1 红是**没吃到注入**"
else
  say "PROBE200: 实测 P1=$N1 P2=$N2 与两侧历史痕（6/1）都不等 ⇒ 读数不可复现，本批须按噪声处理并重问注入形状"
fi
say "PROBE200: OK P1=$N1 P2=$N2 还原复跑 R1=$NR R2=$NR2 两件 sha12 撞锚 $ANCHOR"
