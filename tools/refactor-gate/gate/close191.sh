#!/bin/bash
# 批 188 收盘腿（脚本号 = 批号 + 3 ⇒ 191）：链前置 → 改动集双尺 → NC191/190/188 读数复查 → 基线方向性 →
#                两旧面 sha 不换 + 新面 35 条六组 → 树指纹 23 条起点（仅 main.cj 漂离须可归因）+ 新登一件 →
#                全量/冒烟读数 → 工件起点自证 → 台架↔仓内逐字节对拍（件数由 §8 现计，勿写死）→ 反引号哨兵。
#
# 形状照 close190（动了 src + 加一面那一类），但**四处尺子必须换**（坑 588：照抄上一批就是空转）：
#   1) 面侧：本批同样"加一面"，但旧面变成**两件**（185A + 189A）都不许漂；新面从"26 条八组"换成
#      "35 条六组 3/12/4/5/7/4 + 发布点专属臂/面侧臂点名"——点名清单不是装饰，它正是 teeth190a 八臂的落点
#      （票 25 补牙：三张表各加逐键 parity lookup、读侧组加探针存活两位、代际位取点后移 ⇒ 面由 30→35）。
#   2) 站点账方向：批 187 验的是 1 -> 0（处置让站点清零）。本批**没有处置**，S_lockdial 必须 0 -> 0，
#      方向判据若照抄"下降"就会把"没动"演成 ABORT；反过来只写 "==0" 又是恒绿 ⇒ 本腿靠 nc191 的 B 臂
#      （在新写的锁内块里注入拨号 ⇒ 必须 0->1）给这把尺补牙（坑 638）。
#   3) NC 腿的"牙串"来源：批 187 的九条串是我照着 nc190.py 的 print 逐字抄的。本批的 nc191.py 出自码道
#      （外部产出只当旁证，坑 611），**不许现在凭想象写死它的输出串**——改成从验收时落盘的
#      $O/nc191.teeth.txt 逐行回查（每条臂至少一条，见 §2）。
#   4) lines 归因：批 187 已经立了"带 numstat 出处的归因放行"（坑 637），本批沿用同一条尺但**改动集恰一件**
#      的断言换成 tunnel.cj；#177 的注释勘误不在本批（另开批），所以这里出现第二个件就是越界。
#
# 判定行为什么不用 `exec > >(tee ...)`：进程替换是异步的，脚本 exit 时 tee 可能还没刷完
#   ⇒ 下一条腿（art191）开头 grep close191.log 找 "CLOSE191: OK"，读到半截就是假红/假绿（坑 561/580）。
#   本件所有判定与中止行都走 say()，逐条同步 tee 落盘。
#
# 纪律：坑 499 前置不齐不许记绿；坑 528 归档不覆盖；坑 536 零字节即 FATAL；坑 541 root 改过产品树要 chown；
#      坑 542 台架件与仓内副本逐字节一致（24 件，含本件自身）；坑 549/578 起点按内容比且条数钉死；
#      坑 587 期望值只引已固化原件；坑 611 文档=执行件同源；坑 619/621 链件双引号串内禁反引号；
#      坑 620/489 注入只动 cp -al 副本；坑 631 采集件比树旧即 FATAL；坑 636 基线 50 键是设计。
set -u
export LC_ALL=C
G=${G:-/home/zen/cjtmp/gate}
O=$G/out
K=${K:-/home/zen/MiaoMeng/miaomeng}
V=/home/zen/MiaoMeng/verify
GG=$K/tools/refactor-gate/gate
REC=$K/tools/refactor-gate/records
ART=/home/zen/MiaoMeng/artifacts/beta1
FACE185=$V/src/t_realnest185.cj
FACE189=$V/src/t_matchlock189.cj
FACE190=$V/src/t_snapshot190.cj
MAIN=$V/src/main.cj
SRC174=src/tunnel/tunnel.cj
PRE191=$O/tunnel.cj.pre191            # 改前件（HEAD 版，由 §1 现取固化，已存在不覆盖）
POST191=$O/tunnel.cj.post191          # 改后件（teeth190a.sh 开头留的还原基准）
POSTF191=$O/t_snapshot190.cj.post191  # 新面的还原基准（A7 是面侧注入，必须有这把尺）
PREV=$REC/tree190.manifest            # 批 187 收盘件（23 条）——本批起点
PREV_N=23
NEW_N=24                              # 23 沿用（含 main.cj 更新 sha）+ 新登 190A 面
MAN=$O/tree191.manifest
LOG=$O/close191.log
WANT185=${WANT185:-40}
WANT189=${WANT189:-26}
WANT190=${WANT190:-35}
SHA185=${SHA185:-aff532c3dbb6}
SHA189=${SHA189:-59634405ec69}
WANT_ARMS=${WANT_ARMS:-6}             # NC191 六臂 A–F
WANT_KEYS=${WANT_KEYS:-50}
WANT_FULL=${WANT_FULL:-15659}         # 基数 15624（批 187 三轮实测）+ 新面净增 35（票 25 补牙后由 30 改 35）
WANT_LD=${WANT_LD:-0}                 # 本批无处置 ⇒ 站点账原地不动
WANT_LOCK=${WANT_LOCK:-730}
WANT_TLOCK=${WANT_TLOCK:-25}
WANT_FILES=${WANT_FILES:-481}
# 批 187 出货钉值（art190 §判定 打出来的那一对，close191 只验"还没漂"）：
#   本批动了 src ⇒ art191 §4 必须验 core/cli 双双漂离，两侧合起来才证明包里有本批处置。
OLD_CORE=f42615e0282e577a5b01407ed6e59fdb4d337962c76f119d1cf82b87aa003894
OLD_CLI=f072d3c4356d891c6e54fea18cd0e42759ab1673d191c56e8dd12d1182cb74c6
run(){ runuser -u zen -- bash -c "$1"; }

mkdir -p "$O"; : > "$LOG"
say(){ printf '%s\n' "$*" | tee -a "$LOG"; }
die(){ say "CLOSE191: FAIL $*"; exit 1; }
DONE=0
trap 'rc=$?; [ "$DONE" = 1 ] || printf "CLOSE191: FAIL (异常退出 rc=$rc @%s，判定行由 trap 兜底，坑 561/580)\n" "$(date +%T)" | tee -a "$LOG"' EXIT
[ "$(id -u)" = 0 ] || die "本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"

