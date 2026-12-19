#!/bin/bash
# NC-187 反向对照（批 184 / 面 realnest185 / 挂账 #155 结转）：七臂各拔断 yaml.cj 里一段 OrderedMap 支持
# 或标量渲染形状，要求 185A（40 条）对应判据变红，且红集合**恰等于**期望（坑 489：注入不红就是没判；红多红少都算不符）。
#
# 与 NC-186（五臂）的两点不同——这就是本批存在的理由：
#  ① 面从 39 条补到 40 条，新增 `marshal.order_multi`（多键插入序）与 `marshal.leaf_types`（叶子类型 + 文本逐字）。
#     旧五臂的红集合是**按 39 条推的**，必须重推；尤其 D 臂（字典序）现在多两条靶，孪生臂的语义也要重核。
#  ② 新增两臂补旧账没覆盖的两维：
#     F 臂 = AnyMap 腿改走**逆插入序**（④ 的方向维）。**不是**原设计的"灌 HashMap 走桶序"——
#       微探针 stage/bucketprobe187 实测 Cangjie 1.0.6 HashMap 迭代序恒等于插入序（9/9，三趟独立进程逐字一致），
#       那臂输出与还原态同形，是恒等变异（坑 614），换法而不是降级判据。
#     G 臂 = scalarText 的 `Bool` 渲染成 yes/no（⑥ 的标量形状维），专钉 `marshal.leaf_types`。
#
# 七臂的期望红集合（下面 arm_set 里写死）全部是**逐条读 40 判据 + 五段实现推出来的断言**，不是预测（坑 611）：
#   ①=Marshal 顶层腿  ②=appendMapValue 嵌套腿  ③=appendSeqEntry 内联腿
#   ④=marshalAnyMap(Inline) 的键序  ⑤=scalarText 兜底 throw  ⑥=scalarText 的标量渲染
#   关键推导（每条为什么在/不在）：
#   A（删①）：顶层 OrderedMap 落 ⑤ 抛 ⇒ 哨兵文本 ⇒ 顶层形状 4 条（order/empty_top/twin_*）+ 新增两条顶层判据
#     （order_multi 顶层、leaf_types 顶层）全红 = 6；嵌套/seq 腿不经① ⇒ 不在。
#   B（删②）：嵌套 OrderedMap 值落 ⑤ 抛 ⇒ 嵌套形状 5 + provider.inline_* 3（payload 元素经 Marshal→再解析）
#     + chain.* 3 + leaf_types（其 sub 是嵌套 OrderedMap）= 12；order_multi 值全 Int64 不经② ⇒ 不在；
#     twin_* 的 OrderedMap 侧值都是标量 ⇒ 不在。
#   C（删③）：只有 seq 里的 OrderedMap 元素受影响 ⇒ seq_onekey/seq_empty/seq_inline + three + roundtrip = 5。
#   D（④→字典序）：插入序≠字典序且键数≥2 的才红 ⇒ order/nested_order/seq_inline/three + order_multi
#     （键集取自实测行 K smux_keys，七键明显偏离字典序）+ leaf_types（port/enabled/name/sub）= 6；
#     twin_scalar/twin_quote 的键是**按升序灌**的（面 :272-:292）⇒ 插入序==字典序 ⇒ 对 D 不敏感。
#   E（⑤不抛）：只红 unsup_top/unsup_nested = 2（证明没把不支持类型一起吞掉）。
#   F（④→逆序）：= D 的六条 + twin_scalar/twin_quote = 8。
#     ⇒ **F 与 D 的红集合差集恰是两条孪生对照**：孪生臂能测出"方向反了"，测不出"排成字典序"。
#       这句话就是本批留着 twin_* 的理由，别当成冗余判据删掉。
#   G（⑥ Bool→yes）：只红把 `true` 写进期望串的 marshal.three 与 marshal.leaf_types = 2。
#     为什么 provider.*/chain.* **不**红（这条是静态可证的，不是猜）：payload 重解析时 `smux.enabled`
#     走 structure decoder，`structure.cj:542-557` 的 decodeBoolValue 经 BoolWordOf 认 YAML 1.1 词
#     （y/yes/on/n/no/off）⇒ Enabled 仍是 true ⇒ 计数与是否抛都不变。
#     而 leaf_types 的类型腿用的是 **raw Unmarshal** 产物（不经 decoder），`resolveScalar`（yaml.cj:1175-1187）
#     只认 true/True/TRUE ⇒ "yes" 落 String ⇒ `as Bool` 为 None ⇒ 文本腿与类型腿同时红。
#   每臂期望都必须非空——空集合的臂等于没装刀片（坑 614），下面有静态断言拦着，开工前就 FAIL 而不是跑完才发现。
#
# 还原自证（照 nc186 的两条独立链，别改成"对 HEAD 零差异"）：本批 yaml.cj 相对 HEAD 带着批 183 的合法修复，
#   所以核的是「与注入前备份逐字节 cmp」+「git diff -- yaml.cj 的内容哈希 == 开工钉值」。
#
# 纪律：坑 435 绝不与套跑/性能腿并发（开头等待）；坑 468/529 构建与跑面一律 zen、本件须 root 启动；
#      坑 540 自带互斥锁；坑 541 开工前验 zen 可写；坑 542 与仓内副本逐字节一致才准跑；
#      坑 499 前置不齐不许空跑记绿；坑 537 绿路径 pass 读数须恰等于 40；坑 536 零读数即 FATAL；
#      坑 558 每臂三趟红集合一致；坑 469 `cjpm build success` 恰 1；坑 561/580 判定行自 tee 落盘。
set -u
# 排序口径在脚本顶部统一钉死（坑 617 / 票 13 R2 定案）：不在 :140 单点钉，
# 否则将来新增任何一次比较都会重犯"制串侧与核账侧 locale 不同"的错。
export LC_ALL=C
G=/home/zen/cjtmp/gate
O=$G/out
K=/home/zen/MiaoMeng/miaomeng
Y=$K/src/common/yaml/yaml.cj
FACE=/home/zen/MiaoMeng/verify/src/t_realnest185.cj
MAIN=/home/zen/MiaoMeng/verify/src/main.cj
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
BAK=$O/src187.bak
PIN=$O/nc187.pinned
WANTN=${WANTN:-40}   # 185A 绿路径判据数：17 marshal + 2 rawconfig + 7 premiss + 11 provider + 3 chain = 40

