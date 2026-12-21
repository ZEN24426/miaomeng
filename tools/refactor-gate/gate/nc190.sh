#!/bin/bash
# NC190 反向对照（批 187 / #106）：tunnel.cj matchRules 持锁拨号处置的六臂（分工详见 nc190.py 头注）。
#   A 恒等 / B 回退（拿 HEAD 的改前件整件覆盖）/ C 注释诱饵 / D 换锁照样红 / E·F 基线账两向。
#
# 与 teeth189a / NC188 的分工：teeth189a 证**行为面 189A 有没有牙**（改前形状下必须红），
#   NC188 证**哨兵本身有没有牙**，本件证**本批这次处置的账对不对**——挂账 #106 要求同步的两件事
#   在这里变成判定：改前形状必须判红（尺子还认得它）、改后现树必须判绿且出「须重定基线」NOTE。
#   本批把残站清零，所以额外核一条：空账不等于恒绿（B/D 两臂负责证明它有牙）。
#
# 纪律：坑 435/563 开头等套跑/入树腿，且**必须等 teeth*.sh 退出**——反证腿会把产品树临时退回改前形状，
#   在那窗口里采到的"现树账"是别人的对照态（本件所有期望值都从现树派生，窗口内跑=假绿）；
#   坑 489 绿必须带牙 ⇒ 三关：F==0、P+F==N、N 恰等于预期臂数；
#   坑 542 台架与仓内件逐字节一致；坑 536 零字节读数 FATAL；坑 561/580 判定行 tee 落盘；
#   坑 620/489 注入只动 cp -al 副本 ⇒ 收尾核 git status --porcelain src 只含本批改的那件。
set -u
export LC_ALL=C
G=${G:-/home/zen/cjtmp/gate}
REPO=${REPO:-/home/zen/MiaoMeng/miaomeng}
O=$G/out
LOG=$O/nc190.log
WANT_ARMS=${WANT_ARMS:-6}       # A 恒等 / B 回退 / C 诱饵 / D 换锁 / E·F 基线账两向
WORK=${WORK:-$G/work190}
run(){ runuser -u zen -- bash -c "$1"; }

# 判定行必须落盘（坑 561/580）：**每条**判定/中止行都同步 tee 进 $LOG，绝不用裸 echo，
# 也不用 `exec > >(tee ...)`（进程替换异步，脚本 exit 时可能没刷完 ⇒ 紧接着 grep 读到半截就是假红）。
mkdir -p "$O"; : > "$LOG"
say(){ printf '%s\n' "$*" | tee -a "$LOG"; }
die(){ say "FATAL $*"; exit 1; }
fail(){ say "$*"; exit 1; }

MYPG=$(ps -o pgid= -p $$ | tr -d ' ')
[ "$(id -u)" = 0 ] || die "本件自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"
exec 9>/tmp/nc190.lock
flock -n 9 || die "已有另一条 nc190 持锁 ⇒ 坑 435 不许并发"
busy(){ local p g; for p in $(pgrep -f "$1"); do g=$(ps -o pgid= -p "$p" 2>/dev/null | tr -d ' '); [ -z "$g" ] && continue; [ "$g" = "$MYPG" ] && continue; return 0; done; return 1; }
while busy 'run_gate\.sh g0$' || busy 'step[0-9]+[a-z]*\.sh$' || busy 'chain1[0-9][0-9]perf\.sh$' \
   || busy 'load1[0-9a-z]*\.sh$' || busy 'quiet1[0-9]+\.sh$' || busy 'teeth[0-9]+[a-z]*\.sh$'; do
  say "  仍在等套跑/入树腿/改形状反证腿退出（坑 435/563）$(date +%T)"; sleep 15
done

# ---- 前置：件齐 + 台架↔仓内逐字节一致（坑 542）----
for f in nc190.py gate.py judge.py lex_strip.py facts_guard.py; do
  [ -s "$G/$f" ] || die "缺台架件 $G/$f（坑 536）"
  [ -s "$REPO/tools/refactor-gate/gate/$f" ] || die "缺仓内件 $f（坑 542）"
  cmp -s "$G/$f" "$REPO/tools/refactor-gate/gate/$f" \
    || die "$f 台架与仓内不一致（坑 542）⇒ 先定谁是对的再跑"
