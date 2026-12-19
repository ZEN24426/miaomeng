#!/bin/bash
# 批 180（任务 #70 结转：NC183 六臂 E–J 反向对照）的 mm-workspace 快照腿。
#
# 沿用 snap182 的口径，别改回去：
#   * 归档名按实测 pass= 生成，已存在即 SKIP，不覆盖（坑 528）；
#   * "哪些文件变了"只按内容核对（cmp / sha256 / git diff），同步一律 cp -p 保 mtime；
#   * 每一步打印落盘计数，源件缺失就点名 FATAL，绝不 `2>/dev/null || true` 静默漏拷（坑 469/521/536 同族）；
#   * 排在 push 之后：快照要能从 origin/mutsumi 反查本批入库件。
#
# 本批形状：src 0 字节、工件 0 个，但**面动了 1 张**（#148 把 152-A 的 reloads 前提加固）⇒ 四条不同：
#   ① NC183 的注入面**比 NC182 宽一件**：除 marshal.cj / structure.cj 还含 rawconfig.cj（H/I 臂动它）。
#      它的坏法是 `RegisterTextDecoder` 键失配 ⇒ 静默退化不崩溃（#70 立档的核心形状），
#      所以开工闸要对**三件**分别 `git diff --quiet`，少一件就是半瞎（坑 529 的最坏实例）。
#   ② 新增坑 581 的处置：拷完 verify/src 之后，**对快照本身**再跑一次 facecheck（登记表 ↔ 面件双向）。
#      批 178 的快照 `ccb56cf` 就是 main.cj 带着 tFqn182 的登记、树里却没有 t_fqn182.cj ⇒ 从那次快照
#      复原的 verify 工程引用了不存在的函数。当时没有任何一道闸看这件事，因为快照腿只关心"本批新增件拷了没"；
#      而坑 581 属于"复原能不能编译"，只有拿快照自己当对象查才看得见（facecheck 已用 ccb56cf 反证有牙）。
#   ③ 六臂的期望红集合与 §六 的预记**不同**（坑 578）⇒ 点名时既认五串红集合、也认 H 的全绿行，
#      并且要求 records/FQN-VECTORS-70.md 里出现 NC-J（改判没落进定档件，就等于台账还在讲旧故事）。
#   ④ #148 把基线抬到 **15527**（152-A 补了前提断言 burst.sent）⇒ BASE 必须跟着动：它还是第 1 步
#      归档 g0 的筛子，写 15526 会把本批三轮全部 SKIP 掉，快照里就只剩批 179 的读数（坑 549 同族）。
#      同理 NC184 的判定行与 `152a.shape.log` 是"加固有牙"的唯一盘上证据，第 0 步与第 4 步都要点名。
set -e
L=/home/zen
S=/home/zen/mm-workspace
G=$L/cjtmp/gate
K=$L/MiaoMeng/miaomeng
ART=$L/MiaoMeng/artifacts/beta1
BASE=15527                     # 15526 + 1：#148 给 152-A 补了前提断言 sig152.pump.burst.sent（与 step183.sh:30 同源）
# SINCE 取批 180 开工时刻；下面用 step183.log 的 mtime 反查它是否设得比本批现场还晚（设晚会漏拷日志）。
SINCE=${SINCE:-2026-12-19 16:00}
EXPECT_CORE=1b9563db2c6e730fa9fb98e1228d6dd6a34631393ea3468f5d9786e789d5f033
EXPECT_CLI=79a61103915027c4309b6029d40bb731e2287c17b4816dcac444525b257b9ae6

# 0) 开工核对：链没绿 / 判定行没落 md / 没推上 origin，就不该来同步快照
grep -q '^STEP183: OK$' "$G/out/step183.log" \
  || { echo "FATAL $G/out/step183.log 无 STEP183: OK ⇒ 判据未闭合，别同步快照"; exit 1; }
grep -q '^NC183: OK$' "$G/out/nc183.log" || { echo "FATAL nc183.log 无 NC183: OK ⇒ 六臂反向对照没出绿"; exit 1; }
grep -q '^CLOSE183: OK' "$G/out/close183.log" \
  || { echo "FATAL close183.log 无 CLOSE183: OK ⇒ 注入态/src 指纹/工件自证没跑，别先同步快照"; exit 1; }
