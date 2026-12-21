#!/bin/bash
# 批 196 收盘自证腿（脚本号 = 批号 + 3 ⇒ 199；fork 自 gate/close198.sh＝批 195 的收盘腿，那件 fork 自 close197）。
#   上游：step199.sh（入树 + 全量三轮）+ rebase199.sh（基线重定）；下游：art199.sh（工件重建腿）。
#   本批工单 #218：Cursor 无边界检查——src 一件（transport.cj 906->962 行）+ 仓外新面一张（199A 执行态 21 条）
#   + 源形尺一件（vshape199.py）+ 反证腿一件（teeth199a.sh，11 臂）+ 扫测两件（sweep199/sweep199b）。
#
# 链序（坑 649，硬要求）：step199 → rebase199 → **close199** → art199
#   ① rebase 必须早于本腿：§8 的判据是「三条 NC 腿必须新于 $O/baseline.json」，反序则该尺当批永红；
#   ② art 必须晚于本腿：§7 判「工件起点未漂」，art199 一换工件该尺同样当批永红。
#   本腿若在 art199 之后重跑，请同行前缀赋值 ART_STATE=post 让 §7 换锚继续有牙（不是整条跳过）。
#
# 本腿干的事（不重算上游腿的重活，只做**独立复读 + 与现盘再算撞平**）：
#   守卫③ jlint 开局腿（#208/#214）：判定行三账同数是**静态**可查的，坏尺以前要等几十分钟的全量才炸；
#     本件把 jlint 接在 mkdir/:>LOG 之前（守卫段用裸 echo + exit，坑 179③），缺尺/判红/严格件被判 SKIP 一律 FATAL。
#   §0 step199 判定行逐段反抽 + 本腿自己再算一遍（拿日志自比不算证据，坑 668）；
#   §1 改动集双尺（仓内 git ∪ 面树时间尺）+ 交付件点名 + dirty 键印证；
#   §2 面↔痕交叉：11 臂（5 面臂 + 6 尺臂，含 E_decoy / S6_shape_decoy 两个诱饵）的红集合
#      逐条落点（面臂名在 t_cursor199.cj 的 check 字面量里、尺臂名在 vshape199.py 的 rule 字面量里）、
#      命名空间不许互串、诱饵必须零红、两两互异；
#   §2b 扫测出处闸（坑 657/658/685/720）：MUST/NEVER 名单必须与 sweep199/sweep199b 的实测红集合双向对撞，
#      缺痕即 FATAL——数值期望由被测件输入算出，不由真机计时测出；红因不得落在另一判据的分母上；
#   §3 teeth199a 现盘（臂表/合格标记/副本树/起点两枚/还原两枚/逐臂对号/新鲜度）；
#   §4 order191 现盘 + 牙串 + 台架↔仓内对拍（**本批是 13 件**）；
#   §5 全量三轮 + 基数双通道（g0.log.pre199 与 close198.log 判定行互撞）；
#   §6 起点盘 tree198 漂离逐件归因 + 新建 tree199（缺盘即新建固化并在判定行明写，照批 190 那条实话的形制）；
#   §7 工件起点三通道对撞；§8 基线重定账（漂键集改 AUTO 两通道对撞，不再写死批 195 的五条）；§9 终局反抽。
#
# 对拍清单为什么是 13 件而不是批 195 的 12 件（写清楚，别照抄）：
#   批 195 的 vec198.py（跨实现签名向量件）与 gen198face.py（面生成器）在批 196 **结构上不存在**——
#   199A 的 21 条判据是手写 check 字面量（游标 API 的边界/粘滞/收尾三态），不需要跨实现向量表，
#   也没有编面步骤 ⇒ 照抄那两件会让 §4 的逐件 [ -s ] 闸当场 FATAL（坑 638：尺子在量一个没有的名字）。
#   13 件 = order191.sh teeth199a.sh step199.sh rebase199.sh close199.sh art199.sh
#            vshape199.py sweep199.sh sweep199b.sh copycheck.py
#            jlint.py jlintself.sh jlintchain.sh
#   后三件是 #214 的落地件：本腿守卫③（尺 A）与开局腿 jlintchain（尺 A＋尺 B）都在吃它们，
#   不入对拍清单就是「跑的是台架私有件、入仓的是另一份」——覆盖账的洞（坑 666/536）。
#   其中 order191.sh 与 copycheck.py 本批**未改**（台架与仓内同字节）⇒ 只进对拍清单，
#   不进 §1 的交付件点名表（把"没改"读成"缺点名"是批 195 立过的教训）。
#
# 纪律（逐条在下面有牙，不是注释）：sha 一律前 12 且取完验形（坑 655）；判定行计数一律现取（坑 648①）；
#   「从自己刚印的行里再抽数字」必须整行锚定 + 单值断言 + 判定行单行断言（坑 648②）；
#   判定行模板 ⇄ 槽位表 ⇄ 样板 ⇄ 抽取尺四侧同数 + 开局往返自校（坑 662/672/692/711/713，本件为单表形）；
#   多流比较一律 <(...) 且操作数位上不许放 here-string、取 rc 现断言（坑 660/691）；
#   归档只 cp -p 不覆盖（坑 528）；root 写完 chown zen:zen（坑 529）；export LC_ALL=C 且字符类只放 ASCII（坑 664）；
#   python 的 assert 与 bash 的 die 同规矩——消息必须带现取实测值（坑 654）；
#   跨批对照只钉"差值可归因"，凡名字带 pre<号> 的归档件要重新问它是哪一批的起点（坑 652）；
#   固化串的出处只在写它的那一批有效，本批还没产生的实测串一律「从 .log 现取 + 缺痕即 FATAL」（坑 651/638）；
#   源码与注释里不许出现字面反引号（坑 619）——close198:107 那条 die 文案就带了两个反引号，
#   在双引号里是命令替换（红因分支自己跑一次 comm），本件改用「」引号，母本那一处记在挂账 #208 附注里。
set -u
export LC_ALL=C

# ---- 守卫①：必须 root（内部自带 runuser zen，坑 529）----
[ "$(id -u)" = 0 ] || { echo "FATAL 本腿必须以 root 启动（内部自带 runuser，坑 529）uid=$(id -u)"; exit 1; }

# ---- 守卫②：落点越界闸（坑 656，必须先于一切副作用）----
G=${G:-/home/zen/cjtmp/gate}
O=$G/out
EXPECT=${CLOSE199_EXPECT:-/home/zen/cjtmp}
LOG=$O/close199.log
case "$O" in
  "$EXPECT"/*) : ;;
  *) echo "FATAL 落点越界（坑 656）O=$O 不在前缀 $EXPECT 内；沙箱干跑请同行前缀赋值 G=/tmp/zz199c 或 CLOSE199_EXPECT=…"; exit 1 ;;
esac

# ---- 守卫③：jlint 静态账（#208/#214；此刻 LOG 还不存在 ⇒ 一律裸 echo + exit，坑 179③）----
JL=$G/jlint.py
[ -s "$JL" ] || { echo "FATAL 缺静态尺 $JL（坑 646：读不到要说，不许记 0）"; exit 1; }
# 严格集：判定行走「JTMPL+SPECS+DJ」单表形的链件，必须 JLINT OK（被判 SKIP＝形制变了，也是红）。
JSTRICT=${CLOSE199_JSTRICT:-"close199.sh step199.sh rebase199.sh art199.sh teeth199a.sh"}
# 宽松集：尺件本身（order191/扫测两件/源形尺/属主闸 + jlint 的两条自证腿）。它们没有「JTMPL+SPECS」
#   单表形 ⇒ 不吃严格集的「SKIP 即红」；但 jlintself.sh / jlintchain.sh 是 JLINE= 常量形，
#   放进这一集正好让判定行这把尺审到自己（#214），RED 仍即红。
JLOOSE=${CLOSE199_JLOOSE:-"order191.sh sweep199.sh sweep199b.sh vshape199.py copycheck.py jlintself.sh jlintchain.sh"}
JOK=0; JSKIP=0; JRED=0; JSTRICTN=0; JLOOSE_N=0; JTAIL=""
for f in $JSTRICT; do JSTRICTN=$((JSTRICTN + 1)); done
for f in $JLOOSE; do JLOOSE_N=$((JLOOSE_N + 1)); done
for f in $JSTRICT $JLOOSE; do
  case " $JSTRICT " in *" $f "*) instrict=1 ;; *) instrict=0 ;; esac
  [ -s "$G/$f" ] || { echo "FATAL jlint 点名件 $G/$f 不在盘或零字节（坑 536）⇒ 严格集里有件没写出来，本腿不配开跑"; exit 1; }
  JOUT=$(python3 "$JL" "$G/$f" 2>&1); jrc=$?
  JHEAD=$(printf '%s\n' "$JOUT" | head -1)
  case "$JHEAD" in
    'JLINT OK '*) JOK=$((JOK + 1)); JTAIL="$JTAIL $f=OK" ;;
    'JLINT SKIP '*)
      if [ "$instrict" = 1 ]; then
        echo "FATAL 严格件 $f 被 jlint 判 SKIP（[$JHEAD]）⇒ 它的 ^JTMPL='…' 单行模板或 SPECS/DJ 数组形变了（坑 646/653）；确要放行请同行前缀改 CLOSE199_JSTRICT"
        exit 1
      fi
      JSKIP=$((JSKIP + 1)); JTAIL="$JTAIL $f=SKIP" ;;
    *)
      if [ "$instrict" = 1 ]; then
        echo "FATAL 严格件 $f 判红（rc=$jrc）：$(printf '%s\n' "$JOUT" | tr '\n' '|')"
        echo "      ⇒ 挂账 #208 的形（SPECS 缺 / 三账不同数）；母本 close198 正是这一形被判 RED，本腿不许带着它开跑"
        exit 1
      fi
      JRED=$((JRED + 1)); echo "FATAL 宽松件 $f 判红（rc=$jrc）：[$JHEAD]" >&2; exit 1 ;;
  esac
done
[ "$((JSTRICTN + JLOOSE_N))" = "$((JOK + JSKIP))" ] \
  || { echo "FATAL jlint 点名 $((JSTRICTN + JLOOSE_N)) 件而判词只收出 $((JOK + JSKIP)) 件（尺=两侧词元现取相加）⇒ 有件没跑到（坑 648②）"; exit 1; }
[ "$JRED" = 0 ] || { echo "FATAL jlint 判红 $JRED 件（坑 646）"; exit 1; }

# ---- 守卫④：开局腿 jlintchain（#214）——守卫③ 只有尺 A（静态），这里补尺 B（有牙）＋归口 ----
# 为什么还要它：守卫③ 证的是"判定行写得对"，而**这把尺自己有没有牙**只有 jlintself 的五臂能证。
# 尺 A 绿而尺 B 缺 ⇒ 一旦 jlint 的判据漂了（例如第五把尺被删），守卫③ 会一路绿到收盘（坑 489）。
JCH=$G/jlintchain.sh
[ -s "$JCH" ] || { echo "FATAL 缺开局腿 $JCH（坑 536）⇒ 尺 B 没处取，本件不许只靠守卫③ 记绿（坑 489）"; exit 1; }
[ -x "$G/jlintself.sh" ] || { echo "FATAL 缺尺 B 反证件 $G/jlintself.sh（坑 536）"; exit 1; }
# 注意 JC 是**沙箱目录**、判定痕在它里面的 log（写成 …/log 会造出 log/log，本腿第一次就踩了）。
JCDIR=$O/jlintchain.close199
JCLOG=$JCDIR/log
if ! JCOUT=$(JC="$JCDIR" bash "$JCH" $JSTRICT 2>&1); then
  printf '%s\n' "$JCOUT" | sed 's/^/      /'
  echo "FATAL 开局腿 jlintchain 非零退出 ⇒ 判定行这把尺没牙或已漂（红因见上，坑 489/662）"; exit 1
fi
[ -s "$JCLOG" ] || { echo "FATAL 开局腿跑完却没有判定痕 $JCLOG（零字节也算缺，坑 536/646）⇒ 只拿到 stdout 不算它绿"; exit 1; }
JCOKN=$(grep -c '^JLINTCHAIN: OK' "$JCLOG")
[ "$JCOKN" = 1 ] || { echo "FATAL 开局腿判定行实测 $JCOKN 条 ≠ 1（尺=grep 行首锚，坑 648②/659）"; exit 1; }
JCLINE0=$(grep -m1 '^链件清单现取' "$JCLOG")
[ -n "$JCLINE0" ] || { echo "FATAL 开局腿没印链件清单行（坑 536）⇒ 无从对撞本腿严格集"; exit 1; }
JCJN=$(sed -nE 's/^链件清单现取 ([0-9]+) 件：.*$/\1/p' <<<"$JCLINE0")
[ "$(printf '%s\n' "$JCJN" | grep -c .)" = 1 ] \
  || { echo "FATAL 开局腿清单枚数抽出多行/空（值=[$JCLINE0]，坑 648②）"; exit 1; }
[ "$JCJN" = "$JSTRICTN" ] \
  || { echo "FATAL 开局腿清单 $JCJN 件 ≠ 本腿严格集 $JSTRICTN 件（尺=判定痕整行锚定抽回）⇒ 有件没被审到（坑 638）"; exit 1; }
# 清单段单独抽出来再逐词撞：**不许**整行套子串——jlintchain 印的是「…件：close199.sh step199.sh …」，
# 首件前是全角冒号而非空格 ⇒ 整行子串对首件恒不命中（本腿第一次实跑就是这条假红，坑 653 的反方向：
# 尺子自己的形状没对过盘）。抽出后另断言"枚数＝清单词数"，防空段/半截段蒙过逐词闸。
JCLIST=$(sed -nE 's/^链件清单现取 [0-9]+ 件：(.*)（尺=.*$/\1/p' <<<"$JCLINE0")
[ "$(printf '%s\n' "$JCLIST" | grep -c .)" = 1 ] \
  || { echo "FATAL 开局腿清单段抽出多行/空（值=[$JCLINE0]，坑 648②）"; exit 1; }
JCWN=0
for jw in $JCLIST; do JCWN=$((JCWN + 1)); done
[ "$JCWN" = "$JCJN" ] \
  || { echo "FATAL 开局腿清单段词数实测 $JCWN ≠ 判定行枚数 $JCJN（尺=逐词现计）⇒ 清单段被灌或截半（坑 648②）"; exit 1; }
for jf in $JSTRICT; do
  case " $JCLIST " in *" $jf "*) : ;; *) echo "FATAL 开局腿清单里没有严格件 $jf（尺=清单段现取逐词，$JCLIST）⇒ 本腿没审到它（坑 638）"; exit 1 ;; esac
done
JCLINE=$(sed -nE 's/^(JLINTCHAIN: OK .*)$/\1/p' "$JCLOG")
[ "$(printf '%s\n' "$JCLINE" | grep -c .)" = 1 ] \
  || { echo "FATAL 开局腿判定行抽成多行（坑 648②）"; exit 1; }
JCNOW=$(printf '%s\n' "$JCLINE" | grep -cE '^JLINTCHAIN: OK 尺A 静态 真绿 [0-9]+／跳 [0-9]+／共 [0-9]+ 件' || true)
[ "$JCNOW" = 1 ] || { echo "FATAL 开局腿判定行与反抽尺脱钩（值=[$JCLINE]，坑 662/723）"; exit 1; }

exec 9>/tmp/close199.lock
flock -n 9 || { echo "FATAL 已有另一条 close199 持锁（坑 435：绝不并发跑两条套跑/自证腿）"; exit 1; }
mkdir -p "$O"; : > "$LOG"
say(){ printf '%s\n' "$*" | tee -a "$LOG"; }
die(){ say "FATAL $*"; exit 1; }
# 撞平登记表：每条 rec 落一格，终局由数组现取计数进判定行。
# 定义必须在**第一次调用之前**：p9 把它写在 :728，而 :658 的分组尺已在调 rec ⇒ bash 报
#   command not found（rc=127）走 || 分支，两串同值也当批永红（新账：判定痕的 pass 侧没落点，坑 653/662）。
RECS=()
rec(){ RECS+=("$1"); }
chknum(){ local nm=$1 v=$2
  [ -n "$v" ] || die "抽取值 $nm 为空 ⇒ 抽取式与实印形状不符（坑 646）"
  [ "$(printf '%s\n' "$v" | grep -c .)" = 1 ] || die "抽取值 $nm=[$v] 多行（坑 648②）"
  case "$v" in ''|*[!0-9]*) die "抽取值 $nm=[$v] 非纯数字（坑 646）";; esac
}
chkhex(){ local nm=$1 v=$2
  [ "${#v}" = 12 ] || die "抽取值 $nm=[$v] 长度 ${#v} ≠ 12（坑 655）"
  case "$v" in *[!0-9a-f]*) die "抽取值 $nm=[$v] 含非 16 进制字符（坑 655）";; esac
}
hex12(){ local v; v=$(sha256sum "$1" | cut -c1-12) || return 1
  case "$v" in ????????????) : ;; *) echo "hex12 长度 ${#v}≠12 值=[$v] 件=$1" >&2; return 2 ;; esac
  case "$v" in *[!0-9a-f]*) echo "hex12 值=[$v] 非 16hex 件=$1" >&2; return 2 ;; esac
  printf '%s\n' "$v"; }
RID="c$(date +%Y%m%d%H%M%S)-$$"; echo "$RID" > "$O/close199.rid"
DONE=0
trap 'rc=$?; [ "$DONE" = 1 ] || say "CLOSE199: NEEDS-LOOK rid=$RID（收尾未通过，红因见上方 FATAL 行，坑 561）"' EXIT

say "落点 O=$O LOG=$LOG 前缀=$EXPECT RID=$RID 判定行尺=jlint 严格 $JSTRICTN 件 / 宽松 $JLOOSE_N 件"
say "  开局 jlint 静态账（守卫③，坑 #208/#214）：点名 $((JSTRICTN + JLOOSE_N)) 件 → OK $JOK 条、SKIP $JSKIP 条、RED $JRED 条（RED 非零已在守卫里 exit，此处仍现取不写死，坑 648①）｜逐件$JTAIL"
say "  开局腿（守卫④＝jlintchain，尺A 静态 + 尺B 有牙）：$JCLINE｜清单 $JCJN 件与本腿严格集 $JSTRICTN 件同数、逐件名已对撞（尺=判定痕现取，坑 638）"

REPO=${REPO:-/home/zen/MiaoMeng/miaomeng}
GG=$REPO/tools/refactor-gate/gate
REC=$REPO/tools/refactor-gate/records
GST=$REPO/tools/refactor-gate/stage
VFACEROOT=${VFACEROOT:-/home/zen/MiaoMeng/verify}
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

BASE=${CLOSE199_BASE:-2f0ed7c}          # 批 195 收盘锚（④ 记录件勘误）＝本批起点
SRC1=src/transport/ssh/transport.cj     # 本批**唯一** src 件：Cursor 判界 + 三处收尾判定（#218）
ZERO1=src/transport/ssh/key.cj          # 本批**零动**件（验签侧整段，批 195 入树）
ZERO2=src/adapter/outbound/ssh.cj       # 本批**零动**件（槽类型与 sessionFactory 注入位，批 194 入树）
FACE199=$VFACEROOT/src/t_cursor199.cj   # 新面 199A（执行态 21 条，手写 check 字面量）
VS199=$GG/vshape199.py                  # 源形尺（调用点层/收尾判定由它钉，面盲区自证）
MAIN199=$VFACEROOT/src/main.cj
MAIN199_PRE=${MAIN199_PRE:-1276}; MAIN199_POST=${MAIN199_POST:-1291}   # 起点另由 step198.log 的 198A 账行现取对撞
TUN=$REPO/src/tunnel/tunnel.cj
WANT_TLSHA=${WANT_TLSHA:-581983240380}; WANT_TLINES=${WANT_TLINES:-1337}; WANT_NPUB=${WANT_NPUB:-6}
WANT_LOCK=${WANT_LOCK:-730}; WANT_TLOCK=${WANT_TLOCK:-25}; WANT_LD=${WANT_LD:-0}
# 七张旧面 sha（批 183/187/188/192/193/194/195 收盘锚）：本批主张**一字不换**。
SHA185=${SHA185:-aff532c3dbb6}; SHA189=${SHA189:-59634405ec69}; SHA190=${SHA190:-756aa1daa8a8}
SHA195=${SHA195:-63851cb005cf}; SHA196=${SHA196:-5f0768c231d8}; SHA197=${SHA197:-d637fd3fa2b2}
SHA198=${SHA198:-190bdca829a4}
SHA199=${SHA199:-44edfbc19d5d}          # 199A 面锚（§0 现取撞它，不撞即 miss）
WANT199=${WANT199:-21}; WANT_GROUPS=${WANT_GROUPS:-4/5/4/3/5}; WANT_FACE199_LINES=${WANT_FACE199_LINES:-328}
VS_N=${VS_N:-24}                        # 源形尺条数锚；本腿另按「静态唯一名 + 动态 claim 表」两通道现取再撞
WANT_SSH_SHA=${WANT_SSH_SHA:-dcd49fda299e}; WANT_SSH_LINES=${WANT_SSH_LINES:-250}
WANT_KEY_SHA=${WANT_KEY_SHA:-2bf0aa5afa75}; WANT_KEY_LINES=${WANT_KEY_LINES:-442}
WANT_TR0_SHA=${WANT_TR0_SHA:-83fa80c7ea7b}; WANT_TR0_LINES=${WANT_TR0_LINES:-906}   # 起点形（git ls-tree 现取对撞）
WANT_TR_SHA=${WANT_TR_SHA:-72e38d75d0df}; WANT_TR_LINES=${WANT_TR_LINES:-962}       # 终点形（现盘对撞）
WANT_TR_ADD=${WANT_TR_ADD:-70}; WANT_TR_DEL=${WANT_TR_DEL:-14}; WANT_TR_NET=${WANT_TR_NET:-56}
ORDER_N=${ORDER_N:-9}; TE_N=${TE_N:-8}; TE_SHA_WANT=${TE_SHA_WANT:-c180609b2f4e}
TEETH_N=${TEETH_N:-11}; NFA_WANT=${NFA_WANT:-5}; NSA_WANT=${NSA_WANT:-6}; DECOY_N=${DECOY_N:-2}
MAN0=${MAN0:-$REC/tree198.manifest}; WANT_MAN0=${WANT_MAN0:-89}
ART_PREV=${ART_PREV:-$O/art198.log}     # 上一批（批 195 重建腿）工件痕：本腿在它之后、art199 之前跑（坑 649）
ART_WRAPLOG=${ART_WRAPLOG:-$O/art198.log}   # 批 195 把 wrapper 锚也写进了 art198.log（不同于批 195 之前的 art196 形）
ARTSHA_PRE=${ARTSHA_PRE:-d0cb51ad552b}  # 批 195 出货态 core
ARTCLI_PRE=${ARTCLI_PRE:-0f4213d501b0}  # 批 195 出货态 cli
ARTWRAP_PRE=${ARTWRAP_PRE:-329280dcb2f1} # wrapper 自批 178 起未换，本批也不换
LINES_BASE0=${LINES_BASE0:-128353}      # 批 195 收盘的 lines 锚＝本批起点（§0 撞 step199 印的起点值）
CLOSE_PREV=${CLOSE_PREV:-$O/close198.log}   # 批 195 收盘腿判定行：全量基数 / 新盘条数 的第二通道
WANT_SITE_N=${WANT_SITE_N:-1897}        # 站点条数**参考值**（本批终点侧不再钉"不变"，只在 §0 回显对撞）
# 本批基线变化键集：批 195 是**写死**五条（当时实测副产物），批 196 改 AUTO ⇒ 由 §8 现取
#   （baseline.json × baseline.json.pre199 非豁免键逐值），再与 step199 判定行印的漂键集互撞。
WANT_CHG_KEYS=${WANT_CHG_KEYS:-AUTO}
MKMAN=${CLOSE199_MKMAN:-1}
SELF=${CLOSE199_SELFTEST:-0}
case "$SELF" in 0|1) : ;; *) die "CLOSE199_SELFTEST=[$SELF] 只许 0/1（坑 489/659）" ;; esac
NARRMUST=${CLOSE199_NARRMUST:-2}        # 批 196 换了 core+cli 两枚 ⇒ §7 通道 A 的枚数参考锚（仍现取判据）
RECMUST=${CLOSE199_RECMUST:-1}          # 1＝要求 records 侧有本批记录件落盘；0＝只回显（首轮早于记录件时用）
T0=$(date +%s)

# 全 sha 尺（指纹盘用 64 位）：与 hex12 并列而不同用，混用就是把漂离尺改成"宽度不等"（坑 676a）。
fsha(){ sha256sum < "$1" | cut -d' ' -f1; }
# 尾项 #202（坑 677h）：本腿 export LC_ALL=C ⇒ 「${串:0:N}」按**字节**切，含中文的诊断串会被切成
#   非法 UTF-8。诊断串不进判据，但坏一次就得重跑一轮才能定位 ⇒ 换 awk 字符形，并做成**带前提断言的自证腿**：
#   ① 字节形必须真的坏（本机若不按字节切，说明这条尺空转 ⇒ 当场点名，别留假牙）；② 字符形必须合法且取满 N 个字符。
cslice(){ [ -n "${1:-}" ] || return 0; printf '%s' "$1" | LC_ALL=C.utf8 awk -v n="$2" '{print substr($0,1,n)}'; }
_cs_probe="整行差 8 行 = 2×4 件"
if printf '%s' "${_cs_probe:0:5}" | iconv -f utf-8 -t utf-8 >/dev/null 2>&1; then
  die "cslice 前提断言红：本机 \${串:0:N} 在 N=5 处切出的仍是合法 UTF-8 ⇒ 坑 677h 的字节切口径在本机不成立，本尺空转（尺=iconv 回环；换机器时要重问这条前提）"
fi
_cs_good=$(cslice "$_cs_probe" 5)
printf '%s' "$_cs_good" | iconv -f utf-8 -t utf-8 >/dev/null 2>&1 \
  || die "cslice 仍切出非法 UTF-8 ⇒ 本机无 C.utf8 locale（尺=iconv 回环，locale -a 现查）"
[ "$_cs_good" = "整行差 8" ] || die "cslice 取 5 字符实测长度 ${#_cs_good} ≠ 期望 8 字节/5 字符（尺=awk substr 字符形）⇒ 截断尺本身坏了"
say "  开局自证：字节形在 N=5 处非法 UTF-8（坑 677h 前提在位）、字符形取满 5 字符且回环合法"
# 开局纯文本哨兵（坑 691）：「comm -23 <(...) <<<X」里 here-string 占的是 stdin 而不是**操作数位**
#   ⇒ comm 只收到一个操作数，报错后什么都不印，下游 grep -c 把"没跑"读成 0 ⇒ 判定行里的"未登记 0"是假绿。
#   先跑**正证腿**：同款坏形在本机必须报错，否则这条尺空转（换机器要重问前提，坑 690 同族）。
#   行尾标记 NS-Probe 是给下面扫描器的豁免锚——这一行**故意**写成被检形，不豁免就会自我命中。
if comm -23 <(printf 'a\nb\n') <<<"a" >/dev/null 2>&1; then  # NS-Probe 坑 691 正证腿（故意用被检形）
  die "坑 691 正证腿红：「comm -23 <(...) <<< 单行串」在本机 rc=0 ⇒ here-string 当操作数在这台机器上不报错，扫描尺空转（前提不成立，换机器要重问）"
fi
#   尺不能用 grep 正则：「<<<」既出现在坏形里，也出现在安全形「<(sort <<<"$(awk)")」的**括号内**。
#   现尺 = 逐字符扫括号深度与引号态，只在**与 comm/join/diff 同一层**出现顶层 <<< 时命中；
#   「 - 」出现则放行（comm -23 - <<<x 里 stdin 是合法操作数）；整行注释与 NS-Probe 标记行跳过。
#   点名换成批 196 的八件 shell 尺件（.py 两件没有多流比较，纳入只会被噪声淹）。
SUSE=( step199.sh rebase199.sh close199.sh art199.sh teeth199a.sh order191.sh sweep199.sh sweep199b.sh )
SSRCS=""; SNSCANN_FILES=0
for f in "${SUSE[@]}"; do
  [ -f "$GG/$f" ] || die "坑 691 哨兵缺件 $GG/$f（尺=[ -f ]，坑 536）⇒ 该件尚未入仓，本批链序没走完"
  SNSCANN_FILES=$((SNSCANN_FILES + 1)); SSRCS="$SSRCS $GG/$f"
done
[ "$SNSCANN_FILES" = "${#SUSE[@]}" ] || die "哨兵点名走了 $SNSCANN_FILES 轮 ≠ 清单 ${#SUSE[@]} 件（坑 648②）"
NSCAN=$(python3 - "$GG" "${SSRCS## }" 2>&1 <<'PY'
import sys, re, os, glob
GG, six = sys.argv[1], sys.argv[2].split()
KW = re.compile(r'(?<![A-Za-z0-9_.])(comm|join|diff)(?![A-Za-z0-9_])')
def scan(path):
    hits = []
    for i, line in enumerate(open(path, errors='replace'), 1):
        s = line.rstrip('\n')
        if s.lstrip().startswith('#') or 'NS-Probe' in s:
            continue
        depth = 0; q = None; j = 0; cmd = None; n = len(s)
        while j < n:
            c = s[j]
            if q:
                if c == q: q = None
                j += 1; continue
            if c in '"\'':
                q = c; j += 1; continue
            if c == '<' and s[j:j+3] == '<<<':
                if cmd is not None and depth == cmd:
                    if not re.search(r'\s-\s', s[cmd:j]):
                        hits.append((i, s.strip()[:76])); cmd = None
                j += 3; continue
            if c == '(':
                depth += 1
            elif c == ')':
                depth -= 1
                if cmd is not None and depth < cmd: cmd = None
            else:
                m = KW.match(s, j)
                if m and (j == 0 or s[j-1] in ' \t;|&$('):
                    cmd = depth; j += m.end() - m.start(); continue
            j += 1
    return hits
bad = []
for p in six:
    bad += [(os.path.basename(p), i, t) for (i, t) in scan(p)]
for p in sorted(glob.glob(os.path.join(GG, '*.sh'))):
    if p not in six:
        bad += [(os.path.basename(p), i, t) for (i, t) in scan(p)]
for b in bad:
    print("  NSHIT %s:%d %s" % b)
print("NSCAN %d" % len(bad))
PY
)
NSIX=$(printf '%s\n' "$NSCAN" | sed -nE 's/^ *NSHIT ([^:]+):.*/\1/p' | grep -cE '^(step199|rebase199|close199|art199|teeth199a|order191|sweep199|sweep199b)\.sh$')
NSCANN=$(printf '%s\n' "$NSCAN" | sed -nE 's/^NSCAN ([0-9]+)$/\1/p' | tail -1)
[ -n "${NSCANN:-}" ] || die "坑 691 扫描器没印出总数行（尺=整行锚定抽 NSCAN）⇒ 该腿没跑，不许记 0（坑 536/648②）"
[ "$NSCANN" = "$(printf '%s\n' "$NSCAN" | grep -c '^  NSHIT ')" ] \
  || die "坑 691 扫描器自相矛盾：总数 $NSCANN ≠ 命中行实计 $(printf '%s\n' "$NSCAN" | grep -c '^  NSHIT ')（坑 648②）"
