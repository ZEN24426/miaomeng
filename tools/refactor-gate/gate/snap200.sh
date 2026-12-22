#!/bin/bash
# 批 197 的 mm-workspace 快照腿（#228 出货尾的最后一格；脚本号 = 批号 + 3 ⇒ 200）。
#
# 与 snap199.sh 的差别（本批是**沿用批**：art200 不重建、不落 beta1）：
#   ① 前置腿少一条 rebase200（本批 src 零字节 ⇒ 没有基线重定腿，AGENTS 口径），多一条 probe200
#      （定案腿的判定痕是下批考古的唯一出处）⇒ 五条腿逐腿现取计数，不写死"5 条"（坑 648①）。
#   ② 工件锚**仍是批 196 那两枚**（4409a64e3457／f863e9a19150）：沿用批的快照若出现新锚，
#      说明有人在 art200 之外重建并替换了出货件 ⇒ 本腿当场红（比批 196 那条"等本批记录锚"更硬）。
#   ③ 对照侧目录换成 pre200（批 196 出货态留档，由 art200 §5 建立）。
#
# 修掉的三处母本缺陷（逐条带出处，别把"照抄"当默认正确）：
#   D1（坑 581 余项）母本 §0 的纪律注释写着"facecheck 另跑一次带 rev=HEAD 作上次快照的对照"，
#      而 §2 的**代码只跑了工作区那一次** ⇒ 注释在替代码说话（坑 662 的同族：文案与尺脱钩）。
#      本件真跑两次，并把两个读数都进判定行、配一条"新快照面数 ≥ 上次快照、差值 ≤1"的棘轮。
#   D2（坑 666/挂账 #212）母本 §1e 的台架尺件清单是手抄的 14 个文件名 ⇒ 换批就过期。
#      本件从 $GG/art200.sh 的 `SYNC=${ART200_SYNC:-"…"}` 行**现取**（与 close200 §4 同一把尺），
#      并断言"清单件数 == 实际拷成功件数"——静默少件（坑 693 的形态）当场红。
#   D3（覆盖账的洞）母本 §1c 只同步 `tracking/*.md`，于是 `tracking/SIZES.csv`（包体台账）与
#      `tracking/tools/sizeledger.py`（写账工具）**从没进过快照** ⇒ 从快照复原的那棵树里，
#      下一批的 record 会拿着一份过期台账追加，Δ 账直接断（现取实测：快照侧无 SIZES.csv，见 §1c 的探测）。
#      本件把 .md ∪ .csv ∪ tools/*.py 一并同步，件数由同一个环现取。
#   D4（同步完整性）母本只数"cp 成功几件"，不验"快照侧与源树是否逐字节同" ⇒ cp 被中断/属主挡下
#      （root 写 zen 仓的常见形，坑 484/541）时那件仍是上一批的旧内容而计数照加。
#      本件 §3 补三面对账尺：源独有 / 快照独有 / 同路径不同串，三个都必须 0 才许记 OK。
#
# 纪律：坑 435/563 本腿不构建、不跑测，纯文件同步，但仍在 close/art 之后跑（顺序耦合，坑 649）；
#   坑 542/559 同步前先确认 origin/mutsumi 已含本批链件，否则快照比公开仓新＝复原后找不到尺子；
#   坑 648① 判定行所有计数现取；坑 655 sha12=sha256sum|cut -c1-12 且印计数带尺名；
#   坑 656 落点自证（沙箱干跑请同行前缀赋值 SNAP200_EXPECT=/tmp S=/tmp/…）；
#   坑 662 判定行算完即冻结成常量串；坑 664/739 正则字符类只放 ASCII、本腿 export LC_ALL=C；
#   坑 669 sed 替换段 ≤9 组（本件最大恰 9，段内再多必须拆段）；判定行斜杠一律全角（ASCII / 会打断 s///）；
#   本机**没有 rsync**（实测 command not found）⇒ 一律 cp -p 逐项覆盖、不用 --delete 式整刷
#   （快照侧的历史留档件删掉就是丢证据，坑 528 的正面是"不覆盖不删"）。
set -u
export LC_ALL=C

L=/home/zen
EXPECT=${SNAP200_EXPECT:-$L/mm-workspace}
S=${S:-$L/mm-workspace}
G=${G:-$L/cjtmp/gate}
O=${O:-$G/out}
K=$L/MiaoMeng/miaomeng
GG=$K/tools/refactor-gate/gate
VF=$L/MiaoMeng/verify
TRK=$L/MiaoMeng/tracking
ART=$L/MiaoMeng/artifacts
LOG=$O/snap200.log

