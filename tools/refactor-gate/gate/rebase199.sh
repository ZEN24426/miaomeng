#!/bin/bash
# 批 196 基线重定腿（脚本号 = 批号 + 3 ⇒ 199）：把 records/baseline.json 随本批现树重定并入库，
#   随后**立即**复验 check g1,g2,g3 与重跑三条 NC 腿（坑 636：尺子换了，旧日志的绿作废）。
#
# 为什么本批必须重定：批 196（工单 #218）动了 src **一件**
#   （src/transport/ssh/transport.cj，Cursor 补边界检查：906->962 行、sha12 83fa80c7ea7b->72e38d75d0df、
#    numstat +70/-14 净 +56；numstat 的权威读数是 HEAD 版 git show 2f0ed7c 落盘后与还原件做 diff -u 现取的，
#    整行形 +70/-14 与含表头形 +71/-15 相减同为净 56，且与行数账 906->962 逐字相等——两把尺互撞，坑 668），
#   并新增行为面一张 199A（verify/src/t_cursor199.cj，328 行 / sha12 44edfbc19d5d / 执行态 21 条，
#   基数尺 grep -c 「check("c199/」 现取）。tunnel.cj 本批零动（1337 行 / 581983240380），
#   三账 lock_total 730 / tunnel.lock 25 / lockdial 0 零动。
#   ⇒ 基线 50 键里随现树漂的值键不止 lines，本批必须重定；不重定的后果是下批 step 腿拿旧尺量新树，
#   红因是尺不是树（坑 636/652）。
#
# 漂键清单**不照抄批 195**（批 195 的五条是 step198 §1c 实测出来的，对批 196 一律作废，坑 651）：
#   本件的「期望漂键集合」做成变量 WANT_CHANGED，开局由 §0b 从 $O/step199.log 的 §1c 归因行现取
#   （行形是「  漂键集合实测 k1 k2 …（…）｜…｜站点条数 A->B（参考锚 C）：新增 N 条／删除 M 条…位移 S 条…」），
#   再剥掉不并账的 head。取不到（step199.log 不在盘、归因行不是恰 1 条、或抽取为空）即 FATAL 拒跑，
#   **绝不退化成「任何漂都放行」**（TBD 拒跑闸）。
#
# H9（批 196 新增，最重要的一条）：**锚串待 step199 首跑后核对，未核对前本件必须拒跑**。
#   §0b 的两条 sed 锚（漂键集合行、站点三数行）是按 2026-12-21 20:50 版 step199.sh 第 728 行的
#   print 形写的，而该件此刻仍在改写、§1c 尚未跑过（坑 653：探针命中 0 先怀疑探针而不是被测件）。
#   正式开跑前必须人工把这两条锚与 step199 首跑日志逐字核对，再以同行前缀赋值
#   REBASE199_ACK199=1 放行（坑 656：落点与开关都要显式，不能靠默认）。
#
# 链序（坑 649 顺序耦合）：step199（入树链，含全量三轮）→ **rebase199（本件）** → close199（收盘自证）→ art199（工件重建）。
#   本件排在 close199 之前是硬要求：close19x 的判据之一是「三 NC 腿必须新于 $O/baseline.json」（-nt 尺），
#   重定若放到 close 之后，那条腿当批永红（与坑 649 里 art19x 换工件 ⇒ close19x 工件起点腿当批永红同一形状）。
#
# fork 自 gate/rebase198.sh（批 195 的重定腿，400 行；其尺源是 gate/close194.sh 基线段 + 本批 step199 §1c 归因，
#   只读复用尺、不抽公共件——抽了就把两把尺收成一把，坑 640 的反面）。相对 rebase198 的变更点（逐条带出处）：
#   H1 本件是**写侧**：归档 → 现采 → 投影 → 入库 → 复验 → 重跑 NC 全串成一条腿，判定行自己落痕（坑 656 教训：
#      手做重定没有痕可审）。沿用 rebase198 原样。
#   H2 head 键**不并账**：TODO-M1（baseline.json 的 head 键口径）待业主拍板，本件沿用批 189 的处置
#      （records/baseline.json head=ea6132c 保持不动，另在 close 侧做 merge-base 祖先校验）。⇒ 本件不是
#      「推荐口径」的实现，是「未拍板前不动这条键」的实现；判定行必须把 head 值印出来（槽 XHD），
#      免得下批以为已经随批重定了。
#   H3 exempt 键按 judge.py 的 BASELINE_EXEMPT **现取**（行号会漂，批 195 时是 :51 ⇒ 本件开局 grep -n 现取并把
#      行号与内容一起落痕，python 侧另按行首锚 ^BASELINE_EXEMPT=…$ 重抽，两处互印；坑 651/587）。
#   H4 键序一律取**重定前那份基线**的键序（$O/baseline.json.pre199），键数须恰 50（坑 636 入库形制）。
#   H5 三道写法闸：round-trip 逐字节、末尾换行、records==台架 cmp；先写 .new 再 mv，缺一即 FATAL 且不入库。
#   H6 复验腿与 NC 腿的「新」一律用 -nt 文件时刻尺，不用日志里的时间串（坑 656/660：串可被拼，-nt 不能）。
#   H7 入库前后逐键点名：投影件与重定前基线相比，变化的非豁免键集合必须恰等于 §0b 从 step199.log
#      现取的漂键集合剥掉 head 后的清单；多一条＝本件悄悄改了没归因的尺（下批红因难定位），
#      少一条＝该键没随树更新（旧尺作废没重定，坑 636 原形）。head 单列断言「值必须没动」（H2 落成牙）。
#   H8（相对批 195 的语义改动）站点键 array_index_writes_sites 本批**不再主张条数不变**：
#      Cursor 补边界检查会在下标写处增删条目，step199 §1c 的形是「条数 A->B、新增 N／删除 M／位移 S」三条
#      分开归因。本件是入库侧的第四把尺：投影前后集差必须满足 新增+位移 == 后减前集差、
#      删除+位移 == 前减后集差、条数差 == 新增-删除，且两侧条数与 §1c 现取逐字撞平（两条不同源通道，坑 668；
#      §1c 吃 facts.199×旧基线，本件吃旧基线×facts.rebase199，不同刻同树才对，任一侧不符即 die）。
#   H9 判定行换成**本仓最新形制**（坑 692/#208）：单行 JTMPL 模板 + SPECS 名:类型槽位表 + DJ 样板词元，
#      三账（%s 位数 / SPECS 项数 / DJ 词元数）必须同数，开局往返自校 + 打印前整行反抽 + 逐槽验形 +
#      独立主张互咬（step198 尾段同构）。rebase198 是旧形（只有 JTMPL+DJ、无 SPECS），jlint 对它报
#      「JLINT RED … SPECS=缺 DJ=11」——这正是挂账 #208 的点，本件必须让 jlint 报 OK。
#
# 纪律（本件用到的每一条都在正文里落了牙）：sha12 = sha256sum|cut -c1-12 且取完验形（坑 655）；
#   计数一律现取、判定行写死即错（坑 648①，含「全量 15777/轮」这类推演值——那必须现取 full*.log，本件不印）；
#   整行锚定 + 单值断言（坑 648②）；不覆盖已存在的归档件，旧痕一律 cp -p 加后缀（坑 528）；
#   守卫先于副作用（root → 落点越界 → flock → 才 mkdir/:>LOG，坑 656/179）；判定行开局往返自校（坑 672）；
#   判定行打印前反抽 + 回到更早冻结出处（入库件现读 + step199.log 现抽）互撞（坑 662/668/713）；
#   跨批引用只引串（坑 651）；export LC_ALL=C；坑 435 绝不并发套跑（BUSY_PATS 等待，本批此刻 teeth199a
#   正在跑，本件正式跑必须等它退净）；NC 腿必须 root 启动内部自经 runuser zen（坑 529），
#   而 run_gate.sh 的 facts/check 切 zen（owncheck 拒 root 属主文件，坑 484）。
set -u
export LC_ALL=C
[ "$(id -u)" = 0 ] || { echo "FATAL 本件自带 runuser 与 root 直跑的 NC 腿，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
EXPECT=${REBASE199_EXPECT:-/home/zen/cjtmp}
G=${G:-/home/zen/cjtmp/gate}
O=${O:-$G/out}
case "$O" in
  "$EXPECT"/*) : ;;
  *) echo "FATAL 落点越界（坑 656）O=$O 不在前缀 $EXPECT 内；本件另有一把尺要求 $O 恰为台架 out（见 §守卫后的 BENCH_OUT 断言）⇒ 要干跑请整目录换（G 与 run_gate 的 out 同源），别只换 EXPECT"; exit 1 ;;
esac
exec 9>/tmp/rebase199.lock
flock -n 9 || { echo "FATAL 已有另一条 rebase199 持锁 ⇒ 坑 435 不许并发"; exit 1; }
mkdir -p "$O"; LOG=$O/rebase199.log; : > "$LOG"
rm -f "$O"/rebase199.*.out 2>/dev/null
say(){ printf '%s\n' "$*" | tee -a "$LOG"; }
die(){ say "REBASE199: FAIL $*"; DONE=1; exit 1; }
chknum(){ local nm=$1 v=$2
  [ -n "$v" ] || die "抽取值 $nm 为空 ⇒ 上游实印形变了（坑 646）"
  [ "$(printf '%s\n' "$v" | grep -c .)" = 1 ] || die "抽取值 $nm=[$v] 多行 ⇒ 没整行锚定（坑 648②）"
  case "$v" in (*[!0-9]*) die "抽取值 $nm=[$v] 含非数字 ⇒ 抽取错位（坑 648②）";; esac
}
hex12(){ local v; v=$(sha256sum "$1" 2>/dev/null | cut -c1-12) || return 1
  case "$v" in ????????????) : ;; *) echo "sha12 取到长度 ${#v}（须 12）件=$1（尺=sha256sum|cut -c1-12）" >&2; return 2 ;; esac
  printf '%s' "$v"; }
BENCH_OUT=/home/zen/cjtmp/gate/out
[ "$O" = "$BENCH_OUT" ] || die "本件的 §4 复验与 §5 NC 腿依赖 run_gate.sh 硬编码的 out 目录（run_gate.sh:25 G=/home/zen/cjtmp/gate）⇒ 沙箱另指 $O 会让 -nt 尺比错文件（坑 656）；本件只能在台架 out 上正式跑"
DONE=0
trap 'rc=$?; [ "$DONE" = 1 ] || say "REBASE199: NEEDS-LOOK（收尾未通过，红因见上方 FAIL/FATAL 行，坑 561）rc=$rc"' EXIT
T0=$(date +%s)

REPO=${REPO:-/home/zen/MiaoMeng/miaomeng}
GG=$REPO/tools/refactor-gate/gate
REC=$REPO/tools/refactor-gate/records
RGB=$G/run_gate.sh
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }
OLDB=$O/baseline.json.pre199
NEWB=$O/baseline.json
FACTS_OLD=$O/facts.199.json          # step199 §1b 现采（第一刻）
FACTS_NEW=$O/facts.rebase199.json    # 本件现采（第二刻）
WANT_KEYS=${WANT_KEYS:-50}

# ---- 判定行：单一模板 + 槽位表 + 样板词元，三账同数（坑 692/#208；开局往返自校 坑 672）----
JTMPL='REBASE199: OK 基线重定 lines %s->%s（%s 键、键序同 pre199、head 沿用 %s 不并账=TODO-M1 待裁决）｜漂键清单现取 step199 §1c：%s 条（%s）剔 head 后并账 %s 条｜站点三数撞 §1c：新增 %s／删除 %s／位移 %s、条数 %s->%s、两向集差 %s/%s｜check g1,g2,g3 GREEN rc=%s 日志 %s 行｜NC 三腿重跑且新于基线 判定计数 %s/%s/%s（尺=各腿判定行 "K/K 全过" 之 K）｜入库 records==台架 逐字节 sha12 %s'
jbuild(){ printf "$JTMPL" "$@"; }
# 反抽尺六条，每条捕获组 ≤9（坑 669：sed 替换段只认 \1..\9，第 10 组起被当字面量）。
PA='s/^REBASE199: OK 基线重定 lines ([0-9]+)->([0-9]+)（([0-9]+) 键、键序同 pre199、head 沿用 ([0-9a-f]{7}) 不并账=TODO-M1 待裁决）｜.*$/\1 \2 \3 \4/p'
PB='s/^.*｜漂键清单现取 step199 §1c：([0-9]+) 条（([A-Za-z0-9_,]+)）剔 head 后并账 ([0-9]+) 条｜.*$/\1 \2 \3/p'
PC='s/^.*｜站点三数撞 §1c：新增 ([0-9]+)／删除 ([0-9]+)／位移 ([0-9]+)、条数 ([0-9]+)->([0-9]+)、两向集差 ([0-9]+)\/([0-9]+)｜.*$/\1 \2 \3 \4 \5 \6 \7/p'
PD='s/^.*｜check g1,g2,g3 GREEN rc=([0-9]+) 日志 ([0-9]+) 行｜.*$/\1 \2/p'
PE='s/^.*｜NC 三腿重跑且新于基线 判定计数 ([0-9]+)\/([0-9]+)\/([0-9]+)（尺=各腿判定行 "K\/K 全过" 之 K）｜.*$/\1 \2 \3/p'
PF='s/^.*｜入库 records==台架 逐字节 sha12 ([0-9a-f]{12})$/\1/p'
jextract(){ local L=$1
  { sed -nE "$PA" <<<"$L"; sed -nE "$PB" <<<"$L"; sed -nE "$PC" <<<"$L"
    sed -nE "$PD" <<<"$L"; sed -nE "$PE" <<<"$L"; sed -nE "$PF" <<<"$L"; } | tr '\n' ' ' | sed 's/ *$//'
}
# 槽位表：**一张表同时给变量名与类型**，顺序就是 $JTMPL 的 %s 顺序（坑 692）。
# 类型码：d=纯数字 h=sha256 前 12 c=提交界 7 位 k=逗号键名 g=斜杠分组 s=非空串 p=路径
SPECS=(
  XLO:d XLN:d XKN:d XHD:c
  XKD:d XKCSV:k XKM:d
  XNA:d XNR:d XNS:d XSO:d XSN:d XSA:d XSD:d
  XCRC:d XCRLF:d
  XN8:d XN0:d XN1:d
  XRCS:h
)
VNAMES=(); VTYPES=()
for _sp in "${SPECS[@]}"; do VNAMES+=("${_sp%%:*}"); VTYPES+=("${_sp##*:}"); done
NSPC=${#SPECS[@]}
tcheck(){   # tcheck <词元数组名> <出处说明>：逐槽验形，错位会当场在这里红而不是留给下游
  local -n _arr=$1; local why=$2 i=0 v ty bad
  [ "${#_arr[@]}" = "$NSPC" ] || { say "FATAL $why 词元实测 ${#_arr[@]} ≠ 槽位表 $NSPC（坑 692）"; return 1; }
  for ty in "${VTYPES[@]}"; do
    v=${_arr[$i]}; bad=0
    case $ty in
      d) [[ $v =~ ^[0-9]+$ ]] || bad=1;;
      h) [[ $v =~ ^[0-9a-f]{12}$ ]] || bad=1;;
      c) [[ $v =~ ^[0-9a-f]{7}$ ]] || bad=1;;
      p) [[ $v =~ ^[A-Za-z0-9_./-]+$ ]] || bad=1;;
      k) [[ $v =~ ^[A-Za-z0-9_]+(,[A-Za-z0-9_]+)*$ ]] || bad=1;;
      g) [[ $v =~ ^[0-9]+(/[0-9]+)+$ ]] || bad=1;;
      s) [ -n "$v" ] || bad=1;;
      *) say "FATAL 未知类型码 [$ty]（槽 $((i + 1))）⇒ 槽位表本身写坏（坑 646）"; return 1;;
    esac
    [ "$bad" = 0 ] || { say "FATAL $why 第 $((i + 1)) 槽 [${v:0:24}] 不合类型 $ty（尺=tcheck 逐槽正则，坑 646/692）"; return 1; }
    i=$((i + 1))
  done
  return 0
}
# 样板入参仅作**形状**样板（位数/正则落点/段数），值刻意取自洽假数：本批真实漂键集合由 §0b 现取，
#   拿批 195 的实测值当样板会把「与现盘对照」写成假话（坑 651：固化串的出处只在写它那一批有效）。
#   自洽约束（与尾段独立主张同形）：SA-NA == SD-NR == NS、SN-SO == NA-NR。
DJ=(128353 128409 50 ea6132c 5 array_index_writes_sites,head,lines,module_edges,pkg_edge_list 4 2 0 12 1897 1899 14 12 0 24 10 6 6 abcdef012345)
NDJ=${#DJ[@]}
[ "$NDJ" = "$NSPC" ] || die "槽位表实测 $NSPC 项 ≠ 样板词元 $NDJ（尺=数组长度）⇒ 名表与样板脱钩（坑 692）"
[ "$(printf '%s' "$JTMPL" | grep -o '%s' | wc -l)" = "$NDJ" ] \
  || die "模板 %s 位数实测 $(printf '%s' "$JTMPL" | grep -o '%s' | wc -l) ≠ 样板词元 $NDJ ⇒ 判定行会漏位（坑 648②）"
for w in "${DJ[@]}"; do case "$w" in *'%'*) die "样板词元含百分号（[$w]）⇒ 污染 printf 格式串（坑 669 同族）";; esac; done
DLINE=$(jbuild "${DJ[@]}")
DGOT=$(jextract "$DLINE")
[ "$DGOT" = "${DJ[*]}" ] || die "判定行往返自校不过：抽出 [$DGOT] ≠ 样板 [${DJ[*]}] ⇒ 尺子与文案脱钩，本腿不配开跑（坑 672/648②）"
NSEGD=$(awk -F'｜' '{print NF}' <<<"$DLINE")
[ "$NSEGD" = 6 ] || die "样板段数实测 $NSEGD ≠ 6（尺=awk -F 全角竖线 NF）⇒ 段数锚与判定行结构脱钩（坑 648②）"
read -r -a DSAMP <<<"$DGOT"
tcheck DSAMP "样板行反抽" || die "槽位表在样板上不成立 ⇒ 表与抽取尺有一侧坏了，本腿不配开跑（坑 672/692）"
say "落点 O=$O LOG=$LOG 前缀=$EXPECT 台架=$RGB 起点基线=$NEWB 归档侧=$OLDB｜判定行往返自校 ${#DJ[@]} 词元 / $NSPC 槽 / $NSEGD 段 通过（坑 672/692）"

MYPG=$(ps -o pgid= -p $$ | tr -d ' ')
busy(){ local p g; for p in $(pgrep -f "$1"); do [ "$p" = "$$" ] && continue; g=$(ps -o pgid= -p "$p" 2>/dev/null | tr -d ' '); [ -z "$g" ] && continue; [ "$g" = "$MYPG" ] && continue; return 0; done; return 1; }
BUSY_PATS=( 'run_gate\.sh g0$' 'step[0-9]+[a-z]*\.sh$' 'close[0-9]+[a-z]*\.sh$' 'art[0-9]+[a-z]*\.sh$'
            'teeth[0-9]+[a-z]*\.sh$' 'order191\.sh$' 'nc[a-z]*[0-9]+\.sh$' 'load1[0-9a-z]*\.sh$' 'mb19[0-9]\.sh$'
            'sweep[0-9]+[a-z]*\.sh$' 'vshape[0-9]+\.py$' )
anybusy(){ local p; for p in "${BUSY_PATS[@]}"; do busy "$p" && return 0; done; return 1; }

say "== 0) 前置：H9 锚核对闸 + step199 已绿 + 两侧 facts 有原件 + 现基线形制未破 =="
ACK=${REBASE199_ACK199:-0}
[ "$ACK" = 1 ] || die "H9 拒跑闸（TBD）：§0b 两条锚串取自尚未首跑的 step199.sh（20:50 版 :728 print 形），未人工核对前本件必须拒跑（坑 651/653）⇒ 核对后置 REBASE199_ACK199=1 同行前赋值再跑"
[ -s "$RGB" ] || die "缺台架入口 $RGB（坑 536）⇒ 复验腿与 NC 腿没有驱动器"
SL=$O/step199.log
[ -s "$SL" ] || die "缺 $SL 或零字节（坑 536）⇒ 入树腿没跑，本件重定的树还没定稿"
[ "$(grep -cE '^STEP199: OK ' "$SL")" = 1 ] || die "step199.log 判定行实测 $(grep -cE '^STEP199: OK ' "$SL") 条 ≠ 1 ⇒ 入树腿没绿（坑 499）"
[ "$(grep -cE '^STEP199 ABORT|^STEP199: NEEDS-LOOK' "$SL")" = 0 ] || die "step199.log 含 ABORT/NEEDS-LOOK 痕 ⇒ 前置未齐，本件不得替它重定尺（坑 561/499）"
[ -s "$FACTS_OLD" ] || die "缺 $FACTS_OLD（step199 §1b 应已采）⇒ 两刻对照的第一刻断了（坑 536）"
[ -s "$REC/baseline.json" ] || die "缺 $REC/baseline.json（坑 536）⇒ 键序与 head 沿用值没有出处"
K0=$(python3 -c "import json;d=json.load(open('$REC/baseline.json'));print(len(d))" 2>/dev/null)
[ "${K0:-NONE}" = "$WANT_KEYS" ] || die "records/baseline.json 键数实测 ${K0:-取不到} ≠ $WANT_KEYS（尺=python 键计数）⇒ 入库形制已破，先修形制再重定（坑 636）"
EXLN=$(grep -n 'BASELINE_EXEMPT' "$G/judge.py" | head -1)
[ -n "$EXLN" ] || die "judge.py 里 grep 不到 BASELINE_EXEMPT（尺=grep -n 现取，坑 651）⇒ exempt 口径没了出处，投影必须拒跑"
say "  exempt 现取锚：judge.py:${EXLN%%:*}（原文 [$(cut -c1-80 <<<"${EXLN#*:}") | head -1 | tr -d '\n']）；键名集合由 §3 python 侧按行首锚重抽（H3，两处互印）"
nw=0
while anybusy; do
  sleep 15; nw=$((nw + 1)); [ $((nw % 4)) -eq 0 ] && say "  仍在等 $((nw * 15))s：$(pgrep -af 'step1[0-9]+.*\.sh$|close1[0-9]+.*\.sh$|teeth1[0-9]+.*\.sh$|sweep1[0-9]+.*\.sh$|order191\.sh$' | grep -v "$MYPG" | head -2 | tr '\n' ' ')"
done
say "  前序已退出 $(date +%T)（等了 $((nw * 15))s，尺名=pgrep -f × BUSY_PATS 实测）"
HEAD0=$(git -C "$REPO" rev-parse --short=7 HEAD)
say "  当前 HEAD=$HEAD0；仓内 root 属主文件预检交给 run_gate.sh 的 owncheck（坑 484），本件不重复实现"

say "== 0b) 漂键清单与站点三数由 step199 §1c 现取（TBD 闸：取不到即 FATAL，绝不放行任何未归因漂移）=="
NL199=$(grep -c '^  漂键集合实测' "$SL")
[ "$NL199" = 1 ] || die "step199.log 的 §1c 归因行实测 $NL199 条 ≠ 1（尺=grep -c 两空格前缀行首锚）⇒ 锚串与 step199 实印形不符或该腿没跑归因段，按 H9 回查（坑 653/648②）"
DKEYS=$(sed -nE 's/^  漂键集合实测 ([A-Za-z0-9_ ]+)（.*$/\1/p' "$SL")
[ -n "$DKEYS" ] || die "TBD 拒跑闸：§1c 行在盘但漂键清单抽出为空 ⇒ 归因清单没取到，本件不得退化成「任何漂都放行」（先核对锚串再跑，坑 653）"
PSITE='s/^  漂键集合实测 [A-Za-z0-9_ ]+（.*｜站点条数 ([0-9]+)->([0-9]+)（参考锚 [0-9]+）：新增 ([0-9]+) 条／删除 ([0-9]+) 条[^｜]*位移 ([0-9]+) 条逐条落在阶梯窗内.*$/\1 \2 \3 \4 \5/p'
SITE199=$(sed -nE "$PSITE" "$SL")
[ "$(printf '%s\n' "$SITE199" | grep -c .)" = 1 ] || die "从 §1c 抽出的站点五数不是单行（实测 $(printf '%s\n' "$SITE199" | grep -c .) 行，尺=整行锚定捕获组）⇒ §1c 回显形变了（坑 648②/653）"
read -r SITEO SITEN NADD NREM SHIFTN <<<"$SITE199"
for v in SITEO SITEN NADD NREM SHIFTN; do chknum "$v" "${!v}"; done
case " $DKEYS " in *" lines "*) : ;; *) die "§1c 漂键集合 [$DKEYS] 里没有 lines ⇒ 本批动 src 一件（+70/-14 净 +56），lines 必漂；没漂说明 §1c 或对照侧坏了（坑 637）";; esac
DRIFT_N=$(printf '%s\n' $DKEYS | grep -c .)
chknum DRIFT_N "$DRIFT_N"
KEYCSV=$(printf '%s\n' $DKEYS | paste -sd, -)
WANT_CHANGED=$(for k in $DKEYS; do [ "$k" = head ] || printf '%s\n' "$k"; done | sort | tr '\n' ' ')
WANT_CHANGED=${WANT_CHANGED% }
WANT_CHG_N=$(printf '%s\n' $WANT_CHANGED | grep -c .)
{ [ "$WANT_CHG_N" = "$DRIFT_N" ] || [ "$WANT_CHG_N" = "$((DRIFT_N - 1))" ]; } \
  || die "并账条数实测 $WANT_CHG_N 与漂键条数 $DRIFT_N 既不等也不差一（尺=两条实测计数）⇒ head 剥除逻辑与集合脱钩（坑 648①）"
if [ "$WANT_CHG_N" = "$((DRIFT_N - 1))" ]; then HAS_HEAD=1; else HAS_HEAD=0; fi
say "  §1c 现取：漂键 $DRIFT_N 条 [$KEYCSV]｜剔 head 后并账 $WANT_CHG_N 条 [$WANT_CHANGED]｜head 在集合内=$HAS_HEAD"
say "  §1c 现取：站点条数 $SITEO->$SITEN、新增 $NADD／删除 $NREM／位移 $SHIFTN（尺=整行锚定五捕获组；§3 投影侧集差必须与此撞平，H8）"

say "== 1) 归档重定前的基线（坑 528：不覆盖；已存在须能自证是重定前真身才沿用）=="
cmp -s "$REC/baseline.json" "$NEWB" || die "records/baseline.json 与 $NEWB 不逐字节同 ⇒ 台架侧已被别的腿刷过或本批起点断了，先归因再重定（坑 636/652）"
skip_oldb=0
[ -e "$OLDB" ] && {
  # 上一轮在 §5 之后才失败，而 §3 已把新基线写进 records/ 与 $O/ ⇒ 直接拒跑会让本件再也重跑不了。
  #   这里不是放宽：只允许「归档件 == 起点提交里的基线逐字节同值」这一种复用（尺=git show + cmp -s），
  #   否则一律拒（坑 528：宁可不跑，也不拿被覆坏的对照侧重定）。轮次痕另存 *.b<轮>.*，绝不覆盖。
  GITOLD=$O/baseline.json.gitold199
  git -C "$REPO" show HEAD:tools/refactor-gate/records/baseline.json > "$GITOLD" 2>/dev/null \
    || die "取不到起点提交 HEAD 里的 records/baseline.json（尺=git show）⇒ 无独立出处可证 $OLDB 是重定前的真身，拒跑（坑 528）"
  cmp -s "$GITOLD" "$OLDB" || die "$OLDB 与起点提交 $HEAD0 里的基线不逐字节同（尺=cmp -s）⇒ 对照侧不可信，先把 $OLDB 改名留痕再归因（坑 528/652）"
  say "  归档沿用：$OLDB 与 git show HEAD 里的基线逐字节同（sha12=$(hex12 "$OLDB")，尺=cmp -s）⇒ 上一轮 §1 的产物可信，本件重跑不覆写它"
  chown zen:zen "$GITOLD" 2>/dev/null
  skip_oldb=1
}
[ "$skip_oldb" = 1 ] || {
  cp -p "$NEWB" "$OLDB"
  cmp -s "$OLDB" "$NEWB" || die "cp -p 之后归档件与现盘不符（尺=cmp -s）⇒ 拷贝被中断（坑 536）"
}
OLDS=$(hex12 "$OLDB") || die "归档件 sha12 取形失败"
say "  归档 ok：$OLDB（$WANT_KEYS 键，sha12=$OLDS，尺=sha256sum|cut -c1-12）"
# §1 开头那条 cmp 在**重跑轮**里比较的是「新入库件 vs 新台架件」（上一轮 §3 已入库），语义已变 ⇒
#   这里把三方等值关系现取印出来，避免同一句话在两批语义下当假话（坑 662）。
if cmp -s "$REC/baseline.json" "$OLDB"; then PRE=是; else PRE="否（records 已==本轮投影件 $(cmp -s "$REC/baseline.json" "$NEWB" && echo 是 || echo 否)）"; fi
for pairv in "REC:$(hex12 "$REC/baseline.json")" "NEWB:$(hex12 "$NEWB")" "OLDB:$OLDS"; do
  pv=${pairv#*:}
  case "$pv" in ????????????) : ;; *) die "起点等值行的 sha12 取形失败：${pairv%%:*}=[$pv]（尺=长度恰 12，坑 655/536）";; esac
  case "$pv" in *[!0-9a-f]*) die "起点等值行的 sha12 含非 16 进制字符：${pairv%%:*}=[$pv]（坑 655）";; esac
done
say "  起点等值实测（尺=cmp -s）：records $(hex12 "$REC/baseline.json")｜台架侧 $(hex12 "$NEWB")｜归档侧 $OLDS｜records 仍是重定前那份=$PRE"

say "== 2) 第二刻现采（与本件同树，键集须是基线键序的超集）=="
run "cd $G && bash $RGB facts rebase199" > "$O/rebase199.facts.out" 2>&1 \
  || die "run_gate.sh facts rebase199 失败（尾痕 [$(tail -2 "$O/rebase199.facts.out" | tr '\n' ' ')]）⇒ 采集不过就没法重定（坑 536）"
[ -s "$FACTS_NEW" ] || die "采完缺 $FACTS_NEW 或零字节（尺=-s；采集器把 stdout 重定向到这里）⇒ 落盘没发生（坑 593）"
grep -q '^facts\[rebase199\] head=' "$O/rebase199.facts.out" || die "采集回显行不在盘（尺=grep -c 行首锚，实测 $(grep -c '^facts\[rebase199\] head=' "$O/rebase199.facts.out")）⇒ 采集器输出形变了（坑 653）"
say "  现采回显：$(grep -m1 '^facts\[rebase199\] head=' "$O/rebase199.facts.out")"

say "== 3) 按旧键序投影 50 键 + 剥 exempt + head 不并账 + H8 两向集差撞 §1c → 三道写法闸 → 入库 =="
python3 - "$OLDB" "$FACTS_NEW" "$FACTS_OLD" "$NEWB.new" "$G/judge.py" "$WANT_CHANGED" \
          "$SITEO" "$SITEN" "$NADD" "$NREM" "$SHIFTN" 2>&1 <<'PY' | tee -a "$LOG"
import ast, json, os, re, sys
from collections import Counter
oldp, fnewp, foldp, outp, judgep, want_changed = sys.argv[1:7]
exp_site_old, exp_site_new, exp_add, exp_rem, exp_shift = (int(x) for x in sys.argv[7:12])
for pp, lbl in ((oldp, "重定前基线"), (fnewp, "第二刻 facts"), (foldp, "第一刻 facts"), (judgep, "judge.py")):
    assert os.path.isfile(pp) and os.path.getsize(pp) > 0, "%s %s 不在盘或零字节（尺=os.path.getsize）⇒ 投影没有输入，拒绝凭空写基线（坑 536）" % (lbl, pp)
old = json.load(open(oldp, encoding="utf-8"))
fn = json.load(open(fnewp, encoding="utf-8"))
fo = json.load(open(foldp, encoding="utf-8"))
# H3：exempt 键名从 judge.py 现取，不写死（坑 651）；bash 侧 §0 已 grep -n 现取行号并落痕，两侧互印。
src = open(judgep, encoding="utf-8").read()
m = re.search(r"^BASELINE_EXEMPT\s*=\s*(.+)$", src, re.M)
assert m, "judge.py 里抽不到 BASELINE_EXEMPT 整行（尺=行首锚 ^…=$ + re.M）⇒ exempt 口径没了出处，禁止凭记忆投影（坑 587/638）"
val = ast.literal_eval(m.group(1))          # judge.py 现形是 {leg: {键…}} 的嵌套 dict
assert isinstance(val, dict) and val, "BASELINE_EXEMPT 解析成非空 dict 之外（实测 %s）⇒ 结构变了，先读 judge.py 再投影" % type(val).__name__
exempt = set()
for leg, ks in val.items():
    assert leg in ("g1", "g2", "g3"), "exempt 出现了未知 leg 键 [%s] ⇒ judge.py 的腿名账变了（坑 653）" % leg
    exempt |= set(ks)
assert {"lex_stripped_files", "lex_removed_ranges"} <= exempt, "exempt 现取集合缺那两个已知键（实测 %s）⇒ 尺没落点，投影会把 facts 自证键并进基线（坑 638/636）" % sorted(exempt)
missing = [k for k in old if k not in fn and k not in exempt]
assert not missing, "新采集里没有这些基线键（键集缩了，不是重定而是断账）：%s" % missing
new = {k: (old[k] if k == "head" else fn[k]) for k in old if k in fn or k == "head"}   # H2：head 不并账
assert list(new) == list(old), "投影后键序与重定前不同 ⇒ 违反 H4（坑 636）"
assert len(new) == 50, "投影后键数 %d ≠ 50（键数=%d，其中 facts 缺 %d）⇒ 形制破了（坑 636）" % (len(new), len(old), len(missing))
raw = json.dumps(new, indent=2, ensure_ascii=True) + "\n"
assert raw == json.dumps(json.loads(raw), indent=2, ensure_ascii=True) + "\n", "写法不是 indent=2+ensure_ascii=True+末尾换行（坑 636）"
open(outp, "w", encoding="utf-8").write(raw)
# H7：入库前后逐键点名。变化集合必须恰等于 §0b 从 step199.log 现取并剥 head 后的归因清单——
#   多一条＝本件悄悄改了一把没归因的尺（下批红因难定位），少一条＝该键没随树更新（旧尺继续量新树，坑 636 原形）。
want_set = sorted(want_changed.split())
assert want_set, "§0b 传下来的并账清单为空 ⇒ TBD 闸应在更早处就炸，这里是第二道（不许拿空清单放行）"
changed = sorted(k for k in new if k not in exempt and new[k] != old[k])
assert changed == want_set, "投影与重定前基线的变化键实测 %s ≠ 归因清单 %s（尺=剥 exempt 后逐键 != 比对）⇒ 多则是没归因的尺被改，少则是树漂了尺没跟（坑 636/652）" % (changed, want_set)
assert new["head"] == old["head"], "head 被并账（旧 %s -> 新 %s）⇒ 违反 H2（TODO-M1 未拍板前这条键不许随批走）" % (old["head"], new["head"])
print("  H7 变化键点名（尺=逐键 != 比对，exempt 已剥）：%d 条 %s｜head 未动 %s" % (len(changed), changed, new["head"]))
# H8（批 196 新语义）：站点键允许条数增删，但两向集差必须与 §1c 的「新增/删除/位移」三数在两条不同源通道上撞平。
#   §1c 吃 facts.199×旧基线（第一刻），本处吃 旧基线×facts.rebase199（第二刻）；对上了才证「两刻同树」。
ao, an = old["array_index_writes_sites"], new["array_index_writes_sites"]
to, tn = len(ao), len(an)
co, cn = Counter(x.split(":", 1)[0] for x in ao), Counter(x.split(":", 1)[0] for x in an)
assert sorted(co) == sorted(cn), "出现过的文件集合变了（旧 %d 件 / 新 %d 件，差集 %s）⇒ 键形或归属改了，H8 的集差尺失效" % (len(co), len(cn), sorted(set(co) ^ set(cn))[:4])
add = len(set(an) - set(ao))
rem = len(set(ao) - set(an))
assert to == exp_site_old, "重定前基线站点条数 %d ≠ §1c 现取旧侧 %d（尺=归档件 len vs §1c 行捕获组）⇒ §1c 与本件对照的不是同一份基线（坑 652）" % (to, exp_site_old)
assert tn == exp_site_new, "投影后站点条数 %d ≠ §1c 现取新侧 %d（尺=第二刻 facts len vs 第一刻 facts 现算）⇒ 两刻之间树被动过（坑 636/652）" % (tn, exp_site_new)
assert tn - to == exp_add - exp_rem, "条数差 %d->%d=%d ≠ §1c 新增-删除 %d-%d=%d（尺=两条通道）⇒ 归因账不闭合（坑 648①）" % (to, tn, tn - to, exp_add, exp_rem, exp_add - exp_rem)
assert add == exp_add + exp_shift, "后减前集差 %d ≠ §1c 新增+位移 %d+%d（尺=集差 vs 阶梯窗归因两条通道）⇒ 位移/新增有一侧虚报（坑 668/683）" % (add, exp_add, exp_shift)
assert rem == exp_rem + exp_shift, "前减后集差 %d ≠ §1c 删除+位移 %d+%d（同上）⇒ 位移/删除有一侧虚报（坑 668/683）" % (rem, exp_rem, exp_shift)
byfile = Counter(x.split(":", 1)[0] for x in (set(an) - set(ao)))
print("  H8 站点账两向集差 %d 条／%d 条｜条数 %d->%d｜§1c 三数 %d/%d/%d 与条数 %d->%d 撞平｜新增+位移按件 %s" % (
    add, rem, to, tn, exp_add, exp_rem, exp_shift, exp_site_old, exp_site_new, dict(byfile)))
# H1 的第二把尺：投影件与第一刻 facts.199 交叉（非豁免且非 head 键一律 == 第一刻；不等即两刻树漂，点名）。
drift = sorted(k for k in new if k in fo and k not in exempt | {"head"} and new[k] != fo[k])
print("  exempt 现取=%s｜投影 %d 键｜head 沿用 %s｜lines %s -> %s（第二刻 facts.lines=%s）｜与第一刻 facts.199 不同的非豁免键 %d 个%s" % (
    sorted(exempt), len(new), new["head"], old["lines"], new["lines"], fn["lines"], len(drift),
    ("：" + ",".join(drift)) if drift else ""))
print("PROJ199 %d %s %s %d %s" % (len(new), old["lines"], new["lines"], len(drift), new["head"]))
PY
[ "${PIPESTATUS[0]}" = 0 ] || die "投影段不过（尺=上面 python 断言）⇒ 基线没写成，盘上 $NEWB 仍是旧尺（坑 636）"
PJ=$(sed -nE 's/^PROJ199 ([0-9]+) ([0-9]+) ([0-9]+) ([0-9]+) ([0-9a-f]{7})$/\1 \2 \3 \4 \5/p' "$LOG" | tail -1)
read -r K_NUM L_OLD L_NEW L_DRIFT L_HEAD <<<"$PJ"
[ -n "${K_NUM:-}" ] || die "抽不出 PROJ199 五数（尺=sed 整行锚定 + 形校验）⇒ 投影回显形变了（坑 646/653）"
for v in K_NUM L_OLD L_NEW L_DRIFT; do chknum "$v" "${!v}"; done
# H7/H8 的回显要落进判定痕（python 断言只保证红过就停，不保证绿时数字被审过，坑 662）：
#   变化键数由 §0b 现取清单**实测计数**（尺 A）与投影段逐键比对实测（尺 B）互撞；两侧不同来源（坑 668）。
CHG_N=$(sed -nE 's/^  H7 变化键点名（尺=逐键 != 比对，exempt 已剥）：([0-9]+) 条.*/\1/p' "$LOG" | tail -1)
[ -n "$CHG_N" ] || die "抽不出 H7 变化键数（尺=sed 整行锚定，实测回显 [$(grep -m1 '^  H7 ' "$LOG" | cut -c1-60)]）⇒ 投影段回显形变了（坑 646/653）"
chknum CHG_N "$CHG_N"
[ "$CHG_N" = "$WANT_CHG_N" ] || die "H7 变化键数实测 $CHG_N ≠ §0b 现取并账清单 $WANT_CHG_N 条（尺 A=清单词元实测，尺 B=逐键 != 比对）⇒ 有键没归因或 §1c 与投影不同刻（坑 636/651）"
{ read -r SA SD TO TN2; } <<<"$(sed -nE 's/^  H8 站点账两向集差 ([0-9]+) 条／([0-9]+) 条｜条数 ([0-9]+)->([0-9]+)｜.*$/\1 \2 \3 \4/p' "$LOG" | tail -1)"
for v in SA SD TO TN2; do chknum "$v" "${!v:-EMPTY-$v}"; done
[ "$TO" = "$SITEO" ] && [ "$TN2" = "$SITEN" ] || die "H8 条数两侧与 §1c 现取不等：投影 $TO->$TN2 vs §1c $SITEO->$SITEN（尺=两条通道）⇒ 对照断了（坑 652/668）"
[ "$((SA - NADD))" = "$SHIFTN" ] || die "H8 后减前集差 $SA − §1c 新增 $NADD ≠ 位移 $SHIFTN（尺=两条通道）⇒ 位移与新增的账不闭合（坑 683）"
[ "$((SD - NREM))" = "$SHIFTN" ] || die "H8 前减后集差 $SD − §1c 删除 $NREM ≠ 位移 $SHIFTN（同上）⇒ 位移与删除的账不闭合（坑 683）"
say "  H7 变化键 $CHG_N/$WANT_CHG_N 条、head 未动｜H8 两向集差 $SA/$SD、条数 $TO->$TN2｜跨通道撞 §1c 现取：新增 $NADD／删除 $NREM／位移 $SHIFTN、条数 $SITEO->$SITEN"
{ [ "$K_NUM" = "$WANT_KEYS" ] && [ "$L_DRIFT" = 0 ] && [ "$L_NEW" != "$L_OLD" ]; } \
  || die "投影自洽不符：键数 $K_NUM（须 $WANT_KEYS）/ 越界键 $L_DRIFT（须 0）/ lines $L_OLD->$L_NEW（须不等，本批 src 动了一件）"
tail -c 1 "$NEWB.new" | od -c | head -1 | grep -q '\\n' || die "投影件末尾无换行（尺=tail -c1 | od -c）⇒ 写法变了（坑 636）"
mv -f "$NEWB.new" "$NEWB"
# 归档「存在即跳过」：上一轮若已入库，本轮的 records/baseline.json 是**新**基线，无条件 cp -p 会把
#   「重定前的仓内侧」覆成重定后的 ⇒ 对照侧消失（坑 528）。
if [ -e "$O/baseline.json.records.pre199" ]; then
  say "  仓内侧归档沿用 $O/baseline.json.records.pre199（sha12=$(hex12 "$O/baseline.json.records.pre199")，尺=存在即跳过）"
else
  cp -p "$REC/baseline.json" "$O/baseline.json.records.pre199"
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
say "  入库 ok：$REC/baseline.json sha12=$RECS（重定前仓内侧另档 $O/baseline.json.records.pre199，坑 528）"

say "== 4) 立即复验 check g1,g2,g3（尺子换了，旧绿作废 ⇒ 必须现跑，坑 636）=="
CKLOG=$O/check.g1,g2,g3.log
[ ! -e "$CKLOG" ] || cp -p "$CKLOG" "$CKLOG.b$(date +%Y%m%d%H%M%S)"
run "cd $G && bash $RGB check g1,g2,g3" > "$O/rebase199.check.out" 2>&1
CRC=$?
[ "$CRC" = 0 ] || die "check g1,g2,g3 退出码 $CRC（尾痕 [$(tail -3 "$CKLOG" 2>/dev/null | tr '\n' ' ')]）⇒ 新基线下静态腿变红，本批不能带红尺出货（坑 553/636）"
grep -q '^VERDICT: GREEN' "$CKLOG" || die "复验日志 $CKLOG 里没有 VERDICT: GREEN 行（尺=grep -q 行首锚）⇒ run_gate.sh 的退出码与标记行须二者齐（坑 553 口径）"
CRLF=$(wc -l < "$CKLOG")
chknum CRLF "$CRLF"
[ "$CKLOG" -nt "$NEWB" ] || die "$CKLOG 不比新基线 $NEWB 新 ⇒ 复验跑在重定之前（尺=-nt，坑 649）"
say "  复验 ok：rc=$CRC、日志 $CRLF 行、含 VERDICT: GREEN（尺=grep -q 行首锚 + wc -l）"

say "== 5) 重跑三条 NC 腿（nc188/nc190/nc191：注入即红、还原即绿，判据对旧基线的绿不作废不算重跑）=="
# 清单以 close199 的「三 NC 腿」为准绳，落笔时 close199 还没写 ⇒ 腿名若变（本仓 NC 家族已到 nc194），
#   由写 close199 的那一批同步改这里的 NC_LEGS，不改判定行槽数则三槽仍对应三腿（坑 640：清单与实跑必须同源）。
NC_LEGS=${NC_LEGS:-"nc188:NC188 nc190:NC190 nc191:NC191"}
# 三条腿的 FACTS 默认值是**上一批的现树采集件**（批 195 实测：默认件过期 ⇒ 同批闸红，红因是尺不是树）。
#   本件第二刻现采 FACTS_NEW 与现树逐字同批，所以显式传下去（坑 631/640：只改壳侧默认等于把雷推给下一批）。
NC_FACTS=${NC_FACTS:-$FACTS_NEW}
[ -s "$NC_FACTS" ] || die "缺 NC 腿要用的采集件 $NC_FACTS（坑 536）"
cmp -s "$G/facts_guard.py" "$GG/facts_guard.py" \
  || die "facts_guard.py 台架与仓内不逐字节同（尺=cmp -s）⇒ 两把尺不同口径，先定谁是对的（坑 542/640）"
GPOS=$O/rebase199.guard-pos.out
run "cd $GG && python3 facts_guard.py $REPO $NC_FACTS" > "$GPOS" 2>&1
GR1=$?
[ "$GR1" = 0 ] || die "NC 腿采集件 $NC_FACTS 与现树不同批（尺=facts_guard rc=$GR1）：$(tail -2 "$GPOS" | tr '\n' ' ')"
DEF_LEGACY=$O/facts.191.ld.json
GN=$O/rebase199.guard-neg.out
if [ -s "$DEF_LEGACY" ]; then
  run "cd $GG && python3 facts_guard.py $REPO $DEF_LEGACY" > "$GN" 2>&1
  GR2=$?
  [ "$GR2" != 0 ] || die "默认旧件 $DEF_LEGACY 竟与现树同批（rc=0）⇒ 反证腿没落点（坑 638），须重问本批传件是否多余并删掉本控制"
  say "  同批闸两向（尺=facts_guard 现跑 rc）：传件 $(basename "$NC_FACTS") rc=$GR1（须 0）｜默认旧件 $(basename "$DEF_LEGACY") rc=$GR2（须≠0）｜旧件红因首行 $(grep -m1 'FATAL' "$GN" | cut -c1-72)"
else
  say "  同批闸两向：默认件 $DEF_LEGACY 不在盘 ⇒ 反证腿跳过并留痕（正证腿 rc=$GR1 仍须 0）"
fi
declare -A NCNT
NLEGS=0
for pair in $NC_LEGS; do
  lg=${pair%%:*}; tag=${pair##*:}; NLEGS=$((NLEGS + 1))
  [ -f "$GG/$lg.sh" ] || die "NC 腿 $GG/$lg.sh 不在盘（尺=-f）⇒ 重跑清单与实际脱节（坑 638）"
  # 归档「存在即跳过并印 sha 留证」，绝不无条件 cp -p：首轮已在 §5 早步存好 pre199，而失败轮随后把
  #   $O/$lg.log 覆成半截痕 ⇒ 再 cp -p 就是拿半截痕替换掉对照侧（坑 528/673）。
  if [ -e "$O/$lg.log.pre199" ]; then
    [ -s "$O/$lg.log.pre199" ] || die "$O/$lg.log.pre199 已存在却零字节 ⇒ 对照侧坏了，先归因（坑 536）"
    say "  $lg 重定前痕沿用已有归档 $O/$lg.log.pre199（sha12=$(hex12 "$O/$lg.log.pre199")，尺=存在即跳过、不覆盖）"
  elif [ -s "$O/$lg.log" ]; then
    cp -p "$O/$lg.log" "$O/$lg.log.pre199"
    say "  $lg 重定前痕已归档 sha12=$(hex12 "$O/$lg.log.pre199")"
  else
    say "  $lg 重定前无在盘日志（$O/$lg.log 缺或零字节）⇒ 本轮起它才是新痕"
  fi
  # 属主前置方向相反（批 194 实测）：run_gate.sh 的 facts/check 必须切 zen（owncheck 拒 root 属主，坑 484），
  #   而 nc18x.sh **自带 runuser、要求 root 启动**——套 run() 会让它开局 FATAL（红因是属主不是判据）。
  #   所以这里 root 直跑，绝不复用 run()。
  ( cd "$REPO" && FACTS="$NC_FACTS" bash "$GG/$lg.sh" ) > "$O/rebase199.$lg.out" 2>&1 \
    || { say "  尾痕：$(tail -4 "$O/$lg.log" 2>/dev/null | tr '\n' ' ')"; die "$lg.sh 退出码非 0（尺=root 直跑的 rc）⇒ 新基线下这条 NC 没绿（坑 636）"; }
  [ -s "$O/$lg.log" ] || die "$lg.log 缺或零字节（坑 536）⇒ 腿没落痕，判定不成立"
  # 判定串对「管道尾 rc=0 的假绿」没有免疫力（批 195 实测 nc188 同形：FATAL 在第 1 行、OK 在末行）⇒
  #   必须现取 FATAL 行数并断言为 0（尺=grep -cE 行首锚，坑 691/489）。
  nf=$(grep -cE '^FATAL ' "$O/$lg.log")
  [ "$nf" = 0 ] || die "$lg.log 含 FATAL 痕 $nf 行（尺=grep -cE '^FATAL '）⇒ 判定行是假话，首行原文 $(head -1 "$O/$lg.log" | cut -c1-72)"
  nv=$(grep -cE "^$tag: OK " "$O/$lg.log")
  [ "$nv" = 1 ] || die "$lg.log 的 $tag: OK 判定行实测 $nv 条 ≠ 1（尺=grep -cE 行首锚，坑 659 行首锚 + 坑 648②）"
  nn=$(grep -cE "^$tag: NEEDS-LOOK|^$tag: FAIL" "$O/$lg.log")
  [ "$nn" = 0 ] || die "$lg.log 同时含 $tag 兜底/失败痕 $nn 行 ⇒ 与判定行并存即作废（坑 561）"
  [ "$O/$lg.log" -nt "$NEWB" ] || die "$lg.log 不比新基线新 ⇒ 这条腿读的还是旧尺的绿（坑 636）"
  # 三条腿共用的形是「K/K 全过」：K=该腿本次实测的判定项数；反向引用把「两侧同值」钉进尺里（非恒等式）。
  NJ=$(grep -cE "^$tag: OK .*[0-9]+/[0-9]+ 全过" "$O/$lg.log")
  [ "$NJ" = 1 ] || die "$lg.log 里「判定行 + K/K 全过」实测 $NJ 条 ≠ 1（尺=grep -cE 行首锚）⇒ 判定行形变了，先怀疑尺（坑 653）"
  NCNT[$lg]=$(sed -nE "s/^$tag: OK .*([0-9]+)\/\1 全过.*/\1/p" "$O/$lg.log" | tail -1)
  [ -n "${NCNT[$lg]:-}" ] || die "从 $lg.log 判定行抽不出「K/K 全过」之 K（尺=sed 整行锚 + 反向引用，实测行 [$(grep -m1 "^$tag: OK " "$O/$lg.log" | cut -c1-60)]）⇒ 文案与尺脱钩（坑 646）"
  chknum "NCNT[$lg]" "${NCNT[$lg]}"
  # 第二条尺取不同算子（grep -oE + cut），与 sed 反向引用互印；同刻但异尺（坑 668 要求两侧不得同算法）。
  KNT=$(grep -m1 "^$tag: OK " "$O/$lg.log" | grep -oE '[0-9]+/[0-9]+ 全过' | head -1 | cut -d/ -f1)
  [ "$KNT" = "${NCNT[$lg]}" ] || die "两条独立抽取尺不一致：sed 反向引用=${NCNT[$lg]} vs grep -oE+cut=$KNT（尺名各印）⇒ 有一条锚错位（坑 668/646）"
  say "  $tag ok：判定计数 ${NCNT[$lg]}（尺=判定行 \"K/K 全过\" 之 K；行锚计数 $NJ；二尺 $KNT 同值）｜痕 $(grep -m1 "^$tag: OK " "$O/$lg.log" | cut -c1-70)…"
done
[ "$NLEGS" = 3 ] || die "NC 腿实测 $NLEGS 条 ≠ 判定行的三槽（尺=NC_LEGS 词元计数）⇒ 清单加了而模板槽没跟上（坑 648①/692）"

DONE=1
say "== 判定 =="
# 现值表与槽位表同源（坑 692）：只有一个 ap 循环，槽数由尺子互撞，不再手抄实参。
NOWL=()
ap(){ NOWL+=("$1"); }
ap "$L_OLD"; ap "$L_NEW"; ap "$K_NUM"; ap "$L_HEAD"
ap "$DRIFT_N"; ap "$KEYCSV"; ap "$WANT_CHG_N"
ap "$NADD"; ap "$NREM"; ap "$SHIFTN"; ap "$SITEO"; ap "$SITEN"; ap "$SA"; ap "$SD"
ap "$CRC"; ap "$CRLF"
ap "${NCNT[nc188]}"; ap "${NCNT[nc190]}"; ap "${NCNT[nc191]}"
ap "$RECS"
NNOW=${#NOWL[@]}
[ "$NNOW" = "$NDJ" ] || die "现值表实测 $NNOW 项 ≠ 模板 $NDJ 槽（尺=数组长度）⇒ 判定行会漏位/串位（坑 692）"
if printf '%s\n' "${NOWL[@]}" | grep -qE '[[:space:]]'; then
  die "现值表里有项含空白 ⇒ 反抽按空格分词必然串位（坑 648②）：[$(printf '%s\n' "${NOWL[@]}" | grep -nE '[[:space:]]' | tr '\n' ' ' | cut -c1-160)]"
fi
JLINE=$(jbuild "${NOWL[@]}")
NSEG=$(awk -F'｜' '{print NF}' <<<"$JLINE")
[ "$NSEG" = "$NSEGD" ] || die "判定行段数实测 $NSEG ≠ 模板段数 $NSEGD（坑 648②）"
EXLINE=$(jextract "$JLINE")
[ "$(printf '%s\n' "$EXLINE" | grep -c .)" = 1 ] || die "反抽结果多行 ⇒ 判定行没落在单行上，下游整行锚会读半截（坑 648②）"
read -r -a EX <<<"$EXLINE"
[ "${#EX[@]}" = "$NDJ" ] || die "反抽词元实测 ${#EX[@]} ≠ $NDJ ⇒ 抽取尺少捕/多捕（坑 646）"
tcheck EX "判定行反抽" || die "判定行反抽值逐槽验形不过 ⇒ 槽位与数值对不上，拒绝记绿（坑 646/692）"
# 槽位名→值的绑定环（坑 692 第二形：漏了这一环会 unbound 而 trap 兜底成 NEEDS-LOOK）。
for _i in "${!VNAMES[@]}"; do printf -v "${VNAMES[$_i]}" '%s' "${EX[$_i]}"; done
for _v in "${VNAMES[@]}"; do
  [ -n "${!_v:-}" ] || die "槽位名 [$_v] 绑定后仍为空 ⇒ 该槽的反抽或赋值断了（坑 692）"
done
[ "${EX[*]}" = "${NOWL[*]}" ] || die "判定行反抽值与现取值不等：抽[${EX[*]}] / 现[${NOWL[*]}]（坑 662）"
# ---- 判定行自己的话有没有说反（每条都是独立主张，从**反抽值**上判，不回读原变量，坑 662/713）----
[ "$XKN" = "$WANT_KEYS" ] || die "判定行键数槽 $XKN ≠ 形制 $WANT_KEYS ⇒ 入库形制破了或槽位错位（坑 636）"
[ "$XLO" != "$XLN" ] || die "判定行 lines 两侧同值 $XLO ⇒ 本批动 src 一件，lines 必漂（坑 637）"
[ "$XKD" = "$(printf '%s' "$XKCSV" | tr ',' '\n' | grep -c .)" ] || die "判定行漂键条数 $XKD ≠ 键名串实计（[$XKCSV]）⇒ 计数与集合不同源（坑 648①）"
case ",$XKCSV," in
  *,head,*) [ "$((XKD - XKM))" = 1 ] || die "判定行自相矛盾：漂键集合含 head 而并账 $XKM ≠ 条数 $XKD 减一（尺=判定行反抽两槽）⇒ head 的 TODO-M1 豁免与清单脱钩（坑 661）";;
  *)        [ "$XKD" = "$XKM" ] || die "判定行自相矛盾：漂键集合不含 head 而并账 $XKM ≠ 条数 $XKD（尺=判定行反抽两槽）（坑 661）";;
esac
[ "$((XSA - XNA))" = "$XNS" ] || die "判定行自相矛盾：后减前集差 $XSA − 新增 $XNA ≠ 位移 $XNS（尺=判定行反抽三槽，与 H8 同式）⇒ 槽位错位或集差虚报（坑 668）"
[ "$((XSD - XNR))" = "$XNS" ] || die "判定行自相矛盾：前减后集差 $XSD − 删除 $XNR ≠ 位移 $XNS（同上）（坑 683）"
[ "$((XSN - XSO))" = "$((XNA - XNR))" ] || die "判定行自相矛盾：条数差 $XSN-$XSO ≠ 新增-删除 $XNA-$XNR（尺=判定行反抽四槽）⇒ H8 恒等式不闭合（坑 648①）"
[ "$XCRC" = 0 ] || die "判定行印的复验 rc=$XCRC ≠ 0，而 §4 的 die 本应先炸 ⇒ 该槽错位或闸被绕过（坑 541/662）"
[ "$XCRLF" -gt 0 ] || die "判定行复验日志 $XCRLF 行 ⇒ 零行日志不算跑过（尺=判定行反抽槽）（坑 536）"
for v in XN8 XN0 XN1; do [ "${!v}" -gt 0 ] || die "判定行 NC 计数槽 $v=${!v} ⇒ K/K 的 K 必须是正整数（尺=判定行反抽）（坑 646）"; done
# ---- 反抽的第二侧回到**更早的冻结出处**，不与同刻现取自证（坑 668）：入库件现读 + step199.log 现抽 ----
BLN=$(python3 -c "import json;print(json.load(open('$NEWB'))['lines'])")
BOLN=$(python3 -c "import json;print(json.load(open('$OLDB'))['lines'])")
BKEY=$(python3 -c "import json;print(len(json.load(open('$NEWB'))))")
BHEAD=$(python3 -c "import json;print(json.load(open('$NEWB'))['head'])")
{ [ "$BLN" = "$XLN" ] && [ "$BOLN" = "$XLO" ] && [ "$BKEY" = "$XKN" ] && [ "$BHEAD" = "$XHD" ]; } \
  || die "盘上基线四数（new.lines=$BLN old.lines=$BOLN keys=$BKEY head=$BHEAD）≠ 判定行 [$XLN/$XLO/$XKN/$XHD]（尺=python 现读入库件）⇒ 打印前基线又被动过（坑 668）"
CK199=$(sed -nE 's/^  漂键集合实测 ([A-Za-z0-9_ ]+)（.*$/\1/p' "$SL" | tr ' ' ',' | tr -s , ,)
[ "$CK199" = "$XKCSV" ] || die "step199.log §1c 现抽键串 [$CK199] ≠ 判定行 [$XKCSV]（尺=打印前对更早落痕重抽一遍）⇒ 中途日志被覆或槽位错位（坑 668/651）"
CS199=$(sed -nE "$PSITE" "$SL")
[ "$CS199" = "$XSO $XSN $XNA $XNR $XNS" ] || die "step199.log 站点五数现抽 [$CS199] ≠ 判定行 [$XSO $XSN $XNA $XNR $XNS]（同上）（坑 668）"
say "$JLINE"
grep -qF "$JLINE" "$LOG" || { echo "FATAL 判定行没落盘（坑 179③）LOG=$LOG"; exit 1; }
say "  （下批起点：records/baseline.json sha12=$RECS、lines $L_OLD->$L_NEW、head 仍 $L_HEAD=TODO-M1 未拍板、随树并账的键 $CHG_N 条（清单现取 step199 §1c [$WANT_CHANGED]，站点条数 $TO->$TN2）；NC 腿采集件由本件传 $(basename "$NC_FACTS")，三条腿日志各自 FATAL=0 才计绿；全量 pass/轮一律现取 out/full*.log，本件不印）"
say "  （耗时 $(( $(date +%s) - T0 ))s；H9 锚核对痕：ACK=$ACK，两条锚原文已随 §0b 两行现取落 $LOG）"
chown zen:zen "$LOG" "$NEWB" "$OLDB" "$REC/baseline.json" "$FACTS_NEW" "$CKLOG" "$O"/rebase199.*.out "$O"/baseline.json.records.pre199 2>/dev/null
echo done
