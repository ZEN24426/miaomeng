#!/bin/bash
# 批 194 收盘自证腿（脚本号 = 批号 + 3 ⇒ 197；fork 自 gate/close195.sh＝批 192 的重链形）。
#   上游：step197.sh（入树链）+ rebase197.sh（基线重定）；下游：art197.sh（工件重建腿）。
# 顺序耦合（坑 649）：本腿读上一批工件痕（art196.log）判"起点未漂"，而 art197 会在本腿之后换工件
#   ⇒ §7 的 pre 态只在 art197 之前有效；本批换了工件，所以 pre 态的语义是"起点 = 批 193 出货态"，
#     不是"现在没换"。重跑本腿请同行前缀赋值 ART_STATE=post（§7 换锚继续有牙，不整条跳过）。
# 本腿干三件事（都不重算 step197 的重活，只**独立复读 + 与现盘再算撞平**）：
#   §0 step197 判定行现取逐段反抽，且抽出的值必须由本腿**自己再算一遍**（不是拿日志自比，坑 668）；
#   §2 面↔痕交叉：teeth197a 五条红臂的红集合里每条判据名必须在 197A 源文件里真实存在、且逐臂条数
#      撞平 teeth197a.sh 里声明的字面预期（WANT_T*，脚本侧声明 vs 盘上实测＝两侧不同来源）；
#      另含不可达的 parse-config 零命中（红因若落在别条判据的分母上就是坑 657；名字对不上就是坑 638 的注入没落点）；
#   §6 起点盘 tree196 漂离逐件归因 + 新建 tree197（覆盖账：本批改动件必须逐条在盘，否则"起点未漂"恒真，
#      这是批 189 立的挂账 #179；tree196 现取 59 条，由批 193 收盘固化）。
# 纪律：sha256 前 12（坑 655，且取完验形）；判定行计数现取（坑 648①）；整行锚定 + 单值断言（坑 648②）；
#   判定行模板与抽取尺单源 + 开局往返自校（坑 672，本批 r2 实测坏尺白烧 20 分钟）；归档只建不改（坑 528）；
#   多流比较一律 <(...)（坑 660）且**操作数位上不许放 here-string**、取 rc 必须现断言（坑 691）；
#   C locale 字符类只放 ASCII（坑 664）。
set -u
export LC_ALL=C
[ "$(id -u)" = 0 ] || { echo "FATAL 本腿必须以 root 启动（内部自带 runuser，坑 529）uid=$(id -u)"; exit 1; }
G=${G:-/home/zen/cjtmp/gate}
O=$G/out
EXPECT=${CLOSE197_EXPECT:-/home/zen/cjtmp}
LOG=$O/close197.log
case "$O" in
  "$EXPECT"/*) : ;;
  *) echo "FATAL 落点越界（坑 656）O=$O 不在前缀 $EXPECT 内；沙箱跑请同行前缀赋值 G=… 或 CLOSE197_EXPECT=…"; exit 1 ;;
esac
exec 9>/tmp/close197.lock
flock -n 9 || { echo "FATAL 已有另一条 close197 持锁（坑 435）"; exit 1; }
mkdir -p "$O"; : > "$LOG"
say(){ printf '%s\n' "$*" | tee -a "$LOG"; }
die(){ say "FATAL $*"; exit 1; }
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
RID="c$(date +%Y%m%d%H%M%S)-$$"; echo "$RID" > "$O/close197.rid"
DONE=0
trap 'rc=$?; [ "$DONE" = 1 ] || say "CLOSE197: NEEDS-LOOK rid=$RID（收尾未通过，红因见上方 FATAL 行，坑 561）"' EXIT
REPO=${REPO:-/home/zen/MiaoMeng/miaomeng}
GG=$REPO/tools/refactor-gate/gate
REC=$REPO/tools/refactor-gate/records
GST=$REPO/tools/refactor-gate/stage
VFACEROOT=${VFACEROOT:-/home/zen/MiaoMeng/verify}
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }
BASE=${CLOSE197_BASE:-19b4e6b}
SRC1=src/adapter/outbound/ssh.cj
SRC2=src/transport/ssh/transport.cj      # 本批第二件：seam 改宽 OpenDirectTcpip → Option<net.Conn>
FACE197=$VFACEROOT/src/t_sshsess197.cj
MAIN197=$VFACEROOT/src/main.cj
TUN=$REPO/src/tunnel/tunnel.cj
WANT_TLSHA=${WANT_TLSHA:-581983240380}; WANT_TLINES=${WANT_TLINES:-1337}; WANT_NPUB=${WANT_NPUB:-6}
WANT_LOCK=${WANT_LOCK:-730}; WANT_TLOCK=${WANT_TLOCK:-25}; WANT_LD=${WANT_LD:-0}
SHA185=${SHA185:-aff532c3dbb6}; SHA189=${SHA189:-59634405ec69}; SHA190=${SHA190:-756aa1daa8a8}
SHA195=${SHA195:-63851cb005cf}; SHA196=${SHA196:-5f0768c231d8}
SHA197=${SHA197:-d637fd3fa2b2}           # 197A 面锚（§0 现取撞它，不撞即 miss）
WANT_SSH_SHA=${WANT_SSH_SHA:-dcd49fda299e}; WANT_SSH_LINES=${WANT_SSH_LINES:-250}
WANT_TR_SHA=${WANT_TR_SHA:-20277c90e98b}
WANT197=${WANT197:-20}; WANT_GROUPS=${WANT_GROUPS:-3/4/3/4/3/3}
ORDER_N=${ORDER_N:-9}; TE_N=${TE_N:-8}; TE_SHA_WANT=${TE_SHA_WANT:-c180609b2f4e}
MAN0=${MAN0:-$REC/tree196.manifest}; WANT_MAN0=${WANT_MAN0:-59}
# T0＝本腿起表时刻（§7 用它证"盘上工件在本腿期间没被动过"）。批 192 首跑死在此处：set -u 下 §7 引用
#   T0 而全件从未定义 ⇒ line 327 unbound variable（坑 676b，属"尺没跑就红"的第三形：变量名没接上）。
T0=$(date +%s)
# 全 sha 尺（盘形制用 64 位）：与 hex12 并列而不同用，混用就是把漂离尺改成"宽度不等"（坑 676a）。
fsha(){ sha256sum < "$1" | cut -d' ' -f1; }
# 尾项 #202（坑 677h）：本腿 `export LC_ALL=C` ⇒ `${串:0:N}` 按**字节**切，含中文的诊断串会被切成
#   非法 UTF-8（批 193 实测 art196.log:7 与 rebase196.log:20,22 各一处）。诊断串不进判据，但坏一次
#   就得重跑一轮才能定位 ⇒ 换 awk 字符形，并把它做成**带前提断言的自证腿**（不是静默换写法）：
#   ① 字节形必须真的坏（本机若不按字节切，说明这条尺空转 ⇒ 当场点名，别留假牙）；
#   ② 字符形必须合法且取满 N 个字符。两条都在**任何吃现盘的腿之前**跑（坑 690 的开局序）。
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
# 开局纯文本哨兵（坑 691）：`comm -23 <(...) <<<"$X"` 里 here-string 占的是 stdin 而不是**操作数位**
#   ⇒ comm 只收到一个操作数，报错后什么都不印，下游 `grep -c` 把"没跑"读成 0 ⇒ 判定行里的"未登记 0"是假绿。
#   先跑**正证腿**：同款坏形在本机必须报错，否则这条尺空转（换机器要重问前提，坑 690 同族）。
#   行尾标记 NS-Probe 是给下面扫描器的豁免锚——这一行**故意**写成被检形，不豁免就会自我命中。
if comm -23 <(printf 'a\nb\n') <<<"a" >/dev/null 2>&1; then  # NS-Probe 坑 691 正证腿（故意用被检形）
  die "坑 691 正证腿红：`comm -23 <(...) <<<\"x\"` 在本机 rc=0 ⇒ here-string 当操作数在这台机器上不报错，扫描尺空转（前提不成立，换机器要重问）"
fi
#   尺不能用 grep 正则：`<<<` 既出现在坏形里，也出现在安全形 `<(sort <<<"$(awk)")` 的**括号内**。
#   首版草稿 `grep -nE 'comm [^|;]*<<<'` 两边都错——它漏掉真坏的 step197.sh:455（串里有 `|`，字符类就断了），
#   又误伤四条安全形（close197 自己的 :549/:560/:571 与注释行）⇒ 一把过松又过严的尺会把红记成噪声（坑 638 反形）。
#   现尺 = 逐字符扫括号深度与引号态，只在**与 comm/join/diff 同一层**出现顶层 `<<<` 时命中；
#   ` - ` 出现则放行（`comm -23 - <<<"$x"` 里 stdin 是合法操作数）；整行注释与 NS-Probe 标记行跳过。
SUSE=( step197.sh rebase197.sh close197.sh art197.sh teeth197a.sh order191.sh )
SSRCS=""; SNSCANN_FILES=0
for f in "${SUSE[@]}"; do
  [ -f "$GG/$f" ] || die "坑 691 哨兵缺件 $GG/$f（尺=[ -f ]，坑 536）"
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
                # 顶层 here-string：与最近的命令关键字同层、且该关键字参数里没有裸 `-` ⇒ 占了操作数位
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
NSIX=$(printf '%s\n' "$NSCAN" | sed -nE 's/^ *NSHIT ([^:]+):.*/\1/p' | grep -cE '^(step197|rebase197|close197|art197|teeth197a|order191)\.sh$')
NSCANN=$(printf '%s\n' "$NSCAN" | sed -nE 's/^NSCAN ([0-9]+)$/\1/p' | tail -1)
[ -n "${NSCANN:-}" ] || die "坑 691 扫描器没印出总数行（尺=整行锚定抽 NSCAN）⇒ 该腿没跑，不许记 0（坑 536/648②）"
[ "$NSCANN" = "$(printf '%s\n' "$NSCAN" | grep -c '^  NSHIT ')" ] \
  || die "坑 691 扫描器自相矛盾：总数 $NSCANN ≠ 命中行实计 $(printf '%s\n' "$NSCAN" | grep -c '^  NSHIT ')（坑 648②）"
[ "${NSIX:-0}" = 0 ] || die "本批六件链里有 here-string 占 comm/join/diff 操作数位的形（实测 $NSIX 条）：$(printf '%s\n' "$NSCAN" | grep '^  NSHIT ' | grep -E 'step197|rebase197|close197|art197|teeth197a|order191' | tr '\n' '|')（尺=括号深度+引号态同层判定，坑 691）"
SLEG=$(printf '%s\n' "$NSCAN" | grep '^  NSHIT ' | sed -E 's/^ *NSHIT ([^:]+):.*/\1/' | LC_ALL=C sort -u | tr '\n' ' ')
say "  开局文本哨兵（坑 691）：正证腿 rc≠0 在位｜六件链（点名 $SNSCANN_FILES 件）命中 0｜全 gate 目录残留 $NSCANN 条 [$SLEG]（历史件带病另账，见记录件 §九，本腿不 die）"
FACES0=${FACES0:-$O/faces.pre196.txt}; FACES1=${FACES1:-$O/faces.pre197.txt}
ART_PREV=${ART_PREV:-$O/art196.log}      # 上一批（批 193 沿用腿）工件痕，本腿在它之前跑（坑 649）
ARTSHA_PRE=${ARTSHA_PRE:-e1b6d1592344}   # 批 193 出货态 core（= 批 192 重建件，批 193 未换）
ARTCLI_PRE=${ARTCLI_PRE:-2467ce90adaf}   # 批 193 出货态 cli
LINES_BASE0=${LINES_BASE0:-128090}       # 批 193 收盘的 lines 锚＝本批起点（§0 撞 step197 印的起点值）
WANT_SITE_N=${WANT_SITE_N:-1897}         # 站点条数锚：本批主张位移不改条数（step197 §1c 已钉，本腿复读）
MKMAN=${CLOSE197_MKMAN:-1}
SELF=${CLOSE197_SELFTEST:-0}
case "$SELF" in 0|1) : ;; *) die "CLOSE197_SELFTEST=[$SELF] 只许 0/1（坑 489/659）" ;; esac

# ---- 判定行模板 + 抽取尺：单源，开局先往返自校（坑 672）----
JTMPL='CLOSE197: OK 重链入树已自证（src 2 件 + 新面 1 张）｜改动集现取 %s 件（仓内 %s 件 / 面树归因 %s 件）交付件点名 %s/%s｜step197 反抽 %s 段与现盘再算逐位等值｜三账 %s/%s/%s，tunnel 零动 %s 行 %s｜六面 sha %s/%s/%s/%s/%s + 197A %s｜面↔痕交叉 五臂红集并 %s 条判据名全部在面件、逐臂 %s 撞平 teeth 声明、零命中 parse-config｜order191 锚 %s 臂账实测 %s/%s/%s 牙串 %s 条 %s 台架==仓内对拍 %s 件｜全量三轮 %s/轮 fail=0 且比本批 src 新｜起点盘 tree196 %s 条漂离实测 %s 件＝集内 %s ＋ 例外归因 %s、未登记 0、新盘 tree197 %s 条（%s）｜工件态 %s 三枚 旧锚 %s 新锚 %s'
jbuild(){ printf "$JTMPL" "$@"; }
P0='s/^CLOSE197: OK 重链入树已自证（src 2 件 \+ 新面 1 张）｜改动集现取 ([0-9]+) 件（仓内 ([0-9]+) 件 \/ 面树归因 ([0-9]+) 件）交付件点名 ([0-9]+)\/([0-9]+)｜step197 反抽 ([0-9]+) 段与现盘再算逐位等值｜.*/\1 \2 \3 \4 \5 \6/p'
P1='s/^.*｜三账 ([0-9]+)\/([0-9]+)\/([0-9A-Za-z]+)，tunnel 零动 ([0-9]+) 行 ([0-9a-f]{12})｜.*/\1 \2 \3 \4 \5/p'
P2='s/^.*｜六面 sha ([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12}) \+ 197A ([0-9a-f]{12})｜.*/\1 \2 \3 \4 \5 \6/p'
P3='s/^.*面↔痕交叉 五臂红集并 ([0-9]+) 条判据名全部在面件、逐臂 ([0-9]+\/[0-9]+\/[0-9]+\/[0-9]+\/[0-9]+) 撞平 teeth 声明、零命中 parse-config｜.*/\1 \2/p'
P4='s/^.*｜order191 锚 ([0-9]+) 臂账实测 ([0-9]+)\/([0-9]+)\/([0-9]+) 牙串 ([0-9]+) 条 ([0-9a-f]{12}) 台架==仓内对拍 ([0-9]+) 件｜.*/\1 \2 \3 \4 \5 \6 \7/p'
P5='s/^.*｜全量三轮 ([0-9]+)\/轮 fail=0 且比本批 src 新｜.*/\1/p'
P6='s/^.*｜起点盘 tree196 ([0-9]+) 条漂离实测 ([0-9]+) 件＝集内 ([0-9]+) ＋ 例外归因 ([0-9]+)、未登记 0、新盘 tree197 ([0-9]+) 条（(新建固化|SAME)）｜.*/\1 \2 \3 \4 \5 \6/p'
P7='s/^.*｜工件态 (pre|post) 三枚 旧锚 ([0-9a-f]{8}) 新锚 (未换|[0-9a-f]{8})$/\1 \2 \3/p'
jextract(){ local L=$1
  { sed -nE "$P0" <<<"$L"; sed -nE "$P1" <<<"$L"; sed -nE "$P2" <<<"$L"; sed -nE "$P3" <<<"$L"
    sed -nE "$P4" <<<"$L"; sed -nE "$P5" <<<"$L"; sed -nE "$P6" <<<"$L"; sed -nE "$P7" <<<"$L"; } | tr '\n' ' ' | sed 's/ *$//'
}
# 样板 36 词元＝模板 %s 位数（P0..P7 六+五+六+二+七+一+六+三）：数值槽两两不同值 ⇒
#   任何错位/漏位都会在反抽串上现形（坑 672/648②）；
#   六面 sha 用真锚（形要对得上 [0-9a-f]{12}），RSTR 槽用「a/b/c/d/e」词形，尾三槽按值形枚举。
DJ=(2 3 4 5 6 7 8 9 10 11 581983240380 \
    aff532c3dbb6 59634405ec69 756aa1daa8a8 63851cb005cf 5f0768c231d8 d637fd3fa2b2 \
    12 13/14/15/16/17 18 19 20 21 22 c180609b2f4e 15711 24 25 26 27 28 29 新建固化 post e1b6d159 abcd1234)
