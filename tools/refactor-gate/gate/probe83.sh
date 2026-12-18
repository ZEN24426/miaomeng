#!/bin/bash
# #83 前置探针：仓颉枚举的「内建相等 / 内建哈希」到底存不存在、以什么形状存在。
# 为什么先探再改：那 18 处 `return toString() == other.toString()` 的最优解（直接删自定义 ==/!=）
# 完全取决于编译器行为，而这件事没有文档可查、只能让编译器说。四件各自独立编译，
# 一个失败不遮蔽其余（否则「bare 不通过」会把「hash 键行不行」一起吞掉，只剩一条笼统的编译错误）。
# 判读口径：编译失败 ⇒ 该形状不存在（改动方案要降级）；编译过但语义不符 ⇒ 存在但不等价，更要警惕。
# 纪律：坑 435/454 —— 性能腿在跑时不得编译（构建的 CPU 会把 A/B 读数搅浑），故开头有闸。
set -u
S=/home/zen/cjtmp/stage
O=/home/zen/cjtmp/gate/out
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }
# runuser 只有 root 能用：以 zen 启动本脚本时每条 run() 都返回「may not be used by non-root users」，
# 阳性对照随即失败，整批探针被打印成「该形状不存在」——那是启动方式错，不是编译器说的（坑 489/508）。
[ "$(id -u)" = 0 ] || { echo "ABORT：必须以 root 启动本脚本（内部自行 runuser 到 zen），当前 uid=$(id -u)"; exit 1; }

if pgrep -f 'gate/(gperf|glog|gload|gctl|gstorm)[.]' >/dev/null || pgrep -f 'glog\.py --bin' >/dev/null; then
  echo "ABORT：性能腿在跑 ⇒ 探针（含编译）不得插进去（坑 435/454）"; exit 1
fi
# 环境闸：stage 之前是 root:root，cjc 写不进中间产物，四件全报「编译失败」——
# 那批失败会被下面的分支读成「内建相等/哈希不存在」，从而把 #83 的方案无缘无故降级（坑 484/489 同形）。
[ -w "$S" ] || { echo "ABORT：stage 不可写（属主 $(stat -c %U:%G "$S" 2>/dev/null)）⇒ 编译必失败，与本探针要测的语义无关"; exit 1; }
[ -x "$S" ] || mkdir -p "$S" 2>/dev/null

