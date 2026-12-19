#!/bin/bash
# 批 184 入树链：#155 结转 —— 185A 面补牙到 40 条（`marshal.order_multi` + `marshal.leaf_types`
# + `provider.file_smux` 期望 0→1 + 删结构恒真的 `provider.flat_smux`）+ NC-187 七臂反向对照。
#
# **形状是批 182 的"零改动 src"，不是批 183 的"动 src"**——尺子别抄错（坑 588 明写）：
#   本批产品树**一件未动**（yaml.cj 的 OrderedMap 修复已在 7fc45b8 入树），改动全在 verify 面与台架件。
#   ⇒ 主证 ① 用「src 对 HEAD 零差异」，而不是 186 的「改动集恰等于 yaml.cj + 双尺」。
#   抄错的后果是假绿：拿"仅一件改动"的尺子跑零改动批，`git diff --numstat` 空 ⇒ `${NUM%%/*}` 空串 ⇒ 判据永不成立或直接跳过。
#
# 主证六条：
#   ① src 对 HEAD 改动集为空；注入痕 NC-186-/NC-187- 各命中 0。
#   ② 批 183 的修复仍**在位**（正向锚点，不是"没被注入"的反证）：IsAnyMap(v)=2、IsAnyMap(e)=1、
#      AnyMapPairs 迭代=2、marshalAnyMap/…Inline 各 1、unsupported throw=1、AnyMapLen=4、import 含 AnyMapLen=1。
#   ③ 面锚点：185A 判据恰 40 条，且**分组尺 17/2/7/11/3** 逐组相等（marshal/rawconfig/premis/provider/chain）；
#      两处早退补偿 fetchAdd(22)/fetchAdd(21) 在位；两条新判据各恰 1 条；`provider.flat_smux` 已删净。
#   ④ 冒烟 ×3 恰 pass=40 fail=0（坑 537）且三趟红集合逐字相同（坑 558）。
#   ⑤ **动了 verify 面 ⇒ verify 必须重建**；主工程也重建一次，确保链的是修复态 `.a` 而不是上一批残留（坑 469/536）。
#   ⑥ 全量三轮 pass=15598 fail=0。基数 15597 的出处是批 183 实测（out/g0.log 三轮），不是记忆值；
#      +1 = 净增（新增 order_multi + leaf_types 两条，删 flat_smux 一条）。
#
# 纪律：坑 435/563 开头等 NC/套跑/满载腿，busy() 按进程组排自己人（坑 586）；坑 468/529 root 启动、构建与跑测一律 zen 经 runuser；
#      坑 469 只认 `cjpm build success` 恰 1；坑 499 前置不齐不许空跑记绿（NC187 必须先 OK）；坑 528 归档不覆盖；
#      坑 536 零字节读数 FATAL；坑 537 冒烟 pass 恰等判据数；坑 541 重采件验 zen 可写；坑 542 台架与仓内件逐字节一致；
#      坑 562 主证是"牙真在判据里"而不是改了条数；坑 587 期望值只引已固化原件；坑 561/580 判定行本腿自己 tee 落盘。
set -u
# 排序/比较口径与 nc187/close187 统一（坑 617）：三件都在顶部一次性钉死，不留单点。
export LC_ALL=C
G=/home/zen/cjtmp/gate
O=$G/out
REPO=/home/zen/MiaoMeng/miaomeng
K=$REPO/src
S=/home/zen/MiaoMeng/verify/src
REC=$REPO/tools/refactor-gate/records
FACE=$S/t_realnest185.cj
MAIN=$S/main.cj
Y=$K/common/yaml/yaml.cj
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
WANT185=${WANT185:-40}             # 17 marshal + 2 rawconfig + 7 premiss + 11 provider + 3 chain
FULL_BASE=${FULL_BASE:-15597}      # 批 183 实测（out/g0.log 三轮）
PLUS=${PLUS:-1}                    # 本批净 +1（+2 新判据，−1 删 flat_smux）
WANT_FULL=${WANT_FULL:-$((FULL_BASE + PLUS))}
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

