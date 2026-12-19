#!/bin/bash
# 批 184 收盘腿：链前置 → 零改动自证 → **从 nc187.log 复查七臂红集合与 pass+fail 自洽** → 面锚点原位
#                → 树指纹 → 出 tree187.manifest → 工件沿用自证。
#
# 形状照 close185（批 182 的零改动 src），不是 close186（批 183 的动 src）——坑 588：尺子跟着"本批动没动产品树"换。
#   本批产品树一件未动（yaml.cj 的 OrderedMap 修复已在 7fc45b8 入树），改动全在 verify 面（补牙 39→40）。
#   ⇒ 注入态自证用「src 对 HEAD 零差异」+「与 nc187 注入前备份逐字节 cmp」+「与钉值相符」，
#     而不是 close186 那把「改动集恰等于 yaml.cj」的双尺。
#   ⇒ 工件**不重建**（批 182 先例，close185 §5 口径）：逐字沿用批 183 出货 sha。漂了就是有人偷偷重建却没记账。
#     所以批 184 **没有 art187 腿**——这一步不是省事：src 没变，重建只会给"包体账"添一条无来源的 Δ；
#     真要重建就得同时重跑包体对照（#25），那是另一张工单。
#
# 本腿独有的新尺（坑 537 的扩展，step187/nc187 都没覆盖到）：
#   nc187.sh 是在补牙前定稿的，绿路径只核 `pass==40`，红路径只核红集合**逐字**——
#   两处早退补偿 `Stats.fail.fetchAdd(22)/(21)` 有没有跟着 40 条改对，**只有红态才验得出来**：
#   恒等式 `pass + fail == 判据总数` 在绿态是废话（40+0），在红态才是尺（34+6、28+12…）。
#   ⇒ 这里从 nc187.log 把七臂 + 基线 + Z 腿的 pass/fail 读数全解析出来逐臂核该式。
#   另加一条"红行 ≠ 红判据"的说明：日志里 `fail行=` 是按 `^FAIL` 行数，一条判据可带多行明细
#   （NC-186 的 B 臂实测 fail=11 而 fail行=12），所以**不拿 fail行 当尺**，只拿 `pass=`/`fail=` 两个读数。
#   七臂的期望红集合在此**从仓内 nc187.sh 的 arm_set 现场提取**再与日志逐字比（件-件对照）；
#   本批**新增**第二把尺：把记录件 REALNEST-185.md §十 的 ARMSET 固化表与 arm_set 逐字比
#   （票 12 §4.2 ② 的处置——原设计"close 侧不另抄一份期望串"确实避免了"两份答案改一处忘一处"，
#    但代价是期望集合全链只有一个出处，NC 与 close 一起错时无人说话。现在**留两份并强制它们一致**：
#    分叉即红，比"只有一份"更可归因。口径要说清楚：这条尺管**记账一致**（文档=执行件），
#    不管**推导对错**——推错是靠 NC 实跑抓的（本批 B/G 两臂首跑不符即坑 615/616）。）
#
# 树指纹：PREV=out/tree186.manifest 的 **20 条**（close186 §4 明写交给批 184 的计数，照数断，坑 549/578）。
#   本批只动 verify/src/t_realnest185.cj ⇒ 19 条沿用须逐条同 sha；
#   **yaml.cj 与 main.cj 都在沿用集内**（批 184 既没动 src，也没再动主表）——它们漂了就说明
#   有人在批 184 里偷改了产品树或登记，正是这把尺要拦的。
# 新盘：19 沿用 + 补过牙的面 = **20 条**（条数不变，但面的 sha 必须换，否则补牙没落盘）。
#
# 纪律：坑 499 前置不齐不许记绿（STEP187 带本轮 rid 的判定行 + `NC187: OK` 两条都得在）；
#      坑 435 等 NC/入树/全量腿退出；坑 528 归档不覆盖；坑 536 零字节读数即 FATAL；
#      坑 542 台架件与仓内副本逐字节一致；坑 549 起点只按内容比；坑 561/580 判定行自己 tee 落盘；
#      坑 587 期望值只引已固化原件（WANT_FULL 出处 out/g0*.log，工件 sha 出处 $ART/SHA256SUMS + art186 判定行）。
set -u
# 排序口径统一（票 12 F10②）：日志侧红集合由 nc187.sh 的 `sort -u` 生成，受 LC_COLLATE 影响；
# 收盘腿用 Python sorted() 是码点序 ⇒ 非 C locale 下两侧对不上会造**假红**。钉成 C 让两边同序。
export LC_ALL=C
O=/home/zen/cjtmp/gate/out
G=/home/zen/cjtmp/gate
K=/home/zen/MiaoMeng/miaomeng
V=/home/zen/MiaoMeng/verify
ART=/home/zen/MiaoMeng/artifacts/beta1
HAN=/home/zen/MiaoMeng/tracking/HANDOVER.md   # 批 183 出货 sha 的已固化出处（其工件栏 6)），给 §7 的常量兜底
FACE=$V/src/t_realnest185.cj
MAIN=$V/src/main.cj
Y=$K/src/common/yaml/yaml.cj
BAK=$O/src187.bak/yaml.cj
PIN=$O/nc187.pinned
NC=$K/tools/refactor-gate/gate/nc187.sh
REC=$K/tools/refactor-gate/records/REALNEST-185.md   # §十 的 ARMSET 固化表 = arm_set 的第二份记账（防"改判只落一处"）
MAN=$O/tree187.manifest
PREV=$O/tree186.manifest          # 批 183 收盘件（20 条）——本批起点
PREV_N=20
NEW_N=20
WANTN=40                          # 185A 判据数：17 marshal + 2 rawconfig + 7 premis + 11 provider + 3 chain
WANT_FULL=15598                   # 批 183 实测 15597（out/g0.log 三轮）+ 本批净 +1（+2 新判据 −1 删 flat_smux）
# 工件沿用基准：批 183 art186 落的盘（出处 $ART/SHA256SUMS，与 art186.log 的 "core 已漂/cli 已漂" 行同源）
OLD_CORE=2886ef7e661ee591ad3113df768d9219b150b39541e107167d658a29c2f27d5d
OLD_CLI=c159f8599d698ac38f45e69571786bcd453c50396d3da34b77a5199750e8e9ce

