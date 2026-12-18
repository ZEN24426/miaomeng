#!/bin/bash
# 任务 #85 的 REF 件：把 StrategyHolder 退回 #81 之前的「裸 var」形状，单独编一个临时件。
#
# 为什么要专门造 REF（坑 513）：出货件（artifacts/beta1）上 RULE-SET 路径**不可达**——
# #86 修复前 RP.SetTunnel 零调用点 ⇒ RuleSet.Match 恒不命中。拿它当 BASE 建噪声带，
# rs 腿量的是死路径；A/B 两臂必须走**同一条可达路径**才有意义，所以
#   REF  = 当前树 − #81 的 holder 改写（裸 var，其余全含）
#   CAND = 当前树（含 #86 接线 + #81 原子节点），即 $OUT/miaomengcli.ruleset175
# 于是 baseline 建带用 `BASE=REF CAND=REF`，判差值用 `BASE=REF CAND=CAND`。
#
# REF 只是量具，绝不入树、绝不落 artifacts/beta1；跑完必须把 provider.cj 还原并重建，
# 否则下一个脚本拿到的是被退回的裸 var 树（坑 484 同族：改完要还）。
# 必须 **root** 启动：本脚本内部用 runuser 降到 zen 构建，非 root 启动只会吐
# "runuser: may not be used by non-root users"，那串里没有 error 字样，会被读成构建失败（坑 514）。
#
# 纪律：坑 468/475 构建一律 zen；坑 469 只认恰好一条 `cjpm build success`；
#      坑 435 不与全量套跑/NC 链并发（开头等待）；坑 487 运行中的 .sh 不许编辑。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
OUT=/home/zen/cjtmp/cand
PROV=/home/zen/MiaoMeng/miaomeng/src/rules/provider/provider.cj
BAK=$O/srcRef.bak
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative:${LD_LIBRARY_PATH:-}; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

[ "$(id -u)" = 0 ] || { echo "REF85 ABORT：必须 root 启动（内部 runuser 降到 zen，坑 514）"; exit 1; }
if pgrep -f 'run_gate\.sh g0$' >/dev/null || pgrep -f '(nc17[0-9]|bench81|bench83|step2[a-g])\.sh$' >/dev/null \
   || pgrep -f 'gperf85\.sh' >/dev/null; then
  echo "REF85 ABORT：全量套跑 / NC 链 / 性能腿正在跑 ⇒ 构建会争用 CPU 并污染其读数（坑 435）"
  exit 1
fi
grep -q 'private let ref: AtomicReference<StrategyNode>' "$PROV" \
  || { echo "REF85 ABORT：provider.cj 里找不到 #81 的原子 holder 锚点（树已变，锚点要重写）"; exit 1; }

mkdir -p "$BAK" "$OUT" || exit 1
cp -p "$PROV" "$BAK/" || { echo "FATAL 备份失败"; exit 1; }
chown -R zen:zen "$BAK"
trap 'run "cp -p $BAK/provider.cj $PROV"' EXIT

build(){
  local tag=$1 n
  run "cd /home/zen/MiaoMeng/miaomeng && cjpm build" 2>&1 \
    | sed -e 's/\x1b\[[0-9;]*m//g' | tee "$OUT/build-miaomeng.$tag.log" >/dev/null
  n=$(grep -c 'cjpm build success' "$OUT/build-miaomeng.$tag.log")
  [ "$n" = 1 ] || { echo "FATAL 内核库 success 标记数=$n（坑 469）"; sed -n '1,25p' "$OUT/build-miaomeng.$tag.log"; return 1; }
  run "cd /home/zen/MiaoMeng/mihomo-cli && cjpm build" 2>&1 \
    | sed -e 's/\x1b\[[0-9;]*m//g' | tee "$OUT/build-cli.$tag.log" >/dev/null
  n=$(grep -c 'cjpm build success' "$OUT/build-cli.$tag.log")
  [ "$n" = 1 ] || { echo "FATAL CLI success 标记数=$n（坑 469）"; sed -n '1,25p' "$OUT/build-cli.$tag.log"; return 1; }
}

