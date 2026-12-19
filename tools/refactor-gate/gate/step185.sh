#!/bin/bash
# 批 182 入树链：#154 pump 腿处置（自旋等挂位）入 verify 面 + NC 两臂反向对照。
#
# **形状近批 180（src 零改动），不是批 181（动 src）**——尺子别抄错：
#   本批只动 `verify/src/t_signal152.cj` 的 pump 段时序与 diag，产品树一个字不改
#   ⇒ 批 181 里失效的那把"对 HEAD 零差异"尺子在本批重新有效（坑 588 的两个侧面）。
#
# 主证六条：
#   ① pump 处置**在位**（正向锚点，不是"没被注入"的反证）：自旋条件恰 1、观测件先落而 `procSent` 后落
#      （坑 602 的直接对应：顺序反了 diag 会写 `pended=-1` 并被读成"没入队"）、diag 带 `spin=`、
#      被换掉的定长 `sleep(Duration.millisecond * 30)` 全文件计数为 0（本文件里它只有 pump 段一处，故可全局断言）。
#   ② 判据数只 **+1**：152A 冒烟 ×3 恰 pass=74 fail=0。多的那一条是本批新加的 `sig152.pump.proc.premise`
#      （#154 处置件自己的前提断言，照批 180 #148 的口径，**不是新面**）；漂到 +2 就说明动到了别的判据。
#   ③ 全量三轮 pass=15558 fail=0。基数出处是批 181 的实测（`step184.log` 三轮 20:29:03 / 20:31:50 / 20:34:36
#      均 pass=15557），不是记忆值（AGENTS 口径：估数前先 grep 上一批的 full 日志）；+1 同上。
#   ④ 静态图不退化：src 零改 ⇒ facts 必与 HEAD 收盘件逐项相等；这条专抓"顺手改了 map 或别的件"。
#   ⑤ 现场干净：src 对 HEAD 零差异 + 三件注入痕（NC184 / NCSTRAND / NCPUMP）grep 各为 0。
#   ⑥ NC 两臂读数在盘且为 OK（坑 499：没跑过的不许记绿）。
#
# 纪律：坑 435 开头等 NC/套跑/满载腿，busy() 按进程组排自己人（坑 586）；坑 468/475 构建与跑测一律 zen 经 runuser；
#      坑 469 只认 `cjpm build success` 恰 1；坑 529 root 启动；坑 536 零字节产物/输出直接 FATAL；
#      坑 537 冒烟 pass 恰等判据数；坑 541 重采件验 zen 可写；坑 549 起点按内容比（stamp 不可信）；
#      坑 561/580 判定行本腿自己 tee 落盘；坑 587 "已知样本"只引已固化原件。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
REPO=/home/zen/MiaoMeng/miaomeng
K=$REPO/src
S=/home/zen/MiaoMeng/verify/src
REC=$REPO/tools/refactor-gate/records
FACE=$S/t_signal152.cj
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
WANT152=${WANT152:-74}            # 73 + 本批新增的前提断言 sig152.pump.proc.premise（照批 180 #148 的"+1 前提断言"先例）
FULL_BASE=${FULL_BASE:-15557}      # 批 181 实测（见头注 ③）
PLUS=${PLUS:-1}                 # 本批 +1：不是新面，是给 #154 处置件补的前提断言
WANT_FULL=${WANT_FULL:-$((FULL_BASE + PLUS))}
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