exec > >(tee "$O/close187.log") 2>&1
DONE=0
trap 'rc=$?; [ "$DONE" = 1 ] || echo "CLOSE187: FAIL (异常退出 rc=$rc @$(date +%T)，判定行由 trap 兜底，坑 561/580)"' EXIT

# ---- 0) 链条前置（坑 499）----
RID=$(cat "$O/step187.rid" 2>/dev/null)
[ -n "$RID" ] || { echo "STOP187 读不到 $O/step187.rid ⇒ 无法判定 step187 是否本轮跑过（先跑 step187.sh）"; exit 1; }
wt=0
until grep -q "^STEP187: .*$RID" "$O/step187.log" 2>/dev/null; do
  sleep 20; wt=$((wt + 20))
  [ "$wt" -lt 18000 ] || { echo "STOP187 等 step187 判定行超 5h（rid=$RID）⇒ 它多半被硬杀/没起，不收盘"; exit 1; }
done
grep -q "^STEP187: OK rid=$RID" "$O/step187.log" \
  || { echo "STOP187 step187 本轮未绿：$(grep -a "^STEP187: .*$RID" "$O/step187.log")"; exit 1; }
# 本腿的 WANT_FULL 必须与入树腿判定行里的期望数是同一个数（否则 close 与 step 各判各的基数）
grep -q "pass 期望 $WANT_FULL=" "$O/step187.log" \
  || { echo "STOP187 step187.log 的判定行里没有「pass 期望 $WANT_FULL=」⇒ 收盘基数与入树腿不同源"; exit 1; }
while pgrep -f 'step187\.sh$' >/dev/null; do sleep 5; done
grep -q '^NC187: OK' "$O/nc187.log" 2>/dev/null \
  || { echo "STOP187 nc187.log 无 NC187: OK ⇒ 七臂反向对照没闭合，不许收盘（坑 499）"; exit 1; }
[ -s "$O/nc187.log" ] || { echo "STOP187 nc187.log 零字节 ⇒ 无读数可复查（坑 536）"; exit 1; }
echo "chain ok $(date +%T)（step187 已绿且进程退出、NC187 已 OK）"

fail=0
cd "$K" || exit 1
# git 报错时"零改动"与"空差异哈希"会同时假绿 ⇒ 先钉 HEAD（与 step187 同一把前置）
git rev-parse --verify HEAD >/dev/null 2>&1 \
  || { echo "CLOSE187: FAIL $K 里 git 读不到 HEAD ⇒ 零改动三尺全是空转"; exit 1; }
# ---- 1) 零改动自证（批 184 形状）----
changed=$(git diff --name-only HEAD -- src | tr '\n' ' ')
echo "  git 侧 src 改动集=[$changed]（本批须空）"
[ -z "$changed" ] || { echo "  FATAL src 有改动 ⇒ 本批形状被破坏（动 src 该另立工单）"; fail=1; }
for mk in NC-186- NC-187-; do
  n=$(grep -c "$mk" "$Y"); echo "  注入痕 $mk=$n（须 0）"
  [ "$n" = 0 ] || fail=1
