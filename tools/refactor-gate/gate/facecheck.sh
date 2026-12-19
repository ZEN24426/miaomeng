#!/bin/bash
# 快照自洽闸（坑 581 的处置件）：验 verify/src 的"登记表 ↔ 面件定义"两侧都对得上。
#
# 为什么单独立一件而不塞进 snapNNN.sh：坑 581 的成因是"snap 腿只拷本批新增的那张面件"，
# 于是 main.cj 带着下一批的登记进了上一批的提交，而面件没进 ⇒ 从那次快照复原的 verify 工程
# 引用了不存在的函数（`ccb56cf` 实测就是这样：main.cj 有 2 处 tFqn182，树里没有 t_fqn182.cj）。
# 这个缺陷跟"拷全了没"无关，只跟**快照自洽**有关 ⇒ 必须是一道能对着任意 revision 复跑的独立闸。
#
# 两个方向都要查，缺一个就是半瞎：
#   ① 登记了却没定义 ⇒ 复原即编译失败（坑 581 的形态）；
#   ② 定义了却没登记 ⇒ 面躺在树里从没跑过（等于台账里那张面是装饰，坑 489 的反面）。
#
# 用法：facecheck.sh [快照仓] [rev（缺省=工作区）]
#   不带 rev：查工作区（快照同步完就该过）。
#   带 rev  ：从 git 取件来查（用来复现/否认历史快照的自洽性）。
set -u
S=${1:-/home/zen/mm-workspace}
REV=${2:-}
cd "$S" || { echo "FATAL 快照仓不存在：$S"; exit 2; }

read_set(){   # 从 main.cj 抽"被调用过"的面函数名
    local src=$1
    # 缩进不写死：全量面表是 8 空格、VERIFY_ONLY 分支是 4 空格（`tFqn182` 在两处各一次）。
    # 首版按 4 空格抽 ⇒ 只抽到 125/135 张，剩下的假警一片；判据要的是"复原后有没有悬空引用"，
    # 而任一处调用都会在复原那天编译失败 ⇒ 两处都算登记，少算才会漏、多算只会更严。
    if [ -n "$REV" ]; then git show "$REV:$src"; else cat "$src"; fi \
      | grep -oE '^[[:space:]]+t[A-Za-z0-9_]+\(\)[[:space:]]*$' | tr -d ' \t' | sed 's/()$//' | sort -u
}

face_files(){   # 快照里可见的面件（verify/src/*.cj，main.cj 除外）
    if [ -n "$REV" ]; then git ls-tree -r --name-only "$REV" -- verify/src \
                          | grep -E '^verify/src/.*\.cj$' | grep -v '/main\.cj$'
    else find verify/src -maxdepth 1 -name '*.cj' ! -name 'main.cj'; fi
}

defined_set(){   # 这些面件里 `func tXxx(` 的定义集合（用于方向①：登记了却没定义）
    local f hit=""
    while IFS= read -r f; do
        [ -n "$f" ] || continue
        if [ -n "$REV" ]; then h=$(git show "$REV:$f" 2>/dev/null | grep -oE 'func (t[A-Za-z0-9_]+)\(' | sed 's/func //;s/($//;s/(//')
        else h=$(grep -oE 'func (t[A-Za-z0-9_]+)\(' "$f" | sed 's/func //;s/(//'); fi
        hit="$hit${hit:+$'\n'}$h"
    done < <(face_files)
    printf '%s\n' "$hit" | grep -E '^t[A-Za-z0-9_]+$' | sort -u
}

# 方向② 的粒度是**件**不是**函数**：一件面里多数 `func tXxx` 是辅助函数（tlsHex/toString/tryLock/tick182FromText…），
# 拿"每个定义都要被登记"去比 ⇒ 一片假警，反把真要抓的"整件面没挂上"淹掉。
# ⇒ 只问一句：这件面有没有**至少一个**函数出现在登记表里；一个都没有才是"躺树里从没跑过"。
unhung(){
    local f names hit
    while IFS= read -r f; do
        [ -n "$f" ] || continue
        if [ -n "$REV" ]; then names=$(git show "$REV:$f" 2>/dev/null | grep -oE 'func (t[A-Za-z0-9_]+)\(' | sed 's/func //;s/(//')
        else names=$(grep -oE 'func (t[A-Za-z0-9_]+)\(' "$f" | sed 's/func //;s/(//'); fi
        # 0 个 tXxx 定义的件不是面（是数据/辅助件：t_ss_vec.cj 的向量表、t_proxies166_fx.cj 的 fixture）
        # ⇒ 不进②的论域，否则一片假警把"整件面没挂上"这个唯一有意义的信号淹掉。
        [ -z "$names" ] && continue
        hit=0
        while IFS= read -r n; do
            [ -n "$n" ] || continue
            printf '%s\n' "$reg" | grep -qxF "$n" && { hit=1; break; }
        done <<< "$names"
        [ "$hit" = 1 ] || echo "${f} ($(printf '%s' "$names" | grep -c .) 个 tXxx 定义，无一登记)"
    done < <(face_files)
}

# 指定了 rev 却取不到件 ⇒ 必须响亮失败。原先写成 `... || [ -f 工作区件 ]`，于是
# "rev 根本不存在/不在 git 仓里"会退化成拿工作区来判，读数照样打 OK —— 一条会自我抹除的闸（坑 536 同族）。
if [ -n "$REV" ]; then
  git cat-file -e "$REV:verify/src/main.cj" 2>/dev/null \
    || { echo "FACECHECK: FAIL 取不到 $REV:verify/src/main.cj（$S 不是快照仓或 rev 不对）⇒ 无从判定"; exit 2; }
else
  [ -f verify/src/main.cj ] || { echo "FACECHECK: FAIL 工作区里没有 verify/src/main.cj（$S）⇒ 无从判定"; exit 2; }
fi

reg=$(read_set verify/src/main.cj)
def=$(defined_set)
nreg=$(printf '%s\n' "$reg" | grep -c . || true)
ndef=$(printf '%s\n' "$def" | grep -c . || true)
miss_reg=$(comm -23 <(printf '%s\n' "$reg" | sed '/^$/d') <(printf '%s\n' "$def" | sed '/^$/d'))
orphan=$(unhung)

echo "FACECHECK 源=$S rev=${REV:-工作区}：登记 $nreg 张面，树内定义 $ndef 个 tXxx() 函数"
bad=0
if [ -n "$miss_reg" ]; then
  echo "  FAIL 登记了但快照里没有定义（复原即编译失败，坑 581）："
  echo "$miss_reg" | sed 's/^/    /'
  bad=1
fi
if [ -n "$orphan" ]; then
  echo "  FAIL 整件面一个函数都没进登记表（躺树里从没跑过，台账里是装饰）："
  echo "$orphan" | sed 's/^/    /'
  bad=1
fi
[ "$bad" = 0 ] || { echo "FACECHECK: FAIL"; exit 1; }
echo "FACECHECK: OK 登记表与面件双向对得上（$nreg/$ndef 全中）"
