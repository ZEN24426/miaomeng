#!/bin/bash
# 批 181 入树链：#36/#147 两处装载期修复 + 新面 184A（24 条）+（可选同批）#149 搁浅腿。
#
# 本批形状与批 178 同族（动 src、加新面），但与批 180（零 src 改动）不同 ⇒ 主证换一套：
#   ① 两处修复**在位**且走的是装载期口径（utils.IsAnyMap / AnyMapContains），不是新增 helper、没动 @Tag；
#   ② 新面 184A 冒烟 ×3 全绿且 pass 恰等 WANT184（坑 537）；
#   ③ NC-smux184 四臂已出 OK（不重跑，但凭空记绿不行，坑 499）；红集合按臂点名要能在日志里逐臂复算；
#   ④ 全量三轮 pass=$WANT_FULL fail=0（本批 +24 条面；若 #149 同批入树再 +6）；
#   ⑤ 静态图不许动（本批不改包归属 ⇒ files/packages/pkg_edges/越界应与批 180 收盘件逐项相等；
#      动了就是混进了别的改动，得先说清）。
#
# WITH_STRAND=0 时跳过 #149 相关前置与计数（把搁浅腿留到批 182）。
#
# 纪律：坑 435 开头等 NC/套跑/性能腿，busy() 按**进程组**排除自己人（坑 586，别照抄 step181 的 grep -vx "$$"）；
#      坑 468/475 构建与跑测一律 zen；坑 469 只认 cjpm build success 恰 1；坑 499 前置不齐不许记绿；
#      坑 528 归档按实测数命名且不覆盖；坑 537 冒烟 pass 恰等判据数；坑 541 逐件验 zen 可写；
#      坑 549 起点件取 git HEAD、stamp 不可信只按内容比；坑 561/580 判定行由本腿自己 tee 落盘；
#      坑 578 期望按改判后的臂点名；坑 587 任何"已知样本"只引用本次或已固化的原件，别引会被重写的日志。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
REPO=/home/zen/MiaoMeng/miaomeng
K=$REPO/src
S=/home/zen/MiaoMeng/verify/src
REC=$REPO/tools/refactor-gate/records
MAP=$REPO/tools/refactor-gate/modules.map
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
WITH_STRAND=${WITH_STRAND:-1}
WANT184=${WANT184:-24}
WANT152=${WANT152:-73}            # 152A：删 sig152.ign.moved(−1) + 新增 strand 7 条；以 ncstrand184 Z0 实测固化
FULL_BASE=${FULL_BASE:-15527}     # 批 180 收盘实测（g0.15527.log），估数前先 grep 上一批 full*.log
WANT_FULL=${WANT_FULL:-$((FULL_BASE + WANT184 + (WITH_STRAND == 1 ? 6 : 0)))}
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

# 判定行必须自己落盘（坑 561/580）：close184 的前置就是 grep '^STEP184: ' $O/step184.log，
# 少这一行时本腿照样跑完、日志却只在终端里 ⇒ 收盘腿会一直等（批 180 的 step183 有，回灌时丢了）。
exec > >(tee "$O/step184.log") 2>&1