done
[ -s "$BAK" ] || { echo "  FATAL 备份件 $BAK 缺失/零字节 ⇒ 尺①断（坑 536）"; fail=1; }
cmp -s "$BAK" "$Y" || { echo "  FATAL 尺①不过：工作树 yaml.cj 与 NC187 注入前备份不同"; fail=1; }
[ -s "$PIN" ] || { echo "  FATAL 钉值件 $PIN 缺失/零字节 ⇒ 尺②断（坑 536）"; fail=1; }
now=$(git diff -- src/common/yaml/yaml.cj | sha256sum | cut -c1-16)
echo "  尺②：差异哈希=$now 钉值=$(cat "$PIN" 2>/dev/null)（零改动批两者都该是空差异的哈希）"
[ "$now" = "$(cat "$PIN")" ] || { echo "  FATAL 尺②不过：现场不是 NC187 验过的那棵树"; fail=1; }
[ "$fail" = 0 ] || { echo "CLOSE187: FAIL 零改动自证不过 ⇒ 不许出货"; exit 1; }
echo "  零改动三尺通过（HEAD 无差异 + 与备份逐字节一致 + 差异哈希相符）"

# ---- 2) 从 nc187.log 复查七臂：红集合逐字 == 仓内 arm_set == 记录件 §十 的 ARMSET，且每趟 pass+fail==$WANTN ----
echo "== 2) NC187 读数复查（坑 537 扩展：红态才验得出 fetchAdd 补偿数）=="
[ -s "$REC" ] || { echo "CLOSE187: FAIL 记录件 $REC 缺失/零字节 ⇒ 记账对照尺断了（坑 536）"; exit 1; }
grep -q '^## 十、批 184 补牙落地' "$REC" \
  || { echo "CLOSE187: FAIL 记录件里没有 §十（期望固化表不在位）⇒ 先把 §10.2 落盘再收盘"; exit 1; }
python3 - "$O/nc187.log" "$NC" "$WANTN" "$REC" <<'PY' || exit 1
import re, sys
log, ncf, wantn, recf = sys.argv[1], sys.argv[2], int(sys.argv[3]), sys.argv[4]
lines = open(log, encoding="utf-8", errors="replace").read().split("\n")
# 2a) 期望红集合：从**仓内** nc187.sh 的 arm_set 现提（件-件对照，close 侧不另抄一份答案）
want = {}
for l in open(ncf, encoding="utf-8"):
    m = re.match(r'^\s*([A-G])\) echo "(.*)";;\s*$', l)
    if m:
        want[m.group(1)] = m.group(2)
missing = [a for a in "ABCDEFG" if a not in want]
assert not missing, "nc187.sh 里提不到这些臂的 arm_set：%s ⇒ 尺子断了（写法变了要同步这里）" % missing
for a in "ABCDEFG":
    n = len([x for x in want[a].split(",") if x])
    assert n > 0, "%s 臂期望红集合为空 ⇒ 恒等臂（坑 614），收盘腿拒收" % a
print("  arm_set 侧提取 OK：A=%d B=%d C=%d D=%d E=%d F=%d G=%d（条数）" % tuple(
    len([x for x in want[a].split(",") if x]) for a in "ABCDEFG"))
# 2a') 记账一致性尺（票 12 §4.2 ② 的处置，但口径要说老实话）：
#      期望集合的另一份文本在 records/REALNEST-185.md §十。两处逐字比，拦的是**"改判只落一处"**
#      与**"读文档的人拿到的期望 ≠ 执行件里的期望"**——它**不是**认识论上的独立证据（两份都是我写的）。
#      真正拦"推错"的是 NC 实跑本身：红集合由被测代码决定，首跑 B/G 不符就是这么抓出来的（坑 615/616）。
rec = {}
rlines = open(recf, encoding="utf-8").read().split("\n")
raw = re.findall(r'^ARMSET ([A-G]): (\S+)\s*$', "\n".join(rlines), re.M)
# 计数钉（票 12 F10③ + 票 13 R3）：光数"严格匹配到的行"会被绕开——某行只要格式漂一点（缩进、双空格、
# 全角冒号）就提不到，而别处多一条好行恰好把总数补回 7，尺子就静默放行且 dict() 取最后一条。
# 所以另数"疑似期望行"：允许前面有空白、臂名与冒号之间有多余空格、全角冒号。两者不等 ⇒ 有行在漂移。
susp = [(i, l) for i, l in enumerate(rlines, 1) if re.match(r'^\s*ARMSET\s+[A-G]\s*[:：]', l)]
if len(susp) != len(raw):
    print("  FATAL 记录件里疑似 ARMSET 期望行 %d 条、严格匹配 %d 条 ⇒ 有行格式漂移（缩进/双空格/全角冒号），"
          "计数钉可能被别处补一条凑满：%s" % (len(susp), len(raw), [x[0] for x in susp]))
    sys.exit(1)
