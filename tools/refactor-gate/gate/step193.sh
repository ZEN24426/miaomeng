#!/bin/bash
# 批 190 入树链（脚本号 = 批号 + 3 ⇒ 193）：零改动批的**轻链**。
#
# ── 分型理由：为什么本件不是 step192.sh（692 行重链）的逐行换号版 ──
# 重链服务的是「有 src 改动的批」：它要回答"漂了多少、漂能否归因、注释-only 等式是否成立、
# 改前后锚表是否交叉"（step192.sh C1/C2/C6/C8 那套 pre/post.sha12、strip 等式、numstat、
# tree 指纹盘）。批 190 的形状根本不同：**src 与 verify 面都是零字节改动**，本批只做两件事——
#   ① tools/refactor-gate/gate/order191.sh 守卫顺序修复入仓（台架==仓内，净 +4 行只动守卫序）；
#   ② 新建红线①闸门微基准四件（stage/bench193.cj、gate/mb193.sh、gate/mb193judge.py、
#      gate/teeth193.sh）+ 两条记录件。数据面一行没动（mb193 实测收益上界 119ns/连接，
#      T=10µs 最乐观档 1.190% < gperf 分辨力 3% ⇒ 红线① 前提不成立，本批不动 tunnel.cj）。
# 所以本链要证的是「**确实没漂**」而不是「漂了多少、能不能归因」：
#   保留的重链闸：root 守卫先于一切副作用（C10/坑 179③）、落点自证（坑 656）、flock + busy 互斥
#     （坑 435/454）、[SELFTEST] 拒采信（坑 489）、判定行逐行 tee + 落盘验（坑 561/580/179③）、
#     三账/三面/order191 九臂/牙串（step192 §③§⑤§⑤b 的"零动"侧）、全量三轮 + 基数现取
#     （step192 §5，PLUS=0）、单面冒烟恒等式（step192 §1b）、归档不覆盖（坑 528）。
#   删除的重链闸（零改动批没有对象）：pre/post 锚表交叉与"sha 必须换"方向①（本批没有改前/改后两态）、
#     注释-only strip 等式 C2、锚表首个改动行号、台架↔仓内 26 件全量对拍 C9（收缩为 §3 五对
#     ——本批新增/改动件）、基线 50 键非 head 零漂与 pre191 lines 归因 C8（收缩为 §1 的
#     baseline/facts 两路同值交叉，不做 lines 净差归因，本批 src 零字节 ⇒ 无账可归）、
#     facts 重采 + 静态图不退化（§2 重链件；本批不改树 ⇒ 现盘 facts.192.ld.json 仍适用，
#     用 "facts -nt tunnel.cj" 证同批）、mas/bound 腿、artifacts 重建（工件无源改动可依）。
#
# ── 贯穿纪律 ──
#   坑 648①/655：判定行里的计数一律**现取**（NCHG/臂账/锁账/pass 全由变量插值）；往日志印
#     "行数/条数/件数"的每一条 echo，文案里必须带上**这把尺是谁**（含工具口径与出处文件）。
#   坑 646/654：抽取一律整行锚定捕获组 + 单值断言；判定行必须单行。
#   坑 631：吃现成 facts/baseline 的件必须先证明"件与树同批"（sha 锚 + mtime 先后）。
#   坑 536：零字节/缺件即 FATAL 并说明读不到，**不许记成 0**（lockdial 读数尤其）。
#   坑 649/563：前置不齐（§0–§4 任一 miss）不许空跑全量记绿。
#   sha12 口径：本仓 gate/*.sh 一律指 **sha256sum 前 12 位**（非 sha1sum，坑 656 同批踩过）。
set -u
export LC_ALL=C

# ---- 守卫①：root（本腿自带 runuser，必须 root 启动；先于一切副作用，坑 179/529）----
[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }

# ---- 守卫②：落点自证（坑 656：只 cd 到沙箱不等于落点在沙箱，产物全由 $G 派生）----
G=${G:-/home/zen/cjtmp/gate}
S=${S:-/home/zen/cjtmp/stage}
O=$G/out
LOG=$O/step193.log
EXPECT=${STEP193_EXPECT:-/home/zen/cjtmp}
case "$O" in
  "$EXPECT"/*) : ;;
  *) echo "FATAL 落点越界（坑 656）O=$O 不在前缀 $EXPECT 内；沙箱跑请同行前缀赋值 G=… 或 STEP193_EXPECT=…"; exit 1 ;;
esac
# ---- 守卫③：并发互斥（flock 与 busy 双闸，坑 435）----
exec 9>/tmp/step193.lock
flock -n 9 || { echo "FATAL 已有另一条 step193 持锁 ⇒ 坑 435 不许并发"; exit 1; }
# 两条守卫都过了才允许副作用（此刻 $LOG 还不存在，FATAL 不走 tee，坑 179③）
mkdir -p "$O"
: > "$LOG"
say(){ printf '%s\n' "$*" | tee -a "$LOG"; }
die(){ say "FATAL $*"; exit 1; }

RID="r$(date +%Y%m%d%H%M%S)-$$"
echo "$RID" > "$O/step193.rid"
DONE=0
trap 'rc=$?; [ "$DONE" = 1 ] || echo "STEP193: NEEDS-LOOK rid=$RID (异常退出 rc=$rc @$(date +%T)，判定行由 trap 兜底，坑 561/580)"' EXIT

REPO=${REPO:-/home/zen/MiaoMeng/miaomeng}
GG=$REPO/tools/refactor-gate/gate
REC=$REPO/tools/refactor-gate/records
GST=$REPO/tools/refactor-gate/stage
VFACEROOT=${VFACEROOT:-/home/zen/MiaoMeng/verify}
TUNREL=src/tunnel/tunnel.cj
TUN=$REPO/$TUNREL
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }   # 构建与跑测一律 zen 经 runuser（坑 468/475/529）
sha12_of(){ [ -s "$1" ] && sha256sum "$1" | cut -c1-12 || echo MISSING; }   # sha12=sha256 前 12 位（口径见头部）

# ---- 期望锚（每条注明出处；与现取实测比对，判定行只插值实测值）----
BASE=${STEP193_BASE:-7f64c8c}          # 批 190 预备提交（git log 实测：批 190 ①②③ 都落在其后）
WANT_TLSHA=${WANT_TLSHA:-581983240380} # 出处 AGENTS 批 189 收盘锚（tunnel.cj sha256-12）
WANT_TLINES=${WANT_TLINES:-1337}       # 出处 AGENTS 批 189 收盘锚（行数）
WANT_NPUB=${WANT_NPUB:-6}               # 发布点行级 6（出处 out/order191.log 的 [GUARD] 行 + AGENTS）
WANT_LOCK=${WANT_LOCK:-730}            # 全树 .lock()（出处 step192.sh:91 + baseline.json/facts.192.ld.json 现取交叉）
WANT_TLOCK=${WANT_TLOCK:-25}           # tunnel.cj 自身 .lock()（出处 step192.sh:92）
WANT_LD=${WANT_LD:-0}                  # S_lockdial 基线 0，批 187 起站点账空（AGENTS）
SHA185=${SHA185:-aff532c3dbb6}         # 185A 面 sha（批 183 起不换；step192.sh:81）
SHA189=${SHA189:-59634405ec69}         # 189A 面 sha（批 187 立；step192.sh:82）
SHA190=${SHA190:-756aa1daa8a8}         # 190A 面 sha（批 188 立；step192.sh:83）
WANT190=${WANT190:-35}                 # 190A 判据数（step192.sh:86；§6 冒烟恒等式用现取值，此为交叉）
TEETH_SHA_WANT=${TEETH_SHA_WANT:-c180609b2f4e}   # 牙串 sha（AGENTS 批 189 收盘锚 + out/order191.log 尾段现取交叉）
TEETH_N_WANT=${TEETH_N_WANT:-8}                  # 牙串条数 = 冻结 5 + 追加 3（step192.sh C7；与 records 冻结锚现数交叉）
EXPECT_FULL=${EXPECT_FULL:-15659}      # 全量基线（AGENTS 批 188 起；**只做交叉，不一致仅 WARN**，判定用现取值）
PLUS=0                                 # 批 190 面条数零增减 ⇒ 净增固定 0（本批没碰 verify）
SELF=${STEP193_SELFTEST:-0}
case "$SELF" in 0|1) : ;; *) die "STEP193_SELFTEST=[$SELF] 只许 0/1（设 1 跳互斥等待并给日志打 [SELFTEST] 标，坑 489）" ;; esac

# ---- 落点自证的正式判定痕（开跑第一动作印 $O，坑 656）----
say "落点 O=$O LOG=$LOG 前缀要求=$EXPECT RID=$RID selftest=$SELF 仓=$REPO 面树=$VFACEROOT"
say "机器 nproc=$(nproc) 负载 $(cat /proc/loadavg) uid=$(id -u)"

# ---- 守卫④：与全量/性能腿互斥（busy 列表与 gate/order191.sh:62-64、step192.sh:125-126 逐字对齐；
#      MYPG/$$ 双排除 ⇒ 允许自己，坑 435/454/563）----
MYPG=$(ps -o pgid= -p $$ | tr -d ' ')
busy(){ local p g; for p in $(pgrep -f "$1"); do [ "$p" = "$$" ] && continue; g=$(ps -o pgid= -p "$p" 2>/dev/null | tr -d ' '); [ -z "$g" ] && continue; [ "$g" = "$MYPG" ] && continue; return 0; done; return 1; }
BUSY_PATS=( 'run_gate\.sh g0$' 'step[0-9]+[a-z]*\.sh$' 'close[0-9]+[a-z]*\.sh$' 'chain1[0-9][0-9]perf\.sh$'
            'load1[0-9a-z]*\.sh$' 'quiet1[0-9]+\.sh$' 'teeth[0-9]+[a-z]*\.sh$' 'nc[a-z]*[0-9]+\.sh$' 'order191\.sh$' )
anybusy(){ local p; for p in "${BUSY_PATS[@]}"; do busy "$p" && return 0; done; return 1; }
say "== 守卫) 互斥等待 =="
if [ "$SELF" = 1 ]; then
  say "[SELFTEST] 本轮跳过互斥等待（台架语境自检）⇒ 本日志不得作为入树收盘证据，close 腿据此拒绝采信（坑 489）"
else
  nw=0
  while anybusy; do
    sleep 15; nw=$((nw + 1))
    [ $((nw % 4)) -eq 0 ] && say "  仍在等 $((nw * 15))s：占用者 $(pgrep -af 'run_gate\.sh g0$|nc[a-z]*[0-9]+\.sh$|step1[0-9]+.*\.sh$|close1[0-9]+.*\.sh$|teeth.*\.sh$|order191\.sh$' | grep -v "$MYPG" | head -3 | tr '\n' ' ')"
  done
  say "  前序已退出 $(date +%T)（等了 $((nw * 15))s，尺子=pgrep -f × BUSY_PATS 实测）"
fi

miss=""   # §0–§4 的失败账；非空 ⇒ ABORT，不进 §5 全量（坑 499/649）

# ============================================================================
say "== 0) 改动集现取（尺子：git diff --name-only $BASE..HEAD ∪ git status --porcelain，去重）=="
git -C "$REPO" rev-parse --verify HEAD >/dev/null 2>&1 \
  || die "$REPO 里 git 读不到 HEAD ⇒ 改动集尺是空转的（坑 588）"
git -C "$REPO" cat-file -e "$BASE^{commit}" 2>/dev/null \
  || die "改动集起点 $BASE 在该仓不存在 ⇒ diff 尺空转（坑 646：先怀疑尺而不是数）"
HEAD7=$(git -C "$REPO" rev-parse --short=7 HEAD)
say "  HEAD=$HEAD7 起点=$BASE（批 190 预备提交）"
CHGLIST=$( { git -C "$REPO" diff --name-only "$BASE"..HEAD
             git -C "$REPO" status --porcelain | sed -E 's/^.{3}//; s/.* -> //'
           } | sed '/^$/d' | sort -u )
NCHG=$(printf '%s\n' "$CHGLIST" | grep -c .)   # 件数由列表实测计数（坑 648①：不写死）
N_SRCV=$(printf '%s\n' "$CHGLIST" | grep -cE '^(src|verify)/' )   # 现取实测
N_OUT=$(printf '%s\n' "$CHGLIST" | grep -cv '^tools/refactor-gate/' )   # 现取实测
say "  改动件数（尺子=git diff+status 并集去重实测计数）$NCHG 件，其中非 tools/refactor-gate/ 前缀 $N_OUT 件，src//verify/ 前缀 $N_SRCV 件"
[ "$NCHG" -gt 0 ] || die "改动集实测 0 件（尺子 git diff $BASE..HEAD ∪ status）⇒ 要么批 190 没落盘，要么尺空转（坑 646），本腿没有验收对象"
[ "$N_SRCV" = 0 ] || die "改动集里出现 src/ 或 verify/ 前缀 $N_SRCV 件：$(printf '%s\n' "$CHGLIST" | grep -E '^(src|verify)/' | tr '\n' ' ')⇒「零改动批」前提塌了，本链不适用，改走重链"
[ "$N_OUT" = 0 ] || die "改动集有 $N_OUT 件不在 tools/refactor-gate/ 下：$(printf '%s\n' "$CHGLIST" | grep -v '^tools/refactor-gate/' | tr '\n' ' ')"
printf '%s\n' "$CHGLIST" | sed 's/^/    /' | tee -a "$LOG"

# ============================================================================
say "== 1) 数据面三账零动 + 三面 sha 不换（全部现取；期望值出处见头部锚）=="
[ -s "$TUN" ] || die "读不到 $TUN（坑 536）⇒ 三账没有被测对象"
TLINES_GOT=$(wc -l < "$TUN")
TSHA_GOT=$(sha12_of "$TUN")
[ "$TLINES_GOT" = "$WANT_TLINES" ] || miss="$miss tunnel.cj 行数实测 $TLINES_GOT ≠ 锚 $WANT_TLINES（尺=wc -l 现取）⇒ 本批主张 src 零字节"
[ "$TSHA_GOT" = "$WANT_TLSHA" ] || miss="$miss tunnel.cj sha256-12 实测 $TSHA_GOT ≠ 锚 $WANT_TLSHA（AGENTS 批 189 收盘锚）⇒ src 动了"
LOCK_GOT=$(grep -rn --include='*.cj' -o '\.lock()' "$REPO/src" | wc -l)   # 与 gate.py lock_total 同尺（step192 口径的树侧复核）
TLOCK_GOT=$(grep -o '\.lock()' "$TUN" | wc -l)
[ "$LOCK_GOT" = "$WANT_LOCK" ] || miss="$miss lock_total 实测 $LOCK_GOT ≠ 锚 $WANT_LOCK（尺=grep -rn --include='*.cj' -o '.lock()' 于 src 现取）"
[ "$TLOCK_GOT" = "$WANT_TLOCK" ] || miss="$miss tunnel.cj .lock() 实测 $TLOCK_GOT ≠ 锚 $WANT_TLOCK"
say "  三账树侧现取（尺=wc -l / sha256sum / grep -rno '.lock()' 于 $REPO/src）：tunnel.cj ${TLINES_GOT}行/$TSHA_GOT lock_total=$LOCK_GOT tunnel.lock=$TLOCK_GOT"
# S_lockdial 读数：从 facts.192.ld.json（step192 用的那份现采件）+ baseline.json 两路现取；读不到即 FATAL，不许记 0（坑 536）
FACTS192=$O/facts.192.ld.json
[ -s "$FACTS192" ] || die "读不到 $FACTS192（step192 用的现采件，坑 536）⇒ lockdial 哨兵读数没有出处，不许记成 0"
[ -s "$O/baseline.json" ] || die "读不到 $O/baseline.json（坑 536）⇒ 哨兵第二路读数断了"
[ "$FACTS192" -nt "$TUN" ] || miss="$miss facts.192.ld.json（$(stat -c %y "$FACTS192" | cut -d. -f1)）不比 $TUNREL（$(stat -c %y "$TUN" | cut -d. -f1)）新 ⇒ 采集件与现树不同批（坑 631），先重采再跑本腿"
LD_GOT=$(python3 - "$FACTS192" "$O/baseline.json" "$WANT_LD" "$LOCK_GOT" "$WANT_LOCK" 2>"$O/step193.ld.err" <<'PY'
import json, sys
f = json.load(open(sys.argv[1], encoding="utf-8"))
b = json.load(open(sys.argv[2], encoding="utf-8"))
want_ld, want_lock = int(sys.argv[3]), int(sys.argv[4])
for src, d in (("facts", f), ("baseline", b)):
    assert "lockdial_total" in d and "lockdial_sites" in d, f"{src} 缺 lockdial 键 ⇒ 不是 50 键口径的采集件"
assert f["lockdial_total"] == b["lockdial_total"] == want_ld, \
    f"lockdial_total 两路实测 facts={f['lockdial_total']} baseline={b['lockdial_total']} ≠ 锚 {want_ld}"
assert f["lockdial_sites"] == [] and b["lockdial_sites"] == [], \
    f"站点账非空 facts={f['lockdial_sites']} baseline={b['lockdial_sites']} ⇒ 批 187 归零的账被改动（新增即红）"
assert f["lock_total"] == b["lock_total"] == want_lock, \
    f"lock_total 三向不等 树侧实测={want_lock} facts={f['lock_total']} baseline={b['lock_total']}"
print(f["lockdial_total"])
PY
) || { [ -s "$O/step193.ld.err" ] && sed 's/^/    /' "$O/step193.ld.err" | tee -a "$LOG"; die "lockdial/lock_total 两路现取交叉不过（见上方 python 断言原文，$O/step193.ld.err）"; }
LD_GOT=${LD_GOT:-NONE}
say "  S_lockdial 现取（尺=facts.192.ld.json×baseline.json 两路 python 交叉）：total=$LD_GOT 站点账空"
# 三张回归面：按名在面树 find，找不到即 FATAL（坑 536：不许把「读不到」记成「没漂」）
FACE_PATHS=(); FACE_GOT=(); FACE_WANT=()
for pair in "t_realnest185.cj:$SHA185" "t_matchlock189.cj:$SHA189" "t_snapshot190.cj:$SHA190"; do
  fn=${pair%%:*}; want=${pair##*:}
  fp=$(find "$VFACEROOT" -name "$fn" -not -path '*/.git/*' -not -path '*/target/*' | head -1)
  [ -n "$fp" ] && [ -s "$fp" ] || die "在 $VFACEROOT 下找不到/读不到面件 $fn（坑 536）⇒ 「sha 不换」这条没有被测对象"
  got=$(sha12_of "$fp")
  [ "$got" = "$want" ] || miss="$miss 面 $fn sha 实测 $got ≠ 锚 $want ⇒ 本批主张面零字节"
  FACE_PATHS+=("$fp"); FACE_GOT+=("$got"); FACE_WANT+=("$want")
done
say "  三面 sha 现取（尺=sha256sum 前 12 位，find 定位于 $VFACEROOT）：185A=${FACE_GOT[0]} 189A=${FACE_GOT[1]} 190A=${FACE_GOT[2]}（逐面与锚比对见 miss 账）"
# ---- 面树整体零改动（本腿原来最大的洞）----
# 面树 $VFACEROOT 在仓外，§0 的 git 改动集压根照不到它；上面三面 sha 只钉住**三张**面，
# 而"面净增 0（PLUS=0）"主张的是**整个面树**零字节 ⇒ 新增/改动第四张面时，三面 sha 全绿、PLUS 仍是 0，
# 只有 §5 的 pass 总数会漂（基数取自 pre193 又只是"上一批读数"）⇒ 属假白名单一族（坑 638/646），故另立两把尺。
VROOT_SRC=$VFACEROOT/src
[ -d "$VROOT_SRC" ] || die "面树目录 $VROOT_SRC 不存在（坑 536）⇒「面零增减」没有被测对象"
FT0=$(git -C "$REPO" log -1 --format=%ct "$BASE")   # 尺=起点提交的 commit 时刻（epoch），非工作区 mtime
[ -n "${FT0:-}" ] || die "从 $REPO 取不到 $BASE 的 commit 时刻（实测 rc=$?）⇒ 时间尺空转（坑 646）"
VFILES=$(find "$VROOT_SRC" -name '*.cj' | wc -l)
VFACE=$(find "$VROOT_SRC" -name 't_*.cj' | wc -l)
VDRIFT=$(find "$VROOT_SRC" -name '*.cj' -newermt "@$FT0" | wc -l)
VLAST=$(find "$VROOT_SRC" -name '*.cj' -printf '%TY-%Tm-%Td_%TH:%TM %p\n' | sort -r | head -1)
[ "$VFILES" -gt 0 ] && [ "$VFACE" -gt 0 ] || miss="$miss 面树件数实测 .cj=$VFILES / t_*.cj=$VFACE（尺=find|wc -l 于 $VROOT_SRC）⇒ 数不出东西，说明 find 口径漂了而不是树空了（坑 646）"
[ "$VDRIFT" = 0 ] || miss="$miss 面树在起点提交 $BASE（$(date -d "@$FT0" '+%F %T')）之后有 $VDRIFT 件 .cj 被动过（最新一条 [$VLAST]，尺=find -newermt @epoch）⇒ PLUS=0 的前提塌了"
# 第二把尺：面树指纹盘（sha256-12 + 路径，路径升序）。首跑在时间尺绿的前提下固化成 pre193 锚（坑 528 只建不改），
# 之后每跑逐字节对拍 ⇒ 同批复跑、改天重跑都能抓到面树漂动，而时间尺抓不到"更早时刻被改后又改回"以外的形状。
VFP=$O/faces.pre193.txt
VTMP=$O/faces.step193.now
if [ -d "$VROOT_SRC" ]; then
  : > "$VTMP"
  while read -r f; do
    printf '%s  %s\n' "$(sha256sum < "$f" | cut -c1-12)" "$f" >> "$VTMP"
  done < <(find "$VROOT_SRC" -name '*.cj' | LC_ALL=C sort)
  if [ ! -s "$VFP" ]; then
    [ "$VDRIFT" = 0 ] || die "$VFP 不存在而时间尺已红（$VDRIFT 件漂动）⇒ 没有资格固化本批起点锚（坑 528/646）"
    cp -p "$VTMP" "$VFP"
    VST=新建固化
  else
    cmp -s "$VTMP" "$VFP" || miss="$miss 面树指纹与起点锚 $VFP 不符（实测差异 $(cmp -l "$VTMP" "$VFP" 2>/dev/null | wc -l) 字节 / 现取 $(grep -c . "$VTMP") 件 vs 锚 $(grep -c . "$VFP") 件，尺=cmp -s）⇒ 三面之外的面动了"
    VST=$(cmp -s "$VTMP" "$VFP" && echo SAME || echo DIFF)
  fi
  say "  面树账（双尺现取，锚 $VFP $VST）：.cj $VFILES 件 / 面件 t_*.cj $VFACE 件（尺=find|wc -l）｜起点 $BASE 之后漂动 $VDRIFT 件（尺=find -newermt @$FT0）｜锚 $(grep -c . "$VFP") 件 vs 现取 $(grep -c . "$VTMP") 件｜最新改动 [$VLAST]"
fi

# ============================================================================
say "== 2) 顺序哨兵现盘自洽（消费 $O/order191.log，批 190 已以 root 重跑，判定痕有效）=="
OL=$O/order191.log
TE=$O/order191.teeth.txt
[ -s "$OL" ] || die "缺 $OL 或零字节（坑 536）⇒「锁内拍快照、出锁后发布」退回纯文字主张"
[ -s "$TE" ] || die "缺 $TE 或零字节（坑 536）⇒ 牙串账断了"
if grep -qaF '[SELFTEST]' "$OL"; then
  die "order191.log 含 [SELFTEST] ⇒ 自检轮不得作为入树证据（坑 489），请实跑 order191.sh 再来"
fi
# 三锚逐字命中（整行锚定，命中数各须恰为 1；锚里的 sha/行数/发布点用 §1 现取值构造 ⇒ 日志与现树同尺）
PAT_GUARD="^\[GUARD\] 现树 tunnel\.cj sha12=$TSHA_GOT 期望=$WANT_TLSHA 行数=$TLINES_GOT 发布点行级=$WANT_NPUB$"
n1=$(grep -cE "$PAT_GUARD" "$OL")
[ "$n1" = 1 ] || miss="$miss order191.log 的 [GUARD] 锚整行命中数=$n1 ≠ 1（模式=$PAT_GUARD）⇒ 日志与本批不同树或行形变了（坑 646）"
oline=$(sed -nE 's/^臂数 ([0-9]+) 通过 ([0-9]+) 失败 ([0-9]+)$/\1 \2 \3/p' "$OL" | tail -1)
read -r ON OP OF <<<"$oline"
case "${ON:-x}${OP:-x}${OF:-x}" in ''|*[!0-9]*)
  miss="$miss ORDER191 臂账抽取失败（[$oline]）⇒ 是汇总行形状变了，不是臂数不对（坑 646）"; ON="";; *)
  [ "$ON" = "$OP" ] && [ "$OF" = 0 ] && [ "$ON" -gt 0 ] \
    || miss="$miss ORDER191 臂账 [$oline] 不自洽（须 通过=臂数、失败=0、臂数>0）";;
esac
NDRV=$(awk '/^ARMS=\(/{f=1} f{print} f && /\)$/{f=0}' "$G/order191.sh" | grep -oE '"[A-Z][A-Za-z0-9_]*:' | wc -l)   # 驱动实测臂数（step192.sh:105 同尺）
[ "$NDRV" -gt 0 ] || miss="$miss 从 $G/order191.sh 数不出 ARMS 臂数（驱动形状变了，抽取式失效，坑 646）"
[ -z "${ON:-}" ] || [ "$ON" = "$NDRV" ] \
  || miss="$miss ORDER191 臂账 $ON ≠ 驱动实测臂数 $NDRV ⇒ 尺子改过没重跑（坑 499）"
n3=$(grep -cE '^ORDER191: OK ' "$OL")
[ "$n3" = 1 ] || miss="$miss order191.log 判定行 'ORDER191: OK' 命中数=$n3 ≠ 1 ⇒ 顺序臂未闭合或判定痕被截（坑 489/561）"
[ "$OL" -nt "$G/order191.sh" ] || miss="$miss order191.log 不比台架 order191.sh（本批守卫序修复件）新 ⇒ 驱动改过没重跑（坑 499）"
[ "$OL" -nt "$G/order191.py" ] || miss="$miss order191.log 不比 order191.py 新 ⇒ 尺子改过没重跑（坑 499）"
# 牙串账（sha 与条数都是现取实测；期望为批 189 收盘锚）
TE_SHA=$(sha12_of "$TE"); TEN=$(grep -c . "$TE")
[ "$TE_SHA" = "$TEETH_SHA_WANT" ] || miss="$miss 牙串现盘 sha $TE_SHA ≠ 锚 $TEETH_SHA_WANT（AGENTS 批 189 收盘）⇒ 牙串被改（硬约束：既有牙串不许改）"
[ "$TEN" = "$TEETH_N_WANT" ] || miss="$miss 牙串条数实测 $TEN ≠ 锚 $TEETH_N_WANT（尺=grep -c .）"
TEH=$REC/order191.teeth.188.txt
if [ -s "$TEH" ]; then
  FROZEN_N=$(grep -c . "$TEH")
  APPEND_N=$((TEN - FROZEN_N))
  [ "$APPEND_N" = 3 ] || miss="$miss 牙串 $TEN 条 − 冻结锚 $FROZEN_N 条 = $APPEND_N ≠ 3（step192 C7 的 +3 追加账）"
else
  APPEND_N=NONE
  say "  !! 冻结锚 $TEH 不在盘（records 侧）⇒ 追加数交叉降级为只核锚值 $TEETH_N_WANT（不进 miss：台架侧 order191.log 已含逐字核对痕）"
fi
say "  order191 现盘账（尺=sed 整行锚定 + 驱动 ARMS 实测 + sha256/grep -c .）：臂账 ${ON:-?}/${OP:-?}/${OF:-?}=驱动实测 $NDRV、GUARD 锚命中 $n1、判定行命中 $n3、牙串 $TEN 条（冻结差 $APPEND_N）sha=$TE_SHA、[SELFTEST]=无"

# ============================================================================
say "== 3) 本批新增/改动件 台架↔仓内同字节（cmp -s 五对；件数由数组实测长度）=="
# 对子：台架侧|仓内侧|显示名（仓内侧路径出处 = git diff 改动集 §0 实印）
PAIRS=( "$S/bench193.cj|$GST/bench193.cj|stage/bench193.cj"
        "$G/mb193.sh|$GG/mb193.sh|gate/mb193.sh"
        "$G/mb193judge.py|$GG/mb193judge.py|gate/mb193judge.py"
        "$G/teeth193.sh|$GG/teeth193.sh|gate/teeth193.sh"
        "$G/order191.sh|$GG/order191.sh|gate/order191.sh" )
NPAIR=${#PAIRS[@]}
NOK=0
for pr in "${PAIRS[@]}"; do
  IFS='|' read -r bp rp nm <<<"$pr"
  [ -s "$bp" ] || { miss="$miss 缺台架件 $bp（坑 536）"; continue; }
  [ -s "$rp" ] || { miss="$miss 缺仓内件 $rp（坑 536）⇒ 本批交付没入仓"; continue; }
  bs=$(sha12_of "$bp"); rs=$(sha12_of "$rp")
  if cmp -s "$bp" "$rp"; then
    NOK=$((NOK + 1))
  else
    miss="$miss $nm 台架($bs)≠仓内($rs)（尺=cmp -s，sha256-12 双侧现取）⇒ 跑的不是入仓件（坑 542）"
  fi
  say "  [$nm] 台架 sha12=$bs 仓内 sha12=$rs cmp=$(cmp "$bp" "$rp" >/dev/null 2>&1 && echo SAME || echo DIFF)"
done
say "  同字节对数（尺=cmp -s 实测）$NOK/$NPAIR（数组长度实测，勿写死，坑 648①）"
[ "$NOK" = "$NPAIR" ] || miss="$miss 台架↔仓内 $NOK/$NPAIR 同字节 ⇒ §3 未闭合"

# ============================================================================
say "== 4) mb193 / teeth193 判定串只读现盘（不重跑；尺=整行锚定 grep -c，命中数各须恰为 1）=="
ML=$O/mb193.log; TL3=$O/teeth193.log; RUNL=$O/mb193.run.log
for f in "$ML" "$TL3" "$RUNL"; do [ -s "$f" ] || die "缺现盘证据件 $f（坑 536）⇒ §4 没有验收对象"; done
m1=$(grep -cE '^MB193: OK' "$ML")
[ "$m1" = 1 ] || miss="$miss mb193.log '^MB193: OK' 命中 $m1 ≠ 1 ⇒ 微基准判定行没落盘或被截（坑 561）"
m2=$(grep -cE '^闸门：上界 .* ⇒ 本批不动数据面（红线① 前提不成立）$' "$ML")
[ "$m2" = 1 ] || miss="$miss mb193.log 闸门判定行命中 $m2 ≠ 1 ⇒ 红线① 定案串不在盘（BRE 括号是字面量，坑 646）"
NARM193=$(grep -c '^arm=' "$RUNL")   # 尺子实印逐臂行数现取（mb193.sh:68 同尺）
[ "$NARM193" = 30 ] || miss="$miss mb193.run.log '^arm=' 实测 $NARM193 ≠ 30（六臂×5 轮，尺=grep -c）⇒ 六臂没跑齐"
m3=$(grep -cE "^逐臂行数（尺子实印，出处 mb193\.run\.log）$NARM193 期望 6×5=$NARM193" "$ML")
[ "$m3" = 1 ] || miss="$miss mb193.log 逐臂行数行（含现取值 $NARM193）命中 $m3 ≠ 1 ⇒ 日志与 run 读数不同批或文案变了（坑 655）"
# teeth193 判定行实测以 '[TEETH] ' 前缀起头（teeth193.sh:39 say() 自带前缀）——工单原文写的 '^TEETH193: OK 臂数 5'
# 在现盘上是该行的**尾段**；本腿按整行锚定钉全形，并在两处各抽一次臂数交叉（坑 646：先核对实印再钉串）。
t1=$(grep -cE '^\[TEETH\] TEETH193: OK 臂数 [0-9]+' "$TL3")
[ "$t1" = 1 ] || miss="$miss teeth193.log '^TEETH193: OK 臂数 N'（含 [TEETH] 前缀实测形）命中 $t1 ≠ 1"
V3=$(sed -nE 's/^\[TEETH\] TEETH193: OK 臂数 ([0-9]+)｜.*/\1/p' "$TL3" | head -1)
A3=$(sed -nE 's/^\[TEETH\] 臂账（for 列表实测计数）：臂数 ([0-9]+)｜.*/\1/p' "$TL3" | head -1)
N3DRV=$(tr ' ' '\n' <<<"$(sed -n 's/^ARMS="\(.*\)"/\1/p' "$G/teeth193.sh" | head -1)" | grep -c .)   # 驱动臂表现取（teeth193.sh:124）
[ "$N3DRV" -gt 0 ] || miss="$miss 从 $G/teeth193.sh 数不出 ARMS 臂（抽取式失效，坑 646）"
case "${V3:-x}${A3:-x}" in ''|*[!0-9]*)
  miss="$miss teeth193 臂数两路抽取失败（判定行[$V3] 臂账行[$A3]）⇒ 汇总行形状变了（坑 646）";; *)
  [ "$V3" = "$A3" ] && [ "$V3" -gt 0 ] \
    || miss="$miss teeth193 臂数不交叉：判定行 $V3 ≠ 臂账行 $A3（两把尺同数才许记）"
  [ -z "${V3:-}" ] || [ "$V3" = "$N3DRV" ] \
    || miss="$miss teeth193 臂数 $V3 ≠ 驱动 ARMS 实测 $N3DRV ⇒ 尺子改过没重跑（坑 499）";;
