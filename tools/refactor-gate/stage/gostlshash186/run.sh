#!/bin/bash
# #23 单价台架（Go 侧对照；批 183 / 任务 #23）：与 `stage/sha1bench186` 逐字同口径，只是换成上游实现。
#
# 为什么必须有这条对照腿：#23 的原结论（`tracking/features.md:2770-2771`）写的是
# 「与上游 Go 的**结构性**差距一致，不再列为缺陷」。要判它到底是"结构性"还是"我方实现层没接硬件路径"，
# 唯一的尺子就是**同形状调用的上游单价**：上游 oracle 用的正是 `crypto/hmac` + `crypto/sha1`。
# 实测 Go 链式 2316–2498 MB/s vs 我方 410–427 MB/s（5.8×）⇒ 差距可实现，#23 改判为待处置
# （主证 `records/STLS23-153.md` §三/§五）。
#
# 两条腿：chain = write → Sum(nil) → write(mac[:4])（照仓颉侧 armA）；plain = 裸 SHA1 一次性写到底。
# 纪律：绑核 `taskset -c 3` 必须与 sha1bench186 一致，否则两表不可互比；
#      本目录**只存源码**（`gsh` 由 run.sh 现编，不入库）；打印 `go version` 把工具链版本钉进读数原件。
set -u
[ "$(id -u)" = 1000 ] || { echo "FATAL 本腿必须以 zen(uid 1000) 跑，当前 uid=$(id -u)（坑 468）"; exit 1; }
D=$(cd "$(dirname "$0")" && pwd)
O=${O:-/home/zen/cjtmp/gate/out}
TAG=${TAG:-a}
CPU=${CPU:-3}
mkdir -p "$O"
command -v go >/dev/null 2>&1 || { echo "FATAL 现场没有 go 工具链，这条对照腿无从谈起（坑 608 同源）"; exit 1; }

# 同样在临时目录里编：证据目录里不许留 `gsh` 二进制（import.sh 的整目录同步是 cp -a，会连它一起吸进仓）。
W=$(mktemp -d /home/zen/cjtmp/gostlshash186.XXXXXX)
cp -p "$D/main.go" "$D/go.mod" "$W/"
BLOG="$O/gostlshash.build.$TAG.log"
if ! (cd "$W" && go build -o gsh . > "$BLOG" 2>&1); then
  echo "FATAL go build 失败，见 $BLOG"; tail -20 "$BLOG"; exit 1
fi
[ -x "$W/gsh" ] || { echo "FATAL 产物不存在：$W/gsh"; exit 1; }

LOG="$O/gostlshash.$TAG.log"
{ go version; taskset -c "$CPU" "$W/gsh"; } > "$LOG" 2>&1
rc=$?
[ -s "$LOG" ] || { echo "FATAL 对照读数为零字节（坑 536），rc=$rc"; exit 1; }
cat "$LOG"
n=$(grep -c '^L=' "$LOG")
[ "$n" = 3 ] || { echo "GOSTLSHASH: FAIL 只有 $n 行 L=（应 3 行：4096/8192/16384）"; exit 1; }
[ "$rc" = 0 ] && echo "GOSTLSHASH: OK 三条腿对照已落 $LOG（与 sha1bench186 同绑 c$CPU）" \
              || { echo "GOSTLSHASH: FAIL rc=$rc"; exit 1; }
