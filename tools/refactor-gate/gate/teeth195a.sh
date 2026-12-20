#!/bin/bash
# 批 192 面有牙反证（195A / 挂账 #68）：证明「/proxies/{name}/delay 的取消时序」这张面不是恒绿。
#
# 被测件：$MM/src/hub/route/proxies.cj 的 renderProxyDelay 尾部（批 192 改动）。
# 面件：$VF/src/t_delay195.cj（20 条 = 分组尺 3/4/3/3/4/3）。
#
# 判定次序先钉死口径（本腿的形状依据，别再改回去）：上游 hub/route/proxies.go 是
#   ctx.Err() != nil ⇒ 504  →  err != nil || delay == 0 ⇒ 503  →  成功渲染（:129/:135/:145），
#   它靠 `defer cancel()`（:126）让判定先于取消。本端口无 defer ⇒ 修复只做一件事：
#   把 ctx.Err() 的求值搬到 cancel() 之前（timedOut 提取），**次序一字不改**。
#   上一版曾把成功臂提到 504 之前，那是对 oracle 的偏离（"测速成功但 ctx 已过期"这一格会变 200）
#   ⇒ 已回退；因此本腿不再为"成功优先"设臂（为它设的臂红集合与 A1 同形，是假独立主张）。
#
# 五臂与期望红集合（判据名见 t_delay195.cj，红集合逐臂钉死且两两不同）：
#   A1 cancel-first（把 cancel() 搬回 ctx.Err() 之前）⇒ 复刻缺陷「恒 504」：
#      组 1 四条 + 组 3 三条 + 组 4 的 empty-url + 组 5 两条 200 = 10 条；组 2 三条仍绿
#      （504 本就是它期望的形状）⇒ 这一臂就是「删掉修复 ⇒ 必须红」的主证腿。
#   A2 kill-504（把 504 判定换成恒假哨兵 `delay == UInt16(65535)`）⇒ 恰红 timeout-504 + timeout-body
#      两条（timeout-not-200 仍绿：503 的错误体里也没有 delay 键 ⇒ 那条测的不是这个）。
#   A3 kill-503（把 503 判定换成恒假哨兵 `delay == UInt16(65534)`）⇒ 恰红 fail-503 + fail-body +
#      empty-url-503 三条；success-not-timeout 仍绿（200 体里没 "Timeout"）⇒ 与 A1/A2 可区分。
#      注：不用 `testErr.isSome() && …` 这类"看着恒假"的写法当恒假哨兵——URLTest 是否抛异常
#      是端口实现细节，拿它当代价就是坑 638（注入静默没落点而臂照样绿）。65535/65534 的恒假性
#      由"delay 是 timeout 毫秒内的实测耗时（本面 timeout<=3000）"支撑，不依赖实现细节。
#   A4 comment-only（只在 timedOut 那行上面加一行注释）⇒ **必须零红**（坑 489 的注释诱饵腿）。
#   A5 face-hang-missing（面侧：把 sink 的 startsWith("/hang") 打成 "/hangx"）⇒ 恰红组 2 三条。
#      这一臂证的是「504 臂的成因确实是 sink 不回包拖到 ctx 到期」而不是连接本身失败：
#      /hang 失配后落进秒答分支 ⇒ 200 + delay 键 ⇒ 三条一起红。删掉修复不影响它 ⇒ 红集合与 A1 不同。
#
# 每臂三关（坑 489/622）：①必红判据全在红集合里；②组 0 三条前提 + 该臂「不许塌」清单逐条不塌；
#   ③恒等式 pass+fail==$WANT 且 A1/A2/A3/A5 fail>=1、A4 fail==0。$WANT 与面文件里
#   check("delay195/ 的实测条数对齐（坑 648①，不写死）。
# 臂间另核：四条红臂的红集合两两不同（同集 ⇒ 这些臂由同一处判定供养，没分开放）。
# 收尾 restore：还原两件、两工程重建 success=1、sha 与起点一致、复跑 pass=$WANT fail=0。
#
# 纪律：坑 435/563 本腿会把产品树临时改形，跑前必须确认没有套跑/入树/NC 在飞；
#   坑 529 root 启动、构建与跑测一律 zen 经 runuser；坑 528 还原件已存在即 ABORT；
#   坑 536 待改件零字节即 FATAL；坑 640 must∩never 非空即 FATAL（本臂不可能合格）；
#   坑 643 标记口径开跑自检；坑 655 sha12=sha256sum|cut -c1-12 且计数带尺名；
#   坑 656 落点自证（沙箱跑请同行前缀赋值 G=…）；坑 648① 臂数由 ARMS 实测计数、不写死；
#   坑 561/580 判定行逐行 tee + 落盘验；坑 469 只认 cjpm build success 恰 1；源码不留字面反引号（坑 619）。
set -u
export LC_ALL=C
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

