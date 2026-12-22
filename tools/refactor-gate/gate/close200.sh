#!/bin/bash
# 批 197 收盘自证腿（脚本号 = 批号 + 3 ⇒ 200；fork 自 gate/close199.sh＝批 196 的收盘腿，那件 fork 自 close198）。
#   上游：step200.sh（200A 入面树 + main 注册 + 全量三轮）；下游：art200.sh（**沿用证明腿**，本批不重建工件）。
#   本批分型：**src 零字节 + 仓外新面一张（200A 假服务端链路面，执行态 23 条）+ 台架链件若干**。
#   工单 #216（#205 成功侧的 A 档）：批 193 写的补牙唯一前提是 in-process 假服务端——本批落地为
#   verify/src/t_sshwire200.cj（937 行 / f070c70eca56，net.Pipe 双端 + 面内自写 SSH 帧读写，不占端口），
#   反证腿 teeth200a.sh 九臂（8 注入臂 + 1 注释诱饵），名单由 sweep200.sh 九臂**实测**回填（坑 685），
#   并由 probe200.sh（跨构建拓扑对撞）+ canary200.sh（改动是否真被吃到）两条腿定案（坑 734/735/737）。
#
# 链序（坑 649，硬要求）：step200 → **close200** → art200 → snap200
#   ① 本批**不派生 rebase200**：src/verify 产品面零字节 ⇒ baseline.json 不重定，只审「不重定」这件事
#      （§8 由批 196 的"重定账"改成"不重定证据腿"：非豁免键漂动必须 0，FQN 覆盖六向量必须 SAME）；
#      批 196 那条判据「三条 NC 腿必须新于 $O/baseline.json」因此**不适用**，不许照抄（照抄＝当批永红）。
#   ② art200 必须晚于本腿：§7 判「工件起点未漂」，本批主张工件**不重建**（三枚撞批 196 锚）；
#      post 态因此是「art200 已跑并自证沿用」⇒ SUMS 两枚必须**恰等**起点锚且 Δ 现取全 0（与批 196 的
#      post=「换了工件」方向相反，照抄母本会让本腿在 art200 之后重跑时永红，坑 651/649）。
#      若某批确实要重建，那是 art199.sh 的形：改 ART200_ARTMODE=rebuild 会被本腿当场 FATAL，不静默放行。
#
# 本腿干的事（不重算上游腿的重活，只做**独立复读 + 与现盘再算撞平**）：
#   守卫③ jlint 开局腿（#208/#214）：判定行三账同数是**静态**可查的，坏尺以前要等几十分钟的全量才炸；
#     本件把 jlint 接在 mkdir/:>LOG 之前（守卫段用裸 echo + exit，坑 179③），缺尺/判红/严格件被判 SKIP 一律 FATAL。
#   §0 step200 判定行逐段反抽 + 本腿自己再算一遍（拿日志自比不算证据，坑 668）；
#   §1 改动集**集合差**（吃 step200 落盘的 chglist，而非本腿重算——这是坑 649 的根治件 chglist.sh 的第一次实战）
#      + 交付件点名 + dirty 键印证 + mode-only 件归因；
#   §2 面↔痕交叉：九臂红集合逐条落点（**全部**落在 t_sshwire200.cj 的 check 字面量里，本批无源形尺 ⇒
#      没有"尺臂命名空间"这一说，照抄批 196 的两命名空间会 FATAL）、诱饵 T9 必须零红、两两互异；
#   §2b 扫测出处闸（坑 657/658/685/720/737）：MUST/NEVER 名单必须与 sweep200 九臂实测红集合双向对撞，
#      且扫测痕本身要过「起点锚行非空 + 撞等值」这道闸——批 197 的旧扫测轮就是栽在空锚（坑 737）；
#   §3 teeth200a 现盘（臂表/合格标记/起点两枚/还原两枚/逐臂对号/新鲜度/T3 的 dn 态）；
#   §4 order191 现盘 + 牙串 + 台架↔仓内对拍（**本批是 14 件**，理由见下）；
#   §5 全量三轮 + 基数双通道（g0.log.pre200 与 close199.log 判定行互撞）；
#   §6 起点盘 tree199 漂离逐件归因 + 新建 tree200 与 faces.pre200（缺盘即新建固化并在判定行明写，照批 190 那条实话的形制）；
#   §7 工件起点三通道对撞（本批 reuse 态）；§8 **不重定**基线证据腿；§9 终局反抽。
#
# 对拍清单为什么是 14 件而不是批 196 的 13 件（写清楚，别照抄）：
#   批 196 的 vshape199.py（源形尺）与"6 条尺臂"在本批**结构上不存在**——200A 的 23 条判据是假服务端
#   链路的手写 check 字面量（banner/KEXINIT/ECDH/验签/开流/读数据/关闭幂等），没有调用点层静态尺可言，
#   照抄那两件会让 §4 的逐件 [ -s ] 闸当场 FATAL（坑 638：尺子在量一个没有的名字）。
#   本批净增两件：chglist.sh（坑 649 根治件，§1 在吃它）与 probe200.sh（跨拓扑定案腿，§2b 在吃它）。
#   14 件 = order191.sh teeth200a.sh step200.sh close200.sh art200.sh snap200.sh
#            chglist.sh sweep200.sh canary200.sh probe200.sh copycheck.py
#            jlint.py jlintself.sh jlintchain.sh
#   后三件是 #214 的落地件：本腿守卫③（尺 A）与开局腿 jlintchain（尺 A＋尺 B）都在吃它们，
#   不入对拍清单就是「跑的是台架私有件、入仓的是另一份」——覆盖账的洞（坑 666/536）。
#   其中 copycheck.py 本批**未改**（台架与仓内同字节）⇒ 只进对拍清单，不进 §1 的交付件点名表
#   （把"没改"读成"缺点名"是批 195 立过的教训）；order191.sh 本批只漂**权限位**（100644→100755，
#   行数与 sha 未动）⇒ 它在改动集里但以 mode-only 归因，§1 要显式点名这条特例（坑 739 附条）。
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
EXPECT=${CLOSE200_EXPECT:-/home/zen/cjtmp}
LOG=$O/close200.log
case "$O" in
  "$EXPECT"/*) : ;;
  *) echo "FATAL 落点越界（坑 656）O=$O 不在前缀 $EXPECT 内；沙箱干跑请同行前缀赋值 G=/tmp/zz199c 或 CLOSE200_EXPECT=…"; exit 1 ;;
esac

# ---- 守卫③：jlint 静态账（#208/#214；此刻 LOG 还不存在 ⇒ 一律裸 echo + exit，坑 179③）----
JL=$G/jlint.py
[ -s "$JL" ] || { echo "FATAL 缺静态尺 $JL（坑 646：读不到要说，不许记 0）"; exit 1; }
# 严格集：判定行走「JTMPL+SPECS+DJ」单表形的链件，必须 JLINT OK（被判 SKIP＝形制变了，也是红）。
#   批 197 少一件：**没有 rebase200**（不重定基线），而 teeth200a 走的是 JLINE= 常量形 ⇒ 落进宽松集。
JSTRICT=${CLOSE200_JSTRICT:-"close200.sh step200.sh art200.sh"}
# 宽松集：尺件本身（order191/扫测两件/定案探针/改动集出处件/属主闸 + jlint 的两条自证腿）。它们没有
#   「JTMPL+SPECS」单表形 ⇒ 不吃严格集的「SKIP 即红」；但 jlintself.sh / jlintchain.sh 是 JLINE= 常量形，
#   放进这一集正好让判定行这把尺审到自己（#214），RED 仍即红。
JLOOSE=${CLOSE200_JLOOSE:-"order191.sh teeth200a.sh sweep200.sh canary200.sh probe200.sh chglist.sh copycheck.py jlintself.sh jlintchain.sh"}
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
        echo "FATAL 严格件 $f 被 jlint 判 SKIP（[$JHEAD]）⇒ 它的 ^JTMPL='…' 单行模板或 SPECS/DJ 数组形变了（坑 646/653）；确要放行请同行前缀改 CLOSE200_JSTRICT"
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
JCDIR=$O/jlintchain.close200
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
# 清单段单独抽出来再逐词撞：**不许**整行套子串——jlintchain 印的是「…件：close200.sh step200.sh …」，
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

exec 9>/tmp/close200.lock
flock -n 9 || { echo "FATAL 已有另一条 close200 持锁（坑 435：绝不并发跑两条套跑/自证腿）"; exit 1; }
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
RID="c$(date +%Y%m%d%H%M%S)-$$"; echo "$RID" > "$O/close200.rid"
DONE=0
trap 'rc=$?; [ "$DONE" = 1 ] || say "CLOSE200: NEEDS-LOOK rid=$RID（收尾未通过，红因见上方 FATAL 行，坑 561）"' EXIT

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

BASE=${CLOSE200_BASE:-afc4574}          # 批 196 收盘锚（基线重定入库 50 键 / tree199 103 条）＝本批起点
# 本批分型是 **src 零字节** ⇒ 没有"改动件"，只有"必须零动的件"。批 196 的改动件（transport.cj）
# 在本批是**起点＝终点**的对照件：这条方向与批 196 相反，别照抄它的 numstat 期望（坑 637 同族）。
TR1=src/transport/ssh/transport.cj      # 批 196 入树（Cursor 判界），本批**零动**（962 行 / 72e38d75d0df）
ZERO1=src/transport/ssh/key.cj          # 批 195 入树（VerifyHostKey），本批零动
ZERO2=src/adapter/outbound/ssh.cj       # 批 194 入树（SshSession 注入位），本批零动
FACE200=$VFACEROOT/src/t_sshwire200.cj   # 新面 200A（in-process 假服务端链路面，执行态 23 条手写 check）
FPFX=${FPFX:-s200/}                     # 200A 判据名前缀（尺与面构造同源，坑 700）
MAIN200=$VFACEROOT/src/main.cj
MAIN_FN=${MAIN_FN:-tSshWire200}         # 注册函数名（定义 + 调用两处，§0 现取撞 2）
MAIN200_PRE=${MAIN200_PRE:-1291}; MAIN200_POST=${MAIN200_POST:-1307}   # 起点另由 step199.log 的 199A 账行现取对撞
TUN=$REPO/src/tunnel/tunnel.cj
WANT_TLSHA=${WANT_TLSHA:-581983240380}; WANT_TLINES=${WANT_TLINES:-1337}; WANT_NPUB=${WANT_NPUB:-6}
WANT_LOCK=${WANT_LOCK:-730}; WANT_TLOCK=${WANT_TLOCK:-25}; WANT_LD=${WANT_LD:-0}
# 八张旧面 sha（批 183/187/188/192/193/194/195/196 收盘锚）：本批主张**一字不换**（src/verify 产品面零字节）。
SHA185=${SHA185:-aff532c3dbb6}; SHA189=${SHA189:-59634405ec69}; SHA190=${SHA190:-756aa1daa8a8}
SHA195=${SHA195:-63851cb005cf}; SHA196=${SHA196:-5f0768c231d8}; SHA197=${SHA197:-d637fd3fa2b2}
SHA198=${SHA198:-190bdca829a4}; SHA199=${SHA199:-44edfbc19d5d}
SHA200=${SHA200:-f070c70eca56}          # 200A 面锚（§0 现取撞它，不撞即 miss）
WANT200=${WANT200:-23}; WANT_GROUPS=${WANT_GROUPS:-3/5/4/3/4/4}; WANT_FACE200_LINES=${WANT_FACE200_LINES:-937}
WANT_SSH_SHA=${WANT_SSH_SHA:-dcd49fda299e}; WANT_SSH_LINES=${WANT_SSH_LINES:-250}
WANT_KEY_SHA=${WANT_KEY_SHA:-2bf0aa5afa75}; WANT_KEY_LINES=${WANT_KEY_LINES:-442}
# transport.cj 的起点形与终点形**同值**（本批零动）⇒ 两枚锚都钉 72e38d75d0df，numstat 期望 0/0/0。
WANT_TR0_SHA=${WANT_TR0_SHA:-72e38d75d0df}; WANT_TR0_LINES=${WANT_TR0_LINES:-962}   # 起点形（git ls-tree 现取对撞）
WANT_TR_SHA=${WANT_TR_SHA:-72e38d75d0df}; WANT_TR_LINES=${WANT_TR_LINES:-962}       # 终点形（现盘对撞）
WANT_TR_ADD=${WANT_TR_ADD:-0}; WANT_TR_DEL=${WANT_TR_DEL:-0}; WANT_TR_NET=${WANT_TR_NET:-0}
ORDER_N=${ORDER_N:-9}; TE_N=${TE_N:-8}; TE_SHA_WANT=${TE_SHA_WANT:-c180609b2f4e}
# teeth200a 九臂：**全部**是面臂（8 注入 + 1 诱饵），本批无源形尺 ⇒ 尺臂数必须 0（照抄批 196 的 5/6 会 FATAL）。
TEETH_N=${TEETH_N:-9}; NSA_WANT=${NSA_WANT:-0}; DECOY_N=${DECOY_N:-1}
MAN0=${MAN0:-$REC/tree199.manifest}; WANT_MAN0=${WANT_MAN0:-103}
FACES_PRE=${FACES_PRE:-$O/faces.pre199.txt}   # step200 §0a 吃它做盘差尺（chglist 的 PRE），本腿撞它的条数
ART_PREV=${ART_PREV:-$O/art199.log}     # 上一批（批 196 沿用腿）工件痕：本腿在它之后、art200 之前跑（坑 649）
ART_WRAPLOG=${ART_WRAPLOG:-$O/art199.log}   # 批 196 把 wrapper 锚也写进了 art199.log
ARTSHA_PRE=${ARTSHA_PRE:-4409a64e3457}  # 批 196 出货态 core＝本批起点（本批主张**不重建**）
ARTCLI_PRE=${ARTCLI_PRE:-f863e9a19150}  # 批 196 出货态 cli＝本批起点
ARTWRAP_PRE=${ARTWRAP_PRE:-329280dcb2f1} # wrapper 自批 178 起未换，本批也不换
LINES_BASE0=${LINES_BASE0:-128409}      # 批 196 收盘的 lines 锚＝本批起点；本批终点必须**同值**（Δ=0）
CLOSE_PREV=${CLOSE_PREV:-$O/close199.log}   # 批 196 收盘腿判定行：全量基数 / 新盘条数 的第二通道
WANT_FULL=${WANT_FULL:-15800}; WANT_FULL_BASE=${WANT_FULL_BASE:-15777}; WANT_FULL_PLUS=${WANT_FULL_PLUS:-23}
WANT_SITE_N=${WANT_SITE_N:-1897}        # 站点条数**参考值**（本批 src 零字节 ⇒ 只回显对撞，不钉"变了"）
# 本批**不重定基线** ⇒ 非豁免键漂动必须 0；head/dirty 是环境快照键（坑 661），只回显不并账。
WANT_CHG_KEYS=${WANT_CHG_KEYS:-head,dirty}
MKMAN=${CLOSE200_MKMAN:-1}
SELF=${CLOSE200_SELFTEST:-0}
case "$SELF" in 0|1) : ;; *) die "CLOSE200_SELFTEST=[$SELF] 只许 0/1（坑 489/659）" ;; esac
NARRMUST=${CLOSE200_NARRMUST:-0}        # 本批工件零换 ⇒ §7 通道 A 的"换枚数"期望 0（仍现取判据）
RECMUST=${CLOSE200_RECMUST:-1}          # 1＝要求 records 侧有本批记录件落盘；0＝只回显（首轮早于记录件时用）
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
#   点名换成批 197 的十件 shell 尺件（本批链序 step200→close200→art200→snap200，加反证/扫测/旁证/改动集
#   四件；.py 两件没有多流比较，纳入只会被噪声淹）。清单由 ${#SUSE[@]} 现计，不写死（坑 648①）。
SUSE=( step200.sh close200.sh art200.sh snap200.sh teeth200a.sh order191.sh sweep200.sh canary200.sh probe200.sh chglist.sh )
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
NSIX=$(printf '%s\n' "$NSCAN" | sed -nE 's/^ *NSHIT ([^:]+):.*/\1/p' | grep -cE '^(step200|close200|art200|snap200|teeth200a|order191|sweep200|canary200|probe200|chglist)\.sh$')
NSCANN=$(printf '%s\n' "$NSCAN" | sed -nE 's/^NSCAN ([0-9]+)$/\1/p' | tail -1)
[ -n "${NSCANN:-}" ] || die "坑 691 扫描器没印出总数行（尺=整行锚定抽 NSCAN）⇒ 该腿没跑，不许记 0（坑 536/648②）"
[ "$NSCANN" = "$(printf '%s\n' "$NSCAN" | grep -c '^  NSHIT ')" ] \
  || die "坑 691 扫描器自相矛盾：总数 $NSCANN ≠ 命中行实计 $(printf '%s\n' "$NSCAN" | grep -c '^  NSHIT ')（坑 648②）"
[ "${NSIX:-0}" = 0 ] || die "本批十件链里有 here-string 占 comm/join/diff 操作数位的形（实测 $NSIX 条）：$(printf '%s\n' "$NSCAN" | grep '^  NSHIT ' | grep -E 'step200|close200|art200|snap200|teeth200a|order191|sweep200|probe200|chglist' | tr '\n' '|')（尺=括号深度+引号态同层判定，坑 691）"
SLEG=$(printf '%s\n' "$NSCAN" | grep '^  NSHIT ' | sed -E 's/^ *NSHIT ([^:]+):.*/\1/' | LC_ALL=C sort -u | tr '\n' ' ')
say "  开局文本哨兵（坑 691/619）：正证腿 rc≠0 在位｜十件链（点名 $SNSCANN_FILES 件，清单 ${#SUSE[@]} 件现计）命中 0｜全 gate 目录残留 $NSCANN 条 [$SLEG]（历史件带病另账，本腿不 die）"
# 字面反引号哨兵（坑 619）：文本类哨兵必须排在链尾实跑**之前**先单跑（批 190 立的口径）。
#   两件事分开判（坑 648②）：
#   ① 代码位（剥注释后）才是真危险面——双引号里的反引号是命令替换，红因分支会自己跑一条假命令 ⇒ 必须 0；
#   ② 注释位是这批链件头注的行内引号文风（step200/art200/teeth200a/canary200 现取共数十处），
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
[ -s "$G/close200.sh" ] || die "本腿台架件不在盘或零字节：$G/close200.sh（坑 536：读不到要说，不许记 0）"
[ -s "$GG/close200.sh" ] || die "仓内侧件不在盘或零字节：$GG/close200.sh（坑 536）⇒ 两侧同字节这条还没跑，先别说洗过了"
ownbt=$(grep -o "$BT" "$G/close200.sh" | grep -c . || true)
cbtk=$(grep -o "$BT" "$GG/close200.sh" | grep -c . || true)
[ "$ownbt" = 0 ] || die "本腿台架件 close200.sh 带 $ownbt 处字面反引号（注释位也算，尺=grep -o 出现次数现计）⇒ 新件不许用历史文风（坑 619）"
[ "$cbtk" = 0 ] || die "仓内侧 close200.sh 带 $cbtk 处字面反引号（尺=grep -o 出现次数现计，坑 619）⇒ 台架与仓内有一侧没洗"
say "  反引号哨兵（坑 619，态机剥注释 + 双向自证 $BTKSELF）：仓内链件 $BTKN 件代码位 $BTKCODE（须 0）、注释位 $BTKCOMM 处只回显（历史文风，逐件记挂账不 die）；本腿台架与仓内两件全文 0（现取 $ownbt/$cbtk）"

FACES0=${FACES0:-$O/faces.pre199.txt}; FACES1=${FACES1:-$O/faces.pre200.txt}

# ---- 判定行模板 + 槽位表 + 样板 + 抽取尺：四侧同数，开局先往返自校（坑 662/672/692/711/713）----
# 形制取自 step200.sh（批 196 的最新单表形），**不继承 close198 的缺陷**：close198 没有 SPECS ⇒
#   jlint 报「SPECS=缺 DJ=41」（挂账 #208）。本件必须 JLINT OK，且守卫③ 把这条静态账接进开局。
# 批 197 重排：段数 15、槽数 82、抽取尺 14 把（**首段是标题段、没有槽** ⇒ 尺数＝段数−1，
#   下面那条 PRULN↔NSEGD 的锚随之改；照抄母本的「尺数＝段数」会在本批恒红，坑 646 的反面）。
#   段内槽数一律 ≤9：sed 的替换段只认 \1..\9，第 10 组起被当字面量（坑 669）⇒ 九面那段恰 9 槽是上限形。
#   模板里的**分隔符一律用全角**（／ ＋）：ASCII 斜杠在 sed 的 s/// 里要反斜杠转义，漏一处就是把整条尺打断。
JTMPL='CLOSE200: OK 假服务端面 200A 入树已自证（产品面 src 零字节 ＋ 面树新增 1 张面／注册 1 件 ＋ 台架链件）｜改动集现取 %s 件（仓内 %s ＋ 面树 %s 去重同数）交付件点名 %s／%s 齐 src 侧实测 %s 件（主张 0）｜step200 反抽 %s 段、再算撞平 %s 把、jlint 静态账 %s 件 OK｜三账 %s／%s／%s，tunnel 零动 %s 行 %s｜九面 sha 八旧 %s／%s／%s／%s／%s／%s／%s／%s ＋ 200A %s｜新面 200A 执行态 %s 条 分组 %s 行数 %s 面判据全集 %s 条｜九臂单命名空间 面臂 %s 尺臂 %s 逐臂 %s 合计 %s 越界 %s 零红 %s／%s｜出处闸 扫测 %s／%s 缺痕 %s 跨拓扑 %s＋%s 驱动 %s｜旁证 T8 %s＋%s canary C 红 %s probe 两管线 %s／%s｜teeth 臂 %s 有行 %s DEAD %s 红 %s 零红 %s 无牙 %s 恒等式 %s 互异 %s 基数 %s｜order191 锚 %s 臂账 %s／%s／%s 牙串 %s 条 %s 台架==仓内对拍 %s 件｜全量三轮 %s／轮 fail=0（基数 %s＋净增 %s）｜起点盘 tree199 %s 条漂离 %s＝集内 %s＋例外归因 %s、未登记 %s、新盘 tree200 %s 条（%s）面树盘 %s｜工件态 %s %s 枚 旧锚 %s 新锚 %s｜基线不重定 %s 键 非豁免漂 %s 缺覆盖 %s lines %s 环境漂 %s NC 腿 %s'
jbuild(){ printf "$JTMPL" "$@"; }
# 字符类一律 ASCII（坑 664/676d）：本腿 export LC_ALL=C，全角排除类是按**字节**取补的，
#   「（」本身含 0xEF ⇒ 写成 [^｜] 会把尺子变成永不命中的死尺。段界一律用整串字面锚 + 值形枚举。
H='CLOSE200: OK 假服务端面 200A 入树已自证（产品面 src 零字节 ＋ 面树新增 1 张面／注册 1 件 ＋ 台架链件）'
P1='s/^'"$H"'｜改动集现取 ([0-9]+) 件（仓内 ([0-9]+) ＋ 面树 ([0-9]+) 去重同数）交付件点名 ([0-9]+)／([0-9]+) 齐 src 侧实测 ([0-9]+) 件（主张 0）｜.*/\1 \2 \3 \4 \5 \6/p'
P2='s/^.*｜step200 反抽 ([0-9]+) 段、再算撞平 ([0-9]+) 把、jlint 静态账 ([0-9]+) 件 OK｜.*/\1 \2 \3/p'
P3='s/^.*｜三账 ([0-9]+)／([0-9]+)／([0-9]+)，tunnel 零动 ([0-9]+) 行 ([0-9a-f]{12})｜.*/\1 \2 \3 \4 \5/p'
P4='s/^.*｜九面 sha 八旧 ([0-9a-f]{12})／([0-9a-f]{12})／([0-9a-f]{12})／([0-9a-f]{12})／([0-9a-f]{12})／([0-9a-f]{12})／([0-9a-f]{12})／([0-9a-f]{12}) ＋ 200A ([0-9a-f]{12})｜.*/\1 \2 \3 \4 \5 \6 \7 \8 \9/p'
P5='s/^.*｜新面 200A 执行态 ([0-9]+) 条 分组 ([0-9\/]+) 行数 ([0-9]+) 面判据全集 ([0-9]+) 条｜.*/\1 \2 \3 \4/p'
P6='s/^.*｜九臂单命名空间 面臂 ([0-9]+) 尺臂 ([0-9]+) 逐臂 ([0-9\/]+) 合计 ([0-9]+) 越界 ([0-9]+) 零红 ([0-9]+)／([0-9]+)｜.*/\1 \2 \3 \4 \5 \6 \7/p'
P7='s/^.*｜出处闸 扫测 ([0-9]+)／([0-9]+) 缺痕 ([0-9]+) 跨拓扑 ([0-9]+)＋([0-9]+) 驱动 ([0-9]+)｜.*/\1 \2 \3 \4 \5 \6/p'
P8='s/^.*｜旁证 T8 ([0-9]+)＋([0-9]+) canary C 红 ([0-9]+) probe 两管线 ([0-9]+)／([0-9]+)｜.*/\1 \2 \3 \4 \5/p'
P9='s/^.*｜teeth 臂 ([0-9]+) 有行 ([0-9]+) DEAD ([0-9]+) 红 ([0-9]+) 零红 ([0-9]+) 无牙 ([0-9]+) 恒等式 ([0-9]+) 互异 ([0-9]+) 基数 ([0-9]+)｜.*/\1 \2 \3 \4 \5 \6 \7 \8 \9/p'
P10='s/^.*｜order191 锚 ([0-9]+) 臂账 ([0-9]+)／([0-9]+)／([0-9]+) 牙串 ([0-9]+) 条 ([0-9a-f]{12}) 台架==仓内对拍 ([0-9]+) 件｜.*/\1 \2 \3 \4 \5 \6 \7/p'
P11='s/^.*｜全量三轮 ([0-9]+)／轮 fail=0（基数 ([0-9]+)＋净增 ([0-9]+)）｜.*/\1 \2 \3/p'
P12='s/^.*｜起点盘 tree199 ([0-9]+) 条漂离 ([0-9]+)＝集内 ([0-9]+)＋例外归因 ([0-9]+)、未登记 ([0-9]+)、新盘 tree200 ([0-9]+) 条（(新建固化|SAME)）面树盘 ([0-9]+\/[0-9]+)｜.*/\1 \2 \3 \4 \5 \6 \7 \8/p'
P13='s/^.*｜工件态 (pre|post) ([0-9]+) 枚 旧锚 ([0-9a-f]{12}) 新锚 (未换|[0-9a-f]{12})｜.*/\1 \2 \3 \4/p'
P14='s/^.*｜基线不重定 ([0-9]+) 键 非豁免漂 ([0-9]+) 缺覆盖 ([0-9]+) lines ([0-9]+) 环境漂 ([0-9]+) NC 腿 ([0-9]+)$/\1 \2 \3 \4 \5 \6/p'
# 反抽尺形指纹：pshape 把 14 把尺逐件取 sha6 串起来。开局按一次、终局打印前再按一次——
#   中间任何一节重新赋值 P1..P14（同名覆写是坑 662 的一个分支）都会在终局当场红，而不是伪装成"模板脱钩"。
pshape(){ local _q s=""; for _q in P1 P2 P3 P4 P5 P6 P7 P8 P9 P10 P11 P12 P13 P14; do
            s="$s$(printf '%s' "${!_q}" | sha256sum | cut -c1-6)."; done; printf '%s' "$s"; }
