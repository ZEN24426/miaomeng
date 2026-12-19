#!/bin/bash
# 批 181 工件腿：重建三工程 → 落 artifacts/beta1 → 重算 SHA256SUMS → 包体账（#25）→ 出可填 BUILDINFO 的两件新 sha。
#
# 为什么单独立腿而不是"顺手 cjpm build 一下"：本批动了 src（两处装载期判定），出货工件必须随之重建；
# 而"重建"这一步最容易被在线环境带偏，所以本腿把三条红线写成硬断言而不是注释：
#  ① **绝不碰在线 harbor.service / build-linux/harbor-core**（AGENTS 长期约定）⇒
#     build-core-cj.sh 一律传显式输出目录，并在落笔前验解析后的路径不在 MihomoHarbor/build-linux 下；
#     本腿不调 install-core-cj.sh（那个脚本会 systemctl stop/start harbor）。
#  ② **SHA256SUMS 是 28 行的清单，不是只有两件** ⇒ 只替换两件的行、其余逐行保留，改完必须 `sha256sum -c` 全过；
#     改前先备份，改后比对"只有这两行变了"（否则等于给整份工件签名动了手脚）。
#  ③ **包体账必须有出处**：新旧两份都留盘（旧件先 cp 到 artifacts/pre184/；**已存在即拒开工**，否则重跑会把对照侧
#     覆盖成本批新件、Δ 恒 0），`size -A` 逐段对比，并调 `sizeledger.py record` 把两件增量追加进唯一台账
#     `tracking/SIZES.csv`——#25 的口径是"包体增长必须逐批有说明"，本批预期是 metadata 级微减。
#
# 前置（坑 499）：STEP184: OK + CLOSE184: OK + tree184.manifest 逐字节吻合 + 无 NC/全量腿在跑。
# 纪律：坑 435 开头等；坑 468/475 构建一律 zen（runuser）；坑 469 只认 cjpm build success 恰 1；
#      坑 529 root 启动自带 runuser；坑 536 每步验非零读数（零字节产物直接 FATAL）；坑 580 判定行自己 tee 落盘。
set -u
O=/home/zen/cjtmp/gate/out
G=/home/zen/cjtmp/gate
MM=/home/zen/MiaoMeng
ART=$MM/artifacts/beta1
LEDGER=$MM/tracking/SIZES.csv
LEDGER_TOOL=$MM/tracking/tools/sizeledger.py
PRE=$MM/artifacts/pre184
BUILD=$O/art184            # 显式输出目录（绝不用 build-core-cj.sh 的默认 build-linux）
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

exec > >(tee "$O/art184.log") 2>&1
[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）"; exit 1; }
exec 9>/tmp/art184.lock
flock -n 9 || { echo "FATAL 已有另一条 art184 持锁 ⇒ 坑 435 不许并发"; exit 1; }

MYPG=$(ps -o pgid= -p $$ | tr -d ' ')
busy(){ local p g; for p in $(pgrep -f "$1"); do g=$(ps -o pgid= -p "$p" 2>/dev/null | tr -d ' '); [ -z "$g" ] && continue; [ "$g" = "$MYPG" ] && continue; return 0; done; return 1; }
echo "== 0) 前置与排他 =="
grep -q '^STEP184: OK' "$O/step184.log" 2>/dev/null || { echo "STOP184 step184 未绿"; exit 1; }
grep -q '^CLOSE184: OK' "$O/close184.log" 2>/dev/null || { echo "STOP184 close184 未绿（先跑收盘腿，工件要跟着被验过的那棵树走）"; exit 1; }
[ -s "$O/tree184.manifest" ] || { echo "STOP184 缺 tree184.manifest ⇒ 没法做指纹复验"; exit 1; }
bad=0
while read -r s f; do cmp -s <(sha256sum < "$f" | cut -d' ' -f1) <(echo "$s") || { echo "  FATAL $f 与 manifest 不符"; bad=1; }; done < "$O/tree184.manifest"
[ "$bad" = 0 ] || { echo "STOP184 树指纹漂移 ⇒ 工件不是从被验过的那棵树建出来的"; exit 1; }
echo "  指纹 ok：$(wc -l < "$O/tree184.manifest") 件与 tree184.manifest 逐字节一致"
nw=0
while busy 'run_gate\.sh g0$' || busy 'nc[a-z]*[0-9]+\.sh$' || busy 'step[0-9]+[a-z]*\.sh$' || busy 'close1[0-9]+\.sh$'; do
  sleep 15; nw=$((nw + 1)); [ $((nw % 4)) -eq 0 ] && echo "  仍在等 $((nw * 15))s"
done
echo "  前序已退出 $(date +%T)"

rm -rf "$BUILD"; mkdir -p "$PRE" || exit 1
# 输出目录必须由 zen 建（至少 zen 可写）：build-core-cj.sh 是 runuser zen 跑的，它最后那句
# `cp <产物> $OUT/harbor-core` 落在 root 建的 755 目录上直接 Permission denied
# （首跑实测：编译与 cjpm build success 全过，只差落盘那一步）。
# 坑 541 同族，但这次要写目录的是**本腿自己创建的目录** ⇒ 建完立刻验写权限，别等构建完再发现。
run "mkdir -p $BUILD && test -w $BUILD" \
  || { echo "FATAL $BUILD 没能建成 zen 可写（$(ls -ld "$BUILD" 2>&1)）⇒ 落盘必失败（坑 541）"; exit 1; }
COREOUT=$(readlink -f "$BUILD")
case "$COREOUT" in
  */MihomoHarbor/build-linux*) echo "FATAL 输出目录解析到在线 build-linux ⇒ 红线，立刻停"; exit 1;;
