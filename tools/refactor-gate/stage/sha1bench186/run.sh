#!/bin/bash
# #23 单价台架（仓颉侧；批 183 / 任务 #23）：把 shadow-tls v3 数据面"每字节多做的功"拆成可比单价。
#
# 为什么必须单独跑它：`gate/perf183.sh` 只能给到"stls3 比 plain 慢 1.9×"这个**比值**，
# 而要把比值归到具体某一项，需要**无 syscall 的纯计算单价**去做加性核对——
# 结论在 `records/STLS23-153.md` §三：斜率差折算的边际单价 438（r3 454）MB/s vs
# 实测我方链式 HMAC-SHA1 410–427 MB/s ⇒ 一发 HMAC-SHA1 基本吃满整条斜率账。
#
# 三条腿（调用形状照抄数据面，不是随便写个循环）：
#   A 链式 HMAC-SHA1：write → sumKeep → write(mac[0..4])（transport/shadowtls/v3.cj:373/375）
#   B 裸 SHA1：一次性 write 到底、只在末尾 finish（隔离 common/sha1/sha1.cj:129-172 的 80 轮
#     压缩 + :130 每 64B 块一次 `Array<UInt32>(80)` 分配）
#   C 切片搬运 `dst[0..L] = src[0..L]`：给"整段临时拷贝"那几项定标尺（实测 30–43 GB/s，
#     比 SHA1 快两个数量级 ⇒ 搬运本来就不可能解释 1.9×）
#
# 档位口径：本工程 cjpm.toml **不加** `compile-option`，被测的 SHA1/HMAC 全在 path 依赖 `mihomo` 里，
#   而 `miaomeng/cjpm.toml` 已烤 `compile-option = "-O2"`（批 154-J 口径：该选项只作用于本包，不继承给根包）
#   ⇒ 单价就是出货档位的单价；台架自己的 main.cj 是 -O0，但它只做计时与循环，不参与被测单价。
#
# 纪律：必须以 zen(uid 1000) 跑（坑 468/475）；绑核 `taskset -c 3` 与 `stage/gostlshash186` 同口径，
#      否则两张单价表不可互比；cjpm 产物名是 `target/release/bin/main`（**不是**工程名）；
#      构建只认 `cjpm build success` 恰 1（坑 469）；读数零字节直接 FATAL（坑 536）；
#      本目录**只存源码**：`target/` 与 `cjpm.lock` 由 run.sh 在临时目录里现编（不入库）。
set -u
[ "$(id -u)" = 1000 ] || { echo "FATAL 本腿必须以 zen(uid 1000) 跑，当前 uid=$(id -u)（坑 468）"; exit 1; }
D=$(cd "$(dirname "$0")" && pwd)
O=${O:-/home/zen/cjtmp/gate/out}
TAG=${TAG:-a}
CPU=${CPU:-3}
mkdir -p "$O"
source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1
export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative
export TMPDIR=${TMPDIR:-/home/zen/cjtmp}

# 构建放临时目录（照 stage/probe180 的形状）：就地 cjpm build 会把 target/ 与 cjpm.lock 烤进证据件，
# 收盘 `import.sh` 的整目录同步是 `cp -a`，会把它们一起吸进仓（污染成 root 件，坑 541 同族）。
W=$(mktemp -d /home/zen/cjtmp/sha1bench186.XXXXXX)
cp -rp "$D/cjpm.toml" "$D/src" "$W/"
BLOG="$O/sha1bench.build.$TAG.log"
if ! (cd "$W" && cjpm build > "$BLOG" 2>&1); then
  echo "FATAL cjpm build 非零退出，全文见 $BLOG"; tail -20 "$BLOG"; exit 1
fi
n=$(grep -c 'cjpm build success' "$BLOG")
[ "$n" = 1 ] || { echo "FATAL 'cjpm build success' 命中 $n 次（应恰 1，坑 469）⇒ 不许拿没编出来的件读数当单价"; exit 1; }
BIN="$W/target/release/bin/main"     # 入口恒为 bin/main，同目录还有 sha1bench.cjo，别拿 ls|head 取
[ -x "$BIN" ] || { echo "FATAL 产物不存在：$BIN"; exit 1; }

LOG="$O/sha1bench.$TAG.log"
taskset -c "$CPU" "$BIN" > "$LOG" 2>&1
rc=$?
[ -s "$LOG" ] || { echo "FATAL 单价读数为零字节（坑 536），rc=$rc"; exit 1; }
cat "$LOG"
grep -c '^L=' "$LOG" | sed 's/^/SHA1BENCH legs=/'
[ "$rc" = 0 ] && echo "SHA1BENCH: OK 三条腿读数已落 $LOG（绑核 c$CPU，与 gostlshash186 同口径）" \
              || { echo "SHA1BENCH: FAIL rc=$rc"; exit 1; }
