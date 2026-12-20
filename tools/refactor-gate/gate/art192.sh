#!/bin/bash
# 批 189 工件腿（脚本号 = 批号 + 3 ⇒ 192）：重建三工程 → 落 artifacts/beta1 → 重算 SHA256SUMS →
#   包体账（#25）→ 出可填 BUILDINFO 的两件新 sha。
#
# fork 自 /home/zen/MiaoMeng/miaomeng/tools/refactor-gate/gate/art191.sh（210 行；191 系一字不改）。
# 相对 art191 的变更点（逐条带出处）：
#   G1 前置重锚：STEP192: OK + CLOSE192: OK + tree192.manifest（28 条，批 189 起含本批全部改动件）逐字节吻合。
#   G2 守卫顺序修正（工单 §5c 末条 + 坑 529）：art191.sh:36 把 exec tee 排在 id 检查/flock 之前 ⇒
#      非 root 误跑会先写 $O/art191.log 再 FATAL（副作用先于守卫）。本件顺序：id → flock → 再 exec tee。
#   G3 对照侧锚值全部现取（坑 587/646）：批 188 出货 sha 不再把 f42615e0…/f072d3c4… 抄进本件，
#      而是从 $O/art191.log 判定区整行锚定 sed 捕获 + 64hex 校验 + 恰两行断言。
#   G4 方向判据换向（本批与批 188 相反）：批 188 动了逻辑 ⇒ 「core/cli 必须漂离」是硬断言；
#      批 189 只改注释 ⇒ 漂与不漂都是合法观测（TODO-M2，CHANGES-192.md）：
#      不漂的合法条件是「构建确实重跑过」（mtime 刷新 + success 恰 1 + 树指纹吻合），
#      漂的合法条件是「差异可由重建噪声解释」。两向都记录进判定行，判据只钉：
#      ①构建真实发生（mtime 晚于本腿起表），②工件是 ELF 且非零字节，③SHA256SUMS 与盘上实算互等。
#      反证形状：若有人没重建就把旧 sha 抄进 SUMS —— mtime 或 SUMS diff 计数当场红。
#   G5 SHA256SUMS 行数差从写死 4 改为 **2 × 实际变更件数**（nch 现计 ∈ {0,1,2}）：
#      批 189 若工件字节不漂，硬断言 "d=4" 会当批永红（art191.sh:160 的形状随批失效，坑 588）。
#   G6 NOTE 数字一律现拼（坑 587）：src 三件 numstat 合计（+A/-D，net=0 断言）、四账常量从
#      close192.log 的判定/实印行现取回显、段差 D1/D2/D3 实测、漂移方向文案由 nch 生成。
#   G7 busy 等待列表与 gate/order191.sh:58-62 逐字对齐（art191.sh:54 少了 close 通配与 order191 腿）。
#
# 三条红线沿用 art191（一条不省）：
#  ① 绝不碰在线 harbor.service / build-linux/harbor-core ⇒ build-core-cj.sh 传显式输出目录，
#     readlink 校验落点 + 在线件 sha|mtime 指纹开工/收盘双验（真正有牙的是后者，坑 621 同源）。
#  ② SHA256SUMS 是整份清单：只替换变更件行、余行逐行保留，改完 `sha256sum -c` 全过 + 行数不变 + d==2*nch。
#  ③ 包体账对照侧先 cp 到 artifacts/pre192（已存在即拒开工，坑 528）；size -A 逐段对比，NA 即 FATAL；
#     台账唯一 $LEDGER 由 sizeledger.py record 追加，chain 走独立证据源（坑 625）。
# 纪律：坑 435 开头等；坑 468/529 root 启动、构建一律 zen（runuser）；坑 469 只认 cjpm build success 恰 1；
#      坑 536 零字节产物即 FATAL；坑 541 zen 可写；坑 561/580 判定行自己 tee 落盘；坑 591 版本探针用 -v；
#      坑 593 编译过而落盘失败分开报；坑 619/621 链件双引号串内禁反引号。
set -u
export LC_ALL=C
O=${O:-/home/zen/cjtmp/gate/out}
G=${G:-/home/zen/cjtmp/gate}
MM=${MM:-/home/zen/MiaoMeng}
ART=$MM/artifacts/beta1
LEDGER=$MM/tracking/SIZES.csv
LEDGER_TOOL=$MM/tracking/tools/sizeledger.py
PRE=$MM/artifacts/pre192
BAK=${BAK:-/home/zen/cjtmp/b189bak}   # 锚表目录（可用环境变量指走，判定逻辑不焊绝对路径）
BUILD=$O/art192                 # 显式输出目录（绝不用 build-core-cj.sh 的默认 build-linux）
SRCFILES='src/hub/executor/executor.cj src/rules/provider/provider.cj src/tunnel/tunnel.cj'
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

