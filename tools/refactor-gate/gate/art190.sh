#!/bin/bash
# 批 187 工件腿：重建三工程 → 落 artifacts/beta1 → 重算 SHA256SUMS → 包体账（#25）→ 出可填 BUILDINFO 的两件新 sha。
#
# 本批为什么必须有这条腿：src/tunnel/tunnel.cj 改了 #106（matchRules 拆成 scanOnce + MatchStep，
# 拨号/关闭搬锁外）。哨兵验的是源码树，包里跑的是二进制——出货工件若还停在批 186 的 sha，
# 就等于**处置没进包**。所以本腿把 close190 §7 的另一半补上：core/cli 的 sha **必须漂离** OLD_*（有牙判据）。
#
# 三条红线写成硬断言（照 art184/189 口径，一条都不能省）：
#  ① **绝不碰在线 harbor.service / build-linux/harbor-core**（AGENTS 长期约定）⇒ build-core-cj.sh 一律传显式
#     输出目录，落笔前 readlink 验解析结果不在 MihomoHarbor/build-linux 下；本腿不调 install-core-cj.sh。
#  ② **SHA256SUMS 是整份清单不是两件** ⇒ 只替换两件的行、余行逐行保留，改完必须 `sha256sum -c` 全过，
#     并 diff 改前改后"只有 4 行变化"（两件旧行+新行）。
#  ③ **包体账必须有出处**：旧件先 cp 到 artifacts/pre190（**已存在即拒开工**，否则重跑把对照侧覆盖成新件、Δ 恒 0）；
#     `size -A` 逐段对比；台账唯一 $LEDGER 由 sizeledger.py record 追加。
#     **NOTE 里的 +ADDB/-DELB 与段差数字一律由本腿实测拼出**（坑 587：不靠记忆，也不照抄批 186 的 +52/-29）。
#
# 前置（坑 499）：STEP190: OK + CLOSE190: OK + tree190.manifest 逐字节吻合 + 无 NC/全量/收盘腿在跑。
# 纪律：坑 435 开头等；坑 468/475/529 root 启动、构建一律 zen（runuser）；坑 469 只认 cjpm build success 恰 1；
#      坑 536 零字节产物即 FATAL；坑 541 本腿自建的目录要验 zen 可写；坑 591 版本探针用 -v；坑 593 编译过而落盘失败分开报；
#      坑 528 归档不覆盖；坑 561/580 判定行自己 tee 落盘。
set -u
O=/home/zen/cjtmp/gate/out
G=/home/zen/cjtmp/gate
MM=/home/zen/MiaoMeng
ART=$MM/artifacts/beta1
LEDGER=$MM/tracking/SIZES.csv
LEDGER_TOOL=$MM/tracking/tools/sizeledger.py
PRE=$MM/artifacts/pre190
BUILD=$O/art190                 # 显式输出目录（绝不用 build-core-cj.sh 的默认 build-linux）
SRC106=src/tunnel/tunnel.cj
OLD_CORE=7a50a964fba70f5038a77423dce76cbcca563080bfc4f881769f285976644c6f   # 批 186 出货值（close190 §7 同值）
OLD_CLI=d76e8c738b18fc5687aa526da18cba31f3c04519e357141fd4454de87c53704b
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