[ -f "$G/out/tree183.manifest" ] || { echo "FATAL 缺 tree183.manifest ⇒ 本批树指纹没刻"; exit 1; }
# #148：加固面的反证（NC184）与形态对照件必须在案，且清单须是"12 条零改 + 1 条加固"= 13。
# 缺 NC184: OK 就等于把精确判据 reloads==2 当成"跑绿了"来出货，而它可能只是没牙（坑 489）。
grep -q '^NC184: OK' "$G/out/nc184.log" \
  || { echo "FATAL nc184.log 无 NC184: OK ⇒ 加固后的 reloads 判据没验过牙，别同步快照"; exit 1; }
grep -q '自校通过' "$G/out/nc184.log" \
  || { echo "FATAL nc184.log 缺「自校通过」⇒ 红集合提取件没验过（坑 585），NC184: OK 不可信"; exit 1; }
grep -q '^SIG152-SHAPE: OK' "$G/out/152a.shape.log" \
  || { echo "FATAL 152a.shape.log 无 SIG152-SHAPE: OK ⇒ 加固前后的形态对照没留档"; exit 1; }
nman=$(wc -l < "$G/out/tree183.manifest")
[ "$nman" = 13 ] || { echo "FATAL tree183.manifest 条目数=$nman ≠ 13 ⇒ 零改清单与加固面登记不同源（坑 549）"; exit 1; }
git -C "$K" show HEAD:tools/refactor-gate/records/NC.md 2>/dev/null | grep -q 'NC183: OK' \
  || { echo "FATAL records/NC.md 里没有 NC183: OK 行 ⇒ import.sh 腿没跑或没回灌，台账数字来路断了"; exit 1; }
git -C "$K" show HEAD:tools/refactor-gate/records/NC.md 2>/dev/null | grep -q 'NC184: OK' \
  || { echo "FATAL records/NC.md 里没有 NC184: OK 行 ⇒ #148 的判定行只留在 out/（坑 561/583）"; exit 1; }
[ -f "$G/out/facts.183.json" ] || { echo "FATAL 缺 facts.183.json ⇒ 本批主证（坐标系不退化）没有读数件"; exit 1; }
[ "$(date -d "$(date -r "$G/out/step183.log" '+%F %T')" +%s)" -ge "$(date -d "$SINCE" +%s)" ] \
  || { echo "FATAL SINCE=$SINCE 晚于 step183.log 的 mtime（$(date -r "$G/out/step183.log" '+%F %T')）⇒ 现场日志会被整批漏掉"; exit 1; }
git -C "$K" show "origin/mutsumi:tools/refactor-gate/gate/step183.sh" >/dev/null 2>&1 \
  || { echo "FATAL origin/mutsumi 上还没有本批的 step183.sh ⇒ 先 push 再快照"; exit 1; }
for f in nc183.sh inj183.py facecheck.sh close183.sh; do
  git -C "$K" show "origin/mutsumi:tools/refactor-gate/gate/$f" >/dev/null 2>&1 \
    || { echo "FATAL origin/mutsumi 上没有 gate/$f ⇒ 本批台架件未入库（坑 542/559）"; exit 1; }
done
# 改判须落进定档件：FQN-VECTORS-70.md 里要出现 NC-J（六臂的第六臂），否则台账还在讲 §六 的旧故事
git -C "$K" show HEAD:tools/refactor-gate/records/FQN-VECTORS-70.md | grep -q 'NC-J' \
  || { echo "FATAL 仓内 HEAD 的 FQN-VECTORS-70.md 没有出现 NC-J ⇒ 坑 578 的改判没写进定档件"; exit 1; }

# 0b) 注入态自证：NC183 三件（比 NC182 多 rawconfig.cj）必须与 HEAD 零差异
cd "$K"
for f in src/common/json/marshal.cj src/common/structure/structure.cj src/config/rawconfig.cj; do
  git diff --quiet -- "$f" \
    || { echo "FATAL $f 与 HEAD 有差异 ⇒ NC183 的注入态没还原（或有人真改了字面量），本批不许出货"; exit 1; }