exec > >(tee "$O/step185.log") 2>&1
[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
run "true" >/dev/null 2>&1 || { echo "FATAL runuser -u zen 通道不通（坑 529）"; exit 1; }
exec 9>/tmp/step185.lock
flock -n 9 || { echo "FATAL 已有另一条 step185 持锁 ⇒ 坑 435 不许并发"; exit 1; }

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
# ---- ① pump 处置在位 ----
[ -f "$FACE" ] || miss="$miss 面件不存在 $FACE"
nSpin=$(grep -c 'while (pump\.WaiterThread() == UInt64(0) && spin < 40) {' "$FACE")
nObs=$(grep -c 'spinAt\.store(spin)' "$FACE")
nDiag=$(grep -c 'spin=\${spinAt\.load()}' "$FACE")
nOldSleep=$(grep -c 'sleep(Duration\.millisecond \* 30)' "$FACE")
# 观测件必须先落、procSent 后落（坑 602）：**比行号**，别只比"两者都在"
lObs=$(grep -n 'spinAt\.store(spin)' "$FACE" | head -1 | cut -d: -f1)
lSent=$(grep -n 'procSent\.store(1)' "$FACE" | head -1 | cut -d: -f1)
echo "  锚点：自旋=$nSpin(须1) spinAt.store=$nObs(须1) diag spin=$nDiag(须1) 旧定长sleep=$nOldSleep(须0) 行号 spinAt@${lObs:-?} < procSent@${lSent:-?}"
[ "$nSpin" = 1 ] && [ "$nObs" = 1 ] && [ "$nDiag" = 1 ] && [ "$nOldSleep" = 0 ] \
  || miss="$miss pump 处置锚点与 PUMPDEL-154.md §七 口径不符"
[ -n "$lObs" ] && [ -n "$lSent" ] && [ "$lObs" -lt "$lSent" ] \
  || miss="$miss 观测件 store 未排在 procSent 之前（坑 602 复发）"
grep -q 'check("sig152\.pump\.proc\.delivered"' "$FACE" \
  || miss="$miss delivered 判据不在了"
grep -c 'check("sig152\.pump\.proc\.premise"' "$FACE" | grep -qx 1 \
  || miss="$miss 前提断言 premise 不在或不止 1 条 ⇒ 本批 +1 的那条没入树（§七 NC 臂第 3 条）"
# ---- ⑤ 现场干净（src 零改动 + 无注入痕）----
cd "$REPO" || exit 1
changed=$(git diff --name-only HEAD -- src | tr '\n' ' ')
echo "  src 对 HEAD 改动集=[$changed]（本批须为空）"
[ -z "$changed" ] || miss="$miss src 有未声明改动 [$changed] ⇒ 本批口径是零 src 改动，先归因"
nhit=$(grep -rIl 'NC184\|NCSTRAND\|NCPUMP' "$K" 2>/dev/null | tr '\n' ' ')
echo "  注入痕命中文件=[$nhit]（须为空）"
[ -z "$nhit" ] || miss="$miss 仍有注入态：$nhit"
# ---- ⑥ NC 两臂读数在盘 ----
grep -q '^NCPUMP185: OK' "$O/ncpump185.log" 2>/dev/null \
  || miss="$miss ncpump185.log 无 NCPUMP185: OK ⇒ D1/D2 反向对照没闭合（PROBE 不算，坑 499/592）"
[ -s "$O/ncpump185.arms/D1.t1.txt" ] && [ -s "$O/ncpump185.arms/D2.t1.txt" ] \
  || miss="$miss 缺 NC 臂原始输出（坑 536）"
# ---- ④ 起点件可取 + 坑 541 可写 ----
git -C "$REPO" show HEAD:tools/refactor-gate/records/facts.full.json > "$O/facts.181base.json" 2>/dev/null \
  || miss="$miss 取不到 HEAD 的 facts.full.json ⇒ 图不退化的对照断了"
for f in "$REC/facts.full.json" "$REC/mas_cut.json" "$REC/bound.json"; do
  run "test -w $f" || miss="$miss $f zen 侧不可写（坑 541）"
done
if [ -n "$miss" ]; then
  echo "STEP185 ABORT：前置未就绪 ⇒$miss"
  echo "  未执行任何判据，不得记绿（坑 499）"
  exit 1
fi
echo "  前置点名通过（处置在位 + 顺序正确 + src 零改 + 无注入痕 + NC 已 OK + 对照件可取）"

build(){ local n; n=$(run "cd $1 && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' > $O/$2; grep -c 'cjpm build success' $O/$2")
  [ "$n" = 1 ] || { echo "BUILD-FAIL（success 标记数=$n，须恰为 1，坑 469；全文 $O/$2）"
                    grep -E 'error|ERROR|Killed|No space' "$O/$2" | tail -6 | sed 's/^/    /'; return 1; }
  echo "  构建 OK（$1）"; }

smoke(){   # smoke <面号> <期望条数>
  local tag=$1 want=$2 out p f
  out=$(run "cd /home/zen/MiaoMeng/verify && VERIFY_ONLY=$tag timeout 900 ./target/release/bin/main" 2>&1)
  [ -n "$out" ] || { echo "  ⇒ $tag 零字节输出（坑 536）"; return 1; }
  p=$(echo "$out" | grep -oP '^pass=\K[0-9]+' | tail -1); f=$(echo "$out" | grep -oP 'fail=\K[0-9]+' | tail -1)
  echo "  ${tag} pass=$p fail=$f  $(echo "$out" | grep -oE 'sig152\.pump\.(proc|thread) [^\n]*' | head -1)"
  echo "$out" | grep '^FAIL' | head -20 | sed 's/^/    /'
  [ "$p" = "$want" ] && [ "$f" = 0 ] && echo "$out" | grep -q '^RESULT: PASS' \
    && { echo "  ⇒ 冒烟符合期望（$want 条，判据数没漂）"; return 0; }
  echo "  ⇒ 不符（期望 pass=$want fail=0 且 RESULT: PASS，坑 537）"; return 1; }

echo "== 1) 构建 verify（本批不动 src ⇒ 主工程不重建，工件沿用批 181 出货件）=="
build /home/zen/MiaoMeng/verify step185-build-verify.log || { echo "STEP185 ABORT verify 构建不过"; exit 1; }

echo "== 2) 152A 冒烟 ×3（pass=$WANT152）=="
for k in 1 2 3; do
  echo "  — 第 $k 趟"
  smoke 152A "$WANT152" || { echo "STEP185 ABORT 152A 第 $k 趟不达期望"; exit 1; }
done

echo "== 3) 处置口径点名（坑 562：主证是「等挂位再投」这段真在泵里，而不是改了行数）=="
sed -n '/#154 处置（批 182/,/procSent.store(1)/p' "$FACE" | head -26 | tee "$O/step185.fixes.txt"

echo "== 4) 静态图不退化（src 零改 ⇒ 与批 181 收盘件逐项相等）=="
run "cd $REC && python3 ../gate/gate.py --root ../../.. > facts.full.json" \
  || { echo "  ⇒ facts 重采失败，图读数不可信（坑 499）"; exit 1; }
python3 - "$O/facts.181base.json" "$REC/facts.full.json" <<'PY' || { echo "STEP185 图对照不过"; exit 1; }
import json,sys
a=json.load(open(sys.argv[1]));b=json.load(open(sys.argv[2]))
print("  批 181 收盘件：files=%d pkgs=%d edges=%d ｜ 本批现值：files=%d pkgs=%d edges=%d"%(
    a['files'],a['packages'],a['pkg_edges'],b['files'],b['packages'],b['pkg_edges']))
ma,mb=a['pkg_module'],b['pkg_module']
diff=[p for p in set(ma)|set(mb) if ma.get(p)!=mb.get(p)]
print("  包归属差异 %d 条%s"%(len(diff),(" 例:%s"%diff[:4]) if diff else ""))
assert not diff, "本批不该动包归属 ⇒ 混进了别的改动，先说清再跑"
assert a['pkg_edges']==b['pkg_edges'], "包边数变了（%d→%d）：本批 src 零改动，不该动图"%(a['pkg_edges'],b['pkg_edges'])
print("  ⇒ 图不退化（尺子没跟着被测物一起动）")
PY
cp -p "$O/facts.181base.json" "$REC/facts.181base.json" 2>/dev/null
run "cd $REC && python3 ../gate/mas.py" 2>&1 | tail -4 | tee "$O/mas185.log"
run "cd $REC && python3 ../gate/bound.py --against facts.181base.json" 2>&1 | tee -a "$O/mas185.log" | tail -8

echo "== 5) 静态门禁 facts + g1/g2/g3 =="
bash "$G/run_gate.sh" facts 185 2>&1 | tail -3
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

chown zen:zen "$O/g0"*.log "$O/step185"*.log "$O/mas185.log" "$O/facts.181base.json" 2>/dev/null
chown zen:zen "$REC/facts.full.json" "$REC/mas_cut.json" "$REC/bound.json" "$REC/facts.181base.json" 2>/dev/null
echo "STEP185: $([ "$bad" = 3 ] && echo OK || echo NEEDS-LOOK)  (全量合格轮 $bad/3，pass 期望 $WANT_FULL，本批零新面，+1 是前提断言)"
echo done
