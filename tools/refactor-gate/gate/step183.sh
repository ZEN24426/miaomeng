#!/bin/bash
# 批 180 入树链：任务 #70 结转的第二批反向对照（NC183 六臂 E–J，台架件 nc183.sh/inj183.py）。
#
# 本批形状与批 179 同族：**一个 src 字节都不改、一张新面都不加**，只补"改坏了必红"的反证 + 改判记录件。
# 所以主证三件事，缺一个就是半瞎：
#   ① 六臂读数齐（E/F=[B2]、G=[B5]、H 全绿、I=[C3]、J=[C4]、Z 还原后全绿）——
#      只看 NC183: OK 不够：OK 是"每臂都符合它的期望"，而期望本身是 §六 改判过的（坑 578）⇒
#      本腿逐臂点名"成立行 = 6"与红集合形状，防止有人把某臂悄悄改成容易过的期望。
#   ② 注入态确实清了（三件对 HEAD 零差异）——否则本批台账读数的坐标系是脏树（坑 529/549）。
#   ③ 加了 NC 腿之后静态图不许动（files/packages/pkg_edges/归属/越界与批 179 收盘件逐项相等，
#      FQN 反射站点仍逐字是那 9 处）——这条是"尺子没跟着被测物一起动"的自证。
#
# 顺序「便宜先、贵后」：等待门 → 前置点名（含快照自洽 facecheck）→ 构建 → 冒烟×3 →
# facts 重采与不退化比对 → 静态门禁 → 归档 → 全量三轮。
#
# 纪律：坑 435 不与 NC/套跑/性能腿并发（开头等）；坑 468/475 构建与跑测一律 zen；坑 469 只认 cjpm build success 恰 1；
#      坑 499 前置不齐不许记绿；坑 528 归档按实测数命名；坑 537 冒烟 pass 读数须恰等绿路径判据数（17）；
#      坑 541 逐件验 zen 可写；坑 549 起点件取 git HEAD，stamp 不可信、只按内容比；
#      坑 561 判定行须落 md；坑 578 期望红集合按改判后的六臂点名；坑 580 判定行由本腿自己 tee 落盘；
#      坑 581 快照自洽（登记表 ↔ 面件）在开工闸里跑，不在收尾才想起。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
REPO=/home/zen/MiaoMeng/miaomeng
K=$REPO/src
S=/home/zen/MiaoMeng/verify/src
REC=$REPO/tools/refactor-gate/records
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
WANT182=${WANT182:-17}            # 182A 绿路径判据数：本批没动 182A（加固在 152-A，见 WANT_FULL）⇒ 与批 179 同档
WANT_FULL=${WANT_FULL:-15527}     # 15526 + 1：#148 给 152-A 补了前提断言 sig152.pump.burst.sent（坑 537 的读数跟着动）
SRC3="src/common/json/marshal.cj src/common/structure/structure.cj src/config/rawconfig.cj"
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

# 坑 580：判定行由本腿自己落盘，snap 腿第 0 步要点名 out/step183.log 里的 STEP183: OK。
exec > >(tee "$O/step183.log") 2>&1