done
nsrc=$(git status --porcelain -- src | grep -c '^ M' || true)
echo "gate ok：STEP183/NC183/CLOSE183 标记行齐，tree183.manifest 与 facts.183.json 在位，NC.md 已回灌，"
echo "        origin/mutsumi 已含本批五件台架，三件注入态已还原，src 侧已修改（tracked）件数=$nsrc"

# 0c) 工件自证（替代工件腿）：SHA256SUMS 全过 + 两件 sha 等批 178 记录值
if ! (cd "$ART" && sha256sum -c SHA256SUMS) > "$G/out/artcheck183.log" 2>&1; then
  echo "FATAL SHA256SUMS 校验不过（全文 $G/out/artcheck183.log）⇒ 出货态与台账不符"
  grep -v ': OK$' "$G/out/artcheck183.log" | head -6 | sed 's/^/    /'
  exit 1
fi
ok=$(grep -c ': OK$' "$G/out/artcheck183.log" || true)
c=$(sha256sum "$ART/harbor-core-linux-x86_64" | cut -d' ' -f1)
m=$(sha256sum "$ART/miaomeng-cli-linux-x86_64" | cut -d' ' -f1)
[ "$c" = "$EXPECT_CORE" ] && [ "$m" = "$EXPECT_CLI" ] \
  || { echo "FATAL 工件 sha 与批 178 收盘值不符 core=$c cli=$m ⇒ 本批不改 src 就不该有新二进制，先查是谁重建了"; exit 1; }
nsum=$(grep -c '^[0-9a-f]\{64\}  ' "$ART/SHA256SUMS" || true)
[ "$ok" = "$nsum" ] || { echo "FATAL sha256sum -c 只过 $ok 行，SUMS 有 $nsum 条 ⇒ 有条目没被校验到"; exit 1; }
echo "  工件自证：SUMS OK $ok/$nsum 行，harbor-core/cli sha256 与批 178 逐字相同（本批无工件腿）"

# 1) g0 三轮按基线号归档（$BASE），已存在即不覆盖
cd "$G/out"
arch=0
for n in g0 g0_r1 g0_r2 g0_r3; do
  [ -f "$n.log" ] || continue
  grep -q "pass=$BASE" "$n.log" || { echo "SKIP $n.log（无 pass=$BASE 迹象，不认它属于本批）"; continue; }
  if [ -f "$n.$BASE.log" ]; then echo "SKIP $n.$BASE.log 已存在"
  else cp -p "$n.log" "$n.$BASE.log" && echo "ARCHIVE $n.$BASE.log" && arch=$((arch+1)); fi
done

# 2) 文档 / 回归面 / 工件
mkdir -p "$S/tracking/tools" "$S/verify/src" "$S/artifacts/beta1" "$S/cjtmp/gate/out"
n2=0
for f in AGENTS.md ISSUES.md features.md HANDOVER.md SIZES.csv; do
  [ -f "$L/MiaoMeng/tracking/$f" ] || { echo "FATAL 台账件 tracking/$f 缺失"; exit 1; }
  cp -p "$L/MiaoMeng/tracking/$f" "$S/tracking/$f" && n2=$((n2+1))