# ---- 守卫先于一切副作用（G2；art191 把 exec tee 排在 id/flock 前面，本件修正）----
[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
exec 9>/tmp/art192.lock
flock -n 9 || { echo "FATAL 已有另一条 art192 持锁 ⇒ 坑 435 不许并发"; exit 1; }
exec > >(tee "$O/art192.log") 2>&1
DONE=0
trap 'rc=$?; [ "$DONE" = 1 ] || echo "ART192: FAIL (异常退出 rc=$rc @$(date +%T)，判定行由 trap 兜底，坑 561/580)"' EXIT
T0=$(date +%s)

MYPG=$(ps -o pgid= -p $$ | tr -d ' ')
busy(){ local p g; for p in $(pgrep -f "$1"); do g=$(ps -o pgid= -p "$p" 2>/dev/null | tr -d ' '); [ -z "$g" ] && continue; [ "$g" = "$MYPG" ] && continue; return 0; done; return 1; }
echo "== 0) 前置与排他 =="
grep -q '^STEP192: OK' "$O/step192.log" 2>/dev/null || { echo "STOP192 step192 未绿 ⇒ 前置不齐不开工（坑 499）"; exit 1; }
grep -q '^CLOSE192: OK' "$O/close192.log" 2>/dev/null || { echo "STOP192 close192 未绿（工件要跟着被验过的那棵树走）"; exit 1; }
MAN192=$O/tree192.manifest
[ -s "$MAN192" ] || { echo "STOP192 缺 tree192.manifest ⇒ 没法做指纹复验（坑 536）"; exit 1; }
bad=0; nman=0
while read -r s f; do
  [ -n "${s:-}" ] || continue
  nman=$((nman + 1))
  cmp -s <(sha256sum < "$f" | cut -d' ' -f1) <(echo "$s") || { echo "  FATAL $f 与 manifest 不符"; bad=1; }
done < "$MAN192"
[ "$bad" = 0 ] || { echo "STOP192 树指纹漂移 ⇒ 工件不是从被验过的那棵树建出来的"; exit 1; }
[ "$nman" -gt 0 ] || { echo "STOP192 manifest 0 条（坑 536）"; exit 1; }
echo "  指纹 ok：$nman 件（实测计数）与 tree192.manifest 逐字节一致"
# busy 列表与 gate/order191.sh:58-62 逐字对齐（G7）
BUSY_PATS=( 'run_gate\.sh g0$' 'step[0-9]+[a-z]*\.sh$' 'close[0-9]+[a-z]*\.sh$' 'chain1[0-9][0-9]perf\.sh$'
            'load1[0-9a-z]*\.sh$' 'quiet1[0-9]+\.sh$' 'teeth[0-9]+[a-z]*\.sh$' 'nc[a-z]*[0-9]+\.sh$' 'order191\.sh$' )
anybusy(){ local p; for p in "${BUSY_PATS[@]}"; do busy "$p" && return 0; done; return 1; }
nw=0
while anybusy; do
  sleep 15; nw=$((nw + 1)); [ $((nw % 4)) -eq 0 ] && echo "  仍在等 $((nw * 15))s"
done
echo "  前序已退出 $(date +%T)（等了 $((nw * 15))s）"

# ---- 锚值现取（G3）----
[ -s "$O/art191.log" ] || { echo "FATAL 缺 $O/art191.log ⇒ 批 188 出货 sha 没有原件可引（坑 587）"; exit 1; }
OLD_CORE=$(sed -nE 's/^  harbor-core-linux-x86_64 sha256 ([0-9a-f]{64})$/\1/p' "$O/art191.log" | tail -1)
OLD_CLI=$(sed -nE 's/^  miaomeng-cli-linux-x86_64 sha256 ([0-9a-f]{64})$/\1/p' "$O/art191.log" | tail -1)
[ ${#OLD_CORE} = 64 ] && [ ${#OLD_CLI} = 64 ] || { echo "FATAL 从 art191.log 抽不出 64hex 出货 sha（core=[${#OLD_CORE}] cli=[${#OLD_CLI}]）（坑 646）"; exit 1; }
[ "$(grep -cE '^  (harbor-core|miaomeng-cli)-linux-x86_64 sha256 [0-9a-f]{64}$' "$O/art191.log")" = 2 ] \
  || { echo "FATAL art191.log 的 sha 判定行不是恰两条 ⇒ 判定区被改过或日志截半（坑 648）"; exit 1; }
echo "  批 188 出货锚现取：core=${OLD_CORE:0:12}… cli=${OLD_CLI:0:12}…（出处 $O/art191.log）"

# ---- src numstat 现取（G6）：未提交态走 diff HEAD；已提交态回溯 blob==post 锚的提交 ----
AD_TOT=0; DEL_TOT=0
ns=$(git -C "$MM/miaomeng" diff --numstat HEAD -- $SRCFILES)
if [ -n "$ns" ]; then
  read -r AD_TOT DEL_TOT <<<"$(awk '{a+=$1; d+=$2} END{print a, d}' <<<"$ns")"
  echo "  numstat（diff HEAD，$SRCFILES 三件）：+$AD_TOT/-$DEL_TOT（行级明细见下）"
else
  for f in $SRCFILES; do
    qsha=$(awk -v F="$(basename "$f")" '$2==F{print $1}' "$BAK/post.sha12")
    [ -n "${qsha:-}" ] || { echo "FATAL $BAK/post.sha12 里没有 $(basename "$f") 行 ⇒ 已提交态的锚表断了（坑 536）"; exit 1; }
    pc=""
    for c in $(git -C "$MM/miaomeng" log --format=%H -n 40 -- "$f"); do
      [ "$(git -C "$MM/miaomeng" show "$c:$f" 2>/dev/null | sha256sum | cut -c1-12)" = "$qsha" ] && { pc=$c; break; }
    done
    [ -n "$pc" ] || { echo "FATAL $f 已提交态但回溯不到 blob==post 锚的提交 ⇒ NOTE 数字没有出处（坑 587）"; exit 1; }
    line=$(git -C "$MM/miaomeng" show --numstat --format= "$pc" -- "$f" | head -1)
    AD_TOT=$((AD_TOT + $(cut -f1 <<<"$line"))); DEL_TOT=$((DEL_TOT + $(cut -f2 <<<"$line")))
  done
  echo "  numstat（HEAD 回溯，三件合计）：+$AD_TOT/-$DEL_TOT"
fi
[ "$((AD_TOT - DEL_TOT))" = 0 ] \
  || { echo "ART192: FAIL src 三件 numstat 净增 $((AD_TOT - DEL_TOT)) ≠ 0 ⇒ 批 189 主张等行替换，NOTE 前提破了"; exit 1; }

rm -rf "$BUILD"
# 输出目录必须 zen 可建/可写（坑 541/593：root 建 755 目录 ⇒ runuser zen 落盘 Permission denied）
run "mkdir -p $BUILD && test -w $BUILD" \
  || { echo "FATAL $BUILD 没能建成 zen 可写（$(ls -ld "$BUILD" 2>&1)）⇒ 落盘必失败（坑 541）"; exit 1; }
COREOUT=$(readlink -f "$BUILD")
case "$COREOUT" in
  */MihomoHarbor/build-linux*) echo "FATAL 输出目录解析到在线 build-linux ⇒ 红线，立刻停"; exit 1;;
esac
ONLINE=/home/zen/MihomoHarbor/build-linux/harbor-core
online_fp(){ printf '%s|%s' "$(sha256sum "$ONLINE" 2>/dev/null | cut -c1-16)" "$(stat -c %Y "$ONLINE" 2>/dev/null)"; }
ON0=$(online_fp)
echo "  在线件指纹（开工前）$ONLINE -> ${ON0:-空}"

build_one(){   # build_one <工程目录> <日志名>
  local n
  n=$(run "cd $1 && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' > $O/art192-$2.log; grep -c 'cjpm build success' $O/art192-$2.log")
  [ "$n" = 1 ] || { echo "BUILD-FAIL $1（success 标记数=$n，须恰为 1，坑 469）"
                    grep -E 'error|ERROR|Killed|No space' "$O/art192-$2.log" | tail -6 | sed 's/^/    /'; return 1; }
  echo "  built $(basename "$1") $(date +%T)"
}

echo "== 1) 旧件留档（包体账的对照侧，绝不覆盖）=="
mkdir -p "$PRE" || exit 1
for f in harbor-core-linux-x86_64 miaomeng-cli-linux-x86_64; do
  [ -s "$ART/$f" ] || { echo "FATAL 缺旧件 $ART/$f（坑 536）"; exit 1; }
  [ -e "$PRE/$f" ] && { echo "FATAL $PRE/$f 已存在 ⇒ 本腿已跑过，重跑会覆盖包体账的对照侧；先把旧目录改名归档再开工（坑 528）"; exit 1; }
  cp -p "$ART/$f" "$PRE/$f"
done
echo "  旧件已留 $PRE（对照侧 = 批 188 出货态）"

echo "== 2) 重建三工程 =="
build_one "$MM/miaomeng" core || exit 1
build_one "$MM/mihomo-cli" cli || exit 1
run "sh /home/zen/MihomoHarbor/app/tools/linux-host/build-core-cj.sh $BUILD > $O/art192-harbor.log 2>&1" \
  || { if grep -q 'cjpm build success' "$O/art192-harbor.log" && [ ! -s "$BUILD/harbor-core" ]; then
         echo "DROP-FAIL harbor-core：编译已过但 \$BUILD/harbor-core 没落地 ⇒ 落盘/权限问题，不是构建问题（坑 593）"
         grep -aE 'Permission denied|cp:|cannot create' "$O/art192-harbor.log" | tail -3 | sed 's/^/    /'
       else
         echo "BUILD-FAIL harbor-core（全文 $O/art192-harbor.log）"; tail -12 "$O/art192-harbor.log" | sed 's/^/    /'
       fi; exit 1; }
grep -c 'cjpm build success' "$O/art192-harbor.log" | grep -qx 1 || { echo "BUILD-FAIL harbor-core success 标记数不对（坑 469）"; exit 1; }
[ -s "$BUILD/harbor-core" ] || { echo "FATAL $BUILD/harbor-core 不存在或零字节（坑 536）"; exit 1; }
echo "  built harbor-core $(date +%T) → $BUILD/harbor-core"
# 只认 ELF：bin/ 里同名 *.cjo 也在那儿，写死工程名会挑中 .cjo 落盘成 8KB 的假工件还过空检
CLIBIN=$(ls -1 "$MM/mihomo-cli/target/release/bin/" 2>/dev/null | grep -vE '\.(cjo|o|a)$' | head -1)
[ -n "${CLIBIN:-}" ] && [ -s "$MM/mihomo-cli/target/release/bin/$CLIBIN" ] \
  || { echo "FATAL mihomo-cli 产物缺失/零字节（坑 536）：$(ls "$MM/mihomo-cli/target/release/bin" 2>&1)"; exit 1; }
echo "  mihomo-cli 产物名 $CLIBIN（不硬编码）"

echo "== 3) 落 beta1 =="
cp -f "$BUILD/harbor-core" "$ART/harbor-core-linux-x86_64"
cp -f "$MM/mihomo-cli/target/release/bin/$CLIBIN" "$ART/miaomeng-cli-linux-x86_64"
chmod 755 "$ART/harbor-core-linux-x86_64" "$ART/miaomeng-cli-linux-x86_64"
for f in harbor-core-linux-x86_64 miaomeng-cli-linux-x86_64; do
  [ -s "$ART/$f" ] || { echo "FATAL $f 落盘后零字节（坑 536）"; exit 1; }
  head -c 4 "$ART/$f" | grep -q 'ELF' || { echo "FATAL $f 不是 ELF（前 4 字节 $(head -c 4 "$ART/$f" | tr -d '\0')）⇒ 拷错了产物"; exit 1; }
  # G4 构建真实发生的牙：mtime 必须晚于本腿起表（不漂 sha 时这是唯一能区分"真重跑"与"没动"的证据）
  mt=$(stat -c %Y "$ART/$f")
  [ "$mt" -ge "$T0" ] || { echo "FATAL $f mtime（$mt）早于本腿起表（$T0）⇒ 落盘没实际发生，后面的 sha 全是旧的"; exit 1; }
  sha256sum "$ART/$f"
done
# 版本旗标是 -v 不是 --version（喂错旗标会抛异常，坑 591）
VER=$(run "\"$ART/miaomeng-cli-linux-x86_64\" -v 2>&1 | head -1")
case "$VER" in
  "Mihomo Meta "*) echo "  版本串 $VER";;
  *) echo "  WARN 版本串读数异常：[$VER]（须以 \"Mihomo Meta \" 开头）";;
