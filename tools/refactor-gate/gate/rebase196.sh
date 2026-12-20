#!/bin/bash
# 批 193 基线重定腿（脚本号 = 批号 + 3 ⇒ 196）：把 records/baseline.json 随本批现树重定并入库，
#   随后**立即**复验 check g1,g2,g3 与重跑三条 NC 腿（坑 636：尺子换了，旧日志的绿作废）。
#
# 为什么本批 src 零字节**仍要**重定（批 190/191 不重定，批 192 是因为 lines 必漂）：
#   本批 lines 三向恒等（step196 §1b 已钉 树侧锚==facts==baseline=128090），但基线 50 键里的
#   **fqn_vector_verify_coverage** 随面树新增而漂——批 193 实测 netip.Addr 向量 30 → 31，由
#   verify/src/t_sshsess196.cj 的 `.Addr()` 供养（step196 §1c 用 gate.py:377 同一 token 复算撞平）。
#   不重定的后果不是"本批红"，而是**下批的尺坏掉**：step197 的 §1c 主张「漂向量恰一条、漂量恰 1」，
#   旧基线会让批 193 的 +1 与下批的 +1 叠成"漂量 2"，红因是尺不是树（坑 636/652 同族）。
#   ⇒ 本批立口径：**重定的触发条件不是"src 动了"，而是"基线里任一值键随现树漂了"**。
#   这条口径在本件里落了牙（§3 断言"漂向量恰一条且 +1"，零漂则当场 FATAL，不许空转记绿）。
#
# 链序（坑 649 顺序耦合）：step196（入树链，含全量三轮）→ **rebase196（本件）** → close196（收盘自证）→ art196（工件沿用）。
#   本件排在 close196 之前是硬要求：close196 §8 的判据是「三 NC 腿必须新于 $O/baseline.json」，
#   重定若放到 close 之后，那条腿当批永红（与坑 649 里 art19x 换工件 ⇒ close19x §7 当批永红 同一形状）。
#
# fork 自 gate/close194.sh 的基线段 + gate/step192.sh §基线键账（只读复用其尺，不抽公共件——
#   抽了就把两把尺收成一把，坑 640 的反面）。相对它们的变更点（逐条带出处）：
#   H1 本件是**写侧**：前一批的重定是在终端手做、链上只验；本批把「归档 → 现采 → 投影 → 入库 → 复验 → 重跑 NC」
#      全串成一条腿，判定行自己落痕。理由：批 190 坑 656 的教训是"落点没人问"，手做重定没有痕可审。
#   H2 head 键**不并账**：TODO-M1（baseline.json 的 head 键口径）待业主拍板，本件沿用批 189 的处置
#      （records/baseline.json:2 head=ea6132c 保持不动，另做 merge-base 祖先校验）。⇒ 本件不是"推荐口径"的实现，
#      是"未拍板前不动这条键"的实现；判定行必须把 head 值印出来，免得下批以为已经随批重定了。
#   H3  exempt 键按 judge.py:51 BASELINE_EXEMPT 现取，不写死键名（坑 651：固化串的出处只在写它那一批有效）。
#   H4 键序一律取**重定前那份基线**的键序（records/baseline.json），键数须恰 50（坑 636 入库形制）。
#   H5 三道写法闸：round-trip 逐字节、末尾换行、records==台架 cmp；缺一即 FATAL 且不入库（先写 .new 再 mv）。
#   H6 复验腿的"新"用 -nt 文件时刻尺，不用日志里的时间串（坑 656/660：串可被拼，-nt 不能）。
#
# 纪律（本件用到的每一条都在正文里落了牙）：sha12 = sha256sum|cut -c1-12 且取完验形（坑 655）；
#   计数一律现取（坑 648①）；整行锚定 + 单值断言（坑 648②）；不覆盖已存在的归档件（坑 528）；
#   守卫先于副作用（root → 落点越界 → flock → 才 mkdir/:>LOG，坑 656/179）；判定行开局往返自校（坑 672）；
#   判定行打印前反抽 + 与现取值逐位等值（坑 662/668）；坑 435 绝不并发套跑（BUSY_PATS 等待）；
#   NC 腿必须 root 启动内部经 runuser zen（坑 529），且 run_gate.sh 的 owncheck 要求仓内无 root 属主文件（坑 484）。
set -u
export LC_ALL=C
[ "$(id -u)" = 0 ] || { echo "FATAL 本件自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
EXPECT=${REBASE196_EXPECT:-/home/zen/cjtmp}
G=${G:-/home/zen/cjtmp/gate}
O=${O:-$G/out}
case "$O" in
  "$EXPECT"/*) : ;;
  *) echo "FATAL 落点越界（坑 656）O=$O 不在前缀 $EXPECT 内；本件另有一把尺要求 $O 恰为台架 out（见 §守卫后的 BENCH_OUT 断言）⇒ 要干跑请整目录换（G 与 run_gate 的 out 同源），别只换 EXPECT"; exit 1 ;;
esac
exec 9>/tmp/rebase196.lock
flock -n 9 || { echo "FATAL 已有另一条 rebase196 持锁 ⇒ 坑 435 不许并发"; exit 1; }
mkdir -p "$O"; LOG=$O/rebase196.log; : > "$LOG"
rm -f "$O"/rebase196.*.out 2>/dev/null
say(){ printf '%s\n' "$*" | tee -a "$LOG"; }
die(){ say "REBASE196: FAIL $*"; DONE=1; exit 1; }
chknum(){ local nm=$1 v=$2
  [ -n "$v" ] || die "抽取值 $nm 为空 ⇒ 上游实印形变了（坑 646）"
  [ "$(printf '%s\n' "$v" | grep -c .)" = 1 ] || die "抽取值 $nm=[$v] 多行 ⇒ 没整行锚定（坑 648②）"
  case "$v" in (*[!0-9]*) die "抽取值 $nm=[$v] 含非数字 ⇒ 抽取错位（坑 648②)";; esac
}
hex12(){ local v; v=$(sha256sum "$1" 2>/dev/null | cut -c1-12) || return 1
  case "$v" in ????????????) : ;; *) echo "sha12 取到长度 ${#v}（须 12）件=$1（尺=sha256sum|cut -c1-12）" >&2; return 2 ;; esac
  printf '%s' "$v"; }
BENCH_OUT=/home/zen/cjtmp/gate/out
[ "$O" = "$BENCH_OUT" ] || die "本件的 §4 复验与 §5 NC 腿依赖 run_gate.sh 硬编码的 out 目录（run_gate.sh:25 G=/home/zen/cjtmp/gate）⇒ 沙箱另指 $O 会让 -nt 尺比错文件（坑 656）；本件只能在台架 out 上正式跑"
DONE=0
trap 'rc=$?; [ "$DONE" = 1 ] || say "REBASE196: NEEDS-LOOK（收尾未通过，红因见上方 FAIL/FATAL 行，坑 561）rc=$rc"' EXIT
T0=$(date +%s)

REPO=${REPO:-/home/zen/MiaoMeng/miaomeng}
GG=$REPO/tools/refactor-gate/gate
REC=$REPO/tools/refactor-gate/records
RGB=$G/run_gate.sh
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }
OLDB=$O/baseline.json.pre196
NEWB=$O/baseline.json
FACTS_OLD=$O/facts.196.json          # step196 §1b 现采（第一刻）
FACTS_NEW=$O/facts.rebase196.json    # 本件现采（第二刻）
WANT_KEYS=${WANT_KEYS:-50}
WANT_LINES=${WANT_LINES:-128090}            # 批 192 收盘 lines 锚：本批 src 零字节 ⇒ 重定后仍须等值

# ---- 判定行：单一模板 + 开局往返自校（坑 672，与 step196/close196/teeth196a 同构）----
JTMPL='REBASE196: OK 基线重定 lines %s==%s 恒等（本批 src 零字节）而覆盖向量已漂 ⇒ 仍须重定：不重定则下批「漂量恰 1」叠成「漂量 2」，红因是尺不是树（坑 636/652）｜%s 键、键序同 pre196、head 沿用 %s 不并账=TODO-M1 待裁决｜两刻现采越界键 %s 个（尺=facts.196 vs facts.rebase196 非豁免键逐值）｜check g1,g2,g3 GREEN rc=%s 日志 %s 行｜NC 三腿重跑且新于基线 判定计数 %s/%s/%s（尺=各腿判定行 "K/K 全过" 之 K）｜入库 records==台架 逐字节 sha12 %s'
jbuild(){ printf "$JTMPL" "$@"; }
# 坑 669：sed 替换段只认 \1..\9 ⇒ 十组必须拆两条，重叠的两组互印
PA='s/^REBASE196: OK 基线重定 lines ([0-9]+)==([0-9]+) 恒等（本批 src 零字节）而覆盖向量已漂 ⇒ 仍须重定：不重定则下批「漂量恰 1」叠成「漂量 2」，红因是尺不是树（坑 636\/652）｜([0-9]+) 键、键序同 pre196、head 沿用 ([0-9a-f]{7}) 不并账=TODO-M1 待裁决｜两刻现采越界键 ([0-9]+) 个.*｜check g1,g2,g3 GREEN rc=([0-9]+) 日志 ([0-9]+) 行｜NC 三腿重跑且新于基线 判定计数 ([0-9]+)\/([0-9]+)\/[0-9]+（尺=.*$/\1 \2 \3 \4 \5 \6 \7 \8 \9/p'
PB='s/^REBASE196: OK .*判定计数 ([0-9]+)\/([0-9]+)\/([0-9]+)（尺=各腿判定行 "K\/K 全过" 之 K）｜入库 records==台架 逐字节 sha12 ([0-9a-f]{12})$/\1 \2 \3 \4/p'
jextract(){ local L=$1
  { sed -nE "$PA" <<<"$L"; sed -nE "$PB" <<<"$L" | awk '{print $3" "$4}'; } | tr '\n' ' ' | sed 's/ *$//'
}
DJ=(128090 128090 50 ea6132c 0 0 24 10 6 6 e1b6d1592344)
[ "$(printf '%s' "$JTMPL" | grep -o '%s' | wc -l)" = "${#DJ[@]}" ] \
  || die "模板 %s 位数实测 $(printf '%s' "$JTMPL" | grep -o '%s' | wc -l) ≠ 样板词元 ${#DJ[@]} ⇒ 判定行会漏位（坑 648②）"
for w in "${DJ[@]}"; do case "$w" in *%*) die "样板词元含百分号（[$w]）⇒ 污染 printf 格式串";; esac; done
GOT=$(jextract "$(jbuild "${DJ[@]}")")
[ "$GOT" = "${DJ[*]}" ] || die "判定行往返自校不过：抽出 [${GOT}] ≠ 样板 [${DJ[*]}] ⇒ 尺子与文案脱钩，本腿不配开跑（坑 672/648②）"
NSEGD=$(awk -F'｜' '{print NF}' <<<"$(jbuild "${DJ[@]}")")
[ "$NSEGD" = 6 ] || die "样板段数实测 $NSEGD ≠ 6（尺=awk -F 全角竖线 NF）⇒ 段数锚与模板结构脱钩（坑 648②）"
say "落点 O=$O LOG=$LOG 前缀=$EXPECT 台架=$RGB 起点基线=$NEWB 归档侧=$OLDB｜判定行往返自校 ${#DJ[@]} 词元/$NSEGD 段 通过（坑 672）"

MYPG=$(ps -o pgid= -p $$ | tr -d ' ')
busy(){ local p g; for p in $(pgrep -f "$1"); do [ "$p" = "$$" ] && continue; g=$(ps -o pgid= -p "$p" 2>/dev/null | tr -d ' '); [ -z "$g" ] && continue; [ "$g" = "$MYPG" ] && continue; return 0; done; return 1; }
BUSY_PATS=( 'run_gate\.sh g0$' 'step[0-9]+[a-z]*\.sh$' 'close[0-9]+[a-z]*\.sh$' 'art[0-9]+[a-z]*\.sh$'
            'teeth[0-9]+[a-z]*\.sh$' 'order191\.sh$' 'nc[a-z]*[0-9]+\.sh$' 'load1[0-9a-z]*\.sh$' 'mb19[0-9]\.sh$' )
anybusy(){ local p; for p in "${BUSY_PATS[@]}"; do busy "$p" && return 0; done; return 1; }

say "== 0) 前置：step196 已绿 + 两侧 facts 有原件 + 现基线形制未破 =="
[ -s "$RGB" ] || die "缺台架入口 $RGB（坑 536）⇒ 复验腿与 NC 腿没有驱动器"
SL=$O/step196.log
[ -s "$SL" ] || die "缺 $SL 或零字节（坑 536）⇒ 入树腿没跑，本件重定的树还没定稿"
[ "$(grep -cE '^STEP196: OK ' "$SL")" = 1 ] || die "step196.log 判定行实测 $(grep -cE '^STEP196: OK ' "$SL") 条 ≠ 1 ⇒ 入树腿没绿（坑 499）"
[ "$(grep -cE '^STEP196 ABORT|^STEP196: NEEDS-LOOK' "$SL")" = 0 ] || die "step196.log 含 ABORT/NEEDS-LOOK 痕 ⇒ 前置未齐，本件不得替它重定尺（坑 561/499）"
[ -s "$FACTS_OLD" ] || die "缺 $FACTS_OLD（step196 §1b 应已采）⇒ 两刻对照的第一刻断了（坑 536）"
[ -s "$REC/baseline.json" ] || die "缺 $REC/baseline.json（坑 536）⇒ 键序与 head 沿用值没有出处"
K0=$(python3 -c "import json;d=json.load(open('$REC/baseline.json'));print(len(d))" 2>/dev/null)
[ "${K0:-NONE}" = "$WANT_KEYS" ] || die "records/baseline.json 键数实测 ${K0:-取不到} ≠ $WANT_KEYS（尺=python 键计数）⇒ 入库形制已破，先修形制再重定（坑 636）"
nw=0
while anybusy; do
  sleep 15; nw=$((nw + 1)); [ $((nw % 4)) -eq 0 ] && say "  仍在等 $((nw * 15))s：$(pgrep -af 'step1[0-9]+.*\.sh$|close1[0-9]+.*\.sh$|teeth1[0-9]+.*\.sh$|order191\.sh$' | grep -v "$MYPG" | head -2 | tr '\n' ' ')"
done
say "  前序已退出 $(date +%T)（等了 $((nw * 15))s，尺名=pgrep -f × BUSY_PATS 实测）"
HEAD0=$(git -C "$REPO" rev-parse --short=7 HEAD)
say "  当前 HEAD=$HEAD0；仓内 root 属主文件预检交给 run_gate.sh 的 owncheck（坑 484），本件不重复实现"

say "== 1) 归档重定前的基线（坑 528：已存在即拒，不覆盖）=="
cmp -s "$REC/baseline.json" "$NEWB" || die "records/baseline.json 与 $NEWB 不逐字节同 ⇒ 台架侧已被别的腿刷过或本批起点断了，先归因再重定（坑 636/652）"
[ -e "$OLDB" ] && die "$OLDB 已存在 ⇒ 本件已跑过；重跑会覆盖重定前的对照侧（坑 528）。要把上一轮改名归档（*.b<轮>.*）再来"
cp -p "$NEWB" "$OLDB"
cmp -s "$OLDB" "$NEWB" || die "cp -p 之后归档件与现盘不符（尺=cmp -s）⇒ 拷贝被中断（坑 536）"
OLDS=$(hex12 "$OLDB") || die "归档件 sha12 取形失败"
say "  归档 ok：$OLDB（$WANT_KEYS 键，sha12=$OLDS，尺=sha256sum|cut -c1-12）"

say "== 2) 第二刻现采（与本件同树，键集须是基线键序的超集）=="
run "cd $G && bash $RGB facts rebase196" > "$O/rebase196.facts.out" 2>&1 \
  || die "run_gate.sh facts rebase196 失败（rc=$?，尾痕 [$(tail -2 "$O/rebase196.facts.out" | tr '\n' ' ')]）⇒ 采集不过就没法重定（坑 536）"
[ -s "$FACTS_NEW" ] || die "采完缺 $FACTS_NEW 或零字节（尺=-s；采集器把 stdout 重定向到这里）⇒ 落盘没发生（坑 593）"
grep -q '^facts\[rebase196\] head=' "$O/rebase196.facts.out" || die "采集回显行不在盘（尺=grep -c 行首锚，实测 $(grep -c '^facts\[rebase196\] head=' "$O/rebase196.facts.out")）⇒ 采集器输出形变了（坑 653）"
say "  现采回显：$(grep -m1 '^facts\[rebase196\] head=' "$O/rebase196.facts.out")"

say "== 3) 按旧键序投影 50 键 + 剥 exempt + head 不并账 → 三道写法闸 → 入库 =="
python3 - "$OLDB" "$FACTS_NEW" "$FACTS_OLD" "$NEWB.new" "$G/judge.py" "$WANT_LINES" 2>&1 <<'PY' | tee -a "$LOG"
import ast, json, os, re, sys
oldp, fnewp, foldp, outp, judgep, want_lines = sys.argv[1:7]
for pp, lbl in ((oldp, "重定前基线"), (fnewp, "第二刻 facts"), (foldp, "第一刻 facts"), (judgep, "judge.py")):
    assert os.path.isfile(pp) and os.path.getsize(pp) > 0, f"{lbl} {pp} 不在盘或零字节（尺=os.path.getsize）⇒ 投影没有输入，拒绝凭空写基线（坑 536）"
old = json.load(open(oldp, encoding="utf-8"))
fn = json.load(open(fnewp, encoding="utf-8"))
fo = json.load(open(foldp, encoding="utf-8"))
# H3：exempt 键名从 judge.py 现取，不写死（坑 651）
src = open(judgep, encoding="utf-8").read()
m = re.search(r"^BASELINE_EXEMPT\s*=\s*(.+)$", src, re.M)
assert m, "judge.py 里抽不到 BASELINE_EXEMPT 整行（尺=行首锚 ^…=$ + re.M）⇒ exempt 口径没了出处，禁止凭记忆投影（坑 587/638）"
val = ast.literal_eval(m.group(1))          # judge.py:51 是 {leg: {键…}} 的嵌套 dict
assert isinstance(val, dict) and val, f"BASELINE_EXEMPT 解析成非空 dict 之外（实测 {type(val).__name__}）⇒ 结构变了，先读 judge.py 再投影"
exempt = set()
for leg, ks in val.items():
    assert leg in ("g1", "g2", "g3"), f"exempt 出现了未知 leg 键 [{leg}] ⇒ judge.py 的腿名账变了（坑 653）"
    exempt |= set(ks)
assert {"lex_stripped_files", "lex_removed_ranges"} <= exempt, f"exempt 现取集合缺那两个已知键（实测 {sorted(exempt)}）⇒ 尺没落点，投影会把 facts 自证键并进基线（坑 638/636）"
missing = [k for k in old if k not in fn and k not in exempt]
assert not missing, f"新采集里没有这些基线键（键集缩了，不是重定而是断账）：{missing}"
new = {k: (old[k] if k == "head" else fn[k]) for k in old if k in fn or k == "head"}   # H2：head 不并账
assert list(new) == list(old), "投影后键序与重定前不同 ⇒ 违反 H4（坑 636）"
assert len(new) == 50, f"投影后键数 {len(new)} ≠ 50（键数={len(old)}，其中 facts 缺 {len(missing)}）⇒ 形制破了（坑 636）"
raw = json.dumps(new, indent=2, ensure_ascii=True) + "\n"
assert raw == json.dumps(json.loads(raw), indent=2, ensure_ascii=True) + "\n", "写法不是 indent=2+ensure_ascii=True+末尾换行（坑 636）"
open(outp, "w", encoding="utf-8").write(raw)
# H1 的第二把尺：投影件与两个不同刻的 facts 交叉（非豁免键一律 == 第二刻；lines 之外的漂移必须点名）
drift = sorted(k for k in new if k in fo and k not in exempt | {"head"} and new[k] != fo[k])
print(f"  exempt 现取={sorted(exempt)}｜投影 {len(new)} 键｜head 沿用 {new['head']}｜lines {old['lines']} -> {new['lines']}"
      f"（第二刻 facts.lines={fn['lines']}）｜与第一刻 facts.196 不同的非豁免键 {len(drift)} 个{('：' + ','.join(drift)) if drift else ''}")
assert old["lines"] == fn["lines"] == new["lines"] == int(want_lines), \
        f"lines 在漂（重定前={old['lines']} 第二刻={fn['lines']} 投影={new['lines']} 锚={want_lines}）⇒ 本批主张 src 零字节，先归因再重定（坑 637 换向）"
cov_o, cov_n = old["fqn_vector_verify_coverage"], fn["fqn_vector_verify_coverage"]
cov_drift = sorted(k for k in (set(cov_o) | set(cov_n))
                   if cov_o.get(k, {}).get("files") != cov_n.get(k, {}).get("files"))
delta = [(k, cov_o.get(k, {}).get("files"), cov_n.get(k, {}).get("files")) for k in cov_drift]
print(f"  覆盖向量对照（尺=fqn_vector_verify_coverage 逐向量比 files 计数）：重定前 {len(cov_o)} 向量 -> 现采 {len(cov_n)} 向量，漂离 {len(cov_drift)} 条 {delta}")
assert len(cov_drift) == 1 and delta[0][2] - delta[0][1] == 1, \
    f"覆盖向量漂离实测 {delta} ≠ 恰一条且 +1 ⇒ 与本批「新增一张面」的主张不符；**零漂则本件无必要**，应当跳过而不是空转记绿（坑 638）"
assert new["fqn_vector_verify_coverage"][cov_drift[0]]["files"] == cov_n[cov_drift[0]]["files"], \
    f"投影件里 {cov_drift[0]} 没取到现采值（投影={new['fqn_vector_verify_coverage'][cov_drift[0]]['files']} 现采={cov_n[cov_drift[0]]['files']}）⇒ 下批的尺又是旧的，本件白跑（坑 638）"
print(f"PROJ196 {len(new)} {old['lines']} {new['lines']} {len(drift)} {new['head']}")
PY
[ "${PIPESTATUS[0]}" = 0 ] || die "投影段不过（尺=上面 python 断言）⇒ 基线没写成，盘上 $NEWB 仍是旧尺（坑 636）"
PJ=$(sed -nE 's/^PROJ196 ([0-9]+) ([0-9]+) ([0-9]+) ([0-9]+) ([0-9a-f]{7})$/\1 \2 \3 \4 \5/p' "$LOG" | tail -1)
read -r K_NUM L_OLD L_NEW L_DRIFT L_HEAD <<<"$PJ"
[ -n "${K_NUM:-}" ] || die "抽不出 PROJ196 五数（尺=sed 整行锚定 + 形校验）⇒ 投影回显形变了（坑 646/653）"
for v in K_NUM L_OLD L_NEW L_DRIFT; do chknum "$v" "${!v}"; done
{ [ "$K_NUM" = "$WANT_KEYS" ] && [ "$L_DRIFT" = 0 ] && [ "$L_NEW" = "$L_OLD" ] && [ "$L_NEW" = "$WANT_LINES" ]; } \
  || die "投影自洽不符：键数 $K_NUM（须 $WANT_KEYS）/ 越界键 $L_DRIFT（须 0）/ lines $L_OLD==$L_NEW（须**相等**，本批 src 零字节）且须撞锚 $WANT_LINES"
tail -c 1 "$NEWB.new" | od -c | head -1 | grep -q '\\n' || die "投影件末尾无换行（尺=tail -c1 | od -c）⇒ 写法变了（坑 636）"
mv -f "$NEWB.new" "$NEWB"
cp -p "$REC/baseline.json" "$O/baseline.json.records.pre196"
cmp -s "$REC/baseline.json" "$OLDB" || die "入库前的 records/baseline.json 与归档侧不同（尺=cmp -s）⇒ 仓内基线在批中被动过，先归因（坑 652）"
cp -f "$NEWB" "$REC/baseline.json"
cmp -s "$REC/baseline.json" "$NEWB" || die "入库后 records 与台架侧不逐字节同（尺=cmp -s）⇒ 拷贝被中断（坑 536）"
RECS=$(hex12 "$REC/baseline.json") || die "入库件 sha12 取形失败"
NEWS=$(hex12 "$NEWB") || die "台架基线 sha12 取形失败"
[ "$RECS" = "$NEWS" ] || die "入库件 sha12 $RECS ≠ 台架件 $NEWS ⇒ 两份尺不同源（坑 636）"
say "  入库 ok：$REC/baseline.json sha12=$RECS（重定前仓内侧另档 $O/baseline.json.records.pre196，坑 528）"

say "== 4) 立即复验 check g1,g2,g3（尺子换了，旧绿作废 ⇒ 必须现跑，坑 636）=="
CKLOG=$O/check.g1,g2,g3.log
[ ! -e "$CKLOG" ] || cp -p "$CKLOG" "$CKLOG.b$(date +%Y%m%d%H%M%S)"
run "cd $G && bash $RGB check g1,g2,g3" > "$O/rebase196.check.out" 2>&1
CRC=$?
[ "$CRC" = 0 ] || die "check g1,g2,g3 退出码 $CRC（尾痕 [$(tail -3 "$CKLOG" 2>/dev/null | tr '\n' ' ')]）⇒ 新基线下静态腿变红，本批不能带红尺出货（坑 553/636）"
grep -q '^VERDICT: GREEN' "$CKLOG" || die "复验日志 $CKLOG 里没有 VERDICT: GREEN 行（尺=grep -q 行首锚）⇒ run_gate.sh 的退出码与标记行须二者齐（坑 553 口径）"
CRLF=$(wc -l < "$CKLOG")
chknum CRLF "$CRLF"
[ "$CKLOG" -nt "$NEWB" ] || die "$CKLOG 不比新基线 $NEWB 新 ⇒ 复验跑在重定之前（尺=-nt，坑 649）"
say "  复验 ok：rc=$CRC、日志 $CRLF 行、含 VERDICT: GREEN（尺=grep -q 行首锚 + wc -l）"

say "== 5) 重跑三条 NC 腿（nc188/nc190/nc191：注入即红、还原即绿，判据对旧基线的绿不作废不算重跑）=="
declare -A NCNT
for pair in "nc188:NC188" "nc190:NC190" "nc191:NC191"; do
  lg=${pair%%:*}; tag=${pair##*:}
  [ -f "$GG/$lg.sh" ] || die "NC 腿 $GG/$lg.sh 不在盘（尺=-f）⇒ 重跑清单与实际脱节（坑 638）"
  # 归档"存在即跳过并印 sha 留证"，绝不无条件 cp -p：首轮已在 §5 早步存好 pre196，而失败轮随后把
  #   $O/$lg.log 覆成了半截痕（runuser FATAL 72 字节）⇒ 再 cp -p 就是拿半截痕替换掉批 191 的对照侧（坑 528/673）。
  if [ -e "$O/$lg.log.pre196" ]; then
    [ -s "$O/$lg.log.pre196" ] || die "$O/$lg.log.pre196 已存在却零字节 ⇒ 对照侧坏了，先归因（坑 536）"
    say "  $lg 重定前痕沿用已有归档 $O/$lg.log.pre196（sha12=$(hex12 "$O/$lg.log.pre196")，尺=存在即跳过、不覆盖）"
  elif [ -s "$O/$lg.log" ]; then
    cp -p "$O/$lg.log" "$O/$lg.log.pre196"
    say "  $lg 重定前痕已归档 sha12=$(hex12 "$O/$lg.log.pre196")"
  else
    say "  $lg 重定前无在盘日志（$O/$lg.log 缺或零字节）⇒ 本轮起它才是新痕"
  fi
  # 属主前置方向相反（批 192 实测）：run_gate.sh 的 facts/check 必须切 zen（owncheck 拒 root 属主文件，坑 484），
  #   而 nc18x.sh **自带 runuser、要求 root 启动**——套 run() 会让它开局就 FATAL 退出（红因是属主不是判据）。
  #   所以这里 root 直跑，绝不复用 run()。
  ( cd "$REPO" && bash "$GG/$lg.sh" ) > "$O/rebase196.$lg.out" 2>&1 \
    || { say "  尾痕：$(tail -4 "$O/$lg.log" 2>/dev/null | tr '\n' ' ')"; die "$lg.sh 退出码非 0（尺=root 直跑的 rc）⇒ 新基线下这条 NC 没绿（坑 636）"; }
  [ -s "$O/$lg.log" ] || die "$lg.log 缺或零字节（坑 536）⇒ 腿没落痕，判定不成立"
  nv=$(grep -cE "^$tag: OK " "$O/$lg.log")
  [ "$nv" = 1 ] || die "$lg.log 的 $tag: OK 判定行实测 $nv 条 ≠ 1（尺=grep -cE 行首锚，坑 659 行首锚 + 坑 648②）"
  nn=$(grep -cE "^$tag: NEEDS-LOOK|^$tag: FAIL" "$O/$lg.log")
  [ "$nn" = 0 ] || die "$lg.log 同时含 $tag 兜底/失败痕 $nn 行 ⇒ 与判定行并存即作废（坑 561）"
  [ "$O/$lg.log" -nt "$NEWB" ] || die "$lg.log 不比新基线新 ⇒ 这条腿读的还是旧尺的绿（坑 636）"
  # 三条腿的"臂数"写法不同源（本轮实测）：nc188 印「三哨兵×三臂 10/10 全过」（中文数词 + 阿拉伯计数），
  #   nc190/nc191 印「六臂 6/6 全过」⇒ 旧尺 `([0-9]+)臂` 三条腿命中 0 个，腿红成"抽不出臂数"而红因在尺（坑 653）。
  #   三条共用的形是「K/K 全过」：K=该腿本次实测的判定项数；反向引用把"两侧同值"钉进尺里（不是恒等式，写歪即不中）。
  NJ=$(grep -cE "^$tag: OK .*[0-9]+/[0-9]+ 全过" "$O/$lg.log")
  [ "$NJ" = 1 ] || die "$lg.log 里「判定行 + K/K 全过」实测 $NJ 条 ≠ 1（尺=grep -cE 行首锚）⇒ 判定行形变了，先怀疑尺（坑 653）"
  NCNT[$lg]=$(sed -nE "s/^$tag: OK .*([0-9]+)\/\1 全过.*/\1/p" "$O/$lg.log" | tail -1)
  [ -n "${NCNT[$lg]:-}" ] || die "从 $lg.log 判定行抽不出「K/K 全过」之 K（尺=sed 整行锚 + 反向引用，实测行 [$(grep -m1 "^$tag: OK " "$O/$lg.log" | cut -c1-60)]）⇒ 文案与尺脱钩（坑 646）"
  chknum "NCNT[$lg]" "${NCNT[$lg]}"
  # 第二条尺取不同算子（grep -oE + cut），与 sed 反向引用互印；同刻但异尺（坑 668 要求"两侧不得同算法"）
  KNT=$(grep -m1 "^$tag: OK " "$O/$lg.log" | grep -oE '[0-9]+/[0-9]+ 全过' | head -1 | cut -d/ -f1)
  [ "$KNT" = "${NCNT[$lg]}" ] || die "两条独立抽取尺不一致：sed 反向引用=${NCNT[$lg]} vs grep -oE+cut=$KNT（尺名各印）⇒ 有一条锚错位（坑 668/646）"
  say "  $tag ok：判定计数 ${NCNT[$lg]}（尺=判定行 \"K/K 全过\" 之 K；行锚计数 $NJ；二尺 $KNT 同值）｜痕 $(grep -m1 "^$tag: OK " "$O/$lg.log" | cut -c1-70)…"
done

DONE=1
say "== 判定 =="
JLINE=$(jbuild "$L_OLD" "$L_NEW" "$K_NUM" "$L_HEAD" "$L_DRIFT" "$CRC" "$CRLF" "${NCNT[nc188]}" "${NCNT[nc190]}" "${NCNT[nc191]}" "$RECS")
NSEG=$(awk -F'｜' '{print NF}' <<<"$JLINE")
[ "$NSEG" = "$NSEGD" ] || die "判定行段数实测 $NSEG ≠ 模板段数 $NSEGD（坑 648②）"
RA=$(sed -nE "$PA" <<<"$JLINE" | tail -1)
RB=$(sed -nE "$PB" <<<"$JLINE" | tail -1)
[ -n "$RA" ] || die "判定行反抽 A 不中（尺=sed 行首锚）⇒ 文案与尺脱钩（坑 646）"
[ -n "$RB" ] || die "判定行反抽 B 不中（尺=sed 尾段锚）⇒ 尾段文案漂了（坑 646）"
read -r a1 a2 a3 a4 a5 a6 a7 a8 a9 <<<"$RA"
read -r b1 b2 b3 b4 <<<"$RB"
[ "$b1" = "$a8" ] && [ "$b2" = "$a9" ] || die "重叠的两组数被两条 sed 抽出不同值：A[$a8 $a9] vs B[$b1 $b2]（尺=两条独立抽取互印）⇒ 有一条锚错位（坑 669/646）"
{ [ "$a1" = "$L_OLD" ] && [ "$a2" = "$L_NEW" ] && [ "$a3" = "$K_NUM" ] && [ "$a4" = "$L_HEAD" ] && [ "$a5" = "$L_DRIFT" ] \
  && [ "$a6" = "$CRC" ] && [ "$a7" = "$CRLF" ] && [ "$b1" = "${NCNT[nc188]}" ] && [ "$b2" = "${NCNT[nc190]}" ] \
  && [ "$b3" = "${NCNT[nc191]}" ] && [ "$b4" = "$RECS" ]; } \
  || die "判定行反抽值与现取值不等：抽[$a1 $a2 $a3 $a4 $a5 $a6 $a7 $b1 $b2 $b3 $b4] / 现[$L_OLD $L_NEW $K_NUM $L_HEAD $L_DRIFT $CRC $CRLF ${NCNT[nc188]} ${NCNT[nc190]} ${NCNT[nc191]} $RECS]（坑 662）"
# 反抽的第二侧必须回到**更早的冻结出处**，不能只跟同刻的现取值自证（坑 668）
BLN=$(python3 -c "import json;print(json.load(open('$NEWB'))['lines'])")
BOLN=$(python3 -c "import json;print(json.load(open('$OLDB'))['lines'])")
BKEY=$(python3 -c "import json;print(len(json.load(open('$NEWB'))))")
BHEAD=$(python3 -c "import json;print(json.load(open('$NEWB'))['head'])")
{ [ "$BLN" = "$L_NEW" ] && [ "$BOLN" = "$L_OLD" ] && [ "$BKEY" = "$K_NUM" ] && [ "$BHEAD" = "$L_HEAD" ]; } \
  || die "盘上基线四数（new.lines=$BLN old.lines=$BOLN keys=$BKEY head=$BHEAD）≠ 判定行 [$L_NEW/$L_OLD/$K_NUM/$L_HEAD]（尺=python 现读入库件）⇒ 打印前基线又被动过（坑 668）"
say "$JLINE"
grep -qF "$JLINE" "$LOG" || { echo "FATAL 判定行没落盘（坑 179③）LOG=$LOG"; exit 1; }
say "  （下批起点：records/baseline.json sha12=$RECS、lines $L_OLD==$L_NEW 恒等（src 零字节）、覆盖向量已随批并进新基线、head 仍 $L_HEAD=TODO-M1 未拍板）"
chown zen:zen "$LOG" "$NEWB" "$OLDB" "$REC/baseline.json" "$FACTS_NEW" "$CKLOG" "$O"/rebase196.*.out 2>/dev/null
echo done
