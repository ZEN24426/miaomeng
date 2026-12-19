#!/bin/bash
# 批 186 收盘腿（脚本号 = 批号 + 3 ⇒ 189）：链前置 → 改动集双尺 → NC189 读数复查 →
#                基线"只动该动的"方向性 → 面 sha 不换 → 树指纹 20 条全同 + 新登 ssh.cj → 出货链前置自证。
#
# 形状照 close186（**动了 src** 的那一类），不照 close188（双零改动）：
#   本批 src 恰改一件 src/adapter/outbound/ssh.cj（#170 持锁拨号处置），verify 面零改动。
#   ⇒ 面 sha 与批 185 同向：**必须不换**（换了就是有人在"只改内核"的批里顺手改了面）；
#   ⇒ 工件**不能沿用**：core/cli 必须漂离批 185 钉值——但那是 art189 的活，
#     本腿只验"收盘起点工件仍是批 185 值 + SHA256SUMS 自洽"（两侧合起来才证明出货件真有本批处置）。
#
# 本腿独有的新尺（step189 已核的部分不重复核，缺的是方向性的另一半）：
#   1) 基线**并账**的成因逐键点名：pre189 是批 183 旧尺（e927c46 / 475 件）上追加哨兵键的
#      混合品，本批整刷到现树会带出批 177–179 攒下的 8 个树键漂移。step189 只证"这些键与
#      现采同值"；本腿再证"除这 8 键 + lockdial_* 以外，**判定相关键零改动**"——
#      否则"顺手放宽尺子"和"整刷"在 step 侧是同一个颜色。
#   2) 面 sha 与批 185 收盘同值（走 tree188.manifest 的仓内副本，不走 out/，票 12 F11）；
#      20 条树指纹**全部**同 sha：ssh.cj 不在清单里，所以本批改 src 也不该让任何一条漂——
#      漂了就说明动了没点名的件。新盘 21 条（20 沿用 + 新登 ssh.cj），批 187 的 PREV_N=21。
#   3) NC189 的固化串回到记录件 SSHLD-189-170.md（文档 = 执行件，坑 611 的记账面）。
#
# 纪律：坑 499 前置不齐不许记绿；坑 528 归档不覆盖；坑 536 零字节即 FATAL；
#      坑 542 台架件与仓内副本逐字节一致（14 件，含本件自身）；坑 549/578 起点按内容比且条数钉死；
#      坑 561/580 判定行自己 tee 落盘；坑 587 期望值只引已固化原件；坑 619/621 链件双引号串内禁反引号；
#      坑 631 采集件比树旧即 FATAL。
set -u
export LC_ALL=C
G=${G:-/home/zen/cjtmp/gate}
O=$G/out
K=${K:-/home/zen/MiaoMeng/miaomeng}
V=/home/zen/MiaoMeng/verify
GG=$K/tools/refactor-gate/gate
REC=$K/tools/refactor-gate/records
ART=/home/zen/MiaoMeng/artifacts/beta1
FACE=$V/src/t_realnest185.cj
SRC170=src/adapter/outbound/ssh.cj
SNAP=$O/ssh.cj.pre189
PREV=$REC/tree188.manifest          # 批 185 收盘件（20 条）——本批起点
PREV_N=20
NEW_N=21                            # 20 沿用 + 新登 $SRC170
WANTN=${WANTN:-40}                  # 185A 面判据数（本批不该动面）
WANT_ARMS=${WANT_ARMS:-6}           # NC189 六臂
WANT_KEYS=${WANT_KEYS:-50}
WANT_FULL=${WANT_FULL:-15598}       # 批 184 实测；本批 PLUS=0（处置没加面）
WANT_LD=${WANT_LD:-1}               # #170 后唯一残站 = tunnel.cj（挂账 #106）
# 批 185 出货钉值（close188 §7 逐字验过的那一对）：本批动了 src ⇒ art189 必须验它漂离
OLD_CORE=2886ef7e661ee591ad3113df768d9219b150b39541e107167d658a29c2f27d5d
OLD_CLI=c159f8599d698ac38f45e69571786bcd453c50396d3da34b77a5199750e8e9ce
MAN=$O/tree189.manifest

