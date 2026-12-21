#!/bin/bash
# NC188 反向对照（批 185 / #166）：三条新哨兵（R2 边权棘轮 / R3 S_ipc / S_lockdial）各跑三臂
#   恒等（真树 ⇒ 绿）/ 注入（真加料 ⇒ 必须红且红集合 == 我方独立推导）/ 诱饵（同样字面量只在注释或串里 ⇒ 不许红）。
#
# 与 NC187 的差别就是本批判据的性质：NC187 反证的是"面里的判据有没有牙"，NC188 反证的是
#   **门禁采集口径（先剥离再匹配）有没有牙**——所以每条臂都带"注入区段 raw 命中 > 0 且剥离后 == 0"的
#   假绿自证（坑 628③），只断言"计数掉回基线"不算证完。
#
# 纪律：坑 435/563 开头等套跑腿（busy 按进程组排自己人，坑 586）；坑 489 绿必须带牙 ⇒
#   这里"N 条臂全过"要过三关：F==0、P+F==N、N 恰等于预期臂数（少了臂就是有人删了臂还报绿）；
#   坑 542 台架与仓内件逐字节一致；坑 536 零字节读数 FATAL；坑 561/580 判定行 tee 落盘；
#   坑 620/489 注入只动 cp -al 副本 ⇒ 收尾核 `git status --porcelain src` 的改动集
#   **恰等于本批自己那件**（放行清单从 diff 现取，不写死上一批的件名，坑 631 同族）。
set -u
export LC_ALL=C
G=${G:-/home/zen/cjtmp/gate}
REPO=${REPO:-/home/zen/MiaoMeng/miaomeng}
O=$G/out
LOG=$O/nc188.log
WANT_ARMS=${WANT_ARMS:-10}      # 3 哨兵 × 3 臂 + 真树零改动自证
WORK=${WORK:-$G/work188}
run(){ runuser -u zen -- bash -c "$1"; }

# 判定行必须落盘（坑 561/580）：**每条**判定/中止行都同步 tee 进 $LOG，绝不用裸 echo。
#   第一版就是裸 echo "NC188: OK" ⇒ 只进终端，step188 的 `grep '^NC188: OK' $O/nc188.log`
#   前置永远是假，本腿自己把自己闸死（下面的 die/fail 就是为了不再手抄 tee）。
#   也不用 `exec > >(tee "$LOG")`：进程替换里的 tee 是异步的，脚本 exit 时可能尚未刷完盘，
#   而本件紧接着就要 grep $LOG ⇒ 读到半截日志就是假红；管道 tee 是同步的。
mkdir -p "$O"; : > "$LOG"
say(){ printf '%s\n' "$*" | tee -a "$LOG"; }
die(){ say "FATAL $*"; exit 1; }
fail(){ say "$*"; exit 1; }

MYPG=$(ps -o pgid= -p $$ | tr -d ' ')
[ "$(id -u)" = 0 ] || die "本件自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"
exec 9>/tmp/nc188.lock
flock -n 9 || die "已有另一条 nc188 持锁 ⇒ 坑 435 不许并发"
busy(){ local p g; for p in $(pgrep -f "$1"); do g=$(ps -o pgid= -p "$p" 2>/dev/null | tr -d ' '); [ -z "$g" ] && continue; [ "$g" = "$MYPG" ] && continue; return 0; done; return 1; }
while busy 'run_gate\.sh g0$' || busy 'step[0-9]+[a-z]*\.sh$' || busy 'chain1[0-9][0-9]perf\.sh$' \
   || busy 'load1[0-9a-z]*\.sh$' || busy 'quiet1[0-9]+\.sh$'; do
  say "  仍在等套跑/入树腿退出（坑 435/563）$(date +%T)"; sleep 15
done

# ---- 前置：件齐 + 台架↔仓内逐字节一致（坑 542）----
for f in nc188.py gate.py judge.py lex_strip.py facts_guard.py; do
  [ -s "$G/$f" ] || die "缺台架件 $G/$f（坑 536）"
  [ -s "$REPO/tools/refactor-gate/gate/$f" ] || die "缺仓内件 $f（坑 542）"
  cmp -s "$G/$f" "$REPO/tools/refactor-gate/gate/$f" \
    || die "$f 台架与仓内不一致（坑 542）⇒ 先定谁是对的再跑"