G=${G:-/home/zen/cjtmp/gate}
O=$G/out
MM=${MM:-/home/zen/MiaoMeng/miaomeng}
VF=${VF:-/home/zen/MiaoMeng/verify}
P=$MM/src/hub/route/proxies.cj
F=$VF/src/t_delay195.cj
BK=$O/proxies.cj.post192
BKF=$O/t_delay195.cj.post192
WANT=${WANT:-20}
FACE=${FACE:-195A}
EXPECT=${TEETH195_EXPECT:-/home/zen/cjtmp}
ARMS='A1 A2 A3 A4 A5'

# ---- 守卫先于任何副作用（坑 179/529/656）：此刻 $LOG 还不存在，FATAL 只能裸 echo ----
[ "$(id -u)" = 0 ] || { echo "FATAL 本腿必须以 root 启动（内部 runuser 到 zen 调 cjpm），uid=$(id -u)"; exit 1; }
case "$O" in
  "$EXPECT"/*) : ;;
  *) echo "FATAL 落点越界（坑 656）O=$O 不在前缀 $EXPECT 内；沙箱跑请同行前缀赋值 G=/tmp/… 或 TEETH195_EXPECT=/tmp"; exit 1 ;;
esac
[ -s "$P" ] && [ -s "$F" ] || { echo "FATAL 待改件零字节或缺件（坑 536）proxies=$([ -s "$P" ] && echo 有 || echo 无) face=$([ -s "$F" ] && echo 有 || echo 无)"; exit 1; }
[ -f "$BK" ] && { echo "ABORT：$BK 已存在（坑 528 不覆盖还原件）"; exit 1; }
[ -f "$BKF" ] && { echo "ABORT：$BKF 已存在（坑 528 不覆盖还原件）"; exit 1; }
# 重跑前置：清掉**上一轮**的合格标记与红集合。$O 是共享台架目录，残留的 A*.ok 会让本轮的
# 「臂数 5／合格标记 5」被上一轮白送（假白名单，坑 643 同族）。要留旧痕就先改名加 .b<轮次> 后缀
# （下面的 rm 只吃裸 .ok/.red，改过名的不动，坑 528）。
rm -f "$O"/teeth195a.A*.ok "$O"/teeth195a.A*.red
run "true" >/dev/null 2>&1 || { echo "FATAL runuser -u zen 通道不通（坑 529）"; exit 1; }

# 锚点形状闸（坑 638 同族）：五臂全靠下面四个锚（三个 src + 一个 face），锚不唯一 ⇒ 注入没落点而臂照样"绿"。
N_ANCH_ERR=$(grep -c '^    let timedOut = ctx.Err().isSome()$' "$P")
N_ANCH_CANCEL=$(grep -c '^    cancel()$' "$P")
N_ANCH_504=$(grep -c '^    if (timedOut) {$' "$P")
N_ANCH_503=$(grep -c '^    if (testErr.isSome() || delay == UInt16(0)) {$' "$P")
N_ANCH_HANG=$(grep -c '^                } else if (path.startsWith("/hang")) {$' "$F")
if [ "$N_ANCH_ERR" != 1 ] || [ "$N_ANCH_CANCEL" != 1 ] || [ "$N_ANCH_504" != 1 ] || [ "$N_ANCH_503" != 1 ] || [ "$N_ANCH_HANG" != 1 ]; then
  echo "FATAL 注入锚不唯一（坑 638）err=$N_ANCH_ERR cancel=$N_ANCH_CANCEL 504=$N_ANCH_504 503=$N_ANCH_503 hang=$N_ANCH_HANG（须 1/1/1/1/1）⇒ 先对齐被测件形状再来跑"
  exit 1
fi
# 面条数与恒等式基数对齐（坑 648①：$WANT 可传，但必须先与面文件实计数撞一次）。
# 尺要剔掉 parse-config——那是「配置解析失败即早退」的守卫腿，正常轮次不可达 ⇒ 静态 21 条、本轮执行 20 条。
N_CHECK=$(grep 'check("delay195/' "$F" | grep -vc 'parse-config')
[ "$N_CHECK" = "$WANT" ] || { echo "FATAL 恒等式基数写死：WANT=$WANT 而面文件 check(delay195/ 实计（剔 parse-config）$N_CHECK 条（坑 648①）"; exit 1; }
if grep -q 'TEETH195A' "$P" || grep -q 'TEETH195A' "$F"; then
  echo "FATAL 待改件里已有 TEETH195A 注入痕（上一轮没还原？）⇒ 本轮读数会串味（坑 563）"
  exit 1
fi

# 互斥闸（坑 435/563）：只认真在跑的腿（锚定解释器+脚本名 / 跑测二进制 argv 结尾 / cjpm 进程）。
MYPG=$(ps -o pgid= -p $$ | tr -d ' ')
pids_of(){ pgrep -f "$1" 2>/dev/null | while read -r p; do
             g=$(ps -o pgid= -p "$p" 2>/dev/null | tr -d ' '); [ -z "$g" ] && continue
             [ "$g" = "$MYPG" ] && continue; printf '%s\n' "$p"; done; }
BUSY=$( { pids_of '(^|[[:space:]]/|[[:space:]])(bash|sh|python3)([[:space:]]+[^[:space:]]+)*[[:space:]]+[^[:space:]]*(step|close|nc|teeth|art)[0-9]+[a-z]*\.sh([[:space:]]|$)'
          pids_of 'target/release/bin/main$'
          pids_of '(^|[[:space:]])(runuser[[:space:]]+-[[:space:]]+zen[[:space:]]+--)?bash[[:space:]]+-c[[:space:]].*cjpm[[:space:]]+build'
          pgrep -x cjpm 2>/dev/null; } | sort -u | tr '\n' ' ')
if [ -n "${BUSY// }" ]; then
  echo "ABORT：疑似有套跑/入树/NC 腿在飞（坑 435/563），本腿要临时改形产品树 pids=$(echo $BUSY)"
  for p in $BUSY; do printf '    %s\n' "$(tr '\0' ' ' < /proc/$p/cmdline 2>/dev/null | cut -c1-150)"; done
  exit 1
fi
exec 9>/tmp/teeth195a.lock
flock -n 9 || { echo "FATAL 已有另一条 teeth195a 持锁 ⇒ 坑 435"; exit 1; }

mkdir -p "$O"
LOG=$O/teeth195a.log
: > "$LOG"
say(){ printf '%s\n' "$*" | tee -a "$LOG"; }
die(){ say "FATAL $*"; exit 1; }

# ---- 判定行模板与反抽尺：单一出处，开局先自校（新认坑 672）----
# 反抽尺写坏的方向是「恒红」：五臂全跑完（约 20 分钟）才在最后一秒 die，trap 还来得及还原，
# 但这轮的 [RESTORE] 自证串压根没印出来 ⇒ 整条腿作废。所以先把尺子对样板行干跑一次，
# 两秒钟红掉。样板与正式行都由 $JTMPL 派生（占位符替换）⇒ 改文案必然同时改到自校样本，
# 自校不会退化成"测旧尺"（坑 640 同族）。红条数四条（10/2/3/3）留**字面预期**而非插值实测：
# 插值实测会让反抽两侧同刻同源＝恒真（坑 668），字面预期才与盘上 .red 实计构成独立对照。
JTMPL='TEETH195A: OK 臂数 @N@ 全部合格（A1 cancel 先于 Err 复刻恒 504 红 10 条 / A2 废 504 判定红 2 条 / A3 废 503 判定红 3 条 / A5 hang 分支失配红 3 条 / A4 注释诱饵零红）+ 恒等式逐臂 pass+fail==@W@ + 四臂红集合互异 4/4 + 还原后 sha12 与起点同值 @TS@'
JEXT='s/^TEETH195A: OK 臂数 ([0-9]+) .*A1 cancel 先于 Err 复刻恒 504 红 ([0-9]+) 条 \/ A2 废 504 判定红 ([0-9]+) 条 \/ A3 废 503 判定红 ([0-9]+) 条 \/ A5 hang 分支失配红 ([0-9]+) 条.*pass\+fail==([0-9]+) .*/\1 \2 \3 \4 \5 \6/p'
# sha256-12 口径（坑 655）：唯一取法，且**取完即验形**。批 192 r2 实测漏了 cut ⇒ 64hex+路径整行
# 进了比对串，于是「还原没做净」这条假红比真红更响；验形把这类坏尺在赋值当场钉住，不靠事后解释。
hex12(){ local v
  v=$(sha256sum "$1" | cut -c1-12) || return 1
  case "$v" in ????????????) : ;; *) echo "hex12 取到长度 ${#v}（须 12）值=[$v] 件=$1（尺=sha256sum|cut -c1-12）" >&2; return 2 ;; esac
  case "$v" in *[!0-9a-f]*) echo "hex12 取到 [$v] 含非 16 进制字符 件=$1（坑 655）" >&2; return 2 ;; esac
  printf '%s\n' "$v"; }
