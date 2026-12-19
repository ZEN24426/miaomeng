#!/bin/bash
# 182A 面的第二批反向对照（批 180，任务 #70 结转）：E/F/G/H/I/J 六臂。
#
# 为什么还要这一批：批 179 的 NC182 只拔断了 9 处站点里的 4 处（:495/:575/structure:365/:377）。
# 剩下的 marshal.cj:425/:429/:566 与 rawconfig.cj:590-593 目前**只有覆盖面、没有拔断臂**
# ⇒ "改名必坏"在这几处仍是运行期绿读数，缺"改坏必红"的反证（坑 489）。
#
# 与 nc182 的四处关键不同，别照抄回去：
#  ① 备份/还原/landed 三处都要加 **src/config/rawconfig.cj**（H/I 臂动它）。
#     漏了不会在判据环节暴露，会在**还原**环节留下注入态 ⇒ 而它的坏法是 `RegisterTextDecoder`
#     键失配（静默退化、不崩溃），正是 #70 立档的核心形状（坑 529 的最坏实例）。
#     ⇒ 本件把还原自证从"逐字节 cmp"再加一条 `git diff --quiet -- <三件>` 的**独立**核对：
#     备份件与被注入件同源（都是 cp），若脚本自身有缺陷则两边一起错；git 侧走的是另一条链。
#  ② 新增 **arm_mode**：H 臂期望的是**全绿**（正证 structure.cj:386 的简单名兜底真可达），
#     不是 FAIL。批 179 的 face() 只支持 PASS/FAIL 两态里挑一种，本件按臂挑，别把 H 塞进 FAIL 期望。
#  ③ 期望红集合按 `:381`(qn) → miss → `:386`(target.name) 的**次序**重算过（详见 inj183.py 头）：
#     §六 预记的「H 只红 C3」不成立（简单名键仍在），「I 红 C3+C4」也不成立（C4 用面自己注册的
#     "Tick182"，与 rawconfig 无关）。改判后：H 全绿、I=[C3]、J=[C4]。
#  ④ 只跑 E–J，**不重跑 A–D**：同一份面、同一棵干净树、批 179 已出过四臂读数（out/nc182.log），
#     重跑等于把两小时的构建花在同一批证据上。本件仍跑"干净基线必须先绿"与"Z 还原后全绿"两腿，
#     因为它们是本批读数的坐标系（坑 549：起点只按内容判）。
#
# 纪律：坑 435 绝不与套跑/性能腿并发（开头等）；坑 468/475 构建与跑面一律 zen；坑 469 只认 cjpm build success 恰 1；
#      坑 489 注入不红就是没判（且红集合须恰等于期望）；坑 499 前置没做齐不许空跑记绿；
#      坑 516/526 注入件独立成 inj183.py；坑 529 本腿自带 runuser ⇒ 必须 root 启动，还原逐字节自证；
#      坑 536 每条自检拿真实产物验非零读数；坑 537 pass 读数必须恰等于绿路径判据数（17）；
#      坑 540 自带互斥锁；坑 541 开工前逐件验 zen 可写；坑 542 本件与台架副本必须逐字节一致；
#      坑 558 每臂跑 3 趟不许只留单轮；坑 577 点名串要对着真件写。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
K=/home/zen/MiaoMeng/miaomeng
FACE=/home/zen/MiaoMeng/verify/src/t_fqn182.cj
MAIN=/home/zen/MiaoMeng/verify/src/main.cj
MAR=$K/src/common/json/marshal.cj
STR=$K/src/common/structure/structure.cj
RAW=$K/src/config/rawconfig.cj
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
BAK=$O/src183.bak
WANTN=${WANTN:-17}   # 绿路径判据数：批 180 不改面 ⇒ 与批 179 同为 17

# 坑 580 的处置：判定行由本腿**自己**落盘，不靠调用侧重定向（否则 out/nc183.log 存在与否取决于谁怎么敲命令，
# 而 snap 腿第 0 步要点名它）。批 179 的 nc182.log 是靠 run3 手工 cp 归位的，那条路不该成为口径。
exec > >(tee "$O/nc183.log") 2>&1

run(){ runuser -u zen -- bash -c "$ENV; $1"; }

