#!/bin/bash
# 182A 面自检 + 四条反向对照（批 179，任务 #70：9 处 FQN 反射向量的运行期覆盖面）。
#
# 为什么这条 NC 必须有：本面钉的是"包全限定名当字符串写进运行期判据"这件事（marshal.cj:425/429/495/
# 566/575、structure.cj:365/377、rawconfig.cj:590-593）。Step 4 改名只动包名不动语义，编译器对这类
# 字面量一声不响，坏法还全是静默退化（键该省略的没省略、值该裸写的变成反射壳）⇒ 光有绿读数不能证明
# 判据咬住了前缀串，必须逐处拔断看它红不红（坑 489）。
#
# 与 nc181 的关键改进：**按红集合裁决，不只判"有没有红"**。四臂各对应一个明确的期望红集合
# （A⇒B1,B4；B⇒B3,B4；C⇒C1,C2；D⇒C5），实得不等就算空洞。理由：本面 17 条判据里 B3/B4/C1/C2 共用
# 同一个 OptVal 载体（B1 另有 FqnTwo182，同为字段态），若某臂把 A 组锚点或
# **B6（omitempty 现行为哨兵，坑 570）** 一起染红，
# 说明改的不止那一行（或尺子本身在动），
# "只红预期的那几条"才是"字面量↔判据一一对应"的证据（坑 489 的加强形态，批 179 起新立口径）。
#
# 与被测对象的关系：注入打在**仓内源码**（marshal.cj / structure.cj）上，不是面件 ⇒ 每臂都要重建
# 主工程 + verify 两个工程（verify 经 path 依赖吃主工程产物，只重建 verify 会读到旧 `.a`，白测一轮）。
#
# 纪律：坑 435 绝不与套跑/性能腿并发（开头等）；坑 468/475 构建与跑面一律 zen；坑 469 只认 cjpm build success 恰 1；
#      坑 489 注入不红就是没判（本腿还要求红集合恰好等于期望）；坑 499 前置没做齐不许空跑记绿；
#      坑 516/526 注入件独立成 inj182.py；坑 529 本腿自带 runuser ⇒ 必须 root 启动，还原逐字节自证；
#      坑 536 每条自检拿真实产物验非零读数；坑 537 pass 读数必须恰等于绿路径判据数（17）；
#      坑 540 自带互斥锁；坑 541 开工前逐件验 zen 可写；坑 542 本件与台架副本必须逐字节一致；
#      坑 558 每臂跑 3 趟不许只留单轮；坑 567 顶层 Marshal 有类型快路 ⇒ 载体必须是类字段（面已按此写）；
#      坑 568 简单名前缀兜底是死代码 ⇒ C/D 臂**只改 FQN 半**，红就证明兜底不存在。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
K=/home/zen/MiaoMeng/miaomeng
FACE=/home/zen/MiaoMeng/verify/src/t_fqn182.cj
MAIN=/home/zen/MiaoMeng/verify/src/main.cj
MAR=$K/src/common/json/marshal.cj
STR=$K/src/common/structure/structure.cj
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
BAK=$O/src182.bak
WANTN=${WANTN:-17}   # 绿路径判据数：A1/A1b/A2-A5 + B1-B6 + C1-C5 = 17（无超时兜底站点）

run(){ runuser -u zen -- bash -c "$ENV; $1"; }

