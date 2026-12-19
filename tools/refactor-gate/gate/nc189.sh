#!/bin/bash
# NC189 反向对照（批 186 / #170）：ssh.cj 持锁跨网络拨号处置的六臂（分工详见 nc189.py 头注）。
#   A 恒等 / B 回退（拿 HEAD 的改前件整件覆盖）/ C 注释诱饵 / D 加锁回搬 / E·F 基线账两向。
#
# 与 NC188 的分工：NC188 证的是**哨兵本身有没有牙**，NC189 证的是**本批这次处置的账对不对**——
#   挂账 #170 要求同步的两件事在这里变成判定：改前形状必须判红（尺子还认得它）、
#   改后现树必须判绿且出「须重定基线」NOTE（别把修好的东西继续挂账）。
#
# 纪律：坑 435/563 开头等套跑腿（busy 按进程组排自己人，坑 586）；坑 489 绿必须带牙 ⇒
#   这里"N 条臂全过"要过三关：F==0、P+F==N、N 恰等于预期臂数（少了臂就是有人删了臂还报绿）；
#   坑 542 台架与仓内件逐字节一致；坑 536 零字节读数 FATAL；坑 561/580 判定行 tee 落盘；
#   坑 620/489 注入只动 cp -al 副本 ⇒ 收尾核 git status --porcelain src 为空。
set -u
export LC_ALL=C
G=${G:-/home/zen/cjtmp/gate}
REPO=${REPO:-/home/zen/MiaoMeng/miaomeng}
O=$G/out
LOG=$O/nc189.log
WANT_ARMS=${WANT_ARMS:-6}       # A 恒等 / B 回退 / C 诱饵 / D 加锁回搬 / E·F 基线账两向
WORK=${WORK:-$G/work189}
run(){ runuser -u zen -- bash -c "$1"; }

# 判定行必须落盘（坑 561/580）：**每条**判定/中止行都同步 tee 进 $LOG，绝不用裸 echo。
#   NC188 第一版就是裸 echo "NC188: OK" ⇒ 只进终端，step188 的 `grep '^NC188: OK' $O/nc188.log`
#   前置永远是假，本腿自己把自己闸死（下面的 die/fail 就是为了不再手抄 tee）。
#   也不用 `exec > >(tee "$LOG")`：进程替换里的 tee 是异步的，脚本 exit 时可能尚未刷完盘，
#   而本件紧接着就要 grep $LOG ⇒ 读到半截日志就是假红；管道 tee 是同步的。
mkdir -p "$O"; : > "$LOG"
say(){ printf '%s\n' "$*" | tee -a "$LOG"; }
die(){ say "FATAL $*"; exit 1; }
fail(){ say "$*"; exit 1; }

MYPG=$(ps -o pgid= -p $$ | tr -d ' ')
[ "$(id -u)" = 0 ] || die "本件自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"
exec 9>/tmp/nc189.lock
flock -n 9 || die "已有另一条 nc189 持锁 ⇒ 坑 435 不许并发"
busy(){ local p g; for p in $(pgrep -f "$1"); do g=$(ps -o pgid= -p "$p" 2>/dev/null | tr -d ' '); [ -z "$g" ] && continue; [ "$g" = "$MYPG" ] && continue; return 0; done; return 1; }
while busy 'run_gate\.sh g0$' || busy 'step[0-9]+[a-z]*\.sh$' || busy 'chain1[0-9][0-9]perf\.sh$' \
   || busy 'load1[0-9a-z]*\.sh$' || busy 'quiet1[0-9]+\.sh$'; do
  say "  仍在等套跑/入树腿退出（坑 435/563）$(date +%T)"; sleep 15
done

# ---- 前置：件齐 + 台架↔仓内逐字节一致（坑 542）----
for f in nc189.py gate.py judge.py lex_strip.py facts_guard.py; do
  [ -s "$G/$f" ] || die "缺台架件 $G/$f（坑 536）"
  [ -s "$REPO/tools/refactor-gate/gate/$f" ] || die "缺仓内件 $f（坑 542）"
  cmp -s "$G/$f" "$REPO/tools/refactor-gate/gate/$f" \
    || die "$f 台架与仓内不一致（坑 542）⇒ 先定谁是对的再跑"
