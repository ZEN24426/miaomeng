#!/bin/bash
# 批 189 入树链（脚本号 = 批号 + 3 ⇒ 192）：Step 3-② 收盘腿的前腿 —— #177 注释勘误 + #178 顺序哨兵补牙回灌
#   + #179⑤ nc191 busy 正则，**没有 src 逻辑改动、没有新增/删除任何测试判据**。
#
# fork 自 /home/zen/MiaoMeng/miaomeng/tools/refactor-gate/gate/step191.sh（510 行；191 系一字不改，本件独立成链）。
# 相对 191 的变更点（逐条带出处，本仓规矩）：
#   C1 改动集重锚：批 188 是「src 恰一件 tunnel.cj」，批 189 是「src 恰三件（executor/provider/tunnel）各 ±1 行
#      + verify 两件（t_ruleset175 ±3 / t_mutex180 ±1）+ 台架 teeth190a.sh ±1 + nc191.sh +3/−2
#      + order191.py/.sh 九臂重写 + 新增冻结件 order191.legacy188.py、records/order191.teeth.188.txt」。
#      锚表一律**现取**：PRE = `git show HEAD:<path>` 的 blob sha12（HEAD=85f0189 批 189 预备，src/tools 仍是
#      批 188 原样）与 /home/zen/cjtmp/b189bak/pre.sha12（非 git 的 verify 件用 b189bak 改前副本）；
#      POST = /home/zen/cjtmp/b189bak/post.sha12（sha12 + 行数字段，实测 2026-12-20 17:45）。两表交叉自证：
#      HEAD blob 必须逐条 == pre.sha12 锚（不等 ⇒ 锚表过期，先重采再跑本腿）。
#   C2 新增「注释-only」机器判据（本批唯一的行为主张）：对五件 cj 文件做
#      strip_cj(现件) 与 strip_cj(改前件) 逐行 rstrip 后比对 ⇒ 全等；且改动行两版都以行首 // 起、
#      件内行数零增减。词法口径复用 $G/lex_strip.py（与 nc188/190/191、order191 v3 同尺，坑 640）。
#      实测 2026-12-20 17:5x：五件全过；若有人改了任何非注释字符，rstrip 后立刻不等（反证形状=改一个标识符）。
#   C3 六处臂账硬编码之 step 侧两处（工单 stage/ORDER191-FIX-189.md §5b）：
#      step191.sh:288 的 grep 'ORDER191: OK 六臂' → 退**真静态前缀** 'ORDER191: OK'；
#      step191.sh:293 的臂账 ≠ 6/6/0 → **自洽断言** ON==OP、OF==0、ON>0（整行锚定捕获组 + 数字校验），
#      再与驱动 $G/order191.sh 的 ARMS 列表**实测计数**（drv_arms，实测 9）交叉一次。写死 6 或 9 都违坑 648①。
#   C4 面侧零增减：三张旧面 sha 锚（185A aff532c3dbb6 / 189A 59634405ec69 / 190A 756aa1daa8a8，
#      出处 records/SNAP-191-174.md:48/58 + 现树实测）+ main.cj sha 必须 == records/tree191.manifest 里的
#      登记值（现取，非写死）⇒ 面登记表没动。
#   C5 WANT_FULL **现取**于 $O/g0.log.pre192 的三轮实印（整行锚定 + 三轮唯一性 + 单值断言），
#      期望常量 15659 只做交叉（出处 AGENTS 批 188 基线 + stage/COMMENTS-189.md:14「期望仍是 15659/轮」）。
#      PLUS=0：本批若全量数变了，说明有人删/加了判据 ⇒ 那才是红。
#   C6 teeth190a 八臂读数的指向换了：批 189 没重跑 teeth190a（它验的是行为面，本批行为面零动），
#      所以 step191 §⑤ 的「起点 sha == 现树 sha」在这里是**错的尺**（当批永红）。改成
#      「起点 sha == 批 188 改前锚（$BAK/pre.sha12 现取，值 813d359817cf）」——未提交/已提交两态同尺，
#      并靠 C2 的 strip 等式证明现树与那棵树只差注释。还原行（RESTORE sha / face190 sha）照旧逐条复查。
#   C7 顺序牙串：旧 5 条从 records/order191.teeth.188.txt **现取条数**（不写死 5），追加 3 条点名串
#      （出处 stage/ORDER191-FIX-189.md:140：只存在于块注释 / 只存在于行尾注释 / 早开早关）逐字核；
#      追加后 teeth sha 必须换（== $O/order191.teeth.txt 现算，实测 c180609b2f4e）。
#   C8 基线腿方向反转：批 188 是「除 head+已归因 lines 外零漂」；批 189 主张**行数零漂移** ⇒
#      baseline.lines 必须 == 现采 facts.lines（等行替换不成立就是红），head 键改为「祖先校验 + 显式豁免」
#      （实测 records/baseline.json head=ea6132c，HEAD=85f0189，中间隔着批 188 提交与两个批 189 预备提交，
#      merge-base --is-ancestor 实测过）。是否随批重定基线（head→新值）见 CHANGES-192.md TODO-M1。
#   C9 台架↔仓内对拍：件数由 CMP 数组 **实测长度** 得出（不再写死 26，坑 648①）；清单剔掉了 step191.sh:123/124
#      重复登记的 teeth190a.sh（重复项让 n24 恒多 1，坑 542 同族），新增 order191.legacy188.py 与 192 三件。
#      ⚠ 实测（2026-12-20 17:5x）$G/teeth190a.sh 仍是改前旧件（6ceba1c04e33 ≠ 仓内 dec9512a4abc）⇒
#      本腿 §② 首跑必红在该件，这是**设计行为**（坑 542），处置是同步台架副本，不是把条目摘掉。
#   C10 root 守卫先于一切副作用（坑 529 + 工单 §5c 末条）：id 检查排在 mkdir / tee / rid 写入 / flock 之前；
#      busy 等待列表与 gate/order191.sh:58-62 逐字对齐（含 close[0-9]+[a-z]*\.sh$、order191\.sh$、nc[a-z]*[0-9]+\.sh$）。
#
# 主证七条（判定链结构照 step191，锚全部换成批 189 的对象）：
#   ① 改动集恰为批 189 清单 + pre/post 两表交叉 + 注释-only strip 等式 + 注入痕 0 + 旧口径三代码树残留 0；
#   ② 台架 ↔ 仓内逐字节一致（坑 542），件数实测（含 192 三件自身）；
#   ③ 面锚点：185A 40 条（17/2/7/11/3）、189A 26 条（八组 3/3/4/3/2/4/4/3）、190A 35 条（六组 3/12/4/5/7/4）
#      三 sha 一字不换 + main.cj 未动 + t_ruleset175=24 / t_mutex180 行首 9（出现 10，差值=1 条行首 // 注释行，
#      算式见 §③b；工单 COMMENTS-189.md:139-140 要求固化写清算式；「有一行含两次」的说法实测不成立，
#      实测为「一行各一次、其中一行是注释」，见 CHANGES-192.md R2）；
#   ④ 哨兵链闭合（teeth163 7 / 164 10 / 165 11、test_lex_strip、NC188/190/191 OK 且新于基线）；
#   ⑤ teeth190a 八臂在盘且指向 HEAD 树（C6）；⑤b order191 九臂消费端（C3/C7）；
#   ⑥ 基线自洽（50 键、非 head 键 == 现采、lines 零漂、S_lockdial 站点账空、pattern 未换）；
#   ⑦ 全量三轮 pass=WANT_FULL(现取 15659) fail=0，PLUS=0。
#
# 纪律：坑 435/563 开头等 NC/套跑/反证/顺序哨兵腿；坑 468/529 root 启动、构建与跑测一律 zen 经 runuser；
#      坑 469 只认 cjpm build success 恰 1；坑 499 前置不齐不许空跑记绿；坑 528 归档不覆盖；
#      坑 536 零字节读数 FATAL；坑 541 zen 可写/可硬链；坑 561/580 判定行 tee 落盘；
#      坑 631 吃现成 facts 的件必须先证明"件与树同批"；坑 646/648 抽取一律整行锚定 + 单值断言。
set -u
export LC_ALL=C
G=${G:-/home/zen/cjtmp/gate}
O=$G/out
REPO=${REPO:-/home/zen/MiaoMeng/miaomeng}
S=${VSRC:-/home/zen/MiaoMeng/verify/src}
REC=$REPO/tools/refactor-gate/records
GG=$REPO/tools/refactor-gate/gate
BAK=${BAK:-/home/zen/cjtmp/b189bak}            # 批 189 改前/改后指纹表所在（锚表，不是判定逻辑的绝对路径依赖）
DEL=${DEL:-/home/zen/cjtmp/b189}               # 批 192 三件的交付定稿目录（bench 副本须与定稿逐字节一致，§② 用）
FACE185=$S/t_realnest185.cj
FACE189=$S/t_matchlock189.cj
FACE190=$S/t_snapshot190.cj
MAIN=$S/main.cj
TUNREL=src/tunnel/tunnel.cj
TUN=$REPO/$TUNREL
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'