jline_of(){ sed -e "s/@N@/$1/" -e "s/@W@/$2/" -e "s/@TS@/$3/" <<<"$JTMPL"; }
_probe=$(jline_of 5 20 00:00:00)
_got=$(sed -nE "$JEXT" <<<"$_probe")
[ "$_got" = "5 10 2 3 3 20" ] || die "判定行反抽尺开局自校不过：样板行抽出 [$_got]（期望 5 10 2 3 3 20）⇒ 尺子与文案模板脱钩，五臂不配开跑（坑 672/648②）"
say "  判定行反抽尺自校：样板行反抽 [$_got] == 期望 5 10 2 3 3 20（尺=结尾同一条 sed，坑 672）"
say "落点 O=$O 被测件=$P 面件=$F 面号=$FACE 期望条数=$WANT（尺=面文件 check(delay195/ 实计 $N_CHECK）"

cp -p "$P" "$BK"; cp -p "$F" "$BKF"
chown zen:zen "$BK" "$BKF"
SHA_P0=$(hex12 "$P") || die "起点 proxies.cj 的 sha12 取形失败（$P）"
SHA_F0=$(hex12 "$F") || die "起点面件 195A 的 sha12 取形失败（$F）"
say "起点 sha12（尺=sha256sum|cut -c1-12）proxies=$SHA_P0 face195=$SHA_F0"

