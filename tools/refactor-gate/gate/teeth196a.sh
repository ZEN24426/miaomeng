#!/bin/bash
# 批 193 面有牙反证（196A / 挂账 #176）：证明「outbound.Ssh 会话生命周期」这张面不是恒绿。
#
# 被测件：$MM/src/adapter/outbound/ssh.cj 的 ensureSession / dialOnce / DialContext / Close（批 186 #170 的形状件）。
# 面件：$VF/src/t_sshsess196.cj（12 条 = 分组尺 3/4/2/3，恒等式基数由面文件实计撞平）。
#
# 本腿的形状依据（与工单 stage/SSH-196.md §3 的差别要写清楚，别再照抄）：
#   工单 §3 的 R3 期望"删掉 :67 的 !s.IsClosed() ⇒ 组 2 计数由 4 变 2"，而 §4.2 自己写明
#   "IsClosed() 为真后的重建要成功会话在先 ⇒ 不建腿"——两条互相打架：失败路径上槽**恒空**，
#   删掉该判定压根走不到（坑 638 的"注入静默没落点"）。故本腿把它降级成 **R5 落点探针**：
#   照样注入、照样跑，但**只记录读数、不进恒等式臂表、不拿它记绿**。零红即等于
#   "工单 §3 R3 不成立 ⇒ 这一格仍只由 ssh.cj 行号对照供养 ⇒ #176 不闭账"，这条结论入记录件。
#
# 四臂与期望红集合（判据名见 t_sshsess196.cj，红集合逐臂钉死且两两不同）：
#   R1 kill-early-return（删 dialOnce 的 `if (se.isSome()) { return (None, se) }`）⇒ 红 8 条：
#      组 1 四条（异常种类变成 Option.getOrThrow 的 None 串，前缀与内层串一起丢）
#      + 组 2 两条（少一轮 dialOnce ⇒ 计数 4→2）+ close-then-redial（2→1）+ close-keeps-proxyinfo。
#      这一臂就是「失败即上抛这条主张有牙」的主证腿。
#   R2 fake-conn（把 :160 的 throw 换成 `return NewConn(c1.getOrThrow(), this)`）⇒ 红 6 条：
#      组 1 四条 + count-banner-sink + close-keeps-proxyinfo，而三条**计数**腿里
#      count-close-sink / close-then-redial 不塌（两轮 dialOnce 与抛异常都在，只是丢了我们这条串）
#      ⇒ 钉的是"二次失败必须抛**我们这条**异常"这一端口语义，与 R1 可区分。
#   R3 extra-retry（在 :158 前多插一轮 dialOnce）⇒ **恰红三条计数腿**（4→6、4→6、2→3），
#      组 1 四条不塌（文案一字未改）⇒ 这一臂单独钉"失败后只重试一次"的两轮形状。
#   R4 comment-only（只在 :130 那行上面加一行注释）⇒ **必须零红**（坑 489 的注释诱饵腿）。
#
# 每臂三关（坑 489/622）：①必红判据全在红集合里；②组 0 三条前提 + 该臂「不许塌」清单逐条不塌；
#   ③恒等式 pass+fail==$WANT 且 R1/R2/R3 fail>=1、R4 fail==0。$WANT 由面文件实计撞一次（坑 648①）。
# 臂间另核：三条红臂的红集合两两不同（同集 ⇒ 由同一处判定供养，注入没分开）。
# 收尾 restore：还原两件、两工程重建 success=1、sha12 与起点一致、复跑 pass=$WANT fail=0。
#
# 纪律：坑 435/563 本腿会把产品树临时改形，跑前必须确认没有套跑/入树/NC 在飞；
#   坑 529 root 启动、构建与跑测一律 zen 经 runuser；坑 528 还原件已存在即 ABORT；
#   坑 536 待改件零字节即 FATAL；坑 640 must∩never 非空即 FATAL；坑 643 标记口径开跑自检；
#   坑 655 sha12=sha256sum|cut -c1-12 且计数带尺名；坑 656 落点自证（沙箱跑请同行前缀赋值 G=…）；
#   坑 648① 臂数由 ARMS 实测计数、不写死；坑 662/668 判定行反抽自证（模板与尺子单一出处）；
#   坑 664g 判定行尾槽一律值形枚举（LC_ALL=C 下字符类按字节取补）；坑 561/580 判定行逐行 tee + 落盘验；
#   坑 469 只认 cjpm build success 恰 1；源码不留字面反引号（坑 619）。
set -u
export LC_ALL=C
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