# ---- 期望常量（每条注明出处；能从盘上现取的都现取，这里只留"尺本身"）----
SHA185=${SHA185:-aff532c3dbb6}                 # 出处 records/SNAP-191-174.md:48 表 + 现树实测（批 183 起未换）
SHA189=${SHA189:-59634405ec69}                 # 出处 records/SNAP-191-174.md:57 区 + AGENTS（批 187 立）
SHA190=${SHA190:-756aa1daa8a8}                 # 出处 records/SNAP-191-174.md:58（批 188 立）
WANT185=${WANT185:-40}                          # 185A 判据数（step191.sh:45 同值）
WANT189=${WANT189:-26}                          # 189A 判据数（step191.sh:46 同值）
WANT190=${WANT190:-35}                          # 190A 判据数（step191.sh:47 同值；本批只验"没动"）
WANT_RSCHK=${WANT_RSCHK:-24}                    # t_ruleset175 的 check( 计数（step191.sh 系历史锚 + 现取交叉 §③b）
WANT_MUCHK=${WANT_MUCHK:-9}                     # t_mutex180 行首 check(（COMMENTS-189.md:112/139-140）
WANT_KEYS=${WANT_KEYS:-50}                      # 基线 50 键是设计（judge.py:51 BASELINE_EXEMPT，AGENTS 坑 636）
WANT_LD=${WANT_LD:-0}                           # S_lockdial 基线 0（批 187 起；新增即红）
WANT_LOCK=${WANT_LOCK:-730}                     # 全树锁数（step191.sh:54 同值；本批"形状账零动"对象）
WANT_TLOCK=${WANT_TLOCK:-25}                    # tunnel.cj 自身 .lock()（step191.sh:55 同值）
WANT_FILES=${WANT_FILES:-481}                   # 件数账（step191.sh:56 同值）
WANT_NPUB=${WANT_NPUB:-6}                       # tunnel.cj 行级发布点数（post 形状；step191.sh:108 同值）
EXPECT_FULL=${EXPECT_FULL:-15659}               # 批 188 全量基线（AGENTS；只作 §5 前的交叉，判定用现取值）
PLUS=0                                          # 批 189 面条数零增减 ⇒ 净增必须为 0（C5）
run(){ runuser -u zen -- bash -c "$ENV; $1"; }
sha12_of(){ [ -s "$1" ] && sha256sum "$1" | cut -c1-12 || echo MISSING; }
lines_of(){ wc -l < "$1" 2>/dev/null || echo -1; }
head_sha12(){ git -C "$REPO" show "HEAD:$1" 2>/dev/null | sha256sum | cut -c1-12; }
# 锚表现取：post.sha12 行形如「0dd6241d63c2 tunnel.cj 行=1337」；pre.sha12 行形如「813d… miaomeng/src/tunnel/tunnel.cj」
post_sha(){ awk -v F="$1" '$2==F{print $1}' "$BAK/post.sha12"; }
post_lines(){ awk -v F="$1" '$2==F{split($3,a,"行=");print a[2]}' "$BAK/post.sha12"; }
pre_sha(){ awk -v F="$1" '{n=split($2,p,"/"); if(p[n]==F) print $1}' "$BAK/pre.sha12"; }
drv_arms(){ awk '/^ARMS=\(/{f=1} f{print} f && /\)$/{f=0}' "$1" | grep -oE '"[A-Z][A-Za-z0-9_]*:' | wc -l; }

# ---- root 守卫先于一切副作用（C10；step191 把 mkdir/tee/rid 排在 id 检查之前，本件修正）----
[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
exec 9>/tmp/step192.lock
flock -n 9 || { echo "FATAL 已有另一条 step192 持锁 ⇒ 坑 435 不许并发"; exit 1; }
mkdir -p "$O"
RID="r$(date +%Y%m%d%H%M%S)-$$"
echo "$RID" > "$O/step192.rid"
DONE=0
trap 'rc=$?; [ "$DONE" = 1 ] || echo "STEP192: NEEDS-LOOK rid=$RID (异常退出 rc=$rc @$(date +%T)，判定行由 trap 兜底，坑 561/580)"' EXIT
exec > >(tee "$O/step192.log") 2>&1
[ -s "$BAK/post.sha12" ] || { echo "FATAL 缺改后指纹锚 $BAK/post.sha12（坑 536）⇒ 本腿没有验收对象"; exit 1; }
[ -s "$BAK/pre.sha12" ] || { echo "FATAL 缺改前指纹锚 $BAK/pre.sha12（坑 536）⇒ 方向①（sha 必须换）没有对照侧"; exit 1; }
[ -s "$BAK/t_ruleset175.cj" ] && [ -s "$BAK/t_mutex180.cj" ] \
  || { echo "FATAL 缺 verify 改前副本（b189bak/）⇒ 非 git 件的 PRE 侧与 strip 等式没有对照物"; exit 1; }

MYPG=$(ps -o pgid= -p $$ | tr -d ' ')
busy(){ local p g; for p in $(pgrep -f "$1"); do g=$(ps -o pgid= -p "$p" 2>/dev/null | tr -d ' '); [ -z "$g" ] && continue; [ "$g" = "$MYPG" ] && continue; return 0; done; return 1; }
# 与 gate/order191.sh:58-62 逐字对齐（C10；step191.sh:79-81 少了 close 通配的 [a-z]* 尾，一并统一）
BUSY_PATS=( 'run_gate\.sh g0$' 'step[0-9]+[a-z]*\.sh$' 'close[0-9]+[a-z]*\.sh$' 'chain1[0-9][0-9]perf\.sh$'
            'load1[0-9a-z]*\.sh$' 'quiet1[0-9]+\.sh$' 'teeth[0-9]+[a-z]*\.sh$' 'nc[a-z]*[0-9]+\.sh$' 'order191\.sh$' )
anybusy(){ local p; for p in "${BUSY_PATS[@]}"; do busy "$p" && return 0; done; return 1; }
echo "== 0) 等 NC / 套跑 / 入树腿 / 改形状反证 / 顺序哨兵腿退出（坑 435/563）=="
nw=0
while anybusy; do
  sleep 15; nw=$((nw + 1))
  [ $((nw % 4)) -eq 0 ] && echo "  仍在等 $((nw * 15))s：占用者 $(pgrep -af 'run_gate\.sh g0$|nc[a-z]*[0-9]+\.sh$|step1[0-9]+.*\.sh$|close1[0-9]+.*\.sh$|teeth.*\.sh$|order191\.sh$|load1.*\.sh$|quiet1.*\.sh$' | grep -v "$MYPG" | head -3 | tr '\n' ' ')"
done
echo "  前序已退出 $(date +%T)（等了 $((nw * 15))s）"

# ---- WANT_FULL 现取（C5）----
G0P=$O/g0.log.pre192
[ -s "$G0P" ] || { echo "FATAL 缺 $G0P（批 188 全量留痕）⇒ 面零增减的对照断了（坑 536）"; exit 1; }
FR=$(grep -cE '^round[0-9]+ rc=0 exc=0 pass=[0-9]+ fail=0 [0-9]{2}:[0-9]{2}:[0-9]{2}$' "$G0P")
[ "$FR" = 3 ] || { echo "FATAL g0.log.pre192 合格实印行 $FR ≠ 3（整行锚定）⇒ 对照侧不是三轮全绿"; exit 1; }
FULL_BASE=$(sed -nE 's/^round1 rc=0 exc=0 pass=([0-9]+) fail=0 .*$/\1/p' "$G0P" | head -1)
case "${FULL_BASE:-x}" in ''|*[!0-9]*) echo "FATAL 从 g0.log.pre192 抽不出 pass 数（抽取式与实印不同源，坑 646）"; exit 1;; esac
[ "$(sed -nE 's/^round[0-9]+ rc=0 exc=0 pass=([0-9]+) fail=0 .*$/\1/p' "$G0P" | sort -u | wc -l)" = 1 ] \
  || { echo "FATAL g0.log.pre192 三轮 pass 数不唯一 ⇒ 对照侧本身不自洽"; exit 1; }
WANT_FULL=${WANT_FULL:-$((FULL_BASE + PLUS))}
[ "$WANT_FULL" = "$((FULL_BASE + PLUS))" ] \
  || { echo "FATAL WANT_FULL=$WANT_FULL ≠ 现取基数 $FULL_BASE + 净增 $PLUS ⇒ 别只覆盖结果数"; exit 1; }
[ "$WANT_FULL" = "$EXPECT_FULL" ] || { echo "FATAL 现取基数 $FULL_BASE + $PLUS = $WANT_FULL ≠ 期望 $EXPECT_FULL（AGENTS 批 188 基线）⇒ 先核 g0.log.pre192 是不是这轮的对照"; exit 1; }
echo "  全量基数现取：g0.log.pre192 round1..3 pass=$FULL_BASE，净增 $PLUS（批 189 面零增减）⇒ WANT_FULL=$WANT_FULL"

miss=""
# ---- ① 改动集 + 锚表 + 注释-only 等式 ----
git -C "$REPO" rev-parse --verify HEAD >/dev/null 2>&1 \
  || { echo "FATAL $REPO 里 git 读不到 HEAD ⇒ 改动集尺是空转的（坑 588），不许继续"; exit 1; }
