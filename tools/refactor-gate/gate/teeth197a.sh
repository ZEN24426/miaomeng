#!/bin/bash
# 批 194 面有牙反证（197A / 挂账 #176 补牙 C 档）：证明「ssh 会话生命周期」这张面不是恒绿。
#
# 被测件：$MM/src/adapter/outbound/ssh.cj 的 ensureSession / dropSession（批 186 #170 搬锁后的形状件）。
# 面件：$VF/src/t_sshsess197.cj（执行态 20 条 = 分组尺 3/4/3/4/3/3，恒等式基数由面文件实计撞平）。
#
# 红集合**不是推出来的**，是 /tmp/sweep197.sh 四臂扫测实测（批 194，产品树改形后现跑）：
#   T1（swapIn 恒真）红 5 条 = conc-two-losers-closed / conc-winner-carries-all / order-two-closes-in-flight
#      / order-dial-completes-while-closing / order-closes-settled，pass=15 fail=5；
#   T2（废快路径活/死判定）红 4 条 = ok-reuse-early-return / rebuild-installed
#      / close-idempotent-empty-slot / close-then-rebuild，pass=16 fail=4；
#   T3（把 loser 的 Close 搬回锁窗）红 **2 条** = order-two-closes-in-flight / order-dial-completes-while-closing，
#      pass=18 fail=2 —— 组 4 的四条不塌（那边 closeHoldMs=0）⇒ 红因唯一指向"次序"，与工单 §11 预告一致；
#   T4（只加一行注释）零红。
#   T5（dropSession 不摘槽）与 T6（二次失败改返回）由 /tmp/sweep197b.sh 补测（批 194 实测，非推演）：
#      T5 红两条 close-idempotent-empty-slot + close-then-rebuild（第二次 Close 变成二次关，且"摘槽后再拨"
#         那条接缝腿也跟着塌——槽里留着 closed=true 的旧会话，复用早退被 IsClosed 挡掉后走的是重建计数）；
#      T6 红一条 ctrl-handshake-fails ⇒ 组 1 与组 6 各有专属牙，且两组牙不共因。
#
# 六臂与期望红集合（判据名见 t_sshsess197.cj，红集合逐臂钉死且两两不同）：
#   T1 swapIn 恒真：装配失败那条不再被认成 loser ⇒ 槽被后来者覆盖、loser 一条都不关
#      ⇒ 组 4 两条 + 组 5 三条红，而组 0/1/2/3/6 全不塌 ⇒ 钉的是"装不上者必须被关"这一主张。
#      **组 4 只红两条不是笔误**：conc-barrier / conc-all-dial-out 主张的是"四条各自拨号、栅栏齐"，
#      swapIn 恒真并不破坏它 ⇒ 批 194 正式腿第一轮把整个 $CONC 列进必红，被自己的"必红判据没红"闸
#      当场抓住（新认坑 685：反证腿的必红名单必须逐条来自扫测实测，"整组推演"会把不相关的判据也钉成预期红）。
#   T2 废复用：快路径永远不早退 ⇒ 组 2 的 ok-reuse-early-return 与组 3 的 rebuild-installed、
#      组 6 两条红；组 4/5 不塌（那两组看的是计数与并发次序，不看是否复用）。
#   T3 Close 进锁：把锁外关搬回锁窗 ⇒ 只有组 5（次序）红，**这是本面唯一一条纯次序腿**。
#   T4 注释诱饵：语义一字未动 ⇒ 必须零红（坑 489）。
#   T5 摘槽失效：dropSession 只关不清槽 ⇒ 组 6 的专属牙（与 T2 的红集合不同源）。
#
# 每臂三关（坑 489/622）：①必红判据全在红集合里；②该臂「不许塌」清单逐条不塌；
#   ③恒等式 pass+fail==$WANT 且红臂 fail>=1、T4 fail==0。$WANT 由面文件实计撞一次（坑 648①）。
# 臂间另核：五条红臂的红集合 sha256-12 两两不同（同集 ⇒ 注入没分开，一条判定供养两臂）。
# 收尾 restore：还原、两工程重建 success=1、ssh.cj 与 197A 两件 sha12 撞起点、transport.cj 未动、
#   复跑 pass=$WANT fail=0。
#
# 纪律：坑 435/563 本腿会把产品树临时改形，跑前必须确认没有套跑/入树/NC/扫测在飞；
#   坑 529 root 启动、构建与跑测一律 zen 经 runuser；坑 528 还原件已存在即 ABORT；
#   坑 536 待改件零字节即 FATAL；坑 640 must∩never 非空即 FATAL；坑 643 标记口径开跑自检；
#   坑 655 sha12=sha256sum|cut -c1-12 且计数带尺名；坑 656 落点自证（沙箱跑请同行前缀赋值 G=…）；
#   坑 648① 臂数由 ARMS 实测计数、不写死；坑 662/668 判定行反抽自证（模板与尺子单一出处）；
#   坑 664g 判定行尾槽一律值形枚举；坑 561/580 判定行逐行 tee + 落盘验；坑 469 只认 success 恰 1；
#   坑 684（批 194 新认）timeout 只能 exec 外部命令 ⇒ 必须写在 runuser 的内层串里，写在外层包 shell 函数
#     会得到 "No such file or directory" + 空输出 ⇒ 红条数记成 0＝假绿，故本腿每臂都先验 RESULT 行存在；
#   源码不留字面反引号（坑 619）。
set -u
export LC_ALL=C
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

