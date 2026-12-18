#!/usr/bin/env bash
# 把仓库里的门禁台架铺到目标机（单向：repo -> bench），铺的过程中重写根路径。
#
# 仓库里存的是**验证机上的原文**：本轮全部 NC/性能结论都由这些字节产生。不在仓库里把
# /home/zen 改成 ${VAR}——脚本体里有大量单引号字符串（ENV='source /home/zen/... envsetup.sh'），
# 那种位置变量根本不展开，改完就是一条从没验证过的腿（坑 487/499 同族）。
# 参数化放到安装这一步做：纯文本替换，落地后仍是绝对路径，与验证机行为逐字对齐。
#
# 用法：bash install.sh                       # 铺到 $HOME/cjtmp
#       bash install.sh /data/zen/cjtmp       # 指定台架目录
#       KIT_SRC=/home/zen bash install.sh     # 原文里烤死的根（默认 /home/zen）
# 布局要求（脚本体里烤的就是这三个，install 会先查）：
#   <前缀>/MiaoMeng/{miaomeng,verify}   被测树 + verify 面
#   <前缀>/cangjie/cangjie              Cangjie SDK（版本必须与原版逐字节一致）
#
# 身份：必须用**跑测的那个账户**执行（验证机上是 zen/uid 1000）。root 跑会把整棵树铺进
# /root 并把 out/ 属主刷成 root，后续以 zen 点火就是权限失败假裁决（坑 515 同族）。
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="${KIT_SRC:-/home/zen}"
DST_ROOT="${HOME:?HOME 未设置}"
TARGET="${1:-$DST_ROOT/cjtmp}"

[ -d "$HERE/gate" ] && [ -d "$HERE/stage" ] || { echo "ABORT：$HERE 下没有 gate/ 与 stage/"; exit 1; }
if [ "$(id -u)" = 0 ]; then
  echo "ABORT：本脚本要以便签账户跑（当前 root，\$HOME=$DST_ROOT）⇒ 台架会铺进 /root 且 out/ 属主错（坑 515）"
  echo "      正确姿势：runuser -u zen -- bash $HERE/install.sh"
  exit 1
fi
if [ "$TARGET" = "$SRC" ] || [ "$TARGET" = "$SRC/cjtmp" ]; then
  echo "NOTE：目标就是验证机原路径，重写是幂等的（等价于校验仓库副本可用）"
fi

echo "== 布局检查（前缀 $DST_ROOT）=="
miss=""
for d in "MiaoMeng/miaomeng" "MiaoMeng/verify" "cangjie/cangjie"; do
  [ -d "$DST_ROOT/$d" ] || miss="$miss $d"
done
if [ -n "$miss" ]; then
  echo "ABORT：缺目录$miss ⇒ 腿会在编译/取数那步失败，看着像被测特性坏了（坑 484）"
  exit 1
fi
[ -f "$DST_ROOT/cangjie/cangjie/envsetup.sh" ] || echo "WARN：envsetup.sh 不在 ⇒ 性能腿的 ENV 串指空（静态腿 G1 不受影响）"
# 性能腿还要 cjtmp 下的负载目录（gperf85.sh 烤死 C85=<前缀>/cjtmp/perf167/cfg85、D=<前缀>/cjtmp/hy2perf），
# 这些**不在交付清单里**（只收工装文本，不收大体积负载）⇒ 新机上是"能铺、能跑静态与 NC、跑不了性能腿"。
if [ ! -d "$TARGET/perf167" ] || [ ! -d "$TARGET/hy2perf" ]; then
  echo "NOTE：$TARGET 下没有 perf167/ 与 hy2perf/ 负载目录 ⇒ gperf.sh / gperf85.sh 这条链在新机上跑不起来"
  echo "      （交付范围只含工装文本：静态腿 G1–G3、全量 g0、各 NC 门槛腿都自洽）"
fi

