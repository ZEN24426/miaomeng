#!/bin/bash
# 177A 面自检 + 三条反向对照（重构 Step2 追加一刀，任务 #95 定案：padTo 零装箱）。
# 可测性边界说清楚：这一刀是**纯实现替换**（输出必须逐字节不变），所以 NC 的靶子是"补零/宽度/顺序"
# 三处写坏；面本身不含任何"性能断言"——单价收益只在 bench95 里作归因，不进判据（坑 500）。
# 纪律：坑 435 绝不与套跑/性能腿并发；坑 468/475 构建与跑测一律 zen；坑 469 只认 cjpm build success 恰 1；
#      坑 489 注入不红就是没判；坑 499 前置没做齐不许空跑记绿；坑 487 不编辑在跑的 .sh；
#      坑 516/526 注入件独立成 inj177.py；坑 529 本腿自带 runuser ⇒ root 闸 + 回滚自证都在开头。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
LOG=/home/zen/MiaoMeng/miaomeng/src/log/log.cj
FACE=/home/zen/MiaoMeng/verify/src/t_logts177.cj
MAIN=/home/zen/MiaoMeng/verify/src/main.cj
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
BAK=$O/src177.bak

run(){ runuser -u zen -- bash -c "$ENV; $1"; }

[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
run "true" >/dev/null 2>&1 || { echo "FATAL runuser -u zen 通道不通（坑 529）"; exit 1; }

miss=""
grep -q 'var digits: Int64 = 1' "$LOG" 2>/dev/null || miss="$miss log.cj(零装箱尚未入树)"
[ -f "$FACE" ] || miss="$miss t_logts177.cj(面未入树)"
grep -q '177A' "$MAIN" 2>/dev/null || miss="$miss main.cj(VERIFY_ONLY=177A 未登记)"
if [ -n "$miss" ]; then
  echo "NC177 ABORT：前置未就绪 ⇒$miss"
  echo "  未执行任何判据，不得记绿（坑 499）"
  exit 1
fi

build(){
  local n
  run "cd /home/zen/MiaoMeng/verify && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' > $O/nc177.build.log"
  n=$(grep -c 'cjpm build success' "$O/nc177.build.log")
  [ "$n" = 1 ] || { echo "BUILD-FAIL（success 标记数=$n，须恰为 1，坑 469；全文见 $O/nc177.build.log）"
                     grep -E 'error|ERROR|Killed|No space' "$O/nc177.build.log" | tail -4 | sed 's/^/    /'
                     return 1; }
}

face(){
  local want=$1 out rc bad
  out=$(run "cd /home/zen/MiaoMeng/verify && VERIFY_ONLY=177A timeout 600 ./target/release/bin/main" 2>&1)
  bad=$(echo "$out" | grep -c '^FAIL')
  echo "  $(echo "$out" | grep -E '^pass=' | tr -d '\n')  fail行=$bad"
  echo "$out" | grep '^FAIL' | head -6 | sed 's/^/    /'
  if echo "$out" | grep -q '^RESULT: PASS'; then rc=PASS; else rc=FAIL; fi
  [ "$rc" = "$want" ] || { echo "  ⇒ 期望 $want，实得 $rc：不符"; return 1; }
  echo "  ⇒ 符合期望（$rc）"
}

patch(){ run "python3 $G/inj177.py $1 $LOG"; }

# 落地校验：注入"跑成功了"不等于"注入了想要的东西"。三臂各查一条只有正确 payload 才会出现的字面量。
landed(){
  case $1 in
    A) grep -qF 'while (z > 0 && false)' "$LOG" ;;
    B) grep -qF 'padTo(sb, dt.nanosecond, 6)' "$LOG" ;;
    C) grep -qF 'var z2 = width - digits' "$LOG" ;;
  esac
}

restore(){
  run "cp -p $BAK/log.cj $LOG && cp -p $BAK/t_logts177.cj $FACE && cp -p $BAK/main.cj $MAIN" \
    || { echo "  FATAL 还原命令失败（身份或通道问题，坑 529）⇒ 树状态未知，别当已还原"; return 1; }
  local bad=0
  cmp -s "$BAK/log.cj" "$LOG" || { echo "  FATAL 还原后 log.cj 仍与备份不同（坑 529）"; bad=1; }
  cmp -s "$BAK/t_logts177.cj" "$FACE" || { echo "  FATAL 还原后面文件与备份不同（坑 529）"; bad=1; }
  cmp -s "$BAK/main.cj" "$MAIN" || { echo "  FATAL 还原后 main.cj 仍与备份不同（坑 529）"; bad=1; }
  [ "$bad" = 0 ] || return 1
  echo "  还原已自证（3 件与备份逐字节一致）"
}

mkdir -p "$BAK" || { echo "FATAL 备份目录建不起来"; exit 1; }
cp -p "$LOG" "$FACE" "$MAIN" "$BAK/" || { echo "FATAL 备份失败"; exit 1; }
chown -R zen:zen "$BAK"
trap 'restore' EXIT
rc_all=0

echo "== 0) 干净件必须先绿（否则后面所有 NC 都是空的）=="
build || { echo "NC177 ABORT：干净构建失败"; exit 1; }
face PASS || { echo "NC177 ABORT：177A 基线不绿，先修面再谈 NC"; exit 1; }

for m in A B C; do
  case $m in
    A) t="补零循环恒假（不补零）⇒ 凡前导 0 的样本必须红";;
    B) t="纳秒宽度 9 写成 6 ⇒ 纳秒段必须红";;
    C) t="先写数字再补零（顺序反）⇒ 全红";;
  esac
  echo "== NC-$m：$t =="
  if patch $m; then
    if landed $m; then
      if build; then
        hit=0
        for k in 1 2 3; do
          echo "  第 $k 趟"
          if face FAIL; then hit=1; break; fi
        done
        [ "$hit" = 1 ] || { echo "  ⇒ 3 趟都没红：NC-$m 空洞，判据没牙（坑 489）"; rc_all=1; }
      else
        echo "  ⇒ 注入后构建没成，NC-$m 从未执行 ⇒ 不得记绿（坑 484）"; rc_all=1
      fi
    else
      echo "  ⇒ 注入未落地：payload 在传输途中被改（坑 516/526）"; rc_all=1
    fi
  else
    echo "  ⇒ 注入脚本自身失败，NC-$m 从未执行 ⇒ 不得记绿（坑 484/489）"; rc_all=1
  fi
  restore || { echo "NC177 ABORT：臂间还原不自证，后续读数不可信"; exit 1; }
  build || { echo "NC177 ABORT：还原后构建失败"; exit 1; }
done

echo "== Z) 还原后必须重新全绿 =="
face PASS || rc_all=1

trap - EXIT
rm -rf "$BAK"
echo "NC177: $([ "$rc_all" = 0 ] && echo OK || echo FAIL)"
exit "$rc_all"