esac

build_one(){   # build_one <工程目录> <日志名>
  local n
  n=$(run "cd $1 && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' > $O/art184-$2.log; grep -c 'cjpm build success' $O/art184-$2.log")
  [ "$n" = 1 ] || { echo "BUILD-FAIL $1（success 标记数=$n，须恰为 1，坑 469）"
                    grep -E 'error|ERROR|Killed|No space' "$O/art184-$2.log" | tail -6 | sed 's/^/    /'; return 1; }
  echo "  built $(basename "$1") $(date +%T)"
}

echo "== 1) 旧件留档（包体账的对照侧，绝不覆盖）=="
for f in harbor-core-linux-x86_64 miaomeng-cli-linux-x86_64; do
  [ -s "$ART/$f" ] || { echo "FATAL 缺旧件 $ART/$f（坑 536）"; exit 1; }
  # 对照侧一旦被本批的新件覆盖，§5 就变成"新 vs 新"（Δ 恒 0），#25 的包体账从此没有对照物；
  # 而这份覆盖**不可逆**（旧件的 sha 只在被覆盖前量过一次）⇒ 重跑本腿前必须先手工处置 pre184（坑 528 同族）。
  [ -e "$PRE/$f" ] && { echo "FATAL $PRE/$f 已存在 ⇒ 本腿已跑过，重跑会覆盖包体账的对照侧；先把旧目录改名归档再开工"; exit 1; }
  cp -p "$ART/$f" "$PRE/$f"
done
echo "  旧件已留 $PRE"

echo "== 2) 重建三工程 =="
build_one "$MM/miaomeng" core || exit 1
build_one "$MM/mihomo-cli" cli || exit 1
run "sh /home/zen/MihomoHarbor/app/tools/linux-host/build-core-cj.sh $BUILD > $O/art184-harbor.log 2>&1" \
  || { if grep -q 'cjpm build success' "$O/art184-harbor.log" && [ ! -s "$BUILD/harbor-core" ]; then
         # 坑 593：首跑的 `BUILD-FAIL harbor-core` 其实是脚本最后那句 cp 撞了 root 建的 755 目录，
         # 编译全过。两种失败的处置完全不同（一个查源码/SDK，一个查 uid），绝不许揉成同一行文案。
         echo "DROP-FAIL harbor-core：编译已过（cjpm build success 在日志里）但 \$BUILD/harbor-core 没落地 ⇒ 落盘/权限问题，不是构建问题（坑 593）"
         grep -aE 'Permission denied|cp:|cannot create' "$O/art184-harbor.log" | tail -3 | sed 's/^/    /'
       else
         echo "BUILD-FAIL harbor-core（全文 $O/art184-harbor.log）"; tail -12 "$O/art184-harbor.log" | sed 's/^/    /'
       fi; exit 1; }
