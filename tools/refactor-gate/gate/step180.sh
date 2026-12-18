#!/bin/bash
# 批 177 入树后的验证链：#123 接缝边 1/2/4（契约下沉 + 常量归位）+ #107 结转（三处注释勘误 + 180A 哨兵面）。
# 命名按「面号 + 内容」（坑 530）：本批是批 177，但面号取 180（180A），链日志就叫 step180*.log，
# 免得和批 173 的 step177*.log 撞进同一条 glob（import.sh 里两条 glob 各指一批，混了就分不清现值）。
# NC180 腿已由 nc180.sh 自己跑完，本腿只认它的 OK 读数、不重跑（重跑等于再拉一次注入态，坑 435 同族）。
# 顺序「便宜先、贵后」：等待门 → 树形态自证 → 构建 → 冒烟×3 → 割复算自证 → 静态门禁 → 归档 → 全量三轮。
# 为什么割复算排在冒烟后、全量前：它是本批的**主证**（"割 4→1"全靠这份重采件），一旦前置不成立就该在
# 最贵的一条腿之前停下；而它必须在 NC 还原干净之后跑，否则注入态会进证据件（坑 542 同族）。
# 纪律：坑 435 不与 NC/套跑并发（开头等）；坑 468/475 构建与跑测一律 zen；坑 469 只认 cjpm build success 恰 1；
#      坑 489 割复算必须咬出"只剩 smux"，光看条数不够；坑 499 前置不齐不许记绿；坑 528 归档按实测数命名；
#      坑 537 冒烟 pass 读数须恰等绿路径判据数（6）；坑 541 逐件验 zen 可写；坑 549 现值件与起点件 facts.cut4base.json
#      必须同 map 同源，否则"4→1"分不清是代码效应还是尺子效应；坑 559 运行期结论必须在仓内留可复跑探针件。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
REPO=/home/zen/MiaoMeng/miaomeng
K=$REPO/src
S=/home/zen/MiaoMeng/verify/src
REC=$REPO/tools/refactor-gate/records
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
WANT180=${WANT180:-6}            # 180A 绿路径判据数（A/B/C/D/E/F，另有 3 处超时兜底不计）
WANT_FULL=${WANT_FULL:-15501}    # 15495（批 174+175 收盘实测档，见 g0.15495.log）+ 180A 面 6
WANT_CUT=${WANT_CUT:-1}          # A 版接缝做完边 1/2/4 后，最小割应只剩 transport.smux→adapter.inbound
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
run "true" >/dev/null 2>&1 || { echo "FATAL runuser -u zen 通道不通（坑 529）"; exit 1; }
exec 9>/tmp/step180.lock
flock -n 9 || { echo "FATAL 已有另一条 step180 持锁 ⇒ 坑 435 不许并发"; exit 1; }

echo "== 0) 等待 NC / 套跑 / 性能腿退出（坑 435；匹配式不含本腿名，否则自指永真）=="
while pgrep -f 'run_gate\.sh g0$' >/dev/null || pgrep -f 'nc1[0-9][0-9]\.sh$' >/dev/null \
   || pgrep -f 'step(1_|2)[a-z0-9]*\.sh$' >/dev/null; do sleep 15; done
echo "  前序已退出 $(date +%T)"