exec > >(tee "$O/nc187.log") 2>&1
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
run "true" >/dev/null 2>&1 || { echo "FATAL runuser -u zen 通道不通（坑 529）"; exit 1; }

# 内存门禁：本腿会与并行码道通道（每个约 600MB 常驻）叠加。上一轮全局 OOM 把 bash 本体杀掉，
# 症状是日志停在半臂且**零判定行**（rc=137）——比红更糟，因为它不留证据。
# 所以开工先要够，每臂开跑前再要一次；不够就主动 FATAL，让日志留下可读的判定行。
memavail(){ awk '/^MemAvailable:/{print int($2/1024)}' /proc/meminfo; }
[ "$(memavail)" -ge 4096 ] || { echo "FATAL MemAvailable=$(memavail)MB < 4096MB ⇒ 不开跑（会被 OOM 杀掉，坑 621）"; exit 1; }
echo "  开工内存余量 MemAvailable=$(memavail)MB"

LOCK=/tmp/nc187.lock
if ! mkdir "$LOCK" 2>/dev/null; then
  echo "FATAL 已有 NC187 实例在跑（$LOCK 存在）⇒ 不许并发；确认是中断残留后 rmdir $LOCK 再来（坑 540）"
  exit 1
fi
cleanup(){
  if [ -f "$BAK/yaml.cj" ]; then restore || echo "!! 还原自证失败 ⇒ 立刻人工核对 $Y"; fi
  rmdir "$LOCK" 2>/dev/null
}
trap cleanup EXIT
busy(){ pgrep -f "$1" | grep -vx "$$" | grep -q .; }
echo "== 0) 等套跑 / 其它 NC / 入树链 / 性能腿退出（坑 435）=="
nw=0
while busy 'run_gate\.sh g0$' || busy 'nc1[0-9][0-9]\.sh$' || busy 'step[0-9]+[a-z]*\.sh$' || busy 'chain1[0-9][0-9]perf\.sh$'; do
  sleep 15; nw=$((nw + 1))
  [ $((nw % 4)) -eq 0 ] && echo "  仍在等 $((nw * 15))s：占用者 pid=$(pgrep -f 'run_gate\.sh g0$|nc1[0-9][0-9]\.sh$|step[0-9]+[a-z]*\.sh$|chain1[0-9][0-9]perf\.sh$' | grep -vx "$$" | tr '\n' ' ')"