sec = [i for i, l in enumerate(rlines, 1) if l.startswith("## 十、")]
if len(sec) != 1 or any(i < sec[0] for i, _ in susp):
    print("  FATAL 记录件的 '## 十、' 节有 %d 处，或 ARMSET 行出现在该节之前 ⇒ 固化表被挪出 §十 语境：%s"
          % (len(sec), sec))
    sys.exit(1)
if len(raw) != 7 or sorted(x[0] for x in raw) != list("ABCDEFG"):
    print("  FATAL 记录件里 '^ARMSET [A-G]:' 命中 %d 条（须恰 7 条、A–G 各一次）⇒ 固化表被复制或有平行章节：%s"
          % (len(raw), [x[0] for x in raw]))
    sys.exit(1)
rec = dict(raw)
rmis = [a for a in "ABCDEFG" if a not in rec]
if rmis:
    # 不用 assert（票 12 F10①：python -O / PYTHONOPTIMIZE 会把 assert 剥掉，只剩 KeyError 兜底）
    print("  FATAL 记录件里提不到这些臂的 ARMSET 行：%s ⇒ 对照尺断了（先补 §十 的固化表再收盘）" % rmis)
    sys.exit(1)
gx = 0
for a in "ABCDEFG":
    ws = [x for x in want[a].split(",") if x]
    rs = [x for x in rec[a].split(",") if x]
    if sorted(ws) != ws or sorted(rs) != rs:
        print("  WARN %s 臂的期望串不是 C 码点序（本尺不拦，但 §2b 的逐字比会因此假红）" % a)
    if rec[a] != want[a]:
        if sorted(ws) == sorted(rs):
            print("  FATAL %s 臂：两处集合相同而顺序不同 ⇒ 逐字比不过；按 sort -u（C 序）把两处重写一致" % a)
        else:
            print("  FATAL %s 臂：记录件 §十 与仓内 arm_set 分叉（改判只落了一处）"
                  "\n    仅记录件有 %s\n    仅 arm_set 有 %s" % (
                      a, sorted(set(rs) - set(ws)), sorted(set(ws) - set(rs))))
        gx += 1
if gx:
    print("  ⇒ 期望表两处记账不一致 %d 处 ⇒ 改判的账没记全（坑 615/616）" % gx)
    sys.exit(1)
print("  记账一致性 OK：记录件 §十 的七条 ARMSET 与仓内 arm_set 逐字相同（%s 条）" % "/".join(
    str(len([x for x in want[a].split(",") if x])) for a in "ABCDEFG"))
# 2b) 日志侧：按腿头分段收 pass 行
legpat = [(re.compile(r'^== NC-([A-G])\)'), lambda m: m.group(1)),
          (re.compile(r'^== 1\) '), lambda m: "BASE"),
          (re.compile(r'^== Z\) '), lambda m: "Z")]
rowpat = re.compile(r'pass=(\d+) fail=(\d+)\s+fail行=(\d+)\s+红集合=\[(.*?)\]')
legs, cur = {}, None
for l in lines:
    for p, f in legpat:
        m = p.match(l)
        if m:
            cur = f(m); legs.setdefault(cur, []); break
    m = rowpat.search(l)
    if m and cur:
        legs[cur].append((int(m.group(1)), int(m.group(2)), m.group(4)))