PSHA0=$(pshape)
jextract(){ local L=$1
  { sed -nE "$P1" <<<"$L"; sed -nE "$P2" <<<"$L"; sed -nE "$P3" <<<"$L"; sed -nE "$P4" <<<"$L"
    sed -nE "$P5" <<<"$L"; sed -nE "$P6" <<<"$L"; sed -nE "$P7" <<<"$L"; sed -nE "$P8" <<<"$L"
    sed -nE "$P9" <<<"$L"; sed -nE "$P10" <<<"$L"; sed -nE "$P11" <<<"$L"; sed -nE "$P12" <<<"$L"
    sed -nE "$P13" <<<"$L"; sed -nE "$P14" <<<"$L"; } | tr '\n' ' ' | sed 's/ *$//'
}
# 槽位表：一张表同时给变量名与类型，顺序就是 JTMPL 的 %s 顺序（坑 692）。
# 类型码：d=纯数字 h=sha256 前 12 c=提交界 7 位 p=路径 k=逗号键名 g=斜杠分组串 s=非空串
#   批 197 删掉的旧槽：VSN／NPSPFIX（本批**无源形尺**，那条越界尺没有第二个命名空间可对）、
#   BLIND_*（母本那格吃 vshape 的盲区计数）。加进来的新槽：§2b 的出处闸与旁证、§3 的 teeth 六桶、
#   §8 的基线不重定六槽。
SPECS=(
  CNCHG:d CVRF:d CVFV:d CDN:d CDA:d CSRC:d
  JSEG:d JREC:d JJL:d
  LOCK:d TLOCK:d LD:d TLINES:d TSHA:h
  F1:h F2:h F3:h F4:h F5:h F6:h F7:h F8:h F200:h
  NFACE:d GRP:g FLINES:d NNAMES:d
  NFA:d NSA:d RSTR:g NTOTRED:d NPFIX:d NZERO:d ZDECL:d
  NCOV:d NCOVN:d NMISS:d NCMP:d NCMPD:d NDRVOK:d
  T8M:d T8V:d CNRED:d XP1:d XP2:d
  TN:d TNRES:d TNDEAD:d TNRED:d TNZERO:d TNNOTE:d NIDOK:d TUP:d TIDN:d
  ORD:d ON:d OP:d OF:d TEN:d TESHA:h NPAIR:d
  FULL:d BASEF:d PLUSN:d
  M0:d NDR:d NDRIN:d NATTR:d NOFF:d M1:d M1ST:s NFP:g
  ARTST:s ARTN:d ARTOLD:h ARTNEW:s
  BK:d BDRIFT:d BCOV:d BLINES:d BENV:d BNC:d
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
# 样板 82 词元＝模板 %s 位数：数值槽给递增数，hex 槽用真锚（形要对得上 [0-9a-f]{12}），
#   斜杠串槽用真分组形（组数与臂数与母本同宽），尾两段的词形槽按值形枚举（新建固化|SAME、pre|post、未换|12hex）。
DJ=(2 3 4 5 6 7
    8 9 10
    11 12 13 14 581983240380
    aff532c3dbb6 59634405ec69 756aa1daa8a8 63851cb005cf 5f0768c231d8 d637fd3fa2b2 190bdca829a4 44edfbc19d5d f070c70eca56
    15 3/5/4/3/4/4 16 17
    18 19 5/1/0/3/1/1/1/20/0 20 21 22 23
    24 25 26 27 28 29
    30 31 32 33 34
    35 36 37 38 39 40 41 42 43
    44 45 46 47 48 c180609b2f4e 49
    50 51 52
    53 54 55 56 57 58 新建固化 139/140
    pre 59 4409a64e3457 未换
    60 61 62 63 64 65)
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
[ "$NSEGD" = 15 ] || die "样板段数实测 $NSEGD ≠ 15（尺=awk -F'｜' NF）⇒ 段数锚与判定行结构脱钩（坑 648②）"
[ "$(printf '%s' "$JTMPL" | grep -o '｜' | wc -l)" = "$((NSEGD - 1))" ] || die "模板分隔符数与样板段数不吻合（尺=grep -o 计数，不是 grep -c 行数）（坑 648②）"
read -r -a DSAMP <<<"$DGOT"
tcheck DSAMP "样板行反抽" || die "槽位表在样板上不成立 ⇒ 表与抽取尺有一侧坏了，本腿不配开跑（坑 672/692）"
# 逐尺词元数自校：只断"恰一行"不够，少捕一槽时 read 会把后面的槽整体左移（坑 711）。
PSLOTS="P1:6 P2:3 P3:5 P4:9 P5:4 P6:7 P7:6 P8:5 P9:9 P10:7 P11:3 P12:8 P13:4 P14:6"
PSUM=0; PRULN=0
for pair in $PSLOTS; do
  _p=${pair%%:*}; _w=${pair##*:}
  eval "_txt=\$$_p"
  [ -n "${_txt:-}" ] || die "抽取尺 $_p 没定义（坑 536）"
  _g=$(printf '%s' "$_txt" | grep -oE '\\[1-9]$|\\[1-9][^0-9]' | tr -d '\\' | grep -v '^ *$' | LC_ALL=C sort -n -u | grep -c .)
  [ "$_g" = "$_w" ] || die "抽取尺 $_p 的替换段组号实测 $_g 个 ≠ 声明 $_w 槽（尺=组号去重现取）⇒ 尺与槽位表不同源（坑 711/648②）"
  [ "$_g" -le 9 ] || die "抽取尺 $_p 捕获组 $_g > 9 ⇒ 第 10 组起被 sed 当字面量（坑 669）"
  PSUM=$((PSUM + _w)); PRULN=$((PRULN + 1))
done
[ "$PSUM" = "$NDJ" ] || die "$PRULN 把抽取尺合计槽数 $PSUM ≠ 模板槽数 $NDJ（尺=逐尺现取相加）⇒ 有槽反抽不到＝假白名单（坑 672）"
# 首段是标题段（没有槽）⇒ 抽取尺把数 = 段数 − 1。母本写的是「＝段数」，那是因为它首段带了 5 个槽；
#   照抄到本批就是恒红的锚错位（坑 646 的反面：尺子比被测件先坏）。
[ "$PRULN" = "$((NSEGD - 1))" ] || die "抽取尺把数 $PRULN ≠ 判定行段数−1（$NSEGD−1）⇒ 有段没配尺，或标题段被算进账（坑 672/648①）"
say "落点 O=$O LOG=$LOG 前缀=$EXPECT RID=$RID 起点=$BASE 仓=$REPO 面树=$VFACEROOT｜判定行四侧同数 $NPCT/$NSPC/$NDJ/$PSUM 通过（$NSEGD 段、$PRULN 把尺，坑 672/692/711）"

# ---- 九臂红集合的现盘尺（批 197 分型：teeth200a **只有面臂**，本批不存在源形尺臂）----
#   同一份 .red、两个对照侧（上游腿判定行 / 驱动脚本文本声明），所以不是同源自证（坑 668）。
#   批 196 的臂表是"5 面臂 + 6 尺臂"两个命名空间；批 197 九臂的红名**全部**落在
#   $FACE200 的 check("s200/…") 字面量里 ⇒ 尺臂侧不是"零臂"而是**结构上不存在**。照抄批 196 的
#   臂表会造出一条恒绿的命名空间闸（没有尺臂行，那个循环压根没有落点，坑 711 同族），
#   所以 NSA 必须**现取**并与锚 0 撞等值——"没数出来"与"数出来是 0"是两回事。
FACE_ARMS=${CLOSE200_FACE_ARMS:-'T1_dead_verify T2_dead_pin T3_dead_cursor_bound T4_dead_reply_guard T5_dead_kexinit_guard T6_dead_kex_pick T7_dead_auth_fail T8_face_padlen T9_comment_decoy'}
SHAPE_ARMS=${CLOSE200_SHAPE_ARMS:-''}
# dn ＝ dead-or-noteeth（坑 735）：T3 的 DEAD 成因是**分配行为**（判界一废即按对端长度分配），
#   落 OOM 还是"绕过 :642 后全绿"取决于运行期内存态势 ⇒ 期望值来自真机噪声（坑 658），钉不住。
#   本腿对它只钉一条可复现主张：**绝不允许红 ≥ 1**（红了就说明 200A 对判界有牙，记录件的盲区口径要改写）。
DN_ARMS=${CLOSE200_DN_ARMS:-'T3_dead_cursor_bound'}
DECOY_ARMS=${CLOSE200_DECOY_ARMS:-'T9_comment_decoy'}
ARMS_ALL="$FACE_ARMS $SHAPE_ARMS"
RSTR=""; NTOT_RED=0; ZARM=""; NZERO=0; DEADARM=""; NDEADARM=0; DNBAD=""
NFA=$(printf '%s\n' $FACE_ARMS | grep -c .); NSA=$(printf '%s\n' $SHAPE_ARMS | grep -c .)
NAA=$(printf '%s\n' $ARMS_ALL | grep -c .)
NDN=$(printf '%s\n' $DN_ARMS | grep -c .); NDEN=$(printf '%s\n' $DECOY_ARMS | grep -c .)
[ "$((NFA + NSA))" = "$NAA" ] || die "臂表自相矛盾：面臂 $NFA ＋ 尺臂 $NSA ≠ 全集 $NAA（尺=三串各自 grep -c .）⇒ 有臂同时落在两侧或漏侧（坑 648②）"
[ "$NAA" = "$TEETH_N" ] || die "臂表实测 $NAA 条 ≠ 锚 \$TEETH_N=$TEETH_N ⇒ 上游多跑/少跑了一臂而判定行没跟上（坑 648①）"
#   对照侧必须是臂数锚 $TEETH_N（它在 §teeth 三处各自撞驱动臂表 / 态行 / 判定行，是独立侧），不是第二个写死数：
#   首版这里写死 8，那口径是"8 条注入臂"而漏了诱饵臂 T9 也在面命名空间里 ⇒ 与 §0 默认 FACE_ARMS 的九臂自相矛盾，
#   close 首跑当场 FATAL（坑 648① 的写死数族，本批又中一次）。
[ "$NFA" = "$((TEETH_N - NSA))" ] || die "面臂数实测 $NFA ≠ 臂数锚 $TEETH_N 减尺臂 $NSA（批 197 九臂全落面件，诱饵臂 T9 也在面侧）⇒ 臂表被回填成批 196 的两命名空间形（尺=现取串数 × 锚 $TEETH_N 另由驱动臂表/态行/判定行三处独立撞）"
[ "$NSA" = "$NSA_WANT" ] || die "尺臂数实测 $NSA ≠ 锚 $NSA_WANT（本批**无源形尺**）⇒ 多出来的尺臂名没有落点，§2 的命名空间闸会空转（坑 711）"
[ "$NDN" = 1 ] || die "dn 臂数实测 $NDN ≠ 1（T3_dead_cursor_bound 一条）⇒ 零红分母换了（坑 648①）"
[ "$NDEN" = "$DECOY_N" ] || die "诱饵臂数实测 $NDEN ≠ 锚 $DECOY_N ⇒ 注释诱饵没登记，「绿必须带牙」这条闸断了（坑 489）"
# dn 与诱饵必须是**不同的臂**：同一条臂既算诱饵又算 dn，"零红臂数＝诱饵＋dn"这条闭合式就失去信息（两臂其实是一条）。
DNX=$(comm -12 <(printf '%s\n' $DN_ARMS | LC_ALL=C sort) <(printf '%s\n' $DECOY_ARMS | LC_ALL=C sort) | grep -c . || true)
[ "$DNX" = 0 ] || die "dn 名单与诱饵名单有交集（实测 $DNX 条，尺=comm -12 于两份 sort 后名单）⇒ 零红账双计（坑 648②/660）"
for _a in $ARMS_ALL; do
  # 存在性检查必须在**函数调用之外**做：die 在 $(…) 里只退子 shell，父进程拿到一句中文串，
  #   下一句算术直接炸成"语法错"⇒ 红因被伪装成尺子坏了（批 194 沙箱实测）。
  # 诱饵臂与 DEAD 臂的合法读数是"零行"（文件在、内容为空）⇒ 用 -e 而不是 -s；零行由下面现印，不当缺件。
  [ -e "$O/teeth200a.$_a.red" ] || die "缺 $O/teeth200a.$_a.red（坑 536）⇒ 臂 $_a 没有读数，红集合尺断了，不许记零红（反证腿此刻还在跑就收盘，本腿不替它记绿）"
  _n=$(grep -c . "$O/teeth200a.$_a.red")
  case "$_n" in ''|*[!0-9]*) die "臂 $_a 的红条数 [$_n] 非纯数字（尺=grep -c .）⇒ 计数尺坏了（坑 646)";; esac
  RSTR="${RSTR:+$RSTR/}$_n"; NTOT_RED=$((NTOT_RED + _n))
  [ "$_n" = 0 ] && { NZERO=$((NZERO + 1)); ZARM="$ZARM $_a"; }
  # .dead 痕（teeth200a 对无 RESULT 行的臂写"尾三行竖线串"）：**只有登记为 dn 的臂**允许留下非空 .dead。
  #   别的臂 DEAD 是"跑崩了而名单没登记"，把它折进零红就是假绿（坑 734 的三态口径）。
  if [ -s "$O/teeth200a.$_a.dead" ]; then
    NDEADARM=$((NDEADARM + 1)); DEADARM="$DEADARM $_a"
    case " $DN_ARMS " in *" $_a "*) : ;; *) DNBAD="$DNBAD $_a(DEAD而未登记dn)";; esac
  fi
done
# dn 臂的两半读数都必须零红；非 dn、非诱饵的臂必须红 ≥ 1（否则那条臂没牙，静默过关）。
for _a in $DN_ARMS; do
  _n=$(grep -c . "$O/teeth200a.$_a.red")
  [ "$_n" = 0 ] || DNBAD="$DNBAD $_a(dn臂实测红$_n条⇒200A对判界有牙，记录件§七的盲区口径要改写而不是静默放行)"
done
NOTEETH=""
for _a in $ARMS_ALL; do
  case " $DN_ARMS $DECOY_ARMS " in *" $_a "*) continue ;; esac
  _n=$(grep -c . "$O/teeth200a.$_a.red")
  [ "$_n" -ge 1 ] || NOTEETH="$NOTEETH $_a"
done
NNOTE=$(printf '%s\n' "${NOTEETH# }" | grep -c .)
[ "$NNOTE" = 0 ] || die "有 $NNOTE 条注入臂零红且未登记为 dn/诱饵（$NOTEETH）⇒ 该臂根本没咬住，反证腿在替面记假绿（坑 489/714）"
[ -z "$DNBAD" ] || miss="$miss dn 臂读数越界：$DNBAD（尺=.dead 非空 × .red 条数，两处独立现取）⇒ 三态口径与臂表脱钩（坑 734/735）"
# 逐臂串这把尺自己也要过形闸：前缀「N条=」粘在首个读数上、不是独立词元 ⇒ 先整串锚定证形，再剥前缀切分。
RDIG='^[0-9]+(/[0-9]+)*$'
[ "$(printf '%s' "$RSTR" | grep -cE "$RDIG")" = 1 ] || die "逐臂红条串 [$RSTR] 不合「数(/数)*」形（尺=整串锚定）⇒ 累加环里混进了非数字（坑 648②）"
[ "$(printf '%s' "$RSTR" | tr '/' '\n' | grep -c .)" = "$NAA" ] || die "逐臂串词元实计 $(printf '%s' "$RSTR" | tr '/' '\n' | grep -c .) ≠ 臂表 $NAA（尺=串内切分现计）⇒ 累加环漏臂（坑 648①）"
chknum NTOT_RED "$NTOT_RED"; chknum NZERO "$NZERO"; chknum NDEADARM "$NDEADARM"
ZSTR=""; for _z in $ZARM; do ZSTR="${ZSTR:+$ZSTR/}$_z"; done
# 零红账的闭合式（批 197 形）：NZERO ＝ 诱饵 $NDEN ＋ dn $NDN，且**集合双向相等**（多一条＝某真臂没牙，少一条＝诱饵被改成真臂）。
ZDECL=$((NDEN + NDN))
ZDIFF=""
for _z in $ZARM; do case " $DECOY_ARMS $DN_ARMS " in *" $_z "*) : ;; *) ZDIFF="$ZDIFF $_z(未声明却零红)";; esac; done
for _d in $DECOY_ARMS $DN_ARMS; do case " $ZARM " in *" $_d "*) : ;; *) ZDIFF="$ZDIFF $_d(声明零红却有红)";; esac; done
[ -z "$ZDIFF" ] || miss="$miss 零红臂集合与声明名单（诱饵 $DECOY_ARMS ／ dn $DN_ARMS）不符，差异：$ZDIFF（尺=双向包含判定）⇒ 某条真臂根本没咬住，或诱饵被改成了真臂（坑 638/714）"
[ "$NZERO" = "$ZDECL" ] || die "零红臂数现取 $NZERO ≠ 声明 $ZDECL（诱饵 $NDEN ＋ dn $NDN，尺=词元计数）⇒ 分母换了（坑 648①）"
NUNION=$(for _a in $ARMS_ALL; do cat "$O/teeth200a.$_a.red"; done | LC_ALL=C sort -u | grep -c .)
[ "$NUNION" -le "$NTOT_RED" ] || die "红名并集 $NUNION > 逐臂合计 $NTOT_RED（尺=grep -c × sort -u 两把计数）⇒ 计数尺坏了（坑 648②）"
# 并集这把尺只钉自己的界内恒等式（单臂最大 ≤ 并集 ≤ 逐臂合计）：它是**判据名去重数**，
#   与 teeth/step 判定行里"互异 N/N"（红集合两两不同的**臂数**）是两个量，拿一个撞另一个就是当批永红（坑 710）。
MAXARM=$(for _a in $ARMS_ALL; do grep -c . "$O/teeth200a.$_a.red"; done | LC_ALL=C sort -n | tail -1)
chknum MAXARM "$MAXARM"
[ "$NUNION" -ge "$MAXARM" ] || die "红名并集 $NUNION < 单臂最大红条 $MAXARM（尺=同名 .red 逐臂 grep -c × sort -n 取尾）⇒ 并集尺断了（坑 648②）"
# 并集上界另有第三把尺：红名只可能来自 200A 的判据全集（$WANT200 条），超出即"红名不在面里"（§2 逐条查落点）。
[ "$NUNION" -le "$WANT200" ] || die "红名并集 $NUNION > 面基数 $WANT200（尺=§0 的 check(\"$FPFX 现取）⇒ 有红名根本不是 200A 的判据（坑 700）"
say "  臂表现取：全集 $NAA 条（面臂 $NFA／尺臂 $NSA）｜逐臂红条 $RSTR｜合计 $NTOT_RED、并集 $NUNION（上界＝面基数 $WANT200）、单臂最大 $MAXARM｜零红臂 $NZERO 条 [$ZSTR]（声明 $ZDECL＝诱饵 $NDEN＋dn $NDN）｜DEAD 痕 $NDEADARM 件 [$DEADARM]"

miss=""

say "== 0) step200 判定行现取逐段反抽 + 本腿独立再算撞平（拿日志自比不算证据，坑 668）=="
SL=$O/step200.log
[ -s "$SL" ] || die "缺 $SL 或零字节（坑 536）⇒ 入树腿没跑，本腿没有对象"
nAB=$(grep -cE '^STEP200 ABORT' "$SL"); [ "$nAB" = 0 ] || die "step200.log 含 ABORT 痕 $nAB 行 ⇒ 前置未齐就没跑全量，本腿不得替它记绿（坑 499）"
nOKs=$(grep -cE '^STEP200: OK ' "$SL"); [ "$nOKs" = 1 ] || miss="$miss step200 判定行命中 $nOKs ≠ 1（坑 561）"
nNLs=$(grep -cE '^STEP200: NEEDS-LOOK' "$SL"); [ "$nNLs" = 0 ] || miss="$miss step200.log 含 NEEDS-LOOK 兜底痕 $nNLs 行 ⇒ 与判定行并存，作废（坑 561）"
nSelf=$(grep -cE '^\[SELFTEST\]' "$SL"); [ "$nSelf" = 0 ] || miss="$miss step200.log 行首 SELFTEST 标记 $nSelf 行（坑 489/659）"
S0L0=$(sed -nE 's/^落点 O=([^ ]+) .*/\1/p' "$SL" | head -1)
[ "$S0L0" = "$O" ] || die "step200.log 落点 [$S0L0] ≠ 本腿 \$O [$O]（尺=整行锚定 + 等值）⇒ 沙箱痕不作正式证据（坑 656/660）"
SJ=$(grep -m1 '^STEP200: OK ' "$SL"); SJLINE=$(printf '%s\n' "$SJ")
NSEGJ=$(awk -F'｜' '{print NF}' <<<"$SJ"); chknum NSEGJ "$NSEGJ"
# 段数尺钉上游**自己首行的往返自校串**（它声明"段数 A/B"）：A==B 证它自校自洽，NSEGJ==A 证它的判定行
#   与它自己的模板同形。出处是 step200.log，与本腿模板无关（拿本腿段数量上游是伪耦合，坑 676c）。
SELT=$(sed -nE 's/.*（段数 ([0-9]+)\/([0-9]+)、.*/\1 \2/p' "$SL" | head -1)
[ -n "$SELT" ] || die "step200.log 里抽不出自校声明的「段数 A/B」（尺=sed 行内锚，首行实测 [$(cslice "$(head -1 "$SL")" 70)]）⇒ 上游腿的自校串形变了，先怀疑尺（坑 653）"
read -r SA SB <<<"$SELT"
[ "$SA" = "$SB" ] || die "step200 自校声明段数 $SA/$SB 两侧不等（尺=同一行反向抽取）⇒ 它自己的段锚就不自洽（坑 648②）"
[ "$NSEGJ" = "$SA" ] || die "step200 判定行实测段数 $NSEGJ ≠ 它自校声明的 $SA（坑 646）"
# 十七把反抽尺**逐字抄自 step200 的 P0..P15**（它就是上游判定行的权威形制）：上游改了文案而这里没跟着改
#   ⇒ 抽取落空当场红（抽取式与实印形状脱钩，坑 648②/653）；两处一起改则靠 §0 的"与本腿现算互撞"托底。
#   **本批改名 SP0..SP15**：它们与本腿自己的反抽尺 P1..P14 撞名，而 bash 是全文件作用域——§0 的后定义
#   把开局那把尺整体覆写，于是开局干跑（早于覆写）恒绿、终局 jextract 拿的却是**上游判定行的尺**，
#   14 把尺全数落空 ⇒ 反抽 0 词元（坑 753）。名字分开是止血，下面的 $PSHA0 形指纹是防复发。
#   字符类只放 ASCII（坑 739）：全角括号／斜杠／分号一律做字面量匹配，绝不写进取补类。
SP0='s/^STEP200: OK 改动集现取 ([0-9]+) 件（src 恰 ([0-9]+) 件，提交界 ([0-9a-f]{7})／未提交 ([0-9]+) 条）｜.*/\1 \2 \3 \4/p'
SP1='s/^.*｜chglist 单一出处 SAME（盘上 ([0-9]+) 件＝现算 ([0-9]+) 件 起点盘 ([A-Za-z0-9_.-]+) 供 新增 ([0-9]+)／漂离 ([0-9]+)）｜属主闸 .*/\1 \2 \3 \4 \5/p'
SP2='s/^.*｜属主闸 在盘 ([0-9]+) 件非 zen:zen 实测 ([0-9]+) 件｜trap 闸 .*/\1 \2/p'
SP2B='s/^.*｜trap 闸 有网 ([0-9]+) 件 形尺过 ([0-9]+) 行 装载过 ([0-9]+) 行 牙 ([0-9]+\/[0-9]+)｜src .*/\1 \2 \3 \4/p'
SP3='s/^.*｜src 零字节三把尺 \+([0-9]+)\/-([0-9]+) 且 transport\/key\/ssh 现盘 ([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12}) 撞锚，lines ([0-9]+)->([0-9]+) 恒等｜.*/\1 \2 \3 \4 \5 \6 \7/p'
SP4='s/^.*｜基线漂键实测 ([0-9]+) 条（([A-Za-z0-9_,.-]+)）⊆ 白名单 ([0-9]+) 条，站点条数 ([0-9]+)->([0-9]+) 恒等｜三账 .*/\1 \2 \3 \4 \5/p'
SP5='s/^.*｜三账 ([0-9]+)\/([0-9]+)\/([0-9A-Za-z]+) 零动｜.*/\1 \2 \3/p'
SP6='s/^.*｜八面 sha 不换 ([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})｜.*/\1 \2 \3 \4 \5 \6 \7 \8/p'
SP7='s/^.*｜新面 200A ([0-9a-f]{12}) 执行态 ([0-9]+) 条 分组 ([0-9]+\/[0-9]+\/[0-9]+\/[0-9]+\/[0-9]+\/[0-9]+) 行数 ([0-9]+)｜.*/\1 \2 \3 \4/p'
SP8='s/^.*｜注册 冒烟 ([0-9]+) 调用点 ([0-9]+) main ([0-9]+)->([0-9]+) 行｜.*/\1 \2 \3 \4/p'
SP9='s/^.*｜面树 ([0-9]+) 件 时间尺漂动 ([0-9]+) 件 指纹新增 ([0-9]+) 改面 ([0-9]+) 两把尺都没抓到 ([0-9]+) 件 起点盘 ([0-9]+) 条 现盘 ([0-9]+) 条 对照 (SAME|新建固化)｜.*/\1 \2 \3 \4 \5 \6 \7 \8/p'
SP10='s/^.*｜order191 锚 ([0-9]+) 臂 实测 ([0-9]+)\/([0-9]+)\/([0-9]+) 两侧同字节，牙串 ([0-9]+) 条 ([0-9a-f]{12})｜.*/\1 \2 \3 \4 \5 \6/p'
SP11='s/^.*｜teeth200a ([0-9]+) 臂 有判定行 ([0-9]+) DEAD ([0-9]+) 红>=1 ([0-9]+) 诱饵零红 ([0-9]+) 无牙登记 ([0-9]+) 名单对撞 ([0-9]+) 臂 面基数 ([0-9]+) 恒等式 ([A-Za-z0-9]+) 互异.*/\1 \2 \3 \4 \5 \6 \7 \8 \9/p'
SP11B='s/^.*｜teeth200a [0-9]+ 臂 有判定行 [0-9]+ DEAD [0-9]+ 红>=1 [0-9]+ 诱饵零红 [0-9]+ 无牙登记 [0-9]+ 名单对撞 [0-9]+ 臂 面基数 [0-9]+ 恒等式 [A-Za-z0-9]+ 互异 ([0-9]+)\/([0-9]+) 还原 ([0-9a-f]{12})\/([0-9a-f]{12}) 复跑 ([A-Za-z0-9_/+-]+)｜canary .*/\1 \2 \3 \4 \5/p'
SP12='s/^.*｜canary C 臂红 ([0-9]+) got 带 X ([A-Za-z0-9]+) C2 态 ([A-Z]+)；probe200 两管线红 ([A-Za-z0-9]+)\/([A-Za-z0-9]+) 还原复跑 ([A-Za-z0-9]+)\/([A-Za-z0-9]+) ⇒ .*｜sweep200 .*/\1 \2 \3 \4 \5 \6 \7/p'
SP13='s/^.*｜sweep200 臂账实测 ([0-9]+) 臂 态分布 RED ([0-9]+) PASS ([0-9]+) DEAD ([0-9]+) 与入树同名 \.red 等值 ([0-9]+) 臂｜.*/\1 \2 \3 \4 \5/p'
SP14='s/^.*｜工件起点未漂 ([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})｜全量.*/\1 \2 \3/p'
SP15='s/^.*｜全量三轮 pass=([0-9]+)\/轮 fail=0（基数 ([0-9]+)\+净增 ([0-9]+)）$/\1 \2 \3/p'
# 槽序与 step200 SPECS 逐项同序（92 槽）：这里换小写名，是因为 close 侧还要放**自己**的 92 槽表（§9）。
QNAMES=(xNCHG xNSRC xBASE xUNCOM xCLN xCLNOW xPREF xPADD xPCHG xOWN xOWNBAD
        xTRAPF xTRAPK xTRAPR xTRAPT xADD xDEL xTR xTKEY xTSSH xLB xLN
        xKNT xKCSV xWL xSITE0 xSITE1 xLOCK xTLOCK xLD
        xF1 xF2 xF3 xF4 xF5 xF6 xF7 xF8 xSHA xNST xGRP xFL
        xSMOKE xCALL xMPRE xMNOW xVFILES xDRIFT xFXNEW xFXCHG xMISS xPREN xCURN xVST
        xORDN xON xOP xOF xTEN xTESHA xTNA xTNRES xTNDEAD xTNRED xTNZERO xTNNOTE xTNNAME xTWANT xTNIDE
        xTNPAIR xTNPAIRN xTSHT xTSHF xTROUT xCR xCXOK xC2ST xP1 xP2 xPR1 xPR2
        xSWN xSWRED xSWPASS xSWDEAD xSWHIT xAC xAL xAW xFULL xBFULL xPLUS)