miss=""
# ---- 边 1：auth 契约下沉 ----
[ -f "$K/constant/auth.cj" ] || miss="$miss constant/auth.cj 未入树"
grep -q 'public type AuthenticatorT' "$K/constant/auth.cj" 2>/dev/null || miss="$miss constant/auth.cj 缺 public type（包外不可见，本批实测踩过）"
grep -q 'import mihomo.constant.Authenticator' "$K/component/auth/auth.cj" 2>/dev/null || miss="$miss component/auth 未改引契约层"
# ---- 边 2：LimitFallback 下沉 ----
[ -f "$K/constant/limit.cj" ] || miss="$miss constant/limit.cj 未入树"
[ "$(grep -c 'class LimitFallback' "$K/component/ratelimit/limited.cj")" = 0 ] || miss="$miss limited.cj 仍自带 LimitFallback 定义（下沉没落地）"
grep -q 'import mihomo.component.ratelimit' "$K/listener/config/reality.cj" && miss="$miss listener/config/reality.cj 仍引 ratelimit（切边未消）"
# 残留限定名站点必须清零：只允许"实现体消费者"（reality_server / verify 面）继续 import ratelimit
left=$(grep -rlE '(^|[^A-Za-z0-9_.])(rl|rlim)\.LimitFallback' "$K" "$S" 2>/dev/null | tr '\n' ' ')
[ -z "$left" ] || miss="$miss 仍有 rl(Lim).LimitFallback 站点：$left"
# ---- 边 4：超时常量归位 ----
grep -q 'import mihomo.component.dialer' "$K/constant/adapters.cj" && miss="$miss constant/adapters.cj 仍引 dialer（契约反向引数据面）"
grep -q 'public let DefaultTCPTimeout' "$K/constant/adapters.cj" 2>/dev/null || miss="$miss DefaultTCPTimeout 不在契约层"
[ "$(grep -c 'public let DefaultTCPTimeout' "$K/component/dialer/dialer.cj")" = 0 ] || miss="$miss dialer.cj 仍定义 DefaultTCPTimeout（两处定义=两份现值）"
# ---- #107 三处注释勘误 + 哨兵面 ----
grep -q '同线程可重入' "$K/hub/executor/executor.cj" 2>/dev/null || miss="$miss executor.cj 勘误未到场"
grep -q '可重入是真' "$K/rules/provider/provider.cj" 2>/dev/null || miss="$miss provider.cj 勘误未到场"
grep -q 'mux180.cj 实证' "$K/tunnel/tunnel.cj" 2>/dev/null || miss="$miss tunnel.cj 勘误未指向仓内探针"
[ -f "$S/t_mutex180.cj" ] || miss="$miss t_mutex180.cj 未入树"
[ "$(grep -c 'tMutex180()' "$S/main.cj")" = 2 ] || miss="$miss main.cj 180A 登记不成套（须 2：VERIFY_ONLY 分支 + 全量面表）"
[ -f "$REPO/tools/refactor-gate/stage/mux180.cj" ] || miss="$miss stage/mux180.cj 探针不在仓（坑 559）"
# ---- NC180 必须已出 OK（不重跑，但也不许凭空记绿，坑 499）----
grep -q '^NC180: OK' "$O/nc180.log" 2>/dev/null || miss="$miss nc180.log 无 NC180: OK 读数"
# ---- 坑 541：割复算要写 records，重采件要覆盖 ⇒ 逐件验 zen 可写 ----
for f in "$REC/facts.full.json" "$REC/mas_cut.json" "$REC/recut3.json" "$REC/bound.json"; do
  run "test -w $f" || miss="$miss $f zen 侧不可写（坑 541）"
done
if [ -n "$miss" ]; then
  echo "STEP180 ABORT：前置未就绪 ⇒$miss"
  echo "  未执行任何判据，不得记绿（坑 499）"
  exit 1
fi
echo "  树形态与 NC 读数自证通过"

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

echo "== 1) 构建（主工程 + verify；契约下沉动的是 src 的 import，两边都得过）=="
build "$REPO" step180-build-core.log || { echo "STEP180 ABORT 主工程构建不过"; exit 1; }
build /home/zen/MiaoMeng/verify step180-build-verify.log || { echo "STEP180 ABORT verify 构建不过"; exit 1; }

echo "== 2) 180A 冒烟 ×3 =="
for k in 1 2 3; do
  echo "  — 第 $k 趟"
  smoke 180A "$WANT180" || { echo "STEP180 ABORT 180A 第 $k 趟不达期望"; exit 1; }
done

echo "== 3) 割复算自证（本批主证：最小割 $WANT_CUT 条、且只剩 smux）=="
# 重采必须在 NC 还原之后；覆盖 facts.full.json 是设计如此（它就是现值件），起点靠 facts.cut4base.json（同 map、旧代码）
run "cd $REC && python3 ../gate/gate.py --root ../../.. > facts.full.json" \
  || { echo "  ⇒ facts 重采失败，割读数不可信（坑 499）"; exit 1; }
