#!/bin/bash
# 批 174 + 批 175 合并入树后的验证链（第一刀 #109/#114 provider 关旧 + 第二刀 #117① /logs 摘订阅）。
# 命名按「批号 + 内容」（坑 530）；NC 腿已在 nc178.sh / nc179.sh 各自跑完，本腿只认它们的 OK 读数，
# 不在这里重跑（重跑等于把两批的注入态再拉回来一次，坑 435 同族风险）。
# 顺序「便宜先、贵后」：等待门 → 树形态自证 → NC 读数归档自证 → 构建 → 冒烟×3 → 静态门禁 → 全量三轮。
# 纪律：坑 435 不与套跑/NC 并发（开头等）；坑 468/475 构建与跑测一律 zen；坑 469 只认 cjpm build success 恰 1；
#      坑 499 前置没做齐不许记绿；坑 528 归档按实测 pass 数命名、绝不覆盖；坑 537 冒烟 pass 读数须恰等设计数；
#      坑 541 开工前逐件验 zen 可写；坑 542 任何"改了没变"先验到场再疑改法。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
K=/home/zen/MiaoMeng/miaomeng/src
S=/home/zen/MiaoMeng/verify/src
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
WANT178=${WANT178:-17}     # 批 174 面（t_provclose178）
WANT179=${WANT179:-8}      # 批 175 面（t_logs179）：绿路径执行 8 条，else 兜底站点不计
WANT_FULL=${WANT_FULL:-15495}   # 15470(批173 收盘实测档) + 17 + 8
PRE=$O/main179.pre.cj      # reg179 登记前的 main.cj（即 .179bak）
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
run "true" >/dev/null 2>&1 || { echo "FATAL runuser -u zen 通道不通（坑 529）"; exit 1; }
exec 9>/tmp/step179.lock
flock -n 9 || { echo "FATAL 已有另一条 step179 持锁 ⇒ 坑 435 不许并发"; exit 1; }

echo "== 0) 等待 NC / 套跑 / 性能腿退出（坑 435；匹配式不含本腿名，否则自指永真）=="
while pgrep -f 'run_gate\.sh g0$' >/dev/null || pgrep -f 'nc17[0-9]\.sh$' >/dev/null \
   || pgrep -f 'step(1_|2)[a-z0-9]*\.sh$' >/dev/null; do sleep 15; done
echo "  前序已退出 $(date +%T)"

miss=""
# 树形态：两刀的改法都必须到场（缺一即"落盘没生效"，坑 542）
[ "$(grep -c '    } finally {' $K/hub/route/route.cj)" = 1 ] || miss="$miss route.cj(finally 站点≠1)"
[ "$(grep -c '    log.UnSubscribe(sub)' $K/hub/route/route.cj)" = 1 ] || miss="$miss route.cj(UnSubscribe 站点≠1)"
[ "$(grep -c 'public func SubscriberCount' $K/common/observable/observable.cj)" = 1 ] || miss="$miss observable.cj 探针"
[ "$(grep -c 'public func SubscriberCount' $K/log/log.cj)" = 1 ] || miss="$miss log.cj 探针"
[ "$(grep -c 'public func Retained' $K/common/observable/observable.cj)" = 1 ] || miss="$miss Iterable.Retained"
[ -f "$S/t_logs179.cj" ] || miss="$miss t_logs179.cj 未入树"
[ -f "$S/t_provclose178.cj" ] || miss="$miss t_provclose178.cj 未入树"
[ "$(grep -c 'tLogs179()' $S/main.cj)" = 2 ] || miss="$miss main.cj 179A 登记不成套(须 2：分支+全量)"
[ "$(grep -c 'tProvClose178()' $S/main.cj)" = 2 ] || miss="$miss main.cj 178A 登记不成套(须 2)"
grep -q 'func (this Executor) closeStale\|closeStale(' $K/hub/executor/executor.cj || miss="$miss executor.cj closeStale 不在场"
# NC 腿必须已出 OK（不重跑、但也不许凭空记绿，坑 499）
grep -q '^NC178: OK' "$O/nc178d.log" 2>/dev/null || miss="$miss nc178d.log 无 NC178 OK 读数"
grep -q '^NC179: OK' "$O/nc179a.log" 2>/dev/null || miss="$miss nc179a.log 无 NC179 OK 读数"
# 坑 541：本腿只读+构建，但 g0/归档要写 $O ⇒ 顺手验在树件仍归 zen（后续腿若要注入才不会被属主卡）
for f in "$K/hub/route/route.cj" "$K/common/observable/observable.cj" "$K/log/log.cj" "$S/main.cj"; do
  run "test -w $f" || miss="$miss $f zen 侧不可写(坑 541)"