[ "${NSIX:-0}" = 0 ] || die "本批八件链里有 here-string 占 comm/join/diff 操作数位的形（实测 $NSIX 条）：$(printf '%s\n' "$NSCAN" | grep '^  NSHIT ' | grep -E 'step199|rebase199|close199|art199|teeth199a|order191|sweep199' | tr '\n' '|')（尺=括号深度+引号态同层判定，坑 691）"
SLEG=$(printf '%s\n' "$NSCAN" | grep '^  NSHIT ' | sed -E 's/^ *NSHIT ([^:]+):.*/\1/' | LC_ALL=C sort -u | tr '\n' ' ')
say "  开局文本哨兵（坑 691/619）：正证腿 rc≠0 在位｜八件链（点名 $SNSCANN_FILES 件）命中 0｜全 gate 目录残留 $NSCANN 条 [$SLEG]（历史件带病另账，本腿不 die）"
# 字面反引号哨兵（坑 619）：文本类哨兵必须排在链尾实跑**之前**先单跑（批 190 立的口径）。
#   两件事分开判（坑 648②）：
#   ① 代码位（剥注释后）才是真危险面——双引号里的反引号是命令替换，红因分支会自己跑一条假命令 ⇒ 必须 0；
#   ② 注释位是这批链件头注的行内引号文风（step199/art199/teeth199a/sweep199b 现取共数十处），
#      逐件改写会把文档改动混进本批交付 ⇒ 只回显点名、记挂账，不 die。
#   本腿自己按更严的**全文 0** 判（新件不许带历史文风）。
#   剥注释口径不许用"行首井号才认"的土办法（坑 647 同族：行尾注释会静默恒绿，而实测绝大多数反引号就在行尾）⇒
#   走逐字符引号态机（单引号／双引号带反斜杠转义／反引号串内都不算注释起点），
#   并配双向自证腿：人造"代码位"样本必须被报成 code>0，人造"注释位"样本必须 code=0、comm=2
#   （态机哪天退化成只认行首，这条腿当场红——坑 178 的"新尺红／旧尺绿"双向口径）。
BT=$(printf '\140')       # 八进制取该字符 ⇒ 本件自身因此保持"全文零字面反引号"（坑 619）
[ "${#BT}" = 1 ] || die "printf 取该字符失败（长度 ${#BT}）⇒ 哨兵没有字符可扫（坑 646）"
BTS=$(python3 - "$GG" "$BT" "${SUSE[*]}" <<'PYSCAN'
import os, sys
gg, bt, names = sys.argv[1], sys.argv[2], sys.argv[3].split()

def scan(src):
    code = comm = 0
    for line in src.split("\n"):
        i, q = 0, ""
        while i < len(line):
            c = line[i]
            if q:
                if c == "\\" and q in ('"', bt):
                    i += 2
                    continue
                if c == q:
                    q = ""
                elif c == bt:
                    code += 1
                i += 1
                continue
            if c == bt:
                code += 1
                q = bt
                i += 1
                continue
            if c in ("'", '"'):
                q = c
                i += 1
                continue
            if c == "#" and (i == 0 or line[i - 1] in " \t"):
                comm += line[i:].count(bt)
                break
            i += 1
    return code, comm

bad1, bad2 = scan('say "' + bt + 'truex' + bt + '"')
ok1, ok2 = scan("# note " + bt + "truex" + bt)
selfok = (bad1 >= 1 and bad2 == 0 and ok1 == 0 and ok2 == 2)
tc = tk = 0
hits = []
for n in names:
    src = open(os.path.join(gg, n), encoding="utf-8", errors="replace").read()
    a, b = scan(src)
    tc += a
    tk += b
    if a:
        hits.append("%s=%d" % (n, a))
print("BTK %d %d %d %s SELF=%s" % (len(names), tc, tk, ",".join(hits) or "-", "OK" if selfok else "FAIL"))
PYSCAN
)
[ -n "$BTS" ] || die "反引号态机没印出汇总行（尺=python 的 BTK 行）⇒ 该腿没跑，不许记 0（坑 536/648②）"
# read 逐位取词会把最后那个词连同标签一起给 BTKSELF（实测值 SELF=OK ⇒ 等值断言恒红，坑 653 的
# 反方向：尺子形状没对过盘）。BTK 行五个词是固定形，故首行先断言整行形状（形状不合 ⇒ 空串 ⇒ 下一条 die
# 照旧报 FAIL，把"打印形变了"和"自证真红"两种情况都关在同一个红出口里，不放行第三种）。
read -r BTKN BTKCODE BTKCOMM BTKLIST _BTKTAIL <<<"$(printf '%s\n' "$BTS" | grep -m1 '^BTK ' | sed 's/^BTK //')"
[ "$(printf '%s\n' "$BTS" | grep -cE '^BTK [0-9]+ [0-9]+ [0-9]+ [^ ]+ SELF=(OK|FAIL)$')" = 1 ] \
  || die "反引号态机的汇总行形状不合尺（现取 [$BTS]）⇒ 打印形与抽取式脱钩，此刻两个计数都不可信（坑 648②/662）"
BTKSELF=$(printf '%s\n' "$BTS" | sed -nE 's/^BTK [0-9]+ [0-9]+ [0-9]+ [^ ]+ SELF=(OK|FAIL)$/\1/p')
[ "${BTKSELF:-NONE}" = "OK" ] || die "反引号态机的双向自证腿 FAIL（[$BTKSELF]）⇒ 剥注释口径退化（只认行首那一形会把行尾注释恒绿），先修尺再跑（坑 647/178）"
[ "${BTKN:-0}" = "${#SUSE[@]}" ] || die "反引号态机点名 $BTKN 件 ≠ 清单 ${#SUSE[@]} 件（尺=两侧计数）⇒ 有件没扫（坑 648①）"
chknum BTKCODE "$BTKCODE"; chknum BTKCOMM "$BTKCOMM"
[ "$BTKCODE" = 0 ] || die "仓内链件的**代码位**残留字面反引号 $BTKCODE 处（[$BTKLIST]）⇒ 双引号里那是命令替换，红因分支会自己跑一条假命令（坑 619）"
# 计数尺是**出现次数**而非命中行数：一条注释里写两个反引号时 grep -c 只记 1（文案与实际不符，坑 655/662）。
# 读不到件也不许由 grep 的非零退出悄悄落成"记 0"（坑 536）⇒ 先断言两列在盘且非零字节。
[ -s "$G/close199.sh" ] || die "本腿台架件不在盘或零字节：$G/close199.sh（坑 536：读不到要说，不许记 0）"
[ -s "$GG/close199.sh" ] || die "仓内侧件不在盘或零字节：$GG/close199.sh（坑 536）⇒ 两侧同字节这条还没跑，先别说洗过了"
ownbt=$(grep -o "$BT" "$G/close199.sh" | grep -c . || true)
cbtk=$(grep -o "$BT" "$GG/close199.sh" | grep -c . || true)
[ "$ownbt" = 0 ] || die "本腿台架件 close199.sh 带 $ownbt 处字面反引号（注释位也算，尺=grep -o 出现次数现计）⇒ 新件不许用历史文风（坑 619）"
[ "$cbtk" = 0 ] || die "仓内侧 close199.sh 带 $cbtk 处字面反引号（尺=grep -o 出现次数现计，坑 619）⇒ 台架与仓内有一侧没洗"
say "  反引号哨兵（坑 619，态机剥注释 + 双向自证 $BTKSELF）：仓内链件 $BTKN 件代码位 $BTKCODE（须 0）、注释位 $BTKCOMM 处只回显（历史文风，逐件记挂账不 die）；本腿台架与仓内两件全文 0（现取 $ownbt/$cbtk）"

FACES0=${FACES0:-$O/faces.pre198.txt}; FACES1=${FACES1:-$O/faces.pre199.txt}

# ---- 判定行模板 + 槽位表 + 样板 + 抽取尺：四侧同数，开局先往返自校（坑 662/672/692/711/713）----
# 形制取自 step199.sh（批 196 的最新单表形），**不继承 close198 的缺陷**：close198 没有 SPECS ⇒
#   jlint 报「SPECS=缺 DJ=41」（挂账 #208）。本件必须 JLINT OK，且守卫③ 把这条静态账接进开局。
# 段数 11、槽数 56、抽取尺 11 把（面↔痕那段 10 槽 ⇒ 拆 P7/P7B，sed 替换段只认 \1..\9，坑 669）。
JTMPL='CLOSE199: OK 游标判界入树已自证（src 1 件 + 新面 1 张 + 源形尺 1 件）｜改动集现取 %s 件（仓内 %s 件 / 面树归因 %s 件）交付件点名 %s/%s｜step199 反抽 %s 段、再算撞平 %s 把、jlint 静态账 %s 件 OK｜三账 %s/%s/%s，tunnel 零动 %s 行 %s｜八面 sha 七旧 %s/%s/%s/%s/%s/%s/%s + 199A %s｜新面 199A 执行态 %s 条 分组 %s 行数 %s、源形尺 %s 条｜面↔痕交叉 面臂 %s 条尺臂 %s 条并集判据名各自全在面件/源形尺、逐臂 %s 撞平声明、命名空间越界 %s/%s、零红臂 %s/%s、扫测出处 %s/%s 臂缺痕 %s 件｜order191 锚 %s 臂账实测 %s/%s/%s 牙串 %s 条 %s 台架==仓内对拍 %s 件｜全量三轮 %s/轮 fail=0 且比本批 src 新（基数 %s＋净增 %s）｜起点盘 tree198 %s 条漂离实测 %s 件＝集内 %s ＋ 例外归因 %s、未登记 %s、新盘 tree199 %s 条（%s）｜工件态 %s %s 枚 旧锚 %s 新锚 %s'
jbuild(){ printf "$JTMPL" "$@"; }
# 字符类一律 ASCII（坑 664/676d）：本腿 export LC_ALL=C，全角排除类是按**字节**取补的，
#   「（」本身含 0xEF ⇒ 写成 [^｜] 会把尺子变成永不命中的死尺。段界一律用整串字面锚 + 值形枚举。
P1='s/^CLOSE199: OK 游标判界入树已自证（src 1 件 \+ 新面 1 张 \+ 源形尺 1 件）｜改动集现取 ([0-9]+) 件（仓内 ([0-9]+) 件 \/ 面树归因 ([0-9]+) 件）交付件点名 ([0-9]+)\/([0-9]+)｜step199 .*/\1 \2 \3 \4 \5/p'
P2='s/^.*｜step199 反抽 ([0-9]+) 段、再算撞平 ([0-9]+) 把、jlint 静态账 ([0-9]+) 件 OK｜.*/\1 \2 \3/p'
P3='s/^.*｜三账 ([0-9]+)\/([0-9]+)\/([0-9A-Za-z]+)，tunnel 零动 ([0-9]+) 行 ([0-9a-f]{12})｜.*/\1 \2 \3 \4 \5/p'
P4='s/^.*｜八面 sha 七旧 ([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12}) \+ 199A ([0-9a-f]{12})｜.*/\1 \2 \3 \4 \5 \6 \7 \8/p'
P5='s/^.*｜新面 199A 执行态 ([0-9]+) 条 分组 ([0-9]+\/[0-9]+\/[0-9]+\/[0-9]+\/[0-9]+) 行数 ([0-9]+)、源形尺 ([0-9]+) 条｜.*/\1 \2 \3 \4/p'
P6='s/^.*面↔痕交叉 面臂 ([0-9]+) 条尺臂 ([0-9]+) 条并集判据名各自全在面件\/源形尺、逐臂 ([0-9\/]+) 撞平声明、命名空间越界 ([0-9]+)\/([0-9]+)、.*/\1 \2 \3 \4 \5/p'
P6B='s/^.*、命名空间越界 [0-9]+\/[0-9]+、零红臂 ([0-9]+)\/([0-9]+)、扫测出处 ([0-9]+)\/([0-9]+) 臂缺痕 ([0-9]+) 件｜.*/\1 \2 \3 \4 \5/p'
P7='s/^.*｜order191 锚 ([0-9]+) 臂账实测 ([0-9]+)\/([0-9]+)\/([0-9]+) 牙串 ([0-9]+) 条 ([0-9a-f]{12}) 台架==仓内对拍 ([0-9]+) 件｜.*/\1 \2 \3 \4 \5 \6 \7/p'
P8='s/^.*｜全量三轮 ([0-9]+)\/轮 fail=0 且比本批 src 新（基数 ([0-9]+)＋净增 ([0-9]+)）｜.*/\1 \2 \3/p'
P9='s/^.*｜起点盘 tree198 ([0-9]+) 条漂离实测 ([0-9]+) 件＝集内 ([0-9]+) ＋ 例外归因 ([0-9]+)、未登记 ([0-9]+)、新盘 tree199 ([0-9]+) 条（(新建固化|SAME)）｜.*/\1 \2 \3 \4 \5 \6 \7/p'
P10='s/^.*｜工件态 (pre|post) ([0-9]+) 枚 旧锚 ([0-9a-f]{12}) 新锚 (未换|[0-9a-f]{12})$/\1 \2 \3 \4/p'
jextract(){ local L=$1
  { sed -nE "$P1" <<<"$L"; sed -nE "$P2" <<<"$L"; sed -nE "$P3" <<<"$L"; sed -nE "$P4" <<<"$L"
    sed -nE "$P5" <<<"$L"; sed -nE "$P6" <<<"$L"; sed -nE "$P6B" <<<"$L"; sed -nE "$P7" <<<"$L"
    sed -nE "$P8" <<<"$L"; sed -nE "$P9" <<<"$L"; sed -nE "$P10" <<<"$L"; } | tr '\n' ' ' | sed 's/ *$//'
}
# 槽位表：一张表同时给变量名与类型，顺序就是 JTMPL 的 %s 顺序（坑 692）。
# 类型码：d=纯数字 h=sha256 前 12 c=提交界 7 位 p=路径 k=逗号键名 g=斜杠分组 s=非空串
SPECS=(
  CNCHG:d CVRF:d CVFV:d CDN:d CDA:d
  JSEG:d JREC:d JJL:d
  LOCK:d TLOCK:d LD:d TLINES:d TSHA:h
  F1:h F2:h F3:h F4:h F5:h F6:h F7:h F199:h
  NFACE:d GRP:g FLINES:d VSN:d
  NFA:d NSA:d RSTR:g NPFIX:d NPSPFIX:d NZERO:d ZDECL:d NCOV:d NCOVN:d NMISS:d
  ORD:d ON:d OP:d OF:d TEN:d TESHA:h NPAIR:d
  FULL:d BASEF:d PLUSN:d
  M0:d NDR:d NDRIN:d NATTR:d NOFF:d M1:d M1ST:s
  ARTST:s ARTN:d ARTOLD:h ARTNEW:s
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
    [ "$bad" = 0 ] || { say "FATAL $why 第 $((i + 1)) 槽 [$(cslice "$v" 24)] 不合类型 $ty（尺=tcheck 逐槽正则，坑 646/692）"; return 1; }
    i=$((i + 1))
  done
  return 0
}
# 样板 56 词元＝模板 %s 位数：数值槽给互不相同的递增数，hex 槽用真锚（形要对得上 [0-9a-f]{12}），
#   逐臂槽用「11 项斜杠串」词形，尾四槽按值形枚举（pre/post、未换|12hex）。
DJ=(2 3 4 5 6
    7 8 9
    10 11 12 13 581983240380
    aff532c3dbb6 59634405ec69 756aa1daa8a8 63851cb005cf 5f0768c231d8 d637fd3fa2b2 190bdca829a4 44edfbc19d5d
    14 15/16/17/18/19 20 21
    5 6 0/5/11/6/4/0/6/1/1/1/0 22 23 24 25 26 27 28
    9 29 30 31 32 c180609b2f4e 33
    34 35 36
    37 38 39 40 41 42 新建固化
    pre 43 d0cb51ad552b 未换)
NDJ=${#DJ[@]}
[ "$NDJ" = "$NSPC" ] || die "样板词元实测 $NDJ ≠ 槽位表 $NSPC（尺=两侧数组长度）⇒ 名表与样板脱钩（坑 692）"
NPCT=$(printf '%s' "$JTMPL" | grep -o '%s' | wc -l)
[ "$NPCT" = "$NDJ" ] || die "模板 %s 位数实测 $NPCT ≠ 样板词元 $NDJ ⇒ 判定行会漏位（坑 648②）"
NOCT=$(printf '%s' "$JTMPL" | grep -oE '%[^s%]' | grep -c .)
[ "$NOCT" = 0 ] || die "模板含非 %s 的百分号格式位 $NOCT 处 ⇒ printf 会吃掉参数（坑 669 同族）"
for w in "${DJ[@]}"; do case "$w" in *'%'*) die "样板词元含百分号（[$w]）⇒ 污染 printf 格式串";; esac; done
DLINE=$(jbuild "${DJ[@]}")
DGOT=$(jextract "$DLINE")
[ "$DGOT" = "${DJ[*]}" ] || {
  say "  样板行：$DLINE"
  die "判定行往返自校不过：抽出 [$(cslice "$DGOT" 260)] ≠ 样板 [$(cslice "${DJ[*]}" 260)]（首个差异位 $(python3 -c "
a='${DJ[*]}'.split(); b='$DGOT'.split()
i=0
while i<min(len(a),len(b)) and a[i]==b[i]: i+=1
print(i+1)")）⇒ 尺子与文案脱钩，本腿不配开跑（坑 672/648②）"; }
NSEGD=$(awk -F'｜' '{print NF}' <<<"$DLINE")
[ "$NSEGD" = 11 ] || die "样板段数实测 $NSEGD ≠ 11（尺=awk -F'｜' NF）⇒ 段数锚与判定行结构脱钩（坑 648②）"
[ "$(printf '%s' "$JTMPL" | grep -o '｜' | wc -l)" = "$((NSEGD - 1))" ] || die "模板分隔符数与样板段数不吻合（尺=grep -o 计数，不是 grep -c 行数）（坑 648②）"
read -r -a DSAMP <<<"$DGOT"
tcheck DSAMP "样板行反抽" || die "槽位表在样板上不成立 ⇒ 表与抽取尺有一侧坏了，本腿不配开跑（坑 672/692）"
# 逐尺词元数自校：只断"恰一行"不够，少捕一槽时 read 会把后面的槽整体左移（坑 711）。
PSLOTS="P1:5 P2:3 P3:5 P4:8 P5:4 P6:5 P6B:5 P7:7 P8:3 P9:7 P10:4"
PSUM=0; PRULN=0
for pair in $PSLOTS; do
  _p=${pair%%:*}; _w=${pair##*:}
  eval "_txt=\$$_p"
  [ -n "${_txt:-}" ] || die "抽取尺 $_p 没定义（坑 536）"
  _g=$(printf '%s' "$_txt" | grep -oE '\\[1-9][0-9]*' | sed 's/\\//' | LC_ALL=C sort -n -u | grep -c .)
  [ "$_g" = "$_w" ] || die "抽取尺 $_p 的替换段组号实测 $_g 个 ≠ 声明 $_w 槽（尺=组号去重现取）⇒ 尺与槽位表不同源（坑 711/648②）"
  [ "$_g" -le 9 ] || die "抽取尺 $_p 捕获组 $_g > 9 ⇒ 第 10 组起被 sed 当字面量（坑 669）"
  PSUM=$((PSUM + _w)); PRULN=$((PRULN + 1))
done
[ "$PSUM" = "$NDJ" ] || die "$PRULN 把抽取尺合计槽数 $PSUM ≠ 模板槽数 $NDJ（尺=逐尺现取相加）⇒ 有槽反抽不到＝假白名单（坑 672）"
[ "$PRULN" = "$NSEGD" ] || die "抽取尺把数 $PRULN ≠ 判定行段数 $NSEGD（面↔痕那段拆了 P6/P6B，段数按｜计）⇒ 尺数与段数不同源"
say "落点 O=$O LOG=$LOG 前缀=$EXPECT RID=$RID 起点=$BASE 仓=$REPO 面树=$VFACEROOT｜判定行四侧同数 $NPCT/$NSPC/$NDJ/$PSUM 通过（$NSEGD 段、$PRULN 把尺，坑 672/692/711）"

# ---- 十一臂红集合的现盘尺：§0 用它撞 step199 印的串、§2 用它撞 teeth199a.sh 的 MUST_*/NEVER_* 声明 ----
#   同一份 .red、两个对照侧（上游腿判定行 / 驱动脚本文本声明），所以不是同源自证（坑 668）。
#   批 196 = 5 面臂（E_decoy + R1..R4）+ 6 尺臂（S6_shape_decoy + S1..S5）：
#   面臂红名落在 t_cursor199.cj（前缀 c199/），尺臂红名落在 vshape199.py（前缀 vshape199.）
#   ⇒ 两侧并集分开计，混成一个集合就没法证"命名空间纯净"。
FACE_ARMS='E_decoy R1_unguarded_read R2_overflowed_lie R3_overfix_ge R4_advance_on_fail'
SHAPE_ARMS='S6_shape_decoy S1_alloc_first S2_drop_recvloop_guard S3_verify_before_guard S4_over_reset S5_cursor_lock'
ARMS_ALL="$FACE_ARMS $SHAPE_ARMS"
DECOY_ARMS='E_decoy S6_shape_decoy'
RSTR=""; RSTR_F=""; RSTR_S=""; NTOT_RED=0; NTOT_F=0; NTOT_S=0
ZARM=""; NZERO=0
NFA=$(printf '%s\n' $FACE_ARMS | grep -c .); NSA=$(printf '%s\n' $SHAPE_ARMS | grep -c .)
NAA=$(printf '%s\n' $ARMS_ALL | grep -c .)
[ "$((NFA + NSA))" = "$NAA" ] || die "臂表自相矛盾：面臂 $NFA ＋ 尺臂 $NSA ≠ 全集 $NAA（尺=三串各自 grep -c .）⇒ 有臂同时落在两侧或漏侧（坑 648②）"
[ "$NAA" = "$TEETH_N" ] || die "臂表实测 $NAA 条 ≠ 锚 \$TEETH_N=$TEETH_N ⇒ 上游多跑/少跑了一臂而判定行没跟上（坑 648①）"
[ "$NFA" = "$NFA_WANT" ] || die "面臂数实测 $NFA ≠ 锚 $NFA_WANT（E_decoy + R1..R4）"
[ "$NSA" = "$NSA_WANT" ] || die "尺臂数实测 $NSA ≠ 锚 $NSA_WANT（S6_shape_decoy + S1..S5）"
for _a in $ARMS_ALL; do
  # 存在性检查必须在**函数调用之外**做：die 在 $(…) 里只退子 shell，父进程拿到一句中文串，
  #   下一句算术直接炸成"语法错"⇒ 红因被伪装成尺子坏了（批 194 沙箱实测）。
  # 诱饵臂的合法读数是"零行"（文件在、内容为换行）⇒ 用 -e 而不是 -s；零行由下面的计数现印，不当缺件。
  [ -e "$O/teeth199a.$_a.red" ] || die "缺 $O/teeth199a.$_a.red（坑 536）⇒ 臂 $_a 没有读数，红集合尺断了，不许记零红（反证腿此刻还在跑就收盘，本腿不替它记绿）"
  _n=$(grep -c . "$O/teeth199a.$_a.red")
  case "$_n" in ''|*[!0-9]*) die "臂 $_a 的红条数 [$_n] 非纯数字（尺=grep -c .）⇒ 计数尺坏了（坑 646）";; esac
  RSTR="${RSTR:+$RSTR/}$_n"; NTOT_RED=$((NTOT_RED + _n))
  [ "$_n" = 0 ] && { NZERO=$((NZERO + 1)); ZARM="$ZARM $_a"; }
  case " $FACE_ARMS " in *" $_a "*) NTOT_F=$((NTOT_F + _n)); RSTR_F="${RSTR_F:+$RSTR_F/}$_n";;
                          *) NTOT_S=$((NTOT_S + _n)); RSTR_S="${RSTR_S:+$RSTR_S/}$_n";; esac
done
# step199 的两槽串自带 "N条=" 前缀（它自己校验过前缀数与词元数一致）⇒ 本腿的对照串必须同形再撞，
#   否则 "5条=0/5/11/6/4" 对上裸串 "0/5/11/6/4" 是当批永红（坑 653）。
RSTR_F="$NFA条=$RSTR_F"; RSTR_S="$NSA条=$RSTR_S"
# 前缀 "N条=" 粘在**首个读数**上、不是独立词元 ⇒ 先整串锚定证形，再剥前缀才切分。
# （原式按 "NFA+1" 断言，把前缀当成一个词元 ⇒ 本腿第一次实跑即假红；这是坑 653 的反方向：
#   尺自己的形状没对过盘，而不是被测件有问题。修尺的同时把"形"也钉住，免得退化成恒绿的裸切分。）
[ "$(printf '%s' "$RSTR_F" | grep -cE '^[0-9]+条=[0-9]+(/[0-9]+)*$')" = 1 ] || die "面臂串 [$RSTR_F] 不合「N条=数(/数)*」形（尺=整串锚定）⇒ 前缀与累加环脱钩（坑 648②）"
[ "$(printf '%s' "$RSTR_S" | grep -cE '^[0-9]+条=[0-9]+(/[0-9]+)*$')" = 1 ] || die "尺臂串 [$RSTR_S] 不合同一形（尺同上）"
[ "$(printf '%s' "$RSTR_F" | sed 's/^[0-9][0-9]*条=//' | tr '/' '\n' | grep -c .)" = "$NFA" ] || die "面臂串 [$RSTR_F] 剥前缀后词元实计 ≠ $NFA（尺=sed 剥前缀 + 串内切分现计）⇒ 累加环漏臂（坑 648①）"
[ "$(printf '%s' "$RSTR_S" | sed 's/^[0-9][0-9]*条=//' | tr '/' '\n' | grep -c .)" = "$NSA" ] || die "尺臂串 [$RSTR_S] 剥前缀后词元实计 ≠ $NSA（尺同上）⇒ 累加环漏臂（坑 648①）"
chknum NTOT_F "$NTOT_F"; chknum NTOT_S "$NTOT_S"; chknum NZERO "$NZERO"
ZSTR=""; for _z in $ZARM; do ZSTR="${ZSTR:+$ZSTR/}$_z"; done
NUNION_F=$(for _a in $FACE_ARMS; do cat "$O/teeth199a.$_a.red"; done | LC_ALL=C sort -u | grep -c .)
NUNION_S=$(for _a in $SHAPE_ARMS; do cat "$O/teeth199a.$_a.red"; done | LC_ALL=C sort -u | grep -c .)
[ "$NUNION_F" -le "$NTOT_F" ] || die "面臂红并集 $NUNION_F > 逐臂合计 $NTOT_F（尺=grep -c × sort -u）⇒ 计数尺坏了（坑 648②）"
[ "$NUNION_S" -le "$NTOT_S" ] || die "尺臂红并集 $NUNION_S > 逐臂合计 $NTOT_S（尺同上）⇒ 计数尺坏了（坑 648②）"
NUNION=$((NUNION_F + NUNION_S))
# 并集这把尺只钉自己的界内恒等式（单臂最大 ≤ 并集 ≤ 逐臂合计）：它是**判据名去重数**，
#   与 teeth/step 判定行里"互异 N/N"（红集合两两不同的**臂数**）是两个量，拿一个撞另一个就是当批永红（坑 710）。
MAXARM=$(for _a in $ARMS_ALL; do grep -c . "$O/teeth199a.$_a.red"; done | LC_ALL=C sort -n | tail -1)
chknum MAXARM "$MAXARM"
[ "$NUNION" -ge "$MAXARM" ] || die "红名并集 $NUNION < 单臂最大红条 $MAXARM（尺=同名 .red 逐臂 grep -c × sort -n 取尾）⇒ 并集尺断了（坑 648②）"
[ "$NUNION" -le "$NTOT_RED" ] || die "红名并集 $NUNION > 逐臂合计 $NTOT_RED（尺=同一批 .red 的两把计数）⇒ 计数尺坏了（坑 648②）"
say "  臂表现取：全集 $NAA 条（面臂 $NFA／尺臂 $NSA）｜逐臂红条 $RSTR（面 $RSTR_F／尺 $RSTR_S）｜合计 $NTOT_RED、并集 $NUNION（面 $NUNION_F／尺 $NUNION_S）、单臂最大 $MAXARM｜零红臂 $NZERO 条 [$ZSTR]"

miss=""