NXQ=${#QNAMES[@]}
[ "$NXQ" = 92 ] || die "反抽槽名表实测 $NXQ ≠ 92（尺=数组长度）⇒ 抄 step200 SPECS 时掉了名（坑 692）"
XQ=$( { sed -nE "$SP0" <<<"$SJLINE"; sed -nE "$SP1" <<<"$SJLINE"; sed -nE "$SP2" <<<"$SJLINE"
        sed -nE "$SP2B" <<<"$SJLINE"; sed -nE "$SP3" <<<"$SJLINE"; sed -nE "$SP4" <<<"$SJLINE"
        sed -nE "$SP5" <<<"$SJLINE"; sed -nE "$SP6" <<<"$SJLINE"; sed -nE "$SP7" <<<"$SJLINE"
        sed -nE "$SP8" <<<"$SJLINE"; sed -nE "$SP9" <<<"$SJLINE"; sed -nE "$SP10" <<<"$SJLINE"
        sed -nE "$SP11" <<<"$SJLINE"; sed -nE "$SP11B" <<<"$SJLINE"; sed -nE "$SP12" <<<"$SJLINE"
        sed -nE "$SP13" <<<"$SJLINE"; sed -nE "$SP14" <<<"$SJLINE"; sed -nE "$SP15" <<<"$SJLINE"; } \
      | tr '\n' ' ' | sed 's/ *$//' )
XQT=( $XQ )
[ "${#XQT[@]}" = "$NXQ" ] || die "step200 判定行反抽实测 ${#XQT[@]} 词元 ≠ $NXQ 槽（尺=数组长度）⇒ 有一条 sed 没落点（坑 646/648②）"
i=0; for nm in "${QNAMES[@]}"; do printf -v "$nm" '%s' "${XQT[$i]}"; i=$((i + 1)); done
for pair in "SP0:4" "SP1:5" "SP2:2" "SP2B:4" "SP3:7" "SP4:5" "SP5:3" "SP6:8" "SP7:4" "SP8:4" "SP9:8" "SP10:6" \
            "SP11:9" "SP11B:5" "SP12:7" "SP13:5" "SP14:3" "SP15:3"; do
  _p=${pair%%:*}; _want=${pair##*:}
  _one=$(sed -nE "${!_p}" <<<"$SJLINE" | grep -c .)
  [ "$_one" = 1 ] || die "$_p 命中 $_one 行 ≠ 1（尺=整行锚定 sed -nE）⇒ 抽取式与实印形状脱钩（坑 648②/653）"
  _got=$(sed -nE "${!_p}" <<<"$SJLINE" | tail -1 | wc -w)
  [ "$_got" = "$_want" ] || die "$_p 词元实测 ${_got} ≠ 声明 ${_want}（尺=wc -w）⇒ 上游改了文案没同步抽尺：[$(sed -nE "${!_p}" <<<"$SJLINE" | tail -1)]"
done
# 逐槽验形：名表与类型表**都不手抄**，从 $G/step200.sh 的 SPECS 现取（坑 692 的根因正是手抄——
#   上一版 TYP 少抄 2 格并从第 51 槽起整体右移，launch3 实测「类型表 90 ≠ 槽名表 92」）。
#   类型码沿用 step200 口径：d 数字 / h sha12 / c 提交界 / g 斜杠分组 / s 非空串；未知码在下面
#   逐槽循环里 die ⇒ 驱动加了新类型码而 close 没跟上，不会静默放行（坑 646）。
#   异名表 ALIAS 是本批已知的事实（step200 用大写 XK*、close 侧改叫 xT*/xCR/xFULL/xBFULL 共 6 处，
#   即 #234 挂账），但它是**尺不是豁免**：逐位比对得到的差异处数必须恰等于表长，且每条都必须用上，
#   多一处少一处都红（否则改一次名就白拿一格，坑 528/638 同族）。
ALIAS=(xKEY:xTKEY xSSH:xTSSH xTNCOLL:xTNNAME xCRED:xCR xPASS:xFULL xFBASE:xBFULL)
aliasOf(){ local a; for a in "${ALIAS[@]}"; do [ "${a%%:*}" = "$1" ] && printf '%s' "${a#*:}" && return 0; done; printf '%s' "$1"; }
DSPEC=(); DTYP=()
while read -r _n _t; do DSPEC+=("$_n"); DTYP+=("$_t"); done \
  < <(sed -nE '/^SPECS=\(/,/^\)/p' "$G/step200.sh" | grep -oE '[A-Za-z_][A-Za-z0-9_]*:[a-z]+' | awk -F: '{print "x" substr($1,2), $2}')
[ "${#DSPEC[@]}" = "$NXQ" ] || die "从 $G/step200.sh 现取 SPECS 得 ${#DSPEC[@]} 槽 ≠ 本腿槽名表 $NXQ（尺=驱动节区现抽 × 数组长度）⇒ 驱动改了槽数没同步 close，反抽必错位（坑 692）"
NDIFF=0; USED=()
for ((i=0;i<NXQ;i++)); do
  if [ "${DSPEC[$i]}" != "${QNAMES[$i]}" ]; then
    NDIFF=$((NDIFF + 1))
    [ "$(aliasOf "${DSPEC[$i]}")" = "${QNAMES[$i]}" ] || die "槽名第 $((i + 1)) 位不匹配：驱动 [${DSPEC[$i]}] ↔ close [${QNAMES[$i]}]（尺=逐位对撞 + ALIAS 换算，表向为 驱动名:close 名）⇒ QNAMES 与 SPECS 脱钩（坑 692）"
    USED+=("${DSPEC[$i]}")
  fi
done
[ "$NDIFF" = "${#ALIAS[@]}" ] || die "逐位差异实测 $NDIFF 处 ≠ 异名表 ${#ALIAS[@]} 条（尺=比对计数 × 表长度，坑 648①）⇒ 有人在 close 侧悄悄改名或改回了名"
for a in "${ALIAS[@]}"; do
  hit=0; for u in "${USED[@]}"; do [ "$u" = "${a%%:*}" ] && hit=1; done
  [ "$hit" = 1 ] || die "异名表条目 [$a] 没对上任何差异位（尺= USED 现取集合）⇒ 表里留了过期条目＝白拿豁免（坑 528）"
done
TYP=( "${DTYP[@]}" )
[ "${#TYP[@]}" = "$NXQ" ] || die "类型表实测 ${#TYP[@]} ≠ 槽名表 $NXQ（尺=同源数组长度）（坑 692）"
BAD=""
for ((i=0;i<NXQ;i++)); do
  v=${XQT[$i]}; ty=${TYP[$i]}
  case $ty in
    d) [[ $v =~ ^[0-9]+$ ]] || BAD="$BAD ${QNAMES[$i]}=$v(须数字)";;
    h) [[ $v =~ ^[0-9a-f]{12}$ ]] || BAD="$BAD ${QNAMES[$i]}=$v(须 sha12)";;
    c) [[ $v =~ ^[0-9a-f]{7}$ ]] || BAD="$BAD ${QNAMES[$i]}=$v(须 7 位提交界)";;
    g) [[ $v =~ ^[0-9]+(/[0-9]+)+$ ]] || BAD="$BAD ${QNAMES[$i]}=$v(须斜杠分组)";;
    s) [ -n "$v" ] || BAD="$BAD ${QNAMES[$i]}=空";;
    *) die "未知类型码 [$ty]（槽 $((i + 1))）⇒ 类型表本身写坏（坑 646）";;
  esac
done
[ -z "$BAD" ] || die "step200 判定行逐槽验形红：$BAD（尺=TYP 表与槽名表同序正则）⇒ 段内错位，本腿不配替它背书（坑 646/692）"

# ---- 本腿独立再算（每条 rec 都要有一把**不读日志**的尺）----
LOCK_GOT=$(grep -rn --include='*.cj' -o '\.lock()' "$REPO/src" | wc -l)
TLOCK_GOT=$(grep -o '\.lock()' "$TUN" | wc -l)
TLINES_GOT=$(wc -l < "$TUN"); TSHA_GOT=$(hex12 "$TUN") || die "tunnel.cj sha12 取形失败"
FRL=$O/facts.200.json
[ -s "$FRL" ] || die "缺 $FRL（step200 §1b 应已采）⇒ facts 侧断了，lockdial/站点没有读数（坑 536）"
LD_GOT=$(python3 -c "import json;print(json.load(open('$FRL'))['lockdial_total'])" 2>/dev/null)
[ -n "${LD_GOT:-}" ] || die "从 $FRL 取不出 lockdial_total ⇒ §0 的复算断了（坑 536）"
SITE_GOT=$(python3 -c "import json;print(len(json.load(open('$FRL')).get('overreach_edges',[])))" 2>/dev/null)
NPUB_GOT=$(grep -c '^[[:space:]]*publishSnapshot(snap)$' "$TUN")
# 八张旧面 + 200A：本批主张旧面**一字不换**（src/verify 产品面零字节，只新增一张面）。
# 件名对照（批 196 立的第一次实跑教训，照抄词干会凑不出）：198A=t_hostkey198.cj、199A=t_cursor199.cj，
#   而 196A/197A 才叫 sshsess；本批新面是 t_sshwire200.cj（假服务端链路面，与 sshsess 两张不是一个东西）。
FACE_GOT=(); FNMISS=""
for pair in "t_realnest185.cj:$SHA185" "t_matchlock189.cj:$SHA189" "t_snapshot190.cj:$SHA190" \
            "t_delay195.cj:$SHA195" "t_sshsess196.cj:$SHA196" "t_sshsess197.cj:$SHA197" \
            "t_hostkey198.cj:$SHA198" "t_cursor199.cj:$SHA199"; do
  fn=${pair%%:*}; want=${pair##*:}
  fp=$(find "$VFACEROOT/src" -maxdepth 1 -name "$fn" | head -1)
  [ -n "$fp" ] && [ -s "$fp" ] || { FNMISS="$FNMISS $fn"; continue; }
  g=$(hex12 "$fp"); [ "$g" = "$want" ] || miss="$miss 旧面 $fn sha $g ≠ 锚 $want ⇒ 本批主张旧面零字节"
  FACE_GOT+=("$g")
done
[ "${#FACE_GOT[@]}" = 8 ] || die "旧面复算只凑出 ${#FACE_GOT[@]} 张（缺$FNMISS）⇒「sha 不换」这条没有被测对象（坑 536）"
SHA200_GOT=$(hex12 "$FACE200") || die "200A sha12 取形失败"
NOW_FACE=$SHA200_GOT          # 反证腿「还原 face」那枚的对照侧（§3 另撞 teeth 痕里的起点/还原两枚）
# 新面基数尺与面构造**同源**（坑 700）：200A 是手写 check 字面量 ⇒ 基数 = 对 $FACE200 现取
#   grep -c "check(\"s200/"；分组尺由**注释横幅定界**（与 step200 §1d、teeth200a 同口径，坑 640）。
N_STATIC=$(grep -c "check(\"$FPFX" "$FACE200")
N_HEADCHK=$(grep -cE "^check\(\"$FPFX" "$FACE200")
MEAS=$(awk -v pfx="check(\"$FPFX" 'index($0,"// ===== 组")>0{if(seen)printf "%d ",c; c=0; seen=1; next} index($0,pfx)>0{c++} END{if(seen)printf "%d\n",c}' "$FACE200")
GRP_GOT=$(printf '%s' "$MEAS" | tr -s ' ' '\n' | grep . | paste -sd/ -)
NGB=$(printf '%s\n' $MEAS | grep -c .)
SUMG=$(printf '%s\n' $MEAS | awk '{s+=$1} END{print s+0}')
[ "$NGB" = 6 ] || die "分组尺组数实测 $NGB ≠ 6（尺=横幅定界 awk）⇒ 面里横幅形变了（坑 653）"
[ "$SUMG" = "$N_STATIC" ] || die "分组尺不守恒：六组相加 $SUMG ≠ 基数 $N_STATIC（尺=同一 awk 的两级计数）⇒ 有判据落在横幅之外（坑 648②）"
[ "$N_HEADCHK" = 0 ] || die "行首（未缩进）check 字面量 $N_HEADCHK 条 ≠ 0 ⇒ 基数尺的缩进前提塌了（坑 640）"
# 横幅自称条数 ⇄ 横幅定界实数：逐组对撞（只对总数就允许「组二写 5 实 6、组三写 4 实 3」互相抵账）。
#   全角括号只能当**字面量**找（坑 739：LC_ALL=C 下把全角字符放进字符类是按字节取补，本批实测少抽两组）。
DECL=$(awk 'index($0,"// ===== 组")>0{ k=index($0,"（"); if(k==0){print "NA"; next} s=substr($0,k+3); if(match(s,/^[0-9]+/)) print substr(s,RSTART,RLENGTH); else print "NA" }' "$FACE200")
NDECL=$(printf '%s\n' "$DECL" | grep -c .)
DECSV=$(printf '%s\n' "$DECL" | paste -sd/ -)
[ "$NDECL" = 6 ] || die "横幅自称条数只抽出 $NDECL 组 ≠ 6 组（尺=awk 横幅定界 + 全角括号后首段数字）⇒ 横幅形变了，先怀疑尺（坑 653/739）"
case "$DECSV" in *NA*) die "某组横幅里抽不出自称条数（实测串 [$DECSV]）⇒ 文案形不是「（N 条」（坑 653）";; esac
[ "$DECSV" = "$GRP_GOT" ] && rec group_declare \
  || miss="$miss 分组尺两把不等：横幅自称 $DECSV ≠ 逐组实数 $GRP_GOT（尺=同一件面件的 awk 两级读法）⇒ 有判据挪了组没改文案（坑 648②）"
FLINES=$(wc -l < "$FACE200")
# 零动件三枚：本批 src 零字节 ⇒ transport/key/ssh 的行数与 sha 必须**逐字撞锚**（防"顺手改了 src"）。
NOW_KEY=$(hex12 "$REPO/$ZERO1") || die "现盘 key.cj sha12 取形失败"; KLINES=$(wc -l < "$REPO/$ZERO1")
NOW_SSH=$(hex12 "$REPO/$ZERO2") || die "现盘 ssh.cj sha12 取形失败"; SLINES=$(wc -l < "$REPO/$ZERO2")
NOW_TR=$(hex12 "$REPO/$TR1") || die "现盘 transport.cj sha12 取形失败"; TRLINES=$(wc -l < "$REPO/$TR1")
# 起点形来自 git（不依赖任何日志），且必须与现盘**同值**——这就是"src 零字节"的正面尺。
TR0_SHA=$(git -C "$REPO" show "$BASE:$TR1" | sha256sum | cut -c1-12)
TR0_LINES=$(git -C "$REPO" show "$BASE:$TR1" | wc -l)
NUMTR=$(git -C "$REPO" diff --numstat "$BASE" -- "$TR1")
NA=$(printf '%s\n' "${NUMTR:-0 0 $TR1}" | awk 'NR==1{print $1+0}'); ND=$(printf '%s\n' "${NUMTR:-0 0 $TR1}" | awk 'NR==1{print $2+0}')
[ -z "$NUMTR" ] && { NA=0; ND=0; }
LINES_GOT=$(find "$REPO/src" -name '*.cj' -print0 | xargs -0 cat | wc -l)
[ -s "$MAIN200" ] || die "缺 $MAIN200 或零字节（尺=-s）⇒ 注册三槽没有现算侧（坑 536）"
SMOKE_GOT=$(grep -cF 'VERIFY_ONLY") == "200A"' "$MAIN200")
CALL_GOT=$(grep -cF "    $MAIN_FN()" "$MAIN200")
DEF_GOT=$(grep -cF "    function $MAIN_FN" "$MAIN200")
MAIN_NOW_GOT=$(wc -l < "$MAIN200")
# 注册起点（批 196 收盘时的 main 行数）唯一痕出处是 step199.log 的「199A 账」行 ⇒ 另一条独立佐证
#   用 §6 起点盘：盘上 main.cj 那一行的 64 位 sha 必须 ≠ 现盘（证「本批确实改了注册」，且不依赖任何日志）。
S19LOG=${S19LOG:-$O/step199.log}
[ -s "$S19LOG" ] || die "缺批 196 痕 $S19LOG（尺=-s）⇒ main 起点行数没有独立出处（坑 536/638）"
M19L=$(grep -c '^  199A 账' "$S19LOG"); [ "$M19L" = 1 ] || die "批 196 痕的「199A 账」行实测 $M19L 条 ≠ 1（整行前缀锚定）⇒ 起点值多解（坑 648②）"
MAIN_PRE_LOG=$(sed -nE 's/^  199A 账.*｜main [0-9]+->([0-9]+) 行（起点由 step198.log 现取）$/\1/p' "$S19LOG")
[ "$(printf '%s\n' "$MAIN_PRE_LOG" | grep -c .)" = 1 ] \
  || die "从 step199.log 抽出的 main 起点行数非单值（实测 $(printf '%s\n' "$MAIN_PRE_LOG" | grep -c .) 条 值=[${MAIN_PRE_LOG}]）⇒ 捕获组没整行锚定或上游文案变了（坑 648②/653）"
MAN_MAIN_OLD=$(awk '$2 ~ /verify\/src\/main\.cj$/ {print $1}' "$MAN0" 2>/dev/null | head -1)
[ "${#MAN_MAIN_OLD}" = 64 ] || die "起点盘 $MAN0 里取不到 main.cj 的 64 位 sha（实测长度 ${#MAN_MAIN_OLD}）⇒ 注册「改过」的盘侧佐证断了（坑 536/646）"
MAN_MAIN_NOW=$(fsha "$MAIN200")
# chglist 单一出处（坑 649 根治件的第一次实战）：**盘上正文行数**由本腿现取，与 step 印的两个数三方对撞。
CHGL=${CHGL:-$O/chglist.step200.txt}
[ -s "$CHGL" ] || die "缺 $CHGL（step200 §0a 应由 chglist.sh 落盘）⇒ 改动集没有单一出处，close 只能重算＝两腿各量一件事（坑 649）"
CHGL_HEAD=$(grep -c '^# CHGLIST n=' "$CHGL"); [ "$CHGL_HEAD" = 1 ] || die "chglist 末行表头实测 $CHGL_HEAD 条 ≠ 1（尺=grep -c 行首锚）⇒ 出处件不是 chglist.sh 产的（坑 646）"
CHGL_BODY=$(grep -v '^#' "$CHGL"); XCHGLN=$(printf '%s\n' "$CHGL_BODY" | grep -c .)
CHGL_HDR=$(grep '^# CHGLIST n=' "$CHGL")
CHGL_N=$(sed -nE 's/^# CHGLIST n=([0-9]+) .*/\1/p' <<<"$CHGL_HDR")
# trap 装载尺（坑 738）：本腿独立数一遍"入树/驱动三件各有一网"，不吃 step 的读数。
#   口径与 step200 §0g 同形，但只到"形尺 + 函数在盘"两查（装载实测在 step 侧已跑，这里重复跑要起子进程，
#   且 step 的判定痕里那格若与本片尺不符会红——两侧同尺不同刻，正是坑 668 要的独立复读）。
TRAPRE="^[[:space:]]*trap '[A-Za-z_][A-Za-z0-9_]*' (EXIT|ERR)\$"
NTRAP_NET=0; NTRAP_FORM=0; TRAPMISS=""
for tf in "$G/probe200.sh" "$G/teeth200a.sh" "$G/step200.sh"; do
  [ -s "$tf" ] || die "trap 尺缺件 $tf（坑 536）⇒ 分母不完整"
  a=$(grep -cE "^[[:space:]]*trap ['\"]" "$tf"); f=0
  while IFS= read -r line; do
    printf '%s\n' "$line" | grep -qE "$TRAPRE" && f=$((f + 1))
  done < <(grep -E "^[[:space:]]*trap ['\"]" "$tf")
  [ "$a" = 1 ] || TRAPMISS="$TRAPMISS ${tf##*/}:$a 网"
  [ "$f" = 1 ] || TRAPMISS="$TRAPMISS ${tf##*/}:形尺 $f"
  fn=$(sed -nE "s/^[[:space:]]*trap '([A-Za-z_][A-Za-z0-9_]*)' (EXIT|ERR)\$/\1/p" "$tf" | tail -1)
  [ -n "$fn" ] && grep -qE "^${fn}\(\)" "$tf" || TRAPMISS="$TRAPMISS ${tf##*/}:函数缺定义"
  NTRAP_NET=$((NTRAP_NET + (a > 0 ? 1 : 0))); NTRAP_FORM=$((NTRAP_FORM + f))
done
[ -z "$TRAPMISS" ] || die "坑 738 独立复读红：$TRAPMISS（尺=本腿对入树/驱动三件各数 trap 行＋形尺＋函数定义）⇒ 半途退出会把注入留在产品树"
# 三件 .red 名单：sweep 与 teeth 的同名臂红集合必须**逐字节等值**（§2b 的出处闸，这里先取现盘存在性）。
SWEEPDIR=${SWEEPDIR:-/home/zen/cjtmp/stage200/sweep}
[ -s "$SWEEPDIR/sweep200.log" ] || die "缺扫测痕 $SWEEPDIR/sweep200.log（坑 536/737）⇒ teeth 名单没有实测出处"
nSlog=$(grep -cE '^SWEEP200: OK ' "$SWEEPDIR/sweep200.log"); [ "$nSlog" = 1 ] || miss="$miss 扫测判定行命中 $nSlog ≠ 1（坑 648②）"
SANCH=$(sed -nE 's/^起点 sha12 transport=([0-9a-f]{12}) .*/\1/p' "$SWEEPDIR/sweep200.log" | head -1)
[ "${#SANCH}" = 12 ] || die "扫测起点锚行抽不出 transport 的 sha12（实测 [$SANCH]）⇒ 空锚槽，那轮的「还原 cmp 全等」是空＝空恒真，读数作废（坑 737）"
[ "$SANCH" = "$WANT_TR_SHA" ] || die "扫测起点锚 $SANCH ≠ 本批锚 $WANT_TR_SHA ⇒ 那轮量的不是这份 transport.cj（坑 651）"

# ---- step 印的 92 槽 ⇄ 本腿现算，逐条撞平（拿日志自比不算证据）----
[ "$xBASE" = "$(git -C "$REPO" rev-parse --short=7 "$BASE")" ] && [ "$xNSRC" = 0 ] && rec commit_bound \
  || miss="$miss 提交界/src 件数：step200 印 ${xBASE:-空}／src ${xNSRC:-空} ≠ $BASE 的 short7／本批主张 **0 件**（尺=git rev-parse）⇒ 本批分型变了或锚抄错批（坑 637/651）"
# 槽义（坑 744 勘误后）：xNCHG＝step 侧双尺并集（git 仓内 ∪ 面树指纹），xCLN＝出处件末行自称，
#   xCLNOW＝step 侧同一把双尺的现算值。本腿再加一条独立通道 XCHGLN（剥表头后正文实数）⇒ 四方同值。
[ "$xCLN" = "$xCLNOW" ] && [ "$xCLN" = "$XCHGLN" ] && [ "$xCLNOW" = "$XCHGLN" ] && [ "$xNCHG" = "$xCLN" ] && rec chglist_single \
  || miss="$miss 改动集出处四方未同值：step 印 现取 ${xNCHG:-?}／出处件自称 ${xCLN:-?}＝双尺现算 ${xCLNOW:-?} / 本腿剥表头后实数 $XCHGLN（尺=sed 整行锚 × find/git 并集 × grep -vc '^#' 于 $CHGL）⇒ 出处件与判定行不同源（坑 649/648②/744）"
[ "$xPREF" = "$(basename "$FACES_PRE")" ] && rec chglist_prename \
  || miss="$miss chglist 起点盘名 step 印 [${xPREF:-空}] ≠ 本腿锚 [$(basename "$FACES_PRE")] ⇒ 盘差尺吃的是别的起点盘（坑 652）"
[ "$xMISS" = 0 ] && rec blind_ruler_zero \
  || miss="$miss 面树两把尺（mtime ∪ 盘差）都没抓到的件数 step 印 ${xMISS:-空} ≠ 0 ⇒ 有仓外面件被改了却没进改动集，改动集漏报（坑 736）"
[ "$xOWNBAD" = 0 ] && rec own_gate \
  || miss="$miss 属主闸：step200 印非 zen:zen ${xOWNBAD:-空} 件 ≠ 0 ⇒ root 属主件会让 cp -al 副本静默少件（坑 693）"
[ "$xTRAPF" = "$NTRAP_FORM" ] && [ "$xTRAPK" = "$NTRAP_FORM" ] && [ "$xTRAPR" = "$NTRAP_FORM" ] && [ "$xTRAPF" = 3 ] && rec trap_pair \
  || miss="$miss trap 装载：step 印 形尺 ${xTRAPF:-?}／装载 ${xTRAPK:-?}／总 ${xTRAPR:-?} vs 本腿独立数 网 $NTRAP_NET 形 $NTRAP_FORM（尺=同形正则于入树/驱动三件）⇒ 三数须同为 3（坑 738）"
[[ "$xTRAPT" =~ ^[0-9]+/[0-9]+$ ]] || miss="$miss trap 牙槽形不合 [$xTRAPT]（尺=正则 n/m，坑 646）"
[ "$xADD" = "$NA" ] && [ "$xDEL" = "$ND" ] && [ "$NA" = "$WANT_TR_ADD" ] && [ "$ND" = "$WANT_TR_DEL" ] && rec numstat_zero \
  || miss="$miss src 零字节：step 印 +${xADD:-?}/-${xDEL:-?} / 本腿 numstat +$NA/-$ND / 锚 +$WANT_TR_ADD/-$WANT_TR_DEL 三侧未同值（尺=git diff --numstat $BASE -- $TR1）⇒ 有 src 改动没登记（坑 637）"
[ "$xTR" = "$NOW_TR" ] && [ "$xTKEY" = "$NOW_KEY" ] && [ "$xTSSH" = "$NOW_SSH" ] \
  && [ "$xTR" = "$WANT_TR_SHA" ] && [ "$xTKEY" = "$WANT_KEY_SHA" ] && [ "$xTSSH" = "$WANT_SSH_SHA" ] && rec src3_anchor \
  || miss="$miss 三件现盘撞锚：step 印 ${xTR:-?}/${xTKEY:-?}/${xTSSH:-?} / 本腿现算 $NOW_TR/$NOW_KEY/$NOW_SSH / 锚 $WANT_TR_SHA/$WANT_KEY_SHA/$WANT_SSH_SHA（尺=sha256-12）"
[ "$xLB" = "$LINES_BASE0" ] && [ "$xLN" = "$LINES_GOT" ] && [ "$xLB" = "$xLN" ] && rec lines_identity \
  || miss="$miss lines 恒等：step 印 ${xLB:-?}->${xLN:-?} / 本腿 find 再算 $LINES_GOT / 锚 $LINES_BASE0 未闭合（本批 src 零字节 ⇒ 两侧必须同值）（坑 637/662）"
# 「src 零字节」的正面尺：git 侧 src 目录**列不出任何改动件**（不是"净额为 0"，而是"没有条目"）——
#   净额 0 允许 +5/-5 的对冲改动，那种改动会换 sha 而本腿前面的撞锚会红；两条尺一起吃才封住形（坑 637）。
SRC_TOUCH=$( { git -C "$REPO" diff --name-only "$BASE"..HEAD -- src; git -C "$REPO" status --porcelain -- src | sed -E 's/^.{1,3}//'; } | grep -v '^$' | LC_ALL=C sort -u )
NCHG_SRC=$(printf '%s\n' "${SRC_TOUCH:-}" | grep -c . || true)
[ "${NCHG_SRC:-0}" = 0 ] && rec src_untouched   || miss="$miss src 侧现取有改动条目 $NCHG_SRC 条 [$(printf '%s' "${SRC_TOUCH:-}" | tr '\n' '|')]（尺=git diff --name-only $BASE..HEAD -- src ∪ git status --porcelain -- src 去重⇒ 本批主张 src 零字节，先归因再入库（坑 637/648②）"
[ "$xKNT" = "$(printf '%s\n' "${xKCSV:-}" | tr ',' '\n' | grep -c .)" ] && rec key_count \
  || miss="$miss step200 印漂键条数 ${xKNT:-空} ≠ 它自己印的键名串实计 $(printf '%s\n' "${xKCSV:-}" | tr ',' '\n' | grep -c .)（[${xKCSV:-}]）⇒ 判定行内部自相矛盾（坑 648①）"
KOUT=""; IFS=, read -r -a _karr <<<"${xKCSV:-}"
for _k in ${_karr[@]+"${_karr[@]}"}; do case ",$WANT_CHG_KEYS," in *",$_k,"*) : ;; *) KOUT="$KOUT $_k";; esac; done
[ -z "$KOUT" ] && rec key_whitelist \
  || miss="$miss 基线漂键越白名单：[${KOUT# }]（白名单 $WANT_CHG_KEYS，尺=逐键查表于 step 印的键名串）⇒ 本批不许动任何计数键（坑 683）"
[ "$xSITE0" = "$xSITE1" ] && rec site_pair \
  || miss="$miss 站点条数两槽不等：${xSITE0:-?} vs ${xSITE1:-?}（参考锚 $WANT_SITE_N 只回显；src 零字节 ⇒ 条数必须恒等）⇒ 判定行内部自相矛盾（坑 662）"
[ "$xLOCK" = "$LOCK_GOT" ] && [ "$LOCK_GOT" = "$WANT_LOCK" ] && rec lock_total \
  || miss="$miss 三账 lock_total：step200 印 ${xLOCK:-空} / 本腿再算 $LOCK_GOT / 锚 $WANT_LOCK 三者未同值（尺=grep -rn --include='*.cj' -o '.lock()'）"
[ "$xTLOCK" = "$TLOCK_GOT" ] && [ "$TLOCK_GOT" = "$WANT_TLOCK" ] && rec tunnel_lock \
  || miss="$miss 三账 tunnel.lock：step200 印 ${xTLOCK:-空} / 本腿再算 $TLOCK_GOT / 锚 $WANT_TLOCK 三者未同值"
[ "$xLD" = "$LD_GOT" ] && [ "$LD_GOT" = "$WANT_LD" ] && rec lockdial \
  || miss="$miss lockdial：step200 印 ${xLD:-空} / facts.200 现取 $LD_GOT / 锚 $WANT_LD 三者未同值（站点账基线 0 ⇒ 新增即红，坑 435 附条）"
[ "$TLINES_GOT" = "$WANT_TLINES" ] && [ "$TSHA_GOT" = "$WANT_TLSHA" ] && rec tunnel_zero \
  || miss="$miss tunnel.cj 零动：现盘 $TLINES_GOT 行/$TSHA_GOT ≠ 锚 $WANT_TLINES 行/$WANT_TLSHA（尺=wc -l + sha256-12）⇒ 本批不该动隧道件（坑 651）"
[ "$NPUB_GOT" = "$WANT_NPUB" ] && rec publish_sites \
  || miss="$miss tunnel.cj 的发布点 $NPUB_GOT 处 ≠ 锚 $WANT_NPUB（尺=grep -c 行首 publishSnapshot(snap)）⇒ 六处写侧形变了"