exec > >(tee "$O/close189.log") 2>&1
DONE=0
trap 'rc=$?; [ "$DONE" = 1 ] || echo "CLOSE189: FAIL (异常退出 rc=$rc @$(date +%T)，判定行由 trap 兜底，坑 561/580)"' EXIT

# ---- 0) 链条前置（坑 499）----
RID=$(cat "$O/step189.rid" 2>/dev/null)
[ -n "$RID" ] || { echo "STOP189 读不到 $O/step189.rid ⇒ 无法判定 step189 是否本轮跑过（先跑 step189.sh）"; exit 1; }
wt=0
until grep -q "^STEP189: .*$RID" "$O/step189.log" 2>/dev/null; do
  sleep 20; wt=$((wt + 20))
  [ "$wt" -lt 18000 ] || { echo "STOP189 等 step189 判定行超 5h（rid=$RID）⇒ 它多半被硬杀/没起，不收盘"; exit 1; }
done
# 判定行形状「STEP189: OK rid=<RID>  (…)」——模式里必须带 "rid="（坑 588：只写 "OK $RID" 会把绿读成未绿）
grep -q "^STEP189: OK rid=$RID" "$O/step189.log" \
  || { echo "STOP189 step189 本轮未绿：$(grep -a "^STEP189: .*$RID" "$O/step189.log")"; exit 1; }
grep -q "pass 期望 $WANT_FULL=" "$O/step189.log" \
  || { echo "STOP189 step189.log 判定行里没有「pass 期望 $WANT_FULL=」⇒ 收盘基数与入树腿不同源"; exit 1; }
