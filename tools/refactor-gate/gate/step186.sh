#!/bin/bash
# 批 183 入树链：#155 票 2 —— `yaml.Marshal` 不认 OrderedMap 的修复入 src + 新面 185A（39 条）+ NC 五臂。
#
# **形状是批 181 的"动 src"，不是批 182 的"零改动"**——尺子别抄错（坑 588）：
#   本批产品树有一件真改动（src/common/yaml/yaml.cj，+51/−1）⇒ "src 对 HEAD 零差异"这条判据**必须换**，
#   换成"改动集恰等于这一件 + 双尺内容自证"：与被注入前备份逐字节 cmp，外加 `git diff -- <该件>` 的
#   内容哈希等于开工钉值（out/nc186.pinned）。单用 cmp 只证"和我的备份一样"，git 侧走对象库是独立一条链。
#
# 主证七条：
#   ① 修复**在位**（正向锚点，不是"没被注入"的反证）：IsAnyMap(v)=2（顶层+appendMapValue）、IsAnyMap(e)=1
#      （appendSeqEntry）、AnyMapPairs 迭代锚=2（marshalAnyMap / …Inline 各一）、两个私有辅助各恰 1、
#      scalarText 末尾的 unsupported throw 仍恰 1（兜底没被放宽）、AnyMapLen 出现 4 次（import 1 + 三处空表早退）。
#   ② 现场干净：src 改动集 = 仅 yaml.cj 一件；注入痕 NC-186- 命中 0；树与备份 cmp 相同；差异哈希 = 钉值。
#   ③ 面锚点：185A 判据恰 39 条（`grep -c 'check("realnest185\.'`），main.cj 的 VERIFY_ONLY=185A 与全量面表两处在位。
#   ④ 冒烟 ×3 恰 pass=39 fail=0（坑 537）——漂到 38/40 就是动到了判据本身。
#   ⑤ **动了 src ⇒ 主工程必须先重建再重建 verify**，否则 g0 链旧 .a 读的是上一批（坑 469/536 老坑）。
#   ⑥ 全量三轮 pass=15597 fail=0。基数 15558 的出处是批 182 实测（out/g0.log 三轮），不是记忆值；+39 = 新面 185A。
#   ⑦ 静态图不退化：本批只在既有文件内加分支、不新增/删除源件、不改包间 import 集合
#      （AnyMapLen 与已 import 的 AnyMapPairs 同包）⇒ files/packages/pkg_edges 与批 182 收盘件逐项相等、包归属差异 0。
#      这条专抓"顺手把 OrderedMap 从别的包拽进来"这类越界。
#
# 纪律：坑 435 开头等 NC/套跑/性能腿，busy() 按进程组排自己人（坑 586）；坑 468/529 root 启动、构建与跑测一律 zen 经 runuser；
#      坑 469 只认 `cjpm build success` 恰 1；坑 499 前置不齐不许空跑记绿（NC186 必须先 OK）；坑 528 归档不覆盖；
#      坑 536 零字节读数 FATAL；坑 537 冒烟 pass 恰等判据数；坑 541 重采件验 zen 可写；坑 542 台架与仓内件逐字节一致；
#      坑 549 起点按内容比；坑 561/580 判定行本腿自己 tee 落盘；坑 587 期望值只引已固化原件。
set -u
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
WANT185=${WANT185:-39}             # 15 marshal + 2 rawconfig + 7 premiss + 12 provider + 3 chain
FULL_BASE=${FULL_BASE:-15558}      # 批 182 实测（out/g0.log 三轮，见头注 ⑥）
PLUS=${PLUS:-39}                   # 本批 +39 = 新面 185A 一条不少
WANT_FULL=${WANT_FULL:-$((FULL_BASE + PLUS))}
BAK=$O/src186.bak
PIN=$O/nc186.pinned
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

