#!/bin/bash
# 171A 面自检 + 三条反向对照（重构 Step2-②，任务 #80）。
# 纪律：坑 435 绝不并发跑两个套跑实例（本脚本只在无套跑时启动）；坑 468/475 构建与跑测一律 zen；
#      坑 469 构建成功只认 `cjpm build success`；坑 489 判据不咬就是没判 —— 三条注入都必须变红；
#      坑 487 运行中的 .sh 不许编辑，要改先确认没有实例在跑；坑 499 判据没轮到执行也不得记绿。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
OBS=/home/zen/MiaoMeng/miaomeng/src/common/observable/observable.cj
LOG=/home/zen/MiaoMeng/miaomeng/src/log/log.cj
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
BAK=$O/src171.bak

run(){ runuser -u zen -- bash -c "$ENV; $1"; }
# 坑 529 处置：本腿自带 runuser ⇒ 必须 root 启动，非 root 时 run() 只吐
# `runuser: may not be used by non-root users`（无 error 字样），会被下游判据读成假裁决。
if [ "$(id -u)" != 0 ]; then
  echo "FATAL 本脚本内部自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1
fi
run "true" >/dev/null 2>&1 || { echo "FATAL runuser -u zen 通道不通（坑 529）"; exit 1; }

build(){
  local n
  n=$(run "cd /home/zen/MiaoMeng/verify && cjpm build" 2>&1 \
      | sed -e 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
  [ "$n" = 1 ] || { echo "BUILD-FAIL（无 cjpm build success 标记，坑 469）"; return 1; }
}

# $1 = 期望（PASS|FAIL）；打印末尾读数与所有 FAIL 行
face(){
  local want=$1 out rc bad
  out=$(run "cd /home/zen/MiaoMeng/verify && VERIFY_ONLY=171A timeout 600 ./target/release/bin/main" 2>&1)
  bad=$(echo "$out" | grep -c '^FAIL')
  echo "  $(echo "$out" | grep -E '^pass=' | tr -d '\n')  fail行=$bad"
  echo "$out" | grep '^FAIL' | head -20 | sed 's/^/    /'
  if echo "$out" | grep -q '^RESULT: PASS'; then rc=PASS; else rc=FAIL; fi
  [ "$rc" = "$want" ] || { echo "  ⇒ 期望 $want，实得 $rc：不符"; return 1; }
  echo "  ⇒ 符合期望（$rc）"
}

# patch A|B|C：每次只注入一处，锚点丢了就直接报错（不许静默跳过，坑 489）
patch(){
  run "OBS=$OBS LOG=$LOG MODE=$1 python3 - <<'PY'
import os
obs, lg, mode = os.environ['OBS'], os.environ['LOG'], os.environ['MODE']
def sub(path, old, new):
    s = open(path, encoding='utf-8').read()
    assert old in s, '锚点丢了 %s：%s' % (path, old.strip())
    assert s.count(old) == 1, '锚点不唯一 %s' % path
    open(path, 'w', encoding='utf-8').write(s.replace(old, new))
    print('injected', mode)
if mode == 'A':      # 短路条件取反：有订阅者时反而丢弃，无订阅者时照旧入队
    sub(obs, 'if (subs.load() == 0) {', 'if (subs.load() != 0) {')
elif mode == 'B':    # SetLevel 恒写 INFO：级别写不进去
    sub(lg, 'levelRef.store(UInt32(LogLevelValue(newLevel)))', 'levelRef.store(UInt32(1))')
else:                # Retain 空转：门永远不开
    sub(obs, 'subs.fetchAdd(1)', 'subs.fetchAdd(0)')
PY"
}

restore(){ run "cp -p $BAK/t_log171.cj /home/zen/MiaoMeng/verify/src/t_log171.cj; cp -p $BAK/observable.cj $OBS; cp -p $BAK/log.cj $LOG"; }

mkdir -p "$BAK" || { echo "FATAL 备份目录建不起来"; exit 1; }
cp -p "$OBS" "$LOG" /home/zen/MiaoMeng/verify/src/t_log171.cj "$BAK/" || { echo "FATAL 备份失败"; exit 1; }
chown -R zen:zen "$BAK"
trap restore EXIT
rc_all=0

echo "== 0) 干净件必须先绿（否则后面所有 NC 都是空的）=="
build || { echo "NC171 ABORT：干净构建失败"; exit 1; }
face PASS || { echo "NC171 ABORT：171A 基线不绿，先修面再谈 NC"; exit 1; }

for m in A B C; do
  case $m in
    A) t="短路条件取反（有订阅者反而丢）⇒ 投递类断言必须红";;
    B) t="SetLevel 恒写 INFO ⇒ A 段级别往返必须红";;
    C) t="Retain 空转（门永远不开）⇒ 投递类断言必须红";;
  esac
  echo "== NC-$m：$t =="
  if patch $m && build; then
    hit=0
    for k in 1 2 3; do   # 竞争/时序相关的注入多跑几趟，确认判据真能咬住
      echo "  第 $k 趟"
      if face FAIL; then hit=1; break; fi
    done
    [ "$hit" = 1 ] || { echo "  ⇒ 3 趟都没红：NC-$m 空洞，判据没牙（坑 489）"; rc_all=1; }
  else
    echo "  ⇒ 注入或构建没成，NC-$m 从未执行 ⇒ 不得记绿（坑 484/489）"; rc_all=1
  fi
  restore; build || { echo "NC171 ABORT：还原后构建失败"; exit 1; }
done

echo "== Z) 还原后必须重新全绿 =="
face PASS || rc_all=1

trap - EXIT
rm -rf "$BAK"
echo "NC171: $([ "$rc_all" = 0 ] && echo OK || echo FAIL)"
exit "$rc_all"