[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
run "true" >/dev/null 2>&1 || { echo "FATAL runuser -u zen 通道不通（坑 529）"; exit 1; }
exec 9>/tmp/step183.lock
flock -n 9 || { echo "FATAL 已有另一条 step183 持锁 ⇒ 坑 435 不许并发"; exit 1; }

busy(){ pgrep -f "$1" | grep -vx "$$" | grep -q .; }
echo "== 0) 等待 NC / 套跑 / 性能腿 / 其它入树链退出（坑 435/563）=="
nw=0
while busy 'run_gate\.sh g0$' || busy 'nc1[0-9][0-9]\.sh$' || busy 'step[0-9]+[a-z]*\.sh$' || busy 'chain1[0-9][0-9]perf\.sh$'; do
  sleep 15; nw=$((nw + 1))
  [ $((nw % 4)) -eq 0 ] && echo "  仍在等 $((nw * 15))s：占用者 pid=$(pgrep -f 'run_gate\.sh g0$|nc1[0-9][0-9]\.sh$|step[0-9]+[a-z]*\.sh$|chain1[0-9][0-9]perf\.sh$' | grep -vx "$$" | tr '\n' ' ')"
done
echo "  前序已退出 $(date +%T)（等了 $((nw * 15))s）"

miss=""
# ---- ① 六臂读数齐（坑 578：期望是改判后的六臂，逐臂点名，不只看总 OK）----
[ -f "$O/nc183.log" ] || miss="$miss out/nc183.log 不存在（坑 580：腿未自留日志 ⇒ 无从判定）"
grep -q '^NC183: OK$' "$O/nc183.log" 2>/dev/null || miss="$miss nc183.log 无 NC183: OK 行"
narm=$(grep -c '^== NC-[EFGHIJ])' "$O/nc183.log" 2>/dev/null)
[ "${narm:-0}" = 6 ] || miss="$miss NC 臂小节数=$narm ≠ 6（E F G H I J 少一臂就是覆盖面没补全）"
nok=$(grep -c '都等于期望' "$O/nc183.log" 2>/dev/null)
[ "${nok:-0}" = 6 ] || miss="$miss 「3 趟读数都等于期望」成立行=$nok ≠ 6 ⇒ 有臂没走完 3 趟或期望不符"
# 红集合形状逐臂对：H 必须是"PASS 红集合=[]"，其余五臂各带自己的期望
for pair in "FAIL [B2]" "FAIL [B5]" "PASS []" "FAIL [C3]" "FAIL [C4]"; do
  md=${pair%% *}; ws=${pair#* [}; ws=${ws%]}
  case $md in
    PASS) n=$(grep -c '符合期望（PASS 红集合=\[\]）' "$O/nc183.log" 2>/dev/null)
          # H 臂 1 次 + 干净基线 1 次 + Z 腿 1 次 ⇒ 至少 3；少于 3 说明 H 或 Z 没跑
          [ "${n:-0}" -ge 3 ] || miss="$miss 全绿读数只有 $n 处（H 臂 + 基线 + Z 腿 各须 1）"
          echo "  全绿读数 $n 处（基线/H/Z）" ;;
    *)    n=$(grep -c "符合期望（$md 红集合=\\[$ws\\]）" "$O/nc183.log" 2>/dev/null)
          [ "${n:-0}" -ge 3 ] || miss="$miss 红集合[$ws] 的符合读数=$n < 3 ⇒ 该臂没跑满 3 趟（坑 558）"
          echo "  红集合[$ws] 符合读数 $n 处" ;;
  esac
done
# E/F 同判据（都 [B2]）⇒ 上面的 [B2] 计数须 ≥6；单独钉一下，防止只跑了一臂
nB2=$(grep -c '符合期望（FAIL 红集合=\[B2\]）' "$O/nc183.log" 2>/dev/null)
[ "${nB2:-0}" -ge 6 ] || miss="$miss [B2] 符合读数=$nB2 < 6 ⇒ E 与 F 各 3 趟没跑齐（两臂同判据，缺臂看不出来就在这儿）"
# ---- ①b #148 的 152-A 加固与 NC184 反向对照（本批唯一的改动；证据不齐＝改了面却没验）----
grep -q '^NC184: OK' "$O/nc184.log" 2>/dev/null \
  || miss="$miss nc184.log 无 NC184: OK（实读：$(grep -a '^NC184: ' "$O/nc184.log" 2>/dev/null | tail -1)）⇒ 精确判据没牙，不许收盘（坑 489）"
# 坑 585：上一版 NC184 的红集合提取件恒为 []（sed 吃掉前缀后又取 awk $2）⇒ 自校读数必须在案才算这腿可信
grep -q '自校通过' "$O/nc184.log" 2>/dev/null \
  || miss="$miss nc184.log 缺「自校通过」⇒ 提取件没拿已知红/绿样本验过，红集合=[] 不可信（坑 585）"