say(){ printf '%s\n' "$*" | tee -a "$LOG"; }
die(){ say "SNAP200: FAIL $*"; DONE=1; exit 1; }
sha12(){ sha256sum "$1" | cut -c1-12; }
chknum(){ local nm=$1 v=$2
  [ -n "$v" ] || die "计数 $nm 为空 ⇒ 上游那把尺没落点（坑 536/646）"
  [ "$(printf '%s\n' "$v" | grep -c .)" = 1 ] || die "计数 $nm=[$v] 多行（尺=grep -c .）⇒ 上游判定痕印了两轮（坑 648②）"
  case "$v" in (*[!0-9]*) die "计数 $nm=[$v] 含非数字字符（尺=ASCII 字符类，本腿 LC_ALL=C）⇒ 抽取错位（坑 664/648②）";; esac
}
chkhex(){ local nm=$1 v=$2
  [ "${#v}" = 12 ] || die "$nm=[$v] 长度 ${#v} ≠ 12（尺=与 sha12 同形）（坑 655）"
  case "$v" in (*[!0-9a-f]*) die "$nm=[$v] 含非 16 进制字符（坑 655）";; esac
}
# ---- 守卫序（坑 656/179）：一切副作用之前，且守卫本身不走 say（此刻 $LOG 还不存在）----
[ "$S" = "$EXPECT" ] || { echo "FATAL 落点越界（坑 656）：S=$S 不是要求的快照仓本体 $EXPECT；沙箱干跑请同行前缀赋值 SNAP200_EXPECT=/tmp S=/tmp/…"; exit 1; }
[ -d "$S/.git" ] || { echo "FATAL 快照仓不存在：$S/.git（实测 $(ls -ld "$S" 2>&1)）"; exit 1; }
mkdir -p "$O" || { echo "FATAL 无法创建 $O（$(ls -ld "$O" 2>&1)）"; exit 1; }
: > "$LOG"
DONE=0
trap 'rc=$?; [ "$DONE" = 1 ] || say "SNAP200: NEEDS-LOOK（收尾未通过，红因见上方 FAIL 行，坑 561）rc=$rc"' EXIT
say "落点 S=$S LOG=$LOG 仓=$K 面树=$VF 台架=$G 期望前缀=$EXPECT uid=$(id -u)"
# 字节截断的尺必须先自证前提（坑 677h／art199 尾项 #202）：本腿 LC_ALL=C ⇒ ${串:0:N} 按字节切，
#   含中文的诊断串会切成非法 UTF-8；若本机不按字节切，这条尺就是空转 ⇒ 当场点名而不是假绿。
cslice(){ [ -n "${1:-}" ] || return 0; printf '%s' "$1" | LC_ALL=C.utf8 awk -v n="$2" '{print substr($0,1,n)}'; }
_cs_probe="快照↔源树对账 3 件"
if printf '%s' "${_cs_probe:0:5}" | iconv -f utf-8 -t utf-8 >/dev/null 2>&1; then
  die "cslice 前提断言红：N=5 处仍切出合法 UTF-8 ⇒ 本机不按字节切，这条尺空转（尺=iconv 回环）"
fi
_cs_good=$(cslice "$_cs_probe" 5)
printf '%s' "$_cs_good" | iconv -f utf-8 -t utf-8 >/dev/null 2>&1 \
  || die "cslice 仍切出非法 UTF-8 ⇒ 无 C.utf8 locale（尺=iconv 回环）（坑 677h）"
[ "$_cs_good" = "快照↔源树" ] || die "cslice 取 5 字符实测 [$_cs_good] ≠ 期望 [快照↔源树]（尺=awk substr 字符形）⇒ 截断尺本身坏了（坑 677h）"
say "  开局自证（尺=iconv 回环）：字节形在 N=5 处非法 UTF-8 前提在位、字符形取满 5 字符且回环合法"
# 沿用工件锚常量（批 196 出货态＝批 197 沿用态；与 art200 §3 的 ANCH 表同值，坑 640 跨腿同口径）
ANCH_CORE=${SNAP200_CORE:-4409a64e3457}
ANCH_CLI=${SNAP200_CLI:-f863e9a19150}

