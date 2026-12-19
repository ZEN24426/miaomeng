#!/bin/bash
# 批 185 收盘腿（脚本号 = 批号 + 3 ⇒ 188）：链前置 → **双**零改动自证 → NC188 读数复查 →
#                基线 50 键账 → 面锚点 sha **不换** → 树指纹整体不变 → 全量/工件/台架/文本自证。
#
# 形状照 close186 的"改动集恰等于某件"双尺 + close187 的"src 零改动"单尺，本批**两条都要**：
#   产品树 src 零改动、verify 面零改动、改动全在 tools/refactor-gate/{gate,records}。
#   ⇒ 面 sha 的期望与批 184 **相反**：批 184 补了牙，面的 sha 必须换（close187 §5 就是这么断的）；
#     本批没动面，面的 sha 必须**不换**——换了就说明有人在"零改动批"里顺手改了面。
#     抄错方向的症状很难看：全量 pass 不变（新增一条删一条正好抵消），只有 sha 这把尺拦得住。
#   ⇒ 工件**不重建**（批 182/184 先例）：src 没变，重建只给包体账添一条无来源的 Δ；
#     本腿逐字核 $ART/SHA256SUMS 与盘上二进制的实算 sha 相符（"沿用"若被人偷偷重建，实算会漂）。
#
# 本腿独有的新尺（相对 step188 / nc188 已核的部分）：
#   1) NC188 的**红行逐字**回到仓内 nc188.py 的 EXPECT 正则上比（件-件对照），并核记录件 NC188-166.md
#      §二/§三 的固化数（2/1/3 条与 21007/21011/21012）与实跑日志同源（票 12 §4.2 的"两份强制一致"）；
#      推错靠 NC 实跑抓（本批坑 629 就是这么抓到的），这条只管**记账一致**（文档 = 执行件）。
#   2) 基线追加的**方向性**：50 键里旧 40 键必须逐值同值、新 10 键必须是**追加**（comm 显示 40a41,50）——
#      "键数对上但换了一批键"是 step188 §④ 看不见的（它只核键数与 10 个新键在账）。
#   3) 改动集外溢：本批所有改动必须落在 tools/refactor-gate/ 下；`git status --porcelain` 出现该目录
#      以外的条目（含 build/ 、artifacts/ 、仓根）即为 FAIL——step188 只核 src 零改动，管不到别处。
#
# 纪律：坑 499 前置不齐不许记绿（STEP188: OK 带本轮 rid + NC188: OK 两条都得在盘上）；
#      坑 435 等入树/NC/全量腿退出；坑 528 归档不覆盖；坑 536 零字节读数即 FATAL；
#      坑 542 台架件与仓内副本逐字节一致（含本件自身，11 件）；坑 549 起点只按内容比；
#      坑 561/580 判定行自己 tee 落盘；坑 587 期望值只引已固化原件；坑 619/621 链件双引号串内禁反引号。
set -u
# 排序口径统一（票 12 F10②）：NC 侧红集合由 bash `sort -u`（受 locale 影响）生成，
# 本腿的对照走 python sorted()（码点序）⇒ 非 C locale 下两侧对不上会造**假红**。钉死 C。
export LC_ALL=C
G=${G:-/home/zen/cjtmp/gate}
O=$G/out
K=${K:-/home/zen/MiaoMeng/miaomeng}
V=/home/zen/MiaoMeng/verify
GG=$K/tools/refactor-gate/gate
REC=$K/tools/refactor-gate/records
ART=/home/zen/MiaoMeng/artifacts/beta1
FACE=$V/src/t_realnest185.cj
MAIN=$V/src/main.cj
NCL=$O/nc188.log
PREV=$REC/tree187.manifest          # 批 184 收盘件（20 条）——本批起点，走仓内副本而非 out/（票 12 F11）
PREV_N=20
WANTN=${WANTN:-40}                  # 185A 面判据数：17 marshal + 2 rawconfig + 7 premis + 11 provider + 3 chain
WANT_ARMS=${WANT_ARMS:-10}          # NC188：3 哨兵 × 3 臂 + 真树零改动自证
WANT_KEYS=${WANT_KEYS:-50}          # 批 185 #164/#165 起账（旧 40 + 新 10）
WANT_FULL=${WANT_FULL:-15598}       # 批 184 实测（out/g0.log 三轮逐轮 pass=15598 fail=0），本批 PLUS=0
# 工件沿用基准：批 183 art186 落的盘，批 184 沿用未重建（出处 $ART/SHA256SUMS + HANDOVER 工件栏）
OLD_CORE=2886ef7e661ee591ad3113df768d9219b150b39541e107167d658a29c2f27d5d
OLD_CLI=c159f8599d698ac38f45e69571786bcd453c50396d3da34b77a5199750e8e9ce
MAN=$O/tree188.manifest

