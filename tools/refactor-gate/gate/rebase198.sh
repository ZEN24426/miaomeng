#!/bin/bash
# 批 195 基线重定腿（脚本号 = 批号 + 3 ⇒ 198）：把 records/baseline.json 随本批现树重定并入库，
#   随后**立即**复验 check g1,g2,g3 与重跑三条 NC 腿（坑 636：尺子换了，旧日志的绿作废）。
#
# 为什么本批必须重定（批 190/191 双零改动不重定，批 193 只漂覆盖向量也重定）：批 195 动了 src 两件
#   （src/transport/ssh/key.cj 净 +238/-0、src/transport/ssh/transport.cj 净 +16/-10 ⇒ 树侧 lines 净额 +244，
#    128109->128353；两件的 numstat 由 `git diff --numstat HEAD -- <件>` 现取，与 step198 §1b 的读数同值。
#    写这一行前先看清 numstat 的分子/分母，别拿净额倒推抄数 —— 坑 648① 的注释形在批 194 上真实翻过车）
#   并新增一张行为面 198A ⇒ 基线 50 键里随现树漂的**值键不止 lines**：step198 §1c 实测漂五条
#   {array_index_writes_sites, head, lines, module_edges, pkg_edge_list}，而 head 按 H2 不并账 ⇒
#   本件入库后与旧基线逐键比对必须恰见四条（第五条是 head，值不许动）。
#   本批 fqn_vector_verify_coverage **不漂**（198A 不含任何被跟踪向量末段的 token，§1c 走"未漂也现算"分支，
#   复算命中 32 件与两侧同值）⇒ 它进不了归因清单；若入库侧见它漂，那是白名单外的漂，die。
#   不重定的后果就是 AGENTS 台账反复点名的假象：下批 step 腿拿旧尺量新树，红因是尺不是树（坑 636/652）；
#   而 array_index_writes_sites 这条尤其阴——站点**条数**不变、只有行号位移，旧尺会让下批的"位移恒 +N"叠成两段。
#   批 195 正是这个形状：条数 1897->1897 不变，而 transport.cj 里 12 条站点位移；且改动分处站点上/下两侧
#   （@@ -7,1 @@ 的 +1 在站点之上、其余在之下）⇒ 批 194 钉的"位移恒等于该件净增"当批就红，已换成
#   git diff 的 @@ 阶梯窗（新认坑 702，全文 tracking/ISSUES.md）。
#
# 链序（坑 649 顺序耦合）：step198（入树链，含全量三轮）→ **rebase198（本件）** → close198（收盘自证）→ art198（工件重建）。
#   本件排在 close198 之前是硬要求：close198 §8 的判据是「三 NC 腿必须新于 $O/baseline.json」，
#   重定若放到 close 之后，那条腿当批永红（与坑 649 里 art19x 换工件 ⇒ close19x §7 当批永红 同一形状）。
#
# fork 自 gate/rebase197.sh（它 fork 自 rebase195.sh（批 192 的重链，与 rebase196 的轻链相对）：本批 lines 在漂
#   ⇒ 取 lines %s->%s 的形），
#   其尺源是 gate/close194.sh 的基线段 + 本批 gate/step198.sh §1c 的五键归因（只读复用其尺，不抽公共件——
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
#   H7（批 194 新增，落点在 §3 投影段）**入库前后逐键点名**：投影件与重定前那份基线相比，变化的非豁免键集合
#      必须恰等于 step198 §1c 已归因的四条 {array_index_writes_sites, lines, module_edges, pkg_edge_list}；
#      多一条＝本件悄悄改了没归因的尺（下批红因难定位），少一条＝该键没随树更新（旧尺作废没重定，坑 636 原形）。
#      head 单列断言"值必须没动"（H2 的口径由这条落成牙，而不是靠投影代码的 if）。
#   H8（批 194 新增）array_index_writes_sites 只允许"行号位移"不允许"条数增删"：投影前后逐件计条数须等值
#      （step198 §1c 用条数恒等／(文件,表达式) 符号集合不变／@@ 阶梯窗三把尺钉位移，本件是入库侧的第四把——
#       写侧自己再撞一次，防 §1c 与投影不同刻。阶梯窗是批 195 换的新口径，旧口径"位移恒等于该件净增"是巧合，坑 702）。
#
# 纪律（本件用到的每一条都在正文里落了牙）：sha12 = sha256sum|cut -c1-12 且取完验形（坑 655）；
#   计数一律现取（坑 648①）；整行锚定 + 单值断言（坑 648②）；不覆盖已存在的归档件（坑 528）；
#   守卫先于副作用（root → 落点越界 → flock → 才 mkdir/:>LOG，坑 656/179）；判定行开局往返自校（坑 672）；
#   判定行打印前反抽 + 与现取值逐位等值（坑 662/668）；坑 435 绝不并发套跑（BUSY_PATS 等待）；
#   NC 腿必须 root 启动内部经 runuser zen（坑 529），且 run_gate.sh 的 owncheck 要求仓内无 root 属主文件（坑 484）。
set -u
export LC_ALL=C
[ "$(id -u)" = 0 ] || { echo "FATAL 本件自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
EXPECT=${REBASE198_EXPECT:-/home/zen/cjtmp}
G=${G:-/home/zen/cjtmp/gate}
O=${O:-$G/out}
case "$O" in
  "$EXPECT"/*) : ;;
  *) echo "FATAL 落点越界（坑 656）O=$O 不在前缀 $EXPECT 内；本件另有一把尺要求 $O 恰为台架 out（见 §守卫后的 BENCH_OUT 断言）⇒ 要干跑请整目录换（G 与 run_gate 的 out 同源），别只换 EXPECT"; exit 1 ;;
esac
exec 9>/tmp/rebase198.lock
flock -n 9 || { echo "FATAL 已有另一条 rebase198 持锁 ⇒ 坑 435 不许并发"; exit 1; }
mkdir -p "$O"; LOG=$O/rebase198.log; : > "$LOG"
rm -f "$O"/rebase198.*.out 2>/dev/null
say(){ printf '%s\n' "$*" | tee -a "$LOG"; }
die(){ say "REBASE198: FAIL $*"; DONE=1; exit 1; }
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
trap 'rc=$?; [ "$DONE" = 1 ] || say "REBASE198: NEEDS-LOOK（收尾未通过，红因见上方 FAIL/FATAL 行，坑 561）rc=$rc"' EXIT
T0=$(date +%s)

REPO=${REPO:-/home/zen/MiaoMeng/miaomeng}
GG=$REPO/tools/refactor-gate/gate
REC=$REPO/tools/refactor-gate/records
RGB=$G/run_gate.sh
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }
OLDB=$O/baseline.json.pre198
NEWB=$O/baseline.json
FACTS_OLD=$O/facts.198.json          # step198 §1b 现采（第一刻）
FACTS_NEW=$O/facts.rebase198.json    # 本件现采（第二刻）
WANT_KEYS=${WANT_KEYS:-50}
# H7 的对照侧：step198 §1c 已把"基线 50 键里随现树漂的五条"逐键归因，其中 head 按 H2 不并账 ⇒
#   本件入库后与旧基线相比，变化的非豁免键必须恰是这四条。清单在此**只作预期**，实测由投影段现取（坑 648①）。
#   本批两条边键（module_edges / pkg_edge_list）在漂是 key.cj 新增那一行
#   `import mihomo.common.crypto.ed25519Verify` 的后果（§1b 现取 '+import ' 行数 = 1，与 §1c 的 EPAIRS=1 撞平）；
#   fqn_vector_verify_coverage 本批**不漂**（198A 不含被跟踪向量的末段 token）⇒ 不在清单，若漂即越界。
WANT_CHANGED=${WANT_CHANGED:-array_index_writes_sites lines module_edges pkg_edge_list}

# ---- 判定行：单一模板 + 开局往返自校（坑 672，与 step198/close198/teeth198a 同构）----
JTMPL='REBASE198: OK 基线重定 lines %s->%s（%s 键、键序同 pre198、head 沿用 %s 不并账=TODO-M1 待裁决）｜两刻现采越界键 %s 个（尺=facts.198 vs facts.rebase198 非豁免键逐值）｜check g1,g2,g3 GREEN rc=%s 日志 %s 行｜NC 三腿重跑且新于基线 判定计数 %s/%s/%s（尺=各腿判定行 "K/K 全过" 之 K）｜入库 records==台架 逐字节 sha12 %s'
jbuild(){ printf "$JTMPL" "$@"; }
# 坑 669：sed 替换段只认 \1..\9 ⇒ 十组必须拆两条，重叠的两组互印
PA='s/^REBASE198: OK 基线重定 lines ([0-9]+)->([0-9]+)（([0-9]+) 键、键序同 pre198、head 沿用 ([0-9a-f]{7}) 不并账=TODO-M1 待裁决）｜两刻现采越界键 ([0-9]+) 个.*｜check g1,g2,g3 GREEN rc=([0-9]+) 日志 ([0-9]+) 行｜NC 三腿重跑且新于基线 判定计数 ([0-9]+)\/([0-9]+)\/[0-9]+（尺=各腿判定行 "K\/K 全过" 之 K）｜.*$/\1 \2 \3 \4 \5 \6 \7 \8 \9/p'
PB='s/^REBASE198: OK .*判定计数 ([0-9]+)\/([0-9]+)\/([0-9]+)（尺=各腿判定行 "K\/K 全过" 之 K）｜入库 records==台架 逐字节 sha12 ([0-9a-f]{12})$/\1 \2 \3 \4/p'
jextract(){ local L=$1
  { sed -nE "$PA" <<<"$L"; sed -nE "$PB" <<<"$L" | awk '{print $3" "$4}'; } | tr '\n' ' ' | sed 's/ *$//'
}
DJ=(128109 128353 50 ea6132c 0 0 24 10 6 6 abcdef012345)   # 仅作形状样板（位数/正则落点），值取本批预期以便与现盘对照；判定行的数一律另由现取喂
[ "$(printf '%s' "$JTMPL" | grep -o '%s' | wc -l)" = "${#DJ[@]}" ] \
  || die "模板 %s 位数实测 $(printf '%s' "$JTMPL" | grep -o '%s' | wc -l) ≠ 样板词元 ${#DJ[@]} ⇒ 判定行会漏位（坑 648②）"
for w in "${DJ[@]}"; do case "$w" in *%*) die "样板词元含百分号（[$w]）⇒ 污染 printf 格式串";; esac; done
GOT=$(jextract "$(jbuild "${DJ[@]}")")
[ "$GOT" = "${DJ[*]}" ] || die "判定行往返自校不过：抽出 [${GOT}] ≠ 样板 [${DJ[*]}] ⇒ 尺子与文案脱钩，本腿不配开跑（坑 672/648②）"
NSEGD=$(awk -F'｜' '{print NF}' <<<"$(jbuild "${DJ[@]}")")
[ "$NSEGD" = 5 ] || die "样板段数实测 $NSEGD ≠ 5（尺=awk -F 全角竖线 NF）"
say "落点 O=$O LOG=$LOG 前缀=$EXPECT 台架=$RGB 起点基线=$NEWB 归档侧=$OLDB｜判定行往返自校 ${#DJ[@]} 词元/$NSEGD 段 通过（坑 672）"

MYPG=$(ps -o pgid= -p $$ | tr -d ' ')
busy(){ local p g; for p in $(pgrep -f "$1"); do [ "$p" = "$$" ] && continue; g=$(ps -o pgid= -p "$p" 2>/dev/null | tr -d ' '); [ -z "$g" ] && continue; [ "$g" = "$MYPG" ] && continue; return 0; done; return 1; }
BUSY_PATS=( 'run_gate\.sh g0$' 'step[0-9]+[a-z]*\.sh$' 'close[0-9]+[a-z]*\.sh$' 'art[0-9]+[a-z]*\.sh$'
            'teeth[0-9]+[a-z]*\.sh$' 'order191\.sh$' 'nc[a-z]*[0-9]+\.sh$' 'load1[0-9a-z]*\.sh$' 'mb19[0-9]\.sh$' )
anybusy(){ local p; for p in "${BUSY_PATS[@]}"; do busy "$p" && return 0; done; return 1; }

say "== 0) 前置：step198 已绿 + 两侧 facts 有原件 + 现基线形制未破 =="
[ -s "$RGB" ] || die "缺台架入口 $RGB（坑 536）⇒ 复验腿与 NC 腿没有驱动器"
SL=$O/step198.log
[ -s "$SL" ] || die "缺 $SL 或零字节（坑 536）⇒ 入树腿没跑，本件重定的树还没定稿"
[ "$(grep -cE '^STEP198: OK ' "$SL")" = 1 ] || die "step198.log 判定行实测 $(grep -cE '^STEP198: OK ' "$SL") 条 ≠ 1 ⇒ 入树腿没绿（坑 499）"
[ "$(grep -cE '^STEP198 ABORT|^STEP198: NEEDS-LOOK' "$SL")" = 0 ] || die "step198.log 含 ABORT/NEEDS-LOOK 痕 ⇒ 前置未齐，本件不得替它重定尺（坑 561/499）"
[ -s "$FACTS_OLD" ] || die "缺 $FACTS_OLD（step198 §1b 应已采）⇒ 两刻对照的第一刻断了（坑 536）"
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

say "== 1) 归档重定前的基线（坑 528：不覆盖；已存在须能自证是重定前真身才沿用）=="
cmp -s "$REC/baseline.json" "$NEWB" || die "records/baseline.json 与 $NEWB 不逐字节同 ⇒ 台架侧已被别的腿刷过或本批起点断了，先归因再重定（坑 636/652）"
[ -e "$OLDB" ] && {
  # 上一轮在 §5 之后才失败，而 §3 已把新基线写进 records/ 与 $O/ ⇒ 直接拒跑会让本件再也重跑不了。
  #   这里不是放宽：只允许"归档件 == 起点提交里的基线逐字节同值"这一种复用（尺=git show + cmp -s），
  #   否则一律拒（坑 528：宁可不跑，也不拿被覆坏的对照侧重定）。轮次痕另存 *.b<轮>.*，绝不覆盖。
  GITOLD=$O/baseline.json.gitold198
  git -C "$REPO" show HEAD:tools/refactor-gate/records/baseline.json > "$GITOLD" 2>/dev/null \
    || die "取不到起点提交 HEAD 里的 records/baseline.json（尺=git show）⇒ 无独立出处可证 $OLDB 是重定前的真身，拒跑（坑 528）"
  cmp -s "$GITOLD" "$OLDB" || die "$OLDB 与起点提交 $HEAD0 里的基线不逐字节同（尺=cmp -s）⇒ 对照侧不可信，先把 $OLDB 改名留痕再归因（坑 528/652）"
  say "  归档沿用：$OLDB 与 git show HEAD 里的基线逐字节同（sha12=$(hex12 "$OLDB")，尺=cmp -s）⇒ 上一轮 §1 的产物可信，本件重跑不覆写它"
  chown zen:zen "$GITOLD" 2>/dev/null
  skip_oldb=1
}
[ "${skip_oldb:-0}" = 1 ] || {
  cp -p "$NEWB" "$OLDB"
  cmp -s "$OLDB" "$NEWB" || die "cp -p 之后归档件与现盘不符（尺=cmp -s）⇒ 拷贝被中断（坑 536）"
}
OLDS=$(hex12 "$OLDB") || die "归档件 sha12 取形失败"
say "  归档 ok：$OLDB（$WANT_KEYS 键，sha12=$OLDS，尺=sha256sum|cut -c1-12）"
# §1 开头那条 cmp 在**重跑轮**里比较的是"新入库件 vs 新台架件"（上一轮 §3 已入库），语义已变 ⇒
#   这里把三方等值关系现取印出来，避免同一句话在两批语义下当假话（坑 662）。
if cmp -s "$REC/baseline.json" "$OLDB"; then PRE=是; else PRE="否（records 已==本轮投影件 $(cmp -s "$REC/baseline.json" "$NEWB" && echo 是 || echo 否)）"; fi
# 三个 sha12 一律先落成变量再印：本轮实测 `$(OLDS)`（把变量名当命令跑）会让"归档侧"槽静默印空 ⇒
#   说明行带空值＝坑 536 的反面（读数空必须炸，不是少印一个字段）。
for pairv in "REC:$(hex12 "$REC/baseline.json")" "NEWB:$(hex12 "$NEWB")" "OLDB:$OLDS"; do
  pv=${pairv#*:}
  case "$pv" in ????????????) : ;; *) die "起点等值行的 sha12 取形失败：${pairv%%:*}=[$pv]（尺=长度恰 12，坑 655/536）";; esac
  case "$pv" in *[!0-9a-f]*) die "起点等值行的 sha12 含非 16 进制字符：${pairv%%:*}=[$pv]（坑 655）";; esac
done
say "  起点等值实测（尺=cmp -s）：records $(hex12 "$REC/baseline.json")｜台架侧 $(hex12 "$NEWB")｜归档侧 $OLDS｜records 仍是重定前那份=$PRE"

say "== 2) 第二刻现采（与本件同树，键集须是基线键序的超集）=="
run "cd $G && bash $RGB facts rebase198" > "$O/rebase198.facts.out" 2>&1 \
  || die "run_gate.sh facts rebase198 失败（rc=$?，尾痕 [$(tail -2 "$O/rebase198.facts.out" | tr '\n' ' ')]）⇒ 采集不过就没法重定（坑 536）"
[ -s "$FACTS_NEW" ] || die "采完缺 $FACTS_NEW 或零字节（尺=-s；采集器把 stdout 重定向到这里）⇒ 落盘没发生（坑 593）"
grep -q '^facts\[rebase198\] head=' "$O/rebase198.facts.out" || die "采集回显行不在盘（尺=grep -c 行首锚，实测 $(grep -c '^facts\[rebase198\] head=' "$O/rebase198.facts.out")）⇒ 采集器输出形变了（坑 653）"
say "  现采回显：$(grep -m1 '^facts\[rebase198\] head=' "$O/rebase198.facts.out")"

say "== 3) 按旧键序投影 50 键 + 剥 exempt + head 不并账 → 三道写法闸 → 入库 =="
python3 - "$OLDB" "$FACTS_NEW" "$FACTS_OLD" "$NEWB.new" "$G/judge.py" "$WANT_CHANGED" 2>&1 <<'PY' | tee -a "$LOG"
import ast, json, os, re, sys
from collections import Counter
oldp, fnewp, foldp, outp, judgep, want_changed = sys.argv[1:7]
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
# H7：入库前后逐键点名。变化集合必须恰等于 step198 §1c 归因（剥掉不并账的 head）的那四条——
#   多一条＝本件悄悄改了一把没归因的尺（下批红因难定位），少一条＝该键没随树更新（旧尺继续量新树，坑 636 原形）。
want_set = sorted(want_changed.split())
changed = sorted(k for k in new if k not in exempt and new[k] != old[k])
assert changed == want_set, \
    f"投影与重定前基线的变化键实测 {changed} ≠ 归因清单 {want_set}（尺=剥 exempt 后逐键 != 比对）⇒ 多则是没归因的尺被改，少则是树漂了尺没跟（坑 636/652）"
assert new["head"] == old["head"], \
    f"head 被并账（旧 {old['head']} -> 新 {new['head']}）⇒ 违反 H2（TODO-M1 未拍板前这条键不许随批走）"
print(f"  H7 变化键点名（尺=逐键 != 比对，exempt 已剥）：{len(changed)} 条 {changed}｜head 未动 {new['head']}")
# H8：array_index_writes_sites 只许"行号位移"，不许"条数增删"。step198 §1c 三把尺钉位移，这里是入库侧的第四把
#   （写侧自己再撞一次，防 §1c 与投影不同刻）。键形是 "文件:行号:表达式"，逐件计数由现取。
ao, an = old["array_index_writes_sites"], new["array_index_writes_sites"]
to, tn = len(ao), len(an)
co, cn = Counter(x.split(":", 1)[0] for x in ao), Counter(x.split(":", 1)[0] for x in an)
assert to == tn, f"站点总条数 {to} -> {tn}（尺=len(现取键值)）⇒ 本批主张条数不变，先归因再入库"
assert sorted(co) == sorted(cn), \
    f"出现过的文件集合变了（旧 {len(co)} 件 / 新 {len(cn)} 件，差集 {sorted(set(co) ^ set(cn))[:4]}）⇒ 键形或归属改了，H8 的逐件计数尺失效"
perdiff = sorted(f for f in co if co[f] != cn[f])
assert not perdiff, f"逐件条数不等：{[(f, co[f], cn[f]) for f in perdiff][:4]}（尺=Counter 按 file 前缀）⇒ 有件的站点被增删，不是纯位移"
shif = [x for x in set(an) - set(ao)]
byfile = Counter(x.split(":", 1)[0] for x in shif)
print(f"  H8 条数恒等 {to}=={tn}、逐件计数一致（{len(co)} 件）｜字面变化条目 {len(shif)} 条，按件 {dict(byfile)}")
assert len(shif) > 0, f"字面变化条目实测 0 ⇒ 该键没随树动（本批主张：12 条位移全在 transport.cj），要么树没变要么投影取错值（坑 636）"
# H1 的第二把尺：投影件与两个不同刻的 facts 交叉（非豁免键一律 == 第二刻；lines 之外的漂移必须点名）
drift = sorted(k for k in new if k in fo and k not in exempt | {"head"} and new[k] != fo[k])
print(f"  exempt 现取={sorted(exempt)}｜投影 {len(new)} 键｜head 沿用 {new['head']}｜lines {old['lines']} -> {new['lines']}"
      f"（第二刻 facts.lines={fn['lines']}）｜与第一刻 facts.198 不同的非豁免键 {len(drift)} 个{('：' + ','.join(drift)) if drift else ''}")
print(f"PROJ198 {len(new)} {old['lines']} {new['lines']} {len(drift)} {new['head']}")
PY
[ "${PIPESTATUS[0]}" = 0 ] || die "投影段不过（尺=上面 python 断言）⇒ 基线没写成，盘上 $NEWB 仍是旧尺（坑 636）"
PJ=$(sed -nE 's/^PROJ198 ([0-9]+) ([0-9]+) ([0-9]+) ([0-9]+) ([0-9a-f]{7})$/\1 \2 \3 \4 \5/p' "$LOG" | tail -1)
read -r K_NUM L_OLD L_NEW L_DRIFT L_HEAD <<<"$PJ"
[ -n "${K_NUM:-}" ] || die "抽不出 PROJ198 五数（尺=sed 整行锚定 + 形校验）⇒ 投影回显形变了（坑 646/653）"
for v in K_NUM L_OLD L_NEW L_DRIFT; do chknum "$v" "${!v}"; done
# H7/H8 的回显也要落进判定痕（python 断言只保证"红过就停"，不保证绿的时候数字被审过一遍，坑 662）：
#   变化键数由**声明清单实测计数**（尺 A），与投影段逐键比对的实测（尺 B）互撞；两侧不同来源（坑 668）。
CHG_N=$(sed -nE 's/^  H7 变化键点名（尺=逐键 != 比对，exempt 已剥）：([0-9]+) 条.*/\1/p' "$LOG" | tail -1)
[ -n "$CHG_N" ] || die "抽不出 H7 变化键数（尺=sed 整行锚定，实测回显 [$(grep -m1 '^  H7 ' "$LOG" | cut -c1-60)]）⇒ 投影段回显形变了（坑 646/653）"
chknum CHG_N "$CHG_N"
WANT_CHG_N=$(printf '%s\n' $WANT_CHANGED | grep -c .)
chknum WANT_CHG_N "$WANT_CHG_N"
[ "$CHG_N" = "$WANT_CHG_N" ] || die "H7 变化键数实测 $CHG_N ≠ 归因清单声明 $WANT_CHG_N 条（尺 A=WANT_CHANGED 词元实测，尺 B=逐键 != 比对）⇒ 有键没归因或清单过期（坑 636/651）"
SHF_N=$(sed -nE 's/^  H8 条数恒等 [0-9]+==[0-9]+、逐件计数一致（[0-9]+ 件）｜字面变化条目 ([0-9]+) 条.*/\1/p' "$LOG" | tail -1)
[ -n "$SHF_N" ] || die "抽不出 H8 字面变化条目数（尺=sed 整行锚定，实测回显 [$(grep -m1 '^  H8 ' "$LOG" | cut -c1-60)]）⇒ 回显形变了（坑 646）"
chknum SHF_N "$SHF_N"
[ "$SHF_N" -gt 0 ] || die "H8 字面变化条目实测 $SHF_N ⇒ 站点键没随树动，与本批「transport.cj 行号位移」主张矛盾（坑 636）"
SITE_TOT=$(sed -nE 's/^  H8 条数恒等 ([0-9]+)==.*/\1/p' "$LOG" | tail -1)
chknum SITE_TOT "$SITE_TOT"
# H8 的第二把尺（跨通道，坑 668）：位移条数与站点总条数另由 step198 §1c 的痕现取——那一侧的量是"facts 行号撞
#   @@ 阶梯窗"，本件这一侧的量是"投影前后集差"，两者不同源却必须同值。只钉本件自己算出的数，等于让写侧
#   给自己发合格证（批 194 的"位移恒等于该件净增"就是这种自证，坑 702）。
S198L=$(grep -c '^  漂键集合实测' "$O/step198.log" 2>/dev/null)
[ "${S198L:-0}" = 1 ] || die "step198 §1c 痕实测 $S198L 条 ≠ 1（尺=整行前缀锚定 grep -c）⇒ 跨通道对照侧没有落点（坑 638/648②）"
SHF198=$(sed -nE 's/^  漂键集合实测.*站点位移 ([0-9]+) 条逐条落在 git diff 阶梯窗内（歧义窗 [0-9]+ 条、净额对 .*）、条数 ([0-9]+) 不变、符号集合不变.*$/\1 \2/p' "$O/step198.log")
[ "$(printf '%s\n' "$SHF198" | grep -c .)" = 1 ] || die "从 step198 §1c 抽出的位移/条数不是单值（实测 $(printf '%s\n' "$SHF198" | grep -c .) 行，尺=整行锚定捕获组）⇒ §1c 回显形变了（坑 648②/653）"
read -r SHF198 SITE198 <<<"$SHF198"
chknum SHF198 "$SHF198"; chknum SITE198 "$SITE198"
[ "$SHF_N" = "$SHF198" ] || die "位移条数 本件投影集差 $SHF_N ≠ step198 §1c 阶梯窗现取 $SHF198（尺=两条不同源通道）⇒ 两刻取的树不是同一份，先归因再入库（坑 636/652）"
[ "$SITE_TOT" = "$SITE198" ] || die "站点总条数 本件 $SITE_TOT ≠ step198 §1c $SITE198（尺=同名键两条通道）⇒ 键形或采集口径漂了（坑 640）"
say "  H7 变化键 $CHG_N/$WANT_CHG_N 条、head 未动｜H8 站点条数恒等 $SITE_TOT、字面位移 $SHF_N 条（尺名见投影段两行回显）｜跨通道撞 step198 §1c：位移 $SHF198 条、条数 $SITE198 同值"
{ [ "$K_NUM" = "$WANT_KEYS" ] && [ "$L_DRIFT" = 0 ] && [ "$L_NEW" != "$L_OLD" ]; } \
  || die "投影自洽不符：键数 $K_NUM（须 $WANT_KEYS）/ 越界键 $L_DRIFT（须 0）/ lines $L_OLD->$L_NEW（须不等，本批 src 动了）"
tail -c 1 "$NEWB.new" | od -c | head -1 | grep -q '\\n' || die "投影件末尾无换行（尺=tail -c1 | od -c）⇒ 写法变了（坑 636）"
mv -f "$NEWB.new" "$NEWB"
# 归档"存在即跳过"：上一轮若已入库，本轮的 records/baseline.json 是**新**基线，无条件 cp -p 会把
#   "重定前的仓内侧"覆成重定后的 ⇒ 对照侧消失（坑 528）。
if [ -e "$O/baseline.json.records.pre198" ]; then
  say "  仓内侧归档沿用 $O/baseline.json.records.pre198（sha12=$(hex12 "$O/baseline.json.records.pre198")，尺=存在即跳过）"
else
  cp -p "$REC/baseline.json" "$O/baseline.json.records.pre198"
fi
cmp -s "$REC/baseline.json" "$OLDB" \
  || { cmp -s "$REC/baseline.json" "$NEWB" \
       && say "  入库点重入：records/baseline.json 已等于本轮投影件（sha12=$(hex12 "$NEWB")，尺=cmp -s 两侧）⇒ 上一轮 §3 已入库，本轮只复验不重写" \
       || die "入库前的 records/baseline.json 既≠归档侧 $OLDB、也≠本轮投影件 $NEWB（尺=两把 cmp -s）⇒ 仓内基线在批中被别的东西动过，先归因（坑 652）"; }
cp -f "$NEWB" "$REC/baseline.json"
cmp -s "$REC/baseline.json" "$NEWB" || die "入库后 records 与台架侧不逐字节同（尺=cmp -s）⇒ 拷贝被中断（坑 536）"
RECS=$(hex12 "$REC/baseline.json") || die "入库件 sha12 取形失败"
NEWS=$(hex12 "$NEWB") || die "台架基线 sha12 取形失败"
[ "$RECS" = "$NEWS" ] || die "入库件 sha12 $RECS ≠ 台架件 $NEWS ⇒ 两份尺不同源（坑 636）"
say "  入库 ok：$REC/baseline.json sha12=$RECS（重定前仓内侧另档 $O/baseline.json.records.pre198，坑 528）"

say "== 4) 立即复验 check g1,g2,g3（尺子换了，旧绿作废 ⇒ 必须现跑，坑 636）=="
CKLOG=$O/check.g1,g2,g3.log
[ ! -e "$CKLOG" ] || cp -p "$CKLOG" "$CKLOG.b$(date +%Y%m%d%H%M%S)"
run "cd $G && bash $RGB check g1,g2,g3" > "$O/rebase198.check.out" 2>&1
CRC=$?
[ "$CRC" = 0 ] || die "check g1,g2,g3 退出码 $CRC（尾痕 [$(tail -3 "$CKLOG" 2>/dev/null | tr '\n' ' ')]）⇒ 新基线下静态腿变红，本批不能带红尺出货（坑 553/636）"
grep -q '^VERDICT: GREEN' "$CKLOG" || die "复验日志 $CKLOG 里没有 VERDICT: GREEN 行（尺=grep -q 行首锚）⇒ run_gate.sh 的退出码与标记行须二者齐（坑 553 口径）"
CRLF=$(wc -l < "$CKLOG")
chknum CRLF "$CRLF"
[ "$CKLOG" -nt "$NEWB" ] || die "$CKLOG 不比新基线 $NEWB 新 ⇒ 复验跑在重定之前（尺=-nt，坑 649）"
say "  复验 ok：rc=$CRC、日志 $CRLF 行、含 VERDICT: GREEN（尺=grep -q 行首锚 + wc -l）"

say "== 5) 重跑三条 NC 腿（nc188/nc190/nc191：注入即红、还原即绿，判据对旧基线的绿不作废不算重跑）=="
# 三条腿的 FACTS 默认值是**上一批的现树采集件**（本轮实测：批 195 新增一条 import 边 ⇒ 默认件过期 ⇒
#   同批闸红，而红因是"尺指向旧件"不是"树有问题"）。本件第二刻的现采 FACTS_NEW 与现树逐字同批，
#   所以显式传下去。坑 631/640：只改壳侧默认值等于把雷推给下一批，透明传参才是本批的口径。
NC_FACTS=${NC_FACTS:-$FACTS_NEW}
[ -s "$NC_FACTS" ] || die "缺 NC 腿要用的采集件 $NC_FACTS（坑 536）"
# 正证腿：传下去的这份必须与现树同批（rc=0），否则三条腿会在同一个洞上集体假跑。
cmp -s "$G/facts_guard.py" "$GG/facts_guard.py" \
  || die "facts_guard.py 台架与仓内不逐字节同（尺=cmp -s）⇒ 两把尺不同口径，先定谁是对的（坑 542/640）"
GPOS=$O/rebase198.guard-pos.out
run "cd $GG && python3 facts_guard.py $REPO $NC_FACTS" > "$GPOS" 2>&1
GR1=$?
[ "$GR1" = 0 ] || die "NC 腿采集件 $NC_FACTS 与现树不同批（尺=facts_guard rc=$GR1）：$(tail -2 "$GPOS" | tr '\n' ' ')"
# 反证腿（证明这把尺有牙，坑 489）：腿自己的默认旧件必须**判红**。它哪天不再红，只说明默认值被刷成现批了
#   ⇒ 本控制作废，届时删掉这条而不是放宽判定（不得反向当成"传件多余"）。
DEF_LEGACY=$O/facts.191.ld.json
GN=$O/rebase198.guard-neg.out
if [ -s "$DEF_LEGACY" ]; then
  run "cd $GG && python3 facts_guard.py $REPO $DEF_LEGACY" > "$GN" 2>&1
  GR2=$?
  [ "$GR2" != 0 ] || die "默认旧件 $DEF_LEGACY 竟与现树同批（rc=0）⇒ 反证腿没落点（坑 638），须重问本批传件是否多余并删掉本控制"
  say "  同批闸两向（尺=facts_guard 现跑 rc）：传件 $(basename "$NC_FACTS") rc=$GR1（须 0）｜默认旧件 $(basename "$DEF_LEGACY") rc=$GR2（须≠0）｜旧件红因首行 $(grep -m1 'FATAL' "$GN" | cut -c1-72)"
else
  say "  同批闸两向：默认件 $DEF_LEGACY 不在盘 ⇒ 反证腿跳过并留痕（正证腿 rc=$GR1 仍须 0）"
fi
declare -A NCNT
for pair in "nc188:NC188" "nc190:NC190" "nc191:NC191"; do
  lg=${pair%%:*}; tag=${pair##*:}
  [ -f "$GG/$lg.sh" ] || die "NC 腿 $GG/$lg.sh 不在盘（尺=-f）⇒ 重跑清单与实际脱节（坑 638）"
  # 归档"存在即跳过并印 sha 留证"，绝不无条件 cp -p：首轮已在 §5 早步存好 pre198，而失败轮随后把
  #   $O/$lg.log 覆成了半截痕（runuser FATAL 72 字节）⇒ 再 cp -p 就是拿半截痕替换掉批 191 的对照侧（坑 528/673）。
  if [ -e "$O/$lg.log.pre198" ]; then
    [ -s "$O/$lg.log.pre198" ] || die "$O/$lg.log.pre198 已存在却零字节 ⇒ 对照侧坏了，先归因（坑 536）"
    say "  $lg 重定前痕沿用已有归档 $O/$lg.log.pre198（sha12=$(hex12 "$O/$lg.log.pre198")，尺=存在即跳过、不覆盖）"
  elif [ -s "$O/$lg.log" ]; then
    cp -p "$O/$lg.log" "$O/$lg.log.pre198"
    say "  $lg 重定前痕已归档 sha12=$(hex12 "$O/$lg.log.pre198")"
  else
    say "  $lg 重定前无在盘日志（$O/$lg.log 缺或零字节）⇒ 本轮起它才是新痕"
  fi
  # 属主前置方向相反（批 194 实测）：run_gate.sh 的 facts/check 必须切 zen（owncheck 拒 root 属主文件，坑 484），
  #   而 nc18x.sh **自带 runuser、要求 root 启动**——套 run() 会让它开局就 FATAL 退出（红因是属主不是判据）。
  #   所以这里 root 直跑，绝不复用 run()。传 FACTS 见 §5 开头（腿的默认件是上一批的现树采集件，坑 631）。
  ( cd "$REPO" && FACTS="$NC_FACTS" bash "$GG/$lg.sh" ) > "$O/rebase198.$lg.out" 2>&1 \
    || { say "  尾痕：$(tail -4 "$O/$lg.log" 2>/dev/null | tr '\n' ' ')"; die "$lg.sh 退出码非 0（尺=root 直跑的 rc）⇒ 新基线下这条 NC 没绿（坑 636）"; }
  [ -s "$O/$lg.log" ] || die "$lg.log 缺或零字节（坑 536）⇒ 腿没落痕，判定不成立"
  # 本轮实测的第二道洞：nc188.sh 的同批闸 `|| die` 挂在 tee 上 ⇒ 管道尾 rc=0，FATAL 落在日志第 1 行而
  #   腿照样印「NC188: OK 三哨兵×三臂 10/10 全过」（假绿）。判定串对这类腿毫无免疫力 ⇒ 只核 rc 与 OK 行不够，
  #   必须现取 FATAL 行数并断言为 0（尺=grep -cE 行首锚，坑 691/489）。
  nf=$(grep -cE '^FATAL ' "$O/$lg.log")
  [ "$nf" = 0 ] || die "$lg.log 含 FATAL 痕 $nf 行（尺=grep -cE '^FATAL '）⇒ 判定行是假话（本轮 nc188 同形：FATAL 在第 1 行、OK 在末行），首行原文 $(head -1 "$O/$lg.log" | cut -c1-72)"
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
say "  （下批起点：records/baseline.json sha12=$RECS、lines $L_OLD->$L_NEW、head 仍 $L_HEAD=TODO-M1 未拍板、随树并账的键 $CHG_N 条（归因清单 [$WANT_CHANGED]，站点条数 $SITE_TOT）；NC 腿采集件由本件传 $(basename "$NC_FACTS")，三条腿日志各自 FATAL=0 才计绿）"
chown zen:zen "$LOG" "$NEWB" "$OLDB" "$REC/baseline.json" "$FACTS_NEW" "$CKLOG" "$O"/rebase198.*.out 2>/dev/null
echo done