esac
# 新鲜度：判定痕必须晚于尺子（坑 499）
[ "$ML" -nt "$S/bench193.cj" ] || miss="$miss mb193.log 不比尺子件 bench193.cj 新 ⇒ 尺子改过没重跑（坑 499）"
[ "$ML" -nt "$G/mb193judge.py" ] || miss="$miss mb193.log 不比判定尺 mb193judge.py 新 ⇒ 判定尺改过没重跑（坑 499）"
[ "$TL3" -nt "$G/teeth193.sh" ] || miss="$miss teeth193.log 不比 teeth193.sh 新 ⇒ 反证腿改过没重跑（坑 499）"
say "  §4 现盘账（命中数现取）：MB193 OK=$m1 闸门串=$m2 逐臂串=$m3（run 实印 $NARM193 行）TEETH193 判定=$t1 臂数 判定行$V3/臂账$A3/驱动$N3DRV"

# ============================================================================
if [ -n "$miss" ]; then
  say "STEP193 ABORT：前置未就绪 ⇒$miss"
  say "  未执行全量套跑，不得记绿（坑 499/649）"
  exit 1
fi
say "  前置点名通过（改动集 $NCHG 件零 src/verify｜三账 ${LOCK_GOT}/${TLOCK_GOT}/${LD_GOT} 零动｜三面 sha 不换｜面树 $VFILES 件在起点后漂动 $VDRIFT 件且指纹盘 $VST｜order191 ${ON:-?} 臂自洽且=驱动 $NDRV｜牙串 $TEN 条 sha=$TE_SHA｜$NPAIR 对同字节｜§4 串全命中）"
run "test -w $O" || die "$O zen 侧不可写（坑 541）⇒ §5 套跑会 Permission denied"

