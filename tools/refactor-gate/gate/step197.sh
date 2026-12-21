#!/bin/bash
# 批 194 入树链（脚本号 = 批号 + 3 ⇒ 197）：**重链**（src 改 2 件 + verify 新面 1 张 + 台架链件若干）。
#
# ── 分型理由 ──
# 本批动 src/adapter/outbound/ssh.cj（会话槽换引用基类 + 工厂位）与 src/transport/ssh/transport.cj
# （SshSession 抽象类 + OpenDirectTcpip 返回类型放宽到 Option<net.Conn>），并在面树**新增** 197A（20 条）
# ⇒ 三条账同时变了（与批 193 的轻链方向相反，形状与批 192 同族但 src 是两件）：
#   ① lines 必漂 ⇒ 用带 numstat 出处的**归因放行**，且净额由**两件各自**的 +adds/-dels 求和（不是只数一件）；
#   ② 基线漂键白名单从三条扩到**四条**：本批第一次出现 array_index_writes_sites 漂（transport.cj 前部
#      +13 行把 12 个站点的行号整体下推）。"允许漂"本身不是闸，故这条键自带三把独立尺
#      （条数不变／去行号后的符号集合不变／位移恒等于该件净增且只落在本批改动件上）——新认坑 683；
#   ③ 工件必须重建（本腿只钉"起点工件未换"，重建在 art197 腿；坑 649 的顺序耦合）。
#
# ── 保留的纪律闸 ──
#   root 守卫先于一切副作用（坑 179③/529）、落点自证（坑 656）、flock + busy 互斥（坑 435/454/563）、
#   [SELFTEST] 行首锚拒采信（坑 489/659）、判定行逐行 tee + 落盘验（坑 561/580）、
#   三账/五面/面树双尺、order191 九臂现盘自洽 + 牙串、全量三轮基数现取、单面冒烟恒等式、
#   归档不覆盖（坑 528）、判定行「先冻结再逐段反抽」（坑 662/669）。
#
# ── 本批新立的三条闸（写它的理由）──
#   A. §1c 第四条漂键的三把独立尺（见上②）。
#   B. 判定行/日志里**一律不做字节截断**（坑 680 尾项 #202 / 批 193 坑 677h）：C locale 下 ${v:0:N} 与
#      cut -c1-N 按字节切，会把全角分隔符劈成非法 UTF-8 ⇒ 下游整行锚定 grep 静默失配＝假绿。
#      本件改用 clip()：先探测 C.UTF-8 是否可用，可用则按字符截，不可用则**整串输出**（宁可长，不可劈）。
#   C. §1d 的分组尺由**判据名前缀实测**，且六组合计必须等于执行态判据数（恒等式而不是"看着对"）。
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
LOG=$O/step197.log
EXPECT=${STEP197_EXPECT:-/home/zen/cjtmp}
case "$O" in
  "$EXPECT"/*) : ;;
  *) echo "FATAL 落点越界（坑 656）O=$O 不在前缀 $EXPECT 内；沙箱跑请同行前缀赋值 G=… 或 STEP197_EXPECT=…"; exit 1 ;;
esac
# ---- 守卫③：并发互斥（flock + busy 双闸，坑 435）----
exec 9>/tmp/step197.lock
flock -n 9 || { echo "FATAL 已有另一条 step197 持锁 ⇒ 坑 435 不许并发"; exit 1; }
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
echo "$RID" > "$O/step197.rid"
DONE=0
trap 'rc=$?; [ "$DONE" = 1 ] || echo "STEP197: NEEDS-LOOK rid=$RID (异常退出 rc=$rc @$(date +%T)，判定行由 trap 兜底，坑 561/580)"' EXIT

REPO=${REPO:-/home/zen/MiaoMeng/miaomeng}
GG=$REPO/tools/refactor-gate/gate
REC=$REPO/tools/refactor-gate/records
GST=$REPO/tools/refactor-gate/stage
VFACEROOT=${VFACEROOT:-/home/zen/MiaoMeng/verify}
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

# ---- 期望锚（出处逐条注明；判定行只插值实测值，坑 648①）----
BASE=${STEP197_BASE:-19b4e6b}              # 批 193 收盘提交② = 本批改动起点（AGENTS 批 193 收盘锚）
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
SHA196=${SHA196:-5f0768c231d8}              # 旧面 196A（批 193 起未漂）⇒ 本批起列入五面账
SRC1=src/adapter/outbound/ssh.cj            # 本批 src 改动件①（会话槽 + 工厂位）
SRC2=src/transport/ssh/transport.cj         # 本批 src 改动件②（SshSession 抽象类 + 返回类型放宽）
WANT_SSH_SHA=${WANT_SSH_SHA:-dcd49fda299e}   # ssh.cj 本批终点形（teeth197a 的还原锚）
WANT_SSH_LINES=${WANT_SSH_LINES:-250}
WANT_TRA_SHA=${WANT_TRA_SHA:-20277c90e98b}   # transport.cj 本批终点形
WANT_TRA_LINES=${WANT_TRA_LINES:-900}
FACE197=$VFACEROOT/src/t_sshsess197.cj       # 新面（本批唯一新面件）
MAIN197=$VFACEROOT/src/main.cj               # 注册位
SHA197_WANT=${SHA197_WANT:-d637fd3fa2b2}     # 197A sha256-12（本批现取；改面必换）
WANT197=${WANT197:-20}                       # 197A 执行态判据数（§1d 与面文件实计撞一次）
WANT_GROUPS=${WANT_GROUPS:-3/4/3/4/3/3}      # 分组尺：premise 3／ctrl+ok 4／rebuild 3／conc 4／order 3／close 3
FACE197_LINES=${FACE197_LINES:-506}
MAIN_PRE=${MAIN_PRE:-1246}                    # main.cj 注册前 = 批 193 收盘形（AGENTS 批 193 锚）
MAIN_POST=${MAIN_POST:-1261}                  # main.cj 注册后（§1d 现取撞一次）
WANT_COVVEC=${WANT_COVVEC:-netip.Addr}        # 本批唯一允许漂移的 FQN 覆盖向量（§1c 现算复算）
WANT_COVD=${WANT_COVD:-1}                     # 该向量允许的文件数漂量 == 本批新增面件数
WANT_KEYS=${WANT_KEYS:-"array_index_writes_sites fqn_vector_verify_coverage head lines"}   # 四条（批 193 是两条）
WANT_SITE_N=${WANT_SITE_N:-1897}              # array_index_writes_sites 条数锚（§1c 现取互撞）
ORDER_N=${ORDER_N:-9}                         # order191 臂数（§3 与驱动实测交叉）
TE_N=${TE_N:-8}                               # 牙串条数（冻结 5 + 追加 3）
TE_SHA_WANT=${TE_SHA_WANT:-c180609b2f4e}
EXPECT_FULL=${EXPECT_FULL:-15711}             # 15691（批 193 实测）+ 20；只做交叉，判定用现取
ART_CORE=${ART_CORE:-e1b6d1592344}            # 批 193 收盘工件锚（本腿只钉"起点未换"，重建在 art197）
ART_CLI=${ART_CLI:-2467ce90adaf}
ART_WRAP=${ART_WRAP:-329280dcb2f1}
ARTDIR=${ARTDIR:-/home/zen/MiaoMeng/artifacts/beta1}
SELF=${STEP197_SELFTEST:-0}
case "$SELF" in 0|1) : ;; *) die "STEP197_SELFTEST=[$SELF] 只许 0/1（设 1 跳互斥等待并给日志打 [SELFTEST] 标，坑 489）" ;; esac
[ -n "$CSAFE" ] || say "注：本机 locale -a 里没有 C.UTF-8 ⇒ clip() 退化成整串输出（宁长不劈，闸 B）"

# ---- 判定行模板与抽取尺：单一出处 + 开局自校（坑 672/662）------------------
# 反抽尺写坏的方向是「恒红」，而本腿的重活排在后面（重建 + 全量三轮），坏到最后 30 分钟才炸。
# 判定行由 $JTMPL 一处 printf 生成，抽取式 P0..P10 一处定义，开局就用同一组占位值跑往返自校。
JTMPL='STEP197: OK 改动集现取 %s 件（src 恰 %s 件，提交界 %s／未提交在算）｜src 归因 %s +%s/-%s 与 %s +%s/-%s 净额 %s 且 lines %s->%s｜基线漂键实测 %s 条（%s）各自带归因（站点位移 %s 条逐件恒 +%s、条数 %s 不变）｜三账 %s/%s/%s 零动｜五面 sha 不换 %s/%s/%s/%s/%s｜新面 197A %s 执行态 %s 条 分组 %s 行数 %s｜注册 冒烟 %s 调用点 %s main %s->%s 行｜面树 %s 件时间尺漂动 %s 件全归因、指纹新增 %s 改面 %s、起点盘 %s｜order191 锚 %s 臂 实测 %s/%s/%s 两侧同字节 牙串 %s 条 %s｜teeth197a %s 臂 红条数 %s/%s/%s/%s/%s 诱饵臂红条 %s 互异 %s/%s 还原 ssh=%s transport=%s 撞现盘｜工件起点未换 %s/%s/%s｜全量三轮 pass=%s/轮 fail=0（基数 %s+净增 %s）'
jbuild(){ printf "$JTMPL" "$@"; }
P0='s/^STEP197: OK 改动集现取 ([0-9]+) 件（src 恰 ([0-9]+) 件，提交界 ([0-9a-f]{7})／未提交在算）｜src 归因 .*/\1 \2 \3/p'
P1='s/^.*｜src 归因 ([A-Za-z0-9_./-]+) \+([0-9]+)\/-([0-9]+) 与 ([A-Za-z0-9_./-]+) \+([0-9]+)\/-([0-9]+) 净额 ([0-9]+) 且 lines ([0-9]+)->([0-9]+)｜.*/\1 \2 \3 \4 \5 \6 \7 \8 \9/p'
P1B='s/^.*｜基线漂键实测 ([0-9]+) 条（([A-Za-z0-9_,]+)）各自带归因（站点位移 ([0-9]+) 条逐件恒 \+([0-9]+\/[0-9]+)、条数 ([0-9]+) 不变）｜三账 .*/\1 \2 \3 \4 \5/p'
P2='s/^.*｜三账 ([0-9]+)\/([0-9]+)\/([0-9A-Za-z]+) 零动｜.*/\1 \2 \3/p'
P3='s/^.*｜五面 sha 不换 ([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})｜.*/\1 \2 \3 \4 \5/p'
P4='s/^.*｜新面 197A ([0-9a-f]{12}) 执行态 ([0-9]+) 条 分组 ([0-9]+\/[0-9]+\/[0-9]+\/[0-9]+\/[0-9]+\/[0-9]+) 行数 ([0-9]+)｜.*/\1 \2 \3 \4/p'
P5='s/^.*｜注册 冒烟 ([0-9]+) 调用点 ([0-9]+) main ([0-9]+)->([0-9]+) 行｜.*/\1 \2 \3 \4/p'
P6='s/^.*｜面树 ([0-9]+) 件时间尺漂动 ([0-9]+) 件全归因、指纹新增 ([0-9]+) 改面 ([0-9]+)、起点盘 (SAME|新建固化)｜.*/\1 \2 \3 \4 \5/p'
P7='s/^.*｜order191 锚 ([0-9]+) 臂 实测 ([0-9]+)\/([0-9]+)\/([0-9]+) 两侧同字节 牙串 ([0-9]+) 条 ([0-9a-f]{12})｜.*/\1 \2 \3 \4 \5 \6/p'
# P8 拆两把尺：sed 的替换段只认 \1..\9，第 10/11 组会被静默当成字面量（坑 669，批 194 自校实测卡在第 53 槽）。
P8='s/^.*｜teeth197a ([0-9]+) 臂 红条数 ([0-9]+)\/([0-9]+)\/([0-9]+)\/([0-9]+)\/([0-9]+) 诱饵臂红条 ([0-9]+) 互异 ([0-9]+)\/([0-9]+) 还原 ssh=[0-9a-f]{12} transport=[0-9a-f]{12} 撞现盘｜.*/\1 \2 \3 \4 \5 \6 \7 \8 \9/p'
P8B='s/^.*｜teeth197a [0-9]+ 臂 红条数 [0-9]+\/[0-9]+\/[0-9]+\/[0-9]+\/[0-9]+ 诱饵臂红条 [0-9]+ 互异 [0-9]+\/[0-9]+ 还原 ssh=([0-9a-f]{12}) transport=([0-9a-f]{12}) 撞现盘｜.*/\1 \2/p'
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
  XNCHG:d XNSRC:d XHEAD:c
  XSRC1:p XA1:d XD1:d XSRC2:p XA2:d XD2:d XNET:d XLB:d XLN:d
  XKNT:d XKCSV:k XSHIFT:d XSHFP:g XSITEN:d
  XLOCK:d XTLOCK:d XLD:d
  XF1:h XF2:h XF3:h XF4:h XF5:h
  XSHA:h XNST:d XGRP:g XFL:d
  XSMOKE:d XCALL:d XMPRE:d XMNOW:d
  XVFILES:d XDRIFT:d XNEW:d XCHG:d XVST:s
  XORDN:d XON:d XOP:d XOF:d XTEN:d XTESHA:h
  XTNA:d XTT1:d XTT2:d XTT3:d XTT5:d XTT6:d XTZ4:d XTNU:d XTRD:d XP197:h XPTRA:h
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
# 样板入参：61 个无空格、无百分号的词元（有 % 会撞 printf 的格式位；段数 12，槽数=各段之和）
DJ=(21 2 19b4e6b src/adapter/outbound/ssh.cj 16 10 src/transport/ssh/transport.cj 18 5 19 128090 128109 \
    4 array_index_writes_sites,fqn_vector_verify_coverage,head,lines 12 6/13 1897 \
    730 25 0 aff532c3dbb6 59634405ec69 756aa1daa8a8 63851cb005cf 5f0768c231d8 \
    d637fd3fa2b2 20 3/4/3/4/3/3 506 1 2 1246 1261 \
    137 2 1 1 SAME 7 9 8 1 8 c180609b2f4e \
    6 9 8 7 5 4 1 3 5 dcd49fda299e 20277c90e98b e1b6d1592344 2467ce90adaf 329280dcb2f1 15711 15691 20)
