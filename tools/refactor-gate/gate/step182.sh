#!/bin/bash
# 批 179 入树链：任务 #70（9 处 FQN 反射向量的 verify 覆盖面 t_fqn182.cj，17 条判据）。
#
# 本批与批 178 的形状差别很大：**一个 src 字节都不改**，只加验证面 + 加记录件。
# 所以主证不是"消边"，而是两件事：
#   ① 覆盖面从"零"到"有牙"（G3 的 #70 WARN 清零：gate.py 的 fqn_vector_verify_coverage.OptVal 从 0 → ≥1）；
#   ② 加了面之后**静态图不许动**（包数/包边/割/越界与批 178 收盘件逐项相等）——
#      这一条看着显然，但它正是"尺子没跟着被测物一起动"的自证（坑 549 同族）：
#      若哪天有人为了抹 WARN 去改 modules.map 或 gate.py，这条就会红。
# 顺序「便宜先、贵后」：等待门 → 前置点名（含 9 处字面量原位锚）→ 构建 → 冒烟×3 →
# facts 重采与不退化比对 → 静态门禁 → 归档 → 全量三轮。
#
# 纪律：坑 435 不与 NC/套跑/性能腿并发（开头等）；坑 468/475 构建与跑测一律 zen；坑 469 只认 cjpm build success 恰 1；
#      坑 499 前置不齐不许记绿；坑 528 归档按实测数命名；坑 537 冒烟 pass 读数须恰等绿路径判据数（17）；
#      坑 541 逐件验 zen 可写；坑 549 起点件取 git HEAD（批 178 收盘态），stamp 不可信、只按内容比；
#      坑 561 判定行必须落 md（NC.md 由 import.sh 生成，本腿只认 out/ 里的 OK 行）；
#      坑 567 顶层 Marshal 有类型快路 ⇒ 载体必须是类字段（本腿验判据串在位，防止有人"简化"成顶层调用）；
#      坑 568 简单名前缀兜底是死代码 ⇒ A1b 那条断言不许删。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
REPO=/home/zen/MiaoMeng/miaomeng
K=$REPO/src
S=/home/zen/MiaoMeng/verify/src
REC=$REPO/tools/refactor-gate/records
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
WANT182=${WANT182:-17}            # 182A 绿路径判据数（A1/A1b/A2-A5 + B1-B6 + C1-C5，无兜底站点）
WANT_FULL=${WANT_FULL:-15526}     # 15509（批 178 收盘实测档，见 g0.15509.log）+ 182A 面 17
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
run "true" >/dev/null 2>&1 || { echo "FATAL runuser -u zen 通道不通（坑 529）"; exit 1; }
exec 9>/tmp/step182.lock
flock -n 9 || { echo "FATAL 已有另一条 step182 持锁 ⇒ 坑 435 不许并发"; exit 1; }

busy(){ pgrep -f "$1" | grep -vx "$$" | grep -q .; }
echo "== 0) 等待 NC / 套跑 / 性能腿 / 其它入树链退出（坑 435/563）=="
nw=0
while busy 'run_gate\.sh g0$' || busy 'nc1[0-9][0-9]\.sh$' || busy 'step[0-9]+[a-z]*\.sh$' || busy 'chain1[0-9][0-9]perf\.sh$'; do
  sleep 15; nw=$((nw + 1))
  [ $((nw % 4)) -eq 0 ] && echo "  仍在等 $((nw * 15))s：占用者 pid=$(pgrep -f 'run_gate\.sh g0$|nc1[0-9][0-9]\.sh$|step[0-9]+[a-z]*\.sh$|chain1[0-9][0-9]perf\.sh$' | grep -vx "$$" | tr '\n' ' ')"
done
echo "  前序已退出 $(date +%T)（等了 $((nw * 15))s）"