# ---- 判定行模板 + 槽位表 + 样板 + 抽取尺（四侧同数；#219 的坑 711 闸接进 snap 家族）----
JTMPL='SNAP200: OK mm-workspace 快照同步并自洽（批 197 沿用批：出货件与批 196 逐字节同串）｜前置 %s 腿判定行在盘、缺痕 %s 条（尺=grep -cE 行首锚逐腿现取）｜起点盘 tree200 %s 条 sha12 %s、基线 sha12 %s（本批未重定）｜未推 %s 枚、HEAD %s、origin 上 200 家族链件 %s 件（尺=git cat-file 逐件现取）｜SUMS 整份 OK %s 行 FAILED %s 行、锚 core %s cli %s 撞平批 196 常量｜同步计数 tools %s verify-src %s tracking %s beta1 %s pre200 %s 台架证据 %s 尺件 %s／%s 件（面树实况 .cj=%s）｜facecheck 工作区 %s／%s 全中、上次快照 rev 对照 %s 张（棘轮差 ≤1）｜快照↔源树 .cj 对账：快照 %s 件、源独有 %s 件、快照独有 %s 件、同路径不同串 %s 件、待提交 %s 项'
jbuild(){ printf "$JTMPL" "$@"; }
HTITLE='SNAP200: OK mm-workspace 快照同步并自洽（批 197 沿用批：出货件与批 196 逐字节同串）'
P1='s/^'"$HTITLE"'｜前置 ([0-9]+) 腿判定行在盘、缺痕 ([0-9]+) 条（尺=grep -cE 行首锚逐腿现取）.*/\1 \2/p'
P2='s/^.*｜起点盘 tree200 ([0-9]+) 条 sha12 ([0-9a-f]{12})、基线 sha12 ([0-9a-f]{12})（本批未重定）.*/\1 \2 \3/p'
P3='s/^.*｜未推 ([0-9]+) 枚、HEAD ([0-9a-f]{7})、origin 上 200 家族链件 ([0-9]+) 件（尺=git cat-file 逐件现取）.*/\1 \2 \3/p'
P4='s/^.*｜SUMS 整份 OK ([0-9]+) 行 FAILED ([0-9]+) 行、锚 core ([0-9a-f]{12}) cli ([0-9a-f]{12}) 撞平批 196 常量.*/\1 \2 \3 \4/p'
P5='s/^.*｜同步计数 tools ([0-9]+) verify-src ([0-9]+) tracking ([0-9]+) beta1 ([0-9]+) pre200 ([0-9]+) 台架证据 ([0-9]+) 尺件 ([0-9]+)／([0-9]+) 件（面树实况 \.cj=([0-9]+)）.*/\1 \2 \3 \4 \5 \6 \7 \8 \9/p'
P6='s/^.*｜facecheck 工作区 ([0-9]+)／([0-9]+) 全中、上次快照 rev 对照 ([0-9]+) 张（棘轮差 ≤1）.*/\1 \2 \3/p'
P7='s/^.*｜快照↔源树 \.cj 对账：快照 ([0-9]+) 件、源独有 ([0-9]+) 件、快照独有 ([0-9]+) 件、同路径不同串 ([0-9]+) 件、待提交 ([0-9]+) 项$/\1 \2 \3 \4 \5/p'
jextract(){ local X=$1
  { sed -nE "$P1" <<<"$X"; sed -nE "$P2" <<<"$X"; sed -nE "$P3" <<<"$X"; sed -nE "$P4" <<<"$X"
    sed -nE "$P5" <<<"$X"; sed -nE "$P6" <<<"$X"; sed -nE "$P7" <<<"$X"; } | tr '\n' ' ' | sed 's/ *$//'
}
SPECS=(
  NPLEG:d NPMISS:d
  MANN:d MANSHA:h BSHA:h
  NUNP:d HEADC:c NOGATE:d
  OKC:d BADC:d CORE12:h CLI12:h
  C1:d C2:d C3:d C4:d C5:d C6:d C8:d C8W:d NFACE:d
  FCW:d FCM:d FHW:d
  SNFACE:d SRONLY:d SNONLY:d SNDIFF:d SNOW:d
)
VNAMES=(); VTYPES=()
for _sp in "${SPECS[@]}"; do VNAMES+=("${_sp%%:*}"); VTYPES+=("${_sp##*:}"); done
NSPC=${#SPECS[@]}
tcheck(){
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
# 样板 29 词元＝模板 %s 槽数：数值槽递增、hex 槽用真锚形、提交界槽 7 位。
#   尾段三个 0 是"三独有尺必须 0"的值形枚举位（不合槽形会当场红，而不是等运行时）。
DJ=(2 3
    4 581983240380 756aa1daa8a8
    7 abcdef1 8
    9 10 4409a64e3457 f863e9a19150
    11 12 13 14 15 16 17 17 18
    19 20 21
    22 0 0 0 23)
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
  die "判定行往返自校不过：抽出 [$(cslice "$DGOT" 240)] ≠ 样板 [$(cslice "${DJ[*]}" 240)]（首个差异位 $(python3 -c "
a='${DJ[*]}'.split(); b='$DGOT'.split()
i=0
while i<min(len(a),len(b)) and a[i]==b[i]: i+=1
print(i+1)")）⇒ 尺与文案脱钩，本腿不配开跑（坑 672/648②）"; }
NSEGD=$(awk -F'｜' '{print NF}' <<<"$DLINE")
[ "$NSEGD" = 8 ] || die "样板段数实测 $NSEGD ≠ 8（尺=awk -F 全角竖线 NF）⇒ 有段被并入（坑 648②）"
[ "$(printf '%s' "$JTMPL" | grep -o '｜' | wc -l)" = "$((NSEGD - 1))" ] || die "模板分隔符数与样板段数不吻合（尺=grep -o 计数）（坑 648②）"
read -r -a DSAMP <<<"$DGOT"
tcheck DSAMP "样板行反抽" || die "槽位表在样板上不成立 ⇒ 表与抽取尺有一侧坏了（坑 672/692）"
PSLOTS="P1:2 P2:3 P3:3 P4:4 P5:9 P6:3 P7:5"
PSUM=0; PRULN=0
for pair in $PSLOTS; do
  _p=${pair%%:*}; _w=${pair##*:}
  eval "_txt=\$$_p"
  [ -n "${_txt:-}" ] || die "抽取尺 $_p 没定义（坑 536）"
  _g=$(printf '%s' "$_txt" | grep -oE '\\[1-9]$|\\[1-9][^0-9]' | tr -d '\\' | grep -v '^ *$' | LC_ALL=C sort -n -u | grep -c .)
  [ "$_g" = "$_w" ] || die "抽取尺 $_p 替换段组号实测 $_g ≠ 声明 $_w 槽（尺=组号去重现取）⇒ 尺与槽位表不同源（坑 711/648②）"
  [ "$_g" -le 9 ] || die "抽取尺 $_p 捕获组 $_g > 9 ⇒ 第 10 组起被 sed 当字面量（坑 669）"
  PSUM=$((PSUM + _w)); PRULN=$((PRULN + 1))
done
[ "$PSUM" = "$NDJ" ] || die "$PRULN 把抽取尺合计 $PSUM ≠ 模板槽数 $NDJ（尺=逐尺现取相加）⇒ 有槽反抽不到＝假白名单（坑 672）"
[ "$PRULN" = "$((NSEGD - 1))" ] || die "抽取尺把数 $PRULN ≠ 段数−1（$NSEGD−1）⇒ 首段是标题段没槽（坑 672/648①）"
say "判定行四侧同数 $NPCT/$NSPC/$NDJ/$PSUM 通过（$NSEGD 段、$PRULN 把尺，坑 672/692/711）"

say "== 0) 开工核对：五条腿判定行 + 两个锚 + 已 push（沿用批没有 rebase 腿）=="
LEGS=( "step200:STEP200" "close200:CLOSE200" "art200:ART200" "teeth200a:TEETH200A" "probe200:PROBE200" )
NPLEG=0; NPMISS=0; MISST=""
for pair in "${LEGS[@]}"; do
  f=${pair%%:*}; lab=${pair##*:}
  NPLEG=$((NPLEG + 1))
  [ -s "$O/$f.log" ] || { say "  FATAL 缺 $O/$f.log 或零字节（坑 536）"; NPMISS=$((NPMISS + 1)); MISST="$MISST $f(缺件)"; continue; }
  nok=$(grep -cE "^$lab: OK " "$O/$f.log")
  [ "$nok" = 1 ] || { say "  FATAL $f.log 判定行实测 $nok 条 ≠ 1（尺=grep -cE 行首锚）"; NPMISS=$((NPMISS + 1)); MISST="$MISST $f($nok 条)"; }
  nfb=$(grep -cE "^$lab: NEEDS-LOOK|^$lab: FAIL|ABORT" "$O/$f.log")
  [ "$nfb" = 0 ] || { say "  FATAL $f.log 含兜底/ABORT 痕 $nfb 行 ⇒ 与判定行并存即作废（坑 561）"; NPMISS=$((NPMISS + 1)); MISST="$MISST $f(兜底 $nfb)"; }
  say "  核对 $f：判定行 1 条、兜底 0 行（尺=grep -cE 行首锚现取）"
done
[ "$NPLEG" = "${#LEGS[@]}" ] || die "腿环实走 $NPLEG ≠ 清单 ${#LEGS[@]}（尺=数组长度）⇒ 有腿静默没验（坑 648①）"
[ "$NPMISS" = 0 ] || die "前置有 $NPMISS 处不合格：$MISST ⇒ 链没闭合就不许同步快照（坑 499/542）"
MAN=$K/tools/refactor-gate/records/tree200.manifest
[ -s "$MAN" ] || die "仓内缺 $MAN（close200 §6 应新建固化）⇒ 下批起点盘断了（坑 528）"
MANN=$(grep -c . "$MAN"); chknum MANN "$MANN"
MANSHA=$(sha12 "$MAN"); chkhex MANSHA "$MANSHA"
[ -s "$K/tools/refactor-gate/records/baseline.json" ] || die "仓内缺 baseline.json（坑 536）"
BSHA=$(sha12 "$K/tools/refactor-gate/records/baseline.json"); chkhex BSHA "$BSHA"
say "核对 起点盘 tree200：条数=$MANN sha12=$MANSHA｜基线 sha12=$BSHA（尺名=grep -c . 与 sha12，本批不重定故只记串不比对）"
# D2：链件清单**现取**自仓内 art200.sh 的 SYNC 行（与 close200 §4 同一把尺），不再手抄文件名。
SYNC=$(sed -nE 's/^SYNC=\$\{ART200_SYNC:-"([^"]*)"\}/\1/p' "$GG/art200.sh")
[ -n "$SYNC" ] || die "从 $GG/art200.sh 抽不到 SYNC 清单（实测首行 [$(head -1 "$GG/art200.sh" | cut -c1-40)]）⇒ 行首字面形被改，快照腿的清单没有出处（坑 653/666）"
C8W=$(printf '%s\n' $SYNC | grep -c .); chknum C8W "$C8W"
[ "$C8W" -gt 0 ] || die "SYNC 清单实测 $C8W 件 ⇒ 空清单会让 origin 对撞与拷尺双双恒绿（坑 638）"
git -C "$K" show "origin/mutsumi:tools/refactor-gate/gate/close200.sh" >/dev/null 2>&1 \
  || die "origin/mutsumi 上没有 close200.sh ⇒ 先 push 再快照（坑 542/559）"
NOGATE=0; NGMISS=""
for f in $SYNC; do
  if git -C "$K" cat-file -e "origin/mutsumi:tools/refactor-gate/gate/$f" 2>/dev/null; then
    NOGATE=$((NOGATE + 1))
  else
    NGMISS="$NGMISS $f"
  fi
done
[ "$NOGATE" = "$C8W" ] || die "origin/mutsumi 上缺 $C8W 清单里的链件：$NGMISS（实测 $NOGATE／$C8W，尺=git cat-file 逐件）⇒ 快照会比公开仓新，复原后找不到尺子（坑 542/559）"
NUNP=$(git -C "$K" rev-list --count origin/mutsumi..HEAD); chknum NUNP "$NUNP"
[ "$NUNP" = 0 ] || die "内核仓还有 $NUNP 枚未推 ⇒ 快照领先公开仓，先 push 再来（坑 542）"
HEADC=$(git -C "$K" rev-parse --short HEAD)
case "$HEADC" in ???????) : ;; *) die "HEAD 短号 [$HEADC] 长度 ${#HEADC} ≠ 7（尺=git rev-parse --short）（坑 655）";; esac
say "核对 push：未推 $NUNP 枚、HEAD=$HEADC、origin 上链件 $NOGATE／$C8W 件（尺名随文）"
# 工件自证：沿用批 ⇒ 两枚锚必须还是批 196 那两枚（出现新锚就是有人在 art200 之外换了出货件）。
(cd "$ART/beta1" && sha256sum -c SHA256SUMS) > "$O/snap200.artcheck.log" 2>&1 \
  || die "artifacts/beta1 的 SHA256SUMS 校验未过（详见 $O/snap200.artcheck.log，末行 [$(tail -1 "$O/snap200.artcheck.log")]）"
OKC=$(grep -c ': OK$' "$O/snap200.artcheck.log"); BADC=$(grep -c 'FAILED' "$O/snap200.artcheck.log")
SUMSN=$(wc -l < "$ART/beta1/SHA256SUMS")
[ "$OKC" = "$SUMSN" ] || die "SUMS 校验 OK 行 $OKC ≠ 清单行数 $SUMSN（尺名=grep -c 行尾 vs wc -l）⇒ 有行没被校验到（坑 648②）"
[ "$BADC" = 0 ] || die "SUMS 有 $BADC 条 FAILED（尺=grep -c FAILED）"
CORE12=$(sha12 "$ART/beta1/harbor-core-linux-x86_64"); CLI12=$(sha12 "$ART/beta1/miaomeng-cli-linux-x86_64")
chkhex CORE12 "$CORE12"; chkhex CLI12 "$CLI12"
[ "$CORE12" = "$ANCH_CORE" ] || die "harbor-core sha12=$CORE12 ≠ 批 196 锚 $ANCH_CORE ⇒ 沿用批的出货件被换了，本腿拒绝把新件同步进快照（坑 651）"
[ "$CLI12" = "$ANCH_CLI" ] || die "cli sha12=$CLI12 ≠ 批 196 锚 $ANCH_CLI（尺=sha12 同把）⇒ 同上"
say "核对 工件：SUMS OK=$OKC FAILED=$BADC（清单 $SUMSN 行，尺名随文）｜锚 core=$CORE12 cli=$CLI12 撞平批 196 常量 $ANCH_CORE/$ANCH_CLI"

say "== 1) 同步（cp -p 逐项，不 --delete；快照侧历史留档件删掉就是丢证据）=="
NFACE=$(ls "$VF"/src/*.cj 2>/dev/null | grep -c .); chknum NFACE "$NFACE"
[ "$NFACE" -gt 0 ] || die "面树 .cj 实况 $NFACE 件 ⇒ 空源树会把快照同步成空壳（坑 638）"
c1=0; c2=0; c3=0; c4=0; c5=0; c6=0; c8=0
mkdir -p "$S/miaomeng/tools/refactor-gate"
for d in gate records stage; do
  mkdir -p "$S/miaomeng/tools/refactor-gate/$d"
  for f in "$K"/tools/refactor-gate/$d/*; do
    [ -f "$f" ] || continue
    cp -p "$f" "$S/miaomeng/tools/refactor-gate/$d/" && c1=$((c1 + 1))
  done
done
KSRC=$(find "$K/tools/refactor-gate" -maxdepth 2 -type f | grep -c .); chknum KSRC "$KSRC"
[ "$c1" = "$KSRC" ] || die "tools 镜像拷 $c1 件 ≠ 源侧常规文件 $KSRC 件（尺=find maxdepth 2 计数）⇒ 有件静默没拷（坑 693/648①）"
say "同步 tools 镜像：$c1 件（尺=cp 成功计数，与 find 源侧 $KSRC 撞平）"
mkdir -p "$S/verify/src"
for f in "$VF"/src/*; do
  [ -f "$f" ] || continue
  cp -p "$f" "$S/verify/src/" && c2=$((c2 + 1))
done
VSRC=$(find "$VF/src" -maxdepth 1 -type f | grep -c .); chknum VSRC "$VSRC"
[ "$c2" = "$VSRC" ] || die "verify/src 拷 $c2 件 ≠ 源侧 $VSRC 件（尺=find maxdepth 1 计数）⇒ 静默少件（坑 693）"
for f in "$VF"/cjpm.toml "$VF"/cjpm.lock "$VF"/config.yaml; do
  [ -f "$f" ] && cp -p "$f" "$S/verify/"
done
say "同步 verify：src 件 $c2 个（与源侧 find 撞平；面树实况 .cj=$NFACE）"
# D3：tracking 不再只拷 .md —— 包体台账（SIZES.csv）与写账工具（sizeledger.py）必须一起进快照。
mkdir -p "$S/tracking/tools"
for f in "$TRK"/*.md "$TRK"/*.csv; do
  [ -f "$f" ] || continue
  cp -p "$f" "$S/tracking/" && c3=$((c3 + 1))
done
for f in "$TRK"/tools/*.py; do
  [ -f "$f" ] || continue
  cp -p "$f" "$S/tracking/tools/" && c3=$((c3 + 1))
done
TRKSRC=$( { ls "$TRK"/*.md "$TRK"/*.csv 2>/dev/null; ls "$TRK"/tools/*.py 2>/dev/null; } | grep -c .)
chknum TRKSRC "$TRKSRC"
[ "$c3" = "$TRKSRC" ] || die "tracking 拷 $c3 件 ≠ 源侧 $TRKSRC 件（尺=三类文件 glob 并集计数）⇒ 台账／工具静默没同步（D3，坑 693）"
[ -f "$S/tracking/SIZES.csv" ] || die "快照侧没有 SIZES.csv ⇒ 复原树里的包体账从上一批起就断（D3 的正面证据，坑 536）"
say "同步 tracking：$c3 件（.md ＋ .csv ＋ tools/*.py，尺=源侧 glob 并集 $TRKSRC 撞平；母本只拷 .md 的洞已闭）"
mkdir -p "$S/artifacts/beta1"
for f in "$ART"/beta1/*; do
  [ -f "$f" ] || continue
  cp -p "$f" "$S/artifacts/beta1/" && c4=$((c4 + 1))
done
say "同步 beta1：$c4 件（尺=常规文件逐项 cp 计数，目录项不计）"
if [ -d "$ART/pre200" ]; then
  mkdir -p "$S/artifacts/pre200"
  for f in "$ART"/pre200/*; do [ -f "$f" ] || continue; cp -p "$f" "$S/artifacts/pre200/" && c5=$((c5 + 1)); done
  say "同步 pre200：$c5 件（对照侧＝批 196 出货态留档，由 art200 §5 建立）"
else
  die "$ART/pre200 不在盘 ⇒ art200 的对照侧腿没落盘，快照里没有 Δ=0 的对照件（坑 536/651）"
fi
# 台架证据：本批 200 家族日志与尺件产物（判定痕的唯一出处）。
mkdir -p "$S/cjtmp/gate/out" || die "无法建快照 gate/out（$(ls -ld "$S/cjtmp/gate" 2>&1)）"
for f in "$O"/*200* "$O"/facts.200.json "$O"/faces.pre200.txt "$O"/faces.200*.txt "$O"/order191.*; do
  [ -e "$f" ] || continue
  if [ -d "$f" ]; then
    mkdir -p "$S/cjtmp/gate/out/$(basename "$f")"
    cp -p "$f"/* "$S/cjtmp/gate/out/$(basename "$f")/" 2>/dev/null
  else
    cp -p "$f" "$S/cjtmp/gate/out/" && c6=$((c6 + 1))
  fi
done
[ "$c6" -gt 0 ] || die "台架证据同步 0 件（尺=cp 计数）⇒ 快照里没有本批判定痕，下批考古断源（坑 587/536）"
mkdir -p "$S/cjtmp/gate"
for f in $SYNC; do
  [ -f "$G/$f" ] || { say "  FATAL 清单里的 $f 不在台架盘（尺=逐件 [ -f ]）"; continue; }
  cp -p "$G/$f" "$S/cjtmp/gate/" && c8=$((c8 + 1))
done
[ "$c8" = "$C8W" ] || die "尺件拷 $c8 件 ≠ SYNC 清单 $C8W 件（尺=两处独立计数）⇒ cp 被属主挡下（坑 484/541）或清单有幽灵件（坑 693）"
say "同步 台架：证据文件 $c6 个（尺=常规文件 cp 计数，目录另计）、尺件 $c8／$C8W 件（尺=SYNC 现取清单，D2 换掉了母本的手抄名表）"

say "== 2) 快照自洽闸（D1：facecheck 两个方向各跑一次，母本只跑了工作区那次）=="
[ -x "$GG/facecheck.sh" ] || [ -f "$GG/facecheck.sh" ] || die "缺 $GG/facecheck.sh（坑 536）⇒ 自洽闸没处取"
bash "$GG/facecheck.sh" "$S" > "$O/snap200.facecheck.log" 2>&1 \
  || die "facecheck（工作区）未过：$(tail -2 "$O/snap200.facecheck.log" | tr '\n' '|')"
grep -q '^FACECHECK: OK ' "$O/snap200.facecheck.log" || die "facecheck 工作区日志里没有判定行（实测末行 [$(tail -1 "$O/snap200.facecheck.log")]）⇒ 文案漂了，本尺失锚（坑 653）"
read -r FCW FCM <<<"$(grep -m1 '^FACECHECK: OK ' "$O/snap200.facecheck.log" | sed -nE 's/.*（([0-9]+)\/([0-9]+) 全中）.*/\1 \2/p' | tr '\n' ' ')"
chknum FCW "$FCW"; chknum FCM "$FCM"
[ -n "$FCW" ] || die "从工作区 facecheck 判定行抽不出 登记／定义 两数（实测行 [$(grep -m1 '^FACECHECK: OK ' "$O/snap200.facecheck.log" | cut -c1-70)]）⇒ 抽取式与文案脱钩（坑 646）"
say "  facecheck 工作区：登记 $FCW 张、树内定义 $FCM 个 tXxx（尺=整行锚定两槽，非写死）"
# 上次快照的对照侧：rev=HEAD（本腿只同步未提交 ⇒ HEAD 仍是上一批的快照提交）。
SNREV=${SNAP200_REV:-HEAD}
git -C "$S" cat-file -e "$SNREV:verify/src/main.cj" 2>/dev/null \
  || die "$S 的 $SNREV 取不到 verify/src/main.cj ⇒ 对照侧断了（尺=git cat-file -e），本腿不许退化成只跑工作区（D1，坑 536）"
bash "$GG/facecheck.sh" "$S" "$SNREV" > "$O/snap200.facecheck.rev.log" 2>&1 \
  || die "facecheck（rev=$SNREV，上次快照）未过：$(tail -2 "$O/snap200.facecheck.rev.log" | tr '\n' '|')"
FHW=$(grep -m1 '^FACECHECK: OK ' "$O/snap200.facecheck.rev.log" | sed -nE 's/.*（([0-9]+)\/[0-9]+ 全中）.*/\1/p')
chknum FHW "$FHW"
[ -n "$FHW" ] || die "从 rev 侧 facecheck 抽不出登记数 ⇒ 抽取式没落点（坑 646）"
[ "$FCW" -ge "$FHW" ] || die "工作区登记 $FCW 张 < 上次快照 $FHW 张 ⇒ 快照里丢了面件登记（坑 581 的反方向）"
[ $((FCW - FHW)) -le 1 ] || die "面数一次跳了 $((FCW - FHW)) 张 >1 ⇒ 本批只新增 200A 一张，差值须 ≤1（尺=两次 facecheck 同口径现取）"
say "  facecheck rev=$SNREV 对照：登记 $FHW 张 ⇒ 棘轮差 $((FCW - FHW))（0＝快照已含本轮同步的重跑；1＝新增 200A，本批首跑形）"

say "== 3) 同步完整性三面对账（D4：cp 计数不等于内容一致）=="
SNFACE=$(ls "$S"/verify/src/*.cj 2>/dev/null | grep -c .); chknum SNFACE "$SNFACE"
SRC_CJ=$(cd "$VF/src" && ls *.cj | LC_ALL=C sort)
SNAP_CJ=$(cd "$S/verify/src" && ls *.cj | LC_ALL=C sort)
[ -n "$SRC_CJ" ] && [ -n "$SNAP_CJ" ] || die "对账输入为空（源 $(printf '%s\n' "$SRC_CJ" | grep -c .) 件／快照 $(printf '%s\n' "$SNAP_CJ" | grep -c .) 件）⇒ 抽取式没落点（坑 660）"
SRONLY=$(LC_ALL=C comm -23 <(printf '%s\n' "$SRC_CJ") <(printf '%s\n' "$SNAP_CJ") | grep -c .); rc1=$?
SNONLY=$(LC_ALL=C comm -13 <(printf '%s\n' "$SRC_CJ") <(printf '%s\n' "$SNAP_CJ") | grep -c .); rc2=$?
[ "$rc1" = 0 ] && [ "$rc2" = 0 ] || die "comm 退出码（源独有 $rc1／快照独有 $rc2）⇒ 名单没排序或只生效一个 here-string（坑 660/691）"
SNDIFF=0; DIFFLIST=""
while IFS= read -r nm; do
  [ -n "$nm" ] || continue
  cmp -s "$VF/src/$nm" "$S/verify/src/$nm" || { SNDIFF=$((SNDIFF + 1)); DIFFLIST="$DIFFLIST $nm"; }
done < <(LC_ALL=C comm -12 <(printf '%s\n' "$SRC_CJ") <(printf '%s\n' "$SNAP_CJ"))
[ "$SRONLY" = 0 ] || die "源树有 $SRONLY 件 .cj 不在快照（尺=comm -23 名单列）⇒ 面件漏同步，复原即少一张面（坑 581，名单 $(printf '%s\n' "$SRC_CJ" | LC_ALL=C comm -23 - <(printf '%s\n' "$SNAP_CJ") | tr '\n' ' ')）"
[ "$SNONLY" = 0 ] || die "快照有 $SNONLY 件 .cj 不在源树（尺=comm -13）⇒ 快照里躺着已删面件，facecheck 方向②迟早红（名单 $(printf '%s\n' "$SNAP_CJ" | LC_ALL=C comm -13 - <(printf '%s\n' "$SRC_CJ") | tr '\n' ' ')）"
[ "$SNDIFF" = 0 ] || die "同路径不同串 $SNDIFF 件：$DIFFLIST（尺=逐件 cmp -s）⇒ cp 没落上（属主／中断，坑 484/541）"
[ "$SNFACE" = "$NFACE" ] || die "快照 .cj $SNFACE 件 ≠ 面树实况 $NFACE 件（尺=两侧 ls *.cj 计数）⇒ 三面尺有一侧坏了（坑 648①）"
SNOW=$(git -C "$S" status --porcelain | grep -c .); chknum SNOW "$SNOW"
[ "$SNOW" -gt 0 ] || die "快照仓待提交项实测 $SNOW ⇒ 本轮同步没改动任何文件，沿用批也不该如此（先查是否重跑，坑 649）"
say "  对账 ok：快照 .cj $SNFACE 件＝源树 $NFACE 件；源独有 $SRONLY／快照独有 $SNONLY／不同串 $SNDIFF 皆 0；待提交 $SNOW 项（尺名随文）"

say "== 判定行冻结与打印（坑 662：现值表由 apj 逐槽推入，打印前反抽再撞一次）=="
JA=()
apj(){ JA+=("$1"); }
# 顺序必须与 SPECS 逐槽对齐（坑 692），每行注释标出对应段。
# 段 2 前置腿（2）
apj "$NPLEG"; apj "$NPMISS"
# 段 3 起点盘／基线（3）
apj "$MANN"; apj "$MANSHA"; apj "$BSHA"
# 段 4 push 账（3）
apj "$NUNP"; apj "$HEADC"; apj "$NOGATE"
# 段 5 工件（4）
apj "$OKC"; apj "$BADC"; apj "$CORE12"; apj "$CLI12"
# 段 6 同步计数（9）
apj "$c1"; apj "$c2"; apj "$c3"; apj "$c4"; apj "$c5"; apj "$c6"; apj "$c8"; apj "$C8W"; apj "$NFACE"
# 段 7 facecheck（3）
apj "$FCW"; apj "$FCM"; apj "$FHW"
# 段 8 对账（5）
apj "$SNFACE"; apj "$SRONLY"; apj "$SNONLY"; apj "$SNDIFF"; apj "$SNOW"
[ "${#JA[@]}" = "$NSPC" ] || die "现值表实测 ${#JA[@]} ≠ 槽位表 $NSPC（尺=数组长度）⇒ 加槽只加了一侧（坑 692/648①）"
for _a in "${JA[@]}"; do
  case "$_a" in *'%'*) die "现值表词元含百分号（[$_a]）⇒ 污染 printf 格式串（坑 669）";; esac
  [ -n "$_a" ] || die "现值表有空词元（位 ${#JA[@]} 附近）⇒ 上游某格没赋上值，判定行整体左移（坑 711/536）"
done
tcheck JA "判定行现值表" || die "槽位表在现值上不成立 ⇒ 判定行不配打印（坑 646/692）"
NSEGN=$(awk -F'｜' '{print NF}' <<<"$(jbuild "${JA[@]}")")
[ "$NSEGN" = "$NSEGD" ] || die "判定行段数 $NSEGN ≠ 样板 $NSEGD（尺=awk -F'｜' NF）⇒ 有段没填（坑 648②）"
JLINE=$(jbuild "${JA[@]}")
case "$JLINE" in *$'\n'*) die "判定行含换行 ⇒ 会被 grep -cE 行首锚读成两条（坑 648②）";; esac
read -r -a JT <<<"$(jextract "$JLINE")"
[ "${#JT[@]}" = "$NSPC" ] || die "判定行反抽 ${#JT[@]} 词元 ≠ 槽位表 $NSPC（尺=同一模板的抽取尺）⇒ 尺与文案脱钩（坑 711）"
tcheck JT "判定行反抽" || die "反抽词元不合槽形 ⇒ 抽取错位（坑 692）"
declare -A JV
for i in $(seq 0 $((NSPC - 1))); do
  [ "${JT[$i]}" = "${JA[$i]}" ] || die "反抽第 $((i + 1)) 槽（${VNAMES[$i]}）抽到 [${JT[$i]}] ≠ 现值 [${JA[$i]}] ⇒ 印的与量的不是一份（坑 662/711）"
  JV[${VNAMES[$i]}]=${JT[$i]}
done
# 恒等式在**反抽串**上算（不是在被打印的变量上）：槽位错位、写死数字、整体左移都能当场抓住。
{ [ "$((JV[NPMISS]))" = 0 ] && [ "${JV[NPLEG]}" = "${#LEGS[@]}" ] \
  && [ "$((JV[NUNP]))" = 0 ] && [ "$((JV[BADC]))" = 0 ] && [ "$((JV[OKC]))" -gt 0 ] \
  && [ "${JV[CORE12]}" = "$ANCH_CORE" ] && [ "${JV[CLI12]}" = "$ANCH_CLI" ] \
  && [ "${JV[NOGATE]}" = "${JV[C8W]}" ] && [ "${JV[C8]}" = "${JV[C8W]}" ] \
  && [ "${JV[SNFACE]}" = "${JV[NFACE]}" ] && [ "$((JV[SRONLY]))" = 0 ] \
  && [ "$((JV[SNONLY]))" = 0 ] && [ "$((JV[SNDIFF]))" = 0 ] && [ "$((JV[SNOW]))" -gt 0 ] \
  && [ "${JV[FCW]}" -ge "${JV[FHW]}" ] && [ "$((JV[FCW] - JV[FHW]))" -le 1 ] \
  && [ "${JV[FCW]}" -le "${JV[NFACE]}" ]; } \
  || die "判定行恒等式在反抽侧不成立：缺痕 ${JV[NPMISS]}、腿数 ${JV[NPLEG]}≟清单 ${#LEGS[@]}、未推 ${JV[NUNP]}、FAILED ${JV[BADC]}、锚 ${JV[CORE12]}/${JV[CLI12]}≟$ANCH_CORE/$ANCH_CLI、origin ${JV[NOGATE]}≟清单 ${JV[C8W]}≟拷 ${JV[C8]}、快照 ${JV[SNFACE]}≟实况 ${JV[NFACE]}、三独有尺 ${JV[SRONLY]}/${JV[SNONLY]}/${JV[SNDIFF]}、待提交 ${JV[SNOW]}、面数 ${JV[FCW]}≤${JV[NFACE]} 且 ${JV[FCW]}−${JV[FHW]}≤1（坑 662/648①）"
# 反抽↔现盘再取一次（破"印什么抽什么"的同源自证，坑 668）：下面几把都是重新落盘取值。
[ "${JV[MANN]}" = "$(grep -c . "$MAN")" ] || die "判定行起点盘条数 [${JV[MANN]}] ≠ 现盘重取（尺=grep -c . 两次）⇒ §0 之后盘被动过（坑 662/528）"
[ "${JV[MANSHA]}" = "$(sha12 "$MAN")" ] || die "判定行起点盘 sha12 [${JV[MANSHA]}] ≠ 现盘重取（尺=sha12 两次）（坑 662）"
[ "${JV[BSHA]}" = "$(sha12 "$K/tools/refactor-gate/records/baseline.json")" ] \
  || die "判定行基线 sha12 [${JV[BSHA]}] ≠ 现盘重取 ⇒ 本批主张未重定而基线在动（坑 636/662）"
[ "${JV[CORE12]}" = "$(sha12 "$ART/beta1/harbor-core-linux-x86_64")" ] || die "判定行 core 锚 ≠ 现盘重取（尺=sha12 两次）⇒ 同步期间出货件被换（红线①/②，坑 662）"
[ "${JV[HEADC]}" = "$(git -C "$K" rev-parse --short HEAD)" ] || die "判定行 HEAD [${JV[HEADC]}] ≠ 打印前 git 重取（尺=同一提交两次短写）⇒ 内核仓在腿期间被提交（坑 662）"
[ "${JV[SNOW]}" = "$(git -C "$S" status --porcelain | grep -c .)" ] \
  || die "判定行待提交项 [${JV[SNOW]}] ≠ 现盘重取 ⇒ §3 之后快照又被动过（尺=git status --porcelain 两次）（坑 662）"
RSN=0; RSD=0
while IFS= read -r nm; do
  [ -n "$nm" ] || continue
  RSN=$((RSN + 1)); cmp -s "$VF/src/$nm" "$S/verify/src/$nm" || RSD=$((RSD + 1))
done < <(printf '%s\n' "$SRC_CJ")
[ "${JV[SNDIFF]}" = "$RSD" ] || die "判定行不同串 ${JV[SNDIFF]} 件 ≠ 打印前重跑实测 $RSD 件（尺=逐件 cmp -s 两轮，源侧 $RSN 件）⇒ 快照在腿期间被改（坑 662/668）"
[ "${JV[SNFACE]}" = "$(ls "$S"/verify/src/*.cj 2>/dev/null | grep -c .)" ] || die "判定行快照 .cj 数 [${JV[SNFACE]}] ≠ 现盘重取（尺=ls 计数两次）（坑 662）"
say "  前置点名通过（四侧同数 $NPCT/$NSPC/$NDJ/$PSUM、$NSEGD 段 $PRULN 把尺｜腿 $NPLEG 条缺痕 $NPMISS｜origin 链件 $NOGATE／$C8W｜同步 tools $c1 verify $c2 tracking $c3 beta1 $c4 pre200 $c5 证据 $c6 尺件 $c8｜facecheck $FCW/$FCM 与 rev $FHW｜对账 $SRONLY/$SNONLY/$SNDIFF）"
say "$JLINE"
grep -q '^SNAP200: OK ' "$LOG" || { echo "FATAL 判定行没落盘（坑 179③）LOG=$LOG"; exit 1; }
NFJ=$(grep -cE '^SNAP200: OK ' "$LOG")
[ "$NFJ" = 1 ] || die "落盘后判定行实测 $NFJ 条 ≠ 1（尺=grep -cE 行首锚）⇒ 同一日志写了两轮（坑 648②）"
NFB9=$(grep -cE '^SNAP200: NEEDS-LOOK|^SNAP200: FAIL' "$LOG")
[ "$NFB9" = 0 ] || die "本腿日志同时含兜底痕 $NFB9 行 ⇒ 与判定行并存即作废（坑 561）"
say "  （收尾动作：本腿只同步不提交 ⇒ 请由 zen 身份在 $S 跑 git add -A && git commit，提交号回填 HANDOVER；root 属主件先 chown zen:zen，坑 484/541）"
chown -R zen:zen "$S/miaomeng/tools" "$S/verify" "$S/tracking" "$S/artifacts" "$S/cjtmp" 2>/dev/null
say "  属主归口：快照侧同步子树 chown zen:zen（实测 $(stat -c '%U:%G' "$S/cjtmp/gate/out" 2>&1)）"
DONE=1
echo done
