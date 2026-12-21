#!/bin/bash
# 批 195 入树链（脚本号 = 批号 + 3 ⇒ 198）：**重链**（src 改 2 件 + verify 新面 1 张 + 台架链件若干）。
#
# ── 分型理由 ──
# 本批挂账 #205：出站 SSH 从不校验 KEX_ECDH_REPLY 的签名 ⇒ host-key 配置形同虚设。落盘两件：
#   src/transport/ssh/key.cj（验签纯函数 VerifyHostKey + 向量表，行为面可测的那一层）
#   src/transport/ssh/transport.cj（handshake 里的调用点：取出 sigBlob → 验签 → 回传），
# 并在面树**新增** 198A（t_hostkey198.cj，基数尺现取 45 条）⇒ 三条账同时变了（形状与批 192/194 同族）：
#   ① lines 必漂 ⇒ 用带 numstat 出处的**归因放行**，且净额由**两件各自**的 +adds/-dels 求和（不是只数一件）；
#   ② 基线漂键白名单**由 run_gate.sh facts 198 的实测漂键集合定，不得推演**（坑 637/686）：
#      本批新面不含 Addr，故 fqn_vector_verify_coverage 这把尺可能压根不漂 ⇒ 写死"四条必漂"就是假红。
#      "允许漂"本身也不是闸，漂的每条键自带独立锚（sites 那把仍是三尺：条数／去行号符号集／位移恒等于净增）——坑 683；
#   ③ 工件必须重建（本腿只钉"起点工件未换"，重建在 art198 腿；坑 649 的顺序耦合）。
#
# ── 保留的纪律闸 ──
#   root 守卫先于一切副作用（坑 179③/529）、落点自证（坑 656）、flock + busy 互斥（坑 435/454/563）、
#   [SELFTEST] 行首锚拒采信（坑 489/659）、判定行逐行 tee + 落盘验（坑 561/580）、
#   三账/六面/面树双尺、order191 九臂现盘自洽 + 牙串、全量三轮基数现取、单面冒烟恒等式、
#   归档不覆盖（坑 528）、判定行「先冻结再逐段反抽」（坑 662/669）、日志与判定行不做字节截断（clip，坑 677h/680）。
#
# ── 本批新立的三条闸（写它的理由）──
#   A. §1c 的 coverage 腿改成「漂与不漂都现算」：旧写法写死该键必漂，换一张不含 netip.Addr 的面（本批 198A）
#      就假红；新写法在未漂分支仍复算命中集并断言两侧同值，绿有出处而不是空跳（坑 668 的镜像形 / 686 换批复核）。
#   B. §1d 的**面基数尺与面构造同源**（坑 700）：WANT 由 HkVec 行数 + 前提条数 + 表自洽条数现加，
#      六组尺从表列现取，合计必须等于执行态判据数。旧口径 grep -c 'check("hk198/' 只得 6（面是循环模板）。
#   C. §4 的 teeth 臂账**三处同源**：驱动 ARMS 行、face_arm/shape_arm 调用计数、判定行臂数互撞；
#      红串按**臂名**撞同名 .red 文件（不是按位置），名序与名集合各用独立尺对撞，诱饵位下标由驱动现取（坑 685/662）。
#
# 纪律（全程有效）：sha12 = sha256sum | cut -c1-12（坑 655）；判定行计数一律现取插值（坑 648①）；
#   整行锚定捕获组 + 单值断言（坑 648②/654）；零字节/缺件即 FATAL 并说明读不到，不许记成 0（坑 536）；
#   前置不齐不许空跑全量记绿（坑 499/649）；多流比较一律 <(...)，禁双 here-string（坑 660）；
#   C locale 下正则字符类只放 ASCII（坑 664）；源码里不留字面反引号（坑 619）。
set -u
export LC_ALL=C

# ---- 守卫①：root（本腿自带 runuser，先于一切副作用，坑 179/529）----
[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }

# ---- 守卫②：落点自证（坑 656）----
G=${G:-/home/zen/cjtmp/gate}
O=$G/out
LOG=$O/step198.log
EXPECT=${STEP198_EXPECT:-/home/zen/cjtmp}
case "$O" in
  "$EXPECT"/*) : ;;
  *) echo "FATAL 落点越界（坑 656）O=$O 不在前缀 $EXPECT 内；沙箱跑请同行前缀赋值 G=… 或 STEP198_EXPECT=…"; exit 1 ;;
esac
# ---- 守卫③：并发互斥（flock + busy 双闸，坑 435）----
exec 9>/tmp/step198.lock
flock -n 9 || { echo "FATAL 已有另一条 step198 持锁 ⇒ 坑 435 不许并发"; exit 1; }
mkdir -p "$O"
: > "$LOG"
say(){ printf '%s\n' "$*" | tee -a "$LOG"; }
die(){ say "FATAL $*"; exit 1; }
chknum(){ local nm=$1 v=$2
  [ -n "$v" ] || { die "抽取值 $nm 为空 ⇒ 上游实印形状变了（坑 646）"; }
  [ "$(printf '%s\n' "$v" | grep -c .)" = 1 ] || { die "抽取值 $nm=[$v] 多行 ⇒ 抽取没整行锚定（坑 648②）"; }
  case "$v" in ''|*[!0-9]*) die "抽取值 $nm=[$v] 非纯数字 ⇒ 抽取式带出了别列（坑 646）";; esac
}
chkhex(){ local nm=$1 v=$2
  [ "${#v}" = 12 ] || { die "抽取值 $nm=[$v] 非 12hex（尺名：字符串长度）⇒ 抽取错位（坑 646）"; }
  case "$v" in *[!0-9a-f]*) die "抽取值 $nm=[$v] 含非 16 进制字符（坑 646）";; esac
}
sha12_of(){ [ -s "$1" ] && sha256sum "$1" | cut -c1-12 || echo MISSING; }
# clip <串> <字符数>：字符安全的截短，只用于给人看的日志/die 前缀（闸 B，坑 677h／尾项 #202）。
# C locale 下 cut -c 与 ${v:0:N} 都按**字节**，含全角的串会被劈成非法 UTF-8（批 193 实测 art196.log:7）。
CSAFE=""
if locale -a 2>/dev/null | grep -qix -e 'C.UTF-8' -e 'C.utf8'; then CSAFE=C.UTF-8; fi
clip(){ local s=$1 n=$2
  [ -n "$CSAFE" ] || { printf '%s' "$s"; return; }
  printf '%s' "$s" | LC_ALL="$CSAFE" cut -c1-"$n"
}

RID="r$(date +%Y%m%d%H%M%S)-$$"
echo "$RID" > "$O/step198.rid"
DONE=0
trap 'rc=$?; [ "$DONE" = 1 ] || echo "STEP198: NEEDS-LOOK rid=$RID (异常退出 rc=$rc @$(date +%T)，判定行由 trap 兜底，坑 561/580)"' EXIT

REPO=${REPO:-/home/zen/MiaoMeng/miaomeng}
GG=$REPO/tools/refactor-gate/gate
REC=$REPO/tools/refactor-gate/records
GST=$REPO/tools/refactor-gate/stage
VFACEROOT=${VFACEROOT:-/home/zen/MiaoMeng/verify}
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

# ---- 期望锚（出处逐条注明；判定行只插值实测值，坑 648①）----
BASE=${STEP198_BASE:-89a76fd}              # 批 194 收盘提交④ = 本批改动起点（`git log -1` 现取同值）
TUN=$REPO/src/tunnel/tunnel.cj
WANT_TLSHA=${WANT_TLSHA:-581983240380}     # tunnel.cj sha256-12（批 189 起未漂）
WANT_TLINES=${WANT_TLINES:-1337}
WANT_NPUB=${WANT_NPUB:-6}
WANT_LOCK=${WANT_LOCK:-730}
WANT_TLOCK=${WANT_TLOCK:-25}
WANT_LD=${WANT_LD:-0}                       # S_lockdial 基线 0（批 187 起）⇒ 新增即红
SHA185=${SHA185:-aff532c3dbb6}              # 旧面 185A（批 183 起未漂）
SHA189=${SHA189:-59634405ec69}              # 旧面 189A（批 187 起未漂）
SHA190=${SHA190:-756aa1daa8a8}              # 旧面 190A（批 188 起未漂）
SHA195=${SHA195:-63851cb005cf}              # 旧面 195A（批 192 起未漂）
SHA196=${SHA196:-5f0768c231d8}              # 旧面 196A（批 193 起未漂）
SHA197=${SHA197:-d637fd3fa2b2}              # 旧面 197A（批 194 起未漂）⇒ 本批起列入六面账
SRC1=src/transport/ssh/transport.cj         # 本批 src 改动件①（KEX_ECDH_REPLY 验签调用点：无条件 + 先于 HostKey 比对）
SRC2=src/transport/ssh/key.cj               # 本批 src 改动件②（VerifyHostKey 五种算法 + 尾部残料闸）
WANT_TRA_SHA=${WANT_TRA_SHA:-83fa80c7ea7b}   # transport.cj 本批终点形（teeth198a 的还原锚）
WANT_TRA_LINES=${WANT_TRA_LINES:-906}
WANT_KEY_SHA=${WANT_KEY_SHA:-2bf0aa5afa75}   # key.cj 本批终点形（同上；wc 口径行数见下）
WANT_KEY_LINES=${WANT_KEY_LINES:-442}
FACE198=$VFACEROOT/src/t_hostkey198.cj       # 新面（本批唯一新面件，由 gate/gen198face.py 编出，勿手改）
MAIN198=$VFACEROOT/src/main.cj               # 注册位
SHA198_WANT=${SHA198_WANT:-190bdca829a4}     # 198A sha256-12（本批现取；改面必换）
WANT198=${WANT198:-45}                       # 198A 执行态判据数（§1d 与面文件实计撞一次；基数尺=HkVec 行 40+5，坑 700）
WANT_GROUPS=${WANT_GROUPS:-3/9/13/12/6/2}    # 分组尺：前提 3／ed25519 9／rsa 13／ecdsa 12／parse 6／表自洽 2
FACE198_LINES=${FACE198_LINES:-177}
MAIN_PRE=${MAIN_PRE:-1261}                    # main.cj 注册前 = 批 194 收盘形（SSHSESS-197-176 §一）
MAIN_POST=${MAIN_POST:-1276}                  # main.cj 注册后（§1d 现取撞一次）
WANT_COVVEC=${WANT_COVVEC:-netip.Addr}        # 本批唯一允许漂移的 FQN 覆盖向量（§1c 现算复算；开跑前现取核对）
WANT_COVD=${WANT_COVD:-1}                     # 该向量允许的文件数漂量 == 本批新增面件数。**本批 cov 不进白名单 ⇒ §1c 走"未漂"分支，该常量在漂分支才生效**（批 195 现取：198A 不含 Addr/Prefix 两个被跟踪 token，复算 32 件两侧同值）。留着是为了"改天面里含该 token"时不必再问口径。
WANT_KEYS=${WANT_KEYS:-"array_index_writes_sites head lines module_edges pkg_edge_list"}   # 定档出处=out/facts.198.json × out/baseline.json 逐键比对（批 195 实测 5 条，坑 686：不照抄批 194 的 4 条键集）。fqn_vector_verify_coverage 本批**不漂**（198A 不含 Addr/Prefix 两个被跟踪 token）⇒ 不进白名单，走 §1c 的"未漂也现算"分支。
WANT_SITE_N=${WANT_SITE_N:-1897}              # array_index_writes_sites 条数锚（§1c 现取互撞）
ORDER_N=${ORDER_N:-9}                         # order191 臂数（§3 与驱动实测交叉）
TE_N=${TE_N:-8}                               # 牙串条数（冻结 5 + 追加 3）
TE_SHA_WANT=${TE_SHA_WANT:-c180609b2f4e}
EXPECT_FULL=${EXPECT_FULL:-15756}             # 15711（批 194 实测，痕 out/g0_r1.log:327）+ 45；只做交叉，判定用现取
ART_CORE=${ART_CORE:-21d902a0b66d}            # 批 194 收盘工件锚（本腿只钉"起点未换"，重建在 art198）
ART_CLI=${ART_CLI:-d5cb38a1fca6}
ART_WRAP=${ART_WRAP:-329280dcb2f1}
ARTDIR=${ARTDIR:-/home/zen/MiaoMeng/artifacts/beta1}
SELF=${STEP198_SELFTEST:-0}
case "$SELF" in 0|1) : ;; *) die "STEP198_SELFTEST=[$SELF] 只许 0/1（设 1 跳互斥等待并给日志打 [SELFTEST] 标，坑 489）" ;; esac
[ -n "$CSAFE" ] || say "注：本机 locale -a 里没有 C.UTF-8 ⇒ clip() 退化成整串输出（宁长不劈，闸 B）"

# ---- 判定行模板与抽取尺：单一出处 + 开局自校（坑 672/662）------------------
# 反抽尺写坏的方向是「恒红」，而本腿的重活排在后面（重建 + 全量三轮），坏到最后 30 分钟才炸。
# 判定行由 $JTMPL 一处 printf 生成，抽取式 P0..P10 一处定义，开局就用同一组占位值跑往返自校。
JTMPL='STEP198: OK 改动集现取 %s 件（src 恰 %s 件，提交界 %s／未提交在算）｜属主闸 在盘 %s 件非 zen:zen 实测 %s 件｜src 归因 %s +%s/-%s 与 %s +%s/-%s 净额 %s 且 lines %s->%s｜基线漂键实测 %s 条（%s）各自带归因（站点位移 %s 条逐条撞 git diff 阶梯窗、净额对 %s、条数 %s 不变、新 import %s 行供养涨包对 %s 对）｜三账 %s/%s/%s 零动｜六面 sha 不换 %s/%s/%s/%s/%s/%s｜新面 198A %s 执行态 %s 条 分组 %s 行数 %s｜注册 冒烟 %s 调用点 %s main %s->%s 行｜面树 %s 件时间尺漂动 %s 件全归因、指纹新增 %s 改面 %s、起点盘 %s｜order191 锚 %s 臂 实测 %s/%s/%s 两侧同字节 牙串 %s 条 %s｜teeth198a %s 臂 面臂红 %s 尺臂红 %s 恒等式面 %s 尺 %s 盲区 handshake %s 处 互异 %s/%s 还原 key/transport/face=%s/%s/%s 撞现盘｜工件起点未换 %s/%s/%s｜全量三轮 pass=%s/轮 fail=0（基数 %s+净增 %s）'
jbuild(){ printf "$JTMPL" "$@"; }
P0='s/^STEP198: OK 改动集现取 ([0-9]+) 件（src 恰 ([0-9]+) 件，提交界 ([0-9a-f]{7})／未提交在算）｜属主闸 在盘 ([0-9]+) 件非 zen:zen 实测 ([0-9]+) 件｜src 归因 .*/\1 \2 \3 \4 \5/p'
P1='s/^.*｜src 归因 ([A-Za-z0-9_./-]+) \+([0-9]+)\/-([0-9]+) 与 ([A-Za-z0-9_./-]+) \+([0-9]+)\/-([0-9]+) 净额 ([0-9]+) 且 lines ([0-9]+)->([0-9]+)｜.*/\1 \2 \3 \4 \5 \6 \7 \8 \9/p'
P1B='s/^.*｜基线漂键实测 ([0-9]+) 条（([A-Za-z0-9_,]+)）各自带归因（站点位移 ([0-9]+) 条逐条撞 git diff 阶梯窗、净额对 ([0-9]+\/[0-9]+)、条数 ([0-9]+) 不变、新 import ([0-9]+) 行供养涨包对 ([0-9]+) 对）｜三账 .*/\1 \2 \3 \4 \5 \6 \7/p'
P2='s/^.*｜三账 ([0-9]+)\/([0-9]+)\/([0-9A-Za-z]+) 零动｜.*/\1 \2 \3/p'
P3='s/^.*｜六面 sha 不换 ([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})｜.*/\1 \2 \3 \4 \5 \6/p'
P4='s/^.*｜新面 198A ([0-9a-f]{12}) 执行态 ([0-9]+) 条 分组 ([0-9]+\/[0-9]+\/[0-9]+\/[0-9]+\/[0-9]+\/[0-9]+) 行数 ([0-9]+)｜.*/\1 \2 \3 \4/p'
P5='s/^.*｜注册 冒烟 ([0-9]+) 调用点 ([0-9]+) main ([0-9]+)->([0-9]+) 行｜.*/\1 \2 \3 \4/p'
P6='s/^.*｜面树 ([0-9]+) 件时间尺漂动 ([0-9]+) 件全归因、指纹新增 ([0-9]+) 改面 ([0-9]+)、起点盘 (SAME|新建固化)｜.*/\1 \2 \3 \4 \5/p'
P7='s/^.*｜order191 锚 ([0-9]+) 臂 实测 ([0-9]+)\/([0-9]+)\/([0-9]+) 两侧同字节 牙串 ([0-9]+) 条 ([0-9a-f]{12})｜.*/\1 \2 \3 \4 \5 \6/p'
# P8 拆两把尺：sed 的替换段只认 \1..\9，第 10/11 组会被静默当成字面量（坑 669，批 194 自校实测卡在第 53 槽）。
P8='s/^.*｜teeth198a ([0-9]+) 臂 面臂红 ([0-9]+条=[0-9\/]+) 尺臂红 ([0-9]+条=[0-9\/]+) 恒等式面 ([0-9]+) 尺 ([0-9]+) 盲区 handshake ([0-9]+) 处 互异 ([0-9]+)\/([0-9]+) 还原 key\/transport\/face=[0-9a-f]{12}\/[0-9a-f]{12}\/[0-9a-f]{12} 撞现盘｜.*/\1 \2 \3 \4 \5 \6 \7 \8/p'
P8B='s/^.*｜teeth198a [0-9]+ 臂 面臂红 [0-9]+条=[0-9\/]+ 尺臂红 [0-9]+条=[0-9\/]+ 恒等式面 [0-9]+ 尺 [0-9]+ 盲区 handshake [0-9]+ 处 互异 [0-9]+\/[0-9]+ 还原 key\/transport\/face=([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12}) 撞现盘｜.*/\1 \2 \3/p'
P9='s/^.*｜工件起点未换 ([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})｜全量.*/\1 \2 \3/p'
P10='s/^.*｜全量三轮 pass=([0-9]+)\/轮 fail=0（基数 ([0-9]+)\+净增 ([0-9]+)）$/\1 \2 \3/p'
jextract(){ local L=$1
  { sed -nE "$P0" <<<"$L"; sed -nE "$P1" <<<"$L"; sed -nE "$P1B" <<<"$L"; sed -nE "$P2" <<<"$L"
    sed -nE "$P3" <<<"$L"; sed -nE "$P4" <<<"$L"; sed -nE "$P5" <<<"$L"; sed -nE "$P6" <<<"$L"
    sed -nE "$P7" <<<"$L"; sed -nE "$P8" <<<"$L"; sed -nE "$P8B" <<<"$L"; sed -nE "$P9" <<<"$L"; sed -nE "$P10" <<<"$L"; } \
    | tr '\n' ' ' | sed 's/ *$//'
}
# 槽位表：**一张表同时给变量名与类型**，顺序就是 $JTMPL 的 %s 顺序（坑 692）。
# 此前这里是「read 一串名字 + 另一串名字喂 chknum」两张手抄表，实测名字表 58 项而模板 61 槽 ⇒
# 尾部三槽没名字、chknum 又把键名 CSV 当数字判（批 194 首跑死于 S2A）。表长与 %s 位数在下面各断言一次。
# 类型码：d=纯数字 h=sha256 前 12 c=提交界 7 位 p=路径 k=逗号键名 g=斜杠分组 s=非空串
SPECS=(
  XNCHG:d XNSRC:d XHEAD:c XOWN:d XOWNBAD:d
  XSRC1:p XA1:d XD1:d XSRC2:p XA2:d XD2:d XNET:d XLB:d XLN:d
  XKNT:d XKCSV:k XSHIFT:d XSHFP:g XSITEN:d XIMP:d XEPAIRS:d
  XLOCK:d XTLOCK:d XLD:d
  XF1:h XF2:h XF3:h XF4:h XF5:h XF6:h
  XSHA:h XNST:d XGRP:g XFL:d
  XSMOKE:d XCALL:d XMPRE:d XMNOW:d
  XVFILES:d XDRIFT:d XNEW:d XCHG:d XVST:s
  XORDN:d XON:d XOP:d XOF:d XTEN:d XTESHA:h
  XTNA:d XTFACE:s XTSHAPE:s XTWANT:d XTVSHA:d XTHS:d XTNU:d XTRD:d XPKEY:h XPTRA:h XPFACE:h
  XAC:h XAL:h XAW:h
  XPASS:d XFBASE:d XPLUS:d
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
# 样板入参：66 个无空格、无百分号的词元（有 % 会撞 printf 的格式位；段数 13，槽数=各段之和）
DJ=(21 2 89a76fd 21 0 src/transport/ssh/transport.cj 16 10 src/transport/ssh/key.cj 239 0 245 128109 128354 \
    5 array_index_writes_sites,head,lines,module_edges,pkg_edge_list 12 6/13 1897 1 1 \
    730 25 0 aff532c3dbb6 59634405ec69 756aa1daa8a8 63851cb005cf 5f0768c231d8 d637fd3fa2b2 \
    190bdca829a4 45 3/9/13/12/6/2 177 1 2 1261 1276 \
    138 2 1 1 SAME 7 9 8 1 8 c180609b2f4e \
    10 5条=0/1/2/1/3 5条=2/1/1/2/1 45 15 0 10 10 2bf0aa5afa75 83fa80c7ea7b 190bdca829a4 \
    21d902a0b66d d5cb38a1fca6 329280dcb2f1 15756 15711 45)
NDJ=${#DJ[@]}
[ "$NDJ" = 66 ] || die "样板词元实测 $NDJ ≠ 66（尺=数组长度）⇒ 与模板的 %s 位数不一致"
[ "$(printf '%s' "$JTMPL" | grep -o '%s' | wc -l)" = "$NDJ" ] \
  || die "模板 %s 位数实测 $(printf '%s' "$JTMPL" | grep -o '%s' | wc -l) ≠ 样板词元 $NDJ ⇒ 判定行会漏位（坑 648②）"
for w in "${DJ[@]}"; do case "$w" in *'%'*) die "样板词元含百分号（[$w]）⇒ 会污染 printf 格式串（坑 669 同族）";; esac; done
DLINE=$(jbuild "${DJ[@]}")
DGOT=$(jextract "$DLINE")
[ "$DGOT" = "${DJ[*]}" ] || {
  say "  样板行：$DLINE"
  die "判定行抽取尺开局自校不过：抽出 [$(clip "$DGOT" 260)] 而样板 [$(clip "${DJ[*]}" 260)]（首个差异词元位 $(python3 -c "
a='${DJ[*]}'.split(); b='$DGOT'.split()
i=0
while i<min(len(a),len(b)) and a[i]==b[i]: i+=1
print(i+1)")）⇒ 尺子与文案模板脱钩，本腿不配开跑（坑 672/648②）"; }
NSEGD=$(awk -F'｜' '{print NF}' <<<"$DLINE")
[ "$NSEGD" = 13 ] || die "样板行段数实测 $NSEGD ≠ 13（尺=awk -F'｜' NF）⇒ 段数锚与判定行结构脱钩（坑 648②）"
[ "$NSPC" = "$NDJ" ] || die "槽位表实测 $NSPC 槽 ≠ 模板/样板 $NDJ 槽（尺=数组长度）⇒ 名表与 %s 位数脱钩（坑 692）"
read -r -a DSAMP <<<"$DGOT"
tcheck DSAMP "样板行反抽" || die "槽位表在样板上不成立 ⇒ 表与抽取尺有一侧坏了，本腿不配开跑（坑 672/692）"
[ "$NDJ" = "$(printf "%s" "$JTMPL" | grep -o "%s" | wc -l)" ] || die "自校后再数一遍 %s 位数与样板词元数不等（$NDJ）⇒ 尺与模板在自校之后又动了（坑 648①）"
say "  判定行往返自校：模板 %s 位数=$NDJ、槽位表 $NSPC 项逐槽验形通过、样板 $NDJ 词元经 jbuild->jextract 逐字回环（段数 $NSEGD/13、首个差异位无；截短走 clip，locale=${CSAFE:-整串}）（坑 672/692）"

say "落点 O=$O LOG=$LOG 前缀要求=$EXPECT RID=$RID selftest=$SELF 仓=$REPO 面树=$VFACEROOT 起点=$BASE"
say "机器 nproc=$(nproc) 负载 $(cat /proc/loadavg) uid=$(id -u)"

# ---- 守卫④：与全量/性能/反证腿互斥（BUSY_PATS 与 step197.sh:150-151 同形，坑 435/454/563）----
MYPG=$(ps -o pgid= -p $$ | tr -d ' ')
busy(){ local p g; for p in $(pgrep -f "$1"); do [ "$p" = "$$" ] && continue; g=$(ps -o pgid= -p "$p" 2>/dev/null | tr -d ' '); [ -z "$g" ] && continue; [ "$g" = "$MYPG" ] && continue; return 0; done; return 1; }
BUSY_PATS=( 'run_gate\.sh g0$' 'step[0-9]+[a-z]*\.sh$' 'close[0-9]+[a-z]*\.sh$' 'chain1[0-9][0-9]perf\.sh$'
            'load1[0-9a-z]*\.sh$' 'quiet1[0-9]+\.sh$' 'teeth[0-9]+[a-z]*\.sh$' 'nc[a-z]*[0-9]+\.sh$' 'order191\.sh$'
            'sweep198[a-z]*\.sh$' )
say "== 守卫) 互斥等待 =="
if [ "$SELF" = 1 ]; then
  say "[SELFTEST] 本轮跳过互斥等待（台架语境自检）⇒ 本日志不得作为入树收盘证据，close 腿据此拒绝采信（坑 489）"
else
  nw=0
  while true; do
    hit=0
    for p in "${BUSY_PATS[@]}"; do busy "$p" && { hit=1; break; }; done
    [ "$hit" = 1 ] || break
    sleep 15; nw=$((nw + 1))
    [ $((nw % 4)) -eq 0 ] && say "  仍在等 $((nw * 15))s：$(pgrep -af 'run_gate\.sh g0$|teeth[0-9]+[a-z]*\.sh$|nc[a-z]*[0-9]+\.sh$|order191\.sh$' | grep -v "^$MYPG " | head -3 | clip 300 | tr '\n' ' ')"
  done
  say "  前序已退出 $(date +%T)（等了 $((nw * 15))s，尺=pgrep -f × BUSY_PATS 实测）"
fi

miss=""

# ============================================================================
say "== 0) 改动集现取 + 重链分型断言 + 交付件点名（尺=git diff --name-only HEAD 并 status --porcelain 去重）=="
git -C "$REPO" rev-parse --verify HEAD >/dev/null 2>&1 || die "$REPO 里 git 读不到 HEAD ⇒ 改动集尺空转（坑 588）"
git -C "$REPO" cat-file -e "$BASE^{commit}" 2>/dev/null || die "起点 $BASE 在仓内不存在 ⇒ diff 尺空转（坑 646）"
HEAD7=$(git -C "$REPO" rev-parse --short=7 HEAD)
CHGLIST=$( { git -C "$REPO" diff --name-only "$BASE"..HEAD
             git -C "$REPO" diff --name-only HEAD
             git -C "$REPO" status --porcelain | sed -E 's/^.{3}//; s/.* -> //'
           } | sed '/^$/d' | sort -u )
NCHG=$(printf '%s\n' "$CHGLIST" | grep -c .)
[ "$NCHG" -gt 0 ] || die "改动集实测 0 件 ⇒ 要么本批没落盘，要么尺空转（坑 646）"
N_SRC=$(printf '%s\n' "$CHGLIST" | grep -c '^src/')
S1_IN=$(printf '%s\n' "$CHGLIST" | grep -cxF "$SRC1")
S2_IN=$(printf '%s\n' "$CHGLIST" | grep -cxF "$SRC2")
TUN_IN=$(printf '%s\n' "$CHGLIST" | grep -c '^src/tunnel/tunnel.cj$')
[ "$N_SRC" = 2 ] || die "src 侧改动件实测 $N_SRC 件（尺=^src/ 前缀计数）≠ 2 ⇒ 本批主张「src 只动 key.cj 与 transport.cj」塌了：$(printf '%s\n' "$CHGLIST" | grep '^src/' | tr '\n' ' ')"
[ "$S1_IN" = 1 ] || die "改动集里没有 $SRC1（尺=grep -cxF 整行）⇒ handshake 调用点接线没落盘，下面的账全没有对象（坑 536）"
[ "$S2_IN" = 1 ] || die "改动集里没有 $SRC2（尺=grep -cxF 整行）⇒ VerifyHostKey 验签函数没落盘（坑 536）"
[ "$TUN_IN" = 0 ] || die "改动集里出现 tunnel.cj ⇒ 本批不动热路径的主张作废，须重跑 order191 与快照盘"
# 交付件只点名「本腿开跑时就必须在盘」的件：两件 src、反证腿、源形尺（§4 的 -nt 闸与 restore 复跑都要读它）、
# 本腿、工单。close198/art198 与记录件排在后面，在这里要求它们等于拿后置件给前置腿记绿（坑 649 的顺序耦合）。
DELIV=( "$SRC1" "$SRC2" tools/refactor-gate/gate/teeth198a.sh tools/refactor-gate/gate/vshape198.py
        tools/refactor-gate/gate/step198.sh tools/refactor-gate/stage/SSH-198.md )
NDEL=0; DMISS=""
for f in "${DELIV[@]}"; do
  grep -qxF "$f" <<<"$CHGLIST" || DMISS="$DMISS $f"
  NDEL=$((NDEL + 1))
done
NDLV=${#DELIV[@]}
[ -z "$DMISS" ] || die "本批交付件在改动集里缺点名：$DMISS（尺=grep -qxF 整行于 git 并集；数组长度实测 $NDLV）"
say "  HEAD=$HEAD7 起点=$BASE｜改动集 $NCHG 件（src 侧 $N_SRC 件 = $SRC1 $SRC2）｜交付件点名 $NDEL/$NDLV"
printf '%s\n' "$CHGLIST" | sed 's/^/    /' | tee -a "$LOG"
# 属主闸（坑 541/693）：改动集里有件属主不是 zen ⇒ protected_hardlinks=1 下 zen 侧 `cp -al` 会以
#   rc=1 报错并**静默少那一件**。批 194 实测：root 用编辑器写过 src/transport/ssh/transport.cj ⇒
#   nc188 的副本 481 件 / 真树 482 件，少的正是 25 个 .lock() 与 12 条下标写站点，四条臂集体错判
#   （三条诱饵臂 removed 反降、注入臂的期望串没落点），而 nc188.py 旧版把 cp 的返回值丢了
#   ⇒ 全程零红痕。清单取上面现取的 $CHGLIST，不写死件名（坑 631 同族：批 186 写死 ssh.cj、
#   批 187 改的却是 tunnel.cj，照抄上一批就把好腿判红）。
#   另注：全仓 root 件计数自本批起统一取 `run_gate.sh owncount`（挂账 #211 第二半）——该尺此前在
#   run_gate.sh:37、close192.sh:174、本件三处各抄一遍 find ⇒ 口径一漂就三处不同值（坑 640）。
#   本件的逐件 stat 问的是另一个问题（改动集里哪几件不是 zen），保留但必须进判定行（下面两槽）。
ROWN=$(ROOT="$REPO" bash "$G/run_gate.sh" owncount | sed -nE 's/^OWNCOUNT ([0-9]+)$/\1/p')
case "$ROWN" in ''|*[!0-9]*) die "从 run_gate.sh owncount 抽不出数字（[$ROWN]，尺=整行锚定 OWNCOUNT ([0-9]+)）⇒ 全仓属主尺没读数（坑 536/646）";; esac
NOWN=0; NOWNBAD=0; OWNMISS=""
while IFS= read -r rel; do
  [ -z "$rel" ] && continue
  [ -e "$REPO/$rel" ] || continue
  NOWN=$((NOWN + 1))
  own=$(stat -c '%U:%G' "$REPO/$rel") || die "$rel stat 取不到属主（尺=stat -c %U:%G）⇒ 属主闸没有读数（坑 536）"
  if [ "$own" != "zen:zen" ]; then NOWNBAD=$((NOWNBAD + 1)); OWNMISS="$OWNMISS $rel($own)"; fi
done <<< "$CHGLIST"
[ "$NOWN" -gt 0 ] || die "属主闸实测在盘件数 $NOWN = 0 ⇒ 这把尺空转（坑 646）"
# 两把尺问的不是同一个问题，也不互相覆盖：逐件 stat 只走改动集（能点出件名，坑 541 的 cp -al 少件在这一层），
#   全仓 owncount 覆盖 NC/nc_static 会碰到的其余件（坑 484）。两把尺都算完再合并成**一条** die，
#   这样红的时候既有件名可指、也有全仓总量，不必再回查一次（分成两条 die 时，前一条会遮掉后一条的红因）。
if [ "$ROWN" != 0 ] || [ "$NOWNBAD" != 0 ]; then
  die "属主闸红：改动集内非 zen:zen 实测 $NOWNBAD 件（在盘 $NOWN/$NCHG）⇒$OWNMISS｜$REPO 全仓 root 件 $ROWN 个（尺=run_gate.sh owncount）⇒ 台架 cp -al 副本会静默少件、NC 会 PermissionError 而链上记 DONE，先 chown zen:zen 再跑（坑 484/541/693）"
fi
say "  属主闸（坑 541/693）：改动集 $NCHG 件里在盘 $NOWN 件逐件 stat，非 zen:zen 实测 $NOWNBAD 件｜全仓 root 件 $ROWN 个（尺=run_gate.sh owncount）"

# 两件各自的 numstat：净额必须**分别**抽，再由两者求和喂给 §1c 的 lines 归因。
# 只数和一把尺（git diff --numstat -- src）会让"一件 +20、一件 -1"这种互相圆过去的形蒙过去（坑 637）。
read -r A1 D1 <<<"$(git -C "$REPO" diff --numstat HEAD -- "$SRC1" | awk 'NR==1{print $1, $2}')"
read -r A2 D2 <<<"$(git -C "$REPO" diff --numstat HEAD -- "$SRC2" | awk 'NR==1{print $1, $2}')"
for v in A1 D1 A2 D2; do case "${!v:-x}" in ''|*[!0-9]*) die "从 numstat 抽不出 $SRC1/$SRC2 的增删行数（$SRC1=[$A1/$D1] $SRC2=[$A2/$D2]）⇒ 归因放行断链（坑 637/646）";; esac; done
NET1=$((A1 - D1)); NET2=$((A2 - D2)); NET=$((NET1 + NET2))
say "  src 归因（尺=git diff --numstat HEAD -- <件> 首行两列）：$SRC1 +$A1/-$D1 净 $NET1｜$SRC2 +$A2/-$D2 净 $NET2｜合计净 $NET"
# 新增 import 行（§1c 钉 module_edges / pkg_edge_list 两个漂键用）：这条尺与 facts 的边表是**两条独立通道**
#   ——一边是 git diff 的 '+import ' 行，一边是 gate.py 解析出的包对权重（坑 668 的"两侧同刻同源＝恒真"反面）。
#   批 194 只动两件而无新边，本批 key.cj 为验签新增 `import mihomo.common.crypto.ed25519Verify` ⇒ 两键必漂。
IA1=$(git -C "$REPO" diff HEAD -- "$SRC1" | grep -cE '^\+import ')
IA2=$(git -C "$REPO" diff HEAD -- "$SRC2" | grep -cE '^\+import ')
IMP_TOT=$((IA1 + IA2))
for v in IA1 IA2; do case "${!v:-x}" in ''|*[!0-9]*) die "从 git diff 抽不出 $v 的新增 import 行数（[$IA1/$IA2]，尺=grep -cE '^\\+import '）⇒ 边漂归因没有分母（坑 536/646）";; esac; done
# 导入方包名由改动件路径推出（口径与 gate.py 的 mihomo.<dir> 一致）；§1c 用它断言"涨的那一对的发起方就是本批改动件"
SRCPKGS="mihomo.${SRC1#src/}"; SRCPKGS="${SRCPKGS%/*}"; SRCPKGS="${SRCPKGS//\//.}"
P2K="mihomo.${SRC2#src/}"; P2K="${P2K%/*}"; P2K="${P2K//\//.}"
[ "$P2K" = "$SRCPKGS" ] || SRCPKGS="$SRCPKGS,$P2K"
say "  import 归因（尺=git diff HEAD 的 '+import ' 行，逐件）：$SRC1 +$IA1｜$SRC2 +$IA2｜合计 $IMP_TOT 行｜发起方包 $SRCPKGS"
# 两件现盘形（seam 落定后的锚；teeth198a 的还原自证与这里同源同值才是"还原净"）
for pair in "$SRC1:$WANT_TRA_SHA:$WANT_TRA_LINES" "$SRC2:$WANT_KEY_SHA:$WANT_KEY_LINES"; do
  rel=${pair%%:*}; rest=${pair#*:}; want=${rest%%:*}; wln=${rest##*:}
  [ -s "$REPO/$rel" ] || die "读不到 $REPO/$rel（坑 536）⇒ seam 锚没有被测件"
  got=$(sha12_of "$REPO/$rel"); ln=$(wc -l < "$REPO/$rel")
  chkhex got "$got"
  { [ "$got" = "$want" ] && [ "$ln" = "$wln" ]; } \
    || die "$rel 现盘 ${ln}行/$got ≠ 本批锚 ${wln}行/$want（尺=sha256-12 现算 与 wc -l）⇒ seam 不是收口时那个形，或反证腿没还原净（坑 561）"
  say "  $rel 现盘 ${ln}行/$got == 锚 ${wln}行/$want"
done

# ============================================================================
say "== 1) 三账零动 + tunnel.cj 零改 + 六面 sha 不换（全部现取；197A 自本批起列入旧面账）=="
[ -s "$TUN" ] || die "读不到 $TUN（坑 536）⇒ 三账没有被测对象"
TLINES_GOT=$(wc -l < "$TUN"); TSHA_GOT=$(sha12_of "$TUN")
[ "$TLINES_GOT" = "$WANT_TLINES" ] || miss="$miss tunnel.cj 行数 $TLINES_GOT ≠ 锚 $WANT_TLINES（尺=wc -l）"
[ "$TSHA_GOT" = "$WANT_TLSHA" ] || miss="$miss tunnel.cj sha256-12 $TSHA_GOT ≠ 锚 $WANT_TLSHA ⇒ 本批不该动热路径"
LOCK_GOT=$(grep -rn --include='*.cj' -o '\.lock()' "$REPO/src" | wc -l)
TLOCK_GOT=$(grep -o '\.lock()' "$TUN" | wc -l)
[ "$LOCK_GOT" = "$WANT_LOCK" ] || miss="$miss lock_total $LOCK_GOT ≠ 锚 $WANT_LOCK（尺=grep -rn --include='*.cj' -o '.lock()' 于 src）⇒ seam 若真加了锁这条必须重议，不许改锚凑绿（坑 590）"
[ "$TLOCK_GOT" = "$WANT_TLOCK" ] || miss="$miss tunnel.cj .lock() $TLOCK_GOT ≠ 锚 $WANT_TLOCK"
NPUB_GOT=$(grep -c '^[[:space:]]*publishSnapshot(snap)$' "$TUN")
[ "$NPUB_GOT" = "$WANT_NPUB" ] || miss="$miss 发布点行级 $NPUB_GOT ≠ 锚 $WANT_NPUB ⇒ 现树处于改形态（坑 435/563）"
FACE_GOT=()
for pair in "t_realnest185.cj:$SHA185" "t_matchlock189.cj:$SHA189" "t_snapshot190.cj:$SHA190" "t_delay195.cj:$SHA195" "t_sshsess196.cj:$SHA196" "t_sshsess197.cj:$SHA197"; do
  fn=${pair%%:*}; want=${pair##*:}
  fp=$(find "$VFACEROOT/src" -name "$fn" | head -1)
  [ -n "$fp" ] && [ -s "$fp" ] || die "面树找不到 $fn（坑 536）⇒「sha 不换」没有被测对象"
  got=$(sha12_of "$fp")
  [ "$got" = "$want" ] || miss="$miss 旧面 $fn sha $got ≠ 锚 $want ⇒ 本批主张旧面零字节"
  FACE_GOT+=("$got")
done
say "  三账现取：lock_total=$LOCK_GOT tunnel.lock=$TLOCK_GOT 发布点=$NPUB_GOT｜tunnel.cj ${TLINES_GOT}行/$TSHA_GOT"
say "  六面 sha 现取（尺=sha256sum 前 12）：185A=${FACE_GOT[0]} 189A=${FACE_GOT[1]} 190A=${FACE_GOT[2]} 195A=${FACE_GOT[3]} 196A=${FACE_GOT[4]} 197A=${FACE_GOT[5]}"

say "== 1b) S_lockdial 两路现取（facts 重采 × baseline.json；站点账基线 0 ⇒ 新增即红）=="
FR=$O/facts.198.json
bash "$G/run_gate.sh" facts 198 >"$O/step198.facts.out" 2>&1 || die "facts 重采失败（$(tail -2 "$O/step198.facts.out" | tr '\n' ' ')）⇒ §1b 没有读数"
[ -s "$FR" ] || die "facts.198.json 缺失/零字节（坑 536）"
[ -s "$O/baseline.json" ] || die "读不到 $O/baseline.json（坑 536）⇒ 基线对照断了"
chown zen:zen "$FR" 2>/dev/null
LD_GOT=$(python3 - "$FR" "$O/baseline.json" "$WANT_LD" "$LOCK_GOT" "$NET" 2>"$O/step198.ld.err" <<'PY'
import json, sys
f = json.load(open(sys.argv[1], encoding="utf-8"))
b = json.load(open(sys.argv[2], encoding="utf-8"))
want_ld, want_lock, net = int(sys.argv[3]), int(sys.argv[4]), int(sys.argv[5])
for src, d in (("facts198", f), ("baseline", b)):
    assert "lockdial_total" in d and "lockdial_sites" in d and "lock_total" in d and "lines" in d, \
        "%s 缺 lockdial/lock_total/lines 键 ⇒ 不是 50 键口径的采集件（坑 636）" % src
assert f["lockdial_total"] == b["lockdial_total"] == want_ld, \
    "lockdial_total 两路 facts=%s baseline=%s ≠ 锚 %s" % (f["lockdial_total"], b["lockdial_total"], want_ld)
assert f["lockdial_sites"] == [] and b["lockdial_sites"] == [], \
    "站点账非空 facts=%s ⇒ S_lockdial 基线 0，新增即红（AGENTS 批 187 起）" % (f["lockdial_sites"],)
assert f["lock_total"] == b["lock_total"] == want_lock, \
    "lock_total 三向不等 树侧=%s facts=%s baseline=%s" % (want_lock, f["lock_total"], b["lock_total"])
assert f["lines"] - b["lines"] == net, \
    "lines 漂量 facts=%s - baseline=%s = %s ≠ 两件 numstat 净额之和 %s ⇒ 归因放行不成立（坑 637）" % (
        f["lines"], b["lines"], f["lines"] - b["lines"], net)
print(f["lockdial_total"])
PY
) || { [ -s "$O/step198.ld.err" ] && sed 's/^/    /' "$O/step198.ld.err" | tee -a "$LOG"; die "§1b 断言不过（原文见上，$O/step198.ld.err）"; }
LINES_NEW=$(python3 -c "import json,sys;print(json.load(open(sys.argv[1]))['lines'])" "$FR")
LINES_BASE=$(python3 -c "import json,sys;print(json.load(open(sys.argv[1]))['lines'])" "$O/baseline.json")
say "  S_lockdial total=$LD_GOT 站点账空（尺=facts.198×baseline 两路 python 交叉）｜lines 归因 $LINES_BASE +$NET = $LINES_NEW（尺=基线键 × 两件 numstat 之和）"

say "== 1c) 逐键比对：基线 50 键只许白名单 [$WANT_KEYS] 漂，且**每条自带独立锚**（白名单不等于豁免，坑 637/661/683）=="
# 白名单由 facts.198 的**实测漂键集合**定档（坑 686：不得照抄上一批的键集），逐条的主张：
#   lines        漂量 == 两件 numstat 净额之和（§1b 已钉）；
#   head         环境快照键，只许与现取 HEAD 等值（#182 口径未拍板 ⇒ 只回显不并账，坑 661）；
#   fqn_vector_verify_coverage  **漂与不漂都现算**：漂 ⇒ 只许 netip.Addr 一个向量 +1 且必须由本批新增面件供养；
#                              不漂 ⇒ 复算命中集必须既与两侧计数撞平、又不含本批新面（本批 198A 不含 Addr）。
#                              旧版在这里写死"必须漂"，换一张不含该 token 的面就直接假红（坑 668 的镜像形）。
#   array_index_writes_sites   行号位移三把独立尺＝条数不变／去行号后的「文件:表达式」集合不变／每条位移落在
#                              git diff 的 @@ 阶梯窗内（且 @@ 净额求和与 numstat 净额撞平）、只落在本批改动件上。
#                              旧版第三条写的是"位移恒等于该件净增"⇒ 不是不变量，批 194 靠巧合过腿（新认坑 702）。
#                              少一把都会退化成"允许漂"的空话（坑 683）。
#   pkg_edge_list              包对**集合**不变（只许权重涨）、涨的对数恰等于 §1b 现取的 '+import ' 行数、
#                              每对涨量恒 +1、发起方包必须是本批改动件所在包；
#   module_edges               模块对集合不变、变化的对数同上、每对 pkg_edges 恒 +1、且该模块的 pairs 列表逐字不变
#                              （本批实测：(mihomo.transport.ssh→mihomo.common.crypto) 2→3 与
#                               (mutsumi-proto→mutsumi-base) 176→177，两键同源于那一行新 import）。
#                              这两键此前不在白名单里（批 194 无新边），照抄旧键集会死在"白名单外还在漂"；
#                              只把键名加进白名单而不带上面四把尺，就是坑 683 说的"白名单当豁免"。
# 阶梯窗的读数来源：**-U0** 的 diff 头（纯插入 hunk 的旧行数为 0，才能区分"插在站点之上/之下"）。
#   只导两件本批改动件 ⇒ §1c 遇到"别的件站点也漂"时，hmap 里查不到该件即 die（不会误开一个窗把越界放行）。
D1F=$O/step198.d1.diff; D2F=$O/step198.d2.diff
git -C "$REPO" diff -U0 HEAD -- "$SRC1" >"$D1F" || die "导 $SRC1 的 -U0 diff 失败（坑 536）⇒ 阶梯窗没有读数"
git -C "$REPO" diff -U0 HEAD -- "$SRC2" >"$D2F" || die "导 $SRC2 的 -U0 diff 失败（坑 536）⇒ 阶梯窗没有读数"
for dv in D1F D2F; do
  [ -s "${!dv}" ] || die "${!dv} 零字节 ⇒ 阶梯窗空转，位移那条会退化成恒真（坑 646）"
  [ "$(grep -c '^@@ ' "${!dv}")" -gt 0 ] || die "${!dv} 抽不出 @@ 头（实测 $(grep -c '^@@ ' "${!dv}") 条）⇒ 位移窗没有落点（坑 638）"
done
chown zen:zen "$D1F" "$D2F" 2>/dev/null
C1=$(python3 - "$FR" "$O/baseline.json" "$NET" "$HEAD7" "$FACE198" "$WANT_COVVEC" "$WANT_COVD" \
        "$NET1" "$NET2" "$SRC1" "$SRC2" "$WANT_SITE_N" "$WANT_KEYS" "$IMP_TOT" "$SRCPKGS" \
        "$D1F" "$D2F" 2>"$O/step198.keys.err" <<'PY'
import json, os, re, sys
f = json.load(open(sys.argv[1], encoding="utf-8"))
b = json.load(open(sys.argv[2], encoding="utf-8"))
net, head, face198 = int(sys.argv[3]), sys.argv[4], sys.argv[5]
vec, vecd = sys.argv[6], int(sys.argv[7])
net1, net2, src1, src2, want_site_n = int(sys.argv[8]), int(sys.argv[9]), sys.argv[10], sys.argv[11], int(sys.argv[12])
allow, impn, srcpkgs = sys.argv[13], int(sys.argv[14]), set(sys.argv[15].split(","))
d1p, d2p = sys.argv[16], sys.argv[17]
ALLOW = set(allow.split())
COVK, SITEK = "fqn_vector_verify_coverage", "array_index_writes_sites"
assert ALLOW, "白名单入参解析后为空（[$allow]）⇒ 尺没入参，§1c 会恒绿（坑 536）"
diff = sorted(k for k in b if f.get(k) != b[k])
extra = [k for k in diff if k not in ALLOW]
assert not extra, "白名单外还在漂：%s（尺=基线 %d 键逐键比对 facts.198，白名单 %d 条）⇒ src 只动两件而别的键动了，先归因再入库" % (
    extra, len(b), len(ALLOW))
missing = [k for k in ALLOW if k not in diff]
assert not missing, "声明会漂的键实测没漂：%s（尺=同名比对）⇒ 白名单写宽了，本批归因表与现盘不一致（坑 661）"
assert f["lines"] - b["lines"] == net, \
    "lines 漂量 facts=%s - baseline=%s = %s ≠ numstat 净额之和 %s（坑 637）" % (
        f["lines"], b["lines"], f["lines"] - b["lines"], net)
assert f["head"] == head, "facts.head=%s ≠ 现取 git rev-parse --short=7 HEAD=%s ⇒ head 键只在与真 HEAD 等值时才许漂（坑 661）" % (f["head"], head)
cf, cb = f[COVK], b[COVK]
assert "_error" not in cf, "coverage 采集成 _error（verify src 没找到）⇒ g3 会退回 WARN，这条键的绿作废"
vdir = os.path.dirname(os.path.abspath(face198))
pat = re.compile(r"\b%s\b" % vec.split(".")[-1])           # gate.py:377 的 token 口径（末段词 + 词边界）
hits = sorted(fn for fn in os.listdir(vdir) if fn.endswith(".cj")
              and pat.search(open(os.path.join(vdir, fn), encoding="utf-8", errors="replace").read()))
fb = os.path.basename(face198)
if COVK in diff:
    moved = sorted(k for k in (set(cf) | set(cb)) if cf.get(k, {}).get("files") != cb.get(k, {}).get("files"))
    assert moved == [vec], "漂的向量实测 %s ≠ [%s]（尺=按向量比 files 计数）⇒ 与本批主张不一致" % (moved, vec)
    assert cf[vec]["files"] - cb[vec]["files"] == vecd, \
        "%s 向量漂量 %s ≠ %s（尺=files 计数差）" % (vec, cf[vec]["files"] - cb[vec]["files"], vecd)
    assert len(hits) == cf[vec]["files"], \
        "复算命中 %d 件 ≠ facts 报的 %d 件 ⇒ 尺与采集层脱钩（坑 640）" % (len(hits), cf[vec]["files"])
    assert fb in hits, "本批新增面件 %s 没被该 token 命中 ⇒ +1 不是它带来的，归因断链" % fb
    cov = "%s 向量 %s->%s 由新增面件 %s 供养（复算 %d 件同值）" % (vec, cb[vec]["files"], cf[vec]["files"], fb, len(hits))
else:
    # 「没漂」也必须是量出来的而不是推演来的：复算命中集里没有本批新面（它不含该 token），且两侧计数逐字同值。
    # 若新面含该 token 而键却没漂 ⇒ 采集层没看见新面（尺与盘脱钩），这条绿同样作废。
    assert fb not in hits, "本批新面 %s 含 token %s 而 %s 键未漂 ⇒ 采集层没看见新面（尺与盘脱钩，坑 640）" % (fb, vec.split(".")[-1], COVK)
    assert len(hits) == cf[vec]["files"] == cb[vec]["files"], \
        "键未漂却复算 %d ≠ facts %d ≠ 基线 %d ⇒ 这把尺没落点，未漂的绿作废（坑 668）" % (len(hits), cf[vec]["files"], cb[vec]["files"])
    cov = "%s 未漂（复算命中 %d 件、两侧同值，本批新面 %s 不含该 token）" % (vec, len(hits), fb)
# ---- 两条边键的独立锚（白名单不等于豁免，坑 683）：涨量必须由**另一条通道**供养 ----
# 通道 A＝facts/baseline 的边表（gate.py 解析 import 得来）；通道 B＝§1b 现取的 git diff '+import ' 行数。
# 只把键名塞进白名单的话，"边表漂了"这条既可以是新 import 也可以是有人悄悄改了别的件（坑 661 的宽白名单形）。
assert impn >= 0 and srcpkgs != {""}, \
    "新 import 行数 [%s] 或发起方包集合 [%s] 没解析出来 ⇒ 边漂归因没有分母（坑 536）" % (impn, sorted(srcpkgs))
def wmap(rows):
    out = {}
    for r in rows:
        assert len(r) == 3, "pkg_edge_list 行形不是 [发起包, 落包, 权重] → %r（坑 646）" % (r,)
        out[(r[0], r[1])] = r[2]
    return out
wb, wf = wmap(b["pkg_edge_list"]), wmap(f["pkg_edge_list"])
assert set(wb) == set(wf), "包对集合变了（仅基线 %s / 仅现盘 %s，尺=去掉权重的键集合）⇒ 本批新增或删除了一条包依赖，那不是「权重涨」，越界判据得先看（坑 683）" % (
    sorted(set(wb) - set(wf))[:3], sorted(set(wf) - set(wb))[:3])
up = sorted(k for k in wb if wb[k] != wf[k])
assert len(up) == impn, "权重变化的包对实测 %d 对 %s ≠ §1b 现取的 '+import ' 行数 %d（尺=两条独立通道：边表 ↔ git diff 行计数）⇒ 边漂没出处（坑 668/683）" % (
    len(up), ["%s->%s" % k for k in up][:3], impn)
assert all(wf[k] - wb[k] == 1 for k in up), \
    "包对涨量不是逐对 +1：%s（尺=同对权重差）⇒ 一行 import 记了两格，或边表与行数不同源（坑 648①）" % (
        [(k[0], k[1], wb[k], wf[k]) for k in up if wf[k] - wb[k] != 1][:3])
bad_from = [k[0] for k in up if k[0] not in srcpkgs]
assert not bad_from, "涨的包对里出现非本批改动件的发起方包 %s ∉ %s（尺=包对首元 vs 由改动件路径推出的包名）⇒ 这条边不归本批管（坑 683）" % (
    bad_from[:3], sorted(srcpkgs))
mb, mf = b["module_edges"], f["module_edges"]
assert set(mb) == set(mf), "模块对集合变了（仅基线 %s / 仅现盘 %s，尺=键集合）⇒ 与本批「只动两件 src」的主张矛盾（坑 683）" % (
    sorted(set(mb) - set(mf))[:3], sorted(set(mf) - set(mb))[:3])
mu = sorted(k for k in mb if mb[k] != mf[k])
assert len(mu) == impn, "变化的模块对实测 %d 对 %s ≠ 新 import 行数 %d（尺=按模块键比整值）⇒ 包级账与模块级账不同源（坑 640）" % (
    len(mu), mu[:3], impn)
for k in mu:
    assert mf[k]["pkg_edges"] - mb[k]["pkg_edges"] == 1, "%s 的 pkg_edges %s->%s 不是 +1（尺=同名键取值相减）（坑 648①）" % (
        k, mb[k]["pkg_edges"], mf[k]["pkg_edges"])
    assert sorted(mb[k]["pairs"]) == sorted(mf[k]["pairs"]), "%s 的 pairs 列表变了（仅基线 %s / 仅现盘 %s，尺=去掉行序的集合）⇒ 权重涨与新增包对混在一起，R2 棘轮的红会被这条绿吃掉（坑 683）" % (
        k, sorted(set(mb[k]["pairs"]) - set(mf[k]["pairs"]))[:3], sorted(set(mf[k]["pairs"]) - set(mb[k]["pairs"]))[:3])
edge = "包对涨 %d 对 [%s]、模块对涨 %d 对 [%s]，逐对 +1 且发起方包 ⊆ %s" % (
    len(up), " ".join("%s->%s %d->%d" % (k[0], k[1], wb[k], wf[k]) for k in up[:2]),
    len(mu), " ".join("%s %d->%d" % (k, mb[k]["pkg_edges"], mf[k]["pkg_edges"]) for k in mu[:2]),
    " ".join(sorted(srcpkgs)))
# ---- 站点位移那条的三把独立尺 ----
sb, sf = b[SITEK], f[SITEK]
assert len(sb) == len(sf) == want_site_n, \
    "站点条数实测 baseline=%s facts=%s ≠ 锚 %s（尺=list 长度）⇒ 本批新增/删除了数组写下站点，seam 主张「只改验签与调用点」塌了" % (len(sb), len(sf), want_site_n)
def split(s):
    parts = s.split(":", 2)
    assert len(parts) == 3, "站点串形不是 文件:行:表达式 → [%s]（坑 646）" % s
    return parts[0], int(parts[1]), parts[2]
kb = {}
for s in sb:
    fn, ln, ex = split(s)
    kb.setdefault((fn, ex), []).append(ln)
kf = {}
for s in sf:
    fn, ln, ex = split(s)
    kf.setdefault((fn, ex), []).append(ln)
assert sorted(kb) == sorted(kf), \
    "去行号后的（文件,表达式）集合变了（仅基线侧多 %s ／仅现盘侧多 %s，尺=按 : 拆两段后取键）⇒ 站点内容动了，不是纯位移（坑 683）" % (
        sorted(set(kb) - set(kf))[:3], sorted(set(kf) - set(kb))[:3])
# 位移那条的尺：**逐条撞 git diff 的 hunk 阶梯窗**，而不是"恒等于该件净增"。
#   后者不是不变量——一件净 +6 里若 5 行加在站点之下，站点只漂 1。批 194 恰好"改动全在站点之上"，
#   于是把巧合钉成了尺；本批 transport.cj 有一处 @@ -7,1 @@ 的 +1 在站点之上、其余在之下 ⇒ 正腿实测红
#   （新认坑 702）。改后的尺两侧不同源：窗由 @@ 头四列复原，位移由 gate.py 的行号实测 ⇒ 真能拒。
RE_HUNK = re.compile(r"^@@ -(\d+)(?:,(\d+))? \+(\d+)(?:,(\d+))? @@")
def hunks(p):
    out = []
    for l in open(p, encoding="utf-8", errors="replace").read().splitlines():
        m = RE_HUNK.match(l)
        if m:
            out.append((int(m.group(1)), int(m.group(2) or 1), int(m.group(4) or 1)))
    return out
shiftnet = {src1: net1, src2: net2}
hmap = {src1: hunks(d1p), src2: hunks(d2p)}
for k, hs in hmap.items():
    assert hs, "件 %s 的 -U0 diff 抽不出 @@ 头 ⇒ 阶梯窗没有读数（尺=@@ 头计数，件=[%s/%s]）（坑 646）" % (k, d1p, d2p)
    hs_net = sum(dd - bb for _, bb, dd in hs)
    assert hs_net == shiftnet[k], \
        "件 %s 的 @@ 头净额求和 %+d ≠ numstat 净额 %+d（尺=两条独立通道：@@ 四列相减求和 vs --numstat 两列相减）⇒ 位移窗与改动量脱钩，diff 件不是这件（坑 668）" % (
            k, hs_net, shiftnet[k])
def window(L, hs):
    """旧行 L 的位移区间 [lo,hi]：纯插入 hunk（b==0）插在旧行 a 之后 ⇒ 只有 L>a 才吃到；
       有旧行被改/删（b>0）时，L 落在 [a, a+b-1] 之内位移不确定，故 lo 等到 L>=a+b、hi 从 L>=a 就算。"""
    lo = hi = 0
    for a0, b0, d0 in hs:
        n = d0 - b0
        if b0 == 0:
            lo += n if L > a0 else 0
            hi += n if L >= a0 else 0
        else:
            lo += n if L >= a0 + b0 else 0
            hi += n if L >= a0 else 0
    return (lo, hi) if lo <= hi else (hi, lo)
shifted = amb = 0
for (fn, ex), lold in kb.items():
    if lold == kf[(fn, ex)]:
        continue
    assert fn in hmap, "站点漂动的件 %s 不在本批 src 改动集 %s ⇒ 位移归因断了（坑 683）" % (fn, sorted(hmap))
    for a, c in zip(sorted(lold), sorted(kf[(fn, ex)])):
        for (ha, hb, _hd) in hmap[fn]:
            assert not (hb > 0 and ha <= a < ha + hb), \
                "站点 %s 的旧行 %d 落在被改/被删区间 @@ -%d,%d @@ 内 ⇒ seam 动到了写下标那一行本身，须单独记账而不是记位移（坑 702）" % (
                    ex, a, ha, hb)
        lo, hi = window(a, hmap[fn])
        assert lo <= c - a <= hi, \
            "站点 %s 位移 %d->%d=%+d 不在 git diff 阶梯窗 [%+d,%+d] 内（尺=@@ 头复原 vs facts 行号）⇒ 行号漂动的出处不是本批 diff，另有人改了这件（坑 683）" % (
                ex, a, c, c - a, lo, hi)
        amb += 1 if lo != hi else 0
        shifted += 1
ks = " ".join(sorted(diff))
print("漂键集合实测 %s（白名单 %d 条各自带归因）｜head 现取等值 %s｜coverage：%s｜站点位移 %d 条逐条落在 git diff 阶梯窗内（歧义窗 %d 条、净额对 %d/%d 与 @@ 求和撞平）、条数 %d 不变、符号集合不变｜边账：%s" % (
    ks, len(ALLOW), head, cov, shifted, amb, net1, net2, len(sf), edge))
print("SHIFTN=%d" % shifted)
print("SHFNET=%d/%d" % (net1, net2))
print("EPAIRS=%d" % len(up))
PY
) || { [ -s "$O/step198.keys.err" ] && sed 's/^/    /' "$O/step198.keys.err" | tee -a "$LOG"; die "§1c 归因不过（原文见上，$O/step198.keys.err）"; }
KB=$(python3 -c "import json;print(len(json.load(open('$O/baseline.json'))))")
[ "$KB" = 50 ] || die "基线键数实测 $KB ≠ 50（尺=json 键计数）⇒ 入库形制破了（坑 636）"
NKEYLINE=$(printf '%s\n' "$C1" | grep -c .)
[ "$NKEYLINE" = 4 ] || die "§1c 摘要实测 $NKEYLINE 行 ≠ 4 行（摘要 + SHIFTN + SHFNET + EPAIRS 标记）⇒ 摘要形与尺脱钩（坑 648②）"
KEYDIF=$(sed -nE 's/^漂键集合实测 ([A-Za-z0-9_ ]+)（白名单.*/\1/p' <<<"$C1")
SHIFTN=$(sed -nE 's/^SHIFTN=([0-9]+)$/\1/p' <<<"$C1")
SHFNETP=$(sed -nE 's/^SHFNET=([0-9]+\/[0-9]+)$/\1/p' <<<"$C1")
EPAIRS=$(sed -nE 's/^EPAIRS=([0-9]+)$/\1/p' <<<"$C1")
[ -n "$KEYDIF" ] || die "§1c 摘要抽不出漂键集合（[$(clip "$C1" 160)]）⇒ 摘要形与尺脱钩（坑 648②）"
[ -n "$SHIFTN" ] || die "§1c 抽不出 SHIFTN 标记行 ⇒ python 侧改了没同步尺（坑 646）"
[ -n "$SHFNETP" ] || die "§1c 抽不出 SHFNET 标记行（[ $(clip "$C1" 200) ]）⇒ 判定行那一槽没出处（坑 646）"
[ -n "$EPAIRS" ] || die "§1c 抽不出 EPAIRS 标记行（[ $(clip "$C1" 200) ]）⇒ 边账那一槽没出处（坑 646）"
chknum EPAIRS "$EPAIRS"
# 边账的两把尺来自**不同通道**：EPAIRS 由 python 从 facts/baseline 的边表现算，IMP_TOT 由 §1b 从 git diff 数行。
#   比它们不是走个过场：python 侧的 len(up)==impn 断言吃的是同一个入参，所以那条在 python 里是恒等的
#   （坑 668），真正的对撞必须回到 bash 这侧做（批 194 无新边 ⇒ 该腿当时结构上不存在）。
[ "$EPAIRS" = "$IMP_TOT" ] || die "§1c 边表实测涨包对 $EPAIRS 对 ≠ §1b 的 '+import ' 行数 $IMP_TOT 行（尺=两条独立通道对撞）⇒ 边漂不归本批新增 import，先归因再入库（坑 668/683）"
# 两把独立尺：python 侧回显的 net 对 ↔ bash 侧 numstat 现算的 net 对。同源则恒真，故这里比的是**不同出处**（坑 668）。
[ "$SHFNETP" = "$NET1/$NET2" ] || die "§1c 位移净额对 [$SHFNETP] ≠ bash 侧 numstat 现算 [$NET1/$NET2]（尺=两条独立通道对撞）⇒ 判定行那一槽的出处断了（坑 683/668）"
chknum SHIFTN "$SHIFTN"
[ "$KEYDIF" = "$WANT_KEYS" ] || die "漂键集合实测 [$KEYDIF] ≠ 本批声明 [$WANT_KEYS]（尺=python sorted 空格拼接 + sed 整行锚）⇒ 白名单自己漂了，先归因再入库（坑 661）"
SAYC1=$(printf '%s\n' "$C1" | head -1)
say "  $SAYC1"

say "== 1d) 新面 198A 登记：sha12 + 执行态判据数 + 分组尺 3/9/13/12/6/2 =="
[ -s "$FACE198" ] || die "新面件 $FACE198 缺失/零字节（坑 536）⇒ PLUS 没有出处"
SHA198_GOT=$(sha12_of "$FACE198")
[ "$SHA198_GOT" = "$SHA198_WANT" ] || miss="$miss 198A sha12 现取 $SHA198_GOT ≠ 锚 $SHA198_WANT ⇒ 面在本腿开跑后又改过，判定串作废（坑 631）"
F198_LINES=$(wc -l < "$FACE198")
[ "$F198_LINES" = "$FACE198_LINES" ] || miss="$miss 198A 行数 $F198_LINES ≠ 锚 $FACE198_LINES（尺=wc -l）⇒ 面件与本批登记不一致"
# 基数尺与面构造**同源**（坑 700）：40 条向量由 HkVec 行现取，前提/表自洽由"执行函数里、向量循环前后"
# 的 check 行数现取。此前这里是 grep -c 'check("hk198/'，实测只得 **6**（向量是循环里一条模板串），
# 拿 6 去撞锚 45 会把恒等式基数写死成假数。
N_ROWS=$(grep -c '^    HkVec(' "$FACE198")
[ "$N_ROWS" -gt 0 ] || die "抽不出 HkVec 行数（实测 $N_ROWS）⇒ 面形变了，基数尺没有落点（坑 646）"
LOOP_AT=$(grep -nE '^    for \(v in HK_ROWS\) \{' "$FACE198" | tail -1 | cut -d: -f1)
[ -n "$LOOP_AT" ] || die "抽不出向量循环行号 ⇒ 前提/表自洽两组没边界（坑 646）"
N_PREM=$(awk -v L="$LOOP_AT" 'NR<L && /^    check\("hk198\//{c++} END{print c+0}' "$FACE198")
N_TAB=$(awk -v L="$LOOP_AT" 'NR>L && /^    check\("hk198\//{c++} END{print c+0}' "$FACE198")
N_EXEC=$((N_ROWS + N_PREM + N_TAB))
[ "$N_EXEC" = "$WANT198" ] || miss="$miss 198A 执行态判据实计 $N_EXEC（=$N_ROWS 向量 + $N_PREM 前提 + $N_TAB 表自洽）≠ 锚 $WANT198（尺=同源计数）⇒ 恒等式基数与面不一致（坑 648①/700）"
# 四段分组尺也从 HkVec 第二列（group 字段）现取，不数判据名（坑 700 同族）
for g in ed25519 rsa ecdsa parse; do
  gv=$(grep -cE "^    HkVec\(\"[A-Za-z0-9._-]+\", \"$g\"" "$FACE198")
  [ "$gv" -gt 0 ] || miss="$miss 分组 $g 现取 $gv 条 ⇒ 面里这一组没了（尺=group 列正则，假白名单方向坑 638）"
  printf -v "G_$g" '%s' "$gv"
done
[ "$((G_ed25519 + G_rsa + G_ecdsa + G_parse))" = "$N_ROWS" ] \
  || miss="$miss 四段合计 $((G_ed25519 + G_rsa + G_ecdsa + G_parse)) ≠ 向量行 $N_ROWS ⇒ 有向量没归组，分组尺遮住了它（坑 700）"
GRP="$N_PREM/$G_ed25519/$G_rsa/$G_ecdsa/$G_parse/$N_TAB"
[ "$GRP" = "$WANT_GROUPS" ] || miss="$miss 分组尺实测 $GRP ≠ 锚 $WANT_GROUPS（尺=HkVec 的 group 列 + 循环前后 check 行数）"
# 注册位：冒烟块 1 处 + 全量尾巴 1 处；只写冒烟块而漏全量尾巴 = 面在套跑里根本没跑（假绿账）
N_SMOKE=$(grep -cF 'VERIFY_ONLY") == "198A"' "$MAIN198")
N_CALL=$(grep -cF '    tHostKey198()' "$MAIN198")
[ "$N_SMOKE" = 1 ] || miss="$miss main.cj 的 198A 冒烟块实测 $N_SMOKE ≠ 1（尺=grep -cF 字面锚）"
[ "$N_CALL" = 2 ] || miss="$miss main.cj 里 tHostKey198() 调用点实测 $N_CALL ≠ 2（冒烟块 + 全量尾巴各 1，尺=grep -cF 行首缩进锚）"
MAIN_NOW=$(wc -l < "$MAIN198")
[ "$MAIN_NOW" = "$MAIN_POST" ] || miss="$miss main.cj 现盘 $MAIN_NOW 行 ≠ 锚 $MAIN_POST（尺=wc -l；注册前锚 $MAIN_PRE）⇒ 注册形与本批登记不一致"
# MAIN_PRE 与 MAIN_POST 若都只是常量，两者相减的"注册净增 15 行"就是自己掩护自己（坑 651/668）。
#   注册前值另取一条通道：批 194 的 step197.log 判定痕里"197A 账"行尾印着当时的注册后行数，那正是本批的起点。
M197L=$(grep -c '^  197A 账' "$O/step197.log" 2>/dev/null)
[ "${M197L:-0}" = 1 ] || die "批 194 痕 $O/step197.log 里「197A 账」行实测 $M197L 条 ≠ 1（整行前缀锚定）⇒ 起点行数没有出处，MAIN_PRE 退回裸常量（坑 638/648②）"
MAIN_PRE_LOG=$(sed -nE 's/^  197A 账.*｜main [0-9]+->([0-9]+) 行$/\1/p' "$O/step197.log")
[ "$(printf '%s\n' "$MAIN_PRE_LOG" | grep -c .)" = 1 ] \
  || die "从 step197.log 抽出的起点行数不是单值（实测 $(printf '%s\n' "$MAIN_PRE_LOG" | grep -c .) 条，值=[${MAIN_PRE_LOG}]）⇒ 捕获组没整行锚定，会把判定痕里的别的数一并带出（坑 648②）"
[ "$MAIN_PRE_LOG" = "$MAIN_PRE" ] \
  || miss="$miss 注册前锚 $MAIN_PRE ≠ 批 194 痕现取 $MAIN_PRE_LOG（尺=两条通道：常量锚 vs step197.log 的 197A 账行尾）⇒ 起点被中途改过，或本批锚抄错批（坑 651）"
[ "$((MAIN_NOW - MAIN_PRE_LOG))" = 15 ] \
  || miss="$miss 注册净增 $((MAIN_NOW - MAIN_PRE_LOG)) 行 ≠ 15（尺=现盘 wc -l 减批 194 痕现取值）⇒ main.cj 里除了 198A 注册还有别的改动没记账"
say "  main 起点跨通道对撞（尺=锚 $MAIN_PRE vs 批 194 痕现取 $MAIN_PRE_LOG）：等值通过，注册净增 $((MAIN_NOW - MAIN_PRE_LOG)) 行"
say "  198A 账（尺全现取）：sha12=$SHA198_GOT 行数=$F198_LINES 判据 $N_EXEC 条（向量 $N_ROWS + 前提 $N_PREM + 表自洽 $N_TAB）分组 $GRP｜注册 冒烟块 $N_SMOKE 调用点 $N_CALL｜main ${MAIN_PRE_LOG}->${MAIN_NOW} 行（起点由 step197.log 现取）"

# ============================================================================
say "== 2) 面树双尺（本批漂动非零 ⇒ 判据改成漂动件逐条归因，不是漂动数=0）=="
VROOT_SRC=$VFACEROOT/src
[ -d "$VROOT_SRC" ] || die "面树目录不存在（坑 536）"
FT0=$(git -C "$REPO" log -1 --format=%ct "$BASE")
[ -n "${FT0:-}" ] || die "取不到 $BASE 的 commit 时刻 ⇒ 时间尺空转（坑 646）"
VFILES=$(find "$VROOT_SRC" -name '*.cj' | wc -l)
VFACE=$(find "$VROOT_SRC" -name 't_*.cj' | wc -l)
DRIFTLIST=$(find "$VROOT_SRC" -name '*.cj' -newermt "@$FT0" | LC_ALL=C sort)
NDRIFT=$(printf '%s\n' "$DRIFTLIST" | grep -c .)
[ "$NDRIFT" -gt 0 ] || miss="$miss 时间尺漂动实测 0 件（尺=find -newermt @$FT0）⇒ 本批新增了面件，0 说明尺子或口径坏了（假白名单，坑 638）"
VF_DEL=( "src/main.cj" "src/t_hostkey198.cj" )
NDV=${#VF_DEL[@]}
HIT=0; VMISS=""
for rel in "${VF_DEL[@]}"; do
  grep -qxF "$VFACEROOT/$rel" <<<"$DRIFTLIST" && HIT=$((HIT + 1)) || VMISS="$VMISS $rel"
done
[ "$HIT" = "$NDV" ] || miss="$miss 归因清单里有件没被时间尺抓到：$VMISS（命中 $HIT/$NDV，尺=清单逐条 grep -qxF 于漂动件集）⇒ 它 mtime 没跟上批 = 改动没落盘"
EXTRA=$(comm -23 <(printf '%s\n' "$DRIFTLIST") <(printf '%s\n' "${VF_DEL[@]/#/$VFACEROOT/}" | LC_ALL=C sort))
NEXTRA=$(printf '%s\n' "$EXTRA" | grep -c .)
[ "$NEXTRA" = 0 ] || miss="$miss 时间尺抓到 $NEXTRA 件**未登记**的漂动：$(echo "$EXTRA" | tr '\n' ' ')（尺=comm -23 漂动集 减 归因清单）⇒ 清单不全 = 起点盘漏件（假白名单）"
VTMP=$O/faces.step198.now
: > "$VTMP"
while read -r fn; do printf '%s  %s\n' "$(sha256sum < "$fn" | cut -c1-12)" "$fn" >> "$VTMP"; done < <(find "$VROOT_SRC" -name '*.cj' | LC_ALL=C sort)
VFP=$O/faces.pre197.txt
[ -s "$VFP" ] || die "缺批 194 起点盘 $VFP（坑 528/536）⇒ 指纹尺没有对照侧，不许只靠时间尺记绿"
NEWONLY=$(comm -13 <(awk '{print $2}' "$VFP" | LC_ALL=C sort) <(awk '{print $2}' "$VTMP" | LC_ALL=C sort))
NN=$(printf '%s\n' "$NEWONLY" | grep -c .)
CHANGED=$(join -1 2 -2 2 <(LC_ALL=C sort -k2 "$VFP") <(LC_ALL=C sort -k2 "$VTMP") | awk '$2!=$3{print $1}' | LC_ALL=C sort)
NC=$(printf '%s\n' "$CHANGED" | grep -c .)
ALLOWED=$(printf '%s\n' "${VF_DEL[@]/#/$VFACEROOT/}" | LC_ALL=C sort)
NALOW=$(printf '%s\n' "$ALLOWED" | grep -c .)
[ "$NALOW" = "${#VF_DEL[@]}" ] || die "归因清单右列实测 $NALOW 件 ≠ 数组 ${#VF_DEL[@]} 件 ⇒ 右列没成型，comm 的差集会静默少一列（坑 691）"
LEFTD=$( { printf '%s\n' "$NEWONLY"; printf '%s\n' "$CHANGED"; } | LC_ALL=C sort )
NLLEFT=$(printf '%s\n' "$LEFTD" | grep -c .)
[ "$NLLEFT" = "$((NN + NC))" ] || die "左列实测 $NLLEFT 条 ≠ 新增 $NN + 漂离 $NC ⇒ 两集有重件或有条目被吞（坑 691）"
OFFDISK=$(comm -23 <(printf '%s\n' "$LEFTD") <(printf '%s\n' "$ALLOWED")); rcoff=$?
[ "$rcoff" = 0 ] || die "指纹差集 comm -23 rc=$rcoff ≠ 0 ⇒ 这把尺根本没跑，读数不许记 0（坑 660/691）"
NOFF=$(printf '%s\n' "$OFFDISK" | grep -c .)
# 正证腿（坑 489/691）：往左列塞一条不在归因清单上的路径，同一把尺必须报越界 1 件。
# 这条不是装饰：批 192/193 的 comm 形（here-string 占操作数位）在这一步会直接 die，而不是继续记 0。
SPOOFD=$( { printf '%s\n' "$LEFTD"; printf '%s\n' "$VFACEROOT/src/t_step198_spoof691.cj"; } | LC_ALL=C sort )
SOD=$(comm -23 <(printf '%s\n' "$SPOOFD") <(printf '%s\n' "$ALLOWED")); rcsp=$?
[ "$rcsp" = 0 ] || die "正证腿 comm rc=$rcsp ≠ 0（坑 691）"
SNOFF=$(printf '%s\n' "$SOD" | grep -c .)
[ "$SNOFF" = 1 ] || die "正证腿实测越界 $SNOFF ≠ 1 ⇒ 这把尺在本机没牙，未登记 $NOFF 的绿作废（坑 489）"
[ "$NOFF" = 0 ] || miss="$miss 指纹盘有 $NOFF 件漂离不在归因清单：$(echo "$OFFDISK" | tr '\n' ' ')（尺=comm 现取，新增 $NN / 改面 $NC）"
[ "$NN" = 1 ] && [ "$NC" = 1 ] || miss="$miss 指纹盘漂离实测 新增 $NN 件／改面 $NC 件 ≠ 1/1（尺=comm -13 与 join 后按 sha 列不等计数）⇒ 与本批主张（新增 t_hostkey198 + 改 main）不符"
V198=$O/faces.pre198.txt
if [ -s "$V198" ]; then
  cmp -s "$VTMP" "$V198" || miss="$miss 本批起点盘 $V198 与现取盘不等（差异 $(cmp -l "$VTMP" "$V198" 2>/dev/null | wc -l) 字节）⇒ 起点盘被中途改过（坑 528 只建不改）"
  VST=SAME
else
  VDRIFT_OK=0; [ "$NOFF" = 0 ] && [ "$NDRIFT" = "$NDV" ] && VDRIFT_OK=1
  [ "$VDRIFT_OK" = 1 ] || die "两把尺已红（漂动 $NDRIFT 件 / 未登记漂离 $NOFF 件）而起点盘缺失 ⇒ 没有资格固化本批锚（坑 528/646）"
  cp -p "$VTMP" "$V198"; VST=新建固化
fi
say "  面树账（双尺现取）：.cj $VFILES 件／面件 $VFACE 件｜时间尺自 $BASE（$(date -d "@$FT0" '+%F %T')）漂动 $NDRIFT 件，逐条命中归因清单 $HIT/$NDV，未登记 $NEXTRA"
say "  指纹尺（锚 $VFP $(grep -c . "$VFP") 件 vs 现取 $(grep -c . "$VTMP") 件，尺=comm -13/join/comm -23 双 <(…) 且 rc 现取）：新增 $NN（$NEWONLY）／sha 漂离 $NC（$CHANGED）／未登记 $NOFF（comm rc=$rcoff，左列 $NLLEFT 条·右列 $NALOW 条）｜正证腿注入 1 条未登记路径实测越界 $SNOFF 件（rc=$rcsp）｜$V198=$VST"

# ============================================================================
say "== 3) 顺序哨兵现盘自洽（$O/order191.log）+ order191.sh 台架↔仓内同字节 =="
# 本批不动 tunnel.cj ⇒ order191 只作**现盘自洽**复核（不重跑九臂）；新鲜度尺换成
# 「日志必须不比 tunnel.cj 旧」而不是「必须比某驱动新」（批 193 没改驱动，旧尺是恒真的空话，坑 668）。
OL=$O/order191.log
TEF=$O/order191.teeth.txt
[ -s "$OL" ] || die "缺 $OL 或零字节（坑 536）⇒「锁内拍快照、出锁发布」退回纯文字主张"
[ -s "$TEF" ] || die "缺 $TEF 或零字节（坑 536）"
nSelfLoose=$(grep -acF '[SELFTEST]' "$OL")
nSelf=$(grep -acE '^\[SELFTEST\]' "$OL")
[ "$nSelf" = 0 ] || die "order191.log 含行首 [SELFTEST] 标记 $nSelf 行（尺=grep -cE 行首锚）⇒ 自检轮不作入树证据（坑 489/659）"
[ "$nSelfLoose" = "$nSelf" ] || say "  注：宽松串命中 $nSelfLoose 行而行首锚 0 行 ⇒ 那是说明行不是标记本体（坑 659），采信行首锚"
PAT_GUARD="^\[GUARD\] 现树 tunnel\.cj sha12=$TSHA_GOT 期望=$WANT_TLSHA 行数=$WANT_TLINES 发布点行级=$NPUB_GOT$"
n1=$(grep -cE "$PAT_GUARD" "$OL")
[ "$n1" = 1 ] || miss="$miss order191.log 的 GUARD 锚整行命中 $n1 ≠ 1（模式见上）⇒ 日志与本批不同树（坑 646/631）"
oline=$(sed -nE 's/^臂数 ([0-9]+) 通过 ([0-9]+) 失败 ([0-9]+)$/\1 \2 \3/p' "$OL" | tail -1)
read -r ON OP OF <<<"$oline"
case "${ON:-x}${OP:-x}${OF:-x}" in ''|*[!0-9]*) miss="$miss ORDER191 臂账抽取失败（[$oline]）⇒ 汇总行形变了（坑 646）"; ON="";; *)
  [ "$((OP + OF))" = "$ON" ] && [ "$OF" = 0 ] && [ "$ON" -gt 0 ] || miss="$miss ORDER191 臂账 [$oline] 不自洽（须 通过+失败==臂数、失败=0）";; esac
NDRV=$(awk '/^ARMS=\(/{f=1} f{print} f && /\)$/{f=0}' "$GG/order191.sh" | grep -oE '"[A-Z][A-Za-z0-9_]*:' | wc -l)
[ "$NDRV" -gt 0 ] || miss="$miss 从仓内 order191.sh 数不出 ARMS 臂数（驱动形状变了，坑 646）"
[ -z "${ON:-}" ] || [ "$ON" = "$NDRV" ] || miss="$miss ORDER191 臂账 $ON ≠ 驱动实测 $NDRV ⇒ 尺子改过没重跑（坑 499）"
[ "$NDRV" = "$ORDER_N" ] || miss="$miss 驱动实测臂数 $NDRV ≠ 锚 $ORDER_N（尺=ARMS 数组行内大写名计数）"
n3=$(grep -cE '^ORDER191: OK ' "$OL")
[ "$n3" = 1 ] || miss="$miss order191.log 判定行命中 $n3 ≠ 1（坑 561）"
[ "$OL" -nt "$TUN" ] || miss="$miss order191.log 不比 tunnel.cj 新 ⇒ 热路径改过而九臂没重跑（坑 499）"
[ -s "$G/order191.sh" ] || die "缺台架件 $G/order191.sh（坑 536）⇒ 台架↔仓内对拍没有对照侧"
cmp -s "$G/order191.sh" "$GG/order191.sh" || miss="$miss order191.sh 台架($(sha12_of "$G/order191.sh"))≠仓内($(sha12_of "$GG/order191.sh"))（尺=cmp -s）⇒ 跑的不是入仓件（坑 542）"
for c in "$G/order191.sh" "$GG/order191.sh"; do
  cg=$(grep -c '落点越界' "$c")
  [ "$cg" -ge 1 ] || miss="$miss $c 的落点越界闸实测 $cg = 0 ⇒ #188 的处置没回灌到这一侧（坑 666）"
done
TE_SHA=$(sha12_of "$TEF"); TEN=$(grep -c . "$TEF")
[ "$TE_SHA" = "$TE_SHA_WANT" ] || miss="$miss 牙串 sha $TE_SHA ≠ 锚 $TE_SHA_WANT（批 189 收盘锚）⇒ 既有牙串不许改"
[ "$TEN" = "$TE_N" ] || miss="$miss 牙串条数 $TEN ≠ 锚 $TE_N（尺=grep -c .）"
say "  order191 现盘账：臂账 ${ON:-?}/${OP:-?}/${OF:-?}=驱动实测 $NDRV（锚 $ORDER_N）｜GUARD 命中 $n1 判定行 $n3｜日志比 tunnel.cj 新=$([ "$OL" -nt "$TUN" ] && echo 是 || echo 否)｜台架 sha12=$(sha12_of "$G/order191.sh") 仓内 $(sha12_of "$GG/order191.sh")｜牙串 $TEN 条 $TE_SHA"

# ============================================================================
say "== 4) 面有牙反证现盘（$O/teeth198a.log；本腿只读不重跑）=="
TL=$O/teeth198a.log
[ -s "$TL" ] || die "缺 $TL 或零字节（坑 536）⇒「198A 不是恒绿面」退回纯文字主张（坑 489）"
# 落点自证行（坑 656/660）：teeth198a 的新形是「[落点自证] LOG=…  O=…  尺=teeth198a」，词间两空格、整行锚定
L0=$(sed -nE 's/^\[落点自证\] LOG=[^ ]+  O=([^ ]+)  尺=teeth198a$/\1/p' "$TL" | head -1)
[ -n "$L0" ] || die "teeth198a.log 抽不出落点行（首行形变了，坑 646）⇒ 无法证明这份痕属于本轮台架"
[ "$L0" = "$O" ] || die "teeth198a.log 的落点是 [$L0] 而本轮 \$O 是 [$O]（尺=整行锚定 + 等值）⇒ 沙箱痕不得作正式证据（坑 656/660）"
nOKt=$(grep -cE '^TEETH198A: OK ' "$TL")
[ "$nOKt" = 1 ] || die "teeth198a 判定行命中 $nOKt ≠ 1（尺=grep -cE 行首锚）⇒ 没有判定痕或有份数不明，本腿拒绝记绿（坑 561）"
nFTt=$(grep -cE '^TEETH198A: FATAL' "$TL")
[ "$nFTt" = 0 ] || miss="$miss teeth198a.log 含 FATAL $nFTt 行 ⇒ 与 OK 判定行并存即本轮作废（反抽自证/还原没净，坑 561/662）"
nNL=$(grep -cE ': NEEDS-LOOK ' "$TL")
[ "$nNL" = 0 ] || miss="$miss teeth198a.log 含 NEEDS-LOOK 兜底痕 $nNL 行 ⇒ 有臂没合格（坑 561）"
nRF=$(grep -cE '^\[RESTORE\] FATAL' "$TL")
[ "$nRF" = 0 ] || miss="$miss teeth198a.log 含 [RESTORE] FATAL $nRF 行 ⇒ 还原自证本身红着（sha 或取形），改动集读数不可信（坑 655）"
# 臂账三处同源（坑 179/662）：驱动 ARMS 数组 ↔ 驱动 face_arm/shape_arm 调用行 ↔ 日志的「合格」行
ARMLINE=$(sed -nE 's/^ARMS=\(([^)]*)\)/\1/p' "$GG/teeth198a.sh")
[ "$(printf '%s\n' "$ARMLINE" | grep -c .)" = 1 ] || die "ARMS 行抽出行数 $(printf '%s\n' "$ARMLINE" | grep -c .) ≠ 1 ⇒ 臂表形变了，尺没落点（坑 646/660）"
read -r -a ARMS_DRV <<<"$ARMLINE"
NT_ARMS_DRV=${#ARMS_DRV[@]}
NFACE_DRV=$(grep -cE '^face_arm [A-Za-z0-9_]+ ' "$GG/teeth198a.sh")
NSHAPE_DRV=$(grep -cE '^shape_arm [A-Za-z0-9_]+ ' "$GG/teeth198a.sh")
[ "$NT_ARMS_DRV" -gt 0 ] || die "抽不出 teeth198a.sh 的 ARMS 臂表（实测 $NT_ARMS_DRV）⇒ 臂账没有出处（坑 646）"
[ "$((NFACE_DRV + NSHAPE_DRV))" = "$NT_ARMS_DRV" ] || die "驱动臂账不自洽：face_arm $NFACE_DRV + shape_arm $NSHAPE_DRV ≠ ARMS 实测 $NT_ARMS_DRV（尺=三处独立 grep）⇒ 有臂声明了没跑（坑 638）"
# 诱饵臂名从驱动现取（face_arm 的末参 1 = 允许零红），不写死臂名/不写死位置
DECOY=$(sed -nE 's/^face_arm ([A-Za-z0-9_]+) "[^"]*" "" "" 1$/\1/p' "$GG/teeth198a.sh")
NDEC=$(printf '%s\n' "$DECOY" | grep -c .)
[ "$NDEC" = 1 ] || die "诱饵臂现取 $NDEC 条（[$(printf '%s' "${DECOY:-空}" | tr '\n' ' ')]）≠ 1 ⇒「绿必须带牙」缺反半边（坑 489）"
say "  臂账三处同源：ARMS 数组 $NT_ARMS_DRV ＝ 调用行 $((NFACE_DRV + NSHAPE_DRV))（面 $NFACE_DRV ＋ 尺 $NSHAPE_DRV）｜诱饵臂名现取 $DECOY（尺=sed 末参 1）"
# 判定行前段（臂数 + 两条红串）与后段（恒等式/盲区/互异/三枚 sha12）各自整行锚定，均单值
JB=$(sed -nE 's/^TEETH198A: OK 臂数 ([0-9]+)（面臂 ([0-9]+) 条红串 ([^/]+)\/ 尺臂 ([0-9]+) 条红串 ([^）]+)）.*/\1|\2|\3|\4|\5/p' "$TL" | tail -1)
[ -n "$JB" ] || die "判定行前段反抽不中（尺=sed 整行锚定）⇒ 文案与尺子脱钩，本腿拒绝记绿（坑 648②）：$(clip "$(grep -m1 '^TEETH198A: OK ' "$TL")" 200)"
IFS='|' read -r jNA jNAF FSTR jNAS SSTR <<<"$JB"
FSTR=${FSTR# }; FSTR=${FSTR% }
SSTR=${SSTR# }; SSTR=${SSTR% }
JC=$(sed -nE 's/^TEETH198A: OK .*恒等式面 pass\+fail==([0-9]+) 尺条数==([0-9]+) \+ 面盲区自证 handshake 出现 ([0-9]+) 处 \+ 红集合互异 ([0-9]+)\/([0-9]+) \+ 还原后三件 sha12 与起点同值 ([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})$/\1 \2 \3 \4 \5 \6 \7 \8/p' "$TL" | tail -1)
[ -n "$JC" ] || die "判定行后段反抽不中（尺=sed 整行锚定 + 行尾锚）：$(clip "$(grep -m1 '^TEETH198A: OK ' "$TL")" 200)（坑 648②）"
read -r jWANT jNV jHS jNU jTOT jK jTRA jFACE <<<"$JC"
for v in jNA jNAF jNAS jWANT jNV jHS jNU jTOT; do chknum "$v" "${!v}"; done
for v in jK jTRA jFACE; do chkhex "$v" "${!v}"; done
[ "$jNA" = "$NT_ARMS_DRV" ] || miss="$miss 判定行臂数 $jNA ≠ 驱动 ARMS 实测 $NT_ARMS_DRV（坑 662）"
[ "$jNAF" = "$NFACE_DRV" ] || miss="$miss 判定行面臂数 $jNAF ≠ 驱动 face_arm 实测 $NFACE_DRV（尺=两处独立 grep）"
[ "$jNAS" = "$NSHAPE_DRV" ] || miss="$miss 判定行尺臂数 $jNAS ≠ 驱动 shape_arm 实测 $NSHAPE_DRV（同上）"
[ "$((jNAF + jNAS))" = "$jNA" ] || die "判定行自相矛盾：面臂 $jNAF ＋ 尺臂 $jNAS ≠ 臂数 $jNA（坑 648②）"
NPAIR=$(grep -cE '^[A-Za-z0-9_]+: (面臂|尺臂)合格 ' "$TL")
[ "$NPAIR" = "$NT_ARMS_DRV" ] || miss="$miss 日志合格行 $NPAIR ≠ 驱动臂数 $NT_ARMS_DRV（尺=grep -cE 行首锚 + 合格词）⇒ 有臂没走完（坑 536）"
[ "$jWANT" = "$WANT198" ] || miss="$miss 判定行恒等式基数 $jWANT ≠ 面文件实计 $WANT198（坑 648①）"
[ "$((jNU <= jTOT))" = 1 ] || miss="$miss 判定行自相矛盾：互异分子 $jNU > 分母 $jTOT（坑 648②）"
# 红串逐臂按**名**对撞盘上 .red（不按位置）：位置对齐会让"少一臂 + 名字漂移"互相遮掩（坑 638/662）
RDN=""; RBAD=""; FVALS=""; SVALS=""
for pair in $FSTR $SSTR; do
  nm=${pair%%=*}; c=${pair##*=}
  case "$pair" in [A-Za-z]*=[0-9]*) ;; *) RBAD="$RBAD [$pair]"; continue ;; esac
  rf=$O/teeth198a.$nm.red
  [ -e "$rf" ] || { miss="$miss 判定行点名 $nm 但盘上无 $rf（坑 536）⇒ 该臂红集合没落盘"; continue; }
  w=$(grep -c . "$rf")
  [ "$w" = "$c" ] || miss="$miss 判定行 $nm=$c ≠ 盘上同名 .red 实计 $w（尺=grep -c .）⇒ 判定行是假话（坑 662/668）"
  RDN="$RDN $nm"
done
[ -z "$RBAD" ] || die "判定行红串里有词元不合「name=数字」形：$RBAD（尺=case 形检）⇒ 串与尺脱钩，后续计数作废（坑 646）"
NPAIRN=$(printf '%s\n' $RDN | grep -c .)
[ "$NPAIRN" = "$jNA" ] || miss="$miss 判定行红串解析出 $NPAIRN 个臂名 ≠ 臂数 $jNA（尺=词元计数）⇒ 红串缺项或多项（坑 648②）"
# 名集合 + 名序都必须与驱动一致（序一致才允许把红串压成 / 分隔的判定行槽）
FNAMES_J=""; FNAMES_DRV=$(grep -oE '^face_arm [A-Za-z0-9_]+' "$GG/teeth198a.sh" | awk '{printf "%s ", $2}')
SNAMES_DRV=$(grep -oE '^shape_arm [A-Za-z0-9_]+' "$GG/teeth198a.sh" | awk '{printf "%s ", $2}')
SNAMES_J=""
for pair in $FSTR; do FNAMES_J="$FNAMES_J${pair%%=*} "; done
for pair in $SSTR; do SNAMES_J="$SNAMES_J${pair%%=*} "; done
[ "$FNAMES_J" = "$FNAMES_DRV" ] || miss="$miss 判定行面臂名序 [$FNAMES_J] ≠ 驱动 face_arm 名序 [$FNAMES_DRV]（尺=两处独立 grep）⇒ 压缩串会错位（坑 662）"
[ "$SNAMES_J" = "$SNAMES_DRV" ] || miss="$miss 判定行尺臂名序 [$SNAMES_J] ≠ 驱动 shape_arm 名序 [$SNAMES_DRV]（同上）"
DIFFN=$(comm -3 <(printf '%s\n' "${ARMS_DRV[@]}" | LC_ALL=C sort) <(printf '%s\n' $RDN | LC_ALL=C sort) | grep -c .)
[ "$DIFFN" = 0 ] || miss="$miss 判定行臂名集合 ≠ 驱动 ARMS 集合（对称差 $DIFFN 项，尺=comm -3 <(...) 现取，输入两侧各 $(printf '%s\n' "${ARMS_DRV[@]}" | grep -c .)/$NPAIRN 行）⇒ 有人改名或漏臂（坑 660/662）"
# 互异分子/分母：本腿独立重算（同名 .red 的 sha256-12 去重），空集也参与（诱饵臂的哈希本身就是一种）
RDH=""
for t in $RDN; do RDH="$RDH $(sha12_of "$O/teeth198a.$t.red")"; done
NU=$(printf '%s\n' $RDH | sort -u | grep -cE '^[0-9a-f]{12}$')
TOT=$(printf '%s\n' $RDH | grep -cE '^[0-9a-f]{12}$')
[ "$TOT" = "$NT_ARMS_DRV" ] || miss="$miss 互异分母现算 $TOT ≠ 臂数 $NT_ARMS_DRV（尺=同名 .red 的 sha256-12 枚数）⇒ 有臂没参与去重（坑 640）"
[ "$jTOT" = "$TOT" ] || miss="$miss 判定行互异分母 $jTOT ≠ 本腿现算 $TOT（尺=同名 .red 的 sha256-12 枚数）⇒ 分母写死（坑 668）"
[ "$NU" = "$jNU" ] || miss="$miss 本腿现算互异 $NU ≠ 判定行印的 $jNU（尺=同名 .red 去重）⇒ 两侧不同源即有一侧是写死（坑 668）"
[ "$NU" = "$TOT" ] || miss="$miss 十臂红集合只有 $NU 种（须 $TOT 种，尺=同名 .red 的 sha256-12 去重）⇒ 有两条臂由同一处判定供养（坑 640）"
# 诱饵臂必须**存在且零红**；其余每臂必须有牙（红 > 0），两者都读盘上不读日志文案
rfz=$O/teeth198a.$DECOY.red
[ -e "$rfz" ] || die "缺诱饵臂 $rfz（坑 536）⇒ 零红这条主张没有被测件"
NZ4=0; [ -s "$rfz" ] && NZ4=$(grep -c . "$rfz")
say "  诱饵臂 $DECOY 红条数现取 $NZ4（尺=同名 .red 的 grep -c .；空文件计 0）"
[ "$NZ4" = 0 ] || miss="$miss 注释诱饵臂 $DECOY 竟红 $NZ4 条 ⇒ 尺/面把无谓变动也放大成红（坑 489）"
NTEETH=0; NNOSEAM=""
for t in $RDN; do
  [ "$t" = "$DECOY" ] && continue
  f=$O/teeth198a.$t.red
  if [ "$(grep -c . "$f")" -gt 0 ]; then NTEETH=$((NTEETH + 1)); else NNOSEAM="$NNOSEAM $t"; fi
done
[ -z "$NNOSEAM" ] || miss="$miss 这些臂盘上零红 ⇒ 没牙：$NNOSEAM（尺=同名 .red 的 grep -c .，须 >0）（坑 489）"
[ "$((NTEETH + 1))" = "$NT_ARMS_DRV" ] || miss="$miss 臂账不自洽：有牙 $NTEETH ＋ 诱饵 1 ≠ 臂数 $NT_ARMS_DRV（尺=逐臂实测）（坑 648②）"
# 判定行里的两条红串自己得说得通：自称条数 == 词元数，且首臂（驱动第一臂＝诱饵）红数 == 盘上实计
FVARS=${FSTR#*=}; FSELF=$(sed -nE 's/^TEETH198A: OK 臂数 [0-9]+（面臂 ([0-9]+) 条红串.*/\1/p' "$TL" | tail -1)
chknum FSELF "$FSELF"
[ "$FSELF" = "$(printf '%s\n' $FSTR | grep -c .)" ] || miss="$miss 判定行面臂串自称 $FSELF 条而词元实计 $(printf '%s\n' $FSTR | grep -c .)（尺=两处独立取数）（坑 648①）"
SSELF=$(sed -nE 's/^TEETH198A: OK 臂数 [0-9]+（面臂 [0-9]+ 条红串[^/]+\/ 尺臂 ([0-9]+) 条红串.*/\1/p' "$TL" | tail -1)
chknum SSELF "$SSELF"
[ "$SSELF" = "$(printf '%s\n' $SSTR | grep -c .)" ] || miss="$miss 判定行尺臂串自称 $SSELF 条而词元实计 $(printf '%s\n' $SSTR | grep -c .)（同上）"
# 诱饵臂在压缩串里是第几臂，由**驱动 face_arm 名序**现取（不假设它在首位）；该位的红数必须撞盘上实计
DIDX=0; iD=0
for nm in $FNAMES_DRV; do iD=$((iD + 1)); [ "$nm" = "$DECOY" ] && DIDX=$iD; done
[ "$DIDX" -gt 0 ] || die "诱饵臂 $DECOY 不在 face_arm 调用序里（扫到 $iD 条仍没命中）⇒ 臂名与驱动脱钩，串位没落点（坑 638）"
read -r -a FVAL_ARR <<<"$(printf '%s\n' $FSTR | cut -d= -f2 | tr '\n' ' ')"
DFIRSTV=${FVAL_ARR[$((DIDX - 1))]:-NONE}
[ "${DFIRSTV:-NONE}" = "$NZ4" ] || miss="$miss 判定行第 $DIDX 臂（$DECOY）红 $DFIRSTV ≠ 盘上同名 .red 实计 $NZ4（尺=名序对齐后按下标取值）⇒ 串与盘不同源（坑 668）"
# 起点三条串（面基数 / 基线面 / 基线源形尺 / 盲区）与判定行各自对撞；两侧同刻不同行，不同源才算数
NWWANT=$(sed -nE 's/^面基数 WANT=([0-9]+)（.*/\1/p' "$TL" | tail -1)
NBAS=$(sed -nE 's/^基线面：pass=([0-9]+) fail=([0-9]+) OK$/\1 \2/p' "$TL" | tail -1)
NVB=$(sed -nE 's/^基线源形尺：([0-9]+) 条全绿（.*/\1/p' "$TL" | tail -1)
NHS=$(sed -nE 's/^面盲区自证：handshake 出现 ([0-9]+) 处 .*/\1/p' "$TL" | tail -1)
for v in NWWANT NVB NHS; do chknum "$v" "${!v:-NONE}"; done
[ -n "$NBAS" ] || die "抽不出基线面串（尺=sed 整行锚定）⇒ 起点没有全绿对照（坑 646）"
read -r nb_pass nb_fail <<<"$NBAS"
chknum nb_pass "$nb_pass"; chknum nb_fail "$nb_fail"
[ "$NWWANT" = "$WANT198" ] || miss="$miss teeth 面基数 $NWWANT ≠ 本腿 §1d 现取 $WANT198（尺=两处各自数 HkVec/前提/表自洽）⇒ 恒等式基数不同源（坑 700）"
{ [ "$nb_pass" = "$WANT198" ] && [ "$nb_fail" = 0 ]; } || miss="$miss 基线面复跑 [$NBAS] ≠ pass=$WANT198 fail=0（尺=日志基线行现取）⇒ 面在起点就不绿，反证腿没有对照侧（坑 561）"
[ "$NVB" = "$jNV" ] || miss="$miss 判定行尺条数 $jNV ≠ 基线源形尺行实测 $NVB（尺=两处独立 grep）⇒ 恒等式分母是写死的（坑 648①）"
[ "$NHS" = "$jHS" ] || miss="$miss 判定行盲区 handshake $jHS 处 ≠ 盲区自证行实测 $NHS（尺=两处独立 grep）（坑 668）"
[ "$jHS" = 0 ] || miss="$miss 面文件里 handshake 出现 $jHS 处 ≠ 0 ⇒「调用点层只能由源形尺钉」这条前提要重问（坑 638/653）"
nrr=$(grep -cE '^\[RESTORE\] 还原复跑 面 pass='"$WANT198"' fail=0 \/ 尺 '"$NVB"' 条全绿，三件 sha12 与起点逐字同值$' "$TL")
[ "$nrr" = 1 ] || miss="$miss teeth 还原复跑串命中 $nrr ≠ 1（尺=grep -cE 整行锚，须 pass=$WANT198 fail=0 \/ 尺 $NVB 条）⇒ 还原态不绿（坑 469）"
# B 闸：还原三枚必须撞**本腿现盘**，不是日志内部自比（坑 668）
NOW_KEY=$(sha12_of "$REPO/$SRC2")
NOW_TRA=$(sha12_of "$REPO/$SRC1")
NOW_FACE=$SHA198_GOT
[ "$jK" = "$NOW_KEY" ] || miss="$miss teeth 起点/还原的 key.cj sha $jK ≠ 本腿现盘 $NOW_KEY（尺=sha256-12 现算）⇒ 反证腿没还原净，§0 改动集读数被污染（坑 561/668）"
[ "$jTRA" = "$NOW_TRA" ] || miss="$miss teeth 起点/还原的 transport.cj sha $jTRA ≠ 现盘 $NOW_TRA（同上）"
[ "$jFACE" = "$SHA198_GOT" ] || miss="$miss teeth 起点/还原的 198A sha $jFACE ≠ 现盘 $SHA198_GOT（同上）"
# 注入痕独立复核：teeth 自己只 grep 它当时那份副本，本腿在**产品树**再扫一遍（不同件、不同刻）
RES1=$(grep -c 'TEETH198A' "$REPO/$SRC1" || true)
RES2=$(grep -c 'TEETH198A' "$REPO/$SRC2" || true)
{ [ "$RES1" = 0 ] && [ "$RES2" = 0 ]; } || miss="$miss 产品树仍留 TEETH198A 注入痕（transport=$RES1 行／key=$RES2 行，尺=grep -c 现扫）⇒ 反证腿没还原净（坑 536/619）"
[ "$TL" -nt "$GG/teeth198a.sh" ] || miss="$miss teeth198a.log 不比仓内 teeth198a.sh 新 ⇒ 臂表改过没重跑（坑 499）"
[ "$TL" -nt "$GG/vshape198.py" ] || miss="$miss teeth198a.log 不比仓内 vshape198.py 新 ⇒ 尺子改过没重跑（坑 499）"
# 判定行槽用的压缩红串：由本腿按驱动名序现拼（词元值取自与盘对撞过的那份串），不另数一遍
FVALS=$(printf '%s' "$FSTR" | tr ' ' '\n' | grep -E '=' | while read -r p; do printf '%s ' "${p##*=}"; done | sed 's/ $//; s/ /\//g')
SVALS=$(printf '%s' "$SSTR" | tr ' ' '\n' | grep -E '=' | while read -r p; do printf '%s ' "${p##*=}"; done | sed 's/ $//; s/ /\//g')
FSTRC="$jNAF条=$FVALS"
SSTRC="$jNAS条=$SVALS"
[ "$(printf '%s' "$FSTRC" | grep -cE '^[0-9]+条=[0-9]+(/[0-9]+)*$')" = 1 ] || die "面臂压缩串形不合：[$FSTRC]（尺=整行锚定正则）⇒ 判定行那一槽没出处（坑 646）"
[ "$(printf '%s' "$SSTRC" | grep -cE '^[0-9]+条=[0-9]+(/[0-9]+)*$')" = 1 ] || die "尺臂压缩串形不合：[$SSTRC]（同上）"
say "  teeth198a 现盘账（尺全现取）：臂 $jNA（面 $jNAF＋尺 $jNAS；驱动三处 $NT_ARMS_DRV/$((NFACE_DRV + NSHAPE_DRV))/$NPAIR）｜红串 面[$FSTRC] 尺[$SSTRC] 逐臂撞同名 .red 全等｜恒等式 面 $jWANT==$WANT198 尺 $jNV==$NVB｜盲区 handshake $jHS 处（$NHS）｜互异 $NU/$TOT（判定行 $jNU/$jTOT）｜诱饵 $DECOY 红 $NZ4、有牙臂 $NTEETH｜还原三枚 $jK/$jTRA/$jFACE == 现盘 $NOW_KEY/$NOW_TRA/$SHA198_GOT｜产品树注入痕 transport=$RES1 key=$RES2"

# ============================================================================
say "== 4b) 工件起点未换（本批动了 src ⇒ 重建在 art198；本腿只钉 art198 开工前的起点）=="
[ -d "$ARTDIR" ] || die "工件目录 $ARTDIR 不存在（坑 536）⇒ 起点锚没有被测对象"
AC=$(sha12_of "$ARTDIR/harbor-core-linux-x86_64"); AL=$(sha12_of "$ARTDIR/miaomeng-cli-linux-x86_64"); AW=$(sha12_of "$ARTDIR/miaomeng-cli")
for v in AC AL AW; do chkhex "$v" "${!v}"; done
[ "$AC" = "$ART_CORE" ] || miss="$miss 工件 harbor-core 现盘 $AC ≠ 批 194 收盘锚 $ART_CORE（尺=sha256-12）⇒ 本腿之前已有人重建过工件，起点账要重定"
[ "$AL" = "$ART_CLI" ] || miss="$miss 工件 cli 现盘 $AL ≠ 锚 $ART_CLI（同上）"
[ "$AW" = "$ART_WRAP" ] || miss="$miss 工件 wrapper 现盘 $AW ≠ 锚 $ART_WRAP（同上）"
say "  工件起点（尺=sha256sum 前 12 现算于 $ARTDIR）：core=$AC cli=$AL wrapper=$AW 三枚与批 194 收盘锚逐字同值"

# ============================================================================
if [ -n "$miss" ]; then
  say "STEP198 ABORT：前置未就绪 ⇒$miss"
  say "  未执行构建与全量套跑，不得记绿（坑 499/649）"
  exit 1
fi
say "  前置点名通过（改动集 $NCHG 件且 src 恰 $N_SRC 件｜交付件 $NDEL/$NDLV 齐｜三账 ${LOCK_GOT}/${TLOCK_GOT}/${LD_GOT} 零动｜tunnel.cj ${TLINES_GOT}行/$TSHA_GOT｜六面 sha 不换｜198A sha=$SHA198_GOT 分组 $GRP｜基线 50 键只漂 [$KEYDIF]（lines 净额 $NET、站点位移 $SHIFTN 条）｜面树双尺漂动 $NDRIFT 件全归因、指纹新增 $NN 改面 $NC 未登记 $NOFF（正证腿越界 $SNOFF）｜order191 锚 $ORDER_N＝驱动 $NDRV＝日志 $ON 臂自洽、两侧同字节｜teeth198a $jNA 臂（面 $jNAF＋尺 $jNAS）红集互异 $NU/$TOT、逐臂撞同名 .red、诱饵 $DECOY 零红且还原三枚撞现盘）｜工件起点三枚未换）"
run "test -w $O" || die "$O zen 侧不可写（坑 541）⇒ §6 套跑会 Permission denied"

# ============================================================================
say "== 5) 重建两工程（本批真改了 src，构建不过就没有下面的账）=="
for pair in "$REPO:main" "$VFACEROOT:verify"; do
  d=${pair%%:*}; nm=${pair##*:}
  [ -d "$d" ] || die "§5 的工程目录 [$d] 不存在（尺名=[ -d ]）⇒ 拆解又漂了（坑 646）"
  b=$(run "cd '$d' && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
  [ "$b" = 1 ] || miss="$miss $nm 工程重建 cjpm build success 行数 $b ≠ 1（尺=去色后 grep -c 字面串，坑 469）⇒ §6 用的是旧二进制"
  say "  [$nm] 重建 success 行数=$b（尺=grep -c 'cjpm build success'）"
done
[ -z "$miss" ] || { say "STEP198: NEEDS-LOOK rid=$RID 构建未过 ⇒$miss"; exit 1; }

say "== 5b) 单面冒烟三轮（VERIFY_ONLY=198A，恒等式 pass+fail==$WANT198）+ 197A 一轮旁证 =="
for r in 1 2 3; do
  out=$(run "cd $VFACEROOT && VERIFY_ONLY=198A timeout 300 ./target/release/bin/main 2>&1" | sed -e 's/\x1b\[[0-9;]*m//g')
  pl=$(grep -E '^pass=' <<<"$out" | tail -1); rs=$(grep -E '^RESULT' <<<"$out" | tail -1)
  p1=$(sed -nE 's/^pass=([0-9]+) fail=([0-9]+)$/\1/p' <<<"$pl"); f1=$(sed -nE 's/^pass=([0-9]+) fail=([0-9]+)$/\2/p' <<<"$pl")
  case "${p1:-x}${f1:-x}" in ''|*[!0-9]*) miss="$miss 198A 冒烟第 $r 轮 pass/fail 抽取失败（[$(clip "$pl" 80)]）⇒ 跑测输出形变了（坑 646）"; continue;; esac
  say "  smoke$r（尺=VERIFY_ONLY=198A 现跑实印）$pl $rs 恒等式 pass+fail=$((p1 + f1)) 判据数 $N_EXEC"
  { [ "$f1" = 0 ] && [ "$((p1 + f1))" = "$N_EXEC" ] && grep -q 'PASS' <<<"$rs"; } \
    || miss="$miss 198A 冒烟第 $r 轮不是 fail=0 且 pass+fail==$N_EXEC（实得 [$(clip "$pl" 60)] [$(clip "$rs" 40)]）"
done
out197=$(run "cd $VFACEROOT && VERIFY_ONLY=197A timeout 300 ./target/release/bin/main 2>&1" | sed -e 's/\x1b\[[0-9;]*m//g')
pl197=$(grep -E '^pass=' <<<"$out197" | tail -1)
p2=$(sed -nE 's/^pass=([0-9]+) fail=([0-9]+)$/\1/p' <<<"$pl197"); f2=$(sed -nE 's/^pass=([0-9]+) fail=([0-9]+)$/\2/p' <<<"$pl197")
case "${p2:-x}${f2:-x}" in ''|*[!0-9]*) miss="$miss 197A 旁证抽取失败（[$(clip "$pl197" 80)]）（坑 646）";; *)
  [ "$f2" = 0 ] || miss="$miss 197A 旁证 fail=$f2 ≠ 0 ⇒ 本批 seam 改动伤到旧面（红线：保留既有测试）";; esac
say "  197A 旁证一轮（尺=VERIFY_ONLY=197A 现跑）：$pl197（旧面未受动，只证现树跑测仍绿）"

# ============================================================================
say "== 6) 全量三轮（基数现取自批 194 收盘痕 + 净增由面文件实计）=="
G0P=$O/g0.log.pre198
if [ ! -s "$G0P" ]; then
  [ -s "$O/g0.log" ] || die "既无 $G0P 又无 $O/g0.log ⇒ 基数对照断了（坑 536），不许凭空记基数"
  FR0=$(grep -cE '^round[0-9]+ rc=0 exc=0 pass=[0-9]+ fail=0 [0-9]{2}:[0-9]{2}:[0-9]{2}$' "$O/g0.log")
  [ "$FR0" = 3 ] || die "现盘 g0.log 合格实印行 $FR0 ≠ 3（整行锚定）⇒ 对照侧不是三轮全绿，本腿拒绝采信"
  [ "$O/g0.log" -nt "$O/g0.log.pre197" ] || die "现盘 g0.log 不比批 194 的起点锚 g0.log.pre197（=批 193 读数）新 ⇒ 它是旧批读数，不能当批 194 收盘痕固化成批 195 起点（坑 652）"
  cp -p "$O/g0.log" "$G0P"; say "  固化起点 $O/g0.log -> $G0P（坑 528 只建不改）"
fi
FR=$(grep -cE '^round[0-9]+ rc=0 exc=0 pass=[0-9]+ fail=0 [0-9]{2}:[0-9]{2}:[0-9]{2}$' "$G0P")
[ "$FR" = 3 ] || die "$(basename "$G0P") 合格实印行 $FR ≠ 3（整行锚定）⇒ 对照侧本身不是三轮全绿"
FULL_BASE=$(sed -nE 's/^round1 rc=0 exc=0 pass=([0-9]+) fail=0 .*$/\1/p' "$G0P" | head -1)
case "${FULL_BASE:-x}" in ''|*[!0-9]*) die "抽不出 round1 pass 数（抽取式与实印不同源，坑 646）";; esac
[ "$(sed -nE 's/^round[0-9]+ rc=0 exc=0 pass=([0-9]+) fail=0 .*$/\1/p' "$G0P" | sort -u | wc -l)" = 1 ] \
  || die "$(basename "$G0P") 三轮 pass 数不唯一 ⇒ 对照侧不自洽（坑 648②）"
PLUS=$N_EXEC
WANT_FULL=$((FULL_BASE + PLUS))
[ "$WANT_FULL" = "$EXPECT_FULL" ] || say "  WARN 基数 $FULL_BASE + 净增 $PLUS = $WANT_FULL ≠ 期望常量 $EXPECT_FULL（AGENTS 基线）⇒ 判定用现取值，先核对照件"
if [ -f "$O/g0.log" ] && ! cmp -s "$O/g0.log" "$G0P"; then
  tgt="$O/g0.log.198pre"; [ -e "$tgt" ] && tgt="$O/g0.log.198pre.$(date +%H%M%S)"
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
KEYCSV=${KEYDIF// /,}
chown zen:zen "$O/step198"*.log "$O/step198"*.err "$O/step198.rid" "$O/step198.facts.out" "$O/g0.log" "$O/g0_r"*.log \
  "$O/g0.log.pre198" "$O/g0.log.198pre"* "$O/faces.pre198.txt" "$O/faces.step198.now" 2>/dev/null
[ -z "$miss" ] || { say "STEP198: NEEDS-LOOK rid=$RID 后置未闭合 ⇒$miss"; exit 1; }

# ---- 判定行：模板一处生成（坑 672），现值表与槽位表同源，打印前逐位对齐 + 逐槽验形（坑 662/668/692）----
# 旧形是「jbuild 手抄 61 个实参 + read 58 个名字 + 另一串名字喂 chknum」三张平行表，
# 任一处漏项就串位（批 194 首跑：键名 CSV 落进数字槽 S2A，chknum 当场 FATAL）。
# 新形只有一张 SPECS 表（名:类型），实参走数组按序追加，槽数由尺子互撞，不再靠手数。
NOWL=()
ap(){ NOWL+=("$1"); }
ap "$NCHG"; ap "$N_SRC"; ap "$HEAD7"
# 属主闸两槽（挂账 #211 第一半）：批 194 的教训是这把尺只在 §0 die 一次，判定行里没有痕 ⇒
#   下一批抄链件时把 die 删了也不会红（坑 662 的"判定行是假话"另一形：判定行根本没提它）。
ap "$NOWN"; ap "$NOWNBAD"
ap "$SRC1"; ap "$A1"; ap "$D1"; ap "$SRC2"; ap "$A2"; ap "$D2"; ap "$NET"; ap "$LINES_BASE"; ap "$LINES_NEW"
KEYCNT=$(printf '%s\n' "$KEYCSV" | tr ',' '\n' | grep -c .)
ap "$KEYCNT"; ap "$KEYCSV"; ap "$SHIFTN"; ap "$SHFNETP"; ap "$WANT_SITE_N"; ap "$IMP_TOT"; ap "$EPAIRS"
ap "$LOCK_GOT"; ap "$TLOCK_GOT"; ap "$LD_GOT"
[ "${#FACE_GOT[@]}" = 6 ] || die "FACE_GOT 实测 ${#FACE_GOT[@]} 枚 ≠ 六面账 6 枚（尺=数组长度）⇒ 面表加了而判定行没跟上（坑 648①）"
for _f in "${FACE_GOT[@]}"; do ap "$_f"; done
ap "$SHA198_GOT"; ap "$N_EXEC"; ap "$GRP"; ap "$F198_LINES"
ap "$N_SMOKE"; ap "$N_CALL"; ap "$MAIN_PRE_LOG"; ap "$MAIN_NOW"
ap "$VFILES"; ap "$NDRIFT"; ap "$NN"; ap "$NC"; ap "$VST"
ap "$ORDER_N"; ap "$ON"; ap "$OP"; ap "$OF"; ap "$TEN"; ap "$TE_SHA"
ap "$jNA"; ap "$FSTRC"; ap "$SSTRC"; ap "$jWANT"; ap "$NVB"; ap "$jHS"; ap "$NU"; ap "$TOT"; ap "$NOW_KEY"; ap "$NOW_TRA"; ap "$NOW_FACE"
ap "$AC"; ap "$AL"; ap "$AW"
ap "$PASSGOT"; ap "$FULL_BASE"; ap "$PLUS"
NNOW=${#NOWL[@]}
[ "$NNOW" = "$NDJ" ] || die "现值表实测 $NNOW 项 ≠ 模板 $NDJ 槽（尺=数组长度）⇒ 判定行会漏位/串位（坑 692）"
if printf '%s\n' "${NOWL[@]}" | grep -qE '[[:space:]]'; then
  die "现值表里有项含空白 ⇒ 反抽按空格分词必然串位，槽位与数值会假性对齐（坑 648②）：[$(printf '%s\n' "${NOWL[@]}" | grep -nE '[[:space:]]' | tr '\n' ' ' | cut -c1-160)]"
fi
JLINE=$(jbuild "${NOWL[@]}")
NSEG=$(awk -F'｜' '{print NF}' <<<"$JLINE")
[ "$NSEG" = "$NSEGD" ] || die "判定行段数实测 $NSEG ≠ 样板 $NSEGD ⇒ 有段在本腿中途被改形（坑 648②）"
EXLINE=$(jextract "$JLINE")
NEXL=$(printf '%s\n' "$EXLINE" | grep -c .)
[ "$NEXL" = 1 ] || die "反抽结果 $NEXL 行 ≠ 1 ⇒ 判定行没落在单行上，下游整行锚定会读到半截（坑 648②）"
read -r -a EX <<<"$EXLINE"
[ "${#EX[@]}" = "$NDJ" ] || die "反抽词元实测 ${#EX[@]} ≠ $NDJ ⇒ 抽取尺少捕/多捕（坑 646）"
tcheck EX "判定行反抽" || die "判定行反抽值逐槽验形不过 ⇒ 槽位与数值对不上，拒绝记绿（坑 646/692）"
# 槽位表→真名的绑定环：坑 692 的**第二形**是三表合一后把这一环漏了（批 194 二轮实测
#   `step198.sh:754: XA1: unbound variable` ⇒ 独立主张闸整段没跑，trap 兜底成 NEEDS-LOOK）。
# 名字只有一个出处（SPECS 首列），赋值也只有一个循环；漏名会在下面的"名数==槽数"尺上直接红。
for _i in "${!VNAMES[@]}"; do printf -v "${VNAMES[$_i]}" '%s' "${EX[$_i]}"; done
[ "${#VNAMES[@]}" = "$NDJ" ] || die "名字表实测 ${#VNAMES[@]} 项 ≠ 模板 $NDJ 槽 ⇒ 绑定环会漏名（坑 692）"
for _v in "${VNAMES[@]}"; do
  [ -n "${!_v:-}" ] || die "槽位名 [$_v] 绑定后仍为空 ⇒ 该槽的反抽或赋值断了（坑 692）"
done
# 反抽==现值：两侧同源，单看是恒真（坑 668），它真正钉的是「JTMPL/jextract 在开局自校之后又被改形」——
# 样板用假值、这里用真值，模板中途被改则两侧同时移位而类型表仍可能过；留着这条是因为它抓的是改形不是错位。
[ "${EX[*]}" = "${NOWL[*]}" ] || die "判定行反抽值与现取值不等：抽[$(clip "${EX[*]}" 400)] / 现[$(clip "${NOWL[*]}" 400)]（坑 662）"
# ---- 判定行自己的话有没有说反（每条都是独立主张，不是恒真不变量）----
# 属主闸（#211）：在盘数必须落在 [src 件数, 改动集件数] 区间内——下界钉"两件 src 都被量过"，
#   上界钉"没有把改动集之外的件混进分母"；单看 XOWNBAD=0 是恒真（§0 已 die），留着它只为抓槽位错位。
[ "$XOWN" -ge "$XNSRC" ] || die "判定行属主闸自相矛盾：在盘 $XOWN 件 < src 恰 $XNSRC 件 ⇒ 两件 src 没都被 stat 到，闸空转（尺=判定行反抽两槽）（坑 646/662）"
[ "$XOWN" -le "$XNCHG" ] || die "判定行属主闸自相矛盾：在盘 $XOWN 件 > 改动集 $XNCHG 件 ⇒ 分母混入了改动集之外的件（尺=判定行反抽两槽）（坑 662）"
[ "$XOWNBAD" = 0 ] || die "判定行印的非 zen:zen 实测 $XOWNBAD 件 ≠ 0，而 §0 的 die 本应先炸 ⇒ 该槽错位或闸被绕过（坑 541/662）"
# 边账那一格的两句主张必须互相咬合：新 import 行数 ↔ 涨包对数 ↔ 漂键集合里的两条边键。
#   三条都从**判定行反抽**（不是回读 $IMP_TOT/$EPAIRS），否则打印后的插值错了也照样绿（坑 662）。
[ "$XIMP" = "$XEPAIRS" ] || die "判定行自相矛盾：新 import $XIMP 行 ≠ 涨包对 $XEPAIRS 对（尺=判定行反抽两槽）⇒ 边账那一格是抄的不是量的（坑 662/668）"
HAS_EDGE=0; case ",$XKCSV," in *,pkg_edge_list,*) HAS_EDGE=1 ;; esac
[ "$XIMP" != 0 ] || [ "$HAS_EDGE" = 0 ] || die "判定行自相矛盾：新 import 实测 0 行却把 pkg_edge_list 列进漂键集合 $XKCSV（尺=判定行反抽两槽）⇒ 白名单写宽了（坑 661）"
[ "$XIMP" = 0 ] || [ "$HAS_EDGE" = 1 ] || die "判定行自相矛盾：新 import 实测 $XIMP 行而漂键集合 $XKCSV 里没有 pkg_edge_list（尺=判定行反抽两槽）⇒ 边漂没进账，判定行漏了一格（坑 662）"
[ "$((XA1 - XD1 + XA2 - XD2))" = "$XNET" ] || die "判定行 src 段自相矛盾：($XA1-$XD1)+($XA2-$XD2) ≠ 净额 $XNET（坑 662）"
[ "$((XLB + XNET))" = "$XLN" ] || die "判定行 lines 归因自相矛盾：$XLB + $XNET ≠ $XLN ⇒ numstat 与图账不一致（坑 637/662）"
[ "$XKNT" = "$(printf '%s\n' "$XKCSV" | tr ',' '\n' | grep -c .)" ] || die "判定行漂键条数 $XKNT ≠ 键名串实计（[$XKCSV]）⇒ 计数与集合不同源（坑 648①）"
[ "$XKCSV" = "${WANT_KEYS// /,}" ] || die "判定行反抽出的漂键集合 [$XKCSV] ≠ 声明 [${WANT_KEYS// /,}] ⇒ 白名单被悄悄放宽（坑 661/668）"
[ "$XSHFP" = "$NET1/$NET2" ] || die "判定行位移净额对 [$XSHFP] ≠ 现算 [$NET1/$NET2] ⇒ 段 3 那一槽错位（尺=反抽值撞 bash 侧 numstat 现算）"
# 位移条数与净额对**不是等式**（位移分布在两件上，各自的窗取值也不同），所以这里只钉形状与出处，不钉相等；
#   真断言在 §1c 的 python 里＝"逐条位移落在 git diff 的 @@ 阶梯窗内"（坑 683/702）。旧文案"位移 N 条恒 +M"
#   与旧断言"位移==该件净增"是同一处病：后者根本不是不变量，本批正腿实测把它拒了（坑 702 有实录）。
[ "$((XOP + XOF))" = "$XON" ] || die "判定行 order191 段自相矛盾：通过 $XOP + 失败 $XOF ≠ 实测臂数 $XON（坑 662）"
[ "$XORDN" = "$ORDER_N" ] || die "判定行 order191 锚槽 $XORDN ≠ 声明锚 $ORDER_N ⇒ 反抽错位（坑 690）"
[ "$XORDN" = "$XON" ] || die "判定行 order191 锚 $XORDN 臂 ≠ 日志实测 $XON 臂 ⇒ 臂账换了而锚没跟着改（坑 690）"
[ "${XGRP%%/*}" = 3 ] || die "判定行分组尺首组实测 ${XGRP%%/*} ≠ 3（前提组条数是面 header 写死的口径，漂了说明面被改，坑 631）"
[ "$XNST" = "$WANT198" ] || die "判定行 198A 执行态 $XNST ≠ 面文件实计 $WANT198（尺=§1d 现算）⇒ 印的判据数不是数出来的（坑 648①）"
# teeth 段的独立主张（判定行自己有没有说反，坑 662）：两条红串自称的条数 == 串内词元实计、
#   两条串词元之和 == 臂数、除诱饵位外每臂必须有牙、互异分子==分母==臂数、恒等式两侧撞面/尺实计
XFA_N=${XTFACE%%条=*}; XFA_V=${XTFACE#*条=}
XSH_N=${XTSHAPE%%条=*}; XSH_V=${XTSHAPE#*条=}
[ "$XFA_N" = "$(printf '%s' "$XFA_V" | tr '/' '\n' | grep -c .)" ] || die "判定行面臂串自称 $XFA_N 条而词元实计 $(printf '%s' "$XFA_V" | tr '/' '\n' | grep -c .)（[$XTFACE]，尺=串内切分）⇒ 计数与集合不同源（坑 648①）"
[ "$XSH_N" = "$(printf '%s' "$XSH_V" | tr '/' '\n' | grep -c .)" ] || die "判定行尺臂串自称 $XSH_N 条而词元实计 $(printf '%s' "$XSH_V" | tr '/' '\n' | grep -c .)（[$XTSHAPE]，同上）"
[ "$((XFA_N + XSH_N))" = "$XTNA" ] || die "判定行臂账不自洽：面臂 $XFA_N ＋ 尺臂 $XSH_N ≠ 臂数 $XTNA（尺=两条串词元现计）（坑 648②）"
NIDXJ=0; NPOSJ=0
for v in $(printf '%s' "$XFA_V" | tr '/' ' ') $(printf '%s' "$XSH_V" | tr '/' ' '); do
  NIDXJ=$((NIDXJ + 1)); [ "$v" -gt 0 ] && NPOSJ=$((NPOSJ + 1))
done
[ "$NIDXJ" = "$XTNA" ] || die "两条红串词元合计 $NIDXJ ≠ 臂数 $XTNA（尺=逐词元计数）⇒ 串遮了一臂（坑 648②）"
[ "$((NIDXJ - NPOSJ))" = 1 ] || die "两条红串里零红臂数 $((NIDXJ - NPOSJ)) ≠ 1 ⇒ 要么有臂没牙、要么注释诱饵也红了（尺=串内逐词元判正）（坑 489）"
[ "$(printf '%s' "$XFA_V" | cut -d/ -f"$DIDX")" = 0 ] || die "判定行诱饵位（驱动 face 名序第 $DIDX 臂 $DECOY）红 $(printf '%s' "$XFA_V" | cut -d/ -f"$DIDX") ≠ 0（尺=名序下标现取）（坑 489）"
[ "$XTNU" = "$XTRD" ] || die "判定行红集互异 $XTNU/$XTRD 不等 ⇒ 有两条臂由同一处判定供养（坑 640）"
[ "$XTRD" = "$XTNA" ] || die "判定行互异分母 $XTRD ≠ 臂数 $XTNA ⇒ 有臂没参与去重，互异这条主张没覆盖全表（坑 640/648②）"
[ "$XTWANT" = "$WANT198" ] || die "判定行恒等式面基数 $XTWANT ≠ §1d 面文件实计 $WANT198（尺=两处独立取数）（坑 700）"
[ "$XTVSHA" = "$NVB" ] || die "判定行恒等式尺条数 $XTVSHA ≠ 基线源形尺行实测 $NVB（同上）（坑 648①）"
[ "$XTHS" = 0 ] || die "判定行盲区 handshake $XTHS 处 ≠ 0 ⇒「调用点层只能由源形尺钉」的前提在判定行里自己塌了（坑 638）"
[ "$((XPASS == XFBASE + XPLUS))" ] || die "判定行全量恒等式断：基数 $XFBASE + 净增 $XPLUS ≠ pass $XPASS（坑 662）"
[ "$XPLUS" = "$XNST" ] || die "判定行净增 $XPLUS ≠ 198A 执行态判据 $XNST ⇒ 全量涨了但不是这张面涨的（坑 648①）"
[ "$XSHA" = "$SHA198_GOT" ] || die "判定行 198A sha $XSHA ≠ 现盘 $SHA198_GOT ⇒ 反抽与现取不同刻（坑 668）"
if [ "$XDRIFT" != "$((XNEW + XCHG))" ]; then
  say "  注：面树时间尺漂动 $XDRIFT 件 ≠ 指纹尺新增 $XNEW + 改面 $XCHG（尺=两把独立尺现取）⇒ 有件 mtime 跟上而内容没动，逐条看归因，不作为红因（坑 668）"
fi
[ "$XPASS" = "$EXPECT_FULL" ] || say "  注：判定行 pass=$XPASS ≠ 期望常量 $EXPECT_FULL ⇒ 采信反抽值，先核对照件（坑 651）"
# 日志合法性自证（闸 B 的后半：真出现非法 UTF-8 要当场红，而不是留给下游静默失配）
if iconv -f UTF-8 -t UTF-8 < "$LOG" >/dev/null 2>&1; then UL=OK; else UL=BAD; fi
[ "$UL" = OK ] || die "step198.log 出现非法 UTF-8（尺=iconv 往返）⇒ 有处仍在按字节截断，下游整行锚定 grep 会假绿（坑 677h／尾项 #202）"
say "$JLINE"
grep -q '^STEP198: OK ' "$LOG" || { echo "FATAL 判定行没落盘（坑 179③：逐行 tee 后仍要现盘复核）LOG=$LOG"; exit 1; }
DONE=1
echo done
