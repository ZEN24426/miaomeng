#!/bin/bash
# 172A 面自检 + 三条反向对照（重构 Step2-③，任务 #81）。
# 可测性边界（务必先读，免得把"注入不红"误判成脚本坏）：本面抓的是**同步语义与三条易改坏的
# 分支**，不是内存序——单字指针写在 x86-TSO 下即便裸 var 也实际原子，所以"退回裸 var"这种注入
# 预期就不红，故不列为 NC（见 task #81 描述）。三条 NC 各咬不同断言组，互不重叠。
# 纪律：坑 435 绝不并发跑两个套跑实例；坑 468/475 构建与跑测一律 zen；坑 469 构建成功只认
#      `cjpm build success`；坑 489 判据不咬就是没判；坑 499 前置没做齐不许空跑记绿；
#      坑 487 运行中的 .sh 不许编辑。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
PROV=/home/zen/MiaoMeng/miaomeng/src/rules/provider/provider.cj
FACE=/home/zen/MiaoMeng/verify/src/t_strategy172.cj
MAIN=/home/zen/MiaoMeng/verify/src/main.cj
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
BAK=$O/src172.bak

run(){ runuser -u zen -- bash -c "$ENV; $1"; }
# 坑 529 处置：本腿自带 runuser ⇒ 必须 root 启动，非 root 时 run() 只吐
# `runuser: may not be used by non-root users`（无 error 字样），会被下游判据读成假裁决。
if [ "$(id -u)" != 0 ]; then
  echo "FATAL 本脚本内部自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1
fi
run "true" >/dev/null 2>&1 || { echo "FATAL runuser -u zen 通道不通（坑 529）"; exit 1; }

# ---- 前置检查：#81 的三样东西必须都已入树，否则本脚本没有可判对象 ----
miss=""
grep -q 'func get(): RuleStrategy' "$PROV" 2>/dev/null || miss="$miss provider.cj(StrategyHolder 尚未换成原子节点)"
[ -f "$FACE" ] || miss="$miss t_strategy172.cj(面未入树)"
grep -q '172A' "$MAIN" 2>/dev/null || miss="$miss main.cj(VERIFY_ONLY=172A 未登记)"
if [ -n "$miss" ]; then
  echo "NC172 ABORT：前置未就绪 ⇒$miss"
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
  out=$(run "cd /home/zen/MiaoMeng/verify && VERIFY_ONLY=172A timeout 900 ./target/release/bin/main" 2>&1)
  bad=$(echo "$out" | grep -c '^FAIL')
  echo "  $(echo "$out" | grep -E '^(pass=|172D\.)' | tr '\n' ' ' | sed 's/  */ /g')  fail行=$bad"
  echo "$out" | grep '^FAIL' | head -20 | sed 's/^/    /'
  if echo "$out" | grep -q '^RESULT: PASS'; then rc=PASS; else rc=FAIL; fi
  [ "$rc" = "$want" ] || { echo "  ⇒ 期望 $want，实得 $rc：不符"; return 1; }
  echo "  ⇒ 符合期望（$rc）"
}

patch(){
  run "PROV=$PROV MODE=$1 python3 - <<'PY'
import os
prov, mode = os.environ['PROV'], os.environ['MODE']
def sub(s, old, new):
    assert s.count(old) == 1, '锚点不唯一或丢了：%s' % old.strip()[:60]
    return s.replace(old, new)
s = open(prov, encoding='utf-8').read()
if mode == 'A':      # set 空操作：写侧永不生效
    s = sub(s, '        ref.store(StrategyNode(v))', '        ()')
elif mode == 'B':    # get 钉死首个节点：读侧永远看不到刷新（"旧值钉死"的可测等价形）
    s = sub(s, '    private let ref: AtomicReference<StrategyNode>\n',
               '    private let ref: AtomicReference<StrategyNode>\n    private let latch: AtomicReference<StrategyNode>\n')
    s = sub(s, '        this.ref = AtomicReference<StrategyNode>(StrategyNode(v))',
               '        this.ref = AtomicReference<StrategyNode>(StrategyNode(v))\n'
               '        this.latch = AtomicReference<StrategyNode>(StrategyNode(v))')
    s = sub(s, '        return ref.load().v', '        return latch.load().v')
else:                # C：跳过构造期的 payload fallback 分支（provider.cj:93）
    s = sub(s, '            holderLocal.set(RulesParseInline(payload, holderLocal.get()))',
               '            holderLocal.set(holderLocal.get())')
open(prov, 'w', encoding='utf-8').write(s)
print('injected', mode)
PY"
}

restore(){ run "cp -p $BAK/provider.cj $PROV; cp -p $BAK/t_strategy172.cj $FACE; cp -p $BAK/main.cj $MAIN"; }

mkdir -p "$BAK" || { echo "FATAL 备份目录建不起来"; exit 1; }
cp -p "$PROV" "$FACE" "$MAIN" "$BAK/" || { echo "FATAL 备份失败"; exit 1; }
chown -R zen:zen "$BAK"
trap restore EXIT
rc_all=0

echo "== 0) 干净件必须先绿（否则后面所有 NC 都是空的）=="
build || { echo "NC172 ABORT：干净构建失败"; exit 1; }
face PASS || { echo "NC172 ABORT：172A 基线不绿，先修面再谈 NC"; exit 1; }

for m in A B C; do
  case $m in
    A) t="set 空操作（写侧永不生效）⇒ Initial/Update 可见性类断言必须红";;
    B) t="get 钉死首个节点（读侧不刷新）⇒ 同上，但抓的是读侧";;
    C) t="跳过 payload fallback 分支 ⇒ 172A.payload-* 必须红（只有 payload 腿能抓）";;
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
  restore; build || { echo "NC172 ABORT：还原后构建失败"; exit 1; }
done

echo "== Z) 还原后必须重新全绿 =="
face PASS || rc_all=1

trap - EXIT
rm -rf "$BAK"
echo "NC172: $([ "$rc_all" = 0 ] && echo OK || echo FAIL)"
exit "$rc_all"