NDJ=${#DJ[@]}
[ "$NDJ" = 61 ] || die "样板词元实测 $NDJ ≠ 61（尺=数组长度）⇒ 与模板的 %s 位数不一致"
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
[ "$NSEGD" = 12 ] || die "样板行段数实测 $NSEGD ≠ 12（尺=awk -F'｜' NF）⇒ 段数锚与判定行结构脱钩（坑 648②）"
[ "$NSPC" = "$NDJ" ] || die "槽位表实测 $NSPC 槽 ≠ 模板/样板 $NDJ 槽（尺=数组长度）⇒ 名表与 %s 位数脱钩（坑 692）"
read -r -a DSAMP <<<"$DGOT"
tcheck DSAMP "样板行反抽" || die "槽位表在样板上不成立 ⇒ 表与抽取尺有一侧坏了，本腿不配开跑（坑 672/692）"
[ "$NDJ" = "$(printf "%s" "$JTMPL" | grep -o "%s" | wc -l)" ] || die "自校后再数一遍 %s 位数与样板词元数不等（$NDJ）⇒ 尺与模板在自校之后又动了（坑 648①）"
say "  判定行往返自校：模板 %s 位数=$NDJ、槽位表 $NSPC 项逐槽验形通过、样板 $NDJ 词元经 jbuild->jextract 逐字回环（段数 $NSEGD/12、首个差异位无；截短走 clip，locale=${CSAFE:-整串}）（坑 672/692）"

say "落点 O=$O LOG=$LOG 前缀要求=$EXPECT RID=$RID selftest=$SELF 仓=$REPO 面树=$VFACEROOT 起点=$BASE"
say "机器 nproc=$(nproc) 负载 $(cat /proc/loadavg) uid=$(id -u)"

# ---- 守卫④：与全量/性能/反证腿互斥（BUSY_PATS 与 step195.sh:150-151 同形，坑 435/454/563）----
MYPG=$(ps -o pgid= -p $$ | tr -d ' ')
busy(){ local p g; for p in $(pgrep -f "$1"); do [ "$p" = "$$" ] && continue; g=$(ps -o pgid= -p "$p" 2>/dev/null | tr -d ' '); [ -z "$g" ] && continue; [ "$g" = "$MYPG" ] && continue; return 0; done; return 1; }
BUSY_PATS=( 'run_gate\.sh g0$' 'step[0-9]+[a-z]*\.sh$' 'close[0-9]+[a-z]*\.sh$' 'chain1[0-9][0-9]perf\.sh$'
            'load1[0-9a-z]*\.sh$' 'quiet1[0-9]+\.sh$' 'teeth[0-9]+[a-z]*\.sh$' 'nc[a-z]*[0-9]+\.sh$' 'order191\.sh$'
            'sweep197[a-z]*\.sh$' )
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
[ "$N_SRC" = 2 ] || die "src 侧改动件实测 $N_SRC 件（尺=^src/ 前缀计数）≠ 2 ⇒ 本批主张「src 只动 ssh.cj 与 transport.cj」塌了：$(printf '%s\n' "$CHGLIST" | grep '^src/' | tr '\n' ' ')"
[ "$S1_IN" = 1 ] || die "改动集里没有 $SRC1（尺=grep -cxF 整行）⇒ seam 没落盘，下面的账全没有对象（坑 536）"
[ "$S2_IN" = 1 ] || die "改动集里没有 $SRC2（尺=grep -cxF 整行）⇒ SshSession 抽象类没落盘（坑 536）"
[ "$TUN_IN" = 0 ] || die "改动集里出现 tunnel.cj ⇒ 本批不动热路径的主张作废，须重跑 order191 与快照盘"
# 交付件只点名「本腿开跑时就必须在盘」的三件：seam 面件、反证腿、本腿。close197/art197 排在后面，
# 在这里要求它们等于拿后置件给前置腿记绿（坑 649 的顺序耦合）。
DELIV=( "$SRC1" "$SRC2" tools/refactor-gate/gate/teeth197a.sh tools/refactor-gate/gate/step197.sh
        tools/refactor-gate/stage/SSH-197.md )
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
#   另注：run_gate.sh 的 owncheck（坑 484）是同义尺但未暴露成子命令，本件是第三处重复实现
#   （close192.sh:174 是第二处）⇒ 批 195 统一成一个子命令，别再各抄一遍 find（坑 640）。
NOWN=0; NOWNBAD=0; OWNMISS=""
while IFS= read -r rel; do
  [ -z "$rel" ] && continue
  [ -e "$REPO/$rel" ] || continue
  NOWN=$((NOWN + 1))
  own=$(stat -c '%U:%G' "$REPO/$rel") || die "$rel stat 取不到属主（尺=stat -c %U:%G）⇒ 属主闸没有读数（坑 536）"
  if [ "$own" != "zen:zen" ]; then NOWNBAD=$((NOWNBAD + 1)); OWNMISS="$OWNMISS $rel($own)"; fi
done <<< "$CHGLIST"
[ "$NOWN" -gt 0 ] || die "属主闸实测在盘件数 $NOWN = 0 ⇒ 这把尺空转（坑 646）"
[ "$NOWNBAD" = 0 ] || die "改动集里 $NOWNBAD 件属主非 zen:zen ⇒$OWNMISS（尺=逐件 stat -c %U:%G，在盘 $NOWN/$NCHG 件）⇒ 台架 cp -al 副本会静默少件，先 chown zen:zen 再跑（坑 541/693）"
say "  属主闸（坑 541/693）：改动集 $NCHG 件里在盘 $NOWN 件逐件 stat，非 zen:zen 实测 $NOWNBAD 件"

# 两件各自的 numstat：净额必须**分别**抽，再由两者求和喂给 §1c 的 lines 归因。
# 只数和一把尺（git diff --numstat -- src）会让"一件 +20、一件 -1"这种互相圆过去的形蒙过去（坑 637）。
read -r A1 D1 <<<"$(git -C "$REPO" diff --numstat HEAD -- "$SRC1" | awk 'NR==1{print $1, $2}')"
read -r A2 D2 <<<"$(git -C "$REPO" diff --numstat HEAD -- "$SRC2" | awk 'NR==1{print $1, $2}')"
for v in A1 D1 A2 D2; do case "${!v:-x}" in ''|*[!0-9]*) die "从 numstat 抽不出 $SRC1/$SRC2 的增删行数（$SRC1=[$A1/$D1] $SRC2=[$A2/$D2]）⇒ 归因放行断链（坑 637/646）";; esac; done
NET1=$((A1 - D1)); NET2=$((A2 - D2)); NET=$((NET1 + NET2))
say "  src 归因（尺=git diff --numstat HEAD -- <件> 首行两列）：$SRC1 +$A1/-$D1 净 $NET1｜$SRC2 +$A2/-$D2 净 $NET2｜合计净 $NET"
# 两件现盘形（seam 落定后的锚；teeth197a 的还原自证与这里同源同值才是"还原净"）
for pair in "$SRC1:$WANT_SSH_SHA:$WANT_SSH_LINES" "$SRC2:$WANT_TRA_SHA:$WANT_TRA_LINES"; do
  rel=${pair%%:*}; rest=${pair#*:}; want=${rest%%:*}; wln=${rest##*:}
  [ -s "$REPO/$rel" ] || die "读不到 $REPO/$rel（坑 536）⇒ seam 锚没有被测件"
  got=$(sha12_of "$REPO/$rel"); ln=$(wc -l < "$REPO/$rel")
  chkhex got "$got"
  { [ "$got" = "$want" ] && [ "$ln" = "$wln" ]; } \
    || die "$rel 现盘 ${ln}行/$got ≠ 本批锚 ${wln}行/$want（尺=sha256-12 现算 与 wc -l）⇒ seam 不是收口时那个形，或反证腿没还原净（坑 561）"
  say "  $rel 现盘 ${ln}行/$got == 锚 ${wln}行/$want"
done

# ============================================================================
say "== 1) 三账零动 + tunnel.cj 零改 + 五面 sha 不换（全部现取；196A 自本批起列入旧面账）=="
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
for pair in "t_realnest185.cj:$SHA185" "t_matchlock189.cj:$SHA189" "t_snapshot190.cj:$SHA190" "t_delay195.cj:$SHA195" "t_sshsess196.cj:$SHA196"; do
  fn=${pair%%:*}; want=${pair##*:}
  fp=$(find "$VFACEROOT/src" -name "$fn" | head -1)
  [ -n "$fp" ] && [ -s "$fp" ] || die "面树找不到 $fn（坑 536）⇒「sha 不换」没有被测对象"
  got=$(sha12_of "$fp")
  [ "$got" = "$want" ] || miss="$miss 旧面 $fn sha $got ≠ 锚 $want ⇒ 本批主张旧面零字节"
  FACE_GOT+=("$got")
done
say "  三账现取：lock_total=$LOCK_GOT tunnel.lock=$TLOCK_GOT 发布点=$NPUB_GOT｜tunnel.cj ${TLINES_GOT}行/$TSHA_GOT"
say "  五面 sha 现取（尺=sha256sum 前 12）：185A=${FACE_GOT[0]} 189A=${FACE_GOT[1]} 190A=${FACE_GOT[2]} 195A=${FACE_GOT[3]} 196A=${FACE_GOT[4]}"

say "== 1b) S_lockdial 两路现取（facts 重采 × baseline.json；站点账基线 0 ⇒ 新增即红）=="
FR=$O/facts.197.json
bash "$G/run_gate.sh" facts 197 >"$O/step197.facts.out" 2>&1 || die "facts 重采失败（$(tail -2 "$O/step197.facts.out" | tr '\n' ' ')）⇒ §1b 没有读数"
[ -s "$FR" ] || die "facts.197.json 缺失/零字节（坑 536）"
[ -s "$O/baseline.json" ] || die "读不到 $O/baseline.json（坑 536）⇒ 基线对照断了"
chown zen:zen "$FR" 2>/dev/null
LD_GOT=$(python3 - "$FR" "$O/baseline.json" "$WANT_LD" "$LOCK_GOT" "$NET" 2>"$O/step197.ld.err" <<'PY'
import json, sys
f = json.load(open(sys.argv[1], encoding="utf-8"))
b = json.load(open(sys.argv[2], encoding="utf-8"))
want_ld, want_lock, net = int(sys.argv[3]), int(sys.argv[4]), int(sys.argv[5])
for src, d in (("facts197", f), ("baseline", b)):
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
) || { [ -s "$O/step197.ld.err" ] && sed 's/^/    /' "$O/step197.ld.err" | tee -a "$LOG"; die "§1b 断言不过（原文见上，$O/step197.ld.err）"; }
LINES_NEW=$(python3 -c "import json,sys;print(json.load(open(sys.argv[1]))['lines'])" "$FR")
LINES_BASE=$(python3 -c "import json,sys;print(json.load(open(sys.argv[1]))['lines'])" "$O/baseline.json")
say "  S_lockdial total=$LD_GOT 站点账空（尺=facts.197×baseline 两路 python 交叉）｜lines 归因 $LINES_BASE +$NET = $LINES_NEW（尺=基线键 × 两件 numstat 之和）"

say "== 1c) 逐键比对：基线 50 键只许四条漂，且**每条自带独立锚**（白名单不等于豁免，坑 637/661/683）=="
# 四条各自的主张：
#   lines        漂量 == 两件 numstat 净额之和（§1b 已钉）；
#   head         环境快照键，只许与现取 HEAD 等值（#182 口径未拍板 ⇒ 只回显不并账，坑 661）；
#   fqn_vector_verify_coverage  只许 netip.Addr 一个向量漂 +1，且必须由本批新增面件供养（现盘复算撞平，坑 640）；
#   array_index_writes_sites    本批新出现的第四条：transport.cj 前部 +13 行把站点行号整体下推。
#                              三把独立尺＝条数不变／去行号后的「文件:表达式」集合不变／位移恒等于该件净增
#                              且只落在本批改动件上。少一把都会退化成"允许漂"的空话（坑 683）。
C1=$(python3 - "$FR" "$O/baseline.json" "$NET" "$HEAD7" "$FACE197" "$WANT_COVVEC" "$WANT_COVD" \
        "$NET1" "$NET2" "$SRC1" "$SRC2" "$WANT_SITE_N" 2>"$O/step197.keys.err" <<'PY'
import json, os, re, sys
f = json.load(open(sys.argv[1], encoding="utf-8"))
b = json.load(open(sys.argv[2], encoding="utf-8"))
net, head, face197 = int(sys.argv[3]), sys.argv[4], sys.argv[5]
vec, vecd = sys.argv[6], int(sys.argv[7])
net1, net2, src1, src2, want_site_n = int(sys.argv[8]), int(sys.argv[9]), sys.argv[10], sys.argv[11], int(sys.argv[12])
ALLOW = {"lines", "head", "fqn_vector_verify_coverage", "array_index_writes_sites"}
diff = sorted(k for k in b if f.get(k) != b[k])
extra = [k for k in diff if k not in ALLOW]
assert not extra, "白名单外还在漂：%s（尺=基线 %d 键逐键比对 facts.197）⇒ src 只动两件而别的键动了，先归因再入库" % (extra, len(b))
missing = [k for k in ALLOW if k not in diff]
assert not missing, "声明会漂的键实测没漂：%s（尺=同名比对）⇒ 白名单写宽了，本批归因表与现盘不一致（坑 661）"
assert f["lines"] - b["lines"] == net, \
    "lines 漂量 facts=%s - baseline=%s ≠ numstat 净额之和 %s（坑 637）" % (f["lines"], b["lines"], f["lines"] - b["lines"])
assert f["head"] == head, "facts.head=%s ≠ 现取 git rev-parse --short=7 HEAD=%s ⇒ head 键只在与真 HEAD 等值时才许漂（坑 661）" % (f["head"], head)
cf, cb = f["fqn_vector_verify_coverage"], b["fqn_vector_verify_coverage"]
assert "_error" not in cf, "coverage 采集成 _error（verify src 没找到）⇒ g3 会退回 WARN，这条键的绿作废"
moved = sorted(k for k in (set(cf) | set(cb)) if cf.get(k, {}).get("files") != cb.get(k, {}).get("files"))
assert moved == [vec], "漂的向量实测 %s ≠ [%s]（尺=按向量比 files 计数）⇒ 与本批主张不一致" % (moved, vec)
assert cf[vec]["files"] - cb[vec]["files"] == vecd, \
    "%s 向量漂量 %s ≠ %s（尺=files 计数差）" % (vec, cf[vec]["files"] - cb[vec]["files"], vecd)
vdir = os.path.dirname(os.path.abspath(face197))
pat = re.compile(r"\b%s\b" % vec.split(".")[-1])           # gate.py:377 的 token 口径（末段词 + 词边界）
hits = sorted(fn for fn in os.listdir(vdir) if fn.endswith(".cj")
              and pat.search(open(os.path.join(vdir, fn), encoding="utf-8", errors="replace").read()))
assert len(hits) == cf[vec]["files"], \
    "复算命中 %d 件 ≠ facts 报的 %d 件 ⇒ 尺与采集层脱钩（坑 640）" % (len(hits), cf[vec]["files"])
assert os.path.basename(face197) in hits, "本批新增面件 %s 没被该 token 命中 ⇒ +1 不是它带来的，归因断链" % os.path.basename(face197)
# ---- 第四条：array_index_writes_sites 的三把独立尺 ----
sb, sf = b["array_index_writes_sites"], f["array_index_writes_sites"]
assert len(sb) == len(sf) == want_site_n, \
    "站点条数实测 baseline=%s facts=%s ≠ 锚 %s（尺=list 长度）⇒ 本批新增了/删了数组写下站点，seam 主张「只改签名与注释」塌了" % (len(sb), len(sf), want_site_n)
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
shiftnet = {src1: net1, src2: net2}
shifted = 0
for (fn, ex), lold in kb.items():
    if lold == kf[(fn, ex)]:
        continue
    for a, c in zip(sorted(lold), sorted(kf[(fn, ex)])):
        assert fn in shiftnet, "站点漂动的件 %s 不在本批 src 改动集 %s ⇒ 位移归因断了（坑 683）" % (fn, sorted(shiftnet))
        assert c - a == shiftnet[fn], \
            "站点 %s 位移 %d-%d=%d ≠ 该件 numstat 净额 %d ⇒ 行号漂移与改动量不一致，另有人改了这件（坑 683）" % (s if False else ex, c, a, c - a, shiftnet[fn])
        shifted += 1
ks = " ".join(sorted(diff))
print("漂键集合实测 %s（白名单四条各自带归因）｜head 现取等值 %s｜%s 向量 %s->%s 由新增面件 %s 供养（复算 %d 件同值）｜站点位移 %d 条逐件恒等于所在件 numstat 净额（+%d / +%d）、条数 %d 不变、符号集合不变" % (
    ks, head, vec, cb[vec]["files"], cf[vec]["files"], os.path.basename(face197), len(hits), shifted, net1, net2, len(sf)))
print("SHIFTN=%d" % shifted)
print("SHFNET=%d/%d" % (net1, net2))
PY
) || { [ -s "$O/step197.keys.err" ] && sed 's/^/    /' "$O/step197.keys.err" | tee -a "$LOG"; die "§1c 归因不过（原文见上，$O/step197.keys.err）"; }
KB=$(python3 -c "import json;print(len(json.load(open('$O/baseline.json'))))")
[ "$KB" = 50 ] || die "基线键数实测 $KB ≠ 50（尺=json 键计数）⇒ 入库形制破了（坑 636）"
NKEYLINE=$(printf '%s\n' "$C1" | grep -c .)
[ "$NKEYLINE" = 3 ] || die "§1c 摘要实测 $NKEYLINE 行 ≠ 3 行（摘要 + SHIFTN + SHFNET 标记）⇒ 摘要形与尺脱钩（坑 648②）"
KEYDIF=$(sed -nE 's/^漂键集合实测 ([A-Za-z0-9_ ]+)（白名单.*/\1/p' <<<"$C1")
SHIFTN=$(sed -nE 's/^SHIFTN=([0-9]+)$/\1/p' <<<"$C1")
SHFNETP=$(sed -nE 's/^SHFNET=([0-9]+\/[0-9]+)$/\1/p' <<<"$C1")
[ -n "$KEYDIF" ] || die "§1c 摘要抽不出漂键集合（[$(clip "$C1" 160)]）⇒ 摘要形与尺脱钩（坑 648②）"
[ -n "$SHIFTN" ] || die "§1c 抽不出 SHIFTN 标记行 ⇒ python 侧改了没同步尺（坑 646）"
[ -n "$SHFNETP" ] || die "§1c 抽不出 SHFNET 标记行（[ $(clip "$C1" 200) ]）⇒ 判定行那一槽没出处（坑 646）"
# 两把独立尺：python 侧回显的 net 对 ↔ bash 侧 numstat 现算的 net 对。同源则恒真，故这里比的是**不同出处**（坑 668）。
[ "$SHFNETP" = "$NET1/$NET2" ] || die "§1c 位移净额对 [$SHFNETP] ≠ bash 侧 numstat 现算 [$NET1/$NET2]（尺=两条独立通道对撞）⇒ 判定行那一槽的出处断了（坑 683/668）"
chknum SHIFTN "$SHIFTN"
[ "$KEYDIF" = "$WANT_KEYS" ] || die "漂键集合实测 [$KEYDIF] ≠ 本批声明 [$WANT_KEYS]（尺=python sorted 空格拼接 + sed 整行锚）⇒ 白名单自己漂了，先归因再入库（坑 661）"
SAYC1=$(printf '%s\n' "$C1" | head -1)
say "  $SAYC1"

say "== 1d) 新面 197A 登记：sha12 + 执行态判据数 + 分组尺 3/4/3/4/3/3 =="
[ -s "$FACE197" ] || die "新面件 $FACE197 缺失/零字节（坑 536）⇒ PLUS 没有出处"
SHA197_GOT=$(sha12_of "$FACE197")
[ "$SHA197_GOT" = "$SHA197_WANT" ] || miss="$miss 197A sha12 现取 $SHA197_GOT ≠ 锚 $SHA197_WANT ⇒ 面在本腿开跑后又改过，判定串作废（坑 631）"
F197_LINES=$(wc -l < "$FACE197")
[ "$F197_LINES" = "$FACE197_LINES" ] || miss="$miss 197A 行数 $F197_LINES ≠ 锚 $FACE197_LINES（尺=wc -l）⇒ 面件与本批登记不一致"
N_TOTAL=$(grep -c 'check("ssh197/' "$FACE197")
N_STATIC=$N_TOTAL
[ "$N_STATIC" = "$WANT197" ] || miss="$miss 197A 执行态判据实计 $N_STATIC ≠ 锚 $WANT197（尺=grep -c 判据名前缀）⇒ 恒等式基数与面不一致（坑 648①）"
G0N=$(grep -c 'check("ssh197/premise-' "$FACE197")
G1N=$(grep -cE 'check\("ssh197/(ctrl|ok)-' "$FACE197")
G2N=$(grep -c 'check("ssh197/rebuild-' "$FACE197")
G3N=$(grep -c 'check("ssh197/conc-' "$FACE197")
G4N=$(grep -c 'check("ssh197/order-' "$FACE197")
G5N=$(grep -c 'check("ssh197/close-' "$FACE197")
GSUM=$((G0N + G1N + G2N + G3N + G4N + G5N))
[ "$GSUM" = "$N_STATIC" ] || miss="$miss 六组合计 $GSUM ≠ 执行态判据 $N_STATIC ⇒ 有判据没落进任何组（尺=前缀计数求和）"
GRP="$G0N/$G1N/$G2N/$G3N/$G4N/$G5N"
[ "$GRP" = "$WANT_GROUPS" ] || miss="$miss 分组尺实测 $GRP ≠ 锚 $WANT_GROUPS（尺=按判据名前缀 grep -c）"
# 注册位：冒烟块 1 处 + 全量尾巴 1 处；只写冒烟块而漏全量尾巴 = 面在套跑里根本没跑（假绿账）
N_SMOKE=$(grep -cF 'VERIFY_ONLY") == "197A"' "$MAIN197")
N_CALL=$(grep -cF '    tSshSess197()' "$MAIN197")
[ "$N_SMOKE" = 1 ] || miss="$miss main.cj 的 197A 冒烟块实测 $N_SMOKE ≠ 1（尺=grep -cF 字面锚）"
[ "$N_CALL" = 2 ] || miss="$miss main.cj 里 tSshSess197() 调用点实测 $N_CALL ≠ 2（冒烟块 + 全量尾巴各 1，尺=grep -cF 行首缩进锚）"
MAIN_NOW=$(wc -l < "$MAIN197")
[ "$MAIN_NOW" = "$MAIN_POST" ] || miss="$miss main.cj 现盘 $MAIN_NOW 行 ≠ 锚 $MAIN_POST（尺=wc -l；注册前锚 $MAIN_PRE）⇒ 注册形与本批登记不一致"
say "  197A 账（尺全现取）：sha12=$SHA197_GOT 行数=$F197_LINES 判据 $N_TOTAL 条 分组 $GRP 合计 $GSUM｜注册 冒烟块 $N_SMOKE 调用点 $N_CALL｜main ${MAIN_PRE}->${MAIN_NOW} 行"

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
VF_DEL=( "src/main.cj" "src/t_sshsess197.cj" )
NDV=${#VF_DEL[@]}
HIT=0; VMISS=""
for rel in "${VF_DEL[@]}"; do
  grep -qxF "$VFACEROOT/$rel" <<<"$DRIFTLIST" && HIT=$((HIT + 1)) || VMISS="$VMISS $rel"
done
[ "$HIT" = "$NDV" ] || miss="$miss 归因清单里有件没被时间尺抓到：$VMISS（命中 $HIT/$NDV，尺=清单逐条 grep -qxF 于漂动件集）⇒ 它 mtime 没跟上批 = 改动没落盘"
EXTRA=$(comm -23 <(printf '%s\n' "$DRIFTLIST") <(printf '%s\n' "${VF_DEL[@]/#/$VFACEROOT/}" | LC_ALL=C sort))
NEXTRA=$(printf '%s\n' "$EXTRA" | grep -c .)
[ "$NEXTRA" = 0 ] || miss="$miss 时间尺抓到 $NEXTRA 件**未登记**的漂动：$(echo "$EXTRA" | tr '\n' ' ')（尺=comm -23 漂动集 减 归因清单）⇒ 清单不全 = 起点盘漏件（假白名单）"
VTMP=$O/faces.step197.now
: > "$VTMP"
while read -r fn; do printf '%s  %s\n' "$(sha256sum < "$fn" | cut -c1-12)" "$fn" >> "$VTMP"; done < <(find "$VROOT_SRC" -name '*.cj' | LC_ALL=C sort)
VFP=$O/faces.pre196.txt
[ -s "$VFP" ] || die "缺批 193 起点盘 $VFP（坑 528/536）⇒ 指纹尺没有对照侧，不许只靠时间尺记绿"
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
SPOOFD=$( { printf '%s\n' "$LEFTD"; printf '%s\n' "$VFACEROOT/src/t_step197_spoof691.cj"; } | LC_ALL=C sort )
SOD=$(comm -23 <(printf '%s\n' "$SPOOFD") <(printf '%s\n' "$ALLOWED")); rcsp=$?
[ "$rcsp" = 0 ] || die "正证腿 comm rc=$rcsp ≠ 0（坑 691）"
SNOFF=$(printf '%s\n' "$SOD" | grep -c .)
[ "$SNOFF" = 1 ] || die "正证腿实测越界 $SNOFF ≠ 1 ⇒ 这把尺在本机没牙，未登记 $NOFF 的绿作废（坑 489）"
[ "$NOFF" = 0 ] || miss="$miss 指纹盘有 $NOFF 件漂离不在归因清单：$(echo "$OFFDISK" | tr '\n' ' ')（尺=comm 现取，新增 $NN / 改面 $NC）"
[ "$NN" = 1 ] && [ "$NC" = 1 ] || miss="$miss 指纹盘漂离实测 新增 $NN 件／改面 $NC 件 ≠ 1/1（尺=comm -13 与 join 后按 sha 列不等计数）⇒ 与本批主张（新增 t_sshsess197 + 改 main）不符"
V197=$O/faces.pre197.txt
if [ -s "$V197" ]; then
  cmp -s "$VTMP" "$V197" || miss="$miss 本批起点盘 $V197 与现取盘不等（差异 $(cmp -l "$VTMP" "$V197" 2>/dev/null | wc -l) 字节）⇒ 起点盘被中途改过（坑 528 只建不改）"
  VST=SAME
else
  VDRIFT_OK=0; [ "$NOFF" = 0 ] && [ "$NDRIFT" = "$NDV" ] && VDRIFT_OK=1
  [ "$VDRIFT_OK" = 1 ] || die "两把尺已红（漂动 $NDRIFT 件 / 未登记漂离 $NOFF 件）而起点盘缺失 ⇒ 没有资格固化本批锚（坑 528/646）"
  cp -p "$VTMP" "$V197"; VST=新建固化
fi
say "  面树账（双尺现取）：.cj $VFILES 件／面件 $VFACE 件｜时间尺自 $BASE（$(date -d "@$FT0" '+%F %T')）漂动 $NDRIFT 件，逐条命中归因清单 $HIT/$NDV，未登记 $NEXTRA"
say "  指纹尺（锚 $VFP $(grep -c . "$VFP") 件 vs 现取 $(grep -c . "$VTMP") 件，尺=comm -13/join/comm -23 双 <(…) 且 rc 现取）：新增 $NN（$NEWONLY）／sha 漂离 $NC（$CHANGED）／未登记 $NOFF（comm rc=$rcoff，左列 $NLLEFT 条·右列 $NALOW 条）｜正证腿注入 1 条未登记路径实测越界 $SNOFF 件（rc=$rcsp）｜$V197=$VST"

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
say "== 4) 面有牙反证现盘（$O/teeth197a.log；本腿只读不重跑）=="
TL=$O/teeth197a.log
[ -s "$TL" ] || die "缺 $TL 或零字节（坑 536）⇒「197A 不是恒绿面」退回纯文字主张（坑 489）"
L0=$(sed -nE 's/^落点 O=([^ ]+) .*/\1/p' "$TL" | head -1)
[ -n "$L0" ] || die "teeth197a.log 抽不出落点行（首行形变了，坑 646）⇒ 无法证明这份痕属于本轮台架"
[ "$L0" = "$O" ] || die "teeth197a.log 的落点是 [$L0] 而本轮 \$O 是 [$O]（尺=整行锚定 + 等值）⇒ 沙箱痕不得作正式证据（坑 656/660）"
nOKt=$(grep -cE '^TEETH197A: OK ' "$TL")
[ "$nOKt" = 1 ] || miss="$miss teeth197a 判定行命中 $nOKt ≠ 1（坑 561）"
nNL=$(grep -cE '^TEETH197A: NEEDS-LOOK' "$TL")
[ "$nNL" = 0 ] || miss="$miss teeth197a.log 含 NEEDS-LOOK 兜底痕 $nNL 行 ⇒ 与判定行并存，本轮作废不得采信（坑 561）"
nRF=$(grep -cE '^\[RESTORE\] FATAL' "$TL")
[ "$nRF" = 0 ] || miss="$miss teeth197a.log 含 [RESTORE] FATAL $nRF 行 ⇒ 还原自证本身红着（sha 或取形），改动集读数不可信（坑 655）"
NT_ARMS_DRV=$(sed -nE "s/^ARMS='([^']*)'/\1/p" "$GG/teeth197a.sh" | tr ' ' '\n' | grep -c .)
[ "$NT_ARMS_DRV" -gt 0 ] || miss="$miss 抽不出 teeth197a.sh 的 ARMS 臂表（坑 646）"
NT_RED_DRV=$(sed -nE 's/^REDARMS="?([^"]*)"?/\1/p' "$GG/teeth197a.sh" | tr ' ' '\n' | grep -c .)
[ "$NT_RED_DRV" -gt 0 ] || miss="$miss 抽不出 teeth197a.sh 的 REDARMS 红臂表（坑 646）"
[ "$NT_RED_DRV" -lt "$NT_ARMS_DRV" ] || miss="$miss 红臂数 $NT_RED_DRV ≥ 臂数 $NT_ARMS_DRV ⇒ 本腿没有注释诱饵臂（坑 489 的「绿必须带牙」反向半边缺失）"
NK=$(ls "$O"/teeth197a.T[0-9].ok 2>/dev/null | wc -l | tr -d ' ')
[ "$NK" = "$NT_ARMS_DRV" ] || miss="$miss 合格臂标记 $NK ≠ 驱动臂数 $NT_ARMS_DRV（尺=ls 计数 × 臂表实测）⇒ 有臂没走完"
JB=$(sed -nE 's/^TEETH197A: OK 臂数 ([0-9]+) .*T1 swapIn 恒真红 ([0-9]+) 条 \/ T2 废复用红 ([0-9]+) 条 \/ T3 Close 进锁红 ([0-9]+) 条 \/ T5 摘槽失效红 ([0-9]+) 条 \/ T6 二次失败改返回红 ([0-9]+) 条.*pass\+fail==([0-9]+) .*互异 ([0-9]+)\/([0-9]+) .*/\1 \2 \3 \4 \5 \6 \7 \8 \9/p' "$TL" | tail -1)
[ -n "$JB" ] || die "判定行反抽不中（尺=sed 整行锚定）⇒ 文案与尺子脱钩，本腿拒绝记绿（坑 648②）：$(clip "$(grep -m1 '^TEETH197A: OK ' "$TL")" 200)"
read -r jNA jT1 jT2 jT3 jT5 jT6 jW jNU jRD <<<"$JB"
for v in jNA jT1 jT2 jT3 jT5 jT6 jW jNU jRD; do chknum "$v" "${!v}"; done
[ "$jNA" = "$NT_ARMS_DRV" ] || miss="$miss 判定行臂数 $jNA ≠ 驱动实测 $NT_ARMS_DRV（坑 662）"
[ "$jRD" = "$NT_RED_DRV" ] || miss="$miss 判定行互异分母 $jRD ≠ 驱动 REDARMS 实测 $NT_RED_DRV（坑 197 口径：分母走声明、分子走实测）"
[ "$jW" = "$WANT197" ] || miss="$miss 判定行恒等式基数 $jW ≠ 面文件实计 $WANT197（坑 648①）"
[ "$((jNU <= jRD))" = 1 ] || miss="$miss 判定行自相矛盾：互异分子 $jNU > 分母 $jRD（坑 648②）"
RD=""; RDCNT=""
for t in T1 T2 T3 T5 T6; do
  rf=$O/teeth197a.$t.red
  [ -s "$rf" ] || { miss="$miss 缺 $rf 或零字节（臂没走完或红集合没落盘，坑 536）"; continue; }
  RD="$RD $t=$(wc -l < "$rf"):$(sha256sum "$rf" | cut -c1-12)"
  RDCNT="$RDCNT $(wc -l < "$rf")"
done
NREAD=$(printf '%s\n' $RDCNT | grep -c .)
[ "$NREAD" = "$NT_RED_DRV" ] || miss="$miss 盘上可读的红集合只有 $NREAD 个 ≠ 声明红臂数 $NT_RED_DRV（尺=wc -l 逐臂）⇒ 有臂没落盘（坑 536）"
read -r r1 r2 r3 r5 r6 <<<"$RDCNT"
{ [ "$r1" = "$jT1" ] && [ "$r2" = "$jT2" ] && [ "$r3" = "$jT3" ] && [ "$r5" = "$jT5" ] && [ "$r6" = "$jT6" ]; } \
  || miss="$miss 判定行五臂红条数 [$jT1 $jT2 $jT3 $jT5 $jT6] ≠ 盘上 .red 实计 [$r1 $r2 $r3 $r5 $r6]（尺=wc -l 逐臂）⇒ 判定行是假话（坑 662/668）"
NU=$(printf '%s\n' $RD | awk '{print $1}' | cut -d: -f2 | sort -u | grep -cE '^[0-9a-f]{12}$')
[ "$NU" = "$jRD" ] || miss="$miss 四臂红集合只有 $NU 种（须 $jRD，尺=同名 .red 的 sha256-12 去重）⇒ 有两条臂由同一处判定供养（坑 640）"
[ "$NU" = "$jNU" ] || miss="$miss 本腿现算互异 $NU ≠ teeth 判定行印的 $jNU（尺=同名 .red 去重）⇒ 两侧不同源即有一侧是写死（坑 668）"
# 诱饵臂必须**存在且零红**：读它的 .red 实计，不信日志文案
rf4=$O/teeth197a.T4.red
[ -e "$rf4" ] || miss="$miss 缺 $rf4（注释诱饵臂没落盘）⇒ 零红这条主张没有被测件（坑 536）"
NZ4=0
[ -s "$rf4" ] && NZ4=$(grep -c . "$rf4")
say "  诱饵臂 T4 红条数现取 $NZ4（尺=同名 .red 的 grep -c .；空文件计 0）"
[ "$NZ4" = 0 ] || miss="$miss 注释诱饵臂 T4 竟红 $NZ4 条 ⇒ 面把无谓变动也放大成红（坑 489）"
# B 闸：还原自证必须撞**现盘**，不是日志内部自比（坑 668）
RS=$(sed -nE 's/^\[RESTORE\] sha12 ssh=([0-9a-f]{12}) face197=([0-9a-f]{12})（.*/\1 \2/p' "$TL" | tail -1)
read -r rsp rsf <<<"${RS:-NONE NONE}"
NOW_P=$(sha12_of "$REPO/$SRC1")
NOW_T=$(sha12_of "$REPO/$SRC2")
chkhex rsp "$rsp"; chkhex rsf "$rsf"
[ "$rsp" = "$NOW_P" ] || miss="$miss teeth 还原后 ssh.cj sha $rsp ≠ 本腿现盘 $NOW_P（尺=sha256-12 现算）⇒ 反证腿没还原净，§0 的改动集读数被污染（坑 561/668）"
[ "$rsf" = "$SHA197_GOT" ] || miss="$miss teeth 还原后 197A sha $rsf ≠ 现盘 $SHA197_GOT（同上）"
nrr=$(grep -cE '^\[RESTORE\] 重建 success 行数 main=1 verify=1' "$TL")
[ "$nrr" = 1 ] || miss="$miss teeth 收尾重建行数命中 $nrr ≠ 1（尺=grep -cE 行首锚）⇒ 还原后没重建或构建不过（坑 469）"
nrp=$(grep -cE "^\[RESTORE\] 还原后复跑 197A：pass=$WANT197 fail=0 RESULT: PASS" "$TL")
[ "$nrp" = 1 ] || miss="$miss teeth 还原后复跑串命中 $nrp ≠ 1（须 pass=$WANT197 fail=0 RESULT: PASS，尺=grep -cE 整行锚）⇒ 面在还原态不绿"
ntt=$(grep -cE '^\[RESTORE\] transport\.cj sha12 未动（本腿只注入 ssh\.cj）' "$TL")
[ "$ntt" = 1 ] || miss="$miss teeth 收尾没钉 transport.cj 未动这条（命中 $ntt ≠ 1）⇒ 注入若外溢到 seam 件无人发现（坑 638）"
[ "$TL" -nt "$GG/teeth197a.sh" ] || miss="$miss teeth197a.log 不比仓内 teeth197a.sh 新 ⇒ 臂表改过没重跑（坑 499）"
say "  teeth197a 现盘账：臂 $jNA/$NT_ARMS_DRV 合格标记 $NK｜五臂红条数 $jT1/$jT2/$jT3/$jT5/$jT6（盘上实计 $r1/$r2/$r3/$r5/$r6）红集互异 $NU/$jRD｜诱饵 $NZ4 零红｜还原 sha ssh=$rsp face=$rsf == 现盘 ssh=$NOW_P face=$SHA197_GOT transport=$NOW_T｜重建与复跑串各 1（$nrr/$nrp）"

# ============================================================================
say "== 4b) 工件起点未换（本批动了 src ⇒ 重建在 art197；本腿只钉 art197 开工前的起点）=="
[ -d "$ARTDIR" ] || die "工件目录 $ARTDIR 不存在（坑 536）⇒ 起点锚没有被测对象"
AC=$(sha12_of "$ARTDIR/harbor-core-linux-x86_64"); AL=$(sha12_of "$ARTDIR/miaomeng-cli-linux-x86_64"); AW=$(sha12_of "$ARTDIR/miaomeng-cli")
for v in AC AL AW; do chkhex "$v" "${!v}"; done
[ "$AC" = "$ART_CORE" ] || miss="$miss 工件 harbor-core 现盘 $AC ≠ 批 193 收盘锚 $ART_CORE（尺=sha256-12）⇒ 本腿之前已有人重建过工件，起点账要重定"
[ "$AL" = "$ART_CLI" ] || miss="$miss 工件 cli 现盘 $AL ≠ 锚 $ART_CLI（同上）"
[ "$AW" = "$ART_WRAP" ] || miss="$miss 工件 wrapper 现盘 $AW ≠ 锚 $ART_WRAP（同上）"
say "  工件起点（尺=sha256sum 前 12 现算于 $ARTDIR）：core=$AC cli=$AL wrapper=$AW 三枚与批 193 收盘锚逐字同值"

# ============================================================================
if [ -n "$miss" ]; then
  say "STEP197 ABORT：前置未就绪 ⇒$miss"
  say "  未执行构建与全量套跑，不得记绿（坑 499/649）"
  exit 1
fi
say "  前置点名通过（改动集 $NCHG 件且 src 恰 $N_SRC 件｜交付件 $NDEL/$NDLV 齐｜三账 ${LOCK_GOT}/${TLOCK_GOT}/${LD_GOT} 零动｜tunnel.cj ${TLINES_GOT}行/$TSHA_GOT｜五面 sha 不换｜197A sha=$SHA197_GOT 分组 $GRP｜基线 50 键只漂 [$KEYDIF]（lines 净额 $NET、站点位移 $SHIFTN 条）｜面树双尺漂动 $NDRIFT 件全归因、指纹新增 $NN 改面 $NC 未登记 $NOFF（正证腿越界 $SNOFF）｜order191 锚 $ORDER_N＝驱动 $NDRV＝日志 $ON 臂自洽、两侧同字节｜teeth197a $jNA 臂红集互异 $NU/$jRD 诱饵零红且还原 sha 撞现盘等值｜工件起点三枚未换）"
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
[ -z "$miss" ] || { say "STEP197: NEEDS-LOOK rid=$RID 构建未过 ⇒$miss"; exit 1; }

say "== 5b) 单面冒烟三轮（VERIFY_ONLY=197A，恒等式 pass+fail==$WANT197）+ 196A 一轮旁证 =="
for r in 1 2 3; do
  out=$(run "cd $VFACEROOT && VERIFY_ONLY=197A timeout 300 ./target/release/bin/main 2>&1" | sed -e 's/\x1b\[[0-9;]*m//g')
  pl=$(grep -E '^pass=' <<<"$out" | tail -1); rs=$(grep -E '^RESULT' <<<"$out" | tail -1)
  p1=$(sed -nE 's/^pass=([0-9]+) fail=([0-9]+)$/\1/p' <<<"$pl"); f1=$(sed -nE 's/^pass=([0-9]+) fail=([0-9]+)$/\2/p' <<<"$pl")
  case "${p1:-x}${f1:-x}" in ''|*[!0-9]*) miss="$miss 197A 冒烟第 $r 轮 pass/fail 抽取失败（[$(clip "$pl" 80)]）⇒ 跑测输出形变了（坑 646）"; continue;; esac
  say "  smoke$r（尺=VERIFY_ONLY=197A 现跑实印）$pl $rs 恒等式 pass+fail=$((p1 + f1)) 判据数 $N_STATIC"
  { [ "$f1" = 0 ] && [ "$((p1 + f1))" = "$N_STATIC" ] && grep -q 'PASS' <<<"$rs"; } \
    || miss="$miss 197A 冒烟第 $r 轮不是 fail=0 且 pass+fail==$N_STATIC（实得 [$(clip "$pl" 60)] [$(clip "$rs" 40)]）"
done
out196=$(run "cd $VFACEROOT && VERIFY_ONLY=196A timeout 300 ./target/release/bin/main 2>&1" | sed -e 's/\x1b\[[0-9;]*m//g')
pl196=$(grep -E '^pass=' <<<"$out196" | tail -1)
p2=$(sed -nE 's/^pass=([0-9]+) fail=([0-9]+)$/\1/p' <<<"$pl196"); f2=$(sed -nE 's/^pass=([0-9]+) fail=([0-9]+)$/\2/p' <<<"$pl196")
case "${p2:-x}${f2:-x}" in ''|*[!0-9]*) miss="$miss 196A 旁证抽取失败（[$(clip "$pl196" 80)]）（坑 646）";; *)
  [ "$f2" = 0 ] || miss="$miss 196A 旁证 fail=$f2 ≠ 0 ⇒ 本批 seam 改动伤到旧面（红线：保留既有测试）";; esac
