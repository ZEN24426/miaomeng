#!/bin/bash
# 批 187 收盘腿（脚本号 = 批号 + 3 ⇒ 190）：链前置 → 改动集双尺 → NC190 读数复查 → 基线方向性 →
#                旧面 sha 不换 + 新面 26 条分组 → 树指纹 21 条起点（main.cj 漂离须可归因）+ 新登两件 →
#                全量/冒烟读数 → 工件起点自证 → 台架 19 件一致 → 反引号哨兵。
#
# 形状照 close189（动了 src 的那一类），但**三处尺子必须换**（坑 588：照抄上一批的口径就是空转）：
#   1) 面侧：批 186 是"verify 零改动 ⇒ 面 sha 必须不换"；本批**加了一面** t_matchlock189.cj，
#      还改了 main.cj 登记 ⇒ 不换的尺只留给旧面 185A（它若漂了就是有人顺手改了别的回归面），
#      新面这边改成"26 条 + 八组分组 + 五条点名判据"。
#   2) 树指纹：批 186 是"20 条全部同 sha"（改的 ssh.cj 不在清单里）；本批 main.cj **在**清单里且必须漂
#      ⇒ 漂离集必须恰为 {main.cj} 且**可归因**（189 相关行恰 4 行、两处登记都在），否则就是混了没点名的改动。
#      新盘 23 条（21 沿用 + tunnel.cj + t_matchlock189.cj），批 188 的 PREV_N 按 23 写。
#   3) 站点账：批 186 验"残站恰 1 且在 tunnel.cj"；本批把它翻向 ⇒ lockdial_total 必须**为 0 且 sites 为空**，
#      同时靠 NC190 的 B/D 两臂证明这个 0 不是恒绿（残站清零后，判据最容易退化成"有站点即红"的空尺）。
#
# 判定行为什么不用 `exec > >(tee ...)`（close189 的写法）：进程替换是异步的，脚本 exit 时 tee 可能还没刷完
#   ⇒ 下一条腿（art190）开头就 grep close190.log 找 "CLOSE190: OK"，读到半截就是假红/假绿（坑 561/580）。
#   本件所有判定与中止行都走 say()，逐条同步 tee 落盘。
#
# 纪律：坑 499 前置不齐不许记绿；坑 528 归档不覆盖；坑 536 零字节即 FATAL；坑 541 root 改过产品树要 chown；
#      坑 542 台架件与仓内副本逐字节一致（19 件，含本件自身）；坑 549/578 起点按内容比且条数钉死；
#      坑 587 期望值只引已固化原件；坑 611 文档=执行件同源；坑 619/621 链件双引号串内禁反引号；
#      坑 620/489 注入只动 cp -al 副本；坑 631 采集件比树旧即 FATAL。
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
MAIN=$V/src/main.cj
SRC106=src/tunnel/tunnel.cj
PRE190=$O/tunnel.cj.pre190           # 改前件（nc190.py 从 HEAD 固化，已存在不覆盖）
POST190=$O/tunnel.cj.post190         # 改后件（teeth189a.sh 开头留的还原基准）
PREV=$REC/tree189.manifest           # 批 186 收盘件（21 条）——本批起点
PREV_N=21
NEW_N=23                             # 21 沿用（含 main.cj 更新 sha）+ 新登 tunnel.cj + 新登 189A 面
LOG=$O/close190.log
WANT185=${WANT185:-40}
WANT189=${WANT189:-26}
WANT_ARMS=${WANT_ARMS:-6}            # NC190 六臂
WANT_KEYS=${WANT_KEYS:-50}
WANT_FULL=${WANT_FULL:-15624}        # 基数 15598（批 184/185/186 三轮实测）+ 新面净增 26
WANT_LD=${WANT_LD:-0}                # #106 处置后残站清零
WANT_LOCK=${WANT_LOCK:-730}
WANT_TLOCK=${WANT_TLOCK:-25}
# 批 186 出货钉值（art189 §判定 打出来的那一对，close190 只验"还没漂"）：
#   本批动了 src ⇒ art190 §4 必须验 core/cli 双双漂离，两侧合起来才证明包里有本批处置。
OLD_CORE=7a50a964fba70f5038a77423dce76cbcca563080bfc4f881769f285976644c6f
OLD_CLI=d76e8c738b18fc5687aa526da18cba31f3c04519e357141fd4454de87c53704b
MAN=$O/tree190.manifest
run(){ runuser -u zen -- bash -c "$1"; }