exec > >(tee "$O/art190.log") 2>&1
DONE=0
trap 'rc=$?; [ "$DONE" = 1 ] || echo "ART190: FAIL (异常退出 rc=$rc @$(date +%T)，判定行由 trap 兜底，坑 561/580)"' EXIT
[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）"; exit 1; }
exec 9>/tmp/art190.lock
flock -n 9 || { echo "FATAL 已有另一条 art190 持锁 ⇒ 坑 435 不许并发"; exit 1; }

MYPG=$(ps -o pgid= -p $$ | tr -d ' ')
busy(){ local p g; for p in $(pgrep -f "$1"); do g=$(ps -o pgid= -p "$p" 2>/dev/null | tr -d ' '); [ -z "$g" ] && continue; [ "$g" = "$MYPG" ] && continue; return 0; done; return 1; }
echo "== 0) 前置与排他 =="
grep -q '^STEP190: OK' "$O/step190.log" 2>/dev/null || { echo "STOP190 step190 未绿"; exit 1; }
grep -q '^CLOSE190: OK' "$O/close190.log" 2>/dev/null || { echo "STOP190 close190 未绿（工件要跟着被验过的那棵树走）"; exit 1; }
[ -s "$O/tree190.manifest" ] || { echo "STOP190 缺 tree190.manifest ⇒ 没法做指纹复验（坑 536）"; exit 1; }
bad=0
while read -r s f; do cmp -s <(sha256sum < "$f" | cut -d' ' -f1) <(echo "$s") || { echo "  FATAL $f 与 manifest 不符"; bad=1; }; done < "$O/tree190.manifest"
[ "$bad" = 0 ] || { echo "STOP190 树指纹漂移 ⇒ 工件不是从被验过的那棵树建出来的"; exit 1; }
echo "  指纹 ok：$(wc -l < "$O/tree190.manifest") 件与 tree190.manifest 逐字节一致"
nw=0
while busy 'run_gate\.sh g0$' || busy 'nc[a-z]*[0-9]+\.sh$' || busy 'step[0-9]+[a-z]*\.sh$' || busy 'close1[0-9]+\.sh$' \
   || busy 'teeth[0-9]+[a-z]*\.sh$'; do
  sleep 15; nw=$((nw + 1)); [ $((nw % 4)) -eq 0 ] && echo "  仍在等 $((nw * 15))s"
done
echo "  前序已退出 $(date +%T)"

# 净增行数从 git 现取（坑 587）：未提交时读工作区，已提交后读 HEAD
NS=$(git -C "$MM/miaomeng" diff --numstat HEAD -- "$SRC106" | head -1)
[ -n "$NS" ] || NS=$(git -C "$MM/miaomeng" show --numstat --format= HEAD -- "$SRC106" | head -1)
[ -n "$NS" ] || { echo "FATAL 取不到 $SRC106 的 numstat ⇒ NOTE 的增删行数没有出处（坑 587）"; exit 1; }
ADDB=$(cut -f1 <<<"$NS"); DELB=$(cut -f2 <<<"$NS")
echo "  numstat（$SRC106）：+$ADDB/-$DELB"

rm -rf "$BUILD"
# 输出目录必须由 zen 建（至少 zen 可写）：build-core-cj.sh 是 runuser zen 跑的，最后那句
# `cp <产物> $OUT/harbor-core` 落在 root 建的 755 目录上直接 Permission denied（坑 541/593 实踩过）。
run "mkdir -p $BUILD && test -w $BUILD" \
  || { echo "FATAL $BUILD 没能建成 zen 可写（$(ls -ld "$BUILD" 2>&1)）⇒ 落盘必失败（坑 541）"; exit 1; }
COREOUT=$(readlink -f "$BUILD")
case "$COREOUT" in
  */MihomoHarbor/build-linux*) echo "FATAL 输出目录解析到在线 build-linux ⇒ 红线，立刻停"; exit 1;;
esac

build_one(){   # build_one <工程目录> <日志名>
  local n
  n=$(run "cd $1 && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' > $O/art190-$2.log; grep -c 'cjpm build success' $O/art190-$2.log")
  [ "$n" = 1 ] || { echo "BUILD-FAIL $1（success 标记数=$n，须恰为 1，坑 469）"
                    grep -E 'error|ERROR|Killed|No space' "$O/art190-$2.log" | tail -6 | sed 's/^/    /'; return 1; }
  echo "  built $(basename "$1") $(date +%T)"
}

echo "== 1) 旧件留档（包体账的对照侧，绝不覆盖）=="
mkdir -p "$PRE" || exit 1
for f in harbor-core-linux-x86_64 miaomeng-cli-linux-x86_64; do
  [ -s "$ART/$f" ] || { echo "FATAL 缺旧件 $ART/$f（坑 536）"; exit 1; }
  # 对照侧一旦被本批新件覆盖，§6 就成了"新 vs 新"（Δ 恒 0），#25 的包体账失去对照物，且覆盖不可逆。
  [ -e "$PRE/$f" ] && { echo "FATAL $PRE/$f 已存在 ⇒ 本腿已跑过，重跑会覆盖包体账的对照侧；先把旧目录改名归档再开工（坑 528）"; exit 1; }
  cp -p "$ART/$f" "$PRE/$f"
done
echo "  旧件已留 $PRE"

echo "== 2) 重建三工程 =="
build_one "$MM/miaomeng" core || exit 1
build_one "$MM/mihomo-cli" cli || exit 1
run "sh /home/zen/MihomoHarbor/app/tools/linux-host/build-core-cj.sh $BUILD > $O/art190-harbor.log 2>&1" \
  || { if grep -q 'cjpm build success' "$O/art190-harbor.log" && [ ! -s "$BUILD/harbor-core" ]; then
         echo "DROP-FAIL harbor-core：编译已过但 \$BUILD/harbor-core 没落地 ⇒ 落盘/权限问题，不是构建问题（坑 593）"
         grep -aE 'Permission denied|cp:|cannot create' "$O/art190-harbor.log" | tail -3 | sed 's/^/    /'
       else
         echo "BUILD-FAIL harbor-core（全文 $O/art190-harbor.log）"; tail -12 "$O/art190-harbor.log" | sed 's/^/    /'
       fi; exit 1; }