echo "== [1/4] 注入：StrategyHolder 退回裸 var（= #81 之前的形状）=="
run "PROV=$PROV python3 - <<'PY'
import os
p = os.environ['PROV']
s = open(p, encoding='utf-8').read()
old = ('class StrategyHolder {\n'
       '    private let ref: AtomicReference<StrategyNode>\n'
       '\n'
       '    init(v: RuleStrategy) {\n'
       '        this.ref = AtomicReference<StrategyNode>(StrategyNode(v))\n'
       '    }\n'
       '\n'
       '    func get(): RuleStrategy {\n'
       '        return ref.load().v\n'
       '    }\n'
       '\n'
       '    func set(v: RuleStrategy): Unit {\n'
       '        ref.store(StrategyNode(v))\n'
       '    }\n'
       '}')
new = ('class StrategyHolder {\n'
       '    private var raw: RuleStrategy\n'
       '\n'
       '    init(v: RuleStrategy) {\n'
       '        this.raw = v\n'
       '    }\n'
       '\n'
       '    func get(): RuleStrategy {\n'
       '        return raw\n'
       '    }\n'
       '\n'
       '    func set(v: RuleStrategy): Unit {\n'
       '        raw = v\n'
       '    }\n'
       '}')
assert s.count(old) == 1, 'holder 锚点不唯一或丢了'
open(p, 'w', encoding='utf-8').write(s.replace(old, new))
print('injected REF (bare var)')
PY" || { echo "REF85 ABORT：注入没成，后面全是空的（坑 499）"; exit 1; }
chown zen:zen "$PROV"

echo "== [2/4] 编 REF 件 =="
build ref85 || { echo "REF85 ABORT：REF 构建失败"; exit 1; }
SRC=/home/zen/MiaoMeng/mihomo-cli/target/release/bin/main
[ -x "$SRC" ] || { echo "FATAL 找不到产物 $SRC"; exit 1; }
REF="$OUT/miaomengcli.ref85"
cp -p "$SRC" "$REF"
sr=$(sha256sum "$REF" | cut -d' ' -f1)
echo "REF  $sr  size=$(stat -c%s "$REF")"

echo "== [3/4] 还原 provider.cj 并重建（把树放回 CAND 形状）=="
run "cp -p $BAK/provider.cj $PROV"
chown zen:zen "$PROV"
build candback || { echo "REF85 FATAL：还原后构建失败 ⇒ 树处于半改状态，立刻人工介入"; exit 1; }
SC="$OUT/miaomengcli.ruleset175"
if [ -f "$SC" ]; then
  sc=$(sha256sum "$SC" | cut -d' ' -f1)
  sb=$(sha256sum "$SRC" | cut -d' ' -f1)
  echo "CAND(已存) $sc"
  echo "CAND(重编) $sb"
  [ "$sc" = "$sb" ] || echo "  WARN 还原后重编与已存 CAND 件不同 sha ⇒ cjpm 产物不逐字节可复现，"
  [ "$sc" = "$sb" ] || echo "       下面对 REF 的对照仍成立，但引用 CAND 时请用本次重编件。"
fi

echo "== [4/4] 自检：REF 必须与 CAND 不同件（否则注入没落到产物上，坑 489）=="
if [ -f "$SC" ] && [ "$(sha256sum "$SC" | cut -d' ' -f1)" = "$sr" ]; then
  echo "REF85 FAIL：REF 与 CAND 逐字节相同 ⇒ 注入没进产物，A/B 会自欺"
  exit 1
fi
grep -q 'private let ref: AtomicReference<StrategyNode>' "$PROV" \
  || { echo "REF85 FAIL：树没还原成原子 holder"; exit 1; }
echo "REF85: OK"
echo "  REF =$REF"
echo "  点火：BASE=$REF CAND=$REF bash $G/gperf85.sh baseline      # 噪声带建在同一条可达路径上（坑 513）"
echo "        BASE=$REF CAND=${SC:-$OUT/miaomengcli.ruleset175} bash $G/gperf85.sh full 85ab1"
echo "        BASE=$REF CAND=${SC:-$OUT/miaomengcli.ruleset175} bash $G/gperf85.sh judge 85ab1"
echo "  （均以 zen 身份跑，见 gperf85.sh 开头纪律）"