done
echo "  前序已退出 $(date +%T)（等了 $((nw * 15))s）"

for f in "$Y" "$FACE" "$MAIN"; do
  run "test -w $f" || { echo "FATAL $f 在 zen 侧不可写（属主被翻，坑 541）⇒ 先 chown zen:zen 再来"; exit 1; }
done
[ -f "$G/inj187.py" ] || { echo "FATAL 注入件不存在：$G/inj187.py"; exit 1; }
if [ -f "$K/tools/refactor-gate/gate/inj187.py" ]; then
  cmp -s "$G/inj187.py" "$K/tools/refactor-gate/gate/inj187.py" \
    || { echo "FATAL 台架 inj187.py 与仓内件不一致（坑 542）⇒ 先回灌再跑"; exit 1; }
  cmp -s "$G/nc187.sh" "$K/tools/refactor-gate/gate/nc187.sh" \
    || { echo "FATAL 台架 nc187.sh 与仓内件不一致（坑 542）"; exit 1; }
else
  echo "  注：仓内还没有 gate/inj187.py（本批尚未入库）⇒ 跳过 542 对拍，入库后由 close187 复查"
fi

miss=""
grep -q 'func tRealNest185' "$FACE" 2>/dev/null || miss="$miss t_realnest185.cj(面未入树)"
grep -q 'VERIFY_ONLY") == "185A"' "$MAIN" 2>/dev/null || miss="$miss main.cj(VERIFY_ONLY=185A 未登记)"
grep -q '^    tRealNest185()$' "$MAIN" 2>/dev/null || miss="$miss main.cj(全量面表未挂 tRealNest185)"
nf=$(grep -c 'check("realnest185\.' "$FACE")
[ "$nf" = "$WANTN" ] || miss="$miss 面判据条数=$nf ≠ WANTN=$WANTN（改了面没同步尺，或改了 fetchAdd 没同步条数）"
# 两处早退补偿数必须与"该点之后的判据数"一致，否则红态会算出对不上的总数（坑 537）
grep -q 'Stats.fail.fetchAdd(22)' "$FACE" || miss="$miss 面缺 fetchAdd(22)（rawconfig 早退补偿）"
grep -q 'Stats.fail.fetchAdd(21)' "$FACE" || miss="$miss 面缺 fetchAdd(21)（premis 早退补偿）"
# 七臂锚点必须恰好在位：任何一段形状变了，注入会静默落空 ⇒ 臂"绿"就成了假绿
[ "$(grep -c 'if (IsAnyMap(v)) {' "$Y")" = 2 ] || miss="$miss yaml.cj 的 IsAnyMap(v) 分支≠2 处（A 顶层 + B appendMapValue）"
[ "$(grep -c 'if (IsAnyMap(e)) {' "$Y")" = 1 ] || miss="$miss yaml.cj 的 IsAnyMap(e) 分支≠1 处（C appendSeqEntry）"
[ "$(grep -c '    for ((k, v) in AnyMapPairs(m)) {' "$Y")" = 2 ] || miss="$miss yaml.cj 的 AnyMapPairs 迭代锚点≠2 处（D/F 两腿）"
[ "$(grep -c 'throw IllegalArgumentException("yaml marshal: unsupported type")' "$Y")" = 1 ] || miss="$miss yaml.cj 的 unsupported throw≠1 处（E 兜底臂）"
[ "$(grep -c '^            return "true"$' "$Y")" = 1 ] || miss="$miss yaml.cj 的 Bool true 渲染锚点≠1 处（G 臂）"
[ "$(grep -c '^        return "false"$' "$Y")" = 1 ] || miss="$miss yaml.cj 的 Bool false 渲染锚点≠1 处（G 臂）"
grep -q 'NC-187-' "$Y" && miss="$miss yaml.cj 里已有 NC-187 标记 ⇒ 上一臂没还原干净，先查工作树"
if [ -n "$miss" ]; then
  echo "NC187 ABORT：前置未就绪 ⇒$miss"
  echo "  未执行任何判据，不得记绿（坑 499）"
  exit 1
