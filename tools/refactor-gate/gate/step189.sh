#!/bin/bash
# 批 186 入树链（脚本号 = 批号 + 3 ⇒ 189）：#170 `ssh.cj` 持锁跨网络拨号处置的收盘腿。
#
# **形状与批 185 相反**：批 185 是"双零改动 + 改动全在台架"，本批是"产品树动一件 + 台架加三件"。
#   尺子别照抄（坑 588）——本腿的①是"src 改动集**恰为** src/adapter/outbound/ssh.cj"，
#   而不是"src 零改动"；verify 面仍须零改动（本批没加判据 ⇒ 面必须还是 40 条、分组还是 17/2/7/11/3）。
#
# 主证七条：
#   ① src 改动集恰为 ssh.cj（提交后重跑则改核 HEAD 形状，见下）；verify 面零改动；
#      注入痕（__nc188_/__nc189_/NC189）在产品树命中 0。
#   ② 台架 ↔ 仓内逐字节一致（坑 542）**13 件**：gate/judge/lex_strip/test_lex_strip/
#      teeth163-164-165/facts_guard/nc188.py+sh/nc189.py+sh/step189.sh。
#   ③ 面锚点不退化：185A 判据 40 条且分组 17/2/7/11/3、main.cj 挂了 tRealNest185。
#   ④ 哨兵链闭合且**恒等式随件核**：teeth163 7 / teeth164 10 / teeth165 11 全过、
#      test_lex_strip 19 用例 0 失败且反证臂变红、nc188.log 有 NC188: OK、nc189.log 有 NC189: OK。
#   ⑤ 基线自洽：50 键、ipc_total=0、**lockdial_total=1 且唯一残站落在 tunnel.cj（挂账 #106）**、
#      lock_total=730（#170 的"不靠加锁绕过"主张）、键集与 HEAD 收盘基线相同（只改值不改结构）。
#   ⑥ 静态图不退化：与 HEAD 收盘 facts.full.json 比，**只许** lockdial_* 与 lex_removed_ranges 动，
#      其余键逐值相等（files/packages/pkg_edges/包归属/边集零漂移）——把"改了 src 却没动图"钉成判定。
#   ⑦ 全量三轮 pass=$WANT_FULL fail=0，基数 15598 出自批 184 实测（估数前先 grep 上一批 full*.log）。
#
# 纪律：坑 435/563 开头等 NC/套跑/满载腿（busy 按进程组排自己人，坑 586）；坑 468/529 root 启动、
#      构建与跑测一律 zen 经 runuser；坑 469 只认 `cjpm build success` 恰 1；坑 499 前置不齐不许空跑记绿；
#      坑 528 归档不覆盖；坑 536 零字节读数 FATAL；坑 541 zen 可写/可硬链（root 改过产品树要 chown）；
#      坑 561/580 判定行 tee 落盘；坑 631 吃现成 facts 的件必须先证明"件与树同批"。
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
SRC170=src/adapter/outbound/ssh.cj
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
WANT185=${WANT185:-40}             # 本批不动面 ⇒ 仍是 17 marshal + 2 rawconfig + 7 premis + 11 provider + 3 chain
WANT_KEYS=${WANT_KEYS:-50}         # 键集与批 185 同（重定基线只改值，不加键）
WANT_LD=${WANT_LD:-1}              # #170 后唯一残站 = tunnel.cj（挂账 #106）
WANT_LOCK=${WANT_LOCK:-730}        # 处置靠"指针搬出锁"而非加锁，锁数必须一字不动
FULL_BASE=${FULL_BASE:-15598}      # 批 184 实测（out/g0.log 三轮逐轮 pass=15598 fail=0）
PLUS=${PLUS:-0}                    # 零新面 ⇒ 不增不减
WANT_FULL=${WANT_FULL:-$((FULL_BASE + PLUS))}
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

