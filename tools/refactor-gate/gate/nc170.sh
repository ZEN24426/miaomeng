#!/bin/bash
# 170A 面自检 + 两条反向对照（重构 Step2-①，任务 #79）。
# 纪律：坑 435 绝不并发跑两个套跑实例（本脚本只在无套跑时启动）；坑 468/475 构建与跑测一律 zen；
#      坑 469 构建成功只认 `cjpm build success`；坑 489 判据不咬就是没判 —— 两条注入都必须变红；
#      坑 487 运行中的 .sh 不许编辑，要改先确认没有实例在跑。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
SRC=/home/zen/MiaoMeng/miaomeng/src/common/atomic/type.cj
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
BAK=$O/type.cj.bak170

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
  out=$(run "cd /home/zen/MiaoMeng/verify && VERIFY_ONLY=170A timeout 600 ./target/release/bin/main" 2>&1)
  bad=$(echo "$out" | grep -c '^FAIL')
  echo "  $(echo "$out" | grep -E '^pass=' | tr -d '\n')  fail行=$bad"
  echo "$out" | grep '^FAIL' | head -20 | sed 's/^/    /'
  if echo "$out" | grep -q '^RESULT: PASS'; then rc=PASS; else rc=FAIL; fi
  [ "$rc" = "$want" ] || { echo "  ⇒ 期望 $want，实得 $rc：不符"; return 1; }
  echo "  ⇒ 符合期望（$rc）"
}

patch(){ # $1 = A|B
  # 外层 bash 展开 $SRC/$1，内层用单引号 heredoc 保证 python 源码原样到手（别再让 $ 被二次吞掉）
  run "SRC=$SRC MODE=$1 python3 - <<'PY'
import os
p = os.environ['SRC']
mode = os.environ['MODE']
s = open(p, encoding='utf-8').read()
old = '        return ref.swap(Some(new))'
assert old in s, '锚点丢了：Swap 的返回行被改写过，NC 注入无处下手'
if mode == 'A':
    new = '        ref.swap(Some(new))\n        return None'
else:
    new = '        let d = ref.load()\n        ref.store(Some(new))\n        return d'
q = s.replace(old, new)
assert q != s
open(p, 'w', encoding='utf-8').write(q)
print('injected', mode)
PY"
}

restore(){ run "cp -p $BAK $SRC"; }

cp -p "$SRC" "$BAK" || { echo "FATAL 备份失败"; exit 1; }
trap restore EXIT
rc_all=0

echo "== 0) 干净件必须先绿（否则后面所有 NC 都是空的）=="
build || { echo "NC170 ABORT：干净构建失败"; exit 1; }
face PASS || { echo "NC170 ABORT：170A 基线不绿，先修面再谈 NC"; exit 1; }

echo "== NC-A：Swap 恒返回 None ⇒ A 段必须红 =="
if patch A && build; then
  face FAIL || rc_all=1
else
  echo "  ⇒ 注入或构建没成，NC-A 从未执行 ⇒ 不得记绿（坑 484/489）"; rc_all=1
fi
restore; build || { echo "NC170 ABORT：还原后构建失败"; exit 1; }

echo "== NC-B：Swap 拆成 load+store（失去原子性）⇒ D2 必须抓到重复旧值 =="
if patch B && build; then
  hit=0
  for k in 1 2 3 4 5; do
    echo "  第 $k 趟（竞争窗口小，多跑几趟确认判据真能咬住）"
    if face FAIL; then hit=1; break; fi
  done
  [ "$hit" = 1 ] || { echo "  ⇒ 5 趟都没红：NC-B 空洞，竞争面没牙（坑 489）"; rc_all=1; }
else
  echo "  ⇒ 注入或构建没成，NC-B 从未执行 ⇒ 不得记绿（坑 484/489）"; rc_all=1
fi

restore; build || { echo "NC170 ABORT：最终还原后构建失败"; exit 1; }
echo "== Z) 还原后必须重新全绿 =="
face PASS || rc_all=1

trap - EXIT          # 先摘 trap：否则下面的 rm 让 EXIT 里的 restore 扑空，报一句无害的 cannot stat
rm -f "$BAK"
echo "NC170: $([ "$rc_all" = 0 ] && echo OK || echo FAIL)"
exit "$rc_all"
