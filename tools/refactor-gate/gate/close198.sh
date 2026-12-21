#!/bin/bash
# 批 195 收盘自证腿（脚本号 = 批号 + 3 ⇒ 198；fork 自 gate/close197.sh，它 fork 自 close195.sh＝批 192 的重链形）。
#   上游：step198.sh（入树链）+ rebase198.sh（基线重定）；下游：art198.sh（工件重建腿）。
# 顺序耦合（坑 649）：本腿读上一批工件痕（art197.log）判"起点未漂"，而 art198 会在本腿之后换工件
#   ⇒ §7 的 pre 态只在 art198 之前有效；本批换了工件，所以 pre 态的语义是"起点 = 批 194 出货态"，
#     不是"现在没换"。重跑本腿请同行前缀赋值 ART_STATE=post（§7 换锚继续有牙，不整条跳过）。
# 本腿干三件事（都不重算 step198 的重活，只**独立复读 + 与现盘再算撞平**）：
#   §0 step198 判定行现取逐段反抽，且抽出的值必须由本腿**自己再算一遍**（不是拿日志自比，坑 668）；
#   §2 面↔痕交叉：teeth198a 十条红臂的红集合里每条判据名必须在 198A 源文件里真实存在、且逐臂条数
#      撞平 teeth198a.sh 里声明的字面预期（WANT_T*，脚本侧声明 vs 盘上实测＝两侧不同来源）；
#      198A 的判据名有两种落点（5 条写成 check("hk198/名")、40 条是 HK_ROWS 的 HkVec("名", …) 由循环展开）
#      ⇒ 尺必须两形都认，只认 check( 形会把 40 条向量判成"红因不在被测面上"（坑 638/653 的反向）；
#      另含面内结构盲区自证（handshake / VerifyHostKey 出现 0 处 ⇒ 调用点层归源形尺 vshape198，不是归行为面）；
#   §6 起点盘 tree197 漂离逐件归因 + 新建 tree198（覆盖账：本批改动件必须逐条在盘，否则"起点未漂"恒真，
#      这是批 189 立的挂账 #179；tree197 现取 69 条，由批 194 收盘固化）。
# 纪律：sha256 前 12（坑 655，且取完验形）；判定行计数现取（坑 648①）；整行锚定 + 单值断言（坑 648②）；
#   判定行模板与抽取尺单源 + 开局往返自校（坑 672，本批 r2 实测坏尺白烧 20 分钟）；归档只建不改（坑 528）；
#   多流比较一律 <(...)（坑 660）且**操作数位上不许放 here-string**、取 rc 必须现断言（坑 691）；
#   C locale 字符类只放 ASCII（坑 664）。
set -u
export LC_ALL=C
[ "$(id -u)" = 0 ] || { echo "FATAL 本腿必须以 root 启动（内部自带 runuser，坑 529）uid=$(id -u)"; exit 1; }
G=${G:-/home/zen/cjtmp/gate}
O=$G/out
EXPECT=${CLOSE198_EXPECT:-/home/zen/cjtmp}
LOG=$O/close198.log
case "$O" in
  "$EXPECT"/*) : ;;
  *) echo "FATAL 落点越界（坑 656）O=$O 不在前缀 $EXPECT 内；沙箱跑请同行前缀赋值 G=… 或 CLOSE198_EXPECT=…"; exit 1 ;;
esac
exec 9>/tmp/close198.lock
flock -n 9 || { echo "FATAL 已有另一条 close198 持锁（坑 435）"; exit 1; }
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
RID="c$(date +%Y%m%d%H%M%S)-$$"; echo "$RID" > "$O/close198.rid"
DONE=0
trap 'rc=$?; [ "$DONE" = 1 ] || say "CLOSE198: NEEDS-LOOK rid=$RID（收尾未通过，红因见上方 FATAL 行，坑 561）"' EXIT
REPO=${REPO:-/home/zen/MiaoMeng/miaomeng}
GG=$REPO/tools/refactor-gate/gate
REC=$REPO/tools/refactor-gate/records
GST=$REPO/tools/refactor-gate/stage
VFACEROOT=${VFACEROOT:-/home/zen/MiaoMeng/verify}
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }
BASE=${CLOSE198_BASE:-89a76fd}         # 批 194 收盘锚（④）
SRC1=src/transport/ssh/transport.cj    # 本批第一件：KEX_ECDH_REPLY 分支无条件验签、验签先于 hostKeys 比对
SRC2=src/transport/ssh/key.cj          # 本批第二件：验签侧整段（VerifyHostKey 公共入口 + SPKI/DER 重建 + EVP FFI）
SSH0=src/adapter/outbound/ssh.cj       # 本批**零动**件，另有锚（§3 还原腿与 §0 归因都撞它，防"顺手改了第三件"）
FACE198=$VFACEROOT/src/t_hostkey198.cj
VS198=$GG/vshape198.py                 # 源形尺（调用点层 15 条，面盲区由它补）
MAIN198=$VFACEROOT/src/main.cj
# 注册锚（工单 SSH-198 §4：main.cj 1261->1276，冒烟块 1 + 调用点 2）。上一形只抽不撞（坑 638），
#   且"起点 1261"若只有常量就是自己掩护自己 ⇒ 另开批 194 痕通道（step197.log 的「197A 账」行尾）对撞。
MAIN198_PRE=${MAIN198_PRE:-1261}; MAIN198_POST=${MAIN198_POST:-1276}
TUN=$REPO/src/tunnel/tunnel.cj
WANT_TLSHA=${WANT_TLSHA:-581983240380}; WANT_TLINES=${WANT_TLINES:-1337}; WANT_NPUB=${WANT_NPUB:-6}
WANT_LOCK=${WANT_LOCK:-730}; WANT_TLOCK=${WANT_TLOCK:-25}; WANT_LD=${WANT_LD:-0}
SHA185=${SHA185:-aff532c3dbb6}; SHA189=${SHA189:-59634405ec69}; SHA190=${SHA190:-756aa1daa8a8}
SHA195=${SHA195:-63851cb005cf}; SHA196=${SHA196:-5f0768c231d8}; SHA197=${SHA197:-d637fd3fa2b2}
SHA198=${SHA198:-190bdca829a4}         # 198A 面锚（§0 现取撞它，不撞即 miss）
WANT_SSH_SHA=${WANT_SSH_SHA:-dcd49fda299e}; WANT_SSH_LINES=${WANT_SSH_LINES:-250}
WANT_TR_SHA=${WANT_TR_SHA:-83fa80c7ea7b}; WANT_TR_LINES=${WANT_TR_LINES:-906}
WANT_KEY_SHA=${WANT_KEY_SHA:-2bf0aa5afa75}; WANT_KEY_LINES=${WANT_KEY_LINES:-442}
WANT198=${WANT198:-45}; WANT_GROUPS=${WANT_GROUPS:-3/9/13/12/6/2}; VS_N=${VS_N:-15}
ORDER_N=${ORDER_N:-9}; TE_N=${TE_N:-8}; TE_SHA_WANT=${TE_SHA_WANT:-c180609b2f4e}
TEETH_N=${TEETH_N:-10}
MAN0=${MAN0:-$REC/tree197.manifest}; WANT_MAN0=${WANT_MAN0:-69}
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
#   首版草稿 `grep -nE 'comm [^|;]*<<<'` 两边都错——它漏掉真坏的 step198.sh:455（串里有 `|`，字符类就断了），
#   又误伤四条安全形（close198 自己的 :549/:560/:571 与注释行）⇒ 一把过松又过严的尺会把红记成噪声（坑 638 反形）。
#   现尺 = 逐字符扫括号深度与引号态，只在**与 comm/join/diff 同一层**出现顶层 `<<<` 时命中；
#   ` - ` 出现则放行（`comm -23 - <<<"$x"` 里 stdin 是合法操作数）；整行注释与 NS-Probe 标记行跳过。
SUSE=( step198.sh rebase198.sh close198.sh art198.sh teeth198a.sh order191.sh )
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
NSIX=$(printf '%s\n' "$NSCAN" | sed -nE 's/^ *NSHIT ([^:]+):.*/\1/p' | grep -cE '^(step198|rebase198|close198|art198|teeth198a|order191)\.sh$')
NSCANN=$(printf '%s\n' "$NSCAN" | sed -nE 's/^NSCAN ([0-9]+)$/\1/p' | tail -1)
[ -n "${NSCANN:-}" ] || die "坑 691 扫描器没印出总数行（尺=整行锚定抽 NSCAN）⇒ 该腿没跑，不许记 0（坑 536/648②）"
[ "$NSCANN" = "$(printf '%s\n' "$NSCAN" | grep -c '^  NSHIT ')" ] \
  || die "坑 691 扫描器自相矛盾：总数 $NSCANN ≠ 命中行实计 $(printf '%s\n' "$NSCAN" | grep -c '^  NSHIT ')（坑 648②）"
[ "${NSIX:-0}" = 0 ] || die "本批六件链里有 here-string 占 comm/join/diff 操作数位的形（实测 $NSIX 条）：$(printf '%s\n' "$NSCAN" | grep '^  NSHIT ' | grep -E 'step198|rebase198|close198|art198|teeth198a|order191' | tr '\n' '|')（尺=括号深度+引号态同层判定，坑 691）"
SLEG=$(printf '%s\n' "$NSCAN" | grep '^  NSHIT ' | sed -E 's/^ *NSHIT ([^:]+):.*/\1/' | LC_ALL=C sort -u | tr '\n' ' ')
say "  开局文本哨兵（坑 691）：正证腿 rc≠0 在位｜六件链（点名 $SNSCANN_FILES 件）命中 0｜全 gate 目录残留 $NSCANN 条 [$SLEG]（历史件带病另账，见记录件 §九，本腿不 die）"
FACES0=${FACES0:-$O/faces.pre197.txt}; FACES1=${FACES1:-$O/faces.pre198.txt}
ART_PREV=${ART_PREV:-$O/art197.log}      # 上一批（批 194 重建腿）工件痕，本腿在它之后、art198 之前跑（坑 649）
ARTSHA_PRE=${ARTSHA_PRE:-21d902a0b66d}  # 批 194 出货态 core（Δ core +2976 的重建件）
ARTCLI_PRE=${ARTCLI_PRE:-d5cb38a1fca6}  # 批 194 出货态 cli（Δ cli +7056 的重建件）
ARTWRAP_PRE=${ARTWRAP_PRE:-329280dcb2f1} # 批 194 出货态 wrapper（自批 178 起未换，本批也不换）
# wrapper 锚源在常量区定义一次：§0 的 art_anchor_wrap 红因文案要引用它，而 §7 才用到锚值——
#   定义晚于消费在 set -u 下的表现是"红因分支自己崩腿"（bash 直接 exit 1，既无 FATAL 也无判定行）。
ART_WRAPLOG=${ART_WRAPLOG:-$O/art196.log}
LINES_BASE0=${LINES_BASE0:-128109}      # 批 194 收盘的 lines 锚＝本批起点（§0 撞 step198 印的起点值）
WANT_SITE_N=${WANT_SITE_N:-1897}         # 站点条数锚：本批主张位移不改条数（step198 §1c 已钉，本腿复读）
# 本批"声明会漂"的**并账键**单一出处（§0 撞平、§8 并账、§8 条数尺三处共用；批 194 把它抄成四处字面量，
#   换批只要漏一处就是判定行内部自相矛盾，坑 662）。批 195 实测漂 5 键，剥 head（环境快照键，TODO-M1 未拍板
#   故只回显不并账）后剩 4 条 ⇒ fqn_vector_verify_coverage 本批**不漂**（198A 不含 netip.Addr 这个 token，
#   由 step198 §1c 的 else 分支钉住"未漂也是量出来的"），照抄批 194 的三条清单会当场红在归因侧。
WANT_CHG_KEYS=${WANT_CHG_KEYS:-array_index_writes_sites,lines,module_edges,pkg_edge_list}
MKMAN=${CLOSE198_MKMAN:-1}
SELF=${CLOSE198_SELFTEST:-0}
case "$SELF" in 0|1) : ;; *) die "CLOSE198_SELFTEST=[$SELF] 只许 0/1（坑 489/659）" ;; esac

# ---- 判定行模板 + 抽取尺：单源，开局先往返自校（坑 672）----
JTMPL='CLOSE198: OK 验签入树已自证（src 2 件 + 新面 1 张 + 源形尺 1 件）｜改动集现取 %s 件（仓内 %s 件 / 面树归因 %s 件）交付件点名 %s/%s｜step198 反抽 %s 段与现盘再算逐位等值｜三账 %s/%s/%s，tunnel 零动 %s 行 %s｜七面 sha 六旧 %s/%s/%s/%s/%s/%s + 198A %s｜面↔痕交叉 面臂 %s 条尺臂 %s 条并集判据名各自全在面件/源形尺、逐臂 %s 撞平 teeth 声明、命名空间纯净 %s/%s｜order191 锚 %s 臂账实测 %s/%s/%s 牙串 %s 条 %s 台架==仓内对拍 %s 件｜全量三轮 %s/轮 fail=0 且比本批 src 新｜起点盘 tree197 %s 条漂离实测 %s 件＝集内 %s ＋ 例外归因 %s、未登记 0、新盘 tree198 %s 条（%s）｜工件态 %s %s 枚 旧锚 %s 新锚 %s'
jbuild(){ printf "$JTMPL" "$@"; }
# 字符类一律 ASCII（坑 664/676d）：本腿 export LC_ALL=C，`[^｜]` 会被按字节取补，而中文标题里的
#   「（」本身含 0xEF 字节 ⇒ 这类"看着省事"的否定类会把 P0 变成永不命中的死尺。段首用整串字面锚。
P0='s/^CLOSE198: OK 验签入树已自证（src 2 件 \+ 新面 1 张 \+ 源形尺 1 件）｜改动集现取 ([0-9]+) 件（仓内 ([0-9]+) 件 \/ 面树归因 ([0-9]+) 件）交付件点名 ([0-9]+)\/([0-9]+)｜step198 反抽 ([0-9]+) 段与现盘再算逐位等值｜.*/\1 \2 \3 \4 \5 \6/p'
P1='s/^.*｜三账 ([0-9]+)\/([0-9]+)\/([0-9A-Za-z]+)，tunnel 零动 ([0-9]+) 行 ([0-9a-f]{12})｜.*/\1 \2 \3 \4 \5/p'
P2='s/^.*｜七面 sha 六旧 ([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12}) \+ 198A ([0-9a-f]{12})｜.*/\1 \2 \3 \4 \5 \6 \7/p'
P3='s/^.*面↔痕交叉 面臂 ([0-9]+) 条尺臂 ([0-9]+) 条并集判据名各自全在面件\/源形尺、逐臂 ([0-9\/]+) 撞平 teeth 声明、命名空间纯净 ([0-9]+)\/([0-9]+)｜.*/\1 \2 \3 \4 \5/p'
P4='s/^.*｜order191 锚 ([0-9]+) 臂账实测 ([0-9]+)\/([0-9]+)\/([0-9]+) 牙串 ([0-9]+) 条 ([0-9a-f]{12}) 台架==仓内对拍 ([0-9]+) 件｜.*/\1 \2 \3 \4 \5 \6 \7/p'
P5='s/^.*｜全量三轮 ([0-9]+)\/轮 fail=0 且比本批 src 新｜.*/\1/p'
P6='s/^.*｜起点盘 tree197 ([0-9]+) 条漂离实测 ([0-9]+) 件＝集内 ([0-9]+) ＋ 例外归因 ([0-9]+)、未登记 0、新盘 tree198 ([0-9]+) 条（(新建固化|SAME)）｜.*/\1 \2 \3 \4 \5 \6/p'
P7='s/^.*｜工件态 (pre|post) ([0-9]+) 枚 旧锚 ([0-9a-f]{8}) 新锚 (未换|[0-9a-f]{8})$/\1 \2 \3 \4/p'
jextract(){ local L=$1
  { sed -nE "$P0" <<<"$L"; sed -nE "$P1" <<<"$L"; sed -nE "$P2" <<<"$L"; sed -nE "$P3" <<<"$L"
    sed -nE "$P4" <<<"$L"; sed -nE "$P5" <<<"$L"; sed -nE "$P6" <<<"$L"; sed -nE "$P7" <<<"$L"; } | tr '\n' ' ' | sed 's/ *$//'
}
# 样板 41 词元＝模板 %s 位数（P0..P7 六+五+七+五+七+一+六+四）：数值槽两两不同值 ⇒
#   任何错位/漏位都会在反抽串上现形（坑 672/648②）；
#   七面 sha 用真锚（形要对得上 [0-9a-f]{12}），逐臂槽用「14/15/…/23」词形，尾四槽按值形枚举。
DJ=(2 3 4 5 6 7 8 9 10 11 581983240380 \
    aff532c3dbb6 59634405ec69 756aa1daa8a8 63851cb005cf 5f0768c231d8 d637fd3fa2b2 190bdca829a4 \
    12 13 14/15/16/17/18/19/20/21/22/23 24 25 26 27 28 29 30 9d8c7b6a5f4e 31 32 \
    33 34 35 36 37 新建固化 post 38 e1b6d159 abcd1234)
[ "$(printf '%s' "$JTMPL" | grep -o '%s' | wc -l)" = "${#DJ[@]}" ] \
  || die "模板 %s 位数实测 $(printf '%s' "$JTMPL" | grep -o '%s' | wc -l) ≠ 样板词元 ${#DJ[@]} ⇒ 判定行会漏位（坑 648②）"