exec > >(tee "$O/close188.log") 2>&1
DONE=0
trap 'rc=$?; [ "$DONE" = 1 ] || echo "CLOSE188: FAIL (异常退出 rc=$rc @$(date +%T)，判定行由 trap 兜底，坑 561/580)"' EXIT

# ---- 0) 链条前置（坑 499）----
RID=$(cat "$O/step188.rid" 2>/dev/null)
[ -n "$RID" ] || { echo "STOP188 读不到 $O/step188.rid ⇒ 无法判定 step188 是否本轮跑过（先跑 step188.sh）"; exit 1; }
wt=0
until grep -q "^STEP188: .*$RID" "$O/step188.log" 2>/dev/null; do
  sleep 20; wt=$((wt + 20))
  [ "$wt" -lt 18000 ] || { echo "STOP188 等 step188 判定行超 5h（rid=$RID）⇒ 它多半被硬杀/没起，不收盘"; exit 1; }
done
grep -q "^STEP188: OK rid=$RID" "$O/step188.log" \
  || { echo "STOP188 step188 本轮未绿：$(grep -a "^STEP188: .*$RID" "$O/step188.log")"; exit 1; }
# 本腿 WANT_FULL 必须与入树腿判定行里的期望数同源（否则 close 与 step 各判各的基数）
grep -q "pass 期望 $WANT_FULL=" "$O/step188.log" \
  || { echo "STOP188 step188.log 的判定行里没有「pass 期望 $WANT_FULL=」⇒ 收盘基数与入树腿不同源"; exit 1; }
[ -s "$NCL" ] || { echo "STOP188 缺 $NCL 或零字节（坑 536）"; exit 1; }
grep -q '^NC188: OK' "$NCL" || { echo "STOP188 nc188.log 无 NC188: OK 判定行"; exit 1; }
echo "  链前置：STEP188: OK rid=$RID + NC188: OK 在盘 + 基数同源($WANT_FULL)"

# ---- 1) 双零改动 + 改动集不外溢 + 注入痕 ----
git -C "$K" rev-parse --verify HEAD >/dev/null 2>&1 \
  || { echo "CLOSE188: FAIL $K 里 git 读不到 HEAD ⇒ 零改动尺是空转的（坑 588）"; exit 1; }
chS=$(git -C "$K" diff --name-only HEAD -- src | tr '\n' ' ')
[ -z "$chS" ] || { echo "CLOSE188: FAIL 产品树有改动 [$chS]（本批 src 须零改动）"; exit 1; }
nMark=$(grep -rl '__nc188_\|NC-188-' "$K/src" 2>/dev/null | wc -l)
[ "$nMark" = 0 ] || { echo "CLOSE188: FAIL 产品树残留注入痕文件 $nMark 个 ⇒ 上一臂没还原干净（坑 489/620）"; exit 1; }
[ "$(git -C "$K" status --porcelain src | wc -l)" = 0 ] || { echo "CLOSE188: FAIL git status --porcelain src 非空"; exit 1; }
out=$({ git -C "$K" status --porcelain; } | awk '{print $2}' | grep -v '^tools/refactor-gate/' | grep -v '^$' | head -5 | tr '\n' ' ')
[ -z "$out" ] || { echo "CLOSE188: FAIL 改动集外溢到 tools/refactor-gate 之外：[$out]（本批改动全在门禁目录内）"; exit 1; }
echo "  src 零改动 + 注入痕 0 + 改动集全在 tools/refactor-gate/ 内（外溢条目 0）"

