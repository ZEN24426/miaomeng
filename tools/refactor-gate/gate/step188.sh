#!/bin/bash
# 批 185 入树链（脚本号 = 批号 + 3 ⇒ 188）：#161 词法探针 → #163 R2 边权棘轮 → #164 R3 S_ipc
# → #165 S_lockdial + 口径统一 → #166 NC188 三臂反向对照 的收盘腿。
#
# **形状是"零改动 src + 零改动 verify 面，改动全在 tools/refactor-gate"**——尺子别抄错（坑 588）：
#   批 184 的 ① 是"src 零改动"，批 183 的 ① 是"改动集恰等于 yaml.cj"；本批两条都要跑，
#   还要多一条 **verify 面零改动**（本批没加判据 ⇒ 面必须仍是 40 条、分组仍是 17/2/7/11/3）。
#   漏了这条的后果：面被人顺手改过而全量 pass 不变（新增一条删一条正好抵消），本腿看不见。
#
# 主证六条：
#   ① 产品树 src 对 HEAD 零差异；verify 面件对 HEAD 零差异；注入痕（__nc188_/NC-188-）在产品树命中 0。
#   ② 台架 ↔ 仓内件逐字节一致（坑 542）：gate.py / judge.py / lex_strip.py / test_lex_strip.py /
#      teeth163-164-165.py / nc188.py / nc188.sh / step188.sh，少一件或不等即中止。
#   ③ 哨兵链全绿且**恒等式随件核**（批 184 的教训：pass+fail==N 才是合格判据）：
#      test_lex_strip 19 用例 / teeth163 7 / teeth164 10 / teeth165 11 / nc188 10，且 nc188.log 有 NC188: OK。
#   ④ 基线自洽：out/baseline.json 键数 = $WANT_KEYS（批 185 起 50）且 10 个新键齐、
#      judge --legs all 真树 VERDICT: GREEN red=0。
#   ⑤ 静态图不退化：重采 facts 与 HEAD 收盘件 files/packages/pkg_edges 逐值相等 + 包归属零漂移。
#   ⑥ 全量三轮 pass=$WANT_FULL fail=0。基数 15598 的出处是**批 184 实测**（out/g0.log 三轮），不是记忆值；
#      PLUS=0（本批零新面）⇒ 若有人在本批顺手加了判据，这条会把他逼出来。
#
# 纪律：坑 435/563 开头等套跑/NC/满载腿（busy 按进程组排自己人，坑 586）；坑 468/529 root 启动、
#      构建与跑测一律 zen 经 runuser；坑 469 只认 `cjpm build success` 恰 1；坑 499 前置不齐不许空跑记绿；
#      坑 528 归档不覆盖；坑 536 零字节读数 FATAL；坑 541 zen 可写；坑 561/580 判定行 tee 落盘。
set -u
export LC_ALL=C
G=${G:-/home/zen/cjtmp/gate}
O=$G/out
REPO=${REPO:-/home/zen/MiaoMeng/miaomeng}
S=/home/zen/MiaoMeng/verify/src
REC=$REPO/tools/refactor-gate/records
GG=$REPO/tools/refactor-gate/gate
FACE=$S/t_realnest185.cj
MAIN=$S/main.cj
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
WANT185=${WANT185:-40}             # 面未动 ⇒ 仍是 17 marshal + 2 rawconfig + 7 premis + 11 provider + 3 chain
WANT_KEYS=${WANT_KEYS:-50}         # 批 185 #164/#165 起账：ipc_* 5 + lockdial_* 5（含 ctl_side 共 +10）
FULL_BASE=${FULL_BASE:-15598}      # 批 184 实测（out/g0.log 三轮逐轮 pass=15598 fail=0）
PLUS=${PLUS:-0}                    # 本批零新面、零 src 改动 ⇒ 不增不减
WANT_FULL=${WANT_FULL:-$((FULL_BASE + PLUS))}
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

