#!/usr/bin/env bash
# jlintself.sh（批 196 立，挂账 #219 的反证腿）——jlint.py 第五把尺「判定行调用位 ⇄ 模板槽」的有牙自证。
#
# 为什么必须有这条腿：坑 489 的口径是"绿必须带牙"。给门禁加一把新尺，如果没人证明
# "把调用位删掉 ⇒ 它必须红"，那这把尺和一条注释没有区别；更糟的是它印的是 OK，
# 于是"槽⇄调用位同数"变成**假白名单**（坑 662/711 同族）。
# 本件只吃**副本**：注入全在 $SB 之下，产品树/台架现盘/链件零改动（坑 693/709 同源纪律）。
#
# 形制：§0 守卫（前置件在盘 → 落点自证 → 旧痕带轮次归档）→ §1 起点尺现取 → §2 注入器
# （每条注入自带落点自证 assert，不过即 INJECT-FAIL，不许把"没注入成"记成"臂零红"，坑 720）
# → §3 五臂判定（期望红/绿 + 红因关键字 + 红因两两互异，坑 657）→ §4 还原/零副作用自证 → §5 判定行冻结。
#
# 两条口径写在这儿，免得换批照抄踩空：
# ① **红因串里的数字一律由 §1 现取的槽数算出**（坑 648①）——本件不写死 17/20/22/66 任何一格，
#    所以被测件加了槽或删了推入点时，臂的期望跟着尺走；跟着走之后仍各自红因不同才算有牙。
# ② **凡"从多字节文本里截一段"都走 python，不用 `cut -c` / `grep -oE '[^｜]*'`**：坑 664 在本腿
#    第一次实跑就复现——LC_ALL=C 下 `[^｜]` 是对 0xE2/0xBD/0x80 三字节取补，而「槽」=E6 A7 BD 含
#    0xBD ⇒ 截在字符中间，判定痕里直接出乱码字节。
#
# 用法：bash jlintself.sh                    # 默认对 rebase199（静态可定数）与 step198（含循环推入）各测
#       JS_SB=/tmp/x bash jlintself.sh       # 换沙箱落点（坑 656：产物目录由变量选，必须显式）
set -euo pipefail
export LC_ALL=C

G=${G:-/home/zen/cjtmp/gate}
SB=${JS_SB:-$G/out/jlintself}
JL=$G/jlint.py
BASE1=$G/rebase199.sh
BASE2=$G/step198.sh
LOG=$SB/log
RUN=$SB/run
NADD=12                          # A5 往循环推入之外再加的推入点数（同时用于"下界是否真超槽"的落点闸）

die(){ printf 'JLINTSELF: FATAL %s\n' "$*" >&2; exit 1; }
say(){ printf '%s\n' "$*" | tee -a "$LOG"; }
# 字符安全取串：取第一个匹配（python 按 UTF-8 字符语义）；有捕获组则只印组。取不到印"读不到"+rc=1。
gstr(){ python3 - "$1" "$2" <<'PY'
import re,sys
try:
    s=open(sys.argv[1],encoding='utf-8',errors='replace').read()
except OSError as e:
    print(f"读不到({e.filename})"); sys.exit(1)
m=re.search(sys.argv[2],s,re.M)   # re.M：本腿的锚里有 ^，多行必须按行匹配（否则恒"读不到"）
if not m:
    print("读不到"); sys.exit(1)
print(m.group(1) if m.groups() else m.group(0))
PY
}