done
[ -s "$O/baseline.json" ] || die "缺 $O/baseline.json ⇒ 哨兵没有基线可比"
# 采集件既是 E/F 两臂的对照物，也是 nc189.py 派生期望值（站点类数 / 单文件锁数）的来源。
# 坑 631：写死上一批的件名（原 facts.188.ld3.json）会在改树后把臂账悄悄换掉，
#   所以这里既核件在、也核它**和现树同批**（facts_guard 不一致即非零退出 ⇒ die）。
FACTS=${FACTS:-$O/facts.189.ld.json}
[ -s "$FACTS" ] || die "缺 $FACTS（当前尺子的采集件）"
[ -s "$O/baseline.json.pre189" ] || die "缺旧基线 $O/baseline.json.pre189 ⇒ F 臂没有对照物"
[ -s "$O/facts.188.ld3.json" ] || die "缺改前采集件 $O/facts.188.ld3.json ⇒ E 臂没有对照物"
run "cd $G && python3 facts_guard.py $REPO $FACTS" 2>&1 | tee -a "$LOG" \
  || die "采集件与现树不同批（坑 631）⇒ 先重采再跑本件"

say "== NC189 六臂反向对照 $(date +%T) =="
run "cd $G && ALLOW_DIRTY='${ALLOW_DIRTY:-}' python3 nc189.py $O $O/baseline.json $WORK" 2>&1 | tee -a "$LOG"
rc=${PIPESTATUS[0]}
[ -s "$LOG" ] || die "$LOG 零字节（坑 536）"

line=$(grep -oE '^臂数 [0-9]+ 通过 [0-9]+ 失败 [0-9]+' "$LOG" | tail -1)
[ -n "$line" ] || fail "NC189: FAIL 没打印臂数汇总（判定行缺失 = 没跑完）"
N=$(awk '{print $2}' <<<"$line"); P=$(awk '{print $4}' <<<"$line"); F=$(awk '{print $6}' <<<"$line")
BAD=$(grep -c '^\[BAD\]' "$LOG")
[ "$N" = "$WANT_ARMS" ] || fail "NC189: FAIL 臂数 $N ≠ 期望 $WANT_ARMS ⇒ 有人删/加了臂却没同步本件"
[ "$BAD" = 0 ] && [ "$F" = 0 ] && [ "$((P + F))" = "$N" ] && [ "$P" = "$N" ] && [ "$rc" = 0 ] \
  || fail "NC189: FAIL 臂数 $N 通过 $P 失败 $F BAD行 $BAD rc=$rc（恒等式 P+F==N 也一并核）"

# ---- 收尾自证：真树没被写（注入只该落在 cp -al 副本）----
# 允许清单：批内正在改的那件产品文件本来就是 dirty 的（#170 起本批改 src），
# 不区分就会把"注入污染"和"本批自己的改动"混成一条 FAIL。默认空 ⇒ 口径同批 185。
ALLOW=${ALLOW_DIRTY:-}
ch=
ch=$(git -C "$REPO" status --porcelain src | awk '{print $2}')
bad=
while IFS= read -r f; do
  [ -z "$f" ] && continue
  case ",$ALLOW," in *",$f,"*) ;; *) bad="$bad $f";; esac
done <<< "$ch"
[ -n "$ALLOW" ] && say "  ALLOW_DIRTY 放行：$ALLOW"
[ -z "$bad" ] || fail "NC189: FAIL 注入污染了产品树 src（坑 489/620）：$bad"

chown zen:zen "$LOG" 2>/dev/null
say "NC189: OK 六臂 $P/$N 全过（回退即红 / 诱饵不红 / 加锁回搬点名 / 基线账两向），真树改动集 == ALLOW_DIRTY"
exit 0