if [ "$xF1" = "${FACE_GOT[0]}" ] && [ "$xF2" = "${FACE_GOT[1]}" ] && [ "$xF3" = "${FACE_GOT[2]}" ] \
   && [ "$xF4" = "${FACE_GOT[3]}" ] && [ "$xF5" = "${FACE_GOT[4]}" ] && [ "$xF6" = "${FACE_GOT[5]}" ] \
   && [ "$xF7" = "${FACE_GOT[6]}" ] && [ "$xF8" = "${FACE_GOT[7]}" ] && [ "${#FACE_GOT[@]}" = 8 ]; then rec eight_faces
   else miss="$miss step200 印的八面 sha [${xF1}/${xF2}/${xF3}/${xF4}/${xF5}/${xF6}/${xF7}/${xF8}] ≠ 本腿再算 [${FACE_GOT[*]}]"; fi
[ "$xSHA" = "$SHA200_GOT" ] && [ "$xSHA" = "$SHA200" ] && rec face200_sha \
  || miss="$miss 200A sha：step200 印 ${xSHA:-空} / 本腿再算 $SHA200_GOT / 锚 $SHA200 三者未同值 ⇒ 面在入树腿之后被改形（坑 631）"
[ "$xNST" = "$N_STATIC" ] && [ "$N_STATIC" = "$WANT200" ] && rec face200_count \
  || miss="$miss 200A 执行态：step200 印 ${xNST:-空} / 本腿现取 $N_STATIC / 锚 $WANT200 三者未同值（尺=与面构造同源 grep -c \"check(\\\"$FPFX\"）"
[ "$xGRP" = "$GRP_GOT" ] && [ "$GRP_GOT" = "$WANT_GROUPS" ] && rec face200_groups \
  || miss="$miss 分组尺：step200 印 ${xGRP:-空} / 本腿横幅定界 $GRP_GOT / 锚 $WANT_GROUPS 三者未同值"
[ "$xFL" = "$FLINES" ] && [ "$FLINES" = "$WANT_FACE200_LINES" ] && rec face200_lines \
  || miss="$miss 200A 行数：step200 印 ${xFL:-空} / 本腿 wc -l $FLINES / 锚 $WANT_FACE200_LINES 三者未同值"
[ "$xSMOKE" = "$SMOKE_GOT" ] && [ "$SMOKE_GOT" = 1 ] && rec reg_smoke \
  || miss="$miss 冒烟块：step200 印 ${xSMOKE:-空} / 本腿现算 $SMOKE_GOT / 主张 1 未同值（尺=grep -cF 字面锚）"
[ "$xCALL" = "$CALL_GOT" ] && [ "$CALL_GOT" = 2 ] && rec reg_call \
  || miss="$miss 调用点：step200 印 ${xCALL:-空} / 本腿现算 $CALL_GOT / 主张 2（冒烟 + 全量各 1）未同值（尺=grep -cF 行首缩进锚）"
[ "$xMPRE" = "$MAIN200_PRE" ] && [ "$MAIN_PRE_LOG" = "$MAIN200_PRE" ] && rec main_pre_pair \
  || miss="$miss 注册起点 main 行数：step200 印 ${xMPRE:-空} / 批 196 痕现取 $MAIN_PRE_LOG / 本腿锚 $MAIN200_PRE 三者未同值（尺=常量 vs step199.log 的 199A 账行）⇒ 锚抄错批（坑 651/668）"
[ "$xMNOW" = "$MAIN_NOW_GOT" ] && [ "$MAIN_NOW_GOT" = "$MAIN200_POST" ] \
  && [ "$((MAIN_NOW_GOT - MAIN_PRE_LOG))" = "$((MAIN200_POST - MAIN200_PRE))" ] && rec main_post_pair \
  || miss="$miss 注册现盘：step200 印 ${xMNOW:-空} / 本腿现算 $MAIN_NOW_GOT / 锚 $MAIN200_POST 未同值，或净增 $((MAIN_NOW_GOT - MAIN_PRE_LOG)) ≠ 声明净增 $((MAIN200_POST - MAIN200_PRE))（尺=批 196 痕起点 + wc -l 现盘）"
[ "$MAN_MAIN_OLD" != "$MAN_MAIN_NOW" ] && rec main_drift_proof \
  || miss="$miss 起点盘对 main.cj 没起作用：盘上 ${MAN_MAIN_OLD:0:12} 与现盘 $MAN_MAIN_NOW 同值 ⇒ 本批主张改了注册却没动文件（坑 668）"
[ "$xORDN" = "$ORDER_N" ] && [ "$((xOP + xOF))" = "$xON" ] && [ "$xOF" = 0 ] && [ "$xTEN" = "$TE_N" ] && [ "$xTESHA" = "$TE_SHA_WANT" ] && rec order_account \
  || miss="$miss step200 印的 order191 段 [锚 ${xORDN:-?}／实测 ${xON:-?}/${xOP:-?}/${xOF:-?}／牙串 ${xTEN:-?} ${xTESHA:-?}] 不合：锚须撞 $ORDER_N、通过+失败=臂数、失败须 0、牙串须撞 $TE_SHA_WANT（坑 690/662/741）"
[ "$xTNA" = "$TEETH_N" ] && [ "$((xTNRES + xTNDEAD))" = "$xTNA" ] && rec teeth_account \
  || miss="$miss teeth 臂账：step 印 ${xTNA:-?} 臂（锚 $TEETH_N），有判定行 ${xTNRES:-?}＋DEAD ${xTNDEAD:-?} ≠ 臂数 ⇒ 有一臂没落账（坑 648②）"
# 批 197 的形：T3 落 **DEAD**（它的 run.log 没有 RESULT 行）⇒ 它不进「有判定行」的 8 臂，
#   于是「无牙登记」实测 **0**（批 196 那条是 1，写死 1 等于把上游的改判当成缺陷，坑 675 同族）；
#   「名单对撞」行只对**红>=1** 的臂打印 ⇒ 锚是 7 不是臂数 9。两条锚都由本段现取，不吃 teeth 判定行。
TNRES0=0; TNNOTE0=0
for _a in $ARMS_ALL; do
  _lf=$O/teeth200a.$_a.run.log
  { [ -s "$_lf" ] && grep -q '^RESULT: ' "$_lf"; } || continue
  TNRES0=$((TNRES0 + 1))
  case " $DN_ARMS " in *" $_a "*) [ "$(grep -c . "$O/teeth200a.$_a.red" 2>/dev/null)" = 0 ] && TNNOTE0=$((TNNOTE0 + 1)) ;; esac
done
TNCOLL0=$(grep -cE '^[A-Za-z0-9_]+ 名单对撞：' "$O/teeth200a.log")
[ "$TNRES0" = 8 ] || die "本腿现取的「有判定行臂数」$TNRES0 ≠ 8（尺=逐臂 run.log 的 ^RESULT: 行）⇒ 域塌了，下游三条锚全是空中楼阁（坑 536）"
[ "$xTNRES" = "$TNRES0" ] || die "step200 印有判定行 ${xTNRES:-空} 臂 ≠ 本腿现取 $TNRES0（尺=臂账行槽 vs ^RESULT: 行计数，两条独立文案）⇒ 两侧不同源，下游锚拿的是自己的读数（坑 668/648②）"
[ "$xTNZERO" = "$DECOY_N" ] && [ "$xTNNOTE" = "$TNNOTE0" ] && [ "$xTNNAME" = "$TNCOLL0" ] && rec teeth_decoy_note \
  || miss="$miss teeth 诱饵/无牙/名单：step 印 诱饵零红 ${xTNZERO:-?}（锚 $DECOY_N）无牙登记 ${xTNNOTE:-?}（本腿现取 $TNNOTE0＝dn∩有判定行∩零红）名单对撞 ${xTNNAME:-?} 臂（本腿现取 $TNCOLL0 行）未同值 ⇒ 反证腿自己没闭合（坑 489/735/675）"
[ "$xTWANT" = "$WANT200" ] && rec teeth_identity \
  || miss="$miss step200 印恒等式 面 pass+fail==${xTWANT:-?} ≠ 本腿基数尺 $WANT200（判定尺与面构造脱钩，坑 700）"
[ "$xTNIDE" = "$TNRES0" ] || miss="$miss teeth 恒等式槽印 [${xTNIDE:-空}] ≠ 本腿现取的有判定行臂数 $TNRES0（尺=^RESULT: 行计数 vs 该槽）⇒ 恒等式没覆盖全部出结果的臂（坑 646/662）"
# 串形是「互异 对数/相同对数」＝两把不同的账，"两槽相等"是把第二个槽当第一个的复读——批 196 恰好
#   两个数都是 0 才没暴露（恒真假绿，坑 528）。真主张：相同对数必须 0，对数必须等 C(k,2)。
[ "$xTNPAIRN" = 0 ] && [ "$xTNPAIR" = "$((TNRES0 * (TNRES0 - 1) / 2))" ] && rec teeth_distinct_inner \
  || miss="$miss step200 印红集合互异 ${xTNPAIR:-?}/${xTNPAIRN:-?}：对数须等 C($TNRES0,2)=$((TNRES0 * (TNRES0 - 1) / 2)) 且相同须 0（尺=本腿有判定行臂数现取后组合数）⇒ teeth 侧「两两互异」这条主张没闭合（坑 662/528）"
[ "$xTSHT" = "$NOW_TR" ] && [ "$xTSHF" = "$NOW_FACE" ] && rec restore_pair \
  || miss="$miss step200 印的还原态 sha transport=${xTSHT:-?} face=${xTSHF:-?} ≠ 本腿现盘 $NOW_TR/$NOW_FACE ⇒ 反证腿带着注入痕进了后续腿（坑 561）"
[ "$xC2ST" = "DEAD" ] && rec c2_state \
  || miss="$miss canary C2 态印 [${xC2ST:-空}] ≠ DEAD ⇒ T3 的 dn 前提（判界一废即按对端长度分配）在这轮没有复现，须重问注入形（坑 735/658）"
[ "$xP1" = "$xP2" ] && [ "$xPR1" = 0 ] && [ "$xPR2" = 0 ] && rec probe_pair \
  || miss="$miss probe200 两管线红 ${xP1:-?}/${xP2:-?} 未同值，或还原复跑 ${xPR1:-?}/${xPR2:-?} 非 0 ⇒ 红集合的拓扑无关性没钉住（坑 734/737）"
[ "$((xSWRED + xSWPASS + xSWDEAD))" = "$xSWN" ] && [ "$xSWN" = 9 ] && [ "$xSWHIT" -le "$xSWN" ] && rec sweep_account \
  || miss="$miss sweep 臂账：step 印 ${xSWN:-?} 臂 态分布 RED ${xSWRED:-?}/PASS ${xSWPASS:-?}/DEAD ${xSWDEAD:-?} 等值 ${xSWHIT:-?} ⇒ 三态相加≠臂数或臂数≠9（尺=.state 首词现数，坑 734）"
[ "$xVST" = "SAME" ] || [ "$xVST" = "新建固化" ] && rec face_ruler_state \
  || miss="$miss step200 印的面树起点盘状态 [${xVST:-空}] 不是 SAME/新建固化 ⇒ 文案与尺脱钩（坑 646）"
[ "$xAC" = "$ARTSHA_PRE" ] && [ "$xAL" = "$ARTCLI_PRE" ] && [ "$xAW" = "$ARTWRAP_PRE" ] && rec art_anchor3 \
  || miss="$miss step200 印的工件起点 ${xAC:-?}/${xAL:-?}/${xAW:-?} ≠ 批 196 痕常量 $ARTSHA_PRE/$ARTCLI_PRE/$ARTWRAP_PRE ⇒ 入面腿与本腿量的不是同一份出货态（坑 651）"
[ "$xBFULL" != "$xFULL" ] && [ "$((xBFULL + xPLUS))" = "$xFULL" ] && rec full_identity \
  || miss="$miss step200 全量恒等式断：${xBFULL:-?} + ${xPLUS:-?} ≠ ${xFULL:-?}（坑 662）"
[ "$xPLUS" = "$N_STATIC" ] && [ "$xFULL" = "$WANT_FULL" ] && rec full_plus_face \
  || miss="$miss step200 净增 ${xPLUS:-?} ≠ 200A 执行态 $N_STATIC，或全量 ${xFULL:-?} ≠ 期望 $WANT_FULL ⇒ 全量涨了但不是这张面涨的（坑 648①）"
