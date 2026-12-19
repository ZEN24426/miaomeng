#!/bin/bash
# NC-186 反向对照（批 183 / 面 realnest185 / 挂账 #155）：五臂各拔断 yaml.cj 里一段 OrderedMap 支持，
# 要求 185A 对应判据变红，且红集合**恰等于**期望（坑 489：注入不红就是没判；红多红少都算不符）。
#
# 为什么五臂一段都不能少（红集合互不覆盖，实跑为证）：
#   A 删 Marshal 顶层分支 → 只红 2 条顶层腿；B 删 appendMapValue 分支 → 只红嵌套 + 真链 13 条；
#   C 删 appendSeqEntry 分支 → 只红 seq_*/three 4 条；D 把 AnyMap 腿改成字典序 → 只红"插入序可观察"的 4 条；
#   E 让 scalarText 兜底不抛 → 只红 unsup_* 2 条。
#   ⇒ 只做 B（最容易想到的一段）会漏掉 A/C 两段真分支与 D 的"顺序"语义，也会把 E 的"别顺手吞下一切"漏掉。
#
# 与 nc183 的关键不同（别照抄回去）：
#  ① 本批**动了 src**（yaml.cj 有 +51/-1 的修复），所以还原自证不能用"对 HEAD 零差异"——
#     那会把合法的修复当成注入态残留。这里两条独立链：与被注入前备份逐字节 cmp，
#     外加 `git diff -- <该件>` 的**内容哈希**与开工时的钉值相等（git 侧走对象库，不经过我的 cp）。
#  ② 注入只动 yaml.cj 一件 ⇒ 但它是主工程源件，每次注入都要**先重建主工程再重建 verify**，
#     否则 verify 链的是旧 `.a`，读数是上一臂的（坑 469/536 的老坑）。
#  ③ 每臂跑 3 趟（坑 558）：单趟只能证明"这一次红了"，三趟同红集合才排除偶发。
#
# 纪律：坑 435 绝不与套跑/性能腿并发（开头等待）；坑 468/529 构建与跑面一律 zen、本件须 root 启动；
#      坑 540 自带互斥锁；坑 541 开工前验 zen 可写；坑 542 与仓内副本逐字节一致才准跑；
#      坑 499 前置不齐不许空跑记绿；坑 537 绿路径 pass 读数须恰等于 39；坑 536 零读数即 FATAL。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
K=/home/zen/MiaoMeng/miaomeng
Y=$K/src/common/yaml/yaml.cj
FACE=/home/zen/MiaoMeng/verify/src/t_realnest185.cj
MAIN=/home/zen/MiaoMeng/verify/src/main.cj
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
BAK=$O/src186.bak
PIN=$O/nc186.pinned
WANTN=${WANTN:-39}   # 185A 绿路径判据数：15 marshal + 2 rawconfig + 7 premiss + 12 provider + 3 chain

exec > >(tee "$O/nc186.log") 2>&1
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
run "true" >/dev/null 2>&1 || { echo "FATAL runuser -u zen 通道不通（坑 529）"; exit 1; }

LOCK=/tmp/nc186.lock
if ! mkdir "$LOCK" 2>/dev/null; then
  echo "FATAL 已有 NC186 实例在跑（$LOCK 存在）⇒ 不许并发；确认是中断残留后 rmdir $LOCK 再来（坑 540）"
  exit 1
fi
# trap 早于副作用（坑 609）：锁与备份一旦建立，任何一行崩掉都要能把锁还回去；
# cleanup 只看"备份在不在"决定要不要走还原，所以在 restore() 定义之前装也安全。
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
[ -f "$G/inj186.py" ] || { echo "FATAL 注入件不存在：$G/inj186.py"; exit 1; }
if [ -f "$K/tools/refactor-gate/gate/inj186.py" ]; then
  cmp -s "$G/inj186.py" "$K/tools/refactor-gate/gate/inj186.py" \
    || { echo "FATAL 台架 inj186.py 与仓内件不一致（坑 542）⇒ 先回灌再跑"; exit 1; }
  cmp -s "$G/nc186.sh" "$K/tools/refactor-gate/gate/nc186.sh" \
    || { echo "FATAL 台架 nc186.sh 与仓内件不一致（坑 542）"; exit 1; }
else
  echo "  注：仓内还没有 gate/inj186.py（本批尚未入库）⇒ 跳过 542 对拍，入库后由 close186 复查"