# ---- WANT_FULL 基数现取（口径抄 step192.sh:136-149；对照件 = 批 189 收盘的 g0 读数）----
say "== 前置b) 全量基数现取（尺=整行锚定 sed 于 g0 对照件）=="
G0P=$O/g0.log.pre193
if [ ! -s "$G0P" ]; then
  # 批 190 开工起点 = 现盘 $O/g0.log（step192 批 189 腿 18:19–18:24 实印）。先验它是三轮全绿，
  # 再按坑 528 **只建不改**地固化成 pre193 锚；不满足三轮全绿 ⇒ FATAL，不许另编基数。
  [ -s "$O/g0.log" ] || die "既无 $G0P 又无 $O/g0.log ⇒ 面零增减的对照断了（坑 536），不许凭空记基数"
  FR0=$(grep -cE '^round[0-9]+ rc=0 exc=0 pass=[0-9]+ fail=0 [0-9]{2}:[0-9]{2}:[0-9]{2}$' "$O/g0.log")
  [ "$FR0" = 3 ] || die "现盘 g0.log 合格实印行 $FR0 ≠ 3（整行锚定）⇒ 对照侧不是三轮全绿，本腿拒绝采信"
  if [ ! -e "$G0P" ]; then cp -p "$O/g0.log" "$G0P"; say "  固化起点 $O/g0.log -> $G0P（坑 528 只建不改）"; fi