esac

echo "== 4) 漂移方向实测记录（批 189 只改注释：漂/不漂两向都合法，判据在构建真实性与 SUMS 自洽）=="
NC=$(sha256sum "$ART/harbor-core-linux-x86_64" | cut -d' ' -f1)
NM=$(sha256sum "$ART/miaomeng-cli-linux-x86_64" | cut -d' ' -f1)
nch=0; drift_txt=
[ "$NC" = "$OLD_CORE" ] || { nch=$((nch + 1)); drift_txt="${drift_txt}core ${OLD_CORE:0:12}→${NC:0:12} "; }
[ "$NM" = "$OLD_CLI" ] || { nch=$((nch + 1)); drift_txt="${drift_txt}cli ${OLD_CLI:0:12}→${NM:0:12} "; }
if [ "$nch" = 0 ]; then
  DRIFT_OBS="工件字节未漂（注释-only 重建同字节；构建 mtime 已证真跑，坑 528 之外另立 TODO-M2 观测）"
elif [ "$nch" = 2 ]; then
  DRIFT_OBS="core+cli 双双漂离（重建噪声/嵌入路径，逐段差见 §6）：$drift_txt"
else
  DRIFT_OBS="单侧漂离（$drift_txt）⇒ 另一侧没吃到重建，须单独归因后再出货（本批不拦截，收盘文档必须点名）"