for arm in A B; do
  grep -q "^  $arm 红集合=\[sig152.pump.reloads\]" "$O/nc184.log" 2>/dev/null \
    || miss="$miss $arm 臂红集合不是恰 [sig152.pump.reloads] ⇒ 注入没红或红多了（坑 489）"
done
for leg in Z0 Z; do
  n=$(grep -c 'pass=67 fail=0' "$O/nc184.$leg.passes" 2>/dev/null)
  [ "${n:-0}" = 3 ] || miss="$miss $leg 腿 pass=67 fail=0 的趟数=$n ≠ 3（坑 537/558）"
done
grep -q '^SIG152-SHAPE: OK' "$O/152a.shape.log" 2>/dev/null \
  || miss="$miss 152a.shape.log 无 SIG152-SHAPE: OK ⇒ 加固前后的形态对照没留档"
grep -q 'src/hub/entry/entry.cj' <<<"$(cd "$REPO" && git diff --name-only -- src/hub/entry/entry.cj)" \
  && miss="$miss entry.cj 相对 HEAD 有差异 ⇒ NC184 注入态未清（坑 529 最坏实例）"
[ -f "$O/src184.bak" ] && miss="$miss $O/src184.bak 仍在 ⇒ NC184 未正常收尾（rm 在判定行之后），先查是谁中断的"
# ---- ② 注入态已还原（三条独立链：NC 腿自己的 cmp+git、本腿对 HEAD 的 diff、备份目录已删）----
( cd "$REPO" && git diff --quiet -- $SRC3 ) || miss="$miss 三件相对 HEAD 有差异 ⇒ NC183 的注入态没清（坑 529），本批不许记绿"
[ -d "$O/src183.bak" ] && miss="$miss $O/src183.bak 仍在 ⇒ NC183 未正常收尾（trap 没跑到），先查是谁中断的"
grep -q '还原已自证' "$O/nc183.log" 2>/dev/null || miss="$miss nc183.log 里找不到「还原已自证」⇒ 臂间还原腿没执行"
# ---- 182A 的登记仍在位（本批只加固 152-A；批 179 的产物是判据坐标系，掉了一样是假绿）----
[ -f "$S/t_fqn182.cj" ] || miss="$miss t_fqn182.cj 不在树里"
[ "$(grep -c 'tFqn182()' "$S/main.cj")" = 2 ] || miss="$miss main.cj 182A 登记不成套（须 2：VERIFY_ONLY 分支 + 全量面表）"
# ---- 坑 581：快照自洽闸（登记表 ↔ 面件双向）。工作区一份、HEAD 一份：
#      后者专门用来复现/否认"从上一次快照复原即编译失败"那种形态（ccb56cf 实测中过）。----
if [ -f "$G/facecheck.sh" ]; then
  bash "$G/facecheck.sh" /home/zen/MiaoMeng >/dev/null 2>&1 \
    && echo "  facecheck：现场 verify/src 自洽（工作区）" \
    || miss="$miss facecheck 对工作区不过 ⇒ 台架上的 verify 工程本身不自洽，先修现场"
  # 快照仓的 HEAD 才是"复原即编译失败"的当事件（mm-workspace），别拿开发仓 HEAD 顶替
  bash "$G/facecheck.sh" /home/zen/mm-workspace HEAD >/dev/null 2>&1 \
    && echo "  facecheck：上次快照 HEAD=$(git -C /home/zen/mm-workspace rev-parse --short HEAD) 自洽" \
    || miss="$miss facecheck 对快照 HEAD 不过 ⇒ 从那次快照复原的 verify 工程编译不过（坑 581）"
else
  miss="$miss 缺 $G/facecheck.sh（坑 581 的处置件不在位）"
fi
# ---- 台架件与注入件须已入仓且与台架逐字节一致（坑 542）----
for f in nc183.sh inj183.py facecheck.sh; do
  [ -f "$REPO/tools/refactor-gate/gate/$f" ] || miss="$miss 仓内缺 gate/$f（批 180 未入库）"
  cmp -s "$G/$f" "$REPO/tools/refactor-gate/gate/$f" || miss="$miss 台架 $f 与仓内件不一致（坑 542）"