G=${G:-/home/zen/cjtmp/gate}
O=$G/out
MM=${MM:-/home/zen/MiaoMeng/miaomeng}
VF=${VF:-/home/zen/MiaoMeng/verify}
P=$MM/src/adapter/outbound/ssh.cj
F=$VF/src/t_sshsess196.cj
BK=$O/ssh.cj.post192
BKF=$O/t_sshsess196.cj.post192
WANT=${WANT:-12}
FACE=${FACE:-196A}
EXPECT=${TEETH196_EXPECT:-/home/zen/cjtmp}
ARMS='R1 R2 R3 R4'

# ---- 守卫先于任何副作用（坑 179/529/656）：此刻 $LOG 还不存在，FATAL 只能裸 echo ----
[ "$(id -u)" = 0 ] || { echo "FATAL 本腿必须以 root 启动（内部 runuser 到 zen 调 cjpm），uid=$(id -u)"; exit 1; }
case "$O" in
  "$EXPECT"/*) : ;;
  *) echo "FATAL 落点越界（坑 656）O=$O 不在前缀 $EXPECT 内；沙箱跑请同行前缀赋值 G=/tmp/… 或 TEETH196_EXPECT=/tmp"; exit 1 ;;
esac
[ -s "$P" ] && [ -s "$F" ] || { echo "FATAL 待改件零字节或缺件（坑 536）ssh=$([ -s "$P" ] && echo 有 || echo 无) face=$([ -s "$F" ] && echo 有 || echo 无)"; exit 1; }
[ -f "$BK" ] && { echo "ABORT：$BK 已存在（坑 528 不覆盖还原件）"; exit 1; }
[ -f "$BKF" ] && { echo "ABORT：$BKF 已存在（坑 528 不覆盖还原件）"; exit 1; }
rm -f "$O"/teeth196a.R*.ok "$O"/teeth196a.R*.red "$O"/teeth196a.R5.probe

# 注入锚唯一性闸（坑 638）：四个 src 锚 + 一个探针锚，任一不唯一 ⇒ 注入没落点而臂照样"绿"。
N_ANCH_EARLY=$(grep -cF '        if (se.isSome()) { return (None, se) }' "$P")
N_ANCH_THROW=$(grep -cF '            throw Exception("${addrV} ssh dial ${target} error: ${e2.getOrThrow().message}")' "$P")
N_ANCH_RETRY2=$(grep -cF '        let (c2, e2) = dialOnce(ctx, target)' "$P")
N_ANCH_ONCE=$(grep -cF '        let (sOpt, se) = ensureSession(ctx)' "$P")
N_ANCH_ISCLOSED=$(grep -cF '            if (!s.IsClosed()) {' "$P")
# 两行锚（R3 用）不能用 grep 多行 -F 验：grep 会把 pattern 的每一行当成**独立**串，
# 于是 dropSession() 的 3 次命中会污染计数 ⇒ 这里只验两行锚里唯一的那一行，
# 两行整体唯一性交给 python patch（count!=1 即退码 2 ⇒ 臂判 BUILD-FAIL，不会静默没落点）。
N_ANCH_DROP2=$(grep -cF '        let (c2, e2) = dialOnce(ctx, target)' "$P")
if [ "$N_ANCH_EARLY" != 1 ] || [ "$N_ANCH_THROW" != 1 ] || [ "$N_ANCH_RETRY2" != 1 ] || [ "$N_ANCH_ONCE" != 1 ] || [ "$N_ANCH_ISCLOSED" != 1 ] || [ "$N_ANCH_DROP2" != 1 ]; then
  echo "FATAL 注入锚不唯一（坑 638）early=$N_ANCH_EARLY throw=$N_ANCH_THROW retry2=$N_ANCH_RETRY2 once=$N_ANCH_ONCE isclosed=$N_ANCH_ISCLOSED drop2=$N_ANCH_DROP2（须全 1）⇒ 先对齐被测件形状再来跑"
  exit 1
fi
# 面条数与恒等式基数对齐（坑 648①：$WANT 可传，但必须先与面文件实计数撞一次）。
N_CHECK=$(grep -c 'check("ssh196/' "$F")
[ "$N_CHECK" = "$WANT" ] || { echo "FATAL 恒等式基数写死：WANT=$WANT 而面文件 check(ssh196/ 实计 $N_CHECK 条（坑 648①）"; exit 1; }
# 分组尺（3/4/2/3）就地撞一次：面文件的组前缀计数必须与工单 §2 一致，否则下面的 must/never 名单在测空气。
G0=$(grep -c 'check("ssh196/premise' "$F"); G1=$(grep -c 'check("ssh196/fail-' "$F")
G2=$(grep -c 'check("ssh196/count-' "$F"); G3=$(grep -c 'check("ssh196/close-' "$F")
[ "$G0$G1$G2$G3" = "3423" ] || { echo "FATAL 分组尺不符 3/4/2/3：现取 组0=$G0 组1=$G1 组2=$G2 组3=$G3（尺=面文件按组前缀 grep -c）"; exit 1; }
if grep -q 'TEETH196A' "$P" || grep -q 'TEETH196A' "$F"; then
  echo "FATAL 待改件里已有 TEETH196A 注入痕（上一轮没还原？）⇒ 本轮读数会串味（坑 563）"
  exit 1
fi

# 互斥闸（坑 435/563）：只认真在跑的腿（锚定解释器+脚本名 / 跑测二进制 argv 结尾 / cjpm 进程）。
MYPG=$(ps -o pgid= -p $$ | tr -d ' ')
pids_of(){ pgrep -f "$1" 2>/dev/null | while read -r p; do
             g=$(ps -o pgid= -p "$p" 2>/dev/null | tr -d ' '); [ -z "$g" ] && continue
             [ "$g" = "$MYPG" ] && continue; printf '%s\n' "$p"; done; }
BUSY=$( { pids_of '(^|[[:space:]]/|[[:space:]])(bash|sh|python3)([[:space:]]+[^[:space:]]+)*[[:space:]]+[^[:space:]]*(step|close|nc|teeth|art|rebase)[0-9]+[a-z]*\.sh([[:space:]]|$)'
          pids_of 'target/release/bin/main$'
          pids_of '(^|[[:space:]])(runuser[[:space:]]+-[[:space:]]+zen[[:space:]]+--)?bash[[:space:]]+-c[[:space:]].*cjpm[[:space:]]+build'
          pgrep -x cjpm 2>/dev/null; } | sort -u | tr '\n' ' ')
if [ -n "${BUSY// }" ]; then
  echo "ABORT：疑似有套跑/入树/NC 腿在飞（坑 435/563），本腿要临时改形产品树 pids=$(echo $BUSY)"
  for p in $BUSY; do printf '    %s\n' "$(tr '\0' ' ' < /proc/$p/cmdline 2>/dev/null | cut -c1-150)"; done
  exit 1
fi
exec 9>/tmp/teeth196a.lock
flock -n 9 || { echo "FATAL 已有另一条 teeth196a 持锁 ⇒ 坑 435"; exit 1; }

mkdir -p "$O"
LOG=$O/teeth196a.log
: > "$LOG"
say(){ printf '%s\n' "$*" | tee -a "$LOG"; }
die(){ say "FATAL $*"; exit 1; }

# ---- 判定行模板与反抽尺：单一出处，开局先自校（坑 672/662）----
# 红条数三条（8/6/3）留**字面预期**而非插值实测：插值实测会让反抽两侧同刻同源＝恒真（坑 668），
# 字面预期才与盘上 .red 实计构成独立对照。R5 是记录性观测，**不进判定行**（没有独立预期可撞）。
JTMPL='TEETH196A: OK 臂数 @N@ 全部合格（R1 删早退红 8 条 / R2 假conn红 6 条 / R3 多一轮重试红 3 条 / R4 注释诱饵零红）+ 恒等式逐臂 pass+fail==@W@ + 三臂红集合互异 3/3 + R5 落点探针已跑（读数见上，记录性观测）+ 还原后 sha12 与起点同值 @TS@'
JEXT='s/^TEETH196A: OK 臂数 ([0-9]+) .*R1 删早退红 ([0-9]+) 条 \/ R2 假conn红 ([0-9]+) 条 \/ R3 多一轮重试红 ([0-9]+) 条.*pass\+fail==([0-9]+) .*/\1 \2 \3 \4 \5/p'
hex12(){ local v
  v=$(sha256sum "$1" | cut -c1-12) || return 1
  case "$v" in ????????????) : ;; *) echo "hex12 取到长度 ${#v}（须 12）值=[$v] 件=$1（尺=sha256sum|cut -c1-12）" >&2; return 2 ;; esac
  case "$v" in *[!0-9a-f]*) echo "hex12 取到 [$v] 含非 16 进制字符 件=$1（坑 655）" >&2; return 2 ;; esac
  printf '%s\n' "$v"; }