[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
run "true" >/dev/null 2>&1 || { echo "FATAL runuser -u zen 通道不通（坑 529）"; exit 1; }

LOCK=/tmp/nc183.lock
if ! mkdir "$LOCK" 2>/dev/null; then
  echo "FATAL 已有 NC183 实例在跑（$LOCK 存在）⇒ 不许并发；确认是中断残留后 rmdir $LOCK 再来（坑 540）"
  exit 1
fi

# 自指闸：等待门先把本腿自己剔出去，否则永真空转（坑 563）。
busy(){ pgrep -f "$1" | grep -vx "$$" | grep -q .; }
echo "== 0) 等套跑 / 其它 NC / 入树链 / 性能腿退出（坑 435；busy() 已排除本腿自身）=="
nw=0
while busy 'run_gate\.sh g0$' || busy 'nc1[0-9][0-9]\.sh$' || busy 'step[0-9]+[a-z]*\.sh$' || busy 'chain1[0-9][0-9]perf\.sh$'; do
  sleep 15; nw=$((nw + 1))
  [ $((nw % 4)) -eq 0 ] && echo "  仍在等 $((nw * 15))s：占用者 pid=$(pgrep -f 'run_gate\.sh g0$|nc1[0-9][0-9]\.sh$|step[0-9]+[a-z]*\.sh$|chain1[0-9][0-9]perf\.sh$' | grep -vx "$$" | tr '\n' ' ')"
done
echo "  前序已退出 $(date +%T)（等了 $((nw * 15))s）"

# 坑 541：注入与还原都要**写**仓内源码；构建只读，基线全绿兜不住属主被翻。
for f in "$MAR" "$STR" "$RAW" "$FACE" "$MAIN"; do
  run "test -w $f" || { echo "FATAL $f 在 zen 侧不可写（属主被翻，坑 541）⇒ 先 chown zen:zen 再来"; exit 1; }
done
[ -f "$G/inj183.py" ] || { echo "FATAL 注入件未同步到台架（坑 542）：$G/inj183.py 不存在"; exit 1; }
[ -f "$K/tools/refactor-gate/gate/inj183.py" ] \
  || { echo "FATAL 仓内还没有 gate/inj183.py（批 180 未入库）⇒ 台架/仓库无从比对（坑 542）"; exit 1; }
cmp -s "$G/inj183.py" "$K/tools/refactor-gate/gate/inj183.py" \
  || { echo "FATAL 台架 inj183.py 与仓内件不一致（坑 542）"; exit 1; }
cmp -s "$G/nc183.sh" "$K/tools/refactor-gate/gate/nc183.sh" \
  || { echo "FATAL 台架 nc183.sh 与仓内件不一致（坑 542）"; exit 1; }

miss=""
grep -q 'func tFqn182' "$FACE" 2>/dev/null || miss="$miss t_fqn182.cj(面未入树)"
grep -q 'VERIFY_ONLY") == "182A"' "$MAIN" 2>/dev/null || miss="$miss main.cj(VERIFY_ONLY=182A 未登记)"
grep -q '^    tFqn182()$' "$MAIN" 2>/dev/null || miss="$miss main.cj(全量面表未挂 tFqn182)"
# 锚点在位（六臂各一条，任何一侧改形都要在这里响亮失败，而不是静默注不上）
grep -q '    if (qn == "mihomo.common.json.JsonNull") {$' "$MAR" \
  || miss="$miss marshal.cj 的 JsonNull 单行锚点变了（:425/:566 两臂要的就是它，且须出现 2 次）"
[ "$(grep -c '    if (qn == "mihomo.common.json.JsonNull") {' "$MAR")" = 2 ] \
  || miss="$miss marshal.cj 里 JsonNull 字面量出现次数≠2 ⇒ inj183 的 E/G 多行锚点需同步改"
grep -q '    if (qn == "mihomo.common.json.RawJson") {' "$MAR" \
  || miss="$miss marshal.cj:429 的 RawJson 锚点变了（F 臂）"
[ "$(grep -c 'RegisterTextDecoder("mihomo\.common\.netip\.' "$RAW")" = 2 ] \
  || miss="$miss rawconfig.cj 的 netip FQN 键≠2 处（:590/:592，H/I 臂）"
[ "$(grep -cE 'RegisterTextDecoder\("(Prefix|Addr)",' "$RAW")" = 2 ] \
  || miss="$miss rawconfig.cj 的简单名键≠2 处（:591/:593，H 臂靠它兜底、I 臂要一起改坏）"
grep -q '        if (textDecoderRegistry.contains(target.name)) {' "$STR" \
  || miss="$miss structure.cj:386 的简单名兜底查键锚点变了（J 臂）"
grep -q '        if (textDecoderRegistry.contains(qn)) {' "$STR" \
  || miss="$miss structure.cj:381 的 FQN 查键锚点变了（H 臂全绿的解释依赖这条次序）"
if [ -n "$miss" ]; then
  echo "NC183 ABORT：前置未就绪 ⇒$miss"
  echo "  未执行任何判据，不得记绿（坑 499）"
  exit 1
fi

build(){   # 注入在仓内源码 ⇒ 主工程与 verify 都得重建，否则 verify 读旧 `.a`
  local n m v
  run "cd $K && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' > $O/nc183.build-core.log"
  n=$(grep -c 'cjpm build success' "$O/nc183.build-core.log")
  [ "$n" = 1 ] || { echo "BUILD-FAIL 主工程（success 标记数=$n，须恰为 1，坑 469；全文见 $O/nc183.build-core.log）"
                     grep -E 'error|ERROR|Killed|No space' "$O/nc183.build-core.log" | tail -4 | sed 's/^/    /'
                     return 1; }
  run "cd /home/zen/MiaoMeng/verify && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' > $O/nc183.build-verify.log"
  m=$(grep -c 'cjpm build success' "$O/nc183.build-verify.log")
  [ "$m" = 1 ] || { echo "BUILD-FAIL verify（success 标记数=$m，坑 469）"
                     grep -E 'error|ERROR|Killed|No space' "$O/nc183.build-verify.log" | tail -4 | sed 's/^/    /'
                     return 1; }
  v=$(sha256sum /home/zen/MiaoMeng/verify/target/release/bin/main | cut -c1-12)
  echo "  两工程构建 OK，面二进制 sha=${v}"
}

# face <PASS|FAIL> <期望红集合，逗号分隔且按字典序>
# 与 nc182 同口径：红集合为空但 RESULT: FAIL ⇒ 不是判据红，是跑挂了；
# got/want 一并打进出件（红集合只说明"红的是哪几条"，判据串的**形状**才是"红得对不对"的证据）。
face(){
  local want=$1 wantset=$2 out rc got bad
  out=$(run "cd /home/zen/MiaoMeng/verify && VERIFY_ONLY=182A timeout 300 ./target/release/bin/main" 2>&1)
  bad=$(echo "$out" | grep -c '^FAIL')
  got=$(echo "$out" | grep '^FAIL' | grep -oP 'fqn182 \K[A-Z][0-9]+b?' | sort -u | paste -sd, -)
  echo "  $(echo "$out" | grep -E '^pass=' | tr -d '\n')  fail行=$bad 红集合=[${got}]"
  echo "$out" | grep -A2 '^FAIL' | head -14 | sed 's/^/    /'
  if echo "$out" | grep -q '^RESULT: PASS'; then rc=PASS; else rc=FAIL; fi
  [ "$rc" = "$want" ] || { echo "  ⇒ 期望 $want，实得 $rc：不符"; return 1; }
  if [ "$want" = "PASS" ]; then
    local p; p=$(echo "$out" | sed -n 's/^pass=\([0-9]*\) fail=.*/\1/p' | tail -1)
    # 坑 537：绿路径必须一条不少地跑完；少一条就是某段被静默跳过。
    [ "${p:-0}" = "$WANTN" ] || { echo "  FATAL pass 读数=$p ≠ 绿路径判据数=$WANTN ⇒ 有腿没跑到"; return 1; }
    [ -z "$got" ] || { echo "  FATAL 绿态却有红集合 [$got]"; return 1; }
  else
    [ "${bad:-0}" -ge 1 ] || { echo "  FATAL 报 FAIL 却没有一条 ^FAIL 行：不是判据红，是跑挂了"; return 1; }
    [ "$got" = "$wantset" ] || { echo "  FATAL 红集合不符：期望 [$wantset]，实得 [$got]"; return 1; }
  fi
  echo "  ⇒ 符合期望（$rc 红集合=[${got}]）"
}

arm_target(){ case $1 in E|F|G) echo "$MAR";; H|I) echo "$RAW";; J) echo "$STR";; esac; }
arm_mode(){ case $1 in H) echo PASS;; *) echo FAIL;; esac; }
arm_set(){ case $1 in E) echo "B2";; F) echo "B2";; G) echo "B5";; H) echo "";; I) echo "C3";; J) echo "C4";; esac; }
patch(){ run "python3 $G/inj183.py $1 $(arm_target $1)"; }