fi

miss=""
grep -q 'func tRealNest185' "$FACE" 2>/dev/null || miss="$miss t_realnest185.cj(面未入树)"
grep -q 'VERIFY_ONLY") == "185A"' "$MAIN" 2>/dev/null || miss="$miss main.cj(VERIFY_ONLY=185A 未登记)"
grep -q '^    tRealNest185()$' "$MAIN" 2>/dev/null || miss="$miss main.cj(全量面表未挂 tRealNest185)"
# 五臂锚点必须恰好在位：任何一段形状变了，注入会静默落空 ⇒ 臂"绿"就成了假绿
[ "$(grep -c 'if (IsAnyMap(v)) {' "$Y")" = 2 ] || miss="$miss yaml.cj 的 IsAnyMap(v) 分支≠2 处（A 顶层 + B appendMapValue）"
[ "$(grep -c 'if (IsAnyMap(e)) {' "$Y")" = 1 ] || miss="$miss yaml.cj 的 IsAnyMap(e) 分支≠1 处（C appendSeqEntry）"
[ "$(grep -c '    for ((k, v) in AnyMapPairs(m)) {' "$Y")" = 2 ] || miss="$miss yaml.cj 的 AnyMapPairs 迭代锚点≠2 处（D 两腿）"
[ "$(grep -c 'throw IllegalArgumentException("yaml marshal: unsupported type")' "$Y")" = 1 ] || miss="$miss yaml.cj 的 unsupported throw≠1 处（E 兜底臂）"
grep -q 'NC-186-' "$Y" && miss="$miss yaml.cj 里已有 NC-186 标记 ⇒ 上一臂没还原干净，先查工作树"
if [ -n "$miss" ]; then
  echo "NC186 ABORT：前置未就绪 ⇒$miss"
  echo "  未执行任何判据，不得记绿（坑 499）"
  exit 1
fi

build(){
  local n m v
  run "cd $K && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' > $O/nc186.build-core.log"
  n=$(grep -c 'cjpm build success' "$O/nc186.build-core.log")
  [ "$n" = 1 ] || { echo "BUILD-FAIL 主工程（success 标记数=$n，须恰为 1，坑 469；全文见 $O/nc186.build-core.log）"
                     grep -E '^error|ERROR|Killed|No space' "$O/nc186.build-core.log" | tail -4 | sed 's/^/    /'
                     return 1; }
  run "cd /home/zen/MiaoMeng/verify && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' > $O/nc186.build-verify.log"
  m=$(grep -c 'cjpm build success' "$O/nc186.build-verify.log")
  [ "$m" = 1 ] || { echo "BUILD-FAIL verify（success 标记数=$m，坑 469）"
                     grep -E '^error|ERROR|Killed|No space' "$O/nc186.build-verify.log" | tail -4 | sed 's/^/    /'
                     return 1; }
  v=$(sha256sum /home/zen/MiaoMeng/verify/target/release/bin/main | cut -c1-12)
  echo "  两工程构建 OK，面二进制 sha=${v}"
}

# face <轮次> —— 只跑一趟并回显读数；三趟一致性由 face3 判
face1(){
  local out bad got rc p
  out=$(run "cd /home/zen/MiaoMeng/verify && VERIFY_ONLY=185A timeout 300 ./target/release/bin/main" 2>&1)
  bad=$(echo "$out" | grep -c '^FAIL realnest185')
  got=$(echo "$out" | grep -oP '^FAIL \Krealnest185\.[a-z_]+\.[a-z0-9_]+$' | sort -u | paste -sd, -)
  echo "  $(echo "$out" | grep -E '^pass=' | tr -d '\n')  fail行=$bad 红集合=[${got}]"
  echo "$out" | grep -A2 '^FAIL realnest185' | head -10 | sed 's/^/    /'
  rc=$(echo "$out" | grep -q '^RESULT: PASS' && echo PASS || echo FAIL)
  LAST_RC=$rc; LAST_SET=$got; LAST_PASS=$(echo "$out" | sed -n 's/^pass=\([0-9]*\) fail=.*/\1/p' | tail -1)
  [ "${#out}" -gt 0 ] || { echo "  FATAL 读数为零字节（坑 536）"; return 1; }
}

