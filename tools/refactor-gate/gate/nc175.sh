#!/bin/bash
# 175A 面自检 + 四条反向对照（重构 Step2 附案，任务 #86：RULE-SET 决策路径接线）。
#
# 启动身份：**必须 root**（本脚本内部用 runuser 把构建/跑测降到 zen，坑 468/475）。
# 若以 zen 启动，runuser 只会吐 "may not be used by non-root users"——里面没有 "error" 字样，
# 会被 build() 判成 BUILD-FAIL、被 face() 判成"注入后没红"，读起来像裁决其实是空跑（坑 514）。
#
# 可测性边界（务必先读，免得把"注入不红"误判成脚本坏）：
#   本面走的是 `RP.SetRuleProviders` → 快照 → `RuleSet.Match` 这条**纯函数链**，所以四条 NC 全部
#   打在 provider.cj / rule_set.cj 上。**executor.cj 那个调用点（RP.SetRuleProviders）不在面的
#   覆盖范围内**——面自己就是直接调 SetRuleProviders 的，删掉 hub 层的调用不会让面变红。
#   那条腿的反向对照由 gate/gperf85.sh 的 nc_rs 三档背书（删掉注入 ⇒ ① 档从"通"变"miss"）。
#   各 NC 咬的断言组互不重叠：A 咬命中腿，B 咬不命中腿，C 咬 isSrc 换回，D 咬 noResolveIP 屏蔽。
#
# 纪律：坑 435 绝不并发跑两个套跑实例；坑 469 构建成功只认 `cjpm build success`；
#      坑 484 root 侧改完必须 chown zen:zen；坑 489 判据不咬就是没牙；
#      坑 499 前置没做齐不许空跑记绿；坑 487 运行中的 .sh 不许编辑。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
PROV=/home/zen/MiaoMeng/miaomeng/src/rules/provider/provider.cj
RSET=/home/zen/MiaoMeng/miaomeng/src/rules/provider/rule_set.cj
FACE=/home/zen/MiaoMeng/verify/src/t_ruleset175.cj
MAIN=/home/zen/MiaoMeng/verify/src/main.cj
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
BAK=$O/src175.bak

if [ "$(id -u)" != 0 ]; then
  echo "NC175 ABORT：本脚本内部用 runuser 降到 zen，必须以 root 启动（坑 514）"
  exit 1
fi
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

# ---- 前置检查：#86 的三样东西必须都已入树，否则本脚本没有可判对象 ----
miss=""
[ -f "$G/inj175.py" ] || miss="$miss inj175.py(注入器不在，四条 NC 全都无从执行)"
grep -q 'func LookupRuleProvider(name: String)' "$PROV" 2>/dev/null || miss="$miss provider.cj(快照槽未入树)"
grep -q 'return LookupRuleProvider(ruleProviderName)' "$RSET" 2>/dev/null || miss="$miss rule_set.cj(getProvider 仍走 Tunnel)"
[ -f "$FACE" ] || miss="$miss t_ruleset175.cj(面未入树)"
grep -q '175A' "$MAIN" 2>/dev/null || miss="$miss main.cj(VERIFY_ONLY=175A 未登记)"
if [ -n "$miss" ]; then
  echo "NC175 ABORT：前置未就绪 ⇒$miss"
  echo "  未执行任何判据，不得记绿（坑 499）"
  exit 1
fi

build(){
  local n
  n=$(run "cd /home/zen/MiaoMeng/verify && cjpm build" 2>&1 \
      | sed -e 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
  [ "$n" = 1 ] || { echo "BUILD-FAIL（无 cjpm build success 标记，坑 469）"; return 1; }
}

# $1 = 期望（PASS|FAIL）
face(){
  local want=$1 out rc bad
  out=$(run "cd /home/zen/MiaoMeng/verify && VERIFY_ONLY=175A timeout 600 ./target/release/bin/main" 2>&1)
  bad=$(echo "$out" | grep -c '^FAIL')
  echo "  $(echo "$out" | grep -E '^pass=' | tr '\n' ' ' | sed 's/  */ /g')  fail行=$bad"
  echo "$out" | grep '^FAIL' | head -12 | sed 's/^/    /'
  if echo "$out" | grep -q '^RESULT: PASS'; then rc=PASS; else rc=FAIL; fi
  [ "$rc" = "$want" ] || { echo "  ⇒ 期望 $want，实得 $rc：不符"; return 1; }
  echo "  ⇒ 符合期望（$rc）"
}

# patch 走独立注入器 inj175.py，不再用嵌套 heredoc：外层双引号会把 python 源码里的 `""`
# 当成"关闭再重开引号"吃掉，锚点 `return (false, "")` 退化成 `return (false, )` ⇒ NC-B 静默未执行
# （首轮实测就是这样，见台账坑 516）。注入器锚点丢失必须硬失败，不许静默通过。
patch(){
  run "python3 $G/inj175.py $1"
}

restore(){ run "cp -p $BAK/provider.cj $PROV; cp -p $BAK/rule_set.cj $RSET; cp -p $BAK/t_ruleset175.cj $FACE; cp -p $BAK/main.cj $MAIN"; }

mkdir -p "$BAK" || { echo "FATAL 备份目录建不起来"; exit 1; }
cp -p "$PROV" "$RSET" "$FACE" "$MAIN" "$BAK/" || { echo "FATAL 备份失败"; exit 1; }
chown -R zen:zen "$BAK"
trap restore EXIT
rc_all=0

echo "== 0) 干净件必须先绿（否则后面所有 NC 都是空的）=="
build || { echo "NC175 ABORT：干净构建失败"; exit 1; }
face PASS || { echo "NC175 ABORT：175A 基线不绿，先修面再谈 NC"; exit 1; }

for m in A B C D; do
  case $m in
    A) t="读侧恒 None（=修复前形态）⇒ 所有 hit 类断言必须红";;
    B) t="未命中翻成放行 ⇒ 175A.miss-*/negative、175B.replaced-ip-gone 必须红";;
    C) t="删掉 isSrc 对称 SwapSrcDst ⇒ 175C.src-swapped-back-* 必须红";;
    D) t="noResolveIP 不屏蔽解析回调 ⇒ 175C.no-resolve-not-called 必须红";;
  esac
  echo "== NC-$m：$t =="
  if patch $m && build; then
    hit=0
    for k in 1 2 3; do
      echo "  第 $k 趟"
      if face FAIL; then hit=1; break; fi
    done
    [ "$hit" = 1 ] || { echo "  ⇒ 3 趟都没红：NC-$m 空洞，判据没牙（坑 489）"; rc_all=1; }
  else
    echo "  ⇒ 注入或构建没成，NC-$m 从未执行 ⇒ 不得记绿（坑 484/489）"; rc_all=1
  fi
  restore; build || { echo "NC175 ABORT：还原后构建失败"; exit 1; }
done

echo "== Z) 还原后必须重新全绿 =="
face PASS || rc_all=1

trap - EXIT
rm -rf "$BAK"
echo "NC175: $([ "$rc_all" = 0 ] && echo OK || echo FAIL)"
echo "  （executor.updateRules 的 SetRuleProviders 调用点不在面覆盖内，反向对照见 gate/gperf85.sh nc_rs 三档）"
exit "$rc_all"
