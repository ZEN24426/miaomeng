#!/bin/bash
# 180A 面自检 + 三条反向对照（批 177，任务 #107 定案的哨兵腿：std.sync.Mutex 可重入 / 递归计数 / 属主校验）。
#
# 为什么这条 NC 必须有：#107 的真值来自一次性探针（stage/mux180.cj），而注释里曾出现**相反**结论
# 且都自称"实测"（坑 559）。面把语义钉成判据，NC 再把"判据其实没咬"这种假绿钉掉——
# 三臂分别模拟三种"SDK 行为变了"的形态：不可重入、解锁不生效、完全没有互斥。
# 任何一臂不红，就说明对应那半条判据是空的（坑 489）。
#
# 与被测对象的关系：std.sync.Mutex 在 SDK 里，不能就地动刀 ⇒ 注入打在面自己的转发壳上
# （StdMutex180 / newMutex180）。转发壳只有一行方法体，去掉它等于去掉被测路径，所以注入形态
# 与真实语义偏差只在"谁来实现锁"，判据读的仍是同一条链。
#
# 纪律：坑 435 绝不与套跑/性能腿并发；坑 468/475 构建与跑面一律 zen；坑 469 只认 cjpm build success 恰 1；
#      坑 489 注入不红就是没判；坑 499 前置没做齐不许空跑记绿；坑 516/526 注入件独立成 inj180.py；
#      坑 529 本腿自带 runuser ⇒ 必须 root 启动，还原要逐字节自证；坑 536 每条自检拿真实产物验非零读数；
#      坑 537 pass 读数必须恰等于绿路径静态判据数（6）；坑 540 自带互斥锁；坑 541 开工前验 zen 可写；
#      坑 542 本件与 /home/zen/cjtmp/gate 台架副本必须逐字节一致；坑 558 每臂跑 3 趟不许只留单轮。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
FACE=/home/zen/MiaoMeng/verify/src/t_mutex180.cj
MAIN=/home/zen/MiaoMeng/verify/src/main.cj
PROBE=/home/zen/MiaoMeng/miaomeng/tools/refactor-gate/stage/mux180.cj
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
BAK=$O/src180.bak
WANTN=6   # 绿路径判据数：A/B/C/D/E/F 各 1（另有 3 处超时兜底站点，只在挂死时走，不计入绿路径）

run(){ runuser -u zen -- bash -c "$ENV; $1"; }

[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
run "true" >/dev/null 2>&1 || { echo "FATAL runuser -u zen 通道不通（坑 529）"; exit 1; }

LOCK=/tmp/nc180.lock
if ! mkdir "$LOCK" 2>/dev/null; then
  echo "FATAL 已有 NC180 实例在跑（$LOCK 存在）⇒ 不许并发；确认是中断残留后 rmdir $LOCK 再来（坑 540）"
  exit 1
fi

# 坑 541：注入与还原都要**写**面文件；构建只读，基线全绿兜不住属主被翻。
for f in "$FACE" "$MAIN"; do
  run "test -w $f" || { echo "FATAL $f 在 zen 侧不可写（属主被翻，坑 541）⇒ 先 chown zen:zen 再来"; exit 1; }
done
[ -f "$G/inj180.py" ] || { echo "FATAL 注入件未同步到台架（坑 542）：$G/inj180.py 不存在"; exit 1; }
cmp -s "$G/inj180.py" /home/zen/MiaoMeng/miaomeng/tools/refactor-gate/gate/inj180.py \
  || { echo "FATAL 台架注入件与仓内件不一致（坑 542）"; exit 1; }
cmp -s "$G/nc180.sh" /home/zen/MiaoMeng/miaomeng/tools/refactor-gate/gate/nc180.sh \
  || { echo "FATAL 台架 nc180.sh 与仓内件不一致（坑 542）"; exit 1; }

miss=""
grep -q 'func tMutex180' "$FACE" 2>/dev/null || miss="$miss t_mutex180.cj(面未入树)"
grep -q '180A' "$MAIN" 2>/dev/null || miss="$miss main.cj(VERIFY_ONLY=180A 未登记)"
grep -q '    tMutex180()' "$MAIN" 2>/dev/null || miss="$miss main.cj(全量面表未挂 tMutex180)"
grep -q 'class SpinMutex180' "$FACE" 2>/dev/null || miss="$miss t_mutex180.cj(对照件缺失 ⇒ NC-A 无从注入)"
[ -f "$PROBE" ] || miss="$miss stage/mux180.cj(#107 定案探针未入树)"
if [ -n "$miss" ]; then
  echo "NC180 ABORT：前置未就绪 ⇒$miss"
  echo "  未执行任何判据，不得记绿（坑 499）"
  exit 1
fi

build(){
  local n
  run "cd /home/zen/MiaoMeng/verify && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' > $O/nc180.build.log"
  n=$(grep -c 'cjpm build success' "$O/nc180.build.log")
  [ "$n" = 1 ] || { echo "BUILD-FAIL（success 标记数=$n，须恰为 1，坑 469；全文见 $O/nc180.build.log）"
                     grep -E 'error|ERROR|Killed|No space' "$O/nc180.build.log" | tail -4 | sed 's/^/    /'
                     return 1; }
}

face(){
  local want=$1 out rc bad got
  out=$(run "cd /home/zen/MiaoMeng/verify && VERIFY_ONLY=180A timeout 300 ./target/release/bin/main" 2>&1)
  bad=$(echo "$out" | grep -c '^FAIL')
  echo "  $(echo "$out" | grep -E '^pass=' | tr -d '\n')  fail行=$bad"
  echo "$out" | grep '^FAIL' | head -8 | sed 's/^/    /'
  if echo "$out" | grep -q '^RESULT: PASS'; then rc=PASS; else rc=FAIL; fi
  [ "$rc" = "$want" ] || { echo "  ⇒ 期望 $want，实得 $rc：不符"; return 1; }
  if [ "$want" = "PASS" ]; then
    got=$(echo "$out" | sed -n 's/^pass=\([0-9]*\) fail=.*/\1/p' | tail -1)
    # 坑 537：绿路径必须一条不少地跑完；少一条就是某段被静默跳过。
    [ "${got:-0}" = "$WANTN" ] || { echo "  FATAL pass 读数=$got ≠ 绿路径判据数=$WANTN ⇒ 有腿没跑到"; return 1; }
  else
    [ "${bad:-0}" -ge 1 ] || { echo "  FATAL 报 FAIL 却没有一条 ^FAIL 行：不是判据红，是跑挂了"; return 1; }
  fi
  echo "  ⇒ 符合期望（$rc）"
}

patch(){ run "python3 $G/inj180.py $1 $FACE"; }

landed(){
  case $1 in
    A) grep -qF '// NC-A: 换成不可重入自旋锁' "$FACE" ;;
    B) grep -qF '// NC-B: 解锁不生效' "$FACE" ;;
    C) grep -qF '// NC-C: 不上锁' "$FACE" && grep -qF '// NC-C: 不解锁' "$FACE" ;;
  esac
}