landed(){
  case $1 in
    E) grep -qF '// NC-E: :425 FQN 与树不同源' "$MAR" ;;
    F) grep -qF '// NC-F: :429 FQN 与树不同源' "$MAR" ;;
    G) grep -qF '// NC-G: :566 FQN 与树不同源' "$MAR" ;;
    # H/I 各动两行 ⇒ landed 要数**恰 2**，只 grep -q 会放行"只注上一行"的半截态（半截态正是 H 全绿的假因）
    H) [ "$(grep -cF '// NC-H: 只改 FQN 键' "$RAW")" = 2 ] ;;
    I) [ "$(grep -cF '// NC-I: 两把键齐改坏' "$RAW")" = 2 ] ;;
    J) grep -qF '// NC-J: 兜底查键改坏' "$STR" ;;
    *) return 1
  esac
}

restore(){
  local bad=0 pair f d
  for pair in "marshal.cj:$MAR" "structure.cj:$STR" "rawconfig.cj:$RAW"; do
    f=${pair%%:*}; d=${pair#*:}
    [ -f "$BAK/$f" ] || { echo "  FATAL 备份件 $BAK/$f 缺失 ⇒ 无法自证还原"; bad=1; continue; }
    run "cp -p '$BAK/$f' '$d'" || { echo "  FATAL 还原命令失败（身份或通道，坑 529）⇒ 树状态未知"; bad=1; continue; }
    cmp -s "$BAK/$f" "$d" || { echo "  FATAL 还原后 $d 与备份不同（坑 529）"; bad=1; }
    # 第二条独立链：git 侧（HEAD 的这三件在本批不许有 src 改动 ⇒ 有差异就是注入态残留）
    ( cd "$K" && git diff --quiet -- "$d" ) || { echo "  FATAL 还原后 $d 与 HEAD 仍有差异 ⇒ 注入态没清干净（坑 529）"; bad=1; }
  done
  [ "$bad" = 0 ] || return 1
  echo "  还原已自证（3 件与备份逐字节一致，且 git 侧对 HEAD 零差异）"
}

mkdir -p "$BAK" || { echo "FATAL 备份目录建不起来"; exit 1; }
cp -p "$MAR" "$STR" "$RAW" "$BAK/" || { echo "FATAL 备份失败"; exit 1; }
chown -R zen:zen "$BAK"
cleanup(){ restore; rmdir "$LOCK" 2>/dev/null; }
trap cleanup EXIT
rc_all=0

echo "== 1) 干净件必须先绿（否则后面所有 NC 都是空的）=="
build || { echo "NC183 ABORT：干净构建失败"; exit 1; }
face PASS "" || { echo "NC183 ABORT：182A 基线不绿，先修面/树再谈 NC"; exit 1; }

for m in E F G H I J; do
  case $m in
    E) t="marshal.cj:425 的 JsonNull FQN 改坏 ⇒ 期望红 [$(arm_set $m)]（B2 的 j 不再裸写 null）";;
    F) t="marshal.cj:429 的 RawJson FQN 改坏 ⇒ 期望红 [$(arm_set $m)]（与 E 同判据：B2 把 j、r 写在一起）";;
    G) t="marshal.cj:566 的 JsonNull FQN 改坏 ⇒ 期望红 [$(arm_set $m)]（isEmptyValue 认不出 ⇒ omitempty 的 j 冒出）";;
    H) t="rawconfig:590/:592 **只改两把 FQN 键** ⇒ 期望[$(arm_set $m)]全绿（正证 structure:386 简单名兜底可达，双保险非冗余）";;
    I) t="rawconfig:590+:591 把 Prefix 的两把键齐改坏 ⇒ 期望红 [$(arm_set $m)]（:381 与 :386 同时落空）";;
    J) t="structure.cj:386 的兜底查键改坏 ⇒ 期望红 [$(arm_set $m)]（证明 C4 咬的是 :386 而非 :381）";;
  esac
  echo "== NC-$m) $t =="
  md=$(arm_mode $m); ws=$(arm_set $m)
  if patch $m; then
    if landed $m; then
      if build; then
        bad=0
        for k in 1 2 3; do
          echo "  第 $k 趟"
          if ! face "$md" "$ws"; then bad=1; break; fi
        done
        if [ "$bad" = 0 ]; then
          echo "  ⇒ 3 趟读数都等于期望（$md 红集合=[$ws]）：NC-$m 成立"
        else
          echo "  ⇒ NC-$m 不符（红错条、红超集合，或该红的没红）⇒ 判据没咬住这一处（坑 489）"; rc_all=1
        fi
      else
        echo "  ⇒ 注入后构建没成，NC-$m 从未执行 ⇒ 不得记绿（坑 484）"; rc_all=1
      fi
    else
      echo "  ⇒ 注入未落地（或只落了一半）：payload 在传输途中被改（坑 516/526）"; rc_all=1
    fi
  else
    echo "  ⇒ 注入脚本自身失败，NC-$m 从未执行 ⇒ 不得记绿（坑 484/489）"; rc_all=1
  fi
  restore || { echo "NC183 ABORT：臂间还原不自证，后续读数不可信"; exit 1; }
  build || { echo "NC183 ABORT：还原后构建失败"; exit 1; }
done

echo "== Z) 还原后必须重新全绿 =="
face PASS "" || rc_all=1

chown zen:zen "$O/nc183.log" "$O/nc183.build-core.log" "$O/nc183.build-verify.log" 2>/dev/null
trap - EXIT
rm -rf "$BAK"
rmdir "$LOCK" 2>/dev/null
echo "NC183: $([ "$rc_all" = 0 ] && echo OK || echo FAIL)"
exit "$rc_all"