# 计数快照必须带**节序前缀**：这里只钉 §0 段内的把数。终局判定行那格要的是全链把数，由 §9 现取
#   （坑 662②：跨节复用同一个变量名 ⇒ 后面的 rec 把数组撑大而槽位吃旧快照，批 196 的 p10 就死在这）。
NRECAL0=${#RECS[@]}
say "  step200 现盘账：判定行 1 条 / $NSEGJ 段（它自校 $SA/$SB）｜反抽 $NXQ 槽逐类型验形通过｜§0 段内再算撞平 ${NRECAL0} 把（${RECS[*]}）"
say "  本腿现算：lock_total=$LOCK_GOT tunnel.lock=$TLOCK_GOT lockdial=$LD_GOT 越界站点=$SITE_GOT｜tunnel $TLINES_GOT 行 $TSHA_GOT 发布点 $NPUB_GOT｜src 三件 $NOW_TR/$NOW_KEY/$NOW_SSH（起点 $TR0_LINES 行 $TR0_SHA → 现盘 $TRLINES 行，numstat +$NA/-$ND）｜200A $SHA200_GOT $N_STATIC 条 $GRP_GOT $FLINES 行｜main $MAIN_PRE_LOG->$MAIN_NOW_GOT 冒烟 $SMOKE_GOT 调用 $CALL_GOT｜chglist 正文 $XCHGLN 件｜trap 网 $NTRAP_NET 形 $NTRAP_FORM｜扫测起点锚 $SANCH｜全量现算见 §5"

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
# 面树侧归因清单：本批只新增 200A 一张面 + 动 main.cj 的注册位（两件，与 step200 §2 的 VF_DEL 同名单）。
VF_DEL=( "src/main.cj" "src/t_sshwire200.cj" )
# 面树侧必须走**两把尺的并集**（坑 736 的面；批 197 实弹前的干跑实测）：时间尺 find -newermt 本腿只抓到
#   main.cj 一件（$NV=1），而 200A 面件的 mtime 早于 $BASE 的 commit 时刻 ⇒ 它对时间尺先天失明。
#   旧写法拿「时间尺 == 归因清单」当判据，等于把尺子失明读成"漏登记"（两条 miss 齐发而红因不是盘）。
#   新口径与 step200 §2 同形但**独立取数**：起点盘 $FACES_PRE vs 本腿现采盘，三条主张——
#   ① 两把尺各自抓到而不在清单上的件必须为 0（⊆ 方向）；② 每件交付件至少被一把尺抓到；
#   ③ 双尺并集枚数 == 归因清单枚数。
NVALL=$(find "$VFACEROOT/src" -name '*.cj' | grep -c .)
[ "$NVALL" -gt 0 ] || die "面树 .cj 总数现取 $NVALL = 0（尺=find -name）⇒ 总数尺空转（坑 638）"
[ -s "$FACES_PRE" ] || die "缺面树起点盘 $FACES_PRE（批 196 固化）⇒ 指纹尺没有对照侧，不许只靠时间尺记绿（坑 528/736）"
FNOW=$O/faces.close200.now
: > "$FNOW"
while read -r fn; do printf '%s  %s\n' "$(sha256sum < "$fn" | cut -c1-12)" "$fn" >> "$FNOW"; done < <(find "$VFACEROOT/src" -name '*.cj' | LC_ALL=C sort)
NFNOW=$(grep -c . "$FNOW")
[ "$NFNOW" = "$NVALL" ] || die "指纹现采 $NFNOW 条 ≠ find .cj 总数 $NVALL（尺=两把独立计数）⇒ 盘是半截件（坑 536/646）"
FADD=$(LC_ALL=C comm -13 <(awk '{print $2}' "$FACES_PRE" | LC_ALL=C sort) <(awk '{print $2}' "$FNOW" | LC_ALL=C sort))
NFADD=$(printf '%s\n' "$FADD" | grep -c .)
# join 的键与序同源（坑 654/745）：写死 LC_ALL=C join ＋ sort -k2,2。本腿已 export LC_ALL=C，
#   现盘不报；但 §6 那两处 join 带 2>/dev/null，一旦哪天口径与环境不匹配，告警会被咽成静默少配（坑 528 反面）。
NJ1=$(LC_ALL=C join -1 2 -2 2 <(LC_ALL=C sort -k2,2 "$FACES_PRE") <(LC_ALL=C sort -k2,2 "$FNOW"))
FCHG=$(printf '%s\n' "$NJ1" | awk '$2!=$3{print $1}' | LC_ALL=C sort)
NFCHG=$(printf '%s\n' "$FCHG" | grep -c .)
NFJOIN=$(printf '%s\n' "$NJ1" | grep -c .)
NFP0=$(grep -c . "$FACES_PRE")
[ "$NFJOIN" = "$NFP0" ] || die "指纹 join 输出 $NFJOIN 行 ≠ 起点盘 $NFP0 行（尺=同一 join 的行数）⇒ 有路径没配上对，漂离数会少算（坑 648②/745）"
FLEFT=$( { printf '%s\n' "$FADD"; printf '%s\n' "$FCHG"; } | LC_ALL=C sort )
NFL=$(printf '%s\n' "$FLEFT" | grep -c .)
[ "$NFL" = "$((NFADD + NFCHG))" ] || die "指纹左列实测 $NFL 条 ≠ 新增 $NFADD ＋ sha 漂离 $NFCHG（尺=两集相加）⇒ 两集有重件或有条目被吞（坑 691）"
VF_ABS=$(for rel in "${VF_DEL[@]}"; do printf '%s\n' "$VFACEROOT/$rel"; done | LC_ALL=C sort)
XV=$(LC_ALL=C comm -23 <(printf '%s\n' "$CHG_V" | LC_ALL=C sort) <(printf '%s\n' "$VF_ABS")); rcxv=$?
[ "$rcxv" = 0 ] || die "时间尺越界 comm -23 rc=$rcxv ≠ 0（尺=现取 rc）⇒ 差集算子坏了，读数不许记 0（坑 660/691）"
NXV=$(printf '%s\n' "$XV" | grep -c .)
[ "$NXV" = 0 ] || miss="$miss 面树时间尺抓到 $NXV 件未登记漂动：$(printf '%s\n' "$XV" | tr '\n' ' ')（尺=comm -23 时间尺 减 归因清单，rc=$rcxv）⇒ 清单不全＝起点盘漏件（假白名单，坑 637/736）"
XF=$(LC_ALL=C comm -23 <(printf '%s\n' "$FLEFT") <(printf '%s\n' "$VF_ABS")); rcxf=$?
[ "$rcxf" = 0 ] || die "指纹尺越界 comm -23 rc=$rcxf ≠ 0（尺=现取 rc，坑 660/691）"
NXF=$(printf '%s\n' "$XF" | grep -c .)
[ "$NXF" = 0 ] || miss="$miss 面树指纹尺抓到 $NXF 件未登记漂离：$(printf '%s\n' "$XF" | tr '\n' ' ')（尺=comm -23 「新增∪sha 漂离」减归因清单，起点盘 $FACES_PRE，rc=$rcxf）⇒ 有仓外件被顺手改了没登记（坑 637）"
VUNION=$( { printf '%s\n' "$CHG_V"; printf '%s\n' "$FLEFT"; } | LC_ALL=C sort -u )
NVUN=$(printf '%s\n' "$VUNION" | grep -c .)
HITV=0; VNM=""
for rel in "${VF_DEL[@]}"; do
  abs=$VFACEROOT/$rel; ct=0; cf=0
  grep -qxF "$abs" <<<"$CHG_V" && ct=1
  grep -qxF "$abs" <<<"$FLEFT" && cf=1
  if [ "$((ct + cf))" -gt 0 ]; then HITV=$((HITV + 1)); else VNM="$VNM $rel(时间尺失明·指纹尺未漂)"; fi
done
[ "$HITV" = "${#VF_DEL[@]}" ] || miss="$miss 面树交付件只有 $HITV/${#VF_DEL[@]} 件被任一尺抓到，缺：$VNM（尺=时间尺 find -newermt ∪ 指纹尺 comm/join vs $FACES_PRE）⇒ 改动没落盘，或起点盘漏登记把洞藏成双绿（坑 736/646）"
[ "$NVUN" = "${#VF_DEL[@]}" ] || miss="$miss 面树双尺并集实测 $NVUN 件 ≠ 归因清单 ${#VF_DEL[@]} 件（时间尺 $NV／指纹尺 $NFL 条＝新增 $NFADD＋漂离 $NFCHG）⇒ 并集里混进清单外件（坑 637）"
# 交付件点名表（7 件）：本批 src 零字节，交付全在**台架侧**——坑 649 根治件 chglist.sh 第一次入仓、
#   三条扫测/定案腿（sweep200 / canary200 / probe200）、反证腿 teeth200a、驱动 step200、只漂权限位的 order191。
#   **不含** copycheck.py（本批未改）⇒ 只进 §4 对拍清单，不进点名表（把"没改"读成"缺点名"是批 195 的教训）；
#   close200/art200/snap200 是本腿与下游腿自产，走 POSTSET（step 之后落盘）。
DELIV=( tools/refactor-gate/gate/chglist.sh tools/refactor-gate/gate/sweep200.sh
        tools/refactor-gate/gate/canary200.sh tools/refactor-gate/gate/probe200.sh
        tools/refactor-gate/gate/teeth200a.sh tools/refactor-gate/gate/step200.sh
        tools/refactor-gate/gate/order191.sh )
NDELIV=0; DMISS=""
for f in "${DELIV[@]}"; do
  NDELIV=$((NDELIV+1)); grep -qxF "$f" <<<"$CHG_R" || DMISS="$DMISS $f"
done
[ "$NDELIV" = "${#DELIV[@]}" ] || die "点名循环走了 $NDELIV 轮 ≠ 清单 ${#DELIV[@]} 件（坑 648②）"
[ -z "$DMISS" ] || miss="$miss 交付件在改动集里缺点名：$DMISS（尺=grep -qxF 整行于 git 并集，点名 $NDELIV/${#DELIV[@]} 件）"
NREC=$(printf '%s\n' "$CHG_R" | grep -E '^tools/refactor-gate/records/.*\.md$' | grep -c .)
RECNAME=$(printf '%s\n' "$CHG_R" | grep -E '^tools/refactor-gate/records/.*\.md$' | tr '\n' ' ')
if [ "$RECMUST" = 1 ]; then
  [ "$NREC" -ge 1 ] || miss="$miss 改动集里没有 records 侧记录件（现取 $NREC 件）⇒ 本批收盘记录没落盘，跨批口径没有出处（坑 651；确要跳过请同行前缀 CLOSE200_RECMUST=0）"
else
  say "  记录件闸本轮放宽（CLOSE200_RECMUST=0）：现取 $NREC 件 [$RECNAME]，仅回显不判"
fi
# order191.sh 的 mode-only 特例（本批实测：100644→100755，行数与 sha 一字未动）：
#   它在改动集里，但 §6 起点盘的 sha 尺看不见它 ⇒ 必须显式归因，否则"漂离 0 而它确在改动集"是矛盾（坑 739 附条）。
MODEONLY=$(git -C "$REPO" diff --raw "$BASE"..HEAD -- tools/refactor-gate/gate/order191.sh | grep -c .)
MODENOW=$(git -C "$REPO" diff --raw "$BASE" -- tools/refactor-gate/gate/order191.sh | grep -c .)
OMODE=$(stat -c '%a' "$GG/order191.sh"); OMODE0=$(git -C "$REPO" ls-tree "$BASE" -- tools/refactor-gate/gate/order191.sh | awk '{print $1}')
[ "$OMODE" = 755 ] && [ "$OMODE0" = 100644 ] && [ "$MODEONLY" = 0 ] && [ "$MODENOW" = 1 ] && rec mode_only \
  || miss="$miss order191 权限位归因不成立：现盘 mode=$OMODE / 起点 tree mode=$OMODE0 / 提交内改动 $MODEONLY 条 / 未提交 $MODENOW 条（尺=stat × git ls-tree × git diff --raw）⇒ 要么不是 mode-only，要么改动集与盘不同刻（坑 637）"
# 仓内侧的 src 归属：本批主张 **src 零字节** ⇒ 改动集里 src/ 开头的件必须恰为 0 件。
NSRCGOT=$(printf '%s\n' "$CHG_R" | grep -c '^src/')
SRCGOT=$(printf '%s\n' "$CHG_R" | grep '^src/' | LC_ALL=C sort | paste -sd, -)
[ "$NSRCGOT" = 0 ] && rec src_only \
  || miss="$miss 改动集里的 src 侧实测 $NSRCGOT 件 [$SRCGOT] ≠ 本批主张 **0 件**（尺=前缀过滤现取）⇒ 动了数据面却没走 A/B 前提（红线①，坑 637）"
NTOT=$((NR + NVUN))
NUNIONCHG=$( { printf '%s\n' "$CHG_R"; printf '%s\n' "$VUNION" | sed "s#^$VFACEROOT/##"; } | LC_ALL=C sort -u | grep -c . )
[ "$NUNIONCHG" = "$NTOT" ] || miss="$miss 并集件数 $NTOT ≠ 去重实测 $NUNIONCHG（尺=仓内 git ∪ 面树双尺并集剥前缀后 sort -u）⇒ 两侧有同名件，判定行的加法会撒谎"
# step→close 之间还会合法落盘的「自产件」：本腿 §6 新建的两张起点盘、本腿与下游腿脚本自身。
#   批 196 这里是 rebase 写回的 baseline.json；本批**不重定基线** ⇒ baseline.json 不进 POSTSET，
#   它若出现在改动集就是"没派生重定腿却改了基线"——由下面的基线未动闸当场抓（坑 636）。
POSTSET=( "tools/refactor-gate/records/tree200.manifest" "tools/refactor-gate/gate/close200.sh"
          "tools/refactor-gate/gate/art200.sh" "tools/refactor-gate/gate/snap200.sh"
          "tools/refactor-gate/records/SSHWIRE-200-216.md" )
NSELF=0; SELFHIT=""
for _f in "${POSTSET[@]}"; do
  grep -qxF "$_f" <<<"$CHG_R" || continue
  NSELF=$((NSELF + 1)); SELFHIT="$SELFHIT ${_f##*/}"
done
# 出处闸①（本批改形）：基线**不重定** ⇒ 现盘 sha12 必须逐字节撞批 196 入库那一版（git 侧现取，不读日志）。
#   批 196 的尺是「现盘 vs rebase 痕的入库 sha」；本批没有 rebase 腿，对照侧只能来自 git（坑 652 的正面用法）。
NOWBSHA=$(hex12 "$REPO/tools/refactor-gate/records/baseline.json") || die "基线现盘 sha12 取形失败（坑 536）"
GITBSHA=$(git -C "$REPO" show "$BASE:tools/refactor-gate/records/baseline.json" | sha256sum | cut -c1-12)
[ "$NOWBSHA" = "$GITBSHA" ] && rec baseline_untouched \
  || miss="$miss 基线不重定主张红：现盘 sha12 $NOWBSHA ≠ 提交界 $BASE 的 $GITBSHA ⇒ 本批没派生 rebase200 却改了 baseline.json（坑 636/683）"
# 出处闸②：LATE = 改动集里比 step200 判定痕还新的件。除 POSTSET 与本腿修尺件之外任何一件落进来，
#   都说明「step 之后还动了盘却没登记」；src/ 侧单独硬 FATAL（动了 src 就意味着 step 的归因全废）。
LATE=""; SRC_LATE=""
for _f in $CHG_R; do
  [ -e "$REPO/$_f" ] || continue
  [ -n "$(find "$REPO/$_f" -newer "$O/step200.log" 2>/dev/null)" ] || continue
  LATE="$LATE $_f"
  case "$_f" in src/*) SRC_LATE="$SRC_LATE $_f";; esac
  case " ${POSTSET[*]} tools/refactor-gate/gate/close200.sh " in
    *" $_f "*) : ;;
    *) miss="$miss step200 之后落盘的未登记件 $_f（尺=find -newer step200.log）⇒ 自产件名单没覆盖它，两条腿确实不同刻（坑 668/649）";;
  esac
done
NLATE=$(printf '%s\n' $LATE | grep -c . || true)
[ -z "$SRC_LATE" ] || die "src 侧在 step200 之后又被改：$SRC_LATE（尺=find -newer）⇒ 本批 src 归因作废，必须重跑 step200（坑 637）"
# 属主独立复算（不抄 step 的 owncount）：改动集里 root 属主件枚数必须为 0（坑 484/693）。
NROOTF=$(for _f in $CHG_R; do [ -e "$REPO/$_f" ] && find "$REPO/$_f" -maxdepth 0 -user root 2>/dev/null; done | grep -c . || true)
[ "$NROOTF" = 0 ] || miss="$miss 本腿属主复算：改动集里 root 属主件 $NROOTF 件（尺=find -maxdepth 0 -user root）⇒ 后续 run_gate.sh 的 owncheck 会拒跑（坑 484）"
# 面树那一格的两把尺语义（槽名一律用 §0 反抽表 QNAMES 里的**实名**，别自己简写——批 197 台架首核
#   就写出过 $xVF/$xVDRIFT 两个不存在的名字，set -u 下不是"红"而是整腿崩成无 FATAL 痕的 NEEDS-LOOK，坑 741）：
#   xVFILES＝面树 **.cj 总数**（与 step200 §2 的 VFILES 同口径，NVALL 在 §1 前段已现取），
#   xDRIFT＝时间尺漂动数（NV）。p9 曾把 xVFILES 拿去比 NV（漂动件数）＝拿 140 比 1，属槽位语义错位（坑 711 同族）。
# 恒等式的右格改法（坑 744）：step 侧「改动集现取」自批 197 起是**双尺并集**（git 仓内 ∪ 面树指纹），
#   与这里的 NTOT 同口径。旧写法「NR − NSELF」有两处错：① 只算仓内侧，漏了面树两件；
#   ② 又扣掉 POSTSET 自产件，而那四件（close200/art200/snap200/记录件）在 step 开跑**之前**就已落盘、
#   本来就在出处件的 13 件里 ⇒ 减一次等于凭空少 4 件。step→close 之间新落盘的件由 LATE 闸单独抓，
#   不靠这条减法兜（NSELF 只留作回显）。
[ "$xNCHG" = "$NTOT" ] && [ "$xVFILES" = "$NVALL" ] && [ "$xDRIFT" = "$NV" ] && rec chg_pair \
  || miss="$miss step200 印的 改动集/面树总数/面树漂动 [${xNCHG:-?}/${xVFILES:-?}/${xDRIFT:-?}] ≠ 本腿现算 [双尺并集 $NTOT＝仓内 $NR＋面树 $NVUN／面树 .cj 总数 $NVALL／时间尺漂动 $NV]（尺=git 并集 ∪ 指纹差 × find -name × find -newermt）⇒ 两条腿量的不是同一刻的盘（坑 668/736/744）"
[ "$xOWN" = "$NTOT" ] && [ "$xOWNBAD" = 0 ] && [ "$NROOTF" = 0 ] && rec owner_gate \
  || miss="$miss 属主闸：step200 印 在盘 ${xOWN:-?} 件／非 zen:zen ${xOWNBAD:-?} 件，本腿改动集双尺并集现取 $NTOT 件（仓内 $NR，自产 $NSELF 件在 step 之前已落盘故不扣；root 属主复算 $NROOTF 件）（尺=git 并集 ∪ 指纹差 × find -user root）⇒ 枚数不同源或仓里有 root 属主文件（坑 484/529/744）"
say "  双尺现取：仓内 $NR 件（尺=git 并集；未跟踪 $NUNTRACK，基线 dirty=$DIRTYKEY 非零印证通过）／面树 .cj 总数 $NVALL 件、时间尺漂动 $NV 件、指纹差 $NFL 条（新增 $NFADD／漂离 $NFCHG）、双尺并集 $NVUN 件（尺=find -name × find -newermt × comm/join vs $FACES_PRE；清单 ${#VF_DEL[@]} 件逐条至少被一把尺抓到 $HITV）｜并集 $NTOT 件＝$NR+$NVUN 去重复算通过｜step 之后落盘 $NLATE 件 [$SELFHIT]（尺=find -newer step200.log，自产名单 ${#POSTSET[@]} 件）｜root 属主复算 $NROOTF 件（尺=find -user root）｜交付件点名 $NDELIV/${#DELIV[@]} 齐｜记录件现取 $NREC 件 [$RECNAME]｜src 侧 $NSRCGOT 件 [$SRCGOT]（主张 0）｜基线未动 $NOWBSHA＝提交界 $GITBSHA｜order191 mode-only 提交内 $MODEONLY／未提交 $MODENOW 条（现 $OMODE vs 起点 $OMODE0）"

say "== 2) 面↔痕交叉（批 197 九臂单命名空间：前缀纯净、落点在面件、T8 全塌覆盖闭合）=="
# 四条独立主张，缺一不可：
#   ① 前缀纯净：每条红名必须恰以 $FPFX（=s200/）起头。混进 c199/ 或 vshape200. 就说明臂表是从批 196
#      抄来的，而"哪一层咬住的"这个归因随之失效；
#   ② 落点在盘：每条红名要在 $FACE200 里以 check("<全名>" 字面量命中（尺与面构造同源，坑 700）——
#      红名不在面件里，就意味着这条 FAIL 是别的面上冒出来的，本批的反证账不能记在它头上；
#   ③ 分箱恒等：有落点数 ＋ 越界数 ＝ 红线条数，且红线条数＝§臂表那把尺的 NTOT_RED（两条尺不同行）；
#   ④ T8 全塌覆盖闭合（批 197 独有）：T8_face_padlen 复刻的是"面内服务端剥 pad_len 剥错下标"，
#      它一次打穿整张链路面 ⇒ 驱动给它的 MUST ∪ NEVER 必须**恰等于**面基数 $WANT200 且两侧互斥。
#      这条式子在 199A 那种单点面上根本不成立（没有全塌臂），所以它是新形态闸而不是照抄母本。
# 面件判据全集（第三把尺）：红名只能来自这里，且总数必须撞 §0 的 $N_STATIC。
NAMES=$O/close200.face.names
grep -oE "check\(\"$FPFX[^\"]+\"" "$FACE200" | sed -E "s/^check\(\"//; s/\"$//" | LC_ALL=C sort -u > "$NAMES"
NNAMES=$(grep -c . "$NAMES")
[ "$NNAMES" -gt 0 ] || die "面件判据全集现取为空（尺=grep -oE 'check\\(\\\"$FPFX…\"' 于 $FACE200）⇒ 抽取式或前缀锚 $FPFX 变了，本节的尺全部空转（坑 646/700）"
[ "$NNAMES" = "$N_STATIC" ] || die "面件判据全集去重 $NNAMES ≠ §0 的判据条数 $N_STATIC ⇒ 有同名 check（重名判据会让 fail 计数与条数脱钩，坑 646）"
[ "$NNAMES" = "$WANT200" ] || die "面件判据全集 $NNAMES ≠ 锚 $WANT200 ⇒ §0 的基数尺与本节的字面量尺不同源（坑 640）"
[ "$NUNION" -le "$NNAMES" ] || die "红名并集 $NUNION > 面件判据全集 $NNAMES（尺=两次独立现取）⇒ 有红名不在面里，下面逐条会点名（坑 638）"
NPFIX=0; NFA_TOT=0; NFA_HIT=0; NFA_BAD=""
for _a in $ARMS_ALL; do
  while read -r nm; do
    [ -n "$nm" ] || continue
    NFA_TOT=$((NFA_TOT + 1))
    case "$nm" in "$FPFX"*) : ;; *) NPFIX=$((NPFIX + 1)); NFA_BAD="$NFA_BAD $_a:$nm(前缀不合$FPFX)"; continue ;; esac
    if grep -qF "check(\"$nm\"" "$FACE200"; then NFA_HIT=$((NFA_HIT + 1))
    else NPFIX=$((NPFIX + 1)); NFA_BAD="$NFA_BAD $_a:$nm(不在面件)"; fi
  done < "$O/teeth200a.$_a.red"
done
# 上一版把**变量名**读进 _h/_b/_t 后直接比较：左边的算术上下文被 bash 二次求值（名字 → 值），
#   右边的判定侧却仍是名字串 ⇒ 判据恒红（假红方向，坑 653 的反面：尺自身没对盘）。改显式间接展开。
for _v in NFA_HIT NPFIX NFA_TOT; do
  case "${!_v:-x}" in
    ''|*[!0-9]*) die "分箱尺取不到变量 $_v（值=[${!_v:-未设置}]）⇒ 尺上的名字拼错或未初始化，不许拿空串算平账（坑 648②/536)";;
  esac
done
[ "$((NFA_HIT + NPFIX))" = "$NFA_TOT" ] || die "面臂分箱不闭合：有落点 $NFA_HIT ＋ 越界/无落点 $NPFIX ≠ 红线条数 $NFA_TOT（尺=逐行累加两次）⇒ 循环漏行（坑 648②）"
[ "$NFA_TOT" = "$NTOT_RED" ] || die "红线条数两把尺不等：本节逐行累加 $NFA_TOT ≠ §臂表逐臂相加 $NTOT_RED（尺=同名 .red 的两次现取）⇒ 有一臂没进循环（坑 648①）"
[ "$NPFIX" = 0 ] || miss="$miss 命名空间越界／无落点 $NPFIX 条（$NFA_BAD）⇒ 红名不在 200A 面件里，归因作废（坑 640/638）"
# ④ T8 覆盖闭合：名单从**驱动文本**现取（不是吃 teeth 日志印过的串，坑 668）。
DRV=${DRV:-$GG/teeth200a.sh}
[ -s "$DRV" ] || die "驱动件 $DRV 不在盘/零字节（坑 536）⇒ 声明侧没有对照物"
armfield(){ # armfield <臂名> <字段序 2=注入面 3=声明态 4=MUST 5=NEVER>
  # 驱动里臂表形如 "  'T1_dead_verify|T|red|a b|c d'"，故用**固定串**定位行、cut 取段：
  #   上一版用 sed -E 手拼 \| 转义，把整行的第 4 段起全吐出来（\1 从 MUST 吃到 NEVER），
  #   名单词数直接虚高一截（坑 653 的反面：尺自己的形没对盘）。
  grep -F "  '${1}|" "$DRV" | tail -1 | cut -d'|' -f"$2"
}
T8M_N=$(armfield T8_face_padlen 4 | wc -w); T8V_N=$(armfield T8_face_padlen 5 | wc -w)
chknum T8M_N "$T8M_N"; chknum T8V_N "$T8V_N"
[ "$((T8M_N + T8V_N))" = "$WANT200" ] \
  || miss="$miss T8 全塌覆盖式不闭合：驱动 MUST $T8M_N ＋ NEVER $T8V_N ≠ 面基数 $WANT200（尺=ARMS 行第 4/5 段 wc -w 现取）⇒ 该臂的名单漏格或多格（坑 648①）"
T8IS=$(armfield T8_face_padlen 4; printf '\n'; armfield T8_face_padlen 5)
T8DUP=$(printf '%s\n' $T8IS | grep -v '^$' | LC_ALL=C sort | uniq -d | grep -c . || true)
[ "$T8DUP" = 0 ] || miss="$miss T8 的 MUST 与 NEVER 有重名 $T8DUP 条（尺=两段名单合并后 uniq -d）⇒ 同一条判据既许塌又不许塌，覆盖式是假的（坑 640）"
T8RED=$O/close200.T8.red
cp "$O/teeth200a.T8_face_padlen.red" "$T8RED"
armfield T8_face_padlen 4 | tr ' ' '\n' | grep -v '^$' | LC_ALL=C sort -u > "$T8RED.must"
LC_ALL=C sort -u "$T8RED" > "$T8RED.disk"
T8MISS=$(comm -23 "$T8RED.must" "$T8RED.disk" | grep -c . || true)
T8EXTRA=$(comm -13 "$T8RED.must" "$T8RED.disk" | grep -c . || true)
[ "$((T8MISS + T8EXTRA))" = 0 ] \
  || miss="$miss T8 名单与实测痕不双向：声明未红 $T8MISS 条 / 红而未声明 $T8EXTRA 条（尺=comm 双向于 <(...) 两份 sort -u 名单）⇒ 名单掺推演值或漏抄（坑 685/660）"
say "  命名空间与落点：面臂红线条 $NFA_TOT（有落点 $NFA_HIT／越界 $NPFIX）｜面判据全集 $NNAMES 条（＝§0 基数 $N_STATIC＝锚 $WANT200）｜红名并集 $NUNION ≤ 全集｜T8 覆盖式 $T8M_N+$T8V_N==$WANT200 且重名 $T8DUP、与实测双向差 $T8MISS/$T8EXTRA"

say "== 2b) 出处闸（坑 685/734/737：名单只吃实测痕；扫测起点锚非空、九臂红集合跨拓扑撞等值）=="
# 三条痕腿各管一件事，本节的结论**只从盘上文件取**，不引用任何腿自己的判定行（坑 668）：
#   A. sweep200（沙箱，$SWEEPDIR）＝红集合的**出处**；起点锚非空且撞本批锚已由 §0 钉（坑 737）；
#   B. teeth200a（入树）＝红集合的**复现**；与 A 逐臂撞 cmp（probe200 定案后这条才有拓扑无关性前提）；
#   C. canary200＝"构建到底吃没吃这次注入"的旁证；probe200＝红集合的拓扑无关性定案腿。
#   诱饵臂 T9 的出处必须是"零红"，且 sweep 与 teeth 两侧都要零红（单侧零红＝那一侧没吃到注入）。
CANARYDIR=${CANARYDIR:-/home/zen/cjtmp/stage200/canary}
PROBELOG=${PROBELOG:-$O/probe200.log}
NCOVN=0; NCOV=0; NMISS=0; COVBAD=""; NCMP=0; NCMPD=0; NSWDEAD=0; NSWPASS=0; NSWRED=0
for _a in $ARMS_ALL; do
  _sk=${_a%%_*}
  _src=$SWEEPDIR/$_sk.red; _st=$SWEEPDIR/$_sk.state
  NCOVN=$((NCOVN + 1))
  [ -e "$_src" ] && [ -e "$_st" ] || { NMISS=$((NMISS + 1)); COVBAD="$COVBAD $_a(缺痕:${_sk}.red/.state)"; continue; }
  _sw=$(grep -c . "$_src")
  _tw=$(grep -c . "$O/teeth200a.$_a.red")
  _st1=$(awk '{print $1}' "$_st")
  case "$_st1" in
    RED)  NSWRED=$((NSWRED + 1))
          # .state 首行自带的条数（"RED 5"）与 .red 行数撞等值：同一条主张的两把尺，不同文件。
          _st2=$(awk 'NR==1{print $2}' "$_st")
          [ "$_st2" = "$_sw" ] || COVBAD="$COVBAD $_a(态行数$_st2≠痕$_sw)"
          [ "$_sw" -ge 1 ] || COVBAD="$COVBAD $_a(态RED而痕零行)" ;;
    DEAD) NSWDEAD=$((NSWDEAD + 1))
          [ "$_sw" = 0 ] || COVBAD="$COVBAD $_a(态DEAD而痕$_sw行)" ;;
    PASS) NSWPASS=$((NSWPASS + 1)); [ "$_sw" = 0 ] || COVBAD="$COVBAD $_a(态PASS而痕$_sw行)" ;;
    *)    die "臂 $_a 的扫测态首词 [$_st1] 不在 RED/DEAD/PASS 之内（尺=.state 首词 awk）⇒ 三态口径漂了，臂账分母作废（坑 734）" ;;
  esac
  # 跨拓扑对撞：两侧**都有 RESULT 行**（态非 DEAD）时才比名单；DEAD 臂比的是尾串（两侧都零行只能算没证据）。
  if [ "$_st1" = DEAD ]; then
    case " $DN_ARMS " in *" $_a "*) : ;; *) COVBAD="$COVBAD $_a(sweep侧DEAD未登记dn)";; esac
    _tail=$(sed -nE 's/^DEAD rc=[0-9]+ tail=(.*)$/\1/p' "$_st" | head -1)
    _t2=$(cat "$O/teeth200a.$_a.dead" 2>/dev/null)
    [ -n "$_tail" ] || COVBAD="$COVBAD $_a(DEAD而无尾串可撞)"
    [ "$_tail" = "$_t2" ] && NCMPD=$((NCMPD + 1)) || COVBAD="$COVBAD $_a(DEAD尾串不等:[${_tail:-空}]vs[${_t2:-空}])"
  else
    if cmp -s "$_src" "$O/teeth200a.$_a.red"; then NCMP=$((NCMP + 1))
    else COVBAD="$COVBAD $_a(名单不等值:沙箱$_sw/入树$_tw)"; fi
  fi
  NCOV=$((NCOV + 1))
done
[ "$((NSWRED + NSWPASS + NSWDEAD))" = "$NCOVN" ] \
  || die "扫测三态相加 $((NSWRED + NSWPASS + NSWDEAD)) ≠ 臂数 $NCOVN（RED $NSWRED／PASS $NSWPASS／DEAD $NSWDEAD，尺=.state 首词逐臂现数）⇒ 有臂没进账（坑 648①/734）"
[ "$NSWDEAD" = "$NDEADARM" ] || miss="$miss 扫测侧 DEAD $NSWDEAD 臂 ≠ 入树侧 .dead 痕 $NDEADARM 件（尺=两处独立现取）⇒ 有一侧的 T3 换了态，dn 前提要重问（坑 735）"
[ "$NMISS" = 0 ] || miss="$miss 有 $NMISS 条臂的扫测痕不在盘（$COVBAD）⇒ 名单没出处，本腿不许替 teeth 记绿（坑 536/685）"
[ -z "$COVBAD" ] || miss="$miss 出处闸对撞不合：$COVBAD（尺=逐臂 .state 首词 × .red 行数 × cmp × DEAD 尾串整行比对）⇒ 名单掺推演值、跨拓扑不等值或态与痕脱钩（坑 685/734/737）"
[ "$((NCMP + NCMPD))" = "$NCOVN" ] || miss="$miss 跨拓扑闭合臂数 $((NCMP + NCMPD))（名单等值 $NCMP ＋ 尾串等值 $NCMPD）≠ 臂数 $NCOVN（尺=两个循环内计数）⇒ 有臂没对撞（坑 648①）"
# 驱动声明（MUST/NEVER）与**沙箱实测痕**的双向对撞：这是"名单来自实测而不是拍脑袋"那条坑账的正面尺。
NDRVOK=0; DRVBAD=""
for _a in $ARMS_ALL; do
  _sk=${_a%%_*}
  _st=$(awk '{print $1}' "$SWEEPDIR/$_sk.state" 2>/dev/null)
  _want=$(armfield "$_a" 3)
  _must=$(armfield "$_a" 4); _never=$(armfield "$_a" 5)
  [ -n "$_want" ] || { DRVBAD="$DRVBAD $_a(ARMS行抽不出)"; continue; }
  case "$_want" in red|dn|zerored) : ;; *) die "臂 $_a 的驱动声明态 [$_want] 未知（尺=ARMS 第 3 段）⇒ 臂表与消费端口径脱钩（坑 646)";; esac
  _ns=$(grep -c . "$SWEEPDIR/$_sk.red")
  _nm=$(printf '%s\n' $_must | grep -c . || true); [ "${_must:-}" ] || _nm=0
  case "$_want" in
    red)
      [ "$_st" = RED ] || DRVBAD="$DRVBAD $_a(声明red而沙箱态$_st)"
      _m2=$O/close200.$_a.must; printf '%s\n' $_must | grep -v '^$' | LC_ALL=C sort -u > "$_m2"
      _d2=$O/close200.$_a.disk;  LC_ALL=C sort -u "$SWEEPDIR/$_sk.red" > "$_d2"
      _mm=$(comm -23 "$_m2" "$_d2" | grep -c . || true)
      [ "$_mm" = 0 ] || DRVBAD="$DRVBAD $_a(MUST未红$_mm条)"
      # 条数同源（痕里每条都必须进 MUST——否则下一批那格塌了也不红，坑 685 的第二个方向）
      _mx=$(comm -13 "$_m2" "$_d2" | grep -c . || true)
      [ "$_mx" = 0 ] || DRVBAD="$DRVBAD $_a(痕红而名单漏$_mx条)"
      [ "$_nm" = "$_ns" ] || DRVBAD="$DRVBAD $_a(名单$_nm≠痕$_ns)"
      NDRVOK=$((NDRVOK + 1)) ;;
    dn)
      [ "$_ns" = 0 ] || DRVBAD="$DRVBAD $_a(dn而痕红$_ns条)"
      NDRVOK=$((NDRVOK + 1)) ;;
    zerored)
      [ "$_st" = PASS ] || DRVBAD="$DRVBAD $_a(声明zerored而沙箱态$_st)"
      [ "$_ns" = 0 ] || DRVBAD="$DRVBAD $_a(诱饵而痕红$_ns条⇒面基线本身不稳，坑 489)"
      NDRVOK=$((NDRVOK + 1)) ;;
  esac
  for k in $_never; do
    grep -qxF "$k" "$SWEEPDIR/$_sk.red" && DRVBAD="$DRVBAD $_a(不许塌的$k塌了)"
    grep -qF "check(\"$k\"" "$FACE200" || DRVBAD="$DRVBAD $_a(NEVER名$k在面件无落点)"
    case " $_must " in *" $k "*) DRVBAD="$DRVBAD $_a(MUST与NEVER重名$k)";; esac
  done
  rm -f "$O/close200.$_a.must" "$O/close200.$_a.disk"
done
[ "$NDRVOK" = "$NCOVN" ] || miss="$miss 驱动声明腿只闭上 $NDRVOK/$NCOVN 臂（$DRVBAD）⇒ 名单与实测痕（沙箱侧）不对撞，反证腿的绿没有出处（坑 685/662）"
# 旁证腿①canary200：C 臂只把 :642 的错误串尾追一个 X ⇒ 红集合必变且 got 全带 X，
#   这条证据封住"沙箱吃了陈旧产物"这种归因（T3 的 DEAD 不能赖给构建拓扑）。
[ -s "$CANARYDIR/canary200.log" ] || die "缺 $CANARYDIR/canary200.log（坑 536）⇒ T3 的 dn 前提没有旁证腿"
CNRED=$(grep -c . "$CANARYDIR/C.red" 2>/dev/null); CNRED=${CNRED:-0}
# got 侧行尾带 X、want 侧不带——这才是"这次注入"的指纹（旧尺找 " X" 带空格，实测串是 REPLYX ⇒ 恒 0 假红，坑 653）。
CNX=$(grep -cE '^got .*X$' "$CANARYDIR/C.got" 2>/dev/null); CNX=${CNX:-0}
CNW=$(grep -cE '^want=.*X$' "$CANARYDIR/C.got" 2>/dev/null); CNW=${CNW:-0}
C2ST=$(awk '{print $1}' "$CANARYDIR/C2.state" 2>/dev/null)
[ "$CNRED" -ge 1 ] || miss="$miss canary C 臂（只尾追错误串 X）零红 ⇒ 沙箱构建没吃到改动，本节的 sweep 读数全作废（坑 685）"
[ "$CNX" -ge 1 ] && [ "$CNW" = 0 ] || miss="$miss canary C 臂红 $CNRED 条，但 got 尾追 X $CNX 行 / want 尾追 X $CNW 行（须 got>=1 且 want==0）⇒ 红因不是这次注入，出处闸空转（坑 638/653）"
[ "$C2ST" = DEAD ] || miss="$miss canary C2 态 [$C2ST] ≠ DEAD ⇒ T3 的 dn 前提（判界一废即按对端长度分配）这轮没复现，须重问注入形（坑 735/658）"
# 旁证腿②probe200：同一份注入件走两条构建管线必须同值，否则"红集合可跨拓扑引用"这条前提不成立。
[ -s "$PROBELOG" ] || die "缺 $PROBELOG（坑 536）⇒ 红集合的拓扑无关性没有定案腿，§2b 的 cmp 是拿两侧不同拓扑硬比"
PJ=$(grep -cE '^PROBE200: OK ' "$PROBELOG")
[ "$PJ" = 1 ] || die "probe200 判定行命中 $PJ ≠ 1（尺=行首锚 grep -cE）⇒ 那条腿没善终或印了多行，本腿不替它记绿（坑 648②/561）"
# 第二级必须锚在「红 N 条」上：直接 grep -oE '[0-9]+' 会先命中臂名 P1/P2 自己带的数字
#   （实测把 1/1 抽成 1/2，两槽"不等"的红因是尺而不是数据，坑 648②）。
XP1=$(grep -oE '^P1（入树管线）红 [0-9]+ 条' "$PROBELOG" | grep -oE '红 [0-9]+ 条' | grep -oE '[0-9]+' | head -1)
XP2=$(grep -oE '^P2（沙箱管线）红 [0-9]+ 条' "$PROBELOG" | grep -oE '红 [0-9]+ 条' | grep -oE '[0-9]+' | head -1)
XR1=$(grep -oE '^R1 态=[A-Z]+ 红 [0-9]+ 条' "$PROBELOG" | grep -oE '[0-9]+ 条' | grep -oE '[0-9]+' | head -1)
XR2=$(grep -oE '^R2 态=[A-Z]+ 红 [0-9]+ 条' "$PROBELOG" | grep -oE '[0-9]+ 条' | grep -oE '[0-9]+' | head -1)
for v in XP1 XP2 XR1 XR2; do
  case "${!v:-}" in ''|*[!0-9]*) die "probe200 的 $v 抽不出纯数字（实测 [${!v:-空}]，尺=行首锚 + 两段 grep -oE）⇒ 那条腿的判定串形变了（坑 648②/653)";; esac
done
[ "$XP1" = "$XP2" ] || miss="$miss probe 两管线红 $XP1/$XP2 不同值 ⇒ 红集合不能跨构建拓扑引用，出处侧须回查（坑 734）"
[ "$XR1" = 0 ] && [ "$XR2" = 0 ] || miss="$miss probe 还原复跑红 $XR1/$XR2 条 ≠ 0/0 ⇒ 有残留，本节的读数作废（坑 528/561）"
say "  出处闸：扫测 $NCOVN 臂（RED $NSWRED／PASS $NSWPASS／DEAD $NSWDEAD，三态相加＝臂数）｜跨拓扑 名单等值 $NCMP ＋ 尾串等值 $NCMPD ＝ $((NCMP + NCMPD)) 臂｜缺痕 $NMISS 件｜驱动声明腿闭上 $NDRVOK/$NCOVN 臂｜canary C 红 $CNRED 条 got 带 X $CNX 行、C2 态 $C2ST｜probe 判定行 $PJ 条、两管线 $XP1/$XP2 还原 $XR1/$XR2"
S2A=$NFA; S2B=$NSA; S2C=$RSTR; S2D=$NPFIX; S2F=$NZERO
S2G=$ZDECL; S2H=$NCMP; S2I=$NCOVN; S2J=$NMISS
S2K=$NSWDEAD; S2L=$NDN; S2M=$NNAMES; S2N=$T8M_N; S2O=$T8V_N
# §9 的判定行槽位一律吃这些**冻结值**（坑 662①：算完即冻）。批 197 比批 196 多出的五格
#   （逐臂合计、扫测覆盖、驱动声明腿、canary 红条、probe 两管线）也在这里一次冻完，
#   否则它们和后面的 §5～§8 同名循环变量同处一个文件作用域，终局插值可能读到被覆写的值。
S2P=$NTOT_RED; S2Q=$NCOV; S2R=$NDRVOK; S2S=$CNRED; S2T=$XP1; S2U=$XP2; S2V=$NCMPD
[ "$S2D" = 0 ] || say "  注意：命名空间越界计数非零（$S2D 条），上面的 miss 已记账，本腿不会打印 OK 判定行"

say "== 3) teeth200a 现盘（与 step200 §4b 同尺但独立读，不互抄）=="
TL=$O/teeth200a.log
[ -s "$TL" ] || die "缺 $TL 或零字节（坑 536）⇒ 反证腿没跑完就收盘，本腿不替它记绿"
# 落点尺：本批首行是「[落点自证] LOG=…  O=…  尺=teeth200a」（坑 656 的闸）⇒ 抽取式认的是**行内** O=，
#   不是行首「落点 O=」（那是 step/close 的形，照抄抽成空，坑 653）。
TLO=$(grep -m1 -oE '(^|[^A-Za-z_])O=[^[:space:]]+' "$TL" | tail -1 | sed -E 's/.*O=//')
[ -n "$TLO" ] || die "从 $TL 抽不出落点 O=（尺=非字母下划线前缀 + 行内 O= 词元）⇒ 落点自证串形变了（坑 656/653）"
[ "$TLO" = "$O" ] || miss="$miss teeth200a.log 落点 [$TLO] 与本腿 \$O [$O] 不等 ⇒ 读的是别的盘的痕（坑 656）"
nTOK=$(grep -cE '^TEETH200A: OK ' "$TL"); [ "$nTOK" = 1 ] || miss="$miss teeth 判定行实测 $nTOK 条 ≠ 1（尺=行首锚）"
# 异常痕：**TRAP-RESTORE 也计红**（坑 738 修好之后，这条痕只在半途退出时出现——出现即"九臂没跑完"，
#   而臂表那几把尺会拿到旧盘 .red，静默过关比红更糟）。
for pat in 'NEEDS-LOOK' 'FATAL' 'INJECT-FAIL' 'BUILD-FAIL' 'TRAP-RESTORE'; do
  c=$(grep -c "$pat" "$TL")
  [ "$c" = 0 ] || miss="$miss teeth 含 $pat 痕 $c 行 ⇒ 有臂不合格却仍走了后续腿，或该轮半途退出（坑 561/684/738）"
done
# 臂表两侧**同名集合**对撞（不只数条数）：条数等而名单不同＝臂被换了名，红集合的归因整段作废。
#   ARMS 是**多行数组**（批 197 形），母本那条「s/^ARMS=\(([^)]*)\)/\1/p」只认单行形 ⇒ 抽成空、
#   于是"名单撞平"退化成"两个空串相等"的恒真（坑 653 的假白名单形）。改成区间取行 + 取首字段。
ARMLIST=$(sed -nE '/^ARMS=\(/,/^\)/p' "$DRV" | grep -oE "^  '[A-Za-z0-9_]+" | sed "s/^  '//" | LC_ALL=C sort)
NTARM=$(printf '%s\n' "$ARMLIST" | grep -c .)
[ "$NTARM" -gt 0 ] || die "从 $DRV 抽不出 ARMS 臂名（实测 $NTARM 条，尺=区间 sed + 行首引号锚）⇒ 驱动臂表形变了（坑 653）"
MYLIST=$(printf '%s\n' $ARMS_ALL | LC_ALL=C sort)
[ "$ARMLIST" = "$MYLIST" ] || miss="$miss teeth 臂名集合 [$(paste -sd, <<<"$ARMLIST")] ≠ 本腿臂表 [$(paste -sd, <<<"$MYLIST")]（尺=两侧 sort 同法整列比）⇒ §0/§2 的红串是在替别的臂说话（坑 683）"
[ "$NTARM" = "$TEETH_N" ] || miss="$miss teeth 驱动臂表实测 $NTARM ≠ 锚 $TEETH_N（批 197：8 注入臂 + 1 注释诱饵）⇒ 尺子数不出臂（坑 646）"
# 声明态分桶由驱动现取（不吃 teeth 的判定行）：red/dn/zerored 三桶相加必须等于臂数，且与 §臂表一致。
NREDDECL=0; NDNDECL=0; NZERODECL=0
for _a in $ARMS_ALL; do
  case "$(armfield "$_a" 3)" in
    red) NREDDECL=$((NREDDECL + 1)) ;;
    dn) NDNDECL=$((NDNDECL + 1)) ;;
    zerored) NZERODECL=$((NZERODECL + 1)) ;;
    *) die "臂 $_a 的驱动声明态抽不出或不在三桶内（实测 [$(armfield "$_a" 3)]）（坑 646）" ;;
  esac
done
[ "$((NREDDECL + NDNDECL + NZERODECL))" = "$NTARM" ] \
  || die "驱动声明态分桶 $((NREDDECL + NDNDECL + NZERODECL)) ≠ 臂数 $NTARM（尺=逐臂 cut 取第 3 段现数）⇒ 有臂没进账（坑 648①）"
[ "$NDNDECL" = "$NDN" ] || die "驱动 dn 臂数 $NDNDECL ≠ 本腿 dn 名单 $NDN（尺=两处独立现取）⇒ dn 归属两边不同源（坑 735）"
[ "$NZERODECL" = "$NDEN" ] || die "驱动诱饵（zerored）臂数 $NZERODECL ≠ 本腿诱饵名单 $NDEN（尺同上）（坑 489）"
# 每臂的「态=」行：九臂必须各印一条（DEAD 臂印 态=DEAD，其余印 态=$st）——这条尺证"臂都走完了"。
# 六词名单来自驱动（red/dn/zerored/noteeth/dead）＋ teeth 自己大写印的 DEAD：形变了当场数不出，
#   而不是宽松到把别的行算进来（坑 646）。
NST=$(grep -cE '^[A-Za-z0-9_]+ 态=(red|dn|noteeth|zerored|dead|DEAD) ' "$TL")
[ "$NST" = "$TEETH_N" ] || miss="$miss teeth 态行实测 $NST ≠ 臂数 $TEETH_N（尺=行首臂名锚）⇒ 有臂没走完没落痕（坑 536/648②）"
# 名单对撞行只对 red 臂打印 ⇒ 条数必须等 $NREDDECL（批 196 是"合格标记两形并收"，本批换 dn/zerored 分桶口径）。
NCOLL=$(grep -cE '^[A-Za-z0-9_]+ 名单对撞：扫测实测红 [0-9]+ 条 / 本腿必红 [0-9]+ 条' "$TL")
[ "$NCOLL" = "$NREDDECL" ] || miss="$miss 名单对撞行 $NCOLL 条 ≠ red 臂声明 $NREDDECL 条（尺=行首锚 × 驱动第 3 段）⇒ 有一条声明要红的臂没与扫测对撞（坑 685）"
# 面基数与基线面两条自证行，都是"判定行之外"的第二通道（teeth 自己也在开局算，本腿独立再撞）。
TWC=$(sed -nE 's/^面基数 WANT=([0-9]+)（尺=.*/\1/p' "$TL" | tail -1)
chknum TWC "$TWC"
[ "$TWC" = "$WANT200" ] && [ "$TWC" = "$NNAMES" ] \
  || miss="$miss teeth 自报面基数 $TWC ≠ 锚 $WANT200 或 ≠ 本腿面件字面量全集 $NNAMES（尺=三处独立现取）⇒ 基数口径漂了（坑 700）"
TBASE=$(sed -nE 's/^基线面：pass=([0-9]+) fail=([0-9]+) OK.*/\1 \2/p' "$TL" | tail -1)
read -r tbp tbf <<<"${TBASE:-NONE NONE}"
for v in tbp tbf; do chknum "$v" "${!v}"; done
[ "$tbf" = 0 ] && [ "$tbp" = "$WANT200" ] \
  || miss="$miss teeth 基线面读数 pass=$tbp fail=$tbf 不是 $WANT200/0 ⇒ 注入前就不全绿，九臂的红无法归因（坑 489/668）"
# 起点两枚（本批反证腿只动 transport.cj 与 200A 面件，key.cj/ssh.cj 不在注入面里）。
R0=$(sed -nE 's/^起点 sha12：transport\.cj=([0-9a-f]{12}) 行数=([0-9]+) \/ t_sshwire200\.cj=([0-9a-f]{12}) 行数=([0-9]+)$/\1 \2 \3 \4/p' "$TL" | tail -1)
read -r t0 tl0 f0 fl0 <<<"${R0:-NONE 0 NONE 0}"
for v in t0 f0; do chkhex "$v" "${!v}"; done
chknum tl0 "$tl0"; chknum fl0 "$fl0"
[ "$t0" = "$WANT_TR_SHA" ] || miss="$miss teeth 起点 transport.cj=$t0 ≠ 本批锚 $WANT_TR_SHA ⇒ 反证腿量的不是入树后的形状（坑 651）"
[ "$f0" = "$SHA200" ] || miss="$miss teeth 起点 200A 面件=$f0 ≠ 本批锚 $SHA200 ⇒ 面在反证腿之后又被改形（坑 631）"
[ "$tl0" = "$WANT_TR_LINES" ] && [ "$fl0" = "$WANT_FACE200_LINES" ] \
  || miss="$miss teeth 起点行数 transport=$tl0（锚 $WANT_TR_LINES）／面=$fl0（锚 $WANT_FACE200_LINES）不等 ⇒ sha 同而行数不同是自相矛盾（坑 646）"
# ---- 判定行反抽（整行锚定 + 逐槽数字闸，坑 648②/653）----
TJ=$(grep -m1 '^TEETH200A: OK ' "$TL")
TB=$(printf '%s\n' "$TJ" | sed -nE 's/^TEETH200A: OK 臂数 ([0-9]+)（有判定行 ([0-9]+)、DEAD ([0-9]+)；其中红>=1 的 ([0-9]+) 臂、诱饵零红 ([0-9]+) 臂、无牙登记 ([0-9]+) 臂）｜.*/\1 \2 \3 \4 \5 \6/p' | tail -1)
read -r TN TNRES TNDEAD TNRED TNZEROARM TNNOTE <<<"${TB:-NONE NONE NONE NONE NONE NONE}"
for v in TN TNRES TNDEAD TNRED TNZEROARM TNNOTE; do chknum "$v" "${!v}"; done
[ "$TN" = "$TEETH_N" ] || miss="$miss teeth 判定行臂数 $TN ≠ 锚 $TEETH_N（尺=整行锚 sed）（坑 648①）"
[ "$((TNRES + TNDEAD))" = "$TN" ] || miss="$miss teeth 臂账不闭合：有判定行 $TNRES ＋ DEAD $TNDEAD ≠ 臂数 $TN（尺=同行两数）（坑 648①）"
[ "$((TNRED + TNZEROARM + TNNOTE))" = "$TNRES" ] \
  || miss="$miss teeth 红账不闭合：红>=1 $TNRED ＋ 诱饵零红 $TNZEROARM ＋ 无牙 $TNNOTE ≠ 有判定行 $TNRES（尺=同行三数；母本那条 NRED+NDEAD==N 会把诱饵臂漏到账外）（坑 648①）"
# dn 臂的两半读数：DEAD 记进 TNDEAD、全绿记进 TNNOTE ⇒ 两者相加必须恰等于 dn 名单数（本批 1）。
[ "$((TNDEAD + TNNOTE))" = "$NDN" ] \
  || miss="$miss dn 臂两半读数不等：DEAD $TNDEAD ＋ 无牙 $TNNOTE ≠ dn 名单 $NDN（尺=判定行两槽 × 本腿臂表）⇒ 有非 dn 臂折进了这两桶（坑 735/648②）"
[ "$TNZEROARM" = "$NDEN" ] || miss="$miss teeth 诱饵零红槽 $TNZEROARM ≠ 诱饵名单 $NDEN（尺=判定行 × 臂表）⇒ 诱饵没零红或有真臂被记成诱饵（坑 489）"
[ "$TNRED" = "$NREDDECL" ] || miss="$miss teeth 红臂数 $TNRED ≠ 驱动声明 red 臂数 $NREDDECL（尺=判定行 × ARMS 第 3 段）⇒ 有一条声明要红的臂实际没红（名单是推演值，坑 685）"
# 恒等式槽：判定行那句「面基数 $WANT 恒等式逐臂成立」的基数必须撞本腿的三把尺。
TIDN=$(printf '%s\n' "$TJ" | sed -nE 's/^.*｜面基数 ([0-9]+) 恒等式逐臂成立｜.*/\1/p' | tail -1)
chknum TIDN "$TIDN"
[ "$TIDN" = "$WANT200" ] && [ "$TIDN" = "$TWC" ] \
  || miss="$miss teeth 判定行基数 $TIDN ≠ 锚 $WANT200 或 ≠ 开局自证行 $TWC ⇒ 同一腿两个时刻两套值（坑 668）"
# **恒等式的第二通道**（本腿自己从每臂 run.log 现取 pass/fail 相加撞基数，不吃 teeth 那句"逐臂成立"）：
NIDOK=0; NIDBAD=""
for _a in $ARMS_ALL; do
  _lf=$O/teeth200a.$_a.run.log
  [ -s "$_lf" ] || { NIDBAD="$NIDBAD $_a(无run.log)"; continue; }
  grep -q '^RESULT: ' "$_lf" || continue          # DEAD 臂没有 RESULT 行，不进恒等式账（与 teeth 同口径）
  _ip=$(grep -oP '^pass=\K[0-9]+' "$_lf" | tail -1); _if=$(grep -oP '^pass=[0-9]+ fail=\K[0-9]+' "$_lf" | tail -1)
  case "$_ip$_if" in ''|*[!0-9]*) NIDBAD="$NIDBAD $_a(pass/fail槽非数字)"; continue;; esac
  [ "$((_ip + _if))" = "$WANT200" ] && NIDOK=$((NIDOK + 1)) || NIDBAD="$NIDBAD $_a(pass$_ip+fail$_if≠$WANT200)"