fi

build(){
  local n m v
  run "cd $K && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' > $O/nc187.build-core.log"
  n=$(grep -c 'cjpm build success' "$O/nc187.build-core.log")
  [ "$n" = 1 ] || { echo "BUILD-FAIL 主工程（success 标记数=$n，须恰为 1，坑 469；全文见 $O/nc187.build-core.log）"
                     grep -E '^error|ERROR|Killed|No space' "$O/nc187.build-core.log" | tail -4 | sed 's/^/    /'
                     return 1; }
  run "cd /home/zen/MiaoMeng/verify && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' > $O/nc187.build-verify.log"
  m=$(grep -c 'cjpm build success' "$O/nc187.build-verify.log")
  [ "$m" = 1 ] || { echo "BUILD-FAIL verify（success 标记数=$m，坑 469）"
                     grep -E '^error|ERROR|Killed|No space' "$O/nc187.build-verify.log" | tail -4 | sed 's/^/    /'
                     return 1; }
  v=$(sha256sum /home/zen/MiaoMeng/verify/target/release/bin/main | cut -c1-12)
  echo "  两工程构建 OK，面二进制 sha=${v}"
}

face1(){
  local out bad got rc
  out=$(run "cd /home/zen/MiaoMeng/verify && VERIFY_ONLY=185A timeout 300 ./target/release/bin/main" 2>&1)
  [ "${#out}" -gt 0 ] || { echo "  FATAL 读数为零字节（坑 536）"; return 1; }
  bad=$(echo "$out" | grep -c '^FAIL realnest185')
  got=$(echo "$out" | grep -oP '^FAIL \Krealnest185\.[a-z_]+\.[a-z0-9_]+$' | sort -u | paste -sd, -)
  echo "  $(echo "$out" | grep -E '^pass=' | tr -d '\n')  fail行=$bad 红集合=[${got}]"
  echo "$out" | grep -A2 '^FAIL realnest185' | head -12 | sed 's/^/    /'
  rc=$(echo "$out" | grep -q '^RESULT: PASS' && echo PASS || echo FAIL)
  LAST_RC=$rc; LAST_SET=$got; LAST_PASS=$(echo "$out" | sed -n 's/^pass=\([0-9]*\) fail=.*/\1/p' | tail -1)
}

# face3 <PASS|FAIL> <期望红集合>：三趟同态、红集合三趟一致（坑 558）且逐字等于期望
face3(){
  local want=$1 wantset=$2 i st1= st2= st3= s1= s2= s3=
  for i in 1 2 3; do
    echo "  第 $i 趟:"
    face1 || return 1
    [ "$i" = 1 ] && { st1=$LAST_RC; s1=$LAST_SET; }
    [ "$i" = 2 ] && { st2=$LAST_RC; s2=$LAST_SET; }
    [ "$i" = 3 ] && { st3=$LAST_RC; s3=$LAST_SET; }
  done
  echo "  三趟态:$st1 $st2 $st3  红集合:1=[$s1] 2=[$s2] 3=[$s3]"
  [ "$st1" = "$want" ] && [ "$st2" = "$want" ] && [ "$st3" = "$want" ] \
    || { echo "  ⇒ 三趟态不齐（期望 $want $want $want）"; return 1; }
  [ "$s1" = "$s2" ] && [ "$s2" = "$s3" ] \
    || { echo "  ⇒ 三趟红集合不一致（坑 558）：1=[$s1] 2=[$s2] 3=[$s3]"; return 1; }
  LAST_SET=$s1
  if [ "$want" = "PASS" ]; then
    [ "${LAST_PASS:-0}" = "$WANTN" ] || { echo "  FATAL pass 读数=$LAST_PASS ≠ 绿路径判据数=$WANTN ⇒ 有腿没跑到（坑 537）"; return 1; }
    [ -z "$s1" ] || { echo "  FATAL 绿态却有红集合 [$s1]"; return 1; }
  else
    [ -n "$s1" ] || { echo "  FATAL 注入后一条判据都没红 ⇒ 恒等臂（坑 614）：本臂没改变任何可观察输出，须换注入法而不是记绿"; return 1; }
    [ "$s1" = "$wantset" ] || { echo "  FATAL 红集合不符：期望 [$wantset]，实得 [$s1]"; return 1; }
    local n m2; n=$(echo "$wantset" | awk -F, '{print NF}'); m2=$(echo "$s1" | awk -F, '{print NF}')
    [ "$m2" = "$n" ] || { echo "  FATAL 红条数=$m2 ≠ 期望 $n"; return 1; }
  fi
  echo "  ⇒ 符合期望（$want 红集合=[$s1]，三趟一致）"
}