fi
echo "  漂移观测：$DRIFT_OBS（nch=$nch 现计）"

echo "== 5) SHA256SUMS 只换变更件行，余行保留（G5：行数差 = 2 × nch，不再写死 4）=="
cp -p "$ART/SHA256SUMS" "$O/SHA256SUMS.before192"
ln_before=$(wc -l < "$O/SHA256SUMS.before192")
for f in harbor-core-linux-x86_64 miaomeng-cli-linux-x86_64; do
  s=$(sha256sum "$ART/$f" | cut -d' ' -f1)
  # OFS 必须显式两个空格：awk 重建 $0 默认单空格会把 "hash␣␣name" 挤成 "hash␣name"
  awk -v tgt="$f" -v s="$s" -v OFS="  " '$2==tgt{$1=s}1' "$ART/SHA256SUMS" > "$ART/SHA256SUMS.new" \
    && mv "$ART/SHA256SUMS.new" "$ART/SHA256SUMS"
  echo "  SHA256SUMS 复核行 $f（值=$s 前 12：${s:0:12}）"
done
(cd "$ART" && sha256sum -c SHA256SUMS > "$O/artcheck192.log" 2>&1) \
  || { echo "FATAL SHA256SUMS 校验不过（见 $O/artcheck192.log）⇒ 包体账作废，别出货"; exit 1; }