miss=""
[ -f "$S/t_fqn182.cj" ] || miss="$miss t_fqn182.cj 未入树"
[ "$(grep -c 'tFqn182()' "$S/main.cj")" = 2 ] || miss="$miss main.cj 182A 登记不成套（须 2：VERIFY_ONLY 分支 + 全量面表）"
# ---- 面内两条"反直觉结论"的锚（删掉它们，本面就退化成"测了序列化"这种没用的覆盖，坑 567/568）----
grep -q '简单名前缀兜底永假' "$S/t_fqn182.cj" 2>/dev/null || miss="$miss A1b 断言不见了（坑 568 的守卫）"
grep -q 'FqnVec182' "$S/t_fqn182.cj" 2>/dev/null || miss="$miss JsonNull/RawJson 的类字段载体缺失 ⇒ 会退回顶层快路假绿（坑 567）"
grep -q 'FqnTwo182' "$S/t_fqn182.cj" 2>/dev/null || miss="$miss B1 的 OptVal 字段载体缺失 ⇒ 顶层 Marshal(OptVal) 走 marshalValue 类实例支，碰不到 :495（坑 567 复现）"
# ---- 面必须**自己引用 FQN 字面量**（§九十一-3 记的尺子缺陷：`gate.py:298-311` 的 S1 哨兵按
#      verify/src/*.cj 里出现过 `\bOptVal\b` **文件名**计数，它测得到"有没有面提到 OptVal"，
#      测不到"有没有判据咬住 mihomo.common.structure.OptVal< 这条字面量" ⇒ 一个纯类型判据的顶层面
#      也能把 #70 的 WARN 抹绿。哨兵不改（尺子中途换不得，坑 549），牙加在本腿前置上。）----
for lit in '"mihomo.common.json.JsonNull"' '"mihomo.common.json.RawJson"' \
           '"mihomo.common.structure.OptVal<"' '"mihomo.common.orderedmap.OrderedMap<"'; do
  grep -qF "$lit" "$S/t_fqn182.cj" 2>/dev/null \
    || miss="$miss 面里没有 ${lit} ⇒ 该向量只是「被提到」而不是「被咬住」（S1 哨兵的弱匹配会假绿）"
done
nlit=$(grep -o '"mihomo\.' "$S/t_fqn182.cj" 2>/dev/null | wc -l)
[ "$nlit" -ge 7 ] || miss="$miss 面内 FQN 字面量出现 $nlit 次（本批实测 7：JsonNull×2/RawJson×2/OptVal×2/OrderedMap×1）⇒ 覆盖面缩水"
grep -q 'omitempty 不生效' "$S/t_fqn182.cj" 2>/dev/null || miss="$miss B6 现行为哨兵不见了（坑 570 的守卫）"
# marshal 侧载体只留 OptVal 字段：类字段挂 omitempty 永不省略（isEmptyValue 末尾 return false），
# 一旦有人把 pfx/om 塞回 FqnBox182，B3/B4 的红就只是这条分歧，测不到 :495/:575 的字面量。
# ⚠ 匹配式必须锚 **tag 形态**而不是裸串：面件头注里正写着"首版把 `pfx,omitempty` / `om,omitempty`
#   塞进载体"这段教训 ⇒ 裸串命中**注释**会把一个干净的面判成 ABORT（下面 nchk 那条注释说的是同一件事，
#   守卫自己却踩了它；2026-12-19 干跑实测）。
grep -qE '@Tag\["(pfx|om),omitempty"\]' "$S/t_fqn182.cj" \
  && miss="$miss 载体上又出现类字段的 omitempty（坑 570）⇒ marshal 载体必须只留 OptVal 字段"