done
[ -s "$O/baseline.json" ] || die "缺 $O/baseline.json ⇒ 哨兵没有基线可比"
# 采集件既是 E/F 两臂的对照物，也是 nc190.py 派生期望值（站点类数 / 单文件锁数）的来源。
# 坑 631：写死上一批的件名会在改树后把臂账悄悄换掉，所以既核件在、也核它**和现树同批**。
FACTS=${FACTS:-$O/facts.191.ld.json}
[ -s "$FACTS" ] || die "缺 $FACTS（当前尺子的采集件，step190 §2 产出）"
[ -s "$O/baseline.json.pre190" ] || die "缺旧基线 $O/baseline.json.pre190 ⇒ F 臂没有对照物"
[ -s "$O/facts.189.ld.json" ] || die "缺改前采集件 $O/facts.189.ld.json ⇒ E 臂没有对照物"
run "cd $G && python3 facts_guard.py $REPO $FACTS" 2>&1 | tee -a "$LOG"
[ "${PIPESTATUS[0]}" = 0 ] || die "采集件与现树不同批（坑 631，退出码现取而非管道尾 rc；改前这里 `|| die` 挂在 tee 上，FATAL 印完腿照跑）⇒ 先重采，或同行前缀赋值 FACTS= 传现批采集件再跑本件"
# nc190.py 自己还有一个 FACTS_NEW（默认也是批 191 的件）⇒ 只传壳侧 FACTS 会让 python 拿旧件算 E/F 臂，
#   两套 facts 各走各的（坑 640 同族）。这里把壳侧的现批件透下去，除非调用方显式给了 FACTS_NEW。
export FACTS_NEW="${FACTS_NEW:-$FACTS}"

# 放行清单从**本批 src 改动集**现取（口径与 nc188.sh 一致，坑 631 同族：写死批 187 的
# tunnel.cj，下一批改别的件时这条尺会把合法改动当成注入污染）。ALLOW_DIRTY 可显式覆盖。
ALLOW=${ALLOW_DIRTY:-$(git -C "$REPO" diff --name-only HEAD -- src | paste -sd, -)}
say "== NC190 六臂反向对照 $(date +%T) =="
run "cd $G && ALLOW_DIRTY='$ALLOW' python3 nc190.py $O $O/baseline.json $WORK" 2>&1 | tee -a "$LOG"
rc=${PIPESTATUS[0]}
[ -s "$LOG" ] || die "$LOG 零字节（坑 536）"

line=$(grep -oE '^臂数 [0-9]+ 通过 [0-9]+ 失败 [0-9]+' "$LOG" | tail -1)
[ -n "$line" ] || fail "NC190: FAIL 没打印臂数汇总（判定行缺失 = 没跑完）"
N=$(awk '{print $2}' <<<"$line"); P=$(awk '{print $4}' <<<"$line"); F=$(awk '{print $6}' <<<"$line")
BAD=$(grep -c '^\[BAD\]' "$LOG")
[ "$N" = "$WANT_ARMS" ] || fail "NC190: FAIL 臂数 $N ≠ 期望 $WANT_ARMS ⇒ 有人删/加了臂却没同步本件"
[ "$BAD" = 0 ] && [ "$F" = 0 ] && [ "$((P + F))" = "$N" ] && [ "$P" = "$N" ] && [ "$rc" = 0 ] \
  || fail "NC190: FAIL 臂数 $N 通过 $P 失败 $F BAD行 $BAD rc=$rc（恒等式 P+F==N 也一并核）"

# ---- 收尾自证：真树没被写（注入只该落在 cp -al 副本）----
# ALLOW 用上面派生的那一份（臂内/臂外两把尺同源）：不区分就会把"注入污染"和"本批自己的改动"混成一条 FAIL。
bad=
while IFS= read -r f; do
  [ -z "$f" ] && continue
  case ",$ALLOW," in *",$f,"*) ;; *) bad="$bad $f";; esac
done <<< "$(git -C "$REPO" status --porcelain src | awk '{print $2}')"
[ -z "$bad" ] || fail "NC190: FAIL 注入污染了产品树 src（坑 489/620）：$bad（放行=$ALLOW）"

chown zen:zen "$LOG" 2>/dev/null
say "NC190: OK 六臂 $P/$N 全过（回退即红 / 诱饵不红 / 换锁照样红 / 基线账两向 1->0），真树改动集 == 放行清单"
exit 0