grep -c 'cjpm build success' "$O/art190-harbor.log" | grep -qx 1 || { echo "BUILD-FAIL harbor-core success 标记数不对（坑 469）"; exit 1; }
[ -s "$BUILD/harbor-core" ] || { echo "FATAL $BUILD/harbor-core 不存在或零字节（坑 536）"; exit 1; }
echo "  built harbor-core $(date +%T) → $BUILD/harbor-core"
# 只认 ELF：bin/ 里同名 *.cjo 也在那儿，换个工程名就会挑中 .cjo 落盘成 8KB 的"工件"且过得了空检。
CLIBIN=$(ls -1 "$MM/mihomo-cli/target/release/bin/" 2>/dev/null | grep -vE '\.(cjo|o|a)$' | head -1)
[ -n "${CLIBIN:-}" ] && [ -s "$MM/mihomo-cli/target/release/bin/$CLIBIN" ] \
  || { echo "FATAL mihomo-cli 产物缺失/零字节（坑 536）：$(ls "$MM/mihomo-cli/target/release/bin" 2>&1)"; exit 1; }
echo "  mihomo-cli 产物名 $CLIBIN（不硬编码，坑 536 同族）"

echo "== 3) 落 beta1 =="
cp -f "$BUILD/harbor-core" "$ART/harbor-core-linux-x86_64"
cp -f "$MM/mihomo-cli/target/release/bin/$CLIBIN" "$ART/miaomeng-cli-linux-x86_64"
chmod 755 "$ART/harbor-core-linux-x86_64" "$ART/miaomeng-cli-linux-x86_64"
for f in harbor-core-linux-x86_64 miaomeng-cli-linux-x86_64; do
  [ -s "$ART/$f" ] || { echo "FATAL $f 落盘后零字节（坑 536）"; exit 1; }
  head -c 4 "$ART/$f" | grep -q 'ELF' || { echo "FATAL $f 不是 ELF（前 4 字节 $(head -c 4 "$ART/$f" | tr -d '\0')）⇒ 拷错了产物"; exit 1; }
  sha256sum "$ART/$f"
done
# 版本旗标是 `-v` 不是 `--version`（entry.cj 的 parseFlags 只声明了那些；喂错旗标会抛异常，坑 591）
VER=$(run "\"$ART/miaomeng-cli-linux-x86_64\" -v 2>&1 | head -1")
case "$VER" in
  "Mihomo Meta "*) echo "  版本串 $VER";;
  *) echo "  WARN 版本串读数异常：[$VER]（须以 \"Mihomo Meta \" 开头）";;
esac

echo "== 4) 工件必须随处置漂离批 186 出货值（close190 §7 的另一半）=="
NC=$(sha256sum "$ART/harbor-core-linux-x86_64" | cut -d' ' -f1)
NM=$(sha256sum "$ART/miaomeng-cli-linux-x86_64" | cut -d' ' -f1)
[ "$NC" != "$OLD_CORE" ] || { echo "ART190: FAIL 重建后 core sha 仍是批 186 值 ⇒ 构建没吃到 tunnel.cj 的处置（旧 .a / 拷错产物 / 树指纹没生效）"; exit 1; }
echo "  core 已漂：${OLD_CORE:0:12}… → ${NC:0:12}…"
# cli 同样必须漂：mihomo-cli/cjpm.toml 依赖 `mihomo = { path = "../miaomeng" }`，可执行文件静态链整个库归档
# ⇒ tunnel.cj 的 +$ADDB/-$DELB 一定进 cli 二进制；未漂就说明 cli 工程链的是旧 .a，工件没吃到处置。
[ "$NM" != "$OLD_CLI" ] || { echo "ART190: FAIL 重建后 cli sha 仍是批 186 值 ⇒ cli 工程没链到处置后的 mihomo（旧 .a / 没重建）"; exit 1; }
echo "  cli 已漂：${OLD_CLI:0:12}… → ${NM:0:12}…"