done
if [ -n "$miss" ]; then
  echo "ABORT：前置未就绪 ⇒$miss"; echo "  未执行任何判据，不得记绿（坑 499）"; exit 1
fi
echo "  树形态与 NC 读数自证通过"

cp -p "$S/main.cj.179bak" "$PRE" 2>/dev/null || { echo "ABORT 登记参照件 .179bak 缺失，无法验 superset"; exit 1; }
run "python3 $G/superset.py $PRE $S/main.cj" || { echo "ABORT 登记丢了既有面（superset 不过）"; exit 1; }
echo "  superset：179A 登记后既有面零丢失"

build(){
  local n
  n=$(run "cd /home/zen/MiaoMeng/verify && cjpm build" 2>&1 | tee "$O/step179-build.log" \
      | sed -e 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
  [ "$n" = 1 ] || { echo "BUILD-FAIL（success 标记数=$n，坑 469）"
                    sed -e 's/\x1b\[[0-9;]*m//g' "$O/step179-build.log" | grep -A6 'error:' | head -40
                    return 1; }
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

echo "== 1) 构建 =="
build || { echo "ABORT 入树后构建不过"; exit 1; }

echo "== 2) 两条面各冒烟 ×3 =="
for k in 1 2 3; do
  echo "  — 第 $k 趟"
  smoke 178A "$WANT178" || { echo "ABORT 178A 第 $k 趟不达期望"; exit 1; }
  smoke 179A "$WANT179" || { echo "ABORT 179A 第 $k 趟不达期望"; exit 1; }
done

echo "== 3) 静态门禁 facts + g1/g2/g3（本两刀是泄漏修复，口径＝G1 锁站点不得增加）=="
bash "$G/run_gate.sh" facts 179 2>&1 | tail -3
bash "$G/run_gate.sh" check g1,g2,g3 2>&1 | tail -14

echo "== 4) 归档上一批 g0 读数（按实测 pass 数命名，绝不覆盖，坑 528）=="
for f in g0.log g0_r1.log g0_r2.log g0_r3.log g0_build.log; do
  [ -f "$O/$f" ] || continue
  n=$(grep -oE 'pass=[0-9]+' "$O/$f" | tail -1 | cut -d= -f2)
  tgt="${O}/${f%.log}.${n:-nonum}.log"
  [ "$tgt" = "$O/$f" ] && continue
  if [ -e "$tgt" ]; then echo "  SKIP $f -> $(basename "$tgt")（归档已存在）"
  else cp -p "$O/$f" "$tgt"; echo "  归档 $f -> $(basename "$tgt")"; fi
done

echo "== 5) 全量三轮（期望 pass=$WANT_FULL/轮）=="
bash "$G/run_gate.sh" g0 2>&1 | tail -8
grep -E '^round' "$O/g0.log" | tail -3
bad=$(grep -cE "^round[0-9]+ rc=0 exc=0 pass=$WANT_FULL fail=0" "$O/g0.log")

chown zen:zen "$O/g0"*.log "$O/step179"*.log "$O/facts.179.json" 2>/dev/null
echo "STEP179: $([ "$bad" = 3 ] && echo OK || echo NEEDS-LOOK)"
echo done