RID="r$(date +%Y%m%d%H%M%S)-$$"
echo "$RID" > "$O/step187.rid"
DONE=0
trap 'rc=$?; [ "$DONE" = 1 ] || echo "STEP187: NEEDS-LOOK rid=$RID (异常退出 rc=$rc @$(date +%T)，判定行由 trap 兜底，坑 561/580)"' EXIT
exec > >(tee "$O/step187.log") 2>&1
[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
run "true" >/dev/null 2>&1 || { echo "FATAL runuser -u zen 通道不通（坑 529）"; exit 1; }
exec 9>/tmp/step187.lock
flock -n 9 || { echo "FATAL 已有另一条 step187 持锁 ⇒ 坑 435 不许并发"; exit 1; }
# 计数口径自洽（票 12 F8）：四个数都能被环境变量单独覆盖 ⇒ 只覆盖 WANT_FULL 时，判定行仍会印
# "=$FULL_BASE + $PLUS" 这个**不成立的等式**，头注的"基数出处"随之失真。放在 tee 之后才落得到日志（坑 561）。
[ "$WANT_FULL" = "$((FULL_BASE + PLUS))" ] \
  || { echo "FATAL WANT_FULL=$WANT_FULL ≠ FULL_BASE($FULL_BASE)+PLUS($PLUS) ⇒ 别只覆盖结果数；要改口径就同时改基线与净增"; exit 1; }

MYPG=$(ps -o pgid= -p $$ | tr -d ' ')
busy(){ local p g; for p in $(pgrep -f "$1"); do g=$(ps -o pgid= -p "$p" 2>/dev/null | tr -d ' '); [ -z "$g" ] && continue; [ "$g" = "$MYPG" ] && continue; return 0; done; return 1; }
echo "== 0) 等 NC / 套跑 / 满载取证腿退出（坑 435/563）=="
nw=0
while busy 'run_gate\.sh g0$' || busy 'nc[a-z]*[0-9]+\.sh$' || busy 'step[0-9]+[a-z]*\.sh$' \
   || busy 'chain1[0-9][0-9]perf\.sh$' || busy 'load1[0-9a-z]*\.sh$' || busy 'quiet1[0-9]+\.sh$'; do
  sleep 15; nw=$((nw + 1))
  [ $((nw % 4)) -eq 0 ] && echo "  仍在等 $((nw * 15))s：占用者 $(pgrep -af 'run_gate\.sh g0$|nc[a-z]*[0-9]+\.sh$|step[0-9]+.*\.sh$|load1.*\.sh$|quiet1.*\.sh$' | grep -v "$MYPG" | head -3 | tr '\n' ' ')"
done
echo "  前序已退出 $(date +%T)（等了 $((nw * 15))s）"

miss=""
for f in "$Y" "$FACE" "$MAIN"; do [ -f "$f" ] || miss="$miss 件不存在 $f"; done
# ---- ① 零改动自证（本批形状，别抄 186 的双尺）----
cd "$REPO" || exit 1
# ①的失效前提：git 本身报错时 `changed` 也是空 ⇒ "零改动"会被假绿。先把 HEAD 钉住。
git rev-parse --verify HEAD >/dev/null 2>&1 \
  || { echo "FATAL $REPO 里 git 读不到 HEAD ⇒ 零改动尺是空转的，不许继续"; exit 1; }
changed=$(git diff --name-only HEAD -- src | tr '\n' ' ')
[ -z "$changed" ] || miss="$miss 本批产品树须零改动，实得 [$changed]（要动 src 就该另立工单，不是 184）"
echo "  src 对 HEAD 改动集=[$changed]（须空）"
nMark186=$(grep -c 'NC-186-' "$Y" 2>/dev/null)
nMark187=$(grep -c 'NC-187-' "$Y" 2>/dev/null)
echo "  注入痕：NC-186-=$nMark186 NC-187-=$nMark187（两者须 0）"
[ "$nMark186" = 0 ] && [ "$nMark187" = 0 ] || miss="$miss yaml.cj 有注入痕残留 ⇒ 上一臂没还原干净"
# ---- ② 修复在位 ----
nAv=$(grep -cF 'IsAnyMap(v)' "$Y" 2>/dev/null)
nAe=$(grep -cF 'IsAnyMap(e)' "$Y" 2>/dev/null)
nPairs=$(grep -cF '    for ((k, v) in AnyMapPairs(m)) {' "$Y" 2>/dev/null)
nM1=$(grep -cF 'private func marshalAnyMap(m: Any' "$Y" 2>/dev/null)
nM2=$(grep -cF 'private func marshalAnyMapInline(m: Any' "$Y" 2>/dev/null)
nThrow=$(grep -cF 'throw IllegalArgumentException("yaml marshal: unsupported type")' "$Y" 2>/dev/null)
nLen=$(grep -c 'AnyMapLen' "$Y" 2>/dev/null)
nImp=$(grep -cE '^import .*AnyMapLen' "$Y" 2>/dev/null)
echo "  yaml.cj 锚点：IsAnyMap(v)=$nAv(须2) IsAnyMap(e)=$nAe(须1) AnyMapPairs 迭代=$nPairs(须2) marshalAnyMap=$nM1(须1) …Inline=$nM2(须1) throw=$nThrow(须1) AnyMapLen=$nLen(须4) import含AnyMapLen=$nImp(须1)"
[ "$nAv" = 2 ] && [ "$nAe" = 1 ] && [ "$nPairs" = 2 ] && [ "$nM1" = 1 ] && [ "$nM2" = 1 ] \
  && [ "$nThrow" = 1 ] && [ "$nLen" = 4 ] && [ "$nImp" = 1 ] \
  || miss="$miss yaml.cj 修复锚点与 REALNEST-185.md §二 口径不符（修复被回退？）"
# ---- ③ 面锚点 + 分组尺 + 补牙点名 ----
nChk=$(grep -c 'check("realnest185\.' "$FACE" 2>/dev/null)
echo "  185A 判据数=$nChk(须$WANT185)"
[ "$nChk" = "$WANT185" ] || miss="$miss 面判据数=$nChk ≠ $WANT185"
for grp in "marshal:17" "rawconfig:2" "premis:7" "provider:11" "chain:3"; do
  g=${grp%%:*}; want=${grp##*:}; got=$(grep -c "check(\"realnest185\.$g\." "$FACE")
  echo "    组 $g = $got（须 $want）"
  [ "$got" = "$want" ] || miss="$miss 组 $g 条数 $got ≠ $want（总数对上了但分组漂 ⇒ 有一条被改组或漏登记）"
done
grep -q 'VERIFY_ONLY") == "185A"' "$MAIN" 2>/dev/null || miss="$miss main.cj 未登记 VERIFY_ONLY=185A"
grep -q '^    tRealNest185()$' "$MAIN" 2>/dev/null || miss="$miss main.cj 全量面表未挂 tRealNest185"
grep -q 'func tRealNest185' "$FACE" 2>/dev/null || miss="$miss 面入口函数不在"
# 新判据必须各恰 1，flat_smux 必须删净（坑 562：主证是牙在，不是条数对）
[ "$(grep -c 'check("realnest185\.marshal\.order_multi"' "$FACE")" = 1 ] || miss="$miss marshal.order_multi 不在位/多于 1"
[ "$(grep -c 'check("realnest185\.marshal\.leaf_types"' "$FACE")" = 1 ] || miss="$miss marshal.leaf_types 不在位/多于 1"
# 计数一律钉在调用点字面量上，不按裸名 grep（坑 622）：面里那条"批 184 删 provider.flat_smux"的说明注释
# 合法地提到被删的判据名，裸名 grep 会把注释算成残留 ⇒ 假红中断（本条就是这么误停的第一次）。
[ "$(grep -c 'check("realnest185\.provider\.flat_smux"' "$FACE")" = 0 ] || miss="$miss provider.flat_smux 没删净（结构恒真判据不该留在面上）"
[ "$(grep -c 'check("realnest185\.provider\.file_smux", smuxF, 1)' "$FACE")" = 1 ] || miss="$miss provider.file_smux 期望不是 1（补牙没落上）"
[ "$(grep -c 'Stats.fail.fetchAdd(22)' "$FACE")" = 1 ] && [ "$(grep -c 'Stats.fail.fetchAdd(21)' "$FACE")" = 1 ] \
  || miss="$miss 早退补偿数不是 22/21（判据条数变了却没同步，pass+fail 会对不上总数，坑 537）"
# 输入里真有嵌套 smux 块（file 腿的牙前提），否则 file_smux=1 是空口
# 钉在输入串字面量（smux 后紧跟转义换行）上，不钉裸名：裸名会被顶部说明注释满足 ⇒ 假绿前提（坑 622）
[ "$(grep -c 'smux:\\n' "$FACE")" -ge 2 ] || miss="$miss 面里没有两处 smux 输入块 ⇒ file_smux 期望 1 无前提"
# ---- ④ 前置：NC187 七臂必须已闭合（坑 499）----
grep -q '^NC187: OK' "$O/nc187.log" 2>/dev/null \
  || miss="$miss nc187.log 无 NC187: OK ⇒ 七臂反向对照没闭合，本腿不算（坑 499）"
[ -s "$O/nc187.log" ] || miss="$miss 缺 NC187 原始输出（坑 536）"
[ -s "$O/bucketprobe.a.log" ] || miss="$miss 缺 HashMap 迭代序探针读数 order_multi 的键集出处（坑 536/587）"
# ---- 对照件 + 可写 ----
git -C "$REPO" show HEAD:tools/refactor-gate/records/facts.full.json > "$O/facts.183base.json" 2>/dev/null \
  || miss="$miss 取不到 HEAD 的 facts.full.json ⇒ 图不退化的对照断了"
[ -s "$O/facts.183base.json" ] || miss="$miss facts.183base.json 零字节（坑 536）"
for f in "$REC/facts.full.json" "$REC/mas_cut.json" "$REC/bound.json"; do
  run "test -w $f" || miss="$miss $f zen 侧不可写（坑 541）"
done
run "test -w $FACE" || miss="$miss $FACE zen 侧不可写（坑 541 复发）"
run "test -w $Y" || miss="$miss $Y zen 侧不可写（坑 541 复发）"
if [ -f "$G/nc187.sh" ]; then
  cmp -s "$G/nc187.sh" "$REPO/tools/refactor-gate/gate/nc187.sh" \
    || miss="$miss 台架 nc187.sh 与仓内件不一致（坑 542）"
  cmp -s "$G/inj187.py" "$REPO/tools/refactor-gate/gate/inj187.py" \
    || miss="$miss 台架 inj187.py 与仓内件不一致（坑 542）"
fi
if [ -n "$miss" ]; then
  echo "STEP187 ABORT：前置未就绪 ⇒$miss"
  echo "  未执行任何判据，不得记绿（坑 499）"
  exit 1
fi
echo "  前置点名通过（零改动 + 修复在位 + 面 40 条且分组 17/2/7/11/3 + 补牙到位 + NC187 已 OK）"

build(){ local n; n=$(run "cd $1 && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' > $O/$2; grep -c 'cjpm build success' $O/$2")
  [ "$n" = 1 ] || { echo "BUILD-FAIL（success 标记数=$n，须恰为 1，坑 469；全文 $O/$2）"
                    grep -E 'error|ERROR|Killed|No space' "$O/$2" | tail -6 | sed 's/^/    /'; return 1; }
  echo "  构建 OK（$1）"; }

smoke(){   # smoke <面号> <期望条数> <红集落盘件>
  local tag=$1 want=$2 redout=$3 out p f
  out=$(run "cd /home/zen/MiaoMeng/verify && VERIFY_ONLY=$tag timeout 900 ./target/release/bin/main" 2>&1)
  [ -n "$out" ] || { echo "  ⇒ $tag 零字节输出（坑 536）"; return 1; }
  p=$(echo "$out" | grep -oP '^pass=\K[0-9]+' | tail -1); f=$(echo "$out" | grep -oP 'fail=\K[0-9]+' | tail -1)
  echo "$out" | grep '^FAIL' | sort > "$redout"
  echo "  ${tag} pass=$p fail=$f 合计=$(( ${p:-0} + ${f:-0} ))（须 $want）红集=$(wc -l < "$redout")条"
  echo "$out" | grep '^FAIL' | head -12 | sed 's/^/    /'
  [ "$p" = "$want" ] && [ "$f" = 0 ] && [ $(( ${p:-0} + ${f:-0} )) = "$want" ] && echo "$out" | grep -q '^RESULT: PASS' \
    && { echo "  ⇒ 冒烟符合期望（$want 条，判据数没漂，且 pass+fail 自洽）"; return 0; }
  echo "  ⇒ 不符（期望 pass=$want fail=0 且 pass+fail=$want 且 RESULT: PASS，坑 537）"; return 1; }

echo "== 1) 重建主工程 + verify（面动了必须重建 verify；主工程保证链的是修复态 .a）=="
build "$REPO" step187-build-core.log || { echo "STEP187 ABORT 主工程构建不过"; exit 1; }
build /home/zen/MiaoMeng/verify step187-build-verify.log || { echo "STEP187 ABORT verify 构建不过"; exit 1; }

echo "== 2) 185A 冒烟 ×3（pass=$WANT185）=="
for k in 1 2 3; do
  echo "  — 第 $k 趟"
  smoke 185A "$WANT185" "$O/step187.smoke.red.$k" || { echo "STEP187 ABORT 185A 第 $k 趟不达期望"; exit 1; }
done
cmp -s "$O/step187.smoke.red.1" "$O/step187.smoke.red.2" && cmp -s "$O/step187.smoke.red.1" "$O/step187.smoke.red.3" \
  || { echo "STEP187 ABORT 185A 三趟红集合不一致（坑 558）"; exit 1; }
echo "  三趟红集合一致：$(wc -l < "$O/step187.smoke.red.1")条（须 0）"
# "须 0"不能只写在 echo 里（坑 489 绿必须带牙）：冒烟态红集若非 0，说明 pass/fail 尺与 `^FAIL` 行尺自相矛盾。
[ "$(wc -l < "$O/step187.smoke.red.1")" = 0 ] \
  || { echo "STEP187 ABORT 冒烟三趟一致但红集非 0 ⇒ 与 pass=$WANT185 fail=0 自相矛盾，尺子不可信"; exit 1; }

echo "== 3) 补牙点名（坑 562：证据是两条新判据的期望串与 file 腿前提，而不是行数）=="
{ echo "--- marshal.order_multi 期望串（键集出处 bucketprobe.a.log 的 K smux_keys）---"
  sed -n '/order_multi/,/^$/p' "$FACE" | head -8
  echo "--- marshal.leaf_types 的文本 + 三种回解类型 ---"
  sed -n '/leafOk = /,/check("realnest185.marshal.leaf_types"/p' "$FACE" | head -10
  echo "--- file 腿输入里的 smux 块 ---"
  grep -n 'smux:\\n' "$FACE" | head -4
  echo "--- 探针读数原件里的键集行 ---"
  grep -a '^K smux_keys' "$O/bucketprobe.a.log" | head -1
} | tee "$O/step187.teeth.txt"

echo "== 4) 静态图不退化（本批 src 零改动 ⇒ 与 HEAD 收盘件逐项相等）=="
run "cd $REC && python3 ../gate/gate.py --root ../../.. > facts.full.json" \
  || { echo "  ⇒ facts 重采失败，图读数不可信（坑 499）"; exit 1; }
[ -s "$REC/facts.full.json" ] || { echo "  FATAL 重采的 facts.full.json 零字节（坑 536）"; exit 1; }
python3 - "$O/facts.183base.json" "$REC/facts.full.json" <<'PY' || { echo "STEP187 图对照不过"; exit 1; }
import json,sys
a=json.load(open(sys.argv[1]))    # HEAD（=批 183 收盘态）的 facts.full.json
b=json.load(open(sys.argv[2]))    # 本批现值
print("  批 183 收盘件：files=%d pkgs=%d edges=%d ｜ 本批现值：files=%d pkgs=%d edges=%d"%(
    a['files'],a['packages'],a['pkg_edges'],b['files'],b['packages'],b['pkg_edges']))
for k in ('files','packages','pkg_edges'):
    assert a[k]==b[k], "%s 变了（%s→%s）：本批只动 verify 面，不该动产品树结构"%(k,a[k],b[k])
ma,mb=a['pkg_module'],b['pkg_module']
diff=[p for p in set(ma)|set(mb) if ma.get(p)!=mb.get(p)]
print("  包归属差异 %d 条%s"%(len(diff),(" 例:%s"%diff[:4]) if diff else ""))
assert not diff, "src 零改动 ⇒ 包归属不该有任何漂移"
print("  ⇒ 图不退化（尺子没跟着被测物一起动）")
PY
cp -p "$O/facts.183base.json" "$REC/facts.183base.json" 2>/dev/null
run "cd $REC && python3 ../gate/mas.py" 2>&1 | tail -4 | tee "$O/mas187.log"
run "cd $REC && python3 ../gate/bound.py --against facts.183base.json" 2>&1 | tee -a "$O/mas187.log" | tail -8

echo "== 5) 静态门禁 facts + g1/g2/g3 =="
bash "$G/run_gate.sh" facts 187 2>&1 | tail -3; rcF=${PIPESTATUS[0]}
bash "$G/run_gate.sh" check g1,g2,g3 2>&1 | tail -14; rcG=${PIPESTATUS[0]}
echo "  门禁退出码：facts=$rcF check(g1,g2,g3)=$rcG（两者须 0）"
[ "$rcF" = 0 ] || { echo "STEP187 ABORT：facts 采集失败（退出码 $rcF），不得带着旧 facts 跑判定"; exit 1; }
[ "$rcG" = 0 ] || { echo "STEP187 ABORT：g1/g2/g3 相对 baseline 变红（退出码 $rcG）⇒ 先看上面的红项再谈入树"; exit 1; }

echo "== 6) 归档上一批 g0 读数（按实测 pass 数命名，绝不覆盖，坑 528）=="
for f in g0.log g0_r1.log g0_r2.log g0_r3.log g0_build.log; do
  [ -f "$O/$f" ] || continue
  n=$(grep -oE 'pass=[0-9]+' "$O/$f" | tail -1 | cut -d= -f2)
  tgt="${O}/${f%.log}.${n:-nonum}.log"
  [ "$tgt" = "$O/$f" ] && continue
  if [ -e "$tgt" ]; then echo "  SKIP $f -> $(basename "$tgt")（归档已存在）"
  else cp -p "$O/$f" "$tgt"; echo "  归档 $f -> $(basename "$tgt")"; fi
done

echo "== 7) 全量三轮（期望 pass=$WANT_FULL/轮）=="
# 防串味（票 12 §4.1 ⑦ 的处置）：§6 是 **cp** 归档，上一批的 g0.log 仍留在原位 ⇒ 本腿若因 g0 没起而
# 拿旧文件判绿，"bad=3"就成了假绿。两把锁：① 判定前把旧 g0.log 摘走（mv，归档件已另存，不丢读数）；
# ② 核 run_gate 的退出码（原来只 tail 不核码，失败会被吞）。
[ -f "$O/g0.log" ] && mv -f "$O/g0.log" "$O/g0.log.pre187"
bash "$G/run_gate.sh" g0 2>&1 | tail -8; rc0=${PIPESTATUS[0]}
[ "$rc0" = 0 ] || { echo "STEP187 ABORT：run_gate.sh g0 退出码 $rc0 ⇒ 不许拿旧读数判绿"; exit 1; }
[ -s "$O/g0.log" ] || { echo "STEP187 ABORT：g0 退出码 0 但 $O/g0.log 缺失/零字节（坑 536）"; exit 1; }
grep -E '^round' "$O/g0.log" | tail -3
bad=$(grep -cE "^round[0-9]+ rc=0 exc=0 pass=$WANT_FULL fail=0" "$O/g0.log")

chown zen:zen "$O/g0"*.log "$O/step187"*.log "$O/mas187.log" "$O/facts.183base.json" "$O/step187.smoke.red."* 2>/dev/null
chown zen:zen "$REC/facts.full.json" "$REC/mas_cut.json" "$REC/bound.json" "$REC/facts.183base.json" 2>/dev/null
echo "STEP187: $([ "$bad" = 3 ] && echo OK || echo NEEDS-LOOK) rid=$RID  (全量合格轮 $bad/3，pass 期望 $WANT_FULL=基线 $FULL_BASE + 净增 $PLUS)"
DONE=1
echo done
