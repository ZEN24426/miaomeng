#!/bin/bash
# 批 190 主线（工单 READSIDE-193 §3）的红线①闸门驱动：编译并跑 stage/bench193.cj，
# 把"读侧每连接五次取锁 → 一次原子 load"的**收益上界**与**噪声底**一起量出来。
#
# 判读门（开跑前写死，不许跑完再挑）：
#   C1 六臂齐、轮号连续、各臂轮数 >=2；
#   C2 每连接累加值逐轮相同（防 hoist，坑 500）；
#   C3 每一对的两臂每连接累加值**互相相等** => 比的是"怎么拿"而不是"拿到什么"；
#   C4 竞争档的发布次数 >=200/轮 => 两臂承受同一节奏，否则配对作废（不许记成"无差异"）；
#   闸A 可测性：|配对差中位| > 轮间极差 才算可测，否则只许说"未检出差异"；
#   闸B walk 对的使命是证明"含遍历的读路径分辨不出取锁差"=> 判据是差值占单臂读数 <10%，
#      不是"必须复现 plain 对的符号与量级"（第一版拿后者当判据，把一条按设计就该淹没的腿
#      读成了尺子坏 —— 判据与被测腿的分辨力错配）；
#   闸门 定案：收益上界折算到**最有利于本改动**的 T=10us/连接档仍 < RESOLVE(=gperf 分辨力量级 3%)
#      => 拿不出可交差的同轮 A/B => 红线① 前提不成立 => 本批不动数据面。
#      T（每连接总成本）本腿**没有**实测出处 => 只给档位表，只用于否决、不用于承诺（坑 510）。
#
# 纪律：坑 435/454 —— 性能腿在跑时不得编译、不得插 CPU 密集进程；本腿自己也是 CPU 密集，故开头有闸。
# 坑 514/529 —— 必须 root 启动，内部 runuser 到 zen 调 cjc。
# 坑 656 —— 开跑第一动作印 $O 并断言落点在预期前缀内（只 cd 到沙箱不等于落点在沙箱）。
# 坑 179/649 —— 守卫（裸 echo + exit）先于一切副作用：此刻 $LOG 还不存在，FATAL 不走 tee。
set -u
G=${G:-/home/zen/cjtmp/gate}
S=${S:-/home/zen/cjtmp/stage}
O=$G/out
EXPECT=${MB193_EXPECT:-/home/zen/cjtmp}
LOG=$O/mb193.log
RUN=$O/mb193.run.log
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

# ---- 守卫先于一切副作用 ----
[ "$(id -u)" = 0 ] || { echo "FATAL 必须以 root 启动（内部自行 runuser 到 zen），当前 uid=$(id -u)"; exit 1; }
case "$O" in
  "$EXPECT"/*) : ;;
  *) echo "FATAL 落点越界（坑 656）O=$O 不在前缀 $EXPECT 内；沙箱跑请同行前缀赋值 G=… 或 MB193_EXPECT=…"; exit 1 ;;
esac
exec 9>/tmp/mb193.lock
flock -n 9 || { echo "FATAL 已有另一条 mb193 持锁 ⇒ 坑 435 不许并发"; exit 1; }
if pgrep -f 'gate/(gperf|glog|gload|gctl|gstorm|step19|close19|full)[.]' >/dev/null || pgrep -f 'glog\.py --bin' >/dev/null; then
  echo "FATAL 全量/性能腿在跑 ⇒ 本腿（含编译）不得插进去（坑 435/454）"
  pgrep -af 'gate/(gperf|glog|gload|gctl|gstorm|step19|close19|full)[.]' | head -3 | sed 's/^/    /'
  exit 1
fi
[ -w "$S" ] || { echo "FATAL stage 不可写（属主 $(stat -c %U:%G "$S")）⇒ 编译必失败，与本腿要测的无关（坑 484）"; exit 1; }
[ -f "$S/bench193.cj" ] || { echo "FATAL 找不到尺子件 $S/bench193.cj（先从仓内 stage 拷过来）"; exit 1; }

mkdir -p "$O"
: > "$LOG"
say(){ printf '%s\n' "$*" | tee -a "$LOG"; }

# 落点自证（正式判定痕，落盘）
say "落点 O=$O LOG=$LOG 前缀要求=$EXPECT 尺子=$S/bench193.cj 臂种=6 REPS=5"
say "机器 nproc=$(nproc) 负载 $(cat /proc/loadavg)"

out=$(run "cjc $S/bench193.cj -o $S/bench193.bin" 2>&1); rc=$?
plain=$(echo "$out" | sed -e 's/\x1b\[[0-9;]*m//g')
if [ "$rc" != 0 ]; then
  say "编译失败 ⇒ 本腿不可判定（写法/环境问题，不是被测形状）"
  echo "$plain" | grep -A6 'error:' | head -24 | sed 's/^/    /' | tee -a "$LOG"
  exit 1
fi
chown zen:zen "$S/bench193.bin" 2>/dev/null
say "编译 OK $(date +%H:%M:%S)"

run "$S/bench193.bin" > "$RUN" 2>&1; rc2=$?
[ "$rc2" = 0 ] || { say "运行失败 rc=$rc2"; tail -6 "$RUN" | sed 's/^/    /' | tee -a "$LOG"; exit 1; }
NARM=$(grep -c '^arm=' "$RUN")
say "逐臂行数（尺子实印，出处 mb193.run.log）$NARM 期望 6×5=30（坑 655 的带尺名口径）"
[ "$NARM" = 30 ] || { say "MB193: FAIL 逐臂行数 $NARM ≠ 30 ⇒ 六臂没跑齐"; exit 1; }

runuser -u zen -- python3 "$G/mb193judge.py" "$RUN" 2>&1 | tee -a "$LOG"
rc3=${PIPESTATUS[0]}
grep -q '^MB193: ' "$LOG" || { echo "FATAL 判定行没落盘（坑 179③：tee 异步刷盘可致消费端读到半截）"; exit 1; }
rm -f "$S/bench193.bin"
say "MB193 rc=run${rc2}/judge${rc3}"
exit $rc3