say "  196A 旁证一轮（尺=VERIFY_ONLY=196A 现跑）：$pl196（旧面未受动，只证现树跑测仍绿）"

# ============================================================================
say "== 6) 全量三轮（基数现取自批 193 收盘痕 + 净增由面文件实计）=="
G0P=$O/g0.log.pre197
if [ ! -s "$G0P" ]; then
  [ -s "$O/g0.log" ] || die "既无 $G0P 又无 $O/g0.log ⇒ 基数对照断了（坑 536），不许凭空记基数"
  FR0=$(grep -cE '^round[0-9]+ rc=0 exc=0 pass=[0-9]+ fail=0 [0-9]{2}:[0-9]{2}:[0-9]{2}$' "$O/g0.log")
  [ "$FR0" = 3 ] || die "现盘 g0.log 合格实印行 $FR0 ≠ 3（整行锚定）⇒ 对照侧不是三轮全绿，本腿拒绝采信"
  [ "$O/g0.log" -nt "$O/g0.log.pre196" ] || die "现盘 g0.log 不比批 193 的起点锚 g0.log.pre196（=批 192 读数）新 ⇒ 它是旧批读数，不能当批 193 收盘痕固化成批 194 起点（坑 652）"
  cp -p "$O/g0.log" "$G0P"; say "  固化起点 $O/g0.log -> $G0P（坑 528 只建不改）"