RID="r$(date +%Y%m%d%H%M%S)-$$"
mkdir -p "$O"
echo "$RID" > "$O/step189.rid"
DONE=0
trap 'rc=$?; [ "$DONE" = 1 ] || echo "STEP189: NEEDS-LOOK rid=$RID (异常退出 rc=$rc @$(date +%T)，判定行由 trap 兜底，坑 561/580)"' EXIT
exec > >(tee "$O/step189.log") 2>&1
[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
run "true" >/dev/null 2>&1 || { echo "FATAL runuser -u zen 通道不通（坑 529）"; exit 1; }
exec 9>/tmp/step189.lock
flock -n 9 || { echo "FATAL 已有另一条 step189 持锁 ⇒ 坑 435 不许并发"; exit 1; }
[ "$WANT_FULL" = "$((FULL_BASE + PLUS))" ] \
  || { echo "FATAL WANT_FULL=$WANT_FULL ≠ FULL_BASE($FULL_BASE)+PLUS($PLUS) ⇒ 别只覆盖结果数；要改口径就同时改基线与净增"; exit 1; }

MYPG=$(ps -o pgid= -p $$ | tr -d ' ')
busy(){ local p g; for p in $(pgrep -f "$1"); do g=$(ps -o pgid= -p "$p" 2>/dev/null | tr -d ' '); [ -z "$g" ] && continue; [ "$g" = "$MYPG" ] && continue; return 0; done; return 1; }
echo "== 0) 等 NC / 套跑 / 满载取证腿退出（坑 435/563）=="
nw=0
while busy 'run_gate\.sh g0$' || busy 'nc[a-z]*[0-9]+\.sh$' || busy 'step[0-9]+[a-z]*\.sh$' \
   || busy 'chain1[0-9][0-9]perf\.sh$' || busy 'load1[0-9a-z]*\.sh$' || busy 'quiet1[0-9]+\.sh$'; do
  sleep 15; nw=$((nw + 1))
  [ $((nw % 4)) -eq 0 ] && echo "  仍在等 $((nw * 15))s：占用者 $(pgrep -af 'run_gate\.sh g0$|nc[a-z]*[0-9]+\.sh$|step1[0-9]+.*\.sh$|load1.*\.sh$|quiet1.*\.sh$' | grep -v "$MYPG" | head -3 | tr '\n' ' ')"
done
echo "  前序已退出 $(date +%T)（等了 $((nw * 15))s）"

miss=""
# ---- ① 改动集恰为 ssh.cj + 面零改动 + 注入痕 ----
git -C "$REPO" rev-parse --verify HEAD >/dev/null 2>&1 \
  || { echo "FATAL $REPO 里 git 读不到 HEAD ⇒ 改动集尺是空转的（坑 588），不许继续"; exit 1; }
chS=$(git -C "$REPO" diff --name-only HEAD -- src | tr '\n' ' ')
if [ -z "${chS// }" ]; then
  # 本批已提交后再复跑：diff 自然为空 ⇒ 改核"HEAD 里的形状确实是处置后的"，否则这条尺就成了"提交即失守"。
  if git -C "$REPO" show "HEAD:$SRC170" 2>/dev/null | grep -q 'AtomicOptionReference'; then
    echo "  src 改动集=[] ⇒ 本批已提交，改核 HEAD 形状（含 AtomicOptionReference 无锁快路径）：OK"
  else
    miss="$miss src 改动集为空且 HEAD 的 $SRC170 里没有处置形状 ⇒ ①这条尺空转"
  fi
else
  [ "$chS" = "$SRC170 " ] \
    || miss="$miss src 改动集=[$chS] ≠ [$SRC170] ⇒ 本批只许动这一件（别的改动请另开批）"
  echo "  src 改动集=[$chS]（须恰为 $SRC170）"
fi
# zen 必须读得到、硬链得动：root 用编辑器改过产品树会把属主换成 root ⇒ cp -al 全线 Operation not permitted
ownS=$(stat -c '%U:%G' "$REPO/$SRC170")
[ "$ownS" = "zen:zen" ] || miss="$miss $SRC170 属主=$ownS ≠ zen:zen（坑 541：root 改过产品树，台架 cp -al 副本会崩）"
echo "  $SRC170 属主=$ownS"
chV=$(git -C "$REPO" diff --name-only HEAD -- tools | tr '\n' ' ')
echo "  tools 改动集=[$chV]"
if git -C /home/zen/MiaoMeng/verify rev-parse --verify HEAD >/dev/null 2>&1; then
  chF=$(git -C /home/zen/MiaoMeng/verify diff --name-only HEAD -- src | tr '\n' ' ')
  [ -z "$chF" ] || miss="$miss verify 面本批须零改动，实得 [$chF]"
  echo "  verify 树改动集=[$chF]（须空）"
else
  echo "  verify 非 git 仓 ⇒ 面退化为条数/分组锚点（见 ③）"
fi
nMark=$(grep -rl '__nc188_\|__nc189_\|NC189 诱饵' "$REPO/src" 2>/dev/null | wc -l)
echo "  注入痕命中文件数=$nMark（须 0；对照件只准动 cp -al 副本，坑 489/620）"
[ "$nMark" = 0 ] || miss="$miss 产品树里有注入痕残留 ⇒ 上一臂没还原干净"
# ---- ② 台架 ↔ 仓内逐字节一致（坑 542）----
n13=0
for f in gate.py judge.py lex_strip.py test_lex_strip.py teeth163.py teeth164.py teeth165.py \
         facts_guard.py nc188.py nc188.sh nc189.py nc189.sh step189.sh; do
  [ -s "$G/$f" ] || { miss="$miss 缺台架件 $f（坑 536）"; continue; }
  cmp -s "$G/$f" "$GG/$f" || miss="$miss $f 台架与仓内不一致（坑 542）"
  n13=$((n13 + 1))
done
echo "  台架↔仓内 $n13/13 件 cmp 完毕"
# ---- ③ 面锚点（本批没动面 ⇒ 必须与批 184/185 收盘同形）----
nChk=$(grep -c 'check("realnest185\.' "$FACE" 2>/dev/null)
echo "  185A 判据数=$nChk(须$WANT185)"
[ "$nChk" = "$WANT185" ] || miss="$miss 面判据数=$nChk ≠ $WANT185（本批不该动面）"
for grp in "marshal:17" "rawconfig:2" "premis:7" "provider:11" "chain:3"; do
  g=${grp%%:*}; want=${grp##*:}; got=$(grep -c "check(\"realnest185\.$g\." "$FACE")
  [ "$got" = "$want" ] || miss="$miss 组 $g 条数 $got ≠ $want（总数对上但分组漂 ⇒ 有一条被改组或漏登记）"
done
grep -q '^    tRealNest185()$' "$MAIN" 2>/dev/null || miss="$miss main.cj 全量面表未挂 tRealNest185"
# ---- ④ 哨兵链（恒等式随件核，坑 537/批 184 教训）----
sentinel(){   # sentinel <件名> <期望臂数>
  local nm=$1 want=$2 out line N P F
  out=$(run "cd $G && python3 $nm.py $O 2>&1")
  line=$(grep -oE '臂数 [0-9]+ 通过 [0-9]+ 失败 [0-9]+' <<<"$out" | tail -1)
  N=$(awk '{print $2}' <<<"$line"); P=$(awk '{print $4}' <<<"$line"); F=$(awk '{print $6}' <<<"$line")
  echo "  $nm: [$line] BAD行=$(grep -c '^\[BAD\]' <<<"$out") GUARD=$(grep -c '^\[GUARD\]' <<<"$out")"
  [ -n "$line" ] || { echo "    !! $nm 没打印臂数汇总 ⇒ 判定行缺失，不算绿"; return 1; }
  grep -q '^\[GUARD\]' <<<"$out" || { echo "    !! $nm 没跑采集件同批闸（坑 631）⇒ 臂账可能是旧树的"; return 1; }
  [ "$N" = "$want" ] && [ "$F" = 0 ] && [ "$P" = "$N" ] || { echo "    !! $nm 期望 $want 臂全过，实得 $line"; return 1; }
  return 0; }
sentinel teeth163 7 || miss="$miss teeth163 未闭合"
sentinel teeth164 10 || miss="$miss teeth164 未闭合"
sentinel teeth165 11 || miss="$miss teeth165 未闭合"
lx=$(run "cd $G && python3 test_lex_strip.py 2>&1")
echo "  lex_strip 自测: $(grep -E '用例|反证' <<<"$lx" | tr '\n' ' ')"
grep -qE '断言失败 0 条' <<<"$lx" || miss="$miss lex_strip 自测不是 0 失败"
grep -qE '反证臂按预期变红' <<<"$lx" || miss="$miss lex_strip 反证臂没变红 ⇒ 自测没牙"
# NC188 / NC189 必须先 OK（坑 499）：本腿不重跑 NC，只认已落盘的读数
for lg in nc188 nc189; do
  [ -s "$O/$lg.log" ] || { miss="$miss 缺 $O/$lg.log（坑 536）"; continue; }
  grep -q "^$(tr a-z A-Z <<<"$lg"): OK" "$O/$lg.log" || miss="$miss $lg.log 无 $(tr a-z A-Z <<<"$lg"): OK ⇒ 反向对照没闭合，本腿不算（坑 499）"
done
# ---- ⑤ 基线自洽 ----
[ -s "$O/baseline.json.pre189" ] || miss="$miss 缺重定前的基线 $O/baseline.json.pre189 ⇒ 变动键没有对照物（坑 536）"
[ -s "$O/facts.189.ld.json" ] || miss="$miss 缺现采件 $O/facts.189.ld.json ⇒ 并账键没处逐值核对（坑 631）"
python3 - "$O/baseline.json" "$WANT_KEYS" "$WANT_LD" "$WANT_LOCK" "$REPO" "$O/baseline.json.pre189" "$O/facts.189.ld.json" <<'PY' || miss="$miss 基线键账不符"
import json, subprocess, sys
b = json.load(open(sys.argv[1]))
want, want_ld, want_lock = int(sys.argv[2]), int(sys.argv[3]), int(sys.argv[4])
need = ["ctl_side", "ipc_total", "ipc_sites", "ipc_by_file", "ipc_pattern",
        "lockdial_sites", "lockdial_total", "lockdial_map", "lockdial_by_file", "lockdial_pattern"]
lack = [k for k in need if k not in b]
print(f"  baseline 键数={len(b)}(须{want}) 新键缺失={lack} ipc_total={b.get('ipc_total')} "
      f"lockdial_total={b.get('lockdial_total')} lockdial_sites={b.get('lockdial_sites')} "
      f"lock_total={b.get('lock_total')}")
assert len(b) == want, f"键数 {len(b)} ≠ {want} ⇒ 重定基线只许改值，不许加/删哨兵键"
assert not lack, f"缺新键 {lack}"
assert b["ipc_total"] == 0, "R3 基线起账值与 #164 记录不符"
assert b["lockdial_total"] == want_ld, f"lockdial_total={b['lockdial_total']} ≠ {want_ld} ⇒ #170 的账没落进基线"
assert len(b["lockdial_map"]) == want_ld, "lockdial_map 键数与 total 不符"
assert all(s.startswith("src/tunnel/tunnel.cj:") for s in b["lockdial_sites"]), \
    f"残站不在 tunnel.cj（挂账 #106 该留在那儿）：{b['lockdial_sites']}"
assert b["lock_total"] == want_lock, f"lock_total={b['lock_total']} ≠ {want_lock} ⇒ #170 说'不靠加锁绕过'，这条必须一字不动"
# 尺子对照分两把，别混（实测，坑 631 的变体）：
#   键集/键序 → HEAD:records/baseline.json（证明"重定基线"是改值而不是换尺子）；
#   变动键   → out/baseline.json.pre189。但 pre189 **不是纯现树尺**：它是批 183 收盘的
#     旧尺（head e927c46 / 475 件）上追加哨兵新键的混合品，所以除 #170 的账以外，
#     还会带出批 174–178 攒下的树漂移（files 475→481、pkg_edges 793→789、
#     fqn_vector_verify_coverage 因批 179 的 182A 面变了…）。
#   处置：把这些"并账"键单独放行，但**要求每一个都与现采 facts 逐值相等**——
#     这样"整尺刷到现树"是有出处的读数，而不是有人顺手放宽；同时用 git 实测
#     证 files 的 +6 恰等于 e927c46..cf122cf 新增的 .cj 件数（漂移可归因）。
old = json.loads(subprocess.run(["git", "-C", sys.argv[5], "show",
                                 "HEAD:tools/refactor-gate/records/baseline.json"],
                                capture_output=True, text=True).stdout)
assert list(old) == list(b), "基线键序/键集变了（本批口径是只改值）"
prev = json.load(open(sys.argv[6]))
f = json.load(open(sys.argv[7]))
core = {"head", "lockdial_sites", "lockdial_total", "lockdial_map", "lockdial_by_file"}
# 并账白名单：只许是"树变大/边变少/覆盖面变厚"这类有批次的漂移，锁账与 IPC 账不在其内
MERGE = {"files", "lines", "pkg_edges", "pkg_edge_list", "module_edges",
         "array_index_writes_sites", "fqn_vector_verify_coverage", "factory_cases"}
ch = [k for k in b if prev.get(k) != b[k]]
extra = [k for k in ch if k not in core]
print(f"  与 pre189 尺（head {str(prev.get('head'))[:9]}）相比变动 {len(ch)} 键："
      f"本批账 {sorted(set(ch) & core)} / 并账 {sorted(extra)}")
assert set(extra) <= MERGE, f"并账键越白名单（可能有未点名的放宽）：{sorted(set(extra) - MERGE)}"
notsame = [k for k in extra if b[k] != f.get(k)]
assert not notsame, f"并账键与现采 facts 不同值 ⇒ 是手改不是重采：{notsame}"
pinned = [k for k in ("lock_total", "ipc_total", "ctl_side", "boundary_violations")
          if prev.get(k) != b.get(k)]
assert not pinned, f"锁账/IPC 账/控制面被顺手动了：{[(k, prev.get(k), b.get(k)) for k in pinned]}"
assert prev["lockdial_total"] == 2 and b["lockdial_total"] == 1, \
    f"重定基线方向不对：{prev['lockdial_total']} -> {b['lockdial_total']}（须 2 -> 1）"
d = subprocess.run(["git", "-C", sys.argv[5], "diff", "--name-status",
                    f"{prev['head']}..{b['head']}", "--", "src"], capture_output=True, text=True).stdout
added = len([l for l in d.splitlines() if l.startswith("A") and l.endswith(".cj")])
print(f"  files {prev['files']} -> {b['files']}（差 {b['files'] - prev['files']}）"
      f" vs {str(prev['head'])[:7]}..{str(b['head'])[:7]} 实测新增 .cj {added} 件")
assert b["files"] - prev["files"] == added, \
    f"件数漂移解释不了：基线差 {b['files'] - prev['files']}、git 实测 {added} ⇒ 要么尺子来路不明，要么采了另一棵树"
print(f"  ⇒ 键序未换（50 键）、本批只动 lockdial_*、并账 {len(extra)} 键全部与现采同值、"
      f"件数漂移可由 git 归因、锁账/IPC 账一字未动")
PY
# ---- 前置齐了才许继续 ----
if [ -n "$miss" ]; then
  echo "STEP189 ABORT：前置未就绪 ⇒$miss"
  echo "  未执行全量套跑，不得记绿（坑 499）"
  exit 1
fi
echo "  前置点名通过（改动集恰为 $SRC170 + 面零改 + 13 件一致 + 面 40 且分组 17/2/7/11/3 + 哨兵链 7/10/11 闭合 + NC188/NC189 OK + 基线 $WANT_KEYS 键自洽）"
run "test -w $O" || { echo "STEP189 ABORT：$O zen 侧不可写（坑 541）"; exit 1; }

build(){ local n; n=$(run "cd $1 && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' > $O/$2; grep -c 'cjpm build success' $O/$2")
  [ "$n" = 1 ] || { echo "BUILD-FAIL（success 标记数=$n，须恰为 1，坑 469；全文 $O/$2）"
                    grep -E 'error|ERROR|Killed|No space' "$O/$2" | tail -6 | sed 's/^/    /'; return 1; }
  echo "  构建 OK（$1）"; }

echo "== 1) 重建主工程 + verify（本批真改了 src，构建不过就没有下面的账）=="
build "$REPO" step189-build-core.log || { echo "STEP189 ABORT 主工程构建不过"; exit 1; }
build /home/zen/MiaoMeng/verify step189-build-verify.log || { echo "STEP189 ABORT verify 构建不过"; exit 1; }

echo "== 2) 静态图不退化（改了 src ⇒ 只许 lockdial_* / lex_removed_ranges 动）=="
git -C "$REPO" show HEAD:tools/refactor-gate/records/facts.full.json > "$O/facts.188base.json" 2>/dev/null \
  || { echo "STEP189 ABORT 取不到 HEAD 的 facts.full.json ⇒ 图不退化的对照断了（坑 536）"; exit 1; }
[ -s "$O/facts.188base.json" ] || { echo "STEP189 ABORT facts.188base.json 零字节"; exit 1; }
run "cd $REC && python3 ../gate/gate.py --root ../../.. > facts.full.json" \
  || { echo "STEP189 ABORT facts 重采失败 ⇒ 图读数不可信（坑 499）"; exit 1; }
[ -s "$REC/facts.full.json" ] || { echo "STEP189 ABORT 重采的 facts.full.json 零字节（坑 536）"; exit 1; }
python3 - "$O/facts.188base.json" "$REC/facts.full.json" "$REPO" <<'PY' || { echo "STEP189 ABORT：静态图出现未登记漂移"; exit 1; }
import json, sys
a, b = json.load(open(sys.argv[1])), json.load(open(sys.argv[2]))
print("  收盘件：files=%d pkgs=%d edges=%d lock=%d ｜ 本批现值：files=%d pkgs=%d edges=%d lock=%d" % (
    a['files'], a['packages'], a['pkg_edges'], a['lock_total'],
    b['files'], b['packages'], b['pkg_edges'], b['lock_total']))
# 结构面（件数/包数/边集/归属/锁账）必须零漂移：#170 只搬指针，不该动图
for k in ('files', 'packages', 'pkg_edges', 'lock_total'):
    assert a[k] == b[k], "%s 变了（%s→%s）：本批只搬锁内外，不该动结构" % (k, a[k], b[k])
ma, mb = a['pkg_module'], b['pkg_module']
diff = [p for p in set(ma) | set(mb) if ma.get(p) != mb.get(p)]
print("  包归属差异 %d 条%s" % (len(diff), (" 例:%s" % diff[:4]) if diff else ""))
assert not diff, "包归属不该有任何漂移"
ea = set(map(tuple, a['pkg_edge_list'])); eb = set(map(tuple, b['pkg_edge_list']))
print("  边差 少%d 多%d" % (len(ea - eb), len(eb - ea)))
assert ea == eb, "import 边集变了（本批不该改 import 方向）"
# 允许动的键：head（提交点前移）+ lockdial_*（处置本身）+ lex_removed_ranges（注释变多，
# 随之上升）+ lines（改了 src 必然动，但要能用 git numstat 的净增**逐字节对上**才放行）。
allow = {'head', 'lockdial_sites', 'lockdial_total', 'lockdial_map', 'lockdial_by_file',
         'lex_removed_ranges', 'lines'}
ch = {k: (a.get(k), b.get(k)) for k in set(a) | set(b) if a.get(k) != b.get(k)}
print("  变动键 %s" % sorted(ch))
assert set(ch) <= allow, "超出允许面的键：%s" % sorted(set(ch) - allow)
# 方向判据直接读 a/b，不读 ch：值没变时 ch 里根本没这个键，拿 KeyError 当"没生效"的信号
# 是崩而不是判（反证实测），读现值才既干净又说得清。
assert b['lockdial_total'] < a['lockdial_total'], \
    "lockdial_total %s→%s 没降 ⇒ 处置没生效，本批不该记绿" % (a['lockdial_total'], b['lockdial_total'])
assert b['lex_removed_ranges'] >= a['lex_removed_ranges'], \
    "注释段数 %s→%s 下降 ⇒ 剥离面缩水，须单独立账" % (a['lex_removed_ranges'], b['lex_removed_ranges'])
# lines 白放行不等于放过：净增必须与 git numstat 逐行对上（对不上说明改了没点名的件）
import subprocess
ns = subprocess.run(["git", "-C", sys.argv[3], "diff", "--numstat", "HEAD", "--", "src"],
                    capture_output=True, text=True).stdout.split("\n")
rows = [(int(l.split("\t")[0]), int(l.split("\t")[1]), l.split("\t")[2]) for l in ns if l.strip()]
net = sum(p - m for p, m, _ in rows)
print("  numstat：%s ｜ 净增 %+d vs facts.lines 净增 %+d" %
      ([f"{f}:+{p}/-{m}" for p, m, f in rows], net, b['lines'] - a['lines']))
assert len(rows) == 1 and net == b['lines'] - a['lines'], \
    "src 改动集或行数净增与 facts 对不上 ⇒ 有没点名的件被动过"
print("  ⇒ 图不退化，且 lockdial_total %s→%s、lex_removed_ranges %s→%s 都在账上" % (
    a['lockdial_total'], b['lockdial_total'], a['lex_removed_ranges'], b['lex_removed_ranges']))
PY
run "cd $REC && python3 ../gate/mas.py" 2>&1 | tail -4 | tee "$O/mas189.log"
run "cd $REC && python3 ../gate/bound.py --against facts.188base.json" 2>&1 | tee -a "$O/mas189.log" | tail -8

echo "== 3) 静态门禁 facts + g1/g2/g3 + legs all =="
bash "$G/run_gate.sh" facts 189 2>&1 | tail -3; rcF=${PIPESTATUS[0]}
bash "$G/run_gate.sh" check g1,g2,g3 2>&1 | tail -14; rcG=${PIPESTATUS[0]}
echo "  门禁退出码：facts=$rcF check(g1,g2,g3)=$rcG（两者须 0）"
[ "$rcF" = 0 ] || { echo "STEP189 ABORT：facts 采集失败（退出码 $rcF），不得带着旧 facts 跑判定"; exit 1; }
[ "$rcG" = 0 ] || { echo "STEP189 ABORT：g1/g2/g3 相对 baseline 变红（退出码 $rcG）⇒ 先看红项再谈入树"; exit 1; }
# 坑 631：run_gate 现采的 facts.189.json 与台架留存的 facts.189.ld.json 必须逐键相同，
#          否则说明"哨兵链读的树"和"入树腿判的树"不是同一批。
run "cd $G && python3 facts_guard.py $REPO $O/facts.189.ld.json" 2>&1 | tail -2
cmp -s "$O/facts.189.json" "$O/facts.189.ld.json" \
  || { echo "STEP189 ABORT：run_gate 现采与哨兵链用的采集件不同（坑 631）"; exit 1; }
echo "  采集件两路同批：facts.189.json == facts.189.ld.json"
run "cd $G && python3 judge.py --facts $G/out/facts.189.json --baseline $O/baseline.json --legs all" 2>&1 \
  | tail -2 | tee "$O/step189.legsall.txt"
grep -q 'VERDICT: GREEN' "$O/step189.legsall.txt" || { echo "STEP189 ABORT legs=all 不是 GREEN"; exit 1; }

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
# 防串味（承 step187/188 §5）：§4 是 **cp** 归档，旧 g0.log 仍在原位 ⇒ 判定前 mv 摘走，并核 run_gate 退出码。
[ -f "$O/g0.log" ] && mv -f "$O/g0.log" "$O/g0.log.pre189"
bash "$G/run_gate.sh" g0 2>&1 | tail -8; rc0=${PIPESTATUS[0]}
[ "$rc0" = 0 ] || { echo "STEP189 ABORT：run_gate.sh g0 退出码 $rc0 ⇒ 不许拿旧读数判绿"; exit 1; }
[ -s "$O/g0.log" ] || { echo "STEP189 ABORT：g0 退出码 0 但 $O/g0.log 缺失/零字节（坑 536）"; exit 1; }
grep -E '^round' "$O/g0.log" | tail -3
bad=$(grep -cE "^round[0-9]+ rc=0 exc=0 pass=$WANT_FULL fail=0" "$O/g0.log")

chown zen:zen "$O/g0"*.log "$O/step189"*.log "$O/mas189.log" "$O/facts.188base.json" 2>/dev/null
chown zen:zen "$REC/facts.full.json" "$REC/mas_cut.json" "$REC/bound.json" 2>/dev/null
echo "STEP189: $([ "$bad" = 3 ] && echo OK || echo NEEDS-LOOK) rid=$RID  (全量合格轮 $bad/3，pass 期望 $WANT_FULL=基数 $FULL_BASE + 净增 $PLUS)"
DONE=1
echo done