HEAD7=$(git -C "$REPO" rev-parse --short=7 HEAD)
echo "  HEAD=$HEAD7（批 189 预备已提交；#177/#178 落盘在工作区未提交）"
chS=$(git -C "$REPO" diff --name-only HEAD -- src | sort | tr '\n' ' ')
if [ "$chS" = "src/hub/executor/executor.cj src/rules/provider/provider.cj src/tunnel/tunnel.cj " ]; then
  echo "  src 改动集恰为批 189 三件（未提交态）"
elif [ -z "${chS// }" ]; then
  git -C "$REPO" show "HEAD:$TUNREL" | grep -q 'publishSnapshot(snap)' \
    || { echo "FATAL src 改动集为空且 HEAD 的 $TUNREL 没有发布形状 ⇒ 本批根本没入树"; exit 1; }
  echo "  src 改动集=[] ⇒ 批 189 已提交，改核 HEAD 形状（发布点在树；锚表比对降级为 HEAD-vs-HEAD）"
else
  miss="$miss src 改动集=[$chS] ≠ 批 189 三件清单 ⇒ 有没点名的件被改动或本批件没落盘"
fi
# 每 src 件 numstat 恰 ±1/1（COMMENTS-189.md §①②③）
for f in src/hub/executor/executor.cj src/rules/provider/provider.cj src/tunnel/tunnel.cj; do
  n=$(git -C "$REPO" diff --numstat HEAD -- "$f")
  [ "$n" = "1	1	$f" ] || miss="$miss $f numstat=[$n] ≠ +1/-1 ⇒ 勘误不是等行替换（形状账会漂）"
done
# 锚表：name|现件|仓内相对路径(空=非 git 件，PRE 用 BAK 副本)|期望改动行数|首个改动行号
#（行号出处：stage/COMMENTS-189.md §①–§⑥ 与 AGENTS 批 189 条目：389 / 24 / 764 / 21-23 / 8 / 30）
CHG=( "executor.cj|$REPO/src/hub/executor/executor.cj|src/hub/executor/executor.cj|1|389"
      "provider.cj|$REPO/src/rules/provider/provider.cj|src/rules/provider/provider.cj|1|24"
      "tunnel.cj|$TUN|$TUNREL|1|764"
      "t_ruleset175.cj|$S/t_ruleset175.cj||3|21"
      "t_mutex180.cj|$S/t_mutex180.cj||1|8"
      "teeth190a.sh|$GG/teeth190a.sh|tools/refactor-gate/gate/teeth190a.sh|1|30" )
declare -A PRREF=( )   # 仓内件的 PRE 对照源：未提交态=HEAD；已提交态=回溯到 blob==pre 锚的那一笔
for ent in "${CHG[@]}"; do
  IFS='|' read -r nm path rel nexp fl <<<"$ent"
  psha=$(pre_sha "$nm"); qsha=$(post_sha "$nm"); qln=$(post_lines "$nm")
  [ -n "$psha" ] && [ -n "$qsha" ] || { miss="$miss 锚表 $nm 缺 pre 或 post 行（$BAK）"; continue; }
  [ "$psha" != "$qsha" ] || { miss="$miss $nm 的 pre/post 锚相同（$psha）⇒ 勘误锚表本身没换件，方向①失效"; continue; }
  cur=$(sha12_of "$path")
  [ "$cur" = "$qsha" ] || miss="$miss $nm 现件 sha=$cur ≠ post 锚 $qsha ⇒ 落盘状态与 b189bak/post.sha12 不同批（坑 631）"
  [ "$cur" != "$psha" ] || miss="$miss $nm 现件 sha 仍是批 188 值（$psha）⇒ 内容 sha 没换，勘误没落地（方向①）"
  if [ -n "$rel" ]; then
    hb=$(head_sha12 "$rel")
    if [ "$hb" = "$psha" ]; then
      PRREF[$nm]=HEAD
    elif [ "$hb" = "$qsha" ]; then
      pc=""
      for c in $(git -C "$REPO" log --format=%H -n 30 -- "$rel"); do
        [ "$(git -C "$REPO" show "$c:$rel" 2>/dev/null | sha256sum | cut -c1-12)" = "$psha" ] && { pc=$c; break; }
      done
      [ -n "$pc" ] || miss="$miss $nm 的 HEAD 已是 post 态但近 30 笔提交里找不到 blob=$psha 的改前件 ⇒ 注释-only 等式没有对照源"
      PRREF[$nm]=$pc
    else
      miss="$miss $nm 的 HEAD blob（$hb）既非 pre 锚（$psha）也非 post 锚（$qsha）⇒ 混入了没点名的第三方改动"
      PRREF[$nm]=HEAD
    fi
    gotfl=$(git -C "$REPO" diff "${PRREF[$nm]:-HEAD}" -U0 -- "$rel" \
            | awk -F'[ ,]+' '/^@@/{split($3,a,"+");print a[2];exit}')
  else
    bk=$(sha12_of "$BAK/$nm")
    [ "$bk" = "$psha" ] || miss="$miss $nm 的 BAK 改前副本（$bk）≠ pre 锚（$psha）⇒ 非 git 件对照侧被换过"
    gotfl=$(diff "$BAK/$nm" "$path" | awk '/^[0-9]+(,[0-9]+)?c/{split($0,x,"c");split(x[2],y,",");print y[1];exit}')
  fi
  [ "${gotfl:-x}" = "$fl" ] || miss="$miss $nm 首个改动行=$gotfl ≠ 工单行号 $fl ⇒ 勘误落错了位置（或对照源不对）"
  [ "$(lines_of "$path")" = "$qln" ] || miss="$miss $nm 现件行数=$(lines_of "$path") ≠ post 锚行数 $qln ⇒ 行数漂了，不是等行替换"
done
echo "  锚表 ${#CHG[@]} 件（实测计数）：现件 sha==post、HEAD/BAK==pre、pre!=post、行数与首个改动行号逐件核对"
# teeth190a.sh 不是 .cj，strip_cj 尺不适用（坑 640 的边界）：改用 numstat + 行首 # 的双件套
tline=$(sed -n '30p' "$GG/teeth190a.sh")
case "$tline" in \#*) : ;; *) miss="$miss teeth190a.sh 第 30 行不是 # 注释（[$tline]）⇒ 改到了脚本逻辑，#177 不含台架逻辑改动";; esac
# 台架滚动的另三件（post.sha12 有、pre.sha12 无 ⇒ PRE 侧现取 HEAD blob；legacy/teeth 锚是新增件，无 PRE）
GATE_POST=( "nc191.sh|$GG/nc191.sh|tools/refactor-gate/gate/nc191.sh"
            "order191.py|$GG/order191.py|tools/refactor-gate/gate/order191.py"
            "order191.sh|$GG/order191.sh|tools/refactor-gate/gate/order191.sh"
            "order191.legacy188.py|$GG/order191.legacy188.py|"
            "order191.teeth.188.txt|$REC/order191.teeth.188.txt|" )
for ent in "${GATE_POST[@]}"; do
  IFS='|' read -r nm path rel <<<"$ent"
  qsha=$(post_sha "$nm"); qln=$(post_lines "$nm")
  [ -n "$qsha" ] || { miss="$miss post.sha12 里没有 $nm 行（锚表与工单清单不同源）"; continue; }
  cur=$(sha12_of "$path")
  [ "$cur" = "$qsha" ] || miss="$miss $nm 现件 sha=$cur ≠ post 锚 $qsha"
  [ "$(lines_of "$path")" = "$qln" ] || miss="$miss $nm 现件行数=$(lines_of "$path") ≠ post 锚行数 $qln"
  [ -z "$rel" ] || { hb=$(head_sha12 "$rel"); [ "$hb" != "$cur" ] || miss="$miss $nm 相对 HEAD 没变 ⇒ 九臂回灌/正则补链没落到仓内件"; }
done
# 冻结件自证（本批最锋利的一条，全部现取）：legacy188 == HEAD 的旧 order191.py，且 != 新 order191.py
LEG_SHA=$(sha12_of "$GG/order191.legacy188.py")
O188_SHA=$(head_sha12 tools/refactor-gate/gate/order191.py)
[ "$LEG_SHA" = "$O188_SHA" ] \
  || miss="$miss order191.legacy188.py（$LEG_SHA）≠ HEAD 批次的 order191.py（$O188_SHA）⇒ 「冻结的批 188 六臂旧尺」名不副实"