declare -A WANT=(
  [probe1_bare_eq]="true
true"
  [probe2_declared_eq]="true
true
true"
  [probe3_bare_hashkey]="true
true
true
true"
  [probe4_payload_eq]="true
false
true"
  [probe5_ref_eq]="true
true
true"
  [probe2b_decl_eq]="true
true"
  [probe3b_decl_hash]="true
true
true
true"
  [p6_ordinal]="true
false
true
true"
)
# absent = 这件**期望编译失败**（探针测的就是"某形状存不存在"，失败才是答案）；
# present = 这件必须编译通过且语义逐行相符，否则方案落不了地。
# 旧版把两件都算成 fail 并在收尾打印「有 4 件不达期望 ⇒ 方案需降级」——那是把「测到了不存在」
# 记成「工具链有问题」，方向反了。probe2/probe3 已拆成 2b/3b：前者同时含「声明 Equatable」与
# 「HashMap 泛型构造」两个未知点，报错时无法归因（坑 508 同族）。
declare -A MODE=(
  [probe1_bare_eq]=absent [probe5_ref_eq]=absent [probe2b_decl_eq]=absent
  [probe3b_decl_hash]=absent [probe3_bare_hashkey]=absent
  [probe4_payload_eq]=absent [p6_ordinal]=present
)
# probe2_declared_eq 已从循环里摘掉：它的失败其实是 `undeclared identifier 'Mapping'`（探针自身写法错），
# 而 undeclared identifier 与「形状不存在」在日志里长得一样 ⇒ 留着它就是把写法错记成裁决。
# 它想测的两件事已由 probe2b_decl_eq（只测声明补齐）与 probe3b_decl_hash（只测哈希补齐）分头覆盖。
# 「编译失败」本身还不够当结论：语法写错也是编译失败。所以每件 absent 探针都登记**它应当失败在哪句话**，
# 命中才算「该形状不存在」；失败原因不在表里 ⇒ 记不可判定（宁可退回人工，也不把探针自身的错读成编译器裁决）。
declare -A EXPECT_ERR=(
  [probe1_bare_eq]="invalid binary operator"
  [probe5_ref_eq]="expected expression after '=='|expected expression after '!='"
  [probe2b_decl_eq]="implementation of function or property is needed"
  [probe3b_decl_hash]="implementation of function or property is needed|do not match the constraint"
  [probe2_declared_eq]="undeclared identifier|do not match the constraint"
  [probe3_bare_hashkey]="do not match the constraint"
  [probe4_payload_eq]="invalid binary operator"
)
fail=0
absent=0
changed=0
envfail=0
# 阳性对照先行（坑 508）：这件已知必然通过，它不绿 ⇒ 工具链/目录/语法基线本身不成立，
# 后面四件的「编译失败」就一律不能读成「该形状不存在」。
cout=$(run "cjc $S/probe0_ok.cj -o $S/probe0_ok.bin" 2>&1); cr=$?
cplain=$(echo "$cout" | sed -e 's/\x1b\[[0-9;]*m//g')
cgot=""
[ "$cr" = 0 ] && cgot=$(run "$S/probe0_ok.bin" 2>&1)
if [ "$cr" != 0 ] || [ "$cgot" != "true
true" ]; then
  echo "ABORT：阳性对照 probe0_ok 未通过（rc=$cr 输出=$(printf '%s' "$cgot" | tr '\n' '/')）⇒ 工具链/语法基线不成立，本轮探针全部作废"
  echo "$cplain" | grep -E 'error' | head -4 | sed 's/^/    /'
  rm -f "$S"/probe0_ok.bin; exit 1
fi
echo "阳性对照 probe0_ok 通过 ⇒ 下面的失败才是被测形状的结论"
for n in probe1_bare_eq probe5_ref_eq probe2b_decl_eq probe3b_decl_hash probe3_bare_hashkey probe4_payload_eq p6_ordinal; do
  [ -f "$S/$n.cj" ] || { echo "$n 源件不在 $S/$n.cj ⇒ 不可判定"; envfail=$((envfail + 1)); continue; }
  out=$(run "cjc $S/$n.cj -o $S/$n.bin" 2>&1)
  rc=$?
  plain=$(echo "$out" | sed -e 's/\x1b\[[0-9;]*m//g')
  if [ "$rc" != 0 ] && echo "$plain" | grep -qiE 'permission denied|no space|command not found|no such file|cannot find -l|error while loading shared|may not be used'; then
    echo "$n 环境失败（$(echo "$plain" | grep -iE 'permission denied|no space|command not found|no such file|cannot find -l|error while loading|may not be used' | head -1)）"
    echo "    ⇒ **不可判定**：这不是编译器说该形状不存在，是工具链没跑起来。修环境重跑，别拿它降级方案。"
    envfail=$((envfail + 1)); continue
  fi
  if [ "$rc" != 0 ]; then
    exp=${EXPECT_ERR[$n]:-}
    if [ "${MODE[$n]}" = absent ] && [ -n "$exp" ] && echo "$plain" | grep -qE "$exp"; then
      printf '%-22s 编译器按预期拒绝 ⇒ 该形状不存在（%s）\n' "$n" \
        "$(echo "$plain" | grep -m1 'error:' | sed -e 's/^error: //' -e 's/\x1b\[[0-9;]*m//g' | cut -c1-70)"
      absent=$((absent + 1)); continue
    fi
    # 语法/写法错（`expected ... found`、`unclosed delimiter`、`is not a valid pattern`）说明**探针自己**没写对，
    # 编译器根本没走到「有没有内建 ==」那一步 ⇒ 拿它当「形状不存在」就是把判据的缺陷记成被测件的结论（坑 489）。
    if echo "$plain" | grep -qE "expected|unclosed delimiter|is not a valid pattern|syntax error"; then
      printf '%-22s 探针写法错（语法层）⇒ 不可判定，先修探针\n' "$n"
      echo "$plain" | grep -E 'error' | head -3 | sed 's/^/    /'
      envfail=$((envfail + 1)); continue
    fi
    if [ "${MODE[$n]}" = present ]; then
      printf '%-22s 落地件编译失败 ⇒ ordinal 形状不可行（这是结论，不是工具问题）\n' "$n"
      echo "$plain" | grep -E 'error' | head -3 | sed 's/^/    /'
      fail=$((fail + 1)); continue
    fi
    printf '%-22s 编译失败但原因不在 EXPECT_ERR 表里 ⇒ 不可判定（把该签名补进表再重跑）\n' "$n"
    echo "$plain" | grep -E 'error' | head -3 | sed 's/^/    /'
    envfail=$((envfail + 1)); continue
  fi
  got=$(run "$S/$n.bin" 2>&1)
  if [ "${MODE[$n]}" = absent ]; then
    printf '%-22s 编译通过了！与台账记录不符（输出 %s）⇒ SDK 语义变了，#83 方案须重估\n' "$n" \
      "$(echo "$got" | tr '\n' '/')"
    changed=$((changed + 1)); continue
  fi
  if [ "$got" = "${WANT[$n]}" ]; then
    printf '%-22s 编译通过 + 语义符合（%s）\n' "$n" "$(echo "$got" | tr '\n' '/')"
  else
    printf '%-22s 编译通过但语义不符：得到 %s 期望 %s\n' "$n" \
      "$(echo "$got" | tr '\n' '/')" "$(echo "${WANT[$n]}" | tr '\n' '/')"
    fail=$((fail + 1))
  fi
done
chown -R zen:zen "$S"/probe*.bin "$S"/p6_ordinal.bin "$S"/probe_*.json 2>/dev/null
# 三种收尾必须分开：环境失败 ⇒ 结论作废（不许拿来降级方案）；按预期被拒 ⇒ 有效发现；语义变化 ⇒ 台账过期。
if [ "$envfail" != 0 ]; then
  echo "PROBE83: $envfail 件环境/写法失败 ⇒ **不可判定，结论作废**，先修工具链或探针语法再重跑（不得拿来降级方案）"
  exit 1
fi
if [ "$changed" != 0 ]; then
  echo "PROBE83: $changed 件由「不存在」翻成「存在」⇒ 本台账 §八十三 的结论已过期，先按新语义重估再入树"
  [ "$fail" = 0 ] || exit 1
  exit 0
fi
echo "PROBE83: 按预期被拒 $absent 件（内建 ==/!=、枚举上的 ===、声明 Equatable/Hashable 自动补齐 —— 均不存在）；落地件 p6_ordinal $([ "$fail" = 0 ] && echo '语义相符 ⇒ 走 §八十三 的 ordinal 路线（手写 ordinal()+==/!=/hashCode 并保留 Equatable&Hashable 声明）' || echo '不符 ⇒ 本路线不成立，停在这里')"
rm -f "$S"/probe*.bin "$S"/p6_ordinal.bin
[ "$fail" = 0 ] || exit 1
exit 0