for w in "${DJ[@]}"; do case "$w" in *%*) die "样板词元含百分号（[$w]）⇒ 污染 printf 格式串";; esac; done
GOT=$(jextract "$(jbuild "${DJ[@]}")")
[ "$GOT" = "${DJ[*]}" ] || die "判定行往返自校不过：抽出 [$(cslice "$GOT" 240)] ≠ 样板 [$(cslice "${DJ[*]}" 240)] ⇒ 尺子与文案脱钩，本腿不配开跑（坑 672/648②）"
NSEGD=$(awk -F'｜' '{print NF}' <<<"$(jbuild "${DJ[@]}")")
[ "$NSEGD" = 10 ] || die "样板段数实测 $NSEGD ≠ 10（尺=awk -F'｜' NF）"
say "落点 O=$O LOG=$LOG 前缀=$EXPECT RID=$RID 起点=$BASE 仓=$REPO 面树=$VFACEROOT｜判定行往返自校 ${#DJ[@]} 词元/$NSEGD 段 通过（坑 672）"

# ---- 十臂红集合的现盘尺：§0 用它撞 step198 印的串、§2 用它撞 teeth198a.sh 的 MUST_*/NEVER_* 声明 ----
#   同一份 .red、两个对照侧（上游腿判定行 / 驱动脚本文本声明），所以不是同源自证（坑 668）。
#   本批 teeth198a 是 5 面臂 + 5 尺臂：面臂红名落在 198A 面件（前缀 hk198/），尺臂红名落在源形尺
#   vshape198.py（前缀 vshape198.）⇒ 两侧并集分开计，混成一个集合就没法证"命名空间纯净"。
FACE_ARMS='E_decoy A_bytes32 B_oid C1_sigtrail C2_hktrail'
SHAPE_ARMS='D_gate F_arg G_drop H_after_sessid I_onlylog'
ARMS_ALL="$FACE_ARMS $SHAPE_ARMS"
RSTR=""; RSTR_F=""; RSTR_S=""; NTOT_RED=0; NTOT_F=0; NTOT_S=0
NFA=$(printf '%s\n' $FACE_ARMS | grep -c .); NSA=$(printf '%s\n' $SHAPE_ARMS | grep -c .)
NAA=$(printf '%s\n' $ARMS_ALL | grep -c .)
[ "$((NFA + NSA))" = "$NAA" ] || die "臂表自相矛盾：面臂 $NFA ＋ 尺臂 $NSA ≠ 全集 $NAA（尺=三串各自 grep -c .）⇒ 有臂同时落在两侧或漏侧（坑 648②）"
[ "$NAA" = "$TEETH_N" ] || die "臂表实测 $NAA 条 ≠ 锚 \$TEETH_N=$TEETH_N（尺=同名 .red 的臂名表计数）⇒ 上游多跑/少跑了一臂而判定行没跟上（坑 648①）"
for _a in $ARMS_ALL; do
  # 存在性检查必须在**函数调用之外**做：`die` 在 $(…) 里只退子 shell，父进程拿到的是
  # 一句中文错误串，下一句 $((NTOT_RED + _n)) 直接炸成"算术语法错"⇒ 红因被伪装成尺子坏了（批 194 沙箱实测）。
  # 诱饵臂 E_decoy 的合法读数就是"零行"（文件在、内容为换行）⇒ 用 -e 而不是 -s，零行由下面的计数现印，不当缺件。
  [ -e "$O/teeth198a.$_a.red" ] || die "缺 $O/teeth198a.$_a.red（坑 536）⇒ 臂 $_a 没有读数，红集合尺断了，不许记零红"
  _n=$(grep -c . "$O/teeth198a.$_a.red")
  case "$_n" in ''|*[!0-9]*) die "臂 $_a 的红条数 [$_n] 非纯数字（尺=grep -c .）⇒ 计数尺坏了（坑 646）";; esac
  RSTR="${RSTR:+$RSTR/}$_n"; NTOT_RED=$((NTOT_RED + _n))
  case " $FACE_ARMS " in *" $_a "*) NTOT_F=$((NTOT_F + _n)); RSTR_F="${RSTR_F:+$RSTR_F/}$_n";;
                          *) NTOT_S=$((NTOT_S + _n)); RSTR_S="${RSTR_S:+$RSTR_S/}$_n";; esac
done
# step198 的两槽串自带 "N条=" 前缀（它在 1063-1066 行自己校验过前缀数与词元数一致）⇒
#   本腿的对照串必须同形再撞，否则 xjFACE="5条=0/1/2/1/3" 对上裸串 "0/1/2/1/3" 是当批永红（坑 653）。
RSTR_F="$NFA条=$RSTR_F"; RSTR_S="$NSA条=$RSTR_S"
[ "$(printf '%s' "$RSTR_F" | tr '/' '\n' | grep -c .)" = "$NFA" ] || die "面臂串 [$RSTR_F] 词元实计 ≠ $NFA（尺=串内切分）⇒ 累加环漏臂（坑 648①）"
[ "$(printf '%s' "$RSTR_S" | tr '/' '\n' | grep -c .)" = "$NSA" ] || die "尺臂串 [$RSTR_S] 词元实计 ≠ $NSA（同上）"
chknum NTOT_F "$NTOT_F"; chknum NTOT_S "$NTOT_S"
NUNION_F=$(for _a in $FACE_ARMS; do cat "$O/teeth198a.$_a.red"; done | LC_ALL=C sort -u | grep -c .)
NUNION_S=$(for _a in $SHAPE_ARMS; do cat "$O/teeth198a.$_a.red"; done | LC_ALL=C sort -u | grep -c .)
[ "$NUNION_F" -le "$NTOT_F" ] || die "面臂红并集 $NUNION_F > 逐臂合计 $NTOT_F（尺=grep -c × sort -u）⇒ 计数尺坏了（坑 648②）"
[ "$NUNION_S" -le "$NTOT_S" ] || die "尺臂红并集 $NUNION_S > 逐臂合计 $NTOT_S（尺同上）⇒ 计数尺坏了（坑 648②）"
NUNION=$((NUNION_F + NUNION_S))
NRD="$NUNION"
# 并集这把尺只钉自己的界内恒等式（单臂最大 ≤ 并集 ≤ 逐臂合计）：它是**判据名去重数**，
#   与 step198 判定行里"互异 N/N"（红集合两两不同的**臂数**）是两个量，拿一个撞另一个就是当批永红（坑 710）。
MAXARM=$(for _a in $ARMS_ALL; do grep -c . "$O/teeth198a.$_a.red"; done | LC_ALL=C sort -n | tail -1)
chknum MAXARM "$MAXARM"
[ "$NRD" -ge "$MAXARM" ] || die "红名并集 $NRD < 单臂最大红条 $MAXARM（尺=同名 .red 逐臂 grep -c × sort -n 取尾）⇒ 并集尺断了（坑 648②）"
[ "$NRD" -le "$NTOT_RED" ] || die "红名并集 $NRD > 逐臂合计 $NTOT_RED（尺=同一批 .red 的两把计数）⇒ 计数尺坏了（坑 648②）"