done
# ---- 记录件：§六 的改判须落进仓内件（坑 559/561），否则期望红集合没有出处 ----
grep -q 'mutsumi.schema.structure.OptVal<' "$REC/FQN-VECTORS-70.md" 2>/dev/null \
  || miss="$miss FQN-VECTORS-70.md 缺改名目标名对照表"
# ---- 坑 541：facts 重采要写 records ----
for f in "$REC/facts.full.json" "$REC/mas_cut.json" "$REC/bound.json"; do
  run "test -w $f" || miss="$miss $f zen 侧不可写（坑 541）"
done
if [ -n "$miss" ]; then
  echo "STEP183 ABORT：前置未就绪 ⇒$miss"
  echo "  未执行任何判据，不得记绿（坑 499）"
  exit 1
fi
echo "  前置自证通过（六臂读数/还原三链/面与登记/快照自洽/台架一致/记录件/可写）"

build(){   # build <工程目录> <日志名>
  local n
  n=$(run "cd $1 && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' > $O/$2; grep -c 'cjpm build success' $O/$2")
  [ "$n" = 1 ] || { echo "BUILD-FAIL（success 标记数=$n，须恰为 1，坑 469；全文 $O/$2）"
                    grep -E 'error|ERROR|Killed|No space' "$O/$2" | tail -6 | sed 's/^/    /'
                    return 1; }
  echo "  构建 OK（$1）"
}

smoke(){   # smoke <面号> <期望条数>
  local tag=$1 want=$2 out p f
  out=$(run "cd /home/zen/MiaoMeng/verify && VERIFY_ONLY=$tag timeout 900 ./target/release/bin/main" 2>&1)
  p=$(echo "$out" | grep -oP '^pass=\K[0-9]+' | tail -1)
  f=$(echo "$out" | grep -oP 'fail=\K[0-9]+' | tail -1)
  echo "  ${tag} pass=$p fail=$f"
  echo "$out" | grep '^FAIL' | head -20 | sed 's/^/    /'
  [ "$p" = "$want" ] && [ "$f" = 0 ] && echo "$out" | grep -q '^RESULT: PASS' \
    && { echo "  ⇒ 冒烟符合期望（$want 条）"; return 0; }
  echo "  ⇒ 不符（期望 pass=$want fail=0 且 RESULT: PASS，坑 537）"; return 1
}

echo "== 1) 构建（本批不改 src；NC183 已把三件还原并自证 ⇒ 这里重建等于把树态再钉一遍）=="
build "$REPO" step183-build-core.log || { echo "STEP183 ABORT 主工程构建不过"; exit 1; }
build /home/zen/MiaoMeng/verify step183-build-verify.log || { echo "STEP183 ABORT verify 构建不过"; exit 1; }

echo "== 2) 182A 冒烟 ×3（干净树态，作为本批台账读数；NC183 的基线/Z 腿是它自己的坐标系）=="
for k in 1 2 3; do
  echo "  — 第 $k 趟"
  smoke 182A "$WANT182" || { echo "STEP183 ABORT 182A 第 $k 趟不达期望"; exit 1; }
done

echo "== 3) facts 重采 + 不退化比对（起点＝HEAD 即批 179 收盘件，坑 549）=="
git -C "$REPO" show HEAD:tools/refactor-gate/records/facts.full.json > "$O/facts.prev183.json" \
  || { echo "STEP183 ABORT：取不到 HEAD 的 facts.full.json ⇒ 没有上一批收盘态可比（坑 549）"; exit 1; }
run "cd $REC && python3 ../gate/gate.py --root ../../.. > facts.full.json" \
  || { echo "  ⇒ facts 重采失败，覆盖读数不可信（坑 499）"; exit 1; }
cp -p "$REC/facts.full.json" "$O/facts.183.json"
python3 - "$O/facts.prev183.json" "$REC/facts.full.json" <<'PY' || { echo "STEP183 ABORT：不退化比对不符"; exit 1; }
import json, sys
prev = json.load(open(sys.argv[1])); now = json.load(open(sys.argv[2]))
for k in ("files", "packages", "pkg_edges"):
    assert prev[k] == now[k], "静态图字段 %s 变了：%s → %s ⇒ 本批只加 NC 腿，不许动 src/图" % (k, prev[k], now[k])
