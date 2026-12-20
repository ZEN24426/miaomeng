#!/bin/bash
# NC191 反向对照（批 188 / #174）：tunnel.cj「RuntimeSnapshot 骨架 + 六处出锁发布」的门禁侧六臂
#   （A 恒等 / B 锁内注入持锁拨号 / C 注释诱饵 / D 换锁绕过 / E 越界边 / F lines 归因，分工见 nc191.py 头注）。
#
# 与 teeth190a / NC188·NC190 的分工：teeth190a 证**行为面 190A 有没有牙**（删任一发布点必须红），
#   NC188/NC190 证**哨兵本身有没有牙**，本件证**本批这次处置的账对不对**——尤其那条最容易演的：
#   `lockdial_total` 本批是 **0 → 0 原地不动**，方向判据既不写"下降"也不写"上升"，只写"没动"，
#   而"没动"本身没有牙 ⇒ 必须由 B 臂在锁内现注入一处持锁拨号，证明这把尺认得新增（坑 638）。
#
# 纪律（沿用 nc190.sh，逐条都有代价在先）：
#   坑 435/563 必须等套跑/入树腿/改形状反证腿退出——teeth190a 会把 tunnel.cj 的某一行注掉，
#     在那窗口里采到的"现树账"是别人的对照态，而本件所有期望值都从现树派生 ⇒ 窗口内跑 = 全臂假绿；
#   坑 489 绿必须带牙 ⇒ 四关：F==0、P+F==N、N==期望臂数、rc==0；
#   坑 508 判定/中止行的退出码不得被管道吃掉 ⇒ 一律 PIPESTATUS，不用 `| tee || die`；
#   坑 542 台架与仓内件逐字节一致；坑 536 零字节读数 FATAL；坑 561/580 判定行 tee 落盘；
#   坑 611/631 采集件与现树同批（facts_guard 的 [GUARD] 行是本件与 close191 §2 的共同前提）；
#   票 24 F6 牙串清单 $O/nc191.teeth.txt 由本件**机器抽取**（不是手抄），close191 §2 再逐字回查。
set -u
export LC_ALL=C
G=${G:-/home/zen/cjtmp/gate}
REPO=${REPO:-/home/zen/MiaoMeng/miaomeng}
O=$G/out
LOG=$O/nc191.log
TE=$O/nc191.teeth.txt
WANT_ARMS=${WANT_ARMS:-6}
WORK=${WORK:-$G/work191}
run(){ runuser -u zen -- bash -c "$1"; }

mkdir -p "$O"; : > "$LOG"
say(){ printf '%s\n' "$*" | tee -a "$LOG"; }
die(){ say "FATAL $*"; exit 1; }
fail(){ say "$*"; exit 1; }

MYPG=$(ps -o pgid= -p $$ | tr -d ' ')
[ "$(id -u)" = 0 ] || die "本件自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"
exec 9>/tmp/nc191.lock
flock -n 9 || die "已有另一条 nc191 持锁 ⇒ 坑 435 不许并发"
# busy 只看"别的进程组里有没有在飞的腿"，自己的 pgid 必须排除（坑 586：本件的命令行会匹配到自己的
#   tee/pgrep 串，写漏这一条就是台架自己锁死自己）。
busy(){ local p g; for p in $(pgrep -f "$1"); do g=$(ps -o pgid= -p "$p" 2>/dev/null | tr -d ' '); [ -z "$g" ] && continue; [ "$g" = "$MYPG" ] && continue; return 0; done; return 1; }
while busy 'run_gate\.sh g0$' || busy 'step[0-9]+[a-z]*\.sh$' || busy 'chain1[0-9][0-9]perf\.sh$' \
   || busy 'load1[0-9a-z]*\.sh$' || busy 'quiet1[0-9]+\.sh$' || busy 'teeth[0-9]+[a-z]*\.sh$' \
   || busy 'order191\.sh$'; do
  say "  仍在等套跑/入树腿/改形状反证腿/顺序哨兵退出（坑 435/563，#179⑤ 补 order191）$(date +%T)"; sleep 15
done

# ---- 前置：件齐 + 台架↔仓内逐字节一致（坑 542）----
for f in nc191.py gate.py judge.py lex_strip.py facts_guard.py; do
  [ -s "$G/$f" ] || die "缺台架件 $G/$f（坑 536）"
  [ -s "$REPO/tools/refactor-gate/gate/$f" ] || die "缺仓内件 $f（坑 542）"
  cmp -s "$G/$f" "$REPO/tools/refactor-gate/gate/$f" \
    || die "$f 台架与仓内不一致（坑 542）⇒ 先定谁是对的再跑"