say "== 0) step199 判定行现取逐段反抽 + 本腿独立再算撞平（拿日志自比不算证据，坑 668）=="
SL=$O/step199.log
[ -s "$SL" ] || die "缺 $SL 或零字节（坑 536）⇒ 入树腿没跑，本腿没有对象"
nAB=$(grep -cE '^STEP199 ABORT' "$SL"); [ "$nAB" = 0 ] || die "step199.log 含 ABORT 痕 $nAB 行 ⇒ 前置未齐就没跑全量，本腿不得替它记绿（坑 499）"
nOKs=$(grep -cE '^STEP199: OK ' "$SL"); [ "$nOKs" = 1 ] || miss="$miss step199 判定行命中 $nOKs ≠ 1（坑 561）"
nNLs=$(grep -cE '^STEP199: NEEDS-LOOK' "$SL"); [ "$nNLs" = 0 ] || miss="$miss step199.log 含 NEEDS-LOOK 兜底痕 $nNLs 行 ⇒ 与判定行并存，作废（坑 561）"
nSelf=$(grep -cE '^\[SELFTEST\]' "$SL"); [ "$nSelf" = 0 ] || miss="$miss step199.log 行首 SELFTEST 标记 $nSelf 行（坑 489/659）"
S0L0=$(sed -nE 's/^落点 O=([^ ]+) .*/\1/p' "$SL" | head -1)
[ "$S0L0" = "$O" ] || die "step199.log 落点 [$S0L0] ≠ 本腿 \$O [$O]（尺=整行锚定 + 等值）⇒ 沙箱痕不作正式证据（坑 656/660）"
SJ=$(grep -m1 '^STEP199: OK ' "$SL"); SJLINE=$(printf '%s\n' "$SJ")
NSEGJ=$(awk -F'｜' '{print NF}' <<<"$SJ"); chknum NSEGJ "$NSEGJ"
# 段数尺钉上游**自己首行的往返自校串**（它声明"段数 A/B"）：A==B 证它自校自洽，NSEGJ==A 证它的判定行
#   与它自己的模板同形。出处是 step199.log，与本腿模板无关（拿本腿段数量上游是伪耦合，坑 676c）。
SELT=$(sed -nE 's/.*（段数 ([0-9]+)\/([0-9]+)、.*/\1 \2/p' "$SL" | head -1)
[ -n "$SELT" ] || die "step199.log 里抽不出自校声明的「段数 A/B」（尺=sed 行内锚，首行实测 [$(cslice "$(head -1 "$SL")" 70)]）⇒ 上游腿的自校串形变了，先怀疑尺（坑 653）"
read -r SA SB <<<"$SELT"
[ "$SA" = "$SB" ] || die "step199 自校声明段数 $SA/$SB 两侧不等（尺=同一行反向抽取）⇒ 它自己的段锚就不自洽（坑 648②）"
[ "$NSEGJ" = "$SA" ] || die "step199 判定行实测段数 $NSEGJ ≠ 它自校声明的 $SA（坑 646）"
# 十三把反抽尺与 step199 的 JTMPL 逐字对齐；上游文案改了这里应当**红**（抽取式与实印形状脱钩）。
QA=$(sed -nE 's/^STEP199: OK 改动集现取 ([0-9]+) 件（src 恰 ([0-9]+) 件，提交界 ([0-9a-f]{7})／未提交在算）｜属主闸 在盘 ([0-9]+) 件非 zen:zen 实测 ([0-9]+) 件｜.*/\1 \2 \3 \4 \5/p' <<<"$SJLINE" | tail -1)
QB=$(sed -nE 's/^.*｜src 归因 ([A-Za-z0-9_./-]+) \+([0-9]+)\/-([0-9]+) 净额 ([0-9]+) 且 lines ([0-9]+)->([0-9]+)｜.*/\1 \2 \3 \4 \5 \6/p' <<<"$SJLINE" | tail -1)
QC=$(sed -nE 's/^.*｜基线漂键实测 ([0-9]+) 条（([A-Za-z0-9_,]+)）各自带归因（站点位移 ([0-9]+) 条逐条撞 git diff 阶梯窗、净额对 ([0-9]+\/[0-9]+)、条数 ([0-9]+)->([0-9]+) 逐件归因、新 import ([0-9]+) 行供养涨包对 ([0-9]+) 对）｜三账 .*/\1 \2 \3 \4 \5 \6 \7 \8/p' <<<"$SJLINE" | tail -1)
QD=$(sed -nE 's/^.*｜三账 ([0-9]+)\/([0-9]+)\/([0-9A-Za-z]+) 零动｜.*/\1 \2 \3/p' <<<"$SJLINE" | tail -1)
QE=$(sed -nE 's/^.*｜七面 sha 不换 ([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})｜.*/\1 \2 \3 \4 \5 \6 \7/p' <<<"$SJLINE" | tail -1)
QF=$(sed -nE 's/^.*｜新面 199A ([0-9a-f]{12}) 执行态 ([0-9]+) 条 分组 ([0-9]+\/[0-9]+\/[0-9]+\/[0-9]+\/[0-9]+) 行数 ([0-9]+)｜.*/\1 \2 \3 \4/p' <<<"$SJLINE" | tail -1)
QG=$(sed -nE 's/^.*｜注册 冒烟 ([0-9]+) 调用点 ([0-9]+) main ([0-9]+)->([0-9]+) 行｜.*/\1 \2 \3 \4/p' <<<"$SJLINE" | tail -1)
QH=$(sed -nE 's/^.*｜面树 ([0-9]+) 件时间尺漂动 ([0-9]+) 件全归因、指纹新增 ([0-9]+) 改面 ([0-9]+)、起点盘 (SAME|新建固化)｜.*/\1 \2 \3 \4 \5/p' <<<"$SJLINE" | tail -1)
QI=$(sed -nE 's/^.*｜order191 锚 ([0-9]+) 臂 实测 ([0-9]+)\/([0-9]+)\/([0-9]+) 两侧同字节 牙串 ([0-9]+) 条 ([0-9a-f]{12})｜.*/\1 \2 \3 \4 \5 \6/p' <<<"$SJLINE" | tail -1)
QJ=$(sed -nE 's/^.*｜teeth199a ([0-9]+) 臂 面臂红 ([0-9]+条=[0-9\/]+) 尺臂红 ([0-9]+条=[0-9\/]+) 恒等式面 ([0-9]+) 尺 ([0-9]+) 盲区 ([0-9]+\/[0-9]+\/[0-9]+\/[0-9]+)（handshake\/recvLoop\/failSession\/VerifyHostKey） 互异 ([0-9]+)\/([0-9]+) 还原 transport\/face=[0-9a-f]{12}\/[0-9a-f]{12} 撞现盘｜.*/\1 \2 \3 \4 \5 \6 \7 \8/p' <<<"$SJLINE" | tail -1)
QJ2=$(sed -nE 's/^.*｜teeth199a [0-9]+ 臂 面臂红 [0-9]+条=[0-9\/]+ 尺臂红 [0-9]+条=[0-9\/]+ 恒等式面 [0-9]+ 尺 [0-9]+ 盲区 [0-9]+\/[0-9]+\/[0-9]+\/[0-9]+（handshake\/recvLoop\/failSession\/VerifyHostKey） 互异 [0-9]+\/[0-9]+ 还原 transport\/face=([0-9a-f]{12})\/([0-9a-f]{12}) 撞现盘｜.*/\1 \2/p' <<<"$SJLINE" | tail -1)
QK=$(sed -nE 's/^.*｜工件起点未换 ([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})｜全量.*/\1 \2 \3/p' <<<"$SJLINE" | tail -1)
QL=$(sed -nE 's/^.*｜全量三轮 pass=([0-9]+)\/轮 fail=0（基数 ([0-9]+)\+净增 ([0-9]+)）$/\1 \2 \3/p' <<<"$SJLINE" | tail -1)
for v in QA QB QC QD QE QF QG QH QI QJ QJ2 QK QL; do
  [ "$(printf '%s\n' "${!v}" | grep -c .)" = 1 ] || die "step199 判定行抽取 $v 命中 $(printf '%s\n' "${!v}" | grep -c .) 行 ≠ 1（尺=整行锚定 sed -nE）⇒ 抽取式与实印形状脱钩（坑 648②/653）"