# 本轮读数只来自本轮（坑 489）：旧 .ok/.red 归档而非删除。
mkdir -p "$O/run195a.prev"
for f in "$O"/teeth195a.A*.ok "$O"/teeth195a.A*.red; do
  [ -e "$f" ] || continue
  mv -f "$f" "$O/run195a.prev/$(basename "$f").$(date +%s)" || die "旧读数归档失败：$f"
done
# 标记口径开跑自检（坑 643）：先用判定行同一把尺探一次。
PROBE="$O/teeth195a.PROBE.ok"
printf 'PROBE\n' > "$PROBE" || die "合格标记写不下去（$PROBE）"
[ -s "$PROBE" ] || die "标记落下去是零字节而判定行按 [ -s ] 计数 ⇒ 口径相反，五臂会全被判成不合格（坑 643）"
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
  st=$(hex12 "$P") || { say "[RESTORE] FATAL 现盘 proxies.cj 的 sha12 取形失败 ⇒ 无从比对（坑 655）"; return; }
  sf=$(hex12 "$F") || { say "[RESTORE] FATAL 现盘面件 195A 的 sha12 取形失败 ⇒ 无从比对（坑 655）"; return; }
  say "[RESTORE] sha12 proxies=$st face195=$sf（须等于起点 $SHA_P0 / $SHA_F0）"
  [ "$st" = "$SHA_P0" ] && [ "$sf" = "$SHA_F0" ] || say "[RESTORE] FATAL sha 与起点不一致 ⇒ 还原没做净"
  local out
  out=$(run "cd $VF && VERIFY_ONLY=$FACE timeout 300 ./target/release/bin/main 2>&1" | sed 's/\x1b\[[0-9;]*m//g')
  say "[RESTORE] 还原后复跑 $FACE：$(echo "$out" | grep -E '^pass=' | tail -1) $(echo "$out" | grep -E '^RESULT' | tail -1)（须 pass=$WANT fail=0）"
  # 兜底痕不写"臂腿未走完"这种因果断言（批 192 r2 就是臂腿全走完、栽在收尾尺上）⇒ 只指向上方红因，
  # 消费侧（step195 §4）另钉「NEEDS-LOOK 与 OK 不得并存」，免得一份痕里两句好话各说各的。
  [ "$DONE" = 1 ] || say "TEETH195A: NEEDS-LOOK（收尾未通过，红因见上方 FATAL 行，坑 561）"
}
DONE=0
trap restore EXIT