G=${G:-/home/zen/cjtmp/gate}
O=$G/out
MM=${MM:-/home/zen/MiaoMeng/miaomeng}
VF=${VF:-/home/zen/MiaoMeng/verify}
P=$MM/src/adapter/outbound/ssh.cj
TR=$MM/src/transport/ssh/transport.cj
F=$VF/src/t_sshsess197.cj
BK=$O/ssh.cj.post193
BKF=$O/t_sshsess197.cj.post193
WANT=${WANT:-20}
FACE=${FACE:-197A}
EXPECT=${TEETH197_EXPECT:-/home/zen/cjtmp}
ARMS='T1 T2 T3 T5 T6 T4'
# 红臂清单（分母由这里实测计数，判定行的分子是盘上 .red 去重种数 —— 两者不得同来源，坑 197 口径）
REDARMS="T1 T2 T3 T5 T6"
# 期望红条数：字面预期（出处见文件头的扫测实测），与盘上 .red 实计构成独立对照；改面必须同时改这里
WANT_T1=5
WANT_T2=4
WANT_T3=2
WANT_T5=${WANT_T5:-2}
WANT_T6=${WANT_T6:-1}

# ---- 守卫先于任何副作用（坑 179/529/656）：此刻 $LOG 还不存在，FATAL 只能裸 echo ----
[ "$(id -u)" = 0 ] || { echo "FATAL 本腿必须以 root 启动（内部 runuser 到 zen 调 cjpm），uid=$(id -u)"; exit 1; }
case "$O" in
  "$EXPECT"/*) : ;;
  *) echo "FATAL 落点越界（坑 656）O=$O 不在前缀 $EXPECT 内；沙箱跑请同行前缀赋值 G=/tmp/… 或 TEETH197_EXPECT=/tmp"; exit 1 ;;
esac
[ -s "$P" ] && [ -s "$F" ] && [ -s "$TR" ] || { echo "FATAL 待改件零字节或缺件（坑 536）ssh=$([ -s "$P" ] && echo 有 || echo 无) face=$([ -s "$F" ] && echo 有 || echo 无) transport=$([ -s "$TR" ] && echo 有 || echo 无)"; exit 1; }
[ -f "$BK" ] && { echo "ABORT：$BK 已存在（坑 528 不覆盖还原件）"; exit 1; }
[ -f "$BKF" ] && { echo "ABORT：$BKF 已存在（坑 528 不覆盖还原件）"; exit 1; }
rm -f "$O"/teeth197a.T*.ok "$O"/teeth197a.T*.red

# 注入锚唯一性闸（坑 638）：单行锚在此现取，多行锚交给 python patch（count!=1 退码 2 ⇒ BUILD-FAIL）。
N_ANCH_SWAPFALSE=$(grep -cF '                    swapIn = false' "$P")
N_ANCH_FASTCLOSE=$(grep -cF '            if (!s.IsClosed()) {' "$P")
N_ANCH_STORENONE=$(grep -cF '            session.store(None<ssht.SshSession>)' "$P")
N_ANCH_DROPSIG=$(grep -cF '    private func dropSession(): Unit {' "$P")
# 下面两个锚**故意不唯一**，只钉"锚在不在盘上"，整体唯一性交给 python：
#   `        } finally {` 在 ensureSession 与 dropSession 各一处（批 194 现取 2）；
#   `sessMux.unlock()` 同理 2 处 ⇒ 拿它们当唯一锚会要么误红要么注入到错的那处。
N_FIN=$(grep -cF '        } finally {' "$P")
N_LOSER=$(grep -cF '        if (let Some(lc) <- loser) {' "$P")
{ [ "$N_ANCH_SWAPFALSE" = 1 ] && [ "$N_ANCH_FASTCLOSE" = 1 ] && [ "$N_ANCH_STORENONE" = 1 ] && [ "$N_ANCH_DROPSIG" = 1 ]; } \
  || { echo "FATAL 注入锚不唯一（坑 638）swapFalse=$N_ANCH_SWAPFALSE fastClosed=$N_ANCH_FASTCLOSE storeNone=$N_ANCH_STORENONE dropSig=$N_ANCH_DROPSIG（须全 1）⇒ 先对齐被测件形状再来跑"; exit 1; }
{ [ "$N_FIN" = 2 ] && [ "$N_LOSER" = 1 ]; } \
  || { echo "FATAL 形状前提变了：finally 锚实测 $N_FIN（锚 2）loser 锚实测 $N_LOSER（锚 1）⇒ 本腿的锁窗配平不再成立，须重议臂表（坑 638）"; exit 1; }
# 面条数与恒等式基数对齐（坑 648①：$WANT 可传，但必须先与面文件实计数撞一次）。
N_CHECK=$(grep -c 'check("ssh197/' "$F")
[ "$N_CHECK" = "$WANT" ] || { echo "FATAL 恒等式基数写死：WANT=$WANT 而面文件 ssh197/ 判据实计 $N_CHECK 条（坑 648①）"; exit 1; }
# 分组尺（3/4/3/4/3/3）就地撞一次：面文件的组前缀计数必须与工单 §11 一致，否则 must/never 名单在测空气。
G0=$(grep -c 'check("ssh197/premise-' "$F")
G1=$(grep -cE 'check\("ssh197/(ctrl|ok)-' "$F")
G2=$(grep -c 'check("ssh197/rebuild-' "$F")
G3=$(grep -c 'check("ssh197/conc-' "$F")
G4=$(grep -c 'check("ssh197/order-' "$F")
G5=$(grep -c 'check("ssh197/close-' "$F")
[ "$G0$G1$G2$G3$G4$G5" = "343433" ] || { echo "FATAL 分组尺不符 3/4/3/4/3/3：现取 $G0/$G1/$G2/$G3/$G4/$G5（尺=面文件按组前缀 grep -c）"; exit 1; }
[ $((G0 + G1 + G2 + G3 + G4 + G5)) = "$N_CHECK" ] || { echo "FATAL 六组合计 $((G0 + G1 + G2 + G3 + G4 + G5)) ≠ 判据实计 $N_CHECK ⇒ 有判据没落进任何组，分组尺是假的"; exit 1; }
if grep -q 'TEETH197A' "$P" || grep -q 'TEETH197A' "$F"; then
  echo "FATAL 待改件里已有 TEETH197A 注入痕（上一轮没还原？）⇒ 本轮读数会串味（坑 563）"
  exit 1
fi
grep -q 'SWEEP' "$P" && { echo "FATAL 待改件里还有 SWEEP 扫测痕（/tmp/sweep197.sh 没还原净？）⇒ 先还原再跑正式腿"; exit 1; }

# 互斥闸（坑 435/563）：只认真在跑的腿（锚定解释器+脚本名 / 跑测二进制 argv 结尾 / cjpm 进程）。
MYPG=$(ps -o pgid= -p $$ | tr -d ' ')
pids_of(){ pgrep -f "$1" 2>/dev/null | while read -r p; do
             g=$(ps -o pgid= -p "$p" 2>/dev/null | tr -d ' '); [ -z "$g" ] && continue
             [ "$g" = "$MYPG" ] && continue; printf '%s\n' "$p"; done; }
BUSY=$( { pids_of '(^|[[:space:]]/|[[:space:]])(bash|sh|python3)([[:space:]]+[^[:space:]]+)*[[:space:]]+[^[:space:]]*(step|close|nc|teeth|art|rebase|sweep)[0-9]+[a-z]*\.sh([[:space:]]|$)'
          pids_of 'target/release/bin/main$'
          pids_of '(^|[[:space:]])(runuser[[:space:]]+-[[:space:]]+zen[[:space:]]+--)?bash[[:space:]]+-c[[:space:]].*cjpm[[:space:]]+build'
          pgrep -x cjpm 2>/dev/null; } | sort -u | tr '\n' ' ')
if [ -n "${BUSY// }" ]; then
  echo "ABORT：疑似有套跑/入树/NC/扫测腿在飞（坑 435/563），本腿要临时改形产品树 pids=$(echo $BUSY)"
  for p in $BUSY; do printf '    %s\n' "$(tr '\0' ' ' < /proc/$p/cmdline 2>/dev/null | sed 's/.\{0,150\}.*/&/' | cut -c1-150)"; done
  exit 1