bad = 0
for name in ["BASE", "A", "B", "C", "D", "E", "F", "G", "Z"]:
    rows = legs.get(name)
    if rows is None:
        print("  FATAL 日志里找不到 %s 腿（没跑到就谈不上闭合）" % name); bad += 1; continue
    if len(rows) != 3:
        print("  FATAL %s 腿的 pass 读数行数=%d（须 3 趟，坑 558）" % (name, len(rows))); bad += 1; continue
    p = [r[0] for r in rows]; f = [r[1] for r in rows]; s = [r[2] for r in rows]
    if len(set(s)) != 1:
        print("  FATAL %s 腿三趟红集合不一致（坑 558）：%s" % (name, s)); bad += 1
    sums = sorted(a + b for a, b in zip(p, f))
    if sums != [wantn] * 3:
        print("  FATAL %s 腿 pass+fail=%s ≠ %d ⇒ 早退补偿数没跟着条数改（fetchAdd 漂了）" % (name, sums, wantn)); bad += 1
    if name in ("BASE", "Z"):
        if p != [wantn] * 3 or f != [0] * 3 or s[0] != "":
            print("  FATAL %s 腿不该全绿，实得 pass=%s fail=%s 红=[%s]" % (name, p, f, s[0])); bad += 1
        else:
            print("  %s 腿 pass=40 fail=0 ×3，红集合空（坐标系与残留都对）" % name)
    else:
        got = s[0]
        if got != want[name]:
            print("  FATAL %s 臂红集合与仓内 arm_set 不符\n    期望 %s\n    实得 %s" % (name, want[name], got)); bad += 1
        else:
            print("  %s 臂 pass=%d fail=%d 红 %d 条逐字命中 arm_set，pass+fail=%d 自洽" % (
                name, p[0], f[0], len([x for x in got.split(",") if x]), p[0] + f[0]))
if bad:
    print("  ⇒ NC187 复查共 %d 处不符（上列逐条）" % bad)
    sys.exit(1)
print("  ⇒ 七臂 + 基线 + Z 全部复查通过（红集合逐字相符，每趟 pass+fail=40）")
PY