# ---- 0) 链条前置（坑 499）----
say "== 0) 链前置 =="
RID=$(cat "$O/step191.rid" 2>/dev/null)
[ -n "$RID" ] || die "读不到 $O/step191.rid ⇒ 无法判定 step191 是否本轮跑过（先跑 step191.sh）"
wt=0
until grep -q "^STEP191: .*$RID" "$O/step191.log" 2>/dev/null; do
  sleep 20; wt=$((wt + 20))
  [ "$wt" -lt 18000 ] || die "等 step191 判定行超 5h（rid=$RID）⇒ 它多半被硬杀/没起，不收盘"
done
# 判定行形状「STEP191: OK rid=<RID>  (…)」——模式里必须带 "rid="（坑 588：只写 "OK $RID" 会把绿读成未绿）
grep -q "^STEP191: OK rid=$RID" "$O/step191.log" \
  || die "step191 本轮未绿：$(grep -a "^STEP191: .*$RID" "$O/step191.log")"
grep -q "pass 期望 $WANT_FULL=" "$O/step191.log" \
  || die "step191.log 判定行里没有「pass 期望 $WANT_FULL=」⇒ 收盘基数与入树腿不同源"
for pair in "nc188:NC188" "nc190:NC190" "nc191:NC191"; do
  lg=${pair%%:*}; tag=${pair##*:}
  [ -s "$O/$lg.log" ] || die "缺 $O/$lg.log 或零字节（坑 536）"
  grep -q "^$tag: OK" "$O/$lg.log" || die "$lg.log 无 $tag: OK 判定行"
  # 三条 NC 腿都必须晚于本轮基线，否则判的是上一批那把尺（重定基线 = 尺子换了，旧绿作废）
  [ "$O/$lg.log" -nt "$O/baseline.json" ] || die "$lg.log 不比 baseline.json 新 ⇒ 读的是旧基线的绿"
done
say "  链前置：STEP191: OK rid=$RID + NC188/190/191 三 OK 在盘且都新于基线 + 基数同源($WANT_FULL)"

# ---- 1) 改动集双尺（动了 src ⇒ "零改动"那把尺失效，换成"恰等于该件"+内容指纹）----
say "== 1) 改动集与处置形状 =="
git -C "$K" rev-parse --verify HEAD >/dev/null 2>&1 || die "$K 里 git 读不到 HEAD ⇒ 改动集尺是空转的（坑 588）"
chS=$(git -C "$K" diff --name-only HEAD -- src | tr '\n' ' ')
if [ -z "${chS// }" ]; then
  git -C "$K" show "HEAD:$SRC174" | grep -q 'publishSnapshot(snap)' \
    || die "src 改动集为空且 HEAD 的 $SRC174 没有发布形状 ⇒ 本批根本没入树"
  say "  src 改动集=[] ⇒ 本批已提交，改核 HEAD 形状：含 publishSnapshot"
  want_dirty=0
else
  [ "$chS" = "$SRC174 " ] || die "src 改动集=[$chS]（须恰为 $SRC174；#177 的注释勘误另开批）"
  want_dirty=1
fi
[ "$(git -C "$K" status --porcelain src | wc -l)" = "$want_dirty" ] \
  || die "git status --porcelain src 行数 ≠ $want_dirty"
out=$(git -C "$K" status --porcelain | awk '{print $2}' | grep -v '^tools/refactor-gate/' | grep -v "^$K/$SRC174$" | grep -v "^$SRC174$" | grep -v '^$' | head -5 | tr '\n' ' ')
[ -z "$out" ] || die "改动集外溢到 tools/refactor-gate + $SRC174 之外：[$out]"
nMark=$(grep -rl '__nc191_\|NC191 诱饵\|NC-191-\|__nc190_\|TEETH190A' "$K/src" 2>/dev/null | wc -l)
[ "$nMark" = 0 ] || die "产品树残留注入痕文件 $nMark 个 ⇒ 对照臂写穿了硬链接副本（坑 489/620）"
[ -s "$POST191" ] || die "缺 teeth190a 的 src 还原基准 $POST191（坑 536）"
[ -s "$POSTF191" ] || die "缺 teeth190a 的面还原基准 $POSTF191（坑 536）⇒ A7 是面侧注入，没这把尺就验不出还原"
if [ ! -s "$PRE191" ]; then
  git -C "$K" show "HEAD:$SRC174" > "$PRE191" 2>/dev/null || die "取不到 HEAD 的 $SRC174 ⇒ 改前对照物没了"
  say "  改前件已固化 $PRE191（$(wc -l < "$PRE191") 行）"
fi
nowsha=$(sha256sum "$K/$SRC174" | cut -d' ' -f1)
[ "$nowsha" != "$(sha256sum "$PRE191" | cut -d' ' -f1)" ] || die "现件与改前快照同 sha ⇒ 本批处置不在树里"
[ "$nowsha" = "$(sha256sum "$POST191" | cut -d' ' -f1)" ] \
  || die "现件 sha ${nowsha:0:12}… ≠ teeth190a 还原基准 sha ⇒ 反证腿之后树又被改过，收盘判的不是那棵树"
[ "$(sha256sum "$FACE190" | cut -d' ' -f1)" = "$(sha256sum "$POSTF191" | cut -d' ' -f1)" ] \
  || die "新面 sha 与还原基准不符 ⇒ A7 的面侧注入没还原干净（收盘态不是跑测态）"
grep -q 'class RuntimeSnapshot' "$K/$SRC174" || die "现件不含 RuntimeSnapshot ⇒ 骨架不是本批定案那一版"
[ "$(grep -c 'publishSnapshot(snap)' "$K/$SRC174")" = 6 ] || die "发布点数 ≠ 6 ⇒ 与 teeth190a 六臂不同源"
grep -q 'RuntimeSnapshot' "$PRE191" && die "改前快照已含 RuntimeSnapshot ⇒ 快照取的不是改前件（坑 489）"
[ "$(stat -c %U:%G "$K/$SRC174")" = "zen:zen" ] \
  || die "$SRC174 属主 $(stat -c %U:%G "$K/$SRC174") ≠ zen:zen ⇒ root 改过产品树，cp -al 腿会假过（坑 541）"
run "cd $G && python3 facts_guard.py $K $O/facts.191.ld.json" >/dev/null 2>&1 \
  || die "facts.191.ld.json 与现树不同批（坑 631）⇒ 收盘前的账不是这棵树"
run "cd $G && python3 gate.py --root $K > $O/facts.close191.json" || die "gate.py 收盘重采失败"
[ -s "$O/facts.close191.json" ] || die "收盘采集件零字节（坑 536）"
python3 - "$O/facts.close191.json" "$O/baseline.json" "$SRC174" "$WANT_TLOCK" "$WANT_LOCK" "$WANT_LD" "$WANT_FILES" 2>&1 <<'PY' | tee -a "$LOG"
import json, sys
f = json.load(open(sys.argv[1], encoding="utf-8"))
b = json.load(open(sys.argv[2], encoding="utf-8"))
src, want_tlock, want_lock, want_ld, want_files = (int(x) if x.isdigit() else x for x in sys.argv[3:8])
lk = dict(f["lock_files_data"]).get(src)
print(f"  收盘现采：{src} 的 .lock()={lk}（须 {want_tlock}） lock_total={f['lock_total']}（须 {want_lock}） files={f['files']}（须 {want_files}）")
print(f"           lockdial_total={f['lockdial_total']} 站点={f['lockdial_sites']} 基线={b['lockdial_total']}")
assert lk == want_tlock, f"{src} 的锁数 {lk} ≠ {want_tlock} ⇒ 本批主张（不加锁、只在锁内拍快照）不成立"
assert f["lock_total"] == want_lock == b["lock_total"], "全树锁账与基线/期望不符 ⇒ 收盘态与重定基线时不是同一棵树"
assert f["lockdial_total"] == want_ld == b["lockdial_total"] == 0, \
    f"站点账 {f['lockdial_total']}/{b['lockdial_total']} ≠ 0 ⇒ 本批新增的锁内块被记成了拨号（或基线被别的批动过）"
assert f["lockdial_sites"] == [] and f["lockdial_map"] in ({}, []), f"站点账不为空：{f['lockdial_sites']}"
assert f["files"] == want_files == b["files"], "件数账漂了 ⇒ 快照骨架没落在同包同文件（新件会漂结构账）"
PY
[ "${PIPESTATUS[0]}" = 0 ] || die "收盘态锁账/站点账/件数账不符"
say "  改动集恰为 $SRC174 + 注入痕 0 + 属主 zen:zen + 锁数与件数不动 + 站点账 0 且空 + src/新面 sha 都与还原基准同值"

# ---- 2) NC 腿读数复查（NC191 六臂逐字 + 牙串按验收件回查）----
say "== 2) NC 读数复查（NC191 六臂 + 记录件同源；牙串来自 $O/nc191.teeth.txt）=="
NL=$O/nc191.log
[ -s "$NL" ] || die "缺 $NL（坑 536）⇒ 新哨兵的射程没有反向对照在盘，#176 同族"
line=$(grep -aE "^臂数 [0-9]+ 通过 [0-9]+ 失败 [0-9]+" "$NL" | tail -1)
read -r N P Fz <<<"$(sed -E 's/^臂数 ([0-9]+) 通过 ([0-9]+) 失败 ([0-9]+).*/\1 \2 \3/' <<<"$line")"
[ "${N:-x}" = "$WANT_ARMS" ] && [ "${P:-x}" = "$WANT_ARMS" ] && [ "${Fz:-x}" = "0" ] \
  || die "NC191 臂账 $line ≠ $WANT_ARMS/$WANT_ARMS/0"
[ "$(grep -acE '^\[BAD' "$NL")" = "0" ] || die "nc191.log 有 BAD 臂"
[ "$(grep -acE '^\[OK ' "$NL")" = "$WANT_ARMS" ] || die "OK 行数 $(grep -acE '^\[OK ' "$NL") ≠ $WANT_ARMS（恒等式的另一头）"
grep -qaF "GUARD" "$NL" || die "nc191.log 没跑采集件同批闸（坑 611/631）⇒ 臂账可能读的是旧树"
TE=$O/nc191.teeth.txt
[ -s "$TE" ] || die "缺牙串清单 $TE ⇒ NC191 的判据不在盘上就不算闭合（本件不凭想象写死外部产出，坑 611）"
nt=$(grep -c . "$TE")
[ "$nt" -ge "$WANT_ARMS" ] || die "牙串清单只有 $nt 条（六臂 ⇒ 至少 $WANT_ARMS 条，每臂一条）"
bad2=0
while IFS= read -r probe; do
  [ -n "$probe" ] || continue
  grep -qaF "$probe" "$NL" || { say "  FATAL nc191.log 缺关键串「$probe」"; bad2=1; }
done < "$TE"
[ "$bad2" = 0 ] || die "NC191 的牙串未在盘上逐字命中 ⇒ 该臂的实际输出与验收记录不符"
say "  NC191 六臂 OK、无 BAD、GUARD 在跑、$nt 条牙串逐字命中"
# NC190 / NC188 只做"仍是这把尺的绿"的存在性复查（本批没动哨兵，也不动它们的落点）。
# 串必须按**日志实印**抄：原先写 `S_ipc` 是叙述名，盘上从没这么印过（nc188.sh 只在注释里提），
# 于是收盘假红一次 ⇒ 本批自查，坑 645 自犯。探针带冒号 ⇒ 分隔符改 `|`（用 `:` 会把串截成最后半截）。
for pair in "nc190|6|lockdial_total=0->1" "nc188|10|R3 注入: RED 期望 1 条全现形=True"; do
  lg=${pair%%|*}; rest=${pair#*|}; arms=${rest%%|*}; probe=${rest##*|}
  l2=$(grep -aE '^臂数 [0-9]+ 通过 [0-9]+ 失败 [0-9]+' "$O/$lg.log" | tail -1)
  echo "  $lg 臂账：[$l2]" | tee -a "$LOG"
  read -r LN LP LF <<<"$(sed -E 's/^臂数 ([0-9]+) 通过 ([0-9]+) 失败 ([0-9]+).*/\1 \2 \3/' <<<"$l2")"
  [ "${LN:-x}" = "$arms" ] && [ "${LP:-x}" = "$arms" ] && [ "${LF:-x}" = 0 ] \
    || die "$lg 臂账 [$l2] ≠ $arms/$arms/0 ⇒ 有臂未过或臂数变了（坑 489）"
  grep -qaF "$probe" "$O/$lg.log" || die "$lg.log 缺关键串「$probe」⇒ 该腿的牙不在盘上"
done
# ---- 2b) 顺序哨兵（order191）：本批第二句主张的在盘证据 ----
# 行为面对「发布在 unlock 之后」没牙（搬回去内容一字不变 ⇒ 35 条照样绿），所以这条只能靠源码形状尺。
# 本件不重写判据，只复查它的读数是否在盘、是否本轮、是否与本批 sha 同源。
OL=$O/order191.log
say "== 2b) 顺序哨兵（$OL）=="
[ -s "$OL" ] || die "缺 $OL 或零字节（坑 536）⇒「锁内拍快照、出锁后发布」没有机器判据撑着，本批主张退回首批状态"
# 只 grep 静态前缀：判定行里的 "6/6" 是 $nOk/$N 插值，抄进 grep 串 ⇒ 下批改臂数就恒红（票 26 第 1 项）。
grep -qaF 'ORDER191: OK 六臂' "$OL" || die "order191.log 无 OK 判定行 ⇒ 六臂未闭合（坑 489）"
oline=$(grep -aE '^臂数 [0-9]+ 通过 [0-9]+ 失败 [0-9]+' "$OL" | tail -1)
read -r ON OP OF <<<"$(sed -E 's/^臂数 ([0-9]+) 通过 ([0-9]+) 失败 ([0-9]+).*/\1 \2 \3/' <<<"$oline")"
[ "${ON:-x}" = 6 ] && [ "${OP:-x}" = 6 ] && [ "${OF:-x}" = 0 ] || die "ORDER191 臂账 [$oline] ≠ 6/6/0"
if grep -qaF '[SELFTEST]' "$OL"; then die "order191.log 是**自检轮**（跳过互斥等待）⇒ 不得作为收盘证据，请实跑一次"; fi
grep -qaF '[GUARD] 现树 tunnel.cj sha12=' "$OL" || die "order191.log 没跑本轮性/形状闸（坑 611/631）⇒ 臂账可能读的是别的树"
# 取法要用 sed 剥前缀：awk 的字段 4 是整段 "sha12=813d…"，直接比必不等（本批实测，坑 646 的抽取面）。
gsh=$(grep -oE '^\[GUARD\] 现树 tunnel.cj sha12=[0-9a-f]{12}' "$OL" | tail -1 | sed -E 's/.*sha12=//')
[ -n "$gsh" ] || die "order191.log 里提不出 GUARD 的 sha12 ⇒ 抽取式与实印不同源（坑 646）"
csh=$(sha256sum "$K/$SRC174" | cut -c1-12)   # 本件只有 $K，没有 $REPO（set -u 下写错即空串，坑 646）
[ "$gsh" = "$csh" ] || die "order191 锚的 sha（$gsh）≠ 收盘现树 sha（$csh）⇒ 哨兵跑完之后 src 又被动过，本批全部反证读数作废"
OTE=$O/order191.teeth.txt
[ -s "$OTE" ] || die "缺顺序牙串清单 $OTE（票 24 F6 要求清单在盘、由执行件机器抽取）"
ont=$(grep -c . "$OTE")
[ "$ont" = 5 ] || die "顺序牙串 $ont 条 ≠ 5 ⇒ 尺子文案变了，close 与 order191 已不同源"
obad=0
while IFS= read -r probe; do
  [ -n "$probe" ] || continue
  grep -qaF "$probe" "$O"/order191.*.out 2>/dev/null || { say "  FATAL 各臂读数缺串「$probe」"; obad=1; }
done < "$OTE"
[ "$obad" = 0 ] || die "顺序牙串未在盘上逐字命中 ⇒ 该臂的实际输出与验收记录不符"
say "  ORDER191 六臂闭合、GUARD sha 与收盘现树一致、$ont 条牙串逐字命中（含「注掉发布即红」= 对照态可探）"
RECDOC=$REC/SNAP-191-174.md
[ -s "$RECDOC" ] || die "缺记录件 $RECDOC 或零字节（坑 536）⇒ 文档没写就先别收盘"
# 每条串都必须同时落在两处：记录件里（文档写了）+ 本批日志里（这条是实测来的）。
# 只查记录件 ⇒ 文档可以凭记忆写，串在盘上根本不存在也照样绿（坑 641 的文档面）。本批实测串形：
#   nc190 B 臂实印 lockdial_total=0->1（无空格）、nc191 B 臂实印 lockdial 0->1、
#   锁数是 lock=730/730（A 臂）与 tunnel.lock=25/25 ——「730 不变 / 25 不变」是我自己的叙述，
#   盘上从来没有这种写法，拿它当固化串 ⇒ 只能靠批 187 的 art190.log/close190.log 命中（坑 645）。
# ORDER191 那条只引静态前缀：判定行里的 6/6 是插值，抄全串则下批改臂数双红（票 26 第 1 项，同 §2b）。
# art191.log 不在集合里：工件腿晚于本件，收盘时它还不存在（写了也永远命中不了，是假白名单）。
SRCSET="nc191.log nc190.log nc188.log order191.log teeth190a.log step191.log g0.log"
nf=0
for pair in "臂数 6 通过 6 失败 0|nc191.log order191.log" \
            "lockdial 0->1|nc191.log" \
            "lockdial_total=0->1|nc190.log" \
            "lock=730/730|nc191.log" \
            "tunnel.lock=25/25|nc191.log" \
            "round3 rc=0 exc=0 pass=$WANT_FULL fail=0|g0.log step191.log" \
            "813d359817cf|teeth190a.log order191.log step191.log" \
            "756aa1daa8a8|teeth190a.log" \
            "须重定基线|nc190.log" \
            "ORDER191: OK 六臂|order191.log" \
            "发布搬回锁内|order191.log"; do
  probe=${pair%%|*}; srcs=${pair##*|}; nf=$((nf + 1))
  for g in $srcs; do
    case " $SRCSET " in *" $g "*) ;; *) die "固化串「$probe」的出处 $g 不在本批白名单 SRCSET 里 ⇒ 拿跨批件作证（坑 645）";; esac
  done
  grep -qF "$probe" "$RECDOC" || die "记录件 SNAP-191-174.md 缺固化串「$probe」⇒ 文档与执行件分叉（坑 611）"
  hit=0
  for g in $srcs; do
    for f in $O/$g; do
      [ -f "$f" ] && grep -qaF "$probe" "$f" && { hit=1; break 2; }
    done
  done
  [ "$hit" = 1 ] || die "固化串「$probe」在记录件里有、但本批日志 [$srcs] 里逐字找不到 ⇒ 文档写的是记忆值或来自上批旁证（坑 641/645），严禁拿 art190/close190 这类跨批件凑绿"
done
# 但「round3 rc=0 exc=0 pass=$WANT_FULL fail=0」这类串**可以凭预期值预写**进文档（票 26 第 1 项），
# 上面那道双向回查只保证"日志里也存在"，跑坏时它照样命中。⇒ 全量三轮另加**实印回查**：
# 从 g0.log 现取三轮整行（含 `HH:MM:SS` 时间戳尾），要求记录件逐字引到 —— 时间戳无法预写，
# 抄错或漏抄当场 die（坑 645 的写侧镜像：固化串必须是观测，不能是预期）。
for k in 1 2 3; do
  rl=$(grep -E "^round$k rc=0 exc=0 pass=$WANT_FULL fail=0 [0-9]{2}:[0-9]{2}:[0-9]{2}$" "$O/g0.log" | tail -1)
  [ -n "$rl" ] || die "g0.log 取不到 round$k 的实印整行（pass=$WANT_FULL 且带时间戳）⇒ 全量三轮没跑齐或形状变了，先看实印再收盘（坑 646）"
  grep -qF "$rl" "$RECDOC" || die "记录件未逐字引用 g0.log 实印行「$rl」⇒ §三那行还是预期值不是观测（坑 645）"
done
say "  全量三轮实印回查：round1/2/3 三行（含时间戳）在 g0.log 与记录件两侧逐字同源"
ntbd=$(grep -cF 'TBD-191' "$RECDOC")
[ "$ntbd" = 0 ] || die "记录件仍留 TBD-191 占位 $ntbd 处 ⇒ 现采读数没填完就收盘，等于把文档写成记忆值（坑 489）"
say "  记录件与 nc191.log/nc190.log/teeth190a.log/order191.log 同源（$nf 条固化串双向回查通过：记录件有 + 本批日志逐字命中，占位符 0 处）"

# ---- 3) 基线方向性：除 head 与已归因的 lines 以外零改动 ----
say "== 3) 基线方向性 =="
python3 - "$O/baseline.json.pre191" "$O/baseline.json" "$WANT_KEYS" "$K" "$O/facts.191.ld.json" 2>&1 <<'PY' | tee -a "$LOG"
import json, subprocess, sys
old, new, want, repo, facts_p = json.load(open(sys.argv[1], encoding="utf-8")), json.load(open(sys.argv[2], encoding="utf-8")), int(sys.argv[3]), sys.argv[4], sys.argv[5]
assert len(new) == want and len(old) == want, f"键数 old={len(old)} new={len(new)} 都须 {want} ⇒ 本批口径是改值不是换尺子（坑 636）"
assert list(old) == list(new), "键序变了"
fa = json.load(open(facts_p, encoding="utf-8"))
hand = [k for k in new if k in fa and new[k] != fa[k]]
assert not hand, f"基线有 {len(hand)} 键与现采 facts.191.ld.json 不同值 ⇒ 是手改不是重采：{hand}"
print("  基线 50 键与现采采集件逐键相同（重采有出处，非手填）")
# 本批没有处置：core 只剩 head（批 187 是 {"head","lockdial_*"}）。
# 照抄上一批的 core 就等于承认"站点账可以动"，而那正是本批要钉死的东西（坑 588）。
core = {"head"}
ATTR = {"lines"}
ns = subprocess.run(["git", "-C", repo, "diff", "--numstat", "HEAD", "--", "src"],
                    capture_output=True, text=True).stdout.strip()
if not ns:
    ns = subprocess.run(["git", "-C", repo, "show", "--numstat", "--format=", "HEAD", "--", "src"],
                        capture_output=True, text=True).stdout.strip()
rows = [(int(x[0]), int(x[1]), x[2]) for x in (l.split("\t") for l in ns.splitlines() if l)]
assert rows, "取不到 src 的 numstat ⇒ lines 的漂移没有出处（坑 587）"
net = sum(a - d for a, d, _ in rows)
assert len(rows) == 1 and rows[0][2] == "src/tunnel/tunnel.cj", \
    f"src 改动集不是恰一件：{[(f'+{a}/-{d}', f) for a, d, f in rows]}"
ch = [k for k in new if old[k] != new[k]]
stray = sorted(set(ch) - core - ATTR)
print(f"  变动 {len(ch)} 键：本批账 {sorted(set(ch) & core)} / 行数账 {sorted(set(ch) & ATTR)} / 越界 {stray}")
for k in sorted(set(ch) & ATTR):
    assert new[k] - old[k] == net, f"{k} 漂了 {new[k] - old[k]} 而 numstat 净增 {net} ⇒ 改了没点名的件"
    print(f"  {k} 归因：{old[k]} -> {new[k]}（{net:+d}）== numstat {[(f'+{a}/-{d}', f) for a, d, f in rows]}")
assert not stray, (f"除 head + 已归因的 lines 以外还有键被无声改动：{stray}"
                   f"（pre191 是上一批刚回灌的尺，本批没有并账可解释）")
pinned = ["lock_total", "lock_files_data", "lock_by_module", "lock_top_files", "mutex_total",
          "hot_locks", "ipc_total", "ipc_sites", "ipc_by_file", "ipc_pattern",
          "ctl_side", "boundary_violations", "xsync_call_total", "eq_ops", "packages",
          "files", "pkg_edges", "pkg_edge_list", "module_edges",
          "lockdial_total", "lockdial_sites", "lockdial_map", "lockdial_by_file", "lockdial_pattern"]
missing = [k for k in pinned if k not in new or k not in old]
assert not missing, f"钉死清单里的键不在基线里（尺子没这条账，判据是空转）：{missing}"
moved = [k for k in pinned if old[k] != new[k]]
assert not moved, f"钉死键出现漂移：{moved}（锁账/站点账/IPC 账/控制面/边界/结构 本批一律不许动）"
# 方向判据：本批是 0 -> 0（不是批 187 的 1 -> 0）。写成下降就是把"没动"判成红、把"动坏"漏判。
assert old["lockdial_total"] == 0 and new["lockdial_total"] == 0, \
    f"站点账方向不对 {old['lockdial_total']} -> {new['lockdial_total']}（本批无处置，须原地清零）"
head = subprocess.run(["git", "-C", repo, "rev-parse", "--short=7", "HEAD"],
                      capture_output=True, text=True).stdout.strip()
assert str(new["head"]).startswith(head) or head.startswith(str(new["head"])[:7]), \
    f"基线 head={new['head']} 不是当前 HEAD {head} ⇒ 尺子采自另一棵树（坑 631）"
print(f"  ⇒ 越界 0 / {len(pinned)} 个钉死键零动 / 站点账 0->0 原地不动 / head 与当前 HEAD 同点（{head}）")
PY
[ "${PIPESTATUS[0]}" = 0 ] || die "基线方向性不符"
# 判定行不许写死计数（票 26 第 1 项同款）：钉死键条数从 §3 的实印行现取。
# 抽取要整行锚定：`grep -oE '[0-9]+'` 会把「越界 0 / 24 个钉死键」里的 0 也带出来 ⇒ 两行值灌进判定行（坑 648）。
PINNED_N=$(grep -oE '越界 0 / [0-9]+ 个钉死键' "$LOG" | tail -1 | sed -E 's/^越界 0 \/ ([0-9]+) 个钉死键$/\1/')
[ -n "$PINNED_N" ] || die "从 §3 实印里提不出钉死键条数 ⇒ 判定行的数字是手抄的（坑 646）"
[ "$(printf '%s\n' "$PINNED_N" | wc -l)" = 1 ] || die "钉死键条数抽成了多行「$(printf '%s' "$PINNED_N" | tr '\n' '/')」⇒ 抽取式没锚定（坑 648）"
tail -c 1 "$O/baseline.json" | od -c | head -1 | grep -q '\\n' || die "baseline.json 末尾无换行 ⇒ 重定基线时换了写法"
python3 - "$O/baseline.json" 2>&1 <<'PY' | tee -a "$LOG"
import json, sys
raw = open(sys.argv[1], encoding="utf-8").read()
d = json.loads(raw)
assert raw == json.dumps(d, indent=2, ensure_ascii=True) + "\n", \
    "写法不是 indent=2 + ensure_ascii=True + 末尾换行 ⇒ 下批 diff 会全是噪声（坑 636）"
print("  baseline 写法自证：round-trip 逐字节相同（重定基线没换口径）")
PY
[ "${PIPESTATUS[0]}" = 0 ] || die "基线写法自证不过"
# 台架基线重定、入库件却没跟着换 ⇒ 下批读的还是上一批那把尺（step191 只能证 HEAD 里的旧版与本轮的方向性）。
# 判据是**逐字节相同**而不是"值相同"：本批实测两件的差异恰为 head/lines 两行、键序与字节布局一致 ⇒ 可整件覆盖。
cmp -s "$REC/baseline.json" "$O/baseline.json" \
  || die "records/baseline.json 与 $O/baseline.json 不逐字节相同 ⇒ 重定的基线没入库（下批会拿旧尺量新树，坑 636）"
say "  基线入库自证：records/baseline.json == out/baseline.json（逐字节，50 键）"

# ---- 4) 面锚点：两旧面 sha 不换 + 新面 35 条六组（3/12/4/5/7/4）+ 发布点专属臂/面侧臂点名 ----
say "== 4) 面锚点 =="
for pair in "$FACE185:$WANT185:$SHA185:realnest185" "$FACE189:$WANT189:$SHA189:189 "; do
  fp=${pair%%:*}; rest=${pair#*:}; want=${rest%%:*}; rest=${rest#*:}; sh=${rest%%:*}; pat=${rest##*:}
  got=$(grep -c "check(\"$pat" "$fp")
  [ "$got" = "$want" ] || die "旧面 $(basename "$fp") 判据数=$got ≠ $want（本批只加新面，不该动旧面）"
  s=$(sha256sum "$fp" | cut -c1-12)
  [ "$s" = "$sh" ] || die "旧面 $(basename "$fp") sha=$s ≠ $sh ⇒ 有人顺手改了回归面"
done
for grp in "marshal:17" "rawconfig:2" "premis:7" "provider:11" "chain:3"; do
  g=${grp%%:*}; want=${grp##*:}; got=$(grep -c "check(\"realnest185\.$g\." "$FACE185")
  [ "$got" = "$want" ] || die "185A 组 $g 条数 $got ≠ $want（总数对但分组漂）"
done
sum=0
for grp in "probe:3" "inside:3" "rematch:4" "reload:3" "rescan:2" "metadata:4" "fail:4" "miss:3"; do
  g=${grp%%:*}; want=${grp##*:}; got=$(grep -c "check(\"189 $g" "$FACE189")
  [ "$got" = "$want" ] || die "189A 组 $g 条数 $got ≠ $want"
  sum=$((sum + got))
done
[ "$sum" = "$WANT189" ] || die "189A 分组求和 $sum ≠ 总数 $WANT189"
[ -s "$PREV" ] || die "缺起点清单 $PREV（坑 536）"
[ "$(wc -l < "$PREV")" = "$PREV_N" ] || die "批 187 清单条目数=$(wc -l < "$PREV")（应为 $PREV_N，坑 549/578）"
for pair in "t_realnest185.cj:$SHA185" "t_matchlock189.cj:$SHA189"; do
  fn=${pair%%:*}; sh=${pair##*:}
  oldface=$(awk -v F="$fn" '$2 ~ F"$"{print $1}' "$PREV")
  [ "${oldface:0:12}" = "$sh" ] || die "起点清单里 $fn 的 sha 前缀是 ${oldface:0:12}… ≠ $sh ⇒ 起点不是批 187 收盘那一版"
done
n190=$(grep -c 'check("190 ' "$FACE190")
[ "$n190" = "$WANT190" ] || die "新面 190A 判据数=$n190 ≠ $WANT190（恒等式 pass+fail==$WANT190 才成立）"
sum=0
for grp in 'empty snapshot:3' \
           'proxies parity|providers parity|listeners parity|rules parity|rule-providers parity|subrules parity:12' \
           'mode parity|dispatcher parity|sniffing parity:4' \
           'publish returns|stale snapshot|fresh snapshot|rules copy|locked getter:5' \
           'snapshot read|lock probe|snapshot parity|window arm:7' 'match :4'; do
  g=${grp%:*}; want=${grp##*:}
  got=$(grep -cE "check\(\"190 ($g)[^\"]*\"" "$FACE190")
  [ "$got" = "$want" ] || die "190A 组 [$g] 条数 $got ≠ $want"
  sum=$((sum + got))
done
# 六组 3/12/4/5/7/4 的串必须**互斥**：判据名前缀都从 "190 " 之后锚定，
#   所以 "rules parity" 不会吃到 "rule-providers parity"，"parity count" 那种写法更是全组落空（上一版就死在这里）。
#   sum 恰等于 35 ⇒ 既无漏登记，也无一名两属（票 25 补牙的 5 条若漏进组，这里立刻红）。
[ "$sum" = "$WANT190" ] || die "190A 分组求和 $sum ≠ 总数 $WANT190 ⇒ 有判据没进任何组（下批改名就查不出）"
for probe in "190 proxies parity lookup" "190 listeners parity count" "190 rules parity payload" \
             "190 mode parity back to rule" "190 dispatcher parity" "190 sniffing parity" \
             "190 snapshot read free while scan holds lock" "190 lock probe blocked while scan holds lock" \
             "190 providers parity lookup" "190 listeners parity lookup" "190 rule-providers parity lookup" \
             "190 match leaves snapshot generation intact" \
             "190 lock probe alive when idle" "190 lock probe thread started inside window"; do
  grep -qF "$probe" "$FACE190" || die "新面缺点名判据「$probe」⇒ teeth190a 的对应臂没有落点"
done
say "  185A 40 条（17/2/7/11/3）+ 189A 26 条（八组求和相符）两件 sha 一字不换；190A 35 条分组求和相符 + 14 条点名在盘"
say "  新面 sha12=$(sha256sum "$FACE190" | cut -c1-12)（新登记件，批 189 起它就是「不许漂」的那把尺）"

# ---- 5) 树指纹：23 条起点里只许 main.cj + tunnel.cj 漂且各自可归因；新登一件 ⇒ 24 条 ----
# 方向换了（坑 588）：批 187 的起点盘 tree189 里**没有** tunnel.cj（那时才第一次登记），
#   所以 close190 的漂离集恰为 {main.cj}。本批 tunnel.cj 已在起点盘上且确实被改 ⇒
#   照抄上一批的断言只会 die。这里改钉"漂离方向"：起点盘里 tunnel.cj 的旧 sha 必须等于
#   本批改前件 $PRE191 的 sha ⇒ 证明本批是从批 187 收盘那一版出发的，没并第三方的账（坑 587/637）。
say "== 5) 树指纹（起点 $PREV_N 条 + 新登 1 件）=="
python3 - "$PREV" "$MAN" "$MAIN" "$FACE190" "$K/$SRC174" "$PRE191" 2>&1 <<'PY' | tee -a "$LOG"
import hashlib, sys
prev_p, man_p, main_p, face_p, tunnel_p, pre_p = sys.argv[1:7]
def sha(p):
    return hashlib.sha256(open(p, "rb").read()).hexdigest()
prev = {}
for ln in open(prev_p, encoding="utf-8"):
    h, f = ln.split()
    prev[f] = h
drift = sorted(f for f, h in prev.items() if sha(f) != h)
print(f"  起点 {len(prev)} 条，漂离 {len(drift)} 条：{drift}")
assert drift == sorted([main_p, tunnel_p]), \
    f"漂离集必须恰为 {{verify/src/main.cj, src/tunnel/tunnel.cj}}（前者登记新面、后者是本批处置件），实得 {drift}"
assert tunnel_p in prev, "起点盘里没有 tunnel.cj ⇒ 上一批没登记本件，归因链断了"
assert prev[tunnel_p] == sha(pre_p), \
    "起点盘里 tunnel.cj 的 sha ≠ 本批改前件 $PRE191 的 sha ⇒ 本批起点不是批 187 收盘那一版（并了没点名的账）"
assert sha(tunnel_p) != prev[tunnel_p], "现件与起点同 sha ⇒ 本批处置没落到盘上"
txt = open(main_p, encoding="utf-8").read()
assert txt.count("tSnapshot190()") == 2, "main.cj 里 tSnapshot190() 调用数 ≠ 2（全量面表 + VERIFY_ONLY 分支各一处）"
assert 'VERIFY_ONLY") == "190A"' in txt, "main.cj 的 190A 冒烟入口没了 ⇒ 漂离不是登记，单面复跑腿会断"
n190 = len([l for l in txt.splitlines() if "190" in l])
assert n190 == 4, f"main.cj 里含 190 的行数 {n190} ≠ 4 ⇒ 这次漂离混了没点名的改动，须单独归因"
rows = [(sha(p), p) for p in prev] + [(sha(p), p) for p in (face_p,)]
rows.sort(key=lambda x: x[1])
with open(man_p, "w", encoding="utf-8") as f:
    for h, p in rows:
        f.write(f"{h}  {p}\n")
print(f"  ⇒ 其余 {len(prev) - 2} 条逐字节同值；两处漂离均可归因"
      f"（tunnel.cj 起点=改前件；main.cj 的 190 相关行恰 4 + 两处登记齐）")
PY
[ "${PIPESTATUS[0]}" = 0 ] || die "树指纹不符（本批改动溢出到没点名的件）"
[ "$(wc -l < "$MAN")" = "$NEW_N" ] || die "manifest 条数=$(wc -l < "$MAN") ≠ $NEW_N"
[ "$(awk '{print $2}' "$MAN" | sort | uniq -d | wc -l)" = 0 ] || die "manifest 有重复路径"
grep -q "$SRC174\$" "$MAN" || die "新盘没登记 $SRC174 ⇒ 批 189 的起点缺本批改过的件"
grep -q 't_snapshot190\.cj$' "$MAN" || die "新盘没登记 190A 面 ⇒ 下批「旧面不许漂」少一把尺"
[ -e "$REC/tree191.manifest" ] && die "$REC/tree191.manifest 已存在 ⇒ 归档会覆盖上一批读数（坑 528），先改名再收盘"
cp -p "$MAN" "$REC/tree191.manifest" || die "清单归档到 records/ 失败 ⇒ 批 189 的起点没了"
cmp -s "$MAN" "$REC/tree191.manifest" || die "归档件与 $MAN 不同（cp 半程失败）"
say "  $PREV_N 条起点中 $((PREV_N - 2)) 条同 sha + main.cj 与 $SRC174 两处漂离各自归因（起点 sha==改前件）+ 新登 1 件 ⇒ $NEW_N 条已归档 records/tree191.manifest"

# ---- 6) 全量 + 单面冒烟 + 反证腿读数自洽 ----
say "== 6) 全量/冒烟/反证读数 =="
[ -s "$O/g0.log" ] || die "缺 $O/g0.log 或零字节（坑 536）"
if [ -f "$O/g0.log.pre191" ]; then
  [ "$O/g0.log" -nt "$O/g0.log.pre191" ] || die "g0.log 不比 g0.log.pre191 新 ⇒ 判的是上一批遗留读数（坑 499）"
  say "  本轮性钉过：g0.log 晚于 g0.log.pre191（step191 §5 已把旧件摘走）"
else
  [ "$O/g0.log" -nt "$O/step191.rid" ] || die "没有 pre191 且 g0.log 不比 step191.rid 新 ⇒ g0.log 早于本轮"
fi
ng=$(grep -cE "^round[0-9]+ rc=0 exc=0 pass=$WANT_FULL fail=0" "$O/g0.log")
[ "$ng" = 3 ] || die "g0.log 里合格轮=$ng（须 3 轮 pass=$WANT_FULL fail=0）"
np=$(grep -oE "^round[0-9]+ rc=0 exc=0 pass=[0-9]+ fail=0" "$O/g0.log" | grep -oE 'pass=[0-9]+' | sort -u | wc -l)
[ "$np" = 1 ] || die "三轮 pass 读数不唯一（$np 种）⇒ 跑测期间树被动过"
ns=$(grep -cE "^  smoke[0-9]+ pass=$WANT190 fail=0 RESULT: PASS" "$O/step191.log")
[ "$ns" = 3 ] || die "step191.log 里单面冒烟合格轮=$ns（须 3 轮 pass=$WANT190 fail=0）⇒ 新面没进全量前的复跑证据"
[ -s "$O/step191.legsall.txt" ] || die "缺 step191.legsall.txt（坑 536）"
grep -q 'VERDICT: GREEN' "$O/step191.legsall.txt" || die "legs=all 不是 GREEN：$(tail -2 "$O/step191.legsall.txt")"
# 反证腿的收盘侧复查（step191 ⑤ 已在盘，这里只验"跑测态没被后续动作改掉"）
TL=$O/teeth190a.log
[ "$(grep -cE '^A[1-8]: OK（有牙且红集合受控）' "$TL")" = 8 ] || die "teeth190a 合格臂数 ≠ 8（八臂=六删除臂 + 面侧 A7/A8）"
# 起点串从反证日志现取（不写死 sha，坑 631）：把"收盘判的这棵树"与"反证跑的那棵树"钉成同一棵。
#   上一行这里是条引用未定义变量的无效语句（`|| true` 把 die 也吞了），等于没尺。
read -r sT sF < <(sed -n 's/^TEETH190A: 起点 sha tunnel=\([0-9a-f]\{12\}\) face190=\([0-9a-f]\{12\}\)$/\1 \2/p' "$TL" | head -1)
[ -n "$sT" ] && [ -n "$sF" ] || die "teeth190a.log 的起点行形状不对 ⇒ 取不到反证态 sha（坑 536）sT=[$sT] sF=[$sF]"
[ "$(sha256sum "$K/$SRC174" | cut -c1-12)" = "$sT" ] \
  || die "现树 $SRC174 sha ≠ 反证起点 sha（$sT）⇒ 反证之后树被改过，八臂证的不是这棵树"
[ "$(sha256sum "$FACE190" | cut -c1-12)" = "$sF" ] \
  || die "现树新面 sha ≠ 反证起点 sha（$sF）⇒ 面侧注入（A7/A8）残留在收盘态里"
for a in A1 A2 A3 A4 A5 A6 A7 A8; do
  [ -s "$O/teeth190a.$a.red" ] || die "缺 $O/teeth190a.$a.red（坑 536）⇒ 收盘时反证读数被人清过"
done
say "  全量三轮 pass=$WANT_FULL fail=0 唯一 + 190A 冒烟三轮 pass=$WANT190 全绿 + legs=all GREEN + 八臂红集合在盘"

# ---- 7) 工件起点自证（重建归 art191，本腿只验"还没漂"）----
say "== 7) 工件起点 =="
[ -s "$ART/SHA256SUMS" ] || die "缺 $ART/SHA256SUMS（坑 536）"
for pair in "harbor-core-linux-x86_64:$OLD_CORE" "miaomeng-cli-linux-x86_64:$OLD_CLI"; do
  f=${pair%%:*}; want=${pair##*:}
  got=$(awk -v F="$f" '$2==F{print $1}' "$ART/SHA256SUMS")
  real=$(sha256sum "$ART/$f" | cut -d' ' -f1)
  [ "$got" = "$want" ] || die "$f 在 SHA256SUMS 里是 ${got:0:12}… ≠ 批 187 出货 ${want:0:12}…（工件起点已被人动过，包体账的对照侧不可信）"
  [ "$real" = "$got" ] || die "$f 盘上实算 ${real:0:12}… 与 SUMS 记录不符"
  say "  工件起点仍是批 187 值：$f ${got:0:16}…（本批动了 src ⇒ art191 §4 必须验它漂离）"
done

# ---- 8) 台架 ↔ 仓内 26 件逐字节一致（坑 542，清单与 step191 ② 逐字同）----
say "== 8) 台架 ↔ 仓内对拍 =="
fail8=0; n8=0
for f in gate.py judge.py lex_strip.py test_lex_strip.py teeth163.py teeth164.py teeth165.py \
         facts_guard.py nc188.py nc188.sh nc189.py nc189.sh step189.sh close189.sh \
         teeth189a.sh nc190.py nc190.sh step190.sh close190.sh \
         teeth190a.sh nc191.py nc191.sh step191.sh close191.sh order191.py order191.sh; do
  [ -s "$G/$f" ] || { say "  FATAL 缺台架件 $G/$f（坑 536）"; fail8=1; continue; }
  cmp -s "$G/$f" "$GG/$f" || { say "  FATAL $f 台架与仓内不一致（坑 542）"; fail8=1; }
  n8=$((n8 + 1))
done
[ "$fail8" = 0 ] || die "台架↔仓内对拍不过"
[ "$n8" = 26 ] || die "对拍件数 $n8 ≠ 26（清单被改过，与 step191 ② 不同源）"
say "  台架↔仓内 $n8 件 cmp 全一致（含 facts_guard.py 与本件自身）"

# ---- 9) 链件文本自证（坑 619/621）----
say "== 9) 链件反引号哨兵 =="
BT=$(printf '\140')
bad9=
for p in teeth190a.sh nc191.sh step191.sh close191.sh; do
  [ -f "$G/$p" ] || continue
  hits=$(grep -nP "\"[^\"]*$BT" "$G/$p" | grep -vE '^[0-9]+:[[:space:]]*#' | head -3)
  [ -z "$hits" ] || bad9="$bad9
$(printf '  %s 第 %s 行：双引号串内有反引号' "$p" "$(printf '%s' "$hits" | cut -d: -f1 | paste -sd/ -)" | cut -c1-120)"
done
[ -z "$bad9" ] || die "链件双引号串内出现反引号（坑 619/621）：$bad9"
say "  坑 619 哨兵：链件双引号串内零反引号"

DONE=1
JLINE="CLOSE191: OK 改动集恰为 $SRC174（锁数 $WANT_TLOCK 不变 / 件数 $WANT_FILES 不变 / 站点账 $WANT_LD 且空 / 注入痕 0 / src+新面 sha 与还原基准同值）+ NC191 六臂与牙串逐字在盘且与记录件同源 + 基线越界 0 且 $PINNED_N 钉死键零动（站点账 0->0 原地不动）+ 185A/189A sha 不换 + 190A $WANT190 条六组求和 + 树指纹 $((PREV_N - 2)) 条同值 + main.cj/$SRC174 两处漂离均可归因 + 新登 1 件共 $NEW_N 条 + 全量三轮 $WANT_FULL 唯一 + 冒烟三轮 $WANT190 + 反证八臂在盘 + 工件起点未漂 + $n8 件一致 + 无反引号 $(date +%T)"
# 判定行必须恰为一行（坑 648）：出现换行说明上面某处抽取没整行锚定，把两行值灌了进来。
[ "$(printf '%s' "$JLINE" | wc -l)" = 0 ] || die "判定行含换行 ⇒ 抽取式没锚定（坑 648），此行不得作收盘锚"
say "$JLINE"
say done
exit 0