done
[ -z "$NIDBAD" ] || miss="$miss 恒等式本腿复算不合：$NIDBAD（尺=逐臂 run.log 的 ^pass= 行两槽现取相加撞基数）⇒ teeth 那句「恒等式逐臂成立」没有第二通道（坑 662/648①）"
[ "$NIDOK" = "$TNRES" ] || miss="$miss 恒等式通过臂数 $NIDOK ≠ teeth 有判定行的臂 $TNRES（尺=两处独立现取）⇒ 有一臂的 RESULT 行没被两边同时承认（坑 648①）"
# 互异：判定行「互异 $TUP 对 0 相同」＋ 开局「互异核」行 ＋ 本腿按 C(k,2) 复算，三通道同值。
TUP=$(printf '%s\n' "$TJ" | sed -nE 's/^.*｜互异 ([0-9]+) 对 0 相同｜.*/\1/p' | tail -1)
chknum TUP "$TUP"
TUH=$(sed -nE 's/^互异核：红集合两两比对 ([0-9]+) 对、相同 0 对（尺=.*/\1/p' "$TL" | tail -1)
chknum TUH "$TUH"
[ "$TUP" = "$TUH" ] || miss="$miss teeth 互异对数两处不等：判定行 $TUP vs 开局互异核行 $TUH（尺=两条整行锚）⇒ 同一腿两刻两套账（坑 668）"
# 复算域＝**有判定行的臂**（与 teeth 同域），不是"红集合非空的臂"：诱饵臂 T9 的 .red 是零字节，
#   它照样进配对（空集与非空集天然互异），否则本腿算 C(7,2)=21 而上游算 C(8,2)=28（坑 710 报的
#   "有臂被遮"其实是域不同源）。DEAD 臂（无 RESULT 行）两侧都不进账。
NNZ=0; NU2=""
for _a in $ARMS_ALL; do
  _lf=$O/teeth200a.$_a.run.log
  { [ -s "$_lf" ] && grep -q '^RESULT: ' "$_lf"; } || continue
  [ -f "$O/teeth200a.$_a.red" ] || { NU2="$NU2 NORED_$_a"; NNZ=$((NNZ + 1)); continue; }
  NNZ=$((NNZ + 1)); NU2="$NU2 $(hex12 "$O/teeth200a.$_a.red")"
done
NUU=$(printf '%s\n' $NU2 | LC_ALL=C sort -u | grep -c .)
[ "$NUU" = "$NNZ" ] || die "本腿复算红集合不互异：$NNZ 个非空集只配出 $NUU 个 sha12（尺=同名 .red 的 sha256-12 去重）⇒ 两条注入供养同一格（坑 648②/489）"
PAIRME=$((NNZ * (NNZ - 1) / 2))
[ "$PAIRME" = "$TUP" ] || miss="$miss 互异对数三通道不等：本腿 C($NNZ,2)=$PAIRME vs teeth $TUP/$TUH（尺=有判定行臂数现取后组合数）⇒ 有臂的红集合被遮或两侧域不同源（坑 710）"
# 还原两件 + 复跑串（判定行末与「还原复跑：」行两处，加本腿现盘，三通道）。
TRS=$(printf '%s\n' "$TJ" | sed -nE 's/^.*｜还原两件 sha12 ([0-9a-f]{12})\/([0-9a-f]{12}) 撞起点、复跑 pass=([0-9]+) fail=([0-9]+)$/\1 \2 \3 \4/p' | tail -1)
read -r rt rf rp rfail <<<"${TRS:-NONE NONE 0 0}"
for v in rt rf; do chkhex "$v" "${!v}"; done
for v in rp rfail; do chknum "$v" "${!v}"; done
[ "$rt" = "$t0" ] && [ "$rf" = "$f0" ] || miss="$miss 还原两枚 $rt/$rf ≠ 起点两枚 $t0/$f0 ⇒ 判定句「撞起点」没闭合（坑 561）"
[ "$rt" = "$NOW_TR" ] && [ "$rf" = "$NOW_FACE" ] || miss="$miss 还原两枚 $rt/$rf ≠ 本腿现盘 $NOW_TR/$NOW_FACE ⇒ 反证腿带着注入痕进了后续腿（坑 561/668）"
[ "$rp" = "$WANT200" ] && [ "$rfail" = 0 ] \
  || miss="$miss 还原复跑 pass=$rp fail=$rfail 不是 $WANT200/0 ⇒ 面没回到全绿，本批后续腿的读数起点作废（坑 528/561）"
grep -qE "^还原复跑：pass=$rp fail=$rfail（两件 sha12 撞起点、注入痕 0 件）$" "$TL" \
  || miss="$miss teeth 缺整行锚定的「还原复跑」串（锚值全来自本腿现算：$rp/$rfail）⇒ 复跑账与判定行不同刻（坑 662/648②）"
# 注入痕残留：两件产品/面件里不得再有 TEETH200A 标记串（这是"注入没还原"最直接的形）。
INH_T=$(grep -c 'TEETH200A ' "$REPO/$TR1" 2>/dev/null); INH_F=$(grep -c 'TEETH200A ' "$FACE200" 2>/dev/null)
[ "$INH_T" = 0 ] && [ "$INH_F" = 0 ] || miss="$miss 注入痕残留 transport=$INH_T face=$INH_F（尺=grep -c 'TEETH200A '）⇒ 反证腿没还原净（坑 528/561）"
# 反抽自证行（坑 662）：teeth 自己那条闭合式必须落盘，且与本腿算出的同名数一致。
grep -qE "^TEETH200A: 反抽自证通过 \[臂数 $TN（有判定行 $TNRES、DEAD $TNDEAD；其中红>=1 的 $TNRED 臂、诱饵零红 $TNZEROARM 臂、无牙登记 $TNNOTE 臂）\]（两条闭合式 $TNRES\+$TNDEAD==$TN、$TNRED\+$TNZEROARM\+$TNNOTE==$TNRES）$" "$TL" \
  || miss="$miss teeth 的反抽自证行缺失或与本腿反抽值不同刻（本腿值：臂 $TN/行 $TNRES/DEAD $TNDEAD/红 $TNRED/零红 $TNZEROARM/无牙 $TNNOTE）（坑 662/648②）"
# 新鲜度（坑 499/656）：痕必须新于它验过的每一件事，否则"改了没重跑"会静默过关。
for pair in "$DRV:驱动脚本" "$FACE200:200A 面件" "$REPO/$TR1:transport.cj"; do
  _f=${pair%%:*}; _l=${pair##*:}
  [ "$TL" -nt "$_f" ] || miss="$miss teeth200a.log 不比$_l（$_f）新 ⇒ 它改了而反证腿没重跑，红集合是旧盘的（坑 499/651）"
done
say "  teeth 现盘：落点 $TLO 撞平｜判定行 $nTOK 条｜臂表 $NTARM 条且名单整列撞平｜驱动分桶 red $NREDDECL／dn $NDNDECL／zerored $NZERODECL（相加 $NTARM）｜态行 $NST｜名单对撞行 $NCOLL｜基数 面件 $NNAMES＝开局 $TWC＝判定 $TIDN＝锚 $WANT200｜基线面 $tbp/$tbf｜起点 $t0/$f0（行 $tl0/$fl0）撞锚｜还原 $rt/$rf==现盘 复跑 $rp/$rfail｜注入痕 $INH_T/$INH_F｜臂账 $TNRES+$TNDEAD==$TN、$TNRED+$TNZEROARM+$TNNOTE==$TNRES、$TNDEAD+$TNNOTE==$NDN｜恒等式复算 $NIDOK/$TNRES｜互异 本腿 C($NNZ,2)=$PAIRME ==判定行 $TUP ==互异核 $TUH｜异常痕 0"
T_EMPTY=$TNZEROARM; T_NU=$NUU; T_NZ=$NNZ; T_TN=$TN; T_RES=$TNRES; T_DEAD=$TNDEAD; T_NOTE=$TNNOTE; T_PAIR=$TUP
S3A=$TN; S3B=$TNRES; S3C=$TNDEAD; S3D=$TNRED; S3E=$TNZEROARM; S3F=$TNNOTE
S3G=$NIDOK; S3H=$PAIRME; S3I=$TUP; S3J=$TWC; S3K=$NCOLL; S3L=$NST

say "== 4) order191 现盘 + 牙串 + 台架↔仓内对拍（对拍清单 14 件，见头注的理由）=="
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
[ "${xON:-?}" = "$ON" ] && [ "${xTEN:-?}" = "$TEN" ] && [ "${xTESHA:-?}" = "$TE_SHA" ] \
  || miss="$miss step200 印的 order191 臂账/牙串 [${xON:-?} ${xTEN:-?} ${xTESHA:-?}] ≠ 本腿现取 [$ON $TEN $TE_SHA] ⇒ 两条腿量的不是同一份现盘（坑 690/651/741）"
# 对拍清单 ＝ art200 的 ART200_SYNC 同一份（14 件，头注已记理由）。本批**删两件**：
#   rebase200.sh（src/verify 产品面零字节 ⇒ baseline.json 不重定，没有这条腿）、
#   vshape200.py（200A 的输入是面内手写字节序列，无外部权威向量、无源形尺）；
#   **加三件**：snap200.sh（快照腿，坑 581 的 facecheck 接在它里面）、chglist.sh（坑 649 根治件，§1 在吃它）、
#   probe200.sh（跨拓扑定案腿，§2b 在吃它）。清单与实有脱节必须**当场 FATAL**，不许静默跳件（坑 638）。
PAIRS=( order191.sh teeth200a.sh step200.sh close200.sh art200.sh snap200.sh chglist.sh
        sweep200.sh canary200.sh probe200.sh copycheck.py jlint.py jlintself.sh jlintchain.sh )
NPAIRWANT=${#PAIRS[@]}
[ "$NPAIRWANT" = 14 ] || die "对拍清单实测 $NPAIRWANT 件 ≠ 本批声明 14 件（尺=数组长度现取）⇒ 与 art200 的 ART200_SYNC 不同源，两份清单分叉就是覆盖账的洞（坑 666）"
NSYNC=$(sed -nE 's/^SYNC=\$\{ART200_SYNC:-"([^"]*)"\}/\1/p' "$GG/art200.sh" | tr ' ' '\n' | grep -c .)
[ "$NSYNC" = "$NPAIRWANT" ] || die "art200 的 SYNC 实测 $NSYNC 件 ≠ 本腿 PAIRS $NPAIRWANT 件（尺=两侧现取计数）⇒ 台架回灌少件（坑 666）"
SYNC1=$(sed -nE 's/^SYNC=\$\{ART200_SYNC:-"([^"]*)"\}/\1/p' "$GG/art200.sh" | tr ' ' '\n' | grep . | LC_ALL=C sort)
PAIRS1=$(printf '%s\n' "${PAIRS[@]}" | LC_ALL=C sort)
XDIFF=$(LC_ALL=C comm -3 <(printf '%s\n' "$SYNC1") <(printf '%s\n' "$PAIRS1")); rx=$?
[ "$rx" = 0 ] || die "comm 退出码 $rx（尺=双 <(…) 操作数 + 现取 rc）⇒ 清单对撞没跑成，不许拿空输出当「两份清单一致」（坑 660/691）"
[ -n "$SYNC1" ] && [ -n "$PAIRS1" ] || die "清单对撞的输入为空（SYNC $(printf '%s\n' "$SYNC1" | grep -c .) 条／PAIRS ${#PAIRS[@]} 条）⇒ 抽取式没落点（坑 660）"
[ -z "$XDIFF" ] || miss="$miss PAIRS 与 art200 的 SYNC 名单不等，差异 [$(printf '%s\n' "$XDIFF" | tr '\n' ' ')]（尺=comm -3 两侧全等）⇒ 回灌与对拍量的不是同一批件（坑 666）"
NPAIR=0; PAIRMISS=""
for f in "${PAIRS[@]}"; do
  [ -s "$GG/$f" ] || { PAIRMISS="$PAIRMISS $f(仓内缺)"; continue; }
  [ -s "$G/$f" ] || { PAIRMISS="$PAIRMISS $f(台架缺)"; continue; }
  NPAIR=$((NPAIR + 1))
  cmp -s "$G/$f" "$GG/$f" || PAIRMISS="$PAIRMISS $f(不同字节)"
done
[ "$NPAIR" = "$NPAIRWANT" ] || die "台架↔仓内对拍只走了 $NPAIR 件 ≠ 清单 $NPAIRWANT 件（缺：${PAIRMISS:-无}）⇒ 有链件没入仓，本腿拿它当已交付是假话（坑 648②/536）"
[ -z "$PAIRMISS" ] || miss="$miss 台架↔仓内对拍红：$PAIRMISS（尺=cmp -s，同字节 $NPAIR/$NPAIRWANT 件）⇒ 跑的不是入仓件（坑 542）"
say "  order191 ${ON}/${OP}/${OF} 锚 $ORDER_N｜守卫 [$GS/$GL 行/发布点 $GPUB] 撞本腿现算｜牙串 $TEN 条 $TE_SHA（step200 侧同值）｜对拍同字节 $NPAIR/$NPAIRWANT 件（清单与 art200 SYNC comm 全等）"

say "== 5) 全量三轮现盘自洽（读 $O/g0.log，锚件 g0.log.pre200 只作对照）=="
[ -s "$O/g0.log" ] || die "缺 $O/g0.log（坑 536）⇒ 全量没跑，本腿没有对象"
N3=$(grep -cE '^round[0-9]+ rc=0 exc=0 pass=[0-9]+ fail=0 [0-9]{2}:[0-9]{2}:[0-9]{2}$' "$O/g0.log")
[ "$N3" = 3 ] || miss="$miss g0.log 合格轮 $N3 ≠ 3（尺=整行锚定，含时刻段）"
UP=$(sed -nE 's/^round[0-9]+ rc=0 exc=0 pass=([0-9]+) fail=0 .*$/\1/p' "$O/g0.log" | LC_ALL=C sort -u)
[ "$(printf '%s\n' "$UP" | grep -c .)" = 1 ] || miss="$miss g0 三轮 pass 数不唯一（$(printf '%s\n' "$UP" | tr '\n' ' ')）⇒ 面数自己在漂（坑 648②）"
FULLGOT=$(head -1 <<<"$UP"); chknum FULLGOT "$FULLGOT"
[ "$(sed -nE 's/^round[0-9]+ rc=0 exc=0 pass=[0-9]+ fail=0 ([0-9]{2}:[0-9]{2}:[0-9]{2})$/\1/p' "$O/g0.log" | grep -c .)" = 3 ] \
  || miss="$miss 时刻串抽取不齐 3 行（坑 648②）"
# 新鲜度三件：全量必须晚于**入树腿动过的每一件事**。本批 src 零字节，所以 src 侧只作旁证
#   （撞锚由 §0 管），真正要有牙的是面件与注册件——它们决定 15800 这个数（坑 499）。
for pair in "$FACE200:200A 面件" "$MAIN200:main.cj 注册件" "$REPO/$TR1:transport.cj"; do
  _f=${pair%%:*}; _l=${pair##*:}
  [ "$O/g0.log" -nt "$_f" ] || miss="$miss g0.log 不比$_l 新 ⇒ 全量跑在它落盘之前，读的是旧树（坑 499）"
done
[ -s "$O/g0.log.pre200" ] || die "缺起点锚 $O/g0.log.pre200（坑 528/536）⇒ 跨批对照没有对照侧（坑 652）"
[ "$(grep -cE '^round[0-9]+ rc=0 exc=0 pass=[0-9]+ fail=0 [0-9]{2}:[0-9]{2}:[0-9]{2}$' "$O/g0.log.pre200")" = 3 ] \
  || miss="$miss g0.log.pre200 合格轮不是 3（对照侧本身不合格）"
BASEGOT=$(sed -nE 's/^round1 rc=0 exc=0 pass=([0-9]+) fail=0 .*$/\1/p' "$O/g0.log.pre200" | head -1)
chknum BASEGOT "$BASEGOT"
# 起点锚的第二通道：批 196 的收盘判定行（坑 652 只钉"差值可归因"——两侧不同刻，但都声称是批 196 收盘态）。
#   $CLOSE_PREV 件名是 close199.log（脚本号＝批号＋3 的旧例），别被 199 骗成批 195。
[ -s "$CLOSE_PREV" ] || die "缺上一批收盘痕 $CLOSE_PREV（尺=-s，坑 536）⇒ 基数没有第二通道"
PREVF=$(grep -m1 -oE '全量三轮 [0-9]+/轮 fail=0' "$CLOSE_PREV" | sed -nE 's/^全量三轮 ([0-9]+)\/轮 fail=0$/\1/p')
[ -n "$PREVF" ] || die "从 $CLOSE_PREV 抽不出「全量三轮 N/轮」（尺=整词锚定 + 整行替换）⇒ 上一批判定行形变了，先怀疑尺（坑 653）"
chknum PREVF "$PREVF"
[ "${PREVF:-NONE}" = "$BASEGOT" ] || miss="$miss 基数两通道不等：g0.log.pre200 的 round1=$BASEGOT vs 批 196 收盘判定行=$PREVF ⇒ pre200 那份究竟是哪个时刻的读数（坑 652/651）"
[ "$((BASEGOT + N_STATIC))" = "$FULLGOT" ] || miss="$miss 全量恒等式断：起点 $BASEGOT ＋ 200A 执行态 $N_STATIC ≠ 现盘 $FULLGOT（坑 662）"
# 第三个数也要钉：本批主张**只涨这张面**（src 零字节 ⇒ 别处不可能涨）。撞常量锚，否则"涨了 23 却说不清
#   是不是 200A 涨的"这种同值巧合没有对照侧（比如旧面被重注册一遍也会 +N）。
[ "$BASEGOT" = "$WANT_FULL_BASE" ] || miss="$miss 基数 $BASEGOT ≠ 锚 $WANT_FULL_BASE（批 196 收盘实测）⇒ 起点不是上一批那一轮（坑 651）"
[ "$FULLGOT" = "$WANT_FULL" ] || miss="$miss 全量 $FULLGOT ≠ 锚 $WANT_FULL（$WANT_FULL_BASE + $WANT_FULL_PLUS）⇒ 净增不是 23 条（坑 648①）"
[ "$((WANT_FULL_BASE + WANT_FULL_PLUS))" = "$WANT_FULL" ] || die "常量锚自己不自洽：$WANT_FULL_BASE + $WANT_FULL_PLUS ≠ $WANT_FULL（尺=三枚常量现算）⇒ 锚抄错（坑 648②）"
[ "${xFULL:-?}" = "$FULLGOT" ] && [ "${xBFULL:-?}" = "$BASEGOT" ] && [ "${xPLUS:-?}" = "$N_STATIC" ] \
  || miss="$miss step200 印的全量三数 [${xFULL:-?}/${xBFULL:-?}/${xPLUS:-?}] ≠ 本腿现取 [$FULLGOT/$BASEGOT/$N_STATIC]（尺=g0.log 两文件 + 面件 grep）⇒ 两条腿量的不是同一份痕（坑 668/741）"
say "  全量现盘：三轮 $FULLGOT/轮 fail=0（唯一值尺=sort -u 现取）｜对照 g0.log.pre200=$BASEGOT、close199 判定行=$PREVF 两通道同值｜净增 $((FULLGOT - BASEGOT)) == 200A 执行态 $N_STATIC == step200 印的 ${xPLUS:-?}｜锚账 $WANT_FULL_BASE+$WANT_FULL_PLUS==$WANT_FULL 撞平"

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
#   收盘提交入库 ⇒ 起点盘对该件天然落后。批 197 现取实测这类恰一件：records/CURSOR-199-218.md
#   （起点盘 tree199 于 close199 那轮 21:49 固化，该记录件正文在 22:35 回填 §八、随起点的批 196 收盘提交
#   afc4574 入库；本腿现取三把硬锚全过：工作区 CLEAN、末次提交 afc4574＝$BASE、git show HEAD 与现盘逐字节同值）。
#   **不许裸豁免**：逐件须同过三把硬锚（工作区干净／末次提交恰为 $BASE／git show HEAD:<rel> 与现盘逐字节
#   等值），另加反白名单闸——清单里没真漂的件必须点名（豁免随每次补文档过期，坑 638/668）。
ATTR_LATE=${ATTR_LATE:-tools/refactor-gate/records/CURSOR-199-218.md}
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
MAN1=${MAN1:-$REC/tree200.manifest}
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
    TMPM=$O/tree200.candidate
    # 并盘算子的三条铁律（批 194/195 实测，坑 694/695）：
    #   ① 同名路径必须让**现值**获胜（改动集行在前 + sort -s 稳定 + 首见即留），否则 §8 的
    #      「新盘↔现盘逐行对撞」当批永红，而"删盘重建"只是把同一个坏算子再跑一遍；
    #   ② 归因例外件的现值也要并进候选行（起点盘只当路径来源，sha 一律取现值）；
    #   ③ 计数不得写在管道左侧（子 shell 归零）⇒ 现值行先逐件写进 $FRSH，再 cat 并盘。
    FRSH=$O/tree200.fresh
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
    [ "$MISS3V" = 0 ] || die "候选盘缺面树改动件 $MISS3V 条（尺=逐件 grep -F 现取路径）⇒ 新面没进盘，art200 §1 必红（挂账 #179）"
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
  [ -s "$MAN1" ] || die "CLOSE200_MKMAN=0 且 $MAN1 不存在 ⇒ 本批起点盘断了（坑 528）"
  M1ST=SAME
fi
[ -s "$FACES1" ] || die "缺 $FACES1（step200 §2 应已固化）⇒ 面树起点盘断了（坑 528）"
[ -s "$FACES0" ] || die "缺 $FACES0（批 196 面树盘）⇒ +1 尺没有对照侧（坑 652）"
NF1=$(grep -c . "$FACES1"); NF0=$(grep -c . "$FACES0")
[ "$((NF0 + 1))" = "$NF1" ] || miss="$miss 面树盘条数 $FACES0=$NF0 → $FACES1=$NF1 不是 +1（本批恰好新增 1 个面件 t_sshwire200.cj）"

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
#   另：常量 ARTSHA_PRE/ARTCLI_PRE/ARTWRAP_PRE 与 art200 §2 同名同值（跨腿同口径，坑 640），
#       step200 判定行的「工件起点未换」三枚已在 §0 撞过常量——这里是第四条通道。
[ -s "$ART_PREV" ] || die "缺上一批工件痕 $ART_PREV（坑 528/649）⇒ 起点没对照侧"
ARTDIR=${ARTDIR:-/home/zen/MiaoMeng/artifacts/beta1}
# 件名字面量只在此处出现一次（§9 的现盘重取要它）：批 197 台架首核发现 §9 直接写 $ARTCORE，
#   而这个名字全件从未赋值 ⇒ set -u 下走到那行必崩（坑 741 同形，见 tracking 草稿）。
ARTCORE=${ARTCORE:-harbor-core-linux-x86_64}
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
# 「上一批重建了几枚」的独立通道是同一份 pre 痕里的**包体账逐枚行**（旧=/新=/Δ= 三字段），
#   它和 §5 的 nch 是两条不同文案、同一批事实；写死的 NARRMUST 只回显（批 196 重建 core+cli 两枚，
#   锚写 0 是把"本批零换"错当成"上批零换"，坑 675 同族）。
NARRROW=$(grep -cE '^  [^ ]+ 旧=[0-9]+ 新=[0-9]+ Δ=-?[0-9]+$' "$ART_PREV")
[ "$NARRROW" -ge 1 ] || die "从 $ART_PREV 抽不出包体账逐枚行（实测 $NARRROW 条，尺=旧/新/Δ 整行锚）⇒ 上一批的枚数没有出处（坑 536）"
[ "$NCH7" = "$NARRROW" ] || miss="$miss 通道 A 的枚数 $NCH7 ≠ 同痕包体账逐枚行 $NARRROW（尺=§5 nch 字段 vs 旧/新/Δ 行计数）⇒ 上一批重建枚数被记错，判定行的加法要重述；写死参考锚 NARRMUST=$NARRMUST 只回显不并账（坑 648①/662）"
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
ART_PRE=${ART_PRE:-$O/art200.log}
ART_STATE=${ART_STATE:-auto}
NEWC=""; NEWS=""
if [ "$ART_STATE" = auto ]; then
  NA200=$(grep -cE '^ART200: OK ' "$ART_PRE" 2>/dev/null); NA200=${NA200:-0}
  if [ -s "$ART_PRE" ] && [ "$NA200" = 1 ]; then ART_STATE=post; else ART_STATE=pre; fi
  say "  工件态自动判定=$ART_STATE（尺=grep -cE 行首锚 ^ART200: OK 于 $ART_PRE，实测 $NA200 条）"
fi
case "$ART_STATE" in pre|post) : ;; *) die "ART_STATE=$ART_STATE 不是 pre/post/auto 之一 ⇒ 这条闸空转（坑 653）";; esac
# **本批分型改写**（与批 196 的母本 §7 方向相反，别照抄）：close199 的 post 态主张是「art199 换了工件」
#   ⇒ 新锚必须 **不等** 起点锚；批 197 是 src/verify 产品面零字节，art200 是**沿用证明腿**（不重建、不落
#   beta1、SHA256SUMS 只读）⇒ post 态的含义换成「art200 已跑并自证沿用」，新锚必须 **恰等** 起点锚。
#   照抄母本会让 close200 在 art200 之后重跑时**永红**，且红因是尺子替上一批的分型说话（坑 646 的反面）。
ARTMODE=${ART200_ARTMODE:-reuse}
case "$ARTMODE" in
  reuse) : ;;
  rebuild) die "ARTMODE=rebuild 与本批分型冲突：批 197 src/verify 零字节 ⇒ 工件腿只能是沿用腿（要重建请改回 art199.sh 的形并重排链序，坑 651）";;
  *) die "ARTMODE=$ARTMODE 不是 reuse/rebuild 之一 ⇒ 这条闸空转（坑 653）";;
