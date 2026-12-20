#!/bin/bash
# 批 188 入树链（脚本号 = 批号 + 3 ⇒ 191）：Step 3-② `RuntimeSnapshot` 骨架 + 六处双写发布的收盘腿。
#
# **形状与批 187 同族但反证法不同**：产品树动一件（src/tunnel/tunnel.cj，新增快照类与发布面 + 六处双写）、
#   verify **加**一面（t_snapshot190.cj，35 条）+ main.cj 登记两处 + 台架滚现采件
#   （teeth163/164/165、nc188/nc190 的 facts 默认名滚到 facts.191.ld.json）+ 加五件
#   （teeth190a.sh、nc191.py/sh、step191、close191）。
#   尺子别照抄批 187（坑 588）：本批的"改前形状"里**没有 RuntimeSnapshot**，退回 HEAD 会编译失败 ⇒
#   反证不能靠退件，只能逐处删 publishSnapshot（teeth190a 八臂），因此⑤这一节的判据全换成"每臂红集合受控"。
#   另与 187 相反的一条：批 187 的 facts 腿要求 lockdial_total **下降**，本批它必须**原地不动**（=0），
#   下降判据在这里是错的（照抄就会把"没变"演成 ABORT，或反过来把"变坏了"演成没判）。
#
# 主证七条：
#   ① src 改动集恰为 tunnel.cj 且现树含发布面（publishSnapshot 六处）；新面 190A 在树并挂进 main.cj 两处；
#      注入痕（__nc191_/NC191 诱饵）在产品树命中 0；两件旧面（185A/189A）sha 一字不换。
#   ② 台架 ↔ 仓内逐字节一致（坑 542）**24 件**。
#   ③ 面锚点：185A 40 条（17/2/7/11/3）、189A 26 条（八组 3/3/4/3/2/4/4/3）；新面 190A 恰 35 条且
#      分组尺 3/12/4/5/7/4、六条点名判据逐字在盘（每处 publish 的专属臂都在里面）。
#   ④ 哨兵链闭合且恒等式随件核：teeth163 7 / teeth164 10 / teeth165 11、test_lex_strip 反证臂变红、
#      NC188 / NC190 / NC191 三条 OK 且都新于本轮基线。
#   ⑤ **面有牙反证在盘**：out/teeth190a.log 六条删除臂各自必红、前提/探针位不许跟着塌、面侧 A7/A8 各恰红
#      一条、六臂红集合两两不同、还原后复跑 pass=35 且两 sha 自证一致（坑 640：must∩never 非空即 FATAL）。
#   ⑥ 基线自洽：50 键、lockdial_total=0 且站点空（**本批不动它**）、lock_total=730、
#      tunnel.cj 的 .lock()=25 一字不动、与 pre191 尺相比**只许** head + 已归因的 lines 动。
#   ⑦ 全量三轮 pass=$WANT_FULL fail=0，基数 15624 出自批 187 的 g0 实测（估数前先 grep g0*.log）。
#
# 纪律：坑 435/563 开头等 NC/套跑/改形状的反证腿；坑 468/529 root 启动、构建与跑测一律 zen 经 runuser；
#      坑 469 只认 cjpm build success 恰 1；坑 499 前置不齐不许空跑记绿；坑 528 归档不覆盖；
#      坑 536 零字节读数 FATAL；坑 541 zen 可写/可硬链；坑 561/580 判定行 tee 落盘；
#      坑 631 吃现成 facts 的件必须先证明"件与树同批"。
set -u
export LC_ALL=C
G=${G:-/home/zen/cjtmp/gate}
O=$G/out
REPO=${REPO:-/home/zen/MiaoMeng/miaomeng}
S=/home/zen/MiaoMeng/verify/src
REC=$REPO/tools/refactor-gate/records
GG=$REPO/tools/refactor-gate/gate
FACE185=$S/t_realnest185.cj
FACE189=$S/t_matchlock189.cj
FACE190=$S/t_snapshot190.cj
MAIN=$S/main.cj
SRC174=src/tunnel/tunnel.cj
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
WANT185=${WANT185:-40}             # 旧面 185A：本批不许动（17 marshal + 2 rawconfig + 7 premis + 11 provider + 3 chain）
WANT189=${WANT189:-26}             # 旧面 189A：本批不许动（3/3/4/3/2/4/4/3）
WANT190=${WANT190:-35}             # 新面 190A：3 前提 + 12 双写对拍 + 4 窄字段 + 5 代际 + 7 读侧无锁 + 4 行为不退化
                                   #   （票 25 补牙后：三张表各加一条逐键 parity lookup、读侧组加
                                   #    "探针存活/线程起了"两条正控制、组 5 代际位取点后移并比 payload）
SHA185=${SHA185:-aff532c3dbb6}     # 旧面 sha 锚（批 183 起未换）
SHA189=${SHA189:-59634405ec69}     # 旧面 sha 锚（批 187 立）
WANT_KEYS=${WANT_KEYS:-50}         # 键集与批 185–187 同（重定基线只改值，不加键）
WANT_LD=${WANT_LD:-0}              # S_lockdial 基线 0：本批新增的锁内块不得被记成拨号
WANT_LOCK=${WANT_LOCK:-730}        # 本批只加"锁内拍快照 + 锁外发布"，一把锁没新 ⇒ 全树锁数一字不动
WANT_TLOCK=${WANT_TLOCK:-25}       # tunnel.cj 自身的 .lock() 数（改前改后同值）
WANT_FILES=${WANT_FILES:-481}      # 快照骨架刻意落在同包同文件 ⇒ 件数账不许漂
FULL_BASE=${FULL_BASE:-15624}      # 批 187 三轮实测（g0.log 现读，不凭记忆）
PLUS=${PLUS:-35}                   # 新面 35 条（票 25 补牙净 +5）
WANT_FULL=${WANT_FULL:-$((FULL_BASE + PLUS))}
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