fi
FR=$(grep -cE '^round[0-9]+ rc=0 exc=0 pass=[0-9]+ fail=0 [0-9]{2}:[0-9]{2}:[0-9]{2}$' "$G0P")
[ "$FR" = 3 ] || die "$(basename "$G0P") 合格实印行 $FR ≠ 3（整行锚定）⇒ 对照侧不是三轮全绿"
FULL_BASE=$(sed -nE 's/^round1 rc=0 exc=0 pass=([0-9]+) fail=0 .*$/\1/p' "$G0P" | head -1)
case "${FULL_BASE:-x}" in ''|*[!0-9]*) die "从 $(basename "$G0P") 抽不出 round1 pass 数（抽取式与实印不同源，坑 646）";; esac
[ "$(sed -nE 's/^round[0-9]+ rc=0 exc=0 pass=([0-9]+) fail=0 .*$/\1/p' "$G0P" | sort -u | wc -l)" = 1 ] \
  || die "$(basename "$G0P") 三轮 pass 数不唯一 ⇒ 对照侧本身不自洽"
WANT_FULL=$((FULL_BASE + PLUS))
[ "$WANT_FULL" = "$EXPECT_FULL" ] || say "  WARN 现取基数 $FULL_BASE + 净增 $PLUS = $WANT_FULL ≠ 期望常量 $EXPECT_FULL（AGENTS 批 188 基线）⇒ 判定仍用现取值，先核对照件"
say "  全量基数现取（出处 $G0P，尺=整行锚定 sed round1）：round1..3 pass=$FULL_BASE，净增 $PLUS（批 190 面零增减）⇒ WANT_FULL=$WANT_FULL"