# ---- 3) 面锚点原位（分组尺 17/2/7/11/3=40 + 补牙四件点名）----
declare -a GRP=("marshal=17" "rawconfig=2" "premis=7" "provider=11" "chain=3")
line="  分组："
for kv in "${GRP[@]}"; do
  g=${kv%%=*}; w=${kv##*=}
  c=$(grep -c "check(\"realnest185\.$g\." "$FACE")
  [ "$c" = "$w" ] || { echo "  FATAL $g 判据数=$c ≠ $w"; fail=1; }
  line="$line $g=$c/$w"
done
tot=$(grep -c 'check("realnest185\.' "$FACE")
echo "$line  合计=$tot/$WANTN"
[ "$tot" = "$WANTN" ] || { echo "CLOSE187: FAIL 面判据总数=$tot ≠ $WANTN"; exit 1; }
[ "$fail" = 0 ] || { echo "CLOSE187: FAIL 分组尺不过（总数对但分组漂 ⇒ 有条被改组或漏登记）"; exit 1; }
e1=$(grep -c 'Stats.fail.fetchAdd(22)' "$FACE"); e2=$(grep -c 'Stats.fail.fetchAdd(21)' "$FACE")
echo "  早退补偿 fetchAdd(22)=$e1(须1) fetchAdd(21)=$e2(须1)（§2 已用红态恒等式交叉验过这两个数）"
[ "$e1" = 1 ] && [ "$e2" = 1 ] || { echo "CLOSE187: FAIL 早退补偿数不是 22/21"; exit 1; }
for probe in 'check("realnest185\.marshal\.order_multi"' 'check("realnest185\.marshal\.leaf_types"'; do
  c=$(grep -c "$probe" "$FACE"); echo "  新判据 $probe 命中=$c(须1)"
  [ "$c" = 1 ] || { echo "CLOSE187: FAIL 本批新判据不在位或多于 1"; exit 1; }
done
# 计数一律钉在调用点字面量 / 输入串字面量上，不按裸名 grep（坑 622，与 step187 §111 同口径）：
# 面里既有说明注释合法地提到 "provider.flat_smux" 与 "smux:"，裸名会把注释算成残留或算成前提。
fs=$(grep -c 'check("realnest185\.provider\.flat_smux"' "$FACE"); sm=$(grep -c 'check("realnest185\.provider\.file_smux", smuxF, 1)' "$FACE")
echo "  flat_smux 残留=$fs(须0) file_smux 期望1=$sm(须1) 输入含 smux 块=$(grep -c 'smux:\\n' "$FACE")(须≥2)"
[ "$fs" = 0 ] && [ "$sm" = 1 ] && [ "$(grep -c 'smux:\\n' "$FACE")" -ge 2 ] \
  || { echo "CLOSE187: FAIL 补牙没完全落盘（删净/改期望/输入前提三件之一缺）"; exit 1; }
grep -q 'VERIFY_ONLY") == "185A"' "$MAIN" || { echo "CLOSE187: FAIL main.cj 丢了 VERIFY_ONLY=185A"; exit 1; }
grep -q '^    tRealNest185()$' "$MAIN" || { echo "CLOSE187: FAIL main.cj 全量面表丢了 tRealNest185()"; exit 1; }
echo "  main.cj 两处登记在位"

# ---- 4) 树指纹：PREV 20 条里摘掉本批必变的面 ⇒ 19 条沿用逐条同 sha ----
[ -f "$PREV" ] || { echo "CLOSE187: FAIL 缺 $PREV ⇒ 没有批 183 收盘态可比"; exit 1; }
[ "$(wc -l < "$PREV")" = "$PREV_N" ] || { echo "CLOSE187: FAIL 批 183 清单条目数=$(wc -l < "$PREV")（应为 $PREV_N，坑 549/578）"; exit 1; }
awk '{print $2}' "$PREV" | grep -v '/t_realnest185.cj$' | sort > "$O/src187.list"
nkeep=$(wc -l < "$O/src187.list")
echo "  沿用比对 $nkeep 条（$PREV_N − 本批必变的面 1）"
[ "$nkeep" = $(( PREV_N - 1 )) ] || { echo "CLOSE187: FAIL 沿用条数=$nkeep ≠ $(( PREV_N - 1 )) ⇒ PREV 清单里有两个面件或写法不齐，尺子断了"; exit 1; }
while read -r f; do [ -f "$f" ] || { echo "  FATAL 清单里的件已不存在：$f"; exit 1; }; done < "$O/src187.list"
awk 'NR==FNR{k[$0]=1;next} ($2 in k)' "$O/src187.list" "$PREV" | sort -k2 > "$O/tree187.keep.prev"
[ "$(wc -l < "$O/tree187.keep.prev")" = "$nkeep" ] \
  || { echo "CLOSE187: FAIL 对照侧条数=$(wc -l < "$O/tree187.keep.prev") ≠ $nkeep ⇒ 尺子断了"; exit 1; }
while read -r f; do sha256sum "$f"; done < "$O/src187.list" | sort -k2 > "$O/tree187.keep.now"
if ! diff -u "$O/tree187.keep.prev" "$O/tree187.keep.now" > "$O/tree187.keep.diff" 2>&1; then
  echo "CLOSE187: FAIL 树与批 183 收盘态有 sha 差异（全文 $O/tree187.keep.diff）"
  sed -n '1,10p' "$O/tree187.keep.diff" | sed 's/^/    /'
  exit 1
fi
echo "  其余 $nkeep 条逐条同 sha（含 yaml.cj 与 main.cj ⇒ 本批确实没碰产品树、也没再动主表）"

# ---- 5) 新盘 manifest：19 沿用 + 补过牙的面 = 20 条 ----
while read -r f; do sha256sum "$f"; done < "$O/src187.list" > "$MAN"
sha256sum "$FACE" >> "$MAN"
sort -k2 -o "$MAN" "$MAN"
[ "$(awk '{print $2}' "$MAN" | sort | uniq -d | wc -l)" = 0 ] || { echo "CLOSE187: FAIL manifest 有重复路径"; exit 1; }
[ "$(wc -l < "$MAN")" = "$NEW_N" ] \
  || { echo "CLOSE187: FAIL manifest 条数=$(wc -l < "$MAN") ≠ 预期 $NEW_N（沿用 $nkeep + 面 1）⇒ 有件漏落"; exit 1; }
echo "  tree187.manifest $NEW_N 条；**批 185 的 PREV 计数按这个值写**："
sed 's|^/home/zen/MiaoMeng/|  |' "$MAN" | sed 's/\(.\{16\}\)\S*/\1…/'
oldface=$(awk '$2 ~ /t_realnest185\.cj$/{print $1}' "$PREV")
newface=$(awk '$2 ~ /t_realnest185\.cj$/{print $1}' "$MAN")
[ -n "$oldface" ] && [ -n "$newface" ] && [ "$oldface" != "$newface" ] \
  || { echo "CLOSE187: FAIL 面的 sha 没换（旧=${oldface:0:12}… 新=${newface:0:12}…）⇒ 补牙没落盘还是抄错件"; exit 1; }
echo "  面 sha 已换：${oldface:0:12}… → ${newface:0:12}…（补牙确实落盘）"
# 归档失败必须 FATAL（票 12 F11）：records/tree187.manifest 是**批 185 的 PREV 起点**，
# 只留在 out/ 里等于把收盘态建在一个可被清空的临时目录上——下批拿不到起点就会尺子断。
cp -p "$MAN" "$K/tools/refactor-gate/records/tree187.manifest" \
  || { echo "CLOSE187: FAIL 清单归档到 records/ 失败 ⇒ 批 185 的起点没了（票 12 F11）"; exit 1; }
[ "$(cmp -s "$MAN" "$K/tools/refactor-gate/records/tree187.manifest"; echo $?)" = 0 ] \
  || { echo "CLOSE187: FAIL 归档件与 $MAN 不同（cp 半程失败）"; exit 1; }
echo "  清单已归档 records/tree187.manifest 且与 $MAN 逐字节一致（坑 528：新名不覆盖上一批）"

# ---- 6) 全量读数自洽 ----
[ -s "$O/g0.log" ] || { echo "CLOSE187: FAIL 缺 $O/g0.log 或零字节（坑 536）"; exit 1; }
# 本轮性（票 12 F7 的收盘侧腿）：step187 §7 已把上一批 g0.log 摘成 g0.log.pre187 ⇒ 本文件必须比它新，
# 否则"pass=15598 三轮"可能是在读遗留件（批 183 的 15597 挡不住"有人提前手工跑出 15598"这种形状）。
if [ -f "$O/g0.log.pre187" ]; then
  [ "$O/g0.log" -nt "$O/g0.log.pre187" ] \
    || { echo "CLOSE187: FAIL g0.log 不比 g0.log.pre187 新 ⇒ 判的是上一批遗留读数（票 12 F7）"; exit 1; }
  echo "  本轮性钉过：g0.log 晚于 g0.log.pre187（上一批已被摘走）"
else
  [ "$O/g0.log" -nt "$O/step187.rid" ] \
    || { echo "CLOSE187: FAIL 没有 pre187 且 g0.log 不比 step187.rid 新 ⇒ g0.log 早于本轮，是遗留件"; exit 1; }
  echo "  本轮性钉过：无 pre187（step187 时没有旧件可摘），g0.log 晚于本轮 rid"
fi
grep -E "^round[0-9]+ rc=0 exc=0 pass=$WANT_FULL fail=0" "$O/g0.log" | tail -3 | sed 's/^/  /'
ng=$(grep -cE "^round[0-9]+ rc=0 exc=0 pass=$WANT_FULL fail=0" "$O/g0.log")
[ "$ng" = 3 ] || { echo "CLOSE187: FAIL g0.log 里合格轮=$ng（须 3 轮 pass=$WANT_FULL）"; exit 1; }
echo "  全量三轮 pass=$WANT_FULL fail=0 在盘（基线 15597 出处批 183 的 g0 读数 + 本批净 +1）"

# ---- 7) 工件：本批不重建 ⇒ 逐字沿用批 183 出货 sha（close185 §5 口径）----
[ -f "$ART/SHA256SUMS" ] || { echo "CLOSE187: FAIL 缺 $ART/SHA256SUMS"; exit 1; }
rc=0; ( cd "$ART" && sha256sum -c SHA256SUMS > "$O/artcheck187.log" 2>&1 ) || rc=$?
nsu=$(grep -c '^[0-9a-f]\{64\}  ' "$ART/SHA256SUMS")
nok=$(grep -c ': OK$' "$O/artcheck187.log")
echo "  SHA256SUMS rc=$rc，OK $nok/$nsu 行" | tee -a "$O/artcheck187.log"
[ "$rc" = 0 ] && [ "$nok" = "$nsu" ] || { echo "CLOSE187: FAIL SHA256SUMS 校验不过（$O/artcheck187.log）"; exit 1; }
c=$(awk '$2=="harbor-core-linux-x86_64"{print $1; exit}' "$ART/SHA256SUMS")
m=$(awk '$2=="miaomeng-cli-linux-x86_64"{print $1; exit}' "$ART/SHA256SUMS")
[ "$c" = "$OLD_CORE" ] && [ "$m" = "$OLD_CLI" ] \
  || { echo "CLOSE187: FAIL 工件 sha 与批 183 出货不符（core=${c:0:12}… cli=${m:0:12}…）⇒ 本批 src 零改不该重建，谁重建的？"; exit 1; }
# 常量得有独立出处（票 12 §4.2 ④ 的处置）：OLD_CORE/OLD_CLI 原本只在 close 里写死、又只与
# $ART/SHA256SUMS 现值对拍 ⇒ 等于"自己写自己验"，证明不了它就是批 183 出货值。
# ⇒ 再与 HANDOVER 的批 183 工件栏（已固化文字）逐字对拍；对不上说明有人改了账或改了盘。
[ -s "$HAN" ] || { echo "CLOSE187: FAIL 缺 $HAN 或零字节 ⇒ 沿用值没有独立出处（坑 536/587）"; exit 1; }
for kv in "harbor-core-linux-x86_64|$OLD_CORE" "miaomeng-cli-linux-x86_64|$OLD_CLI"; do
  f=${kv%%|*}; s=${kv##*|}
  # 收紧（票 13 R4）：原来的 "$f.*$s" 里 `.*` 无界，只要同一行里文件名在 sha 之前就算命中 ⇒
  # 一行并列两个工件两个 sha 时能交叉误命中（core 名配 cli 的旧 sha 也过）。改成"至多 8 个非字母数字相邻"。
  grep -qE -- "${f}[^[:alnum:]]{0,8}${s}" "$HAN" \
    || { echo "CLOSE187: FAIL HANDOVER 里没有「$f → ${s:0:12}…」相邻成对的出货记录 ⇒ 批 183 沿用无据（或写法变了，见 L6105 惯例）"; exit 1; }
  echo "  HANDOVER 已固化：$f ${s:0:12}…"
done
for f in harbor-core-linux-x86_64 miaomeng-cli-linux-x86_64; do
  [ "$(sha256sum "$ART/$f" | cut -d' ' -f1)" = "$(awk -v p="$f" '$2==p{print $1; exit}' "$ART/SHA256SUMS")" ] \
    || { echo "CLOSE187: FAIL $f 实盘与清单不符"; exit 1; }
done
echo "  工件仍是批 183 出货值（core=${c:0:12}… cli=${m:0:12}…）⇒ 沿用记账成立，本批无 art 腿"

# ---- 8) 台架入库件与仓内副本对拍（坑 542）----
for p in inj187.py nc187.sh step187.sh close187.sh; do
  if [ -f "$K/tools/refactor-gate/gate/$p" ]; then
    cmp -s "$G/$p" "$K/tools/refactor-gate/gate/$p" \
      && echo "  台架/仓内一致：$p" \
      || { echo "  FATAL $p 台架与仓内副本不一致（坑 542）⇒ 回灌或改仓内，两边必须同 sha"; fail=1; }
  else
    echo "  未入库：$p（入库时再对拍）"
  fi
done
[ "$fail" = 0 ] || { echo "CLOSE187: FAIL 台架入库对拍不过"; exit 1; }

# ---- 9) 链件文本自证（坑 619）----
# 双引号串里的反引号会被 bash 当命令替换。它的后果分两档，别只按轻的那档防：
#   轻档（削字）：本批 nc187.sh 的 217 行把改判依据（源码行号、块名）从 nc187.log 里吃掉，判定照绿、审计件缺字；
#   重档（真执行）：222 行反引号包的是 yes 这个词 ⇒ 命令替换**真的把 yes 跑起来了**，
#     无限输出灌进 tee，bash 本体 RSS 涨到 3.7GB，02:03 被全局 OOM 杀掉整轮（rc=137，日志零判定行，trap 不跑）
#     ——这就是坑 619 的订正与坑 621 的由来。所以"包了哪个词"决定它是削字还是炸机。
# 这条尺是静态的，不随文案漂移；判据里用八进制写那个字符，免得本件自己命中自己。
BT=$(printf '\140')
bad9=
for p in nc187.sh step187.sh close187.sh; do
  [ -f "$G/$p" ] || continue
  hits=$(grep -nP "\"[^\"]*$BT" "$G/$p" | grep -vE '^[0-9]+:[[:space:]]*#' | head -3)
  [ -z "$hits" ] || bad9="$bad9
$(printf '  %s 第 %s 行：双引号串内有反引号' "$p" "$(printf '%s' "$hits" | cut -d: -f1 | paste -sd/ -)" | cut -c1-120)"
done
[ -z "$bad9" ] || { echo "CLOSE187: FAIL 链件双引号串内出现反引号（坑 619/621：轻则说明文本被静默削字，重则被真执行——本批就是包了 yes 把整轮 NC 跑到 OOM 中断）：$bad9"; exit 1; }
echo "  坑 619 哨兵：链件双引号串内零反引号（说明文本既不会被削字、也不会被执行）"

# DONE=1 必须在判定行**之后**（票 12 F13，坑 561/580）：否则判定行没落盘就摘掉 trap 兜底，
# 日志里只剩"异常退出"都没有的空白——那是最难查的一种假绿。
echo "CLOSE187: OK 零改动三尺 + NC187 七臂逐字复查(每趟 pass+fail=40，与记录件 §十 的 ARMSET 记账一致) + 面锚点 17/2/7/11/3 + $nkeep 条沿用零改 + manifest $NEW_N 条（面 sha 已换）+ 全量三轮 $WANT_FULL + 工件沿用相符 $(date +%T)"
DONE=1
echo done