fi
FR=$(grep -cE '^round[0-9]+ rc=0 exc=0 pass=[0-9]+ fail=0 [0-9]{2}:[0-9]{2}:[0-9]{2}$' "$G0P")
[ "$FR" = 3 ] || die "$(basename "$G0P") 合格实印行 $FR ≠ 3（整行锚定）⇒ 对照侧本身不是三轮全绿"
FULL_BASE=$(sed -nE 's/^round1 rc=0 exc=0 pass=([0-9]+) fail=0 .*$/\1/p' "$G0P" | head -1)
case "${FULL_BASE:-x}" in ''|*[!0-9]*) die "抽不出 round1 pass 数（抽取式与实印不同源，坑 646）";; esac
[ "$(sed -nE 's/^round[0-9]+ rc=0 exc=0 pass=([0-9]+) fail=0 .*$/\1/p' "$G0P" | sort -u | wc -l)" = 1 ] \
  || die "$(basename "$G0P") 三轮 pass 数不唯一 ⇒ 对照侧不自洽（坑 648②）"
PLUS=$N_STATIC
WANT_FULL=$((FULL_BASE + PLUS))
[ "$WANT_FULL" = "$EXPECT_FULL" ] || say "  WARN 基数 $FULL_BASE + 净增 $PLUS = $WANT_FULL ≠ 期望常量 $EXPECT_FULL（AGENTS 基线）⇒ 判定用现取值，先核对照件"
if [ -f "$O/g0.log" ] && ! cmp -s "$O/g0.log" "$G0P"; then
  tgt="$O/g0.log.197pre"; [ -e "$tgt" ] && tgt="$O/g0.log.197pre.$(date +%H%M%S)"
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
chown zen:zen "$O/step197"*.log "$O/step197"*.err "$O/step197.rid" "$O/step197.facts.out" "$O/g0.log" "$O/g0_r"*.log \
  "$O/g0.log.pre197" "$O/g0.log.197pre"* "$O/faces.pre197.txt" "$O/faces.step197.now" 2>/dev/null