RID="r$(date +%Y%m%d%H%M%S)-$$"
mkdir -p "$O"
echo "$RID" > "$O/step188.rid"
DONE=0
trap 'rc=$?; [ "$DONE" = 1 ] || echo "STEP188: NEEDS-LOOK rid=$RID (异常退出 rc=$rc @$(date +%T)，判定行由 trap 兜底，坑 561/580)"' EXIT
exec > >(tee "$O/step188.log") 2>&1
[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
run "true" >/dev/null 2>&1 || { echo "FATAL runuser -u zen 通道不通（坑 529）"; exit 1; }
exec 9>/tmp/step188.lock
flock -n 9 || { echo "FATAL 已有另一条 step188 持锁 ⇒ 坑 435 不许并发"; exit 1; }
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
# ---- ① 双零改动 + 注入痕 ----
git -C "$REPO" rev-parse --verify HEAD >/dev/null 2>&1 \
  || { echo "FATAL $REPO 里 git 读不到 HEAD ⇒ 零改动尺是空转的（坑 588），不许继续"; exit 1; }
chS=$(git -C "$REPO" diff --name-only HEAD -- src | tr '\n' ' ')
[ -z "$chS" ] || miss="$miss 本批产品树须零改动，实得 [$chS]（要动 src 是 #170 的工单，不是本腿）"
chV=$(git -C "$REPO" diff --name-only HEAD -- tools 2>/dev/null | wc -l)
echo "  src 改动集=[$chS]（须空）  tools 改动行数=$chV（本批全在这里）"
# verify 树是不是 git 仓，决定第②条尺用 diff 还是"条数+分组"锚点
if git -C /home/zen/MiaoMeng/verify rev-parse --verify HEAD >/dev/null 2>&1; then
  chF=$(git -C /home/zen/MiaoMeng/verify diff --name-only HEAD -- src | tr '\n' ' ')
  [ -z "$chF" ] || miss="$miss verify 面本批须零改动，实得 [$chF]"
  echo "  verify 树改动集=[$chF]（须空）"
else
  echo "  verify 非 git 仓 ⇒ 面退化为条数/分组锚点（见 ③）"
fi
nMark=$(grep -rl '__nc188_\|NC-188-' "$REPO/src" 2>/dev/null | wc -l)
echo "  注入痕命中文件数=$nMark（须 0；对照件只准动 cp -al 副本，坑 489/620）"
[ "$nMark" = 0 ] || miss="$miss 产品树里有注入痕残留 ⇒ 上一臂没还原干净"
# ---- ② 台架 ↔ 仓内逐字节一致（坑 542）----
for f in gate.py judge.py lex_strip.py test_lex_strip.py teeth163.py teeth164.py teeth165.py nc188.py nc188.sh step188.sh; do
  [ -s "$G/$f" ] || { miss="$miss 缺台架件 $f"; continue; }
  cmp -s "$G/$f" "$GG/$f" || miss="$miss $f 台架与仓内不一致（坑 542）"
done
echo "  台架↔仓内 10 件 cmp 完毕"
# ---- ③ 面锚点（本批没动面 ⇒ 必须与批 184 收盘同形）----
nChk=$(grep -c 'check("realnest185\.' "$FACE" 2>/dev/null)
echo "  185A 判据数=$nChk(须$WANT185)"
[ "$nChk" = "$WANT185" ] || miss="$miss 面判据数=$nChk ≠ $WANT185（本批不该动面）"
for grp in "marshal:17" "rawconfig:2" "premis:7" "provider:11" "chain:3"; do
  g=${grp%%:*}; want=${grp##*:}; got=$(grep -c "check(\"realnest185\.$g\." "$FACE")
  [ "$got" = "$want" ] || miss="$miss 组 $g 条数 $got ≠ $want（总数对上但分组漂 ⇒ 有一条被改组或漏登记）"
done
grep -q '^    tRealNest185()$' "$MAIN" 2>/dev/null || miss="$miss main.cj 全量面表未挂 tRealNest185"
# ---- ④ 哨兵链（恒等式随件核，坑 537/批 184 教训）----
sentinel(){   # sentinel <件名> <期望臂数> <附加 grep>
  local nm=$1 want=$2 out line N P F
  out=$(run "cd $G && python3 $nm.py $O 2>&1")
  line=$(grep -oE '臂数 [0-9]+ 通过 [0-9]+ 失败 [0-9]+' <<<"$out" | tail -1)
  N=$(awk '{print $2}' <<<"$line"); P=$(awk '{print $4}' <<<"$line"); F=$(awk '{print $6}' <<<"$line")
  echo "  $nm: [$line] BAD行=$(grep -c '^\[BAD\]' <<<"$out")"
  [ -n "$line" ] || { echo "    !! $nm 没打印臂数汇总 ⇒ 判定行缺失，不算绿"; return 1; }
  [ "$N" = "$want" ] && [ "$F" = 0 ] && [ "$P" = "$N" ] || { echo "    !! $nm 期望 $want 臂全过，实得 $line"; return 1; }
  return 0; }
sentinel teeth163 7 || miss="$miss teeth163 未闭合"
sentinel teeth164 10 || miss="$miss teeth164 未闭合"
sentinel teeth165 11 || miss="$miss teeth165 未闭合"
lx=$(run "cd $G && python3 test_lex_strip.py 2>&1")
echo "  lex_strip 自测: $(grep -E '用例|反证' <<<"$lx" | tr '\n' ' ')"
grep -qE '断言失败 0 条' <<<"$lx" || miss="$miss lex_strip 自测不是 0 失败"
grep -qE '反证臂按预期变红' <<<"$lx" || miss="$miss lex_strip 反证臂没变红 ⇒ 自测没牙"
# NC188 必须先 OK（坑 499）：本腿不重跑 NC，只认已落盘的读数
[ -s "$O/nc188.log" ] || miss="$miss 缺 $O/nc188.log（坑 536）"
grep -q '^NC188: OK' "$O/nc188.log" 2>/dev/null || miss="$miss nc188.log 无 NC188: OK ⇒ 三臂反向对照没闭合，本腿不算（坑 499）"
# ---- ⑤ 基线自洽 ----
python3 - "$O/baseline.json" "$WANT_KEYS" <<'PY' || miss="$miss 基线键账不符"
import json, sys
b = json.load(open(sys.argv[1]))
want = int(sys.argv[2])
need = ["ctl_side", "ipc_total", "ipc_sites", "ipc_by_file", "ipc_pattern",
        "lockdial_sites", "lockdial_total", "lockdial_map", "lockdial_by_file", "lockdial_pattern"]
lack = [k for k in need if k not in b]
print(f"  baseline 键数={len(b)}(须{want}) 新键缺失={lack} ipc_total={b.get('ipc_total')} "
      f"lockdial_total={b.get('lockdial_total')} lockdial_map 键数={len(b.get('lockdial_map', {}))}")
assert len(b) == want, f"键数 {len(b)} ≠ {want} ⇒ 有人加/删了哨兵键却没同步本腿口径"
assert not lack, f"缺新键 {lack}"
assert b["ipc_total"] == 0 and b["lockdial_total"] == 2, "基线起账值与 #164/#165 记录不符"
PY
# ---- 前置齐了才许继续 ----
if [ -n "$miss" ]; then
  echo "STEP188 ABORT：前置未就绪 ⇒$miss"
  echo "  未执行全量套跑，不得记绿（坑 499）"
  exit 1
fi
echo "  前置点名通过（双零改动 + 10 件一致 + 面 40 且分组 17/2/7/11/3 + 哨兵链 7/10/11 全闭合 + NC188 OK + 基线 50 键自洽）"
run "test -w $O" || { echo "STEP188 ABORT：$O zen 侧不可写（坑 541）"; exit 1; }

build(){ local n; n=$(run "cd $1 && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' > $O/$2; grep -c 'cjpm build success' $O/$2")
  [ "$n" = 1 ] || { echo "BUILD-FAIL（success 标记数=$n，须恰为 1，坑 469；全文 $O/$2）"
                    grep -E 'error|ERROR|Killed|No space' "$O/$2" | tail -6 | sed 's/^/    /'; return 1; }
  echo "  构建 OK（$1）"; }

echo "== 1) 重建主工程 + verify（src 虽零改动，仍要保证链的是当前态而不是上一批残留，坑 469/536）=="
build "$REPO" step188-build-core.log || { echo "STEP188 ABORT 主工程构建不过"; exit 1; }
build /home/zen/MiaoMeng/verify step188-build-verify.log || { echo "STEP188 ABORT verify 构建不过"; exit 1; }

echo "== 2) 静态图不退化（src 零改动 ⇒ 与 HEAD 收盘件逐项相等）=="
git -C "$REPO" show HEAD:tools/refactor-gate/records/facts.full.json > "$O/facts.187base.json" 2>/dev/null \
  || { echo "STEP188 ABORT 取不到 HEAD 的 facts.full.json ⇒ 图不退化的对照断了（坑 536）"; exit 1; }
[ -s "$O/facts.187base.json" ] || { echo "STEP188 ABORT facts.187base.json 零字节"; exit 1; }
run "cd $REC && python3 ../gate/gate.py --root ../../.. > facts.full.json" \
  || { echo "STEP188 ABORT facts 重采失败 ⇒ 图读数不可信（坑 499）"; exit 1; }
[ -s "$REC/facts.full.json" ] || { echo "STEP188 ABORT 重采的 facts.full.json 零字节（坑 536）"; exit 1; }
python3 - "$O/facts.187base.json" "$REC/facts.full.json" <<'PY' || { echo "STEP188 ABORT：静态图退化（src 零改动却量出不同）"; exit 1; }
import json, sys
a, b = json.load(open(sys.argv[1])), json.load(open(sys.argv[2]))
print("  收盘件：files=%d pkgs=%d edges=%d ｜ 本批现值：files=%d pkgs=%d edges=%d" % (
    a['files'], a['packages'], a['pkg_edges'], b['files'], b['packages'], b['pkg_edges']))
for k in ('files', 'packages', 'pkg_edges'):
    assert a[k] == b[k], "%s 变了（%s→%s）：本批只动台架件，不该动产品树结构" % (k, a[k], b[k])
ma, mb = a['pkg_module'], b['pkg_module']
diff = [p for p in set(ma) | set(mb) if ma.get(p) != mb.get(p)]
print("  包归属差异 %d 条%s" % (len(diff), (" 例:%s" % diff[:4]) if diff else ""))
assert not diff, "src 零改动 ⇒ 包归属不该有任何漂移"
# 新键必须真的在现值里（否则"图没退化"是把"没采到"当"没变"）
for k in ('ipc_total', 'lockdial_total', 'ctl_side'):
    assert k in b, "现值缺 %s ⇒ 用的是旧采集件" % k
print("  ⇒ 图不退化且新键在账（ipc_total=%s lockdial_total=%s）" % (b['ipc_total'], b['lockdial_total']))
PY
run "cd $REC && python3 ../gate/mas.py" 2>&1 | tail -4 | tee "$O/mas188.log"
run "cd $REC && python3 ../gate/bound.py --against facts.187base.json" 2>&1 | tee -a "$O/mas188.log" | tail -8

echo "== 3) 静态门禁 facts + g1/g2/g3 + legs all =="
bash "$G/run_gate.sh" facts 188 2>&1 | tail -3; rcF=${PIPESTATUS[0]}
bash "$G/run_gate.sh" check g1,g2,g3 2>&1 | tail -14; rcG=${PIPESTATUS[0]}
echo "  门禁退出码：facts=$rcF check(g1,g2,g3)=$rcG（两者须 0）"
[ "$rcF" = 0 ] || { echo "STEP188 ABORT：facts 采集失败（退出码 $rcF），不得带着旧 facts 跑判定"; exit 1; }
[ "$rcG" = 0 ] || { echo "STEP188 ABORT：g1/g2/g3 相对 baseline 变红（退出码 $rcG）⇒ 先看红项再谈入树"; exit 1; }
run "cd $G && python3 judge.py --facts $G/out/facts.188.json --baseline $O/baseline.json --legs all" 2>&1 \
  | tail -2 | tee "$O/step188.legsall.txt"
grep -q 'VERDICT: GREEN' "$O/step188.legsall.txt" || { echo "STEP188 ABORT legs=all 不是 GREEN"; exit 1; }

echo "== 4) 归档上一批 g0 读数（按实测 pass 数命名，绝不覆盖，坑 528）=="
for f in g0.log g0_r1.log g0_r2.log g0_r3.log g0_build.log; do
  [ -f "$O/$f" ] || continue
  n=$(grep -oE 'pass=[0-9]+' "$O/$f" | tail -1 | cut -d= -f2)
  tgt="${O}/${f%.log}.${n:-nonum}.log"
  [ "$tgt" = "$O/$f" ] && continue
  if [ -e "$tgt" ]; then echo "  SKIP $f -> $(basename "$tgt")（归档已存在）"
  else cp -p "$O/$f" "$tgt"; echo "  归档 $f -> $(basename "$tgt")"; fi
done

echo "== 5) 全量三轮（期望 pass=$WANT_FULL/轮 = 基数 $FULL_BASE + 净增 $PLUS）=="
# 防串味（承 step187 §7）：§4 是 **cp** 归档，旧 g0.log 仍在原位 ⇒ 判定前 mv 摘走，并核 run_gate 退出码。
[ -f "$O/g0.log" ] && mv -f "$O/g0.log" "$O/g0.log.pre188"
bash "$G/run_gate.sh" g0 2>&1 | tail -8; rc0=${PIPESTATUS[0]}
[ "$rc0" = 0 ] || { echo "STEP188 ABORT：run_gate.sh g0 退出码 $rc0 ⇒ 不许拿旧读数判绿"; exit 1; }
[ -s "$O/g0.log" ] || { echo "STEP188 ABORT：g0 退出码 0 但 $O/g0.log 缺失/零字节（坑 536）"; exit 1; }
grep -E '^round' "$O/g0.log" | tail -3
bad=$(grep -cE "^round[0-9]+ rc=0 exc=0 pass=$WANT_FULL fail=0" "$O/g0.log")

chown zen:zen "$O/g0"*.log "$O/step188"*.log "$O/mas188.log" "$O/facts.187base.json" 2>/dev/null
chown zen:zen "$REC/facts.full.json" "$REC/mas_cut.json" "$REC/bound.json" "$REC/facts.187base.json" 2>/dev/null
echo "STEP188: $([ "$bad" = 3 ] && echo OK || echo NEEDS-LOOK) rid=$RID  (全量合格轮 $bad/3，pass 期望 $WANT_FULL=基数 $FULL_BASE + 净增 $PLUS)"
DONE=1
echo done