# ---- 2) NC188 读数复查：红行逐字回EXPECT + 记录件同源 ----
echo "== 2) NC188 读数复查（件-件对照：日志红行 ⇔ nc188.py 的 EXPECT ⇔ NC188-166.md 的固化数）=="
python3 - "$GG/nc188.py" "$NCL" "$REC/NC188-166.md" "$WANT_ARMS" <<'PY' || { echo "CLOSE188: FAIL NC188 读数复查不过"; exit 1; }
import importlib.util, re, sys
spec = importlib.util.spec_from_file_location("nc188", sys.argv[1])
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)                      # 只取 EXPECT/FORBID，不跑 main（__main__ 守卫在位）
log = open(sys.argv[2], encoding="utf-8").read()
rec = open(sys.argv[3], encoding="utf-8").read()
want_arms = int(sys.argv[4])

# 把日志按臂切成块：判定行 [OK]/[BAD] 开启一块，其后的 "        · xxx" 属于该臂
blocks, cur = [], None
for l in log.splitlines():
    s = l.strip()
    if s.startswith("[OK") or s.startswith("[BAD"):
        cur = s
        blocks.append([cur, []])
    elif s.startswith("· ") and blocks:
        blocks[-1][1].append(s[2:].strip())
inj = {}
for tag, sent in (("inj-R2", "R2"), ("inj-R3", "R3"), ("inj-LD", "S_lockdial")):
    hit = [b for b in blocks if re.match(r"^\[(OK|BAD)[ ]{0,1}\] %s 注入" % re.escape(sent), b[0])]
    assert hit, f"日志里没有 {sent} 的注入臂判定行 ⇒ 对照没跑完（坑 499）"
    assert hit[0][0].startswith("[OK"), f"{sent} 注入臂本身是 BAD：{hit[0][0][:110]}"
    inj[tag] = hit[0]
bad = 0
for tag, (head, reds) in inj.items():
    exp, got = m.EXPECT[tag], []
    for x in reds:                                  # 逐条双向：每条红行必须被某条 EXPECT 命中
        hit = [p for p in exp if re.search(p, x)]
        got.append(bool(hit))
        if not hit:
            print(f"    !! {tag} 出现未列红（EXPECTED 之外）：{x[:110]}")
    miss = [p for p in exp if not any(re.search(p, x) for x in reds)]
    forb = [x for x in reds for fp in m.FORBID[tag] if re.search(fp, x)]
    cross = sum(1 for h in got if not h)
    print(f"  {tag}: 红行 {len(reds)} 条 / 期望 {len(exp)} 条 / 未列 {cross} 条 / 缺 {len(miss)} 条 / 越界 {len(forb)} 条")
    if len(reds) != len(exp) or miss or cross or forb:
        bad += 1
        print(f"    !! 缺 {miss}  越界 {forb[:2]}")
assert bad == 0, f"{bad} 个注入臂的红集合与独立推导不双向相符 ⇒ 收盘不算（坑 611）"
assert m.FORBID_OK == [], "FORBID_OK 非空 ⇒ 本批允许了无关红，这条口径要写进记录件才算数"

line = re.search(r"^臂数 (\d+) 通过 (\d+) 失败 (\d+)", log, re.M)
assert line, "nc188.log 没有臂数汇总行"
N, P, F = (int(x) for x in line.groups())
assert (N, P, F) == (want_arms, want_arms, 0), f"臂数 {N}/通过 {P}/失败 {F} ≠ {want_arms}/{want_arms}/0"
assert not any(b[0].startswith("[BAD") for b in blocks), \
    "日志里有 BAD 臂：%s" % [b[0][:90] for b in blocks if b[0].startswith("[BAD")]
assert "NC188: OK" in log, "缺 NC188: OK 判定行"

# 记录件同源（§二 逐臂条数 + §三 removed 三段）：文档里写死的数必须与实跑同值（记账一致，非推导对错）
for probe in ["**2/2 全现形**", "**1/1**", "**3/3**", "21006 → 21007", "21006 → 21011",
              "21006 → 21012", "臂数 10 通过 10 失败 0"]:
    assert probe in rec, f"记录件 NC188-166.md 缺固化串「{probe}」⇒ 文档与执行件分叉"
for probe in ["21006->21007", "21006->21011", "21006->21012"]:
    assert probe in log, f"实跑日志缺 removed 上界 {probe} ⇒ 记录件 §三 的数没有出处"