jline_of(){ sed -e "s/@N@/$1/" -e "s/@W@/$2/" -e "s/@TS@/$3/" <<<"$JTMPL"; }
_probe=$(jline_of 4 12 00:00:00)
_got=$(sed -nE "$JEXT" <<<"$_probe")
[ "$_got" = "4 8 6 3 12" ] || die "判定行反抽尺开局自校不过：样板行抽出 [$_got]（期望 4 8 6 3 12）⇒ 尺子与文案模板脱钩，四臂不配开跑（坑 672/648②）"
say "  判定行反抽尺自校：样板行反抽 [$_got] == 期望 4 8 6 3 12（尺=结尾同一条 sed，坑 672）"
say "落点 O=$O 被测件=$P 面件=$F 面号=$FACE 期望条数=$WANT（尺=面文件 check(ssh196/ 实计 $N_CHECK；分组 $G0/$G1/$G2/$G3）"

cp -p "$P" "$BK"; cp -p "$F" "$BKF"
chown zen:zen "$BK" "$BKF"
SHA_P0=$(hex12 "$P") || die "起点 ssh.cj 的 sha12 取形失败（$P）"
SHA_F0=$(hex12 "$F") || die "起点面件 196A 的 sha12 取形失败（$F）"
say "起点 sha12（尺=sha256sum|cut -c1-12）ssh=$SHA_P0 face196=$SHA_F0"