for pair in "nc188:NC188" "nc189:NC189"; do
  lg=${pair%%:*}; tag=${pair##*:}
  [ -s "$O/$lg.log" ] || { echo "STOP189 缺 $O/$lg.log 或零字节（坑 536）"; exit 1; }
  grep -q "^$tag: OK" "$O/$lg.log" || { echo "STOP189 $lg.log 无 $tag: OK 判定行"; exit 1; }
done
echo "  链前置：STEP189: OK rid=$RID + NC188/NC189 双 OK 在盘 + 基数同源($WANT_FULL)"

# ---- 1) 改动集双尺（本批动了 src，"零改动"那把尺失效，换成"恰等于该件"+内容指纹）----
git -C "$K" rev-parse --verify HEAD >/dev/null 2>&1 \
  || { echo "CLOSE189: FAIL $K 里 git 读不到 HEAD ⇒ 改动集尺是空转的（坑 588）"; exit 1; }
chS=$(git -C "$K" diff --name-only HEAD -- src | tr '\n' ' ')
[ "$chS" = "$SRC170 " ] || { echo "CLOSE189: FAIL src 改动集=[$chS]（须恰为 $SRC170）"; exit 1; }
nMark=$(grep -rl '__nc188_\|__nc189_\|NC189 诱饵\|NC-188-\|NC-189-' "$K/src" 2>/dev/null | wc -l)
[ "$nMark" = 0 ] || { echo "CLOSE189: FAIL 产品树残留注入痕文件 $nMark 个 ⇒ 对照臂写穿了硬链接副本（坑 489/620）"; exit 1; }
[ "$(git -C "$K" status --porcelain src | wc -l)" = 1 ] \
  || { echo "CLOSE189: FAIL git status --porcelain src 不是恰 1 行"; exit 1; }
out=$(git -C "$K" status --porcelain | awk '{print $2}' | grep -v '^tools/refactor-gate/' | grep -v "^$K/$SRC170$" | grep -v "^$SRC170$" | grep -v '^$' | head -5 | tr '\n' ' ')
[ -z "$out" ] || { echo "CLOSE189: FAIL 改动集外溢到 tools/refactor-gate + $SRC170 之外：[$out]"; exit 1; }
[ -s "$SNAP" ] || { echo "CLOSE189: FAIL 缺改前快照 $SNAP ⇒ 『处置真在树里』没有对照物（坑 536）"; exit 1; }
nowsha=$(sha256sum "$K/$SRC170" | cut -d' ' -f1); oldsha=$(sha256sum "$SNAP" | cut -d' ' -f1)
[ "$nowsha" != "$oldsha" ] || { echo "CLOSE189: FAIL 现件与改前快照同 sha ⇒ 处置根本不在树里"; exit 1; }
grep -q 'AtomicOptionReference<ssht.SshClient>' "$K/$SRC170" \
  || { echo "CLOSE189: FAIL 现件不含 AtomicOptionReference<ssht.SshClient> ⇒ 处置形状不是本批定案的那一版"; exit 1; }
grep -q 'AtomicOptionReference' "$SNAP" \
  && { echo "CLOSE189: FAIL 快照件已含 AtomicOptionReference ⇒ 快照取的不是改前件（坑 489）"; exit 1; }
# 锁数与站点账：处置靠"指针搬出锁"，所以 ssh.cj 的 .lock() 计数必须仍是 2、且不再出现在持锁拨号站点里
run(){ runuser -u zen -- bash -c "$1"; }
[ "$(stat -c %U:%G "$K/$SRC170")" = "zen:zen" ] \
  || { echo "CLOSE189: FAIL $SRC170 属主 $(stat -c %U:%G "$K/$SRC170") ≠ zen:zen ⇒ root 改过产品树，cp -al 腿会假过（坑 541）"; exit 1; }
run "cd $G && python3 gate.py --root $K > $O/facts.close189.json" \
  || { echo "CLOSE189: FAIL gate.py 收盘重采失败"; exit 1; }
[ -s "$O/facts.close189.json" ] || { echo "CLOSE189: FAIL 收盘采集件零字节（坑 536）"; exit 1; }
python3 - "$O/facts.close189.json" "$O/baseline.json" "$SRC170" <<'PY' || { echo "CLOSE189: FAIL 收盘态锁账/站点账不符"; exit 1; }
import json, sys
f = json.load(open(sys.argv[1], encoding="utf-8"))
b = json.load(open(sys.argv[2], encoding="utf-8"))
src = sys.argv[3]
lk = dict(f["lock_files_data"]).get(src)
print(f"  收盘现采：{src} 的 .lock()={lk}（须 2） lock_total={f['lock_total']}（须 {b['lock_total']}）")
print(f"           lockdial_total={f['lockdial_total']} 站点={f['lockdial_sites']}")
assert lk == 2, f"{src} 的锁数 {lk} ≠ 2 ⇒ 处置靠加锁绕过了，本批主张不成立"
assert f["lock_total"] == b["lock_total"], "锁账总数与基线不符 ⇒ 收盘态与重定基线时不是同一棵树"
assert not any(src in s for s in f["lockdial_sites"]), f"现采仍有 {src} 的持锁拨号站点 ⇒ 处置没生效"
assert f["lockdial_total"] == 1 and all("tunnel.cj" in s for s in f["lockdial_sites"]), \
    f"残站账不符（须恰 1 条且在 tunnel.cj，挂账 #106）：{f['lockdial_sites']}"
PY
echo "  改动集恰为 $SRC170 + 注入痕 0 + 属主 zen:zen + 锁数 2 不变 + 持锁拨号站点已离 ssh.cj"

# ---- 2) NC189 读数复查（日志逐字 ⇔ 记录件固化串）----
NL=$O/nc189.log
echo "== 2) NC189 读数复查（六臂逐字 + 记录件 SSHLD-189-170.md 同源）=="
line=$(grep -aE "^臂数 [0-9]+ 通过 [0-9]+ 失败 [0-9]+" "$NL" | tail -1)
read -r N P Fz <<<"$(sed -E 's/^臂数 ([0-9]+) 通过 ([0-9]+) 失败 ([0-9]+).*/\1 \2 \3/' <<<"$line")"
[ "${N:-x}" = "$WANT_ARMS" ] && [ "${P:-x}" = "$WANT_ARMS" ] && [ "${Fz:-x}" = "0" ] \
  || { echo "CLOSE189: FAIL NC189 臂账 $line ≠ $WANT_ARMS/$WANT_ARMS/0"; exit 1; }
[ "$(grep -acE '^\[BAD' "$NL")" = "0" ] || { echo "CLOSE189: FAIL nc189.log 有 BAD 臂"; exit 1; }
# 四条"有牙"的串必须逐字在盘：回退点名、诱饵假绿自证、加锁回搬锁账两行、基线两向
for probe in "lockdial_total=1->2" "outbound/ssh.cj:dialerV.D" \
             "注入区段 raw 口径 1 条 / 剥离后 0 条" "removed 21013->21014" \
             "lock_total=730->731" "S_lockdial 收窄 2 -> 1"; do
  grep -qaF "$probe" "$NL" || { echo "CLOSE189: FAIL nc189.log 缺关键串「$probe」⇒ 该臂的牙不在盘上"; exit 1; }
done
[ "$(grep -acE '^\[OK ' "$NL")" = "$WANT_ARMS" ] \
  || { echo "CLOSE189: FAIL OK 行数 $(grep -acE '^\[OK ' "$NL") ≠ $WANT_ARMS"; exit 1; }
echo "  六臂 OK 行 $WANT_ARMS 条、无 BAD、四条牙串齐（回退即红 / 诱饵不红 / 加锁回搬点名 / 基线两向）"
RECDOC=$REC/SSHLD-189-170.md
[ -s "$RECDOC" ] || { echo "CLOSE189: FAIL 缺记录件 $RECDOC 或零字节（坑 536）"; exit 1; }
for probe in "臂数 6 通过 6 失败 0" "lockdial_total 2 -> 1" "730" "21013" "须重定基线"; do
  grep -qF "$probe" "$RECDOC" || { echo "CLOSE189: FAIL 记录件 SSHLD-189-170.md 缺固化串「$probe」⇒ 文档与执行件分叉（坑 611）"; exit 1; }
done
echo "  记录件与 nc189.log 同源（5 条固化串逐字回查通过）"

# ---- 3) 基线方向性：除本批账 + 并账白名单以外，判定相关键零改动 ----
python3 - "$O/baseline.json.pre189" "$O/baseline.json" "$WANT_KEYS" "$K" <<'PY' || { echo "CLOSE189: FAIL 基线方向性不符"; exit 1; }
import json, subprocess, sys
old, new, want, repo = json.load(open(sys.argv[1], encoding="utf-8")), json.load(open(sys.argv[2], encoding="utf-8")), int(sys.argv[3]), sys.argv[4]
assert len(new) == want and len(old) == want, f"键数 old={len(old)} new={len(new)} 都须 {want} ⇒ 本批口径是改值不是换尺子"
assert list(old) == list(new), "键序变了"
core = {"head", "lockdial_sites", "lockdial_total", "lockdial_map", "lockdial_by_file"}
# 并账白名单（每条都有批次出处，见 SSHLD-189-170.md §五）：批 177 常量下沉 / 批 178 socks5 拆分 /
# 批 179 的 182A 面补 FQN 覆盖。这些不是本批放宽，是 pre189 那把尺本来就混着批 183 的旧值。
merge = {"files", "lines", "pkg_edges", "pkg_edge_list", "module_edges",
         "array_index_writes_sites", "fqn_vector_verify_coverage", "factory_cases"}
ch = [k for k in new if old[k] != new[k]]
stray = [k for k in ch if k not in core | merge]
print(f"  变动 {len(ch)} 键：本批账 {sorted(set(ch) & core)} / 并账 {sorted(set(ch) & merge)} / 越界 {stray}")
assert not stray, f"判定相关键被无声改动：{stray}"
pinned = ["lock_total", "lock_files_data", "lock_by_module", "lock_top_files", "mutex_total",
          "hot_locks", "ipc_total", "ipc_sites", "ipc_by_file", "ipc_pattern",
          "ctl_side", "boundary_violations", "xsync_call_total", "eq_ops", "packages",
          "lockdial_pattern"]
# 坑 631 同族：钉死的键若根本不在尺子里，old.get/new.get 都是 None ⇒ "零动"是空转，必须现形。
missing = [k for k in pinned if k not in new or k not in old]
assert not missing, f"钉死清单里的键不在基线里（尺子没这条账，判据是空转）：{missing}"
moved = [k for k in pinned if old[k] != new[k]]
assert not moved, f"钉死键出现漂移：{moved}（锁账/IPC 账/控制面/边界 本批一律不许动）"
assert new["pkg_edges"] <= old["pkg_edges"], \
    f"pkg_edges {old['pkg_edges']} -> {new['pkg_edges']} 上升 ⇒ R2 边权棘轮被放宽（#163 的账）"
head = subprocess.run(["git", "-C", repo, "rev-parse", "--short=7", "HEAD"],
                      capture_output=True, text=True).stdout.strip()
assert str(new["head"]).startswith(head) or head.startswith(str(new["head"])[:7]), \
    f"基线 head={new['head']} 不是当前 HEAD {head} ⇒ 尺子采自另一棵树（坑 631）"
print(f"  ⇒ 越界 0 / 钉死键零动 / pkg_edges 只降不升（{old['pkg_edges']}->{new['pkg_edges']}）/ head 与当前 HEAD 同点（{head}）")
PY
tail -c 1 "$O/baseline.json" | od -c | head -1 | grep -q '\\n' \
  || { echo "CLOSE189: FAIL baseline.json 末尾无换行 ⇒ 重定基线时换了写法（LOCKDIAL-188-165 §四）"; exit 1; }
python3 - "$O/baseline.json" <<'PY' || { echo "CLOSE189: FAIL 基线写法自证不过"; exit 1; }
import json, sys
raw = open(sys.argv[1], encoding="utf-8").read()
d = json.loads(raw)
assert raw == json.dumps(d, indent=2, ensure_ascii=True) + "\n", \
    "写法不是 indent=2 + ensure_ascii=True + 末尾换行 ⇒ 下批 diff 会全是噪声"
print("  baseline 写法自证：round-trip 逐字节相同（重定基线没换口径）")
PY

# ---- 4) 面锚点原位 + 面 sha 不换（本批只改内核）----
nChk=$(grep -c 'check("realnest185\.' "$FACE")
[ "$nChk" = "$WANTN" ] || { echo "CLOSE189: FAIL 面判据数=$nChk ≠ $WANTN（本批不该动面）"; exit 1; }
for grp in "marshal:17" "rawconfig:2" "premis:7" "provider:11" "chain:3"; do
  g=${grp%%:*}; want=${grp##*:}; got=$(grep -c "check(\"realnest185\.$g\." "$FACE")
  [ "$got" = "$want" ] || { echo "CLOSE189: FAIL 组 $g 条数 $got ≠ $want（总数对但分组漂）"; exit 1; }
done
[ "$(wc -l < "$PREV")" = "$PREV_N" ] || { echo "CLOSE189: FAIL 批 185 清单条目数=$(wc -l < "$PREV")（应为 $PREV_N，坑 549/578）"; exit 1; }
oldface=$(awk '$2 ~ /t_realnest185\.cj$/{print $1}' "$PREV")
nowface=$(sha256sum "$FACE" | cut -d' ' -f1)
[ -n "$oldface" ] && [ "$oldface" = "$nowface" ] \
  || { echo "CLOSE189: FAIL 面 sha 变了（${oldface:0:12}… → ${nowface:0:12}…）⇒ 本批只改内核，漂了就是顺手改了面"; exit 1; }
echo "  面 40 条 / 分组 17-2-7-11-3 / sha 与批 185 收盘同值（${nowface:0:12}… 不换）"

# ---- 5) 树指纹：20 条全部同 sha（ssh.cj 不在清单里，改 src 不该让任何一条漂）+ 新登 ssh.cj ----
while read -r _h f; do [ -f "$f" ] || { echo "CLOSE189: FAIL 清单里的件已不存在：$f"; exit 1; }; done < "$PREV"
while read -r _h f; do sha256sum "$f"; done < "$PREV" | sort -k2 > "$MAN.s"
sort -k2 -o "$PREV.s" "$PREV"
if ! cmp -s "$PREV.s" "$MAN.s"; then
  echo "CLOSE189: FAIL 树指纹与批 185 收盘态有 sha 差异（本批只该改 ssh.cj，而它不在清单里）："
  diff -u "$PREV.s" "$MAN.s" | head -12 | sed 's/^/    /'
  exit 1
fi
rm -f "$PREV.s"
{ cat "$MAN.s"; sha256sum "$K/$SRC170"; } | sort -k2 > "$MAN"
rm -f "$MAN.s"
[ "$(wc -l < "$MAN")" = "$NEW_N" ] || { echo "CLOSE189: FAIL manifest 条数=$(wc -l < "$MAN") ≠ $NEW_N"; exit 1; }
[ "$(awk '{print $2}' "$MAN" | sort | uniq -d | wc -l)" = 0 ] || { echo "CLOSE189: FAIL manifest 有重复路径"; exit 1; }
grep -q "$SRC170\$" "$MAN" || { echo "CLOSE189: FAIL 新盘没登记 $SRC170 ⇒ 批 187 的起点缺本批改过的件"; exit 1; }
cp -p "$MAN" "$REC/tree189.manifest" \
  || { echo "CLOSE189: FAIL 清单归档到 records/ 失败 ⇒ 批 187 的起点没了（票 12 F11）"; exit 1; }
cmp -s "$MAN" "$REC/tree189.manifest" || { echo "CLOSE189: FAIL 归档件与 $MAN 不同（cp 半程失败）"; exit 1; }
echo "  20 条逐条同 sha（本批改的 $SRC170 不在其中）+ 新登 1 条 ⇒ $NEW_N 条已归档（批 187 的 PREV_N 按 $NEW_N 写）"

# ---- 6) 全量读数自洽 + 本轮性 ----
[ -s "$O/g0.log" ] || { echo "CLOSE189: FAIL 缺 $O/g0.log 或零字节（坑 536）"; exit 1; }
if [ -f "$O/g0.log.pre189" ]; then
  [ "$O/g0.log" -nt "$O/g0.log.pre189" ] \
    || { echo "CLOSE189: FAIL g0.log 不比 g0.log.pre189 新 ⇒ 判的是上一批遗留读数（票 12 F7）"; exit 1; }
  echo "  本轮性钉过：g0.log 晚于 g0.log.pre189（step189 §5 已把旧件摘走）"
else
  [ "$O/g0.log" -nt "$O/step189.rid" ] \
    || { echo "CLOSE189: FAIL 没有 pre189 且 g0.log 不比 step189.rid 新 ⇒ g0.log 早于本轮"; exit 1; }
fi
ng=$(grep -cE "^round[0-9]+ rc=0 exc=0 pass=$WANT_FULL fail=0" "$O/g0.log")
[ "$ng" = 3 ] || { echo "CLOSE189: FAIL g0.log 里合格轮=$ng（须 3 轮 pass=$WANT_FULL fail=0）"; exit 1; }
np=$(grep -oE "^round[0-9]+ rc=0 exc=0 pass=[0-9]+ fail=0" "$O/g0.log" | grep -oE 'pass=[0-9]+' | sort -u | wc -l)
[ "$np" = 1 ] || { echo "CLOSE189: FAIL 三轮 pass 读数不唯一（$np 种）⇒ 跑测期间树被动过"; exit 1; }
[ -s "$O/step189.legsall.txt" ] || { echo "CLOSE189: FAIL 缺 step189.legsall.txt（坑 536）"; exit 1; }
grep -q 'VERDICT: GREEN' "$O/step189.legsall.txt" \
  || { echo "CLOSE189: FAIL legs=all 不是 GREEN：$(tail -2 "$O/step189.legsall.txt")"; exit 1; }
echo "  全量三轮 pass=$WANT_FULL fail=0 唯一 + legs=all GREEN 在盘（PLUS=0：处置没加面）"

# ---- 7) 工件起点自证（重建归 art189，本腿只验"还没漂"）----
[ -s "$ART/SHA256SUMS" ] || { echo "CLOSE189: FAIL 缺 $ART/SHA256SUMS（坑 536）"; exit 1; }
for pair in "harbor-core-linux-x86_64:$OLD_CORE" "miaomeng-cli-linux-x86_64:$OLD_CLI"; do
  f=${pair%%:*}; want=${pair##*:}
  got=$(awk -v F="$f" '$2==F{print $1}' "$ART/SHA256SUMS")
  real=$(sha256sum "$ART/$f" | cut -d' ' -f1)
  [ "$got" = "$want" ] || { echo "CLOSE189: FAIL $f 在 SHA256SUMS 里是 ${got:0:12}… ≠ 批 185 出货 ${want:0:12}…"; exit 1; }
  [ "$real" = "$got" ] || { echo "CLOSE189: FAIL $f 盘上实算 ${real:0:12}… 与 SUMS 记录不符"; exit 1; }
  echo "  工件起点仍是批 185 值：$f ${got:0:16}…（本批动了 src ⇒ art189 必须验它漂离，两侧合起来才算出货链）"
done

# ---- 8) 台架 ↔ 仓内 14 件逐字节一致（坑 542）----
fail=0
for f in gate.py judge.py lex_strip.py test_lex_strip.py facts_guard.py teeth163.py teeth164.py \
         teeth165.py nc188.py nc188.sh nc189.py nc189.sh step189.sh close189.sh; do
  [ -s "$G/$f" ] || { echo "  FATAL 缺台架件 $G/$f（坑 536）"; fail=1; continue; }
  cmp -s "$G/$f" "$GG/$f" || { echo "  FATAL $f 台架与仓内不一致（坑 542）"; fail=1; }
done
[ "$fail" = 0 ] || { echo "CLOSE189: FAIL 台架↔仓内对拍不过"; exit 1; }
echo "  台架↔仓内 14 件 cmp 全一致（含 facts_guard.py 与本件自身）"

# ---- 9) 链件文本自证（坑 619/621）----
BT=$(printf '\140')
bad9=
for p in nc189.sh step189.sh close189.sh; do
  [ -f "$G/$p" ] || continue
  hits=$(grep -nP "\"[^\"]*$BT" "$G/$p" | grep -vE '^[0-9]+:[[:space:]]*#' | head -3)
  [ -z "$hits" ] || bad9="$bad9
$(printf '  %s 第 %s 行：双引号串内有反引号' "$p" "$(printf '%s' "$hits" | cut -d: -f1 | paste -sd/ -)" | cut -c1-120)"
done
[ -z "$bad9" ] || { echo "CLOSE189: FAIL 链件双引号串内出现反引号（坑 619/621）：$bad9"; exit 1; }
echo "  坑 619 哨兵：链件双引号串内零反引号"

DONE=1
echo "CLOSE189: OK 改动集恰为 $SRC170（锁数 2 不变 / 站点离 ssh.cj / 注入痕 0）+ NC189 六臂逐字在盘且与记录件同源 + 基线越界 0 且钉死键零动（pkg_edges 只降不升）+ 面 40 条 sha 不换 + 树指纹 20 条全同并新登 ssh.cj 共 $NEW_N 条 + 全量三轮 $WANT_FULL 唯一 + 工件起点未漂 + 14 件一致 + 无反引号 $(date +%T)"
echo done