[ -z "$miss" ] || { say "STEP197: NEEDS-LOOK rid=$RID 后置未闭合 ⇒$miss"; exit 1; }

# ---- 判定行：模板一处生成（坑 672），现值表与槽位表同源，打印前逐位对齐 + 逐槽验形（坑 662/668/692）----
# 旧形是「jbuild 手抄 61 个实参 + read 58 个名字 + 另一串名字喂 chknum」三张平行表，
# 任一处漏项就串位（批 194 首跑：键名 CSV 落进数字槽 S2A，chknum 当场 FATAL）。
# 新形只有一张 SPECS 表（名:类型），实参走数组按序追加，槽数由尺子互撞，不再靠手数。
NOWL=()
ap(){ NOWL+=("$1"); }
ap "$NCHG"; ap "$N_SRC"; ap "$HEAD7"
ap "$SRC1"; ap "$A1"; ap "$D1"; ap "$SRC2"; ap "$A2"; ap "$D2"; ap "$NET"; ap "$LINES_BASE"; ap "$LINES_NEW"
KEYCNT=$(printf '%s\n' "$KEYCSV" | tr ',' '\n' | grep -c .)
ap "$KEYCNT"; ap "$KEYCSV"; ap "$SHIFTN"; ap "$SHFNETP"; ap "$WANT_SITE_N"
ap "$LOCK_GOT"; ap "$TLOCK_GOT"; ap "$LD_GOT"
[ "${#FACE_GOT[@]}" = 5 ] || die "FACE_GOT 实测 ${#FACE_GOT[@]} 枚 ≠ 五面账 5 枚（尺=数组长度）⇒ 面表加了而判定行没跟上（坑 648①）"
for _f in "${FACE_GOT[@]}"; do ap "$_f"; done
ap "$SHA197_GOT"; ap "$N_STATIC"; ap "$GRP"; ap "$F197_LINES"
ap "$N_SMOKE"; ap "$N_CALL"; ap "$MAIN_PRE"; ap "$MAIN_NOW"
ap "$VFILES"; ap "$NDRIFT"; ap "$NN"; ap "$NC"; ap "$VST"
ap "$ORDER_N"; ap "$ON"; ap "$OP"; ap "$OF"; ap "$TEN"; ap "$TE_SHA"
ap "$jNA"; ap "$jT1"; ap "$jT2"; ap "$jT3"; ap "$jT5"; ap "$jT6"; ap "$NZ4"; ap "$NU"; ap "$jRD"; ap "$NOW_P"; ap "$NOW_T"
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
#   `step197.sh:754: XA1: unbound variable` ⇒ 独立主张闸整段没跑，trap 兜底成 NEEDS-LOOK）。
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
[ "$((XA1 - XD1 + XA2 - XD2))" = "$XNET" ] || die "判定行 src 段自相矛盾：($XA1-$XD1)+($XA2-$XD2) ≠ 净额 $XNET（坑 662）"
[ "$((XLB + XNET))" = "$XLN" ] || die "判定行 lines 归因自相矛盾：$XLB + $XNET ≠ $XLN ⇒ numstat 与图账不一致（坑 637/662）"
[ "$XKNT" = "$(printf '%s\n' "$XKCSV" | tr ',' '\n' | grep -c .)" ] || die "判定行漂键条数 $XKNT ≠ 键名串实计（[$XKCSV]）⇒ 计数与集合不同源（坑 648①）"
[ "$XKCSV" = "${WANT_KEYS// /,}" ] || die "判定行反抽出的漂键集合 [$XKCSV] ≠ 声明 [${WANT_KEYS// /,}] ⇒ 白名单被悄悄放宽（坑 661/668）"
[ "$XSHFP" = "$NET1/$NET2" ] || die "判定行位移净额对 [$XSHFP] ≠ 现算 [$NET1/$NET2] ⇒ 段 3 那一槽错位（尺=反抽值撞 bash 侧 numstat 现算）"
# 位移条数与净额对**不是等式**（12 条位移分布在 +6 与 +13 两件上），所以这里只钉形状与出处，不钉相等；
#   真"逐条位移==所在件净额"的断言在 §1c 的 python 里（坑 683），旧文案写成"位移 12 条恒 +13"是假话（坑 662）。
[ "$((XOP + XOF))" = "$XON" ] || die "判定行 order191 段自相矛盾：通过 $XOP + 失败 $XOF ≠ 实测臂数 $XON（坑 662）"
[ "$XORDN" = "$ORDER_N" ] || die "判定行 order191 锚槽 $XORDN ≠ 声明锚 $ORDER_N ⇒ 反抽错位（坑 690）"
[ "$XORDN" = "$XON" ] || die "判定行 order191 锚 $XORDN 臂 ≠ 日志实测 $XON 臂 ⇒ 臂账换了而锚没跟着改（坑 690）"
[ "${XGRP%%/*}" = 3 ] || die "判定行分组尺首组实测 ${XGRP%%/*} ≠ 3（前提组条数是面 header 写死的口径，漂了说明面被改，坑 631）"
[ "$XNST" = "$WANT197" ] || die "判定行 197A 执行态 $XNST ≠ 面文件实计 $WANT197（尺=§1d 现算）⇒ 印的判据数不是数出来的（坑 648①）"
for v in XTT1 XTT2 XTT3 XTT5 XTT6; do
  [ "${!v}" -gt 0 ] || die "判定行反证臂 $v 红条数 ${!v} = 0 ⇒ 那条臂没牙，#176 的绿是空口（坑 489）"