arm_set(){ case $1 in
  A) echo "realnest185.marshal.empty_top,realnest185.marshal.leaf_types,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar";;
  B) echo "realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.leaf_types,realnest185.marshal.nested_empty,realnest185.marshal.nested_order,realnest185.marshal.quote_has,realnest185.marshal.roundtrip,realnest185.marshal.three,realnest185.provider.file_count,realnest185.provider.file_noerr,realnest185.provider.file_smux,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux";;
  C) echo "realnest185.marshal.roundtrip,realnest185.marshal.seq_empty,realnest185.marshal.seq_inline,realnest185.marshal.seq_onekey,realnest185.marshal.three";;
  D) echo "realnest185.marshal.leaf_types,realnest185.marshal.nested_order,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.seq_inline,realnest185.marshal.three";;
  E) echo "realnest185.marshal.unsup_nested,realnest185.marshal.unsup_top";;
  F) echo "realnest185.marshal.leaf_types,realnest185.marshal.nested_order,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.seq_inline,realnest185.marshal.three,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar";;
  G) echo "realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.leaf_types,realnest185.marshal.three,realnest185.provider.file_count,realnest185.provider.file_noerr,realnest185.provider.file_smux,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux";;
esac; }
landed(){ grep -qF "// NC-187-$1" "$Y"; }
restore(){
  local bad=0 now
  [ -f "$BAK/yaml.cj" ] || { echo "  FATAL 备份件 $BAK/yaml.cj 缺失 ⇒ 无法自证还原"; return 1; }
  run "cp -p '$BAK/yaml.cj' '$Y'" || { echo "  FATAL 还原命令失败（身份或通道，坑 529）⇒ 树状态未知"; return 1; }
  cmp -s "$BAK/yaml.cj" "$Y" || { echo "  FATAL 还原后 $Y 与备份不同（坑 529）"; bad=1; }
  now=$( cd "$K" && git diff -- src/common/yaml/yaml.cj | sha256sum | cut -c1-16 )
  [ -f "$PIN" ] || { echo "  FATAL 钉值文件 $PIN 缺失 ⇒ 独立链断了一半"; return 1; }
  [ "$now" = "$(cat "$PIN")" ] || { echo "  FATAL 还原后 git 侧差异哈希=$now ≠ 开工钉值=$(cat "$PIN") ⇒ 注入态没清干净（坑 529）"; bad=1; }
  [ "$bad" = 0 ] || return 1
  echo "  还原已自证（与备份逐字节一致，且 git 侧差异哈希=$now 与钉值相同）"
}

# 坑 614 的开工前静态闸：期望红集合为空的臂，跑起来也只会给出手感不给痕迹 ⇒ 直接拒跑
for m in A B C D E F G; do
  [ -n "$(arm_set $m)" ] || { echo "FATAL $m 臂期望红集合为空 ⇒ 恒等臂预判（坑 614），本腿拒跑"; exit 1; }
done