done
cp -p "$L/MiaoMeng/tracking/tools/sizeledger.py" "$S/tracking/tools/" && n2=$((n2+1))
# 回归面：本批不加面，但快照仍须带上 live 的**全部**面件——坑 581 的教训正是"只拷本批新增那张"。
# 本步实测到第二形态：批 179 的快照里 t_outboundgroup / t_ratelimit150e6 / t_reality150e3 / t_tunnel
# 四件是 12-16~12-17 的旧版（live 已含批 174 的 closedN / mihomo.constant 改动）⇒ 缺件只是编译不过，
# 旧件更阴：复原后能编译、跑起来读数还不一样。于是口径改成**整目录同步** + 前后各数一遍漂移。
drift=0
for f in "$L"/MiaoMeng/verify/src/*.cj; do
  [ -f "$S/verify/src/$(basename "$f")" ] && cmp -s "$f" "$S/verify/src/$(basename "$f")" || drift=$((drift + 1))
done
echo "  同步前面件漂移：$drift 件（>0 就是坑 581 的第二形态，本步的整目录同步正是它的处置）"
nc=0
for f in "$L"/MiaoMeng/verify/src/*.cj; do
  cp -p "$f" "$S/verify/src/$(basename "$f")" && nc=$((nc+1))
done
[ "$nc" -ge 130 ] || { echo "FATAL 只同步了 $nc 个 verify/src 面件（live 树实测 130 件）⇒ 目录读空了？"; exit 1; }
# 同步后必须零漂移：非 0 说明 cp 在半路失败（盘满 / 属主 / 只读），绝不能带着缺口提交快照
after=0
for f in "$L"/MiaoMeng/verify/src/*.cj; do
  cmp -s "$f" "$S/verify/src/$(basename "$f")" || after=$((after + 1))
done
[ "$after" = 0 ] || { echo "FATAL 同步后仍有 $after 件与 live 不一致 ⇒ 拷贝没成，别提交"; exit 1; }
echo "  面件整目录同步：$nc 件，同步后漂移 $after 件（须 0）"
for f in BUILDINFO README.md SHA256SUMS harbor-core-linux-x86_64 miaomeng-cli-linux-x86_64; do
  cp -p "$ART/$f" "$S/artifacts/beta1/$f" && n2=$((n2+1))
done
cp -p "$G/out/artcheck183.log" "$S/cjtmp/gate/out/artcheck183.log" && n2=$((n2+1))
echo "  落盘计数 文档+工件+artcheck = $n2"

# 2b) 坑 581：拿**快照自己**当对象查一遍（不是查 live 树——live 绿不代表快照全）
bash "$G/facecheck.sh" "$S" > "$G/out/facecheck183.log" 2>&1 \
  || { echo "FATAL 快照不自洽（全文 $G/out/facecheck183.log）⇒ 从这次快照复原的 verify 工程编译不过，别提交"; exit 1; }
tail -2 "$G/out/facecheck183.log" | sed 's/^/  /'
cp -p "$G/out/facecheck183.log" "$S/cjtmp/gate/out/facecheck183.log"
echo "  快照自洽：登记表与面件双向对得上（坑 581 的处置已接进快照腿）"

# 3) 台架腿：本批新增/改动件（与仓库 tools/refactor-gate/gate/ 逐件 cmp 后再拷，防"快照≠入库版"）
n3=0; nd=0
for f in close183.sh facecheck.sh nc183.sh inj183.py step183.sh \
         build184.sh quiet184.sh load184.sh load152.sh \
         step182.sh nc182.sh inj182.py step181.sh nc181.sh inj181.py \
         gate.py mas.py recut3.py bound.py run_gate.sh judge.py omitempty_scan.py \
         modules.map rename-map.tsv gen_rename_map.py mas_abl.py evalmap.py; do
  [ -f "$G/$f" ] || { echo "FATAL 台架件 gate/$f 缺失"; exit 1; }
  if [ -f "$K/tools/refactor-gate/gate/$f" ] && ! cmp -s "$G/$f" "$K/tools/refactor-gate/gate/$f"; then
    echo "  DIFF gate/$f 台架≠仓库（回灌没做或做歪，须在仓库侧复核）"; nd=$((nd+1))
  fi
  cp -p "$G/$f" "$S/cjtmp/gate/$f" && n3=$((n3+1))
done
echo "  落盘计数 台架腿 = $n3（台架/仓库不一致 $nd 件）"
[ "$nd" = 0 ] || { echo "FATAL 有 $nd 件台架≠仓库 ⇒ 先回灌再快照，否则快照里是旧尺子"; exit 1; }
mkdir -p "$S/miaomeng/tools/refactor-gate"
git -C "$K" show HEAD:tools/refactor-gate/import.sh > "$S/miaomeng/tools/refactor-gate/import.sh" \
  && echo "  import.sh 取自 HEAD $(wc -l < "$S/miaomeng/tools/refactor-gate/import.sh") 行" \
  || { echo "FATAL 仓库里取不到 import.sh"; exit 1; }
# nc184.sh / inj184.py 是**仓内件**（#184 那批直接入树，台架上没有副本），所以不能走上面那条
# "$G/$f 存在否则 FATAL"的循环 —— 从 HEAD 取，既保证快照里的是入库版，又让 nc184.log 的读数可复跑。
for f in nc184.sh inj184.py; do
  git -C "$K" show "HEAD:tools/refactor-gate/gate/$f" > "$S/cjtmp/gate/$f" \
    && n3=$((n3+1)) || { echo "FATAL 仓库里取不到 gate/$f ⇒ NC184 的读数在快照里不可复跑"; exit 1; }
done
echo "  仓内台架件取自 HEAD：nc184.sh / inj184.py"

# 4) 本批现场日志 + 证据件点名（少一件，下批就只能重跑整套才能复核尺子账）
n4=0
while IFS= read -r f; do
  cp -p "$f" "$S/cjtmp/gate/out/$(basename "$f")"
  n4=$((n4+1))
done < <(find "$G/out" -maxdepth 1 -type f -newermt "$SINCE" -size -3M \
           ! -name '*.gc' ! -name '*.lock' ! -name 'nc183.lock' ! -name 'src183.bak' \
           ! -name 'facts.*.err' ! -name '*.182ab.*' ! -name 'gperf*' ! -name 'chain1[78]*')
echo "  落盘计数 现场日志 = $n4"
need=0
for f in step183.log nc183.log close183.log artcheck183.log facecheck183.log facecheck183.live.log \
         tree183.manifest tree183.src.diff tree183.src.now tree183.src.prev \
         g0.log g0_r1.log g0_r2.log g0_r3.log \
         check.g1,g2,g3.log facts.183.json facts.prev183.json \
         step183-build-core.log step183-build-verify.log nc183.build-core.log nc183.build-verify.log \
         nc184.log nc184.log.bad1 nc184.A.passes nc184.B.passes nc184.Z0.passes nc184.Z.passes \
         152a.flake.log 152a.load.log 152a.quiet184.log 152a.load184.log 152a.shape.log; do
  [ -f "$S/cjtmp/gate/out/$f" ] || { echo "FATAL 证据件 out/$f 没进快照 ⇒ 台账数字来路断了"; exit 1; }
  need=$((need+1))
done
echo "  证据件点名 $need 件全部到位"
# 六臂读数须单独可核（坑 489/578）：6 个小节 + 五个期望红集合 + H 的全绿行，逐字出现才算"红得对不对"。
narm=$(grep -c '^== NC-' "$S/cjtmp/gate/out/nc183.log" || true)
[ "$narm" = 6 ] || { echo "FATAL nc183.log 只有 $narm 个分臂小节（须 6：E/F/G/H/I/J）"; exit 1; }
for s in "红集合=\[B2\]" "红集合=\[B5\]" "红集合=\[C3\]" "红集合=\[C4\]"; do
  grep -q "$s" "$S/cjtmp/gate/out/nc183.log" || { echo "FATAL nc183.log 缺 $s 读数行 ⇒ 该臂的红集合没核对过"; exit 1; }
done
grep -q '符合期望（PASS 红集合=\[\]）' "$S/cjtmp/gate/out/nc183.log" \
  || { echo "FATAL nc183.log 没有 H 臂的全绿读数行 ⇒ 「双保险生效」这条正证缺失（坑 578）"; exit 1; }
nOK=$(grep -c '都等于期望' "$S/cjtmp/gate/out/nc183.log" || true)
[ "$nOK" = 6 ] || { echo "FATAL nc183.log 的成立行=$nOK（须 6）⇒ 有臂没跑满 3 趟（坑 558）"; exit 1; }
echo "  NC 六臂读数点名到位（6 小节 + 4 串红集合 + H 全绿 + 成立行 6）"
# #148 的两臂同样要点名（坑 489/585）：Z0/Z 各 3 趟 pass=67、A/B 各恰红一项、自校行在案。
# 只留 nc184.log 的判定行是不够的——那条 OK 是"符合期望"，而期望本身可能被改松。
n184=$S/cjtmp/gate/out/nc184.log
grep -q '自校通过' "$n184" \
  || { echo "FATAL 快照里的 nc184.log 没有「自校通过」⇒ 提取件未验（坑 585），两臂红集合=[] 不可信"; exit 1; }
for arm in A B; do
  grep -q "^  $arm 红集合=\[sig152.pump.reloads\]" "$n184" \
    || { echo "FATAL nc184.log 的 $arm 臂红集合不是恰 [sig152.pump.reloads]"; exit 1; }
done
for leg in Z0 Z; do
  g=$(grep -c 'pass=67 fail=0' "$S/cjtmp/gate/out/nc184.$leg.passes" || true)
  [ "$g" = 3 ] || { echo "FATAL nc184.$leg.passes 里 pass=67 fail=0 的趟数=$g ≠ 3（坑 537/558）"; exit 1; }
done
grep -q '^SIG152-SHAPE: OK' "$S/cjtmp/gate/out/152a.shape.log" \
  || { echo "FATAL 快照里的 152a.shape.log 无 SIG152-SHAPE: OK ⇒ 加固前后对照的结论没进快照"; exit 1; }
echo "  NC184/#148 读数点名到位（自校 + A/B 恰红一项 + Z0/Z 各 3 趟 67 + 形状件 OK）"

# 5) 驱动脚本 + records（仓库里的版本才是权威）
n5=0
[ -f "$G/snap183.sh" ] || { echo "FATAL 驱动件 $G/snap183.sh 缺失 ⇒ 本批链条不全，别同步快照"; exit 1; }
cp -p "$G/snap183.sh" "$S/cjtmp/gate/snap183.sh" && n5=$((n5+1))
mkdir -p "$S/miaomeng/tools/refactor-gate/records"
for f in FQN-VECTORS-70.md NC.md facts.full.json bound.json mas_cut.json recut3.json baseline.json \
         SIG152-RELOADS-148.md IGNMOVED-149.md \
         OMITEMPTY-141.md OMITEMPTY-141.tsv \
         STEP3-cut-edges.md STEP4-PREP.md EDGE3-VISIBILITY-133.md MUXREENTER-107.md \
         facts.cut1base.json cut1base.mas_cut.json facts.map8.json \
         trial2-readout.md trial2.mas_cut.json BASELINE-rebase-120.md; do
  git -C "$K" show "HEAD:tools/refactor-gate/records/$f" > "$S/miaomeng/tools/refactor-gate/records/$f" \
    && n5=$((n5+1)) || { echo "FATAL 仓库里取不到 records/$f"; exit 1; }
done
# records 里的 facts.full.json 必须是**本批重采后**的那份：批 180 不改 src/不加面
# ⇒ 判据从"覆盖 ≥1"升级成"与批 179 收盘件逐字相等"（漂了就说明尺子或树被顺手改，坑 549）。
python3 - "$S/miaomeng/tools/refactor-gate/records/facts.full.json" "$G/out/facts.183.json" <<'PY'
import json, sys
rec = json.load(open(sys.argv[1])); now = json.load(open(sys.argv[2]))
assert rec == now, "records/facts.full.json 与 out/facts.183.json 不是同一份 ⇒ 同步到的是旧尺子读数"
cov = now["fqn_vector_verify_coverage"]["OptVal"]["files"]
sites = now["fqn_reflection_sites"]
assert cov >= 1, "OptVal 覆盖仍是 %d ⇒ 批 179 的面没被哨兵看见（本批坐标系塌了）" % cov
assert len(sites) == 9, "FQN 反射站点数=%d ≠ 台账的 9 处" % len(sites)
print("  records 内容自证：与本批读数逐字相同，OptVal 覆盖=%d 件，站点=%d 处" % (cov, len(sites)))
PY
grep -q 'NC-J' "$S/miaomeng/tools/refactor-gate/records/FQN-VECTORS-70.md" \
  || { echo "FATAL 快照里的 FQN-VECTORS-70.md 没有 NC-J ⇒ 定档件没跟着改判走（坑 578）"; exit 1; }

chown -R zen:zen "$S/tracking" "$S/verify" "$S/artifacts" "$S/cjtmp" "$S/miaomeng" 2>/dev/null || true
echo "SNAP183 同步完成：归档 $arch 件、面件 $nc 件、台架腿 $n3 件、日志 $n4 件、证据 $need 件、驱动/records $n5 件 $(date +%T)"
cd "$S" && git status --short | awk '{print $1}' | sort | uniq -c