done
[ -s "$O/baseline.json" ] || die "缺 $O/baseline.json ⇒ 哨兵没有基线可比（本件全部期望值从它派生，坑 631）"
FACTS=${FACTS:-$O/facts.191.ld.json}
[ -s "$FACTS" ] || die "缺 $FACTS（当前尺子的现树采集件，step191 ④ 产出）"
# 同批闸（坑 631）：臂账要跟"这把尺现在的读数"相减，采错树就会出现"红的是本批已消除的站点"这种假账。
run "cd $G && python3 facts_guard.py $REPO $FACTS" 2>&1 | tee -a "$LOG"
[ "${PIPESTATUS[0]}" = 0 ] || die "采集件 $FACTS 与现树不同批（坑 631，退出码现取而非管道尾）⇒ 先重采再跑本件"
grep -q '^\[GUARD\]' "$LOG" || die "日志里没有 [GUARD] 行 ⇒ 同批闸只是「看起来跑了」（坑 489 的自证要看得见形状）"

say "== NC191 六臂反向对照 $(date +%T) =="
run "cd $G && python3 nc191.py $O $O/baseline.json $WORK" 2>&1 | tee -a "$LOG"
rc=${PIPESTATUS[0]}
[ -s "$LOG" ] || die "$LOG 零字节（坑 536）"

line=$(grep -oE '^臂数 [0-9]+ 通过 [0-9]+ 失败 [0-9]+' "$LOG" | tail -1)
[ -n "$line" ] || fail "NC191: FAIL 没打印臂数汇总（判定行缺失 = 没跑完，不是跑绿了）"
N=$(awk '{print $2}' <<<"$line"); P=$(awk '{print $4}' <<<"$line"); F=$(awk '{print $6}' <<<"$line")
BAD=$(grep -c '^\[BAD' "$LOG")
[ "$N" = "$WANT_ARMS" ] || fail "NC191: FAIL 臂数 $N ≠ 期望 $WANT_ARMS ⇒ 有人删/加了臂却没同步本件"
[ "$BAD" = 0 ] && [ "$F" = 0 ] && [ "$((P + F))" = "$N" ] && [ "$P" = "$N" ] && [ "$rc" = 0 ] \
  || fail "NC191: FAIL 臂数 $N 通过 $P 失败 $F BAD行 $BAD rc=$rc（恒等式 P+F==N 也一并核）"

# ---- 收尾自证：真树没被写（注入只该落在 cp -al 副本，坑 489/620）----
# 放行清单从本批 src 改动集现取（不写死 tunnel.cj，否则下批改别的件时这把尺会把合法改动当污染）。
ALLOW=${ALLOW_DIRTY:-$(git -C "$REPO" diff --name-only HEAD -- src | paste -sd, -)}
bad=
while IFS= read -r f; do
  [ -z "$f" ] && continue
  case ",$ALLOW," in *",$f,"*) ;; *) bad="$bad $f";; esac
done <<< "$(git -C "$REPO" status --porcelain src | awk '{print $2}')"
[ -z "$bad" ] || fail "NC191: FAIL 注入污染了产品树 src（坑 489/620）：$bad（放行=$ALLOW）"
# 注入痕字面必须与 nc191.py 的注入串对齐（票 24 F4）：B/D/E 三臂的串都带 __nc191_ 前缀，
# 只查 "NC191 诱饵" 那种文案串会把"写穿"读成"注入痕 0"。
nMark=$(grep -rl '__nc191_' "$REPO/src" 2>/dev/null | wc -l)
[ "$nMark" = 0 ] || fail "NC191: FAIL 产品树 src 里还有 __nc191_ 注入痕 $nMark 个文件（坑 620）"
nTeeth=$(grep -c 'nc191Probe\|NC-191-' "$REPO/src/tunnel/tunnel.cj" 2>/dev/null)
[ "${nTeeth:-1}" = 0 ] || fail "NC191: FAIL tunnel.cj 里还留着探针标识（nc191Probe/NC-191- 命中 $nTeeth）"

# ---- 牙串机器抽取（票 24 F6：清单不是手抄的，是这条 grep 从本轮日志里抽的）----
grep -oE '(files=[0-9]+/[0-9]+|lockdial [0-9]+->[0-9]+|raw 口径 [0-9]+ 条|剥离后 [0-9]+ 条|lock_total=[0-9]+->[0-9]+|tunnel\.lock=[0-9]+->[0-9]+|注入 import [^ ]+|lines [0-9]+->[0-9]+)' \
  "$LOG" | sort -u > "$TE"
nt=$(grep -c . "$TE")
[ "$nt" -ge "$WANT_ARMS" ] || die "牙串只抽到 $nt 条 < 期望 $WANT_ARMS ⇒ 有臂的 detail 形状变了，close191 §2 会拿旧串查新账（票 24 F6）"
say "  牙串 $TE：$nt 条，机器抽取自本轮 $LOG（串形见本件那条 grep -oE），sha12=$(sha256sum "$TE" | cut -c1-12)"
sed 's/^/    /' "$TE" | tee -a "$LOG"

chown zen:zen "$LOG" "$TE" 2>/dev/null
say "NC191: OK 六臂 $P/$N 全过（恒等不漂 / 锁内注入即红且点名 / 诱饵不红 / 换锁加账 / 越界边点名 / lines 可归因），真树改动集 == 放行清单、注入痕 0"
exit 0