# 判据数锚用 `check("fqn182 ` 而不是裸 `check(`：面件头注里也出现了 "check(" 这个词（讲口径那段），
# 裸计数会把注释算进判据 ⇒ 尺子跟着注释走，正是坑 549 要避免的形状。
nchk=$(grep -c 'check("fqn182 ' "$S/t_fqn182.cj")
[ "$nchk" = "$WANT182" ] || miss="$miss 面内 check 站点数=$nchk ≠ WANT182=$WANT182（头注与判据必须同步）"
# ---- 9 处字面量原位锚（Step 4 改名唯一真相清单，见 records/FQN-VECTORS-70.md 第五节）----
n425=$(grep -c 'if (qn == "mihomo.common.json.JsonNull") {' "$K/common/json/marshal.cj")
n429=$(grep -c 'if (qn == "mihomo.common.json.RawJson") {' "$K/common/json/marshal.cj")
nOptM=$(grep -c 'if (qn.startsWith("mihomo.common.structure.OptVal<")) {' "$K/common/json/marshal.cj")
nOptS=$(grep -c 'if (qn.startsWith("mihomo.common.structure.OptVal<") || qn.startsWith("OptVal<")) {' "$K/common/structure/structure.cj")
nOM=$(grep -c 'if (qn.startsWith("mihomo.common.orderedmap.OrderedMap<") || qn.startsWith("OrderedMap<")) {' "$K/common/structure/structure.cj")
nReg=$(grep -c 'structure.RegisterTextDecoder("mihomo\.common\.netip\.' "$K/config/rawconfig.cj")
echo "  字面量原位：JsonNull=$n425(须2) RawJson=$n429(须1) OptVal/marshal=$nOptM(须2) OptVal/structure=$nOptS(须1) OrderedMap=$nOM(须1) netip FQN 键=$nReg(须2)"
[ "$n425" = 2 ] && [ "$n429" = 1 ] && [ "$nOptM" = 2 ] && [ "$nOptS" = 1 ] && [ "$nOM" = 1 ] && [ "$nReg" = 2 ] \
  || miss="$miss 9 处字面量计数与台账不符 ⇒ 先改 records/FQN-VECTORS-70.md 再谈本腿"
# ---- 记录件在仓（坑 559：结论须留可核件；坑 561：判定行须落 md）----
[ -f "$REC/FQN-VECTORS-70.md" ] || miss="$miss records/FQN-VECTORS-70.md 未入仓"
grep -q 'mutsumi.schema.structure.OptVal<' "$REC/FQN-VECTORS-70.md" 2>/dev/null \
  || miss="$miss FQN-VECTORS-70.md 缺改名目标名对照表（Step 4 就少了清单）"
# ---- NC182 必须已出 OK（不重跑，但也不许凭空记绿，坑 499）----
grep -q '^NC182: OK' "$O/nc182.log" 2>/dev/null || miss="$miss nc182.log 无 NC182: OK 读数"
# ---- 坑 541：facts 重采要写 records ----
for f in "$REC/facts.full.json" "$REC/mas_cut.json" "$REC/bound.json"; do
  run "test -w $f" || miss="$miss $f zen 侧不可写（坑 541）"
done
if [ -n "$miss" ]; then
  echo "STEP182 ABORT：前置未就绪 ⇒$miss"
  echo "  未执行任何判据，不得记绿（坑 499）"
  exit 1
fi
echo "  前置自证通过（面/两条反直觉结论锚/面内 FQN 字面量≥7/9 处原位锚/NC 读数/可写）"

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

echo "== 1) 构建（本批不改 src，但面 import 了 json/structure/config/netip/orderedmap ⇒ 编译即契约）=="
build "$REPO" step182-build-core.log || { echo "STEP182 ABORT 主工程构建不过"; exit 1; }
build /home/zen/MiaoMeng/verify step182-build-verify.log || { echo "STEP182 ABORT verify 构建不过"; exit 1; }

echo "== 2) 182A 冒烟 ×3 =="
for k in 1 2 3; do
  echo "  — 第 $k 趟"
  smoke 182A "$WANT182" || { echo "STEP182 ABORT 182A 第 $k 趟不达期望"; exit 1; }
done

echo "== 3) facts 重采 + 本批主证（覆盖从 0 → ≥1，且静态图不退化）=="
git -C "$REPO" show HEAD:tools/refactor-gate/records/facts.full.json > "$O/facts.prev182.json" \
  || { echo "STEP182 ABORT：取不到 HEAD 的 facts.full.json ⇒ 没有上一批收盘态可比（坑 549）"; exit 1; }