# ---- 注入器（python 只按锚点改，锚不唯一即退码 2 ⇒ 臂判 BUILD-FAIL 而不是静默没落点）----
# inject <mode>
inject() {
  MODE=$1 python3 - "$P" "$F" <<'PY'
import os, sys
mode = os.environ["MODE"]
p, f = sys.argv[1], sys.argv[2]
MARK = "TEETH195A " + mode

ERR_ANCHOR = "    let timedOut = ctx.Err().isSome()\n    cancel()\n"
G4_ANCHOR = "    if (timedOut) {\n"
G3_ANCHOR = "    if (testErr.isSome() || delay == UInt16(0)) {\n"
HANG_ANCHOR = '                } else if (path.startsWith("/hang")) {\n'

def patch(path, old, new, mode):
    s = open(path).read()
    if s.count(old) != 1:
        print("FATAL %s 锚点不唯一 count=%d" % (mode, s.count(old))); sys.exit(2)
    open(path, "w").write(s.replace(old, new))
    print("inject %s -> %s @line %d" % (mode, os.path.basename(path), s[:s.index(old)].count("\n") + 1))

if mode == "A1":
    # 把 cancel() 搬回 Err() 之前 ⇒ Err() 恒 Some(Canceled) ⇒ 恒 504（缺陷本体，次序与上游一致）
    patch(p, ERR_ANCHOR,
          "    cancel() // " + MARK + " cancel 搬回 Err 之前（复刻批 191 缺陷）\n"
          "    let timedOut = ctx.Err().isSome()\n", mode)
elif mode == "A2":
    patch(p, G4_ANCHOR,
          "    if (delay == UInt16(65535)) { // " + MARK + " 恒假哨兵：废掉 504 判定\n", mode)
elif mode == "A3":
    patch(p, G3_ANCHOR,
          "    if (delay == UInt16(65534)) { // " + MARK + " 恒假哨兵：废掉 503 判定\n", mode)
elif mode == "A4":
    patch(p, ERR_ANCHOR,
          "    // " + MARK + " 只加一行注释，语义一字未动\n" + ERR_ANCHOR, mode)
elif mode == "A5":
    patch(f, HANG_ANCHOR,
          '                } else if (path.startsWith("/hangx")) { // ' + MARK + " 面侧：让 hang 分支永不命中\n", mode)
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
  # 坑 640：must 与 never 交叉 ⇒ 该臂不可能合格，进门就拒。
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
  printf '%s\n' "$red" > "$O/teeth195a.$tag.red"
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
    grep -qF "$m" "$O/teeth195a.$tag.red" || { say "$tag: NEEDS-LOOK 必红判据没红 -> $m"; FAILTAG="$FAILTAG $tag"; return 1; }
  done <<EOF
$must
EOF
  while IFS= read -r m; do
    [ -n "$m" ] || continue
    if grep -qF "$m" "$O/teeth195a.$tag.red"; then
      say "$tag: NEEDS-LOOK 不许塌的位塌了 -> $m"; FAILTAG="$FAILTAG $tag"; return 1
    fi
  done <<EOF
$never
EOF
  restore_clean
  printf 'OK %s %s\n' "$tag" "$(date +%T)" > "$O/teeth195a.$tag.ok"
  [ -s "$O/teeth195a.$tag.ok" ] || { say "$tag: FATAL 合格标记零字节（坑 643）"; FAILTAG="$FAILTAG $tag"; return 1; }
  say "$tag: OK（$desc）"
  return 0
}
# 臂间还原（两件一起，防面侧臂只还原 src）
restore_clean() {
  cp -p "$BK" "$P"; cp -p "$BKF" "$F"
  chown zen:zen "$P" "$F"
}