echo "== 铺设 =="
mkdir -p "$TARGET/gate" "$TARGET/stage" "$TARGET/cand"
# 用 cp 而不是 rsync：验证机上没装 rsync，交付脚本第一步就 "command not found" 是最难查的假故障。
# 覆盖式安装（不删目标已有文件）⇒ 已有的 out/ 证据不会被抹掉（坑 489：读数没了没法复核）。
cp -a "$HERE/gate/." "$TARGET/gate/"
cp -a "$HERE/stage/." "$TARGET/stage/"
mkdir -p "$TARGET/gate/out"
# 基线与噪声带的**读取位置**是 out/（腿脚本里烤的就是 $O/baseline.json、$O/perf.noise.json），
# 仓库却把它们放在 records/（out/ 不进 git）⇒ 安装时必须放回去，否则新机器上
# `run_gate.sh check` 会"没有基线"，性能腿会退回固定 3% 红线——那正是坑 510 要防的假精确。
if [ -d "$HERE/records" ]; then
  for j in baseline.json perf.noise.json perf85.noise.json facts.nc.json; do
    [ -f "$HERE/records/$j" ] && cp -p "$HERE/records/$j" "$TARGET/gate/out/$j" || true
  done
  echo "    基线/噪声带已放回 out/：$(ls -1 "$TARGET"/gate/out/*.json 2>/dev/null | xargs -n1 basename | tr '\n' ' ')"
fi
# 先长后短：腿脚本里烤的是 `<前缀>/cjtmp/gate`（G=/home/zen/cjtmp/gate），只换根会把台架目录
# 指回 $HOME/cjtmp ⇒ 传了第二个 TARGET 却仍往第一份的 out/ 写证据（覆盖读数，坑 489 同族）。
find "$TARGET/gate" "$TARGET/stage" -type f \
  \( -name '*.sh' -o -name '*.py' -o -name '*.txt' -o -name '*.map' -o -name '*.tsv' -o -name '*.yaml' -o -name '*.cj' \) \
  -print0 | xargs -0 sed -i -e "s|$SRC/cjtmp|$TARGET|g" -e "s|$SRC/|$DST_ROOT/|g"

echo "== 自检 =="
for f in "$TARGET"/gate/*.sh; do bash -n "$f" || { echo "SYNTAX FAIL $f"; exit 1; }; done
for f in "$TARGET"/gate/*.py; do python3 -m compileall -q "$f" >/dev/null || { echo "SYNTAX FAIL $f"; exit 1; }; done
if [ "$SRC" = "$DST_ROOT" ]; then
  # 同机安装（只是换了台架目录）⇒ 残留判定会假报警：脚本里那些指回 $SRC 的**绝对路径本来就是对的**
  # （artifacts/verify/cangjie 都在原处）。这种情形只需确认 cjtmp 已按 TARGET 重定向。
  echo "    路径自检：前缀未变（$SRC），只核对 cjtmp 是否已重定向到 $TARGET"
  left=$(grep -rl --exclude-dir=__pycache__ "$SRC/cjtmp" "$TARGET/gate" "$TARGET/stage" 2>/dev/null | head -3 || true)
else
  left=$(grep -rl --exclude-dir=__pycache__ "$SRC/" "$TARGET/gate" "$TARGET/stage" 2>/dev/null | head -3 || true)
fi
[ -z "$left" ] || echo "WARN：仍有指回 $SRC 的残留 ⇒ 这些腿在别人机上会指空：$(echo "$left" | tr '\n' ' ')"
rm -rf "$TARGET/gate/__pycache__"
if [ ! -f "$TARGET/gate/gcspy.so" ] && command -v cc >/dev/null 2>&1; then
  cc -O2 -shared -fPIC -o "$TARGET/gate/gcspy.so" "$TARGET/gate/gcspy.c" -ldl \
    && echo "    gcspy.so 已重建（GC 计数探针，缺它则性能腿少一栏）" \
    || echo "WARN：gcspy.c 编译失败 ⇒ 性能腿自动降级为 GC 探针 off"
fi
chmod +x "$TARGET"/gate/*.sh 2>/dev/null || true
echo "INSTALL ok -> $TARGET（gate $(ls -1 "$TARGET"/gate/*.sh | wc -l) 条腿 / stage $(ls -1 "$TARGET"/stage/*.cj | wc -l) 件）"
cat <<EOF

下一步（身份口径见 README，坑 515；一条命令只点一个腿，坑 517）：
  静态门禁   bash $TARGET/gate/run_gate.sh check g1,g2,g3      # 与 records/baseline.json 比对，红即退出码 1
  批内门槛   runuser -u zen -- bash $TARGET/gate/nc175.sh      # 自带 runuser，必须 root 启动
  全量套跑   runuser -u zen -- bash -c 'cd $TARGET/gate && bash run_gate.sh g0'
EOF