[ "$(printf '%s' "$JTMPL" | grep -o '%s' | wc -l)" = "${#DJ[@]}" ] \
  || die "模板 %s 位数实测 $(printf '%s' "$JTMPL" | grep -o '%s' | wc -l) ≠ 样板词元 ${#DJ[@]} ⇒ 判定行会漏位（坑 648②）"
for w in "${DJ[@]}"; do case "$w" in *%*) die "样板词元含百分号（[$w]）⇒ 污染 printf 格式串";; esac; done
GOT=$(jextract "$(jbuild "${DJ[@]}")")
[ "$GOT" = "${DJ[*]}" ] || die "判定行往返自校不过：抽出 [$(cslice "$GOT" 240)] ≠ 样板 [$(cslice "${DJ[*]}" 240)] ⇒ 尺子与文案脱钩，本腿不配开跑（坑 672/648②）"
NSEGD=$(awk -F'｜' '{print NF}' <<<"$(jbuild "${DJ[@]}")")
[ "$NSEGD" = 10 ] || die "样板段数实测 $NSEGD ≠ 10（尺=awk -F'｜' NF）"
say "落点 O=$O LOG=$LOG 前缀=$EXPECT RID=$RID 起点=$BASE 仓=$REPO 面树=$VFACEROOT｜判定行往返自校 ${#DJ[@]} 词元/$NSEGD 段 通过（坑 672）"

# ---- 五臂红集合的现盘尺：§0 用它撞 step197 印的串、§2 用它撞 teeth197a.sh 声明的 WANT_T* ----
#   同一份 .red、两个对照侧（上游腿判定行 / 驱动脚本文本声明），所以不是同源自证（坑 668）。
ARMS_RED='T1 T2 T3 T5 T6'
RSTR=""; NTOT_RED=0
for _a in $ARMS_RED; do
  # 存在性检查必须在**函数调用之外**做：`die` 在 $(…) 里只退子 shell，父进程拿到的是
  # 一句中文错误串，下一句 $((NTOT_RED + _n)) 直接炸成"算术语法错"⇒ 红因被伪装成尺子坏了（批 194 沙箱实测）。
  [ -s "$O/teeth197a.$_a.red" ] || die "缺 $O/teeth197a.$_a.red 或零字节（坑 536）⇒ 臂 $_a 没有读数，红集合尺断了，不许记零红"
  _n=$(grep -c . "$O/teeth197a.$_a.red")
  RSTR="${RSTR:+$RSTR/}$_n"; NTOT_RED=$((NTOT_RED + _n))
done
NUNION=$(for _a in $ARMS_RED; do cat "$O/teeth197a.$_a.red"; done | LC_ALL=C sort -u | grep -c .)
[ "$NUNION" -le "$NTOT_RED" ] || die "红判据并集 $NUNION > 逐臂合计 $NTOT_RED（尺=grep -c × sort -u）⇒ 计数尺坏了（坑 648②）"
NRD="$NUNION"