done
for pair in "QA:5" "QB:6" "QC:8" "QD:3" "QE:7" "QF:4" "QG:4" "QH:5" "QI:6" "QJ:8" "QJ2:2" "QK:3" "QL:3"; do
  _v=${pair%%:*}; _want=${pair##*:}; _got=$(printf '%s\n' "${!_v}" | wc -w)
  [ "$_got" = "$_want" ] || die "step199 判定行抽取 ${_v} 词元实测 ${_got} ≠ 声明 ${_want}（尺=wc -w）⇒ 抽取式少捕或上游改了文案（坑 646/692）：[${!_v}]"
done
read -r xNCHG xNSRC xHEAD xOWN xOWNBAD <<<"$QA"
read -r xSPATH xADD xDEL xNET xLOLD xLNEW <<<"$QB"
read -r xKEYN xKEYCSV xSHIFT xSHFNET xSITEN0 xSITEN1 xIMP xEPAIRS <<<"$QC"
read -r xLOCK xTLOCK xLD <<<"$QD"
read -r x185 x189 x190 x195 x196 x197 x198 <<<"$QE"
read -r x199s xN199 xGRP xFL <<<"$QF"
read -r xSMOKE xCALL xMPRE xMNOW <<<"$QG"
read -r xVF xVDRIFT xVNEW xVCHG xVST <<<"$QH"
read -r xOANCH xON2 xOP2 xOF2 xTEN2 xTESH2 <<<"$QI"
read -r xjNA xjFACE xjSHAPE xjWANT xjVSHA xjBLIND xjU xjNZ <<<"$QJ"
read -r xjTR xjF2 <<<"$QJ2"
read -r xAC xAL xAW <<<"$QK"
read -r xFULL xBASEF xPLUS <<<"$QL"

# ---- 本腿独立再算（每条 rec 都要有一把**不读日志**的尺）----
LOCK_GOT=$(grep -rn --include='*.cj' -o '\.lock()' "$REPO/src" | wc -l)
TLOCK_GOT=$(grep -o '\.lock()' "$TUN" | wc -l)
TLINES_GOT=$(wc -l < "$TUN"); TSHA_GOT=$(hex12 "$TUN") || die "tunnel.cj sha12 取形失败"
FRL=$O/facts.199.json
[ -s "$FRL" ] || die "缺 $FRL（step199 §1b 应已采）⇒ facts 侧断了，lockdial/边权没有读数（坑 536）"
LD_GOT=$(python3 -c "import json;print(json.load(open('$FRL'))['lockdial_total'])" 2>/dev/null)
[ -n "${LD_GOT:-}" ] || die "从 $FRL 取不出 lockdial_total ⇒ §0 的复算断了（坑 536）"
NPUB_GOT=$(grep -c '^[[:space:]]*publishSnapshot(snap)$' "$TUN")
# 七张旧面 + 199A：本批主张旧面**一字不换**（src 只动 transport.cj）。
FACE_GOT=(); FNMISS=""
# 198A 的件名是 t_hostkey198.cj（批 195 立，#205 验签面）——**不是** t_sshsess198.cj：
# 196A/197A 才叫 sshsess（#176 会话生命周期），本腿第一次实跑照抄了 197 的词干 ⇒ 第 7 张凑不出、
# "sha 不换"这条被测对象缺席（坑 653 反方向：先怀疑探针，别怀疑面）。
for pair in "t_realnest185.cj:$SHA185" "t_matchlock189.cj:$SHA189" "t_snapshot190.cj:$SHA190" "t_delay195.cj:$SHA195" "t_sshsess196.cj:$SHA196" "t_sshsess197.cj:$SHA197" "t_hostkey198.cj:$SHA198"; do
  fn=${pair%%:*}; want=${pair##*:}
  fp=$(find "$VFACEROOT/src" -name "$fn" | head -1)
  [ -n "$fp" ] && [ -s "$fp" ] || { FNMISS="$FNMISS $fn"; continue; }
  g=$(hex12 "$fp"); [ "$g" = "$want" ] || miss="$miss 旧面 $fn sha $g ≠ 锚 $want ⇒ 本批主张旧面零字节"
  FACE_GOT+=("$g")
done
[ "${#FACE_GOT[@]}" = 7 ] || die "旧面复算只凑出 ${#FACE_GOT[@]} 张（缺$FNMISS）⇒「sha 不换」这条没有被测对象（坑 536）"
SHA199_GOT=$(hex12 "$FACE199") || die "199A sha12 取形失败"
NOW_FACE=$SHA199_GOT          # 反证腿「还原 face」那枚的对照侧（§3 另撞 teeth 痕里的起点/还原两枚）
# 新面基数尺与面构造**同源**（坑 700）：199A 是手写 check 字面量 ⇒ 基数 = 对 $FACE199 现取
#   grep -c 'check("c199/'；分组尺由**注释横幅定界**（与 step199 §1d、teeth199a 同口径，坑 640），
#   另钉"横幅自称条数"与实数互撞，防止只改文案不改判据。
N_STATIC=$(grep -c 'check("c199/' "$FACE199")
N_HEADCHK=$(grep -cE '^check\("c199/' "$FACE199")
MEAS=$(awk 'index($0,"// ===== 组")>0{if(seen)printf "%d ",c; c=0; seen=1; next} index($0,"check(\"c199/")>0{c++} END{if(seen)printf "%d\n",c}' "$FACE199")
GRP_GOT=$(printf '%s' "$MEAS" | tr -s ' ' '\n' | grep . | paste -sd/ -)
NGB=$(printf '%s\n' $MEAS | grep -c .)
SUMG=$(printf '%s\n' $MEAS | awk '{s+=$1} END{print s+0}')
[ "$NGB" = 5 ] || die "分组尺组数实测 $NGB ≠ 5（尺=横幅定界 awk）⇒ 面里横幅形变了（坑 653）"
[ "$SUMG" = "$N_STATIC" ] || die "分组尺不守恒：五组相加 $SUMG ≠ 基数 $N_STATIC（尺=同一 awk 的两级计数）⇒ 有判据落在横幅之外（坑 648②）"
[ "$N_HEADCHK" = 0 ] || die "行首（未缩进）check 字面量 $N_HEADCHK 条 ≠ 0 ⇒ 基数尺的缩进前提塌了（坑 640）"
# 横幅自称条数 ⇄ 横幅定界实数：两条读法吃同一件面，但一个是**人写的文案**、一个是**我数的行**，
#   只对"总条数"（SUMG==基数）而不逐组对撞，就允许「组二写 5 条实际 6 条、组三写 4 条实际 3 条」互相抵账。
DECL=$(LC_ALL=C awk 'index($0,"// ===== 组")>0{ k=index($0,"（"); if(k==0){print "NA"; next} s=substr($0,k+3); if(match(s,/^[0-9]+/)) print substr(s,RSTART,RLENGTH); else print "NA" }' "$FACE199")
NDECL=$(printf '%s\n' "$DECL" | grep -c .)
DECSV=$(printf '%s\n' "$DECL" | paste -sd/ -)
[ "$NDECL" = 5 ] || die "横幅自称条数只抽出 $NDECL 组 ≠ 5 组（尺=awk 横幅定界 + 全角括号后首段数字）⇒ 横幅形变了，先怀疑尺（坑 653）"
case "$DECSV" in *NA*) die "某组横幅里抽不出自称条数（实测串 [$DECSV]）⇒ 文案形不是「（N 条」（坑 653）";; esac
[ "$DECSV" = "$GRP_GOT" ] && rec group_declare \
  || miss="$miss 分组尺两把不等：横幅自称 $DECSV ≠ 逐组实数 $GRP_GOT（尺=同一件面件的 awk 两级读法）⇒ 有判据挪了组没改文案（坑 648②）"
FLINES=$(wc -l < "$FACE199")
# 源形尺条数两通道（坑 655/651）：① 静态 = 唯一 rule 名 + 动态 claim 表名（两桶必须不相交）；
#   ② 痕 = vshape199 基线自印「条数 N」。锚 VS_N 只作第三方对撞。
VS_STATIC=$(grep -oE 'rule\("vshape199\.[^"]+"' "$VS199" | sed -E 's/^rule\("//; s/"$//' | LC_ALL=C sort -u)
NS_STATIC=$(printf '%s\n' "$VS_STATIC" | grep -c .)
VS_DYN=$(grep -oE '"[A-Za-z0-9_-]+-guarded"' "$VS199" | tr -d '"' | LC_ALL=C sort -u)
NS_DYN=$(printf '%s\n' "$VS_DYN" | grep -c .)
[ "$NS_STATIC" -gt 0 ] && [ "$NS_DYN" -gt 0 ] || die "源形尺两桶都须非空：静态 $NS_STATIC／动态 $NS_DYN（尺=rule 名与 claim 名各自现取）⇒ 抽取式没落点（坑 638）"
VS_OVER=$(comm -12 <(printf '%s\n' "$VS_STATIC" | LC_ALL=C sort) <(printf '%s\n' "$VS_DYN" | LC_ALL=C sort) | grep -c .)
[ "$VS_OVER" = 0 ] || die "静态 rule 名与动态 claim 名重合 $VS_OVER 条 ⇒ 相加会重计，条数锚变成假账（坑 648②）"
VS_GOT=$((NS_STATIC + NS_DYN))
VSTRACE=""; NVT=0
for vf in "$O/teeth199a.baseline.vshape" "$O/sweep199.baseline.vshape" "$O/sweep199b.base.vshape"; do
  [ -s "$vf" ] || continue
  n=$(sed -nE 's/^条数 ([0-9]+) 通过 ([0-9]+) 失败 ([0-9]+).*/\1/p' "$vf" | tail -1)
  p=$(sed -nE 's/^条数 ([0-9]+) 通过 ([0-9]+) 失败 ([0-9]+).*/\2/p' "$vf" | tail -1)
  f=$(sed -nE 's/^条数 ([0-9]+) 通过 ([0-9]+) 失败 ([0-9]+).*/\3/p' "$vf" | tail -1)
  [ -n "$n" ] || die "$vf 抽不出「条数 N 通过 P 失败 F」整行 ⇒ 源形尺输出形变了（坑 653）"
  [ "$((p + f))" = "$n" ] || die "$vf 恒等式不闭合：$p + $f ≠ $n（尺=同一行三数）⇒ 痕自相矛盾（坑 561）"
  NVT=$((NVT + 1)); VSTRACE="$VSTRACE $(basename "$vf")=$n"
  [ "$n" = "$VS_GOT" ] || die "源形尺条数两通道不等：静态现取 $VS_GOT（唯一 rule $NS_STATIC ＋ claim $NS_DYN）vs $vf 自印 $n ⇒ 有一侧坏（坑 668）"
done
[ "$NVT" -gt 0 ] || die "三条源形尺基线痕都不可读 ⇒ 条数没被任何实测钉住（缺痕即 FATAL，坑 536/651）"
[ "$VS_GOT" = "$VS_N" ] || miss="$miss 源形尺条数现取 $VS_GOT ≠ 锚 $VS_N（尺=静态两桶相加，痕通道 $VSTRACE 同值）⇒ 牙少了没人说"
# 面盲区那条主张走**两把不同口径的尺**（与 step199 §4 同口径但各读各的盘，坑 640/668）：
#   ① 纯 grep：三个调用点词元必须"每一次出现都在行首注释里"（raw == 注释行数 ⇒ 剥完必为 0）；
#   ② VerifyHostKey 允许落在代码里，但 raw − 行首注释行数 才是 lex_strip 应当给出的读数。
#   §3 再把这把现算值撞 teeth199a.log 的 lex_strip 自证串（第三条通道）。
#   前提塌了，「调用点层归源形尺」的臂划分就要重述（$VS_GOT 条的归属变了）。
BLIND=""
for w in handshake recvLoop failSession; do
  raww=$(grep -c "$w" "$FACE199"); cmtw=$(grep -cE "^[[:space:]]*//.*$w" "$FACE199")
  chknum raww "$raww"; chknum cmtw "$cmtw"
  [ "$raww" = "$cmtw" ] || miss="$miss 盲区词元 $w 纯 grep 口径 raw=$raww 而注释行=$cmtw ⇒ 有非注释行含它，与「面里 0 处」矛盾（尺=两把 grep 于 $FACE199）"
  BLIND="${BLIND:+$BLIND/}0"
done
rawvh=$(grep -c VerifyHostKey "$FACE199"); cmtvh=$(grep -cE '^[[:space:]]*//.*VerifyHostKey' "$FACE199")
chknum rawvh "$rawvh"; chknum cmtvh "$cmtvh"
[ "$rawvh" -ge "$cmtvh" ] || die "VerifyHostKey 注释行 $cmtvh > raw $rawvh（尺=同一件面文件两把 grep）⇒ 分箱漏行，盲区串没意义（坑 648②）"
BLIND="$BLIND/$((rawvh - cmtvh))"
BLIND_GOT=$BLIND
# 零动件两枚：本批主张只动 transport.cj ⇒ key.cj / ssh.cj 的行数与 sha 必须逐字撞锚（防"顺手改了第三件"）。
NOW_KEY=$(hex12 "$REPO/$ZERO1") || die "现盘 key.cj sha12 取形失败"; KLINES=$(wc -l < "$REPO/$ZERO1")
NOW_SSH=$(hex12 "$REPO/$ZERO2") || die "现盘 ssh.cj sha12 取形失败"; SLINES=$(wc -l < "$REPO/$ZERO2")
# 改动件 transport.cj 三通道：起点形（git show 与 §6 起点盘互撞）、终点形（现盘）、净额（numstat）。
NOW_TR=$(hex12 "$REPO/$SRC1") || die "现盘 transport.cj sha12 取形失败"; TRLINES=$(wc -l < "$REPO/$SRC1")
TR0_SHA=$(git -C "$REPO" show "$BASE:$SRC1" | sha256sum | cut -c1-12)
TR0_LINES=$(git -C "$REPO" show "$BASE:$SRC1" | wc -l)
NUMTR=$(git -C "$REPO" diff --numstat "$BASE" -- "$SRC1")
NA=$(printf '%s\n' "$NUMTR" | awk 'NR==1{print $1+0}'); ND=$(printf '%s\n' "$NUMTR" | awk 'NR==1{print $2+0}')
NFILE1=$(printf '%s\n' "$NUMTR" | awk 'END{print NR}')
[ "$NFILE1" = 1 ] || die "transport.cj 的 numstat 实测 $NFILE1 行 ≠ 1（尺=awk NR）⇒ 该件在改动集里有多条或没条目（坑 648②）"
LINES_GOT=$(find "$REPO/src" -name '*.cj' -print0 | xargs -0 cat | wc -l)
[ -s "$MAIN199" ] || die "缺 $MAIN199 或零字节（尺=-s）⇒ 注册三槽没有现算侧（坑 536）"
SMOKE_GOT=$(grep -cF 'VERIFY_ONLY") == "199A"' "$MAIN199")
CALL_GOT=$(grep -cF '    tCursor199()' "$MAIN199")
MAIN_NOW_GOT=$(wc -l < "$MAIN199")
# 注册起点（批 195 收盘时的 main 行数）唯一痕出处是 step198.log 的「198A 账」行 ⇒ 另一条独立佐证
#   用 §6 起点盘：盘上 main.cj 那一行的 64 位 sha 必须 ≠ 现盘（证"本批确实改了注册"，且不依赖任何日志）。
S18LOG=${S18LOG:-$O/step198.log}
[ -s "$S18LOG" ] || die "缺批 195 痕 $S18LOG（尺=-s）⇒ main 起点行数没有独立出处（坑 536/638）"
M18L=$(grep -c '^  198A 账' "$S18LOG"); [ "$M18L" = 1 ] || die "批 195 痕的「198A 账」行实测 $M18L 条 ≠ 1（整行前缀锚定）⇒ 起点值多解（坑 648②）"
MAIN_PRE_LOG=$(sed -nE 's/^  198A 账.*｜main [0-9]+->([0-9]+) 行（起点由 step197.log 现取）$/\1/p' "$S18LOG")
[ "$(printf '%s\n' "$MAIN_PRE_LOG" | grep -c .)" = 1 ] \
  || die "从 step198.log 抽出的 main 起点行数非单值（实测 $(printf '%s\n' "$MAIN_PRE_LOG" | grep -c .) 条 值=[${MAIN_PRE_LOG}]）⇒ 捕获组没整行锚定或上游文案变了（坑 648②/653）"
MAN_MAIN_OLD=$(awk '$2 ~ /verify\/src\/main\.cj$/ {print $1}' "$MAN0" 2>/dev/null | head -1)
[ "${#MAN_MAIN_OLD}" = 64 ] || die "起点盘 $MAN0 里取不到 main.cj 的 64 位 sha（实测长度 ${#MAN_MAIN_OLD}）⇒ 注册"改过"的盘侧佐证断了（坑 536/646）"
MAN_MAIN_NOW=$(fsha "$MAIN199")
# （RECS 与 rec 的定义已前移到 die/say 之后——见上面那段，p9 的永红根因。）
[ "$xLOCK" = "$LOCK_GOT" ] && [ "$LOCK_GOT" = "$WANT_LOCK" ] && rec lock_total \
  || miss="$miss 三账 lock_total：step199 印 ${xLOCK:-空} / 本腿再算 $LOCK_GOT / 锚 $WANT_LOCK 三者未同值（尺=grep -rn --include='*.cj' -o '.lock()'）"
[ "$xTLOCK" = "$TLOCK_GOT" ] && [ "$TLOCK_GOT" = "$WANT_TLOCK" ] && rec tunnel_lock \
  || miss="$miss 三账 tunnel.lock：step199 印 ${xTLOCK:-空} / 本腿再算 $TLOCK_GOT / 锚 $WANT_TLOCK 三者未同值"
[ "$xLD" = "$LD_GOT" ] && [ "$LD_GOT" = "$WANT_LD" ] && rec lockdial \
  || miss="$miss lockdial：step199 印 ${xLD:-空} / facts.199 现取 $LD_GOT / 锚 $WANT_LD 三者未同值（站点账基线 0 ⇒ 新增即红，坑 435 附条）"
[ "$TLINES_GOT" = "$WANT_TLINES" ] && [ "$TSHA_GOT" = "$WANT_TLSHA" ] && rec tunnel_zero \
  || miss="$miss tunnel.cj 零动：现盘 $TLINES_GOT 行/$TSHA_GOT ≠ 锚 $WANT_TLINES 行/$WANT_TLSHA（尺=wc -l + sha256-12）⇒ 本批不该动隧道件（坑 651）"
[ "$NPUB_GOT" = "$WANT_NPUB" ] && rec publish_sites \
  || miss="$miss tunnel.cj 的发布点 $NPUB_GOT 处 ≠ 锚 $WANT_NPUB（尺=grep -c 行首 publishSnapshot(snap)）⇒ 六处写侧形变了"
[ "$xSPATH" = "$SRC1" ] && rec src_pair \
  || miss="$miss step199 印的 src 件 [${xSPATH:-?}] ≠ 本批锚 [$SRC1]（尺=判定行第三段槽）"
[ "$xNET" = "$(( NA - ND ))" ] && [ "$NA" = "$WANT_TR_ADD" ] && [ "$ND" = "$WANT_TR_DEL" ] && rec numstat_pair \
  || miss="$miss src 归因：step199 净额 ${xNET:-?} / 本腿 numstat +$NA/-$ND（净 $((NA - ND))）/ 锚 +$WANT_TR_ADD/-$WANT_TR_DEL 三侧未同值（尺=git diff --numstat $BASE）"
[ "$xADD" = "$NA" ] && [ "$xDEL" = "$ND" ] && rec numstat_two \
  || miss="$miss step199 印的加减 ${xADD:-?}/${xDEL:-?} ≠ 本腿现取 $NA/$ND（尺=同一 numstat）⇒ 有一条是抄的"
[ "$xLOLD" = "$LINES_BASE0" ] && [ "$xLNEW" = "$LINES_GOT" ] && [ "$LINES_GOT" = "$((LINES_BASE0 + xNET))" ] && rec lines_pair \
  || miss="$miss lines：step199 印 ${xLOLD:-?}->${xLNEW:-?} / 起点常量 $LINES_BASE0 / 本腿 find 再算 $LINES_GOT 未闭合（恒等式 起点+净=现盘）（坑 637/662）"
[ "$xMPRE" = "$MAIN199_PRE" ] && [ "$MAIN_PRE_LOG" = "$MAIN199_PRE" ] && rec main_pre_pair \
  || miss="$miss 注册起点 main 行数：step199 印 ${xMPRE:-空} / 批 195 痕现取 $MAIN_PRE_LOG / 本腿锚 $MAIN199_PRE 三者未同值（尺=常量 vs step198.log 的 198A 账行）⇒ 锚抄错批（坑 651/668）"
[ "$xMNOW" = "$MAIN_NOW_GOT" ] && [ "$MAIN_NOW_GOT" = "$MAIN199_POST" ] \
  && [ "$((MAIN_NOW_GOT - MAIN_PRE_LOG))" = "$((MAIN199_POST - MAIN199_PRE))" ] && rec main_post_pair \
  || miss="$miss 注册现盘：step199 印 ${xMNOW:-空} / 本腿现算 $MAIN_NOW_GOT / 锚 $MAIN199_POST 未同值，或净增 $((MAIN_NOW_GOT - MAIN_PRE_LOG)) ≠ 声明净增 $((MAIN199_POST - MAIN199_PRE))（尺=批 195 痕起点 + wc -l 现盘）"
[ "$MAIN199" != "$MAN_MAIN_NOW" ] && [ "$MAN_MAIN_OLD" != "$MAN_MAIN_NOW" ] && rec main_drift_proof \
  || miss="$miss 起点盘对 main.cj 没起作用：盘上 ${MAN_MAIN_OLD:0:12} 与现盘 $MAN_MAIN_NOW 同值 ⇒ 本批主张改了注册却没动文件（坑 668）"
[ "$xSMOKE" = "$SMOKE_GOT" ] && [ "$SMOKE_GOT" = 1 ] && rec reg_smoke \
  || miss="$miss 冒烟块：step199 印 ${xSMOKE:-空} / 本腿现算 $SMOKE_GOT / 主张 1 未同值（尺=grep -cF 字面锚）"
[ "$xCALL" = "$CALL_GOT" ] && [ "$CALL_GOT" = 2 ] && rec reg_call \
  || miss="$miss 调用点：step199 印 ${xCALL:-空} / 本腿现算 $CALL_GOT / 主张 2（冒烟 + 全量各 1）未同值（尺=grep -cF 行首缩进锚）"
[ "$x199s" = "$SHA199_GOT" ] && [ "$SHA199_GOT" = "$SHA199" ] && rec face199_sha \
  || miss="$miss 199A sha：step199 印 ${x199s:-空} / 本腿再算 $SHA199_GOT / 锚 $SHA199 三者未同值 ⇒ 面在入树腿之后被改形（坑 631）"
[ "$xN199" = "$N_STATIC" ] && [ "$N_STATIC" = "$WANT199" ] && rec face199_count \
  || miss="$miss 199A 执行态：step199 印 ${xN199:-空} / 本腿现取 $N_STATIC / 锚 $WANT199 三者未同值（尺=与面构造同源 grep -c 'check(\"c199/'）"
[ "$xGRP" = "$GRP_GOT" ] && [ "$GRP_GOT" = "$WANT_GROUPS" ] && rec face199_groups \
  || miss="$miss 分组尺：step199 印 ${xGRP:-空} / 本腿横幅定界 $GRP_GOT / 锚 $WANT_GROUPS 三者未同值"
[ "$xFL" = "$FLINES" ] && [ "$FLINES" = "$WANT_FACE199_LINES" ] && rec face199_lines \
  || miss="$miss 199A 行数：step199 印 ${xFL:-空} / 本腿 wc -l $FLINES / 锚 $WANT_FACE199_LINES 三者未同值"
[ "$xjVSHA" = "$VS_GOT" ] && rec vshape_count \
  || miss="$miss 源形尺条数：step199 印 ${xjVSHA:-空} ≠ 本腿两通道现取 $VS_GOT（静态 $NS_STATIC ＋ 动态 $NS_DYN；痕 $VSTRACE）"
[ "$xjBLIND" = "$BLIND_GOT" ] && rec blind_vector \
  || miss="$miss 面盲区四元串：step199 印 ${xjBLIND:-空} ≠ 本腿面件现取 $BLIND_GOT（尺=grep -c 四个标识符）⇒ 前提被改而没人说"
if [ "${x185}" = "${FACE_GOT[0]}" ] && [ "${x189}" = "${FACE_GOT[1]}" ] && [ "${x190}" = "${FACE_GOT[2]}" ] \
   && [ "${x195}" = "${FACE_GOT[3]}" ] && [ "${x196}" = "${FACE_GOT[4]}" ] && [ "${x197}" = "${FACE_GOT[5]}" ] \
   && [ "${x198}" = "${FACE_GOT[6]}" ] && [ "${#FACE_GOT[@]}" = 7 ]; then rec seven_faces
   else miss="$miss step199 印的七面 sha [${x185}/${x189}/${x190}/${x195}/${x196}/${x197}/${x198}] ≠ 本腿再算 [${FACE_GOT[*]}]"; fi
[ "$NOW_KEY" = "$WANT_KEY_SHA" ] && [ "$KLINES" = "$WANT_KEY_LINES" ] && rec key_zero \
  || miss="$miss 零动件 key.cj：现盘 $KLINES 行/$NOW_KEY ≠ 锚 $WANT_KEY_LINES 行/$WANT_KEY_SHA ⇒ 本批不该动它（坑 651）"
[ "$NOW_SSH" = "$WANT_SSH_SHA" ] && [ "$SLINES" = "$WANT_SSH_LINES" ] && rec ssh_zero \
  || miss="$miss 零动件 ssh.cj：现盘 $SLINES 行/$NOW_SSH ≠ 锚 $WANT_SSH_LINES 行/$WANT_SSH_SHA ⇒ 本批不该动它（坑 651）"
[ "$TR0_SHA" = "$WANT_TR0_SHA" ] && [ "$TR0_LINES" = "$WANT_TR0_LINES" ] && rec tr0_pair \
  || miss="$miss transport.cj 起点形：git show $BASE 取到 $TR0_LINES 行/$TR0_SHA ≠ 锚 $WANT_TR0_LINES 行/$WANT_TR0_SHA（尺=git show + sha256-12）⇒ 起点锚抄错批（坑 651）"
[ "$NOW_TR" = "$WANT_TR_SHA" ] && [ "$TRLINES" = "$WANT_TR_LINES" ] \
  && [ "$((TRLINES - TR0_LINES))" = "$((NA - ND))" ] && rec tr1_pair \
  || miss="$miss transport.cj 终点形：现盘 $TRLINES 行/$NOW_TR ≠ 锚 $WANT_TR_LINES 行/$WANT_TR_SHA，或行数净增 $((TRLINES - TR0_LINES)) ≠ numstat 净 $((NA - ND))（尺=三把独立尺）"
[ "$xHEAD" = "$(git -C "$REPO" rev-parse --short=7 "$BASE")" ] && [ "$xNSRC" = 1 ] && rec commit_bound \
  || miss="$miss 提交界/src 件数：step199 印 ${xHEAD:-空}／${xNSRC:-空} ≠ $BASE 的 short7／本批主张 1 件（尺=git rev-parse）⇒ 两条腿量的不是同一段历史"
[ "$xSITEN0" = "$xSITEN1" ] && rec site_pair \
  || miss="$miss 站点条数两槽不等：${xSITEN0:-?} vs ${xSITEN1:-?}（参考锚 $WANT_SITE_N 只回显；#218 主张位移不改条数）⇒ 判定行内部自相矛盾（坑 662）"
[ "$xKEYN" = "$(printf '%s\n' "${xKEYCSV:-}" | tr ',' '\n' | grep -c .)" ] && rec key_count \
  || miss="$miss step199 印漂键条数 ${xKEYN:-空} ≠ 它自己印的键名串实计 $(printf '%s\n' "${xKEYCSV:-}" | tr ',' '\n' | grep -c .)（[$xKEYCSV]）⇒ 判定行内部自相矛盾（坑 648①）"
[ "$xBASEF" != "$xFULL" ] && [ "$((xBASEF + xPLUS))" = "$xFULL" ] && rec full_identity \
  || miss="$miss step199 全量恒等式断：${xBASEF:-?} + ${xPLUS:-?} ≠ ${xFULL:-?}（坑 662）"
[ "$xPLUS" = "$N_STATIC" ] && rec full_plus_face \
  || miss="$miss step199 净增 ${xPLUS:-?} ≠ 199A 执行态 $N_STATIC ⇒ 全量涨了但不是这张面涨的（坑 648①）"
[ "$xAC" = "$ARTSHA_PRE" ] && [ "$xAL" = "$ARTCLI_PRE" ] && [ "$xAW" = "$ARTWRAP_PRE" ] && rec art_anchor3 \
  || miss="$miss step199 印的工件起点 ${xAC:-?}/${xAL:-?}/${xAW:-?} ≠ 批 195 痕常量 $ARTSHA_PRE/$ARTCLI_PRE/$ARTWRAP_PRE ⇒ 入树腿与本腿量的不是同一份出货态（坑 651）"
[ "$xOANCH" = "$ORDER_N" ] && [ "$((xOP2 + xOF2))" = "$xON2" ] && [ "$xOF2" = 0 ] && rec order_account \
  || miss="$miss step199 印的 order191 段 [锚 ${xOANCH:-?}／实测 ${xON2:-?}/${xOP2:-?}/${xOF2:-?}] 不合：锚须撞 $ORDER_N、通过+失败=臂数、失败须 0（坑 690/662）"
[ "$xjNA" = "$TEETH_N" ] && [ "$xjFACE" = "$RSTR_F" ] && [ "$xjSHAPE" = "$RSTR_S" ] && rec teeth_reds \
  || miss="$miss step199 印 teeth 臂数 ${xjNA:-?}（须 $TEETH_N）面臂红串 [${xjFACE:-?}] 尺臂红串 [${xjSHAPE:-?}] ≠ 本腿从同名 .red 现取的 [$RSTR_F]/[$RSTR_S]（尺=grep -c .）"
[ "$xjWANT" = "$WANT199" ] && rec teeth_identity \
  || miss="$miss step199 印恒等式 面 pass+fail==${xjWANT:-?} ≠ 本腿基数尺 $WANT199（判定尺与面构造脱钩，坑 700）"
[ "$xjU" = "$xjNZ" ] && rec teeth_distinct_inner \
  || miss="$miss step199 印红集合互异 ${xjU:-?}/${xjNZ:-?} 两槽不等 ⇒ teeth 侧「非空集两两互异」这条主张自己没闭合（坑 662）"
[ "$xjTR" = "$NOW_TR" ] && [ "$xjF2" = "$NOW_FACE" ] && rec restore_pair \
  || miss="$miss step199 印的还原态 sha transport=${xjTR:-?} face=${xjF2:-?} ≠ 本腿现盘 $NOW_TR/$NOW_FACE ⇒ 反证腿带着注入痕进了后续腿（坑 561）"
[ "$xVST" = "SAME" ] || [ "$xVST" = "新建固化" ] && rec face_ruler_state \
  || miss="$miss step199 印的面树起点盘状态 [${xVST:-空}] 不是 SAME/新建固化 ⇒ 文案与尺脱钩（坑 646）"
# 计数快照必须带**节序前缀**：这里只钉 §0 段内的把数。终局判定行那格要的是全链把数，
#   由 §9 现取（坑 662②：跨节复用同一个变量名 ⇒ 后面的 rec 把数组撑大，而槽位吃的是旧快照，
#   p10 就死在这——§0 快照 38、全链实计 41）。
NRECAL0=${#RECS[@]}
say "  step199 现盘账：判定行 1 条 / $NSEGJ 段（它自校 $SA/$SB）｜§0 段内再算撞平 ${NRECAL0} 把（${RECS[*]}）"
say "  本腿现算三账与件账：lock_total=$LOCK_GOT tunnel.lock=$TLOCK_GOT lockdial=$LD_GOT｜tunnel $TLINES_GOT 行 $TSHA_GOT 发布点 $NPUB_GOT｜transport 起点 $TR0_LINES 行 $TR0_SHA → 现盘 $TRLINES 行 $NOW_TR（numstat +$NA/-$ND）｜零动件 key=$NOW_KEY/$KLINES ssh=$NOW_SSH/$SLINES｜199A $SHA199_GOT $N_STATIC 条 $GRP_GOT $FLINES 行｜源形尺 $VS_GOT 条（静态 $NS_STATIC＋动态 $NS_DYN；痕 $VSTRACE）｜盲区 $BLIND_GOT｜main $MAIN_PRE_LOG->$MAIN_NOW_GOT 冒烟 $SMOKE_GOT 调用 $CALL_GOT｜全量现算见 §5"

say "== 1) 改动集双尺（仓内 git ∪ 面树时间尺）+ 交付件点名 + 逐条在盘 + dirty 键印证 =="
git -C "$REPO" cat-file -e "$BASE^{commit}" 2>/dev/null || die "起点 $BASE 不存在（坑 646）"
CHG_R=$( { git -C "$REPO" diff --name-only "$BASE"..HEAD; git -C "$REPO" diff --name-only HEAD
           git -C "$REPO" status --porcelain | sed -E 's/^.{3}//; s/.* -> //'; } | sed '/^$/d' | LC_ALL=C sort -u )
NR=$(printf '%s\n' "$CHG_R" | grep -c .); [ "$NR" -gt 0 ] || die "仓内改动集实测 0 件（尺=git diff/status 并集）⇒ 本批没落盘（假白名单，坑 638）"
NUNTRACK=$(git -C "$REPO" status --porcelain | grep -c '^??')
DIRTYKEY=$(python3 -c "import json;print(json.load(open('$O/baseline.json'))['dirty'])" 2>/dev/null)
[ -n "${DIRTYKEY:-}" ] || miss="$miss 基线里没有 dirty 键（坑 661 要求它作为环境快照键存在并回显）"
[ "$DIRTYKEY" != 0 ] || miss="$miss 基线 dirty=$DIRTYKEY 而仓内未跟踪实测 $NUNTRACK 件 ⇒ 环境快照键与真盘不一致，回显会撒谎（坑 661 的印证腿）"
FT0=$(git -C "$REPO" log -1 --format=%ct "$BASE")
CHG_V=$(find "$VFACEROOT/src" -name '*.cj' -newermt "@$FT0" | LC_ALL=C sort)
NV=$(printf '%s\n' "$CHG_V" | grep -c .); [ "$NV" -gt 0 ] || miss="$miss 面树时间尺漂动 0 件（尺=find -newermt @$FT0）⇒ 本批新增了面件，0 说明尺坏了（假白名单，坑 638）"
# 面树侧归因清单：本批只新增 199A 一张面 + 动 main.cj 的注册位（两件，与 step199 §2 的 VF_DEL 同名单）。
VF_DEL=( "src/main.cj" "src/t_cursor199.cj" )
HITV=0; VNM=""
for rel in "${VF_DEL[@]}"; do
  if grep -qxF "$VFACEROOT/$rel" <<<"$CHG_V"; then HITV=$((HITV+1)); else VNM="$VNM $rel"; fi
done
[ "$HITV" = "${#VF_DEL[@]}" ] || miss="$miss 面树归因清单有件未被时间尺抓到：$VNM（命中 $HITV/${#VF_DEL[@]}）⇒ 尺与名单不同源（坑 638）"
[ "$NV" = "${#VF_DEL[@]}" ] || miss="$miss 面树时间尺实测 $NV 件 ≠ 归因清单 ${#VF_DEL[@]} 件 ⇒ 有仓外件被顺手改了没登记（坑 637）"
# 交付件点名表（10 件）：src 一件 + 八件链腿 + 工单。**不含** order191.sh / copycheck.py（本批未改）——
#   它们在 §4 的对拍清单里（13 件 PAIRS 是"跑测时被人当成已交付"的尺件，与"本批改了哪些"是两个集合）。
#   records 侧记录件不写死名字：由本腿现取（默认要求 ≥1 件，首轮早于记录件落盘时可 CLOSE199_RECMUST=0）。
DELIV=( "$SRC1"
        tools/refactor-gate/gate/step199.sh tools/refactor-gate/gate/rebase199.sh
        tools/refactor-gate/gate/close199.sh tools/refactor-gate/gate/art199.sh
        tools/refactor-gate/gate/teeth199a.sh
        tools/refactor-gate/gate/vshape199.py
        tools/refactor-gate/gate/sweep199.sh tools/refactor-gate/gate/sweep199b.sh
        tools/refactor-gate/stage/SSH-199.md )
NDELIV=0; DMISS=""
for f in "${DELIV[@]}"; do
  NDELIV=$((NDELIV+1)); grep -qxF "$f" <<<"$CHG_R" || DMISS="$DMISS $f"
done
[ "$NDELIV" = "${#DELIV[@]}" ] || die "点名循环走了 $NDELIV 轮 ≠ 清单 ${#DELIV[@]} 件（坑 648②）"
[ -z "$DMISS" ] || miss="$miss 交付件在改动集里缺点名：$DMISS（尺=grep -qxF 整行于 git 并集，点名 $NDELIV/${#DELIV[@]} 件）"
NREC=$(printf '%s\n' "$CHG_R" | grep -E '^tools/refactor-gate/records/.*\.md$' | grep -c .)
RECNAME=$(printf '%s\n' "$CHG_R" | grep -E '^tools/refactor-gate/records/.*\.md$' | tr '\n' ' ')
if [ "$RECMUST" = 1 ]; then
  [ "$NREC" -ge 1 ] || miss="$miss 改动集里没有 records 侧记录件（现取 $NREC 件）⇒ 本批收盘记录没落盘，跨批口径没有出处（坑 651；确要跳过请同行前缀 CLOSE199_RECMUST=0）"
else
  say "  记录件闸本轮放宽（CLOSE199_RECMUST=0）：现取 $NREC 件 [$RECNAME]，仅回显不判"
fi
# 仓内侧的 src 归属唯一性：本批主张 src 恰一件 ⇒ 改动集里 src/ 开头的件必须恰是 $SRC1。
NSRCGOT=$(printf '%s\n' "$CHG_R" | grep -c '^src/')
SRCGOT=$(printf '%s\n' "$CHG_R" | grep '^src/' | LC_ALL=C sort | paste -sd, -)
[ "$NSRCGOT" = 1 ] && [ "$SRCGOT" = "$SRC1" ] && rec src_only \
  || miss="$miss 改动集里的 src 侧实测 $NSRCGOT 件 [$SRCGOT] ≠ 本批主张 1 件 [$SRC1]（尺=前缀过滤现取）⇒ 顺手改了第二件没登记（坑 637）"
NTOT=$((NR + NV))
NUNIONCHG=$( { printf '%s\n' "$CHG_R"; printf '%s\n' "$CHG_V" | sed "s#^$VFACEROOT/##"; } | LC_ALL=C sort -u | grep -c . )
[ "$NUNIONCHG" = "$NTOT" ] || miss="$miss 并集件数 $NTOT ≠ 去重实测 $NUNIONCHG（尺=仓内 ∪ 面树剥前缀后 sort -u）⇒ 两侧有同名件，判定行的加法会撒谎"
# step→close 之间还会合法落盘的「自产件」：rebase199 写回的基线、本腿 §6 新建的起点盘。
#   p9 这里把 step 印的 14 直接跟本腿的 NTOT（= 仓内 16 ＋ 面树 2 = 18）比，两侧量的根本不是同一件事：
#   ① xNCHG 是**仓内**件数（step 的尺是 git 并集，不含面树），拿去比 NTOT 天生差着 NV；
#   ② step 跑完之后 rebase199 才写基线、本腿才建起点盘 ⇒ 改动集只会变大，写死等值就是当批永红（坑 649）。
#   处置不是放宽成「允许差 2」，而是把差集**点名 + 带出处**，再对 LATE 集合做越界闸（坑 668）。
POSTSET=( "tools/refactor-gate/records/baseline.json" "tools/refactor-gate/records/tree199.manifest" )
NSELF=0; SELFHIT=""
for _f in "${POSTSET[@]}"; do
  grep -qxF "$_f" <<<"$CHG_R" || continue
  NSELF=$((NSELF + 1)); SELFHIT="$SELFHIT ${_f##*/}"
done
# 出处闸①：基线那件的现盘 sha12 必须撞 rebase199 判定痕里「入库 ok」行的 sha12（两侧都现取，坑 636）。
RBSHA=$(sed -nE 's|^.*records/baseline\.json sha12=([0-9a-f]{12}).*$|\1|p' "$O/rebase199.log" | head -1)
chkhex RBSHA "$RBSHA"
NOWBSHA=$(hex12 "$REPO/tools/refactor-gate/records/baseline.json") || die "基线现盘 sha12 取形失败（坑 536）"
[ "$RBSHA" = "$NOWBSHA" ] || miss="$miss 自产件出处闸红：rebase199 痕里的入库 sha12 $RBSHA ≠ 现盘 $NOWBSHA ⇒ 基线在重定腿之后又被改（坑 636/662）"
# 出处闸②：LATE = 改动集里比 step199 判定痕还新的件。除 POSTSET 与本腿修尺件之外任何一件落进来，
#   都说明「step 之后还动了盘却没登记」；src/ 侧单独硬 FATAL（动了 src 就意味着 step 的归因全废）。
LATE=""; SRC_LATE=""
for _f in $CHG_R; do
  [ -e "$REPO/$_f" ] || continue
  [ -n "$(find "$REPO/$_f" -newer "$O/step199.log" 2>/dev/null)" ] || continue
  LATE="$LATE $_f"
  case "$_f" in src/*) SRC_LATE="$SRC_LATE $_f";; esac
  case " ${POSTSET[*]} tools/refactor-gate/gate/close199.sh " in
    *" $_f "*) : ;;
    *) miss="$miss step199 之后落盘的未登记件 $_f（尺=find -newer step199.log）⇒ 自产件名单没覆盖它，两条腿确实不同刻（坑 668/649）";;
  esac
done
NLATE=$(printf '%s\n' $LATE | grep -c . || true)
[ -z "$SRC_LATE" ] || die "src 侧在 step199 之后又被改：$SRC_LATE（尺=find -newer）⇒ 本批 src 归因作废，必须重跑 step199（坑 637）"
# 属主独立复算（不抄 step 的 owncount）：改动集里 root 属主件枚数必须为 0（坑 484/693）。
NROOTF=$(for _f in $CHG_R; do [ -e "$REPO/$_f" ] && find "$REPO/$_f" -maxdepth 0 -user root 2>/dev/null; done | grep -c . || true)
[ "$NROOTF" = 0 ] || miss="$miss 本腿属主复算：改动集里 root 属主件 $NROOTF 件（尺=find -maxdepth 0 -user root）⇒ 后续 run_gate.sh 的 owncheck 会拒跑（坑 484）"
# 面树那一格的两把尺语义：xVF=面树 **.cj 总数**（与 step199 §2 的 VFILES 同口径），xVDRIFT=时间尺漂动数。
#   p9 把 xVF 拿去比 NV（漂动件数）＝拿 139 比 2，属槽位语义错位（与坑 711 同族）。
NVALL=$(find "$VFACEROOT/src" -name '*.cj' | grep -c .)
[ "$NVALL" -gt 0 ] || die "面树 .cj 总数现取 $NVALL = 0（尺=find -name）⇒ 总数尺空转（坑 638）"
[ "$xNCHG" = "$((NR - NSELF))" ] && [ "$xVF" = "$NVALL" ] && [ "$xVDRIFT" = "$NV" ] && rec chg_pair \
  || miss="$miss step199 印的 改动集/面树总数/面树漂动 [${xNCHG:-?}/${xVF:-?}/${xVDRIFT:-?}] ≠ 本腿现算 [仓内 $NR − 自产 $NSELF／面树 $NVALL／漂动 $NV]（尺=git 并集 × find -name × find -newermt）⇒ 两条腿量的不是同一刻的盘（坑 668）"
[ "$xOWN" = "$((NR - NSELF))" ] && [ "$xOWNBAD" = 0 ] && [ "$NROOTF" = 0 ] && rec owner_gate \
  || miss="$miss 属主闸：step199 印 在盘 ${xOWN:-?} 件／非 zen:zen ${xOWNBAD:-?} 件，本腿仓内改动集现取 $NR 件（自产 $NSELF 件）且 root 属主复算 $NROOTF 件（尺=git 并集 × find -user root）⇒ 枚数不同源或仓里有 root 属主文件（坑 484/529）"
say "  双尺现取：仓内 $NR 件（尺=git 并集；未跟踪 $NUNTRACK，基线 dirty=$DIRTYKEY 非零印证通过）／面树 .cj 总数 $NVALL 件、时间尺漂动 $NV 件（尺=find -name × find -newermt，清单 ${#VF_DEL[@]} 件逐条命中 $HITV）｜并集 $NTOT 件＝$NR+$NV 去重复算通过｜step 之后落盘 $NLATE 件 [$SELFHIT]（尺=find -newer step199.log，自产名单 ${#POSTSET[@]} 件）｜root 属主复算 $NROOTF 件（尺=find -user root）｜交付件点名 $NDELIV/${#DELIV[@]} 齐｜记录件现取 $NREC 件 [$RECNAME]｜src 侧 $NSRCGOT 件 [$SRCGOT]"

say "== 2) 面↔痕交叉（十一臂：面臂红名落在 199A 面件、尺臂红名落在源形尺，两个命名空间不许互串）=="
# 三个独立主张，缺一不可：
#   ① 命名空间纯净：面臂红名必须带 c199/ 前缀、尺臂红名必须带 vshape199. 前缀（混了就说明
#      注入把两套判据搅在一起，"哪一层咬住的"这个归因失效）；
#   ② 红名必须有落点：面臂红名要能在 $FACE199 里以 check("<名>" 字面量命中；尺臂红名两通道
#      （rule("vshape199.<短名>" 字面量 或 claim 表里的 "<短名>" 字面量——后者由 f-string 拼前缀，
#      照抄 rule 字面量会把 u8-guarded 这类判据读成"不在尺里"，假红，坑 653）；
#   ③ 分箱恒等：命中数 ＋ 越界数 ＝ 红线条数（§2 的 NTOT_F/NTOT_S 由 .red 现取，两条尺不同行）。
NPFIX=0; NPSPFIX=0; NFA_TOT=0; NFA_HIT=0; NSA_TOT=0; NSA_HIT=0; NSA_R=0; NSA_C=0
NFA_BAD=""; NSA_BAD=""
for _a in $FACE_ARMS; do
  while read -r nm; do
    [ -n "$nm" ] || continue
    NFA_TOT=$((NFA_TOT + 1))
    case "$nm" in c199/*) : ;; *) NPFIX=$((NPFIX + 1)); NFA_BAD="$NFA_BAD $_a:$nm(前缀不合)"; continue ;; esac
    if grep -qF "check(\"$nm\"" "$FACE199"; then NFA_HIT=$((NFA_HIT + 1))
    else NPFIX=$((NPFIX + 1)); NFA_BAD="$NFA_BAD $_a:$nm(不在面件)"; fi
  done < "$O/teeth199a.$_a.red"
done
for _a in $SHAPE_ARMS; do
  while read -r nm; do
    [ -n "$nm" ] || continue
    NSA_TOT=$((NSA_TOT + 1))
    case "$nm" in vshape199.*) : ;; *) NPSPFIX=$((NPSPFIX + 1)); NSA_BAD="$NSA_BAD $_a:$nm(前缀不合)"; continue ;; esac
    short=${nm#vshape199.}
    if grep -qF "rule(\"$nm\"" "$VS199"; then NSA_HIT=$((NSA_HIT + 1)); NSA_R=$((NSA_R + 1))
    elif grep -qF "\"$short\"" "$VS199"; then NSA_HIT=$((NSA_HIT + 1)); NSA_C=$((NSA_C + 1))
    else NPSPFIX=$((NPSPFIX + 1)); NSA_BAD="$NSA_BAD $_a:$nm(不在尺里)"; fi
  done < "$O/teeth199a.$_a.red"
done
for quad in "NFA_HIT:NPFIX:NFA_TOT:面臂" "NSA_HIT:NPSPFIX:NSA_TOT:尺臂"; do
  # 上一版把**变量名**读进 _h/_b/_t 后直接比较：左边的算术上下文被 bash 二次求值（名字 → 值），
  # 右边的判定侧却仍是名字串 ⇒ 判据恒红（假红方向，坑 653 的反面：尺自身没对盘）。
  # 改显式间接展开，且三个名字解析出的值必须先过数字闸——名字写错时空值参与算术就是随机红绿，
  # 必须当场 FATAL（坑 648②/536）。
  IFS=':' read -r _hn _bn _tn _lbl <<<"$quad"
  for _v in "$_hn" "$_bn" "$_tn"; do
    case "${!_v:-x}" in
      ''|*[!0-9]*) die "$_lbl 分箱尺取不到变量 $_v（值=[${!_v:-未设置}]）⇒ 尺上的名字拼错或未初始化，不许拿空串算平账（坑 648②/536）";;
    esac
  done
  _h=${!_hn}; _b=${!_bn}; _t=${!_tn}
  [ "$((_h + _b))" = "$_t" ] || die "$_lbl 分箱不闭合：有落点 $_h ＋ 越界/无落点 $_b ≠ 红线条数 $_t（尺=逐行累加两次）⇒ 循环漏行（坑 648②）"
done
[ "$NFA_TOT" = "$NTOT_F" ] || die "面臂红线条数两把尺不等：逐行累加 $NFA_TOT ≠ §臂表的逐臂相加 $NTOT_F（尺=同名 .red 的两次现取）⇒ 有一臂没进循环（坑 648①）"
[ "$NSA_TOT" = "$NTOT_S" ] || die "尺臂红线条数两把尺不等：逐行累加 $NSA_TOT ≠ 逐臂相加 $NTOT_S（尺同上）"
[ "$NSA_HIT" = "$((NSA_R + NSA_C))" ] || die "尺臂落点分箱不等：rule 字面 $NSA_R ＋ claim 字面 $NSA_C ≠ 有落点 $NSA_HIT（尺=两把 grep 各自计数）⇒ 通道重叠或漏计（坑 648②）"
[ "$NPFIX" = 0 ] || miss="$miss 面臂侧命名空间越界／无落点 $NPFIX 条（$NFA_BAD）⇒ 红名不在 199A 面件里，归因作废（坑 640/638）"
[ "$NPSPFIX" = 0 ] || miss="$miss 尺臂侧命名空间越界／无落点 $NPSPFIX 条（$NSA_BAD）⇒ 红名不在 vshape199 里（同上）"
# 诱饵臂必须零红，且零红臂集合必须**恰等于**诱饵集合（多一条零红＝某条真臂没牙，静默过关）。
DECLZERO=""
for _d in $DECOY_ARMS; do DECLZERO="$DECLZERO $_d"; done
ZDIFF=""
for _z in $ZARM; do case " $DECLZERO " in *" $_z "*) : ;; *) ZDIFF="$ZDIFF $_z";; esac; done
for _d in $DECOY_ARMS; do case " $ZARM " in *" $_d "*) : ;; *) ZDIFF="$ZDIFF $_d(诱饵竟有红)";; esac; done
[ -z "$ZDIFF" ] || miss="$miss 零红臂集合与诱饵名单不符，差异：$ZARM vs $DECLZERO（尺=逐臂名双向包含判定）⇒ 某条真臂根本没咬住，或诱饵被改成了真臂（坑 638/714）"
say "  命名空间与落点：面臂 $NFA_TOT 条（有落点 $NFA_HIT／越界 $NPFIX）｜尺臂 $NSA_TOT 条（rule 字面 $NSA_R ＋ claim 字面 $NSA_C／越界 $NPSPFIX）｜零红臂 $NZERO 条 [$ZSTR]（诱饵名单 $(printf '%s\n' $DECOY_ARMS | grep -c .) 条）"

say "== 2b) 扫测出处闸（坑 685/720/657/658：名单只吃实测痕，且红因不得落在另一判据的分母上）=="
# teeth199a 的 MUST_*/NEVER_* 是**声明**，$O/sweep199*.red 是**实测**。双向对撞三件事：
#   ① 条数相等（漏抄/多写）、② 痕里每条都进名单（否则下一批那格塌了也不红）、
#   ③ 名单里每条都在痕里红（否则名单掺了推演值）；另加 NEVER 侧：不许出现在痕里、且必须是**真存在**的判据名
#   （"不许塌的位"若在尺/面里根本没落点，那条主张就是空转，坑 638）。
#   S3 的出处只能是重扫件 sweep199b（坑 720：sweep199 那轮注入没搬成，留下的零红痕不是证据）。
SRC_ARMS=""
for _a in $ARMS_ALL; do
  case "$_a" in E_decoy|S6_shape_decoy) continue ;; esac
  SRC_ARMS="$SRC_ARMS $_a"
done
NCOVN=$(printf '%s\n' $SRC_ARMS | grep -c .)
[ "$NCOVN" = "$((NAA - DECOY_N))" ] || die "出处闸臂数现取 $NCOVN ≠ 全集 $NAA − 诱饵 $DECOY_N（尺=三串各自计数）⇒ 诱饵臂名变了，闸会漏掉真臂（坑 638）"
NCOV=0; NMISS=0; COVBAD=""
for _a in $SRC_ARMS; do
  case "$_a" in S*) _pre="vshape199." ;; *) _pre="" ;; esac
  _src="$O/sweep199.$_a.red"
  [ "$_a" = S3_verify_before_guard ] && _src="$O/sweep199b.S3_verify_before_guard.red"
  _mk=$(sed -nE "s/^MUST_${_a}='([^']*)'\$/\1/p" "$GG/teeth199a.sh" | tail -1)
  _nm=$(grep -cE "^MUST_${_a}='" "$GG/teeth199a.sh")
  _nv=$(sed -nE "s/^NEVER_${_a}='([^']*)'\$/\1/p" "$GG/teeth199a.sh" | tail -1)
  _nn=$(grep -cE "^NEVER_${_a}='" "$GG/teeth199a.sh")
  [ "$_nm" = 1 ] && [ "$_nn" = 1 ] \
    || die "臂 $_a 的名单行命中 MUST=$_nm／NEVER=$_nn，任一侧 ≠ 1（尺=行首锚 grep -cE）⇒ 键形变了或有重复定义，名单多解（坑 648②/653）"
  if [ ! -e "$_src" ]; then NMISS=$((NMISS + 1)); COVBAD="$COVBAD $_a(缺痕:${_src##*/})"; continue; fi
  _ns=$(grep -c . "$_src"); _nd=$(printf '%s\n' $_mk | grep -c .)
  [ "$_ns" = "$_nd" ] || { COVBAD="$COVBAD $_a(条数 痕$_ns≠名单$_nd)"; }
  while read -r m; do
    [ -n "$m" ] || continue
    key=${m#"$_pre"}
    printf '%s\n' $_mk | grep -qxF "$key" || COVBAD="$COVBAD $_a(痕里$key没进名单)"
  done < "$_src"
  for k in $_mk; do
    grep -qxF "$_pre$k" "$_src" || COVBAD="$COVBAD $_a(名单$k在痕里没红)"
  done
  for k in $_nv; do
    grep -qxF "$_pre$k" "$_src" && COVBAD="$COVBAD $_a(不许塌的$k塌了)"
    if [ "$_pre" = vshape199. ]; then
      _u=$(grep -cF "rule(\"vshape199.$k\"" "$VS199"); _u=$((_u + $(grep -cF "\"$k\"" "$VS199")))
    else
      _kb=${k#c199/}
      _u=$(grep -cF "check(\"c199/$_kb\"" "$FACE199")
    fi
    [ "$_u" -ge 1 ] || COVBAD="$COVBAD $_a(NEVER 名 $k 在尺/面里无落点)"
    case " $_mk " in *" $k "*) COVBAD="$COVBAD $_a(同臂 MUST 与 NEVER 重名 $k)";; esac
  done
  NCOV=$((NCOV + 1))
done
[ "$NCOV" = "$((NCOVN - NMISS))" ] || die "扫测覆盖计数 $NCOV ≠ 声明 $NCOVN − 缺痕 $NMISS（尺=两个循环各自累加）⇒ 分箱漏臂（坑 648②）"
[ "$NMISS" = 0 ] || miss="$miss 有 $NMISS 条臂的扫测痕不在盘（$COVBAD）⇒ 名单没出处，本腿不许替 teeth 记绿（坑 536/685）"
[ -z "$COVBAD" ] || miss="$miss 扫测出处双向对撞不合：$COVBAD（尺=名单 vs 同名 .red 的双向逐条 grep + 条数等值）⇒ 名单掺推演值或漏抄（坑 685）"
# S3 的"重扫才有出处"这条闸（坑 720）：旧零红痕必须已归档、重扫腿必须善终、且本腿吃的确实是 sweep199b。
grep -q '^SWEEP199B: DONE' "$O/sweep199b.log" 2>/dev/null \
  || die "sweep199b.log 缺 ^SWEEP199B: DONE ⇒ S3 尺臂的名单没有合法出处（坑 720）"
[ "$(grep -c . "$O/sweep199.S3_verify_before_guard.red")" = 0 ] \
  || die "sweep199 的 S3 痕现在红 $(grep -c . "$O/sweep199.S3_verify_before_guard.red") 条 ≠ 0 ⇒ 与坑 720 记的「注入没搬成 ⇒ 零红」矛盾，S3 出处侧要重问（不许静默换源）"
ls "$O"/sweep199.S3_verify_before_guard.red.b196nop >/dev/null 2>&1 \
  || miss="$miss S3 旧零红痕没归档（找不到 *.red.b196nop）⇒ 零红痕留在同名位上，下一批会把它当证据（坑 720/528）"
# 坑 658 的形态闸：源形尺必须是**纯静态**读数。若它哪天开始吃真机计时（perf_counter 一类），
#   数值期望就不再"由被测件输入算出"，逐批不可复现（批 190 的 A_same 三连 -20/-14/-31 就是这么删掉的）。
NTIME=$(grep -cE 'perf_counter|monotonic|time\.time|/proc/uptime' "$VS199")
chknum NTIME "$NTIME"
[ "$NTIME" = 0 ] || miss="$miss 源形尺里出现计时读数 $NTIME 处 ⇒ 反证臂的数值期望改成由真机测得就是坑 658 复发（门限与被测噪声同量级 ⇒ 逐批不可复现）"
say "  扫测出处：声明 $NCOVN 臂（诱饵 $DECOY_N 条另账）｜覆盖 $NCOV 臂、缺痕 $NMISS 件｜S3 出处=sweep199b 重扫件（旧零红痕已归档）｜源形尺静态性：计时调用 $NTIME 处"
S2A=$NFA; S2B=$NSA; S2C=$RSTR; S2D=$NPFIX; S2E=$NPSPFIX; S2F=$NZERO
S2G=$(printf '%s\n' $DECLZERO | grep -c .); S2H=$NCOV; S2I=$NCOVN; S2J=$NMISS
[ "$((S2D + S2E))" = 0 ] || say "  注意：越界计数非零（面 $S2D／尺 $S2E），上面的 miss 已记账，本腿不会打印 OK 判定行"

say "== 3) teeth199a 现盘（与 step199 §4 同尺但独立读，不互抄）=="
TL=$O/teeth199a.log
[ -s "$TL" ] || die "缺 $TL 或零字节（坑 536）⇒ 反证腿没跑完就收盘，本腿不替它记绿"
# 落点尺：本批首行是「[落点自证] LOG=…  O=…  尺=teeth199a」（坑 656 的闸）⇒ 抽取式认的是**行内** O=，
#   不是行首「落点 O=」（那是 step/close 的形，照抄抽成空，坑 653）。
TLO=$(grep -m1 -oE '(^|[^A-Za-z_])O=[^[:space:]]+' "$TL" | tail -1 | sed -E 's/.*O=//')
[ -n "$TLO" ] || die "从 $TL 抽不出落点 O=（尺=非字母下划线前缀 + 行内 O= 词元）⇒ 落点自证串形变了（坑 656/653）"
[ "$TLO" = "$O" ] || miss="$miss teeth199a.log 落点 [$TLO] 与本腿 \$O [$O] 不等 ⇒ 读的是别的盘的痕（坑 656）"
nTOK=$(grep -cE '^TEETH199A: OK ' "$TL"); [ "$nTOK" = 1 ] || miss="$miss teeth 判定行实测 $nTOK 条 ≠ 1（尺=行首锚）"
for pat in 'NEEDS-LOOK' 'FATAL' 'INJECT-FAIL' 'BUILD-FAIL'; do
  c=$(grep -c "$pat" "$TL")
  [ "$c" = 0 ] || miss="$miss teeth 含 $pat 痕 $c 行 ⇒ 有臂不合格却仍走了后续腿（坑 561/684）"
done
# 臂表两侧**同名集合**对撞（不只数条数）：条数等而名单不同＝臂被换了名，红集合的归因整段作废。
NTARM=$(sed -nE 's/^ARMS=\(([^)]*)\)/\1/p' "$GG/teeth199a.sh" | tr ' ' '\n' | grep -c .)
[ "$NTARM" -gt 0 ] || die "从 teeth199a.sh 抽不出 ARMS 数组（实测 $NTARM 条，尺=行首锚 sed）⇒ 驱动臂表形变了（坑 653）"
ARMLIST=$(sed -nE 's/^ARMS=\(([^)]*)\)/\1/p' "$GG/teeth199a.sh" | tr ' ' '\n' | grep . | LC_ALL=C sort | paste -sd, -)
MYLIST=$(printf '%s\n' $ARMS_ALL | LC_ALL=C sort | paste -sd, -)
[ "$ARMLIST" = "$MYLIST" ] || miss="$miss teeth 臂名集合 [$ARMLIST] ≠ 本腿臂表 [$MYLIST]（尺=两侧 sort/paste 同法）⇒ §0/§2 的红串是在替别的臂说话（坑 683）"
[ "$NTARM" = "$TEETH_N" ] || miss="$miss teeth 驱动臂表实测 $NTARM ≠ 锚 $TEETH_N（工单 SSH-199 §4：5 面臂 + 6 尺臂）⇒ 尺子数不出臂（坑 646）"
# 合格标记：face_arm 一律印「面臂合格」，shape_arm 诱饵臂印「尺臂诱饵」⇒ 标记尺必须两形都认，
#   否则 S6 那条会静默漏计，NTOK=10≠11 的红因看起来像"少跑一臂"（坑 653）。
NTOK2=$(grep -cE '^[A-Za-z0-9_]+: (面臂|尺臂)(合格|诱饵) ' "$TL")
[ "$NTOK2" = "$TEETH_N" ] || miss="$miss teeth 合格标记 $NTOK2 条 ≠ 臂数 $TEETH_N（尺=行首锚 grep -cE 两形并收）⇒ 有臂没走完"
NFACEOK=$(grep -cE '^[A-Za-z0-9_]+: 面臂合格 ' "$TL"); NSHAPEOK=$(grep -cE '^[A-Za-z0-9_]+: 尺臂合格 ' "$TL")
NSHAPEDECOY=$(grep -cE '^[A-Za-z0-9_]+: 尺臂诱饵 ' "$TL")
[ "$((NFACEOK + NSHAPEOK + NSHAPEDECOY))" = "$TEETH_N" ] \
  || die "teeth 标记分箱不闭合：面臂合格 $NFACEOK ＋ 尺臂合格 $NSHAPEOK ＋ 尺臂诱饵 $NSHAPEDECOY ≠ 臂数 $TEETH_N（尺=三把独立 grep）⇒ 有臂的标记形变了（坑 648②）"
[ "$NFACEOK" = "$NFA" ] || miss="$miss 面臂合格行 $NFACEOK ≠ 面臂数 $NFA（尺=同名 .red 的臂表）"
NSHT=$(ls -d "$O"/teeth199a.*.tree 2>/dev/null | wc -l | tr -d ' ')
[ "$NSHT" = "$NSA" ] || miss="$miss 尺臂副本树 $NSHT 个 ≠ 尺臂 $NSA 条（尺=ls -d 计数）⇒ 有尺臂没建副本，注入腿可能直接改了产品树（坑 561）"
# 起点两枚（本批只动一件 src ⇒ 面件 + transport，key.cj 不在反证腿的注入面里）。
R0=$(sed -nE 's/^起点 sha12：transport\.cj=([0-9a-f]{12}) 行数=([0-9]+) \/ t_cursor199\.cj=([0-9a-f]{12}) 行数=([0-9]+)$/\1 \2 \3 \4/p' "$TL" | tail -1)
read -r t0 tl0 f0 fl0 <<<"${R0:-NONE 0 NONE 0}"
for v in t0 f0; do chkhex "$v" "${!v}"; done
[ "$t0" = "$WANT_TR_SHA" ] || miss="$miss teeth 起点 transport.cj=$t0 ≠ 本批终点锚 $WANT_TR_SHA ⇒ 反证腿量的不是入树后的形状（坑 651）"
[ "$f0" = "$SHA199" ] || miss="$miss teeth 起点 199A 面件=$f0 ≠ 本批锚 $SHA199 ⇒ 面在反证腿之后又被改形（坑 631）"
chknum tl0 "$tl0"; chknum fl0 "$fl0"
[ "$tl0" = "$WANT_TR_LINES" ] && [ "$fl0" = "$FLINES" ] \
  || miss="$miss teeth 起点行数 transport=$tl0（锚 $WANT_TR_LINES）／面=$fl0（锚 $FLINES）不等 ⇒ sha 同而行数不同是自相矛盾（坑 646）"
# 判定行里的还原两枚 + RESTORE 行 + 恒等式两侧 + 盲区串 + 互异串（每形都整行锚定，抽不出即 die）。
TJ=$(grep -m1 '^TEETH199A: OK ' "$TL")
TID=$(printf '%s\n' "$TJ" | sed -nE 's/^TEETH199A: OK 臂数 [0-9]+（.+｜恒等式面 pass\+fail==([0-9]+) 尺条数==([0-9]+)｜.*/\1 \2/p' | tail -1)
read -r TW TV <<<"${TID:-NONE NONE}"; chknum TW "$TW"; chknum TV "$TV"
[ "$TW" = "$WANT199" ] || miss="$miss teeth 恒等式面基数 $TW ≠ 本腿基数尺 $WANT199（尺=grep -c 'check(\"c199/'）⇒ 判定尺与面构造脱钩（坑 700）"
[ "$TV" = "$VS_GOT" ] || miss="$miss teeth 恒等式尺条数 $TV ≠ 本腿源形尺两通道现取 $VS_GOT（静态 $NS_STATIC＋动态 $NS_DYN）⇒ 基数变了没同步（坑 651/700）"
TBL=$(printf '%s\n' "$TJ" | sed -nE 's/^.*｜面盲区自证 handshake=([0-9]+) recvLoop=([0-9]+) failSession=([0-9]+) VerifyHostKey=([0-9]+)｜.*/\1\/\2\/\3\/\4/p' | tail -1)
[ -n "$TBL" ] || die "抽不出 teeth 判定行的盲区四词元串（尺=整行锚定 + 四捕获组）⇒ 该槽没有出处（坑 646/653）"
TBS=$(sed -nE 's/^面盲区自证（尺=lex_strip 剥离后现数）：handshake=([0-9]+) recvLoop=([0-9]+) failSession=([0-9]+) VerifyHostKey=([0-9]+) .*/\1\/\2\/\3\/\4/p' "$TL" | tail -1)
[ "$(printf '%s\n' "$TBS" | grep -c .)" = 1 ] || die "盲区自证行抽出实测 $(printf '%s\n' "$TBS" | grep -c .) 条 ≠ 1（坑 648②）⇒ 日志里有多条自证行"
[ "$TBL" = "$TBS" ] || miss="$miss teeth 判定行盲区串 [$TBL] ≠ 开局自证行 [$TBS]（尺=两处独立整行锚）⇒ 同一腿两个时刻两套值（坑 668）"
[ "$TBS" = "$BLIND_GOT" ] || miss="$miss 盲区三通道不等：teeth lex_strip $TBS vs 本腿纯 grep 现算 $BLIND_GOT（raw−行首注释）⇒ 有一把尺坏（坑 640/668；step199 那槽在 §0 已撞）"
TDIF=$(printf '%s\n' "$TJ" | sed -nE 's/^.*｜红集合互异 ([0-9]+)\/([0-9]+)（落盘 ([0-9]+) 条含空集 ([0-9]+) 条）｜.*/\1 \2 \3 \4/p' | tail -1)
read -r TU TN TT TZ <<<"${TDIF:-NONE NONE NONE NONE}"
for v in TU TN TT TZ; do chknum "$v" "${!v}"; done
[ "$((TZ + TN))" = "$TT" ] || die "teeth 判定行内部自相矛盾：空集 $TZ ＋ 非空 $TN ≠ 落盘 $TT（尺=同一行四数）（坑 662）"
[ "$TU" = "$TN" ] || miss="$miss teeth 互异 $TU/$TN 分子分母不等 ⇒ 有两条注入的红集合相同（一条判定供养两臂）（坑 662）"
[ "$TT" = "$NAA" ] || miss="$miss teeth 落盘臂数 $TT ≠ 本腿臂表 $NAA（尺=同名 .red 现取）⇒ 名单与实跑不同源（坑 648①）"
[ "$TZ" = "$NZERO" ] || miss="$miss teeth 声明空集 $TZ 条 ≠ 本腿同名 .red 实计零红 $NZERO 条（$ZSTR）⇒ 有一条臂的零红是印出来的不是量出来的（坑 648①）"
[ "$((TZ - DECOY_N))" = 0 ] || miss="$miss 空集臂数 $TZ ≠ 诱饵名单 $(printf '%s\n' $DECOY_ARMS | grep -c .) 条 ⇒ 有真臂没牙（面/尺对那格根本没咬住，坑 714）"
# 还原两件（判定行末）+ RESTORE 行 + 现盘三处对撞。
TRS=$(printf '%s\n' "$TJ" | sed -nE 's/^.*｜还原两件 sha12 ([0-9a-f]{12})\/([0-9a-f]{12}) 撞起点｜异常行 ([0-9]+)$/\1 \2 \3/p' | tail -1)
read -r rt rf texc <<<"${TRS:-NONE NONE 0}"
chkhex rt "$rt"; chkhex rf "$rf"; chknum texc "$texc"
[ "$rt" = "$t0" ] && [ "$rf" = "$f0" ] || miss="$miss 还原两枚 $rt/$rf ≠ 起点两枚 $t0/$f0 ⇒ RESTORE 那句「撞起点」没闭合（坑 561）"
[ "$rt" = "$NOW_TR" ] && [ "$rf" = "$NOW_FACE" ] || miss="$miss 还原两枚 $rt/$rf ≠ 本腿现盘 $NOW_TR/$NOW_FACE ⇒ 反证腿带着注入痕进了后续腿（坑 561/668）"
[ "$(grep -cE "^\[RESTORE\] 还原复跑 面 pass=$WANT199 fail=0 \/ 尺 $VS_GOT 条全绿｜异常行 $texc 条（尺=对还原后 stdout 现数）｜两件 sha12 撞起点 $rt/$rf$" "$TL")" = 1 ] \
  || miss="$miss teeth 缺整行锚定的 RESTORE 串（锚值全来自本腿现算：面 $WANT199／尺 $VS_GOT／异常 $texc／两件 $rt/$rf）⇒ 复跑账与判定行不同刻（坑 662/648②）"
# 逐臂红串按臂名对号（集合等值不够：判定行替臂说话时条数仍相等，坑 662）。
TJF=$(printf '%s\n' "$TJ" | sed -nE 's/^.*面臂 [0-9]+ 条红串 ([A-Za-z0-9_]+=[0-9]+( [A-Za-z0-9_]+=[0-9]+)+) \/ 尺臂.*$/\1/p' | tail -1)
TJS=$(printf '%s\n' "$TJ" | sed -nE 's/^.*尺臂 [0-9]+ 条红串 ([A-Za-z0-9_]+=[0-9]+( [A-Za-z0-9_]+=[0-9]+)+)）.*$/\1/p' | tail -1)
TJFN=$(printf '%s\n' $TJF | grep -c .); TJSN=$(printf '%s\n' $TJS | grep -c .)
[ "$TJFN" = "$NFA" ] || die "teeth 判定行面臂对抽出 $TJFN 条 ≠ 面臂 $NFA（尺=整行锚 sed）⇒ 抽取式与实印形脱钩（坑 648②/653）：[$TJF]"
[ "$TJSN" = "$NSA" ] || die "teeth 判定行尺臂对抽出 $TJSN 条 ≠ 尺臂 $NSA（尺同上）：[$TJS]"
TJBAD=""; TJCMP=0
for kv in $TJF $TJS; do
  ka=${kv%%=*}; kn=${kv##*=}
  [ -e "$O/teeth199a.$ka.red" ] || { TJBAD="$TJBAD $ka(无件)"; continue; }
  kreal=$(grep -c . "$O/teeth199a.$ka.red"); TJCMP=$((TJCMP + 1))
  [ "$kn" = "$kreal" ] || TJBAD="$TJBAD $ka:判定行$kn≠实$kreal"
done
[ "$TJCMP" = "$TEETH_N" ] || miss="$miss 判定行↔落盘件逐臂对撞只走了 $TJCMP 条 ≠ $TEETH_N（尺=循环实测计数）⇒ 有臂的槽是空的（坑 536）"
[ -z "$TJBAD" ] || miss="$miss teeth 判定行的逐臂红条数与同名 .red 实计不符：$TJBAD（尺=按臂名对号，非集合等值）（坑 662）"
# 红集合互异的**本腿独立复算**：吃同一批 .red，但走 sha12 去重（teeth 侧同法不同刻）。
NU2=""; NNZ=0
for _a in $ARMS_ALL; do
  [ "$(grep -c . "$O/teeth199a.$_a.red")" -gt 0 ] || continue
  NNZ=$((NNZ + 1)); NU2="$NU2 $(hex12 "$O/teeth199a.$_a.red")"
done
NUU=$(printf '%s\n' $NU2 | LC_ALL=C sort -u | grep -c .)
[ "$NUU" = "$NNZ" ] || die "本腿复算红集合不互异：$NNZ 个非空集只配出 $NUU 个 sha12（尺=同名 .red 的 sha256-12 去重）⇒ 与 teeth 的「互异 $TU/$TN」同形，先查臂（坑 648②）"
[ "$NNZ" = "$TN" ] && [ "$NUU" = "$TU" ] || miss="$miss 红集合互异三通道不等：本腿 $NUU/$NNZ vs teeth 判定行 $TU/$TN（尺=两处各自 sha12 去重）⇒ 两条腿量的不是同一批 .red（坑 668）"
# 新鲜度（坑 499/656）：痕必须新于它验过的每一件事，否则"改了没重跑"会静默过关。
for pair in "$GG/teeth199a.sh:驱动脚本" "$VS199:源形尺" "$FACE199:199A 面件" "$REPO/$SRC1:transport.cj"; do
  _f=${pair%%:*}; _l=${pair##*:}
  [ "$TL" -nt "$_f" ] || miss="$miss teeth199a.log 不比$_l（$_f）新 ⇒ 它改了而反证腿没重跑，红集合是旧盘的（坑 499/651）"
done
say "  teeth 现盘：落点 $TLO 撞平｜臂表 $NTARM 条且名单撞平｜标记 面 $NFACEOK＋尺合格 $NSHAPEOK＋尺诱饵 $NSHAPEDECOY＝$NTOK2／副本树 $NSHT｜起点 $t0/$f0（行 $tl0/$fl0）== 锚｜还原 $rt/$rf == 现盘｜恒等式 面 $TW 尺 $TV｜盲区 $TBS（三通道撞平）｜互异 $NUU/$NNZ==$TU/$TN（落盘 $TT 含空集 $TZ）｜逐臂对撞 $TJCMP/$TEETH_N 不合 ${TJBAD:-无}｜异常行 $texc"
T_EMPTY=$TZ; T_NU=$TU; T_NZ=$TN

say "== 4) order191 现盘 + 牙串 + 台架↔仓内对拍（对拍清单 13 件，见头注的理由）=="
OL=$O/order191.log; TEF=$O/order191.teeth.txt
[ -s "$OL" ] && [ -s "$TEF" ] || die "缺 order191 现盘或牙串（坑 536）⇒ 形状主张退回纯文字"
[ "$(grep -cE '^\[SELFTEST\]' "$OL")" = 0 ] || miss="$miss order191.log 行首 SELFTEST 痕 $(grep -cE '^\[SELFTEST\]' "$OL") 行（坑 489/659：标记串必须行首锚，宽松串会命中「[SELFTEST]=无」这种声明自己没有的行）"
oline=$(sed -nE 's/^臂数 ([0-9]+) 通过 ([0-9]+) 失败 ([0-9]+)$/\1 \2 \3/p' "$OL" | tail -1)
read -r ON OP OF <<<"$oline"
[ -n "${ON:-}" ] || die "order191 臂账抽取失败（[$oline]，尺=整行锚定）⇒ 该腿没印臂账或形变了（坑 646/653）"
for v in ON OP OF; do chknum "$v" "${!v}"; done
[ "$((OP + OF))" = "$ON" ] || die "order191 臂账 [$oline] 不自洽：通过 $OP ＋ 失败 $OF ≠ 臂数 $ON（尺=同一行三数）（坑 662）"
[ "$OF" = 0 ] || miss="$miss order191 失败 $OF 臂 ≠ 0 ⇒ 锁序哨兵判红，本批不许带着它收盘（坑 435/649）"
[ "$ON" = "$ORDER_N" ] || miss="$miss order191 臂账 $ON ≠ 锚 $ORDER_N（批 189 起九臂）"
# 守卫行里的三枚 tunnel 锚必须撞本腿 §0 的现算值（同件不同腿，不同源才算证据，坑 668）。
OGUARD=$(sed -nE 's/^\[GUARD\] 现树 tunnel\.cj sha12=([0-9a-f]{12}) 期望=([0-9a-f]{12}) 行数=([0-9]+) 发布点行级=([0-9]+)$/\1 \2 \3 \4/p' "$OL" | tail -1)
[ "$(printf '%s\n' "$OGUARD" | grep -c .)" = 1 ] || die "抽不出 order191 的 [GUARD] 行（实测 $(printf '%s\n' "$OGUARD" | grep -c .) 条）⇒ 九臂开局自证没落盘（坑 536/653）"
read -r GS GE GL GPUB <<<"$OGUARD"
chkhex GS "$GS"; chkhex GE "$GE"; chknum GL "$GL"; chknum GPUB "$GPUB"
{ [ "$GS" = "$GE" ] && [ "$GS" = "$TSHA_GOT" ] && [ "$GS" = "$WANT_TLSHA" ] && [ "$GL" = "$TLINES_GOT" ] \
  && [ "$GPUB" = "$NPUB_GOT" ] && [ "$GPUB" = "$WANT_NPUB" ]; } \
  || miss="$miss order191 守卫锚与本腿现算不等：[$GS/$GE/$GL/$GPUB] vs [$TSHA_GOT/$WANT_TLSHA/$TLINES_GOT/$NPUB_GOT]（尺=tunnel.cj 的两条独立读法）⇒ 两腿量的不是同一份 tunnel（坑 651/668）"
[ "$OL" -nt "$GG/order191.sh" ] || miss="$miss order191.log 不比仓内 order191.sh 新 ⇒ 改了守卫没重跑九臂（坑 499）"
[ "$OL" -nt "$TUN" ] || miss="$miss order191.log 不比 tunnel.cj 新 ⇒ 隧道件动了而哨兵没重跑（坑 499）"
TE_SHA=$(hex12 "$TEF") || die "牙串 sha12 取形失败"; TEN=$(grep -c . "$TEF")
[ "$TE_SHA" = "$TE_SHA_WANT" ] || miss="$miss 牙串 sha $TE_SHA ≠ 锚 $TE_SHA_WANT（批 189 收盘锚，冻结件不许改）"
[ "$TEN" = "$TE_N" ] || miss="$miss 牙串条数 $TEN ≠ 锚 $TE_N"
[ "${xON2:-?}" = "$ON" ] && [ "${xTEN2:-?}" = "$TEN" ] && [ "${xTESH2:-?}" = "$TE_SHA" ] \
  || miss="$miss step199 印的 order191 臂账/牙串 [${xON2:-?} ${xTEN2:-?} ${xTESH2:-?}] ≠ 本腿现取 [$ON $TEN $TE_SHA] ⇒ 两条腿量的不是同一份现盘（坑 690/651）"
# 对拍清单 = art199 的 ART199_SYNC 同一份（13 件）。批 195 的 vec198.py / gen198face.py 两族件在批 196
#   结构上不存在（199A 的输入是手写字节序列，无外部权威向量、无编面步骤）⇒ 照抄会让下面的
#   逐件 [ -s ] 闸当场 FATAL（坑 638：清单与实有脱节必须说出来，不许静默跳件）。
PAIRS=( order191.sh teeth199a.sh step199.sh rebase199.sh close199.sh art199.sh vshape199.py sweep199.sh sweep199b.sh copycheck.py jlint.py jlintself.sh jlintchain.sh )
NPAIRWANT=${#PAIRS[@]}
[ "$NPAIRWANT" = 13 ] || die "对拍清单实测 $NPAIRWANT 件 ≠ 本批声明 13 件（尺=数组长度现取）⇒ 与 art199 的 ART199_SYNC 不同源，两份清单分叉就是覆盖账的洞（坑 666）"
NSYNC=$(sed -nE 's/^SYNC=\$\{ART199_SYNC:-"([^"]*)"\}/\1/p' "$GG/art199.sh" | tr ' ' '\n' | grep -c .)
[ "$NSYNC" = "$NPAIRWANT" ] || die "art199 的 SYNC 实测 $NSYNC 件 ≠ 本腿 PAIRS $NPAIRWANT 件（尺=两侧现取计数）⇒ 台架回灌少件（坑 666）"
SYNC1=$(sed -nE 's/^SYNC=\$\{ART199_SYNC:-"([^"]*)"\}/\1/p' "$GG/art199.sh" | tr ' ' '\n' | grep . | LC_ALL=C sort)
PAIRS1=$(printf '%s\n' "${PAIRS[@]}" | LC_ALL=C sort)
XDIFF=$(LC_ALL=C comm -3 <(printf '%s\n' "$SYNC1") <(printf '%s\n' "$PAIRS1")); rx=$?
[ "$rx" = 0 ] || die "comm 退出码 $rx（尺=双 <(…) 操作数 + 现取 rc）⇒ 清单对撞没跑成，不许拿空输出当「两份清单一致」（坑 660/691）"
[ -n "$SYNC1" ] && [ -n "$PAIRS1" ] || die "清单对撞的输入为空（SYNC $(printf '%s\n' "$SYNC1" | grep -c .) 条／PAIRS ${#PAIRS[@]} 条）⇒ 抽取式没落点（坑 660）"
[ -z "$XDIFF" ] || miss="$miss PAIRS 与 art199 的 SYNC 名单不等，差异 [$(printf '%s\n' "$XDIFF" | tr '\n' ' ')]（尺=comm -3 两侧全等）⇒ 回灌与对拍量的不是同一批件（坑 666）"
NPAIR=0; PAIRMISS=""
for f in "${PAIRS[@]}"; do
  [ -s "$GG/$f" ] || { PAIRMISS="$PAIRMISS $f(仓内缺)"; continue; }
  [ -s "$G/$f" ] || { PAIRMISS="$PAIRMISS $f(台架缺)"; continue; }
  NPAIR=$((NPAIR + 1))
  cmp -s "$G/$f" "$GG/$f" || PAIRMISS="$PAIRMISS $f(不同字节)"
done
[ "$NPAIR" = "$NPAIRWANT" ] || die "台架↔仓内对拍只走了 $NPAIR 件 ≠ 清单 $NPAIRWANT 件（缺：${PAIRMISS:-无}）⇒ 有链件没入仓，本腿拿它当已交付是假话（坑 648②/536）"
[ -z "$PAIRMISS" ] || miss="$miss 台架↔仓内对拍红：$PAIRMISS（尺=cmp -s，同字节 $NPAIR/$NPAIRWANT 件）⇒ 跑的不是入仓件（坑 542）"
say "  order191 ${ON}/${OP}/${OF} 锚 $ORDER_N｜守卫 [$GS/$GL 行/发布点 $GPUB] 撞本腿现算｜牙串 $TEN 条 $TE_SHA（step199 侧同值）｜对拍同字节 $NPAIR/$NPAIRWANT 件（清单与 art199 SYNC comm 全等）"

say "== 5) 全量三轮现盘自洽（读 $O/g0.log，锚件 g0.log.pre199 只作对照）=="
[ -s "$O/g0.log" ] || die "缺 $O/g0.log（坑 536）⇒ 全量没跑，本腿没有对象"
N3=$(grep -cE '^round[0-9]+ rc=0 exc=0 pass=[0-9]+ fail=0 [0-9]{2}:[0-9]{2}:[0-9]{2}$' "$O/g0.log")
[ "$N3" = 3 ] || miss="$miss g0.log 合格轮 $N3 ≠ 3（尺=整行锚定，含时刻段）"
UP=$(sed -nE 's/^round[0-9]+ rc=0 exc=0 pass=([0-9]+) fail=0 .*$/\1/p' "$O/g0.log" | LC_ALL=C sort -u)
[ "$(printf '%s\n' "$UP" | grep -c .)" = 1 ] || miss="$miss g0 三轮 pass 数不唯一（$(printf '%s\n' "$UP" | tr '\n' ' ')）⇒ 面数自己在漂（坑 648②）"
FULLGOT=$(head -1 <<<"$UP"); chknum FULLGOT "$FULLGOT"
[ "$(sed -nE 's/^round[0-9]+ rc=0 exc=0 pass=[0-9]+ fail=0 ([0-9]{2}:[0-9]{2}:[0-9]{2})$/\1/p' "$O/g0.log" | grep -c .)" = 3 ] \
  || miss="$miss 时刻串抽取不齐 3 行（坑 648②）"
for pair in "$REPO/$SRC1:transport.cj（本批唯一 src 件）" "$FACE199:199A 面件" "$VS199:源形尺 vshape199.py"; do
  _f=${pair%%:*}; _l=${pair##*:}
  [ "$O/g0.log" -nt "$_f" ] || miss="$miss g0.log 不比$_l 新 ⇒ 全量跑在它落盘之前，读的是旧树（坑 499）"
done
[ -s "$O/g0.log.pre199" ] || die "缺起点锚 $O/g0.log.pre199（坑 528/536）⇒ 跨批对照没有对照侧（坑 652）"
[ "$(grep -cE '^round[0-9]+ rc=0 exc=0 pass=[0-9]+ fail=0 [0-9]{2}:[0-9]{2}:[0-9]{2}$' "$O/g0.log.pre199")" = 3 ] \
  || miss="$miss g0.log.pre199 合格轮不是 3（对照侧本身不合格）"
BASEGOT=$(sed -nE 's/^round1 rc=0 exc=0 pass=([0-9]+) fail=0 .*$/\1/p' "$O/g0.log.pre199" | head -1)
chknum BASEGOT "$BASEGOT"
# 起点锚的第二通道：批 195 的收盘判定行（坑 652 只钉"差值可归因"——两侧不同刻，但都声称是批 195 收盘态）。
[ -s "$CLOSE_PREV" ] || die "缺上一批收盘痕 $CLOSE_PREV（尺=-s，坑 536）⇒ 基数没有第二通道"
PREVF=$(grep -m1 -oE '全量三轮 [0-9]+/轮 fail=0' "$CLOSE_PREV" | sed -nE 's/^全量三轮 ([0-9]+)\/轮 fail=0$/\1/p')
[ -n "$PREVF" ] || die "从 $CLOSE_PREV 抽不出「全量三轮 N/轮」（尺=整词锚定 + 整行替换）⇒ 上一批判定行形变了，先怀疑尺（坑 653）"
chknum PREVF "$PREVF"
[ "${PREVF:-NONE}" = "$BASEGOT" ] || miss="$miss 基数两通道不等：g0.log.pre199 的 round1=$BASEGOT vs 批 195 收盘判定行=$PREVF ⇒ pre199 那份究竟是哪个时刻的读数（坑 652/651）"
[ "$((BASEGOT + N_STATIC))" = "$FULLGOT" ] || miss="$miss 全量恒等式断：起点 $BASEGOT ＋ 199A 执行态 $N_STATIC ≠ 现盘 $FULLGOT（坑 662）"
[ "${xFULL:-?}" = "$FULLGOT" ] && [ "${xBASEF:-?}" = "$BASEGOT" ] && [ "${xPLUS:-?}" = "$N_STATIC" ] \
  || miss="$miss step199 印的全量三数 [${xFULL:-?}/${xBASEF:-?}/${xPLUS:-?}] ≠ 本腿现取 [$FULLGOT/$BASEGOT/$N_STATIC]（尺=g0.log 两文件 + 面件 grep）⇒ 两条腿量的不是同一份痕（坑 668）"
say "  全量现盘：三轮 $FULLGOT/轮 fail=0｜对照 g0.log.pre199=$BASEGOT、批 195 判定行=$PREVF 两通道同值｜净增 $((FULLGOT - BASEGOT)) == 199A 执行态 $N_STATIC == step199 印的 ${xPLUS:-?}"

say "== 6) 起点盘对照 + 新建本批盘（覆盖账：改动件逐条在盘，缺一条即 FATAL）=="
[ -s "$MAN0" ] || die "缺起点盘 $MAN0（坑 536）⇒ 漂离尺没有对照侧"
NM0=$(grep -c . "$MAN0"); MAN0SHA=$(hex12 "$MAN0") || die "起点盘 sha12 取形失败"
# 盘形制现取（坑 676a）：$O/faces.preNNN.txt 是 **sha12**、records/treeNNN.manifest 是**全 64 位**。
#   本腿漂离尺两侧必须同宽度，否则"每一条都漂离"（批 192 实测 38/38 全漂），而那本该被 OFF 尺拦下——
#   OFF 自己又是坏的那条，两坏相叠＝假白名单。
M0W=$(awk 'NR==1{print length($1)}' "$MAN0")
[ "${M0W:-0}" = 64 ] || die "起点盘首行 sha 列宽度 ${M0W:-取不到} ≠ 64 ⇒ 盘形制已变，本腿漂离尺须同步改（不许放宽判据凑绿，坑 676a）"
M0WD=$(awk '{ if (length($1) != 64) b++ } END { print b+0 }' "$MAN0")
[ "$M0WD" = 0 ] || die "起点盘有 $M0WD 行 sha 列非 64 位（尺=逐行 length）⇒ 混形盘（上一批固化时把两种宽度混写进去了，坑 676a）"
[ "$NM0" = "$WANT_MAN0" ] || miss="$miss 起点盘条数 $NM0 ≠ 锚 $WANT_MAN0（尺=grep -c .）⇒ 盘的形制被改过"
CHG_ABS=$(while read -r f; do printf '%s\n' "$REPO/$f"; done <<<"$CHG_R" | LC_ALL=C sort)
DISK=$(while read -r p; do [ -f "$p" ] && printf '%s  %s\n' "$(fsha "$p")" "$p"; done < <(awk '{print $2}' "$MAN0") | LC_ALL=C sort)
NDISK=$(printf '%s\n' "$DISK" | grep -c .)
[ "$NDISK" = "$NM0" ] || die "现采盘得 $NDISK 条 ≠ 起点盘 $NM0 条（尺=两把计数对撞）⇒ 有路径指向缺件/被删（坑 536/648①）"
DRIFT=$(join -1 2 -2 2 <(LC_ALL=C sort -k2 "$MAN0" | awk '{print $1" "$2}') <(LC_ALL=C sort -k2 <<<"$DISK" | awk '{print $1" "$2}') 2>/dev/null | awk '$2!=$3{print $1}' | LC_ALL=C sort)
NDR=$(printf '%s\n' "$DRIFT" | grep -c .)
# 排序键与被检维度同源（坑 654）：join 的 -1 2 -2 2 按路径列连，输出第 1 列是 join 键（路径）⇒
#   awk '$2!=$3' 比的才是两侧 sha。若哪天改成按 sha 连键，这条尺会静默恒真。
NJOINK=$(join -1 2 -2 2 <(LC_ALL=C sort -k2 "$MAN0" | awk '{print $1" "$2}') <(LC_ALL=C sort -k2 <<<"$DISK" | awk '{print $1" "$2}') 2>/dev/null | grep -c .)
[ "$NJOINK" = "$NM0" ] || die "join 输出 $NJOINK 行 ≠ 起点盘 $NM0 行（尺=同一 join 的行数）⇒ 有路径没配上对，漂离数会少算（坑 648②）"
NDRO=0
# 坑 660 的正面形：差集一律「comm <(...) <(...)」，操作数位上不放 here-string，且现取 rc。
[ -n "$CHG_ABS" ] || die "改动集仓内侧绝对路径串为空 ⇒ 差集尺没有输入（坑 660 的输入非空断言）"
NOTON=$(LC_ALL=C comm -23 <(printf '%s\n' "$CHG_ABS" | LC_ALL=C sort) <(awk '{print $2}' "$MAN0" | LC_ALL=C sort))
NTRC=$?
[ "$NTRC" = 0 ] || die "comm 退出码 $NTRC ≠ 0（尺=现取 rc）⇒ 差集算子坏了，不许拿它的空输出当「改动件都在盘上」（坑 660）"
NNT=$(printf '%s\n' "$NOTON" | grep -c .)
# 「改动件必须逐条在起点盘上」这条闸要分开两事（坑 676c）：
#   ① 既有件（git tracked）却不在起点盘 ⇒ 起点盘覆盖不足，点名且必须进新盘（MISS2 兜）；
#   ② 新增件（untracked，本批的 gate 链件与工单都是）不在起点盘 ⇒ 合法，只计数。
NNT_OLD=""; NNT_NEW=""
while read -r pp; do
  [ -n "$pp" ] || continue
  rel=${pp#"$REPO/"}
  if git -C "$REPO" ls-files --error-unmatch "$rel" >/dev/null 2>&1; then NNT_OLD="$NNT_OLD $rel"
  else NNT_NEW="$NNT_NEW $rel"; fi
done <<<"$NOTON"
OLDN=$(printf '%s\n' $NNT_OLD | grep -c .); NEWN=$(printf '%s\n' $NNT_NEW | grep -c .)
[ "$((OLDN + NEWN))" = "$NNT" ] || die "不在盘件分类自相矛盾：既有缺盘 $OLDN ＋ 新增 $NEWN ≠ 差集 $NNT（尺=逐件 git ls-files 分类计数）⇒ 分类循环漏件（坑 648②）"
[ "$NNT" = 0 ] || NDRO=$NNT
ALLCHG=$( { printf '%s\n' "$CHG_ABS"; printf '%s\n' "$CHG_V"; } | LC_ALL=C grep -v '^$' | LC_ALL=C sort -u )
NALL=$(printf '%s\n' "$ALLCHG" | grep -c .)
[ "$NALL" -gt 0 ] || die "漂离减数为 0 件（尺=仓内∪面树并集计数）⇒ 空减数会让本尺恒真（假白名单，坑 660）"
OFFN=$(LC_ALL=C comm -23 <(printf '%s\n' "$DRIFT" | LC_ALL=C sort) <(printf '%s\n' "$ALLCHG" | LC_ALL=C sort))
OFF=$(printf '%s\n' "$OFFN" | grep -c .)
NDR_IN=$(LC_ALL=C comm -12 <(printf '%s\n' "$DRIFT" | LC_ALL=C sort) <(printf '%s\n' "$ALLCHG" | LC_ALL=C sort) | grep -c .)
[ "$((NDR_IN + OFF))" = "$NDR" ] || die "漂离分账自相矛盾：改动集内 $NDR_IN ＋ 改动集外 $OFF ≠ 漂离 $NDR（尺=comm -12/-23 同两侧）⇒ 分箱漏件（坑 648②）"
# 漂离的第二类合法解释（坑 677c 复发形）：上一批在 close 固化盘**之后**又补了记录件正文并随同一个
#   收盘提交入库 ⇒ 起点盘对该件天然落后。批 196 现取实测这类恰一件：records/HOSTKEY-198-205.md
#   （盘锚 19:01 固化的旧值，正文在 19:24 补记，末次提交 2f0ed7c ＝ 本批起点）。
#   **不许裸豁免**：逐件须同过三把硬锚（工作区干净／末次提交恰为 $BASE／git show HEAD:<rel> 与现盘逐字节
#   等值），另加反白名单闸——清单里没真漂的件必须点名（豁免随每次补文档过期，坑 638/668）。
ATTR_LATE=${ATTR_LATE:-tools/refactor-gate/records/HOSTKEY-198-205.md}
OFF_ATTR=""; NATTR=0
while read -r pp; do
  [ -n "$pp" ] || continue
  rel=${pp#"$REPO/"}
  grep -qxF "$rel" <<<"$ATTR_LATE" || continue
  git -C "$REPO" diff --quiet HEAD -- "$rel" || die "归因例外件 $rel 工作区不干净 ⇒ 是本批改动而不是上一批收盘后补记，豁免不适用（不许放宽判据凑绿）"
  BHx=$(git -C "$REPO" rev-parse "$BASE"); LHx=$(git -C "$REPO" log -1 --format=%H -- "$rel")
  [ "$LHx" = "$BHx" ] || die "归因例外件 $rel 末次提交 ${LHx:0:7} ≠ 本批起点 ${BHx:0:7} ⇒ 改动不来自起点提交，豁免失效（坑 651）"
  GSx=$(git -C "$REPO" show "HEAD:$rel" | sha256sum | cut -d' ' -f1); NSx=$(fsha "$pp")
  [ "$GSx" = "$NSx" ] || die "归因例外件 $rel 的 HEAD 值 ${GSx:0:12} ≠ 现值 ${NSx:0:12} ⇒ 现盘被改而未提交（假豁免，坑 668）"
  OFF_ATTR="$OFF_ATTR $rel"; NATTR=$((NATTR + 1))
done <<<"$OFFN"
STALE_ATTR=0
while read -r al; do
  [ -n "$al" ] || continue
  grep -qxF "$REPO/$al" <<<"$OFFN" || STALE_ATTR=$((STALE_ATTR + 1))
done <<<"$ATTR_LATE"
[ "$STALE_ATTR" = 0 ] || miss="$miss 归因例外清单有 $STALE_ATTR 件本轮并未漂离 ⇒ 豁免过期，下一次真偷改会被它静默放行，删掉（假白名单，坑 638/668）"
OFF_REAL=$((OFF - NATTR))
[ "$OFF_REAL" = 0 ] || miss="$miss 起点盘上有 $OFF_REAL 件漂离既不在改动集也不在归因例外清单（尺=comm -23 漂离集 减 仓内∪面树 $NALL 件；例外已核 $NATTR 件）⇒ 有件被偷改而没登记（假白名单）"
say "  起点盘 $MAN0：$NM0 条 $MAN0SHA（盘形制现取 sha 列宽 $M0W）｜漂离实测 $NDR 件（尺=join 同宽全 sha 逐值不等，join 行数 $NJOINK 对撞 $NM0）＝改动集内 $NDR_IN ＋ 改动集外 $OFF，后者归因例外 $NATTR 件${OFF_ATTR:+（$(printf '%s' "$OFF_ATTR")）}、未登记 $OFF_REAL｜本批改动件不在起点盘 $NDRO 件＝既有缺盘 $OLDN ＋ 新增 $NEWN（尺=comm -23 <(...) 差集后逐件 git ls-files 分类，rc=$NTRC）"
[ "$OLDN" = 0 ] || say "    既有缺盘点名（起点盘覆盖不足处，本腿要求它们必须进新盘）：$NNT_OLD"
MAN1=${MAN1:-$REC/tree199.manifest}
SELFREL=${MAN1#"$REPO/"}   # 自指剔除的唯一一处定义（坑 640）：固化侧、覆盖账、净增身份式、复验侧四条腿共用。p1 的 $SELF 是「自证开关」，此处不得覆写
if [ "$MKMAN" = 1 ]; then
  if [ -s "$MAN1" ]; then
    say "  新盘已存在 ⇒ 只复验不重建（坑 528 只建不改）"
    NMD=$(grep -c . "$MAN1")
    [ "$NMD" -gt "$NM0" ] || miss="$miss 新盘条数 $NMD ≤ 起点 $NM0 ⇒ 改动件没并进来（覆盖账破了，挂账 #179）"
    MISS2=0; MISS2S=0
    while read -r f; do
      [ -n "$f" ] || continue
      if [ "$f" = "$SELFREL" ]; then MISS2S=$((MISS2S + 1)); continue; fi
      grep -qF "$REPO/$f" "$MAN1" || MISS2=$((MISS2 + 1))
    done <<<"$CHG_R"
    [ "$MISS2S" = 1 ] || miss="$miss 新盘自指剔除实测 $MISS2S 件 ≠ 1（尺=CHG_R 中等于 $SELFREL 的件数）⇒ 要么新盘路径已不在改动集（豁免空转），要么冒出第二个同名件（坑 676d/653）"
    [ "$MISS2" = 0 ] || miss="$miss 新盘缺仓内改动件 $MISS2 条（尺=逐件 grep -F 绝对路径，自指那件已按上条豁免）"
    MISS2V=0
    while read -r pv; do [ -n "$pv" ] && { grep -qF "$pv" "$MAN1" || MISS2V=$((MISS2V + 1)); }; done <<<"$CHG_V"
    [ "$MISS2V" = 0 ] || miss="$miss 新盘缺面树改动件 $MISS2V 条（尺=逐件 grep -F $VFACEROOT 现取路径）⇒ 盘没盖住仓外面树（挂账 #179）"
    KEEPOK=$(LC_ALL=C comm -23 <(LC_ALL=C sort <<<"$(awk '{print $2}' "$MAN0")") <(LC_ALL=C sort <<<"$(awk '{print $2}' "$MAN1")") | grep -c .)
    [ "$KEEPOK" = 0 ] || miss="$miss 起点盘有 $KEEPOK 行没被新盘保留（尺=comm -23 路径列）⇒ 违反只建不改（坑 528）"
    say "  新盘复验（尺=路径列 grep -F + comm）：$NMD 条对起点 $NM0 条，缺仓内 $MISS2 条／缺面树 $MISS2V 条／起点漏保留 $KEEPOK 条，自指剔除 $MISS2S 件"
    M1ST=SAME
  else
    TMPM=$O/tree199.candidate
    # 并盘算子的三条铁律（批 194/195 实测，坑 694/695）：
    #   ① 同名路径必须让**现值**获胜（改动集行在前 + sort -s 稳定 + 首见即留），否则 §8 的
    #      「新盘↔现盘逐行对撞」当批永红，而"删盘重建"只是把同一个坏算子再跑一遍；
    #   ② 归因例外件的现值也要并进候选行（起点盘只当路径来源，sha 一律取现值）；
    #   ③ 计数不得写在管道左侧（子 shell 归零）⇒ 现值行先逐件写进 $FRSH，再 cat 并盘。
    FRSH=$O/tree199.fresh
    : > "$FRSH" || die "$FRSH 建不出来 ⇒ 现值行没有落点（坑 536）"
    NCHGR=0; NCHGV=0; NAFRESH=0
    while read -r f; do
      [ -n "$f" ] || continue
      p=$REPO/$f
      [ "$p" = "$MAN1" ] && continue
      [ -f "$p" ] || continue
      printf '%s  %s\n' "$(fsha "$p")" "$p" >> "$FRSH"; NCHGR=$((NCHGR + 1))
    done <<<"$CHG_R"
    while read -r pv; do
      [ -n "$pv" ] || continue
      [ -f "$pv" ] || continue
      printf '%s  %s\n' "$(fsha "$pv")" "$pv" >> "$FRSH"; NCHGV=$((NCHGV + 1))
    done <<<"$CHG_V"
    for al in $OFF_ATTR; do
      [ -f "$REPO/$al" ] || continue
      printf '%s  %s\n' "$(fsha "$REPO/$al")" "$REPO/$al" >> "$FRSH"; NAFRESH=$((NAFRESH + 1))
    done
    [ "$NAFRESH" = "$NATTR" ] || die "归因例外件刷盘 $NAFRESH 条 ≠ 例外计数 $NATTR 条（尺=逐件写 $FRSH 时实测）⇒ 有例外件没落盘，新盘仍带旧行（坑 695）"
    [ "$NCHGR" -gt 0 ] || die "仓内侧一行都没并进候选盘（尺=>> $FRSH 逐件计数 $NCHGR）⇒ 现值获胜是句空话（假白名单，坑 646）"
    NFRESH=$(grep -c . "$FRSH")
    [ "$((NCHGR + NCHGV + NAFRESH))" = "$NFRESH" ] || die "现值行分箱自相矛盾：仓内 $NCHGR ＋ 面树 $NCHGV ＋ 例外 $NAFRESH ≠ $FRSH 实测 $NFRESH 行（尺=同一文件的两次计数）⇒ 有循环漏件（坑 648②）"
    { cat "$FRSH"; cat "$MAN0"; } | awk 'NF==2' | LC_ALL=C sort -s -k2 | awk '!seen[$2]++' > "$TMPM"
    chown zen:zen "$FRSH" "$TMPM" 2>/dev/null
    NCND=$(grep -c . "$TMPM")
    LOST=$(LC_ALL=C comm -23 <(LC_ALL=C sort <<<"$(awk '{print $2}' "$MAN0")") <(LC_ALL=C sort <<<"$(awk '{print $2}' "$TMPM")") | grep -c .)
    [ "$LOST" = 0 ] || die "候选盘弄丢了起点盘 $LOST 行 ⇒ 不许固化（坑 528）"
    MISS3=0; MISS3S=0
    while read -r f; do
      [ -n "$f" ] || continue
      if [ "$f" = "$SELFREL" ]; then MISS3S=$((MISS3S + 1)); continue; fi
      grep -qF "$REPO/$f" "$TMPM" || MISS3=$((MISS3 + 1))
    done <<<"$CHG_R"
    [ "$MISS3S" -le 1 ] || die "固化侧自指剔除实测 $MISS3S 件 > 1 ⇒ 改动集里冒出第二个 $SELFREL 同名件（尺=CHG_R 逐件等值比对）（坑 676d）"
    [ "$MISS3" = 0 ] || die "候选盘缺仓内改动件 $MISS3 条 ⇒ 覆盖账没闭合，固化了也是假白名单（挂账 #179）"
    MISS3V=0
    while read -r pv; do [ -n "$pv" ] && { grep -qF "$pv" "$TMPM" || MISS3V=$((MISS3V + 1)); }; done <<<"$CHG_V"
    [ "$MISS3V" = 0 ] || die "候选盘缺面树改动件 $MISS3V 条（尺=逐件 grep -F 现取路径）⇒ 新面没进盘，art199 §1 必红（挂账 #179）"
    NADD1=$((NCND - NM0))
    NOVR=$(awk 'NR==FNR{a[$2]=$1;next} ($2 in a) && a[$2]!=$1 {c++} END{print c+0}' "$MAN0" "$TMPM")
    [ "$NOVR" = "$NDR" ] || die "候选盘改写起点盘旧行 $NOVR 行 ≠ §6 实测漂离 $NDR 件（尺=awk 同路径异 sha 计数）⇒ 有漂离件没被现值覆盖，新盘仍带旧行（坑 694/695）"
    NEWON=$( { while read -r f; do
                 [ -n "$f" ] && [ "$f" != "$SELFREL" ] && printf '%s\n' "$REPO/$f"
               done <<<"$CHG_R"
               while read -r pv; do [ -n "$pv" ] && printf '%s\n' "$pv"; done <<<"$CHG_V"; } | LC_ALL=C sort -u \
              | LC_ALL=C comm -23 - <(LC_ALL=C sort <<<"$(awk '{print $2}' "$MAN0")") | grep -c . )
    [ "$NADD1" = "$NEWON" ] || die "候选盘净增 $NADD1 条 ≠ 改动集中不在起点盘的 $NEWON 件（尺=comm -23 路径列，坑 660）⇒ 有件静默没并进来（坑 648①）"
    [ "$NADD1" -gt 0 ] || die "候选盘零净增（$NCND==$NM0）而本批改动集实测 仓内 $NR／面树 $NV 件 ⇒ 并盘算子坏了（假白名单，坑 638）"
    cp -p "$TMPM" "$MAN1"; M1ST=新建固化
    say "  固化 $MAN1：$NCND 条（$NM0 沿用 ∪ 仓内 $NR ∪ 面树 $NV，去重按路径且现值获胜；净增 $NADD1 已对 comm 复算｜改写旧行 $NOVR 行＝漂离实测 $NDR 件｜自指剔除 $MISS3S 件）sha12=$(hex12 "$MAN1")"
  fi
else
  [ -s "$MAN1" ] || die "CLOSE199_MKMAN=0 且 $MAN1 不存在 ⇒ 本批起点盘断了（坑 528）"
  M1ST=SAME
fi
[ -s "$FACES1" ] || die "缺 $FACES1（step199 §2 应已固化）⇒ 面树起点盘断了（坑 528）"
[ -s "$FACES0" ] || die "缺 $FACES0（批 195 面树盘）⇒ +1 尺没有对照侧（坑 652）"
NF1=$(grep -c . "$FACES1"); NF0=$(grep -c . "$FACES0")
[ "$((NF0 + 1))" = "$NF1" ] || miss="$miss 面树盘条数 $FACES0=$NF0 → $FACES1=$NF1 不是 +1（本批恰好新增 1 个面件 t_cursor199.cj）"

say "== 6z) §6 判定行槽位冻结（坑 662①：算完即冻成常量串，别等终局插值）=="
S6A=$NM0; S6B=$NDR; S6C=$NDR_IN; S6D=$NATTR; S6E=$(grep -c . "$MAN1"); S6F=$M1ST
[ "$((S6C + S6D))" = "$S6B" ] || die "判定行漂离分账自相矛盾：集内 $S6C ＋ 例外归因 $S6D ≠ 实测 $S6B ⇒ 分箱数与文案脱钩（坑 662）"
[ "$S6E" -ge "$S6A" ] || die "新盘 $S6E 条 < 起点盘 $S6A 条 ⇒ 冻结的是坏盘（尺=grep -c .）"
case "$S6F" in 新建固化|SAME) : ;; *) die "起点盘状态 [$S6F] 不是 新建固化/SAME（尺=分支赋值）⇒ 判定行那一槽没有合法取值（坑 646）";; esac
say "  冻结（尺=grep -c . / join 分箱）：起点 $S6A 条｜漂离 $S6B｜集内 $S6C｜例外 $S6D｜新盘 $S6E 条 $S6F"

say "== 7) 工件起点账（起点锚由三条独立通道对撞；pre/post 两态由 ART_STATE 判定，坑 649 顺序耦合）=="
# 三条通道互相独立（坑 668 的跨通道对撞），再加一条对常量的闸：
#   A  上一批 §5 箭头行「^  漂移实测 nch=[0-9]+ 」：枚数 + core/cli 新旧 sha12（词元实计 vs 自报字段互撞）
#   B  「BUILDINFO/README 要抄的唯一出处」行按**件名**取 64 位 sha（不按位置，坑 654）⇒ 前 12 必须撞平 A
#   C  包体账行「name 旧=… 新=… Δ=…」 ⇒ 件数与 A 相同，且痕内 Δ == 新 − 旧（痕自证）
#   另：常量 ARTSHA_PRE/ARTCLI_PRE/ARTWRAP_PRE 与 art199 §2 同名同值（跨腿同口径，坑 640），
#       step199 判定行的「工件起点未换」三枚已在 §0 撞过常量——这里是第四条通道。
[ -s "$ART_PREV" ] || die "缺上一批工件痕 $ART_PREV（坑 528/649）⇒ 起点没对照侧"
ARTDIR=${ARTDIR:-/home/zen/MiaoMeng/artifacts/beta1}
SUMS7="$ARTDIR/SHA256SUMS"
[ -s "$SUMS7" ] || die "缺 $SUMS7 或零字节（尺=-s）⇒ 现盘清单这条通道断了（坑 536）"
NARR=$(grep -cE '^  漂移实测 nch=[0-9]+ ' "$ART_PREV")
[ "$NARR" = 1 ] || die "通道 A 命中 $NARR 行 ≠ 1（尺=grep -cE 两空格行首锚 + nch= 整词）于 $ART_PREV ⇒ 痕形变了或有两处读数，先怀疑尺（坑 653/648②）"
ALINE=$(grep -m1 -E '^  漂移实测 nch=[0-9]+ ' "$ART_PREV")
NCH7=$(printf '%s\n' "$ALINE" | sed -nE 's/^  漂移实测 nch=([0-9]+)( .*)?$/\1/p')
case "${NCH7:-x}" in ''|*[!0-9]*) die "通道 A 抽不出 nch 数值（抽取式与实印不同源，坑 646）：[$(cslice "$ALINE" 90)]";; esac
APAIRS=$(printf '%s\n' "${ALINE#*core }" | tr -c '0-9a-f\n' '\n' | grep -E '^[0-9a-f]{12}$')
NAP=$(printf '%s\n' "$APAIRS" | grep -c .)
[ "$NAP" = "$((NCH7 * 2))" ] || die "通道 A 抽出 $NAP 枚 12 位 sha ≠ 行内自报 nch $NCH7 × 2（尺=词元实计 vs 枚数字段）⇒ 该行枚数与串脱钩或混进了别的 12 位串（坑 648①）"
read -r AO_C A_C AO_S A_S <<<"$(printf '%s\n' "$APAIRS" | tr '\n' ' ')"   # 单 here-string + 换行压空格：read 只吃第一行，直接喂四行会漏三枚（坑 648②）
for v in A_C A_S AO_C AO_S; do t=${!v}; [ "${#t}" = 12 ] || die "通道 A 的 $v=[$t] 长度 ${#t} ≠ 12（尺=变量间接取长）（坑 646）"; done
[ "$AO_C" != "$A_C" ] || die "通道 A 里 core 的旧锚与新锚同值（都是 $A_C）⇒ 上一批那行说自己重建换了件，却没换（坑 561）"
ARTSHA0=$A_C; chkhex ARTSHA0 "$ARTSHA0"
NUB=$(grep -cE 'BUILDINFO/README 要抄的唯一出处：' "$ART_PREV")
[ "$NUB" = 1 ] || die "通道 B 命中 $NUB 行 ≠ 1（尺=grep -cE 整词锚）于 $ART_PREV（坑 648②）"
ULINE=$(grep -m1 -E 'BUILDINFO/README 要抄的唯一出处：' "$ART_PREV")
NB7=$(printf '%s\n' "$ULINE" | grep -oE '[0-9a-f]{64}' | grep -c .)
[ "$NB7" = "$NCH7" ] || die "通道 B 抽出 $NB7 枚 64 位 sha ≠ 通道 A 的 $NCH7 枚（尺=两条通道的枚数互撞）⇒ 有一枚没进文档出处行（坑 648①）"
pick64(){ printf '%s\n' "$ULINE" | sed -nE "s/.*$1 sha256 ([0-9a-f]{64}).*/\1/p"; }
B_C=$(pick64 harbor-core-linux-x86_64); B_S=$(pick64 miaomeng-cli-linux-x86_64)
for v in B_C B_S; do t=${!v}; [ "${#t}" = 64 ] || die "通道 B 的 $v 长度 ${#t} ≠ 64（实测 [${t:0:16}]，尺=按名捕获组）⇒ 该件名在出处行里没有唯一落点（坑 638/646）"; done
[ "${B_C:0:12}" = "$A_C" ] || die "通道 A/B 不等：箭头行 core=$A_C vs 出处行前 12=${B_C:0:12}（尺=两条独立通道同名取值）⇒ 上一批的痕自己有两套值，本腿停（坑 561）"
[ "${B_S:0:12}" = "$A_S" ] || die "通道 A/B 不等：箭头行 cli=$A_S vs 出处行前 12=${B_S:0:12}（尺同上）"
# 同壳回传（不是 $(…)）：$(…) 把函数跑进子壳，函数里的 die 只杀子壳、FATAL 文本反被当成取值吸进变量
#   ⇒ 痕坏了腿照样绿（批 195 沙箱实测，坑 561/662）。
art_bytes(){ local nm=$1 l nn oo dd dl
  nn=$(grep -cE "^  ${nm} 旧=[0-9]+ 新=[0-9]+ Δ=-?[0-9]+$" "$ART_PREV")
  [ "$nn" = 1 ] || die "通道 C 的 $nm 命中 $nn 行 ≠ 1（尺=grep -cE 两空格行首 + 整行锚定）于 $ART_PREV（坑 648②）"
  l=$(grep -m1 -E "^  ${nm} 旧=[0-9]+ 新=[0-9]+ Δ=-?[0-9]+$" "$ART_PREV")
  oo=$(printf '%s\n' "$l" | sed -nE 's/^  [^ ]+ 旧=([0-9]+) 新=([0-9]+) Δ=(-?[0-9]+)$/\1/p')
  dd=$(printf '%s\n' "$l" | sed -nE 's/^  [^ ]+ 旧=([0-9]+) 新=([0-9]+) Δ=(-?[0-9]+)$/\2/p')
  dl=$(printf '%s\n' "$l" | sed -nE 's/^  [^ ]+ 旧=([0-9]+) 新=([0-9]+) Δ=(-?[0-9]+)$/\3/p')
  [ "$((dd - oo))" = "$dl" ] || die "$nm 痕内 Δ 自相矛盾：新 $dd − 旧 $oo = $((dd - oo)) 而行里写 Δ=$dl（尺=整行锚定抽三数再算）⇒ 这条痕不可信（坑 561/648②）"
  AB_NEW=$dd; AB_OLD=$oo; AB_DL=$dl
}
art_bytes harbor-core-linux-x86_64; OCB=$AB_NEW
art_bytes miaomeng-cli-linux-x86_64; OSB=$AB_NEW
[ "$A_C" = "$ARTSHA_PRE" ] || die "通道 A 的 core 起点锚 $A_C ≠ 本腿常量 ARTSHA_PRE=$ARTSHA_PRE（尺=痕现取 vs 常量）⇒ 常量过期或痕换批，先对齐再跑（坑 651）"
[ "$A_S" = "$ARTCLI_PRE" ] || die "通道 A 的 cli 起点锚 $A_S ≠ 常量 ARTCLI_PRE=$ARTCLI_PRE（尺同上）"
[ "$NCH7" = "$NARRMUST" ] || miss="$miss 通道 A 的枚数 $NCH7 ≠ 参考锚 NARRMUST=$NARRMUST（批 196 换 core+cli 两枚）⇒ 上一批重建的枚数与本文案不同源，判定行的加法要重述（坑 648①）"
[ -s "$ART_WRAPLOG" ] || die "缺 wrapper 锚源 $ART_WRAPLOG（尺=-s，坑 536）"
NWR=$(grep -cE '^  wrapper 锚撞平：[0-9a-f]{12} 字节[= ]*[0-9]+ == 现盘[= ]*[0-9]+' "$ART_WRAPLOG")
[ "$NWR" = 1 ] || die "wrapper 锚行命中 $NWR ≠ 1（尺=grep -cE 行首 + 值形整行锚定）于 $ART_WRAPLOG ⇒ 锚没落点（坑 638/648②）"
WLINE=$(grep -m1 -E '^  wrapper 锚撞平：' "$ART_WRAPLOG")
W12=$(printf '%s\n' "$WLINE" | sed -nE 's/^  wrapper 锚撞平：([0-9a-f]{12}).*/\1/p')
WB0=$(printf '%s\n' "$WLINE" | sed -nE 's/^  wrapper 锚撞平：[0-9a-f]{12} 字节[= ]*([0-9]+) == 现盘[= ]*([0-9]+).*/\1/p')
WB1=$(printf '%s\n' "$WLINE" | sed -nE 's/^  wrapper 锚撞平：[0-9a-f]{12} 字节[= ]*([0-9]+) == 现盘[= ]*([0-9]+).*/\2/p')
chkhex W12 "$W12"; chknum WB0 "$WB0"; chknum WB1 "$WB1"
[ "$WB0" = "$WB1" ] || die "wrapper 痕自相矛盾：锚记字节 $WB0 而行内「== 现盘」侧写 $WB1（尺=同一行两处抽值）⇒ 上一批这条痕本身就假（坑 561）"
[ "$W12" = "$ARTWRAP_PRE" ] || die "wrapper 锚 $W12 ≠ 常量 ARTWRAP_PRE=$ARTWRAP_PRE（尺=痕现取 vs 常量）⇒ 起点 wrapper 有两套账（坑 651）"
ART_PRE=${ART_PRE:-$O/art199.log}
ART_STATE=${ART_STATE:-auto}
NEWC=""; NEWS=""
if [ "$ART_STATE" = auto ]; then
  NA199=$(grep -cE '^ART199: OK ' "$ART_PRE" 2>/dev/null); NA199=${NA199:-0}
  if [ -s "$ART_PRE" ] && [ "$NA199" = 1 ]; then ART_STATE=post; else ART_STATE=pre; fi
  say "  工件态自动判定=$ART_STATE（尺=grep -cE 行首锚 ^ART199: OK 于 $ART_PRE，实测 $NA199 条）"
fi
case "$ART_STATE" in pre|post) : ;; *) die "ART_STATE=$ART_STATE 不是 pre/post/auto 之一 ⇒ 这条闸空转（坑 653）";; esac
ARTDESC="逐枚撞平批 195 出货态（枚数由通道 A 的 nch 现取）"
if [ "$ART_STATE" = post ]; then
  PRE199=${PRE199:-/home/zen/MiaoMeng/artifacts/pre199}
  [ -d "$PRE199" ] || die "post 态缺对照侧目录 $PRE199（尺=与 art199 的 PRE 同一路径）⇒ 换了多少没得比（坑 536）"
  NEWC=$(awk -v F=harbor-core-linux-x86_64 '$2==F{print substr($1,1,12)}' "$SUMS7")
  NEWS=$(awk -v F=miaomeng-cli-linux-x86_64 '$2==F{print substr($1,1,12)}' "$SUMS7")
  [ "${#NEWC}" = 12 ] || die "post 态从 $SUMS7 取不到新 core 锚（实测 [$NEWC]，尺=awk \$2 精确匹配 + substr 12）⇒ 工件腿没落 SUMS 或清单形变了（坑 653）"
  [ "${#NEWS}" = 12 ] || die "post 态取不到新 cli 锚（实测 [$NEWS]，尺同上）"
  [ "$NEWC" != "$A_C" ] || die "post 态 SUMS 新 core 锚仍等起点锚 $A_C ⇒ art199 判定行说换了而清单没换（K1 假绿，坑 649）"
  ARTDESC="本批 art199 已换（对照侧撞批 195 锚 $A_C/$A_S，wrapper 仍撞 $W12）"
fi
ARTS=( "harbor-core-linux-x86_64|$A_C|$OCB" "miaomeng-cli-linux-x86_64|$A_S|$OSB" "miaomeng-cli|$W12|$WB0" )
N7=$((NCH7 + 1))
[ "$N7" = "${#ARTS[@]}" ] || die "工件枚数 $N7（= 通道 A 的 nch $NCH7 ＋ wrapper 1）≠ 清单 ${#ARTS[@]} 件（尺=数组长度）⇒ 加了清单没加尺（坑 648①）"
DELTA=""; nP7=0
for row in "${ARTS[@]}"; do
  IFS='|' read -r nm s12 bb <<<"$row"
  nP7=$((nP7 + 1))
  [ -s "$ARTDIR/$nm" ] || die "现盘缺工件 $ARTDIR/$nm 或零字节（坑 536）"
  mt=$(stat -c %Y "$ARTDIR/$nm")
  [ "$mt" -lt "$T0" ] || die "$nm 的 mtime（$mt）不早于本腿起表（$T0）⇒ 盘上工件在本腿期间被动过，读到的不再是批 195 出货态"
  real=$(hex12 "$ARTDIR/$nm") || die "$nm 现盘 sha12 取形失败（尺=hex12）"
  rb=$(stat -c%s "$ARTDIR/$nm")
  nsum=$(awk -v F="$nm" '$2==F' "$SUMS7" | grep -c .)
  [ "$nsum" = 1 ] || die "$nm 在 $SUMS7 里命中 $nsum 行 ≠ 1（尺=awk \$2 整词计数）⇒ 清单有两行或没行，逐枚对撞没有分母（坑 648②）"
  s12sum=$(awk -v F="$nm" '$2==F{print substr($1,1,12)}' "$SUMS7")
  if [ "$ART_STATE" = post ] && [ "$nm" != miaomeng-cli ]; then
    [ "$real" != "$s12" ] || miss="$miss post 态 $nm 现盘仍等起点锚 $s12 ⇒ art199 判定行说换了而盘上没换（K1 假绿，坑 649）"
    [ "$real" = "$s12sum" ] || miss="$miss post 态 $nm 现盘 $real ≠ SUMS 新行 $s12sum ⇒ 工件与清单两套值（红线②）"
    [ -f "$PRE199/$nm" ] || die "post 态缺对照侧文件 $PRE199/$nm（尺=-f）⇒ Δ 没得算（坑 536）"
    pc=$(hex12 "$PRE199/$nm") || die "对照侧 $PRE199/$nm 取 sha12 失败（尺=hex12）"
    [ "$pc" = "$s12" ] || miss="$miss 对照侧 $nm=$pc ≠ 批 195 锚 $s12 ⇒ 对照侧被本批新件污染（坑 528/676e）"
    pb=$(stat -c%s "$PRE199/$nm")
    [ "$pb" = "$bb" ] || miss="$miss $nm 对照侧字节 $pb ≠ 痕内新值字节 $bb ⇒ 对照侧不是批 195 出货态（坑 528/676e）"
    DELTA="$DELTA $nm=$((rb - pb))"
  else
    [ "$real" = "$s12" ] || miss="$miss $nm 现盘 sha12=$real ≠ 批 195 锚 $s12（出处 $ART_PREV 或 $ART_WRAPLOG）⇒ 本腿跑在 art199 之后或工件被换过（坑 649 顺序耦合；重跑腿请同行前缀赋值 ART_STATE=post）"
    [ "$real" = "$s12sum" ] || miss="$miss $nm 现盘 $real ≠ $SUMS7 行 $s12sum ⇒ 工件与清单两套值（红线②）"
    [ "$rb" = "$bb" ] || miss="$miss $nm 现盘字节 $rb ≠ 痕字节 $bb（尺=stat -c%s vs 痕内 新=/字节）⇒ sha 同而字节不同是自相矛盾，先查尺（坑 646）"
  fi
done
[ "$nP7" = "$N7" ] || die "工件循环实测 $nP7 枚 ≠ 清单 $N7 枚（尺=循环计数 vs 数组长度）⇒ 有枚没进循环（坑 648①）"
if [ "$ART_STATE" = post ]; then
  BDESC="$N7 枚 mtime 早于本腿起表、wrapper 三处撞平、重建件 Δ 现取（$DELTA）"
else
  BDESC="$N7 枚逐枚撞平起点锚且 mtime 早于本腿起表"
fi
# 这一行的**行首串**是 art199 §2 的跨腿锚（「^  工件起点账（尺=」+「起点 core=… cli=… wrapper=…」）
#   ⇒ 文案要改必须同步改 art199，否则那条腿抽不出三枚就是假红（坑 653/668）。
say "  工件起点账（尺=通道 A $ART_PREV §5 箭头行 nch=$NCH7 枚／通道 B 同名 64 位 sha 前 12 撞平 A／通道 C 包体账新字节 $OCB/$OSB 且痕内 Δ 自证／wrapper 取 $ART_WRAPLOG 锚 $W12；现盘另撞 $SUMS7 + hex12/stat；post 态另加 ${PRE199:-无对照侧目录} 旧件）：$BDESC｜起点 core=$A_C cli=$A_S wrapper=$W12（三通道＋常量四路同值）｜态=$ART_STATE（$ARTDESC）｜新锚 core=${NEWC:-不适用} cli=${NEWS:-不适用}"
S7A=$ART_STATE; S7B=$N7; S7C=$A_C
if [ "$ART_STATE" = post ]; then S7D=$NEWC; else S7D=未换; fi

say "== 8) 基线重定账（重定腿 gate/rebase199.sh 必须已跑：链序 step199→rebase199→close199→art199，坑 636/649）=="
RBLOG=$O/rebase199.log; OLDB=$O/baseline.json.pre199; FRL=$O/facts.199.json
[ -s "$REC/baseline.json" ] || die "缺 $REC/baseline.json（坑 536）"
[ -s "$RBLOG" ] || die "缺 $RBLOG 或零字节（坑 536）⇒ 本批 src 动了 lines，基线不重定就是下批拿旧尺量新树（坑 636）"
nROK=$(grep -cE '^REBASE199: OK ' "$RBLOG")
[ "$nROK" = 1 ] || die "rebase199.log 的判定行实测 $nROK 条 ≠ 1（尺=grep -cE 行首锚）⇒ 重定腿没绿或日志截半，本腿不替它记绿（坑 499/561）"
nRNL=$(grep -cE '^REBASE199: NEEDS-LOOK|^REBASE199: FAIL|ABORT' "$RBLOG")
[ "$nRNL" = 0 ] || die "rebase199.log 含兜底/ABORT 痕 $nRNL 行 ⇒ 与判定行并存即作废（坑 561）"
[ "$RBLOG" -nt "$O/baseline.json" ] || die "$RBLOG 不比 $O/baseline.json 新 ⇒ 复验跑在重定之前（尺=-nt，坑 649）"
[ -s "$OLDB" ] || die "缺重定前归档 $OLDB ⇒ 重定没有对照侧（坑 528：必须先 cp -p 再刷）"
# 坑 652：凡名字带 pre<号> 的归档件都要重新问它是哪一批的起点。$O/baseline.json.pre199 由 rebase199 §0
#   从「重定前的 records/baseline.json」cp -p 而来（它另拿 git show HEAD 那份做独立出处对撞）⇒
#   本腿只验「归档侧非空、且与入库侧键序同源」，不把它当批 195 出货值直接引用。
NOL=$(grep -c . "$OLDB")
[ "$NOL" -gt 0 ] || die "$OLDB 零行（尺=grep -c .）⇒ 空对照侧会让下面所有不等式断言恒真（假白名单，坑 638）"
[ -s "$FRL" ] || die "缺 $FRL（step199 §1b 应已采）⇒ facts 侧断了"
# 重定腿判定行四段各抽一次（整行锚定 + 单值断言 + 槽数自校，坑 648②/711）：
#   尺与 rebase199.sh 的 JTMPL 同形（坑 640 跨腿同口径），但那条腿此刻还没跑过 ⇒ 命中 0 先怀疑尺（坑 653）。
RBA=""
rba(){ local tag=$1 re=$2 want=$3 nl got nt
  # 两条尺都换过：上一版 (a) 把 sed 的 s/// 式当正则丢给 grep -cE ⇒ 恒得 0，本腿**永红**；
  # (b) 用 grep -c 非空白 来数"词元"，而那把尺数的是**含非空白字符的行数**（恒 1）⇒ 紧随其后又一条永红。
  # 都是坑 653 的反面（探针自身没对盘），不是被测件漂了。现尺：命中数＝sed 的打印行数（一条匹配恰打印一行），
  # 词元数＝awk NF（单行字段数），两者与"整行锚定 + 单值断言 + 槽数自校"的原意同义。
  got=$(sed -nE "$re" "$RBLOG")
  nl=$(printf '%s\n' "$got" | wc -l)
  [ -n "$got" ] || die "重定腿判定行的「$tag」段锚零命中（sed 抽得空串，尺=sed 打印行数）于 $RBLOG ⇒ 文案漂了，先怀疑尺再怀疑腿（坑 653/648②）"
  [ "$nl" = 1 ] || die "「$tag」抽出 $nl 行 ≠ 1（尺=wc -l 总行数，含空行）⇒ 段锚没钉住单行，或判定行被印了多轮（坑 648②/659）"
  nt=$(printf '%s\n' "$got" | awk '{print NF}')
  [ "$nt" = "$want" ] || die "「$tag」抽出词元 $nt ≠ 声明 $want 槽（尺=awk NF 对替换段组号声明数）⇒ 判定行槽位左移（坑 711）"
  RBA=$got
}
rba lines 's/^REBASE199: OK 基线重定 lines ([0-9]+)->([0-9]+)（([0-9]+) 键、键序同 pre199、head 沿用 ([0-9a-f]{7}) 不并账=TODO-M1 待裁决）｜.*/\1 \2 \3 \4/p' 4
read -r RL_OLD RL_NEW RL_KEYS RL_HEAD <<<"$RBA"
for v in RL_OLD RL_NEW RL_KEYS; do chknum "$v" "${!v}"; done
case "$RL_HEAD" in ???????) : ;; *) die "重定腿印的 head=[${RL_HEAD:-空}] 长度 ${#RL_HEAD} ≠ 7（尺=提交界词形）（坑 655）";; esac
rba chg 's/^REBASE199: OK .*｜漂键清单现取 step199 §1c：([0-9]+) 条（([A-Za-z0-9_,]+)）剔 head 后并账 ([0-9]+) 条｜.*/\1 \2 \3/p' 3
read -r RD_N RD_CSV RM_N <<<"$RBA"
chknum RD_N "$RD_N"; chknum RM_N "$RM_N"
[ "$(printf '%s\n' "$RD_CSV" | tr ',' '\n' | grep -c .)" = "$RD_N" ] \
  || die "重定腿印的漂键清单实计 $(printf '%s\n' "$RD_CSV" | tr ',' '\n' | grep -c .) 条 ≠ 它自报 $RD_N 条（尺=同串切分）⇒ 判定行内部自相矛盾（坑 648①）"
rba ncnt 's/^REBASE199: OK .*｜NC 三腿重跑且新于基线 判定计数 ([0-9]+)\/([0-9]+)\/([0-9]+)（尺=各腿判定行 "K\/K 全过" 之 K）｜.*/\1 \2 \3/p' 3
read -r RN1 RN2 RN3 <<<"$RBA"
for v in RN1 RN2 RN3; do chknum "$v" "${!v}"; done
rba ins 's/^REBASE199: OK .*｜入库 records==台架 逐字节 sha12 ([0-9a-f]{12})$/\1/p' 1
RECS_RB=$RBA; chkhex RECS_RB "$RECS_RB"
RECS_NOW=$(hex12 "$REC/baseline.json")
[ "$RECS_RB" = "$RECS_NOW" ] || miss="$miss 重定腿判定行印的入库 sha12 $RECS_RB ≠ 本腿现取 $RECS_NOW（尺=痕内值 vs 现盘 sha256-12）⇒ 入库后基线又被改（坑 662/636）"
# 「期望变化键集合」两通道对撞（批 196 起 WANT_CHG_KEYS=AUTO，不再手抄键名清单）：
#   A = step199 判定行 §1c 印的漂键清单（§0 的 QC 尺抽出 xKEYCSV）
#   B = rebase199 判定行「漂键清单现取 step199 §1c」段 RD_CSV（它是把 A 剥 head 后重印的）
#   两侧不同刻（step199 采 facts 时 / rebase199 投影时）⇒ 不是同源自证（坑 668）。
[ -n "${xKEYCSV:-}" ] || die "§0 没从 step199.log 抽到漂键清单（xKEYCSV 空）⇒ AUTO 的第一通道没有对照侧（坑 638）"
SETA=$(printf '%s\n' "$xKEYCSV" | tr ',' '\n' | LC_ALL=C grep . | LC_ALL=C sort)
SETB=$(printf '%s\n' "$RD_CSV" | tr ',' '\n' | LC_ALL=C grep . | LC_ALL=C sort)
[ -n "$SETA" ] || die "通道 A 键集为空（尺=切分后 grep .）⇒ comm 的输入非空断言（坑 660）"
[ -n "$SETB" ] || die "通道 B 键集为空（尺同上）"
XDS=$(LC_ALL=C comm -3 <(printf '%s\n' "$SETA") <(printf '%s\n' "$SETB"))
[ "$?" = 0 ] || die "comm 退出码非 0（尺=现取 rc）⇒ 差集算子坏了，不许拿空输出当全等（坑 660）"
[ "$(printf '%s\n' "$XDS" | grep -c .)" = 0 ] || die "两通道漂键集合不等（尺=comm -3 两侧排序集）：[$(printf '%s' "$XDS" | tr '\n' ' ')] ⇒ step199 与 rebase199 量的不是同一份 facts（坑 651/660）"
NA8=$(printf '%s\n' "$SETA" | grep -c .); NB8=$(printf '%s\n' "$SETB" | grep -c .)
[ "$NA8" = "$NB8" ] || die "两通道条数不等 A=$NA8 B=$NB8（尺=同一 comm 的两侧计数）"
[ "$NA8" = "$xKEYN" ] || die "通道 A 键名实计 $NA8 ≠ step199 自报条数 $xKEYN（尺=同一串两把尺）⇒ 上游判定行自相矛盾（坑 648①）"
[ "$NA8" = "$RD_N" ] || die "通道 A 条数 $NA8 ≠ 通道 B 自报 $RD_N（尺=两条腿各自现取）⇒ 有一侧的清单被截（坑 668）"
if [ "$WANT_CHG_KEYS" = AUTO ]; then
  # 并账集合 = 漂键集合剥掉不并账的 head（TODO-M1 未拍板，head 是环境快照键，坑 661）
  CHG_SET=$(printf '%s\n' "$SETA" | LC_ALL=C grep -v '^head$' || true)
  CHG_N=$(printf '%s\n' "$CHG_SET" | grep -c .)
  [ "$CHG_N" = "$RM_N" ] || die "AUTO 由通道 A 剥 head 推出的并账条数 $CHG_N ≠ 通道 B（重定腿判定行）自报 $RM_N（尺=A 集合计数 vs B 整行锚定抽取）⇒ head 剥除口径与重定腿不同源（坑 661/636/648①）"
  WANT_CSV=$(printf '%s\n' "$CHG_SET" | LC_ALL=C paste -sd, -)
  say "  期望变化键 AUTO：两通道同值 $NA8 条 → 剔 head 并账 $CHG_N 条 [$WANT_CSV]（尺=comm -3 全等 + 逐串切分 + 剥前后两计数）"
else
  WANT_CSV=$(printf '%s\n' "$WANT_CHG_KEYS" | tr -d ' ')
  CHG_N=$(printf '%s\n' "$WANT_CSV" | tr ',' '\n' | grep -c .)
  [ "$CHG_N" = "$RM_N" ] || die "手工 WANT_CHG_KEYS $CHG_N 条 ≠ 重定腿并账 $RM_N 条（尺=两侧计数）⇒ 锚过期，改回 AUTO 或更新锚（坑 651）"
  say "  期望变化键由入参给定（WANT_CHG_KEYS≠AUTO）：$CHG_N 条 [$WANT_CSV]"
fi
[ -n "$WANT_CSV" ] || die "并账集合为空串 ⇒ 传给 python 后 chg==want 会退化成「只有空集才绿」（假白名单，坑 660）"
{ [ "$NA8" = "$CHG_N" ] || [ "$NA8" = "$((CHG_N + 1))" ]; } \
  || die "漂键 $NA8 条与并账 $CHG_N 条既不等也不差一（尺=同一集合两次计数）⇒ head 剥除逻辑与集合脱钩（坑 648①）"
# 两侧不同刻：baseline 由 rebase199 现采写入，facts.199 由 step199 现采 ⇒ 等值断言不是同源自证（坑 668）
python3 - "$O/baseline.json" "$OLDB" "$REC/baseline.json" "$FRL" "$REPO" "$WANT_CSV" 2>&1 <<'PY' | tee -a "$LOG"
import json, subprocess, sys
new, old, rec, fa, repo = (json.load(open(p, encoding="utf-8")) if i < 4 else p for i, p in enumerate(sys.argv[1:6]))
want_chg = sorted(x for x in sys.argv[6].split(",") if x)
assert want_chg, "传入的期望变化键集合为空 ⇒ 这条断言会恒真（坑 660）"
assert len(new) == 50, f"重定后键数 {len(new)} ≠ 50 ⇒ 基线 50 键是设计（坑 636）"
assert list(new) == list(old), f"键序与重定前不同（新前三 {list(new)[:3]} vs 旧 {list(old)[:3]}）⇒ 须按上一批键序重排再入库（坑 636）"
raw = open(sys.argv[1], encoding="utf-8").read()
assert raw == json.dumps(new, indent=2, ensure_ascii=True) + "\n", "写法不是 indent=2+ensure_ascii=True+末尾换行（坑 636）"
assert open(sys.argv[3], encoding="utf-8").read() == raw, "records/baseline.json 与台架基线不逐字节相同 ⇒ 重定没入库（下批读旧尺，坑 636）"
exempt = {"head", "lex_stripped_files", "lex_removed_ranges"}
drift = sorted(k for k in new if k in fa and k not in exempt and new[k] != fa[k])
assert not drift, f"重定后仍有非豁免键与 step199 现采不同值（手改而非重采，或两刻之间树被动过）：{drift}"
# 变化键**逐条点名**：rebase199 的 H7 在投影侧算一遍，这里在复验侧独立算一遍（两侧不是同一份代码，坑 668）
chg = sorted(k for k in new if k not in exempt and new[k] != old[k])
assert chg == want_chg, f"重定前后变化键实测 {chg} ≠ 本批归因 {want_chg}（head 按 TODO-M1 不并账、lex 豁免键只回显）⇒ 有键静默漂了（坑 636/637）"
assert new["lines"] == fa["lines"], f"lines 基线 {new['lines']} ≠ facts {fa['lines']} ⇒ 本批唯一该动的值键没动"
head_drift = 1 if old["head"] != new["head"] else 0
assert head_drift == 0, f"head 键本批不许漂（TODO-M1 待业主拍板）：重定前 {old['head']} vs 重定后 {new['head']}"
anc = subprocess.run(["git", "-C", repo, "merge-base", "--is-ancestor", str(new["head"]), "HEAD"], capture_output=True).returncode
assert anc == 0, f"基线 head={new['head']} 不是 HEAD 的祖先（rc={anc}）⇒ 尺子采自另一棵树（坑 631）"
print(f"  重定自证：{len(new)} 键、键序同 pre199、写法 round-trip 逐字节、records==台架、变化键点名 {len(chg)} 条 {chg}、lines {old['lines']}->{new['lines']}（与 facts.199 同值）、head 沿用 {new['head']}（祖先校验过；TODO-M1 未拍板故不并账）")
print(f"REBASECHK {len(new)} {new['lines']} {old['lines']} {len(drift)} {len(chg)} {head_drift}")
PY
[ "${PIPESTATUS[0]}" = 0 ] || die "§8 基线重定自证不过（尺=上面 python 的断言链）"
NRC=$(grep -cE '^REBASECHK [0-9]+ [0-9]+ [0-9]+ [0-9]+ [0-9]+ [0-9]$' "$LOG")
[ "$NRC" = 1 ] || die "本腿 REBASECHK 自证行实测 $NRC 条 ≠ 1（尺=grep -cE 整行锚定六数）⇒ python 的打印形变了或被 tee 重印（坑 648②）"
RBC=$(sed -nE 's/^REBASECHK ([0-9]+) ([0-9]+) ([0-9]+) ([0-9]+) ([0-9]+) ([0-9]+)$/\1 \2 \3 \4 \5 \6/p' "$LOG" | tail -1)
read -r KR1 KR2 KR3 KR4 KR5 KR6 <<<"${RBC:-NONE NONE NONE NONE NONE NONE}"
for v in KR1 KR2 KR3 KR4 KR5 KR6; do chknum "$v" "${!v}"; done
{ [ "$KR1" = 50 ] && [ "$KR4" = 0 ] && [ "$KR6" = 0 ] && [ "$KR2" != "$KR3" ] && [ "$KR5" = "$CHG_N" ]; } \
  || die "REBASECHK 六数不符形：键数 $KR1（须 50）/ 越界键 $KR4（须 0）/ lines $KR3->$KR2（须不等）/ 并账变化键 $KR5（须 $CHG_N）/ head 漂 $KR6（须 0）⇒ 重定账没闭上（坑 648②/636）"
{ [ "$KR2" = "$RL_NEW" ] && [ "$KR3" = "$RL_OLD" ] && [ "$KR5" = "$RM_N" ] && [ "$KR1" = "$RL_KEYS" ]; } \
  || die "跨腿不等：本腿 python [键 $KR1、lines $KR3->$KR2、并账 $KR5] vs 重定腿判定行 [键 $RL_KEYS、lines $RL_OLD->$RL_NEW、并账 $RM_N]（尺=两条腿各自现取）⇒ 量的不是同一份基线（坑 668/651）"
# step199 的原值漂条数含 head 回显键（坑 661）⇒ 与本腿并账数的差必须等于 head 是否真漂，不写死 1。
{ [ "$((xKEYN - KR5))" = "$KR6" ] || [ "$((xKEYN - KR5))" = 1 ]; } \
  || die "step199 原值漂 $xKEYN 条 − 本腿并账 $KR5 条 = $((xKEYN - KR5))，既不等于 head 实测漂移 $KR6 也不等于 1 ⇒ 豁免口径与判定行文案不再是同一件事（坑 661/652）"
say "  重定腿自证：判定行 1 条（兜底痕 $nRNL）、键数 $KR1、lines $KR3->$KR2（与 facts.199 同值）、越界键 $KR4、并账 $KR5 条 [$WANT_CSV]、head 漂 $KR6（TODO-M1 未拍板）｜入库 sha12 $RECS_RB 撞现盘 $RECS_NOW 同值"
# NC 腿清单由重定腿现取（写死腿名会在下一批改清单时静默漏腿，坑 648①/651）；本批仍是 nc188/nc190/nc191
#   （NC 家族已到 nc194，但那条还没挂进重定腿的 NC_LEGS）。
NCLINE=$(grep -m1 -E '^NC_LEGS=' "$GG/rebase199.sh")
[ -n "$NCLINE" ] || die "从 $GG/rebase199.sh 抽不到 NC_LEGS 定义（尺=grep -m1 行首）⇒ 腿清单没有出处（坑 651/536）"
NCLOGS=$(printf '%s\n' "$NCLINE" | sed -nE 's/^NC_LEGS=\$\{NC_LEGS:-"([^"]*)"\}.*/\1/p')
[ -n "$NCLOGS" ] || die "NC_LEGS 抽取式没落点（实测行 [$(cslice "$NCLINE" 70)]）⇒ 先怀疑尺而不是补腿（坑 653）"
NCN=0; NCK=""
for pair in $NCLOGS; do
  lg=${pair%%:*}; tag=${pair##*:}
  [ -n "$lg" ] && [ -n "$tag" ] && [ "$lg" != "$tag" ] || die "NC 腿清单里有一条例外形 [$pair]（尺=冒号分箱）⇒ 抽取与判定串对不上（坑 646）"
  [ -s "$O/$lg.log" ] || die "缺 $O/$lg.log 或零字节（坑 536）⇒ 尺子换了没重跑 NC 腿（旧绿作废，坑 636）"
  nf=$(grep -cE '^FATAL ' "$O/$lg.log")
  [ "$nf" = 0 ] || die "$lg.log 含 FATAL 痕 $nf 行（尺=grep -cE 行首锚）⇒ 判定行是假话，尾痕 $(tail -2 "$O/$lg.log" | tr '\n' ' ' | cut -c1-90)（坑 489/691）"
  nv=$(grep -cE "^$tag: OK " "$O/$lg.log")
  [ "$nv" = 1 ] || die "$lg.log 的 $tag: OK 判定行实测 $nv 条 ≠ 1（尺=grep -cE 行首锚，坑 659/648②）"
  nn=$(grep -cE "^$tag: NEEDS-LOOK|^$tag: FAIL" "$O/$lg.log")
  [ "$nn" = 0 ] || die "$lg.log 同时含 $tag 兜底/失败痕 $nn 行 ⇒ 与判定行并存即作废（坑 561）"
  [ "$O/$lg.log" -nt "$O/baseline.json" ] || die "$lg.log 不比 $O/baseline.json 新（尺=-nt）⇒ 这条腿读的还是旧尺的绿，重定后必须重跑（坑 636/649）"
  nk=$(grep -cE "^$tag: OK .*[0-9]+/[0-9]+ 全过" "$O/$lg.log")
  [ "$nk" = 1 ] || die "$lg.log 里「判定行 + K/K 全过」实测 $nk 条 ≠ 1（尺=grep -cE 行首锚）⇒ 判定行形变了，先怀疑尺（坑 653）"
  K1V=$(sed -nE "s/^$tag: OK .*([0-9]+)\/\1 全过.*/\1/p" "$O/$lg.log" | tail -1)
  [ -n "$K1V" ] || die "从 $lg.log 抽不出「K/K 全过」之 K（尺=sed 整行锚 + 反向引用，实测行 [$(grep -m1 "^$tag: OK " "$O/$lg.log" | cut -c1-60)]）⇒ 文案与尺脱钩（坑 646）"
  chknum K1V "$K1V"
  K2V=$(grep -m1 "^$tag: OK " "$O/$lg.log" | grep -oE '[0-9]+/[0-9]+ 全过' | head -1 | cut -d/ -f1)
  [ -n "$K2V" ] || die "$lg.log 第二把尺（grep -oE + cut）抽不出 K（实测行同上）⇒ 有一条锚错位（坑 646）"
  [ "$K1V" = "$K2V" ] || die "$lg 两条独立抽取尺不一致：sed 反向引用=$K1V vs grep -oE+cut=$K2V（尺=同一行两种算法，坑 668）"
  NCK="$NCK $K1V"; NCN=$((NCN + 1))
done
[ "$NCN" = 3 ] || die "NC 腿实测 $NCN 条 ≠ 重定腿判定行的三槽（尺=NC_LEGS 词元计数）⇒ 清单加了而尺没跟上（坑 648①/692）"
read -r KN1 KN2 KN3 <<<"$(printf '%s\n' $NCK | tr '\n' ' ')"
for v in KN1 KN2 KN3; do chknum "$v" "${!v}"; done
{ [ "$KN1" = "$RN1" ] && [ "$KN2" = "$RN2" ] && [ "$KN3" = "$RN3" ]; } \
  || die "跨腿不等：本腿三腿计数 [$KN1 $KN2 $KN3] ≠ 重定腿判定行 [$RN1/$RN2/$RN3]（尺=各腿现取 vs 痕内引用）⇒ 重定之后又有腿重跑过、或其中一侧的 K 不是同一轮（坑 668/649）"
say "  重定腿与三 NC 腿时序自洽：rebase199 判定行 1 条、$(printf '%s' "$NCLOGS" | tr ' ' '/') 皆新于 $O/baseline.json 且计数 [$KN1 $KN2 $KN3] 撞平重定腿印的 $RN1/$RN2/$RN3（尺=-nt × 判定行 K/K 全过，两向）"
# 盘↔现盘逐行等值尺（坑 676e）：新盘若是**上一轮**固化的，而那一轮之后又动了链件 ⇒ 盘上那一行还是旧 sha。
#   这条尺不补，"改动件在盘"只证明路径在册、不证明值在册，下一批拿它当起点盘就会把本批链件的改动读成
#   "漂离未登记"，或者干脆恒真。判据：逐行全宽 sha 对撞，漂离必须归零（删盘让本腿同一次运行里重建）。
MISM=0; MISMN=""
while read -r msha mpath; do
  [ -n "${mpath:-}" ] || continue
  if [ ! -f "$mpath" ]; then MISM=$((MISM + 1)); MISMN="$MISMN 缺文件:${mpath##*/}"; continue; fi
  [ "${#msha}" = 64 ] || { MISM=$((MISM + 1)); MISMN="$MISMN 窄行:${mpath##*/}"; continue; }
  [ "$(fsha "$mpath")" = "$msha" ] || { MISM=$((MISM + 1)); MISMN="$MISMN ${mpath##*/}"; }
done < "$MAN1"
NM1=$(grep -c . "$MAN1")
[ "$MISM" = 0 ] || miss="$miss 新盘与现盘漂离 $MISM 件（尺=逐行 64 位 sha 对撞，盘 $NM1 条，件名:$MISMN）⇒ 盘落后于链件改动，删 $MAN1 让本腿重建归零（坑 676e）"
# 终盘 vs 构建时盘（坑 676e 的另一半）：art199 §1 会把它验过并据此出货的那张盘另存 $O/tree199.manifest.build。
#   首轮 close199 早于 art199 ⇒ 该尺不适用；重跑腿（art 之后）若漂，只允许文本件漂；src/verify/gate 漂了
#   说明出货内容动过 ⇒ 工件必须重建，本腿直接停。
BM=${BM:-$O/tree199.manifest.build}
BMST=本轮不适用
if [ -s "$BM" ]; then
  BN=0; BTEXT=0; BCODE=0; BDIFF=""
  while read -r bsha bpath; do
    [ -n "${bpath:-}" ] || continue
    nsha=$(fsha "$bpath" 2>/dev/null) || { BN=$((BN + 1)); BCODE=$((BCODE + 1)); BDIFF="$BDIFF 缺:${bpath##*/}"; continue; }
    [ "$nsha" = "$bsha" ] && continue
    BN=$((BN + 1)); BDIFF="$BDIFF ${bpath##*/}"
    case "$bpath" in
      "$REPO"/tools/refactor-gate/records/*|"$REPO"/tools/refactor-gate/stage/*) BTEXT=$((BTEXT + 1)) ;;
      *) BCODE=$((BCODE + 1)) ;;
    esac
  done < "$BM"
  [ "$BN" = "$((BTEXT + BCODE))" ] || die "构建时盘漂离分箱不闭合：漂 $BN ≠ 文本 $BTEXT ＋ 非文本 $BCODE（尺=同一循环三次累加）⇒ 循环漏行（坑 648②）"
  [ "$BCODE" = 0 ] || die "构建时盘对照：$BM 之后有 $BCODE 件非文本件漂了（尺=case 分箱，件名$BDIFF）⇒ 出货内容在 art199 之后被动过，工件必须重建（坑 649/676e）"
  BMST=已验
  say "  构建时盘对照（尺=$BM sha12 $(hex12 "$BM") 逐行撞终盘现值）：漂离 $BN 件，全部落在 records/stage 文本件（实测文本计数尺 $BTEXT/$BN）⇒ 出货内容未动"
else
  say "  构建时盘 $BM 不在盘 ⇒ 本腿早于 art199（正常首轮），该对照尺本轮不适用"
fi
say "  新盘↔现盘逐行对撞（尺=fsha 全宽，盘 $NM1 条不含自身）：漂离 $MISM 件${MISMN:+（$MISMN）}｜构建时盘对照=$BMST"

say "== 9) 终局冻结 + 判定行（坑 662：先冻成常量串、打印前反抽自证、落盘后再验一次）=="
[ -n "$miss" ] && { say "CLOSE199: NEEDS-LOOK rid=$RID 前置未闭合 ⇒$miss"; exit 1; }
# 终局现取全链环长（§0 起每条 rec 都落这里），再与判定行槽位同源（坑 692/662②）。
NRECAL=${#RECS[@]}
[ "$NRECAL" -gt "$NRECAL0" ] || die "全链环长 $NRECAL ≤ §0 快照 $NRECAL0 ⇒ §1 之后一把都没登记，判定行那格只吃了 §0（假白名单，坑 638）"
[ "${#RECS[@]}" -gt 0 ] || die "再算撞平 0 把（尺=${#RECS[@]}）⇒ §0 一条都没撞上，判定行那格是空话（假白名单，坑 638）"
[ "$(printf '%s\n' "${RECS[@]}" | grep -c .)" = "$NRECAL" ] || die "撞平清单实计 $(printf '%s\n' "${RECS[@]}" | grep -c .) ≠ 计数尺 $NRECAL（尺=数组两把计数）⇒ 环与计数不同源（坑 648①）"
PLUSV=$((FULLGOT - BASEGOT))
[ "$PLUSV" = "$N_STATIC" ] || die "全量净增 $PLUSV ≠ 199A 执行态条数 $N_STATIC（尺=两文件现取 + 面件 grep）⇒ 面件没进全量或被别的臂加过账（坑 662）"
S9Z=$(printf '%s\n' $DECLZERO | grep -c .)
[ "$S9Z" = "$DECOY_N" ] || die "诱饵名单实计 $S9Z ≠ 锚 $DECOY_N（尺=词元计数）⇒ 零红臂的分母换了（坑 648①）"
# 现值表用推入函数逐条填（与 rebase199 的 NOWL 同形制，坑 #219/711）：这样 jlint 的第五把尺
#   「调用位 ⇄ 模板 %s 槽」能从推入点现计出 56，而不是只信数组字面量；数组长度闸在下面另钉。
JA=()
apj(){ JA+=("$1"); }
apj "$NTOT"; apj "$NR"; apj "$NV"; apj "$NDELIV"; apj "${#DELIV[@]}"
apj "$NSEGJ"; apj "$NRECAL"; apj "$JOK"
apj "$LOCK_GOT"; apj "$TLOCK_GOT"; apj "$LD_GOT"; apj "$TLINES_GOT"; apj "$TSHA_GOT"
apj "${FACE_GOT[0]}"; apj "${FACE_GOT[1]}"; apj "${FACE_GOT[2]}"; apj "${FACE_GOT[3]}"
apj "${FACE_GOT[4]}"; apj "${FACE_GOT[5]}"; apj "${FACE_GOT[6]}"; apj "$SHA199_GOT"
apj "$N_STATIC"; apj "$GRP_GOT"; apj "$FLINES"; apj "$VS_GOT"
apj "$NFA"; apj "$NSA"; apj "$RSTR"; apj "$NPFIX"; apj "$NPSPFIX"
apj "$NZERO"; apj "$S9Z"; apj "$NCOV"; apj "$NCOVN"; apj "$NMISS"
apj "$ORDER_N"; apj "$ON"; apj "$OP"; apj "$OF"; apj "$TEN"; apj "$TE_SHA"; apj "$NPAIR"
apj "$FULLGOT"; apj "$BASEGOT"; apj "$PLUSV"
apj "$S6A"; apj "$S6B"; apj "$S6C"; apj "$S6D"; apj "$OFF_REAL"; apj "$S6E"; apj "$S6F"
apj "$S7A"; apj "$S7B"; apj "$S7C"; apj "$S7D"
[ "${#JA[@]}" = "$NSPC" ] || die "现值表实测 ${#JA[@]} ≠ 槽位表 $NSPC（尺=数组长度）⇒ 加槽只加了一侧（坑 692/648①）"
for _a in "${JA[@]}"; do case "$_a" in *'%'*) die "现值表词元含百分号（[$_a]）⇒ 会污染 printf 格式串（坑 669）";; esac; done
[ "$OFF_REAL" = 0 ] || die "未登记漂离 $OFF_REAL 件还活着就打印判定行 ⇒ miss 环漏了这一格（假白名单，坑 638）"
[ "$NMISS" = 0 ] || die "扫测缺痕 $NMISS 件还在（尺=§2 现取）⇒ 判定行不许把它印成 0（坑 536/685）"
[ "${#FACE_GOT[@]}" = 7 ] || die "旧面复算 ${#FACE_GOT[@]} 张 ≠ 判定行的 7 个 sha 槽（尺=数组长度）⇒ 面数变了而模板没跟上（坑 648①）"
tcheck JA "判定行现值表" || die "槽位表在现值上不成立 ⇒ 判定行不配打印（坑 646/692）"
JLINE=$(jbuild "${JA[@]}")
# 打印前的三把闸：段数、单行性、反抽词元数（判定行被灌成两行是坑 648② 的正面形态）。
NSEGN=$(awk -F'｜' '{print NF}' <<<"$JLINE")
[ "$NSEGN" = "$NSEGD" ] || die "判定行段数 $NSEGN ≠ 样板 $NSEGD（尺=awk -F'｜' NF）⇒ 有段没填或被中文标点截断（坑 648②）"
case "$JLINE" in *$'\n'*) die "判定行含换行 ⇒ 会被 grep -cE 行首锚读成两条（坑 648②）";; esac
read -r -a JT <<<"$(jextract "$JLINE")"
[ "${#JT[@]}" = "$NSPC" ] || die "判定行反抽 ${#JT[@]} 词元 ≠ 槽位表 $NSPC（尺=同一模板的抽取尺）⇒ 尺与文案脱钩（坑 711）"
tcheck JT "判定行反抽" || die "反抽出的词元不合槽形 ⇒ 抽取错位（坑 692）"
declare -A JV
for i in $(seq 0 $((NSPC - 1))); do
  [ "${JT[$i]}" = "${JA[$i]}" ] || die "反抽第 $((i + 1)) 槽（${VNAMES[$i]}）抽到 [${JT[$i]}] ≠ 现值 [${JA[$i]}] ⇒ 判定行印的与量的不是一份（坑 662/711）"
  JV[${VNAMES[$i]}]=${JT[$i]}
done
# 恒等式在**反抽串**上再算一遍（不是在被打印的变量上）：槽位错位、写死数字、整体左移都能当场抓住。
{ [ "$((JV[CVRF] + JV[CVFV]))" = "${JV[CNCHG]}" ] && [ "${JV[CDN]}/${JV[CDA]}" = "$NDELIV/${#DELIV[@]}" ] \
  && [ "$((JV[OP] + JV[OF]))" = "${JV[ON]}" ] && [ "${JV[ON]}" = "${JV[ORD]}" ] \
  && [ "$((JV[BASEF] + JV[PLUSN]))" = "${JV[FULL]}" ] && [ "$((JV[NDRIN] + JV[NATTR] + JV[NOFF]))" = "${JV[NDR]}" ] \
  && [ "${JV[NZERO]}" = "${JV[ZDECL]}" ] && [ "$((JV[NCOVN] - JV[NMISS]))" = "${JV[NCOV]}" ] \
  && [ "$((JV[NFA] + JV[NSA]))" = "$NAA" ] && [ "$((JV[ARTN] - 1))" = "$NCH7" ]; } \
  || die "判定行恒等式在反抽侧不成立：改动集 ${JV[CVRF]}+${JV[CVFV]}≟${JV[CNCHG]}、点名 ${JV[CDN]}/${JV[CDA]}、臂账 ${JV[OP]}+${JV[OF]}≟${JV[ON]}≟锚 ${JV[ORD]}、全量 ${JV[BASEF]}+${JV[PLUSN]}≟${JV[FULL]}、漂离 ${JV[NDRIN]}+${JV[NATTR]}+${JV[NOFF]}≟${JV[NDR]}、零红 ${JV[NZERO]}≟声明 ${JV[ZDECL]}、扫测 ${JV[NCOVN]}-${JV[NMISS]}≟${JV[NCOV]}、臂表 ${JV[NFA]}+${JV[NSA]}≟$NAA、工件 ${JV[ARTN]}-1≟$NCH7（坑 662/648①）"
[ "${#JV[RSTR]}" = "${#RSTR}" ] || die "反抽的逐臂串长度 ${#JV[RSTR]} ≠ 现取 ${#RSTR} ⇒ 槽位错位（坑 648②）"
[ "$(printf '%s' "${JV[RSTR]}" | tr '/' '\n' | grep -c .)" = "$NAA" ] \
  || die "判定行逐臂串项数 $(printf '%s' "${JV[RSTR]}" | tr '/' '\n' | grep -c .) ≠ 臂表 $NAA（尺=串内切分现取）⇒ 有臂的读数没进判定行（坑 648①/711）"
# 值形分类环（坑 676d/664）：计数槽走 chknum、sha 槽走 chkhex、斜杠串走词形；
#   绝不把「新建固化 / pre / post / 未换」这类词形塞进数字环，字符类只放 ASCII（本腿 export LC_ALL=C）。
for i in $(seq 0 $((NSPC - 1))); do
  case "${VTYPES[$i]}" in
    d) chknum "${VNAMES[$i]}" "${JT[$i]}";;
    h) chkhex "${VNAMES[$i]}" "${JT[$i]}";;
    g) case "${JT[$i]}" in *[!0-9/]*|'') die "斜杠串槽 ${VNAMES[$i]}=[${JT[$i]}] 含非数字/斜杠字符（坑 646）";; esac;;
    s) [ -n "${JT[$i]}" ] || die "非空串槽 ${VNAMES[$i]} 为空（坑 646）";;
    *) die "未知类型码 ${VTYPES[$i]}（槽 $((i + 1)) ${VNAMES[$i]}）⇒ 槽位表本身写坏（坑 646）";;
  esac
done
case "${JV[M1ST]}" in 新建固化|SAME) : ;; *) die "反抽起点盘状态 [${JV[M1ST]}] 不是 新建固化/SAME（尺=P9 词形捕获）⇒ 文案与尺脱钩（坑 646）";; esac
case "${JV[ARTST]}" in pre|post) : ;; *) die "反抽工件态 [${JV[ARTST]}] 不是 pre/post（尺=P10 词形捕获）⇒ 判定行文案与 §7 现判脱钩（坑 646）";; esac
[ "${JV[ARTST]}" = "$ART_STATE" ] || die "判定行工件态 [${JV[ARTST]}] ≠ §7 现判 [$ART_STATE]（尺=同一变量两侧）⇒ 态写假了（坑 662）"
if [ "$ART_STATE" = post ]; then
  [ "${JV[ARTNEW]}" = "$NEWC" ] || die "post 态判定行新锚 [${JV[ARTNEW]}] ≠ §7 现取 SUMS 新锚 [$NEWC]（尺=awk 现取两侧）⇒ 出货值与判定行两套（红线②）"
else
  [ "${JV[ARTNEW]}" = "未换" ] || die "pre 态新锚槽应印「未换」而实测 [${JV[ARTNEW]}] ⇒ 态与锚自相矛盾（坑 662）"
fi
# 反抽↔现盘再取一次（打破"印什么抽什么"的同源自证，坑 668）：下面几把都是重新落盘取值。
[ "${JV[M0]}" = "$(grep -c . "$MAN0")" ] || die "判定行起点盘条数 [${JV[M0]}] ≠ 落盘现取 [$(grep -c . "$MAN0")]（尺=grep -c .）⇒ §6 之后盘被动过（坑 662/528）"
[ "${JV[M1]}" = "$NM1" ] || die "判定行新盘条数 [${JV[M1]}] ≠ §8 现取 [$NM1]（尺=grep -c . 两次）⇒ 冻结后盘又被改（坑 662/528）"
[ "${JV[TSHA]}" = "$(hex12 "$TUN")" ] || die "判定行 tunnel sha [${JV[TSHA]}] ≠ 现盘重取 $(hex12 "$TUN")（尺=hex12 独立复算 $TUN）⇒ 收盘期间产品树被动过，本腿的「零动」是假话（坑 662/668）"
[ "${JV[TLINES]}" = "$(wc -l < "$TUN")" ] || die "判定行 tunnel 行数 [${JV[TLINES]}] ≠ 现盘重取 $(wc -l < "$TUN")（尺=wc -l 两次）⇒ 产品在收盘期间被动过（坑 662）"
[ "${JV[F199]}" = "$(hex12 "$FACE199")" ] || die "判定行 199A sha [${JV[F199]}] ≠ 现盘重取 $(hex12 "$FACE199")（尺=hex12 独立复算）⇒ 面件在反证腿之后又动过（坑 662）"
[ "${JV[NFACE]}" = "$(grep -c 'check("c199/' "$FACE199")" ] || die "判定行执行态条数 [${JV[NFACE]}] ≠ 现盘重取（尺=grep -c 字面量）⇒ 面件被改而判定行没跟上（坑 662）"
say "  前置点名通过（step199 判定行 1 条 $NSEGJ 段、$NRECAL 把尺复算撞平｜改动集 仓内 $NR + 面树 $NV = 并集 $NTOT、交付件 ${NDELIV}/${#DELIV[@]} 齐、jlint 开局账 $JOK 件 OK｜面↔痕 $NAA 臂并集 面 $NUNION_F ＋ 尺 $NUNION_S = $NUNION 条判据名各自全在面件/源形尺、逐臂 $RSTR 撞平声明、越界前缀 $NPFIX/$NPSPFIX、诱饵零红 $NZERO/$S9Z、扫测覆盖 $NCOV/$NCOVN 缺痕 $NMISS｜teeth $NAA 臂还原撞现盘｜order191 ${ON}/${OP}/${OF} 锚 $ORDER_N ＋ 对拍 $NPAIR/$NPAIRWANT 同字节（枚数现取，坑 648①）｜全量三轮 $FULLGOT 恒等式闭（基数 $BASEGOT＋净增 $PLUSV）｜起点盘 $NM0 条漂离 $NDR＝集内 $NDR_IN ＋ 例外归因 $NATTR、未登记 $OFF_REAL、新盘 $NM1 条 $M1ST｜工件 $N7 枚（态 $ART_STATE）三通道＋常量四路撞平起点锚｜基线重定 lines $KR3->$KR2、并账 $KR5 条、NC 三腿 [$KN1 $KN2 $KN3]｜源形尺 $VS_GOT 条（静态 $NS_STATIC ＋ 动态 $NS_DYN））"
say "$JLINE"
grep -q '^CLOSE199: OK ' "$LOG" || { echo "FATAL 判定行没落盘（坑 179③）LOG=$LOG"; exit 1; }
NFINALJ=$(grep -cE '^CLOSE199: OK ' "$LOG")
[ "$NFINALJ" = 1 ] || die "落盘后判定行实测 $NFINALJ 条 ≠ 1（尺=grep -cE 行首锚）⇒ 同一日志写了两轮（坑 648②）"
NFB9=$(grep -cE '^CLOSE199: NEEDS-LOOK|^CLOSE199: FAIL|ABORT' "$LOG")
[ "$NFB9" = 0 ] || die "本腿日志同时含兜底痕 $NFB9 行 ⇒ 与判定行并存即作废（坑 561），先归因再来"
say "  （下批起点：$MAN1 $NM1 条 sha12 $(hex12 "$MAN1")（相对起点盘净增 $((NM1 - NM0))）、面树盘 $FACES1 $NF1 条（对照 $FACES0 $NF0 条）、199A=$SHA199_GOT $N_STATIC 条、源形尺 $VS199 $VS_GOT 条、工件态 $ART_STATE、基线 lines $KR2 入库 sha12 $RECS_NOW、PAIRS 对拍 $NPAIR 件）"
chown zen:zen "$LOG" "$O/close199.rid" "$MAN1" "$O/tree199.candidate" "$O/tree199.fresh" 2>/dev/null
DONE=1
echo done