# ---- 臂表（判据名前缀 delay195/ 与面文件同名，红集合逐条钉）----
NEVER_PREMISE='delay195/premise-server-up
delay195/premise-proxy-known
delay195/premise-sink-port'

say "== 五臂开跑（每臂：注入 -> 两工程重建 -> 跑 $FACE -> 三关 -> 还原）=="

# A1 复刻恒 504：组 1 四条 + 组 3 三条 + empty-url + 组 5 两条 200；组 2 三条不许塌（504 是它的期望形状）
inject A1 || die "A1 注入失败"
run_arm A1 "cancel 搬回 ctx.Err 之前（复刻批 191 缺陷：恒 504）" 10 \
  "$NEVER_PREMISE
delay195/timeout-504
delay195/timeout-body
delay195/timeout-not-200
delay195/bad-timeout-400
delay195/no-timeout-400
delay195/bad-expected-400
delay195/unknown-proxy-404" \
  "delay195/success-200
delay195/success-has-delay-key
delay195/success-delay-positive
delay195/success-not-timeout
delay195/fail-503
delay195/fail-body
delay195/fail-not-timeout
delay195/empty-url-503
delay195/after-timeout-still-200
delay195/repeat-success-200" 0 || true

# A2 废掉 504 判定 ⇒ 恰红超时两条（timeout-not-200 不塌：503 错误体也没有 delay 键）
inject A2 || die "A2 注入失败"
run_arm A2 "504 判定换恒假哨兵" 2 \
  "$NEVER_PREMISE
delay195/success-200
delay195/success-has-delay-key
delay195/success-delay-positive
delay195/success-not-timeout
delay195/timeout-not-200
delay195/fail-503
delay195/fail-body
delay195/empty-url-503
delay195/after-timeout-still-200
delay195/repeat-success-200
delay195/unknown-proxy-404" \
  "delay195/timeout-504
delay195/timeout-body" 0 || true

# A3 废掉 503 判定 ⇒ /close 与空 url 掉进成功渲染 = 三条红
inject A3 || die "A3 注入失败"
run_arm A3 "503 判定换恒假哨兵" 3 \
  "$NEVER_PREMISE
delay195/success-200
delay195/success-has-delay-key
delay195/success-delay-positive
delay195/success-not-timeout
delay195/fail-not-timeout
delay195/timeout-504
delay195/timeout-body
delay195/timeout-not-200
delay195/after-timeout-still-200
delay195/repeat-success-200
delay195/unknown-proxy-404" \
  "delay195/fail-503
delay195/fail-body
delay195/empty-url-503" 0 || true

# A5 面侧：/hang 分支永不命中 ⇒ 落进秒答分支 = 组 2 三条全红（钉"504 的成因是拖到到期，不是连接失败"）
inject A5 || die "A5 注入失败"
run_arm A5 "面侧 hang 分支失配（sink 变秒答）" 3 \
  "$NEVER_PREMISE