done
[ -s "$O/baseline.json" ] || die "缺 $O/baseline.json ⇒ 哨兵没有基线可比"
# 采集件只当"本批重采留下的凭证"，真正判定输入是 nc188.py 现场采的那份。
# 坑 631：写死上一批的件名（原 facts.188.ld3.json）会在改树后把臂账悄悄换掉，
#   所以这里既核件在、也核它**和现树同批**（facts_guard 不一致即非零退出 ⇒ die）。
FACTS=${FACTS:-$O/facts.191.ld.json}
[ -s "$FACTS" ] || die "缺 $FACTS（当前尺子的采集件）"
# 管道尾的 rc 是 tee 的（本轮实测：FATAL 落在日志第 1 行，腿照样印 NC188: OK）⇒ 取 PIPESTATUS[0]，
#   与 nc191.sh 同口径（坑 691 同族；上文"不一致即非零退出 ⇒ die"这句在改之前是假话）。
run "cd $G && python3 facts_guard.py $REPO $FACTS" 2>&1 | tee -a "$LOG"
[ "${PIPESTATUS[0]}" = 0 ] || die "采集件与现树不同批（坑 631，退出码现取而非管道尾 rc）⇒ 先重采，或同行前缀赋值 FACTS= 传现批采集件再跑本件"

# 放行清单：批内正在改的那件产品文件本来就是 dirty 的，不区分就会把"注入污染"和
# "本批自己的改动"混成一条 FAIL。清单从**本批 src 改动集**现取，不写死批号那件（坑 631
# 同族：批 186 写死 ssh.cj，批 187 改的是 tunnel.cj ⇒ 照抄上一批就把好腿判红）；
# ALLOW_DIRTY 仍可显式覆盖。改动集本身由 step190 ① 钉成"恰为本批那一件"。
ALLOW=${ALLOW_DIRTY:-$(git -C "$REPO" diff --name-only HEAD -- src | paste -sd, -)}

say "== NC188 三臂反向对照 $(date +%T) =="
run "cd $G && ALLOW_DIRTY='$ALLOW' python3 nc188.py $O $O/baseline.json $WORK" 2>&1 | tee -a "$LOG"
rc=${PIPESTATUS[0]}
[ -s "$LOG" ] || die "$LOG 零字节（坑 536）"

line=$(grep -oE '^臂数 [0-9]+ 通过 [0-9]+ 失败 [0-9]+' "$LOG" | tail -1)
[ -n "$line" ] || fail "NC188: FAIL 没打印臂数汇总（判定行缺失 = 没跑完）"
N=$(awk '{print $2}' <<<"$line"); P=$(awk '{print $4}' <<<"$line"); F=$(awk '{print $6}' <<<"$line")
BAD=$(grep -c '^\[BAD\]' "$LOG")
[ "$N" = "$WANT_ARMS" ] || fail "NC188: FAIL 臂数 $N ≠ 期望 $WANT_ARMS ⇒ 有人删/加了臂却没同步本件"
[ "$BAD" = 0 ] && [ "$F" = 0 ] && [ "$((P + F))" = "$N" ] && [ "$P" = "$N" ] && [ "$rc" = 0 ] \
  || fail "NC188: FAIL 臂数 $N 通过 $P 失败 $F BAD行 $BAD rc=$rc（恒等式 P+F==N 也一并核）"

# ---- 收尾自证：真树没被写（注入只该落在 cp -al 副本）----
# ALLOW 取自上面同一处派生（两把尺同源，否则臂内放行与臂外复核会各说各话）。
ch=
ch=$(git -C "$REPO" status --porcelain src | awk '{print $2}')
bad=
while IFS= read -r f; do
  [ -z "$f" ] && continue
  case ",$ALLOW," in *",$f,"*) ;; *) bad="$bad $f";; esac
done <<< "$ch"
[ -n "$ALLOW" ] && say "  ALLOW_DIRTY 放行：$ALLOW"
[ -z "$bad" ] || fail "NC188: FAIL 注入污染了产品树 src（坑 489/620）：$bad"

chown zen:zen "$LOG" 2>/dev/null
say "NC188: OK 三哨兵×三臂 $P/$N 全过，红集合与独立推导双向核对通过，真树 src 改动集 == 放行清单"
exit 0