ln_after=$(wc -l < "$ART/SHA256SUMS")
[ "$ln_after" = "$ln_before" ] || { echo "FATAL SUMS 行数 $ln_before → $ln_after ⇒ awk 误伤余行"; exit 1; }
echo "  SUMS OK $(grep -c ': OK$' "$O/artcheck192.log") 行（改前后行数 $ln_before==$ln_after）"
d=$(diff "$O/SHA256SUMS.before192" "$ART/SHA256SUMS" | grep -c '^[<>]')
[ "$d" = $((2 * nch)) ] || { echo "ART192: FAIL SUMS 变了 $d 行 ≠ 2×变更件数 $((2 * nch))（nch 现计）⇒ 有行被误伤或 sha 与 SUMS 不联动的假重算"; exit 1; }
for f in harbor-core-linux-x86_64 miaomeng-cli-linux-x86_64; do
  got=$(awk -v F="$f" '$2==F{print $1}' "$ART/SHA256SUMS")
  real=$(sha256sum "$ART/$f" | cut -d' ' -f1)
  [ "$got" = "$real" ] || { echo "FATAL $f SUMS 记录与盘上实算不符 ⇒ 刚写的行也没对上"; exit 1; }
done

echo "== 6) 包体账（#25：增长须逐批有说明，数字一律实测拼出）=="
secdelta(){   # secdelta <旧件> <新件> <段名> —— 回显 "旧 新 Δ"
  local a b
  a=$(size -A "$1" 2>/dev/null | awk -v s="$3" '$1==s{print $2; exit}')
  b=$(size -A "$2" 2>/dev/null | awk -v s="$3" '$1==s{print $2; exit}')
  [ -n "$a" ] && [ -n "$b" ] || { echo "NA NA NA"; return; }
  echo "$a $b $((b - a))"
}
read -r A1 B1 D1 <<<"$(secdelta "$PRE/harbor-core-linux-x86_64" "$ART/harbor-core-linux-x86_64" .text)"
read -r A2 B2 D2 <<<"$(secdelta "$PRE/harbor-core-linux-x86_64" "$ART/harbor-core-linux-x86_64" .cjmetadata)"
read -r A3 B3 D3 <<<"$(secdelta "$PRE/miaomeng-cli-linux-x86_64" "$ART/miaomeng-cli-linux-x86_64" .text)"
for dv in "$D1" "$D2" "$D3"; do   # 三条段差都得查：只拦 D1 时 D2/D3 可以带着 NA 进 NOTE（票 24 F11）
  [ "$dv" = NA ] && { echo "FATAL 段差读数出现 NA ⇒ size -A 输出形状变了或该段不在前 40 行，包体账没法记"; exit 1; }