# ---------- §0 守卫：一切副作用之前 ----------
[ -f "$JL" ]     || die "前置件不在盘：$JL（坑 536：读不到要说，不许记 0）"
[ -f "$BASE1" ]  || die "前置件不在盘：$BASE1"
[ -f "$BASE2" ]  || die "前置件不在盘：$BASE2"
case "$SB" in
  "$G"/out/jlintself*) : ;;
  /tmp/*) : ;;
  *) die "沙箱落点越界：$SB（只允许 $G/out/jlintself* 或 /tmp/*，坑 656）" ;;
esac
mkdir -p "$SB" "$RUN"
: > "$LOG"
if [ -f "$SB/log.prev" ]; then cp -p "$SB/log.prev" "$SB/log.prev2" 2>/dev/null || true; fi
[ ! -f "$SB/log.prev" ] || cp -p "$SB/log.prev" "$SB/log.prev.keep" 2>/dev/null || true
say "[落点自证] SB=$SB  LOG=$LOG  RUN=$RUN  尺=jlintself（本腿只测副本，不写被测件）"

# ---------- §1 起点尺现取（非写死，坑 648①；截段走 python，坑 664） ----------
# 槽数尺：对 ^JTMPL 行的 %s 现计（抽不到即 FATAL，不许记 0）
slots(){ python3 - "$1" <<'PY'
import re,sys
s=open(sys.argv[1],encoding='utf-8').read()
m=re.search(r"^JTMPL='(.*)'$",s,re.M)
if not m: print("读不到"); sys.exit(1)
print(len(re.findall(r"%s",m.group(1))))
PY
}
B1=$(slots "$BASE1") || die "抽不到 $BASE1 的 ^JTMPL 行 ⇒ 起点槽数读不到，不许记 0（坑 536/646）"
B2=$(slots "$BASE2") || die "抽不到 $BASE2 的 ^JTMPL 行 ⇒ 起点槽数读不到，不许记 0（坑 536/646）"
[ "$B1" -gt 0 ] && [ "$B2" -gt 0 ] || die "起点槽数非正：B1=$B1 B2=$B2（尺=python 现计）"
say "起点尺：$(basename "$BASE1") 槽 $B1 ／ $(basename "$BASE2") 槽 $B2（尺=对 ^JTMPL 行的 %s 现计）"
# 开局先钉两件被测件指纹（§4 用同一进程内的现值对撞 ⇒ 证"本腿全程只读"，坑 693/709）
SHA1A=$(sha256sum "$BASE1" | cut -c1-12); SHA1B=$(sha256sum "$BASE2" | cut -c1-12)
LN1=$(wc -l <"$BASE1"); LN2=$(wc -l <"$BASE2")
say "起点指纹：$(basename "$BASE1") sha12 $SHA1A / $LN1 行；$(basename "$BASE2") sha12 $SHA1B / $LN2 行（尺=sha256-12 + wc，坑 655）"
python3 "$JL" "$BASE1" >"$RUN/base1.txt" 2>&1 || die "基线臂本该绿，实测红：$(tail -3 "$RUN/base1.txt" | tr '\n' '|')"
python3 "$JL" "$BASE2" >"$RUN/base2.txt" 2>&1 || die "基线臂 2 本该绿，实测红：$(tail -3 "$RUN/base2.txt" | tr '\n' '|')"
CS1=$(gstr "$RUN/base1.txt" '调用位 [^｜]*') || die "基线 1 绿却没印调用位串 ⇒ 第五把尺压根没接上（坑 536）"
CS2=$(gstr "$RUN/base2.txt" '调用位 [^｜]*') || die "基线 2 绿却没印调用位串 ⇒ 第五把尺压根没接上（坑 536）"
LOW2=$(gstr "$RUN/base2.txt" '调用位 下界 ([0-9]+)') \
  || die "基线 2 未印「下界」形制 ⇒ $BASE2 已无循环推入，A5 臂没有落点（换批须重选被测件，坑 651）"
[ "$LOW2" -le "$B2" ] || die "起点即自相矛盾：下界 $LOW2 > 槽 $B2 而基线是绿的 ⇒ 尺漏判"
say "基线（$(basename "$BASE1")）：$CS1"
say "基线（$(basename "$BASE2")）：$CS2 下界 $LOW2 ≤ 槽 $B2（起点自洽）"

# ---------- §2 注入器（每条带落点自证，坑 720） ----------
NDEL=3; NADD2=2
python3 - "$BASE1" "$RUN" "$NDEL" "$NADD2" <<'PY' || die "注入器失败（不许把没注入成记成臂零红，坑 720）"
import re,sys,os
src,run,ndel,nadd=sys.argv[1],sys.argv[2],int(sys.argv[3]),int(sys.argv[4])
s=open(src,encoding='utf-8').read()
L=s.splitlines(True)

# A1：从同一行里删 ndel 次 ap（必须删满，否则本臂没有落点）
def a1():
    out=[];n=0
    for l in L:
        if n<ndel and len(re.findall(r'(?<![A-Za-z0-9_])ap(?=[ \t]*["\'$])',l))>=ndel:
            segs=re.split(r';\s*',l.rstrip('\n'));keep=[];d=0
            for x in segs:
                if d<ndel and re.match(r'^\s*ap\b',x):
                    d+=1;continue
                keep.append(x)
            assert d==ndel,f"A1 本行只删掉 {d} 个（需 {ndel}）"
            n=d;out.append("; ".join(keep)+"\n")
        else:
            out.append(l)
    assert n==ndel,f"A1 只删了 {n} 个推入点"
    open(os.path.join(run,'a1.sh'),'w',encoding='utf-8').write("".join(out))
    return f"删 {ndel} 处 ap 推入点（同一行 ';' 串联形）"

# A2：加 nadd 处推入
def a2():
    m=re.search(r'^([^\n]*ap "\$DRIFT_N"[^\n]*)$',s,re.M)
    assert m,"A2 锚 ap \"$DRIFT_N\" 未命中"
    t=m.group(1)+''.join(f'; ap "$JSEXTRA{i}"' for i in range(nadd))
    assert t!=m.group(1),"A2 替换段没生效"
    open(os.path.join(run,'a2.sh'),'w',encoding='utf-8').write(s.replace(m.group(1),t,1))
    return f"加 {nadd} 处 ap 推入点"

# A3：模板 +(nadd) 槽（调用位不变）
def a3():
    m=re.search(r"^JTMPL='(.*)'$",s,re.M)
    assert m,"A3 抽不到 ^JTMPL="
    new=m.group(1)+"｜尾测 "+("%s "*nadd).rstrip()
    assert new.count("%s")==m.group(1).count("%s")+nadd,f"A3 槽增量 {new.count('%s')-m.group(1).count('%s')} ≠ {nadd}"
    open(os.path.join(run,'a3.sh'),'w',encoding='utf-8').write(s.replace(m.group(0),"JTMPL='"+new+"'",1))
    return f"模板 +{nadd} 个 %s 槽"

# A4：注释诱饵（含字面 ap 与 %s，都不许被吃到）
def a4():
    t="# ap \"$JSDECOY\" 注释诱饵：%s 也不该被算进模板槽\n"
    open(os.path.join(run,'a4.sh'),'w',encoding='utf-8').write(L[0]+t+"".join(L[1:]))
    return "插 1 行注释诱饵"

for f in (a1,a2,a3,a4):
    print(f"INJECT {f.__name__} OK {f()}")
PY
for a in a1 a2 a3 a4; do
  [ -f "$RUN/$a.sh" ] || die "臂 $a 的副本不在盘 ⇒ 注入器没落点（坑 720）"
  cmp -s "$RUN/$a.sh" "$BASE1" && die "臂 $a 副本与原件逐字同值 ⇒ 注入无落点，本臂恒绿是假绿（坑 489）"
done
say "注入器：4 条副本全部落点（尺=cmp 与原件逐字对撞，同值即 FATAL）"

# A5：对含循环推入的 $BASE2 再加 $NADD 处推入 ⇒ 静态下界必须超槽
python3 - "$BASE2" "$RUN" "$NADD" <<'PY' || die "A5 注入器失败（坑 720）"
import re,sys
src,run,n=sys.argv[1],sys.argv[2],int(sys.argv[3])
s=open(src,encoding='utf-8').read()
m=re.search(r'^([^\n]*ap "\$NCHG"[^\n]*)$',s,re.M)
assert m,"A5 锚 ap \"$NCHG\" 未命中"
t=m.group(1)+"".join(f'; ap "$JSX{i}"' for i in range(n))
assert t!=m.group(1)
open(run+'/a5.sh','w',encoding='utf-8').write(s.replace(m.group(1),t,1))
print(f"INJECT a5 OK 加 {n} 处 ap 推入点（下界超槽臂）")
PY
[ -f "$RUN/a5.sh" ] && ! cmp -s "$RUN/a5.sh" "$BASE2" || die "A5 副本无落点（坑 720）"
# 落点闸：加完必须真的越过槽数，否则本臂恒绿而痕里看不出区别（坑 489/720 同源）
[ "$((LOW2 + NADD))" -gt "$B2" ] || die "A5 无落点：下界 $LOW2 + $NADD 仍 ≤ 槽 $B2 ⇒ 期望红无从成立，换批请加大 NADD"

# ---------- §3 五臂判定：期望 + 红因关键字（数字由 §1 现取算出）+ 红因互异 ----------
ARMS=(a1 a2 a3 a4 a5)
N=${#ARMS[@]}
EXPECT=(red red red green red)
KEY=(   "调用位 $((B1 - NDEL))" "调用位 $((B1 + NADD2))" "模板 %s 位数 $((B1 + NADD2)) ≠ 样板词元 $B1" "" "已超模板 %s 槽位 $B2")
SRC=(   "$RUN/a1.sh" "$RUN/a2.sh" "$RUN/a3.sh" "$RUN/a4.sh" "$RUN/a5.sh")
WANT_RED=$((N - 1))             # 四条红臂 + 一条诱饵（诱饵由 EXPECT 现计，非写死见 §5 恒等式）
REDBAD=""
declare -a REASON
for i in "${!ARMS[@]}"; do
  a=${ARMS[$i]}
  python3 "$JL" "${SRC[$i]}" >"$RUN/$a.out" 2>&1 && rc=0 || rc=1
  got=green; [ "$rc" = 0 ] || got=red
  [ "$got" = "${EXPECT[$i]}" ] \
    || REDBAD="$REDBAD $a(期望 ${EXPECT[$i]} 实测 $got)"
  if [ "${EXPECT[$i]}" = red ]; then
    [ -n "${KEY[$i]}" ] || die "臂 $a 期望红却没给红因关键字 ⇒ 只对了颜色没对红因（坑 657）"
    grep -qF -- "${KEY[$i]}" "$RUN/$a.out" \
      || REDBAD="$REDBAD $a(红因不是 [${KEY[$i]}]：$(gstr "$RUN/$a.out" '调用位 [^｜]*'))"
    REASON[$i]=$(gstr "$RUN/$a.out" '^    - .*$') || REDBAD="$REDBAD $a(红但没印红因行)"
  fi
  say "臂 $a：$got｜期望 ${EXPECT[$i]}｜红因尺串 ${KEY[$i]:-无（诱饵臂）}｜实测红因 ${REASON[$i]:-—}"
done
[ -z "$REDBAD" ] || die "臂判定不符：$REDBAD"
# 红因两两互异（四条红臂必须各钉一件事，否则是同一把尺重复计数，坑 657）
CNT=$(python3 - "${REASON[0]}" "${REASON[1]}" "${REASON[2]}" "${REASON[4]}" <<'PY'
import sys
a=[x for x in sys.argv[1:] if x]
print(f"{len(set(a))}/{len(a)}")
PY
)
NR=${CNT%%/*}; NW=${CNT##*/}
[ "$NR" = "$NW" ] || die "红因串去重 $NR < 实计 $NW ⇒ 两条臂撞在同一件事上（坑 657）"
[ "$NW" = "$WANT_RED" ] || die "红臂计数与判定表不符：实取 $NW ≠ EXPECT 里的 red $WANT_RED"
say "红因互异：$NR/$NW（尺=对四条红臂的首条红因行现取后去重对撞，python 字符安全截断）"