esac
ARTDESC="逐枚撞平批 196 出货态（枚数由通道 A 的 nch 现取）"
if [ "$ART_STATE" = post ]; then
  PREDIR=${PREDIR:-/home/zen/MiaoMeng/artifacts/pre200}
  [ -d "$PREDIR" ] || die "post 态缺对照侧目录 $PREDIR（尺=与 art200 的 PRE 同一路径）⇒ 沿用与否没得比（坑 536）"
  NEWC=$(awk -v F=harbor-core-linux-x86_64 '$2==F{print substr($1,1,12)}' "$SUMS7")
  NEWS=$(awk -v F=miaomeng-cli-linux-x86_64 '$2==F{print substr($1,1,12)}' "$SUMS7")
  [ "${#NEWC}" = 12 ] || die "post 态从 $SUMS7 取不到新 core 锚（实测 [$NEWC]，尺=awk \$2 精确匹配 + substr 12）⇒ 工件腿没落 SUMS 或清单形变了（坑 653）"
  [ "${#NEWS}" = 12 ] || die "post 态取不到新 cli 锚（实测 [$NEWS]，尺同上）"
  [ "$NEWC" = "$A_C" ] || die "post 态（$ARTMODE 腿已跑）SUMS 的 core 锚 $NEWC ≠ 起点锚 $A_C ⇒ 沿用腿落了 beta1 或改了清单（红线②／本批主张 SHA256SUMS 只读，坑 649）"
  [ "$NEWS" = "$A_S" ] || die "post 态 SUMS 的 cli 锚 $NEWS ≠ 起点锚 $A_S ⇒ 同上（清单被改，沿用证伪）"
  ARTDESC="art200 已跑且主张沿用（清单两枚仍撞平批 196 锚 $A_C/$A_S，wrapper 仍撞 $W12）"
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
  [ "$mt" -lt "$T0" ] || die "$nm 的 mtime（$mt）不早于本腿起表（$T0）⇒ 盘上工件在本腿期间被动过，读到的不再是批 196 出货态"
  real=$(hex12 "$ARTDIR/$nm") || die "$nm 现盘 sha12 取形失败（尺=hex12）"
  rb=$(stat -c%s "$ARTDIR/$nm")
  nsum=$(awk -v F="$nm" '$2==F' "$SUMS7" | grep -c .)
  [ "$nsum" = 1 ] || die "$nm 在 $SUMS7 里命中 $nsum 行 ≠ 1（尺=awk \$2 整词计数）⇒ 清单有两行或没行，逐枚对撞没有分母（坑 648②）"
  s12sum=$(awk -v F="$nm" '$2==F{print substr($1,1,12)}' "$SUMS7")
  if [ "$ART_STATE" = post ] && [ "$nm" != miaomeng-cli ]; then
    [ "$real" = "$s12" ] || miss="$miss post 态 $nm 现盘 $real ≠ 起点锚 $s12 ⇒ 沿用腿把工件换了（本批主张不重建，红线②／坑 649）"
    [ "$real" = "$s12sum" ] || miss="$miss post 态 $nm 现盘 $real ≠ SUMS 行 $s12sum ⇒ 工件与清单两套值（红线②）"
    [ -f "$PREDIR/$nm" ] || die "post 态缺对照侧文件 $PREDIR/$nm（尺=-f）⇒ Δ 没得算（坑 536）"
    pc=$(hex12 "$PREDIR/$nm") || die "对照侧 $PREDIR/$nm 取 sha12 失败（尺=hex12）"
    [ "$pc" = "$s12" ] || miss="$miss 对照侧 $nm=$pc ≠ 批 196 锚 $s12 ⇒ 对照侧不是上一批出货态（坑 528/676e）"
    pb=$(stat -c%s "$PREDIR/$nm")
    [ "$pb" = "$bb" ] || miss="$miss $nm 对照侧字节 $pb ≠ 痕内字节 $bb ⇒ 对照侧不是批 196 出货态（坑 528/676e）"
    DELTA="$DELTA $nm=$((rb - pb))"
    # 沿用批的 Δ **必须恒 0**：非 0 就说明 art200 之后有别的动作碰过盘上工件（本腿的"沿用"是假话）。
    [ "$((rb - pb))" = 0 ] || miss="$miss $nm 沿用批 Δ=$((rb - pb)) ≠ 0（尺=现盘 stat -c%s − 对照侧同尺）⇒ 分型与出货态矛盾（坑 651/649）"
  else
    [ "$real" = "$s12" ] || miss="$miss $nm 现盘 sha12=$real ≠ 批 196 锚 $s12（出处 $ART_PREV 或 $ART_WRAPLOG）⇒ 本腿跑在 art200 之后或工件被换过（坑 649 顺序耦合；重跑腿请同行前缀赋值 ART_STATE=post）"
    [ "$real" = "$s12sum" ] || miss="$miss $nm 现盘 $real ≠ $SUMS7 行 $s12sum ⇒ 工件与清单两套值（红线②）"
    [ "$rb" = "$bb" ] || miss="$miss $nm 现盘字节 $rb ≠ 痕字节 $bb（尺=stat -c%s vs 痕内 新=/字节）⇒ sha 同而字节不同是自相矛盾，先查尺（坑 646）"
  fi
done
[ "$nP7" = "$N7" ] || die "工件循环实测 $nP7 枚 ≠ 清单 $N7 枚（尺=循环计数 vs 数组长度）⇒ 有枚没进循环（坑 648①）"
if [ "$ART_STATE" = post ]; then
  BDESC="$N7 枚 mtime 早于本腿起表、wrapper 三处撞平、沿用批两枚 Δ 现取全 0（$DELTA）"
else
  BDESC="$N7 枚逐枚撞平起点锚且 mtime 早于本腿起表"
fi
# 这一行的**行首串**是 art200 §2 的跨腿锚（「^  工件起点账（尺=」+「起点 core=… cli=… wrapper=…」）
#   ⇒ 文案要改必须同步改 art200，否则那条腿抽不出三枚就是假红（坑 653/668）。
say "  工件起点账（尺=通道 A $ART_PREV §5 箭头行 nch=$NCH7 枚／通道 B 同名 64 位 sha 前 12 撞平 A／通道 C 包体账新字节 $OCB/$OSB 且痕内 Δ 自证／wrapper 取 $ART_WRAPLOG 锚 $W12；现盘另撞 $SUMS7 + hex12/stat；post 态另加 ${PREDIR:-无对照侧目录} 旧件）：$BDESC｜起点 core=$A_C cli=$A_S wrapper=$W12（三通道＋常量四路同值）｜态=$ART_STATE（$ARTDESC）｜新锚 core=${NEWC:-不适用} cli=${NEWS:-不适用}"
S7A=$ART_STATE; S7B=$N7; S7C=$A_C
if [ "$ART_STATE" = post ]; then S7D=$NEWC; else S7D=未换; fi

say "== 8) 基线**不重定**的证据腿（本批 src/verify 产品面零字节 ⇒ 没有 rebase200 这条腿；审的是「没重定」这件事本身，坑 636/661）=="
# 母本这里是「重定腿复验」：吃 rebaseNNN.log 的四段判定行，再与 facts 对撞变化键。批 197 分型是
#   **src 零字节**（§1 的 src 侧实测 0 件已钉），链序里没有重定腿 ⇒ 照抄只有两种坏形：
#   ① 硬吃 $O/rebase200.log ⇒ 该件永不存在，本腿**永红**且红因是尺子指向一条不存在的腿（坑 653）；
#   ② 改成"文件在就验、不在就跳过"⇒ 该节静默**恒绿**，而"基线没被偷改"这条主张彻底没有证据（坑 638/646）。
#   所以判据整体换成三条正面主张（每条都有非空对照侧，本腿现取）：
#     A 基线**形制**未漂：50 键、键序与上一批归档同列、写法 round-trip 逐字节、仓内==台架、
#       词法豁免两键（lex_*）确实不在基线里（它们只进 facts，只回显不并账，坑 636 的设计）；
#     B 现采 facts.200 与基线的**非豁免键零漂**，且基线每一个非豁免键都在 facts 里出现——
#       母本只写「k in fa and 不等」，缺覆盖的键会让"零漂"退化成"只比了配上的那些"（本批补存在性断言）；
#     C 上一批重定之后跑的三条 NC 腿仍新于基线 ⇒ 尺没换、旧绿不作废。这条是"不重定"成立的**可观测后果**，
#       不是"我们决定不跑"的说辞。腿清单出处换成上一批的重定腿 $GG/rebase199.sh（本批没有重定腿可读）。
[ -s "$REC/baseline.json" ] || die "缺 $REC/baseline.json（坑 536）⇒ A 组没有对象"
OLDB=${OLDB:-$O/baseline.json.pre199}      # 上一批（批 196）重定**前**的归档：与本批键序同列，是 A 组的非平凡对照侧
FRL=${FRL:-$O/facts.200.json}              # step200 §1b 现采（root 属主，本腿只读）
[ -s "$OLDB" ] || die "缺基线归档 $OLDB ⇒ 键序对照侧没了，A 组会退化成自我确认（坑 528/660）"
[ -s "$FRL" ] || die "缺 $FRL（step200 §1b 应已采）⇒ B 组没有现采侧（坑 536）"
[ "$FRL" -nt "$REC/baseline.json" ] || die "$FRL 不比基线新（尺=-nt）⇒ 拿旧 facts 撞新基线，B 组的零漂没有当下性（坑 499）"
BENCH_B=$O/baseline.json
[ -s "$BENCH_B" ] || die "缺台架侧 $BENCH_B ⇒ 「仓内==台架」这条尺没有第二侧（坑 536）"
cmp -s "$REC/baseline.json" "$BENCH_B" || die "仓内基线与台架基线不逐字节相同 ⇒ 本批只改了一侧（坑 636）"
say "  A 前置：仓内 $REC/baseline.json sha12 $NOWBSHA ＝ 提交界 $BASE 那份 $GITBSHA（§1 已钉）＝ 台架 $BENCH_B（cmp 逐字节）"
python3 - "$REC/baseline.json" "$OLDB" "$FRL" "$REPO" "$LINES_BASE0" 2>&1 <<'PY' | tee -a "$LOG"
import json, subprocess, sys
cur, old, fa = (json.load(open(p, encoding="utf-8")) for p in sys.argv[1:4])
repo, lines_anchor = sys.argv[4], sys.argv[5]
assert len(cur) == 50, f"基线键数 {len(cur)} ≠ 50 ⇒ 「50 键是设计」这条被改动（坑 636）"
assert len(old) == 50, f"归档侧键数 {len(old)} ≠ 50 ⇒ 对照侧本身不是同形制，键序断言没有意义（坑 652）"
assert list(cur) == list(old), f"键序与上一批归档不同（新前三 {list(cur)[:3]} vs 旧 {list(old)[:3]}）⇒ 整刷过（run_gate.sh baseline 的 52 键序不许入库，坑 636）"
raw = open(sys.argv[1], encoding="utf-8").read()
assert raw == json.dumps(cur, indent=2, ensure_ascii=True) + "\n", "写法不是 indent=2 + ensure_ascii=True + 末尾换行（坑 636）"
assert not ({"lex_stripped_files", "lex_removed_ranges"} & set(cur)), "词法豁免键混进了基线（judge.py:BASELINE_EXEMPT 只进 facts，入库即双计，坑 636）"
assert len(fa) == 52, f"facts 键数 {len(fa)} ≠ 52（50 ∪ 两条词法豁免键）⇒ 现采口径变了，覆盖账要重列（坑 636/646）"
exempt = {"head", "dirty"}
nocov = sorted(k for k in cur if k not in fa and k not in exempt)
assert not nocov, f"基线里有 {len(nocov)} 个非豁免键在 facts 中不存在：{nocov} ⇒ 「零漂」只覆盖了配上的键，是假白名单（坑 638/660）"
drift = sorted(k for k in cur if k in fa and k not in exempt and cur[k] != fa[k])
assert not drift, f"非豁免键与 facts.200 现采不同值（要么 src 动了没登记，要么基线被手改）：{drift}（坑 636/637）"
assert str(cur["lines"]) == str(fa["lines"]) == lines_anchor, f"lines 三处不同值：基线 {cur['lines']} / facts {fa['lines']} / 锚 {lines_anchor}（本批主张 Δ=0，坑 637）"
envnames = ",".join(sorted(k for k in exempt if k in fa and cur.get(k) != fa[k])) or "无"
head_now = subprocess.run(["git", "-C", repo, "rev-parse", "--short", "HEAD"], capture_output=True, text=True).stdout.strip()
dirty_now = subprocess.run(["git", "-C", repo, "status", "--porcelain"], capture_output=True, text=True).stdout
dirty_n = len([x for x in dirty_now.splitlines() if x.strip()])
print("BASELINE8 %d %d %d %s %d %s %d %d %s %s %s" % (
    len(cur), len(nocov), len(drift), cur["lines"], len(envnames.split(",")) if envnames != "无" else 0,
    str(bool(cur.get("dirty"))), dirty_n, int(bool(dirty_n)), cur.get("head"), head_now, envnames))
PY
[ "${PIPESTATUS[0]}" = 0 ] || die "§8 A/B 组自证不过（尺=上面 python 的断言链）"
# 自证行按**字段序整行读**（不用 sed 捕获组）：本行有 11 个字段，而 BRE 的替换段只认 \1..\9，
#   写 \10 会被解释成「组 1 后跟字面 0」（坑 669，母本 §8 没踩到是因为它只有 6 槽）。
N8C=$(grep -cE '^BASELINE8 [0-9]+ [0-9]+ [0-9]+ [0-9]+ [0-9]+ (True|False) [0-9]+ [0-9]+ [0-9a-f]+ [0-9a-f]+ [^ ]+$' "$LOG")
[ "$N8C" = 1 ] || die "本腿 BASELINE8 自证行整行锚定实测 $N8C 条 ≠ 1（尺=grep -cE 十一槽形）⇒ python 的打印形变了或被 tee 重印（坑 648②/659）"
B8LINE=$(grep -m1 '^BASELINE8 ' "$LOG")
read -r _tag K8 NOCOV8 DRIFT8 LINES8 ENV8 BDIRTY NDIRTY HSTDY BH8 NH8 ENAME8 <<<"$B8LINE"
[ "${_tag:-x}" = BASELINE8 ] || die "自证行首词 [${_tag:-空}] ≠ BASELINE8 ⇒ 读错了行（尺=整行切分第一字段）（坑 646）"
for v in K8 NOCOV8 DRIFT8 LINES8 ENV8 NDIRTY HSTDY; do chknum "$v" "${!v}"; done
[ "$K8" = 50 ] || die "自证行键数 $K8 ≠ 50（尺=整行第二槽）⇒ python 的断言与打印不是同一件事（坑 648②）"
[ "$NOCOV8" = 0 ] && [ "$DRIFT8" = 0 ] || die "覆盖/漂移两槽非零：缺覆盖 $NOCOV8 键、非豁免漂动 $DRIFT8 键（尺=python 现算回印）⇒ B 组破了，本批不许在不重定基线下合账（坑 636/638）"
[ "$LINES8" = "$LINES_BASE0" ] || die "lines $LINES8 ≠ 锚 $LINES_BASE0 ⇒ 与本批起点不同值（坑 637）"
# 两个环境快照键（坑 661）：**只回显不并账**，但豁免必须带独立印证，否则"豁免"就是白名单。
ENAMES=$(printf '%s\n' "$ENAME8" | tr ',' '\n' | grep -c .)
[ "$ENAME8" = 无 ] || { [ "$ENAMES" = "$ENV8" ] || die "环境键计数与名单自相矛盾：槽 $ENV8 vs 名单 [$ENAME8] 实计 $ENAMES（尺=同一行两槽切分）⇒ 抽取式把名单切坏了（坑 648①/653）"; }
[ "$ENV8" -le 2 ] || die "环境键漂动 $ENV8 条 > 2（head/dirty 之外还在漂）⇒ 豁免集被扩大（坑 661）"
case ",$ENAME8," in *,head,*) HEADDRIFT8=1 ;; *) HEADDRIFT8=0 ;; esac
case ",$ENAME8," in *,dirty,*) DIRTYDRIFT8=1 ;; *) DIRTYDRIFT8=0 ;; esac
[ "$((HEADDRIFT8 + DIRTYDRIFT8))" = "$ENV8" ] \
  || die "环境键名单与计数不合：head $HEADDRIFT8 ＋ dirty $DIRTYDRIFT8 ≠ $ENV8（尺=同串逐词判定）⇒ 名单里混进了第三个词元（坑 648②）"
# dirty 的独立印证：**基线值必须与现盘实测同真值**（工作区有未提交件 ⇒ dirty 真）；不等就说明那一格是手抄的。
{ [ "$BDIRTY" = True ] && [ "$NDIRTY" -gt 0 ] && [ "$HSTDY" = 1 ]; } || { [ "$BDIRTY" = False ] && [ "$NDIRTY" = 0 ] && [ "$HSTDY" = 0 ]; } \
  || die "dirty 键没有独立印证：基线 $BDIRTY / 现盘 git status 实测 $NDIRTY 条 / 换算 $HSTDY（尺=python 内 subprocess 现跑，非本腿转抄）三者不成同一真值 ⇒ 那一格是写死的（坑 661/668）"
if [ "$HEADDRIFT8" = 1 ]; then
  [ "$BH8" != "$NH8" ] || die "名单把 head 记成漂动但两值相等（$BH8）⇒ 环境键账自相矛盾（坑 648②）"
else
  [ "$BH8" = "$NH8" ] || miss="$miss 基线 head $BH8 ≠ 现 HEAD $NH8 而未记入漂动名单 ⇒ B 组的豁免集漏词（坑 661）"