done
for f in harbor-core-linux-x86_64 miaomeng-cli-linux-x86_64; do
  echo "  $f  旧=$(stat -c%s "$PRE/$f")  新=$(stat -c%s "$ART/$f")  Δ=$(( $(stat -c%s "$ART/$f") - $(stat -c%s "$PRE/$f") ))"
  echo "--- size -A $f（新 <- 旧）---"
  size -A "$ART/$f" 2>/dev/null | head -40 > "$O/size.new192.$f.txt"
  size -A "$PRE/$f"  2>/dev/null | head -40 > "$O/size.old192.$f.txt"
  join -j1 <(awk 'NR>2&&NF{print $1"\t"$2}' "$O/size.old192.$f.txt" | sort) \
           <(awk 'NR>2&&NF{print $1"\t"$2}' "$O/size.new192.$f.txt" | sort) \
    | awk '{d=$3-$2; if(d!=0) printf "    %-20s %+d\n",$1,d}' | sort -k2 -rn | head -8
done
# 四账回显现取自 close192.log（坑 587：只引已固化原件，不凭记忆）
acct=$(grep -oE '锁账 [0-9]+ 与站点账 [0-9]+ 与件数 [0-9]+' "$O/close192.log" | tail -1)
[ -n "$acct" ] || { echo "FATAL close192.log 里取不到四账回显串 ⇒ NOTE 的账目数字没有出处（坑 587）"; exit 1; }
NOTE="批 189 src 三件注释勘误 +$AD_TOT/-$DEL_TOT（净 0：#177 六处注释等行替换，代码零动；$acct 零动）；工件漂移：$DRIFT_OBS；段差实测 core .text ${D1} / .cjmetadata ${D2}，cli .text ${D3}"
n0=$(grep -vc '^#' "$LEDGER")
python3 "$LEDGER_TOOL" record --batch 189 --dir "$ART" --note "$NOTE" --strict \
  || { echo "FATAL sizeledger record 失败 ⇒ 包体账没落地（#25）"; exit 1; }