restore(){
  run "cp -p $BAK/t_mutex180.cj $FACE && cp -p $BAK/main.cj $MAIN" \
    || { echo "  FATAL 还原命令失败（身份或通道问题，坑 529）⇒ 树状态未知，别当已还原"; return 1; }
  local bad=0
  cmp -s "$BAK/t_mutex180.cj" "$FACE" || { echo "  FATAL 还原后面文件与备份不同（坑 529）"; bad=1; }
  cmp -s "$BAK/main.cj" "$MAIN" || { echo "  FATAL 还原后 main.cj 与备份不同（坑 529）"; bad=1; }
  [ "$bad" = 0 ] || return 1
  echo "  还原已自证（2 件与备份逐字节一致）"
}

mkdir -p "$BAK" || { echo "FATAL 备份目录建不起来"; exit 1; }
cp -p "$FACE" "$BAK/" && cp -p "$MAIN" "$BAK/" || { echo "FATAL 备份失败"; exit 1; }
chown -R zen:zen "$BAK"
cleanup(){ restore; rmdir "$LOCK" 2>/dev/null; }
trap cleanup EXIT
rc_all=0

echo "== 0) 干净件必须先绿（否则后面所有 NC 都是空的）=="
build || { echo "NC180 ABORT：干净构建失败"; exit 1; }
face PASS || { echo "NC180 ABORT：180A 基线不绿，先修面再谈 NC"; exit 1; }

for m in A B C; do
  case $m in
    A) t="构造换成不可重入自旋锁（模拟 SDK 改成非重入语义）⇒ M180-A 必须红";;
    B) t="unlock 成空操作（模拟解锁不生效、非法 unlock 被静默吞掉）⇒ M180-D 与 M180-E 必须红";;
    C) t="lock 与 unlock 都成空操作（模拟这把锁根本没有互斥）⇒ M180-B/C/E/F 必须红";;
  esac
  echo "== NC-$m) $t =="
  if patch $m; then
    if landed $m; then
      if build; then
        hit=0
        for k in 1 2 3; do
          echo "  第 $k 趟"
          if face FAIL; then hit=1; break; fi
        done
        [ "$hit" = 1 ] || { echo "  ⇒ 3 趟都没红：NC-$m 空洞，判据没牙（坑 489/558）"; rc_all=1; }
      else
        echo "  ⇒ 注入后构建没成，NC-$m 从未执行 ⇒ 不得记绿（坑 484）"; rc_all=1
      fi
    else
      echo "  ⇒ 注入未落地：payload 在传输途中被改（坑 516/526）"; rc_all=1
    fi
  else
    echo "  ⇒ 注入脚本自身失败，NC-$m 从未执行 ⇒ 不得记绿（坑 484/489）"; rc_all=1
  fi
  restore || { echo "NC180 ABORT：臂间还原不自证，后续读数不可信"; exit 1; }
  build || { echo "NC180 ABORT：还原后构建失败"; exit 1; }
done

echo "== Z) 还原后必须重新全绿 =="
face PASS || rc_all=1

trap - EXIT
rm -rf "$BAK"
rmdir "$LOCK" 2>/dev/null
echo "NC180: $([ "$rc_all" = 0 ] && echo OK || echo FAIL)"
exit "$rc_all"
