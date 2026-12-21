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
#
# 输出：每行一个路径，仓内件为**相对仓根**路径、仓外件为**绝对路径**（两者不会撞车）；
#   末行是 `# CHGLIST n=<件数> repo=<7 位短 sha> base=<7 位短 sha>`，供 close 腿整行锚定抽数（坑 648②）。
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

# 仓外侧：按 commit 时刻现取（尺是**起点提交的时刻**，不是工作区 mtime，批 190 口径）
: > "$TMP.ext"
for root in ${EXTRAS[@]+"${EXTRAS[@]}"}; do
  [ -d "$root" ] || { echo "FATAL 附加现取根不存在：$root"; exit 2; }
  find "$root" -type f \( -name '*.cj' -o -name '*.py' -o -name '*.sh' -o -name '*.md' -o -name '*.json' \) \
       -newermt "@$BTIME" -not -path '*/target/*' -not -path '*/.git/*' 2>/dev/null \
    | grep -vE '\.log(\.[a-z0-9]+)?$' >> "$TMP.ext"
done

cat "$TMP.git" "$TMP.ext" | sort -u > "$TMP"
N=$(grep -c . "$TMP" || true)
NG=$(grep -c . "$TMP.git" || true)
NX=$(grep -c . "$TMP.ext" || true)
if [ "$N" = 0 ] && [ "${ALLOW_EMPTY:-0}" != 1 ]; then
  echo "FATAL 改动集现取为空（仓内 $NG / 仓外 $NX）⇒ 要么提交界给错，要么本批真的零改动却不许静默出盘"
  exit 2
fi
mv "$TMP" "$OUT" || { echo "FATAL 原子改名失败：$OUT"; exit 2; }
trap - EXIT
rm -f "$TMP.git" "$TMP.ext"

{ printf '# CHGLIST n=%s repo=%s base=%s\n' "$N" "$HEADSHA" "$BSHA"; } >> "$OUT"
grep -q "^# CHGLIST n=$N repo=$HEADSHA base=$BSHA$" "$OUT" \
  || { echo "FATAL 末行自证未落盘（坑 648②）"; exit 2; }
echo "CHGLIST: OK n=$N 件（仓内 $NG / 仓外 $NX，尺名=git 并集与 find -newermt 实测行数）out=$OUT base=$BSHA head=$HEADSHA"