echo "== 5) SHA256SUMS 只换两行，余行保留 =="
cp -p "$ART/SHA256SUMS" "$O/SHA256SUMS.before190"
for f in harbor-core-linux-x86_64 miaomeng-cli-linux-x86_64; do
  s=$(sha256sum "$ART/$f" | cut -d' ' -f1)
  # OFS 必须显式给两个空格：awk 重建 $0 时用 OFS 拼字段，默认单空格会把 "hash␣␣name" 挤成 "hash␣name"
  awk -v tgt="$f" -v s="$s" -v OFS="  " '$2==tgt{$1=s}1' "$ART/SHA256SUMS" > "$ART/SHA256SUMS.new" \
    && mv "$ART/SHA256SUMS.new" "$ART/SHA256SUMS"
  echo "  SHA256SUMS 更新 $f"
done
(cd "$ART" && sha256sum -c SHA256SUMS > "$O/artcheck190.log" 2>&1) \
  || { echo "FATAL SHA256SUMS 校验不过（见 $O/artcheck190.log）"; exit 1; }
echo "  SUMS OK $(grep -c ': OK$' "$O/artcheck190.log") 行（改前 $(wc -l < "$O/SHA256SUMS.before190") 行）"
d=$(diff "$O/SHA256SUMS.before190" "$ART/SHA256SUMS" | grep -c '^[<>]')
# 头注 ② 写的是"只有 4 行变化"的硬断言（T8-F6：原先只 WARN，awk 误伤余行也照样记 OK）
[ "$d" = 4 ] || { echo "ART190: FAIL SHA256SUMS 变了 $d 行（须恰 4：两件旧行+新行）⇒ 有行被误伤或漏替换，逐行看 $O/SHA256SUMS.before190"; exit 1; }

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
[ "$D1" = NA ] && { echo "FATAL 读不到 core 的 .text 段（size 输出形状变了？）⇒ 包体账没法记"; exit 1; }
for f in harbor-core-linux-x86_64 miaomeng-cli-linux-x86_64; do
  echo "  $f  旧=$(stat -c%s "$PRE/$f")  新=$(stat -c%s "$ART/$f")  Δ=$(( $(stat -c%s "$ART/$f") - $(stat -c%s "$PRE/$f") ))"
  echo "--- size -A $f（新 <- 旧）---"
  size -A "$ART/$f" 2>/dev/null | head -40 > "$O/size.new190.$f.txt"
  size -A "$PRE/$f"  2>/dev/null | head -40 > "$O/size.old190.$f.txt"
  join -j1 <(awk 'NR>2&&NF{print $1"\t"$2}' "$O/size.old190.$f.txt" | sort) \
           <(awk 'NR>2&&NF{print $1"\t"$2}' "$O/size.new190.$f.txt" | sort) \
    | awk '{d=$3-$2; if(d!=0) printf "    %-20s %+d\n",$1,d}' | sort -k2 -rn | head -8
done
NOTE="批 187 src/tunnel/tunnel.cj +$ADDB/-$DELB（#106：matchRules 拆 scanOnce + enum MatchStep，Rematch 拨号/Close 全搬锁外，锁账 730 不变、持锁拨号站点 1->0）；段差实测 core .text ${D1} / .cjmetadata ${D2}，cli .text ${D3}"
n0=$(grep -vc '^#' "$LEDGER")
python3 "$LEDGER_TOOL" record --batch 187 --dir "$ART" --note "$NOTE" --strict \
  || { echo "FATAL sizeledger record 失败 ⇒ 包体账没落地（#25）"; exit 1; }
n1=$(grep -vc '^#' "$LEDGER")
[ "$n1" = $(( n0 + 2 )) ] || { echo "FATAL 台账从 $n0 行变成 $n1 行（应 +2：core/cli 各一行）⇒ 工具没按预期追加"; exit 1; }
echo "  NOTE：$NOTE"
echo "  已追加 $LEDGER（$n0 → $n1 行，批 187 两件）"
# 坑 625（#168）：链核走**独立证据源**（git 批号 + 该批 commit 动不动 src/），不用台账自身的
#   delta 列自证——那是恒真判据，只能抓手改笔误；"某批整批没记"正是它测不到的形状。
python3 "$LEDGER_TOOL" chain \
  || { echo "FATAL sizeledger chain 不过 ⇒ 台账有漏记（RED），先补批再谈发布（坑 625）"; exit 1; }
chown -R zen:zen "$ART/SHA256SUMS" "$ART/harbor-core-linux-x86_64" "$ART/miaomeng-cli-linux-x86_64" \
  "$LEDGER" "$PRE" "$BUILD" "$O/size."*190.* 2>/dev/null

DONE=1
echo "== 判定 =="
echo "ART190: OK $(date +%T)"
echo "  harbor-core-linux-x86_64 sha256 $NC"
echo "  miaomeng-cli-linux-x86_64 sha256 $NM"
echo "  （这两行是 BUILDINFO/README 要抄的唯一出处，别凭记忆填）"
echo done