dp = [p for p in set(prev["pkg_module"]) | set(now["pkg_module"]) if prev["pkg_module"].get(p) != now["pkg_module"].get(p)]
assert not dp, "包归属差异 %d 条（%s）⇒ modules.map 被顺手改了" % (len(dp), dp[:6])
pv = prev.get("boundary_violations"); nv = now.get("boundary_violations")
if pv is not None or nv is not None:
    assert sorted(map(str, pv or [])) == sorted(map(str, nv or [])), \
        "越界边集合变了（%d → %d 条）⇒ 本批不该动它" % (len(pv or []), len(nv or []))
print("  不退化自证：files=%d pkgs=%d edges=%s 归属差异=%d 越界=%d 条（与 HEAD 收盘件逐项相等）"
      % (now["files"], now["packages"], now["pkg_edges"], len(dp), len(nv or [])))
# 覆盖只增不减 + 9 处站点逐字不变：批 180 没加面，所以这两条应当**完全相等**而非"增加"
cp_, cn_ = prev["fqn_vector_verify_coverage"], now["fqn_vector_verify_coverage"]
for key in ("JsonNull", "RawJson", "OptVal", "OrderedMap", "netip.Prefix", "netip.Addr"):
    assert cn_[key]["files"] == cp_[key]["files"], \
        "%s 覆盖件数 %d → %d：本批不加面也不改 src，动了就是尺子或树被人顺手改（坑 549）" % (
        key, cp_[key]["files"], cn_[key]["files"])
sp, sn = prev["fqn_reflection_sites"], now["fqn_reflection_sites"]
assert len(sn) == 9, "FQN 反射站点数=%d ≠ 台账的 9 处 ⇒ 先重跑分档再谈本腿" % len(sn)
assert sp == sn, "站点清单漂了（src 不该动）：\n    +%s\n    -%s" % (
    sorted(set(sn) - set(sp)), sorted(set(sp) - set(sn)))
print("  ⇒ 坐标系自证：六类覆盖逐字相等，9 处站点逐字不变")
PY

echo "== 4) 静态门禁 facts + g1/g2/g3（口径：越界只降不升、锁站点不得增加）=="
bash "$G/run_gate.sh" facts 183 2>&1 | tail -3
bash "$G/run_gate.sh" check g1,g2,g3 2>&1 | tail -14

echo "== 5) 归档上一批 g0 读数（按实测 pass 数命名，绝不覆盖，坑 528）=="
for f in g0.log g0_r1.log g0_r2.log g0_r3.log g0_build.log; do
  [ -f "$O/$f" ] || continue
  n=$(grep -oE 'pass=[0-9]+' "$O/$f" | tail -1 | cut -d= -f2)
  tgt="${O}/${f%.log}.${n:-nonum}.log"
  [ "$tgt" = "$O/$f" ] && continue
  if [ -e "$tgt" ]; then echo "  SKIP $f -> $(basename "$tgt")（归档已存在）"
  else cp -p "$O/$f" "$tgt"; echo "  归档 $f -> $(basename "$tgt")"; fi
done

echo "== 6) 全量三轮（期望 pass=$WANT_FULL/轮）=="
bash "$G/run_gate.sh" g0 2>&1 | tail -8
grep -E '^round' "$O/g0.log" | tail -3
bad=$(grep -cE "^round[0-9]+ rc=0 exc=0 pass=$WANT_FULL fail=0" "$O/g0.log")

chown zen:zen "$O/g0"*.log "$O/step183"*.log "$O/facts.183.json" "$O/facts.prev183.json" 2>/dev/null
chown zen:zen "$REC/facts.full.json" 2>/dev/null
echo "STEP183: $([ "$bad" = 3 ] && echo OK || echo NEEDS-LOOK)"
echo done
