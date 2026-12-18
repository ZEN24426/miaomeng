#!/bin/bash
# #84 的定向归因腿：ColorsEnabled() 每条日志一次 getVariable 到底值多少 ns、分不分配。
# 任务 #84 原话是"未归因"——所以本腿的产数是"单价"，不是"改完变快了"。
#
# 判读口径（跑之前先认）：
#   1) 三臂同进程交替（[2/3]）只用于给 ns/op 的量级；进程间冷启动差异由 [3/3] 的单臂进程承担。
#   2) hit 与 cached 的 SINK 必须相等（同一判据、同一环境值），不等 ⇒ 两臂跑的不是同一条序列，作废（坑 500）。
#   3) |差值| 不大于轮间散布 ⇒ 只许写"未检出差异"，不许写"省了 X%"（坑 504）。
#   4) cached 臂的 minflt 明显低于 hit ⇒ 才有资格谈"每条日志省一次装箱"；持平则本刀只有 ns 级收益。
#
# 必须 root 启动（内部 runuser 降到 zen 调 cjc，非 root 时编译报错里没有 error 字样 ⇒ 假裁决，坑 514）。
set -u
S=/home/zen/cjtmp/stage
G=/home/zen/cjtmp/gate
O=$G/out
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

[ "$(id -u)" = 0 ] || { echo "ABORT：必须以 root 启动本脚本（内部 runuser 到 zen），当前 uid=$(id -u)（坑 514）"; exit 1; }
# 模式里刻意不含 bench84 —— 含了就自匹配，本腿永远点不着（坑 517/519）
if pgrep -f 'run_gate\.sh g0$' >/dev/null || pgrep -f '(nc17[0-9]|ref85|bench8[13])\.sh$' >/dev/null \
   || pgrep -f 'gperf85\.sh' >/dev/null || pgrep -f 'gate/(gperf|glog|gload|gctl|gstorm)[.]' >/dev/null; then
  echo "ABORT：全量套跑 / NC 链 / 性能腿在跑 ⇒ 本腿 CPU 密集，插进去会污染两边读数（坑 435/454）"
  exit 1
fi
[ -w "$S" ] || { echo "ABORT：stage 不可写（属主 $(stat -c %U:%G "$S")）⇒ 编译必失败，与被测无关（坑 484）"; exit 1; }
[ -f "$G/bench84.py" ] || { echo "ABORT：读数件 bench84.py 不在 ⇒ 编完也没人读数（坑 499）"; exit 1; }

echo "=== [1/3] 编译 bench84.cj ==="
out=$(run "cjc $S/bench84.cj -o $S/bench84.bin" 2>&1); rc=$?
plain=$(echo "$out" | sed -e 's/\x1b\[[0-9;]*m//g')
if [ "$rc" != 0 ] || [ ! -x "$S/bench84.bin" ]; then
  echo "编译失败 ⇒ 本腿不可判定（写法/环境问题，不是被测特性）"
  echo "$plain" | grep -E 'error|runuser|permission|No such' | head -8 | sed 's/^/    /'
  echo "$plain" | tail -4 | sed 's/^/    /'
  exit 1
fi
chown zen:zen "$S/bench84.bin" 2>/dev/null
echo "    ok：$S/bench84.bin"

echo "=== [2/3] 三臂同轮交替（hit→miss→cached 轮转先后手，坑 454）==="
run "$S/bench84.bin > $O/bench84.run.log 2>&1; echo rc=\$?"
tail -9 "$O/bench84.run.log" | sed 's/^/    /'

echo "=== [3/3] 单臂进程的堆行为（maxrss/minflt，一臂一进程）==="
for a in hit cached miss; do
  run "python3 $G/bench84.py $a $S/bench84.bin" 2>&1 | tail -1
done
rm -f "$S/bench84.bin"
echo "BENCH84 done"