# ---------- §4 零副作用自证 ----------
python3 "$JL" "$BASE1" >"$RUN/base1b.txt" 2>&1 || die "复跑基线转红 ⇒ 本腿污染了被测件（坑 489）"
cmp -s "$RUN/base1b.txt" "$RUN/base1.txt" || die "复跑基线判定痕与首跑不等 ⇒ 尺不稳定（坑 658）"
SHA1A1=$(sha256sum "$BASE1" | cut -c1-12); SHA1B1=$(sha256sum "$BASE2" | cut -c1-12)
LN1A=$(wc -l <"$BASE1"); LN2A=$(wc -l <"$BASE2")
[ "$SHA1A1" = "$SHA1A" ] && [ "$SHA1B1" = "$SHA1B" ] \
  || die "被测件在本腿内 sha 漂移：$BASE1 $SHA1A→$SHA1A1 ／ $BASE2 $SHA1B→$SHA1B1 ⇒ 本腿写了被测件（坑 693/709）"
[ "$LN1A" = "$LN1" ] && [ "$LN2A" = "$LN2" ] \
  || die "被测件在本腿内行数漂移：$LN1→$LN1A ／ $LN2→$LN2A"
say "还原自证：基线复跑判定痕 cmp=SAME；两件 sha12 $SHA1A1/$SHA1B1 与行数 $LN1A/$LN2A 同开局逐字等值（尺=sha256-12 + wc，本腿零写入）"