fi
exec 9>/tmp/teeth197a.lock
flock -n 9 || { echo "FATAL 已有另一条 teeth197a 持锁 ⇒ 坑 435"; exit 1; }

mkdir -p "$O"
LOG=$O/teeth197a.log
: > "$LOG"
say(){ printf '%s\n' "$*" | tee -a "$LOG"; }
die(){ say "FATAL $*"; exit 1; }
hex12(){ local v
  v=$(sha256sum "$1" | cut -c1-12) || return 1
  case "$v" in ????????????) : ;; *) echo "hex12 取到长度 ${#v}（须 12）值=[$v] 件=$1（尺=sha256sum|cut -c1-12）" >&2; return 2 ;; esac
  case "$v" in *[!0-9a-f]*) echo "hex12 取到 [$v] 含非 16 进制字符 件=$1（坑 655）" >&2; return 2 ;; esac
  printf '%s\n' "$v"; }

# ---- 判定行模板与反抽尺：单一出处，开局先自校（坑 672/662）----
# 四条红臂的红条数留**字面预期**而非插值实测：插值实测会让反抽两侧同刻同源＝恒真（坑 668）。
# 互异计数：分子=盘上 .red 去重种数（实测），分母=REDARMS 声明长度（实测），两者不同来源（尾项 #197 口径）。
JTMPL='TEETH197A: OK 臂数 @N@ 全部合格（T1 swapIn 恒真红 @W1@ 条 / T2 废复用红 @W2@ 条 / T3 Close 进锁红 @W3@ 条 / T5 摘槽失效红 @W5@ 条 / T6 二次失败改返回红 @W6@ 条 / T4 注释诱饵零红）+ 恒等式逐臂 pass+fail==@W@ + 五臂红集合互异 @NU@/@RD@ + 还原后 sha12 与起点同值 @TS@'
JEXT='s/^TEETH197A: OK 臂数 ([0-9]+) .*T1 swapIn 恒真红 ([0-9]+) 条 \/ T2 废复用红 ([0-9]+) 条 \/ T3 Close 进锁红 ([0-9]+) 条 \/ T5 摘槽失效红 ([0-9]+) 条 \/ T6 二次失败改返回红 ([0-9]+) 条.*pass\+fail==([0-9]+) .*互异 ([0-9]+)\/([0-9]+) .*/\1 \2 \3 \4 \5 \6 \7 \8 \9/p'
# TS 单独一把尺：JEXT 已满 9 组，再加第 10 组会被 sed 的替换段静默当字面量（坑 669，step197 同批踩过）。
JEXTB='s/^TEETH197A: OK .*与起点同值 ([0-9a-f]{12})$/\1/p'
jline_of(){ sed -e "s/@N@/$1/" -e "s/@W1@/$2/" -e "s/@W2@/$3/" -e "s/@W3@/$4/" -e "s/@W5@/$5/" -e "s/@W6@/$6/" \
               -e "s/@W@/$7/" -e "s/@NU@/$8/" -e "s/@RD@/$9/" -e "s/@TS@/${10}/" <<<"$JTMPL"; }
