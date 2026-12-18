#!/bin/bash
# Step 1 交付物：构建/打包链路的防静默失败哨兵（计划 §防静默失败的哨兵 S2–S5）。
#
# 这四条的共同形态是「出错时不报错、只是悄悄用旧东西」，重构期最容易踩：
#   s2  快照拷贝（cjtmp/snap154*.sh:19 的 "$T"/mihomo/*.a）：glob 空匹配 ⇒ HAP 里静默装旧 .so。
#       要求逐模式非空 + 逐个比 sha256 + 可选「不比构建戳旧」。
#   s3  混血二进制：改名分两半提交时，符号表里同时出现 mihomo 与 mutsumi ⇒ 链出了新旧混合体。
#   s4  坑 261 放大：workspace 化后 11 个模块各有 target/，src 比 target 新 ⇒ target 是上一轮遗留。
#   s5  build-core-cj.sh:36 的裸 cp：target 里躺着的旧 main 也会被拷成"构建成功"。
#
# 全部是 gate 侧只读校验（s2 只往调用方给的 dst 拷），绝不写在线 build-linux/harbor-core。
#
# 用法：
#   sentinels.sh s2 <src_dir> <dst_dir> [--stamp <文件>] <glob>...
#   sentinels.sh s3 <binary> [--old mihomo] [--new mutsumi]
#   sentinels.sh s4 <repo_root>
#   sentinels.sh s5 <仓内产物> <安装位产物> <构建戳文件>
#   sentinels.sh nc          反向对照：每条注入违规都必须红，且干净态必须绿（判据不许空洞）
# 约定：红 ⇒ 退出码 1 并打印 "[Sx] RED ..."；绿 ⇒ 退出码 0 并打印 "[Sx] OK ..."。
set -u