[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
run "true" >/dev/null 2>&1 || { echo "FATAL runuser -u zen 通道不通（坑 529）"; exit 1; }

LOCK=/tmp/nc182.lock
if ! mkdir "$LOCK" 2>/dev/null; then
  echo "FATAL 已有 NC182 实例在跑（$LOCK 存在）⇒ 不许并发；确认是中断残留后 rmdir $LOCK 再来（坑 540）"
  exit 1
fi

# 自指闸：等待门先把本腿自己剔出去，否则永真空转（首跑 nc181 卡 40 分钟的形状，坑 563）。
busy(){ pgrep -f "$1" | grep -vx "$$" | grep -q .; }
echo "== 0) 等套跑 / 其它 NC / 入树链 / 性能腿退出（坑 435；busy() 已排除本腿自身）=="
nw=0
while busy 'run_gate\.sh g0$' || busy 'nc1[0-9][0-9]\.sh$' || busy 'step[0-9]+[a-z]*\.sh$' || busy 'chain1[0-9][0-9]perf\.sh$'; do
  sleep 15; nw=$((nw + 1))
  [ $((nw % 4)) -eq 0 ] && echo "  仍在等 $((nw * 15))s：占用者 pid=$(pgrep -f 'run_gate\.sh g0$|nc1[0-9][0-9]\.sh$|step[0-9]+[a-z]*\.sh$|chain1[0-9][0-9]perf\.sh$' | grep -vx "$$" | tr '\n' ' ')"
done
echo "  前序已退出 $(date +%T)（等了 $((nw * 15))s）"

# 坑 541：注入与还原都要**写**仓内源码；构建只读，基线全绿兜不住属主被翻。
for f in "$MAR" "$STR" "$FACE" "$MAIN"; do
  run "test -w $f" || { echo "FATAL $f 在 zen 侧不可写（属主被翻，坑 541）⇒ 先 chown zen:zen 再来"; exit 1; }
done
[ -f "$G/inj182.py" ] || { echo "FATAL 注入件未同步到台架（坑 542）：$G/inj182.py 不存在"; exit 1; }
cmp -s "$G/inj182.py" "$K/tools/refactor-gate/gate/inj182.py" \
  || { echo "FATAL 台架 inj182.py 与仓内件不一致（坑 542）"; exit 1; }
cmp -s "$G/nc182.sh" "$K/tools/refactor-gate/gate/nc182.sh" \
  || { echo "FATAL 台架 nc182.sh 与仓内件不一致（坑 542）"; exit 1; }

miss=""
grep -q 'func tFqn182' "$FACE" 2>/dev/null || miss="$miss t_fqn182.cj(面未入树)"
# B1 必须是**字段态**：顶层 Marshal(OptVal) 被 marshalValue 的类实例支接住，压根不碰 :495，
# 那样 A 臂只会红 B4 ⇒ 红集合不符。这条锚把"别把 B1 简化回顶层"钉在腿里（坑 567 的复现形态）。
grep -q 'FqnTwo182' "$FACE" 2>/dev/null || miss="$miss FqnTwo182 缺失 ⇒ B1 退回顶层快路，A 臂红集合会少一条（坑 567）"
grep -q 'VERIFY_ONLY") == "182A"' "$MAIN" 2>/dev/null || miss="$miss main.cj(VERIFY_ONLY=182A 未登记)"
grep -q '^    tFqn182()$' "$MAIN" 2>/dev/null || miss="$miss main.cj(全量面表未挂 tFqn182)"
# 锚点在位（注入件与仓内件任何一侧改形，都要在这里响亮地失败，而不是静默注不上）
grep -q 'if (qn.startsWith("mihomo.common.structure.OptVal<")) {' "$MAR" 2>/dev/null \
  || miss="$miss marshal.cj 的 OptVal FQN 字面量不在了（:495/:575 锚点失效）"
[ "$(grep -c 'if (qn.startsWith("mihomo.common.structure.OptVal<")) {' "$MAR")" = 2 ] \
  || miss="$miss marshal.cj 里该字面量出现次数≠2 ⇒ inj182 的多行锚点需同步改（A/B 臂靠后一行区分）"
grep -q 'if (qn.startsWith("mihomo.common.structure.OptVal<") || qn.startsWith("OptVal<")) {' "$STR" 2>/dev/null \
  || miss="$miss structure.cj:365 锚点变了（含简单名半，C 臂要的就是这一行）"
grep -q 'if (qn.startsWith("mihomo.common.orderedmap.OrderedMap<") || qn.startsWith("OrderedMap<")) {' "$STR" 2>/dev/null \
  || miss="$miss structure.cj:377 锚点变了（D 臂）"
if [ -n "$miss" ]; then
  echo "NC182 ABORT：前置未就绪 ⇒$miss"
  echo "  未执行任何判据，不得记绿（坑 499）"
  exit 1
fi

build(){   # 注入在仓内源码 ⇒ 主工程与 verify 都得重建，否则 verify 读旧 `.a`
  local n m v
  run "cd $K && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' > $O/nc182.build-core.log"
  n=$(grep -c 'cjpm build success' "$O/nc182.build-core.log")
  [ "$n" = 1 ] || { echo "BUILD-FAIL 主工程（success 标记数=$n，须恰为 1，坑 469；全文见 $O/nc182.build-core.log）"
                     grep -E 'error|ERROR|Killed|No space' "$O/nc182.build-core.log" | tail -4 | sed 's/^/    /'
                     return 1; }
  run "cd /home/zen/MiaoMeng/verify && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' > $O/nc182.build-verify.log"
  m=$(grep -c 'cjpm build success' "$O/nc182.build-verify.log")
  [ "$m" = 1 ] || { echo "BUILD-FAIL verify（success 标记数=$m，坑 469）"
                     grep -E 'error|ERROR|Killed|No space' "$O/nc182.build-verify.log" | tail -4 | sed 's/^/    /'
                     return 1; }
  v=$(sha256sum /home/zen/MiaoMeng/verify/target/release/bin/main | cut -c1-12)
  echo "  两工程构建 OK，面二进制 sha=${v}"
}

# face <PASS|FAIL> <期望红集合，逗号分隔且按字典序>
# 红集合为空但 RESULT: FAIL ⇒ 不是判据红，是跑挂了（坑 489 的"红必须是判据红"这一半）。
face(){
  local want=$1 wantset=$2 out rc got bad
  out=$(run "cd /home/zen/MiaoMeng/verify && VERIFY_ONLY=182A timeout 300 ./target/release/bin/main" 2>&1)
  bad=$(echo "$out" | grep -c '^FAIL')
  got=$(echo "$out" | grep '^FAIL' | grep -oP 'fqn182 \K[A-Z][0-9]+b?' | sort -u | paste -sd, -)
  echo "  $(echo "$out" | grep -E '^pass=' | tr -d '\n')  fail行=$bad 红集合=[${got}]"
  # got/want 一并打进出件：红集合只说明"红的是哪几条"，判据串的**形状**才是"红得对不对"的证据
  # （B 臂那条"兄弟字段也红"的推论就得靠 B4 的 got 串核对，不能只在注释里断言）。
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
    # 红集合精确比对（本腿相对 nc181 的加强处）
    [ "$got" = "$wantset" ] || { echo "  FATAL 红集合不符：期望 [$wantset]，实得 [$got]"; return 1; }
  fi
  echo "  ⇒ 符合期望（$rc 红集合=[${got}]）"
}

arm_target(){ case $1 in A|B) echo "$MAR";; C|D) echo "$STR";; esac; }
# ⚠ B 臂的期望红集合是 **B3+B4**，不是"只 B3"（2026-12-19 首跑实测 pass=15 fail=2 定案）：
#   :575 被拔断 ⇒ isEmptyValue 认不出任何 OptVal ⇒ 载体 FqnBox182 里**未设的 S** 一律不再省略。
#   B3（`Marshal(FqnBox182())` 期望 `{}`）与 B4（已设 B 期望 `{"b":true}`）**同用这个载体**，
#   于是 B4 实得 `{"b":true,"s":null}` 一并变红。红集合仍按**可达路径**算，不按"我改了哪一行"猜
#   —— 与 A 臂那次"只红 B1"的设计错误同源（坑 489/566）。
arm_set(){ case $1 in A) echo "B1,B4";; B) echo "B3,B4";; C) echo "C1,C2";; D) echo "C5";; esac; }
patch(){ run "python3 $G/inj182.py $1 $(arm_target $1)"; }