delay195/success-200
delay195/success-has-delay-key
delay195/success-delay-positive
delay195/success-not-timeout
delay195/fail-503
delay195/fail-body
delay195/fail-not-timeout
delay195/empty-url-503
delay195/after-timeout-still-200
delay195/repeat-success-200
delay195/unknown-proxy-404" \
  "delay195/timeout-504
delay195/timeout-body
delay195/timeout-not-200" 0 || true

# A4 注释诱饵：语义一字未动 ⇒ 必须零红
inject A4 || die "A4 注入失败"
run_arm A4 "只加一行注释（诱饵，不许红）" 0 \
  "$NEVER_PREMISE" \
  "" 1 || true

# ---- 红集合两两不同（只比四条红臂；A4 的零红集不参与，它是另一把尺）----
say "== 红集合互异性 =="
RS=""
DIFFN=0
for t in A1 A2 A3 A5; do
  [ -s "$O/teeth195a.$t.red" ] || { say "  FATAL 缺 $t 的红集合文件（臂没走完？）"; DIFFN=-1; }
  RS="$RS $(sha256sum "$O/teeth195a.$t.red" | cut -c1-12)"
done
say "  四臂红集 sha12 序（尺=同名 .red 文件）：$RS"
NU=$(printf '%s\n' $RS | sort -u | grep -c .)
[ "$DIFFN" != -1 ] || die "红集合互异性腿缺文件"
[ "$NU" = 4 ] || die "四臂红集合只有 $NU 种（须 4）⇒ 有两条臂其实由同一处判定供养，注入没分开"
say "  红集合互异性 4/4 通过（现取）"

# ---- 合格臂数：由本轮标记文件实测计数（坑 648①/643），臂数由 ARMS 列表实测 ----
N_ARM=$(printf '%s\n' $ARMS | grep -c .)
NK=$(ls "$O"/teeth195a.A*.ok 2>/dev/null | wc -l | tr -d ' ')
say "  合格标记（尺=本轮 \$O/teeth195a.A*.ok 计数）$NK / 选中臂数（尺=ARMS 列表实测）$N_ARM"
[ "$NK" = "$N_ARM" ] || die "合格臂数 $NK ≠ 选中臂数 $N_ARM ⇒ 有臂没走完（FAILTAG=${FAILTAG:-无}）"

JLINE=$(jline_of "$N_ARM" "$WANT" "$(date +%T)")
say "$JLINE"
grep -q '^TEETH195A: OK ' "$LOG" || { echo "FATAL 判定行没落盘（坑 561/580）LOG=$LOG"; exit 1; }
# 反抽自证（坑 662/648②）：从判定行整行锚定抽回六个计数，与现取值逐一对齐
# 尺子就是开局自校过的那一条（坑 672）；缺 /p 的 sed -n 会**静默输出空串**，正是那次作废整条腿的根因
RB=$(grep -m1 '^TEETH195A: OK ' "$LOG" | sed -nE "$JEXT")
[ -n "$RB" ] || die "判定行反抽失败（整行锚定不匹配）⇒ 文案与尺子脱钩（坑 648②）：$(grep -m1 '^TEETH195A: OK ' "$LOG")"
read -r bN bA1 bA2 bA3 bA5 bW <<<"$RB"
[ "$bN" = "$N_ARM" ] || die "反抽臂数 $bN ≠ 现取 $N_ARM（坑 662）"
[ "$bW" = "$WANT" ] || die "反抽恒等式基数 $bW ≠ 面条数现取 $WANT（坑 662）"
for pair in "A1 $bA1 $(wc -l < "$O/teeth195a.A1.red")" "A2 $bA2 $(wc -l < "$O/teeth195a.A2.red")" "A3 $bA3 $(wc -l < "$O/teeth195a.A3.red")" "A5 $bA5 $(wc -l < "$O/teeth195a.A5.red")"; do
  read -r pt pv pvv <<<"$pair"
  [ "$pv" = "$pvv" ] || die "$pt 判定行写 $pv 而盘上 .red 实计 $pvv 行（坑 662/668）"
done
say "反抽自证：臂数与四臂红条数逐一对齐判定行↔.red 盘（现取尺=wc -l）"
DONE=1
exit 0