# ============================================================================
say "== 5) 全量三轮（run_gate.sh g0 内部经 runuser 切 zen 跑测，坑 468/475；期望 pass=$WANT_FULL/轮）=="
# 防串味 + 坑 528：与 pre193 锚不同值的现成 g0.log 先摘走；同值的留给 g0 腿原位重写（内容可复现）。
if [ -f "$O/g0.log" ] && ! cmp -s "$O/g0.log" "$G0P"; then
  tgt="$O/g0.log.193pre"; [ -e "$tgt" ] && tgt="$O/g0.log.193pre.$(date +%H%M%S)"
  mv "$O/g0.log" "$tgt"; say "  摘走开工前读数 -> $(basename "$tgt")（不覆盖锚，坑 528）"
fi
bash "$G/run_gate.sh" g0 2>&1 | tee -a "$LOG" | tail -8; rc0=${PIPESTATUS[0]}
[ "$rc0" = 0 ] || die "run_gate.sh g0 退出码 $rc0 ⇒ 不许拿旧读数判绿（坑 499）"
[ -s "$O/g0.log" ] || die "g0 退出码 0 但 $O/g0.log 缺失/零字节（坑 536）"
bad=$(grep -cE "^round[0-9]+ rc=0 exc=0 pass=$WANT_FULL fail=0 [0-9]{2}:[0-9]{2}:[0-9]{2}$" "$O/g0.log")
PASSGOT=$(sed -nE 's/^round[0-9]+ rc=0 exc=0 pass=([0-9]+) fail=0 .*$/\1/p' "$O/g0.log" | head -1)
UNIQP=$(sed -nE 's/^round[0-9]+ rc=0 exc=0 pass=([0-9]+) fail=0 .*$/\1/p' "$O/g0.log" | sort -u | wc -l)
[ "$bad" = 3 ] || miss="$miss 全量合格轮 $bad/3 ≠ 3（整行锚定，pass 期望 $WANT_FULL 现取）"
[ "${PASSGOT:-x}" = "$WANT_FULL" ] || miss="$miss 全量实印 pass=${PASSGOT:-取不到} ≠ 现取期望 $WANT_FULL（基数 $FULL_BASE + 净增 $PLUS）"
[ "$UNIQP" = 1 ] || miss="$miss 本轮 g0 三轮 pass 数不唯一（$UNIQP 个值）⇒ 面数自己在漂（坑 648②）"
say "  全量三轮账（尺=整行锚定 sed/grep -cE 于 $O/g0.log 现取）：合格 $bad/3，实印 pass=${PASSGOT:-?}/轮，唯一值 $UNIQP 个"
chown zen:zen "$O/step193"*.log "$O/step193.rid" "$O/g0.log" "$O/g0_r"*.log "$O/g0.log.pre193" "$O/g0.log.193pre"* "$O/faces.pre193.txt" "$O/faces.step193.now" 2>/dev/null