mkdir -p "$O"; : > "$LOG"
say(){ printf '%s\n' "$*" | tee -a "$LOG"; }
die(){ say "CLOSE190: FAIL $*"; exit 1; }
DONE=0
trap 'rc=$?; [ "$DONE" = 1 ] || printf "CLOSE190: FAIL (异常退出 rc=$rc @%s，判定行由 trap 兜底，坑 561/580)\n" "$(date +%T)" | tee -a "$LOG"' EXIT
[ "$(id -u)" = 0 ] || die "本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"

# ---- 0) 链条前置（坑 499）----
say "== 0) 链前置 =="
RID=$(cat "$O/step190.rid" 2>/dev/null)
[ -n "$RID" ] || die "读不到 $O/step190.rid ⇒ 无法判定 step190 是否本轮跑过（先跑 step190.sh）"
wt=0
until grep -q "^STEP190: .*$RID" "$O/step190.log" 2>/dev/null; do
  sleep 20; wt=$((wt + 20))
  [ "$wt" -lt 18000 ] || die "等 step190 判定行超 5h（rid=$RID）⇒ 它多半被硬杀/没起，不收盘"
done
# 判定行形状「STEP190: OK rid=<RID>  (…)」——模式里必须带 "rid="（坑 588：只写 "OK $RID" 会把绿读成未绿）
grep -q "^STEP190: OK rid=$RID" "$O/step190.log" \
  || die "step190 本轮未绿：$(grep -a "^STEP190: .*$RID" "$O/step190.log")"
grep -q "pass 期望 $WANT_FULL=" "$O/step190.log" \
  || die "step190.log 判定行里没有「pass 期望 $WANT_FULL=」⇒ 收盘基数与入树腿不同源"