_probe_line=$(jline_of 6 9 8 7 5 4 20 3 2 "abcdef123456")
_probe_got=$(sed -nE "$JEXT" <<<"$_probe_line")
[ "$_probe_got" = "6 9 8 7 5 4 20 3 2" ] || die "判定行反抽尺开局自校不过：样板行抽出 [$_probe_got]（期望 6 9 8 7 5 4 20 3 2 九个数值槽）⇒ 尺子与文案模板脱钩，六臂不配开跑（坑 672/648②）"
_probe_ts=$(sed -nE "$JEXTB" <<<"$_probe_line")
[ "$_probe_ts" = "abcdef123456" ] || die "还原 sha12 槽自校不过：抽出 [$_probe_ts]（期望 abcdef123456）⇒ 尾槽与尺脱钩（坑 669）"
say "  判定行反抽尺自校：数值槽反抽 [$_probe_got] == 期望 6 9 8 7 5 4 20 3 2、尾槽 sha 反抽 [$_probe_ts]（九槽值两两不同 ⇒ 错位会被抓，尺=结尾同一条 sed，坑 672）"
N_RD=$(printf '%s\n' $REDARMS | grep -c .)
say "落点 O=$O 被测件=$P seam件=$TR 面件=$F 面号=$FACE 期望条数=$WANT（尺=面文件 ssh197/ 实计 $N_CHECK；分组 $G0/$G1/$G2/$G3/$G4/$G5；红臂声明 $N_RD 条）"

cp -p "$P" "$BK"; cp -p "$F" "$BKF"
chown zen:zen "$BK" "$BKF"
SHA_P0=$(hex12 "$P") || die "起点 ssh.cj 的 sha12 取形失败（$P）"
SHA_F0=$(hex12 "$F") || die "起点面件 197A 的 sha12 取形失败（$F）"
SHA_TR0=$(hex12 "$TR") || die "起点 transport.cj 的 sha12 取形失败（$TR）"
say "起点 sha12（尺=sha256sum|cut -c1-12）ssh=$SHA_P0 face197=$SHA_F0 transport=$SHA_TR0"

mkdir -p "$O/run197a.prev"
for f in "$O"/teeth197a.T*.ok "$O"/teeth197a.T*.red; do
  [ -e "$f" ] || continue
  mv -f "$f" "$O/run197a.prev/$(basename "$f").$(date +%s)" || die "旧读数归档失败：$f"
done
PROBE="$O/teeth197a.PROBE.ok"
printf 'PROBE\n' > "$PROBE" || die "合格标记写不下去（$PROBE）"
[ -s "$PROBE" ] || die "标记落下去是零字节而判定行按 [ -s ] 计数 ⇒ 口径相反，五臂会全被判成不合格（坑 643）"
rm -f "$PROBE"