fi
case "${BH8:-x}" in ???????) : ;; *) die "基线 head 词形 ${#BH8} ≠ 7（尺=与 git rev-parse --short 同形）（坑 655）";; esac
case "${NH8:-x}" in ???????) : ;; *) die "现 HEAD 词形 ${#NH8} ≠ 7（尺同上）（坑 655）";; esac
say "  A/B 组自证：$K8 键、键序同 $OLDB、写法 round-trip、仓内==台架；facts.200 共 52 键、缺覆盖 $NOCOV8 键、非豁免漂动 $DRIFT8 键、lines $LINES8 撞锚 $LINES_BASE0；环境键漂 $ENV8 条 [$ENAME8]（只回显不并账）｜head 基线 $BH8 vs 现 HEAD $NH8（TODO-M1 待拍板，挂账 #182）｜dirty 基线 $BDIRTY 撞现盘未提交 $NDIRTY 条（换算 $HSTDY 同真值）"
S8A=$K8; S8B=$DRIFT8; S8C=$NOCOV8; S8D=$LINES8; S8E=$ENV8; S8F=$NDIRTY
# C 组：NC 腿时序。本批没有重定腿 ⇒ 腿清单的出处只能来自**上一次重定**那条腿（读它仓内版脚本，不吃日志印过的串，坑 668）。
NCLINE=$(grep -m1 -E '^NC_LEGS=' "$GG/rebase199.sh")
[ -n "$NCLINE" ] || die "从 $GG/rebase199.sh 抽不到 NC_LEGS 定义（尺=grep -m1 行首）⇒ 腿清单没有出处（坑 651/536）"
NCLOGS=$(printf '%s\n' "$NCLINE" | sed -nE 's/^[^"]*"([^"]*)".*/\1/p')
[ -n "$NCLOGS" ] || die "NC_LEGS 抽取式没落点（实测行 [$(cslice "$NCLINE" 70)]）⇒ 先怀疑尺而不是补腿（坑 653）"
NCN=0; NCK=""; NCNAME=""
for pair in $NCLOGS; do
  lg=${pair%%:*}; tag=${pair##*:}
  [ "$lg" != "$tag" ] || die "NC 腿清单里有一条例外形 [$pair]（尺=冒号分箱）⇒ 抽取与判定串对不上（坑 646）"
  [ -s "$O/$lg.log" ] || die "缺 $O/$lg.log 或零字节（坑 536）⇒ 基线重定后这条腿没跑过，它的绿没有当下性"
  nf=$(grep -cE '^FATAL ' "$O/$lg.log")
  [ "$nf" = 0 ] || die "$lg.log 含 FATAL 痕 $nf 行（尺=grep -cE 行首锚）⇒ 判定行是假话，尾痕 $(tail -2 "$O/$lg.log" | tr '\n' ' ' | cut -c1-90)（坑 489/691）"
  nv=$(grep -cE "^$tag: OK " "$O/$lg.log")
  [ "$nv" = 1 ] || die "$lg.log 的 $tag: OK 判定行实测 $nv 条 ≠ 1（尺=grep -cE 行首锚，坑 659/648②）"
  nn=$(grep -cE "^$tag: NEEDS-LOOK|^$tag: FAIL" "$O/$lg.log")
  [ "$nn" = 0 ] || die "$lg.log 同时含 $tag 兜底/失败痕 $nn 行 ⇒ 与判定行并存即作废（坑 561）"
  [ "$O/$lg.log" -nt "$REC/baseline.json" ] || die "$lg.log 不比 $REC/baseline.json 新（尺=-nt）⇒ 基线换过而这条腿读的是旧尺，旧绿作废（坑 636/649）"
  nk=$(grep -cE "^$tag: OK .*[0-9]+/[0-9]+ 全过" "$O/$lg.log")
  [ "$nk" = 1 ] || die "$lg.log 里「判定行 + K/K 全过」实测 $nk 条 ≠ 1（尺=grep -cE 行首锚）⇒ 判定行形变了，先怀疑尺（坑 653）"
  K1V=$(sed -nE "s/^$tag: OK .*([0-9]+)\/\1 全过.*/\1/p" "$O/$lg.log" | tail -1)
  [ -n "$K1V" ] || die "从 $lg.log 抽不出「K/K 全过」之 K（尺=sed 整行锚 + 反向引用，实测行 [$(grep -m1 "^$tag: OK " "$O/$lg.log" | cut -c1-60)]）⇒ 文案与尺脱钩（坑 646）"
  chknum K1V "$K1V"
  K2V=$(grep -m1 "^$tag: OK " "$O/$lg.log" | grep -oE '[0-9]+/[0-9]+ 全过' | head -1 | cut -d/ -f1)
  [ -n "$K2V" ] || die "$lg.log 第二把尺（grep -oE + cut）抽不出 K（实测行同上）⇒ 有一条锚错位（坑 646）"
  [ "$K1V" = "$K2V" ] || die "$lg 两条独立抽取尺不一致：sed 反向引用=$K1V vs grep -oE+cut=$K2V（尺=同一行两种算法，坑 668）"
  NCK="$NCK $K1V"; NCNAME="$NCNAME $tag"; NCN=$((NCN + 1))
done
[ "$NCN" = 3 ] || die "NC 腿实测 $NCN 条 ≠ 清单 3 条（尺=NC_LEGS 词元逐条计数）⇒ 上一批改了清单而本腿分母写死，或反之（坑 648①/692）"
# 旧尺要求"三条腿的 K 互不相同"——这是条假尺：nc190 与 nc191 各自六臂，同值 6/6 是事实而不是串号
#   （拿"不同值"当反串号的证据，等于给自己造一盏恒红灯，坑 528/662）。真正的第二通道在**每条腿内部**：
#   判定行的 K/K 必须等于该腿日志里逐臂结果行的条数（两条独立文案）。
NCKROW=0
for ncpair in $NCLOGS; do
  nclg=${ncpair%%:*}; nctag=${ncpair##*:}
  ncrows=$(grep -cE '^\[(OK|RED|FAIL) ' "$O/$nclg.log")
  NCKROW=$((NCKROW + 1))
  KLEG=$(grep -m1 "^${nctag}: OK " "$O/$nclg.log" | grep -oE '[0-9]+/[0-9]+ 全过' | head -1 | cut -d/ -f1)
  [ "$ncrows" = "$KLEG" ] || miss="$miss 腿 $nclg 判定行 K=$KLEG ≠ 它自己的逐臂结果行 $ncrows 条（尺=行首 [OK/RED/FAIL] 锚计数 vs 判定行 K/K 槽）⇒ 抽取串号或有条腿没落臂痕（坑 648②）"
done
[ "$NCKROW" = "$NCN" ] || die "NC 第二通道只跑了 $NCKROW 条 ≠ 腿数 $NCN（尺=NC_LEGS 词元逐条计数）⇒ 有一条腿没被两条尺撞（坑 648①）"
S8G=$NCN; S8H=$(printf '%s' "$NCK" | tr -s ' ')
say "  C 组（尺=$GG/rebase199.sh 的 NC_LEGS 现取 × 各腿判定行整行锚定 × -nt 撞 $REC/baseline.json）：$NCN 腿$(printf '%s' "$NCNAME" | tr -s ' ' /) 皆新于基线且计数[$(printf '%s' "$NCK" | tr -s ' ')]，两向抽取（sed 反向引用 / grep -oE+cut）逐腿同值"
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
# 终盘 vs 构建时盘（坑 676e 的另一半）：art200 §1 会把它验过并据此出货的那张盘另存 $O/tree200.manifest.build。
#   首轮 close200 早于 art200 ⇒ 该尺不适用；重跑腿（art 之后）若漂，只允许文本件漂；src/verify/gate 漂了
#   说明出货内容动过 ⇒ 工件必须重建，本腿直接停。
BM=${BM:-$O/tree200.manifest.build}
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
  [ "$BCODE" = 0 ] || die "构建时盘对照：$BM 之后有 $BCODE 件非文本件漂了（尺=case 分箱，件名$BDIFF）⇒ 出货内容在 art200 之后被动过，工件必须重建（坑 649/676e）"
  BMST=已验
  say "  构建时盘对照（尺=$BM sha12 $(hex12 "$BM") 逐行撞终盘现值）：漂离 $BN 件，全部落在 records/stage 文本件（实测文本计数尺 $BTEXT/$BN）⇒ 出货内容未动"
else
  say "  构建时盘 $BM 不在盘 ⇒ 本腿早于 art200（正常首轮），该对照尺本轮不适用"
fi
say "  新盘↔现盘逐行对撞（尺=fsha 全宽，盘 $NM1 条不含自身）：漂离 $MISM 件${MISMN:+（$MISMN）}｜构建时盘对照=$BMST"

say "== 9) 终局冻结 + 判定行（坑 662：先冻成常量串、打印前反抽自证、落盘后再验一次）=="
[ -n "$miss" ] && { say "CLOSE200: NEEDS-LOOK rid=$RID 前置未闭合 ⇒$miss"; exit 1; }
# 终局现取全链环长（§0 起每条 rec 都落这里），再与判定行槽位同源（坑 692/662②）。
NRECAL=${#RECS[@]}
[ "$NRECAL" -gt "$NRECAL0" ] || die "全链环长 $NRECAL ≤ §0 快照 $NRECAL0 ⇒ §1 之后一把都没登记，判定行那格只吃了 §0（假白名单，坑 638）"
[ "${#RECS[@]}" -gt 0 ] || die "再算撞平 0 把（尺=${#RECS[@]}）⇒ §0 一条都没撞上，判定行那格是空话（假白名单，坑 638）"
[ "$(printf '%s\n' "${RECS[@]}" | grep -c .)" = "$NRECAL" ] || die "撞平清单实计 $(printf '%s\n' "${RECS[@]}" | grep -c .) ≠ 计数尺 $NRECAL（尺=数组两把计数）⇒ 环与计数不同源（坑 648①）"
PLUSV=$((FULLGOT - BASEGOT))
[ "$PLUSV" = "$N_STATIC" ] || die "全量净增 $PLUSV ≠ 200A 执行态条数 $N_STATIC（尺=两文件现取 + 面件 grep）⇒ 面件没进全量或被别的臂加过账（坑 662）"
# 名单变量实名是 DECOY_ARMS（§0:223 由 CLOSE200_DECOY_ARMS 默认 T9_comment_decoy）；批 197 台架首核
#   在这里写成 $DECLZERO（全件从未赋值）⇒ set -u 下 §9 必崩，且崩在判定行之前（坑 741 同形）。
S9Z=$(printf '%s\n' $DECOY_ARMS | grep -c .)
[ "$S9Z" = "$DECOY_N" ] || die "诱饵名单实计 $S9Z ≠ 锚 $DECOY_N（尺=词元计数）⇒ 零红臂的分母换了（坑 648①）"
# 现值表用推入函数逐条填（与 rebase200 的 NOWL 同形制，坑 #219/711）：这样 jlint 的第五把尺
#   「调用位 ⇄ 模板 %s 槽」能从推入点现计出 $NSPC，而不是只信数组字面量；数组长度闸在下面另钉。
#   顺序**必须**与 SPECS 逐槽对齐（坑 692）：每行注释里标出它对应哪一段。
JA=()
apj(){ JA+=("$1"); }
# 段 2 改动集（6）
#   第三格是**面树并集** $NVUN（=新增+漂离），不是时间尺漂动 $NV：把 $NV 接进来会印成
#   「13 件（仓内 11 ＋ 面树 1）」这种加法不闭合的假话，而恒等式正是抓这一格的（坑 662/711/753）。
apj "$NTOT"; apj "$NR"; apj "$NVUN"; apj "$NDELIV"; apj "${#DELIV[@]}"; apj "$NSRCGOT"
# 段 3 step200 反抽（3）
apj "$NSEGJ"; apj "$NRECAL"; apj "$JOK"
# 段 4 三账 + tunnel 零动（5）
apj "$LOCK_GOT"; apj "$TLOCK_GOT"; apj "$LD_GOT"; apj "$TLINES_GOT"; apj "$TSHA_GOT"
# 段 5 九面 sha（8 旧 ＋ 200A）
apj "${FACE_GOT[0]}"; apj "${FACE_GOT[1]}"; apj "${FACE_GOT[2]}"; apj "${FACE_GOT[3]}"
apj "${FACE_GOT[4]}"; apj "${FACE_GOT[5]}"; apj "${FACE_GOT[6]}"; apj "${FACE_GOT[7]}"
apj "$SHA200_GOT"
# 段 6 新面 200A（4）
apj "$N_STATIC"; apj "$GRP_GOT"; apj "$FLINES"; apj "$S2M"
# 段 7 九臂单命名空间（7）
apj "$S2A"; apj "$S2B"; apj "$S2C"; apj "$S2P"; apj "$S2D"; apj "$S2F"; apj "$S2G"
# 段 8 出处闸（6）
apj "$S2Q"; apj "$S2I"; apj "$S2J"; apj "$S2H"; apj "$S2V"; apj "$S2R"
# 段 9 旁证（5）
apj "$S2N"; apj "$S2O"; apj "$S2S"; apj "$S2T"; apj "$S2U"
# 段 10 teeth 六桶 ＋ 三条闭合式的读数组（9）
apj "$S3A"; apj "$S3B"; apj "$S3C"; apj "$S3D"; apj "$S3E"; apj "$S3F"; apj "$S3G"; apj "$S3I"; apj "$S3J"
# 段 11 order191 ＋ 对拍（7）
apj "$ORDER_N"; apj "$ON"; apj "$OP"; apj "$OF"; apj "$TEN"; apj "$TE_SHA"; apj "$NPAIR"
# 段 12 全量三轮（3）
apj "$FULLGOT"; apj "$BASEGOT"; apj "$PLUSV"
# 段 13 起点盘／新盘／面树盘（8）
apj "$S6A"; apj "$S6B"; apj "$S6C"; apj "$S6D"; apj "$OFF_REAL"; apj "$S6E"; apj "$S6F"
apj "${NF0}/${NF1}"
# 段 14 工件（4）
apj "$S7A"; apj "$S7B"; apj "$S7C"; apj "$S7D"
# 段 15 基线不重定（6）
apj "$S8A"; apj "$S8B"; apj "$S8C"; apj "$S8D"; apj "$S8E"; apj "$S8G"
[ "${#JA[@]}" = "$NSPC" ] || die "现值表实测 ${#JA[@]} ≠ 槽位表 $NSPC（尺=数组长度）⇒ 加槽只加了一侧（坑 692/648①）"
for _a in "${JA[@]}"; do
  case "$_a" in *'%'*) die "现值表词元含百分号（[$_a]）⇒ 会污染 printf 格式串（坑 669）";; esac
  [ -n "$_a" ] || die "现值表有空词元（位 ${#JA[@]} 附近）⇒ 上游某格没赋上值，判定行会整体左移（坑 711/536）"
done
[ "$OFF_REAL" = 0 ] || die "未登记漂离 $OFF_REAL 件还活着就打印判定行 ⇒ miss 环漏了这一格（假白名单，坑 638）"
[ "$S2J" = 0 ] || die "扫测缺痕 $S2J 件还在（尺=§2b 冻结）⇒ 判定行不许把它印成 0（坑 536/685）"
[ "${#FACE_GOT[@]}" = 8 ] || die "旧面复算 ${#FACE_GOT[@]} 张 ≠ 判定行的 8 个旧面 sha 槽（尺=数组长度）⇒ 面数变了而模板没跟上（坑 648①）"
tcheck JA "判定行现值表" || die "槽位表在现值上不成立 ⇒ 判定行不配打印（坑 646/692）"
JLINE=$(jbuild "${JA[@]}")
# 打印前的三把闸：段数、单行性、反抽词元数（判定行被灌成两行是坑 648② 的正面形态）。
NSEGN=$(awk -F'｜' '{print NF}' <<<"$JLINE")
[ "$NSEGN" = "$NSEGD" ] || die "判定行段数 $NSEGN ≠ 样板 $NSEGD（尺=awk -F'｜' NF）⇒ 有段没填或被中文标点截断（坑 648②）"
case "$JLINE" in *$'\n'*) die "判定行含换行 ⇒ 会被 grep -cE 行首锚读成两条（坑 648②）";; esac
PSHA1=$(pshape)
[ "$PSHA1" = "$PSHA0" ] || die "反抽尺形指纹漂了：开局 $PSHA0 vs 终局 $PSHA1（尺=P1..P14 逐件 sha6 串接）⇒ 中途有节重新赋值了这把尺，终局抽的不是开局验过的那把（坑 753/662）"
read -r -a JT <<<"$(jextract "$JLINE")"
[ "${#JT[@]}" = "$NSPC" ] || die "判定行反抽 ${#JT[@]} 词元 ≠ 槽位表 $NSPC（尺=同一模板的抽取尺）⇒ 尺与文案脱钩（坑 711）"
tcheck JT "判定行反抽" || die "反抽出的词元不合槽形 ⇒ 抽取错位（坑 692）"
declare -A JV
for i in $(seq 0 $((NSPC - 1))); do
  [ "${JT[$i]}" = "${JA[$i]}" ] || die "反抽第 $((i + 1)) 槽（${VNAMES[$i]}）抽到 [${JT[$i]}] ≠ 现值 [${JA[$i]}] ⇒ 判定行印的与量的不是一份（坑 662/711）"
  JV[${VNAMES[$i]}]=${JT[$i]}
done
# 恒等式在**反抽串**上再算一遍（不是在被打印的变量上）：槽位错位、写死数字、整体左移都能当场抓住。
#   批 197 的闭合式比批 196 多三条（teeth 的两条臂账 ＋ 基线环境账），少两条（源形尺、尺臂越界）。
#   **本批把 && 大链改成逐条具名环**：旧形一条链 23 条判据、die 串只罗列 17 组读数，实测「列出的全成立而链仍红」
#   且没有任何第二现场（launch12）——判定串自己不是现场，就等于把红因留给下一批猜（坑 662 的正面形态）。
#   新形每条带名字＋两侧实测，条数由脚本自身（\$0）现取 grep 计数而不是写死，链被截断也会当场点名（坑 648①）。
IDCNT=0; NFAIL=0; IDFAIL=""
idn(){ local _nm=$1 _ex=$2 _ds=$3
  if eval "$_ex"; then IDCNT=$((IDCNT + 1)); else NFAIL=$((NFAIL + 1)); IDFAIL="$IDFAIL ${_nm}（${_ds}）"; fi; }
idn 改动集   '[ "$((JV[CVRF] + JV[CVFV]))" = "${JV[CNCHG]}" ]'                       "${JV[CVRF]}＋${JV[CVFV]}≟${JV[CNCHG]}"
idn 点名     '[ "${JV[CDN]}／${JV[CDA]}" = "$NDELIV／${#DELIV[@]}" ]'                 "${JV[CDN]}／${JV[CDA]}≟$NDELIV／${#DELIV[@]}"
idn 三账     '[ "$((JV[LOCK] - 0))" -ge "${JV[TLOCK]}" ]'                            "锁内 ${JV[LOCK]} ≧ tunnel ${JV[TLOCK]}"
idn 隧道行数 '[ "${JV[TLINES]}" = "$WANT_TLINES" ]'                                  "反抽 ${JV[TLINES]}≟锚 $WANT_TLINES"
idn 臂表     '[ "$((JV[NFA] + JV[NSA]))" = "$NAA" ]'                                 "${JV[NFA]}＋${JV[NSA]}≟锚 $NAA"
idn 零红     '[ "${JV[NZERO]}" = "${JV[ZDECL]}" ]'                                   "${JV[NZERO]}≟声明 ${JV[ZDECL]}"
# 「逐臂项数」这条的槽是 RSTR（斜杠串，类型 g），不是 NTOTRED（合计红条数，类型 d）——
#   旧链在 NTOTRED 上做 tr 切分：数字串恒得 1 个词元 ≠ 臂数 9 ⇒ 这是一盏**恒红灯**，而 die 文案只印
#   「逐臂项数≟9」不带两侧读数，于是它和真正的漂动一起被藏成一句「链不成立」（坑 528 的恒假分支/坑 662）。
idn 逐臂项数 '[ "$(printf %s "${JV[RSTR]}" | tr "/" "\n" | grep -c .)" = "$NAA" ]' "串 ${JV[RSTR]} 的词元数≟锚 $NAA"
idn order    '[ "$((JV[OP] + JV[OF]))" = "${JV[ON]}" ]'                              "${JV[OP]}＋${JV[OF]}≟${JV[ON]}"
idn order锚  '[ "${JV[ON]}" = "${JV[ORD]}" ]'                                        "${JV[ON]}≟锚 ${JV[ORD]}"
idn teeth臂  '[ "$((JV[TNRES] + JV[TNDEAD]))" = "${JV[TN]}" ]'                       "${JV[TNRES]}＋${JV[TNDEAD]}≟${JV[TN]}"
idn teeth红  '[ "$((JV[TNRED] + JV[TNZERO] + JV[TNNOTE]))" = "${JV[TNRES]}" ]'       "${JV[TNRED]}＋${JV[TNZERO]}＋${JV[TNNOTE]}≟${JV[TNRES]}"
idn dn两半   '[ "$((JV[TNDEAD] + JV[TNNOTE]))" = "$NDN" ]'                           "${JV[TNDEAD]}＋${JV[TNNOTE]}≟$NDN"
idn 诱饵     '[ "${JV[TNZERO]}" = "$NDEN" ]'                                         "${JV[TNZERO]}≟$NDEN"
idn 扫测     '[ "$((JV[NCOVN] - JV[NMISS]))" = "${JV[NCOV]}" ]'                      "${JV[NCOVN]}−${JV[NMISS]}≟${JV[NCOV]}"
idn 跨拓扑   '[ "$((JV[NCMP] + JV[NCMPD]))" = "${JV[NCOVN]}" ]'                      "${JV[NCMP]}＋${JV[NCMPD]}≟${JV[NCOVN]}"
idn T8       '[ "$((JV[T8M] + JV[T8V]))" = "${JV[NFACE]}" ]'                         "${JV[T8M]}＋${JV[T8V]}≟执行态 ${JV[NFACE]}"
idn 面全集   '[ "${JV[NFACE]}" = "${JV[NNAMES]}" ]'                                  "执行态 ${JV[NFACE]}≟判据全集 ${JV[NNAMES]}"
idn 全量     '[ "$((JV[BASEF] + JV[PLUSN]))" = "${JV[FULL]}" ]'                      "${JV[BASEF]}＋${JV[PLUSN]}≟${JV[FULL]}"
idn 漂离     '[ "$((JV[NDRIN] + JV[NATTR] + JV[NOFF]))" = "${JV[NDR]}" ]'            "${JV[NDRIN]}＋${JV[NATTR]}＋${JV[NOFF]}≟${JV[NDR]}"
idn 基线零   '[ "$((JV[BDRIFT] + JV[BCOV]))" = 0 ]'                                  "${JV[BDRIFT]}＋${JV[BCOV]}≟0"
idn 基线键   '[ "${JV[BK]}" = "$S8A" ]'                                              "${JV[BK]}≟$S8A"
idn 工件     '[ "$((JV[ARTN] - 1))" = "$NCH7" ]'                                     "${JV[ARTN]}−1≟$NCH7"
idn 基数     '[ "${JV[TIDN]}" = "${JV[NFACE]}" ]'                                    "面基数 ${JV[TIDN]}≟执行态 ${JV[NFACE]}"
# 链完整性：跑过的条数（通过＋红）必须等于本件里行首 idn 调用行的实测条数——中途 die 截链或漏接线都红（坑 648①）。
IDSEEN=$(grep -c '^idn ' "$0"); IDSEEN=${IDSEEN:-0}
[ "$((IDCNT + NFAIL))" = "$IDSEEN" ] || die "恒等式环只跑了 $((IDCNT + NFAIL)) 条 ≠ 本件现取的 idn 调用 $IDSEEN 条（尺=grep '^idn ' \$0）⇒ 链被截断，红因不在被跑到的那几条里（坑 648①/662）"
[ "$NFAIL" = 0 ] || die "判定行恒等式在反抽侧不成立：$NFAIL/$IDSEEN 条红（通过 $IDCNT 条）——$IDFAIL（坑 662/648①，红因逐条具名且带两侧实测）"
[ "${#JV[RSTR]}" = "${#S2C}" ] || die "反抽的逐臂串长度 ${#JV[RSTR]} ≠ 现取 ${#S2C} ⇒ 槽位错位（坑 648②）"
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
case "${JV[M1ST]}" in 新建固化|SAME) : ;; *) die "反抽起点盘状态 [${JV[M1ST]}] 不是 新建固化/SAME（尺=P12 词形捕获）⇒ 文案与尺脱钩（坑 646）";; esac
case "${JV[ARTST]}" in pre|post) : ;; *) die "反抽工件态 [${JV[ARTST]}] 不是 pre/post（尺=P13 词形捕获）⇒ 判定行文案与 §7 现判脱钩（坑 646）";; esac
[ "${JV[ARTST]}" = "$ART_STATE" ] || die "判定行工件态 [${JV[ARTST]}] ≠ §7 现判 [$ART_STATE]（尺=同一变量两侧）⇒ 态写假了（坑 662）"
if [ "$ART_STATE" = post ]; then
  [ "${JV[ARTNEW]}" = "$NEWC" ] || die "post 态判定行新锚 [${JV[ARTNEW]}] ≠ §7 现取 SUMS 新锚 [$NEWC]（尺=awk 现取两侧）⇒ 出货值与判定行两套（红线②）"
else
  [ "${JV[ARTNEW]}" = "未换" ] || die "pre 态新锚槽应印「未换」而实测 [${JV[ARTNEW]}] ⇒ 态与锚自相矛盾（坑 662）"
  [ "${JV[ARTOLD]}" = "$ARTSHA_PRE" ] || die "pre 态旧锚 [${JV[ARTOLD]}] ≠ 常量 ARTSHA_PRE=$ARTSHA_PRE（尺=§7 通道 A 与常量两路）⇒ 沿用态说错了起点（坑 651）"
fi
# 反抽↔现盘再取一次（打破"印什么抽什么"的同源自证，坑 668）：下面几把都是重新落盘取值。
[ "${JV[M0]}" = "$(grep -c . "$MAN0")" ] || die "判定行起点盘条数 [${JV[M0]}] ≠ 落盘现取 [$(grep -c . "$MAN0")]（尺=grep -c .）⇒ §6 之后盘被动过（坑 662/528）"
[ "${JV[M1]}" = "$NM1" ] || die "判定行新盘条数 [${JV[M1]}] ≠ §6 现取 [$NM1]（尺=grep -c . 两次）⇒ 冻结后盘又被改（坑 662/528）"
[ "${JV[NFP]}" = "${NF0}/${NF1}" ] || die "判定行面树盘对 [${JV[NFP]}] ≠ 现取 [$NF0／$NF1]（尺=两文件各 grep -c . 一次）⇒ 面树盘在 §6 之后被刷（坑 662）"
[ "$(( $(printf '%s' "${JV[NFP]}" | tr '/' '\n' | head -1) + 1 ))" = "$(printf '%s' "${JV[NFP]}" | tr '/' '\n' | tail -1)" ] \
  || die "面树盘 +1 尺在反抽侧不成立：[${JV[NFP]}]（尺=串内两数）⇒ 本批不是「只新增一张面件」的形（坑 648①）"
[ "${JV[TSHA]}" = "$(hex12 "$TUN")" ] || die "判定行 tunnel sha [${JV[TSHA]}] ≠ 现盘重取 $(hex12 "$TUN")（尺=hex12 独立复算 $TUN）⇒ 收盘期间产品树被动过，本腿的「零动」是假话（坑 662/668）"
[ "${JV[TLINES]}" = "$(wc -l < "$TUN")" ] || die "判定行 tunnel 行数 [${JV[TLINES]}] ≠ 现盘重取 $(wc -l < "$TUN")（尺=wc -l 两次）⇒ 产品在收盘期间被动过（坑 662）"
[ "${JV[F200]}" = "$(hex12 "$FACE200")" ] || die "判定行 200A sha [${JV[F200]}] ≠ 现盘重取 $(hex12 "$FACE200")（尺=hex12 独立复算）⇒ 面件在反证腿之后又动过（坑 662）"
[ "${JV[NFACE]}" = "$(grep -c "check(\"$FPFX" "$FACE200")" ] || die "判定行执行态条数 [${JV[NFACE]}] ≠ 现盘重取（尺=grep -c 字面量 前缀 $FPFX）⇒ 面件被改而判定行没跟上（坑 662）"
[ "${JV[NNAMES]}" = "$(grep -oE "check\(\"$FPFX[^\"]+\"" "$FACE200" | sed -E 's/^check\("//; s/"$//' | LC_ALL=C sort -u | grep -c .)" ] \
  || die "判定行面判据全集 [${JV[NNAMES]}] ≠ 现盘重取去重数 ⇒ 有同名 check 判据（坑 646/700）"
[ "${JV[BLINES]}" = "$(python3 -c "import json;print(json.load(open('$REC/baseline.json'))['lines'])" 2>/dev/null)" ] \
  || die "判定行 lines [${JV[BLINES]}] ≠ 基线现盘重取（尺=python 读键）⇒ §8 之后基线被动过（坑 636/662）"
# 工件旧/新锚的现盘重取**必须分态**：post（重建）态盘上已是新锚，拿 ARTOLD 比现盘是恒红且红因撒谎
#   （坑 740 的"期望红因落在不可达值上"的数值形）；pre（沿用）态反之。本批实测走 pre。
if [ "$ART_STATE" = pre ]; then
  [ "${JV[ARTOLD]}" = "$(sha256sum "$ARTDIR/$ARTCORE" 2>/dev/null | cut -c1-12)" ] \
    || die "pre 态判定行工件旧锚 [${JV[ARTOLD]}] ≠ 现盘重取（尺=sha256sum 前 12 于 $ARTDIR/$ARTCORE）⇒ 出货态与本节读数不同刻（坑 649/662）"
else
  [ "${JV[ARTNEW]}" = "$(sha256sum "$ARTDIR/$ARTCORE" 2>/dev/null | cut -c1-12)" ] \
    || die "post 态判定行工件新锚 [${JV[ARTNEW]}] ≠ 现盘重取（尺同上于 $ARTDIR/$ARTCORE）⇒ 出货态与本节读数不同刻（坑 649/662）"
fi
say "  前置点名通过（step200 判定行 1 条 $NSEGJ 段、$NRECAL 把尺复算撞平、jlint 开局账 $JOK 件 OK｜改动集 仓内 $NR ＋ 面树 $NV ＝ 并集 $NTOT、交付件 ${NDELIV}／${#DELIV[@]} 齐、src 侧 $NSRCGOT 件（主张 0）｜九臂 面臂 $S2A／尺臂 $S2B 逐臂 $S2C 合计 $S2P 越界 $S2D 零红 $S2F／$S2G｜出处闸 扫测 $S2Q／$S2I 缺痕 $S2J 跨拓扑 $S2H＋$S2V 驱动 $S2R｜旁证 T8 $S2N＋$S2O canary $S2S probe $S2T／$S2U｜teeth 臂 $S3A 有行 $S3B DEAD $S3C 红 $S3D 零红 $S3E 无牙 $S3F 恒等式 $S3G 互异 $S3H/$S3I 基数 $S3J｜order191 $ON/$OP/$OF 锚 $ORDER_N ＋ 对拍 $NPAIR/$NPAIRWANT 同字节（枚数现取，坑 648①）｜全量三轮 $FULLGOT 恒等式闭（基数 $BASEGOT＋净增 $PLUSV）｜起点盘 $NM0 条漂离 $NDR＝集内 $NDR_IN ＋ 例外归因 $NATTR、未登记 $OFF_REAL、新盘 $NM1 条 $M1ST、面树盘 $NF0→$NF1｜工件 $N7 枚（态 $ART_STATE）三通道＋常量四路撞平起点锚｜基线不重定 $S8A 键、非豁免漂 $S8B、缺覆盖 $S8C、lines $S8D、环境漂 $S8E、NC 腿$S8H）"
say "$JLINE"
grep -q '^CLOSE200: OK ' "$LOG" || { echo "FATAL 判定行没落盘（坑 179③）LOG=$LOG"; exit 1; }
NFINALJ=$(grep -cE '^CLOSE200: OK ' "$LOG")
[ "$NFINALJ" = 1 ] || die "落盘后判定行实测 $NFINALJ 条 ≠ 1（尺=grep -cE 行首锚）⇒ 同一日志写了两轮（坑 648②）"
NFB9=$(grep -cE '^CLOSE200: NEEDS-LOOK|^CLOSE200: FAIL|ABORT' "$LOG")
[ "$NFB9" = 0 ] || die "本腿日志同时含兜底痕 $NFB9 行 ⇒ 与判定行并存即作废（坑 561），先归因再来"
say "  （下批起点：$MAN1 $NM1 条 sha12 $(hex12 "$MAN1")（相对起点盘净增 $((NM1 - NM0))）、面树盘 $FACES1 $NF1 条（对照 $FACES0 $NF0 条）、200A=$SHA200_GOT $N_STATIC 条、无源形尺（NSA=$S2B 已撞锚 0）、工件态 $ART_STATE、基线不重定 sha12 $NOWBSHA（$S8A 键、lines $S8D）、PAIRS 对拍 $NPAIR 件）"
chown zen:zen "$LOG" "$O/close200.rid" "$MAN1" "$O/tree200.candidate" "$O/tree200.fresh" 2>/dev/null
DONE=1
echo done
