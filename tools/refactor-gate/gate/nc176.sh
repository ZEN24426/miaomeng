#!/bin/bash
# 176A 面自检 + 三条反向对照（重构 Step2-⑥，任务 #84：ColorsEnabled 的环境探测缓存）。
# 可测性边界说清楚：这一刀把「运行期改环境变量」从可观测变成不可观测（有意的语义收窄，对齐 logrus
# 装配期读一次），所以 NC 的靶子是"缓存/优先级/兜底值"这三处写坏，而不是"有没有缓存"本身。
# 纪律：坑 435 绝不与套跑/性能腿并发；坑 468/475 构建与跑测一律 zen；坑 469 只认 cjpm build success 恰 1；
#      坑 489 注入不红就是没判；坑 499 前置没做齐不许空跑记绿；坑 487 不编辑在跑的 .sh；
#      坑 516/526 注入件独立成 inj176.py；坑 529 本腿自带 runuser ⇒ root 闸 + 回滚自证都在开头。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
LOG=/home/zen/MiaoMeng/miaomeng/src/log/log.cj
FACE=/home/zen/MiaoMeng/verify/src/t_logenv176.cj
MAIN=/home/zen/MiaoMeng/verify/src/main.cj
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
BAK=$O/src176.bak

run(){ runuser -u zen -- bash -c "$ENV; $1"; }

# 坑 529 处置：非 root 启动时 run() 只有 `runuser: may not be used by non-root users`（无 error 字样），
# 会被下游判据读成假裁决 ⇒ 必须在点火前 FATAL，而不是往下走。
[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
run "true" >/dev/null 2>&1 || { echo "FATAL runuser -u zen 通道不通（坑 529）"; exit 1; }
# 面里 176A.env-absent-default-off 的起点前提：宿主 CLI 会漏 CLICOLOR_FORCE=""（空串=开色），
# 带着它跑 ⇒ 基线就红，与改动无关 ⇒ 本腿自己定死起点，不靠调用方记得清。
run "true" >/dev/null 2>&1 && [ -z "${CLICOLOR_FORCE-}" ] || echo "  注意：宿主环境 CLICOLOR_FORCE=${CLICOLOR_FORCE-未设}，腿内已用 env -u 隔离"

miss=""
grep -q 'envColorRef' "$LOG" 2>/dev/null || miss="$miss log.cj(缓存尚未入树)"
[ -f "$FACE" ] || miss="$miss t_logenv176.cj(面未入树)"
grep -q '176A' "$MAIN" 2>/dev/null || miss="$miss main.cj(VERIFY_ONLY=176A 未登记)"
if [ -n "$miss" ]; then
  echo "NC176 ABORT：前置未就绪 ⇒$miss"
  echo "  未执行任何判据，不得记绿（坑 499）"
  exit 1
fi

build(){
  local n
  run "cd /home/zen/MiaoMeng/verify && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' > $O/nc176.build.log"
  n=$(grep -c 'cjpm build success' "$O/nc176.build.log")
  [ "$n" = 1 ] || { echo "BUILD-FAIL（success 标记数=$n，须恰为 1，坑 469；全文见 $O/nc176.build.log）"
                     grep -E 'error|ERROR|Killed|No space' "$O/nc176.build.log" | tail -4 | sed 's/^/    /'
                     return 1; }
}

face(){
  local want=$1 out rc bad
  out=$(run "cd /home/zen/MiaoMeng/verify && env -u CLICOLOR_FORCE -u CLICOLOR VERIFY_ONLY=176A timeout 600 ./target/release/bin/main" 2>&1)
  bad=$(echo "$out" | grep -c '^FAIL')
  echo "  $(echo "$out" | grep -E '^pass=' | tr -d '\n')  fail行=$bad"
  echo "$out" | grep '^FAIL' | head -20 | sed 's/^/    /'
  if echo "$out" | grep -q '^RESULT: PASS'; then rc=PASS; else rc=FAIL; fi
  [ "$rc" = "$want" ] || { echo "  ⇒ 期望 $want，实得 $rc：不符"; return 1; }
  echo "  ⇒ 符合期望（$rc）"
}

patch(){ run "python3 $G/inj176.py $1 $LOG"; }

# 落地校验：注入"跑成功了"不等于"注入了想要的东西"。三臂各查一条只有正确 payload 才会出现的字面量。
landed(){
  case $1 in
    A) grep -qF 'cached == 0 && false' "$LOG" ;;
    B) grep -qF 'colorsRef.load() && false' "$LOG" ;;
    C) grep -qF 'var resolved: UInt32 = 1' "$LOG" ;;
  esac
}

# 坑 529 处置②：还原也走 run()，身份/通道错了会静默失败 ⇒ 出声并逐字节自证，不自证就不算还原。
restore(){
  run "cp -p $BAK/log.cj $LOG && cp -p $BAK/t_logenv176.cj $FACE && cp -p $BAK/main.cj $MAIN" \
    || { echo "  FATAL 还原命令失败（身份或通道问题，坑 529）⇒ 树状态未知，别当已还原"; return 1; }
  local bad=0
  cmp -s "$BAK/log.cj" "$LOG" || { echo "  FATAL 还原后 log.cj 仍与备份不同（坑 529）"; bad=1; }
  cmp -s "$BAK/t_logenv176.cj" "$FACE" || { echo "  FATAL 还原后面文件与备份不同（坑 529）"; bad=1; }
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
build || { echo "NC176 ABORT：干净构建失败"; exit 1; }
face PASS || { echo "NC176 ABORT：176A 基线不绿，先修面再谈 NC"; exit 1; }

for m in A B C; do
  case $m in
    A) t="删缓存退回每条 getenv ⇒ cache-ignores-force-1/-0/-remove 必须红";;
    B) t="短路显式开关通道 ⇒ set-true-wins / set-true-beats-force-0 必须红";;
    C) t="未决兜底 2=关 写成 1=开 ⇒ env-absent-default-off 必须红";;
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
  restore || { echo "NC176 ABORT：臂间还原不自证，后续读数不可信"; exit 1; }
  build || { echo "NC176 ABORT：还原后构建失败"; exit 1; }
done

echo "== Z) 还原后必须重新全绿 =="
face PASS || rc_all=1

trap - EXIT
rm -rf "$BAK"
echo "NC176: $([ "$rc_all" = 0 ] && echo OK || echo FAIL)"
exit "$rc_all"