miss=""
say "== 0) step197 判定行现取复读 + 逐段与本腿再算值撞平 =="
SL=$O/step197.log
[ -s "$SL" ] || die "缺 $SL 或零字节（坑 536）⇒ 入树腿没跑，本腿没有对象"
nAB=$(grep -cE '^STEP197 ABORT' "$SL"); [ "$nAB" = 0 ] || die "step197.log 含 ABORT 痕 $nAB 行 ⇒ 前置未齐就没跑全量，本腿不得替它记绿（坑 499）"
nOKs=$(grep -cE '^STEP197: OK ' "$SL"); [ "$nOKs" = 1 ] || miss="$miss step197 判定行命中 $nOKs ≠ 1（坑 561）"
nNLs=$(grep -cE '^STEP197: NEEDS-LOOK' "$SL"); [ "$nNLs" = 0 ] || miss="$miss step197.log 含 NEEDS-LOOK 兜底痕 $nNLs 行 ⇒ 与判定行并存，作废（坑 561）"
nSelf=$(grep -cE '^\[SELFTEST\]' "$SL"); [ "$nSelf" = 0 ] || miss="$miss step197.log 行首 SELFTEST 标记 $nSelf 行（坑 489/659）"
S0L0=$(sed -nE 's/^落点 O=([^ ]+) .*/\1/p' "$SL" | head -1)
[ "$S0L0" = "$O" ] || die "step197.log 落点 [$S0L0] ≠ 本腿 \$O [$O]（尺=整行锚定 + 等值）⇒ 沙箱痕不作正式证据（坑 656/660）"
SJ=$(grep -m1 '^STEP197: OK ' "$SL")
NSEGJ=$(awk -F'｜' '{print NF}' <<<"$SJ"); chknum NSEGJ "$NSEGJ"
# 段数尺换钉（批 192 实测）：旧写法拿**本腿**模板段数（10）去量 **step197** 的段数（9）——两条腿的
#   判定行本来就该有各自的段数，这是伪耦合，且它把"上游腿文案改了"误报成"段锚不同源"（红因在尺，坑 676c）。
#   新尺钉 step197 **自己首行的往返自校串**（它声明"段数 A/B"）：A==B 证它自校自洽，NSEGJ==A 证它的
#   判定行与它自己的模板同形；出处是 step197.log，与本腿模板无关，且属"更早的冻结出处"（坑 668）。
SELT=$(sed -nE 's/.*（段数 ([0-9]+)\/([0-9]+)、.*/\1 \2/p' "$SL" | head -1)
[ -n "$SELT" ] || die "step197.log 里抽不出自校声明的「段数 A/B」（尺=sed 行内锚，首行实测 [$(head -1 "$SL" | cut -c1-70)]）⇒ 上游腿的自校串形变了，先怀疑尺（坑 653）"
read -r SA SB <<<"$SELT"
[ "$SA" = "$SB" ] || die "step197 自校声明段数 $SA/$SB 两侧不等（尺=同一行反向抽取）⇒ 它自己的段锚就不自洽（坑 648②）"
[ "$NSEGJ" = "$SA" ] || die "step197 判定行实测段数 $NSEGJ ≠ 它自校声明的 $SA（出处=step197.log 首行与判定行两处，非本腿模板）⇒ 上游腿判定行与模板脱钩（坑 646）"
# 本腿自己再算一遍 step197 的四把尺（日志的数只有被独立复算才有意义，坑 668）
LOCK_GOT=$(grep -rn --include='*.cj' -o '\.lock()' "$REPO/src" | wc -l)
TLOCK_GOT=$(grep -o '\.lock()' "$TUN" | wc -l)
TLINES_GOT=$(wc -l < "$TUN"); TSHA_GOT=$(hex12 "$TUN") || die "tunnel.cj sha12 取形失败"
LD_GOT=$(python3 -c "import json;print(json.load(open('$O/facts.197.json'))['lockdial_total'])" 2>/dev/null)
[ -n "${LD_GOT:-}" ] || die "从 $O/facts.197.json 取不出 lockdial_total ⇒ §0 的复算断了（坑 536）"
[ "$LD_GOT" = "$WANT_LD" ] || miss="$miss facts.197 的 lockdial_total=$LD_GOT ≠ 锚 $WANT_LD（站点账基线 0，新增即红）"
NPUB_GOT=$(grep -c '^[[:space:]]*publishSnapshot(snap)$' "$TUN")
SHA197_GOT=$(hex12 "$FACE197") || die "197A sha12 取形失败"
N_STATIC=$(grep 'check("ssh197/' "$FACE197" | grep -vc 'parse-config')
# 六面尺在本腿**独立复算**（step197 也印五面+新面，但拿日志自比不算证据，坑 668）
FACE_GOT=(); FNMISS=""
for pair in "t_realnest185.cj:$SHA185" "t_matchlock189.cj:$SHA189" "t_snapshot190.cj:$SHA190" "t_delay195.cj:$SHA195" "t_sshsess196.cj:$SHA196"; do
  fn=${pair%%:*}; want=${pair##*:}
  fp=$(find "$VFACEROOT/src" -name "$fn" | head -1)
  [ -n "$fp" ] && [ -s "$fp" ] || { FNMISS="$FNMISS $fn"; continue; }
  g=$(hex12 "$fp"); [ "$g" = "$want" ] || miss="$miss 旧面 $fn sha $g ≠ 锚 $want ⇒ 本批主张旧面零字节"
  FACE_GOT+=("$g")
done
[ "${#FACE_GOT[@]}" = 5 ] || die "旧面复算只凑出 ${#FACE_GOT[@]} 张（缺$FNMISS）⇒「sha 不换」这条没有被测对象（坑 536）"
[ "$SHA197_GOT" = "$SHA197" ] || miss="$miss 197A 现盘 $SHA197_GOT ≠ 本批锚 $SHA197 ⇒ 面件在入树腿之后被改形（坑 631）"
# 分组尺与 teeth/step197 同口径（坑 640）：按判据名前缀 grep -c，六组合计必须等于执行态条数
G0N=$(grep -c 'check("ssh197/premise-' "$FACE197"); G1N=$(grep -cE 'check\("ssh197/(ctrl|ok)-' "$FACE197")
G2N=$(grep -c 'check("ssh197/rebuild-' "$FACE197"); G3N=$(grep -c 'check("ssh197/conc-' "$FACE197")
G4N=$(grep -c 'check("ssh197/order-' "$FACE197");  G5N=$(grep -c 'check("ssh197/close-' "$FACE197")
GRP_GOT="$G0N/$G1N/$G2N/$G3N/$G4N/$G5N"
[ "$GRP_GOT" = "$WANT_GROUPS" ] || miss="$miss 分组尺实测 $GRP_GOT ≠ 锚 $WANT_GROUPS（尺=面件按组前缀 grep -c）"
[ $((G0N + G1N + G2N + G3N + G4N + G5N)) = "$N_STATIC" ] \
  || miss="$miss 六组合计 $((G0N + G1N + G2N + G3N + G4N + G5N)) ≠ 执行态判据 $N_STATIC ⇒ 分组尺漏件（假尺）"
F197_LINES=$(wc -l < "$FACE197")
# lines 尺独立复算（与 baseline 的 lines 键同口径：src 下全部 .cj 拼接计数）
LINES_GOT=$(find "$REPO/src" -name '*.cj' -print0 | xargs -0 cat | wc -l)
SJLINE=$(printf '%s\n' "$SJ")
# 每把抽取尺**捕获组 ≤9**：sed 的替换段只认 \1..\9，第 10 组起被静默当字面量（坑 669，本批 step197 §5b
#   的 P8 实测踩过 ⇒ 这里同一族不再叠第二遍）。段与段之间用独立 sed，最后按判定行序拼。
J0=$(sed -nE 's/^STEP197: OK 改动集现取 ([0-9]+) 件（src 恰 ([0-9]+) 件，提交界 ([0-9a-f]{7})／未提交在算）｜.*/\1 \2 \3/p' <<<"$SJLINE" | tail -1)
J0B=$(sed -nE 's/^.*｜src 归因 ([A-Za-z0-9_./-]+) \+([0-9]+)\/-([0-9]+) 与 ([A-Za-z0-9_./-]+) \+([0-9]+)\/-([0-9]+) 净额 ([0-9]+) 且 lines ([0-9]+)->([0-9]+)｜.*/\1 \2 \3 \4 \5 \6 \7 \8 \9/p' <<<"$SJLINE" | tail -1)
J1=$(sed -nE 's/^.*｜基线漂键实测 ([0-9]+) 条（([A-Za-z0-9_,]+)）各自带归因（站点位移 ([0-9]+) 条逐件恒 \+([0-9]+\/[0-9]+)、条数 ([0-9]+) 不变）｜.*/\1 \2 \3 \4 \5/p' <<<"$SJLINE" | tail -1)
J2=$(sed -nE 's/^.*｜三账 ([0-9]+)\/([0-9]+)\/([0-9A-Za-z]+) 零动｜.*/\1 \2 \3/p' <<<"$SJLINE" | tail -1)
J3=$(sed -nE 's/^.*｜五面 sha 不换 ([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})｜.*/\1 \2 \3 \4 \5/p' <<<"$SJLINE" | tail -1)
J4=$(sed -nE 's/^.*｜新面 197A ([0-9a-f]{12}) 执行态 ([0-9]+) 条 分组 ([0-9]+\/[0-9]+\/[0-9]+\/[0-9]+\/[0-9]+\/[0-9]+) 行数 ([0-9]+)｜.*/\1 \2 \3 \4/p' <<<"$SJLINE" | tail -1)
J5=$(sed -nE 's/^.*｜order191 锚 ([0-9]+) 臂 实测 ([0-9]+)\/([0-9]+)\/([0-9]+) 两侧同字节 牙串 ([0-9]+) 条 ([0-9a-f]{12})｜.*/\1 \2 \3 \4 \5 \6/p' <<<"$SJLINE" | tail -1)
J6=$(sed -nE 's/^.*｜teeth197a ([0-9]+) 臂 红条数 ([0-9]+)\/([0-9]+)\/([0-9]+)\/([0-9]+)\/([0-9]+) 诱饵臂红条 ([0-9]+).*/\1 \2 \3 \4 \5 \6 \7/p' <<<"$SJLINE" | tail -1)
J6B=$(sed -nE 's/^.*互异 ([0-9]+)\/([0-9]+) 还原 ssh=([0-9a-f]{12}) transport=([0-9a-f]{12}) 撞现盘｜.*/\1 \2 \3 \4/p' <<<"$SJLINE" | tail -1)
J7=$(sed -nE 's/^.*｜工件起点未换 ([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})｜.*/\1 \2 \3/p' <<<"$SJLINE" | tail -1)
J8=$(sed -nE 's/^.*｜全量三轮 pass=([0-9]+)\/轮 fail=0（基数 ([0-9]+)\+净增 ([0-9]+)）$/\1 \2 \3/p' <<<"$SJLINE" | tail -1)
for v in J0 J0B J1 J2 J3 J4 J5 J6 J6B J7 J8; do
  [ "$(printf '%s\n' "${!v}" | grep -c .)" = 1 ] || die "step197 判定行抽取 $v 命中 $(printf '%s\n' "${!v}" | grep -c .) 行 ≠ 1（尺=整行锚定 sed -nE）⇒ 抽取式与实印形状脱钩（坑 648②/653）"
done
# 每段还要数词元：只断"恰一行"而少捕一槽时，read 会把尾部变量留空，后面 ${x:-?} 只是印个问号（坑 638 的静默没落点形）
for pair in "J0:3" "J0B:9" "J1:5" "J2:3" "J3:5" "J4:4" "J5:6" "J6:7" "J6B:4" "J7:3" "J8:3"; do
  _v=${pair%%:*}; _want=${pair##*:}; _got=$(printf '%s\n' "${!_v}" | wc -w)
  [ "$_got" = "$_want" ] || die "step197 判定行抽取 ${_v} 词元实测 ${_got} ≠ 声明 ${_want}（尺=wc -w）⇒ 抽取式少捕或文案改了形（坑 646/692）：[${!_v}]"
done
read -r x0NCHG x0SRC x0HEAD <<<"$J0"
read -r xS1 xA1 xD1 xS2 xA2 xD2 xNET xLOLD xLNEW <<<"$J0B"
read -r xKEYN xKEYCSV xSHIFT xSHFNET xSITEN <<<"$J1"
read -r xLOCK xTLOCK xLD <<<"$J2"
read -r x185 x189 x190 x195 x196 <<<"$J3"
read -r x197 xN197 xGRP xF197L <<<"$J4"
read -r xOANCH xON2 xOP2 xOF2 xTEN2 xTESH2 <<<"$J5"
read -r xjNA xjT1 xjT2 xjT3 xjT5 xjT6 xjZ4 <<<"$J6"
read -r xjU xjRD xjP xjT <<<"$J6B"
read -r xAC xAL xAW <<<"$J7"
read -r xFULL xBASEF xPLUS <<<"$J8"
# ---- 撞平项逐条现取（RECS 由本腿自己 append，条数进判定行时取 ${#RECS[@]} 而不是写死，坑 648①）----
RECS=()
rec(){ RECS+=("$1"); }
# 漂键集↔并账集对撞：step197 印的是**原值漂动**键集（含 head 回显键，TODO-M1 未拍板故不并账），
# 本腿 §8 钉的是**并账变化键**集（豁免 head）。两把尺只差 head 这一条才互相印证；
# 只读 xKEYN/xKEYCSV 而不撞（批 194 首形）＝把抽到的值丢在地上，抽取式坏了也不红（坑 638/661）。
KS197=$(printf '%s\n' "${xKEYCSV:-}" | tr ',' '\n' | grep -vxE 'head|lex_stripped_files|lex_removed_ranges' | LC_ALL=C sort | paste -sd, -)
KSDBG=$(printf '%s\n' "${WANT_CHG_KEYS:-array_index_writes_sites,fqn_vector_verify_coverage,lines}" | tr ',' '\n' | LC_ALL=C sort | paste -sd, -)
[ -n "$KSDBG" ] || die "本腿并账归因清单 [$WANT_CHG_KEYS] 抽形后为空（尺=tr/sort/paste）⇒ 归因侧没落点（坑 536）"
[ "$KS197" = "$KSDBG" ] && rec key_set \
  || miss="$miss step197 印的漂键集 [${xKEYCSV:-空}] 剥豁免键后 = [$KS197] ≠ 本腿并账归因 [$KSDBG]（尺=两侧同法 tr/sort/paste）⇒ 有一侧写死（坑 661/636）"
[ "${xKEYN:-}" = "$(printf '%s\n' "${xKEYCSV:-}" | tr ',' '\n' | grep -c .)" ] && rec key_count \
  || miss="$miss step197 印漂键条数 ${xKEYN:-空} ≠ 它自己印的键名串实计 $(printf '%s\n' "${xKEYCSV:-}" | tr ',' '\n' | grep -c .)（[$xKEYCSV]）⇒ 判定行内部自相矛盾（坑 648①）"
[ "${xLOCK:-}" = "$LOCK_GOT" ] && rec lock_total \
  || miss="$miss step197 印 lock_total=${xLOCK:-空} 而本腿再算 $LOCK_GOT（尺=grep -rn --include='*.cj' -o '.lock()'）⇒ 两把尺不同源"
[ "${xTLOCK:-}" = "$TLOCK_GOT" ] && rec tunnel_lock \
  || miss="$miss step197 印 tunnel.lock=${xTLOCK:-空} 而本腿再算 $TLOCK_GOT"
[ "${xLD:-}" = "$WANT_LD" ] && rec lockdial \
  || miss="$miss step197 印 lockdial=${xLD:-空} ≠ 锚 $WANT_LD（站点账基线 0，新增即红）"
[ "${x197:-}" = "$SHA197_GOT" ] && rec face197_sha \
  || miss="$miss step197 印 197A sha=${x197:-空} 而本腿再算 $SHA197_GOT ⇒ 面在入树腿之后又改过（坑 631）"
[ "${xN197:-}" = "$N_STATIC" ] && rec face197_count \
  || miss="$miss step197 印 197A 执行态 ${xN197:-空} 条而面文件实计 $N_STATIC"
[ "${xGRP:-}" = "$GRP_GOT" ] && rec face197_groups \
  || miss="$miss step197 印分组 ${xGRP:-空} ≠ 本腿按前缀再算 $GRP_GOT（尺=grep -c 组前缀）"
[ "${xS1:-}" = "$SRC1" ] && [ "${xS2:-}" = "$SRC2" ] && rec src_pair \
  || miss="$miss step197 印的 src 两件 [${xS1:-?}] [${xS2:-?}] ≠ 本批锚 [$SRC1] [$SRC2]（尺=判定行第二段两槽）"
[ "$(( ${xA1:-0} - ${xD1:-0} + ${xA2:-0} - ${xD2:-0} ))" = "${xNET:-x}" ] && rec net_identity \
  || miss="$miss step197 净额自相矛盾：(${xA1:-?}-${xD1:-?})+(${xA2:-?}-${xD2:-?}) ≠ ${xNET:-?}（坑 662）"
[ "${xLOLD:-}" = "$LINES_BASE0" ] && [ "${xLNEW:-}" = "$LINES_GOT" ] && rec lines_pair \
  || miss="$miss step197 印 lines ${xLOLD:-?}->${xLNEW:-?} ≠ 起点 $LINES_BASE0 / 现盘再算 $LINES_GOT（尺=find+cat+wc）"
[ "$(( ${xLOLD:-0} + ${xNET:-0} ))" = "${xLNEW:-0}" ] && rec lines_net \
  || miss="$miss lines 归因断：${xLOLD:-?} + 净 ${xNET:-?} ≠ ${xLNEW:-?}（坑 637/662）"
if [ "${x185:-}" = "${FACE_GOT[0]}" ] && [ "${x189:-}" = "${FACE_GOT[1]}" ] \
   && [ "${x190:-}" = "${FACE_GOT[2]}" ] && [ "${x195:-}" = "${FACE_GOT[3]}" ] \
   && [ "${x196:-}" = "${FACE_GOT[4]}" ]; then rec five_faces; else miss="$miss step197 印的五面 sha [${x185:-?}/${x189:-?}/${x190:-?}/${x195:-?}/${x196:-?}] ≠ 本腿再算 [${FACE_GOT[*]}]"; fi
[ "$((xBASEF + xPLUS))" = "$xFULL" ] && rec full_identity \
  || miss="$miss step197 全量恒等式断：${xBASEF:-?} + ${xPLUS:-?} ≠ ${xFULL:-?}（坑 662）"
[ "${xPLUS:-}" = "$N_STATIC" ] && rec full_plus_face \
  || miss="$miss step197 净增 ${xPLUS:-空} ≠ 197A 执行态判据 $N_STATIC ⇒ 全量涨了但不是这张面涨的（坑 648①）"
# 槽名必须与 §0 的 `read -r x0NCHG x0SRC x0HEAD <<<"$J0"` 逐字一致：写成 ${xHEAD:-} 时 set -u 不报错
#   （`:-` 自己就是把"没这个变量"变成"空串"的默认值），于是这条永远拿空串去比 short7 ⇒ 当批永红，
#   而红因看着像"两条腿量了不同历史"（批 194 实测：rec 调用点 24 处、RECS 只 23 把，缺的正是这条）。
[ "${x0HEAD:-}" = "$(git -C "$REPO" rev-parse --short=7 "$BASE")" ] && rec commit_bound \
  || miss="$miss step197 印的提交界 ${x0HEAD:-空} ≠ 起点 $BASE 的 short7 $(git -C "$REPO" rev-parse --short=7 "$BASE")（尺=git rev-parse）⇒ 两条腿量的不是同一段历史"
[ "${xSITEN:-}" = "$WANT_SITE_N" ] && rec site_total \
  || miss="$miss step197 印站点条数 ${xSITEN:-空} ≠ 锚 $WANT_SITE_N（本批主张条数不变）"
# 段 2 的 numstat ↔ 段 3 的位移净额对：这是判定行**内部两段主张**的对撞（不是同槽自比，坑 668 不管这个形）。
#   旧文案写成"位移 12 条恒 +13"就是把总位移与单件净额并置成假等式（坑 662），改形成"逐件恒 +6/13"后必须有人钉住它。
[ "${xSHFNET:-}" = "$(( ${xA1:-0} - ${xD1:-0} ))/$(( ${xA2:-0} - ${xD2:-0} ))" ] && rec shift_net_pair \
  || miss="$miss step197 印位移净额对 [${xSHFNET:-空}] ≠ 同一条判定行段 2 的 numstat 净增 $(( ${xA1:-0} - ${xD1:-0} ))/$(( ${xA2:-0} - ${xD2:-0} ))（[${xA1:-?}/${xD1:-?}]、[${xA2:-?}/${xD2:-?}]）⇒ 两段文案互相打脸（坑 662/692）"
[ "${xSHIFT:-0}" -gt 0 ] && [ "${xSHIFT:-0}" -lt "${xSITEN:-0}" ] && rec shift_bounds \
  || miss="$miss step197 印位移条数 ${xSHIFT:-空} 不在 (0, ${xSITEN:-空}) 开区间内 ⇒ 要么没位移（尺子没落点，坑 638）要么条数被整树替换（坑 648②）"
# 现盘两件 sha：§0 与 §3 都要用，故只在这里取一次（坑 662 的跨节变量：定义点唯一、消费点各自断言）
NOW_SSH=$(hex12 "$REPO/$SRC1") || die "现盘 ssh.cj sha12 取形失败"
NOW_TR=$(hex12 "$REPO/$SRC2") || die "现盘 transport.cj sha12 取形失败"
[ "${xjNA:-}" = 6 ] && [ "$xjT1/$xjT2/$xjT3/$xjT5/$xjT6" = "$RSTR" ] && rec teeth_reds \
  || miss="$miss step197 印 teeth 臂 ${xjNA:-?} 红条数 ${xjT1:-?}/${xjT2:-?}/${xjT3:-?}/${xjT5:-?}/${xjT6:-?} ≠ 本腿从同名 .red 现取的 $RSTR（尺=grep -c）"
# 诱饵臂那一槽也要撞现盘：不撞的话"零红"由 step197 说了算，本腿的 DZ 只是另一份平行主张（坑 668）
[ -e "$O/teeth197a.T4.red" ] || die "缺 $O/teeth197a.T4.red（诱饵臂读数件，坑 536）⇒ 槽没有被测件，等值断言会拿空撞空"
Z4G=0; [ -s "$O/teeth197a.T4.red" ] && Z4G=$(grep -c . "$O/teeth197a.T4.red")
[ "${xjZ4:-x}" = "$Z4G" ] && rec teeth_decoy \
  || miss="$miss step197 印诱饵臂红条 ${xjZ4:-缺槽} ≠ 本腿从 T4.red 现取 $Z4G（尺=grep -c .）⇒ 判定行替臂说话（坑 662/692）"
[ "${xjP:-}" = "$NOW_SSH" ] && [ "${xjT:-}" = "$NOW_TR" ] && rec restore_pair \
  || miss="$miss step197 印的还原态 sha ssh=${xjP:-?} transport=${xjT:-?} ≠ 本腿现盘 $NOW_SSH/$NOW_TR ⇒ 反证腿带着注入痕进了后续腿（坑 561）"
[ "${xAC:-}" = "$ARTSHA_PRE" ] && [ "${xAL:-}" = "$ARTCLI_PRE" ] && rec art_anchor \
  || miss="$miss step197 印的工件起点 ${xAC:-?}/${xAL:-?} ≠ 上一批痕 $ARTSHA_PRE/$ARTCLI_PRE ⇒ 入树腿与本腿量的不是同一份出货态（坑 651）"
# order191 段：step197 首槽现在是**独立出处**（锚 $ORDER_N），第二槽才是日志实测 ⇒ 两槽可以不相等，
#   故这里只钉"锚撞本腿锚 + 实测三数自洽"；"锚==实测"那条放到 §4 现盘尺之后再撞（那时才有本腿自己的 ON）。
[ "${xOANCH:-}" = "$ORDER_N" ] && [ "$(( ${xOP2:-0} + ${xOF2:-0} ))" = "${xON2:-0}" ] && [ "${xOF2:-0}" = 0 ] \
  && rec order_account \
  || miss="$miss step197 印的 order191 段 [${xOANCH:-?} 臂 / 实测 ${xON2:-?}/${xOP2:-?}/${xOF2:-?}] 不合：锚须撞 $ORDER_N、通过+失败须等于臂数、失败须 0（坑 690/662）"
NRECAL=${#RECS[@]}
say "  step197 现盘账（本腿再算）：判定行 1 条 / $NSEGJ 段｜撞平项 ${NRECAL} 把（${RECS[*]}）｜改动集 ${x0NCHG:-?} 件 src ${x0SRC:-?} 件 提交界 ${x0HEAD:-?}"


say "== 1) 改动集双尺（仓内 git ∪ 面树时间尺）+ 交付件点名 + dirty 键印证 =="
git -C "$REPO" cat-file -e "$BASE^{commit}" 2>/dev/null || die "起点 $BASE 不存在（坑 646）"
CHG_R=$( { git -C "$REPO" diff --name-only "$BASE"..HEAD; git -C "$REPO" diff --name-only HEAD
           git -C "$REPO" status --porcelain | sed -E 's/^.{3}//; s/.* -> //'; } | sed '/^$/d' | LC_ALL=C sort -u )
NR=$(printf '%s\n' "$CHG_R" | grep -c .); [ "$NR" -gt 0 ] || die "仓内改动集实测 0 件（尺=git diff/status 并集）⇒ 本批没落盘"
NUNTRACK=$(git -C "$REPO" status --porcelain | grep -c '^??')
DIRTYKEY=$(python3 -c "import json;print(json.load(open('$O/baseline.json'))['dirty'])" 2>/dev/null)
[ -n "${DIRTYKEY:-}" ] || miss="$miss 基线里没有 dirty 键（坑 661 要求它作为环境快照键存在并回显）"
[ "$DIRTYKEY" != 0 ] || miss="$miss 基线 dirty=$DIRTYKEY 而仓内未跟踪实测 $NUNTRACK 件 ⇒ 环境快照键与真盘不一致，回显会撒谎（坑 661 的印证腿）"
FT0=$(git -C "$REPO" log -1 --format=%ct "$BASE")
CHG_V=$(find "$VFACEROOT/src" -name '*.cj' -newermt "@$FT0" | LC_ALL=C sort)
NV=$(printf '%s\n' "$CHG_V" | grep -c .); [ "$NV" -gt 0 ] || miss="$miss 面树时间尺漂动 0 件（尺=find -newermt @$FT0）⇒ 本批新增了面件，0 说明尺坏了（假白名单，坑 638）"
VF_DEL=( "src/main.cj" "src/t_sshsess197.cj" )
HITV=0; VNM=""
for rel in "${VF_DEL[@]}"; do grep -qxF "$VFACEROOT/$rel" <<<"$CHG_V" && HITV=$((HITV+1)) || VNM="$VNM $rel"; done
[ "$HITV" = "${#VF_DEL[@]}" ] || miss="$miss 面树归因清单有件未被时间尺抓到：$VNM（命中 $HITV/${#VF_DEL[@]}）"
# 交付件点名表：本批改动的 src 两件 + 五件链腿 + 工单 + 记录件（order191.sh 本批**没动**，
#   所以它不在点名表里——批 192 那版把它列进来是因为那批真的改了守卫；照抄会把"没改"读成"缺点名"）。
DELIV=( "$SRC1" "$SRC2"
        tools/refactor-gate/gate/step197.sh tools/refactor-gate/gate/rebase197.sh
        tools/refactor-gate/gate/close197.sh tools/refactor-gate/gate/art197.sh
        tools/refactor-gate/gate/teeth197a.sh
        tools/refactor-gate/stage/SSH-197.md
        tools/refactor-gate/records/SSHSESS-197-176.md )
NDELIV=0; DMISS=""
for f in "${DELIV[@]}"; do
  NDELIV=$((NDELIV+1)); grep -qxF "$f" <<<"$CHG_R" || DMISS="$DMISS $f"
done
[ -z "$DMISS" ] || miss="$miss 交付件在改动集里缺点名：$DMISS（尺=grep -qxF 整行于 git 并集，点名 $NDELIV/${#DELIV[@]} 件）"
[ "$NDELIV" = "${#DELIV[@]}" ] || die "点名循环走了 $NDELIV 轮 ≠ 清单 ${#DELIV[@]} 件（坑 648②）"
# 判定行第 1 槽是**并集**件数（仓内侧 ∪ 面树侧），两侧路径空间不相交 ⇒ 恒等式可以直接钉死；
#   旧版这里把 NR 抄了两遍（"改动集现取 11 件（仓内 11 件"），那条槽从来没在量并集（坑 662 的假话形）。
NTOT=$((NR + NV))
[ "$( { printf '%s\n' "$CHG_R"; printf '%s\n' "$CHG_V" | sed "s#^$VFACEROOT/##"; } | LC_ALL=C sort -u | grep -c . )" = "$NTOT" ] \
  || miss="$miss 并集件数 $NTOT ≠ 去重实测（尺=仓内 ∪ 面树剥前缀后 sort -u）⇒ 两侧有同名件，判定行的加法会撒谎"
NCHAIN=$(( $(printf '%s\n' "$CHG_R" | grep -c '^tools/refactor-gate/') + 0 ))
say "  双尺现取：仓内 $NR 件（未跟踪 $NUNTRACK，基线 dirty=$DIRTYKEY 非零印证通过）／面树归因 $NV 件（清单 ${#VF_DEL[@]} 件逐条命中 $HITV）｜并集 $NTOT 件＝$NR+$NV 去重复算通过｜交付件点名 $NDELIV/${#DELIV[@]} 齐"

say "== 2) 面↔痕交叉（五臂红集：判据名必须真实在面件里、逐臂条数必须撞平 teeth 脚本的声明）=="
# 声明侧从**驱动脚本文本**现取（坑 651：固化串只在写它的那一批有效；这里读的不是上一轮日志）。
DECL=""; DECLN=0
for a in $ARMS_RED; do
  # 声明侧有两式（批 194 实测）：T5/T6 走 `${WANT_Tx:-N}` 的可覆盖口，T1/T2/T3 是**裸赋值硬锚**
  #   （臂形一改就必须同步本件，故意不留覆盖口）。首版尺只认前一式 ⇒ 三条臂当场 die，
  #   红因在尺不在树（坑 653：探针字面形过窄）。改两式后另加一条"同名行唯一"的闸，
  #   否则 head -1 会把第二行的冲突声明悄悄遮掉（坑 648②）。
  #   括号一律走字符类 [$][{][}]：双引号里 `\\\{` 折叠成 `\{`、`\\\}` 折叠成 `\\}`（printf 回显实测），
  #   后者要匹配一个字面反斜杠 ⇒ 首版那式**对两式都不命中**，全靠 die 兜住才没被读成"声明为 0"（坑 669 转义族）。
  nwant=$(sed -nE "s|^WANT_$a=.*|x|p" "$GG/teeth197a.sh" | grep -c .)
  [ "$nwant" = 1 ] || die "WANT_$a 在 $GG/teeth197a.sh 里实测 $nwant 行 ≠ 1（尺=行首锚计数）⇒ 声明自相矛盾，抽取只能取首行（坑 648②）"
  d=$(sed -nE "s|^WANT_$a=[\$][{]WANT_$a:-([0-9]+)[}].*|\1|p" "$GG/teeth197a.sh" | head -1)
  [ -n "$d" ] || d=$(sed -nE "s|^WANT_$a=([0-9]+)[[:space:]]*\$|\1|p" "$GG/teeth197a.sh" | head -1)
  [ -n "$d" ] || die "从 $GG/teeth197a.sh 抽不出 WANT_$a 的字面预期（尺=两式：\${WANT_$a:-N} 或裸 WANT_$a=N）⇒ 声明侧断了，撞平无从谈起（坑 536/653）"
  chknum "WANT_$a" "$d"
  DECL="${DECL:+$DECL/}$d"; DECLN=$((DECLN + 1))
done
[ "$DECLN" = "$(printf '%s\n' $ARMS_RED | grep -c .)" ] || die "声明侧走了 $DECLN 轮 ≠ 红臂清单 $(printf '%s\n' $ARMS_RED | grep -c .) 条（坑 648②）"
[ "$DECL" = "$RSTR" ] || miss="$miss 逐臂红条数现取 $RSTR ≠ teeth 脚本声明 $DECL（尺=同名 .red 的 grep -c × WANT_T* 的 sed 抽取，两侧不同源）⇒ 红集合形状变了，先归因再入库（坑 685）"
BADN=0; NPC=0; NMN=0
for a in $ARMS_RED; do
  while read -r nm; do
    [ -n "$nm" ] || continue
    NMN=$((NMN + 1))
    grep -qF "check(\"$nm\"" "$FACE197" || BADN=$((BADN + 1))
    case "$nm" in *parse-config*) NPC=$((NPC + 1)) ;; esac
  done < "$O/teeth197a.$a.red"
done
[ "$NMN" = "$NTOT_RED" ] || die "红判据逐条走了 $NMN 条 ≠ 逐臂合计 $NTOT_RED（尺=同一批 .red 的两次计数）⇒ 循环漏件（坑 648②）"
[ "$BADN" = 0 ] || miss="$miss 五臂红集合里有 $BADN 条判据名在 197A 面件里找不到（尺=逐条 grep -qF check(\"名\")）⇒ 红因不在被测面上（坑 638/657）"
[ "$NPC" = 0 ] || miss="$miss 红集合含不可达的 parse-config 守卫腿 $NPC 条 ⇒ 恒等式基数会把面判成畸形（面侧早退腿不入分母）"
# 两两互异：若某两臂红集完全相同，那条"改坏 A"与"改坏 B"就退化成同一条主张（面没牙的第二形）。
NP=0; NSAME=0; DUPS=""
for a in $ARMS_RED; do for b in $ARMS_RED; do
  [ "$a" \< "$b" ] || continue
  NP=$((NP + 1))
  if [ -z "$(diff <(LC_ALL=C sort "$O/teeth197a.$a.red") <(LC_ALL=C sort "$O/teeth197a.$b.red"))" ]; then
    NSAME=$((NSAME + 1)); DUPS="$DUPS $a=$b"
  fi
done; done
NA_RD=$(printf '%s\n' $ARMS_RED | grep -c .)
[ "$NP" = $(( NA_RD * (NA_RD - 1) / 2 )) ] || die "互异配对数 $NP ≠ ${NA_RD} 臂的组合数（尺=双重循环实测）⇒ 臂清单里有重名（坑 648②）"
[ "$NSAME" = 0 ] || miss="$miss 有 $NSAME 对臂的红集合完全相同（$DUPS）⇒ 两条反证腿在测同一条主张，其中一条是空腿"
# 诱饵臂必须零红（T4）：这条与上面相反——它证明"哨兵不是见改动就红"。
[ -s "$O/teeth197a.T4.red" ] || die "缺 $O/teeth197a.T4.red（诱饵臂读数，坑 536）⇒ 零红是测出来的还是没跑出来，分不开"
DZ=$(grep -c . "$O/teeth197a.T4.red")
[ "$DZ" = 0 ] || miss="$miss 诱饵臂 T4（只加注释）红 $DZ 条 ⇒ 判据对非行为改动过敏，整条反证腿的读数作废"
say "  面↔痕交叉：并集 $NRD 条 / 逐臂合计 $NTOT_RED 条（$RSTR 撞平声明 $DECL）｜逐条在面件命中，对不上 $BADN 条、parse-config $NPC 条、诱饵臂红 $DZ 条、互异配对 $NP 对里相同 $NSAME 对"

say "== 3) teeth197a 现盘（与 step197 §4 同尺但独立读，不互抄）=="
TL=$O/teeth197a.log
[ -s "$TL" ] || die "缺 $TL（坑 536）"
[ "$(sed -nE 's/^落点 O=([^ ]+) .*/\1/p' "$TL" | head -1)" = "$O" ] || miss="$miss teeth197a.log 落点与本腿 \$O 不等（坑 656）"
[ "$(grep -cE '^TEETH197A: OK ' "$TL")" = 1 ] || miss="$miss teeth 判定行不是恰 1 条（坑 561）"
[ "$(grep -cE '^TEETH197A: NEEDS-LOOK' "$TL")" = 0 ] || miss="$miss teeth 含 NEEDS-LOOK 兜底痕 ⇒ 作废（坑 561）"
[ "$(grep -cE '^\[RESTORE\] FATAL' "$TL")" = 0 ] || miss="$miss teeth 含 [RESTORE] FATAL ⇒ 还原自证本身红着（坑 655）"
NTARM=$(sed -nE "s/^ARMS='([^']*)'/\1/p" "$GG/teeth197a.sh" | tr ' ' '\n' | grep -c .)
NTK=$(ls "$O"/teeth197a.T*.ok 2>/dev/null | wc -l | tr -d ' ')
[ "$NTK" = "$NTARM" ] || miss="$miss teeth 合格标记 $NTK ≠ 驱动臂数 $NTARM（尺=ls 计数 × 臂表实测）⇒ 有臂没走完"
[ "$NTARM" = 6 ] || miss="$miss teeth 臂表实测 $NTARM ≠ 6（工单 SSH-197 §9b 六臂：T1/T2/T3/T5/T6 红臂 + T4 诱饵）⇒ 尺子数不出臂（坑 646）"
RS=$(sed -nE 's/^\[RESTORE\] sha12 ssh=([0-9a-f]{12}) face197=([0-9a-f]{12})（.*/\1 \2/p' "$TL" | tail -1)
read -r rsp rsf <<<"${RS:-NONE NONE}"
chkhex rsp "$rsp"; chkhex rsf "$rsf"
[ "$rsp" = "$NOW_SSH" ] || miss="$miss teeth 还原后 ssh=$rsp ≠ 本腿现盘 $NOW_SSH ⇒ 产品树带着注入痕进了后续腿（坑 561/668）"
[ "$rsf" = "$SHA197_GOT" ] || miss="$miss teeth 还原后 face197=$rsf ≠ 现盘 $SHA197_GOT"
[ "$NOW_SSH" = "$WANT_SSH_SHA" ] || miss="$miss ssh.cj 现盘 $NOW_SSH ≠ 本批终点锚 $WANT_SSH_SHA ⇒ 修复件被中途改形（先核 numstat）"
NOWTRL=$(hex12 "$REPO/$SRC2") || die "现盘 transport.cj sha12 取形失败"
[ "$NOWTRL" = "$WANT_TR_SHA" ] || miss="$miss transport.cj 现盘 $NOWTRL ≠ 本批锚 $WANT_TR_SHA ⇒ seam 件被中途改形"
[ "$(grep -cE '^\[RESTORE\] transport\.cj sha12 未动' "$TL")" = 1 ] \
  || miss="$miss teeth 缺「transport.cj sha12 未动」还原痕（尺=grep -cE 行首锚）⇒ 注入波及 seam 件没有留痕"
[ "$(grep -cE '^\[RESTORE\] 还原后复跑 197A：pass='"$WANT197"' fail=0 RESULT: PASS' "$TL")" = 1 ] \
  || miss="$miss teeth 缺『还原后复跑 pass=$WANT197 fail=0』串（尺=grep -cE 整行锚）⇒ 还原态下面不绿"
[ "$TL" -nt "$GG/teeth197a.sh" ] || miss="$miss teeth197a.log 不比仓内 teeth197a.sh 新 ⇒ 改了臂表/声明没重跑六臂（坑 499/685）"
say "  teeth 现盘：臂 $NTARM（标记 $NTK）｜还原 ssh=$rsp face197=$rsf == 现盘 $NOW_SSH/$SHA197_GOT == 本批锚 $WANT_SSH_SHA/$SHA197｜seam 件 $NOWTRL == 锚 $WANT_TR_SHA"

say "== 4) 顺序哨兵 + 台架↔仓内对拍（本批没动 order191.sh，动的是 teeth197a.sh 与四件链腿）=="
OL=$O/order191.log; TEF=$O/order191.teeth.txt
[ -s "$OL" ] && [ -s "$TEF" ] || die "缺 order191 现盘或牙串（坑 536）⇒ 形状主张退回纯文字"
[ "$(grep -cE '^\[SELFTEST\]' "$OL")" = 0 ] || miss="$miss order191.log 行首 SELFTEST $(( $(grep -cE '^\[SELFTEST\]' "$OL") )) 行（坑 489/659）"
oline=$(sed -nE 's/^臂数 ([0-9]+) 通过 ([0-9]+) 失败 ([0-9]+)$/\1 \2 \3/p' "$OL" | tail -1)
read -r ON OP OF <<<"$oline"
[ -n "${ON:-}" ] || miss="$miss order191 臂账抽取失败（[$oline]）（坑 646）"
[ "$(( ${OP:-0} + ${OF:-0} ))" = "${ON:-0}" ] && [ "${OF:-0}" = 0 ] || miss="$miss order191 臂账 [$oline] 不自洽"
[ "${ON:-}" = "$ORDER_N" ] || miss="$miss order191 臂账 ${ON:-?} ≠ 锚 $ORDER_N（批 189 九臂）"
[ "$OL" -nt "$GG/order191.sh" ] || miss="$miss order191.log 不比仓内 order191.sh 新 ⇒ 改了守卫没重跑九臂（坑 499）"
TE_SHA=$(hex12 "$TEF") || die "牙串 sha12 取形失败"; TEN=$(grep -c . "$TEF")
[ "$TE_SHA" = "$TE_SHA_WANT" ] || miss="$miss 牙串 sha $TE_SHA ≠ 锚 $TE_SHA_WANT（批 189 收盘锚，冻结件不许改）"
[ "$TEN" = "$TE_N" ] || miss="$miss 牙串条数 $TEN ≠ 锚 $TE_N"
# 跨腿对撞（本腿自己的现取值 vs step197 判定行印的值）：两侧不同源，任一侧改文案不改实测会当场红（坑 668 的反向用法）。
[ "${xON2:-?}" = "${ON:-?}" ] && [ "${xTEN2:-?}" = "$TEN" ] && [ "${xTESH2:-?}" = "$TE_SHA" ] \
  || miss="$miss step197 印的 order191 臂账/牙串 [${xON2:-?} ${xTEN2:-?} ${xTESH2:-?}] ≠ 本腿现取 [$ON $TEN $TE_SHA] ⇒ 两条腿量的不是同一份现盘（坑 690/651）"
NPAIR=0; PAIRMISS=""
for f in order191.sh teeth197a.sh step197.sh rebase197.sh close197.sh art197.sh; do
  [ -s "$GG/$f" ] || { PAIRMISS="$PAIRMISS $f(仓内缺)"; continue; }
  [ -s "$G/$f" ] || { PAIRMISS="$PAIRMISS $f(台架缺)"; continue; }
  NPAIR=$((NPAIR+1))
  cmp -s "$G/$f" "$GG/$f" || PAIRMISS="$PAIRMISS $f(不同字节)"
done
[ "$NPAIR" = 6 ] || die "台架↔仓内对拍只走了 $NPAIR 件 ≠ 清单 6 件（缺：${PAIRMISS:-无}）⇒ 有链件没入仓，本腿拿它当已交付是假话（坑 648②/542）"
[ -z "$PAIRMISS" ] || miss="$miss 台架↔仓内对拍红：$PAIRMISS（尺=cmp -s，同字节 $NPAIR/6 件）⇒ 跑的不是入仓件（坑 542）"
say "  order191 ${ON:-?}/${OP:-?}/${OF:-?} 锚 $ORDER_N｜牙串 $TEN 条 $TE_SHA｜对拍同字节 $NPAIR/6 件（order191.sh 本批未改，仍验现盘）"

say "== 5) 全量三轮现盘自洽（读 $O/g0.log，锚件 g0.log.pre197 只作对照）=="
[ -s "$O/g0.log" ] || die "缺 $O/g0.log（坑 536）"
N3=$(grep -cE '^round[0-9]+ rc=0 exc=0 pass=[0-9]+ fail=0 [0-9]{2}:[0-9]{2}:[0-9]{2}$' "$O/g0.log")
[ "$N3" = 3 ] || miss="$miss g0.log 合格轮 $N3 ≠ 3（整行锚定）"
UP=$(sed -nE 's/^round[0-9]+ rc=0 exc=0 pass=([0-9]+) fail=0 .*$/\1/p' "$O/g0.log" | sort -u)
[ "$(printf '%s\n' "$UP" | grep -c .)" = 1 ] || miss="$miss g0 三轮 pass 数不唯一（$(tr '\n' ' ' <<<"$UP")）⇒ 面数自己在漂（坑 648②）"
FULLGOT=$(head -1 <<<"$UP"); chknum FULLGOT "$FULLGOT"
[ "$(sed -nE 's/^round[0-9]+ rc=0 exc=0 pass=[0-9]+ fail=0 ([0-9:]{8})$/\1/p' "$O/g0.log" | wc -l)" = 3 ] || miss="$miss 时刻串抽取不齐 3 行（坑 648②）"
[ "$O/g0.log" -nt "$REPO/$SRC1" ] || miss="$miss g0.log 不比 $SRC1 新 ⇒ 全量跑在修复落盘之前（坑 499）"
[ "$O/g0.log" -nt "$REPO/$SRC2" ] || miss="$miss g0.log 不比 $SRC2 新 ⇒ 全量跑在 seam 件落盘之前（本批动了两件）"
[ "$O/g0.log" -nt "$FACE197" ] || miss="$miss g0.log 不比 197A 新 ⇒ 全量跑在面落盘之前"
[ -s "$O/g0.log.pre197" ] || die "缺起点锚 $O/g0.log.pre197（坑 528/536）⇒ 跨批对照没有对照侧（坑 652）"
[ "$(grep -cE '^round[0-9]+ rc=0 exc=0 pass=[0-9]+ fail=0 [0-9]{2}:[0-9]{2}:[0-9]{2}$' "$O/g0.log.pre197")" = 3 ] \
  || miss="$miss g0.log.pre197 合格轮不是 3（对照侧本身不合格）"
BASEGOT=$(sed -nE 's/^round1 rc=0 exc=0 pass=([0-9]+) fail=0 .*$/\1/p' "$O/g0.log.pre197" | head -1)
chknum BASEGOT "$BASEGOT"
[ "$((BASEGOT + N_STATIC))" = "$FULLGOT" ] || miss="$miss 全量恒等式断：起点 $BASEGOT + 面 $N_STATIC ≠ 现盘 $FULLGOT（坑 662）"
say "  全量现盘：三轮 $FULLGOT/轮 fail=0｜对照 g0.log.pre197 = $BASEGOT/轮 ⇒ 净增 $((FULLGOT - BASEGOT)) == 197A 执行态 $N_STATIC"

say "== 6) 起点盘对照 + 新建本批盘（覆盖账：改动件逐条在盘，缺一条即 FATAL）=="
[ -s "$MAN0" ] || die "缺起点盘 $MAN0（坑 536）"
NM0=$(grep -c . "$MAN0"); MAN0SHA=$(hex12 "$MAN0") || die "起点盘 sha12 取形失败"
# 盘形制现取（坑 676a）：本台架里"指纹盘"有两种——$O/faces.preNNN.txt 是 **sha12**、records/treeNNN.manifest
#   是**全 64 位 sha256**。§6 的漂离尺两侧必须同宽度，否则"每一条都漂离"（批 192 实测 38/38 全漂），
#   而那本该被下面的 OFF 尺拦下——OFF 自己又是坏的那条（见下方 comm 注），两坏相叠＝假白名单。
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
NDR=$(printf '%s\n' "$DRIFT" | grep -c .); NDRO=0
# 坑 660 复发（第三次）：`comm -23 <<<A <<<B` 只把**最后一个** here-string 接到 stdin、命令行上一个
#   操作数都没有 ⇒ comm 报 "missing operand"、stdout 为空 ⇒ NNT 恒 0 ⇒ NDRO 恒 0，
#   即"本批改动件必须逐条在起点盘上"这条闸**从来没有生效过**（而它正是挂账 #179 立的那条）。
[ -n "$CHG_ABS" ] || die "改动集仓内侧绝对路径串为空 ⇒ 差集尺没有输入（坑 660 的输入非空断言）"
NOTON=$(LC_ALL=C comm -23 <(printf '%s\n' "$CHG_ABS" | LC_ALL=C sort) <(awk '{print $2}' "$MAN0" | LC_ALL=C sort))
NTRC=$?
[ "$NTRC" = 0 ] || die "comm 退出码 $NTRC ≠ 0（尺=现取 rc）⇒ 差集算子坏了，不许拿它的空输出当「改动件都在盘上」（坑 660）"
NNT=$(printf '%s\n' "$NOTON" | grep -c .)
# 「改动件必须逐条在起点盘上」这条闸的语义要分开两事（批 192 实测 11 件"不在盘"，其中 7 件是
#   本批新建的文件——它们不可能在上一批的盘上，硬断言恒 0 就是把尺子写成必红）：
#   ① 既有件（git tracked）却不在起点盘 ⇒ 起点盘覆盖不足，**点名**印出（这些件必须进新盘，由 MISS2 兜）；
#   ② 新增件（untracked）不在起点盘 ⇒ 合法，只计数。
#   真正 FATAL 的是"既有缺盘件没进新盘"（§6 下面的 MISS2/MISS2V 已断言），不是"既有件不在起点盘"。
NNT_OLD=""; NNT_NEW=""
while read -r pp; do
  [ -n "$pp" ] || continue
  rel=${pp#$REPO/}
  if git -C "$REPO" ls-files --error-unmatch "$rel" >/dev/null 2>&1; then NNT_OLD="$NNT_OLD $rel"
  else NNT_NEW="$NNT_NEW $rel"; fi
done <<<"$NOTON"
OLDN=$(printf '%s\n' $NNT_OLD | grep -c .); NEWN=$(printf '%s\n' $NNT_NEW | grep -c .)
[ "$((OLDN + NEWN))" = "$NNT" ] || die "不在盘件分类自相矛盾：既有缺盘 $OLDN + 新增 $NEWN ≠ 差集 $NNT（尺=逐件 git ls-files 分类计数）⇒ 分类循环漏件（坑 648②）"
[ "$NNT" = 0 ] || NDRO=$NNT
# 漂离的合法解释集＝**仓内 ∪ 面树**两侧改动件。批 192 实测真漂离恰 1 件（verify/src/main.cj，注册新面用的
#   仓外件）⇒ 只减仓内侧会把合法漂离判成"被偷改"（假红），只改宽度不改减数等于换个方向再踩一次。
ALLCHG=$( { printf '%s\n' "$CHG_ABS"; printf '%s\n' "$CHG_V"; } | LC_ALL=C grep -v '^$' | LC_ALL=C sort -u )
NALL=$(printf '%s\n' "$ALLCHG" | grep -c .)
[ "$NALL" -gt 0 ] || die "漂离减数为 0 件（尺=仓内∪面树并集计数）⇒ 空减数会让本尺恒真（假白名单，坑 660）"
OFFN=$(LC_ALL=C comm -23 <(printf '%s\n' "$DRIFT" | LC_ALL=C sort) <(printf '%s\n' "$ALLCHG" | LC_ALL=C sort))
OFF=$(printf '%s\n' "$OFFN" | grep -c .)
NDR_IN=$(LC_ALL=C comm -12 <(printf '%s\n' "$DRIFT" | LC_ALL=C sort) <(printf '%s\n' "$ALLCHG" | LC_ALL=C sort) | grep -c .)
[ "$((NDR_IN + OFF))" = "$NDR" ] || die "漂离分账自相矛盾：改动集内 $NDR_IN ＋ 改动集外 $OFF ≠ 漂离 $NDR（尺=comm -12/-23 同两侧）⇒ 分箱漏件（坑 648②）"
# 漂离的**第二类合法解释**（坑 677c 的复发形，批 193 记录件 §九 自己点名要接这条腿）：上一批在 close
#   固化盘**之后**又补了记录件正文并随同一个收盘提交入库 ⇒ 起点盘对该件天然落后。实测盘上
#   `f7e9e7d3b9e9` vs 现值 `7adf9c3a4c1f`，而本批不碰它。**不许裸豁免**：逐件须同过三把硬锚
#   （工作区干净／末次提交恰为本批起点 $BASE／`git show HEAD:<rel>` 与现盘逐字节等值），
#   另加反白名单闸：清单里没真漂的件必须点名（豁免过期即红，坑 638/668）。
ATTR_LATE=${ATTR_LATE:-tools/refactor-gate/records/SSHSESS-196-176.md}
OFF_ATTR=""; NATTR=0
while read -r pp; do
  [ -n "$pp" ] || continue
  rel=${pp#"$REPO/"}
  grep -qxF "$rel" <<<"$ATTR_LATE" || continue
  git -C "$REPO" diff --quiet HEAD -- "$rel" || die "归因例外件 $rel 工作区不干净 ⇒ 是本批改动而不是上一批收盘后补记，豁免不适用（不许放宽判据凑绿）"
  BHx=$(git -C "$REPO" rev-parse "$BASE"); LHx=$(git -C "$REPO" log -1 --format=%H -- "$rel")
  [ "$LHx" = "$BHx" ] || die "归因例外件 $rel 末次提交 ${LHx:0:7} ≠ 本批起点 $BASE ⇒ 改动不来自起点提交，豁免失效（坑 651）"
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
say "  起点盘 $MAN0：$NM0 条 $MAN0SHA（盘形制现取 sha 列宽 $M0W）｜漂离实测 $NDR 件（尺=join 同宽全 sha 逐值不等，现采 $NDISK 条对撞）＝改动集内 $NDR_IN ＋ 改动集外 $OFF，后者归因例外 $NATTR 件${OFF_ATTR:+（$(printf '%s' "$OFF_ATTR")）}、未登记 $OFF_REAL（尺=comm -23 减 仓内∪面树 $NALL 件 + 三把硬锚：工作区干净／末次提交=$BASE／HEAD 值撞现值）｜本批改动件不在起点盘 $NDRO 件＝既有缺盘 $OLDN 件 ＋ 新增 $NEWN 件（尺=comm -23 <(...) 差集后逐件 git ls-files 分类，rc 已断言 $NTRC）"
[ "$OLDN" = 0 ] || say "    既有缺盘点名（起点盘覆盖不足处，本腿要求它们必须进新盘）：$NNT_OLD"
MAN1=${MAN1:-$REC/tree197.manifest}
# 自指剔除的**唯一一处定义**（坑 640）：固化侧、MISS3 覆盖账、净增身份式 NEWON、复验侧四条腿都用它，
#   任何一侧漏用就出现"盘写不下自己 ⇒ 覆盖账/净增式当批永红"（批 192 实测，坑 676d）。
SELF=${MAN1#"$REPO/"}
if [ "$MKMAN" = 1 ]; then
  if [ -s "$MAN1" ]; then
    say "  新盘已存在 ⇒ 只复验不重建（坑 528 只建不改）"
    NMD=$(grep -c . "$MAN1")
    [ "$NMD" -gt "$NM0" ] || miss="$miss 新盘条数 $NMD ≤ 起点 $NM0 ⇒ 改动件没并进来（覆盖账破了，挂账 #179）"
    # 自指豁免必须与固化侧**同一条**：新盘写不下自己（边写边哈希取不到终值），所以改动集里的 $MAN1
    #   这一件在盘上必然没有行。旧写法只让固化侧剔除、复验侧不剔 ⇒ 本腿被自己的路径判红（批 192 实测缺 1 条
    #   恰是 records/tree197.manifest 本身，坑 676d）。豁免要显式计数并断言"剔的就是那 1 件"，否则它会顺手
    #   把别的漏盘件也遮成绿（假白名单）。
    MISS2=0; MISS2S=0
    while read -r f; do
      [ -n "$f" ] || continue
      if [ "$f" = "$SELF" ]; then MISS2S=$((MISS2S+1)); continue; fi
      grep -qF "$REPO/$f" "$MAN1" || MISS2=$((MISS2+1))
    done <<<"$CHG_R"
    [ "$MISS2S" = 1 ] || miss="$miss 新盘自指剔除实测 $MISS2S 件 ≠ 1（尺=CHG_R 中等于 $SELF 的件数）⇒ 要么新盘路径已不在改动集（豁免空转），要么改动集里冒 out 出第二个同名件（坑 653）"
    [ "$MISS2" = 0 ] || miss="$miss 新盘缺仓内改动件 $MISS2 条（尺=逐件 grep -F 绝对路径，自指那件已按上条豁免）"
    # 仓外面树同样是本批改动件（新面 t_delay197.cj 与注册用的 main.cj 都在这一侧）——
    # 漏并就是挂账 #179 立的那个洞：起点盘对没登记的件恒真 = 假白名单（art197 §1 正是拿这条当硬闸）。
    MISS2V=0
    while read -r pv; do [ -n "$pv" ] && { grep -qF "$pv" "$MAN1" || MISS2V=$((MISS2V+1)); }; done <<<"$CHG_V"
    [ "$MISS2V" = 0 ] || miss="$miss 新盘缺面树改动件 $MISS2V 条（尺=逐件 grep -F $VFACEROOT 现取路径）⇒ 盘没盖住仓外面树（挂账 #179）"
    KEEPOK=$(comm -23 <(LC_ALL=C sort <<<"$(awk '{print $2}' "$MAN0")") <(LC_ALL=C sort <<<"$(awk '{print $2}' "$MAN1")") | grep -c .)
    [ "$KEEPOK" = 0 ] || miss="$miss 起点盘有 $KEEPOK 行没被新盘保留（尺=comm -23 路径列）⇒ 违反只建不改（坑 528）"
    say "  新盘复验（尺=路径列 grep -F + comm）：$NMD 条对起点 $NM0 条，缺仓内 $MISS2 条 / 缺面树 $MISS2V 条 / 起点漏保留 $KEEPOK 条，自指剔除 $MISS2S 件（=新盘自身）"
    M1ST=SAME
  else
    TMPM=$O/tree197.candidate
    # 并盘算子的两条铁律（批 194 实测，坑 694/695）：
    #   ① **同名路径必须让现值获胜**。旧写法把 `cat "$MAN0"` 排在最前，配非稳定 `sort -k2` +
    #      `awk '!seen[$2]++'`（首见即留）⇒ 改动集刚算出的新行被起点盘的旧行**盖掉**（实测
    #      main.cj 盘上留起点值 38ca8e43…，而现值 cae84018…），于是 §8「新盘↔现盘逐行对撞」当批永红，
    #      红因写成"盘落后于链件改动 ⇒ 删盘重建"，而删盘重建只是把同一个坏算子再跑一遍（第二轮实测
    #      仍然漂 2 件，就是这个循环）。改法：改动集行在前 + `sort -s`（稳定，同键保持输入序）。
    #   ② 起点盘对"上一批收盘固化盘**之后**才补记入库"的件天然落后（本批 1 件，见 §6 ATTR_LATE 三锚）。
    #      它不在本批改动集里，① 遮不住 ⇒ 把归因例外件的**现值**也并进候选行：新盘语义是"本批收盘时
    #      的树指纹"，起点盘只当**路径来源**（LOST/KEEPOK 仍按它断"只建不改"），sha 一律取现值。
    #   ③ 计数不得写在管道左侧：`{ … NAFRESH=$((NAFRESH+1)) … } | awk | sort > TMPM` 的左块在**子 shell**
    #      里跑，出块即归零。本腿第一版就这么写，被自己新加的 $NAFRESH==$NATTR 闸当场抓红（实测印
    #      `归因例外件刷盘 0 条 ≠ 例外计数 1 条`）——闸有牙是好事，但那件确实没并进盘。改法：先把现值行
    #      **逐件写进 $FRSH**（herestring + 追加重定向都在当前 shell，计数有效），再 `cat $FRSH $MAN0` 并盘。
    FRSH=$O/tree197.fresh
    : > "$FRSH" || die "$FRSH 建不出来 ⇒ 现值行没有落点（坑 536）"
    NCHGR=0; NCHGV=0; NAFRESH=0
    while read -r f; do
      [ -n "$f" ] || continue
      p=$REPO/$f
      # 自指剔除与复验侧同一条尺（坑 676d）：新盘写不下自己（边写边哈希取不到终值）。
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
    [ "$((NCHGR + NCHGV + NAFRESH))" = "$NFRESH" ] || die "现值行分箱自相矛盾：仓内 $NCHGR ＋ 面树 $NCHGV ＋ 例外 $NAFRESH ≠ $FRSH 实测 $NFRESH 行（尺=wc/grep -c）⇒ 有循环漏件（坑 648②）"
    { cat "$FRSH"; cat "$MAN0"; } | awk 'NF==2' | LC_ALL=C sort -s -k2 | awk '!seen[$2]++' > "$TMPM"
    chown zen:zen "$FRSH" "$TMPM" 2>/dev/null
    NCND=$(grep -c . "$TMPM")
    LOST=$(comm -23 <(LC_ALL=C sort <<<"$(awk '{print $2}' "$MAN0")") <(LC_ALL=C sort <<<"$(awk '{print $2}' "$TMPM")") | grep -c .)
    [ "$LOST" = 0 ] || die "候选盘弄丢了起点盘 $LOST 行 ⇒ 不许固化（坑 528）"
    MISS3=0; MISS3S=0
    while read -r f; do
      [ -n "$f" ] || continue
      if [ "$f" = "$SELF" ]; then MISS3S=$((MISS3S+1)); continue; fi
      grep -qF "$REPO/$f" "$TMPM" || MISS3=$((MISS3+1))
    done <<<"$CHG_R"
    [ "$MISS3S" -le 1 ] || die "固化侧自指剔除实测 $MISS3S 件 > 1 ⇒ 改动集里冒出第二个 $SELF 同名件（尺=CHG_R 逐件等值比对）（坑 676d）"
    [ "$MISS3" = 0 ] || die "候选盘缺仓内改动件 $MISS3 条 ⇒ 覆盖账没闭合，固化了也是假白名单（挂账 #179）"
    MISS3V=0
    while read -r pv; do [ -n "$pv" ] && { grep -qF "$pv" "$TMPM" || MISS3V=$((MISS3V+1)); }; done <<<"$CHG_V"
    [ "$MISS3V" = 0 ] || die "候选盘缺面树改动件 $MISS3V 条（尺=逐件 grep -F 现取路径）⇒ 新面没进盘，art197 §1 必红（挂账 #179）"
    NADD1=$((NCND - NM0))
    # 覆盖账之外再加一把**改写账**（坑 694 的正解）：候选盘里凡与起点盘同路径而 sha 不同的行，
    #   就是"现值盖掉旧行"的件。它必须恰等于 §6 实测的漂离数 $NDR —— 少一件就意味着那件的旧行
    #   被静默带进新盘（上一轮就是这个形：main.cj 留起点值 38ca8e43…，直到 §8「新盘↔现盘对撞」
    #   才报，而报出来的处置建议"删盘重建"会把坏算子再跑一遍）。
    NOVR=$(awk 'NR==FNR{a[$2]=$1;next} ($2 in a) && a[$2]!=$1 {c++} END{print c+0}' "$MAN0" "$TMPM")
    [ "$NOVR" = "$NDR" ] || die "候选盘改写起点盘旧行 $NOVR 行 ≠ §6 实测漂离 $NDR 件（尺=awk 同路径异 sha 计数）⇒ 有漂离件没被现值覆盖，新盘仍带旧行（坑 694/695）"
    NEWON=$( { while read -r f; do
                 [ -n "$f" ] && [ "$f" != "$SELF" ] && printf '%s\n' "$REPO/$f"
               done <<<"$CHG_R"
               while read -r pv; do [ -n "$pv" ] && printf '%s\n' "$pv"; done <<<"$CHG_V"; } | LC_ALL=C sort -u \
              | comm -23 - <(LC_ALL=C sort <<<"$(awk '{print $2}' "$MAN0")") | grep -c . )
    [ "$NADD1" = "$NEWON" ] || die "候选盘净增 $NADD1 条 ≠ 改动集中不在起点盘的 $NEWON 件（尺=comm -23 路径列，坑 660）⇒ 有件静默没并进来（坑 648①）"
    [ "$NADD1" -gt 0 ] || die "候选盘零净增（$NCND==$NM0）而本批改动集实测 仓内 $NR／面树 $NV 件 ⇒ 并盘算子坏了（假白名单，坑 638）"
    cp -p "$TMPM" "$MAN1"; M1ST=新建固化
    say "  固化 $MAN1：$NCND 条（$NM0 沿用 ∪ 仓内 $NR ∪ 面树 $NV，去重按路径且**现值获胜**（尺=现值行 $NFRESH 条写在前［仓内 $NCHGR／面树 $NCHGV／例外 $NAFRESH］+ sort -s 稳定序 + 首见即留）；净增 $NADD1 已对 comm 复算｜改写旧行 $NOVR 行＝漂离实测 $NDR 件｜自指剔除 $MISS3S 件）sha12=$(hex12 "$MAN1")"
  fi
else
  [ -s "$MAN1" ] || die "CLOSE197_MKMAN=0 且 $MAN1 不存在 ⇒ 本批起点盘断了（坑 528）"
  M1ST=SAME
fi
[ -s "$FACES1" ] || die "缺 $FACES1（step197 §2 应已固化）⇒ 面树起点盘断了（坑 528）"
NF1=$(grep -c . "$FACES1"); NF0=$(grep -c . "$FACES0")
[ "$((NF0 + 1))" = "$NF1" ] || miss="$miss 面树盘条数 $FACES0=$NF0 → $FACES1=$NF1 不是 +1（本批恰好新增 1 个面件）"

say "== 6z) §6 判定行槽位冻结（坑 662①：算完即冻成常量串，别等终局插值）=="
S6A=$NM0; S6B=$NDR; S6C=$NDR_IN; S6D=$NATTR; S6E=$(grep -c . "$MAN1"); S6F=$M1ST
[ "$((S6C + S6D))" = "$S6B" ] || die "判定行漂离分账自相矛盾：集内 $S6C ＋ 例外归因 $S6D ≠ 实测 $S6B ⇒ 分箱数与文案脱钩（坑 662）"
[ "$S6E" -ge "$S6A" ] || die "新盘 $S6E 条 < 起点盘 $S6A 条 ⇒ 冻结的是坏盘（尺=grep -c .）"
say "  冻结（尺=grep -c . / join 分箱）：起点 $S6A 条｜漂离 $S6B｜集内 $S6C｜例外 $S6D｜新盘 $S6E 条 $S6F"

say "== 7) 工件起点账（锚源 $ART_PREV 两行配对痕；pre/post 两态由下面 ART_STATE 判定，坑 649 顺序耦合）=="
[ -s "$ART_PREV" ] || die "缺上一批工件痕 $ART_PREV（坑 528/649）⇒ 起点没对照侧"
# 配对尺照 art194.log 的实印形重写（坑 653：新探针先在盘单跑看命中，别看形猜）：
#   两空格 + name + 两空格 + sha12=<12> + mtime=<...> + 字节=<N> + 全角括号说明行，紧跟四空格「完整 sha256 <64hex>」
PAIR7=$(awk '
  /^  [^ ]+  sha12=[0-9a-f]{12}  mtime=/ { if (m) { print "PROMISCUOUS"; exit }
      n=$1; s12=$0; sub(/^.*sha12=/,"",s12); sub(/ .*$/,"",s12)
      b=$0; sub(/^.*字节=/,"",b); sub(/（.*$/,"",b); m=1; next }
  /^    完整 sha256 [0-9a-f]{64}$/ { if (!m) { print "ORPHAN"; exit } print n "|" s12 "|" $3 "|" b; m=0 }
  END { if (m) print "DANGLING" }' "$ART_PREV")
case "$PAIR7" in
  ""|*PROMISCUOUS*|*ORPHAN*|*DANGLING*) die "从 $ART_PREV 配不出工件对（实测 [$(cslice "$PAIR7" 90)]，尺名=awk 两行状态机）⇒ 痕形变了，先怀疑尺而不是树（坑 653）";;
esac
N7=$(printf '%s\n' "$PAIR7" | grep -c .)
[ "$N7" = 3 ] || die "批 193 痕配到 $N7 枚 ≠ 3 枚（core/cli/wrapper，尺名=awk 输出行数）⇒ 工件清单换了，本腿的起点锚断（坑 651）"
ARTDIR=${ARTDIR:-/home/zen/MiaoMeng/artifacts/beta1}
ARTSHA0=$(awk -F'|' '$1=="harbor-core-linux-x86_64"{print $2}' <<<"$PAIR7")
[ -n "$ARTSHA0" ] || die "配对痕里没有 harbor-core-linux-x86_64 行（尺名=awk -F 首列整词）⇒ 判定行的工件锚没落点（坑 638）"
chkhex ARTSHA0 "$ARTSHA0"
# 两态自动判定（坑 649 的正面解法：不是"重跑就跳过 §7"，而是"重跑必须换成 post 锚继续有牙"）。
ART_PRE=${ART_PRE:-$O/art197.log}
ART_STATE=${ART_STATE:-auto}
NEWC=""; NEWS=""
if [ "$ART_STATE" = auto ]; then
  if [ -s "$ART_PRE" ] && [ "$(grep -cE '^ART197: OK ' "$ART_PRE")" = 1 ]; then ART_STATE=post
  else ART_STATE=pre; fi
  say "  工件态自动判定=$ART_STATE（尺=grep -cE 行首锚 ^ART197: OK 于 $ART_PRE，实测 $(grep -cE '^ART197: OK ' "$ART_PRE" 2>/dev/null) 条）"
fi
case "$ART_STATE" in
  pre|post) : ;;
  *) die "ART_STATE=$ART_STATE 不是 pre/post/auto 之一 ⇒ 这条闸空转（坑 653）";;
esac
ARTDESC="仍等批 193"
if [ "$ART_STATE" = post ]; then
  NEWC=$(awk -v F=harbor-core-linux-x86_64 '$2==F{print substr($1,1,12)}' "$ARTDIR/SHA256SUMS")
  NEWS=$(awk -v F=miaomeng-cli-linux-x86_64 '$2==F{print substr($1,1,12)}' "$ARTDIR/SHA256SUMS")
  [ "${#NEWC}" = 12 ] || die "post 态从 $ARTDIR/SHA256SUMS 取不到新 core 锚（实测 [$NEWC]，尺=awk \$2 精确匹配 + substr 12）⇒ 工件腿没落 SUMS 或清单形变了（坑 653）"
  [ "${#NEWS}" = 12 ] || die "post 态取不到新 cli 锚（实测 [$NEWS]，尺同上）"
  # 对照侧目录由 $ARTDIR 派生（本腿没有 art 腿的 $MM 变量——批 192 实测：照抄别腿变量名 ⇒ set -u 下
  #   line 400 unbound，且 `2>/dev/null` 把 bash 自己的报错与 die 的报错混成两条同文（坑 676f）。
  PRE197=${PRE197:-${ARTDIR%/*}/pre197}
  [ -d "$PRE197" ] || die "post 态缺对照侧目录 $PRE197（尺=${ARTDIR%/*}/pre197 派生 + -d）⇒ 换了多少没得比（坑 536）"
  PREC=$(hex12 "$PRE197/harbor-core-linux-x86_64") || die "对照侧 $PRE197/harbor-core-linux-x86_64 取 sha12 失败（尺=hex12）"
  [ "$PREC" = "${ARTSHA0:0:12}" ] || die "post 态对照侧 pre197 core=$PREC ≠ 批 193 锚 ${ARTSHA0:0:12} ⇒ 对照侧被本批新件污染（坑 528/676e）"
  NOWC=$(hex12 "$ARTDIR/harbor-core-linux-x86_64")
  [ "$NOWC" = "$NEWC" ] || die "post 态现盘 core=$NOWC ≠ SUMS 新锚 $NEWC ⇒ 工件与清单两套值（红线②）"
  ARTDESC="本批 art197 已换（对照侧撞批 193 锚 ${ARTSHA0:0:12}）"
fi
DELTA=""   # 逐枚现取（坑 648①：Δ 不许写死，post 态才有值）
nP7=0
while IFS='|' read -r nm s12 full bb; do
  [ -n "${nm:-}" ] || continue
  nP7=$((nP7 + 1))
  [ "${#full}" = 64 ] || die "$nm 痕内完整 sha 长度 ${#full} ≠ 64（尺名=字符串长度）⇒ 抽取错位（坑 646）"
  [ "${full:0:12}" = "$s12" ] || die "$nm 痕自相矛盾：sha12=$s12 而完整 sha 前 12 位是 ${full:0:12}（尺名=串前缀）⇒ 这条痕不可信，本腿停（坑 561）"
  [ -s "$ARTDIR/$nm" ] || die "现盘缺工件 $ARTDIR/$nm 或零字节（坑 536）"
  mt=$(stat -c %Y "$ARTDIR/$nm")
  [ "$mt" -lt "$T0" ] || die "$nm 的 mtime（$mt）不早于本腿起表（$T0）⇒ 盘上工件在本腿期间被动过，读到的不再是批 193 出货态"
  real=$(hex12 "$ARTDIR/$nm") || die "$nm 现盘 sha12 取形失败"
  if [ "$ART_STATE" = post ]; then
    # post 态（本腿在 art197 之后重跑，为的是重钉终盘 / 链件改动重来）：core/cli 必须已换且撞 SUMS 新锚，
    #   wrapper 一枚仍须撞批 193 痕。pre 态保持原断言。两态都不许"整条跳过"——跳了就是把起点账删掉（假白名单）。
    case "$nm" in
      harbor-core-linux-x86_64)
        [ "$real" != "$s12" ] || miss="$miss post 态 core 现盘仍等批 193 痕 $s12 ⇒ art197 判定行说换了而盘上没换（K1 假绿，坑 649）" ;;
      miaomeng-cli-linux-x86_64)
        [ "$real" != "$s12" ] || miss="$miss post 态 cli 现盘仍等批 193 痕 $s12 ⇒ cli 没吃到重建（K1）" ;;
      *)
        [ "$real" = "$s12" ] || miss="$miss $nm（wrapper）现盘 $real ≠ 批 193 痕 $s12 ⇒ 本批没动 wrapper 却漂了，须单独归因" ;;
    esac
  else
    [ "$real" = "$s12" ] || miss="$miss $nm 现盘 sha12=$real ≠ 批 193 痕 $s12（出处 $ART_PREV）⇒ 本腿跑在 art197 之后或工件被换过（坑 649 顺序耦合；重跑腿请同行前缀赋值 ART_STATE=post）"
  fi
  rb=$(stat -c%s "$ARTDIR/$nm")
  if [ "$ART_STATE" = post ]; then
    # post 态的字节账换锚（批 192 实测 Δ=-16/枚）：重建确实换了产物 ⇒ 批 193 痕的字节数在 post 态**必然**漂，
    #   沿用 pre 等值锚是自造假红；改钉两把有牙的尺——① 对照侧字节必须撞平旧痕（证对照侧没被本批污染），
    #   ② 现盘 Δ 由 stat 现取并逐枚点名（Δ 的值本身交给 art 腿 §7 包体账与 section 差对撞，本腿不写死）。
    case "$nm" in
      harbor-core-linux-x86_64|miaomeng-cli-linux-x86_64)
        [ -f "$PRE197/$nm" ] || die "post 态缺对照侧文件 $PRE197/$nm（尺=-f，目录派生自 ${ARTDIR%/*}/pre197）⇒ Δ 没得算（坑 536）"
        pb=$(stat -c%s "$PRE197/$nm")
        [ "$pb" = "$bb" ] || miss="$miss $nm 对照侧字节 $pb ≠ 批 193 痕字节 $bb ⇒ 对照侧不是批 193 出货态（坑 528/676e）"
        DELTA="$DELTA $nm=$((rb - pb))" ;;
      *)
        [ "$rb" = "$bb" ] || miss="$miss $nm（wrapper）现盘字节 $rb ≠ 痕字节 $bb ⇒ 本批没动 wrapper 却变了大小，须单独归因（坑 646）" ;;
    esac
  else
    [ "$rb" = "$bb" ] || miss="$miss $nm 现盘字节 $rb ≠ 痕字节 $bb（尺名=stat -c%s vs 痕内 字节= 捕获）⇒ sha 同而字节不同是自相矛盾，先查尺（坑 646）"
  fi
done <<<"$PAIR7"
[ "$nP7" = "$N7" ] || die "工件循环实测 $nP7 枚 ≠ 配对尺输出 $N7 枚 ⇒ 有行没进循环（坑 648①）"
if [ "$ART_STATE" = post ]; then
  BDESC="$N7 枚 mtime 早于本腿起表、wrapper 字节撞平、重建件 Δ 现取（$DELTA）"
else
  BDESC="$N7 枚逐枚字节撞平且 mtime 早于本腿起表"
fi
say "  工件起点账（尺=$ART_PREV 两行配对 + 现盘 hex12/stat -c%s；post 态另加 $ARTDIR/SHA256SUMS 新锚与 ${PRE197:-无对照侧目录} 旧件）：$BDESC｜态=$ART_STATE（$ARTDESC）｜新锚 core=${NEWC:-不适用} cli=${NEWS:-不适用}"
say "== 8) 基线重定账（重定腿 gate/rebase197.sh 必须已跑：链序 step197→rebase197→close197→art197，坑 636/649）=="
RBLOG=$O/rebase197.log; OLDB=$O/baseline.json.pre197
[ -s "$REC/baseline.json" ] || die "缺 $REC/baseline.json（坑 536）"
[ -s "$RBLOG" ] || die "缺 $RBLOG 或零字节（坑 536）⇒ 本批 src 动了 lines，基线不重定就是下批拿旧尺量新树（坑 636）"
nROK=$(grep -cE '^REBASE197: OK ' "$RBLOG")
[ "$nROK" = 1 ] || die "rebase197.log 的判定行实测 $nROK 条 ≠ 1（尺名=grep -cE 行首锚）⇒ 重定腿没绿或日志截半，本腿不替它记绿（坑 499/561）"
nRNL=$(grep -cE '^REBASE197: NEEDS-LOOK' "$RBLOG")
[ "$nRNL" = 0 ] || die "rebase197.log 含 NEEDS-LOOK 兜底痕 $nRNL 行 ⇒ 与判定行并存即作废（坑 561）"
[ "$RBLOG" -nt "$O/baseline.json" ] || die "$RBLOG 不比 $O/baseline.json 新 ⇒ 复验跑在重定之前（尺名=-nt，坑 649）"
[ -s "$OLDB" ] || die "缺重定前归档 $OLDB ⇒ 重定没有对照侧（坑 528：必须先 cp -p 再刷）"
FRL=$O/facts.197.json
[ -s "$FRL" ] || die "缺 $FRL（step197 §1b 应已采）⇒ facts 侧断了"
# 两侧不同刻：baseline 由 rebase197 现采写入，facts.197 由 step197 现采 ⇒ 等值断言不是同源自证（坑 668）
python3 - "$O/baseline.json" "$OLDB" "$REC/baseline.json" "$FRL" "$REPO" "${WANT_CHG_KEYS:-array_index_writes_sites,fqn_vector_verify_coverage,lines}" 2>&1 <<'PY' | tee -a "$LOG"
import json, subprocess, sys
new, old, rec, fa, repo = (json.load(open(p, encoding="utf-8")) if i < 4 else p for i, p in enumerate(sys.argv[1:6]))
want_chg = sorted(x for x in sys.argv[6].split(",") if x)
assert len(new) == 50, f"重定后键数 {len(new)} ≠ 50 ⇒ 基线 50 键是设计（坑 636）"
assert list(new) == list(old), "键序与重定前不同 ⇒ 须按上一批键序重排再入库（坑 636）"
raw = open(sys.argv[1], encoding="utf-8").read()
assert raw == json.dumps(new, indent=2, ensure_ascii=True) + "\n", "写法不是 indent=2+ensure_ascii=True+末尾换行（坑 636）"
assert open(sys.argv[3], encoding="utf-8").read() == raw, "records/baseline.json 与台架基线不逐字节相同 ⇒ 重定没入库（下批读旧尺，坑 636）"
exempt = {"head", "lex_stripped_files", "lex_removed_ranges"}
drift = sorted(k for k in new if k in fa and k not in exempt and new[k] != fa[k])
assert not drift, f"重定后仍有非豁免键与 step197 现采不同值（手改而非重采，或两刻之间树被动过）：{drift}"
# 变化键**逐条点名**（rebase197 的 H7 在重定侧做一遍，这里在复验侧独立做一遍：两侧不是同一份代码）
chg = sorted(k for k in new if k not in exempt and new[k] != old[k])
assert chg == want_chg, f"重定前后变化键实测 {chg} ≠ 本批归因 {want_chg}（head 按 TODO-M1 不并账、豁免键只回显）⇒ 有键静默漂了（坑 636/637）"
assert new["lines"] == fa["lines"], f"lines 基线 {new['lines']} ≠ facts {fa['lines']} ⇒ 本批唯一该动的值键没动"
assert old["head"] == new["head"], f"head 键本批不并账（TODO-M1 待业主拍板）：重定前 {old['head']} vs 重定后 {new['head']}"
anc = subprocess.run(["git", "-C", repo, "merge-base", "--is-ancestor", str(new["head"]), "HEAD"], capture_output=True).returncode
assert anc == 0, f"基线 head={new['head']} 不是 HEAD 的祖先（rc={anc}）⇒ 尺子采自另一棵树（坑 631）"
print(f"  重定自证：50 键、键序同 pre197、写法 round-trip 逐字节、records==台架、变化键点名 {len(chg)} 条 {chg}、lines {old['lines']}->{new['lines']}（与 facts.197 同值）、head 沿用 {new['head']}（祖先校验过；TODO-M1 未拍板故不并账）")
print(f"REBASECHK {len(new)} {new['lines']} {old['lines']} {len(drift)} {len(chg)}")
PY
[ "${PIPESTATUS[0]}" = 0 ] || die "§8 基线重定自证不过（尺名=上面 python 的断言链）"
RBC=$(sed -nE 's/^REBASECHK ([0-9]+) ([0-9]+) ([0-9]+) ([0-9]+) ([0-9]+)$/\1 \2 \3 \4 \5/p' "$LOG" | tail -1)
read -r KR1 KR2 KR3 KR4 KR5 <<<"${RBC:-NONE NONE NONE NONE NONE}"
for v in KR1 KR2 KR3 KR4 KR5; do chknum "$v" "${!v}"; done
WANT_CHG_N=$(printf '%s\n' "${WANT_CHG_KEYS:-array_index_writes_sites,fqn_vector_verify_coverage,lines}" | tr ',' '\n' | grep -c .)
{ [ "$KR1" = 50 ] && [ "$KR4" = 0 ] && [ "$KR2" != "$KR3" ] && [ "$KR5" = "$WANT_CHG_N" ]; } \
  || die "REBASECHK 五数不符形：键数 $KR1（须 50）/ 越界键 $KR4（须 0）/ lines $KR3->$KR2（须不等）/ 变化键 $KR5（须 $WANT_CHG_N）⇒ 重定账没闭上（坑 648②/636）"
for pair in "nc188:NC188" "nc190:NC190" "nc191:NC191"; do
  lg=${pair%%:*}; tag=${pair##*:}
  [ -s "$O/$lg.log" ] || die "缺 $O/$lg.log 或零字节（坑 536）⇒ 尺子换了没重跑 NC 腿（旧绿作废，坑 636）"
  grep -q "^$tag: OK" "$O/$lg.log" || die "$lg.log 无 $tag: OK 判定行（实测 $tag 行 $(grep -c "^$tag" "$O/$lg.log") 条）⇒ NC 腿没绿"
  [ "$O/$lg.log" -nt "$O/baseline.json" ] || die "$lg.log 不比 $O/baseline.json 新 ⇒ 读的是旧基线的绿（重定后必须重跑）"
done
say "  重定腿与三 NC 腿时序自洽：rebase197 判定行 1 条、nc188/nc190/nc191 三件皆新于 $O/baseline.json"
# 跨腿对撞：step197 的原值漂键数（含 head 回显键）与本腿并账变化键数只差 head 一条；
# 差数一变就说明 head 的豁免口径（TODO-M1）与判定行文案不再是同一件事（坑 661/652）。
[ -n "${xKEYN:-}" ] || die "§5 没抽到 step197 的漂键条数槽（xKEYN 空）⇒ 本对撞没有被测侧（坑 638）"
[ "$((xKEYN - KR5))" = 1 ] || die "step197 原值漂键 $xKEYN 条 − 本腿并账变化键 $KR5 条 ≠ 1（尺=两条腿各自现取）⇒ 豁免键不再恰为 head 一条，TODO-M1 口径要重述（坑 661）"
say "  漂键↔并账对撞：step197 原值漂 $xKEYN 条（$xKEYCSV）− 本腿并账 $KR5 条（${WANT_CHG_KEYS:-array_index_writes_sites,fqn_vector_verify_coverage,lines}）= 1（豁免键=head）"
# 盘↔现盘逐行等值尺（批 192 实测，坑 676e）：新盘是**上一轮**固化的，之后我又改了 close197.sh ⇒
#   盘上那一行还是旧 sha。这条尺不补，"改动件在盘"只证明路径在册、不证明值在册，
#   下一批拿它当起点盘就会把本批链件的改动读成"漂离未登记"或直接恒真。
#   判据：逐行全宽 sha 对撞，任何漂离都要求归零（删盘让本腿在同一次运行里重建，盘与现值同刻）。
MISM=0; MISMN=""
while read -r msha mpath; do
  [ -n "$mpath" ] || continue
  if [ ! -f "$mpath" ]; then MISM=$((MISM+1)); MISMN="$MISMN 缺文件:${mpath##*/}"; continue; fi
  [ "${#msha}" = 64 ] || { MISM=$((MISM+1)); MISMN="$MISMN 窄行:${mpath##*/}"; continue; }
  [ "$(fsha "$mpath")" = "$msha" ] || { MISM=$((MISM+1)); MISMN="$MISMN ${mpath##*/}"; }
done < "$MAN1"
[ "$MISM" = 0 ] || miss="$miss 新盘与现盘漂离 $MISM 件（尺=逐行 64 位 sha 对撞，件名:$MISMN）⇒ 盘落后于链件改动，删 $MAN1 让本腿重建归零（坑 676e）"
# 终盘 vs 构建时盘（坑 676e 的另一半）：art197 §1 会把它验过、并据此出货的那张盘另存 $O/tree197.manifest.build。
#   本腿若在 art 之后重跑并重钉终盘，文档件必然漂 ⇒ 漂离必须逐件归因，且**只允许文本件**；
#   一旦 src/verify/gate 侧漂了，说明出货内容在 art 之后又被动过 ⇒ 工件必须重建，本腿直接停。
BM=$O/tree197.manifest.build
if [ -s "$BM" ]; then
  BDIFF=""; BN=0; BTEXT=0
  while read -r bsha bpath; do
    [ -n "${bpath:-}" ] || continue
    nsha=$(fsha "$bpath" 2>/dev/null) || continue
    [ "$nsha" = "$bsha" ] && continue
    BN=$((BN + 1)); BDIFF="$BDIFF ${bpath##*/}"
    case "$bpath" in
      "$REPO"/tools/refactor-gate/records/*|"$REPO"/tools/refactor-gate/stage/*) BTEXT=$((BTEXT + 1)) ;;
      *) die "构建时盘对照：$bpath 在 art197 出货之后漂了（终盘 $nsha vs 构建时 $bsha）⇒ 非文本件动过，工件必须重建（坑 649/676e）";;
    esac
  done < "$BM"
  say "  构建时盘对照（尺=$BM sha12 $(hex12 "$BM") 逐行撞终盘现值）：漂离 $BN 件，全部落在 records/stage 文本件（实测文本计数尺 $BTEXT/$BN）⇒ 出货内容未动"
  [ "$BN" = "$BTEXT" ] || die "构建时盘漂离 $BN 件中文本件只 $BTEXT 件 ⇒ 分类尺漏件（坑 648②）"
else
  say "  构建时盘 $BM 不在盘 ⇒ 本腿早于 art197（正常首轮），该对照尺本轮不适用"
fi
NMD=$(grep -c . "$MAN1")   # 两分支都要有值：上一行 say 在 if/else 之外，NMD 只在复验分支里算过（坑 662 跨节变量）
say "  新盘↔现盘逐行对撞（尺=fsha 全宽，盘 $NMD 条不含自身）：漂离 $MISM 件${MISMN:+（$MISMN）}"
if [ -n "$miss" ]; then say "CLOSE197: NEEDS-LOOK rid=$RID 前置未闭合 ⇒$miss"; exit 1; fi
say "  前置点名通过（step197 判定行 1 条 $NSEGJ 段、$NRECAL 把尺复算撞平｜改动集 仓内 $NR + 面树 $NV = 并集 $NTOT、交付件 ${NDELIV}/${#DELIV[@]} 齐｜面↔痕 五臂并集 $NRD 条全在面件且逐臂 $RSTR 撞平声明、诱饵零红｜teeth $NTARM 臂还原撞现盘｜order191 ${ON} 臂 + 对拍 $NPAIR/6 同字节｜全量三轮 $FULLGOT 恒等式闭｜起点盘 $NM0 条漂离 $NDR＝集内 $NDR_IN ＋ 例外归因 $NATTR、未登记 $OFF_REAL｜工件 $N7 枚仍等批 193｜基线重定 lines $KR3->$KR2）"
JLINE=$(jbuild "$NTOT" "$NR" "$NV" "$NDELIV" "${#DELIV[@]}" "$NSEGJ" \
  "$LOCK_GOT" "$TLOCK_GOT" "$LD_GOT" "$TLINES_GOT" "$TSHA_GOT" \
  "${FACE_GOT[0]}" "${FACE_GOT[1]}" "${FACE_GOT[2]}" "${FACE_GOT[3]}" "${FACE_GOT[4]}" "$SHA197_GOT" \
  "$NRD" "$RSTR" \
  "$ORDER_N" "$ON" "$OP" "$OF" "$TEN" "$TE_SHA" "$NPAIR" "$FULLGOT" \
  "$S6A" "$S6B" "$S6C" "$S6D" "$S6E" "$S6F" \
  "$ART_STATE" "${ARTSHA0:0:8}" "$(if [ "$ART_STATE" = post ]; then printf '%s' "${NEWC:0:8}"; else printf '未换'; fi)")
read -r C0A C0B C0C C0D C0E C0F C1A C1B C1C C1D C1E C2A C2B C2C C2D C2E C2F C3A C3B C4A C4B C4C C4D C4E C4F C4G C5A C6A C6B C6C C6D C6E C6F C7A C7B C7C <<<"$(jextract "$JLINE")"
[ -n "${C7C:-}" ] || die "反抽位没填满（C7C 空）⇒ 字段数与模板不符（坑 648②）"
for v in C0A C0B C0C C0D C0E C0F C1A C1B C1C C1D C4A C4B C4C C4D C4E C5A C6A C6B C6C C6D C6E; do chknum "$v" "${!v}"; done
for v in C1E C2A C2B C2C C2D C2E C2F C4F; do chkhex "$v" "${!v}"; done
# C7A 是工件 sha 的 8 位前缀（十六进制），不是计数——旧列表把它当纯数字量，判定行刚要落盘就 FATAL
#   非纯数字（批 192 实测 C7A=[30c49307]）。尺子按**值形**分类，不能按"最后一个槽"顺手塞进数字环（坑 676d）。
# 尾段三槽按**值形**分别验（坑 676d：把十六进制锚塞进纯数字环，判定行刚要落盘就 FATAL 非纯数字）。
#   C7A=工件态词（pre/post）、C7B=旧锚 8 位 hex、C7C=新锚 8 位 hex 或字面「未换」。
#   本腿 export LC_ALL=C ⇒ 字符类按**字节**取补（坑 664 第五形）：`[^｜]` 排除的是 EF BD 9C 三字节，
#     而「未」= E6 9C AA 含 9C ⇒ 该捕获组对「未换」恒不匹配、P7 静默零输出（首跑实测：自校抽出 27 词元 vs 样板 30）。
#     故尾槽一律用**值形枚举**（未换|8hex），不写全角排除。
case "$C7A" in pre|post) : ;; *) die "反抽工件态 [$C7A] 不是 pre/post（尺=P7 词形捕获）⇒ 判定行文案与尺脱钩（坑 646）";; esac
[ "$C7A" = "$ART_STATE" ] || die "判定行工件态 [$C7A] ≠ §7 现判 [$ART_STATE]（尺=同一变量两侧）⇒ 态写假了（坑 662）"
[ "${#C7B}" = 8 ] || die "抽取旧锚 C7B=[$C7B] 长度 ${#C7B} ≠ 8（尺=工件段钉 8 位前缀，坑 655）"
case "$C7B" in *[!0-9a-f]*) die "抽取旧锚 C7B=[$C7B] 含非 16 进制字符（坑 655）";; esac
[ "$C7B" = "${ARTSHA0:0:8}" ] || die "判定行旧锚 [$C7B] ≠ §7 批 193 痕 [${ARTSHA0:0:8}]（尺=同一变量两侧取法）⇒ 反抽与现值脱钩（坑 662）"
if [ "$C7A" = post ]; then
  [ "${#C7C}" = 8 ] || die "post 态新锚 C7C=[$C7C] 长度 ${#C7C} ≠ 8 ⇒ post 态印不出新锚就是假话（坑 662）"
  case "$C7C" in *[!0-9a-f]*) die "post 态新锚 C7C=[$C7C] 含非 16 进制字符（坑 655）";; esac
  [ "$C7C" = "${NEWC:0:8}" ] || die "判定行新锚 [$C7C] ≠ §7 现取 SUMS 新锚 [${NEWC:0:8}]（尺=awk 现取两侧）⇒ 出货值与判定行两套（红线②）"
else
  [ "$C7C" = "未换" ] || die "pre 态新锚槽应印「未换」而实测 [$C7C] ⇒ 态与锚自相矛盾（坑 662）"
fi
{ [ "$C0A" = "$NTOT" ] && [ "$C0B" = "$NR" ] && [ "$C0C" = "$NV" ] && [ "$C0F" = "$NSEGJ" ] \
  && [ "$C1A" = "$LOCK_GOT" ] && [ "$C1D" = "$TLINES_GOT" ] && [ "$C1E" = "$TSHA_GOT" ] \
  && [ "$C2A" = "${FACE_GOT[0]}" ] && [ "$C2B" = "${FACE_GOT[1]}" ] && [ "$C2C" = "${FACE_GOT[2]}" ] \
  && [ "$C2D" = "${FACE_GOT[3]}" ] && [ "$C2E" = "${FACE_GOT[4]}" ] && [ "$C2F" = "$SHA197_GOT" ] \
  && [ "$C3A" = "$NRD" ] && [ "$C3B" = "$RSTR" ] \
  && [ "$C4A" = "$ON" ] && [ "$C4E" = "$TEN" ] && [ "$C4F" = "$TE_SHA" ] && [ "$C4G" = "$NPAIR" ] \
  && [ "$C5A" = "$FULLGOT" ] \
  && [ "$C6A" = "$S6A" ] && [ "$C6B" = "$S6B" ] && [ "$C6C" = "$S6C" ] \
  && [ "$C6D" = "$S6D" ] && [ "$C6E" = "$S6E" ] && [ "$C6F" = "$S6F" ]; } \
  || die "判定行反抽与现取值不等：抽[$C0A $C0B $C0C $C0F|$C1A $C1D $C1E|$C2A $C2B $C2C $C2D $C2E $C2F|$C3A $C3B|$C4A $C4E $C4F $C4G|$C5A|$C6A $C6B $C6C $C6D $C6E $C6F|$C7A] / 现[$NTOT $NR $NV $NSEGJ|$LOCK_GOT $TLINES_GOT $TSHA_GOT|${FACE_GOT[*]} $SHA197_GOT|$NRD $RSTR|$ON $TEN $TE_SHA $NPAIR|$FULLGOT|$S6A $S6B $S6C $S6D $S6E $S6F|${ARTSHA0:0:8}]（坑 662）"
# §6 段的三把独立尺（少一把就退化成"印什么抽什么"）：分账恒等、状态词形、冻结↔现盘再取一次。
[ "$((C6C + C6D))" = "$C6B" ] || die "抽取侧漂离分账自相矛盾：集内 $C6C ＋ 例外 $C6D ≠ 漂离 $C6B ⇒ 判定行印的是两套数（坑 662）"
case "$C6F" in 新建固化|SAME) : ;; *) die "反抽起点盘状态 [$C6F] 不是 新建固化/SAME（尺=P6 词形捕获）⇒ 文案与尺脱钩（坑 646）";; esac
[ "$C6E" = "$(grep -c . "$MAN1")" ] || die "判定行新盘条数 [$C6E] ≠ 落盘现取 [$(grep -c . "$MAN1")] ⇒ 冻结后盘又被改（坑 662/528）"
[ "${C0D}/${C0E}" = "$NDELIV/${#DELIV[@]}" ] \
  || die "判定行的交付件点名 [$C0D/$C0E] ≠ §1 现取 [$NDELIV/${#DELIV[@]}]（尺=点名循环计数 × 清单长度）⇒ 满分写法会遮掉缺件（坑 668）"
[ "$((C0B + C0C))" = "$C0A" ] || die "判定行改动集段自相矛盾：仓内 $C0B + 面树 $C0C ≠ 并集 $C0A（§1 已用去重尺证过两侧不相交）（坑 662）"
[ "$((C4C + C4D))" = "$C4B" ] || die "判定行 order191 段自相矛盾：通过 $C4C + 失败 $C4D ≠ 臂数 $C4B（坑 662）"
[ "$(printf '%s\n' "$C3B" | tr '/' '\n' | grep -c .)" = "$(printf '%s\n' $ARMS_RED | grep -c .)" ] \
  || die "判定行逐臂串 [$C3B] 的项数 ≠ 红臂清单 $(printf '%s\n' $ARMS_RED | grep -c .) 条（尺=按 / 切分实测）⇒ 臂与数不齐（坑 648②）"
[ "${#C3B}" = "${#RSTR}" ] || die "判定行逐臂串长度 ${#C3B} ≠ 现取 ${#RSTR} ⇒ 抽取错位（坑 648②）"
say "$JLINE"
grep -q '^CLOSE197: OK ' "$LOG" || { echo "FATAL 判定行没落盘（坑 179③）LOG=$LOG"; exit 1; }
chown zen:zen "$LOG" "$O/close197.rid" 2>/dev/null
DONE=1
echo done