for pair in "nc188:NC188" "nc190:NC190"; do
  lg=${pair%%:*}; tag=${pair##*:}
  [ -s "$O/$lg.log" ] || die "缺 $O/$lg.log 或零字节（坑 536）"
  grep -q "^$tag: OK" "$O/$lg.log" || die "$lg.log 无 $tag: OK 判定行"
done
# NC188 必须晚于本轮基线，否则它判的是上一批那把尺（0 站点是新基线才有的形状）
[ "$O/nc188.log" -nt "$O/baseline.json" ] || die "nc188.log 不比 baseline.json 新 ⇒ 哨兵链读的是旧基线"
say "  链前置：STEP190: OK rid=$RID + NC188/NC190 双 OK 在盘且 NC188 新于基线 + 基数同源($WANT_FULL)"

# ---- 1) 改动集双尺（本批动了 src ⇒ "零改动"那把尺失效，换成"恰等于该件"+内容指纹）----
say "== 1) 改动集与处置形状 =="
git -C "$K" rev-parse --verify HEAD >/dev/null 2>&1 || die "$K 里 git 读不到 HEAD ⇒ 改动集尺是空转的（坑 588）"
chS=$(git -C "$K" diff --name-only HEAD -- src | tr '\n' ' ')
if [ -z "${chS// }" ]; then
  git -C "$K" show "HEAD:$SRC106" | grep -q 'MatchStep.MetaUpdate' \
    || die "src 改动集为空且 HEAD 的 $SRC106 没有处置形状 ⇒ 本批根本没入树"
  say "  src 改动集=[] ⇒ 本批已提交，改核 HEAD 形状：含 MatchStep.MetaUpdate"
  want_dirty=0
else
  [ "$chS" = "$SRC106 " ] || die "src 改动集=[$chS]（须恰为 $SRC106）"
  want_dirty=1
fi
[ "$(git -C "$K" status --porcelain src | wc -l)" = "$want_dirty" ] \
  || die "git status --porcelain src 行数 ≠ $want_dirty"
out=$(git -C "$K" status --porcelain | awk '{print $2}' | grep -v '^tools/refactor-gate/' | grep -v "^$K/$SRC106$" | grep -v "^$SRC106$" | grep -v '^$' | head -5 | tr '\n' ' ')
[ -z "$out" ] || die "改动集外溢到 tools/refactor-gate + $SRC106 之外：[$out]"
nMark=$(grep -rl '__nc190_\|NC190 诱饵\|NC-190-\|__nc188_\|__nc189_' "$K/src" 2>/dev/null | wc -l)
[ "$nMark" = 0 ] || die "产品树残留注入痕文件 $nMark 个 ⇒ 对照臂写穿了硬链接副本（坑 489/620）"
for f in "$PRE190" "$POST190"; do
  [ -s "$f" ] || die "缺对照快照 $f ⇒ 『处置真在树里 / 反证腿已还原』没有对照物（坑 536）"
done
nowsha=$(sha256sum "$K/$SRC106" | cut -d' ' -f1)
[ "$nowsha" != "$(sha256sum "$PRE190" | cut -d' ' -f1)" ] || die "现件与改前快照同 sha ⇒ 处置不在树里"
[ "$nowsha" = "$(sha256sum "$POST190" | cut -d' ' -f1)" ] \
  || die "现件 sha ${nowsha:0:12}… ≠ teeth189a 还原基准 ${POST190##*/} 的 ${#nowsha}…⇒ 反证腿之后树又被改过，收盘判的不是那棵树"
grep -q 'MatchStep.MetaUpdate' "$K/$SRC106" || die "现件不含 MatchStep.MetaUpdate ⇒ 处置形状不是本批定案那一版"
grep -q 'MatchStep' "$PRE190" && die "改前快照已含 MatchStep ⇒ 快照取的不是改前件（坑 489）"
grep -q 'configMux.lock()' "$PRE190" && grep -q 'rematchProxy.DialContext' "$PRE190" \
  || die "改前快照不含 'lock 在前 Dial 在后' 的形状 ⇒ B/C 两臂的对照物是假的"
[ "$(stat -c %U:%G "$K/$SRC106")" = "zen:zen" ] \
  || die "$SRC106 属主 $(stat -c %U:%G "$K/$SRC106") ≠ zen:zen ⇒ root 改过产品树，cp -al 腿会假过（坑 541）"
run "cd $G && python3 facts_guard.py $K $O/facts.190.ld.json" >/dev/null 2>&1 \
  || die "facts.190.ld.json 与现树不同批（坑 631）⇒ 收盘前的账不是这棵树"
run "cd $G && python3 gate.py --root $K > $O/facts.close190.json" || die "gate.py 收盘重采失败"
[ -s "$O/facts.close190.json" ] || die "收盘采集件零字节（坑 536）"
python3 - "$O/facts.close190.json" "$O/baseline.json" "$SRC106" "$WANT_TLOCK" "$WANT_LOCK" "$WANT_LD" 2>&1 <<'PY' | tee -a "$LOG"
import json, sys
f = json.load(open(sys.argv[1], encoding="utf-8"))
b = json.load(open(sys.argv[2], encoding="utf-8"))
src, want_tlock, want_lock, want_ld = sys.argv[3], int(sys.argv[4]), int(sys.argv[5]), int(sys.argv[6])
lk = dict(f["lock_files_data"]).get(src)
print(f"  收盘现采：{src} 的 .lock()={lk}（须 {want_tlock}） lock_total={f['lock_total']}（须 {want_lock}）")
print(f"           lockdial_total={f['lockdial_total']} 站点={f['lockdial_sites']} 基线={b['lockdial_total']}")
assert lk == want_tlock, f"{src} 的锁数 {lk} ≠ {want_tlock} ⇒ 处置靠加锁/减锁绕过了，本批主张（只搬锁内外）不成立"
assert f["lock_total"] == want_lock == b["lock_total"], "全树锁账与基线/期望不符 ⇒ 收盘态与重定基线时不是同一棵树"
assert f["lockdial_total"] == want_ld == b["lockdial_total"] == 0, \
    f"站点账 {f['lockdial_total']}/{b['lockdial_total']} ≠ 0 ⇒ #106 清零没落进账"
assert f["lockdial_sites"] == [] and f["lockdial_map"] in ({}, []), f"清零不彻底：{f['lockdial_sites']}"
PY
[ "${PIPESTATUS[0]}" = 0 ] || die "收盘态锁账/站点账不符"
say "  改动集恰为 $SRC106 + 注入痕 0 + 属主 zen:zen + 锁账两值不动 + 站点账 0 且空 + sha 与还原基准同值"

# ---- 2) NC190 读数复查（日志逐字 ⇔ 记录件固化串）----
say "== 2) NC190 读数复查（六臂逐字 + 记录件 TUNLD-190-106.md 同源）=="
NL=$O/nc190.log
line=$(grep -aE "^臂数 [0-9]+ 通过 [0-9]+ 失败 [0-9]+" "$NL" | tail -1)
read -r N P Fz <<<"$(sed -E 's/^臂数 ([0-9]+) 通过 ([0-9]+) 失败 ([0-9]+).*/\1 \2 \3/' <<<"$line")"
[ "${N:-x}" = "$WANT_ARMS" ] && [ "${P:-x}" = "$WANT_ARMS" ] && [ "${Fz:-x}" = "0" ] \
  || die "NC190 臂账 $line ≠ $WANT_ARMS/$WANT_ARMS/0"
[ "$(grep -acE '^\[BAD' "$NL")" = "0" ] || die "nc190.log 有 BAD 臂"
[ "$(grep -acE '^\[OK ' "$NL")" = "$WANT_ARMS" ] || die "OK 行数 $(grep -acE '^\[OK ' "$NL") ≠ $WANT_ARMS（恒等式的另一头）"
grep -qaF "GUARD" "$NL" || die "nc190.log 没跑采集件同批闸（坑 631）⇒ 臂账可能读的是旧树"
# 六条"有牙"的串必须逐字在盘：回退点名 / 诱饵假绿自证 / 换锁三账同现形 / 基线两向的 NOTE 原文
for probe in "lockdial_total=0->1" "tunnel.cj" "DialContext" "剥离后 0 条" \
             "removed 21027->21434" "lock_total=730->731" \
             "('src/tunnel/tunnel.cj', 25, 26)" "S_lockdial 收窄 1 -> 0" "须重定基线"; do
  grep -qaF "$probe" "$NL" || die "nc190.log 缺关键串「$probe」⇒ 该臂的牙不在盘上"
done
say "  六臂 OK 行 $WANT_ARMS 条、无 BAD、九条牙串齐（回退即红 / 诱饵不红 / 换锁照样红三账 / 基线账两向 1->0）"
RECDOC=$REC/TUNLD-190-106.md
[ -s "$RECDOC" ] || die "缺记录件 $RECDOC 或零字节（坑 536）⇒ 文档没写就先别收盘"
for probe in "臂数 6 通过 6 失败 0" "lockdial_total 1 -> 0" "730" "21027" "须重定基线" \
             "pass=22 fail=4" "b92761d4764c" "15624"; do
  grep -qF "$probe" "$RECDOC" || die "记录件 TUNLD-190-106.md 缺固化串「$probe」⇒ 文档与执行件分叉（坑 611）"
done
say "  记录件与 nc190.log/teeth189a.log 同源（8 条固化串逐字回查通过）"

# ---- 3) 基线方向性：除本批账以外零改动（step190 ⑥ 核过键集，这里补钉死键那一半）----
say "== 3) 基线方向性 =="
python3 - "$O/baseline.json.pre190" "$O/baseline.json" "$WANT_KEYS" "$K" "$O/facts.190.ld.json" 2>&1 <<'PY' | tee -a "$LOG"
import json, subprocess, sys
old, new, want, repo, facts_p = json.load(open(sys.argv[1], encoding="utf-8")), json.load(open(sys.argv[2], encoding="utf-8")), int(sys.argv[3]), sys.argv[4], sys.argv[5]
assert len(new) == want and len(old) == want, f"键数 old={len(old)} new={len(new)} 都须 {want} ⇒ 本批口径是改值不是换尺子"
assert list(old) == list(new), "键序变了"
# 整尺必须是现采读数：任何一键与 facts 不同值就是"手填基线"（lex_* 按 judge.py:51 不入基线，不比）。
fa = json.load(open(facts_p, encoding="utf-8"))
hand = [k for k in new if k in fa and new[k] != fa[k]]
assert not hand, f"基线有 {len(hand)} 键与现采 facts.190.ld.json 不同值 ⇒ 是手改不是重采：{hand}"
print(f"  基线 50 键与现采采集件逐键相同（重采有出处，非手填）")
core = {"head", "lockdial_sites", "lockdial_total", "lockdial_map", "lockdial_by_file"}
# lines 是本批唯一的非哨兵漂移（动了 src 必动行数）。与 step190 §⑥ 同一条尺：不放宽成白名单，
# 而是要求净增与 git numstat 对上；对不上就是改了没点名的件（坑 635 同族）。
ATTR = {"lines"}
ns = subprocess.run(["git", "-C", repo, "diff", "--numstat", "HEAD", "--", "src"],
                    capture_output=True, text=True).stdout.strip()
if not ns:
    ns = subprocess.run(["git", "-C", repo, "show", "--numstat", "--format=", "HEAD", "--", "src"],
                        capture_output=True, text=True).stdout.strip()
rows = [(int(x[0]), int(x[1]), x[2]) for x in (l.split("\t") for l in ns.splitlines() if l)]
assert rows, "取不到 src 的 numstat ⇒ lines 的漂移没有出处（坑 587）"
net = sum(a - d for a, d, _ in rows)
ch = [k for k in new if old[k] != new[k]]
stray = sorted(set(ch) - core - ATTR)
print(f"  变动 {len(ch)} 键：本批账 {sorted(set(ch) & core)} / 行数账 {sorted(set(ch) & ATTR)} / 越界 {stray}")
for k in sorted(set(ch) & ATTR):
    assert new[k] - old[k] == net, \
        f"{k} 漂了 {new[k] - old[k]} 而 numstat 净增 {net} ⇒ 改了没点名的件"
    print(f"  {k} 归因：{old[k]} -> {new[k]}（{net:+d}）== numstat "
          f"{[(f'+{a}/-{d}', f) for a, d, f in rows]}")
assert not stray, (f"除 head + lockdial_* + 已归因的 lines 以外还有键被无声改动：{stray}"
                   f"（pre190 是上一批刚回灌的尺，本批没有并账可解释）")
pinned = ["lock_total", "lock_files_data", "lock_by_module", "lock_top_files", "mutex_total",
          "hot_locks", "ipc_total", "ipc_sites", "ipc_by_file", "ipc_pattern",
          "ctl_side", "boundary_violations", "xsync_call_total", "eq_ops", "packages",
          "files", "pkg_edges", "pkg_edge_list", "module_edges", "lockdial_pattern"]
missing = [k for k in pinned if k not in new or k not in old]
assert not missing, f"钉死清单里的键不在基线里（尺子没这条账，判据是空转）：{missing}"
moved = [k for k in pinned if old[k] != new[k]]
assert not moved, f"钉死键出现漂移：{moved}（锁账/IPC 账/控制面/边界/结构 本批一律不许动）"
assert new["lockdial_total"] == 0 and old["lockdial_total"] == 1, \
    f"重定方向不对 {old['lockdial_total']} -> {new['lockdial_total']}（#106 是清零，须 1 -> 0）"
head = subprocess.run(["git", "-C", repo, "rev-parse", "--short=7", "HEAD"],
                      capture_output=True, text=True).stdout.strip()
assert str(new["head"]).startswith(head) or head.startswith(str(new["head"])[:7]), \
    f"基线 head={new['head']} 不是当前 HEAD {head} ⇒ 尺子采自另一棵树（坑 631）"
print(f"  ⇒ 越界 0 / 20 个钉死键零动 / 方向 1->0 / head 与当前 HEAD 同点（{head}）")
PY
[ "${PIPESTATUS[0]}" = 0 ] || die "基线方向性不符"
tail -c 1 "$O/baseline.json" | od -c | head -1 | grep -q '\\n' || die "baseline.json 末尾无换行 ⇒ 重定基线时换了写法"
python3 - "$O/baseline.json" 2>&1 <<'PY' | tee -a "$LOG"
import json, sys
raw = open(sys.argv[1], encoding="utf-8").read()
d = json.loads(raw)
assert raw == json.dumps(d, indent=2, ensure_ascii=True) + "\n", \
    "写法不是 indent=2 + ensure_ascii=True + 末尾换行 ⇒ 下批 diff 会全是噪声"
print("  baseline 写法自证：round-trip 逐字节相同（重定基线没换口径）")
PY
[ "${PIPESTATUS[0]}" = 0 ] || die "基线写法自证不过"

# ---- 4) 面锚点：旧面 sha 不换（本批只加面）+ 新面 26 条八组 + 五条点名 ----
say "== 4) 面锚点 =="
nChk=$(grep -c 'check("realnest185\.' "$FACE185")
[ "$nChk" = "$WANT185" ] || die "旧面 185A 判据数=$nChk ≠ $WANT185（本批只加新面，不该动 185A）"
for grp in "marshal:17" "rawconfig:2" "premis:7" "provider:11" "chain:3"; do
  g=${grp%%:*}; want=${grp##*:}; got=$(grep -c "check(\"realnest185\.$g\." "$FACE185")
  [ "$got" = "$want" ] || die "185A 组 $g 条数 $got ≠ $want（总数对但分组漂）"
done
[ -s "$PREV" ] || die "缺起点清单 $PREV（坑 536）"
[ "$(wc -l < "$PREV")" = "$PREV_N" ] || die "批 186 清单条目数=$(wc -l < "$PREV")（应为 $PREV_N，坑 549/578）"
oldface=$(awk '$2 ~ /t_realnest185\.cj$/{print $1}' "$PREV")
nowface=$(sha256sum "$FACE185" | cut -d' ' -f1)
[ -n "$oldface" ] && [ "$oldface" = "$nowface" ] \
  || die "旧面 sha 变了（${oldface:0:12}… → ${nowface:0:12}…）⇒ 本批只加新面，漂了就是顺手改了 185A"
n189=$(grep -c 'check("189 ' "$FACE189")
[ "$n189" = "$WANT189" ] || die "新面 189A 判据数=$n189 ≠ $WANT189（恒等式 pass+fail==$WANT189 才成立）"
sum=0
for grp in "probe:3" "inside:3" "rematch:4" "reload:3" "rescan:2" "metadata:4" "fail:4" "miss:3"; do
  g=${grp%%:*}; want=${grp##*:}; got=$(grep -c "check(\"189 $g" "$FACE189")
  [ "$got" = "$want" ] || die "189A 组 $g 条数 $got ≠ $want"
  sum=$((sum + got))
done
[ "$sum" = "$WANT189" ] || die "189A 分组求和 $sum ≠ 总数 $WANT189（有一条没进组 ⇒ 后面有人改名就查不出）"
for probe in "189 probe free when idle" "189 probe blocked while scan holds lock" \
             "189 probe free during rematch dial" "189 reload lands during dial window" \
             "189 rematch cycle dials once"; do
  grep -qF "$probe" "$FACE189" || die "新面缺点名判据「$probe」"
done
say "  185A 40 条（17/2/7/11/3）且 sha 与批 186 同值不换（${nowface:0:12}…）；189A 26 条八组求和相符 + 5 条点名在盘"
say "  新面 sha12=$(sha256sum "$FACE189" | cut -c1-12)（新登记件，批 188 起它就是「不许漂」的那一把尺）"

# ---- 5) 树指纹：21 条起点里只许 main.cj 漂，且漂离必须可归因；新登两件 ⇒ 23 条 ----
say "== 5) 树指纹（起点 $PREV_N 条 + 新登 2 件）=="
python3 - "$PREV" "$MAN" "$MAIN" "$K/$SRC106" "$FACE189" 2>&1 <<'PY' | tee -a "$LOG"
import hashlib, sys
prev_p, man_p, main_p, tunnel_p, face_p = sys.argv[1:6]
def sha(p):
    return hashlib.sha256(open(p, "rb").read()).hexdigest()
prev = {}
for ln in open(prev_p, encoding="utf-8"):
    h, f = ln.split()
    prev[f] = h
drift = [f for f, h in prev.items() if sha(f) != h]
print(f"  起点 {len(prev)} 条，漂离 {len(drift)} 条：{drift}")
assert drift == [main_p], f"漂离集必须恰为 {{verify/src/main.cj}}（本批只登记新面），实得 {drift}"
txt = open(main_p, encoding="utf-8").read()
assert txt.count("tMatchLock189()") == 2, "main.cj 里 tMatchLock189() 调用数 ≠ 2（全量面表 + VERIFY_ONLY 分支各一处）"
assert 'VERIFY_ONLY") == "189A"' in txt, "main.cj 的 189A 冒烟入口没了 ⇒ 漂离不是登记，单面复跑腿会断"
n189 = len([l for l in txt.splitlines() if "189" in l])
assert n189 == 4, f"main.cj 里含 189 的行数 {n189} ≠ 4 ⇒ 这次漂离混了没点名的改动，须单独归因"
rows = [(sha(p), p) for p in prev] + [(sha(p), p) for p in (tunnel_p, face_p)]
rows.sort(key=lambda x: x[1])
with open(man_p, "w", encoding="utf-8") as f:
    for h, p in rows:
        f.write(f"{h}  {p}\n")
print(f"  ⇒ 其余 {len(prev) - 1} 条逐字节同值；漂离可归因（189 相关行恰 4 + 两处登记齐）")
PY
[ "${PIPESTATUS[0]}" = 0 ] || die "树指纹不符（本批改动溢出到没点名的件）"
[ "$(wc -l < "$MAN")" = "$NEW_N" ] || die "manifest 条数=$(wc -l < "$MAN") ≠ $NEW_N"
[ "$(awk '{print $2}' "$MAN" | sort | uniq -d | wc -l)" = 0 ] || die "manifest 有重复路径"
grep -q "$SRC106\$" "$MAN" || die "新盘没登记 $SRC106 ⇒ 批 188 的起点缺本批改过的件"
grep -q 't_matchlock189\.cj$' "$MAN" || die "新盘没登记 189A 面 ⇒ 下批「旧面不许漂」少一把尺"
[ -e "$REC/tree190.manifest" ] && die "$REC/tree190.manifest 已存在 ⇒ 归档会覆盖上一批读数（坑 528），先改名再收盘"
cp -p "$MAN" "$REC/tree190.manifest" || die "清单归档到 records/ 失败 ⇒ 批 188 的起点没了（票 12 F11）"
cmp -s "$MAN" "$REC/tree190.manifest" || die "归档件与 $MAN 不同（cp 半程失败）"
say "  $PREV_N 条起点中 20 条同 sha + main.cj 漂离已归因 + 新登 2 件 ⇒ $NEW_N 条已归档 records/tree190.manifest"

# ---- 6) 全量 + 单面冒烟读数自洽与本轮性 ----
say "== 6) 全量/冒烟读数 =="
[ -s "$O/g0.log" ] || die "缺 $O/g0.log 或零字节（坑 536）"
if [ -f "$O/g0.log.pre190" ]; then
  [ "$O/g0.log" -nt "$O/g0.log.pre190" ] || die "g0.log 不比 g0.log.pre190 新 ⇒ 判的是上一批遗留读数（票 12 F7）"
  say "  本轮性钉过：g0.log 晚于 g0.log.pre190（step190 §5 已把旧件摘走）"
else
  [ "$O/g0.log" -nt "$O/step190.rid" ] || die "没有 pre190 且 g0.log 不比 step190.rid 新 ⇒ g0.log 早于本轮"
fi
ng=$(grep -cE "^round[0-9]+ rc=0 exc=0 pass=$WANT_FULL fail=0" "$O/g0.log")
[ "$ng" = 3 ] || die "g0.log 里合格轮=$ng（须 3 轮 pass=$WANT_FULL fail=0）"
np=$(grep -oE "^round[0-9]+ rc=0 exc=0 pass=[0-9]+ fail=0" "$O/g0.log" | grep -oE 'pass=[0-9]+' | sort -u | wc -l)
[ "$np" = 1 ] || die "三轮 pass 读数不唯一（$np 种）⇒ 跑测期间树被动过"
ns=$(grep -cE "^  smoke[0-9]+ pass=$WANT189 fail=0 RESULT: PASS" "$O/step190.log")
[ "$ns" = 3 ] || die "step190.log 里单面冒烟合格轮=$ns（须 3 轮 pass=$WANT189 fail=0）⇒ 新面没进全量前的复跑证据"
[ -s "$O/step190.legsall.txt" ] || die "缺 step190.legsall.txt（坑 536）"
grep -q 'VERDICT: GREEN' "$O/step190.legsall.txt" || die "legs=all 不是 GREEN：$(tail -2 "$O/step190.legsall.txt")"
say "  全量三轮 pass=$WANT_FULL fail=0 唯一 + 189A 冒烟三轮 pass=$WANT189 全绿 + legs=all GREEN 在盘"

# ---- 7) 工件起点自证（重建归 art190，本腿只验"还没漂"）----
say "== 7) 工件起点 =="
[ -s "$ART/SHA256SUMS" ] || die "缺 $ART/SHA256SUMS（坑 536）"
for pair in "harbor-core-linux-x86_64:$OLD_CORE" "miaomeng-cli-linux-x86_64:$OLD_CLI"; do
  f=${pair%%:*}; want=${pair##*:}
  got=$(awk -v F="$f" '$2==F{print $1}' "$ART/SHA256SUMS")
  real=$(sha256sum "$ART/$f" | cut -d' ' -f1)
  [ "$got" = "$want" ] || die "$f 在 SHA256SUMS 里是 ${got:0:12}… ≠ 批 186 出货 ${want:0:12}…（工件起点已被人动过，包体账的对照侧不可信）"
  [ "$real" = "$got" ] || die "$f 盘上实算 ${real:0:12}… 与 SUMS 记录不符"
  say "  工件起点仍是批 186 值：$f ${got:0:16}…（本批动了 src ⇒ art190 §4 必须验它漂离）"
done

# ---- 8) 台架 ↔ 仓内 19 件逐字节一致（坑 542，清单与 step190 ② 逐字同）----
say "== 8) 台架 ↔ 仓内对拍 =="
fail8=0; n8=0
for f in gate.py judge.py lex_strip.py test_lex_strip.py teeth163.py teeth164.py teeth165.py \
         facts_guard.py nc188.py nc188.sh nc189.py nc189.sh step189.sh close189.sh \
         teeth189a.sh nc190.py nc190.sh step190.sh close190.sh; do
  [ -s "$G/$f" ] || { say "  FATAL 缺台架件 $G/$f（坑 536）"; fail8=1; continue; }
  cmp -s "$G/$f" "$GG/$f" || { say "  FATAL $f 台架与仓内不一致（坑 542）"; fail8=1; }
  n8=$((n8 + 1))
done
[ "$fail8" = 0 ] || die "台架↔仓内对拍不过"
[ "$n8" = 19 ] || die "对拍件数 $n8 ≠ 19（清单被改过，与 step190 ② 不同源）"
say "  台架↔仓内 $n8 件 cmp 全一致（含 facts_guard.py 与本件自身）"

# ---- 9) 链件文本自证（坑 619/621）----
say "== 9) 链件反引号哨兵 =="
BT=$(printf '\140')
bad9=
for p in teeth189a.sh nc190.sh step190.sh close190.sh; do
  [ -f "$G/$p" ] || continue
  hits=$(grep -nP "\"[^\"]*$BT" "$G/$p" | grep -vE '^[0-9]+:[[:space:]]*#' | head -3)
  [ -z "$hits" ] || bad9="$bad9
$(printf '  %s 第 %s 行：双引号串内有反引号' "$p" "$(printf '%s' "$hits" | cut -d: -f1 | paste -sd/ -)" | cut -c1-120)"
done
[ -z "$bad9" ] || die "链件双引号串内出现反引号（坑 619/621）：$bad9"
say "  坑 619 哨兵：链件双引号串内零反引号"

DONE=1
say "CLOSE190: OK 改动集恰为 $SRC106（锁数 $WANT_TLOCK 不变 / 站点账 $WANT_LD 且空 / 注入痕 0 / sha 与还原基准同值）+ NC190 六臂逐字在盘且与记录件同源 + 基线越界 0 且 20 钉死键零动（方向 1->0）+ 185A 40 条 sha 不换 + 189A 26 条八组 + 树指纹 20 条同值仅 main.cj 归因漂离并新登 2 件共 $NEW_N 条 + 全量三轮 $WANT_FULL 唯一 + 冒烟三轮 $WANT189 + 工件起点未漂 + 19 件一致 + 无反引号 $(date +%T)"
say done
exit 0