mkdir -p "$O/run196a.prev"
for f in "$O"/teeth196a.R*.ok "$O"/teeth196a.R*.red; do
  [ -e "$f" ] || continue
  mv -f "$f" "$O/run196a.prev/$(basename "$f").$(date +%s)" || die "旧读数归档失败：$f"
done
PROBE="$O/teeth196a.PROBE.ok"
printf 'PROBE\n' > "$PROBE" || die "合格标记写不下去（$PROBE）"
[ -s "$PROBE" ] || die "标记落下去是零字节而判定行按 [ -s ] 计数 ⇒ 口径相反，四臂会全被判成不合格（坑 643）"
rm -f "$PROBE"

restore() {
  local rc=$?
  [ "$DONE" = 1 ] || say "[RESTORE] 异常退出 rc=$rc，仍执行还原（坑 561）"
  cp -p "$BK" "$P"; cp -p "$BKF" "$F"
  chown zen:zen "$P" "$F"
  local b v
  b=$(run "cd $MM && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
  v=$(run "cd $VF && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
  say "[RESTORE] 重建 success 行数 main=$b verify=$v（两值都须为 1，坑 469）"
  local st sf
  st=$(hex12 "$P") || { say "[RESTORE] FATAL 现盘 ssh.cj 的 sha12 取形失败 ⇒ 无从比对（坑 655）"; return; }
  sf=$(hex12 "$F") || { say "[RESTORE] FATAL 现盘面件 196A 的 sha12 取形失败 ⇒ 无从比对（坑 655）"; return; }
  say "[RESTORE] sha12 ssh=$st face196=$sf（须等于起点 $SHA_P0 / $SHA_F0）"
  [ "$st" = "$SHA_P0" ] && [ "$sf" = "$SHA_F0" ] || say "[RESTORE] FATAL sha 与起点不一致 ⇒ 还原没做净"
  local out
  out=$(run "cd $VF && VERIFY_ONLY=$FACE timeout 300 ./target/release/bin/main 2>&1" | sed 's/\x1b\[[0-9;]*m//g')
  say "[RESTORE] 还原后复跑 $FACE：$(echo "$out" | grep -E '^pass=' | tail -1) $(echo "$out" | grep -E '^RESULT' | tail -1)（须 pass=$WANT fail=0）"
  [ "$DONE" = 1 ] || say "TEETH196A: NEEDS-LOOK（收尾未通过，红因见上方 FATAL 行，坑 561）"
}
DONE=0
trap restore EXIT

# ---- 注入器（python 只按锚点改，锚不唯一即退码 2 ⇒ 臂判 BUILD-FAIL 而不是静默没落点）----
inject() {
  MODE=$1 python3 - "$P" "$F" <<'PY'
import os, sys
mode = os.environ["MODE"]
p, f = sys.argv[1], sys.argv[2]
MARK = "TEETH196A " + mode

EARLY = "        let (sOpt, se) = ensureSession(ctx)\n        if (se.isSome()) { return (None, se) }\n"
THROW = '            throw Exception("${addrV} ssh dial ${target} error: ${e2.getOrThrow().message}")\n'
DROP2 = "        dropSession()\n        let (c2, e2) = dialOnce(ctx, target)\n"
ISCLOSED = "            if (!s.IsClosed()) {\n"

def patch(path, old, new, mode):
    s = open(path).read()
    if s.count(old) != 1:
        print("FATAL %s 锚点不唯一 count=%d" % (mode, s.count(old))); sys.exit(2)
    # 断言先于写盘（坑 676j）：新内容里必须带上注入痕，且不得二次含锚。
    if MARK not in new and mode != "R4b":
        print("FATAL %s 注入串缺标记痕（%s）" % (mode, MARK)); sys.exit(2)
    if s.count(old) > 1:
        print("FATAL %s 锚二次命中" % mode); sys.exit(2)
    open(path, "w").write(s.replace(old, new))
    print("inject %s -> %s @line %d" % (mode, os.path.basename(path), s[:s.index(old)].count("\n") + 1))

if mode == "R1":
    # 删掉"失败即上抛"的早退 ⇒ 后面 sOpt.getOrThrow() 抛 None 串，且少一轮 dialOnce
    patch(p, EARLY,
          "        let (sOpt, se) = ensureSession(ctx) // " + MARK + " 删掉 se 早退判定\n", mode)
elif mode == "R2":
    # 二次失败改成"返回假 conn"（拿 c1 这条注定为 None 的槽）⇒ 我们那条包装串整体丢失
    patch(p, THROW,
          "            return NewConn(c1.getOrThrow(), this) // " + MARK + " 二次失败改返回假 conn\n", mode)
elif mode == "R3":
    # 在第二轮之前多跑一轮 dialOnce ⇒ 每次 DialContext 的连接数由 2 变 3
    patch(p, DROP2,
          "        dropSession()\n"
          "        let (cX, eX) = dialOnce(ctx, target) // " + MARK + " 多插一轮重试（计数由 4 变 6）\n"
          "        let (c2, e2) = dialOnce(ctx, target)\n", mode)
elif mode == "R4":
    patch(p, EARLY,
          "        // " + MARK + " 只加一行注释，语义一字未动\n" + EARLY, mode)
elif mode == "R5":
    # 落点探针：让快路径"槽里有值就复用"（活/死判定废掉）。失败路径上槽恒空 ⇒ 预期无落点。
    patch(p, ISCLOSED,
          "            if (!s.IsClosed() || true) { // " + MARK + " 探针：废掉活/死判定\n", mode)
else:
    print("FATAL 未知 mode=%s" % mode); sys.exit(2)
PY
  chown zen:zen "$P" "$F"
}

# run_arm <tag> <desc> <期望红条数> <不许塌的位> <必红的位> <期望零红:0/1>
FAILTAG=""
run_arm() {
  local tag=$1 desc=$2 wantn=$3 never=$4 must=$5 zerook=${6:-0}
  local b v out red n summ pp ff
  local m nn cross=""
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
  echo "$out" | grep -qE '^RESULT' || { say "$tag: FATAL 无判定行（跑挂了？）$summ"; FAILTAG="$FAILTAG $tag"; return 1; }
  echo "$summ" | grep -qE "pass=[0-9]+ fail=[0-9]+" || { say "$tag: FATAL 判定行畸形：$summ"; FAILTAG="$FAILTAG $tag"; return 1; }
  pp=$(echo "$summ" | sed -E 's/.*pass=([0-9]+).*/\1/'); ff=$(echo "$summ" | sed -E 's/.*fail=([0-9]+).*/\1/')
  [ $((pp + ff)) -eq "$WANT" ] || { say "$tag: FATAL 恒等式不成立 $summ（须 pass+fail==$WANT）"; FAILTAG="$FAILTAG $tag"; return 1; }
  red=$(echo "$out" | grep -E '^FAIL' | sed -E 's/^FAIL[[:space:]]*:?[[:space:]]*//' | sort)
  n=$(printf '%s\n' "$red" | grep -c .)
  printf '%s\n' "$red" > "$O/teeth196a.$tag.red"
  say "$tag: desc=$desc $summ 红条数=$n（尺=本轮 FAIL 行现计；期望 $wantn）"
  printf '%s\n' "$red" | sed 's/^/    红: /' | tee -a "$LOG"
  if [ "$zerook" = 1 ]; then
    [ "$n" = 0 ] || { say "$tag: NEEDS-LOOK 注释诱饵臂竟红 $n 条 ⇒ 面把无谓变动也放大成红（坑 489）"; FAILTAG="$FAILTAG $tag"; return 1; }
  else
    [ "$n" -ge 1 ] || { say "$tag: NEEDS-LOOK 红集合为空 ⇒ 该判定没被这张面钉住（面没牙）"; FAILTAG="$FAILTAG $tag"; return 1; }
  fi
  [ "$n" = "$wantn" ] || { say "$tag: NEEDS-LOOK 红条数 $n ≠ 期望 $wantn ⇒ 注入串味或面少了独立主张"; FAILTAG="$FAILTAG $tag"; return 1; }
  while IFS= read -r m; do
    [ -n "$m" ] || continue
    grep -qF "$m" "$O/teeth196a.$tag.red" || { say "$tag: NEEDS-LOOK 必红判据没红 -> $m"; FAILTAG="$FAILTAG $tag"; return 1; }
  done <<EOF
$must
EOF
  while IFS= read -r m; do
    [ -n "$m" ] || continue
    if grep -qF "$m" "$O/teeth196a.$tag.red"; then
      say "$tag: NEEDS-LOOK 不许塌的位塌了 -> $m"; FAILTAG="$FAILTAG $tag"; return 1
    fi
  done <<EOF
$never
EOF
  restore_clean
  printf 'OK %s %s\n' "$tag" "$(date +%T)" > "$O/teeth196a.$tag.ok"
  [ -s "$O/teeth196a.$tag.ok" ] || { say "$tag: FATAL 合格标记零字节（坑 643）"; FAILTAG="$FAILTAG $tag"; return 1; }
  say "$tag: OK（$desc）"
  return 0
}
restore_clean() {
  cp -p "$BK" "$P"; cp -p "$BKF" "$F"
  chown zen:zen "$P" "$F"
}

NEVER_PREMISE='ssh196/premise-sink-reachable
ssh196/premise-port-distinct
ssh196/premise-news-ok'
G1FOUR='ssh196/fail-no-listener-wrapped
ssh196/fail-dialerr-branch
ssh196/fail-handshake-branch
ssh196/fail-addr-vs-target'

say "== 四臂开跑（每臂：注入 -> 两工程重建 -> 跑 $FACE -> 三关 -> 还原）+ 一条落点探针 =="

# R1 删早退 ⇒ 红 8 条（组 1 四 + 组 2 两 + close-then-redial + close-keeps-proxyinfo）；前提与 close-empty 不许塌
inject R1 || die "R1 注入失败"
run_arm R1 "删 dialOnce 的 se 早退（异常种类变 + 少一轮重试）" 8 \
  "$NEVER_PREMISE
ssh196/close-empty-idempotent" \
  "$G1FOUR
ssh196/count-close-sink
ssh196/count-banner-sink
ssh196/close-then-redial
ssh196/close-keeps-proxyinfo" 0 || true

# R2 二次失败改返回假 conn ⇒ 红 6 条（组 1 四 + count-banner + close-keeps-proxyinfo）；两条计数腿不塌
inject R2 || die "R2 注入失败"
run_arm R2 "二次失败 throw 改 return 假 conn" 6 \
  "$NEVER_PREMISE
ssh196/close-empty-idempotent
ssh196/count-close-sink
ssh196/close-then-redial" \
  "$G1FOUR
ssh196/count-banner-sink
ssh196/close-keeps-proxyinfo" 0 || true

# R3 多插一轮重试 ⇒ 恰红三条计数腿；组 1 四条与文案腿不许塌（钉"只重试一次"的两轮形状）
inject R3 || die "R3 注入失败"
run_arm R3 "DialContext 多跑一轮 dialOnce（4->6、2->3）" 3 \
  "$NEVER_PREMISE
$G1FOUR
ssh196/close-empty-idempotent
ssh196/close-keeps-proxyinfo" \
  "ssh196/count-close-sink
ssh196/count-banner-sink
ssh196/close-then-redial" 0 || true

# R4 注释诱饵：语义一字未动 ⇒ 必须零红
inject R4 || die "R4 注入失败"
run_arm R4 "只加一行注释（诱饵，不许红）" 0 \
  "$NEVER_PREMISE" \
  "" 1 || true

# ---- R5 落点探针（记录性观测：不进恒等式臂表、不拿它记绿）----
say "== R5 落点探针（工单 §3 的 R3：删掉快路径活/死判定在无成功会话时到底有没有落点）=="
inject R5 || die "R5 探针注入失败"
b=$(run "cd $MM && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
[ "$b" = 1 ] || die "R5 探针 main 重建 success 行数 $b ≠ 1（坑 469）"
v=$(run "cd $VF && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
[ "$v" = 1 ] || die "R5 探针 verify 重建 success 行数 $v ≠ 1（坑 469）"
P5=$(run "cd $VF && VERIFY_ONLY=$FACE timeout 300 ./target/release/bin/main 2>&1" | sed 's/\x1b\[[0-9;]*m//g')
S5=$(echo "$P5" | grep -E '^pass=' | tail -1)
echo "$S5" | grep -qE "pass=[0-9]+ fail=[0-9]+" || die "R5 探针判定行畸形：$S5"
N5=$(echo "$S5" | sed -E 's/.*fail=([0-9]+).*/\1/')
echo "$P5" | grep -E '^FAIL' | sed -E 's/^FAIL[[:space:]]*:?[[:space:]]*//' | sort > "$O/teeth196a.R5.probe"
M5=$(wc -l < "$O/teeth196a.R5.probe" | tr -d ' ')
[ "$N5" = "$M5" ] || die "R5 探针读数两处不一致：判定行 fail=$N5 而 .probe 实计 $M5 行（坑 648②）"
say "R5: 探针 $S5｜红条数=$N5（尺=同名 .probe 行数，与判定行互撞）｜$([ "$N5" = 0 ] && echo '零红 ⇒ 工单 §3 的 R3 在本面无落点（槽恒空），该格仍只由行号对照供养 ⇒ #176 不闭账' || echo '有红 ⇒ 工单 §3 的 R3 成立，须把它提为恒等式臂并改判定行')"
restore_clean

# ---- 红集合两两不同（只比三条红臂；R4 零红集与 R5 探针不参与，它们是另一把尺）----
say "== 红集合互异性 =="
RS=""
MISS=0
for t in R1 R2 R3; do
  [ -s "$O/teeth196a.$t.red" ] || { say "  FATAL 缺 $t 的红集合文件（臂没走完？）"; MISS=1; }
  RS="$RS $(sha256sum "$O/teeth196a.$t.red" | cut -c1-12)"
done
say "  三臂红集 sha12 序（尺=同名 .red 文件）：$RS"
NU=$(printf '%s\n' $RS | sort -u | grep -c .)
[ "$MISS" = 0 ] || die "红集合互异性腿缺文件"
[ "$NU" = 3 ] || die "三臂红集合只有 $NU 种（须 3）⇒ 有两条臂其实由同一处判定供养，注入没分开"
say "  红集合互异性 3/3 通过（现取）"

N_ARM=$(printf '%s\n' $ARMS | grep -c .)
NK=$(ls "$O"/teeth196a.R[0-9].ok 2>/dev/null | wc -l | tr -d ' ')
say "  合格标记（尺=本轮 \$O/teeth196a.R[0-9].ok 计数）$NK / 选中臂数（尺=ARMS 列表实测）$N_ARM"
[ "$NK" = "$N_ARM" ] || die "合格臂数 $NK ≠ 选中臂数 $N_ARM ⇒ 有臂没走完（FAILTAG=${FAILTAG:-无}）"

JLINE=$(jline_of "$N_ARM" "$WANT" "$(date +%T)")
say "$JLINE"
grep -q '^TEETH196A: OK ' "$LOG" || { echo "FATAL 判定行没落盘（坑 561/580）LOG=$LOG"; exit 1; }
RB=$(grep -m1 '^TEETH196A: OK ' "$LOG" | sed -nE "$JEXT")
[ -n "$RB" ] || die "判定行反抽失败（整行锚定不匹配）⇒ 文案与尺子脱钩（坑 648②）：$(grep -m1 '^TEETH196A: OK ' "$LOG")"
read -r bN bR1 bR2 bR3 bW <<<"$RB"
[ "$bN" = "$N_ARM" ] || die "反抽臂数 $bN ≠ 现取 $N_ARM（坑 662）"
[ "$bW" = "$WANT" ] || die "反抽恒等式基数 $bW ≠ 面条数现取 $WANT（坑 662）"
for pair in "R1 $bR1 $(wc -l < "$O/teeth196a.R1.red")" "R2 $bR2 $(wc -l < "$O/teeth196a.R2.red")" "R3 $bR3 $(wc -l < "$O/teeth196a.R3.red")"; do
  read -r pt pv pvv <<<"$pair"
  [ "$pv" = "$pvv" ] || die "$pt 判定行写 $pv 而盘上 .red 实计 $pvv 行（坑 662/668）"
done
say "反抽自证：臂数与三臂红条数逐一对齐判定行↔.red 盘（现取尺=wc -l）"
DONE=1
exit 0