restore_clean() {
  cp -p "$BK" "$P"; cp -p "$BKF" "$F"
  chown zen:zen "$P" "$F"
}
DONE=0
restore() {
  local rc=$?
  [ "$DONE" = 1 ] || say "[RESTORE] 异常退出 rc=$rc，仍执行还原（坑 561）"
  restore_clean
  local b v st sf sr out
  b=$(run "cd $MM && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
  v=$(run "cd $VF && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
  say "[RESTORE] 重建 success 行数 main=$b verify=$v（两值都须为 1，坑 469）"
  st=$(hex12 "$P") || { say "[RESTORE] FATAL 现盘 ssh.cj 的 sha12 取形失败 ⇒ 无从比对（坑 655）"; return; }
  sf=$(hex12 "$F") || { say "[RESTORE] FATAL 现盘面件 197A 的 sha12 取形失败 ⇒ 无从比对（坑 655）"; return; }
  say "[RESTORE] sha12 ssh=$st face197=$sf（须等于起点 $SHA_P0 / $SHA_F0）"
  [ "$st" = "$SHA_P0" ] && [ "$sf" = "$SHA_F0" ] || say "[RESTORE] FATAL sha 与起点不一致 ⇒ 还原没做净"
  # seam 件不在本腿注入面内：它一旦漂动，说明某臂的注入外溢（python 只按 $P/$F 写盘，这里兜底）。
  sr=$(hex12 "$TR") || { say "[RESTORE] FATAL 现盘 transport.cj 的 sha12 取形失败 ⇒ 无从比对（坑 655）"; return; }
  if [ "$sr" = "$SHA_TR0" ]; then
    say "[RESTORE] transport.cj sha12 未动（本腿只注入 ssh.cj）实测 $sr == 起点 $SHA_TR0"
  else
    say "[RESTORE] FATAL transport.cj 现盘 $sr ≠ 起点 $SHA_TR0 ⇒ 注入外溢到 seam 件（坑 638）"
  fi
  # timeout 必须在 runuser 的内层串里（坑 684）：外层包 shell 函数会得到空输出＝假绿。
  out=$(run "cd $VF && VERIFY_ONLY=$FACE timeout 300 ./target/release/bin/main 2>&1" | sed 's/\x1b\[[0-9;]*m//g')
  say "[RESTORE] 还原后复跑 $FACE：$(echo "$out" | grep -E '^pass=' | tail -1) $(echo "$out" | grep -E '^RESULT' | tail -1)（须 pass=$WANT fail=0）"
  [ "$DONE" = 1 ] || say "TEETH197A: NEEDS-LOOK（收尾未通过，红因见上方 FATAL 行，坑 561）"
}
trap restore EXIT

# ---- 注入器（python 只按锚点改，锚不唯一即退码 2 ⇒ 臂判 BUILD-FAIL 而不是静默没落点）----
inject() {
  # 臂间隔离：注入前一律先还原。上一臂若在 run_arm 中途 return 1 就没走到 restore_clean，
  # 它的形状会叠到下一臂上（批 194 正式腿第一轮实测：T5 的注入痕带进 T6 与 T4，各多红两条）。
  restore_clean
  MODE=$1 python3 - "$P" "$F" <<'PY'
import os, sys
mode = os.environ["MODE"]
p, f = sys.argv[1], sys.argv[2]
MARK = "TEETH197A " + mode

SWAP_FALSE = "                    swapIn = false\n"
FAST = ("            if (!s.IsClosed()) {\n"
        "                return (Some(s), None)\n"
        "            }\n")
STORE_IN = ("            if (swapIn) {\n"
            "                session.store(sOpt)\n"
            "            }\n")
# 锚必须与 STORE_IN 首尾相接：STORE_IN 已含收尾的 "            }\n"，此处再带一次就是重复行
# ⇒ 锚在盘上根本不存在（批 194 第一轮实测 count=0，且因退出码被 chown 吞掉而静默在原形上跑成零红）。
LOCKWIN = "        } finally {\n"
CLOSE_OUT = ("        // 冗余那条必须在锁外关：Close() 里有 conn 写，抱着 sessMux 关就又回到持锁跨网络。\n"
             "        if (let Some(lc) <- loser) {\n"
             "            lc.Close()\n"
             "        }\n")
STORE_NONE = "            session.store(None<ssht.SshSession>)\n"
THROW_LINE = '            throw Exception("${addrV} ssh dial ${target} error: ${e2.getOrThrow().message}")\n'
DROP_SIG = "    private func dropSession(): Unit {\n"

def patch(path, old, new, mode, need_mark=True):
    s = open(path).read()
    if s.count(old) != 1:
        print("FATAL %s 锚点不唯一 count=%d（锚前 40 字=%r）" % (mode, s.count(old), old[:40])); sys.exit(2)
    if need_mark and MARK not in new:
        print("FATAL %s 注入串缺标记痕（%s）" % (mode, MARK)); sys.exit(2)
    open(path, "w").write(s.replace(old, new))
    print("inject %s -> %s @line %d" % (mode, os.path.basename(path), s[:s.index(old)].count("\n") + 1))

if mode == "T1":
    # swapIn 恒真：装配失败那条不再被认成 loser ⇒ 槽被覆盖、loser 不关
    patch(p, SWAP_FALSE, "                    swapIn = true // " + MARK + " 装配失败也覆盖槽（loser 恒空）\n", mode)
elif mode == "T2":
    # 废掉快路径的活/死判定 ⇒ 有活会话也不复用
    patch(p, FAST, "            if (false) { // " + MARK + " 废复用早退\n"
                   "                return (Some(s), None)\n"
                   "            }\n", mode)
elif mode == "T3":
    # 两段一次做完：把 loser 的 Close 从锁外搬进锁窗（与 #170 处置方向相反）
    patch(p, STORE_IN + LOCKWIN,
          STORE_IN +
          "            if (let Some(lc) <- loser) {\n"
          "                lc.Close() // " + MARK + " 关会话搬回锁窗内（持锁跨网络）\n"
          "            }\n" + LOCKWIN, mode)
    patch(p, CLOSE_OUT,
          "        // " + MARK + " 锁外那段已搬进锁窗（见上），此处留注释不留语句\n", mode, need_mark=False)
elif mode == "T6":
    # 二次失败不再抛我们那条包装串（c2 此时恒 None ⇒ getOrThrow 抛的是别的串）⇒ 组 1 文案腿红
    patch(p, THROW_LINE,
          "            return NewConn(c2.getOrThrow(), this) // " + MARK + " 二次失败改返回假 conn\n", mode)
elif mode == "T4":
    patch(p, DROP_SIG, "    // " + MARK + " 只加一行注释，判定逻辑一字不动。\n" + DROP_SIG, mode)
elif mode == "T5":
    # 摘槽失效：只关连接不清槽 ⇒ 组 6 的专属牙（与 T2 的"不复用"是两回事）
    patch(p, STORE_NONE, "            // " + MARK + " 不摘槽（只关不清）\n", mode)
else:
    print("FATAL 未知 mode=%s" % mode); sys.exit(2)
PY
  local irc=$?
  chown zen:zen "$P" "$F"
  # 退出码必须原样回传：函数值是末命令的，直接以 chown 收尾会把 python 的 exit 2 吞成 0，
  # "inject X || die" 于是永不触发（批 194 第一轮 T3 就是这么静默跑成"零红＝面没牙"的）。
  return $irc
}

# run_arm <tag> <desc> <期望红条数> <不许塌的位> <必红的位> <期望零红:0/1>
FAILTAG=""
run_arm() {
  local tag=$1 desc=$2 wantn=$3 never=$4 must=$5 zerook=${6:-0}
  local b v out summ pp ff red n m nn cross=""
  while IFS= read -r m; do
    [ -n "$m" ] || continue
    while IFS= read -r nn; do
      [ -n "$nn" ] || continue
      case "$m" in *"$nn"*) cross="$cross [must:$m 命中 never:$nn]";; esac
      case "$nn" in *"$m"*) cross="$cross [never:$nn 命中 must:$m]";; esac
    done <<E_NEVER
$never
E_NEVER
  done <<E_MUST
$must
E_MUST
  if [ -n "$cross" ]; then
    say "$tag: FATAL must∩never 非空 ⇒ 本臂永不合格（坑 640）：$cross"
    FAILTAG="$FAILTAG $tag"; return 1
  fi
  b=$(run "cd $MM && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
  [ "$b" = 1 ] || { say "$tag: BUILD-FAIL main=$b（$desc）"; FAILTAG="$FAILTAG $tag"; return 1; }
  v=$(run "cd $VF && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
  [ "$v" = 1 ] || { say "$tag: BUILD-FAIL verify=$v（$desc）"; FAILTAG="$FAILTAG $tag"; return 1; }
  out=$(run "cd $VF && VERIFY_ONLY=$FACE timeout 300 ./target/release/bin/main 2>&1" | sed 's/\x1b\[[0-9;]*m//g')
  summ=$(echo "$out" | grep -E '^pass=' | tail -1)
  echo "$out" | grep -qE '^RESULT' || { say "$tag: FATAL 无判定行（跑挂了 / 面没执行）$summ ⇒ 本臂红集合作废，不记零红（坑 684）"; FAILTAG="$FAILTAG $tag"; return 1; }
  echo "$summ" | grep -qE "^pass=[0-9]+ fail=[0-9]+$" || { say "$tag: FATAL 判定行畸形：[$summ]"; FAILTAG="$FAILTAG $tag"; return 1; }
  pp=$(echo "$summ" | sed -E 's/^pass=([0-9]+) fail=([0-9]+)$/\1/'); ff=$(echo "$summ" | sed -E 's/^pass=([0-9]+) fail=([0-9]+)$/\2/')
  [ "$pp" = "$summ" ] && { say "$tag: FATAL 判定行抽取没命中（[$summ]）"; FAILTAG="$FAILTAG $tag"; return 1; }
  [ $((pp + ff)) -eq "$WANT" ] || { say "$tag: FATAL 恒等式不成立 $summ（须 pass+fail==$WANT）"; FAILTAG="$FAILTAG $tag"; return 1; }
  red=$(echo "$out" | grep -E '^FAIL' | sed -E 's/^FAIL[[:space:]]*:?[[:space:]]*//' | sort)
  n=$(printf '%s\n' "$red" | grep -c .)
  printf '%s\n' "$red" > "$O/teeth197a.$tag.red"
  [ "$ff" = "$n" ] || { say "$tag: FATAL 两处红计数不一致：判定行 fail=$ff 而 .red 实计 $n 行（坑 648②）"; FAILTAG="$FAILTAG $tag"; return 1; }
  say "$tag: desc=$desc $summ 红条数=$n（尺=同名 .red 的 grep -c .；字面预期 $wantn）"
  printf '%s\n' "$red" | sed 's/^/    红: /' | tee -a "$LOG"
  if [ "$zerook" = 1 ]; then
    [ "$n" = 0 ] || { say "$tag: NEEDS-LOOK 注释诱饵臂竟红 $n 条 ⇒ 面把无谓变动也放大成红（坑 489）"; FAILTAG="$FAILTAG $tag"; return 1; }
  else
    [ "$n" -ge 1 ] || { say "$tag: NEEDS-LOOK 红集合为空 ⇒ 该判定没被这张面钉住（面没牙）"; FAILTAG="$FAILTAG $tag"; return 1; }
  fi
  [ "$n" = "$wantn" ] || { say "$tag: NEEDS-LOOK 红条数 $n ≠ 字面预期 $wantn ⇒ 注入串味或面少了独立主张"; FAILTAG="$FAILTAG $tag"; return 1; }
  while IFS= read -r m; do
    [ -n "$m" ] || continue
    grep -qxF "$m" "$O/teeth197a.$tag.red" || { say "$tag: NEEDS-LOOK 必红判据没红 -> $m"; FAILTAG="$FAILTAG $tag"; return 1; }
  done <<EOF
$must
EOF
  while IFS= read -r m; do
    [ -n "$m" ] || continue
    if grep -qxF "$m" "$O/teeth197a.$tag.red"; then
      say "$tag: NEEDS-LOOK 不许塌的位塌了 -> $m"; FAILTAG="$FAILTAG $tag"; return 1
    fi
  done <<EOF
$never
EOF
  restore_clean
  printf 'OK %s %s\n' "$tag" "$(date +%T)" > "$O/teeth197a.$tag.ok"
  [ -s "$O/teeth197a.$tag.ok" ] || { say "$tag: FATAL 合格标记零字节（坑 643）"; FAILTAG="$FAILTAG $tag"; return 1; }
  say "$tag: OK（$desc）"
  return 0
}

PREMISE='ssh197/premise-ports
ssh197/premise-news-ok
ssh197/premise-seam-default-none'
OKTWO='ssh197/ok-first-dial
ssh197/ok-conn-close-not-session-close'
CONC='ssh197/conc-barrier
ssh197/conc-all-dial-out
ssh197/conc-two-losers-closed
ssh197/conc-winner-carries-all'
ORDER='ssh197/order-two-closes-in-flight
ssh197/order-dial-completes-while-closing
ssh197/order-closes-settled'
REBUILD='ssh197/rebuild-after-isclosed
ssh197/rebuild-installed
ssh197/rebuild-does-not-close-stale'
CLOSE='ssh197/close-drops-session
ssh197/close-idempotent-empty-slot
ssh197/close-then-rebuild'

say "== 六臂开跑（每臂：注入 -> 两工程重建 -> 跑 $FACE -> 三关 -> 还原）；红臂 T1/T2/T3/T5/T6，诱饵臂 T4 =="

# T1 swapIn 恒真 ⇒ 恰红组 4 的两条"谁赢了"腿 + 组 5 三条；**conc-barrier / conc-all-dial-out 不红**
#   （批 194 正式腿第一轮实测抓出来的：swapIn=true 只是让槽被后来者覆盖，四条连接照样各自拨号、
#    栅栏照样齐 ⇒ 那两条主张的不是"谁装进槽"，把它们列进必红等于让臂表去测空气，红因是名单不是形状）
inject T1 || die "T1 注入失败"
run_arm T1 "swapIn 恒真（覆盖槽 + loser 恒空）" "$WANT_T1" \
  "$PREMISE
ssh197/ctrl-handshake-fails
$OKTWO
ssh197/ok-reuse-early-return
$REBUILD
$CLOSE
ssh197/conc-barrier
ssh197/conc-all-dial-out" \
  "ssh197/conc-two-losers-closed
ssh197/conc-winner-carries-all
$ORDER" 0 || true

# T2 废复用 ⇒ 恰红组 2 的复用条 + rebuild-installed + 组 6 两条；组 3/4/5 不塌
inject T2 || die "T2 注入失败"
run_arm T2 "快路径活/死判定废掉（有活会话也不复用）" "$WANT_T2" \
  "$PREMISE
ssh197/ctrl-handshake-fails
$OKTWO
ssh197/rebuild-after-isclosed
ssh197/rebuild-does-not-close-stale
$CONC
$ORDER
ssh197/close-drops-session" \
  "ssh197/ok-reuse-early-return
ssh197/rebuild-installed
ssh197/close-idempotent-empty-slot
ssh197/close-then-rebuild" 0 || true

# T3 Close 搬回锁窗 ⇒ **只有组 5 的次序两条**红（组 4 四条不塌，那边 closeHoldMs=0）
inject T3 || die "T3 注入失败"
run_arm T3 "loser 的 Close 从锁外搬进锁窗（持锁跨网络）" "$WANT_T3" \
  "$PREMISE
ssh197/ctrl-handshake-fails
$OKTWO
ssh197/ok-reuse-early-return
$REBUILD
$CONC
ssh197/order-closes-settled
$CLOSE" \
  "ssh197/order-two-closes-in-flight
ssh197/order-dial-completes-while-closing" 0 || true

# T5 摘槽失效 ⇒ 组 6 的专属牙（批 197b 扫测实测红两条：close-idempotent-empty-slot + close-then-rebuild；
# 组 1/2/3/4/5 与 close-drops-session 不许塌）
inject T5 || die "T5 注入失败"
run_arm T5 "dropSession 只关连接不清槽" "$WANT_T5" \
  "$PREMISE
ssh197/ctrl-handshake-fails
$OKTWO
ssh197/ok-reuse-early-return
$REBUILD
$CONC
$ORDER
ssh197/close-drops-session" \
  "ssh197/close-idempotent-empty-slot
ssh197/close-then-rebuild" 0 || true

# T6 二次失败改返回 ⇒ 组 1 的专属牙（只红 ctrl-handshake-fails，钉"上抛的必须是我们的串"）
inject T6 || die "T6 注入失败"
run_arm T6 "DialContext 二次失败的 throw 改 return 假 conn" "$WANT_T6" \
  "$PREMISE
$OKTWO
ssh197/ok-reuse-early-return
$REBUILD
$CONC
$ORDER
$CLOSE" \
  "ssh197/ctrl-handshake-fails" 0 || true

# T4 注释诱饵：语义一字未动 ⇒ 必须零红
inject T4 || die "T4 注入失败"
run_arm T4 "只加一行注释（诱饵，不许红）" 0 \
  "$PREMISE" \
  "" 1 || true

# ---- 红集合两两不同（只比五条红臂；T4 零红集是另一把尺，不参与互异）----
say "== 红集合互异性（分子=同名 .red 的 sha256-12 去重实测，分母=REDARMS 声明实测）=="
RS=""
MISS=0
for t in $REDARMS; do
  [ -s "$O/teeth197a.$t.red" ] || { say "  FATAL 缺 $t 的红集合文件或零字节（臂没走完？）"; MISS=1; }
  RS="$RS $(sha256sum "$O/teeth197a.$t.red" | cut -c1-12)"
done
say "  $N_RD 臂红集 sha12 序（尺=同名 .red 文件）：$RS"
NU=$(printf '%s\n' $RS | sort -u | grep -c .)
[ "$MISS" = 0 ] || die "红集合互异性腿缺文件"
[ "$NU" = "$N_RD" ] || die "$N_RD 条红臂红集合只有 $NU 种 ⇒ 有两条臂其实由同一处判定供养，注入没分开"
say "  红集合互异性 $NU/$N_RD 通过（现取，尺=同名 .red 的 sha256-12 去重）"

N_ARM=$(printf '%s\n' $ARMS | grep -c .)
NK=$(ls "$O"/teeth197a.T[0-9].ok 2>/dev/null | wc -l | tr -d ' ')
say "  合格标记（尺=本轮 \$O/teeth197a.T[0-9].ok 计数）$NK / 选中臂数（尺=ARMS 列表实测）$N_ARM"
[ "$NK" = "$N_ARM" ] || die "合格臂数 $NK ≠ 选中臂数 $N_ARM ⇒ 有臂没走完（FAILTAG=${FAILTAG:-无}）"

# 还原自证：六臂跑完必须回到起点形，@TS@ 槽填的是**现取的还原后 sha12**（不是时刻，坑 662 判定行说假话家族）。
SHA_P_END=$(hex12 "$P") || die "还原后 ssh.cj 的 sha12 取形失败（$P）"
SHA_F_END=$(hex12 "$F") || die "还原后 197A 面件的 sha12 取形失败（$F）"
[ "$SHA_P_END" = "$SHA_P0" ] || die "还原后 ssh.cj sha12=$SHA_P_END ≠ 起点 $SHA_P0 ⇒ 产品树留了半成品，本腿作废"
[ "$SHA_F_END" = "$SHA_F0" ] || die "还原后面件 sha12=$SHA_F_END ≠ 起点 $SHA_F0 ⇒ 面被注入过没还原，本腿作废"
JLINE=$(jline_of "$N_ARM" "$WANT_T1" "$WANT_T2" "$WANT_T3" "$WANT_T5" "$WANT_T6" "$WANT" "$NU" "$N_RD" "$SHA_P_END")
say "$JLINE"
grep -q '^TEETH197A: OK ' "$LOG" || { echo "FATAL 判定行没落盘（坑 561/580）LOG=$LOG"; exit 1; }
RB=$(grep -m1 '^TEETH197A: OK ' "$LOG" | sed -nE "$JEXT")
[ -n "$RB" ] || die "判定行反抽失败（整行锚定不匹配）⇒ 文案与尺子脱钩（坑 648②）：$(grep -m1 '^TEETH197A: OK ' "$LOG")"
read -r bN bT1 bT2 bT3 bT5 bT6 bW bNU bRD <<<"$RB"
bTS=$(grep -m1 '^TEETH197A: OK ' "$LOG" | sed -nE "$JEXTB")
[ "$bTS" = "$SHA_P0" ] || die "判定行的还原 sha12 [$bTS] ≠ 起点 [$SHA_P0]（尺=尾槽整行锚定）⇒ 尾槽在说谎（坑 662）"
[ "$bN" = "$N_ARM" ] || die "反抽臂数 $bN ≠ 现取 $N_ARM（坑 662）"
[ "$bW" = "$WANT" ] || die "反抽恒等式基数 $bW ≠ 面条数现取 $WANT（坑 662）"
[ "$bNU" = "$NU" ] || die "反抽互异分子 $bNU ≠ 本腿实测 $NU（坑 662）"
[ "$bRD" = "$N_RD" ] || die "反抽互异分母 $bRD ≠ REDARMS 声明实测 $N_RD（坑 197 口径）"
for pair in "T1 $bT1 $(wc -l < "$O/teeth197a.T1.red")" "T2 $bT2 $(wc -l < "$O/teeth197a.T2.red")" "T3 $bT3 $(wc -l < "$O/teeth197a.T3.red")" "T5 $bT5 $(wc -l < "$O/teeth197a.T5.red")" "T6 $bT6 $(wc -l < "$O/teeth197a.T6.red")"; do
  read -r pt pv pvv <<<"$pair"
  [ "$pv" = "$pvv" ] || die "$pt 判定行写 $pv 而盘上 .red 实计 $pvv 行（坑 662/668）"
done
say "反抽自证：臂数、五臂红条数、互异两侧逐一对齐判定行↔盘上 .red（现取尺=wc -l）"
DONE=1
exit 0