run "cd $REC && python3 ../gate/gate.py --root ../../.. > facts.full.json" \
  || { echo "  ⇒ facts 重采失败，覆盖读数不可信（坑 499）"; exit 1; }
cp -p "$REC/facts.full.json" "$O/facts.182.json"
python3 - "$O/facts.prev182.json" "$REC/facts.full.json" <<'PY' || { echo "STEP182 ABORT：主证不符"; exit 1; }
import json, sys
prev = json.load(open(sys.argv[1])); now = json.load(open(sys.argv[2]))
# ① 不退化：本批只加 verify 面 ⇒ 图必须逐项相等（src 没动，动一下就说明有人顺手改了仓内件）
for k in ("files", "packages", "pkg_edges"):
    assert prev[k] == now[k], "静态图字段 %s 变了：%s → %s ⇒ 本批不许动 src/图（只加面）" % (k, prev[k], now[k])
dp = [p for p in set(prev["pkg_module"]) | set(now["pkg_module"]) if prev["pkg_module"].get(p) != now["pkg_module"].get(p)]
assert not dp, "包归属差异 %d 条（%s）⇒ modules.map 被顺手改了" % (len(dp), dp[:6])
pv = prev.get("boundary_violations"); nv = now.get("boundary_violations")
if pv is not None or nv is not None:
    assert sorted(map(str, pv or [])) == sorted(map(str, nv or [])), \
        "越界边集合变了（%d → %d 条）⇒ 本批不该动它" % (len(pv or []), len(nv or []))
print("  不退化自证：files=%d pkgs=%d edges=%s 归属差异=%d 越界=%d 条（与 HEAD 收盘件逐项相等）"
      % (now["files"], now["packages"], now["pkg_edges"], len(dp), len(nv or [])))
# ② 主证：OptVal 覆盖从 0 到 ≥1，且 9 处站点清单一字不差（它是台账 #112 定档的那 9 行）
cp_, cn_ = prev["fqn_vector_verify_coverage"], now["fqn_vector_verify_coverage"]
print("  覆盖层：OptVal %d → %d 件 %s" % (cp_["OptVal"]["files"], cn_["OptVal"]["files"], cn_["OptVal"]["sample"][:4]))
assert cp_["OptVal"]["files"] == 0, "起点 OptVal 覆盖应为 0（#70 的立项前提），实得 %d" % cp_["OptVal"]["files"]
assert cn_["OptVal"]["files"] >= 1, "新面没被哨兵看见 ⇒ verify/src 路径或正则不对"
for key in ("JsonNull", "RawJson", "OrderedMap", "netip.Prefix", "netip.Addr"):
    assert cn_[key]["files"] >= cp_[key]["files"], "%s 覆盖倒退：%d → %d" % (key, cp_[key]["files"], cn_[key]["files"])
sp, sn = prev["fqn_reflection_sites"], now["fqn_reflection_sites"]
assert len(sn) == 9, "FQN 反射站点数=%d ≠ 台账的 9 处 ⇒ 先重跑分档再谈本腿" % len(sn)
assert sp == sn, "站点清单漂了（src 不该动）：\n    +%s\n    -%s" % (
    sorted(set(sn) - set(sp)), sorted(set(sp) - set(sn)))
print("  ⇒ 主证闭合：OptVal 覆盖 0→%d，其余只增不减，9 处站点逐字不变" % cn_["OptVal"]["files"])
PY

echo "== 4) 静态门禁 facts + g1/g2/g3（口径：越界只降不升、锁站点不得增加）=="
bash "$G/run_gate.sh" facts 182 2>&1 | tail -3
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

chown zen:zen "$O/g0"*.log "$O/step182"*.log "$O/facts.182.json" "$O/facts.prev182.json" 2>/dev/null
chown zen:zen "$REC/facts.full.json" 2>/dev/null
echo "STEP182: $([ "$bad" = 3 ] && echo OK || echo NEEDS-LOOK)"
echo done
