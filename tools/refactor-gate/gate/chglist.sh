#!/bin/bash
# 批 197 新立（坑 649 的根治件）：改动集**落盘**，供 close 腿做集合差。
#
# 为什么单立一件而不塞进 step：
#   step19x 的判定行只印"改动集现取 N 件"这一句，$CHGLIST 活在内存里、随进程退出蒸发。
#   于是 close19x 只能**自己再取一次**——两腿之间若有人补文档、补记录件、补面件，
#   step 印的是 A 集、close 审的是 B 集，两边都绿而差异无处显形（坑 649 的顺序耦合
#   在批 196 又现形一次：art199 换工件后，close199 的"工件起点未漂"当批永红）。
#   根治只有一条：**改动集有单一出处且落盘**，close 拿文件做差而不是重算。
#
# 用法：chglist.sh <仓根> <提交界> <输出文件> [附加现取根 ...]
#   附加现取根用于**仓外面树**（verify/ 不在 git 里）：按"晚于提交界 commit 时刻"现取。
#   例：chglist.sh /home/zen/MiaoMeng/miaomeng <base> $O/chglist.step200.txt /home/zen/MiaoMeng/verify
#   同行前缀赋值 PRE=<上一批起点盘>（形如 `sha12  绝对路径`、路径升序）⇒ 追加**盘差尺**：
#     现盘有而起点盘没有的新增件、同路径而 sha12 不同的改面件，一并并入改动集（坑 736）。
#     不给 PRE 时只走 mtime 尺 ⇒ `cp -p` 落盘的交付件会静默缺席改动集，这是本件已知失效形。
#
# 输出：每行一个路径，仓内件为**相对仓根**路径、仓外件为**绝对路径**（两者不会撞车）；
#   末行是 `# CHGLIST n=<件数> repo=<7 位短 sha> base=<7 位短 sha> pre=<起点盘名|-> padd=<新增> pchg=<漂离>`，
#   供 close 腿整行锚定抽数（坑 648②）；不给 PRE 时 pre=- 且 padd/pchg 恒 0，**这不代表面树零改动**（坑 736）。
#
# 三条自证（缺一条就是给自己造白名单）：
#   ① 输入非空断言：git 侧现取为空 ⇒ FATAL（除非法批，须显式 ALLOW_EMPTY=1 才放行）；
#   ② 原子写：先写 .tmp 再 mv，消费端永远读不到半截（坑 660/662 的 exec> >(tee) 同族）；
#   ③ 落点自证：输出文件必须落在调用方指定的目录内（坑 656），否则 FATAL。
set -u
export LC_ALL=C