grep -c 'cjpm build success' "$O/art184-harbor.log" | grep -qx 1 || { echo "BUILD-FAIL harbor-core success 标记数不对（坑 469）"; exit 1; }
[ -s "$BUILD/harbor-core" ] || { echo "FATAL $BUILD/harbor-core 不存在或零字节（坑 536）"; exit 1; }
echo "  built harbor-core $(date +%T) → $BUILD/harbor-core"
# 只认 ELF：bin/ 目录里同名 `*.cjo`（编译产物）也在那儿，字母序恰好排在可执行文件后面才没出事——
# 换个工程名就会挑中 .cjo 落盘成 8KB 的"工件"，且非零字节过得了 §3 的空检。
CLIBIN=$(ls -1 "$MM/mihomo-cli/target/release/bin/" 2>/dev/null | grep -vE '\.(cjo|o|a)$' | head -1)
[ -n "${CLIBIN:-}" ] && [ -s "$MM/mihomo-cli/target/release/bin/$CLIBIN" ] \
  || { echo "FATAL mihomo-cli 产物缺失/零字节（坑 536）：$(ls "$MM/mihomo-cli/target/release/bin" 2>&1)"; exit 1; }
echo "  mihomo-cli 产物名 $CLIBIN（不硬编码：cjpm 的 bin 名随 [bin] output-name 走，猜会猜错）"

echo "== 3) 落 beta1 =="
cp -f "$BUILD/harbor-core" "$ART/harbor-core-linux-x86_64"
cp -f "$MM/mihomo-cli/target/release/bin/$CLIBIN" "$ART/miaomeng-cli-linux-x86_64"
chmod 755 "$ART/harbor-core-linux-x86_64" "$ART/miaomeng-cli-linux-x86_64"
for f in harbor-core-linux-x86_64 miaomeng-cli-linux-x86_64; do
  [ -s "$ART/$f" ] || { echo "FATAL $f 落盘后零字节（坑 536）"; exit 1; }
  head -c 4 "$ART/$f" | grep -q $'ELF' || { echo "FATAL $f 不是 ELF（前 4 字节 $(head -c 4 "$ART/$f" | tr -d '\0')）⇒ 拷错了产物"; exit 1; }
  sha256sum "$ART/$f"
done
# 版本旗标是 `-v` 不是 `--version`：entry.cj:133 的 parseFlags 只声明了 -d/-f/-config/-age-secret-key/
# -ext-ctl*/-secret/-post-up/-post-down/-m/-v/-t，喂 `--version` 会抛 ArgumentParseException——
# 首跑那行"版本串 An exception has occurred:"就是这么来的（看起来像现场坏了，实际是探针写错旗标，坑 591 同族）。
VER=$(run "\"$ART/miaomeng-cli-linux-x86_64\" -v 2>&1 | head -1")   # 以 zen 跑，别用 root 起新二进制
case "$VER" in
  "Mihomo Meta "*) echo "  版本串 $VER";;
  *) echo "  WARN 版本串读数异常：[$VER]（须以 \"Mihomo Meta \" 开头）⇒ 探针旗标变了还是工件跑不起来？";;
esac

echo "== 4) SHA256SUMS 只换两行，余行保留 =="
cp -p "$ART/SHA256SUMS" "$O/SHA256SUMS.before184"
for f in harbor-core-linux-x86_64 miaomeng-cli-linux-x86_64; do
  s=$(sha256sum "$ART/$f" | cut -d' ' -f1)
  # OFS 必须显式给两个空格：awk 一旦重建 $0 就用 OFS 拼字段，默认单空格会把 "hash␣␣name" 挤成
  # "hash␣name"（sha256sum -c 也许照收，但一份签名清单里出现两种列式，下次有人 grep -P '\s{2}' 就漏件）。
  awk -v tgt="$f" -v s="$s" -v OFS="  " '$2==tgt{$1=s}1' "$ART/SHA256SUMS" > "$ART/SHA256SUMS.new" \
    && mv "$ART/SHA256SUMS.new" "$ART/SHA256SUMS"
  echo "  SHA256SUMS 更新 $f"
done
(cd "$ART" && sha256sum -c SHA256SUMS > "$O/artcheck184.log" 2>&1) \
  || { echo "FATAL SHA256SUMS 校验不过（见 $O/artcheck184.log）"; exit 1; }