# ---------- §5 判定行冻结（打印前反抽自证，坑 662） ----------
NRED=0; NGREEN=0
for i in "${!ARMS[@]}"; do
  case "${EXPECT[$i]}" in red) NRED=$((NRED+1));; green) NGREEN=$((NGREEN+1));; esac
done
JLINE="JLINTSELF: OK 臂数 $N（红臂 $NRED 条各自钉不同主张、诱饵 $NGREEN 条不红）｜调用位⇄模板槽尺有牙｜槽尺 $B1/$B2 现取｜沙箱 $SB｜基线复跑同痕"
[ "$(printf '%s\n' "$JLINE" | grep -c '^JLINTSELF')" = 1 ] || die "判定行被灌成多行（坑 648②）"
printf '%s\n' "$JLINE" | grep -qE "^JLINTSELF: OK 臂数 [0-9]+（红臂 [0-9]+ 条各自钉不同主张、诱饵 [0-9]+ 条不红）｜调用位⇄模板槽尺有牙｜槽尺 [0-9]+/[0-9]+ 现取｜沙箱 /[^｜]+｜基线复跑同痕$" \
  || die "判定行整行反抽不过（文案与尺脱钩，坑 662）：$JLINE"
[ "$N" = "$((NRED + NGREEN))" ] || die "臂账恒等式不成立 $N ≠ $NRED+$NGREEN（坑 648②）"
[ "$NRED" = "$NR" ] || die "红臂账与互异分母不符：$NRED ≠ $NR（坑 648②）"
say "$JLINE"