exec > >(tee "$O/step186.log") 2>&1
# 本轮运行号（T8-F4）：close186 只认带**本轮 rid** 的判定行，防止把上一批遗留的 STEP186: OK 读成本轮绿。
RID="r$(date +%Y%m%d%H%M%S)-$$"
echo "$RID" > "$O/step186.rid"
# 判定行必须有兜底（坑 561/580，草稿吸收）：本腿中途崩掉也要落一条 NEEDS-LOOK，
# 否则 close186 读不到判定行、会把"没跑完"当成"跑过且绿"。
DONE=0
trap 'rc=$?; [ "$DONE" = 1 ] || echo "STEP186: NEEDS-LOOK rid=$RID (异常退出 rc=$rc @$(date +%T)，判定行由 trap 兜底，坑 561/580)"' EXIT
[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
run "true" >/dev/null 2>&1 || { echo "FATAL runuser -u zen 通道不通（坑 529）"; exit 1; }
exec 9>/tmp/step186.lock
flock -n 9 || { echo "FATAL 已有另一条 step186 持锁 ⇒ 坑 435 不许并发"; exit 1; }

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
# ---- ① 修复在位（锚点计数写死，任何一段形状变了都要重新归因）----
for f in "$Y" "$FACE" "$MAIN"; do
  [ -f "$f" ] || miss="$miss 件不存在 $f"
done
nAv=$(grep -cF 'IsAnyMap(v)' "$Y" 2>/dev/null)
nAe=$(grep -cF 'IsAnyMap(e)' "$Y" 2>/dev/null)
nPairs=$(grep -cF '    for ((k, v) in AnyMapPairs(m)) {' "$Y" 2>/dev/null)
nM1=$(grep -cF 'private func marshalAnyMap(m: Any' "$Y" 2>/dev/null)
nM2=$(grep -cF 'private func marshalAnyMapInline(m: Any' "$Y" 2>/dev/null)
nThrow=$(grep -cF 'throw IllegalArgumentException("yaml marshal: unsupported type")' "$Y" 2>/dev/null)
nLen=$(grep -c 'AnyMapLen' "$Y" 2>/dev/null)
nImp=$(grep -cE '^import .*AnyMapLen' "$Y" 2>/dev/null)
nMark=$(grep -c 'NC-186-' "$Y" 2>/dev/null)
echo "  yaml.cj 锚点：IsAnyMap(v)=$nAv(须2) IsAnyMap(e)=$nAe(须1) AnyMapPairs 迭代=$nPairs(须2) marshalAnyMap=$nM1(须1) …Inline=$nM2(须1) throw=$nThrow(须1) AnyMapLen=$nLen(须4) import含AnyMapLen=$nImp(须1) 注入痕=$nMark(须0)"
[ "$nAv" = 2 ] && [ "$nAe" = 1 ] && [ "$nPairs" = 2 ] && [ "$nM1" = 1 ] && [ "$nM2" = 1 ] \
  && [ "$nThrow" = 1 ] && [ "$nLen" = 4 ] && [ "$nImp" = 1 ] && [ "$nMark" = 0 ] \
  || miss="$miss yaml.cj 修复锚点与 REALNEST-185.md §二 口径不符"
# ---- ② 现场自证：改动集恰一件 + 双尺 ----
cd "$REPO" || exit 1
changed=$(git diff --name-only HEAD -- src | tr '\n' ' ')
echo "  src 对 HEAD 改动集=[$changed]（本批须恰 yaml.cj 一件）"
[ "$changed" = "src/common/yaml/yaml.cj " ] || miss="$miss src 改动集不是「仅 yaml.cj」[$changed] ⇒ 混进了别的改动，先归因"
NUM=$(git diff --numstat -- src/common/yaml/yaml.cj | head -1 | tr '\t' '/' | tr -d '\n')
echo "  差异 numstat=[$NUM]（须 51/1/…）"
[ "${NUM%%/*}" = "51" ] || miss="$miss yaml.cj 新增行数=${NUM%%/*} ≠ 51 ⇒ 修复内容变了，记录件与判据须同步复核"
[ -f "$BAK/yaml.cj" ] || miss="$miss 缺 NC 备份件 $BAK/yaml.cj ⇒ 双尺断了一半（坑 529）"
cmp -s "$BAK/yaml.cj" "$Y" 2>/dev/null || miss="$miss 工作树 yaml.cj 与 NC 备份不同 ⇒ 有注入态残留"
[ -f "$PIN" ] || miss="$miss 缺钉值件 $PIN"
NOW=$(git diff -- src/common/yaml/yaml.cj | sha256sum | cut -c1-16)
[ -f "$PIN" ] && [ "$NOW" = "$(cat "$PIN")" ] || miss="$miss 差异内容哈希=$NOW ≠ 钉值=$(cat "$PIN" 2>/dev/null)（坑 588 双尺）"
echo "  双尺：cmp(备份)=同  差异哈希=$NOW 钉值=$(cat "$PIN" 2>/dev/null)"
# ---- ③ 面与登记 ----
nChk=$(grep -c 'check("realnest185\.' "$FACE" 2>/dev/null)
echo "  185A 判据数=$nChk(须$WANT185)"
[ "$nChk" = "$WANT185" ] || miss="$miss 面判据数=$nChk ≠ $WANT185"
grep -q 'VERIFY_ONLY") == "185A"' "$MAIN" 2>/dev/null || miss="$miss main.cj 未登记 VERIFY_ONLY=185A"
grep -q '^    tRealNest185()$' "$MAIN" 2>/dev/null || miss="$miss main.cj 全量面表未挂 tRealNest185"
grep -q 'func tRealNest185' "$FACE" 2>/dev/null || miss="$miss 面入口函数不在"
# ---- ⑦ 前置：NC 五臂必须已闭合（坑 499）----
grep -q '^NC186: OK' "$O/nc186.log" 2>/dev/null \
  || miss="$miss nc186.log 无 NC186: OK ⇒ 五臂反向对照没闭合，PROBE 不算（坑 499/592）"
[ -s "$O/realnest185.red.log" ] || miss="$miss 缺定稿红带原件 realnest185.red.log（坑 536）"
[ -s "$O/nc186.log" ] || miss="$miss 缺 NC 臂原始输出（坑 536）"
# ---- 对照件可取 + 坑 541 可写 ----
git -C "$REPO" show HEAD:tools/refactor-gate/records/facts.full.json > "$O/facts.182base.json" 2>/dev/null \
  || miss="$miss 取不到 HEAD 的 facts.full.json ⇒ 图不退化的对照断了"
[ -s "$O/facts.182base.json" ] || miss="$miss facts.182base.json 零字节（坑 536）"
[ -s "$REC/facts.182.json" ] || miss="$miss 缺已固化对照件 records/facts.182.json（坑 587）"
for f in "$REC/facts.full.json" "$REC/mas_cut.json" "$REC/bound.json"; do
  run "test -w $f" || miss="$miss $f zen 侧不可写（坑 541）"
done
run "test -w $Y" || miss="$miss $Y zen 侧不可写（坑 541 复发）"
if [ -n "$miss" ]; then
  echo "STEP186 ABORT：前置未就绪 ⇒$miss"
  echo "  未执行任何判据，不得记绿（坑 499）"
  exit 1
fi
echo "  前置点名通过（修复在位 + 双尺自证 + 面 39 条 + NC186 已 OK + 对照件可取）"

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
  echo "  ${tag} pass=$p fail=$f 红集=$(wc -l < "$redout")条  $(echo "$out" | grep -oE 'realnest185\.diag [^\n]*' | head -1)"
  echo "$out" | grep '^FAIL' | head -20 | sed 's/^/    /'
  [ "$p" = "$want" ] && [ "$f" = 0 ] && echo "$out" | grep -q '^RESULT: PASS' \
    && { echo "  ⇒ 冒烟符合期望（$want 条，判据数没漂）"; return 0; }
  echo "  ⇒ 不符（期望 pass=$want fail=0 且 RESULT: PASS，坑 537）"; return 1; }