# face3 <PASS|FAIL> <期望红集合>：三趟必须同态且等于期望，红集合三趟一致且恰等于点名集
# 一致性逐对比写（首版用 `sort -u | wc -l` 数唯一值，绿态三趟都是**空集合**时被 grep -v '^$' 全删 ⇒ 数出 0，
# 把"三趟全绿"读成"三趟不齐"——空串也是证据，不许被过滤器吃掉）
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
    [ -n "$s1" ] || { echo "  FATAL 报 FAIL 却没有一条 ^FAIL 判据行：不是判据红，是跑挂了"; return 1; }
    [ "$s1" = "$wantset" ] || { echo "  FATAL 红集合不符：期望 [$wantset]，实得 [$s1]"; return 1; }
    local n m2; n=$(echo "$wantset" | awk -F, '{print NF}'); m2=$(echo "$s1" | awk -F, '{print NF}')
    [ "$m2" = "$n" ] || { echo "  FATAL 红条数=$m2 ≠ 期望 $n"; return 1; }
  fi
  echo "  ⇒ 符合期望（$want 红集合=[$s1]，三趟一致）"
}

# 期望红集合 = 逐条读 39 判据实现推导出来的**断言**，不是首跑实记得到的集合（坑 611）。
# 推导依据（每条为什么在/不在，全仓只有这五段可拔）：
#   ①=Marshal 顶层腿  ②=appendMapValue 嵌套腿  ③=appendSeqEntry 内联腿  ④=marshalAnyMap(Inline) 的键序  ⑤=scalarText 兜底 throw
#   twin_scalar(:269) / twin_quote(:277) 断的是「顶层 OrderedMap 与顶层 HashMap 输出逐字相同」⇒ 敏感于 ①，不敏感于 ②③；
#     且两组的键都是按升序灌的（:254 明写），所以插入序==字典序 ⇒ 对 ④(D) **不**敏感；
#   quote_has(:283) 走 qOuter=HashMap{k: OrderedMap} ⇒ 敏感于 ②；键序 a b→true 已是升序 ⇒ 对 D 不敏感；
#   roundtrip(:310) 用 rootD（与 three 同一形状：HashMap→OrderedMap→ArrayList→OrderedMap）⇒ ② 与 ③ 都敏感；
#     D 只改键序不改结构合法性，往返后仍按 get("n") 取值 ⇒ 对 D 不敏感；
#   unsup_nested(:316) 的载荷是 HashMap{k: N185Opaque}，删掉 ② 之后照样落 scalarText 抛 ⇒ 对 B **不**敏感，只有 ⑤ 能让它红；
#   premis.*(:319-) 不调 Marshal、rawconfig.* 只解析 ⇒ 五臂全不敏感；
#   provider.file_*/flat_*/empty_* 的 payload 元素是纯标量或空 ⇒ 不经 ② ⇒ 只有 inline 三条随 B 红。
# D 行是纯推导值（首跑注入件建不起来，从未实测）⇒ 若本轮实测与它不符，先归因再改，不许把实跑值直接抄进来。
arm_set(){ case $1 in
  A) echo "realnest185.marshal.empty_top,realnest185.marshal.order,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar";;
  B) echo "realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.nested_empty,realnest185.marshal.nested_order,realnest185.marshal.quote_has,realnest185.marshal.roundtrip,realnest185.marshal.three,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux";;
  C) echo "realnest185.marshal.roundtrip,realnest185.marshal.seq_empty,realnest185.marshal.seq_inline,realnest185.marshal.seq_onekey,realnest185.marshal.three";;
  D) echo "realnest185.marshal.nested_order,realnest185.marshal.order,realnest185.marshal.seq_inline,realnest185.marshal.three";;
  E) echo "realnest185.marshal.unsup_nested,realnest185.marshal.unsup_top";;
esac; }
landed(){ grep -qF "// NC-186-$1" "$Y"; }
restore(){
  local bad=0 now
  [ -f "$BAK/yaml.cj" ] || { echo "  FATAL 备份件 $BAK/yaml.cj 缺失 ⇒ 无法自证还原"; return 1; }
  run "cp -p '$BAK/yaml.cj' '$Y'" || { echo "  FATAL 还原命令失败（身份或通道，坑 529）⇒ 树状态未知"; return 1; }
  cmp -s "$BAK/yaml.cj" "$Y" || { echo "  FATAL 还原后 $Y 与备份不同（坑 529）"; bad=1; }
  # 第二条独立链：本批 yaml.cj 相对 HEAD 有合法修复，所以核的是"差异内容哈希"而不是"零差异"
  now=$( cd "$K" && git diff -- src/common/yaml/yaml.cj | sha256sum | cut -c1-16 )
  [ -f "$PIN" ] || { echo "  FATAL 钉值文件 $PIN 缺失 ⇒ 独立链断了一半"; return 1; }
  [ "$now" = "$(cat "$PIN")" ] || { echo "  FATAL 还原后 git 侧差异哈希=$now ≠ 开工钉值=$(cat "$PIN") ⇒ 注入态没清干净（坑 529）"; bad=1; }
  [ "$bad" = 0 ] || return 1
  echo "  还原已自证（与备份逐字节一致，且 git 侧差异哈希=$now 与钉值相同）"
}

