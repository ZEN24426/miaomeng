#!/bin/bash
# 边 3 前置探针（任务 #133）：Cangjie 的「跨包类型别名再导出」到底成不成立、边界有多硬。
# 为什么必须先跑它：批 177 在 constant/auth.cj 写 `public type AuthenticatorT = Authenticator` 是
# 一次成功但未归因的孤例；边 3 的两条候选改法（只下沉别名 vs 整件搬迁 108 站点）的成本差一个数量级，
# 全押在"别名能不能替消费者挡住下层包"这一条上。按坑 536/550 的教训，这类运行期结论没有可复跑件就不许写进台账。
# 结论与判据含义见 records/EDGE3-VISIBILITY-133.md（含坑 562：别名只消源码边、不消符号边）。
#
# 两套工程：single = 单 cjpm 工程内三包（镜像今天的 miaomeng）；cross = protolib + app 两个 path 依赖包
# （镜像 Step 4 workspace 化之后的模块布局）——只测 single 会把"跨 .a 是否还成立"当成显然。
# 必须以 zen 跑（坑 468/475）；输出四行 PROBE133-* 加末行判定。
set -u
[ "$(id -u)" = 1000 ] || { echo "FATAL 本探针必须以 zen(uid 1000) 跑，当前 uid=$(id -u)（坑 468）"; exit 1; }
D=$(cd "$(dirname "$0")" && pwd)
source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1
export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative
export TMPDIR=/home/zen/cjtmp
W=$(mktemp -d /home/zen/cjtmp/probe180.XXXXXX)
fail=0
want_run(){   # want_run <日志名> <二进制> —— 三行读数必须全出，缺一就不许打 ok
  local tag=$1 bin=$2 out bad=0
  out=$("$bin" 2>&1)
  for k in 'P1 from-consumer/8080' 'P1c ok' 'P457 alias-new / local-via-alias'; do
    grep -qF "$k" <<<"$out" || { echo "PROBE133-FAIL $tag 运行读数缺「$k」"; bad=1; }
  done
  [ "$bad" = 0 ] && echo "PROBE133-RUN $tag ok" || fail=1
}

echo "== A1) single：别名穿过函数类型 / lambda 字面量 / 推断值取字段 =="
cp -rp "$D/single" "$W/single"
( cd "$W/single" && cjpm build > build.log 2>&1 ) || { echo "PROBE133-FAIL single 编译不过"; cat build.log 2>/dev/null; fail=1; }
# 入口件恒为 bin/main，同目录还有 <包名>.cjo —— 别拿 ls|head 取，会抓到 .cjo（本脚本首跑就栽在这）
B1="$W/single/target/release/bin/main"
[ -x "$B1" ] && want_run single "$B1" \
  || { echo "PROBE133-FAIL single 没出可执行件 $B1（编译静默失败）"; tail -20 "$W/single/build.log" 2>/dev/null; fail=1; }

echo "== A2) cross：protolib / app 分两个 cjpm 包（path 依赖）时是否仍成立 =="
cp -rp "$D/cross" "$W/cross"
( cd "$W/cross/app" && cjpm build > build.log 2>&1 ) || { echo "PROBE133-FAIL cross 编译不过"; tail -20 "$W/cross/app/build.log"; fail=1; }
B2="$W/cross/app/target/release/bin/main"
if [ -x "$B2" ]; then want_run cross "$B2"
  # A3) 坑 562 的可复跑证据：consumer 源码零 import leaf，但 leaf 符号照样进最终二进制
  n=$(nm -C "$B2" 2>/dev/null | grep -c 'protolib\.leaf')   # 必须打 $B2，写成 bin/app 会抓到不存在的件 ⇒ 读数恒 0（首跑实测）
  g=$(grep -c '^import protolib.leaf' "$W/cross/app/src/consumer/"*.cj | awk -F: '{s+=$2} END{print s}')
  [ "$g" = 0 ] || { echo "PROBE133-FAIL cross 的 consumer 竟引了 leaf（$g 行）⇒ 探针前提破了"; fail=1; }
  [ "$n" -gt 0 ] || { echo "PROBE133-FAIL 二进制里没有 leaf 符号 ⇒ 这条腿测不到"符号面未消边""; fail=1; }
  echo "PROBE133-NM cross consumer 零 import leaf，二进制内 leaf 符号 $n 处 ⇒ 别名只消源码边（坑 562）"
else echo "PROBE133-FAIL cross 没出可执行件 $B2（编译静默失败）"; fail=1; fi

echo "== A4) 负面对照：拔掉 mid 的别名行，必须编译失败（否则别名不承重、前面三条全不算数）=="
cp -rp "$D/single" "$W/neg"
sed -i 's|^public type Addition = leaf.Addition|// NC: 别名已拔除|' "$W/neg/src/mid/mid.cj"
if ( cd "$W/neg" && cjpm build > build.log 2>&1 ); then
  echo "PROBE133-FAIL 拔掉别名仍编译通过 ⇒ 别名不是承重点，本探针无牙，结论不得采信"; fail=1
else
  grep -qE "undeclared type name 'Addition'" "$W/neg/build.log" \
    && echo "PROBE133-NC 如预期变红（undeclared type name 'Addition'）" \
    || { echo "PROBE133-FAIL 负面对照是红了，但错因不是别名（见 $W/neg/build.log）"; fail=1; }
fi

rm -rf "$W"
echo "PROBE133: $([ "$fail" = 0 ] && echo OK || echo NEEDS-LOOK)"
exit "$fail"