[ $# -ge 3 ] || { echo "FATAL 用法：chglist.sh <仓根> <提交界> <输出文件> [附加现取根 ...]"; exit 2; }
REPO=$1; BASE=$2; OUT=$3
shift 3
EXTRAS=("$@")

[ -d "$REPO/.git" ] || { echo "FATAL 不是 git 仓：$REPO"; exit 2; }
case "$OUT" in
  /*) : ;;
  *) echo "FATAL 输出文件必须给绝对路径（坑 656 落点自证）：$OUT"; exit 2 ;;
esac
OUTDIR=$(dirname "$OUT")
[ -d "$OUTDIR" ] || { echo "FATAL 输出目录不存在：$OUTDIR"; exit 2; }
git -C "$REPO" rev-parse --verify "${BASE}^{commit}" >/dev/null 2>&1 \
  || { echo "FATAL 提交界解析失败：$BASE"; exit 2; }

BSHA=$(git -C "$REPO" rev-parse --short=7 "$BASE")
HEADSHA=$(git -C "$REPO" rev-parse --short=7 HEAD)
BTIME=$(git -C "$REPO" log -1 --format=%ct "$BASE")
[ -n "$BTIME" ] || { echo "FATAL 取不到 $BASE 的 commit 时刻"; exit 2; }

TMP="$OUT.tmp.$$"
trap 'rm -f "$TMP"' EXIT

# 仓内侧：提交界到 HEAD 的改名件 ∪ 工作区未提交（含未跟踪），去重排序
{
  git -C "$REPO" diff --name-only "$BASE"..HEAD
  git -C "$REPO" status --porcelain | sed -E 's/^.{1,3}//; s/^.* -> //'
} 2>/dev/null | grep -v '^$' | sed "s#^#$REPO/#" | sort -u > "$TMP.git" || {
  echo "FATAL git 侧现取失败"; exit 2; }

# 仓外侧：两把尺取并集
#   ① mtime 尺：按 commit 时刻现取（尺是**起点提交的时刻**，不是工作区 mtime，批 190 口径）；
#   ② 指纹盘差尺（本批新立，坑 736）：给环境变量 PRE=<上一批起点盘> 时，把"现盘有、起点盘没有"的
#      新增件与"同路径而 sha12 不同"的改面件并入。存在的理由是本批实测：200A 面件是 `cp -p` 落盘的，
#      mtime 22:33:55 比起点提交 afc4574 的 22:37:23 还早 4 分钟 ⇒ **mtime 尺对本批唯一的新交付件失明**，
#      只靠①的改动集会写成"本批只动了 main.cj"这种假话（坑 638 的假白名单形）。
: > "$TMP.ext"
PRE=${PRE:-}
NPREADD=0
NPRECHG=0
for root in ${EXTRAS[@]+"${EXTRAS[@]}"}; do
  [ -d "$root" ] || { echo "FATAL 附加现取根不存在：$root"; exit 2; }
  find "$root" -type f \( -name '*.cj' -o -name '*.py' -o -name '*.sh' -o -name '*.md' -o -name '*.json' \) \
       -newermt "@$BTIME" -not -path '*/target/*' -not -path '*/.git/*' 2>/dev/null \
    | grep -vE '\.log(\.[a-z0-9]+)?$' >> "$TMP.ext"
  [ -n "$PRE" ] || continue
  [ -s "$PRE" ] || { echo "FATAL 起点盘 PRE=$PRE 缺失/零字节（坑 536）⇒ 盘差尺没有对照侧"; exit 2; }
  # 起点盘对本根必须**有覆盖**，否则盘差尺在这条根上恒真（对照侧空 ⇒ 一切新增/漂离都看不见，坑 646）
  COVER=$(awk '{print $2}' "$PRE" | grep -c "^$root/")
  [ "$COVER" -gt 0 ] || { echo "FATAL 起点盘对根 $root 零覆盖（尺=grep -c 前缀于 \$2 列）⇒ 盘差尺是假白名单，宁可不并入也不许记绿"; exit 2; }
  : > "$TMP.curp"; : > "$TMP.man"; : > "$TMP.cursc"
  find "$root" -type f \( -name '*.cj' -o -name '*.py' -o -name '*.sh' -o -name '*.md' -o -name '*.json' \) \
       -not -path '*/target/*' -not -path '*/.git/*' 2>/dev/null | LC_ALL=C sort > "$TMP.curp"
  # **限定起点盘覆盖过的目录**再做盘差：faces.pre199 只登记 verify/src 一层，不限定的话
  #   根目录下的历史件（本批现取 6 个 run_*.sh，批 151–154 旧物）会被当成"本批新增"灌进改动集
  #   ——漏报是假白名单（坑 736 本体），误报是假归因（坑 668 同族），两头都得堵。
  PRESCOPE=$(awk '{print $2}' "$PRE" | xargs -r -n1 dirname | LC_ALL=C sort -u)
  [ -n "$PRESCOPE" ] || { echo "FATAL 起点盘 $PRE 抽不出目录（\$2 列形变了，坑 646）⇒ 盘差尺没有作用域"; exit 2; }
  while read -r f; do
    for d in $PRESCOPE; do case "$f" in "$d"/*) printf '%s\n' "$f" >> "$TMP.cursc"; break;; esac; done
  done < "$TMP.curp"
  while read -r f; do printf '%s  %s\n' "$(sha256sum < "$f" | cut -c1-12)" "$f" >> "$TMP.man"; done < "$TMP.cursc"
  comm -13 <(awk '{print $2}' "$PRE" | LC_ALL=C sort) <(LC_ALL=C sort "$TMP.cursc") > "$TMP.add"
  join -1 2 -2 2 <(LC_ALL=C sort -k2 "$PRE") <(LC_ALL=C sort -k2 "$TMP.man") \
    | awk '$2!=$3{print $1}' | LC_ALL=C sort > "$TMP.chg"
  na=$(grep -c . "$TMP.add" || true); ncd=$(grep -c . "$TMP.chg" || true)
  NPREADD=$((NPREADD + na)); NPRECHG=$((NPRECHG + ncd))
  cat "$TMP.add" "$TMP.chg" >> "$TMP.ext"
  rm -f "$TMP.add" "$TMP.chg" "$TMP.curp" "$TMP.cursc" "$TMP.man"
done

cat "$TMP.git" "$TMP.ext" | sort -u > "$TMP"
N=$(grep -c . "$TMP" || true)
NG=$(grep -c . "$TMP.git" || true)
NXRAW=$(grep -c . "$TMP.ext" || true)
NX=$(sort -u "$TMP.ext" | grep -c . || true)
if [ "$N" = 0 ] && [ "${ALLOW_EMPTY:-0}" != 1 ]; then
  echo "FATAL 改动集现取为空（仓内 $NG / 仓外 $NX）⇒ 要么提交界给错，要么本批真的零改动却不许静默出盘"
  exit 2
fi
mv "$TMP" "$OUT" || { echo "FATAL 原子改名失败：$OUT"; exit 2; }
trap - EXIT
rm -f "$TMP.git" "$TMP.ext"

PRETAG=none; [ -n "$PRE" ] && PRETAG=$(basename "$PRE")
{ printf '# CHGLIST n=%s repo=%s base=%s pre=%s padd=%s pchg=%s\n' "$N" "$HEADSHA" "$BSHA" "$PRETAG" "$NPREADD" "$NPRECHG"; } >> "$OUT"
grep -q "^# CHGLIST n=$N repo=$HEADSHA base=$BSHA pre=$PRETAG padd=$NPREADD pchg=$NPRECHG$" "$OUT" \
  || { echo "FATAL 末行自证未落盘（坑 648②）"; exit 2; }
echo "CHGLIST: OK n=$N 件（仓内 $NG／仓外 $NX，其中仓外两把尺同件去重 $((NXRAW - NX)) 行、起点盘差供 新增 $NPREADD／漂离 $NPRECHG，尺名=git 并集 ∪ find -newermt ∪ 盘差去重计数）out=$OUT base=$BSHA head=$HEADSHA pre=$PRETAG"