red(){ echo "[${1}] RED ${2}"; BAD="${BAD}
${1}: ${2}"; return 1; }
ok(){ echo "[${1}] OK ${2}"; }
BAD=""

# 「不比 X 旧」= 更新或同龄。find -newer 是严格大于，同一纳秒落盘的新鲜产物会被误判红；
# 本机时间戳分辨率就是这么粗，所以新鲜度一律用 bash 的 -ot 取反。
not_older(){ [ ! "$1" -ot "$2" ]; }

count_sym(){ # bin word —— 只数「定义了」的符号，别把外部引用算进来
    local bin=$1 word=$2 n
    if command -v nm >/dev/null 2>&1; then
        n=$(nm -C --defined-only "$bin" 2>/dev/null | grep -c -- "$word")
    else
        n=$(readelf -sW "$bin" 2>/dev/null | grep -c -- "$word")
    fi
    echo "${n:-0}"
}

s2(){ # src dst [--stamp f] glob...
    local src=$1 dst=$2; shift 2
    [ -d "$src" ] || { red S2 "源目录不存在 $src"; return 1; }
    local stamp=""
    while [ "${1:-}" = "--stamp" ]; do stamp=${2:-}; shift 2; done
    [ $# -ge 1 ] || { red S2 "没给 glob（宁红不静默全拷）"; return 1; }
    [ -z "$stamp" ] || [ -e "$stamp" ] || { red S2 "构建戳不存在 $stamp"; return 1; }
    mkdir -p "$dst" || { red S2 "建不出 $dst"; return 1; }
    local -a files=()
    local g f n=0 miss="" stale=""
    shopt -s nullglob
    for g in "$@"; do
        files=( "$src"/$g )          # $g 必须裸着写：加了引号就不做 pathname 展开，哨兵自己变成恒空
        [ ${#files[@]} -gt 0 ] || { miss="$miss $g"; continue; }
        for f in "${files[@]}"; do
            [ -f "$f" ] || { stale="$stale $(basename "$f")"; continue; }
            if [ -n "$stamp" ] && ! not_older "$f" "$stamp"; then
                stale="$stale $(basename "$f")"; continue
            fi
            cp "$f" "$dst/$(basename "$f")" || { red S2 "拷贝失败 $f"; return 1; }
            local a b
            a=$(sha256sum "$f" | cut -d' ' -f1)
            b=$(sha256sum "$dst/$(basename "$f")" | cut -d' ' -f1)
            [ "$a" = "$b" ] || { red S2 "$(basename "$f") 校验和不一致（拷到一半被改？）"; return 1; }
            n=$((n + 1))
        done
    done
    shopt -u nullglob
    [ -z "$miss" ] || { red S2 "glob 空匹配：${miss} ⇒ 静默少拷，下游会装旧产物"; return 1; }
    [ -z "$stale" ] || { red S2 "命中却不可用（非普通文件或比构建戳旧）：${stale}"; return 1; }
    [ "$n" -gt 0 ] || { red S2 "一个文件都没拷到"; return 1; }
    ok S2 "拷 $n 个文件：逐模式数过、逐个比过 sha256$( [ -n "$stamp" ] && echo '、比过构建戳' )"
}

s3(){ # bin [--old X] [--new Y]
    local bin=$1; shift
    local old=mihomo new=mutsumi
    [ -f "$bin" ] || { red S3 "找不到产物 $bin"; return 1; }
    while [ $# -gt 0 ]; do case $1 in
        --old) old=${2:-};; --new) new=${2:-};; esac; shift; done
    local co cn
    co=$(count_sym "$bin" "$old"); cn=$(count_sym "$bin" "$new")
    if [ "$co" -gt 0 ] && [ "$cn" -gt 0 ]; then
        red S3 "符号表同时有 $old($co) 与 $new($cn) ⇒ 混血二进制"; return 1
    fi
    if [ "$co" -eq 0 ] && [ "$cn" -eq 0 ]; then
        red S3 "符号表里 $old/$new 一个都没有 ⇒ 计数口径失效（别拿空判据当绿）"; return 1
    fi
    ok S3 "$old=$co $new=$cn（单一命名，判据非空洞）"
}

s4(){ # repo_root
    local root=$1 stale="" d nchk=0
    [ -d "$root" ] || { red S4 "仓库根不存在 $root"; return 1; }
    for d in "$root"/*/; do
        [ -d "${d}target" ] || continue
        nchk=$((nchk + 1))
        local newest src_ts tgt_ts
        newest=$(find "${d}src" -name '*.cj' -printf '%T@ %p\n' 2>/dev/null | sort -rn | head -1 | cut -d' ' -f2-)
        [ -n "$newest" ] || continue          # 该模块没有 .cj，无从判定，不算证据
        src_ts=$(stat -c %Y "$newest"); tgt_ts=$(stat -c %Y "${d}target")
        [ "$src_ts" -lt "$tgt_ts" ] || stale="$stale $(basename "$d")"   # src >= target ⇒ target 没跟着重编
    done
    if [ "$nchk" -eq 0 ]; then
        # Step 4 切 workspace 之前根本不存在 */target；此时报绿是假绿，必须显式 N/A
        echo "[S4] N/A 没有模块带 target/（单模块布局下 s4 无从判定，别记成绿）"
        return 0
    fi
    if [ -n "$stale" ]; then
        # 改名/挪包后 cjpm 可能沿用旧 target（坑 261）；这里只报模块名，删不删由批次决定
        echo "[S4] WARN 这些模块的 src 不比 target 新 ⇒ target 里可能是上一轮遗留产物：$stale"
        echo "[S4] WARN ⇒ 子批收尾跑 rm -rf */target 再重建"
        return 0
    fi
    ok S4 "$nchk 个带 target/ 的模块都在 src 改动之后重编过"
}

s5(){ # repo_bin installed_bin stamp
    local bin=$1 out=$2 stamp=$3
    [ -e "$stamp" ] || { red S5 "没有构建时间戳基线 $stamp"; return 1; }
    local dir name
    dir=$(dirname "$bin"); name=$(basename "$bin")
    [ -d "$dir" ] || { red S5 "产物目录不存在 $dir"; return 1; }
    local -a prods=()
    shopt -s nullglob
    prods=( "$dir"/$name )
    shopt -u nullglob
    [ ${#prods[@]} -eq 1 ] || { red S5 "产物计数 ${#prods[@]} != 1（0=没重建，>1=有歧义）"; return 1; }
    not_older "${prods[0]}" "$stamp" || { red S5 "仓内产物不比构建戳新 ⇒ 用的是遗留 main"; return 1; }
    [ -f "$out" ] || { red S5 "安装位没有产物 $out"; return 1; }
    not_older "$out" "$stamp" || { red S5 "安装位产物不比构建戳新 ⇒ cp 的是陈旧 main"; return 1; }
    local a b
    a=$(sha256sum "$bin" | cut -d' ' -f1); b=$(sha256sum "$out" | cut -d' ' -f1)
    [ "$a" = "$b" ] || { red S5 "安装位与仓内产物校验和不一致"; return 1; }
    ok S5 "产物唯一、比构建戳新、校验和一致"
}

nc(){ # 反向对照：注入违规必须红，干净态必须绿
    local W; W=$(cd "$(dirname "$0")" && pwd)/out/sentinel/nc
    rm -rf "$W"; mkdir -p "$W/src" "$W/dst"
    echo a > "$W/src/libx.a"; echo o > "$W/src/liby.cjo"
    touch -d '2000-01-01' "$W/stamp_past"        # 构建戳在过去 ⇒ 产物算新鲜（绿）
    touch -d '2099-01-01' "$W/stamp_future"      # 构建戳在未来 ⇒ 产物算陈旧（必须红）

    # ---- s2 ----
    ( s2 "$W/src" "$W/dst" '*.a' '*.cjo' ) || red NC "s2 干净态就红 ⇒ 判据不可用"
    [ -f "$W/dst/libx.a" ] && [ -f "$W/dst/liby.cjo" ] || red NC "s2 自称绿却没落盘"
    ( s2 "$W/src" "$W/dst" '*.a' '*.nope' ) && red NC "s2 glob 空匹配没变红"
    ( s2 "$W/src" "$W/dst" --stamp "$W/stamp_future" '*.a' ) && red NC "s2 产物比构建戳旧没变红"
    ( s2 "$W/src" "$W/dst" --stamp "$W/stamp_past" '*.a' ) || red NC "s2 新鲜态被误判红"
    mkdir -p "$W/ghost/libz.a"                   # glob 命中但不是普通文件 ⇒ 计数 0 才算红
    ( s2 "$W/ghost" "$W/dst" '*.a' ) && red NC "s2 「glob 命中但零实拷」没变红"

    # ---- s3 ----
    if command -v cc >/dev/null 2>&1; then
        printf 'int mihomo_legacy(void){return 1;}\nint mutsumi_new(void){return 2;}\nint main(void){return mihomo_legacy()+mutsumi_new();}\n' \
            | cc -x c - -o "$W/mixed.bin" 2>/dev/null
        printf 'int mutsumi_only(void){return 2;}\nint main(void){return mutsumi_only();}\n' \
            | cc -x c - -o "$W/pure.bin" 2>/dev/null
        printf 'int unrelated_fn(void){return 3;}\nint main(void){return unrelated_fn();}\n' \
            | cc -x c - -o "$W/hollow.bin" 2>/dev/null
        [ -f "$W/mixed.bin" ] && [ -f "$W/pure.bin" ] && [ -f "$W/hollow.bin" ] \
            || red NC "s3 样本没编出来 ⇒ 反证没跑"
        ( s3 "$W/mixed.bin" ) && red NC "s3 混血二进制没变红"
        ( s3 "$W/pure.bin" ) || red NC "s3 单一命名被判红 ⇒ 判据不可用"
        ( s3 "$W/hollow.bin" ) && red NC "s3 两侧都数到 0（空洞判据）没变红"
    else
        red NC "s3 无 cc 可造混血样本 ⇒ 该哨兵本轮未经反证，不许算过"
    fi

    # ---- s4 ----
    mkdir -p "$W/t4a/mod/src" "$W/t4a/mod/target" "$W/t4b/mod/src" "$W/t4b/mod/target"
    echo x > "$W/t4a/mod/src/a.cj"; touch -d '2000-01-01' "$W/t4a/mod/target"   # src 新于 target ⇒ target 是遗留
    echo x > "$W/t4b/mod/src/a.cj"; touch -d '2000-01-01' "$W/t4b/mod/src/a.cj" # src 旧于 target ⇒ 正常重编
    ( s4 "$W/t4a" ) | grep -q 'WARN' || red NC "s4 src 比 target 新（target 遗留）却没报出来"
    ( s4 "$W/t4b" ) | grep -q 'OK'   || red NC "s4 正常态没给绿 ⇒ 判据不可用"

    # ---- s5 ----
    mkdir -p "$W/t5"
    touch -d '2000-01-01' "$W/t5/main"; cp "$W/t5/main" "$W/t5/installed"; touch "$W/t5/stamp"
    ( s5 "$W/t5/main" "$W/t5/installed" "$W/t5/stamp" ) && red NC "s5 陈旧产物没变红"
    mkdir -p "$W/t6"; echo fresh > "$W/t6/main"; cp "$W/t6/main" "$W/t6/installed"
    touch -d '2000-01-01' "$W/t6/stamp"
    ( s5 "$W/t6/main" "$W/t6/installed" "$W/t6/stamp" ) || red NC "s5 新鲜态判据不可用"
    echo mismatch > "$W/t6/installed"
    ( s5 "$W/t6/main" "$W/t6/installed" "$W/t6/stamp" ) && red NC "s5 校验和不一致没变红"
    mkdir -p "$W/t7"; touch -d '2000-01-01' "$W/t7/stamp"
    ( s5 "$W/t7/main" "$W/t7/installed" "$W/t7/stamp" ) && red NC "s5 产物不存在（计数 0）没变红"

    if [ -n "$BAD" ]; then echo "SENTINEL NC: BAD${BAD}"; return 1; fi
    echo "SENTINEL NC: OK —— s2/s3/s4/s5 注入即红、干净即绿、无空洞判据"
}

case "${1:-}" in
    s2) shift; s2 "$@";;
    s3) shift; s3 "$@";;
    s4) shift; s4 "$@";;
    s5) shift; s5 "$@";;
    nc) nc;;
    *) sed -n '2,25p' "$0"; exit 2;;
esac