print(f"  ⇒ {N} 臂全过、三注入臂红集合双向相符、记录件与日志同源")
PY
nIdent=$(grep -cE '^\[OK.{0,3}\] (R2|R3|S_lockdial) 恒等: GREEN 该哨兵红行 0 条' "$NCL")
[ "$nIdent" = 3 ] || { echo "CLOSE188: FAIL 恒等臂「GREEN 该哨兵红行 0 条」=$nIdent（须 3 条）"; exit 1; }
nDec=$(grep -cE '注入区段 raw 口径 [1-9][0-9]* 条 / 剥离后 0 条' "$NCL")
[ "$nDec" = 3 ] || { echo "CLOSE188: FAIL 带假绿自证的诱饵臂=$nDec（须 3 条 raw>0 且剥离==0，坑 628③）"; exit 1; }
echo "  三条诱饵臂的假绿自证齐（raw 命中>0 + 剥离后 0 + removed 增大）"

# ---- 3) 基线账：50 键，旧 40 键逐值同值，新 10 键是纯追加 ----
[ -s "$O/baseline.json" ] || { echo "CLOSE188: FAIL 缺 baseline.json（坑 536）"; exit 1; }
[ -s "$O/baseline.json.pre188" ] || { echo "CLOSE188: FAIL 缺 40 键备份 baseline.json.pre188 ⇒ 追加方向没法证"; exit 1; }
python3 - "$O/baseline.json.pre188" "$O/baseline.json" "$WANT_KEYS" <<'PY' || { echo "CLOSE188: FAIL 基线账不符"; exit 1; }
import json, sys
old, new = (json.load(open(p, encoding="utf-8")) for p in sys.argv[1:3])
want = int(sys.argv[3])
assert len(new) == want, f"新基线键数 {len(new)} ≠ {want}"
assert len(old) == 40, f"备份基线键数 {len(old)} ≠ 40（批 184 收盘态）"
gone = [k for k in old if k not in new]
changed = [k for k in old if k in new and old[k] != new[k]]
added = [k for k in new if k not in old]
print(f"  旧 {len(old)} → 新 {len(new)}：追加 {len(added)} 删除 {len(gone)} 旧键值改动 {len(changed)}")
assert not gone and not changed, f"旧键被动过：删除 {gone} 值变 {changed} ⇒ 追加应是纯追加"
assert len(added) == 10, f"新增键数 {len(added)} ≠ 10（ipc_* 5 + lockdial_* 5）"
print(f"  新增 10 键：{sorted(added)}")
PY
# 格式仍是 indent=2 + ensure_ascii=True + 末尾换行（换写法会把整份基线变成 diff 噪声）
tail -c 1 "$O/baseline.json" | od -c | head -1 | grep -q '\\n' \
  || { echo "CLOSE188: FAIL baseline.json 末尾无换行 ⇒ 重定基线时换了写法（LOCKDIAL-188-165 §四）"; exit 1; }
echo "  baseline 格式自证：末尾换行在位（round-trip 口径未破）"