echo "== 1) 动了 src ⇒ 先重建主工程，再重建 verify（少一步就是在旧 .a 上读数）=="
build "$REPO" step186-build-core.log || { echo "STEP186 ABORT 主工程构建不过"; exit 1; }
build /home/zen/MiaoMeng/verify step186-build-verify.log || { echo "STEP186 ABORT verify 构建不过"; exit 1; }

echo "== 2) 185A 冒烟 ×3（pass=$WANT185）=="
for k in 1 2 3; do
  echo "  — 第 $k 趟"
  smoke 185A "$WANT185" "$O/step186.smoke.red.$k" || { echo "STEP186 ABORT 185A 第 $k 趟不达期望"; exit 1; }
done
# 坑 558：三趟不只是各自绿，红集合还必须逐字相同（本批应恒为空集，与 nc186 的 Z 臂同口径）
cmp -s "$O/step186.smoke.red.1" "$O/step186.smoke.red.2" && cmp -s "$O/step186.smoke.red.1" "$O/step186.smoke.red.3" \
  || { echo "STEP186 ABORT 185A 三趟红集合不一致（坑 558）"; exit 1; }
echo "  三趟红集合一致：$(wc -l < "$O/step186.smoke.red.1")条（须 0）"

echo "== 3) 修复口径点名（坑 562：主证是四段分支真在 Marshal 里，而不是改了行数）=="
{ grep -n 'IsAnyMap(v)\|IsAnyMap(e)\|func marshalAnyMap' "$Y"
  echo "  --- 兜底未放宽 ---"; sed -n '2013,2016p' "$Y"
} | tee "$O/step186.fixes.txt"

echo "== 4) 静态图不退化（只在既有件内加分支 ⇒ 与批 182 收盘件逐项相等）=="
run "cd $REC && python3 ../gate/gate.py --root ../../.. > facts.full.json" \
  || { echo "  ⇒ facts 重采失败，图读数不可信（坑 499）"; exit 1; }