landed(){
  case $1 in
    A) grep -qF '// NC-A: :495 前缀与树不同源' "$MAR" ;;
    B) grep -qF '// NC-B: :575 前缀与树不同源' "$MAR" ;;
    C) grep -qF '// NC-C: 只改 FQN 半，简单名半留着' "$STR" ;;
    D) grep -qF '// NC-D: 只改 FQN 半' "$STR" ;;
  esac
}

restore(){
  local bad=0 pair f d
  for pair in "marshal.cj:$MAR" "structure.cj:$STR"; do
    f=${pair%%:*}; d=${pair#*:}
    [ -f "$BAK/$f" ] || { echo "  FATAL 备份件 $BAK/$f 缺失 ⇒ 无法自证还原"; bad=1; continue; }
    run "cp -p '$BAK/$f' '$d'" || { echo "  FATAL 还原命令失败（身份或通道，坑 529）⇒ 树状态未知"; bad=1; continue; }
    cmp -s "$BAK/$f" "$d" || { echo "  FATAL 还原后 $d 与备份不同（坑 529）"; bad=1; }
  done
  [ "$bad" = 0 ] || return 1
  echo "  还原已自证（2 件与备份逐字节一致）"
}

mkdir -p "$BAK" || { echo "FATAL 备份目录建不起来"; exit 1; }
cp -p "$MAR" "$STR" "$BAK/" || { echo "FATAL 备份失败"; exit 1; }
chown -R zen:zen "$BAK"
cleanup(){ restore; rmdir "$LOCK" 2>/dev/null; }
trap cleanup EXIT
rc_all=0

echo "== 1) 干净件必须先绿（否则后面所有 NC 都是空的）=="
build || { echo "NC182 ABORT：干净构建失败"; exit 1; }
face PASS "" || { echo "NC182 ABORT：182A 基线不绿，先修面再谈 NC"; exit 1; }

for m in A B C D; do
  case $m in
    A) t="marshal.cj:495 的 OptVal FQN 前缀指到改名后的名字 ⇒ 期望红 [$(arm_set $m)]";;
    B) t="marshal.cj:575 的 OptVal FQN 前缀同样改坏 ⇒ 期望红 [$(arm_set $m)]（isEmptyValue 认不出未设值）";;
    C) t="structure.cj:365 **只改 FQN 半**、简单名半留着 ⇒ 期望红 [$(arm_set $m)]（红即证明兜底是死代码，坑 568）";;
    D) t="structure.cj:377 的 OrderedMap FQN 半改坏 ⇒ 期望红 [$(arm_set $m)]";;
  esac
  echo "== NC-$m) $t =="
  if patch $m; then
    if landed $m; then
      if build; then
        bad=0
        for k in 1 2 3; do
          echo "  第 $k 趟"
          if ! face FAIL "$(arm_set $m)"; then bad=1; break; fi
        done
        if [ "$bad" = 0 ]; then
          echo "  ⇒ 3 趟红集合都等于期望 [$(arm_set $m)]：NC-$m 有牙"
        else
          echo "  ⇒ NC-$m 不符（没红、红错条或红超集合）⇒ 判据没咬住这一处（坑 489）"; rc_all=1
        fi
      else
        echo "  ⇒ 注入后构建没成，NC-$m 从未执行 ⇒ 不得记绿（坑 484）"; rc_all=1
      fi
    else
      echo "  ⇒ 注入未落地：payload 在传输途中被改（坑 516/526）"; rc_all=1
    fi
  else
    echo "  ⇒ 注入脚本自身失败，NC-$m 从未执行 ⇒ 不得记绿（坑 484/489）"; rc_all=1
  fi
  restore || { echo "NC182 ABORT：臂间还原不自证，后续读数不可信"; exit 1; }
  build || { echo "NC182 ABORT：还原后构建失败"; exit 1; }
done

echo "== Z) 还原后必须重新全绿 =="
face PASS "" || rc_all=1

chown zen:zen "$O/nc182.build-core.log" "$O/nc182.build-verify.log" 2>/dev/null
trap - EXIT
rm -rf "$BAK"
rmdir "$LOCK" 2>/dev/null
echo "NC182: $([ "$rc_all" = 0 ] && echo OK || echo FAIL)"
exit "$rc_all"