# ---- 4) 面锚点原位 + 面 sha **不换**（本批零动面，与批 184 的期望相反）----
nChk=$(grep -c 'check("realnest185\.' "$FACE")
[ "$nChk" = "$WANTN" ] || { echo "CLOSE188: FAIL 面判据数=$nChk ≠ $WANTN（本批不该动面）"; exit 1; }
for grp in "marshal:17" "rawconfig:2" "premis:7" "provider:11" "chain:3"; do
  g=${grp%%:*}; want=${grp##*:}; got=$(grep -c "check(\"realnest185\.$g\." "$FACE")
  [ "$got" = "$want" ] || { echo "CLOSE188: FAIL 组 $g 条数 $got ≠ $want（总数对但分组漂）"; exit 1; }
done
[ "$(wc -l < "$PREV")" = "$PREV_N" ] || { echo "CLOSE188: FAIL 批 184 清单条目数=$(wc -l < "$PREV")（应为 $PREV_N，坑 549/578）"; exit 1; }
oldface=$(awk '$2 ~ /t_realnest185\.cj$/{print $1}' "$PREV")
nowface=$(sha256sum "$FACE" | cut -d' ' -f1)
[ -n "$oldface" ] && [ "$oldface" = "$nowface" ] \
  || { echo "CLOSE188: FAIL 面 sha 变了（${oldface:0:12}… → ${nowface:0:12}…）⇒ 本批是零改动面，漂了就是有人顺手改了面"; exit 1; }
echo "  面 40 条 / 分组 17-2-7-11-3 / sha 与批 184 收盘同值（${nowface:0:12}… 不换 = 本批确实没动面）"

# ---- 5) 树指纹：本批 src 零改动 ⇒ 20 条**全部**沿用，新盘与起点逐字节相同 ----
while read -r f; do [ -f "$f" ] || { echo "CLOSE188: FAIL 清单里的件已不存在：$f"; exit 1; }; done < <(awk '{print $2}' "$PREV")
while read -r f; do sha256sum "$f"; done < <(awk '{print $2}' "$PREV") | sort -k2 > "$MAN"
sort -k2 -o "$PREV.s" "$PREV"; sort -k2 -o "$MAN.s" "$MAN"
if ! cmp -s "$PREV.s" "$MAN.s"; then
  echo "CLOSE188: FAIL 树指纹与批 184 收盘态有 sha 差异："
  diff -u "$PREV.s" "$MAN.s" | head -12 | sed 's/^/    /'
  exit 1
fi
rm -f "$PREV.s" "$MAN.s"
[ "$(awk '{print $2}' "$MAN" | sort | uniq -d | wc -l)" = 0 ] || { echo "CLOSE188: FAIL manifest 有重复路径"; exit 1; }
[ "$(wc -l < "$MAN")" = "$PREV_N" ] || { echo "CLOSE188: FAIL manifest 条数=$(wc -l < "$MAN") ≠ $PREV_N"; exit 1; }
cp -p "$MAN" "$REC/tree188.manifest" \
  || { echo "CLOSE188: FAIL 清单归档到 records/ 失败 ⇒ 批 186 的起点没了（票 12 F11）"; exit 1; }
cmp -s "$MAN" "$REC/tree188.manifest" || { echo "CLOSE188: FAIL 归档件与 $MAN 不同（cp 半程失败）"; exit 1; }
echo "  20 条逐条同 sha（含 main.cj）⇒ 产品树整体未动；tree188.manifest 已归档（新名不覆盖，坑 528）"

# ---- 6) 全量读数自洽 + 本轮性 ----
[ -s "$O/g0.log" ] || { echo "CLOSE188: FAIL 缺 $O/g0.log 或零字节（坑 536）"; exit 1; }
if [ -f "$O/g0.log.pre188" ]; then
  [ "$O/g0.log" -nt "$O/g0.log.pre188" ] \
    || { echo "CLOSE188: FAIL g0.log 不比 g0.log.pre188 新 ⇒ 判的是上一批遗留读数（票 12 F7）"; exit 1; }
  echo "  本轮性钉过：g0.log 晚于 g0.log.pre188（step188 §5 已把旧件摘走）"
else
  [ "$O/g0.log" -nt "$O/step188.rid" ] \
    || { echo "CLOSE188: FAIL 没有 pre188 且 g0.log 不比 step188.rid 新 ⇒ g0.log 早于本轮"; exit 1; }
  echo "  本轮性钉过：无 pre188，g0.log 晚于本轮 rid"
fi
grep -E "^round[0-9]+ rc=0 exc=0 pass=$WANT_FULL fail=0" "$O/g0.log" | tail -3 | sed 's/^/  /'
ng=$(grep -cE "^round[0-9]+ rc=0 exc=0 pass=$WANT_FULL fail=0" "$O/g0.log")
[ "$ng" = 3 ] || { echo "CLOSE188: FAIL g0.log 里合格轮=$ng（须 3 轮 pass=$WANT_FULL fail=0）"; exit 1; }
# PLUS=0 的另一半证据：面没动 ⇒ 每轮 pass 必须同值（三轮之间若出现 15598/15597/15599，说明面在跑测期间被改）
np=$(grep -oE "^round[0-9]+ rc=0 exc=0 pass=[0-9]+ fail=0" "$O/g0.log" | grep -oE 'pass=[0-9]+' | sort -u | wc -l)
[ "$np" = 1 ] || { echo "CLOSE188: FAIL 三轮 pass 读数不唯一（$np 种）⇒ 跑测期间树被动过"; exit 1; }
echo "  全量三轮 pass=$WANT_FULL fail=0 在盘且读数唯一（基数出处批 184 的 g0 三轮，本批 PLUS=0）"
[ -s "$O/step188.legsall.txt" ] || { echo "CLOSE188: FAIL 缺 step188.legsall.txt（坑 536）"; exit 1; }
grep -q 'VERDICT: GREEN' "$O/step188.legsall.txt" \
  || { echo "CLOSE188: FAIL legs=all 不是 GREEN：$(cat "$O/step188.legsall.txt")"; exit 1; }
echo "  静态判定 legs=all GREEN 在盘（$(tail -1 "$O/step188.legsall.txt" | cut -c1-90)）"

# ---- 7) 工件：本批不重建 ⇒ 沿用盘上二进制，实算 sha 必须与 SHA256SUMS/钉值同值 ----
[ -s "$ART/SHA256SUMS" ] || { echo "CLOSE188: FAIL 缺 $ART/SHA256SUMS（坑 536）"; exit 1; }
for pair in "harbor-core-linux-x86_64:$OLD_CORE" "miaomeng-cli-linux-x86_64:$OLD_CLI"; do
  f=${pair%%:*}; want=${pair##*:}
  [ -f "$ART/$f" ] || { echo "CLOSE188: FAIL 工件 $f 不在盘上"; exit 1; }
  got=$(awk -v F="$f" '$2==F{print $1}' "$ART/SHA256SUMS")
  real=$(sha256sum "$ART/$f" | cut -d' ' -f1)
  [ "$got" = "$want" ] || { echo "CLOSE188: FAIL $f 在 SHA256SUMS 里是 ${got:0:12}… ≠ 批 184 出货 ${want:0:12}…"; exit 1; }
  [ "$real" = "$got" ] || { echo "CLOSE188: FAIL $f 盘上实算 ${real:0:12}… 与 SUMS 记录的 ${got:0:12}… 不符 ⇒ 有人重建却没记账"; exit 1; }
  echo "  工件沿用相符：$f ${got:0:16}…（实算 = 记录 = 批 184 盘）"
done

# ---- 8) 台架 ↔ 仓内 11 件逐字节一致（坑 542）----
fail=0
for f in gate.py judge.py lex_strip.py test_lex_strip.py teeth163.py teeth164.py teeth165.py \
         nc188.py nc188.sh step188.sh close188.sh; do
  [ -s "$G/$f" ] || { echo "  FATAL 缺台架件 $G/$f（坑 536）"; fail=1; continue; }
  cmp -s "$G/$f" "$GG/$f" || { echo "  FATAL $f 台架与仓内不一致（坑 542）"; fail=1; }
done
[ "$fail" = 0 ] || { echo "CLOSE188: FAIL 台架↔仓内对拍不过"; exit 1; }
echo "  台架↔仓内 11 件 cmp 全一致（含本件自身）"
for f in RATCHET-163.md IPC188-164.md LOCKDIAL-188-165.md NC188-166.md tree188.manifest; do
  [ -s "$REC/$f" ] || { echo "CLOSE188: FAIL 记录件 $f 缺失或零字节（坑 536）"; exit 1; }
done
echo "  批 185 记录件四件 + 清单在库且非零字节"

# ---- 9) 链件文本自证（坑 619/621）----
# 双引号串里的反引号会被 bash 当命令替换：轻则说明文本被静默削字，重则**真的被执行**
# （批 184 的 nc187.sh 包了 yes ⇒ 无限输出灌进 tee，整轮 NC 被 OOM 杀掉，rc=137 且日志零判定行）。
BT=$(printf '\140')
bad9=
for p in nc188.sh step188.sh close188.sh; do
  [ -f "$G/$p" ] || continue
  hits=$(grep -nP "\"[^\"]*$BT" "$G/$p" | grep -vE '^[0-9]+:[[:space:]]*#' | head -3)
  [ -z "$hits" ] || bad9="$bad9
$(printf '  %s 第 %s 行：双引号串内有反引号' "$p" "$(printf '%s' "$hits" | cut -d: -f1 | paste -sd/ -)" | cut -c1-120)"
done
[ -z "$bad9" ] || { echo "CLOSE188: FAIL 链件双引号串内出现反引号（坑 619/621）：$bad9"; exit 1; }
echo "  坑 619 哨兵：链件双引号串内零反引号"

# DONE=1 必须在判定行**之后**（票 12 F13，坑 561/580）
echo "CLOSE188: OK 双零改动 + 改动集不外溢 + NC188 十臂逐字回 EXPECT(记录件同源) + 基线纯追加 40→50 + 面 40 条 sha 不换 + 20 条树指纹整体同 sha + 全量三轮 $WANT_FULL 唯一 + 工件沿用实算相符 + 11 件一致 + 无反引号 $(date +%T)"
DONE=1
echo done