RID="r$(date +%Y%m%d%H%M%S)-$$"
mkdir -p "$O"
echo "$RID" > "$O/step191.rid"
DONE=0
trap 'rc=$?; [ "$DONE" = 1 ] || echo "STEP191: NEEDS-LOOK rid=$RID (异常退出 rc=$rc @$(date +%T)，判定行由 trap 兜底，坑 561/580)"' EXIT
exec > >(tee "$O/step191.log") 2>&1
[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
run "true" >/dev/null 2>&1 || { echo "FATAL runuser -u zen 通道不通（坑 529）"; exit 1; }
exec 9>/tmp/step191.lock
flock -n 9 || { echo "FATAL 已有另一条 step191 持锁 ⇒ 坑 435 不许并发"; exit 1; }
[ "$WANT_FULL" = "$((FULL_BASE + PLUS))" ] \
  || { echo "FATAL WANT_FULL=$WANT_FULL ≠ FULL_BASE($FULL_BASE)+PLUS($PLUS) ⇒ 别只覆盖结果数；要改口径就同时改基线与净增"; exit 1; }

MYPG=$(ps -o pgid= -p $$ | tr -d ' ')
busy(){ local p g; for p in $(pgrep -f "$1"); do g=$(ps -o pgid= -p "$p" 2>/dev/null | tr -d ' '); [ -z "$g" ] && continue; [ "$g" = "$MYPG" ] && continue; return 0; done; return 1; }
echo "== 0) 等 NC / 套跑 / 满载取证 / 改形状反证 / 顺序哨兵腿退出（坑 435/563）=="
nw=0
while busy 'run_gate\.sh g0$' || busy 'nc[a-z]*[0-9]+\.sh$' || busy 'step[0-9]+[a-z]*\.sh$' \
   || busy 'close1[0-9]+\.sh$' || busy 'teeth[0-9]+[a-z]*\.sh$' || busy 'order191\.sh$' \
   || busy 'chain1[0-9][0-9]perf\.sh$' || busy 'load1[0-9a-z]*\.sh$' || busy 'quiet1[0-9]+\.sh$'; do
  sleep 15; nw=$((nw + 1))
  [ $((nw % 4)) -eq 0 ] && echo "  仍在等 $((nw * 15))s：占用者 $(pgrep -af 'run_gate\.sh g0$|nc[a-z]*[0-9]+\.sh$|step1[0-9]+.*\.sh$|teeth.*\.sh$|order191\.sh$|load1.*\.sh$|quiet1.*\.sh$' | grep -v "$MYPG" | head -3 | tr '\n' ' ')"
done
echo "  前序已退出 $(date +%T)（等了 $((nw * 15))s）"

miss=""
# ---- ① 改动集恰为 tunnel.cj + 新面在树 + 旧面零改 + 注入痕 ----
git -C "$REPO" rev-parse --verify HEAD >/dev/null 2>&1 \
  || { echo "FATAL $REPO 里 git 读不到 HEAD ⇒ 改动集尺是空转的（坑 588），不许继续"; exit 1; }
chS=$(git -C "$REPO" diff --name-only HEAD -- src | tr '\n' ' ')
if [ -z "${chS// }" ]; then
  # 本批已提交后再复跑：diff 自然为空 ⇒ 改核"HEAD 里的形状确实是发布后的"，否则这条尺就成了"提交即失守"。
  if [ "$(git -C "$REPO" show "HEAD:$SRC174" 2>/dev/null | grep -c 'publishSnapshot(snap)')" = 6 ]; then
    echo "  src 改动集=[] ⇒ 本批已提交，改核 HEAD 形状（六处 publishSnapshot 在树）：OK"
  else
    miss="$miss src 改动集为空且 HEAD 的 $SRC174 里没有六处发布 ⇒ ①这条尺空转"
  fi
else
  [ "$chS" = "$SRC174 " ] \
    || miss="$miss src 改动集=[$chS] ≠ [$SRC174] ⇒ 本批只许动这一件（#177 的注释勘误另开批）"
  echo "  src 改动集=[$chS]（须恰为 $SRC174）"
fi
ownS=$(stat -c '%U:%G' "$REPO/$SRC174")
[ "$ownS" = "zen:zen" ] || miss="$miss $SRC174 属主=$ownS ≠ zen:zen（坑 541：root 改过产品树，台架 cp -al 副本会崩）"
nPub=$(grep -c 'publishSnapshot(snap)' "$REPO/$SRC174")
echo "  $SRC174 属主=$ownS，锁外发布点=$nPub（须 6，与 teeth190a 的六臂一一对应）"
[ "$nPub" = 6 ] || miss="$miss 发布点数=$nPub ≠ 6 ⇒ 六臂反证没有落点（坑 638：空落点的臂会静默没声）"
chV=$(git -C "$REPO" diff --name-only HEAD -- tools | tr '\n' ' ')
echo "  tools 改动集=[$chV]"
[ -s "$FACE190" ] || miss="$miss 缺新面件 $FACE190（坑 536）⇒ PLUS=$PLUS 没有出处"
grep -q '^    tSnapshot190()$' "$MAIN" 2>/dev/null \
  || miss="$miss main.cj 全量面表未挂 tSnapshot190 ⇒ 新面不进全量套跑，PLUS 是假的"
grep -qF 'VERIFY_ONLY") == "190A"' "$MAIN" 2>/dev/null \
  || miss="$miss main.cj 无 VERIFY_ONLY=190A 分支 ⇒ 单面冒烟没有入口（close 腿要靠它复跑）"
nMark=$(grep -rl '__nc191_\|NC191 诱饵\|NC-191-\|TEETH190A' "$REPO/src" "$S" 2>/dev/null | wc -l)
echo "  注入痕命中文件数=$nMark（须 0；对照件只准动 cp -al 副本，坑 489/620）"
[ "$nMark" = 0 ] || miss="$miss 产品树/面树里有注入痕残留 ⇒ 上一臂没还原干净"
# ---- ② 台架 ↔ 仓内逐字节一致（坑 542）----
n24=0
for f in gate.py judge.py lex_strip.py test_lex_strip.py teeth163.py teeth164.py teeth165.py \
         facts_guard.py nc188.py nc188.sh nc189.py nc189.sh step189.sh close189.sh \
         teeth189a.sh nc190.py nc190.sh step190.sh close190.sh \
         teeth190a.sh nc191.py nc191.sh step191.sh close191.sh order191.py order191.sh; do
  [ -s "$G/$f" ] || { miss="$miss 缺台架件 $f（坑 536）"; continue; }
  cmp -s "$G/$f" "$GG/$f" || miss="$miss $f 台架与仓内不一致（坑 542）"
  n24=$((n24 + 1))
done
[ "$n24" = 26 ] || miss="$miss 台架件点名 $n24 ≠ 26 ⇒ 有件没落盘（别减清单凑数）"
echo "  台架↔仓内 $n24/26 件 cmp 完毕"
# ---- ③ 面锚点（两件旧面不许漂 + 新面恰 35 且分组与点名齐）----
sha_of(){ [ -s "$1" ] && sha256sum "$1" | cut -c1-12 || echo MISSING; }
g185=$(sha_of "$FACE185"); g189=$(sha_of "$FACE189"); g190=$(sha_of "$FACE190")
echo "  面 sha：185A=$g185(须$SHA185) 189A=$g189(须$SHA189) 190A=$g190"
[ "$g185" = "$SHA185" ] || miss="$miss 旧面 185A sha 漂了（$g185 ≠ $SHA185）⇒ 本批不该动它"
[ "$g189" = "$SHA189" ] || miss="$miss 旧面 189A sha 漂了（$g189 ≠ $SHA189）⇒ 本批不该动它"
nChk=$(grep -c 'check("realnest185\.' "$FACE185" 2>/dev/null)
[ "$nChk" = "$WANT185" ] || miss="$miss 185A 判据数=$nChk ≠ $WANT185"
for grp in "marshal:17" "rawconfig:2" "premis:7" "provider:11" "chain:3"; do
  g=${grp%%:*}; want=${grp##*:}; got=$(grep -c "check(\"realnest185\.$g\." "$FACE185")
  [ "$got" = "$want" ] || miss="$miss 185A 组 $g 条数 $got ≠ $want"
done
n189=$(grep -c 'check("189 ' "$FACE189" 2>/dev/null)
[ "$n189" = "$WANT189" ] || miss="$miss 189A 判据数=$n189 ≠ $WANT189"
n190=$(grep -c 'check("190 ' "$FACE190" 2>/dev/null)
echo "  判据数：185A=$nChk 189A=$n189 190A=$n190(须$WANT190)"
[ "$n190" = "$WANT190" ] || miss="$miss 新面判据数=$n190 ≠ $WANT190（恒等式 pass+fail==$WANT190 才成立）"
# 分组尺（六组 3/12/4/5/7/4，名字里带的关键词即组徽；总数对上但分组漂 = 有一条被改组或漏登记）
gSum=0
for grp in '190 empty snapshot:3' \
           '190 proxies parity count|190 proxies parity lookup|190 providers parity count|190 providers parity lookup|190 listeners parity count|190 listeners parity lookup|190 rules parity count|190 rules parity payload|190 rule-providers parity count|190 rule-providers parity lookup|190 subrules parity keys|190 subrules parity payload:12' \
           '190 mode parity|190 dispatcher parity|190 sniffing parity:4' \
           '190 publish returns previous|190 stale snapshot|190 fresh snapshot|190 rules copy|190 locked getter:5' \
           '190 snapshot read|190 lock probe|190 snapshot parity|190 window arm:7' \
           '190 match :4'; do
  pat=${grp%:*}; want=${grp##*:}
  # ERE 里 `check(` 的那个括号是**分组**而不是字面（首轮就是这么炸的：报 "Unmatched (" 且 -c 输出空串，
  # 六组全判漂 ⇒ 字面括号必须写成 `\(`，坑 646）。
  got=$(grep -cE "check\(\"($pat)" "$FACE190")
  [ -n "$got" ] || miss="$miss 190A 分组尺取不到数（grep 正则本身有问题，不是面漂了）"
  [ "$got" = "$want" ] || miss="$miss 190A 分组尺 $got ≠ $want（组[$pat]）"
  gSum=$((gSum + ${got:-0}))
done
# 六组合计必须等于判据总数：否则"分组闭合"可以是同一条被两组的关键词都罩住（组名互相吃）凑出来的。
[ "$gSum" = "$n190" ] || miss="$miss 190A 六组合计 $gSum ≠ 判据总数 $n190 ⇒ 组徽有重叠或有条臂没进任何组（分组尺是假闭合）"
# 六处 publish 各自的专属臂 + 面侧两臂的落点：缺任何一条，"每处发布都有牙"这句话就没有承载物
for probe in "190 proxies parity lookup" "190 listeners parity count" "190 rules parity payload" \
             "190 mode parity back to rule" "190 dispatcher parity" "190 sniffing parity" \
             "190 providers parity lookup" "190 listeners parity lookup" "190 rule-providers parity lookup" \
             "190 match leaves snapshot generation intact"; do
  grep -qF "$probe" "$FACE190" || miss="$miss 新面缺点名判据「$probe」⇒ 该发布点没有专属臂（A1/A2/A3/A8 没落点）"
done
# 读侧无锁的主证 + 反证位必须在盘（组 4 的 A7 臂与"探针是不是活的"正控制靠这几个名字钉，票 25 F4）
for probe in "190 lock probe alive when idle" "190 lock probe thread started inside window"; do
  grep -qF "$probe" "$FACE190" || miss="$miss 新面缺探针存活正控制「$probe」⇒ 时序臂可能把「线程没起」演成绿"
done
for probe in "190 snapshot read free while scan holds lock" "190 lock probe blocked while scan holds lock"; do
  grep -qF "$probe" "$FACE190" || miss="$miss 新面缺无锁主证/反证位「$probe」"
done
# ---- ④ 哨兵链（恒等式随件核，坑 537）----
[ -s "$O/facts.191.ld.json" ] || miss="$miss 缺现采件 $O/facts.191.ld.json ⇒ teeth163/164/165 与 NC188/190/191 没有同批读数（坑 631）"
fgout=$(run "cd $G && python3 facts_guard.py $REPO $O/facts.191.ld.json" 2>&1); fgrc=$?
printf '%s\n' "$fgout" | tail -2
# 这条尺的退出码不能被管道吃掉（`| tail || miss` 的 rc 是 tail 的 ⇒ 恒过，票 24 F8/坑 508）
[ "$fgrc" = 0 ] || miss="$miss facts.191.ld.json 与现树不同批（坑 631，rc=$fgrc）⇒ 先重采再跑本腿"
sentinel(){   # sentinel <件名> <期望臂数>
  local nm=$1 want=$2 out line N P F
  out=$(run "cd $G && FACTS0=$O/facts.191.ld.json FACTS=$O/facts.191.ld.json python3 $nm.py $O 2>&1")
  line=$(grep -oE '臂数 [0-9]+ 通过 [0-9]+ 失败 [0-9]+' <<<"$out" | tail -1)
  N=$(awk '{print $2}' <<<"$line"); P=$(awk '{print $4}' <<<"$line"); F=$(awk '{print $6}' <<<"$line")
  echo "  $nm: [$line] BAD行=$(grep -c '^\[BAD\]' <<<"$out") GUARD=$(grep -c '^\[GUARD\]' <<<"$out")"
  [ -n "$line" ] || { echo "    !! $nm 没打印臂数汇总 ⇒ 判定行缺失，不算绿"; return 1; }
  grep -q '^\[GUARD\]' <<<"$out" || { echo "    !! $nm 没跑采集件同批闸（坑 631）⇒ 臂账可能是旧树的"; return 1; }
  [ "$N" = "$want" ] && [ "$F" = 0 ] && [ "$P" = "$N" ] || { echo "    !! $nm 期望 $want 臂全过，实得 $line"; return 1; }
  return 0; }
sentinel teeth163 7 || miss="$miss teeth163 未闭合"
sentinel teeth164 10 || miss="$miss teeth164 未闭合"
sentinel teeth165 11 || miss="$miss teeth165 未闭合（I 臂是现种锚，报 FATAL 说明种锚空转）"
lx=$(run "cd $G && python3 test_lex_strip.py 2>&1")
echo "  lex_strip 自测: $(grep -E '用例|反证' <<<"$lx" | tr '\n' ' ')"
grep -qE '断言失败 0 条' <<<"$lx" || miss="$miss lex_strip 自测不是 0 失败"
grep -qE '反证臂按预期变红' <<<"$lx" || miss="$miss lex_strip 反证臂没变红 ⇒ 自测没牙"
# NC188 / NC190 / NC191 必须先 OK（坑 499）：本腿不重跑 NC，只认已落盘的读数
for lg in nc188 nc190 nc191; do
  [ -s "$O/$lg.log" ] || { miss="$miss 缺 $O/$lg.log（坑 536）"; continue; }
  grep -q "^$(tr a-z A-Z <<<"$lg"): OK" "$O/$lg.log" || miss="$miss $lg.log 无 $(tr a-z A-Z <<<"$lg"): OK ⇒ 反向对照没闭合，本腿不算（坑 499）"
  [ "$O/$lg.log" -nt "$O/baseline.json" ] \
    || miss="$miss $lg.log 不比 baseline.json 新 ⇒ 重定基线后没重跑 $lg（读的是旧尺的绿）"
done
# ---- ⑤ 面有牙反证（teeth190a 八臂）----
TL=$O/teeth190a.log
echo "== ⑤ 面有牙反证读数（$TL）=="
[ -s "$TL" ] || miss="$miss 缺 $TL 或零字节（坑 536）⇒ 面没做过逐发布点反证，#176 同族"
if [ -s "$TL" ]; then
  grep -qF 'TEETH190A: GREEN（八臂全部有牙' "$TL" \
    || miss="$miss teeth190a.log 没有 GREEN 判定行 ⇒ 八臂未全部闭合（坑 489：绿必须带牙）"
  # 合格臂数从**标记文件**数（坑 640 同族：日志是 tee 追加的，上一轮 "A?: OK" 会冒充本轮；
  #   teeth190a 开跑即清旧 .ok/.red，故这里的计数只可能来自本轮）。
  #   口径必须与生产端**逐字一致**（坑 643：那边是 `[ -s 标记 ] && head -1 标记` 首词 == 臂名，
  #   这里若只 `ls | wc -l` 数存在性，就把"零字节标记 / 残留同名标记"读成合格 ⇒ 两边各看都对、合起来恒假）。
  nok=$(for f in "$O"/teeth190a.A*.ok; do
          [ -s "$f" ] || continue
          t=$(basename "$f" .ok); t=${t##*.}
          head -1 "$f" | grep -q "^$t " && printf 'x\n'
        done | wc -l)
  [ "$nok" = 8 ] || miss="$miss 合格臂标记数=$nok ≠ 8（须非零字节且首词是臂名）⇒ 有臂 SKIP / NEEDS-LOOK / 上轮冒充（坑 641/643）"
  grep -qF 'DUP-CHECK: OK（六臂红集合两两不同）' "$TL" \
    || miss="$miss 六臂红集合两两不同这条未闭合 ⇒ 可能有两条臂其实由同一次发布供养（尺子没分开放）"
  # 本轮性锚（票 24 F3）：mtime 在这里没用（teeth 必然早于本腿启动），只能用内容锚——
  # 起点行的 tunnel sha 是在反证腿动手**之前**采的，它必须等于收盘态现树 sha，否则八臂证的不是这棵树。
  sT=$(sed -n 's/^TEETH190A: 起点 sha tunnel=\([0-9a-f]\{12\}\).*/\1/p' "$TL" | head -1)
  [ -n "$sT" ] || miss="$miss teeth190a.log 取不到起点 tunnel sha ⇒ 旧版日志或形状变了，无法证明八臂跑的是这棵树（坑 536）"
  [ -z "$sT" ] || [ "$(sha256sum "$REPO/src/tunnel/tunnel.cj" | cut -c1-12)" = "$sT" ] \
    || miss="$miss 现树 tunnel.cj sha ≠ 反证起点 sha（$sT）⇒ 反证之后树又被改，或这是上一批遗留的旧日志冒充本轮"
  # 每臂的红条数必须"至少 1 且远小于满盘"（整片塌 = 红来自崩溃/编译，不是主张）
  # 计数口径与生产端**逐字一致**（teeth190a.sh 自己用 `printf '%s\n' | grep -c .`），而红件是
  # `printf '%s'` 写的 ⇒ **无尾换行**：这里用 `wc -l` 会把 1 条数成 0 条、5 条数成 4 条（坑 646）。
  for a in A1 A2 A3 A4 A5 A6; do
    [ -s "$O/teeth190a.$a.red" ] || { miss="$miss 缺 $O/teeth190a.$a.red（坑 536）"; continue; }
    nr=$(grep -c . "$O/teeth190a.$a.red")
    [ "$nr" -ge 1 ] && [ "$nr" -le 12 ] || miss="$miss $a 红条数=$nr 不在 [1,12]（0=没牙，>12=串味）"
  done
  # 面侧两臂各"恰红一条"：A7 证无锁主证非恒真、A8 证"匹配不许换代"那条非恒真（六条删除臂都删不到它）
  for fa in "A7:190 snapshot read free while scan holds lock" "A8:190 match leaves snapshot generation intact"; do
    a=${fa%%:*}; nm=${fa#*:}
    [ -s "$O/teeth190a.$a.red" ] || { miss="$miss 缺 $O/teeth190a.$a.red 红集合读数（坑 536）"; continue; }
    nr=$(grep -c . "$O/teeth190a.$a.red")
    [ "$nr" = 1 ] || miss="$miss $a（面侧注入）红条数=$nr ≠ 1 ⇒ 0=该主证是恒真位，>1=注入牵连过广"
    grep -qF "$nm" "$O/teeth190a.$a.red" || miss="$miss $a 红的不是「$nm」那条"
  done
  # 前提/探针位在任何一臂都不许跟着塌（恒红尺的指纹）
  for a in A1 A2 A3 A4 A5 A6 A7 A8; do
    f=$O/teeth190a.$a.red
    [ -s "$f" ] || continue
    if [ "$a" != A7 ] && grep -qE 'snapshot read|empty snapshot|lock probe' "$f"; then
      miss="$miss $a 红集合里出现前提/探针位 ⇒ 该臂是整片塌（红来自崩溃而非主张）"
    fi
    if [ "$a" = A7 ] && grep -qE 'empty snapshot' "$f"; then
      miss="$miss A7 连组 0 前提都塌 ⇒ 面侧注入改坏了别的东西"
    fi
  done
  nr=$(grep -cE '^\[RESTORE\] 重建 success 行数 main=1 verify=1（两值都须为 1，坑 469）' "$TL")
  [ "$nr" = 1 ] || miss="$miss 反证腿还原重建的合格行=$nr（须 1）⇒ 产品树可能仍留在改形状态"
  grep -qE '^\[RESTORE\] 还原后复跑 190A：pass='"$WANT190"' fail=0 RESULT: PASS' "$TL" \
    || miss="$miss 还原后复跑 190A 不是 pass=$WANT190 fail=0 ⇒ 还原没做净"
  # sha 抽取一律用 sed 捕获组取**纯十六进制串**：原先 `grep -oE '^…sha tunnel=[0-9a-f]{12}' | awk '{print $3}'`
  # 取到的是带键名的 "tunnel=813d…" ⇒ 两边同错、自证恒等（这条尺没牙）；face190 那条锚形写成
  # "sha face190=" 而实印是 "sha tunnel=… face190=…" ⇒ 抽取恒空（坑 646）。抽取空要与 sha 漂分开报。
  st=$(sed -n 's/^\[RESTORE\] sha tunnel=\([0-9a-f]\{12\}\).*/\1/p' "$TL" | head -1)
  st0=$(sed -n 's/^TEETH190A: 起点 sha tunnel=\([0-9a-f]\{12\}\).*/\1/p' "$TL" | head -1)
  { [ ${#st} = 12 ] && [ ${#st0} = 12 ]; } \
    || miss="$miss 还原/起点 tunnel sha 抽取为空或长度不足（[$st]/[$st0]）⇒ 日志形状变了，不是 sha 漂，别判成还原失败（坑 646）"
  [ -n "$st" ] && [ "$st" = "$st0" ] || miss="$miss 还原后 tunnel.cj sha 自证不符（[$st] vs 起点 [$st0]）"
  sf=$(grep -oE 'face190=[0-9a-f]{12}' "$TL" | tail -1 | cut -d= -f2)
  [ "${#sf}" = 12 ] || miss="$miss 还原行里取不到 face190 sha（[$sf]）⇒ 读数抽取失效，须先看实印形状（坑 646）"
  [ "${sf:-MISSING}" = "$g190" ] || miss="$miss 还原后 190A sha（[$sf]）与现盘面 sha（$g190）不一致 ⇒ A7 面侧注入没还原"
  echo "  反证八臂合格 $nok/8、六臂红集合互异、还原重建 1 次且两 sha 自证一致、还原后 pass=$WANT190"
fi
# ---- ⑤b 顺序哨兵（order191 六臂）：把「锁内拍快照、出锁后发布」钉成机器判据 ----
# 行为面对这条主张天然没牙：把 publishSnapshot(snap) 整行搬回 unlock 之前，快照内容一字不变 ⇒ 35 条照样绿。
# 所以本腿必须认 order191 的在盘读数；缺它 = 本批第二句主张只写在注释与记录件里（票 26 第 6 项 / 坑 489）。
OL=$O/order191.log
echo "== ⑤b 顺序哨兵读数（$OL）=="
[ -s "$OL" ] || miss="$miss 缺 $OL 或零字节（坑 536）⇒「发布在 unlock 之后」退回纯文字主张"
if [ -s "$OL" ]; then
  # 只 grep **静态前缀**：判定行里的 "6/6" 是 $nOk/$N 插值出来的，消费端把它抄进 grep 串 ⇒
  #   下批臂数一变就恒红（票 26 第 1 项那类"差一个字符"）。臂数由下一条汇总行现读现核。
  grep -qF 'ORDER191: OK 六臂' "$OL" \
    || miss="$miss order191.log 无 OK 判定行 ⇒ 顺序六臂未闭合（坑 489：绿必须带牙）"
  oline=$(grep -aE '^臂数 [0-9]+ 通过 [0-9]+ 失败 [0-9]+' "$OL" | tail -1)
  read -r ON OP OF <<<"$(sed -E 's/^臂数 ([0-9]+) 通过 ([0-9]+) 失败 ([0-9]+).*/\1 \2 \3/' <<<"$oline")"
  { [ "${ON:-x}" = 6 ] && [ "${OP:-x}" = 6 ] && [ "${OF:-x}" = 0 ]; } \
    || miss="$miss ORDER191 臂账 [$oline] ≠ 6/6/0（恒等式一并核）"
  if grep -qaF '[SELFTEST]' "$OL"; then
    miss="$miss order191.log 是**自检轮**（跳过互斥等待、跑在副本树上）⇒ 不得作为入树证据，请实跑 order191.sh"
  fi
  grep -qF '[GUARD] 现树 tunnel.cj sha12=' "$OL" \
    || miss="$miss order191.log 没跑本轮性/形状闸（坑 631）⇒ 六臂可能读的是别的树或对照态"
  gsh=$(sed -n 's/^\[GUARD\] 现树 tunnel.cj sha12=\([0-9a-f]\{12\}\).*/\1/p' "$OL" | tail -1)
  [ ${#gsh} = 12 ] || miss="$miss order191 的 GUARD sha 抽取为空或带键名前缀（[$gsh]）⇒ 是抽取失效不是旧绿，先把实印看清（坑 646）"
  gsrc=$(sha_of "$REPO/$SRC174")
  [ "${gsh:-NONE}" = "$gsrc" ] \
    || miss="$miss order191 锚的树 sha（$gsh）≠ 现树实测（$gsrc）⇒ 哨兵日志是上一批/上一轮的旧绿"
  [ "$OL" -nt "$GG/order191.py" ] || miss="$miss order191.log 不比 order191.py 新 ⇒ 尺子改过没重跑（坑 499）"
  OTE=$O/order191.teeth.txt
  [ -s "$OTE" ] || miss="$miss 缺顺序牙串清单 $OTE ⇒ 文案与验收记录不同源（票 24 F6）"
  if [ -s "$OTE" ]; then
    ont=$(grep -c . "$OTE")
    [ "$ont" = 5 ] || miss="$miss 顺序牙串 $ont 条 ≠ 5 ⇒ 尺子文案变了"
    obad=0
    while IFS= read -r probe; do
      [ -n "$probe" ] || continue
      grep -qaF "$probe" "$O"/order191.*.out 2>/dev/null || { echo "    缺串「$probe」"; obad=1; }
    done < "$OTE"
    [ "$obad" = 0 ] || miss="$miss 顺序牙串未在各臂读数里逐字命中"
    echo "  顺序六臂 6/6、GUARD sha=$gsh、$ont 条牙串逐字命中"
  fi
fi
# ---- ⑥ 基线自洽 ----
[ -s "$O/baseline.json.pre191" ] || miss="$miss 缺重定前的基线 $O/baseline.json.pre191 ⇒ 变动键没有对照物（坑 536）"
python3 - "$O/baseline.json" "$WANT_KEYS" "$WANT_LD" "$WANT_LOCK" "$WANT_TLOCK" "$REPO" "$O/baseline.json.pre191" "$O/facts.191.ld.json" "$WANT_FILES" <<'PY' || miss="$miss 基线键账不符"
import json, subprocess, sys
b = json.load(open(sys.argv[1], encoding="utf-8"))
want, want_ld, want_lock, want_tlock = (int(x) for x in sys.argv[2:6])
repo, prev_p, facts_p, want_files = sys.argv[6], sys.argv[7], sys.argv[8], int(sys.argv[9])
need = ["ctl_side", "ipc_total", "ipc_sites", "ipc_by_file", "ipc_pattern",
        "lockdial_sites", "lockdial_total", "lockdial_map", "lockdial_by_file", "lockdial_pattern"]
lack = [k for k in need if k not in b]
print(f"  baseline 键数={len(b)}(须{want}) 新键缺失={lack} ipc_total={b.get('ipc_total')} "
      f"lockdial_total={b.get('lockdial_total')} lockdial_sites={b.get('lockdial_sites')} "
      f"lock_total={b.get('lock_total')} files={b.get('files')}")
assert len(b) == want, f"键数 {len(b)} ≠ {want} ⇒ 重定基线只许改值，不许加/删哨兵键"
assert not lack, f"缺新键 {lack}"
assert b["ipc_total"] == 0, "R3 基线值与 #164 记录不符"
# 本批与批 187 的方向相反：lockdial 账**原地不动**（新增的锁内块只拍快照，不含拨号）
assert b["lockdial_total"] == want_ld and b["lockdial_sites"] == [] and b["lockdial_map"] in ({}, []), \
    f"本批不该动 S_lockdial：total={b['lockdial_total']} sites={b['lockdial_sites']}"
assert b["lock_total"] == want_lock, f"lock_total={b['lock_total']} ≠ {want_lock} ⇒ 本批主张'不加锁只加发布'，这条必须一字不动"
assert b["files"] == want_files, f"files={b['files']} ≠ {want_files} ⇒ 快照骨架没落在同包同文件里（新件会漂结构账）"
f = json.load(open(facts_p, encoding="utf-8"))
lk = dict(f["lock_files_data"]).get("src/tunnel/tunnel.cj")
print(f"  现采：tunnel.cj 的 .lock()={lk}(须{want_tlock}) lockdial_total={f['lockdial_total']} "
      f"lex_removed_ranges={f['lex_removed_ranges']} lines={f['lines']}")
assert lk == want_tlock, f"tunnel.cj 的 .lock()={lk} ≠ {want_tlock} ⇒ 本批加了/减了锁配对，主张不成立"
assert f["lockdial_total"] == want_ld, "现采与基线的站点账不同值 ⇒ 基线采自另一棵树（坑 631）"
head = subprocess.run(["git", "-C", repo, "rev-parse", "--short=7", "HEAD"],
                      capture_output=True, text=True).stdout.strip()
assert str(b["head"]).startswith(head) or head.startswith(str(b["head"])[:7]), \
    f"基线 head={b['head']} 不是当前 HEAD {head} ⇒ 尺子采自另一棵树（坑 631）"
old = json.loads(subprocess.run(["git", "-C", repo, "show",
                                 "HEAD:tools/refactor-gate/records/baseline.json"],
                                capture_output=True, text=True).stdout)
assert list(old) == list(b), "基线键序/键集变了（本批口径是只改值，坑 636）"
prev = json.load(open(prev_p, encoding="utf-8"))
# 本批唯一的"非恒等"漂移：动了 src 就必然动全树行数。**不写进白名单放宽尺子**，
# 而是要求净增与 git numstat 逐字节对上（坑 637：换批不复用"零并账"这把尺）。
ATTR = {"lines"}
ns = subprocess.run(["git", "-C", repo, "diff", "--numstat", "HEAD", "--", "src"],
                    capture_output=True, text=True).stdout.strip()
if not ns:
    ns = subprocess.run(["git", "-C", repo, "show", "--numstat", "--format=", "HEAD", "--", "src"],
                        capture_output=True, text=True).stdout.strip()
rows = [(int(x[0]), int(x[1]), x[2]) for x in (l.split("\t") for l in ns.splitlines() if l)]
assert rows, "取不到 src 的 numstat ⇒ lines 的漂移没有出处（坑 587）"
net = sum(a - d for a, d, _ in rows)
ch = [k for k in b if prev.get(k) != b[k]]
stray = sorted(set(ch) - {"head"} - ATTR)
print(f"  与 pre191 尺（head {str(prev.get('head'))[:9]}）相比变动 {len(ch)} 键："
      f"head 账 {sorted(set(ch) & {'head'})} / 行数账 {sorted(set(ch) & ATTR)} / 越界 {stray}")
assert not stray, (f"本批除 head 与已归因的 lines 以外不许有任何键漂移（S_lockdial 原地不动、"
                   f"锁账/件数/边集/IPC 皆零漂）：{stray}")
for k in sorted(set(ch) & ATTR):
    assert b[k] - prev[k] == net, \
        f"{k} 漂了 {b[k] - prev[k]} 而 numstat 净增 {net} ⇒ 改了没点名的件：{[(f'+{a}/-{d}', f) for a, d, f in rows]}"
    print(f"  {k} 归因：{prev[k]} -> {b[k]}（{net:+d}）== numstat "
          f"{[(f'+{a}/-{d}', f) for a, d, f in rows]}")
assert len(rows) == 1 and rows[0][2] == "src/tunnel/tunnel.cj", \
    f"src 改动集不是恰一件：{[(f'+{a}/-{d}', f) for a, d, f in rows]}"
hand = [k for k in b if k in f and b[k] != f[k]]
assert not hand, f"基线有 {len(hand)} 键与现采 facts 不同值 ⇒ 是手改不是重采：{hand}"
for k in ("lock_total", "files", "packages", "pkg_edges", "ipc_total", "ctl_side",
          "boundary_violations", "lockdial_total", "lockdial_sites"):
    assert prev.get(k) == b.get(k), f"钉死键 {k} 出现漂移（{prev.get(k)} -> {b.get(k)}）"
assert prev["lockdial_pattern"] == b["lockdial_pattern"], "哨兵正则口径被换了（本批没这个授权）"
print("  ⇒ 键序未换（50 键，lex_* 按 judge.py:51 BASELINE_EXEMPT 不入基线）、基线整尺 == 现采 facts、"
      "本批只动 head 与已归因的 lines、S_lockdial 原地清零、锁账/件数/边集/IPC 账一字未动、"
      "pattern 未换、head 与当前 HEAD 同点")
PY
# ---- 前置齐了才许继续 ----
if [ -n "$miss" ]; then
  echo "STEP191 ABORT：前置未就绪 ⇒$miss"
  echo "  未执行全量套跑，不得记绿（坑 499）"
  exit 1
fi
echo "  前置点名通过（改动集恰为 $SRC174 + 六处发布点 + 新面 $WANT190 条且两旧面 sha 未换 + $n24 件一致（勿写死，票 26 第 1 项） + 哨兵链 7/10/11 闭合 + 反证八臂闭合且非恒红/恒绿 + NC188/190/191 OK 且新于基线 + 基线 $WANT_KEYS 键自洽）"
run "test -w $O" || { echo "STEP191 ABORT：$O zen 侧不可写（坑 541）"; exit 1; }

build(){ local n; n=$(run "cd $1 && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' > $O/$2; grep -c 'cjpm build success' $O/$2")
  [ "$n" = 1 ] || { echo "BUILD-FAIL（success 标记数=$n，须恰为 1，坑 469；全文 $O/$2）"
                    grep -E 'error|ERROR|Killed|No space' "$O/$2" | tail -6 | sed 's/^/    /'; return 1; }
  echo "  构建 OK（$1）"; }

echo "== 1) 重建主工程 + verify（本批真改了 src，构建不过就没有下面的账）=="
build "$REPO" step191-build-core.log || { echo "STEP191 ABORT 主工程构建不过"; exit 1; }
build /home/zen/MiaoMeng/verify step191-build-verify.log || { echo "STEP191 ABORT verify 构建不过"; exit 1; }

echo "== 1b) 单面冒烟三轮（VERIFY_ONLY=190A，恒等式 pass+fail==$WANT190）=="
for r in 1 2 3; do
  out=$(run "cd /home/zen/MiaoMeng/verify && VERIFY_ONLY=190A timeout 300 ./target/release/bin/main 2>&1")
  pl=$(grep -E '^pass=' <<<"$out" | tail -1)
  rs=$(grep -E '^RESULT' <<<"$out" | tail -1)
  echo "  smoke$r $pl $rs"
  case "$pl $rs" in
    *"pass=$WANT190 fail=0"*"PASS"*) : ;;
    *) miss="$miss 新面冒烟第 $r 轮不是 pass=$WANT190 fail=0（实得 [$pl] [$rs]）" ;;
  esac
done
[ -z "$miss" ] || { echo "STEP191 ABORT：单面冒烟不过 ⇒$miss"; exit 1; }

echo "== 2) 静态图不退化（改了 src ⇒ 只许 head / lex_removed_ranges / lines 动）=="
git -C "$REPO" show HEAD:tools/refactor-gate/records/facts.full.json > "$O/facts.190base.json" 2>/dev/null \
  || { echo "STEP191 ABORT 取不到 HEAD 的 facts.full.json ⇒ 图不退化的对照断了（坑 536）"; exit 1; }
[ -s "$O/facts.190base.json" ] || { echo "STEP191 ABORT facts.190base.json 零字节"; exit 1; }
run "cd $REC && python3 ../gate/gate.py --root ../../.. > facts.full.json" \
  || { echo "STEP191 ABORT facts 重采失败 ⇒ 图读数不可信（坑 499）"; exit 1; }
[ -s "$REC/facts.full.json" ] || { echo "STEP191 ABORT 重采的 facts.full.json 零字节（坑 536）"; exit 1; }
python3 - "$O/facts.190base.json" "$REC/facts.full.json" "$REPO" <<'PY' || { echo "STEP191 ABORT：静态图出现未登记漂移"; exit 1; }
import json, subprocess, sys
a, b = json.load(open(sys.argv[1], encoding="utf-8")), json.load(open(sys.argv[2], encoding="utf-8"))
print("  收盘件：files=%d pkgs=%d edges=%d lock=%d ld=%d ｜ 本批现值：files=%d pkgs=%d edges=%d lock=%d ld=%d" % (
    a['files'], a['packages'], a['pkg_edges'], a['lock_total'], a['lockdial_total'],
    b['files'], b['packages'], b['pkg_edges'], b['lock_total'], b['lockdial_total']))
for k in ('files', 'packages', 'pkg_edges', 'lock_total', 'lockdial_total'):
    assert a[k] == b[k], "%s 变了（%s→%s）：本批只在锁内拍快照、锁外发布，不该动结构或站点账" % (k, a[k], b[k])
ma, mb = a['pkg_module'], b['pkg_module']
diff = [p for p in set(ma) | set(mb) if ma.get(p) != mb.get(p)]
print("  包归属差异 %d 条%s" % (len(diff), (" 例:%s" % diff[:4]) if diff else ""))
assert not diff, "包归属不该有任何漂移"
ea = set(map(tuple, a['pkg_edge_list'])); eb = set(map(tuple, b['pkg_edge_list']))
print("  边差 少%d 多%d" % (len(ea - eb), len(eb - ea)))
assert ea == eb, "import 边集变了（快照骨架落在 tunnel 包内，不该新增跨包边）"
allow = {'head', 'lex_removed_ranges', 'lines'}
ch = {k: (a.get(k), b.get(k)) for k in set(a) | set(b) if a.get(k) != b.get(k)}
print("  变动键 %s" % sorted(ch))
assert set(ch) <= allow, "超出允许面的键：%s" % sorted(set(ch) - allow)
# 方向判据不读 ch（值没变时键根本不在里面）：本批主张是"锁账原地不动"，两侧都得是 0
assert a['lockdial_total'] == 0 and b['lockdial_total'] == 0, \
    "S_lockdial 不在零位（%s→%s）⇒ 基线被别的批动过，本腿的对照失效" % (a['lockdial_total'], b['lockdial_total'])
assert b['lex_removed_ranges'] >= a['lex_removed_ranges'], \
    "注释段数 %s→%s 下降 ⇒ 剥离面缩水，须单独立账" % (a['lex_removed_ranges'], b['lex_removed_ranges'])
ns = subprocess.run(["git", "-C", sys.argv[3], "diff", "--numstat", "HEAD", "--", "src"],
                    capture_output=True, text=True).stdout.split("\n")
rows = [(int(l.split("\t")[0]), int(l.split("\t")[1]), l.split("\t")[2]) for l in ns if l.strip()]
if not rows:
    d = subprocess.run(["git", "-C", sys.argv[3], "show", "--numstat", "--format=", "HEAD", "--", "src"],
                       capture_output=True, text=True).stdout.split("\n")
    rows = [(int(l.split("\t")[0]), int(l.split("\t")[1]), l.split("\t")[2]) for l in d if l.strip()]
net = sum(p - m for p, m, _ in rows)
print("  numstat：%s ｜ 净增 %+d vs facts.lines 净增 %+d" %
      ([f"{f}:+{p}/-{m}" for p, m, f in rows], net, b['lines'] - a['lines']))
assert len(rows) == 1 and rows[0][2] == 'src/tunnel/tunnel.cj' and net == b['lines'] - a['lines'], \
    "src 改动集或行数净增与 facts 对不上 ⇒ 有没点名的件被动过"
print("  ⇒ 图不退化，且 lockdial_total 两边皆 0、lex_removed_ranges %s→%s、lines %+d 都在账上" % (
    a['lex_removed_ranges'], b['lex_removed_ranges'], b['lines'] - a['lines']))
PY
run "cd $REC && python3 ../gate/mas.py" 2>&1 | tee "$O/mas191.log" | tail -4
[ "${PIPESTATUS[0]}" = 0 ] || miss="$miss mas.py rc=${PIPESTATUS[0]} ⇒ 记录件辅助腿压根没跑成（票 24 F9）"
run "cd $REC && python3 ../gate/bound.py --against facts.190base.json" 2>&1 | tee -a "$O/mas191.log" | tail -8
[ "${PIPESTATUS[0]}" = 0 ] || miss="$miss bound.py rc=${PIPESTATUS[0]} ⇒ 图不退化对照没跑成（票 24 F9）"

echo "== 3) 静态门禁 facts + g1/g2/g3 + legs all =="
bash "$G/run_gate.sh" facts 191 2>&1 | tail -3; rcF=${PIPESTATUS[0]}
bash "$G/run_gate.sh" check g1,g2,g3 2>&1 | tail -14; rcG=${PIPESTATUS[0]}
echo "  门禁退出码：facts=$rcF check(g1,g2,g3)=$rcG（两者须 0）"
[ "$rcF" = 0 ] || { echo "STEP191 ABORT：facts 采集失败（退出码 $rcF），不得带着旧 facts 跑判定"; exit 1; }
[ "$rcG" = 0 ] || { echo "STEP191 ABORT：g1/g2/g3 相对 baseline 变红（退出码 $rcG）⇒ 先看红项再谈入树"; exit 1; }
run "cd $G && python3 facts_guard.py $REPO $O/facts.191.ld.json" 2>&1 | tail -2
cmp -s "$O/facts.191.json" "$O/facts.191.ld.json" \
  || { echo "STEP191 ABORT：run_gate 现采与哨兵链用的采集件不同（坑 631）⇒ 重采 ld 件再跑"; exit 1; }
echo "  采集件两路同批：facts.191.json == facts.191.ld.json"
run "cd $G && python3 judge.py --facts $G/out/facts.191.json --baseline $O/baseline.json --legs all" 2>&1 \
  | tail -2 | tee "$O/step191.legsall.txt"
grep -q 'VERDICT: GREEN' "$O/step191.legsall.txt" || { echo "STEP191 ABORT legs=all 不是 GREEN"; exit 1; }

echo "== 4) 归档上一批 g0 读数（按实测 pass 数命名，绝不覆盖，坑 528）=="
for f in g0.log g0_r1.log g0_r2.log g0_r3.log g0_build.log; do
  [ -f "$O/$f" ] || continue
  n=$(grep -oE 'pass=[0-9]+' "$O/$f" | tail -1 | cut -d= -f2)
  tgt="${O}/${f%.log}.${n:-nonum}.log"
  [ "$tgt" = "$O/$f" ] && continue
  if [ -e "$tgt" ]; then echo "  SKIP $f -> $(basename "$tgt")（归档已存在）"
  else cp -p "$O/$f" "$tgt"; echo "  归档 $f -> $(basename "$tgt")"; fi
done

echo "== 5) 全量三轮（期望 pass=$WANT_FULL/轮 = 基数 $FULL_BASE + 净增 $PLUS）=="
# 防串味（承 step190 §5）：§4 是 **cp** 归档，旧 g0.log 仍在原位 ⇒ 判定前 mv 摘走，并核 run_gate 退出码。
[ -f "$O/g0.log" ] && mv -f "$O/g0.log" "$O/g0.log.pre191"
bash "$G/run_gate.sh" g0 2>&1 | tail -8; rc0=${PIPESTATUS[0]}
[ "$rc0" = 0 ] || { echo "STEP191 ABORT：run_gate.sh g0 退出码 $rc0 ⇒ 不许拿旧读数判绿"; exit 1; }
[ -s "$O/g0.log" ] || { echo "STEP191 ABORT：g0 退出码 0 但 $O/g0.log 缺失/零字节（坑 536）"; exit 1; }
grep -E '^round' "$O/g0.log" | tail -3
bad=$(grep -cE "^round[0-9]+ rc=0 exc=0 pass=$WANT_FULL fail=0" "$O/g0.log")

chown zen:zen "$O/g0"*.log "$O/step191"*.log "$O/mas191.log" "$O/facts.190base.json" \
  "$O/facts.191"*.json "$O/teeth190a"*.log "$O/teeth190a.*.red" \
  "$O/tunnel.cj.post191" "$O/t_snapshot190.cj.post191" 2>/dev/null
chown zen:zen "$REC/facts.full.json" "$REC/mas_cut.json" "$REC/bound.json" 2>/dev/null
echo "STEP191: $([ "$bad" = 3 ] && echo OK || echo NEEDS-LOOK) rid=$RID  (全量合格轮 $bad/3，pass 期望 $WANT_FULL=基数 $FULL_BASE + 净增 $PLUS)"
DONE=1
echo done