[ "$LEG_SHA" != "$(sha12_of "$GG/order191.py")" ] || miss="$miss 冻结旧尺与新尺同值 ⇒ order191.sh 的假绿自证腿会静默失效"
# 新尺的九臂实测（与 §⑤b 消费端同一把）
NDRV=$(drv_arms "$GG/order191.sh")
[ "$NDRV" -gt 0 ] || miss="$miss 从 $GG/order191.sh 数不出 ARMS 臂数（驱动形状变了，抽取式失效，坑 646）"
echo "  驱动实测臂数=$NDRV（现取；消费端判定行一律插值，不写死 6/9）"
# nc191.sh 的 #179⑤ 落点（串本身现取比对；批 189 只补 busy 与等待文案）
# 探针只钉「busy 里出现了 order191 这条腿，且以 .sh$ 收尾」，不钉转义写法（现场是 order191\.sh$，
# 写成 order191[.]sh$ 的定长子串会因转义风格不同而假红——判定的是"有没有这条腿"，不是"用哪种反斜杠"）。
blin=$(grep -F "busy 'order191" "$GG/nc191.sh" | head -1)
case "$blin" in *".sh\$'"*) : ;; *) blin=;; esac
[ -n "$blin" ] || miss="$miss nc191.sh 的 busy 循环里没有 order191 这条腿（或锚没收在 .sh\$' 里）⇒ #179⑤ 没落地（工单 §2 末条）"
# 注入痕（产品树 + 面树）
nMark=$(grep -rl '__nc191_\|NC191 诱饵\|NC-191-\|TEETH190A\|ORDER191 [GHI] ' "$REPO/src" "$S" 2>/dev/null | wc -l)
[ "$nMark" = 0 ] || miss="$miss 产品树/面树里有注入痕残留 $nMark 文件 ⇒ 上一臂没还原干净（坑 489/620）"
# 旧口径残留（方向④）：**三处代码树 0**，不是全仓 0（COMMENTS-189.md:114-121；全仓另有 records/stage 留痕，
# "文档留痕 N 处"不进判定行——工单自己就是计数参与者，N 每加一段引文就漂）
RES_PAT='坑待立\|Cangjie Mutex 不可重入\|NEVER_FACE'
res3=0
for tree in "$REPO/src" "$S" "$GG"; do
  c=$(grep -rc "$RES_PAT" "$tree" 2>/dev/null | awk -F: '{s+=$2} END{print s+0}')
  [ "$c" = 0 ] || { echo "  !! $tree 旧口径残留 $c 处"; res3=$((res3 + c)); }
done
[ "$res3" = 0 ] || miss="$miss 旧口径残留在三处代码树非 0（$res3）⇒ #177 勘误没扫干净"
spill=$(grep -rn "$RES_PAT" "$REPO" --exclude-dir=.git 2>/dev/null \
        | grep -v 'tools/refactor-gate/records/' | grep -v 'tools/refactor-gate/stage/' | wc -l)
[ "$spill" = 0 ] || miss="$miss 三处代码树之外（records/stage 亦非）还有旧口径残留 $spill 处 ⇒ 残留外溢，允许域清单要更新"
echo "  旧口径残留：src/verify-src/gate 三树 0，仓内其余命中全部位于 records+stage（外溢 $spill，现取计数，不进判定行）"
# ---- ①b 注释-only 机器判据（C2；词法口径与 order191 v3 同尺，坑 640；仅 .cj 五件）----
cnargs=()
for ent in "${CHG[@]}"; do
  IFS='|' read -r nm path rel nexp fl <<<"$ent"
  case "$nm" in *.cj) cnargs+=("$ent|${PRREF[$nm]:-}") ;; esac
done
cn=$(python3 - "$G" "$REPO" "$S" "$BAK" "${cnargs[@]}" <<'PY'
import subprocess, sys, os
gp, repo, vsrc, bak = sys.argv[1:5]
sys.path.insert(0, gp)
from lex_strip import strip_cj
def rstrip_lines(text):
    return [l.rstrip() for l in strip_cj(text)[0].splitlines()]
bad = 0
for ent in sys.argv[5:]:
    nm, path, rel, nexp, fl, ref = ent.split("|")
    cur = open(path, errors="replace").read()
    if rel:
        pre = subprocess.run(["git", "-C", repo, "show", ref + ":" + rel],
                             capture_output=True, text=True).stdout
    else:
        pre = open(os.path.join(bak, nm), errors="replace").read()
    a, b = cur.splitlines(), pre.splitlines()
    ch = [i for i in range(len(a)) if i >= len(b) or a[i] != b[i]]
    if len(a) != len(b):
        print("  [BAD] %s 行数不等 %d/%d" % (nm, len(a), len(b))); bad += 1; continue
    if len(ch) != int(nexp):
        print("  [BAD] %s 改动行 %d 处 ≠ 工单清单 %s 处（行号 %s）" % (nm, len(ch), nexp, [i + 1 for i in ch][:6])); bad += 1; continue
    if not all(a[i].lstrip().startswith("//") and b[i].lstrip().startswith("//") for i in ch):
        print("  [BAD] %s 的改动行里有非 // 行首 ⇒ 动了代码/字符串，不是注释勘误" % nm); bad += 1; continue
    if rstrip_lines(cur) != rstrip_lines(pre):
        print("  [BAD] %s strip 后 rstrip 不等 ⇒ 注释外内容变了（行宽变化允许，代码不允许）" % nm); bad += 1; continue
    print("  [OK ] %s：%d 处改动全为 // 注释行，strip(现件)≡strip(改前件)（%d 行）" % (nm, len(ch), len(a)))
sys.exit(1 if bad else 0)
PY
) ; cnrc=$?
printf '%s\n' "$cn"
[ "$cnrc" = 0 ] || miss="$miss 注释-only 等式有件未过（rc=$cnrc，见上 [BAD] 行）⇒ #177 主张不成立"
echo "  注释-only 判据核了 ${#cnargs[@]} 件 .cj（实测计数；verify 两件 PRE 侧=b189bak 改前副本；teeth190a.sh 走行首 # 双件套）"
# ---- ② 台架 ↔ 仓内逐字节一致（坑 542；件数实测，C9）----
# 下面 CMP-BEGIN/END 之间的块与 close192.sh 的同名块必须逐字节一致（close192 §8 机器对拍，勿单侧改）。
# CMP-BEGIN
CMP=( gate.py judge.py lex_strip.py test_lex_strip.py facts_guard.py teeth163.py teeth164.py teeth165.py
      nc188.py nc188.sh nc189.py nc189.sh step189.sh close189.sh teeth189a.sh
      nc190.py nc190.sh step190.sh close190.sh teeth190a.sh
      nc191.py nc191.sh step191.sh close191.sh order191.py order191.sh order191.legacy188.py
      step192.sh close192.sh art192.sh )
# CMP-END
NLIST=${#CMP[@]}
n2=0; dup=$(printf '%s\n' "${CMP[@]}" | sort | uniq -d | tr '\n' ' ')
[ -z "${dup// }" ] || miss="$miss CMP 清单有重复件 [$dup]（step191.sh:123/124 就把 teeth190a.sh 登了两次）"
for f in "${CMP[@]}"; do
  newp=0
  case "$f" in step192.sh|close192.sh|art192.sh) newp=1;; esac
  [ -s "$G/$f" ] || { miss="$miss 缺台架件 $G/$f（坑 536）"; continue; }
  if [ "$newp" = 1 ]; then
    # 批 189 新产物：仓内侧要等本批收盘 git add 才存在，跑 step/close 时不能硬要求（否则恒红）。
    # 代之以「台架运行副本 == 交付定稿 $DEL/$f」；若仓内侧已登记，则升级为三方一致。红形：静默改 bench 副本。
    [ -s "$DEL/$f" ] || { miss="$miss 缺交付定稿 $DEL/$f（DEL 环境变量可覆盖）"; continue; }
    cmp -s "$G/$f" "$DEL/$f" || miss="$miss $f 台架副本 ≠ 交付定稿 ⇒ 跑的不是定稿（静默改动）"
    if [ -s "$GG/$f" ]; then
      cmp -s "$G/$f" "$GG/$f" || miss="$miss $f 已登记入仓但与台架不一致（坑 542）"
    fi
  else
    [ -s "$GG/$f" ] || { miss="$miss 缺仓内件 $GG/$f（坑 536）"; continue; }
    cmp -s "$G/$f" "$GG/$f" || miss="$miss $f 台架与仓内不一致（坑 542）⇒ 先双向对拍再跑本腿"
  fi
  n2=$((n2 + 1))
done
echo "  台架↔仓内点名 $n2/$NLIST 件（长度实测，勿写死，坑 648①）"
# ---- ③ 面锚点：三 sha 不换 + 判据数/分组尺 + main.cj 与登记表同值 ----
g185=$(sha12_of "$FACE185"); g189=$(sha12_of "$FACE189"); g190=$(sha12_of "$FACE190")
echo "  面 sha：185A=$g185(须$SHA185) 189A=$g189(须$SHA189) 190A=$g190(须$SHA190)"
[ "$g185" = "$SHA185" ] || miss="$miss 旧面 185A sha 漂了（$g185 ≠ $SHA185）⇒ 本批不许动面"
[ "$g189" = "$SHA189" ] || miss="$miss 旧面 189A sha 漂了（$g189 ≠ $SHA189）⇒ 本批不许动面"
[ "$g190" = "$SHA190" ] || miss="$miss 旧面 190A sha 漂了（$g190 ≠ $SHA190）⇒ 本批不许动面"
MAN191=$REC/tree191.manifest
[ -s "$MAN191" ] || { echo "FATAL 缺起点清单 $MAN191（坑 536）"; exit 1; }
mmain=$(awk '$2 ~ /verify\/src\/main\.cj$/{print $1}' "$MAN191" | head -1)
[ "${mmain:0:12}" = "$(sha12_of "$MAIN")" ] \
  || miss="$miss main.cj 现树 sha ≠ tree191.manifest 登记值 ⇒ 面登记表动了（本批主张是没动），面数账作废"