[ -s "$REC/facts.full.json" ] || { echo "  FATAL 重采的 facts.full.json 零字节（坑 536）"; exit 1; }
python3 - "$O/facts.182base.json" "$REC/facts.182.json" "$REC/facts.full.json" <<'PY' || { echo "STEP186 图对照不过"; exit 1; }
import json,sys
base=json.load(open(sys.argv[1]))    # git show HEAD 的 facts.full.json（应为批 182 收盘态）
a=json.load(open(sys.argv[2]))       # records/facts.182.json：已固化原件（坑 587）
b=json.load(open(sys.argv[3]))       # 本批现值
for k in ('files','packages','pkg_edges'):
    assert base[k]==a[k], "HEAD 的 facts 与固化原件 %s 不符（%s vs %s）⇒ HEAD 不是批 182 收盘态，先归因再跑"%(k,base[k],a[k])
print("  批 182 收盘件（固化=HEAD 自洽）：files=%d pkgs=%d edges=%d ｜ 本批现值：files=%d pkgs=%d edges=%d"%(
    a['files'],a['packages'],a['pkg_edges'],b['files'],b['packages'],b['pkg_edges']))
ma,mb=a['pkg_module'],b['pkg_module']
diff=[p for p in set(ma)|set(mb) if ma.get(p)!=mb.get(p)]
print("  包归属差异 %d 条%s"%(len(diff),(" 例:%s"%diff[:4]) if diff else ""))
assert not diff, "本批只在一个既有件里加分支 ⇒ 不该动包归属，混进了别的改动先说清再跑"
assert a['files']==b['files'], "源件数变了（%d→%d）：本批没新增/删除文件"%(a['files'],b['files'])
assert a['pkg_edges']==b['pkg_edges'], "包边数变了（%d→%d）：AnyMapLen 与 AnyMapPairs 同包，不该产生新边"%(a['pkg_edges'],b['pkg_edges'])
print("  ⇒ 图不退化（尺子没跟着被测物一起动；lines 随正文修复变化，不在比对范围）")
PY
cp -p "$O/facts.182base.json" "$REC/facts.182base.json" 2>/dev/null
run "cd $REC && python3 ../gate/mas.py" 2>&1 | tail -4 | tee "$O/mas186.log"
run "cd $REC && python3 ../gate/bound.py --against facts.182base.json" 2>&1 | tee -a "$O/mas186.log" | tail -8

echo "== 5) 静态门禁 facts + g1/g2/g3 =="
# 退出码不许被 `| tail` 吞（T8-F1/F2）：run_gate.sh 的 check 红时明确 exit 1，
# 原先只 tail 输出不判码 ⇒ 门禁红既不进 miss 也不影响判定行 = 假绿。
bash "$G/run_gate.sh" facts 186 2>&1 | tail -3; rcF=${PIPESTATUS[0]}
bash "$G/run_gate.sh" check g1,g2,g3 2>&1 | tail -14; rcG=${PIPESTATUS[0]}
echo "  门禁退出码：facts=$rcF check(g1,g2,g3)=$rcG（两者须 0）"
[ "$rcF" = 0 ] || { echo "STEP186 ABORT：facts 采集失败（退出码 $rcF），不得带着旧 facts 跑判定"; exit 1; }
[ "$rcG" = 0 ] || { echo "STEP186 ABORT：g1/g2/g3 相对 baseline 变红（退出码 $rcG）⇒ 先看上面的红项再谈入树"; exit 1; }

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
bash "$G/run_gate.sh" g0 2>&1 | tail -8
grep -E '^round' "$O/g0.log" | tail -3
bad=$(grep -cE "^round[0-9]+ rc=0 exc=0 pass=$WANT_FULL fail=0" "$O/g0.log")

chown zen:zen "$O/g0"*.log "$O/step186"*.log "$O/mas186.log" "$O/facts.182base.json" "$O/step186.smoke.red."* 2>/dev/null
chown zen:zen "$REC/facts.full.json" "$REC/mas_cut.json" "$REC/bound.json" "$REC/facts.182base.json" 2>/dev/null
echo "STEP186: $([ "$bad" = 3 ] && echo OK || echo NEEDS-LOOK) rid=$RID  (全量合格轮 $bad/3，pass 期望 $WANT_FULL=基线 $FULL_BASE + 新面 $PLUS)"
# DONE=1 必须在判定行**之后**：先置位再 echo 的话，echo 万一失败就既无判定行也无 trap 兜底。
DONE=1
echo done