mkdir -p "$BAK" || { echo "FATAL 备份目录建不起来"; exit 1; }
cp -p "$Y" "$BAK/yaml.cj" || { echo "FATAL 备份失败"; exit 1; }
chown -R zen:zen "$BAK"
( cd "$K" && git diff -- src/common/yaml/yaml.cj ) | sha256sum | cut -c1-16 > "$PIN"
NUM=$( cd "$K" && git diff --numstat -- src/common/yaml/yaml.cj | head -1 )
echo "  钉值：yaml.cj 修复差异哈希=$(cat "$PIN")（差异 numstat=[$NUM]），备份件 $(wc -c <"$BAK/yaml.cj")B，面判据 $nf 条"
rc_all=0

echo "== 1) 干净件（含修复 + 批 184 补牙）必须先绿：这是七臂读数的坐标系 =="
build || { echo "NC187 ABORT：干净构建失败"; exit 1; }
face3 PASS "" || { echo "NC187 ABORT：185A 基线不绿，先修面/树再谈 NC"; exit 1; }

for m in A B C D E F G; do
  case $m in
    A) t="删 Marshal 顶层的 IsAnyMap 分支 ⇒ 期望 6 条红（旧 4 条 + 批 184 新增的 order_multi/leaf_types 都在顶层）";;
    B) t="删 appendMapValue 的 IsAnyMap 分支 ⇒ 期望 15 条红（嵌套形状 5 + provider.inline_* 3 + provider.file_* 3 + chain.* 3 + leaf_types）。批 184 补牙给面件 yaml.cj:129-131 加了 smux 块，file 腿从此也吃嵌套 map ⇒ 旧期望 12 失效（坑 615：改了判据输入就要全臂重推，不是只加新条）";;
    C) t="只删 appendSeqEntry 的 IsAnyMap 分支 ⇒ 期望 5 条红（seq_* 3 + three + roundtrip）";;
    D) t="AnyMap 腿改走字典序（丢插入序）⇒ 期望 6 条红（旧 4 条 + order_multi + leaf_types；twin_* 键升序故不红）";;
    E) t="scalarText 末尾 throw 换成占位文本 ⇒ 期望 unsup_top/unsup_nested 红";;
    F) t="AnyMap 腿改走**逆插入序**（方向维，替代已证伪的 HashMap 桶序臂）⇒ 期望 8 条红（D 的 6 条 + twin_scalar/twin_quote）";;
    G) t="scalarText 的 Bool 渲染成 yes/no ⇒ 期望 11 条红（marshal.three/leaf_types + provider.file_* 3 + provider.inline_* 3 + chain.* 3）。原推『provider/chain 不红，因 decodeBoolValue 认 YAML 1.1 词』已证伪（坑 616）：那条词表分支被 structure.cj:552 的 option.GoYamlMode 门控，而子解码点（adapter/parser.cj:78 等）都是默认 false ⇒ 回解 yes 到 Bool 目标即抛。门控一改就得重推本臂";;
  esac
  echo "== NC-$m) $t =="
  if [ "$(memavail)" -lt 3072 ]; then
    echo "NC187: FAIL 跑到 $m 臂前 MemAvailable=$(memavail)MB < 3072MB ⇒ 主动中止（继续会被 OOM 杀掉、日志停在半臂且零判定行，坑 621；trap 会自还原）"
    exit 1
  fi
  if ! run "python3 $G/inj187.py $m $Y"; then echo "  ⇒ 注入失败，本臂不作数"; rc_all=1; continue; fi
  if ! landed "$m"; then echo "  FATAL 注入标记丢失（假注入）"; rc_all=1; continue; fi
  if build; then
    face3 FAIL "$(arm_set $m)" || rc_all=1
  else
    echo "  ⇒ NC-$m 构建失败（注入件建不起来 ≠ 判据红，不许记为反证成功）"; rc_all=1
  fi
  restore || { echo "  FATAL NC-$m 之后还原失败，中止以免污染后续臂"; exit 1; }
done

echo "== Z) 全部还原后必须重新全绿（证明臂与臂之间没有残留）=="
build || { echo "NC187 FAIL：还原后构建失败"; exit 1; }
face3 PASS "" || rc_all=1
[ "$rc_all" = 0 ] && echo "NC187: OK 七臂红集合各自命中，基线与还原后均 pass=$WANTN/fail=0" \
                  || echo "NC187: FAIL 见上方不符项（红集合不符/注入落空/恒等臂/还原失败都算）"
exit "$rc_all"
