#!/bin/bash
# #81（StrategyHolder 原子节点）的定向微基准外腿：编译 stage/bench81.cj，raw/atom 两臂同轮交替跑，
# 出「ns/次」+「页错误（堆行为）」两条对照。
#
# 为什么需要它（坑 510/511/513）：gperf85 的 rs 腿每连接才调一次 StrategyHolder.get()，
# 每连接 ms 级总成本里 ns 级的差根本分辨不出来 ⇒ 那条腿只能给"没断裂、没塌陷"的粗保护。
# 精细结论要挪到没有 ms 级噪声的地方跑，就是本件。
#
# 判读口径（跑之前先认）：
#   1) 读腿不做加速宣称：x86-TSO 下裸 var 的读与 acquire load 同一条 mov，而 LLVM 可以把 raw 臂
#      循环里的不变量载入提出（atom 臂的原子 load 不许提出）⇒ raw 读腿偏低首先怀疑被折叠。
#   2) 有意义的是写腿差 = 每次刷新多一个 Node81 分配；换算成端到端要说清
#      "每秒 set 次数（=健康检查频率 × provider 数）× 单价"，说不清就不许写进承诺（坑 504）。
#   3) |diff%| 不大于轮间散布 ⇒ 只许写"未检出差异"。
#   4) 两臂 SINK 必须相同且非 0，否则两臂跑的不是同一条序列 ⇒ 作废（坑 500）。
#
# 必须 root 启动（内部 runuser 降到 zen 调 cjc；非 root 时那串 "may not be used by non-root users"
# 里没有 error 字样，会被读成"编译失败"这种假裁决——坑 514）。
set -u
S=/home/zen/cjtmp/stage
G=/home/zen/cjtmp/gate
O=/home/zen/cjtmp/gate/out
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }
REPS=${REPS:-3}

[ "$(id -u)" = 0 ] || { echo "ABORT：必须以 root 启动本脚本（内部 runuser 到 zen），当前 uid=$(id -u)（坑 514）"; exit 1; }
if pgrep -f 'run_gate\.sh g0$' >/dev/null || pgrep -f '(nc17[0-9]|ref85|bench83)\.sh$' >/dev/null \
   || pgrep -f 'gperf85\.sh' >/dev/null || pgrep -f 'gate/(gperf|glog|gload|gctl|gstorm)[.]' >/dev/null; then
  echo "ABORT：全量套跑 / NC 链 / 性能腿在跑 ⇒ 本腿是 CPU 密集，插进去会污染两边读数（坑 435/454）"
  exit 1
fi
[ -w "$S" ] || { echo "ABORT：stage 不可写（属主 $(stat -c %U:%G "$S")）⇒ 编译必失败，与本腿要测的无关（坑 484）"; exit 1; }
[ -f "$G/bench81.py" ] || { echo "ABORT：采数驱动 bench81.py 不在 ⇒ 编完也没人读数（坑 499）"; exit 1; }

echo "=== [1/2] 编译 bench81.cj ==="
out=$(run "cjc $S/bench81.cj -o $S/bench81.bin" 2>&1); rc=$?
plain=$(echo "$out" | sed -e 's/\x1b\[[0-9;]*m//g')
if [ "$rc" != 0 ] || [ ! -x "$S/bench81.bin" ]; then
  echo "编译失败 ⇒ 本腿不可判定（写法/环境问题，不是被测特性）"
  echo "$plain" | grep -E 'error|runuser|permission|No such' | head -8 | sed 's/^/    /'
  echo "$plain" | tail -4 | sed 's/^/    /'
  exit 1
fi
chown zen:zen "$S/bench81.bin" 2>/dev/null
echo "    ok：$S/bench81.bin"

echo "=== [2/2] 两臂同轮交替采 ${REPS} 轮（raw→atom→raw→atom…，坑 454）==="
run "BINDIR=$S/bench81.bin REPS=$REPS LOG=$O/bench81.run.log python3 $G/bench81.py"
rc=$?
rm -f "$S/bench81.bin"
echo "BENCH81 rc=$rc"
exit $rc