# ============================================================================
say "== 6) 单面冒烟三轮（VERIFY_ONLY=190A；本批面未动 ⇒ 此腿只证「现树跑测仍绿」）=="
FACE190=${FACE_PATHS[2]}
N190CHK=$(grep -c 'check("190 ' "$FACE190")   # 恒等式右端现取（尺=grep -c 'check("190 '）
[ "$N190CHK" = "$WANT190" ] || miss="$miss 190A 判据数现取 $N190CHK ≠ 锚 $WANT190 ⇒ §1 的 sha 没漂但计数尺漂了（坑 655 三把尺）"
for r in 1 2 3; do
  out=$(run "cd $VFACEROOT && VERIFY_ONLY=190A timeout 300 ./target/release/bin/main 2>&1")
  pl=$(grep -E '^pass=' <<<"$out" | tail -1)
  rs=$(grep -E '^RESULT' <<<"$out" | tail -1)
  p1=$(sed -nE 's/^pass=([0-9]+) fail=([0-9]+)$/\1/p' <<<"$pl"); f1=$(sed -nE 's/^pass=([0-9]+) fail=([0-9]+)$/\2/p' <<<"$pl")
  case "${p1:-x}${f1:-x}" in ''|*[!0-9]*) miss="$miss 冒烟第 $r 轮 pass/fail 抽取失败（[$pl]）⇒ 跑测输出形变了（坑 646）"; continue;; esac
  say "  smoke$r（尺=VERIFY_ONLY=190A 现跑实印）$pl $rs 恒等式 pass+fail=$((p1 + f1)) 判据数 $N190CHK"
  { [ "$f1" = 0 ] && [ "$((p1 + f1))" = "$N190CHK" ] && grep -q 'PASS' <<<"$rs"; } \
    || miss="$miss 190A 冒烟第 $r 轮不是 fail=0 且 pass+fail==$N190CHK（实得 [$pl] [$rs]）"
done

# ============================================================================
[ -z "$miss" ] || { say "STEP193: NEEDS-LOOK rid=$RID 后置未闭合 ⇒$miss"; exit 1; }
say "STEP193: OK 改动集现取 $NCHG 件（src/verify 零改）｜三账 $LOCK_GOT/$TLOCK_GOT/$LD_GOT 零动｜三面 sha 不换 ${FACE_GOT[0]}/${FACE_GOT[1]}/${FACE_GOT[2]}｜面树 $VFILES 件（尺=find *.cj|wc -l）起点后漂动 $VDRIFT 件、指纹盘锚 $(grep -c . "$VFP") 件 cmp=$VST｜order191 ${ON} 臂 ${ON}/${OP}/${OF} 牙串 ${TEN} 条 $TE_SHA｜$NPAIR 对同字节｜mb193 逐臂 $NARM193 + teeth193 臂 $V3 串命中｜全量三轮 pass=$PASSGOT/轮 fail=0（基数现取 $FULL_BASE+净增 $PLUS）"
grep -q '^STEP193: ' "$LOG" || { echo "FATAL 判定行没落盘（坑 179③：tee 异步刷盘可致消费端读到半截）LOG=$LOG"; exit 1; }
DONE=1
echo done