nChk=$(grep -c 'check("realnest185\.' "$FACE185" 2>/dev/null)
[ "${nChk:-x}" = "$WANT185" ] || miss="$miss 185A 判据数=${nChk:-空} ≠ $WANT185"
for grp in "marshal:17" "rawconfig:2" "premis:7" "provider:11" "chain:3"; do
  g=${grp%%:*}; want=${grp##*:}; got=$(grep -c "check(\"realnest185\.$g\." "$FACE185")
  [ "$got" = "$want" ] || miss="$miss 185A 组 $g 条数 $got ≠ $want"
done
n189=$(grep -c 'check("189 ' "$FACE189" 2>/dev/null)
[ "${n189:-x}" = "$WANT189" ] || miss="$miss 189A 判据数=${n189:-空} ≠ $WANT189"
gsum=0
for grp in "probe:3" "inside:3" "rematch:4" "reload:3" "rescan:2" "metadata:4" "fail:4" "miss:3"; do
  g=${grp%%:*}; want=${grp##*:}; got=$(grep -c "check(\"189 $g" "$FACE189")
  [ "$got" = "$want" ] || miss="$miss 189A 组 $g 条数 $got ≠ $want"
  gsum=$((gsum + got))
done
[ "$gsum" = "$WANT189" ] || miss="$miss 189A 分组求和 $gsum ≠ 总数 $WANT189"
n190=$(grep -c 'check("190 ' "$FACE190" 2>/dev/null)
[ "${n190:-x}" = "$WANT190" ] || miss="$miss 190A 判据数=${n190:-空} ≠ $WANT190"
gsum=0
for grp in 'empty snapshot:3' \
           'proxies parity|providers parity|listeners parity|rules parity|rule-providers parity|subrules parity:12' \
           'mode parity|dispatcher parity|sniffing parity:4' \
           'publish returns|stale snapshot|fresh snapshot|rules copy|locked getter:5' \
           'snapshot read|lock probe|snapshot parity|window arm:7' 'match :4'; do
  pat=${grp%:*}; want=${grp##*:}
  got=$(grep -cE "check\(\"190 ($pat)[^\"]*\"" "$FACE190")
  [ "${got:-x}" = "$want" ] || miss="$miss 190A 分组尺 ${got:-取不到} ≠ $want（组[$pat]，字面括号须转义，坑 646）"
  gsum=$((gsum + ${got:-0}))
done
[ "$gsum" = "$WANT190" ] || miss="$miss 190A 六组合计 $gsum ≠ 判据总数 $WANT190 ⇒ 组徽重叠或漏登记"
# ---- ③b verify 两件计数锚算式（方向②；工单 COMMENTS-189.md:139-140 要求写清算式）----
for f in "$S/t_ruleset175.cj" "$BAK/t_ruleset175.cj"; do
  lh=$(grep -cE '^[[:space:]]*check\(' "$f"); lw=$(grep -c 'check(' "$f"); occ=$(grep -o 'check(' "$f" | wc -l)
  { [ "$lh" = "$WANT_RSCHK" ] && [ "$lw" = "$WANT_RSCHK" ] && [ "$occ" = "$WANT_RSCHK" ]; } \
    || miss="$miss $(basename "$f") 算式 行首$lh/含行$lw/出现$occ ≠ ${WANT_RSCHK}/${WANT_RSCHK}/${WANT_RSCHK}（ruleset 三口径同值）"
done
for f in "$S/t_mutex180.cj" "$BAK/t_mutex180.cj"; do
  lh=$(grep -cE '^[[:space:]]*check\(' "$f"); lw=$(grep -c 'check(' "$f"); occ=$(grep -o 'check(' "$f" | wc -l)
  cm=$(( occ - lh ))
  cb=$(grep -E '^[[:space:]]*//' "$f" | grep -o 'check(' | wc -l)
  { [ "$lh" = "$WANT_MUCHK" ] && [ "$occ" = "$((WANT_MUCHK + 1))" ] && [ "$lw" = "$occ" ] && [ "$cm" = "$cb" ]; } \
    || miss="$miss $(basename "$f") 算式不闭合：行首$lh(须$WANT_MUCHK) 出现$occ(须$((WANT_MUCHK + 1))) 差值$cm≠注释行内$cb ⇒ 有行含多次或注释行变了"
done
echo "  mutex180 算式固化：行首 check(=$WANT_MUCHK、按行=$((WANT_MUCHK + 1))、按出现=$((WANT_MUCHK + 1))、差值=1 条行首 // 注释行（行号现取见 close192 §4）"
# ---- ④ 哨兵链（恒等式随件核，坑 537）----
FACTS=$O/facts.192.ld.json
[ -s "$FACTS" ] || miss="$miss 缺现采件 $FACTS（坑 631/646）⇒ 先跑 bash $G/run_gate.sh facts 192.ld 再入本腿"
fgout=$(run "cd $G && python3 facts_guard.py $REPO $FACTS" 2>&1); fgrc=$?
# 预采旁证：b189bak/facts192.json（2026-12-20 17:55 现取，含 facts192-zero-drift.txt 对拍表）——
# 与本腿现采件在钉死键上必须同值；不同 ⇒ 两者之一不是这棵树（坑 631 的镜像）。
if [ -s "$BAK/facts192.json" ] && [ -s "$FACTS" ]; then
  python3 - "$BAK/facts192.json" "$FACTS" <<'PY' || miss="$miss 预采旁证 facts192.json 与现采件钉死键不同值（坑 631）"
import json, sys
a, b = json.load(open(sys.argv[1], encoding="utf-8")), json.load(open(sys.argv[2], encoding="utf-8"))
for k in ("lines", "files", "packages", "pkg_edges", "lock_total", "lockdial_total"):
    assert a[k] == b[k], f"{k}: 旁证 {a[k]} ≠ 现采 {b[k]}"
print("  旁证交叉 OK：b189bak/facts192.json 与 facts.192.ld.json 六键同值")
PY
fi
printf '%s\n' "$fgout" | tail -2
[ "$fgrc" = 0 ] || miss="$miss facts.192.ld.json 与现树不同批（坑 631，rc=$fgrc）⇒ 先重采再跑本腿"
sentinel(){   # sentinel <件名> <期望臂数> —— 期望臂数是历史常量的来源：step191.sh:196-198（本批未动这三件）
  local nm=$1 want=$2 out line N P F
  out=$(run "cd $G && FACTS0=$FACTS FACTS=$FACTS python3 $nm.py $O 2>&1")
  line=$(grep -oE '臂数 [0-9]+ 通过 [0-9]+ 失败 [0-9]+' <<<"$out" | tail -1)
  N=$(awk '{print $2}' <<<"$line"); P=$(awk '{print $4}' <<<"$line"); F=$(awk '{print $6}' <<<"$line")
  echo "  $nm: [$line] BAD行=$(grep -c '^\[BAD\]' <<<"$out") GUARD=$(grep -c '^\[GUARD\]' <<<"$out")"
  [ -n "$line" ] || { echo "    !! $nm 没打印臂数汇总 ⇒ 判定行缺失，不算绿"; return 1; }
  grep -q '^\[GUARD\]' <<<"$out" || { echo "    !! $nm 没跑采集件同批闸（坑 631）⇒ 臂账可能是旧树的"; return 1; }
  [ "$N" = "$want" ] && [ "$F" = 0 ] && [ "$P" = "$N" ] || { echo "    !! $nm 期望 $want 臂全过，实得 $line"; return 1; }
  return 0; }
sentinel teeth163 7 || miss="$miss teeth163 未闭合（期望出处 step191.sh:196）"
sentinel teeth164 10 || miss="$miss teeth164 未闭合（期望出处 step191.sh:197）"
sentinel teeth165 11 || miss="$miss teeth165 未闭合（I 臂是现种锚，期望出处 step191.sh:198）"
lx=$(run "cd $G && python3 test_lex_strip.py 2>&1")
echo "  lex_strip 自测: $(grep -E '用例|反证' <<<"$lx" | tr '\n' ' ')"
grep -qE '断言失败 0 条' <<<"$lx" || miss="$miss lex_strip 自测不是 0 失败"
grep -qE '反证臂按预期变红' <<<"$lx" || miss="$miss lex_strip 反证臂没变红 ⇒ 自测没牙"
for lg in nc188 nc190 nc191; do
  [ -s "$O/$lg.log" ] || { miss="$miss 缺 $O/$lg.log（坑 536）"; continue; }
  grep -q "^$(tr a-z A-Z <<<"$lg"): OK" "$O/$lg.log" || miss="$miss $lg.log 无 $(tr a-z A-Z <<<"$lg"): OK ⇒ 反向对照没闭合（坑 499）"
  [ "$O/$lg.log" -nt "$O/baseline.json" ] \
    || miss="$miss $lg.log 不比 baseline.json 新 ⇒ 重定基线后没重跑 $lg（读的是旧尺的绿）"
done
# ---- ⑤ teeth190a 八臂（本批不重跑；按 C6 判"指向 HEAD 树"）----
TL=$O/teeth190a.log
echo "== ⑤ 面有牙反证读数（$TL，批 188 产物；C6：验指向，不验现树同 sha）=="
[ -s "$TL" ] || miss="$miss 缺 $TL 或零字节（坑 536）"
if [ -s "$TL" ]; then
  grep -qF 'TEETH190A: GREEN（八臂全部有牙' "$TL" || miss="$miss teeth190a.log 无 GREEN 判定行 ⇒ 八臂未全闭合（坑 489）"
  nok=$(for f in "$O"/teeth190a.A*.ok; do
          [ -s "$f" ] || continue
          t=$(basename "$f" .ok); t=${t##*.}
          head -1 "$f" | grep -q "^$t " && printf 'x\n'
        done | wc -l)
  narm8=$(grep -cE '^A[1-8]: OK（有牙且红集合受控）' "$TL")
  [ "$nok" = "$narm8" ] && [ "$nok" -gt 0 ] \
    || miss="$miss 合格臂标记数=$nok 与日志 OK 行数=$narm8 不同/为 0（口径须与生产端逐字一致，坑 643）"
  grep -qF 'DUP-CHECK: OK（六臂红集合两两不同）' "$TL" || miss="$miss 六删除臂红集合互异这条未闭合（历史观测串，出处 step191.sh:227）"
  # C6 核心：起点/还原 sha 必须 == 批 188 改前锚（pre.sha12 的 tunnel.cj 行，现取）。
  # 不用 HEAD blob 当尺：未提交态两者同值，但提交后 HEAD 已是 post 态，拿 hb 比会假红（两种仓库态都要活）。
  sT=$(sed -n 's/^TEETH190A: 起点 sha tunnel=\([0-9a-f]\{12\}\).*/\1/p' "$TL" | head -1)
  st=$(sed -n 's/^\[RESTORE\] sha tunnel=\([0-9a-f]\{12\}\).*/\1/p' "$TL" | head -1)
  tp=$(pre_sha tunnel.cj)
  { [ ${#sT} = 12 ] && [ ${#st} = 12 ]; } \
    || miss="$miss teeth190a 起点/还原 sha 抽取失败（[$sT]/[$st]）⇒ 日志形状变了，先看清实印（坑 646）"
  [ ${#tp} = 12 ] || miss="$miss pre.sha12 取不到 tunnel.cj 改前锚（[$tp]）⇒ teeth190a 指向核验没有对照侧"
  [ -z "$sT" ] || [ "$sT" = "$tp" ] \
    || miss="$miss teeth190a 起点 sha（$sT）≠ 批 188 改前锚（$tp）⇒ 八臂证的不是批 188 收盘那棵树"
  [ -z "$st" ] || [ "$st" = "$sT" ] || miss="$miss 还原后 sha ≠ 起点 sha ⇒ 反证腿没还原干净"
  sf=$(grep -oE 'face190=[0-9a-f]{12}' "$TL" | tail -1 | cut -d= -f2)
  [ "${sf:-NONE}" = "$g190" ] || miss="$miss 还原行 face190 sha（[$sf]）≠ 现盘 190A sha（$g190）⇒ 面侧注入残留（历史件也要自洽）"
  grep -qE '^\[RESTORE\] 重建 success 行数 main=1 verify=1（两值都须为 1，坑 469）' "$TL" \
    || miss="$miss 反证腿还原重建合格行缺失 ⇒ 产品树可能仍留在改形状态"
  grep -qE '^\[RESTORE\] 还原后复跑 190A：pass='"$WANT190"' fail=0 RESULT: PASS' "$TL" \
    || miss="$miss 还原后复跑 190A 不是 pass=$WANT190 fail=0"
  for a in A1 A2 A3 A4 A5 A6 A7 A8; do
    [ -s "$O/teeth190a.$a.red" ] || miss="$miss 缺 $O/teeth190a.$a.red（坑 536）⇒ 收盘时反证读数被人清过"
  done
  echo "  八臂合格 $nok/$narm8（两路实测计数一致）、sha 链 起点==改前锚==$st（锚现取）、face190 还原自证、八份红集合在盘"
fi
# ---- ⑤b 顺序哨兵消费端（C3/C7：两处硬编码在此清掉）----
OL=$O/order191.log
echo "== ⑤b 顺序哨兵读数（$OL）=="
[ -s "$OL" ] || miss="$miss 缺 $OL 或零字节（坑 536）⇒「锁内拍快照、出锁后发布」退回纯文字主张"
if [ -s "$OL" ]; then
  # 修复点（工单 §5b 第 5 条）：只 grep **真静态前缀**，不带臂数词（"六臂/九臂"是判定行插值）
  grep -qF 'ORDER191: OK' "$OL" \
    || miss="$miss order191.log 无 OK 判定行 ⇒ 顺序臂未闭合（坑 489：绿必须带牙）"
  oline=$(sed -nE 's/^臂数 ([0-9]+) 通过 ([0-9]+) 失败 ([0-9]+)$/\1 \2 \3/p' "$OL" | tail -1)
  read -r ON OP OF <<<"$oline"
  case "${ON:-x}${OP:-x}${OF:-x}" in ''|*[!0-9]*)
    miss="$miss ORDER191 臂账抽取失败（[$oline]）⇒ 是汇总行形状变了，不是臂数不对（坑 646）"; ON="";; *)
    # 修复点（工单 §5b 第 6 条）：**自洽断言**，不写死 6 或 9；再与驱动实测臂数交叉
    [ "$ON" = "$OP" ] && [ "$OF" = 0 ] && [ "$ON" -gt 0 ] \
      || miss="$miss ORDER191 臂账 [$oline] 不自洽（须 通过=臂数、失败=0、臂数>0）"
    [ -z "${NDRV:-}" ] || [ "$ON" = "$NDRV" ] \
      || miss="$miss ORDER191 臂账 $ON ≠ 驱动 $GG/order191.sh 实测臂数 $NDRV ⇒ 尺子改过没重跑（坑 499）";;
  esac
  if grep -qaF '[SELFTEST]' "$OL"; then
    miss="$miss order191.log 是**自检轮**（跳过互斥等待、跑在副本树上）⇒ 不得作为入树证据，请实跑 order191.sh"
  fi
  grep -qF '[GUARD] 现树 tunnel.cj sha12=' "$OL" \
    || miss="$miss order191.log 没跑本轮性/形状闸（坑 631）⇒ 臂可能读的是别的树或对照态"
  gsh=$(sed -n 's/^\[GUARD\] 现树 tunnel.cj sha12=\([0-9a-f]\{12\}\).*/\1/p' "$OL" | tail -1)
  [ ${#gsh} = 12 ] || miss="$miss order191 的 GUARD sha 抽取为空或带键名（[$gsh]）⇒ 抽取失效，不是旧绿（坑 646）"
  gsrc=$(sha12_of "$TUN")
  [ "${gsh:-NONE}" = "$gsrc" ] || miss="$miss order191 锚的树 sha（$gsh）≠ 现树实测（$gsrc）⇒ 哨兵日志不是这棵树"
  [ "$OL" -nt "$GG/order191.py" ] || miss="$miss order191.log 不比 order191.py 新 ⇒ 尺子改过没重跑（坑 499）"
  [ "$OL" -nt "$GG/order191.sh" ] || miss="$miss order191.log 不比 order191.sh 新 ⇒ 驱动改过没重跑（坑 499，本批两者都动了）"
  # C7：牙串账全现取（旧条数从冻结锚现数，不写死 5/8）
  TE=$O/order191.teeth.txt
  TEH=$REC/order191.teeth.188.txt
  [ -s "$TE" ] || miss="$miss 缺 $TE ⇒ 文案与验收记录不同源（票 24 F6）"
  if [ -s "$TE" ] && [ -s "$TEH" ]; then
    OLDN=$(grep -c . "$TEH")
    ont=$(grep -c . "$TE")
    APPEND_N=$(( ont - OLDN ))
    [ "$APPEND_N" = 3 ] || miss="$miss 牙串现 $ont 条 − 冻结锚 $OLDN 条 = $APPEND_N ≠ 3（工单 §5c：close192 固化清单 +3）"
    head -n "$OLDN" "$TE" > "$O/order191.teeth.head.tmp"
    cmp -s "$O/order191.teeth.head.tmp" "$TEH" \
      || miss="$miss 前 $OLDN 条与冻结锚 $TEH 不逐字一致 ⇒ 旧串文案被改（硬约束：既有牙串不许改）"
    for m in "只存在于块注释" "只存在于行尾注释" "早开早关"; do
      tail -n "$APPEND_N" "$TE" | grep -qxF "$m" || miss="$miss 追加段缺点名串「$m」（工单 §5c）"
    done
    [ "$(sha12_of "$TE")" != "$(sha12_of "$TEH")" ] \
      || miss="$miss teeth sha 未换 ⇒ 追加没生效（工单 §2：追加后 sha 必须换）"
    obad=0
    while IFS= read -r probe; do
      [ -n "$probe" ] || continue
      grep -qaF "$probe" "$O"/order191.*.out 2>/dev/null || { echo "    缺串「$probe」"; obad=1; }
    done < "$TE"
    [ "$obad" = 0 ] || miss="$miss 牙串未在各臂读数里逐字命中"
    echo "  ORDER191 臂账 ${ON:-?}/${OP:-?}/${OF:-?} 自洽（驱动实测 ${NDRV:-?} 臂）、GUARD sha=$gsh、牙串 $ont 条（冻结 $OLDN + 追加 $APPEND_N）逐字命中"
  fi
fi
# ---- ⑥ 基线自洽（C8：非 head 键零漂，head 改祖先校验）----
[ -s "$O/baseline.json" ] || { echo "FATAL 缺 $O/baseline.json（坑 536）"; exit 1; }
[ -s "$O/baseline.json.pre191" ] || miss="$miss 缺 $O/baseline.json.pre191 ⇒ 批 188 重定的出处断了（坑 536）"
python3 - "$O/baseline.json" "$FACTS" "$REPO" "$WANT_KEYS" "$WANT_LD" "$WANT_LOCK" "$WANT_TLOCK" "$WANT_FILES" "$REC/baseline.json" <<'PY' || miss="$miss 基线键账不符"
import json, subprocess, sys
b = json.load(open(sys.argv[1], encoding="utf-8"))
f = json.load(open(sys.argv[2], encoding="utf-8"))
repo = sys.argv[3]
want, want_ld, want_lock, want_tlock, want_files = (int(x) for x in sys.argv[4:9])
rec_b = json.load(open(sys.argv[9], encoding="utf-8"))
print(f"  baseline 键数={len(b)}(须{want}) head={b.get('head')} ipc_total={b.get('ipc_total')} "
      f"lockdial_total={b.get('lockdial_total')} lock_total={b.get('lock_total')} files={b.get('files')} "
      f"lines={b.get('lines')}")
assert len(b) == want, f"键数 {len(b)} ≠ {want} ⇒ 重定基线只许改值，不许加/删哨兵键（坑 636）"
assert b["ipc_total"] == 0, "R3 基线值与 #164 记录不符"
assert b["lockdial_total"] == want_ld and b["lockdial_sites"] == [] and b["lockdial_map"] in ({}, []), \
    f"本批不该动 S_lockdial：total={b['lockdial_total']} sites={b['lockdial_sites']}"
assert b["lock_total"] == want_lock, f"lock_total={b['lock_total']} ≠ {want_lock} ⇒ 形状账（本批主张零动）漂了"
assert b["files"] == want_files, f"files={b['files']} ≠ {want_files} ⇒ 件数账漂了"
lk = dict(f["lock_files_data"]).get("src/tunnel/tunnel.cj")
print(f"  现采：tunnel.cj 的 .lock()={lk}(须{want_tlock}) lockdial_total={f['lockdial_total']} "
      f"lock_total={f['lock_total']} files={f['files']} lines={f['lines']}")
assert lk == want_tlock, f"tunnel.cj 的 .lock()={lk} ≠ {want_tlock} ⇒ 本批主张（只改注释）不成立"
assert f["lockdial_total"] == want_ld, "现采与基线的站点账不同值 ⇒ 基线采自另一棵树（坑 631）"
# C8 核心：注释勘误若真等行，lines / lex 账一律不许漂
assert f["lines"] == b["lines"], f"lines 现采 {f['lines']} ≠ 基线 {b['lines']} ⇒ 批 189 主张等行替换，漂了就红"
head = subprocess.run(["git", "-C", repo, "rev-parse", "--short=7", "HEAD"],
                      capture_output=True, text=True).stdout.strip()
anc = subprocess.run(["git", "-C", repo, "merge-base", "--is-ancestor", str(b["head"]), "HEAD"],
                     capture_output=True).returncode
assert anc == 0 or str(b["head"]) == head, \
    f"基线 head={b['head']} 不是当前 HEAD {head} 的祖先 ⇒ 尺子采自另一棵树（坑 631）"
# head 是"采集时点的快照"，本批隔着批 188 提交与两个预备提交 ⇒ 唯一豁免键；其余键基线必须 == 现采
hand = [k for k in b if k in f and k != "head" and b[k] != f[k]]
assert not hand, f"基线有 {len(hand)} 个非 head 键与现采 facts 不同值 ⇒ 是手改不是重采：{hand}"
# 与 records 入库件比对：批 189 若重定基线，只许 head 动（其余 49 键与本批主张同样零漂）
diffk = [k for k in set(b) | set(rec_b) if b.get(k) != rec_b.get(k)]
assert list(b) == list(rec_b) or not diffk, "baseline 键序与入库件不同且值有差 ⇒ 按上一批键序重排再入库（坑 636）"
assert set(diffk) <= {"head"}, f"records 与 out 的基线除 head 外还有键差：{sorted(set(diffk) - {'head'})}（lines/锁账/站点账漂了 ⇒ 等行替换不成立或树不对）"
print(f"  head 账：基线 {b['head']} 是 HEAD {head} 的祖先；records↔out 差异键={sorted(diffk) or '无（尚未重定/已整件回灌）'}")
print("  ⇒ 50 键自洽、非 head 键基线==现采、lines 零漂、S_lockdial 原地清零、锁账/件数账一字未动、head 祖先校验过")
PY
# 哨兵正则口径没被换（与批 187/188 同尺）——现取 pre191 对照（缺件已在上面记 miss，这里 python 失败会再兜一条）
python3 - "$O/baseline.json.pre191" "$O/baseline.json" <<'PY'
import json, sys
old = json.load(open(sys.argv[1], encoding="utf-8")); new = json.load(open(sys.argv[2], encoding="utf-8"))
assert old["lockdial_pattern"] == new["lockdial_pattern"], "哨兵正则口径被换了（本批没这个授权）"
# pre191 是**批 188 开工前**的基线，不是本批起点 ⇒ 这里不判"lines 相等"（那条把批 188 自己的
# +193/−2 也算成本批漂移，当批永红）。改为判"漂量恰等于批 188 的净账"：等式成立才说明对照侧锚对了树。
dn = new["lines"] - old["lines"]
assert dn == 191, f"pre191→现基线 lines 净差 {dn} ≠ 批 188 的 +193/−2 ⇒ 净 +191（实测 {old['lines']}→{new['lines']}）：对照侧锚错树（坑 631）"
assert old["lockdial_sites"] == new["lockdial_sites"], "站点账相对 pre191 动了 ⇒ 批 187 归零的那笔账被改动（本批没这个授权）"
print(f"  pre191 对照：pattern 未换、站点账同值；lines {old['lines']}→{new['lines']} 的净 +{dn} 全部归因批 188（RuntimeSnapshot +193/−2），批 189 自身零并账")
PY
[ "$?" = 0 ] || miss="$miss pre191 对照不过（pattern/lines）"
# ---- 前置齐了才许继续 ----
if [ -n "$miss" ]; then
  echo "STEP192 ABORT：前置未就绪 ⇒$miss"
  echo "  未执行全量套跑，不得记绿（坑 499）"
  exit 1
fi
echo "  前置点名通过（改动集恰为批 189 清单 + 注释-only 等式 ${#CHG[@]} 件 + 冻结旧尺自证 + 三面 sha 未换 + main.cj 同登记值 + $n2/$NLIST 台架对拍（件数实测） + 哨兵链 7/10/11 + teeth190a 指向 HEAD 树 + ORDER191 臂账自洽且=驱动 $NDRV + 牙串 $ont 条闭合 + 基线 50 键非 head 零漂）"
run "test -w $O" || { echo "STEP192 ABORT：$O zen 侧不可写（坑 541）"; exit 1; }

build(){ local n; n=$(run "cd $1 && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' > $O/$2; grep -c 'cjpm build success' $O/$2")
  [ "$n" = 1 ] || { echo "BUILD-FAIL（success 标记数=$n，须恰为 1，坑 469；全文 $O/$2）"
                    grep -E 'error|ERROR|Killed|No space' "$O/$2" | tail -6 | sed 's/^/    /'; return 1; }
  echo "  构建 OK（$1）"; }

echo "== 1) 重建主工程 + verify（src 动了注释行，即便预期产物不变，构建本身也是"注释没弄坏编译"的证据）=="
build "$REPO" step192-build-core.log || { echo "STEP192 ABORT 主工程构建不过"; exit 1; }
build /home/zen/MiaoMeng/verify step192-build-verify.log || { echo "STEP192 ABORT verify 构建不过"; exit 1; }

echo "== 1b) 单面冒烟三轮（VERIFY_ONLY=190A，恒等式 pass+fail==$WANT190；面未动，此腿证明现树跑测仍绿）=="
for r in 1 2 3; do
  out=$(run "cd /home/zen/MiaoMeng/verify && VERIFY_ONLY=190A timeout 300 ./target/release/bin/main 2>&1")
  pl=$(grep -E '^pass=' <<<"$out" | tail -1)
  rs=$(grep -E '^RESULT' <<<"$out" | tail -1)
  echo "  smoke$r $pl $rs"
  case "$pl $rs" in
    *"pass=$WANT190 fail=0"*"PASS"*) : ;;
    *) miss="$miss 190A 冒烟第 $r 轮不是 pass=$WANT190 fail=0（实得 [$pl] [$rs]）" ;;
  esac
done
[ -z "$miss" ] || { echo "STEP192 ABORT：单面冒烟不过 ⇒$miss"; exit 1; }

echo "== 2) 静态图不退化（本批唯一允许的漂移是 head；lines 必须等值）=="
git -C "$REPO" show HEAD:tools/refactor-gate/records/facts.full.json > "$O/facts.191base.json" 2>/dev/null \
  || { echo "STEP192 ABORT 取不到 HEAD 的 facts.full.json ⇒ 图不退化的对照断了（坑 536）"; exit 1; }
[ -s "$O/facts.191base.json" ] || { echo "STEP192 ABORT facts.191base.json 零字节"; exit 1; }
run "cd $REC && python3 ../gate/gate.py --root ../../.. > facts.full.json" \
  || { echo "STEP192 ABORT facts 重采失败 ⇒ 图读数不可信（坑 499）"; exit 1; }
[ -s "$REC/facts.full.json" ] || { echo "STEP192 ABORT 重采的 facts.full.json 零字节（坑 536）"; exit 1; }
python3 - "$O/facts.191base.json" "$REC/facts.full.json" "$REPO" <<'PY' || { echo "STEP192 ABORT：静态图出现未登记漂移"; exit 1; }
import json, subprocess, sys
a, b = json.load(open(sys.argv[1], encoding="utf-8")), json.load(open(sys.argv[2], encoding="utf-8"))
print("  起点件：files=%d pkgs=%d edges=%d lock=%d ld=%d lines=%d ｜ 本批现采：files=%d pkgs=%d edges=%d lock=%d ld=%d lines=%d" % (
    a['files'], a['packages'], a['pkg_edges'], a['lock_total'], a['lockdial_total'], a['lines'],
    b['files'], b['packages'], b['pkg_edges'], b['lock_total'], b['lockdial_total'], b['lines']))
for k in ('files', 'packages', 'pkg_edges', 'lock_total', 'lockdial_total', 'lines'):
    assert a[k] == b[k], "%s 变了（%s→%s）：本批只改注释，连 lines 都该等值（等行替换主张）" % (k, a[k], b[k])
ma, mb = a['pkg_module'], b['pkg_module']
diff = [p for p in set(ma) | set(mb) if ma.get(p) != mb.get(p)]
assert not diff, "包归属不该有任何漂移：%s" % diff[:4]
ea = set(map(tuple, a['pkg_edge_list'])); eb = set(map(tuple, b['pkg_edge_list']))
assert ea == eb, "import 边集变了（只改注释不该动任何边）"
allow = {'head', 'lex_removed_ranges'}
ch = {k: (a.get(k), b.get(k)) for k in set(a) | set(b) if a.get(k) != b.get(k)}
print("  变动键 %s" % sorted(ch))
assert set(ch) <= allow, "超出允许面的键：%s（本批连 lines 都不许漂）" % sorted(set(ch) - allow)
assert a['lockdial_total'] == 0 and b['lockdial_total'] == 0, "S_lockdial 不在零位（%s→%s）" % (a['lockdial_total'], b['lockdial_total'])
ns = subprocess.run(["git", "-C", sys.argv[3], "diff", "--numstat", "HEAD", "--", "src"],
                    capture_output=True, text=True).stdout.split("\n")
rows = [(int(l.split("\t")[0]), int(l.split("\t")[1]), l.split("\t")[2]) for l in ns if l.strip()]
if not rows:
    d = subprocess.run(["git", "-C", sys.argv[3], "show", "--numstat", "--format=", "HEAD", "--", "src"],
                       capture_output=True, text=True).stdout.split("\n")
    rows = [(int(l.split("\t")[0]), int(l.split("\t")[1]), l.split("\t")[2]) for l in d if l.strip()]
net = sum(p - m for p, m, _ in rows)
wset = sorted("src/hub/executor/executor.cj src/rules/provider/provider.cj src/tunnel/tunnel.cj".split())
assert sorted(f for _, _, f in rows) == wset, "src 改动集不是批 189 三件：%s" % [f for _, _, f in rows]
assert net == 0, "src 净增 %+d ≠ 0 ⇒ 注释勘误不是等行替换" % net
print("  ⇒ 图不退化：net %+d == facts.lines 差 %+d，三件 numstat %s" % (
    net, b['lines'] - a['lines'], [(f, '+%d/-%d' % (p, m)) for p, m, f in rows]))
PY
run "cd $REC && python3 ../gate/mas.py" 2>&1 | tee "$O/mas192.log" | tail -4
[ "${PIPESTATUS[0]}" = 0 ] || miss="$miss mas.py rc=${PIPESTATUS[0]} ⇒ 记录件辅助腿压根没跑成（票 24 F9）"
run "cd $REC && python3 ../gate/bound.py --against facts.191base.json" 2>&1 | tee -a "$O/mas192.log" | tail -8
[ "${PIPESTATUS[0]}" = 0 ] || miss="$miss bound.py rc=${PIPESTATUS[0]} ⇒ 图不退化对照没跑成（票 24 F9）"

echo "== 3) 静态门禁 facts + g1/g2/g3 + legs all =="
bash "$G/run_gate.sh" facts 192 2>&1 | tail -3; rcF=${PIPESTATUS[0]}
bash "$G/run_gate.sh" check g1,g2,g3 2>&1 | tail -14; rcG=${PIPESTATUS[0]}
echo "  门禁退出码：facts=$rcF check(g1,g2,g3)=$rcG（两者须 0）"
[ "$rcF" = 0 ] || { echo "STEP192 ABORT：facts 采集失败（退出码 $rcF），不得带着旧 facts 跑判定"; exit 1; }
[ "$rcG" = 0 ] || { echo "STEP192 ABORT：g1/g2/g3 相对 baseline 变红（退出码 $rcG）⇒ 若红在 head 相关键，先按 CHANGES-192.md TODO-M1 处置"; exit 1; }
run "cd $G && python3 facts_guard.py $REPO $FACTS" 2>&1 | tail -2
cmp -s "$O/facts.192.json" "$FACTS" \
  || { echo "STEP192 ABORT：run_gate 现采与哨兵链用的采集件不同（坑 631）⇒ 重采 ld 件再跑"; exit 1; }
echo "  采集件两路同批：facts.192.json == facts.192.ld.json"
run "cd $G && python3 judge.py --facts $O/facts.192.json --baseline $O/baseline.json --legs all" 2>&1 \
  | tail -2 | tee "$O/step192.legsall.txt"
grep -q 'VERDICT: GREEN' "$O/step192.legsall.txt" || { echo "STEP192 ABORT legs=all 不是 GREEN"; exit 1; }

echo "== 4) 归档上一批 g0 读数（按实测 pass 数命名，绝不覆盖，坑 528）=="
for f in g0.log g0_r1.log g0_r2.log g0_r3.log g0_build.log; do
  [ -s "$O/$f" ] || continue
  n=$(grep -oE 'pass=[0-9]+' "$O/$f" | tail -1 | cut -d= -f2)
  tgt="${O}/${f%.log}.${n:-nonum}.log"
  [ "$tgt" = "$O/$f" ] && continue
  if [ -e "$tgt" ]; then echo "  SKIP $f -> $(basename "$tgt")（归档已存在）"
  else cp -p "$O/$f" "$tgt"; echo "  归档 $f -> $(basename "$tgt")"; fi
done

echo "== 5) 全量三轮（期望 pass=$WANT_FULL/轮 = 现取基数 $FULL_BASE + 净增 $PLUS；面零增减）=="
# 防串味 + 坑 528：现成 g0.log（本轮开工前在跑的那条全量）先摘走；与 pre192 锚同值的不动。
if [ -f "$O/g0.log" ] && ! cmp -s "$O/g0.log" "$G0P"; then
  tgt="$O/g0.log.189run"; [ -e "$tgt" ] && tgt="$O/g0.log.189run.$(date +%H%M%S)"
  mv "$O/g0.log" "$tgt"; echo "  摘走开工前读数 -> $(basename "$tgt")（不覆盖 pre192 锚）"
fi
bash "$G/run_gate.sh" g0 2>&1 | tail -8; rc0=${PIPESTATUS[0]}
[ "$rc0" = 0 ] || { echo "STEP192 ABORT：run_gate.sh g0 退出码 $rc0 ⇒ 不许拿旧读数判绿"; exit 1; }
[ -s "$O/g0.log" ] || { echo "STEP192 ABORT：g0 退出码 0 但 $O/g0.log 缺失/零字节（坑 536）"; exit 1; }
grep -E '^round' "$O/g0.log" | tail -3
bad=$(grep -cE "^round[0-9]+ rc=0 exc=0 pass=$WANT_FULL fail=0" "$O/g0.log")

chown zen:zen "$O/g0"*.log "$O/step192"*.log "$O/mas192.log" "$O/facts.191base.json" \
  "$O/facts.192"*.json "$O/facts.close192.json" "$O/tree192.manifest" 2>/dev/null
chown zen:zen "$REC/facts.full.json" "$REC/mas_cut.json" "$REC/bound.json" 2>/dev/null
echo "STEP192: $([ "$bad" = 3 ] && echo OK || echo NEEDS-LOOK) rid=$RID  (全量合格轮 $bad/3，pass 期望 $WANT_FULL=现取基数 $FULL_BASE + 净增 $PLUS（面零增减），台架对拍 $n2/$NLIST，ORDER191 臂账 ${ON:-?}/${OP:-?}/${OF:-?}=驱动 ${NDRV:-?} 臂自洽)"
DONE=1
echo done