echo "  SUMS OK $(grep -c ': OK$' "$O/artcheck184.log") 行（改前 $(wc -l < "$O/SHA256SUMS.before184") 行）"
d=$(diff "$O/SHA256SUMS.before184" "$ART/SHA256SUMS" | grep -c '^[<>]')
[ "$d" = 4 ] || echo "  WARN SHA256SUMS 变了 $d 行（应为 4：两件的旧行+新行）⇒ 逐行看是不是误伤"
chown -R zen:zen "$ART/SHA256SUMS" "$ART/harbor-core-linux-x86_64" "$ART/miaomeng-cli-linux-x86_64" \
  "$LEDGER" "$PRE" "$BUILD" 2>/dev/null

echo "== 5) 包体账（#25：增长须逐批有说明）=="
for f in harbor-core-linux-x86_64 miaomeng-cli-linux-x86_64; do
  echo "  $f  旧=$(stat -c%s "$PRE/$f")  新=$(stat -c%s "$ART/$f")  Δ=$(( $(stat -c%s "$ART/$f") - $(stat -c%s "$PRE/$f") ))"
  echo "--- size -A $f（新 <- 旧）---"
  size -A "$ART/$f" 2>/dev/null | head -40 > "$O/size.new.$f.txt"
  size -A "$PRE/$f"  2>/dev/null | head -40 > "$O/size.old.$f.txt"
  join -j1 <(awk 'NR>2&&NF{print $1"\t"$2}' "$O/size.old.$f.txt" | sort) \
           <(awk 'NR>2&&NF{print $1"\t"$2}' "$O/size.new.$f.txt" | sort) \
    | awk '{d=$3-$2; if(d!=0) printf "    %-20s %+d\n",$1,d}' | sort -k2 -rn | head -8
done
# 包体账只有一份：$LEDGER，且由 sizeledger.py 追加（#25 的"超阈须说明"闸门在那个工具里）。
# 首跑本腿图省事往 artifacts/beta1/ 又写了一份同名 CSV ⇒ 台账一分为二，工具链的闸门形同虚设
# （Δ 超阈照样"成功"，因为写的是另一份没人读的文件）；已改回调工具，并把多出来的那份删掉。
[ -f "$ART/SIZES.csv" ] && rm -f "$ART/SIZES.csv"          # 清掉本腿首跑造的重复台账（正式台账在 $LEDGER）
n0=$(grep -vc '^#' "$LEDGER")
NOTE="批 181 装载期两处硬 cast 改 utils.IsAnyMap/AnyMapContains；净减，段差 .text −1072 / .cjmetadata −144 / .eh_frame +8"
python3 "$LEDGER_TOOL" record --batch 181 --dir "$ART" --note "$NOTE" --strict \
  || { echo "FATAL sizeledger record 失败 ⇒ 包体账没落地（#25）"; exit 1; }
n1=$(grep -vc '^#' "$LEDGER")
[ "$n1" = $(( n0 + 2 )) ] || { echo "FATAL 台账从 $n0 行变成 $n1 行（应 +2：core/cli 各一行）⇒ 工具没按预期追加"; exit 1; }
echo "  已追加 $LEDGER（$n0 → $n1 行，批 181 两件）"
# 坑 625（#168）：链核走**独立证据源**——git 里"有哪些批 / 该批动不动 src/"，绝不拿台账自己的
#   delta 列自证（delta 由本台账上一行算出，写回再读必然成立 = 恒真判据）。
#   `record --strict` 只管"本批跳批却没 --note 说明"，"某批整批漏记"恰好是它测不到的形状。
python3 "$LEDGER_TOOL" chain \
  || { echo "FATAL sizeledger chain 不过 ⇒ 台账有漏记（RED），先补批再谈发布（坑 625）"; exit 1; }

echo "== 判定 =="
echo "ART184: OK $(date +%T)"
echo "  harbor-core-linux-x86_64 sha256 $(sha256sum "$ART/harbor-core-linux-x86_64" | cut -d' ' -f1)"
echo "  miaomeng-cli-linux-x86_64 sha256 $(sha256sum "$ART/miaomeng-cli-linux-x86_64" | cut -d' ' -f1)"
echo "  （这两行是 BUILDINFO/README 要抄的唯一出处，别凭记忆填）"
echo done