[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
run "true" >/dev/null 2>&1 || { echo "FATAL runuser -u zen 通道不通（坑 529）"; exit 1; }
exec 9>/tmp/step184.lock
flock -n 9 || { echo "FATAL 已有另一条 step184 持锁 ⇒ 坑 435 不许并发"; exit 1; }

MYPG=$(ps -o pgid= -p $$ | tr -d ' ')
busy(){   # 同进程组的自己人（本脚本、它的 tee、启动壳）不算占用（坑 586）
  local p g
  for p in $(pgrep -f "$1"); do
    g=$(ps -o pgid= -p "$p" 2>/dev/null | tr -d ' ')
    [ -z "$g" ] && continue
    [ "$g" = "$MYPG" ] && continue
    return 0
  done
  return 1
}
echo "== 0) 等待 NC / 套跑 / 性能腿 / 满载取证腿退出（坑 435/563）=="
nw=0
while busy 'run_gate\.sh g0$' || busy 'nc[a-z]*[0-9]+\.sh$' || busy 'step[0-9]+[a-z]*\.sh$' \
   || busy 'chain1[0-9][0-9]perf\.sh$' || busy 'load1[0-9a-z]*\.sh$' || busy 'quiet1[0-9]+\.sh$'; do
  sleep 15; nw=$((nw + 1))
  [ $((nw % 4)) -eq 0 ] && echo "  仍在等 $((nw * 15))s：占用者 $(pgrep -af 'run_gate\.sh g0$|nc[a-z]*[0-9]+\.sh$|step[0-9]+.*\.sh$|load1.*\.sh$|quiet1.*\.sh$' | grep -v "$MYPG" | head -3 | tr '\n' ' ')"
done
echo "  前序已退出 $(date +%T)（等了 $((nw * 15))s）"

miss=""
P=$K/adapter/parser.cj
Q=$K/adapter/provider/parser.cj
# ---- ① 两处修复在位（正向锚点，不是"没被注入"的反向证据）----
grep -q 'utils\.IsAnyMap(smuxRaw.getOrThrow())' "$P" || miss="$miss parser.cj 的 smux 分支未走 IsAnyMap"
grep -q 'utils\.IsAnyMap' "$Q" || miss="$miss provider/parser.cj 的 override-expr 拦截未走 IsAnyMap"
grep -q 'utils\.AnyMapContains' "$Q" || miss="$miss provider/parser.cj 未用 AnyMapContains 查键"
# 现场必须干净（NC 未还原就往下跑 = 坐标系是脏树）
grep -q 'NC184' "$P" "$Q" && miss="$miss 两件仍有 NC184 注入标记 ⇒ 现场未还原"
# ---- ② 面与登记 ----
[ -f "$S/t_smux184.cj" ] || miss="$miss t_smux184.cj 未入树"
[ "$(grep -c 'tSmux184()' "$S/main.cj")" = 2 ] || miss="$miss main.cj 184A 登记不成套（须 2：VERIFY_ONLY 分支 + 全量面表）"
if [ "$WITH_STRAND" = 1 ]; then
  grep -q 'func sig152Stranded' "$S/t_signal152.cj" || miss="$miss sig152Stranded 未入树（#149 第 2 步没做）"
  grep -qE '^[[:space:]]+sig152Stranded\(\)[[:space:]]*$' "$S/t_signal152.cj" || miss="$miss sig152Stranded 未挂进 tSignal152()（#149 第 2 步没做）"
  grep -q 'check("sig152.ign.moved"' "$S/t_signal152.cj" && miss="$miss 空头判据 sig152.ign.moved 仍在（#149 第 1 步没做）"
  grep -q '^NCSTRAND184: OK' "$O/ncstrand184.log" 2>/dev/null || miss="$miss ncstrand184.log 无 NCSTRAND184: OK 读数（坑 499）"
fi
# ---- ③ NC 读数在盘（含四臂点名，别只 grep OK）----
grep -q '^NCSMUX184: OK' "$O/ncsmux184.log" 2>/dev/null || miss="$miss ncsmux184.log 无 NCSMUX184: OK 读数（坑 499）"
for a in Z0 A B C D Z1; do
  [ -s "$O/ncsmux.$a.passes" ] || miss="$miss 缺 ncsmux.$a.passes（四臂腿没跑齐，坑 536）"
done
# ---- ⑤ 起点件可取（本批不动图，但要拿批 180 收盘件做逐项相等比对）----
git -C "$REPO" show HEAD:tools/refactor-gate/records/facts.full.json > "$O/facts.180base.json" 2>/dev/null \
  || miss="$miss 取不到 HEAD 的 facts.full.json ⇒ 图不退化的对照断了"
# ---- 坑 541：重采件要能覆盖 ----
for f in "$REC/facts.full.json" "$REC/mas_cut.json" "$REC/bound.json"; do
  run "test -w $f" || miss="$miss $f zen 侧不可写（坑 541）"
done
if [ -n "$miss" ]; then
  echo "STEP184 ABORT：前置未就绪 ⇒$miss"
  echo "  未执行任何判据，不得记绿（坑 499）"
  exit 1
fi
echo "  前置点名通过（修复在位 + 现场无注入 + 面/登记 + NC 读数齐 + 起点件可取）"

build(){   # build <工程目录> <日志名>
  local n
  n=$(run "cd $1 && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' > $O/$2; grep -c 'cjpm build success' $O/$2")
  [ "$n" = 1 ] || { echo "BUILD-FAIL（success 标记数=$n，须恰为 1，坑 469；全文 $O/$2）"
                    grep -E 'error|ERROR|Killed|No space' "$O/$2" | tail -6 | sed 's/^/    /'
                    return 1; }
  echo "  构建 OK（$1）"
}

smoke(){   # smoke <面号> <期望条数>
  local tag=$1 want=$2 out p f
  out=$(run "cd /home/zen/MiaoMeng/verify && VERIFY_ONLY=$tag timeout 900 ./target/release/bin/main" 2>&1)
  p=$(echo "$out" | grep -oP '^pass=\K[0-9]+' | tail -1)
  f=$(echo "$out" | grep -oP 'fail=\K[0-9]+' | tail -1)
  echo "  ${tag} pass=$p fail=$f"
  echo "$out" | grep '^FAIL' | head -20 | sed 's/^/    /'
  [ "$p" = "$want" ] && [ "$f" = 0 ] && echo "$out" | grep -q '^RESULT: PASS' \
    && { echo "  ⇒ 冒烟符合期望（$want 条）"; return 0; }
  echo "  ⇒ 不符（期望 pass=$want fail=0 且 RESULT: PASS，坑 537）"; return 1
}

echo "== 1) 构建（主工程 + verify：本批动的是 src 装载期代码，两边都得过）=="
build "$REPO" step184-build-core.log || { echo "STEP184 ABORT 主工程构建不过"; exit 1; }
build /home/zen/MiaoMeng/verify step184-build-verify.log || { echo "STEP184 ABORT verify 构建不过"; exit 1; }

echo "== 2) 184A 冒烟 ×3 =="
for k in 1 2 3; do
  echo "  — 第 $k 趟"
  smoke 184A "$WANT184" || { echo "STEP184 ABORT 184A 第 $k 趟不达期望"; exit 1; }
done
if [ "$WITH_STRAND" = 1 ]; then
  echo "== 2b) 152A 冒烟 ×3（#149 处置后的读数，pass=$WANT152）=="
  for k in 1 2 3; do
    echo "  — 第 $k 趟"
    smoke 152A "$WANT152" || { echo "STEP184 ABORT 152A 第 $k 趟不达期望"; exit 1; }
  done
fi

echo "== 3) 修复口径点名（坑 562 口径 ①：主证是「接线在装载期」，不是「改了几个字」）=="
{ echo "  --- adapter/parser.cj smux 分支 ---"; sed -n '/let smuxRaw = mapping.get/,/^        }$/p' "$P" | head -18
  echo "  --- provider/parser.cj override-expr 拦截 ---"; sed -n '/let ovRaw = mapping.get/,/throw Unsupported/p' "$Q" | head -12; } | tee "$O/step184.fixes.txt"
grep -q 'NewSingMux' "$P" || miss="$miss parser.cj 里找不到 NewSingMux ⇒ 接线本身存疑"
nNoNew=$(grep -c 'HashMap<String, Any>).isSome()' "$P")
[ "$nNoNew" = 0 ] || echo "  WARN parser.cj 仍有 $nNoNew 处硬 cast isSome 判定 ⇒ 逐条看是不是别的分支"

echo "== 4) 静态图不退化（本批不改包归属 ⇒ 应与批 180 收盘件逐项相等）=="
run "cd $REC && python3 ../gate/gate.py --root ../../.. > facts.full.json" \
  || { echo "  ⇒ facts 重采失败，图读数不可信（坑 499）"; exit 1; }
python3 - "$O/facts.180base.json" "$REC/facts.full.json" <<'PY' || { echo "STEP184 图对照不过"; exit 1; }
import json,sys
a=json.load(open(sys.argv[1]));b=json.load(open(sys.argv[2]))
print("  批 180 收盘件：files=%d pkgs=%d edges=%d ｜ 本批现值：files=%d pkgs=%d edges=%d"%(
    a['files'],a['packages'],a['pkg_edges'],b['files'],b['packages'],b['pkg_edges']))
ma,mb=a['pkg_module'],b['pkg_module']
diff=[p for p in set(ma)|set(mb) if ma.get(p)!=mb.get(p)]
print("  包归属差异 %d 条%s"%(len(diff),(" 例:%s"%diff[:4]) if diff else ""))
assert not diff, "本批不该动包归属 ⇒ 混进了别的改动，先说清再跑"
assert a['pkg_edges']==b['pkg_edges'], "包边数变了（%d→%d）：本批是装载期判定修复，不该动图"%(a['pkg_edges'],b['pkg_edges'])
print("  ⇒ 图不退化（尺子没跟着被测物一起动）")
PY
cp -p "$O/facts.180base.json" "$REC/facts.180base.json" 2>/dev/null
run "cd $REC && python3 ../gate/mas.py" 2>&1 | tail -4 | tee "$O/mas184.log"
run "cd $REC && python3 ../gate/bound.py --against facts.180base.json" 2>&1 | tee -a "$O/mas184.log" | tail -8

echo "== 5) 静态门禁 facts + g1/g2/g3 =="
bash "$G/run_gate.sh" facts 184 2>&1 | tail -3
bash "$G/run_gate.sh" check g1,g2,g3 2>&1 | tail -14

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

chown zen:zen "$O/g0"*.log "$O/step184"*.log "$O/mas184.log" "$O/facts.180base.json" 2>/dev/null
chown zen:zen "$REC/facts.full.json" "$REC/mas_cut.json" "$REC/bound.json" "$REC/facts.180base.json" 2>/dev/null
echo "STEP184: $([ "$bad" = 3 ] && [ -z "$miss" ] && echo OK || echo NEEDS-LOOK)  (全量合格轮 $bad/3，pass 期望 $WANT_FULL)"
echo done