miss=""
say "== 0) step198 判定行现取复读 + 逐段与本腿再算值撞平 =="
SL=$O/step198.log
[ -s "$SL" ] || die "缺 $SL 或零字节（坑 536）⇒ 入树腿没跑，本腿没有对象"
nAB=$(grep -cE '^STEP198 ABORT' "$SL"); [ "$nAB" = 0 ] || die "step198.log 含 ABORT 痕 $nAB 行 ⇒ 前置未齐就没跑全量，本腿不得替它记绿（坑 499）"
nOKs=$(grep -cE '^STEP198: OK ' "$SL"); [ "$nOKs" = 1 ] || miss="$miss step198 判定行命中 $nOKs ≠ 1（坑 561）"
nNLs=$(grep -cE '^STEP198: NEEDS-LOOK' "$SL"); [ "$nNLs" = 0 ] || miss="$miss step198.log 含 NEEDS-LOOK 兜底痕 $nNLs 行 ⇒ 与判定行并存，作废（坑 561）"
nSelf=$(grep -cE '^\[SELFTEST\]' "$SL"); [ "$nSelf" = 0 ] || miss="$miss step198.log 行首 SELFTEST 标记 $nSelf 行（坑 489/659）"
S0L0=$(sed -nE 's/^落点 O=([^ ]+) .*/\1/p' "$SL" | head -1)
[ "$S0L0" = "$O" ] || die "step198.log 落点 [$S0L0] ≠ 本腿 \$O [$O]（尺=整行锚定 + 等值）⇒ 沙箱痕不作正式证据（坑 656/660）"
SJ=$(grep -m1 '^STEP198: OK ' "$SL")
NSEGJ=$(awk -F'｜' '{print NF}' <<<"$SJ"); chknum NSEGJ "$NSEGJ"
# 段数尺换钉（批 192 实测）：旧写法拿**本腿**模板段数（10）去量 **step198** 的段数（9）——两条腿的
#   判定行本来就该有各自的段数，这是伪耦合，且它把"上游腿文案改了"误报成"段锚不同源"（红因在尺，坑 676c）。
#   新尺钉 step198 **自己首行的往返自校串**（它声明"段数 A/B"）：A==B 证它自校自洽，NSEGJ==A 证它的
#   判定行与它自己的模板同形；出处是 step198.log，与本腿模板无关，且属"更早的冻结出处"（坑 668）。
SELT=$(sed -nE 's/.*（段数 ([0-9]+)\/([0-9]+)、.*/\1 \2/p' "$SL" | head -1)
[ -n "$SELT" ] || die "step198.log 里抽不出自校声明的「段数 A/B」（尺=sed 行内锚，首行实测 [$(head -1 "$SL" | cut -c1-70)]）⇒ 上游腿的自校串形变了，先怀疑尺（坑 653）"
read -r SA SB <<<"$SELT"
[ "$SA" = "$SB" ] || die "step198 自校声明段数 $SA/$SB 两侧不等（尺=同一行反向抽取）⇒ 它自己的段锚就不自洽（坑 648②）"
[ "$NSEGJ" = "$SA" ] || die "step198 判定行实测段数 $NSEGJ ≠ 它自校声明的 $SA（出处=step198.log 首行与判定行两处，非本腿模板）⇒ 上游腿判定行与模板脱钩（坑 646）"
# 本腿自己再算一遍 step198 的四把尺（日志的数只有被独立复算才有意义，坑 668）
LOCK_GOT=$(grep -rn --include='*.cj' -o '\.lock()' "$REPO/src" | wc -l)
TLOCK_GOT=$(grep -o '\.lock()' "$TUN" | wc -l)
TLINES_GOT=$(wc -l < "$TUN"); TSHA_GOT=$(hex12 "$TUN") || die "tunnel.cj sha12 取形失败"
LD_GOT=$(python3 -c "import json;print(json.load(open('$O/facts.198.json'))['lockdial_total'])" 2>/dev/null)
[ -n "${LD_GOT:-}" ] || die "从 $O/facts.198.json 取不出 lockdial_total ⇒ §0 的复算断了（坑 536）"
[ "$LD_GOT" = "$WANT_LD" ] || miss="$miss facts.198 的 lockdial_total=$LD_GOT ≠ 锚 $WANT_LD（站点账基线 0，新增即红）"
NPUB_GOT=$(grep -c '^[[:space:]]*publishSnapshot(snap)$' "$TUN")
SHA198_GOT=$(hex12 "$FACE198") || die "198A sha12 取形失败"
# 基数尺与面构造**同源**（坑 700）：向量条数由 HkVec 行现取，前提/表自洽由"向量循环前后"的 check 行数现取。
#   批 194 那把 grep 'check("ssh198/' 是 197A 的形（判据逐条写死），本批 198A 是循环模板 ⇒
#   照搬过来是一条**没有落点的假尺**（sed 派生带来的，不是被测件红了）。
N_ROWS=$(grep -c '^    HkVec(' "$FACE198")
[ "$N_ROWS" -gt 0 ] || die "抽不出 HkVec 行数（实测 $N_ROWS）⇒ 面形与本批登记不符，基数尺没有落点（坑 646）"
LOOP_AT=$(grep -nE '^    for \(v in HK_ROWS\) \{' "$FACE198" | tail -1 | cut -d: -f1)
[ -n "$LOOP_AT" ] || die "抽不出向量循环行号 ⇒ 前提/表自洽两组没边界（坑 646）"
N_PREM=$(awk -v L="$LOOP_AT" 'NR<L && /^    check\("hk198\//{c++} END{print c+0}' "$FACE198")
N_TAB=$(awk -v L="$LOOP_AT" 'NR>L && /^    check\("hk198\//{c++} END{print c+0}' "$FACE198")
N_STATIC=$((N_ROWS + N_PREM + N_TAB))
# 六张旧面尺在本腿**独立复算**（step198 也印六面+新面，但拿日志自比不算证据，坑 668）
FACE_GOT=(); FNMISS=""
for pair in "t_realnest185.cj:$SHA185" "t_matchlock189.cj:$SHA189" "t_snapshot190.cj:$SHA190" "t_delay195.cj:$SHA195" "t_sshsess196.cj:$SHA196" "t_sshsess197.cj:$SHA197"; do
  fn=${pair%%:*}; want=${pair##*:}
  fp=$(find "$VFACEROOT/src" -name "$fn" | head -1)
  [ -n "$fp" ] && [ -s "$fp" ] || { FNMISS="$FNMISS $fn"; continue; }
  g=$(hex12 "$fp"); [ "$g" = "$want" ] || miss="$miss 旧面 $fn sha $g ≠ 锚 $want ⇒ 本批主张旧面零字节"
  FACE_GOT+=("$g")
done
[ "${#FACE_GOT[@]}" = 6 ] || die "旧面复算只凑出 ${#FACE_GOT[@]} 张（缺$FNMISS）⇒「sha 不换」这条没有被测对象（坑 536）"
[ "$SHA198_GOT" = "$SHA198" ] || miss="$miss 198A 现盘 $SHA198_GOT ≠ 本批锚 $SHA198 ⇒ 面件在入树腿之后被改形（坑 631）"
# 分组尺与 step198/teeth198a 同口径（坑 640）：取 HkVec 第二列（group 字段），不数判据名（坑 700 同族）
for g in ed25519 rsa ecdsa parse; do
  gv=$(grep -cE "^    HkVec\(\"[A-Za-z0-9._-]+\", \"$g\"" "$FACE198")
  [ "$gv" -gt 0 ] || miss="$miss 分组 $g 现取 $gv 条 ⇒ 面里这一组没了（尺=group 列正则，假白名单方向坑 638）"
  printf -v "G_$g" '%s' "$gv"
done
[ "$((G_ed25519 + G_rsa + G_ecdsa + G_parse))" = "$N_ROWS" ] \
  || miss="$miss 四组向量合计 $((G_ed25519 + G_rsa + G_ecdsa + G_parse)) ≠ 向量行 $N_ROWS ⇒ 有向量没归组，分组尺遮住了它（坑 700）"
GRP_GOT="$N_PREM/$G_ed25519/$G_rsa/$G_ecdsa/$G_parse/$N_TAB"
[ "$GRP_GOT" = "$WANT_GROUPS" ] || miss="$miss 分组尺实测 $GRP_GOT ≠ 锚 $WANT_GROUPS（尺=HkVec 的 group 列 + 循环前后 check 行数）"
[ $((N_PREM + N_ROWS + N_TAB)) = "$N_STATIC" ] \
  || miss="$miss 六组合计 $((N_PREM + N_ROWS + N_TAB)) ≠ 执行态判据 $N_STATIC ⇒ 分组尺漏件（假尺）"
# 源形尺 vshape198 的条数（面盲区由它补）：**锚量的是判据条数＝去重后的 rule 名**，不是 rule( 出现数。
#   主张七/八各写成 if/else 两分支（sessionId 锚缺失、key.cj 不在盘时也要记红），所以源形 rule( 出现
#   17 次而执行判据只有 15 条；拿出现数当锚就是把分支当成"多出来的牙"（首轮实测 17≠15 的假红＝坑 710）。
#   两把尺都现取、都在红因里印出来；重名只许成对（三处同名＝复制粘贴漏改，去重尺会把它遮成一条）。
#   **去重腿必须实测**：首版只写 `LC_ALL=C sort` 却在文案里说"去重现取"⇒ 17 条命中数被当成判据条数，
#   修完还是错的（坑 712）。故此处同时现取 抽取命中 $NA、行锚 $VS_OCC、去重 $VS_GOT 三个数并两两对撞。
VS_OCC=$(grep -cE '^[[:space:]]*rule\("vshape198\.' "$VS198")
VS_ALL=$(grep -oE 'rule\("vshape198\.[A-Za-z0-9_.-]+"' "$VS198" | sed -E 's/.*"([^"]+)"/\1/' | LC_ALL=C sort)
[ -n "$VS_ALL" ] || die "源形尺名抽取为空（尺=grep -oE rule 锚，件 $VS198）⇒ 抽取式与被测件形状脱钩，锚在空集上恒假（坑 646/536）"
NA=$(printf '%s\n' "$VS_ALL" | grep -c .)
VS_NAMES=$(printf '%s\n' "$VS_ALL" | LC_ALL=C uniq)
VS_GOT=$(printf '%s\n' "$VS_NAMES" | grep -c .)
VSDUP=$(printf '%s\n' "$VS_ALL" | LC_ALL=C uniq -c | awk '$1>2{printf "%s×%s ", $2, $1}')
[ -z "$VSDUP" ] || die "源形尺名出现次数 >2：[${VSDUP% }]（尺=grep -oE × uniq -c 现取）⇒ 不是 if/else 两分支的形，去重尺会把重复遮成一条（坑 648②）"
[ "$NA" = "$VS_OCC" ] || die "抽取命中 $NA 条 ≠ 行首 rule 锚 $VS_OCC 行（尺=同一件两把尺）⇒ 有 rule( 不在行首或一行两次，去重尺会把重复遮成一条（坑 648②）"
[ "$VS_GOT" -le "$NA" ] || die "去重后 $VS_GOT > 去重前 $NA（尺=sort 与 sort 后 uniq 两级计数）⇒ 去重腿根本没生效，红因文案在说假话（坑 712）"
[ "$VS_GOT" = "$VS_N" ] || miss="$miss 源形尺判据条数实测 $VS_GOT ≠ 锚 $VS_N（尺=rule 名去重现取 sort -u；同件 rule( 出现 $VS_OCC 处 / 抽取命中 $NA 条含 if/else 分支，不作锚）⇒ 牙少了没人说"
# 面盲区那条主张（handshake 在面件里 0 处）本腿自己量一遍，好让 §0 有独立对照侧（坑 668）。
#   VerifyHostKey 在面件里出现 **7** 处（工单 §4）——它不是盲区，而是"面直接喂报文级字节"的证据，
#   故只钉 handshake，别把两条并成一式（并了就成了"要么全 0 要么全 nonzero"的钝尺）。
HS_FACE=$(grep -c 'handshake' "$FACE198")
chknum HS_FACE "$HS_FACE"
[ "$HS_FACE" = 0 ] || miss="$miss 面件里 handshake 出现 $HS_FACE 处 ≠ 0 ⇒ 「调用点层测不到、只能由源形尺钉」的前提塌了，vshape198 的 $VS_N 条要重新归因（工单 SSH-198 §4）"
F198_LINES=$(wc -l < "$FACE198")
# lines 尺独立复算（与 baseline 的 lines 键同口径：src 下全部 .cj 拼接计数）
LINES_GOT=$(find "$REPO/src" -name '*.cj' -print0 | xargs -0 cat | wc -l)
SJLINE=$(printf '%s\n' "$SJ")
# 每把抽取尺**捕获组 ≤9**：sed 的替换段只认 \1..\9，第 10 组起被静默当字面量（坑 669，本批 step198 §5b
#   的 P8 实测踩过 ⇒ 这里同一族不再叠第二遍）。段与段之间用独立 sed，最后按判定行序拼。
# 段序与 step198 的 JTMPL 逐字对齐（改动集｜属主闸｜src 归因｜基线漂键｜三账｜六面｜新面｜注册｜面树｜
#   order191｜teeth198a｜工件起点｜全量三轮）；上游文案变了这里应当**红**（抽取式与实印形状脱钩）。
Q1=$(sed -nE 's/^STEP198: OK 改动集现取 ([0-9]+) 件（src 恰 ([0-9]+) 件，提交界 ([0-9a-f]{7})／未提交在算）｜属主闸 在盘 ([0-9]+) 件非 zen:zen 实测 ([0-9]+) 件｜.*/\1 \2 \3 \4 \5/p' <<<"$SJLINE" | tail -1)
Q1B=$(sed -nE 's/^.*｜src 归因 ([A-Za-z0-9_./-]+) \+([0-9]+)\/-([0-9]+) 与 ([A-Za-z0-9_./-]+) \+([0-9]+)\/-([0-9]+) 净额 ([0-9]+) 且 lines ([0-9]+)->([0-9]+)｜.*/\1 \2 \3 \4 \5 \6 \7 \8 \9/p' <<<"$SJLINE" | tail -1)
Q1C=$(sed -nE 's/^.*｜基线漂键实测 ([0-9]+) 条（([A-Za-z0-9_,]+)）各自带归因（站点位移 ([0-9]+) 条逐条撞 git diff 阶梯窗、净额对 ([0-9]+\/[0-9]+)、条数 ([0-9]+) 不变、新 import ([0-9]+) 行供养涨包对 ([0-9]+) 对）｜三账 .*/\1 \2 \3 \4 \5 \6 \7/p' <<<"$SJLINE" | tail -1)
Q2=$(sed -nE 's/^.*｜三账 ([0-9]+)\/([0-9]+)\/([0-9A-Za-z]+) 零动｜.*/\1 \2 \3/p' <<<"$SJLINE" | tail -1)
Q3=$(sed -nE 's/^.*｜六面 sha 不换 ([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})｜.*/\1 \2 \3 \4 \5 \6/p' <<<"$SJLINE" | tail -1)
Q4=$(sed -nE 's/^.*｜新面 198A ([0-9a-f]{12}) 执行态 ([0-9]+) 条 分组 ([0-9]+\/[0-9]+\/[0-9]+\/[0-9]+\/[0-9]+\/[0-9]+) 行数 ([0-9]+)｜.*/\1 \2 \3 \4/p' <<<"$SJLINE" | tail -1)
Q4B=$(sed -nE 's/^.*｜注册 冒烟 ([0-9]+) 调用点 ([0-9]+) main ([0-9]+)->([0-9]+) 行｜.*/\1 \2 \3 \4/p' <<<"$SJLINE" | tail -1)
Q4C=$(sed -nE 's/^.*｜面树 ([0-9]+) 件时间尺漂动 ([0-9]+) 件全归因、指纹新增 ([0-9]+) 改面 ([0-9]+)、起点盘 (SAME|新建固化)｜.*/\1 \2 \3 \4 \5/p' <<<"$SJLINE" | tail -1)
Q5=$(sed -nE 's/^.*｜order191 锚 ([0-9]+) 臂 实测 ([0-9]+)\/([0-9]+)\/([0-9]+) 两侧同字节 牙串 ([0-9]+) 条 ([0-9a-f]{12})｜.*/\1 \2 \3 \4 \5 \6/p' <<<"$SJLINE" | tail -1)
Q6=$(sed -nE 's/^.*｜teeth198a ([0-9]+) 臂 面臂红 ([0-9]+条=[0-9\/]+) 尺臂红 ([0-9]+条=[0-9\/]+) 恒等式面 ([0-9]+) 尺 ([0-9]+) 盲区 handshake ([0-9]+) 处 互异 ([0-9]+)\/([0-9]+) 还原 key\/transport\/face=[0-9a-f]{12}\/[0-9a-f]{12}\/[0-9a-f]{12} 撞现盘｜.*/\1 \2 \3 \4 \5 \6 \7 \8/p' <<<"$SJLINE" | tail -1)
Q6B=$(sed -nE 's/^.*｜teeth198a [0-9]+ 臂 面臂红 [0-9]+条=[0-9\/]+ 尺臂红 [0-9]+条=[0-9\/]+ 恒等式面 [0-9]+ 尺 [0-9]+ 盲区 handshake [0-9]+ 处 互异 [0-9]+\/[0-9]+ 还原 key\/transport\/face=([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12}) 撞现盘｜.*/\1 \2 \3/p' <<<"$SJLINE" | tail -1)
Q7=$(sed -nE 's/^.*｜工件起点未换 ([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})｜.*/\1 \2 \3/p' <<<"$SJLINE" | tail -1)
Q8=$(sed -nE 's/^.*｜全量三轮 pass=([0-9]+)\/轮 fail=0（基数 ([0-9]+)\+净增 ([0-9]+)）$/\1 \2 \3/p' <<<"$SJLINE" | tail -1)
for v in Q1 Q1B Q1C Q2 Q3 Q4 Q4B Q4C Q5 Q6 Q6B Q7 Q8; do
  [ "$(printf '%s\n' "${!v}" | grep -c .)" = 1 ] || die "step198 判定行抽取 $v 命中 $(printf '%s\n' "${!v}" | grep -c .) 行 ≠ 1（尺=整行锚定 sed -nE）⇒ 抽取式与实印形状脱钩（坑 648②/653）"
done
# 每段还要数词元：只断"恰一行"而少捕一槽时，read 会把尾部变量留空，后面 ${x:-?} 只是印个问号（坑 638 的静默没落点形）
for pair in "Q1:5" "Q1B:9" "Q1C:7" "Q2:3" "Q3:6" "Q4:4" "Q4B:4" "Q4C:5" "Q5:6" "Q6:8" "Q6B:3" "Q7:3" "Q8:3"; do
  _v=${pair%%:*}; _want=${pair##*:}; _got=$(printf '%s\n' "${!_v}" | wc -w)
  [ "$_got" = "$_want" ] || die "step198 判定行抽取 ${_v} 词元实测 ${_got} ≠ 声明 ${_want}（尺=wc -w）⇒ 抽取式少捕或文案改了形（坑 646/692）：[${!_v}]"
done
read -r x0NCHG x0SRC x0HEAD xOWN xOWNBAD <<<"$Q1"
read -r xS1 xA1 xD1 xS2 xA2 xD2 xNET xLOLD xLNEW <<<"$Q1B"
read -r xKEYN xKEYCSV xSHIFT xSHFNET xSITEN xIMP xEPAIRS <<<"$Q1C"
read -r xLOCK xTLOCK xLD <<<"$Q2"
read -r x185 x189 x190 x195 x196 x197 <<<"$Q3"
read -r x198 xN198 xGRP xF198L <<<"$Q4"
read -r xSMOKE xCALL xMPRE xMNOW <<<"$Q4B"
read -r xVF xDRIFT xVNEW xVCHG xVST <<<"$Q4C"
read -r xOANCH xON2 xOP2 xOF2 xTEN2 xTESH2 <<<"$Q5"
read -r xjNA xjFACE xjSHAPE xjWANT xjVSHA xjHS xjU xjRD <<<"$Q6"
read -r xjK xjTR xjF <<<"$Q6B"
read -r xAC xAL xAW <<<"$Q7"
read -r xFULL xBASEF xPLUS <<<"$Q8"
# ---- 撞平项逐条现取（RECS 由本腿自己 append，条数进判定行时取 ${#RECS[@]} 而不是写死，坑 648①）----
RECS=()
rec(){ RECS+=("$1"); }
# 漂键集↔并账集对撞：step198 印的是**原值漂动**键集（含 head 回显键，TODO-M1 未拍板故不并账），
# 本腿 §8 钉的是**并账变化键**集（豁免 head）。两把尺只差 head 这一条才互相印证；
# 只读 xKEYN/xKEYCSV 而不撞（批 194 首形）＝把抽到的值丢在地上，抽取式坏了也不红（坑 638/661）。
KS198=$(printf '%s\n' "${xKEYCSV:-}" | tr ',' '\n' | grep -vxE 'head|lex_stripped_files|lex_removed_ranges' | LC_ALL=C sort | paste -sd, -)
KSDBG=$(printf '%s\n' "$WANT_CHG_KEYS" | tr ',' '\n' | LC_ALL=C sort | paste -sd, -)
[ -n "$KSDBG" ] || die "本腿并账归因清单 [$WANT_CHG_KEYS] 抽形后为空（尺=tr/sort/paste）⇒ 归因侧没落点（坑 536）"
[ "$KS198" = "$KSDBG" ] && rec key_set \
  || miss="$miss step198 印的漂键集 [${xKEYCSV:-空}] 剥豁免键后 = [$KS198] ≠ 本腿并账归因 [$KSDBG]（尺=两侧同法 tr/sort/paste）⇒ 有一侧写死（坑 661/636）"
[ "${xKEYN:-}" = "$(printf '%s\n' "${xKEYCSV:-}" | tr ',' '\n' | grep -c .)" ] && rec key_count \
  || miss="$miss step198 印漂键条数 ${xKEYN:-空} ≠ 它自己印的键名串实计 $(printf '%s\n' "${xKEYCSV:-}" | tr ',' '\n' | grep -c .)（[$xKEYCSV]）⇒ 判定行内部自相矛盾（坑 648①）"
[ "${xLOCK:-}" = "$LOCK_GOT" ] && [ "$LOCK_GOT" = "$WANT_LOCK" ] && rec lock_total \
  || miss="$miss 三账 lock_total：step198 印 ${xLOCK:-空} / 本腿再算 $LOCK_GOT / 锚 $WANT_LOCK 三者未同值（尺=grep -rn --include='*.cj' -o '.lock()'）⇒ 两把尺不同源或锚过期"
[ "${xTLOCK:-}" = "$TLOCK_GOT" ] && [ "$TLOCK_GOT" = "$WANT_TLOCK" ] && rec tunnel_lock \
  || miss="$miss 三账 tunnel.lock：step198 印 ${xTLOCK:-空} / 本腿再算 $TLOCK_GOT / 锚 $WANT_TLOCK 三者未同值"
# tunnel.cj 本批主张**零动**：行数与 sha12 两条独立尺必须同时撞锚（只看行数会放过"等行数换内容"，
#   只看 sha 会放过"锚抄错批"；起点另由 §6 tree197.manifest 的漂离归因兜一遍，三处不同源）。
[ "$TLINES_GOT" = "$WANT_TLINES" ] && [ "$TSHA_GOT" = "$WANT_TLSHA" ] && rec tunnel_zero \
  || miss="$miss tunnel.cj 起点未换：现盘 $TLINES_GOT 行/$TSHA_GOT ≠ 锚 $WANT_TLINES 行/$WANT_TLSHA（尺=wc -l + sha256-12）⇒ 本批不该动隧道件（坑 651）"
[ "$NPUB_GOT" = "$WANT_NPUB" ] && rec publish_sites \
  || miss="$miss tunnel.cj 的发布点 $NPUB_GOT 处 ≠ 锚 $WANT_NPUB（尺=grep -c 行首 publishSnapshot(snap)）⇒ 六处写侧形变了，快照账要重定"
[ "${xLD:-}" = "$WANT_LD" ] && rec lockdial \
  || miss="$miss step198 印 lockdial=${xLD:-空} ≠ 锚 $WANT_LD（站点账基线 0，新增即红）"
[ "${x198:-}" = "$SHA198_GOT" ] && rec face198_sha \
  || miss="$miss step198 印 198A sha=${x198:-空} 而本腿再算 $SHA198_GOT ⇒ 面在入树腿之后又改过（坑 631）"
[ "${xN198:-}" = "$N_STATIC" ] && rec face198_count \
  || miss="$miss step198 印 198A 执行态 ${xN198:-空} 条而面文件实计 $N_STATIC"
[ "${xGRP:-}" = "$GRP_GOT" ] && rec face198_groups \
  || miss="$miss step198 印分组 ${xGRP:-空} ≠ 本腿按前缀再算 $GRP_GOT（尺=grep -c 组前缀）"
# ---- 注册账三通道（step198 判定行的 Q4B 四槽 + 本腿现算 + 批 194 痕）----
[ -s "$MAIN198" ] || die "缺 $MAIN198 或零字节（尺=-s）⇒ 注册三槽没有现算侧（坑 536）"
SMOKE_GOT=$(grep -cF 'VERIFY_ONLY") == "198A"' "$MAIN198")
CALL_GOT=$(grep -cF '    tHostKey198()' "$MAIN198")
MAIN_NOW_GOT=$(wc -l < "$MAIN198")
[ "${xSMOKE:-}" = "$SMOKE_GOT" ] && [ "$SMOKE_GOT" = 1 ] && rec reg_smoke \
  || miss="$miss 冒烟块：step198 印 ${xSMOKE:-空} / 本腿现算 $SMOKE_GOT / 主张 1 未同值（尺=grep -cF 字面锚）⇒ 只有全量尾巴没有冒烟，或反过来"
[ "${xCALL:-}" = "$CALL_GOT" ] && [ "$CALL_GOT" = 2 ] && rec reg_call \
  || miss="$miss 调用点：step198 印 ${xCALL:-空} / 本腿现算 $CALL_GOT / 主张 2（冒烟 + 全量各 1）未同值（尺=grep -cF 行首缩进锚）⇒ 面在套跑里没跑（假绿账）"
S197LOG=${S197LOG:-$O/step197.log}   # 出处可换形：干跑要喂变异痕，正式跑吃现盘（坑 656 的"先问落点"）
M197L=$(grep -c '^  197A 账' "$S197LOG" 2>/dev/null); M197L=${M197L:-0}
[ "$M197L" = 1 ] || die "批 194 痕 $O/step197.log 的「197A 账」行实测 $M197L 条 ≠ 1（整行前缀锚定）⇒ 注册起点行数没有独立出处（坑 638/648②）"
MAIN_PRE_LOG=$(sed -nE 's/^  197A 账.*｜main [0-9]+->([0-9]+) 行$/\1/p' "$S197LOG")
[ "$(printf '%s\n' "$MAIN_PRE_LOG" | grep -c .)" = 1 ] \
  || die "从 step197.log 抽出的注册起点行数非单值（实测 $(printf '%s\n' "$MAIN_PRE_LOG" | grep -c .) 条 值=[${MAIN_PRE_LOG}]）⇒ 捕获组没整行锚定（坑 648②）"
[ "${xMPRE:-}" = "$MAIN198_PRE" ] && [ "$MAIN_PRE_LOG" = "$MAIN198_PRE" ] && rec main_pre_pair \
  || miss="$miss 注册起点（批 194 收盘时的 main 行数）：step198 印 ${xMPRE:-空} / 批 194 痕现取 $MAIN_PRE_LOG / 本腿锚 $MAIN198_PRE 三者未同值（尺=常量 vs step197.log 的 197A 账行尾）⇒ 锚抄错批或起点被中途改过（坑 651/668）"
[ "${xMNOW:-}" = "$MAIN_NOW_GOT" ] && [ "$MAIN_NOW_GOT" = "$MAIN198_POST" ] \
  && [ "$((MAIN_NOW_GOT - MAIN_PRE_LOG))" = "$((MAIN198_POST - MAIN198_PRE))" ] && rec main_post_pair \
  || miss="$miss 注册现盘：step198 印 ${xMNOW:-空} / 本腿现算 $MAIN_NOW_GOT / 锚 $MAIN198_POST 未同值，或净增 $((MAIN_NOW_GOT - MAIN_PRE_LOG)) ≠ 声明净增 $((MAIN198_POST - MAIN198_PRE))（尺=批 194 痕起点 + wc -l 现盘）⇒ main.cj 里除 198A 注册还有改动没记账"
[ "${xS1:-}" = "$SRC1" ] && [ "${xS2:-}" = "$SRC2" ] && rec src_pair \
  || miss="$miss step198 印的 src 两件 [${xS1:-?}] [${xS2:-?}] ≠ 本批锚 [$SRC1] [$SRC2]（尺=判定行第二段两槽）"
[ "$(( ${xA1:-0} - ${xD1:-0} + ${xA2:-0} - ${xD2:-0} ))" = "${xNET:-x}" ] && rec net_identity \
  || miss="$miss step198 净额自相矛盾：(${xA1:-?}-${xD1:-?})+(${xA2:-?}-${xD2:-?}) ≠ ${xNET:-?}（坑 662）"
[ "${xLOLD:-}" = "$LINES_BASE0" ] && [ "${xLNEW:-}" = "$LINES_GOT" ] && rec lines_pair \
  || miss="$miss step198 印 lines ${xLOLD:-?}->${xLNEW:-?} ≠ 起点 $LINES_BASE0 / 现盘再算 $LINES_GOT（尺=find+cat+wc）"
[ "$(( ${xLOLD:-0} + ${xNET:-0} ))" = "${xLNEW:-0}" ] && rec lines_net \
  || miss="$miss lines 归因断：${xLOLD:-?} + 净 ${xNET:-?} ≠ ${xLNEW:-?}（坑 637/662）"
if [ "${x185:-}" = "${FACE_GOT[0]}" ] && [ "${x189:-}" = "${FACE_GOT[1]}" ] \
   && [ "${x190:-}" = "${FACE_GOT[2]}" ] && [ "${x195:-}" = "${FACE_GOT[3]}" ] \
   && [ "${x196:-}" = "${FACE_GOT[4]}" ] && [ "${x197:-}" = "${FACE_GOT[5]}" ] \
   && [ "${#FACE_GOT[@]}" = 6 ]; then rec six_faces \
   ; else miss="$miss step198 印的六面 sha [${x185:-?}/${x189:-?}/${x190:-?}/${x195:-?}/${x196:-?}/${x197:-?}] ≠ 本腿再算 [${FACE_GOT[*]}]（盘上 ${#FACE_GOT[@]} 张，须 6）"; fi
[ "$((xBASEF + xPLUS))" = "$xFULL" ] && rec full_identity \
  || miss="$miss step198 全量恒等式断：${xBASEF:-?} + ${xPLUS:-?} ≠ ${xFULL:-?}（坑 662）"
[ "${xPLUS:-}" = "$N_STATIC" ] && rec full_plus_face \
  || miss="$miss step198 净增 ${xPLUS:-空} ≠ 198A 执行态判据 $N_STATIC ⇒ 全量涨了但不是这张面涨的（坑 648①）"
# 槽名必须与 §0 的 `read -r x0NCHG x0SRC x0HEAD <<<"$J0"` 逐字一致：写成 ${xHEAD:-} 时 set -u 不报错
#   （`:-` 自己就是把"没这个变量"变成"空串"的默认值），于是这条永远拿空串去比 short7 ⇒ 当批永红，
#   而红因看着像"两条腿量了不同历史"（批 194 实测：rec 调用点 24 处、RECS 只 23 把，缺的正是这条）。
[ "${x0HEAD:-}" = "$(git -C "$REPO" rev-parse --short=7 "$BASE")" ] && rec commit_bound \
  || miss="$miss step198 印的提交界 ${x0HEAD:-空} ≠ 起点 $BASE 的 short7 $(git -C "$REPO" rev-parse --short=7 "$BASE")（尺=git rev-parse）⇒ 两条腿量的不是同一段历史"
[ "${xSITEN:-}" = "$WANT_SITE_N" ] && rec site_total \
  || miss="$miss step198 印站点条数 ${xSITEN:-空} ≠ 锚 $WANT_SITE_N（本批主张条数不变）"
# 段 2 的 numstat ↔ 段 3 的位移净额对：这是判定行**内部两段主张**的对撞（不是同槽自比，坑 668 不管这个形）。
#   旧文案写成"位移 12 条恒 +13"就是把总位移与单件净额并置成假等式（坑 662），改形成"逐件恒 +6/13"后必须有人钉住它。
[ "${xSHFNET:-}" = "$(( ${xA1:-0} - ${xD1:-0} ))/$(( ${xA2:-0} - ${xD2:-0} ))" ] && rec shift_net_pair \
  || miss="$miss step198 印位移净额对 [${xSHFNET:-空}] ≠ 同一条判定行段 2 的 numstat 净增 $(( ${xA1:-0} - ${xD1:-0} ))/$(( ${xA2:-0} - ${xD2:-0} ))（[${xA1:-?}/${xD1:-?}]、[${xA2:-?}/${xD2:-?}]）⇒ 两段文案互相打脸（坑 662/692）"
[ "${xSHIFT:-0}" -gt 0 ] && [ "${xSHIFT:-0}" -lt "${xSITEN:-0}" ] && rec shift_bounds \
  || miss="$miss step198 印位移条数 ${xSHIFT:-空} 不在 (0, ${xSITEN:-空}) 开区间内 ⇒ 要么没位移（尺子没落点，坑 638）要么条数被整树替换（坑 648②）"
# 现盘三件 sha：§0 与 §3 都要用，故只在这里取一次（坑 662 的跨节变量：定义点唯一、消费点各自断言）。
#   注意 §0 旧版把 SRC1/SRC2 读成 ssh.cj/transport.cj（批 194 的两件），本批 SRC1=transport、SRC2=key，
#   故变量名一并换掉——留着 NOW_SSH 这个名字撞 transport 的 sha，就是给下一批改名时埋雷。
NOW_TR=$(hex12 "$REPO/$SRC1") || die "现盘 transport.cj sha12 取形失败"
NOW_KEY=$(hex12 "$REPO/$SRC2") || die "现盘 key.cj sha12 取形失败"
NOW_FACE=$(hex12 "$FACE198") || die "现盘 198A 面件 sha12 取形失败"
say "  现盘三枚 sha12（本腿独立取）：key=$NOW_KEY transport=$NOW_TR face=$NOW_FACE"
[ "${xjNA:-}" = "$TEETH_N" ] && [ "${xjFACE:-}" = "$RSTR_F" ] && [ "${xjSHAPE:-}" = "$RSTR_S" ] && rec teeth_reds \
  || miss="$miss step198 印 teeth 臂数 ${xjNA:-?}（须 $TEETH_N）面臂红串 [${xjFACE:-?}] 尺臂红串 [${xjSHAPE:-?}] ≠ 本腿从同名 .red 现取的 [$RSTR_F]/[$RSTR_S]（尺=grep -c .）"
# 恒等式两槽（面 pass+fail==45、尺条数==15）与盲区槽（handshake 0 处）也要撞现盘：
#   不撞的话这三条由 step198 说了算，本腿的 WANT198/VS_N/HS_FACE 只是另一份平行主张（坑 668）。
[ "${xjWANT:-x}" = "$WANT198" ] && [ "${xjVSHA:-x}" = "$VS_N" ] && rec teeth_identity \
  || miss="$miss step198 印恒等式 面 ${xjWANT:-缺槽}==${xjWANT:-?} 尺 ${xjVSHA:-缺槽} ≠ 本腿基数尺 $WANT198 / 源形尺 rule 计数 $VS_N ⇒ 判定尺与面构造脱钩（坑 700）"
[ "${xjHS:-x}" = "$HS_FACE" ] && [ "${xjHS:-x}" = 0 ] && rec teeth_blind \
  || miss="$miss step198 印面盲区 handshake 出现 ${xjHS:-缺槽} 处 ≠ 本腿从面件现取 $HS_FACE 处（尺=grep -c handshake）⇒ 非 0 则调用点层可测，vshape198 那 $VS_N 条就成了重复账"
# "互异 10/10" 的两槽**都是臂数**（十臂红集合两两不同 ⇒ 分子=分母），不是并集条数；并集由本腿在 §2
#   独立现取（面 $NUNION_F ＋ 尺 $NUNION_S = $NRD 条判据名），它只对上"单臂最大 ≤ 并集 ≤ 逐臂合计"这把界内尺。
#   首轮红因就是把互异分母当成并集条数（10 ≠ 13）——两个量互撞，当批永红＝坑 710。
[ "${xjU:-x}" = "$TEETH_N" ] && [ "${xjRD:-x}" = "$TEETH_N" ] && rec teeth_union \
  || miss="$miss step198 印红集合互异 ${xjU:-缺槽}/${xjRD:-缺槽} ≠ 臂数 $TEETH_N/$TEETH_N（尺=互异槽两槽各自撞臂数）⇒ 有臂红集合与他人重合（牙重复）或臂数漂了没同步（坑 489）"
# 还原腿从"两枚 src"升到"两枚 src + 面件"三枚：本批面件是生成物（gen198face.py 编出），
#   teeth 若只还原 src 而面件带着变异入树，后续所有腿量的都是被咬过的面 ⇒ 单列一条，不与 restore_pair 合并。
[ "${xjK:-}" = "$NOW_KEY" ] && [ "${xjTR:-}" = "$NOW_TR" ] && [ "${xjF:-}" = "$NOW_FACE" ] && rec restore_triple \
  || miss="$miss step198 印的还原态 sha key=${xjK:-?} transport=${xjTR:-?} face=${xjF:-?} ≠ 本腿现盘 $NOW_KEY/$NOW_TR/$NOW_FACE ⇒ 反证腿带着注入痕进了后续腿（坑 561）"
[ "${xAC:-}" = "$ARTSHA_PRE" ] && [ "${xAL:-}" = "$ARTCLI_PRE" ] && rec art_anchor \
  || miss="$miss step198 印的工件起点 ${xAC:-?}/${xAL:-?} ≠ 上一批痕 $ARTSHA_PRE/$ARTCLI_PRE ⇒ 入树腿与本腿量的不是同一份出货态（坑 651）"
# wrapper 一枚单列（不并进 art_anchor）：抽取式 Q7 捕三槽而上一形只撞两槽 ⇒ xAW 被抽出来却没落点，
#   正是坑 638 的"抽到的值丢在地上"。它另与 §7 的 W12（源 $ART_WRAPLOG）隔着同一个常量 ARTWRAP_PRE
#   对撞：两条独立通道（step198 判定行 vs 批 194 痕）同值才算钉住，写进 art_anchor 会共享一条红因。
[ "${xAW:-}" = "$ARTWRAP_PRE" ] && rec art_anchor_wrap \
  || miss="$miss step198 印的 wrapper 起点 ${xAW:-缺槽} ≠ 常量 ARTWRAP_PRE=$ARTWRAP_PRE（尺=判定行第三槽 vs §0 常量；§7 另以 $ART_WRAPLOG 现取的 W12 撞同一常量）⇒ 入树腿与本腿量的 wrapper 不是同一份（坑 638/651）"
# order191 段：step198 首槽现在是**独立出处**（锚 $ORDER_N），第二槽才是日志实测 ⇒ 两槽可以不相等，
#   故这里只钉"锚撞本腿锚 + 实测三数自洽"；"锚==实测"那条放到 §4 现盘尺之后再撞（那时才有本腿自己的 ON）。
[ "${xOANCH:-}" = "$ORDER_N" ] && [ "$(( ${xOP2:-0} + ${xOF2:-0} ))" = "${xON2:-0}" ] && [ "${xOF2:-0}" = 0 ] \
  && rec order_account \
  || miss="$miss step198 印的 order191 段 [${xOANCH:-?} 臂 / 实测 ${xON2:-?}/${xOP2:-?}/${xOF2:-?}] 不合：锚须撞 $ORDER_N、通过+失败须等于臂数、失败须 0（坑 690/662）"
NRECAL=${#RECS[@]}
say "  step198 现盘账（本腿再算）：判定行 1 条 / $NSEGJ 段｜撞平项 ${NRECAL} 把（${RECS[*]}）｜改动集 ${x0NCHG:-?} 件 src ${x0SRC:-?} 件 提交界 ${x0HEAD:-?}"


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
# 面树侧的归因清单（尺=find -newermt @$FT0）：本批只新增 198A 一张面 + 动 main.cj 的注册位。
#   批 194 的名是 t_sshsess197.cj，写成 "…198.cj" 是笔误 ⇒ 时间尺抓到的是 t_hostkey198.cj，逐条命中必红。
VF_DEL=( "src/main.cj" "src/t_hostkey198.cj" )
HITV=0; VNM=""
for rel in "${VF_DEL[@]}"; do grep -qxF "$VFACEROOT/$rel" <<<"$CHG_V" && HITV=$((HITV+1)) || VNM="$VNM $rel"; done
[ "$HITV" = "${#VF_DEL[@]}" ] || miss="$miss 面树归因清单有件未被时间尺抓到：$VNM（命中 $HITV/${#VF_DEL[@]}）"
# 交付件点名表：本批改动的 src 两件 + 五件链腿 + 工单 + 记录件（order191.sh 本批**没动**，
#   所以它不在点名表里——批 192 那版把它列进来是因为那批真的改了守卫；照抄会把"没改"读成"缺点名"）。
#   本批比批 194 多了三件验签侧工具（vec198.py 出向量、gen198face.py 编面、vshape198.py 钉源形）
#   与两件扫测（sweep198*.sh 定必红名单，工单 §4），还有 #211 的属主闸接线（copycheck.py +
#   nc18x 四件 + run_gate.sh 的 owncount）⇒ 点名表随之加长；少列一件就是把"漏回灌"读成"没改动"。
DELIV=( "$SRC1" "$SRC2"
        tools/refactor-gate/gate/step198.sh tools/refactor-gate/gate/rebase198.sh
        tools/refactor-gate/gate/close198.sh tools/refactor-gate/gate/art198.sh
        tools/refactor-gate/gate/teeth198a.sh
        tools/refactor-gate/gate/vec198.py tools/refactor-gate/gate/gen198face.py
        tools/refactor-gate/gate/vshape198.py
        tools/refactor-gate/gate/sweep198.sh tools/refactor-gate/gate/sweep198b.sh
        tools/refactor-gate/gate/copycheck.py
        tools/refactor-gate/gate/run_gate.sh
        tools/refactor-gate/gate/nc188.py tools/refactor-gate/gate/nc189.py
        tools/refactor-gate/gate/nc190.py tools/refactor-gate/gate/nc191.py
        tools/refactor-gate/stage/SSH-198.md
        tools/refactor-gate/records/HOSTKEY-198-205.md )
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

say "== 2) 面↔痕交叉（十臂：面臂红名落在 198A 面件、尺臂红名落在源形尺，两个命名空间不许互串）=="
# 声明侧从**驱动脚本文本**现取（坑 651：固化串只在写它的那一批有效；这里读的不是上一轮日志）。
#   本批每臂的主张是 MUST_<臂首段>='判据名…' 名单形，声明条数＝名单词元数；批 194 的 WANT_T*=N 硬锚
#   在 teeth198a.sh 里根本不存在（sed 派生带过来的），照抄是"尺子在量一个没有的名字"（坑 653）。
DECL=""; DECLN=0; DECL_F=""; DECL_S=""
for a in $ARMS_ALL; do
  sfx=${a%%_*}
  if [ "$a" = E_decoy ]; then
    # 诱饵臂的「声明」是调用形本身：名单与不许塌位都为空串、第 5 实参 zerored=1（teeth198a.sh:221 的
    #   非诱饵臂名单闸）。两条尺分开取：先钉"这一臂只有一行调用"，再钉"该行末尾确是 "" "" 1"，
    #   合式的话会被一个转义差异整体遮掉（坑 669 转义族：正则里数双引号不如整串字面锚稳）。
    ncall=$(grep -cE '^face_arm E_decoy ' "$GG/teeth198a.sh")
    [ "$ncall" = 1 ] || die "E_decoy 的调用行实测 $ncall 行 ≠ 1（尺=行首锚 grep -cE）⇒ 臂表与跑臂序列不同源（坑 648②）"
    nz=$(grep -m1 -E '^face_arm E_decoy ' "$GG/teeth198a.sh" | grep -cF '"" "" 1')
    [ "$nz" = 1 ] || die "E_decoy 调用行结尾抽不出字面 [\"\" \"\" 1]（实测取到 $nz）⇒ 这一臂不再是「只加注释」的诱饵形，声明侧断了（坑 648②/653）"
    d=0
  else
    nl=$(grep -cE "^MUST_$sfx=" "$GG/teeth198a.sh")
    [ "$nl" = 1 ] || die "MUST_$sfx 在 teeth198a.sh 里实测 $nl 行 ≠ 1（尺=行首锚计数）⇒ 声明自相矛盾，抽取只能取首行（坑 648②）"
    d=$(sed -nE "s|^MUST_$sfx='([^']*)'.*|\1|p" "$GG/teeth198a.sh" | head -1 | tr ' ' '\n' | grep -c .)
    [ -n "$d" ] || die "从 $GG/teeth198a.sh 抽不出 MUST_$sfx 的名单（尺=行首单引号串）⇒ 声明侧断了，撞平无从谈起（坑 536）"
  fi
  chknum "MUST_$sfx 条数" "$d"
  DECL="${DECL:+$DECL/}$d"; DECLN=$((DECLN + 1))
  case " $FACE_ARMS " in *" $a "*) DECL_F="${DECL_F:+$DECL_F/}$d";; *) DECL_S="${DECL_S:+$DECL_S/}$d";; esac
done
[ "$DECLN" = "$TEETH_N" ] || die "声明侧走了 $DECLN 轮 ≠ 臂表 $TEETH_N 条（尺=ARMS_ALL 词元数，§0 已撞平）⇒ 循环漏臂（坑 648②）"
[ "$DECL" = "$RSTR" ] || miss="$miss 逐臂红条数现取 $RSTR ≠ teeth198a.sh 声明 $DECL（尺=同名 .red 的 grep -c × MUST_* 名单词元数，两侧不同源）⇒ 红集合形状变了，先归因再入库（坑 685）"
# 分流后再各撞一次：只有全表等值不够——若面臂与尺臂的数被整体写反（两串都是回文式巧合），全表仍等值。
[ "$DECL_F" = "${RSTR_F#*条=}" ] || miss="$miss 面臂侧声明 [$DECL_F] ≠ 面臂侧实测 [${RSTR_F#*条=}]（尺=同上，只取面臂 $NFA 条）⇒ 命名空间分流没生效（坑 648②）"
[ "$DECL_S" = "${RSTR_S#*条=}" ] || miss="$miss 尺臂侧声明 [$DECL_S] ≠ 尺臂侧实测 [${RSTR_S#*条=}]（尺同上，只取尺臂 $NSA 条）"
# 红名落点（面臂两形都认：写死 check("hk198/x" 与向量表 HkVec("x", —— 后者由 gen198face.py 生成，
#   判据名在数据行里而不在 check 字面量里；只认前一式会把整批向量臂读成"红因不在面上"，坑 653）。
BADN=0; NCHK=0; NVEC=0; NPFIX=0; NPM=0
for a in $FACE_ARMS; do
  while read -r nm; do
    [ -n "$nm" ] || continue
    NPM=$((NPM + 1))
    case "$nm" in hk198/*) : ;; *) NPFIX=$((NPFIX + 1)); continue ;; esac
    leaf=${nm#hk198/}
    if grep -qF "check(\"$nm\"" "$FACE198"; then NCHK=$((NCHK + 1))
    elif grep -qF "HkVec(\"$leaf\"" "$FACE198"; then NVEC=$((NVEC + 1))
    else BADN=$((BADN + 1)); fi
  done < "$O/teeth198a.$a.red"
done
[ "$NPM" = "$NTOT_F" ] || die "面臂红名逐条走了 $NPM 条 ≠ 面臂合计 $NTOT_F（尺=同一批 .red 的两次计数）⇒ 循环漏件（坑 648②）"
[ "$NPFIX" = 0 ] || miss="$miss 面臂红名里有 $NPFIX 条不带 hk198/ 前缀 ⇒ 尺臂的红漏进了面臂桶，命名空间被遮（坑 683 同族）"
[ "$BADN" = 0 ] || miss="$miss 面臂红集合里有 $BADN 条判据名在 198A 面件里两形都找不到（尺=check( 与 HkVec( 各自 grep -qF）⇒ 红因不在被测面上（坑 638/657）"
[ "$((NCHK + NVEC))" = "$NPM" ] || die "面臂落点分类 $NCHK+$NVEC ≠ 总数 $NPM（尺=同循环内互斥分支计数）⇒ 分类尺漏支（坑 648②）"
say "  面臂落点：写死 check 形 $NCHK 条 / 向量表 HkVec 形 $NVEC 条（合计 $NPM，找不到 $BADN 条）"
# 尺臂红名必须落在源形尺里（rule("vshape198.x"），且不许在面件里出现（否则面与尺在抢同一条主张）。
BADS=0; NPSPFIX=0; NSM=0; NSIN=0
for a in $SHAPE_ARMS; do
  while read -r nm; do
    [ -n "$nm" ] || continue
    NSM=$((NSM + 1))
    case "$nm" in vshape198.*) : ;; *) NPSPFIX=$((NPSPFIX + 1)); continue ;; esac
    grep -qF "rule(\"$nm\"" "$VS198" || BADS=$((BADS + 1))
    grep -qF "$nm" "$FACE198" && NSIN=$((NSIN + 1))
  done < "$O/teeth198a.$a.red"
done
[ "$NSM" = "$NTOT_S" ] || die "尺臂红名逐条走了 $NSM 条 ≠ 尺臂合计 $NTOT_S（尺同上）⇒ 循环漏件（坑 648②）"
[ "$NPSPFIX" = 0 ] || miss="$miss 尺臂红名里有 $NPSPFIX 条不带 vshape198. 前缀 ⇒ 面臂的红漏进了尺臂桶（命名空间互串）"
[ "$BADS" = 0 ] || miss="$miss 尺臂红集合里有 $BADS 条判据名在源形尺 $VS198 里找不到 rule( 落点 ⇒ 尺臂红在无被测物的地方（坑 638）"
[ "$NSIN" = 0 ] || miss="$miss 有 $NSIN 条尺臂判据名同时出现在 198A 面件里 ⇒ 面与尺在钉同一条主张，§4 的「面盲区」归因塌了（坑 640）"
[ "$((NSM + NPM))" = "$NTOT_RED" ] || die "两命名空间合计 $((NSM + NPM)) ≠ 逐臂合计 $NTOT_RED（尺=同一批 .red 的第三次计数）⇒ 有臂的红没进任何桶（坑 648②）"
# 诱饵臂必须零红（E_decoy）：这条与上面相反——它证明「哨兵不是见改动就红」。文件必须**在**（跑了才有痕），
#   内容必须**零行**；用 -e 而不是 -s，因为零行的合法读数在 -s 下与"没跑"同形（坑 536/684）。
[ -e "$O/teeth198a.E_decoy.red" ] || die "缺 $O/teeth198a.E_decoy.red（诱饵臂读数，坑 536）⇒ 零红是测出来的还是没跑出来，分不开"
DZ=$(grep -c . "$O/teeth198a.E_decoy.red")
[ "$DZ" = 0 ] || miss="$miss 诱饵臂 E_decoy（只加注释）红 $DZ 条 ⇒ 判据对非行为改动过敏，整条反证腿的读数作废"
# 两两互异：若某两臂红集完全相同，那条"改坏 A"与"改坏 B"就退化成同一条主张（面没牙的第二形）。
NP=0; NSAME=0; DUPS=""
for a in $ARMS_ALL; do for b in $ARMS_ALL; do
  [ "$a" "<" "$b" ] || continue
  NP=$((NP + 1))
  if [ -z "$(diff <(LC_ALL=C sort "$O/teeth198a.$a.red") <(LC_ALL=C sort "$O/teeth198a.$b.red"))" ]; then
    NSAME=$((NSAME + 1)); DUPS="$DUPS $a=$b"
  fi
done; done
[ "$NP" = $(( TEETH_N * (TEETH_N - 1) / 2 )) ] || die "互异配对数 $NP ≠ ${TEETH_N} 臂的组合数 $(( TEETH_N * (TEETH_N - 1) / 2 ))（尺=双重循环实测）⇒ 臂清单里有重名（坑 648②）"
[ "$NSAME" = 0 ] || miss="$miss 有 $NSAME 对臂的红集合完全相同（$DUPS）⇒ 两条反证腿在测同一条主张，其中一条是空腿"
say "  面↔痕交叉：十臂 $RSTR（面 $RSTR_F／尺 $RSTR_S）撞平声明 $DECL｜落点 面 $NPM 条（check $NCHK／HkVec $NVEC）＋尺 $NSM 条全在源形尺｜越界前缀 $NPFIX+$NPSPFIX 条、无落点 $BADN+$BADS 条、跨面重名 $NSIN 条｜诱饵 $DZ 条｜互异配对 $NP 对里相同 $NSAME 对"

say "== 3) teeth198a 现盘（与 step198 §4 同尺但独立读，不互抄）=="
TL=$O/teeth198a.log
[ -s "$TL" ] || die "缺 $TL（坑 536）"
# 落点那条尺：本批日志首行是「[落点自证] LOG=…  O=…  尺=teeth198a」（批 190 起的坑 656 闸），
#   旧抽取式认的是行首「落点 O=」⇒ 抽成空串、与 $O 不等，红因在尺不在树（坑 653）。
TLO=$(grep -m1 -oE '(^|[^A-Za-z_])O=[^[:space:]]+' "$TL" | tail -1 | sed -E 's/.*O=//')
[ -n "$TLO" ] || die "从 $TL 抽不出落点 O=（尺=非字母下划线前缀 + 行内首个 O= 词元）⇒ 落点自证串形变了（坑 656/653）"
[ "$TLO" = "$O" ] || miss="$miss teeth198a.log 落点 [$TLO] 与本腿 \$O [$O] 不等 ⇒ 读的是别的盘的痕（坑 656）"
[ "$(grep -cE '^TEETH198A: OK ' "$TL")" = 1 ] || miss="$miss teeth 判定行不是恰 1 条（坑 561）"
for pat in 'NEEDS-LOOK' 'FATAL' 'INJECT-FAIL' 'BUILD-FAIL'; do
  c=$(grep -c "$pat" "$TL")
  [ "$c" = 0 ] || miss="$miss teeth 含 $pat 痕 $c 行 ⇒ 有臂不合格却仍走了后续腿，本腿不得替它记绿（坑 561/684）"
done
# 臂表：本批是 ARMS=(…) 数组形（批 194 的 ARMS='…' 单引号串形在这件里不存在，照抄抽成空 ⇒ NTARM=0 的假红）。
NTARM=$(sed -nE 's/^ARMS=\(([^)]*)\)/\1/p' "$GG/teeth198a.sh" | tr ' ' '\n' | grep -c .)
[ "$NTARM" -gt 0 ] || die "从 teeth198a.sh 抽不出 ARMS 数组（实测 $NTARM 条，尺=行首锚 sed）⇒ 驱动臂表形变了（坑 653）"
[ "$NTARM" = "$TEETH_N" ] || miss="$miss teeth 驱动臂表实测 $NTARM ≠ 锚 $TEETH_N（工单 SSH-198 §4：5 面臂 + 5 尺臂）⇒ 尺子数不出臂（坑 646）"
# 臂名两侧同名集合对撞（不只数条数）：条数相等而名单不同＝臂被换过名字，红集合的归因整段作废。
ARMLIST=$(sed -nE 's/^ARMS=\(([^)]*)\)/\1/p' "$GG/teeth198a.sh" | tr ' ' '\n' | grep . | LC_ALL=C sort | paste -sd, -)
MYLIST=$(printf '%s\n' $ARMS_ALL | LC_ALL=C sort | paste -sd, -)
[ "$ARMLIST" = "$MYLIST" ] || miss="$miss teeth 臂名集合 [$ARMLIST] ≠ 本腿臂表 [$MYLIST]（尺=两侧 sort/paste 同法）⇒ §0/§2 的红串是在替别的臂说话（坑 683）"
#   字符类必须带小写：臂名是 E_decoy / D_gate 这类混合大小写，写成 [A-Z0-9_] 只会命中全大写的
#   判定行 TEETH198A，而它后面不跟「合格」⇒ NTOK=0 的假红（红因在尺不在树，坑 653）。
NTOK=$(grep -cE '^[A-Za-z0-9_]+: (面臂|尺臂)合格 ' "$TL")
[ "$NTOK" = "$TEETH_N" ] || miss="$miss teeth 合格标记 $NTOK 条 ≠ 臂数 $TEETH_N（尺=行首锚 grep -cE）⇒ 有臂没走完（本批无 .ok 落盘件，标记只在痕里）"
NSHT=$(ls -d "$O"/teeth198a.*.tree 2>/dev/null | wc -l | tr -d ' ')
[ "$NSHT" = "$NSA" ] || miss="$miss 尺臂副本树 $NSHT 个 ≠ 尺臂 $NSA 条（尺=ls -d 计数）⇒ 有尺臂没建副本，注入腿可能直接改了产品树（坑 561）"
# 起点三枚（teeth 开局的 sha12 自证行）：撞本批锚，证明反证腿是从"验签已入树"的形状开始咬的。
R0=$(sed -nE 's/^起点 sha12：key\.cj=([0-9a-f]{12}) transport\.cj=([0-9a-f]{12}) t_hostkey198\.cj=([0-9a-f]{12})$/\1 \2 \3/p' "$TL" | tail -1)
read -r k0 t0 f0 <<<"${R0:-NONE NONE NONE}"
chkhex k0 "$k0"; chkhex t0 "$t0"; chkhex f0 "$f0"
[ "$k0" = "$WANT_KEY_SHA" ] || miss="$miss teeth 起点 key.cj=$k0 ≠ 本批锚 $WANT_KEY_SHA ⇒ 反证腿量的不是本批入树态（坑 651）"
[ "$t0" = "$WANT_TR_SHA" ] || miss="$miss teeth 起点 transport.cj=$t0 ≠ 本批锚 $WANT_TR_SHA ⇒ 同上"
[ "$f0" = "$SHA198" ] || miss="$miss teeth 起点 198A 面件=$f0 ≠ 本批锚 $SHA198 ⇒ 面在反证腿之后又被改形（坑 631）"
# 还原态三枚：本批从"两枚 src"升到"src 两枚 + 面件"，出处是判定行末尾（RESTORE 行只印结论不印 sha）。
RS=$(grep -m1 '^TEETH198A: OK ' "$TL" | sed -nE 's/.* 还原后三件 sha12 与起点同值 ([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})$/\1 \2 \3/p' | tail -1)
read -r rk rt rf <<<"${RS:-NONE NONE NONE}"
chkhex rk "$rk"; chkhex rt "$rt"; chkhex rf "$rf"
[ "$rk" = "$NOW_KEY" ] || miss="$miss teeth 还原后 key.cj=$rk ≠ 本腿现盘 $NOW_KEY ⇒ 产品树带着注入痕进了后续腿（坑 561/668）"
[ "$rt" = "$NOW_TR" ] || miss="$miss teeth 还原后 transport.cj=$rt ≠ 本腿现盘 $NOW_TR ⇒ 同上"
[ "$rf" = "$NOW_FACE" ] || miss="$miss teeth 还原后 198A=$rf ≠ 本腿现盘 $NOW_FACE ⇒ 面是生成件，注入痕留在面上比留在 src 更难发现（gen198face.py 会盖掉，但这一轮的量已被污染）"
[ "$rk" = "$k0" ] && [ "$rt" = "$t0" ] && [ "$rf" = "$f0" ] || miss="$miss 还原态与起点三枚不逐字相同（$rk/$rt/$rf vs $k0/$t0/$f0）⇒ RESTORE 那条「与起点同值」的主张没闭合"
# 还原后的复跑串（面 45 全绿、尺 15 全绿）与本腿基数尺对撞：
[ "$(grep -cE "^\[RESTORE\] 还原复跑 面 pass=$WANT198 fail=0 / 尺 $VS_N 条全绿，三件 sha12 与起点逐字同值$" "$TL")" = 1 ] \
  || miss="$miss teeth 缺『还原复跑 面 pass=$WANT198 fail=0 / 尺 $VS_N 条全绿』整行（尺=grep -cE 整行锚，锚值来自本腿基数尺）⇒ 还原态下面/尺不绿，或基数变了没同步（坑 700）"
[ "$(grep -cE '^面基数 WANT='$WANT198'（' "$TL")" = 1 ] || miss="$miss teeth 缺『面基数 WANT=$WANT198』开局自证行（尺=行首锚）⇒ 臂的恒等式分母没被钉"
[ "$(grep -cE '^面盲区自证：handshake 出现 0 处 / VerifyHostKey 出现 7 处' "$TL")" = 1 ] \
  || miss="$miss teeth 缺面盲区开局行（handshake 0 / VerifyHostKey 7）⇒ 本批「调用点层归源形尺」的分工没有留痕"
VHK=$(grep -c 'VerifyHostKey' "$FACE198"); chknum VHK "$VHK"
[ "$VHK" = 7 ] || miss="$miss 面件里 VerifyHostKey 现取 $VHK 处 ≠ 痕里声明的 7 处（尺=grep -c，与本腿 HS_FACE=$HS_FACE 同件不同标识符）⇒ 痕与盘脱钩（坑 668）"
# 判定行里的逐臂红串（name=n）与本腿同名 .red 实计逐条撞：条数集合等值不够，要按臂名对号。
#   sed 的 ERE 不支持 (?:…)，写非捕获组会当场 "Invalid preceding regular expression"（本腿沙箱实测）。
#   两段各一把尺、各自断词元数：坏一段不会被另一段遮掉（坑 648②），且合并后的分母由两段实测相加。
JLINE1=$(grep -m1 '^TEETH198A: OK ' "$TL")
JF=$(printf '%s\n' "$JLINE1" | sed -nE 's/^.+面臂 [0-9]+ 条红串 ([A-Za-z0-9_]+=[0-9]+( [A-Za-z0-9_]+=[0-9]+)+) \/ 尺臂.+$/\1/p')
JS=$(printf '%s\n' "$JLINE1" | sed -nE 's/^.+尺臂 [0-9]+ 条红串 ([A-Za-z0-9_]+=[0-9]+( [A-Za-z0-9_]+=[0-9]+)+)）.+$/\1/p')
JFN=$(printf '%s\n' $JF | grep -c .); JSN=$(printf '%s\n' $JS | grep -c .)
[ "$JFN" = "$NFA" ] || die "teeth 判定行的面臂↔红条对抽出 $JFN 条 ≠ 面臂 $NFA 条（尺=整行锚 sed）⇒ 抽取式与实印形脱钩（坑 648②/653）：[$JF]"
[ "$JSN" = "$NSA" ] || die "teeth 判定行的尺臂↔红条对抽出 $JSN 条 ≠ 尺臂 $NSA 条（尺同上）：[$JS]"
JARM="$JF $JS"
JN=$((JFN + JSN))
[ "$JN" = "$TEETH_N" ] || die "合并后臂↔红条对 $JN 条 ≠ 锚 $TEETH_N（尺=两段实测相加）⇒ 分母不闭合（坑 648②）"
JBAD=""; JCMP=0
for kv in $JARM; do
  ka=${kv%%=*}; kn=${kv##*=}
  [ -e "$O/teeth198a.$ka.red" ] || { JBAD="$JBAD $ka(无件)"; continue; }
  kreal=$(grep -c . "$O/teeth198a.$ka.red")
  JCMP=$((JCMP + 1))
  [ "$kn" = "$kreal" ] || JBAD="$JBAD $ka:判定行$kn≠实$kreal"
done
[ "$JCMP" = "$TEETH_N" ] || miss="$miss 判定行↔落盘件逐臂对撞只走了 $JCMP 条 ≠ $TEETH_N（尺=循环实测计数）⇒ 有臂的槽是空的（坑 536）"
[ -z "$JBAD" ] || miss="$miss teeth 判定行的逐臂红条数与同名 .red 实计不符：$JBAD（尺=按臂名对号，非集合等值）⇒ 判定行替臂说话（坑 662）"
[ "$TL" -nt "$GG/teeth198a.sh" ] || miss="$miss teeth198a.log 不比仓内 teeth198a.sh 新 ⇒ 改了臂表/声明没重跑十臂（坑 499/685）"
[ "$TL" -nt "$VS198" ] || miss="$miss teeth198a.log 不比源形尺 vshape198.py 新 ⇒ 尺改了而反证腿没重跑（同上）"
say "  teeth 现盘：臂表 $NTARM 条且名单撞平｜合格标记 $NTOK｜尺臂副本树 $NSHT｜起点三枚 $k0/$t0/$f0 == 锚 $WANT_KEY_SHA/$WANT_TR_SHA/$SHA198｜还原三枚 $rk/$rt/$rf == 现盘 $NOW_KEY/$NOW_TR/$NOW_FACE｜逐臂对撞 $JCMP/$TEETH_N 条不合 $JBAD"

say "== 4) 顺序哨兵 + 台架↔仓内对拍（本批没动 order191.sh，动的是 teeth198a.sh 与四件链腿）=="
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
# 跨腿对撞（本腿自己的现取值 vs step198 判定行印的值）：两侧不同源，任一侧改文案不改实测会当场红（坑 668 的反向用法）。
[ "${xON2:-?}" = "${ON:-?}" ] && [ "${xTEN2:-?}" = "$TEN" ] && [ "${xTESH2:-?}" = "$TE_SHA" ] \
  || miss="$miss step198 印的 order191 臂账/牙串 [${xON2:-?} ${xTEN2:-?} ${xTESH2:-?}] ≠ 本腿现取 [$ON $TEN $TE_SHA] ⇒ 两条腿量的不是同一份现盘（坑 690/651）"
# 对拍清单＝本批"跑测时会被人当成已交付"的全部尺件（链腿六件 + 验签侧三件工具 + 扫测两件 +
#   #211 的 copycheck.py）。批 194 只列六件，本批若照抄，vshape198.py 改了没回灌就静默过关。
PAIRS=( order191.sh teeth198a.sh step198.sh rebase198.sh close198.sh art198.sh
        vshape198.py vec198.py gen198face.py sweep198.sh sweep198b.sh copycheck.py )
NPAIRWANT=${#PAIRS[@]}
NPAIR=0; PAIRMISS=""
for f in "${PAIRS[@]}"; do
  [ -s "$GG/$f" ] || { PAIRMISS="$PAIRMISS $f(仓内缺)"; continue; }
  [ -s "$G/$f" ] || { PAIRMISS="$PAIRMISS $f(台架缺)"; continue; }
  NPAIR=$((NPAIR+1))
  cmp -s "$G/$f" "$GG/$f" || PAIRMISS="$PAIRMISS $f(不同字节)"
done
[ "$NPAIR" = "$NPAIRWANT" ] || die "台架↔仓内对拍只走了 $NPAIR 件 ≠ 清单 $NPAIRWANT 件（缺：${PAIRMISS:-无}）⇒ 有链件没入仓，本腿拿它当已交付是假话（坑 648②/542）"
[ -z "$PAIRMISS" ] || miss="$miss 台架↔仓内对拍红：$PAIRMISS（尺=cmp -s，同字节 $NPAIR/$NPAIRWANT 件）⇒ 跑的不是入仓件（坑 542）"
say "  order191 ${ON:-?}/${OP:-?}/${OF:-?} 锚 $ORDER_N｜牙串 $TEN 条 $TE_SHA｜对拍同字节 $NPAIR/$NPAIRWANT 件（清单由 PAIRS 实测计数，order191.sh 本批未改仍验现盘）"

say "== 5) 全量三轮现盘自洽（读 $O/g0.log，锚件 g0.log.pre198 只作对照）=="
[ -s "$O/g0.log" ] || die "缺 $O/g0.log（坑 536）"
N3=$(grep -cE '^round[0-9]+ rc=0 exc=0 pass=[0-9]+ fail=0 [0-9]{2}:[0-9]{2}:[0-9]{2}$' "$O/g0.log")
[ "$N3" = 3 ] || miss="$miss g0.log 合格轮 $N3 ≠ 3（整行锚定）"
UP=$(sed -nE 's/^round[0-9]+ rc=0 exc=0 pass=([0-9]+) fail=0 .*$/\1/p' "$O/g0.log" | sort -u)
[ "$(printf '%s\n' "$UP" | grep -c .)" = 1 ] || miss="$miss g0 三轮 pass 数不唯一（$(tr '\n' ' ' <<<"$UP")）⇒ 面数自己在漂（坑 648②）"
FULLGOT=$(head -1 <<<"$UP"); chknum FULLGOT "$FULLGOT"
[ "$(sed -nE 's/^round[0-9]+ rc=0 exc=0 pass=[0-9]+ fail=0 ([0-9:]{8})$/\1/p' "$O/g0.log" | wc -l)" = 3 ] || miss="$miss 时刻串抽取不齐 3 行（坑 648②）"
[ "$O/g0.log" -nt "$REPO/$SRC1" ] || miss="$miss g0.log 不比 $SRC1 新 ⇒ 全量跑在修复落盘之前（坑 499）"
[ "$O/g0.log" -nt "$REPO/$SRC2" ] || miss="$miss g0.log 不比 $SRC2 新 ⇒ 全量跑在 seam 件落盘之前（本批动了两件）"
[ "$O/g0.log" -nt "$FACE198" ] || miss="$miss g0.log 不比 198A 新 ⇒ 全量跑在面落盘之前"
[ -s "$O/g0.log.pre198" ] || die "缺起点锚 $O/g0.log.pre198（坑 528/536）⇒ 跨批对照没有对照侧（坑 652）"
[ "$(grep -cE '^round[0-9]+ rc=0 exc=0 pass=[0-9]+ fail=0 [0-9]{2}:[0-9]{2}:[0-9]{2}$' "$O/g0.log.pre198")" = 3 ] \
  || miss="$miss g0.log.pre198 合格轮不是 3（对照侧本身不合格）"
BASEGOT=$(sed -nE 's/^round1 rc=0 exc=0 pass=([0-9]+) fail=0 .*$/\1/p' "$O/g0.log.pre198" | head -1)
chknum BASEGOT "$BASEGOT"
[ "$((BASEGOT + N_STATIC))" = "$FULLGOT" ] || miss="$miss 全量恒等式断：起点 $BASEGOT + 面 $N_STATIC ≠ 现盘 $FULLGOT（坑 662）"
say "  全量现盘：三轮 $FULLGOT/轮 fail=0｜对照 g0.log.pre198 = $BASEGOT/轮 ⇒ 净增 $((FULLGOT - BASEGOT)) == 198A 执行态 $N_STATIC"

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
# 归因例外清单现取（尺=起点盘 tree197 与现盘的漂离集，减去改动集并集）：本批实测只剩 1 件
#   `records/SSHSESS-197-176.md`（盘锚 1dc25dc08cf9 → 现值 98d7519d0c3f，末次提交恰为起点 89a76fd
#   ＝批 194 ④ 的「记录件 §九 回填」，发生在 tree197 固化之后）。抄批 194 的 196-176 会让这条
#   清单既不挡真漂（STALE_ATTR 计数≠0 即红），也不放真例外（OFF_REAL=1 即红）。
ATTR_LATE=${ATTR_LATE:-tools/refactor-gate/records/SSHSESS-197-176.md}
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
MAN1=${MAN1:-$REC/tree198.manifest}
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
    #   恰是 records/tree198.manifest 本身，坑 676d）。豁免要显式计数并断言"剔的就是那 1 件"，否则它会顺手
    #   把别的漏盘件也遮成绿（假白名单）。
    MISS2=0; MISS2S=0
    while read -r f; do
      [ -n "$f" ] || continue
      if [ "$f" = "$SELF" ]; then MISS2S=$((MISS2S+1)); continue; fi
      grep -qF "$REPO/$f" "$MAN1" || MISS2=$((MISS2+1))
    done <<<"$CHG_R"
    [ "$MISS2S" = 1 ] || miss="$miss 新盘自指剔除实测 $MISS2S 件 ≠ 1（尺=CHG_R 中等于 $SELF 的件数）⇒ 要么新盘路径已不在改动集（豁免空转），要么改动集里冒 out 出第二个同名件（坑 653）"
    [ "$MISS2" = 0 ] || miss="$miss 新盘缺仓内改动件 $MISS2 条（尺=逐件 grep -F 绝对路径，自指那件已按上条豁免）"
    # 仓外面树同样是本批改动件（新面 t_hostkey198.cj 与注册用的 main.cj 都在这一侧）——
    # 漏并就是挂账 #179 立的那个洞：起点盘对没登记的件恒真 = 假白名单（art198 §1 正是拿这条当硬闸）。
    MISS2V=0
    while read -r pv; do [ -n "$pv" ] && { grep -qF "$pv" "$MAN1" || MISS2V=$((MISS2V+1)); }; done <<<"$CHG_V"
    [ "$MISS2V" = 0 ] || miss="$miss 新盘缺面树改动件 $MISS2V 条（尺=逐件 grep -F $VFACEROOT 现取路径）⇒ 盘没盖住仓外面树（挂账 #179）"
    KEEPOK=$(comm -23 <(LC_ALL=C sort <<<"$(awk '{print $2}' "$MAN0")") <(LC_ALL=C sort <<<"$(awk '{print $2}' "$MAN1")") | grep -c .)
    [ "$KEEPOK" = 0 ] || miss="$miss 起点盘有 $KEEPOK 行没被新盘保留（尺=comm -23 路径列）⇒ 违反只建不改（坑 528）"
    say "  新盘复验（尺=路径列 grep -F + comm）：$NMD 条对起点 $NM0 条，缺仓内 $MISS2 条 / 缺面树 $MISS2V 条 / 起点漏保留 $KEEPOK 条，自指剔除 $MISS2S 件（=新盘自身）"
    M1ST=SAME
  else
    TMPM=$O/tree198.candidate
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
    FRSH=$O/tree198.fresh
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
    [ "$MISS3V" = 0 ] || die "候选盘缺面树改动件 $MISS3V 条（尺=逐件 grep -F 现取路径）⇒ 新面没进盘，art198 §1 必红（挂账 #179）"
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
  [ -s "$MAN1" ] || die "CLOSE198_MKMAN=0 且 $MAN1 不存在 ⇒ 本批起点盘断了（坑 528）"
  M1ST=SAME
fi
[ -s "$FACES1" ] || die "缺 $FACES1（step198 §2 应已固化）⇒ 面树起点盘断了（坑 528）"
NF1=$(grep -c . "$FACES1"); NF0=$(grep -c . "$FACES0")
[ "$((NF0 + 1))" = "$NF1" ] || miss="$miss 面树盘条数 $FACES0=$NF0 → $FACES1=$NF1 不是 +1（本批恰好新增 1 个面件）"

say "== 6z) §6 判定行槽位冻结（坑 662①：算完即冻成常量串，别等终局插值）=="
S6A=$NM0; S6B=$NDR; S6C=$NDR_IN; S6D=$NATTR; S6E=$(grep -c . "$MAN1"); S6F=$M1ST
[ "$((S6C + S6D))" = "$S6B" ] || die "判定行漂离分账自相矛盾：集内 $S6C ＋ 例外归因 $S6D ≠ 实测 $S6B ⇒ 分箱数与文案脱钩（坑 662）"
[ "$S6E" -ge "$S6A" ] || die "新盘 $S6E 条 < 起点盘 $S6A 条 ⇒ 冻结的是坏盘（尺=grep -c .）"
say "  冻结（尺=grep -c . / join 分箱）：起点 $S6A 条｜漂离 $S6B｜集内 $S6C｜例外 $S6D｜新盘 $S6E 条 $S6F"

say "== 7) 工件起点账（起点锚由三条独立通道对撞；pre/post 两态由 ART_STATE 判定，坑 649 顺序耦合）=="
# 锚源换形（批 195 现取，坑 651/653）：批 194 的 art197.log 里**没有**批 192/193 那种两行配对块
#   （`  name  sha12=…  字节=…` + `    完整 sha256 …`）——实测该形在 art197.log 命中 0 行、
#   只在 art196.log 留有 1 行 wrapper 锚。照抄旧尺只会 die「配不出工件对」，而树没问题 ⇒ 尺过期不是盘过期。
#   起点锚因此由三条互相独立的通道供养，三条同值才算钉住（坑 668 的跨通道对撞）：
#     A  §5 箭头行的右值：`漂移实测 nch=2 / 比锚 2 枚（…）：core 旧→新 cli 旧→新`（枚数与 sha 同源不同形）
#     B  判定后「BUILDINFO/README 要抄的唯一出处」行按件名取 64 位 sha ⇒ 前 12 必须撞平 A
#     C  §7 包体账行 `name 旧=… 新=… Δ=…` ⇒ 件数与 A 相同，且痕内 Δ == 新 − 旧（痕自证）
#   另有一条对常量的闸：A 抽出的值必须撞平 §0 的起点常量 ARTSHA_PRE/ARTCLI_PRE ——「白名单≠豁免」的工件形。
#   wrapper 一枚不在 art197 痕里（批 194 只重建 core/cli）⇒ 锚取 art196.log 的「wrapper 锚撞平」行，
#   并与起点常量、现盘 SHA256SUMS、现盘 sha256sum 三处对撞；本批不换 wrapper ⇒ pre/post 两态都必须等值。
[ -s "$ART_PREV" ] || die "缺上一批工件痕 $ART_PREV（坑 528/649）⇒ 起点没对照侧"
ARTDIR=${ARTDIR:-/home/zen/MiaoMeng/artifacts/beta1}
SUMS7="$ARTDIR/SHA256SUMS"
[ -s "$SUMS7" ] || die "缺 $SUMS7 或零字节（尺=-s）⇒ 现盘清单这条通道断了（坑 536）"

# ---- 通道 A：箭头行（枚数、core/cli 的新旧 sha12 全由这一行现取）----
NARR=$(grep -cE '^  漂移实测 nch=[0-9]+ ' "$ART_PREV")
[ "$NARR" = 1 ] || die "通道 A 命中 $NARR 行 ≠ 1（尺=grep -cE 两空格行首锚 + nch= 整词）于 $ART_PREV ⇒ 痕形变了或有两处读数，先怀疑尺（坑 653/648②）"
ALINE=$(grep -m1 -E '^  漂移实测 nch=[0-9]+ ' "$ART_PREV")
NCH7=$(printf '%s\n' "$ALINE" | sed -nE 's/^  漂移实测 nch=([0-9]+)( .*)?$/\1/p')
case "${NCH7:-x}" in ''|*[!0-9]*) die "通道 A 抽不出 nch 数值（抽取式与实印不同源，坑 646）：[$(cslice "$ALINE" 90)]";; esac
APAIRS=$(printf '%s\n' "${ALINE#*core }" | tr -c '0-9a-f\n' '\n' | grep -E '^[0-9a-f]{12}$')
NAP=$(printf '%s\n' "$APAIRS" | grep -c .)
[ "$NAP" = "$((NCH7 * 2))" ] || die "通道 A 抽出 $NAP 枚 12 位 sha ≠ 行内自报 nch $NCH7 × 2（尺=词元实计 vs 枚数字段）⇒ 该行枚数与串脱钩或混进了别的 12 位串（坑 648①）"
read -r AO_C A_C AO_S A_S <<<"$(printf '%s\n' "$APAIRS" | tr '\n' ' ')"   # 单 here-string + 换行压空格：read 只吃第一行，直接喂四行会漏三枚（坑 648②）
for v in A_C A_S; do t=${!v}; [ "${#t}" = 12 ] || die "通道 A 的 $v=[$t] 长度 ${#t} ≠ 12（尺=变量间接取长）（坑 646）"; done
for v in AO_C AO_S; do t=${!v}; [ "${#t}" = 12 ] || die "通道 A 的旧锚 $v=[$t] 长度 ${#t} ≠ 12（坑 646）"; done
[ "$AO_C" != "$A_C" ] || die "通道 A 里 core 的旧锚与新锚同值（都是 $A_C）⇒ 上一批那行说自己重建换了件，却没换（坑 561）"
ARTSHA0=$A_C
chkhex ARTSHA0 "$ARTSHA0"

# ---- 通道 B：唯一出处行的 64 位 sha（按件名取，不按位置，坑 654）----
NUB=$(grep -cE 'BUILDINFO/README 要抄的唯一出处：' "$ART_PREV")
[ "$NUB" = 1 ] || die "通道 B 命中 $NUB 行 ≠ 1（尺=grep -cE 整词锚）于 $ART_PREV（坑 648②）"
ULINE=$(grep -m1 -E 'BUILDINFO/README 要抄的唯一出处：' "$ART_PREV")
NB7=$(printf '%s\n' "$ULINE" | grep -oE '[0-9a-f]{64}' | grep -c .)
[ "$NB7" = "$NCH7" ] || die "通道 B 抽出 $NB7 枚 64 位 sha ≠ 通道 A 的 $NCH7 枚（尺=两条通道的枚数互撞）⇒ 有一枚没进文档出处行（坑 648①）"
pick64(){ printf '%s\n' "$ULINE" | sed -nE "s/.*$1 sha256 ([0-9a-f]{64}).*/\1/p"; }
B_C=$(pick64 harbor-core-linux-x86_64)
B_S=$(pick64 miaomeng-cli-linux-x86_64)
for v in B_C B_S; do t=${!v}; [ "${#t}" = 64 ] || die "通道 B 的 $v 长度 ${#t} ≠ 64（实测 [${t:0:16}]，尺=按名捕获组）⇒ 该件名在出处行里没有唯一落点（坑 638/646）"; done
[ "${B_C:0:12}" = "$A_C" ] || die "通道 A/B 不等：箭头行 core=$A_C vs 出处行前 12=${B_C:0:12}（尺=两条独立通道同名取值）⇒ 上一批的痕自己有两套值，本腿停（坑 561）"
[ "${B_S:0:12}" = "$A_S" ] || die "通道 A/B 不等：箭头行 cli=$A_S vs 出处行前 12=${B_S:0:12}（尺同上）"

# ---- 通道 C：包体账行的字节锚（并做痕内 Δ 自证）----
# 同壳回传（不是 echo + $(…)）：$(…) 会把函数跑进子壳，函数里的 die 只杀子壳、
#   FATAL 文本反被当成取值吸进变量 ⇒ 痕坏了腿照样绿（干跑反腿 n_delta 实测，坑 561/662）。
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

# ---- 起点常量对撞（常量在 §0 之前定义；痕与常量不等就是两套账，坑 651）----
[ "$A_C" = "$ARTSHA_PRE" ] || die "通道 A 的 core 起点锚 $A_C ≠ 本腿常量 ARTSHA_PRE=$ARTSHA_PRE（尺=痕现取 vs 常量）⇒ 常量过期或痕换批，先对齐再跑（坑 651）"
[ "$A_S" = "$ARTCLI_PRE" ] || die "通道 A 的 cli 起点锚 $A_S ≠ 常量 ARTCLI_PRE=$ARTCLI_PRE（尺同上）"

# ---- wrapper 一枚：锚源不在 art197 痕里，另取 art196.log 的「wrapper 锚撞平」行（源在常量区定义，§0 的红因文案共用）----
[ -s "$ART_WRAPLOG" ] || die "缺 wrapper 锚源 $ART_WRAPLOG（批 194 只重建 core/cli，wrapper 锚在上一批痕里；可用 ART_WRAPLOG= 换源，坑 651）"
NWR=$(grep -cE '^  wrapper 锚撞平：[0-9a-f]{12} 字节[= ]*[0-9]+ == 现盘[= ]*[0-9]+' "$ART_WRAPLOG")
[ "$NWR" = 1 ] || die "wrapper 锚行命中 $NWR ≠ 1（尺=grep -cE 行首 + 值形整行锚定）于 $ART_WRAPLOG ⇒ 锚没落点（坑 638/648②）"
WLINE=$(grep -m1 -E '^  wrapper 锚撞平：' "$ART_WRAPLOG")
W12=$(printf '%s\n' "$WLINE" | sed -nE 's/^  wrapper 锚撞平：([0-9a-f]{12}).*/\1/p')
WB0=$(printf '%s\n' "$WLINE" | sed -nE 's/^  wrapper 锚撞平：[0-9a-f]{12} 字节[= ]*([0-9]+) == 现盘[= ]*([0-9]+).*/\1/p')
WB1=$(printf '%s\n' "$WLINE" | sed -nE 's/^  wrapper 锚撞平：[0-9a-f]{12} 字节[= ]*([0-9]+) == 现盘[= ]*([0-9]+).*/\2/p')
[ "${#W12}" = 12 ] || die "wrapper sha12 抽出 [$W12] 长度 ${#W12} ≠ 12（坑 646）"
[ "$WB0" = "$WB1" ] || die "wrapper 痕自相矛盾：锚记字节 $WB0 而行内「== 现盘」侧写 $WB1（尺=同一行两处抽值）⇒ 上一批这条痕本身就假（坑 561）"
[ "$W12" = "$ARTWRAP_PRE" ] || die "wrapper 锚 $W12 ≠ 常量 ARTWRAP_PRE=$ARTWRAP_PRE（尺=痕现取 vs 常量）⇒ 起点 wrapper 有两套账（坑 651）"

# ---- 两态自动判定（坑 649 的正面解法：不是"重跑就跳过 §7"，而是"重跑必须换成 post 锚继续有牙"）。----
ART_PRE=${ART_PRE:-$O/art198.log}
ART_STATE=${ART_STATE:-auto}
NEWC=""; NEWS=""
if [ "$ART_STATE" = auto ]; then
  if [ -s "$ART_PRE" ] && [ "$(grep -cE '^ART198: OK ' "$ART_PRE")" = 1 ]; then ART_STATE=post
  else ART_STATE=pre; fi
  say "  工件态自动判定=$ART_STATE（尺=grep -cE 行首锚 ^ART198: OK 于 $ART_PRE，实测 $(grep -cE '^ART198: OK ' "$ART_PRE" 2>/dev/null) 条）"
fi
case "$ART_STATE" in
  pre|post) : ;;
  *) die "ART_STATE=$ART_STATE 不是 pre/post/auto 之一 ⇒ 这条闸空转（坑 653）";;