mkdir -p "$BAK" || { echo "FATAL 备份目录建不起来"; exit 1; }
cp -p "$Y" "$BAK/yaml.cj" || { echo "FATAL 备份失败"; exit 1; }
chown -R zen:zen "$BAK"
( cd "$K" && git diff -- src/common/yaml/yaml.cj ) | sha256sum | cut -c1-16 > "$PIN"
# 别把 awk 的 '{print $1}' 塞进 $(( ))：算术展开里单引号不保护 $，$1/$2 会被当位置参数 ⇒ set -u 直接崩（首跑实踩）
NUM=$( cd "$K" && git diff --numstat -- src/common/yaml/yaml.cj | head -1 )
echo "  钉值：yaml.cj 修复差异哈希=$(cat "$PIN")（差异 numstat=[$NUM]），备份件 $(wc -c <"$BAK/yaml.cj")B"
# 这里**不再**重装 cleanup/trap：:47 那版带"备份在不在"的判断（开工前崩溃就不该跑还原），
# 早装晚装都是同一份语义；重复定义会把判断丢掉，还会让"谁覆盖谁"要看行号才说得清。
rc_all=0

echo "== 1) 干净件（含修复）必须先绿：这是五臂读数的坐标系 =="
build || { echo "NC186 ABORT：干净构建失败"; exit 1; }
face3 PASS "" || { echo "NC186 ABORT：185A 基线不绿，先修面/树再谈 NC"; exit 1; }

for m in A B C D E; do
  case $m in
    A) t="删 Marshal 顶层的 IsAnyMap 分支 ⇒ 期望 4 条红（order/empty_top + twin_scalar/twin_quote：孪生对照的 OrderedMap 侧就在顶层）";;
    B) t="删 appendMapValue 的 IsAnyMap 分支 ⇒ 期望 11 条红（嵌套形状 5：nested_order/nested_empty/three/quote_has/roundtrip + provider.inline_* 3 + chain.* 3）";;
    C) t="只删 appendSeqEntry 的 IsAnyMap 分支 ⇒ 期望 5 条红（seq_onekey/seq_empty/seq_inline/three + roundtrip，rootD 里有 ArrayList→OrderedMap 一条腿）";;
    D) t="AnyMap 腿改走字典序（丢插入序）⇒ 期望 4 条红（order/nested_order/seq_inline/three）";;
    E) t="scalarText 末尾 throw 换成 to-string 兜底 ⇒ 期望 unsup_top/unsup_nested 红";;
  esac
  echo "== NC-$m) $t =="
  if ! run "python3 $G/inj186.py $m $Y"; then echo "  ⇒ 注入失败，本臂不作数"; rc_all=1; continue; fi
  if ! landed "$m"; then echo "  FATAL 注入标记丢失（假注入）"; rc_all=1; continue; fi
  if build; then
    face3 FAIL "$(arm_set $m)" || rc_all=1
  else
    echo "  ⇒ NC-$m 构建失败（注入件建不起来 ≠ 判据红，不许记为反证成功）"; rc_all=1
  fi
  restore || { echo "  FATAL NC-$m 之后还原失败，中止以免污染后续臂"; exit 1; }
done

echo "== Z) 全部还原后必须重新全绿（证明臂与臂之间没有残留）=="
build || { echo "NC186 FAIL：还原后构建失败"; exit 1; }
face3 PASS "" || rc_all=1
[ "$rc_all" = 0 ] && echo "NC186: OK 五臂红集合各自命中，基线与还原后均 pass=$WANTN/fail=0" \
                  || echo "NC186: FAIL 见上方不符项（红集合不符/注入落空/还原失败都算）"
exit "$rc_all"