done
[ "$XTZ4" = 0 ] || die "判定行诱饵臂 T4 红 $XTZ4 条 ≠ 0 ⇒ 面把无谓变动也放大成红（坑 489）"
[ "$((XTNU == XTRD))" ] || die "判定行红集互异 $XTNU/$XTRD 不等 ⇒ 有两条臂由同一处判定供养（坑 640）"
[ "$((XTRD + 1))" = "$XTNA" ] || die "判定行臂账不自洽：红臂 $XTRD + 诱饵 1 ≠ 总臂数 $XTNA（坑 648②）"
[ "$((XPASS == XFBASE + XPLUS))" ] || die "判定行全量恒等式断：基数 $XFBASE + 净增 $XPLUS ≠ pass $XPASS（坑 662）"
[ "$XPLUS" = "$XNST" ] || die "判定行净增 $XPLUS ≠ 197A 执行态判据 $XNST ⇒ 全量涨了但不是这张面涨的（坑 648①）"
[ "$XSHA" = "$SHA197_GOT" ] || die "判定行 197A sha $XSHA ≠ 现盘 $SHA197_GOT ⇒ 反抽与现取不同刻（坑 668）"
if [ "$XDRIFT" != "$((XNEW + XCHG))" ]; then
  say "  注：面树时间尺漂动 $XDRIFT 件 ≠ 指纹尺新增 $XNEW + 改面 $XCHG（尺=两把独立尺现取）⇒ 有件 mtime 跟上而内容没动，逐条看归因，不作为红因（坑 668）"
fi
[ "$XPASS" = "$EXPECT_FULL" ] || say "  注：判定行 pass=$XPASS ≠ 期望常量 $EXPECT_FULL ⇒ 采信反抽值，先核对照件（坑 651）"
# 日志合法性自证（闸 B 的后半：真出现非法 UTF-8 要当场红，而不是留给下游静默失配）
if iconv -f UTF-8 -t UTF-8 < "$LOG" >/dev/null 2>&1; then UL=OK; else UL=BAD; fi
[ "$UL" = OK ] || die "step197.log 出现非法 UTF-8（尺=iconv 往返）⇒ 有处仍在按字节截断，下游整行锚定 grep 会假绿（坑 677h／尾项 #202）"
say "$JLINE"
grep -q '^STEP197: OK ' "$LOG" || { echo "FATAL 判定行没落盘（坑 179③：逐行 tee 后仍要现盘复核）LOG=$LOG"; exit 1; }
DONE=1
echo done