esac
ARTDESC="逐枚撞平批 194 出货态（枚数由下面 N7 现取）"
if [ "$ART_STATE" = post ]; then
  # 对照侧目录由 $ARTDIR 派生（本腿没有 art 腿的 $MM 变量——批 192 实测：照抄别腿变量名 ⇒ set -u 下
  #   line 400 unbound，且 `2>/dev/null` 把 bash 自己的报错与 die 的报错混成两条同文（坑 676f）。
  PRE198=${PRE198:-${ARTDIR%/*}/pre198}
  [ -d "$PRE198" ] || die "post 态缺对照侧目录 $PRE198（尺=${ARTDIR%/*}/pre198 派生 + -d）⇒ 换了多少没得比（坑 536）"
  NEWC=$(awk -v F=harbor-core-linux-x86_64 '$2==F{print substr($1,1,12)}' "$SUMS7")
  NEWS=$(awk -v F=miaomeng-cli-linux-x86_64 '$2==F{print substr($1,1,12)}' "$SUMS7")
  [ "${#NEWC}" = 12 ] || die "post 态从 $SUMS7 取不到新 core 锚（实测 [$NEWC]，尺=awk \$2 精确匹配 + substr 12）⇒ 工件腿没落 SUMS 或清单形变了（坑 653）"
  [ "${#NEWS}" = 12 ] || die "post 态取不到新 cli 锚（实测 [$NEWS]，尺同上）"
  [ "$NEWC" != "$A_C" ] || die "post 态 SUMS 新 core 锚仍等起点锚 $A_C ⇒ art198 判定行说换了而清单没换（K1 假绿，坑 649）"
  ARTDESC="本批 art198 已换（对照侧撞批 194 锚 $A_C/$A_S，wrapper 仍撞 $W12）"
fi
# 清单由三条通道现取相加，枚数不许写死（坑 648①）：重建件 $NCH7 枚 + wrapper 一枚。
ARTS=( "harbor-core-linux-x86_64|$A_C|$OCB" "miaomeng-cli-linux-x86_64|$A_S|$OSB" "miaomeng-cli|$W12|$WB0" )
N7=$((NCH7 + 1))
[ "$N7" = "${#ARTS[@]}" ] || die "工件枚数 $N7（= 通道 A 的 nch $NCH7 ＋ wrapper 1）≠ 清单 ${#ARTS[@]} 件（尺=数组长度）⇒ 加了清单没加尺（坑 648①）"
DELTA=""   # 逐枚现取（post 态才有值）
nP7=0
for row in "${ARTS[@]}"; do
  IFS='|' read -r nm s12 bb <<<"$row"
  nP7=$((nP7 + 1))
  [ -s "$ARTDIR/$nm" ] || die "现盘缺工件 $ARTDIR/$nm 或零字节（坑 536）"
  mt=$(stat -c %Y "$ARTDIR/$nm")
  [ "$mt" -lt "$T0" ] || die "$nm 的 mtime（$mt）不早于本腿起表（$T0）⇒ 盘上工件在本腿期间被动过，读到的不再是批 194 出货态"
  real=$(hex12 "$ARTDIR/$nm") || die "$nm 现盘 sha12 取形失败（尺=hex12）"
  rb=$(stat -c%s "$ARTDIR/$nm")
  nsum=$(awk -v F="$nm" '$2==F' "$SUMS7" | grep -c .)
  [ "$nsum" = 1 ] || die "$nm 在 $SUMS7 里命中 $nsum 行 ≠ 1（尺=awk \$2 整词计数）⇒ 清单有两行或没行，逐枚对撞没有分母（坑 648②）"
  s12sum=$(awk -v F="$nm" '$2==F{print substr($1,1,12)}' "$SUMS7")
  if [ "$ART_STATE" = post ] && [ "$nm" != miaomeng-cli ]; then
    # post 态（本腿在 art198 之后重跑）：重建件必须已换且撞 SUMS 新行；字节账换锚——
    #   ① 对照侧 sha/字节必须撞平起点锚（证对照侧没被本批污染），② 现盘 Δ 由 stat 现取逐枚点名（不写死）。
    [ "$real" != "$s12" ] || miss="$miss post 态 $nm 现盘仍等批 194 锚 $s12 ⇒ art198 判定行说换了而盘上没换（K1 假绿，坑 649）"
    [ "$real" = "$s12sum" ] || miss="$miss post 态 $nm 现盘 $real ≠ SUMS 新行 $s12sum ⇒ 工件与清单两套值（红线②）"
    [ -f "$PRE198/$nm" ] || die "post 态缺对照侧文件 $PRE198/$nm（尺=-f，目录派生自 ${ARTDIR%/*}/pre198）⇒ Δ 没得算（坑 536）"
    pc=$(hex12 "$PRE198/$nm") || die "对照侧 $PRE198/$nm 取 sha12 失败（尺=hex12）"
    [ "$pc" = "$s12" ] || miss="$miss 对照侧 $nm=$pc ≠ 批 194 锚 $s12 ⇒ 对照侧被本批新件污染（坑 528/676e）"
    pb=$(stat -c%s "$PRE198/$nm")
    [ "$pb" = "$bb" ] || miss="$miss $nm 对照侧字节 $pb ≠ 痕内新值字节 $bb ⇒ 对照侧不是批 194 出货态（坑 528/676e）"
    DELTA="$DELTA $nm=$((rb - pb))"
  else
    # pre 态与 post 态的 wrapper 一枚都走这里：必须逐字撞平起点锚（wrapper 本批不换 ⇒ 漂了要单独归因）。
    [ "$real" = "$s12" ] || miss="$miss $nm 现盘 sha12=$real ≠ 批 194 锚 $s12（出处 $ART_PREV 或 $ART_WRAPLOG）⇒ 本腿跑在 art198 之后或工件被换过（坑 649 顺序耦合；重跑腿请同行前缀赋值 ART_STATE=post）"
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
say "  工件起点账（尺=通道 A $ART_PREV §5 箭头行 nch=$NCH7 枚／通道 B 同名 64 位 sha 前 12 撞平 A／通道 C 包体账新字节 $OCB/$OSB 且痕内 Δ 自证／wrapper 取 $ART_WRAPLOG 锚 $W12；现盘另撞 $SUMS7 + hex12/stat；post 态另加 ${PRE198:-无对照侧目录} 旧件）：$BDESC｜起点 core=$A_C cli=$A_S wrapper=$W12（三通道＋常量四路同值）｜态=$ART_STATE（$ARTDESC）｜新锚 core=${NEWC:-不适用} cli=${NEWS:-不适用}"
say "== 8) 基线重定账（重定腿 gate/rebase198.sh 必须已跑：链序 step198→rebase198→close198→art198，坑 636/649）=="
RBLOG=$O/rebase198.log; OLDB=$O/baseline.json.pre198
[ -s "$REC/baseline.json" ] || die "缺 $REC/baseline.json（坑 536）"
[ -s "$RBLOG" ] || die "缺 $RBLOG 或零字节（坑 536）⇒ 本批 src 动了 lines，基线不重定就是下批拿旧尺量新树（坑 636）"
nROK=$(grep -cE '^REBASE198: OK ' "$RBLOG")
[ "$nROK" = 1 ] || die "rebase198.log 的判定行实测 $nROK 条 ≠ 1（尺名=grep -cE 行首锚）⇒ 重定腿没绿或日志截半，本腿不替它记绿（坑 499/561）"
nRNL=$(grep -cE '^REBASE198: NEEDS-LOOK' "$RBLOG")
[ "$nRNL" = 0 ] || die "rebase198.log 含 NEEDS-LOOK 兜底痕 $nRNL 行 ⇒ 与判定行并存即作废（坑 561）"
[ "$RBLOG" -nt "$O/baseline.json" ] || die "$RBLOG 不比 $O/baseline.json 新 ⇒ 复验跑在重定之前（尺名=-nt，坑 649）"
[ -s "$OLDB" ] || die "缺重定前归档 $OLDB ⇒ 重定没有对照侧（坑 528：必须先 cp -p 再刷）"
FRL=$O/facts.198.json
[ -s "$FRL" ] || die "缺 $FRL（step198 §1b 应已采）⇒ facts 侧断了"
# 两侧不同刻：baseline 由 rebase198 现采写入，facts.198 由 step198 现采 ⇒ 等值断言不是同源自证（坑 668）
python3 - "$O/baseline.json" "$OLDB" "$REC/baseline.json" "$FRL" "$REPO" "$WANT_CHG_KEYS" 2>&1 <<'PY' | tee -a "$LOG"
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
assert not drift, f"重定后仍有非豁免键与 step198 现采不同值（手改而非重采，或两刻之间树被动过）：{drift}"
# 变化键**逐条点名**（rebase198 的 H7 在重定侧做一遍，这里在复验侧独立做一遍：两侧不是同一份代码）
chg = sorted(k for k in new if k not in exempt and new[k] != old[k])
assert chg == want_chg, f"重定前后变化键实测 {chg} ≠ 本批归因 {want_chg}（head 按 TODO-M1 不并账、豁免键只回显）⇒ 有键静默漂了（坑 636/637）"
assert new["lines"] == fa["lines"], f"lines 基线 {new['lines']} ≠ facts {fa['lines']} ⇒ 本批唯一该动的值键没动"
assert old["head"] == new["head"], f"head 键本批不并账（TODO-M1 待业主拍板）：重定前 {old['head']} vs 重定后 {new['head']}"
anc = subprocess.run(["git", "-C", repo, "merge-base", "--is-ancestor", str(new["head"]), "HEAD"], capture_output=True).returncode
assert anc == 0, f"基线 head={new['head']} 不是 HEAD 的祖先（rc={anc}）⇒ 尺子采自另一棵树（坑 631）"
print(f"  重定自证：50 键、键序同 pre198、写法 round-trip 逐字节、records==台架、变化键点名 {len(chg)} 条 {chg}、lines {old['lines']}->{new['lines']}（与 facts.198 同值）、head 沿用 {new['head']}（祖先校验过；TODO-M1 未拍板故不并账）")
print(f"REBASECHK {len(new)} {new['lines']} {old['lines']} {len(drift)} {len(chg)}")
PY
[ "${PIPESTATUS[0]}" = 0 ] || die "§8 基线重定自证不过（尺名=上面 python 的断言链）"
RBC=$(sed -nE 's/^REBASECHK ([0-9]+) ([0-9]+) ([0-9]+) ([0-9]+) ([0-9]+)$/\1 \2 \3 \4 \5/p' "$LOG" | tail -1)
read -r KR1 KR2 KR3 KR4 KR5 <<<"${RBC:-NONE NONE NONE NONE NONE}"
for v in KR1 KR2 KR3 KR4 KR5; do chknum "$v" "${!v}"; done
WANT_CHG_N=$(printf '%s\n' "$WANT_CHG_KEYS" | tr ',' '\n' | grep -c .)
{ [ "$KR1" = 50 ] && [ "$KR4" = 0 ] && [ "$KR2" != "$KR3" ] && [ "$KR5" = "$WANT_CHG_N" ]; } \
  || die "REBASECHK 五数不符形：键数 $KR1（须 50）/ 越界键 $KR4（须 0）/ lines $KR3->$KR2（须不等）/ 变化键 $KR5（须 $WANT_CHG_N）⇒ 重定账没闭上（坑 648②/636）"
for pair in "nc188:NC188" "nc190:NC190" "nc191:NC191"; do
  lg=${pair%%:*}; tag=${pair##*:}
  [ -s "$O/$lg.log" ] || die "缺 $O/$lg.log 或零字节（坑 536）⇒ 尺子换了没重跑 NC 腿（旧绿作废，坑 636）"
  grep -q "^$tag: OK" "$O/$lg.log" || die "$lg.log 无 $tag: OK 判定行（实测 $tag 行 $(grep -c "^$tag" "$O/$lg.log") 条）⇒ NC 腿没绿"
  [ "$O/$lg.log" -nt "$O/baseline.json" ] || die "$lg.log 不比 $O/baseline.json 新 ⇒ 读的是旧基线的绿（重定后必须重跑）"
done
say "  重定腿与三 NC 腿时序自洽：rebase198 判定行 1 条、nc188/nc190/nc191 三件皆新于 $O/baseline.json"
# 跨腿对撞：step198 的原值漂键数（含 head 回显键）与本腿并账变化键数只差 head 一条；
# 差数一变就说明 head 的豁免口径（TODO-M1）与判定行文案不再是同一件事（坑 661/652）。
[ -n "${xKEYN:-}" ] || die "§5 没抽到 step198 的漂键条数槽（xKEYN 空）⇒ 本对撞没有被测侧（坑 638）"
[ "$((xKEYN - KR5))" = 1 ] || die "step198 原值漂键 $xKEYN 条 − 本腿并账变化键 $KR5 条 ≠ 1（尺=两条腿各自现取）⇒ 豁免键不再恰为 head 一条，TODO-M1 口径要重述（坑 661）"
say "  漂键↔并账对撞：step198 原值漂 $xKEYN 条（$xKEYCSV）− 本腿并账 $KR5 条（$WANT_CHG_KEYS）= 1（豁免键=head）"
# 盘↔现盘逐行等值尺（批 192 实测，坑 676e）：新盘是**上一轮**固化的，之后我又改了 close198.sh ⇒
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
# 终盘 vs 构建时盘（坑 676e 的另一半）：art198 §1 会把它验过、并据此出货的那张盘另存 $O/tree198.manifest.build。
#   本腿若在 art 之后重跑并重钉终盘，文档件必然漂 ⇒ 漂离必须逐件归因，且**只允许文本件**；
#   一旦 src/verify/gate 侧漂了，说明出货内容在 art 之后又被动过 ⇒ 工件必须重建，本腿直接停。
BM=$O/tree198.manifest.build
if [ -s "$BM" ]; then
  BDIFF=""; BN=0; BTEXT=0
  while read -r bsha bpath; do
    [ -n "${bpath:-}" ] || continue
    nsha=$(fsha "$bpath" 2>/dev/null) || continue
    [ "$nsha" = "$bsha" ] && continue
    BN=$((BN + 1)); BDIFF="$BDIFF ${bpath##*/}"
    case "$bpath" in
      "$REPO"/tools/refactor-gate/records/*|"$REPO"/tools/refactor-gate/stage/*) BTEXT=$((BTEXT + 1)) ;;
      *) die "构建时盘对照：$bpath 在 art198 出货之后漂了（终盘 $nsha vs 构建时 $bsha）⇒ 非文本件动过，工件必须重建（坑 649/676e）";;
    esac
  done < "$BM"
  say "  构建时盘对照（尺=$BM sha12 $(hex12 "$BM") 逐行撞终盘现值）：漂离 $BN 件，全部落在 records/stage 文本件（实测文本计数尺 $BTEXT/$BN）⇒ 出货内容未动"
  [ "$BN" = "$BTEXT" ] || die "构建时盘漂离 $BN 件中文本件只 $BTEXT 件 ⇒ 分类尺漏件（坑 648②）"
else
  say "  构建时盘 $BM 不在盘 ⇒ 本腿早于 art198（正常首轮），该对照尺本轮不适用"
fi
NMD=$(grep -c . "$MAN1")   # 两分支都要有值：上一行 say 在 if/else 之外，NMD 只在复验分支里算过（坑 662 跨节变量）
say "  新盘↔现盘逐行对撞（尺=fsha 全宽，盘 $NMD 条不含自身）：漂离 $MISM 件${MISMN:+（$MISMN）}"
if [ -n "$miss" ]; then say "CLOSE198: NEEDS-LOOK rid=$RID 前置未闭合 ⇒$miss"; exit 1; fi
say "  前置点名通过（step198 判定行 1 条 $NSEGJ 段、$NRECAL 把尺复算撞平｜改动集 仓内 $NR + 面树 $NV = 并集 $NTOT、交付件 ${NDELIV}/${#DELIV[@]} 齐｜面↔痕 十臂并集 面 $NUNION_F ＋ 尺 $NUNION_S = $NRD 条判据名各自全在面件/源形尺、逐臂 $RSTR 撞平声明、越界前缀 $NPFIX/$NPSPFIX、诱饵零红｜teeth $NTARM 臂还原撞现盘｜order191 ${ON} 臂 + 对拍 $NPAIR/$NPAIRWANT 同字节（枚数现取，坑 648①）｜全量三轮 $FULLGOT 恒等式闭｜起点盘 $NM0 条漂离 $NDR＝集内 $NDR_IN ＋ 例外归因 $NATTR、未登记 $OFF_REAL｜工件 $N7 枚（态 $ART_STATE）三通道撞平批 194 锚｜基线重定 lines $KR3->$KR2｜源形尺 判据 $VS_GOT 条（rule( 行锚 $VS_OCC 行 / 抽取命中 $NA 条，if/else 分支去重后））"
JA=( "$NTOT" "$NR" "$NV" "$NDELIV" "${#DELIV[@]}" "$NSEGJ" \
  "$LOCK_GOT" "$TLOCK_GOT" "$LD_GOT" "$TLINES_GOT" "$TSHA_GOT" \
  "${FACE_GOT[0]}" "${FACE_GOT[1]}" "${FACE_GOT[2]}" "${FACE_GOT[3]}" "${FACE_GOT[4]}" "${FACE_GOT[5]}" "$SHA198_GOT" \
  "$NUNION_F" "$NUNION_S" "$RSTR" "$NPFIX" "$NPSPFIX" \
  "$ORDER_N" "$ON" "$OP" "$OF" "$TEN" "$TE_SHA" "$NPAIR" "$FULLGOT" \
  "$S6A" "$S6B" "$S6C" "$S6D" "$S6E" "$S6F" \
  "$ART_STATE" "$N7" "${ARTSHA0:0:8}" "$(if [ "$ART_STATE" = post ]; then printf '%s' "${NEWC:0:8}"; else printf '未换'; fi)" )
# 调用位数量闸（坑 711）：开局自校量的是**模板 ⇄ 抽取尺**（41/41），量不到**调用位 ⇄ 模板**。
#   bash 的 printf 对缺位**补空串**而非报错 ⇒ 少给一个值，判定行就静默印成「面臂  条」，
#   而 §6 的反抽环因为 read 把后面的值整体左移，仍可能"自洽"（首轮实测少 4 位）。
[ "${#JA[@]}" = "${#DJ[@]}" ] || die "判定行调用位实测 ${#JA[@]} ≠ 模板槽数 ${#DJ[@]}（尺=两侧数组长度现取，样板 DJ 与模板同批校验）⇒ 有槽没喂值，printf 正要用空串补位（坑 711）"
JEMPTY=$(printf '%s\n' "${JA[@]}" | grep -c '^$')
[ "$JEMPTY" = 0 ] || die "判定行调用位里有 $JEMPTY 个空值（尺=逐行 grep -c '^$'）⇒ 某个槽没算出来就开印（坑 536/711）"
JLINE=$(jbuild "${JA[@]}")
# 参数表 ⇄ 模板槽 ⇄ 反抽名 **三侧必须同序同数**（模板 41 槽 = P0..P7 捕获组之和）。
#   首跑实测这里少给 4 个值（六旧只传了 5 张、§4 只给 2 个而模板要 5 个）⇒ bash 的 printf 对缺位
#   **补空串**而不是报错，判定行会静默印出「面臂  条」这种空槽，而开局自校量的是模板⇄抽取尺
#   （41/41 通过），量不到调用位——槽名一少，read 会把后面的值整体左移一格（坑 711）。
# 八尺逐尺验词元数（坑 711 的正解）：`read` 吃的是一维词元流，任何一尺少给一个词，
#   它**后面所有**槽名整体左移——最先响的断言往往离错位点最远（本轮就是 P3 段没抽全，红在 C3C 的项数尺上）。
#   开局自校量的是 模板⇄抽取尺（41/41），量不到"真判定行 ⇄ 抽取尺"，所以这道必须在 JLINE 之后现跑。
NW=0
for _pi in 0 1 2 3 4 5 6 7; do
  eval "_p=\$P$_pi"
  _g=$(printf '%s' "$_p" | grep -oE '\\[1-9]' | LC_ALL=C sort -u | grep -c .)
  _w=$(printf '%s\n' "$(sed -nE "$_p" <<<"$JLINE")" | wc -w)
  [ "$_w" = "$_g" ] || die "反抽尺 P$_pi 命中词元 $_w ≠ 该尺捕获组 $_g（尺=替换段组号去重现取）⇒ 这一段没匹配上或有槽抽空，read 要把后面的槽整体左移（坑 711）"
  NW=$((NW + _w))
done
[ "$NW" = "${#DJ[@]}" ] || die "八尺合计词元 $NW ≠ 模板槽数 ${#DJ[@]}（尺=逐尺现取相加）⇒ 槽名与模板不同源（坑 711）"
read -r C0A C0B C0C C0D C0E C0F C1A C1B C1C C1D C1E C2A C2B C2C C2D C2E C2F C2G C3A C3B C3C C3D C3E C4A C4B C4C C4D C4E C4F C4G C5A C6A C6B C6C C6D C6E C6F C7A C7B C7C C7D <<<"$(jextract "$JLINE")"
[ -n "${C7D:-}" ] || die "反抽位没填满（C7D 空）⇒ 字段数与模板不符（坑 648②）"
for v in C0A C0B C0C C0D C0E C0F C1A C1B C1C C1D C3A C3B C3D C3E C4A C4B C4C C4D C4E C5A C6A C6B C6C C6D C6E C7B; do chknum "$v" "${!v}"; done
for v in C1E C2A C2B C2C C2D C2E C2F C2G C4F; do chkhex "$v" "${!v}"; done
# C3C 是"逐臂"串（10 个计数用 / 连），既不是纯数字也不是 hex ⇒ 单验词形，别塞进上面两个环（坑 676d）
[ "$(printf '%s' "$C3C" | tr '/' '\n' | grep -c .)" = "$TEETH_N" ] || die "反抽的逐臂串 [$C3C] 词元数 ≠ 臂数 $TEETH_N（尺=串内切分现取）⇒ 判定行槽位左移（坑 711）"
case "$C3C" in *[!0-9/]*|'') die "反抽的逐臂串 [$C3C] 含非数字/斜杠字符（坑 646）";; esac
# C7A 是工件 sha 的 8 位前缀（十六进制），不是计数——旧列表把它当纯数字量，判定行刚要落盘就 FATAL
#   非纯数字（批 192 实测 C7A=[30c49307]）。尺子按**值形**分类，不能按"最后一个槽"顺手塞进数字环（坑 676d）。
# 尾段四槽按**值形**分别验（坑 676d：把十六进制锚塞进纯数字环，判定行刚要落盘就 FATAL 非纯数字）。
#   C7A=工件态词（pre/post）、C7B=枚数（纯数字，坑 648①的现取槽）、C7C=旧锚 8 位 hex、
#   C7D=新锚 8 位 hex 或字面「未换」。
#   本腿 export LC_ALL=C ⇒ 字符类按**字节**取补（坑 664 第五形）：`[^｜]` 排除的是 EF BD 9C 三字节，
#     而「未」= E6 9C AA 含 9C ⇒ 该捕获组对「未换」恒不匹配、P7 静默零输出（首跑实测：自校抽出 27 词元 vs 样板 30）。
#     故尾槽一律用**值形枚举**（未换|8hex），不写全角排除。
case "$C7A" in pre|post) : ;; *) die "反抽工件态 [$C7A] 不是 pre/post（尺=P7 词形捕获）⇒ 判定行文案与尺脱钩（坑 646）";; esac
[ "$C7A" = "$ART_STATE" ] || die "判定行工件态 [$C7A] ≠ §7 现判 [$ART_STATE]（尺=同一变量两侧）⇒ 态写假了（坑 662）"
[ "$C7B" = "$N7" ] || die "判定行工件枚数 [$C7B] ≠ §7 现取 $N7（尺=通道 A 的 nch ＋ wrapper 一枚）⇒ 枚数写回了死数字（坑 648①）"
[ "${#C7C}" = 8 ] || die "抽取旧锚 C7C=[$C7C] 长度 ${#C7C} ≠ 8（尺=工件段钉 8 位前缀，坑 655）"
case "$C7C" in *[!0-9a-f]*) die "抽取旧锚 C7C=[$C7C] 含非 16 进制字符（坑 655）";; esac
[ "$C7C" = "${ARTSHA0:0:8}" ] || die "判定行旧锚 [$C7C] ≠ §7 批 194 痕 [${ARTSHA0:0:8}]（尺=同一变量两侧取法）⇒ 反抽与现值脱钩（坑 662）"
if [ "$C7A" = post ]; then
  [ "${#C7D}" = 8 ] || die "post 态新锚 C7D=[$C7D] 长度 ${#C7D} ≠ 8 ⇒ post 态印不出新锚就是假话（坑 662）"
  case "$C7D" in *[!0-9a-f]*) die "post 态新锚 C7D=[$C7D] 含非 16 进制字符（坑 655）";; esac
  [ "$C7D" = "${NEWC:0:8}" ] || die "判定行新锚 [$C7D] ≠ §7 现取 SUMS 新锚 [${NEWC:0:8}]（尺=awk 现取两侧）⇒ 出货值与判定行两套（红线②）"
else
  [ "$C7D" = "未换" ] || die "pre 态新锚槽应印「未换」而实测 [$C7D] ⇒ 态与锚自相矛盾（坑 662）"
fi
{ [ "$C0A" = "$NTOT" ] && [ "$C0B" = "$NR" ] && [ "$C0C" = "$NV" ] && [ "$C0F" = "$NSEGJ" ] \
  && [ "$C1A" = "$LOCK_GOT" ] && [ "$C1D" = "$TLINES_GOT" ] && [ "$C1E" = "$TSHA_GOT" ] \
  && [ "$C2A" = "${FACE_GOT[0]}" ] && [ "$C2B" = "${FACE_GOT[1]}" ] && [ "$C2C" = "${FACE_GOT[2]}" ] \
  && [ "$C2D" = "${FACE_GOT[3]}" ] && [ "$C2E" = "${FACE_GOT[4]}" ] && [ "$C2F" = "${FACE_GOT[5]}" ] \
  && [ "$C2G" = "$SHA198_GOT" ] \
  && [ "$C3A" = "$NUNION_F" ] && [ "$C3B" = "$NUNION_S" ] && [ "$C3C" = "$RSTR" ] \
  && [ "$C3D" = "$NPFIX" ] && [ "$C3E" = "$NPSPFIX" ] \
  && [ "$C4A" = "$ON" ] && [ "$C4E" = "$TEN" ] && [ "$C4F" = "$TE_SHA" ] && [ "$C4G" = "$NPAIR" ] \
  && [ "$C5A" = "$FULLGOT" ] \
  && [ "$C6A" = "$S6A" ] && [ "$C6B" = "$S6B" ] && [ "$C6C" = "$S6C" ] \
  && [ "$C6D" = "$S6D" ] && [ "$C6E" = "$S6E" ] && [ "$C6F" = "$S6F" ]; } \
  || die "判定行反抽与现取值不等：抽[$C0A $C0B $C0C $C0F|$C1A $C1D $C1E|$C2A $C2B $C2C $C2D $C2E $C2F $C2G|$C3A $C3B $C3C $C3D $C3E|$C4A $C4E $C4F $C4G|$C5A|$C6A $C6B $C6C $C6D $C6E $C6F|$C7A $C7B] / 现[$NTOT $NR $NV $NSEGJ|$LOCK_GOT $TLINES_GOT $TSHA_GOT|${FACE_GOT[*]} $SHA198_GOT|$NUNION_F $NUNION_S $RSTR $NPFIX $NPSPFIX|$ON $TEN $TE_SHA $NPAIR|$FULLGOT|$S6A $S6B $S6C $S6D $S6E $S6F|${ARTSHA0:0:8} $N7]（坑 662/711）"
# §6 段的三把独立尺（少一把就退化成"印什么抽什么"）：分账恒等、状态词形、冻结↔现盘再取一次。
[ "$((C6C + C6D))" = "$C6B" ] || die "抽取侧漂离分账自相矛盾：集内 $C6C ＋ 例外 $C6D ≠ 漂离 $C6B ⇒ 判定行印的是两套数（坑 662）"
case "$C6F" in 新建固化|SAME) : ;; *) die "反抽起点盘状态 [$C6F] 不是 新建固化/SAME（尺=P6 词形捕获）⇒ 文案与尺脱钩（坑 646）";; esac
[ "$C6E" = "$(grep -c . "$MAN1")" ] || die "判定行新盘条数 [$C6E] ≠ 落盘现取 [$(grep -c . "$MAN1")] ⇒ 冻结后盘又被改（坑 662/528）"
[ "${C0D}/${C0E}" = "$NDELIV/${#DELIV[@]}" ] \
  || die "判定行的交付件点名 [$C0D/$C0E] ≠ §1 现取 [$NDELIV/${#DELIV[@]}]（尺=点名循环计数 × 清单长度）⇒ 满分写法会遮掉缺件（坑 668）"
[ "$((C0B + C0C))" = "$C0A" ] || die "判定行改动集段自相矛盾：仓内 $C0B + 面树 $C0C ≠ 并集 $C0A（§1 已用去重尺证过两侧不相交）（坑 662）"
[ "$((C4C + C4D))" = "$C4B" ] || die "判定行 order191 段自相矛盾：通过 $C4C + 失败 $C4D ≠ 臂数 $C4B（坑 662）"
# 这两条原本是 close197 的旧槽形（那时 C3B 才是逐臂串）。批 195 把调用位补齐后，槽名一右移，
#   旧尺就在**新槽**上量出了假红——更坏的是它引用的 `$ARMS_RED` 本件从没定义过：`set -u` 只在 `$(…)`
#   子 shell 里炸，父进程拿到空串 ⇒ 红因自己印出"红臂清单 0 条"的假话（坑 713）。
#   现在锚一律吃本件实有的臂表：项数撞 $NAA（§2 由 ARMS_ALL 现取并与 $TEETH_N 撞平），长度撞 $RSTR。
[ "$(printf '%s\n' "$C3C" | tr '/' '\n' | grep -c .)" = "$NAA" ] \
  || die "判定行逐臂串 [$C3C] 的项数 ≠ 臂表 $NAA 条（尺=ARMS_ALL 词元现取，§2 已钉 $NAA==$TEETH_N）⇒ 臂与数不齐（坑 648②）"
[ "${#C3C}" = "${#RSTR}" ] || die "判定行逐臂串长度 ${#C3C} ≠ 现取 ${#RSTR} ⇒ 抽取错位（坑 648②）"
say "$JLINE"
grep -q '^CLOSE198: OK ' "$LOG" || { echo "FATAL 判定行没落盘（坑 179③）LOG=$LOG"; exit 1; }
chown zen:zen "$LOG" "$O/close198.rid" 2>/dev/null
DONE=1
echo done