python3 -c "
import json;d=json.load(open('$REC/facts.full.json'))
print('  facts 现值 head=%s branch=%s dirty=%s files=%d pkgs=%d edges=%d'%(d['head'],d['branch'],d['dirty'],d['files'],d['packages'],d['pkg_edges']))"
# 坑 549：现值件必须与"起点件"同 map（包归属逐包一致），否则"4→1"分不清是代码效应还是尺子效应。
# 起点件 = facts.cut4base.json（git archive HEAD 的旧 src + 现 modules.map 采的，475 件/793 边/割 4），
# 它由本仓 records/cut4base.mas_cut.json 逐字节复现过；**不能拿 facts.map8.json 当起点**——那是
# 8 行改判版的 map，与现 map 差 5 条归属，第一版脚本就选错过它（校验直接 FATAL，没让假自证过去）。
python3 - "$REC/facts.cut4base.json" "$REC/facts.full.json" <<'PY' || exit 1
import json,sys
a=json.load(open(sys.argv[1]));b=json.load(open(sys.argv[2]))
ma,mb=a['pkg_module'],b['pkg_module']
diff=[p for p in set(ma)|set(mb) if ma.get(p)!=mb.get(p)]
ea,eb=a['pkg_edges'],b['pkg_edges']
print('  同 map 校验：包 %d/%d，归属差异 %d 条；包级边 %d → %d（接缝消掉的边数应恰等于差值）'%(len(ma),len(mb),len(diff),ea,eb))
if diff: raise SystemExit('FATAL 起点件与现值件 map 不同源 ⇒ 割变化里混了尺子效应（坑 549）')
PY
run "cd $REC && python3 ../gate/mas.py" 2>&1 | tee "$O/mas177.log" | tail -6
run "cd $REC && python3 ../gate/recut3.py" 2>&1 | tee -a "$O/mas177.log" | tail -6
run "cd $REC && python3 ../gate/bound.py --against facts.cut4base.json" 2>&1 | tee -a "$O/mas177.log" | tail -8
cut_ok=$(python3 - "$REC/mas_cut.json" "$WANT_CUT" "$REC/cut4base.mas_cut.json" <<'PY'
import json,sys
d=json.load(open(sys.argv[1]));want=int(sys.argv[2])
cut=d['cut']
base=json.load(open(sys.argv[3]))   # 走 argv：quoted heredoc 里的 $REC 不会被 shell 展开（上一版就栽在这，断言空跑）
print('  最小割条数=%d（期望 %d；起点 %d 条，见 facts.cut4base.json 同 map 旧代码件）'%(len(cut),want,sum(c['n'] for c in base['cut'])))
for c in cut:
    print('    %s → %s  行数=%d  %s'%(c['from'],c['to'],c['n'],c['pairs']))
ok = len(cut)==want and all(p==['mihomo.transport.smux','mihomo.adapter.inbound'] for c in cut for p in c['pairs'])
print('  ⇒ 切边集合与期望%s（剩下必须恰是 smux→adapter.inbound，坑 489）'%('相符' if ok else '不符'))
sys.exit(0 if ok else 1)
PY
)
cut_rc=$?
echo "$cut_ok"
[ "$cut_rc" = 0 ] || echo "  ⇒ 割复算不符：本批接缝未真正消边（不得记绿）"

echo "== 4) 静态门禁 facts + g1/g2/g3（口径：越界边只降不升，锁站点不得增加）=="
bash "$G/run_gate.sh" facts 180 2>&1 | tail -3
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

chown zen:zen "$O/g0"*.log "$O/step180"*.log "$O/mas177.log" "$O/facts.180.json" 2>/dev/null
chown zen:zen "$REC/facts.full.json" "$REC/mas_cut.json" "$REC/recut3.json" "$REC/bound.json" 2>/dev/null
echo "STEP180: $([ "$bad" = 3 ] && [ "$cut_rc" = 0 ] && echo OK || echo NEEDS-LOOK)"
echo done