n1=$(grep -vc '^#' "$LEDGER")
# +2 是台账的既有形状（core/cli 各一行，出处：SIZES.csv 批 185–188 每批恰两行 + sizeledger 用法）
[ "$n1" = $(( n0 + 2 )) ] || { echo "FATAL 台账从 $n0 行变成 $n1 行（应 +2：core/cli 各一行）⇒ 工具没按预期追加"; exit 1; }
echo "  NOTE：$NOTE"
echo "  已追加 $LEDGER（$n0 → $n1 行，批 189 两件）"
# 坑 625（#168）：链核走独立证据源（git 批号 + 该批动不动 src/），不用台账自身 delta 列自证
python3 "$LEDGER_TOOL" chain \
  || { echo "FATAL sizeledger chain 不过 ⇒ 台账有漏记（RED），先补批再谈发布（坑 625）"; exit 1; }
chown -R zen:zen "$ART/SHA256SUMS" "$ART/harbor-core-linux-x86_64" "$ART/miaomeng-cli-linux-x86_64" \
  "$LEDGER" "$PRE" "$BUILD" "$O/size."*192.* "$O/art192"*.log "$O/SHA256SUMS.before192" 2>/dev/null

# 构建不碰 src ⇒ 树指纹必须仍与 tree192.manifest 逐字节同（防"构建脚本顺手改了树"）
bad=0
while read -r s f; do
  [ -n "${s:-}" ] || continue
  cmp -s <(sha256sum < "$f" | cut -d' ' -f1) <(echo "$s") || { echo "  FATAL $f 构建后与 manifest 不符"; bad=1; }
done < "$MAN192"
[ "$bad" = 0 ] || { echo "ART192: FAIL 构建期间树被动过 ⇒ 出货内容 ≠ 收盘被验内容"; exit 1; }

ON1=$(online_fp)
[ "$ON1" = "$ON0" ] || { echo "FATAL 在线 $ONLINE 在本腿期间变了（$ON0 → $ON1）⇒ 撞红线：绝不碰在线 harbor-core"; exit 1; }
echo "  在线件指纹复验 OK（$ON1，与开工前逐字同）"

DONE=1
echo "== 判定 =="
echo "ART192: OK $(date +%T)  nch=$nch（$DRIFT_OBS）"
echo "  harbor-core-linux-x86_64 sha256 $NC"
echo "  miaomeng-cli-linux-x86_64 sha256 $NM"
echo "  （这两行是 BUILDINFO/README 要抄的唯一出处，别凭记忆填）"
echo done
