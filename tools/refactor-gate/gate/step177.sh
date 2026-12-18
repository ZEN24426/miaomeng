#!/bin/bash
# 批 173 入树链（任务 #95 定案的一刀）：log.cj 的 padTo 改「零装箱」+ 177A 逐字节等价面 + NC177 + 全量。
# 命名按「批号 + 内容」（坑 530：新建腿别用顺位字母，批 172 就是撞了 step2e.sh 才立的坑）。
# 顺序「便宜先、贵后」：前置自证 → 冒烟×3 → NC（这一刀改的是每条日志都要走的路径，NC 不红＝面没牙）
#   → 静态门禁 g1/g2/g3（纯优化不该动锁计数，G1 必须零增减）→ 全量三轮。
# 纪律：坑 435 不与套跑/性能腿并发（开头等）；坑 468/475 构建与跑测一律 zen；坑 469 只认 cjpm build success；
#      坑 489/499 注入不红或前置没做齐都不许记绿；坑 487 不编辑在跑的 .sh；
#      坑 529 本腿自带 runuser ⇒ root 闸 + run 通道自检；坑 528 归档名按实测 pass 数生成、绝不覆盖。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
K=/home/zen/MiaoMeng/miaomeng/src
S=/home/zen/MiaoMeng/verify/src
D=/home/zen/cjtmp/stage
PRE=/tmp/main177.pre.cj
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
WANT_FACE=${WANT_FACE:-228}
WANT_FULL=${WANT_FULL:-15470}
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

if [ "$(id -u)" != 0 ]; then
  echo "FATAL 本脚本内部自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1
fi
run "true" >/dev/null 2>&1 || { echo "FATAL runuser -u zen 通道不通（坑 529）"; exit 1; }
# 单实例守卫用 flock，不用 pgrep 自数：`$(pgrep …)` 的 command-substitution fork 与脚本本体 cmdline 相同，
# 会把"自己"数成两个（本腿 15:12 就是这么 ABORT 的）。flock 由内核判互斥，无自指问题。
exec 9>/tmp/step177.lock
flock -n 9 || { echo "FATAL 已有另一条 step177 持有 /tmp/step177.lock ⇒ 坑 435 不许并发"; exit 1; }

miss=""
[ -f "$D/log177.cj" ] || miss="$D log177.cj(改法件缺失)"
[ -f "$S/t_logts177.cj" ] || miss="$S t_logts177.cj(面件缺失)"
[ -f "$D/main177.cj" ] || miss="$D main177.cj(登记件缺失)"
[ -f "$G/nc177.sh" ] || miss="$G nc177.sh(NC 腿缺失)"
[ -f "$G/inj177.py" ] || miss="$G inj177.py(注入器缺失)"
[ -f "$G/superset.py" ] || miss="$G superset.py(登记校验缺失)"
[ -f "$PRE" ] || miss="$PRE(登记前的 main.cj 参照缺失)"
[ -f "$G/run_gate.sh" ] || miss="$G run_gate.sh(门禁编排缺失)"
if [ -n "$miss" ]; then
  echo "ABORT：前置件缺失 ⇒$miss"; echo "  未执行任何判据，不得记绿（坑 499）"; exit 1
fi

echo "== 等待前序套跑/性能腿/NC 退出（坑 435）=="
# ⚠ 匹配式里不能出现本腿自己的名字：`step177\.sh$` 会匹配到脚本自身 ⇒ 等待循环永真（坑 487 同族的自指）。
while pgrep -f 'run_gate\.sh g0$' >/dev/null || pgrep -f 'nc17[0-9]\.sh$' >/dev/null \
   || pgrep -f 'step(1_|2)[a-z0-9]*\.sh$' >/dev/null \
   || pgrep -f 'gate/(gperf|glog|gload|gctl|gstorm)[.]' >/dev/null; do sleep 15; done
echo "前序已退出 $(date +%T)"

echo "== 0) 归档上一批的 g0 读数（按实测 pass 数命名，绝不覆盖已有档，坑 528）=="
for f in g0.log g0_r1.log g0_r2.log g0_r3.log g0_build.log; do
  [ -f "$O/$f" ] || continue
  n=$(grep -oE 'pass=[0-9]+' "$O/$f" | tail -1 | cut -d= -f2)
  tgt="${O}/${f%.log}.${n:-nonum}.log"
  [ "$tgt" = "$O/$f" ] && continue
  if [ -e "$tgt" ]; then echo "  SKIP $f -> $(basename "$tgt")（归档已存在，不覆盖）"
  else cp -p "$O/$f" "$tgt"; echo "  归档 $f -> $(basename "$tgt")"; fi
done

echo "== 1) 树形态自证（改法在树里、登记成套、没丢既有面）=="
cmp -s "$D/log177.cj" "$K/log/log.cj" || { echo "ABORT 树内 log.cj 与 stage/log177.cj 不同 ⇒ 落盘没生效"; exit 1; }
echo "  log.cj == stage/log177.cj（逐字节）"
[ "$(grep -c 'var digits: Int64 = 1' "$K/log/log.cj")" = 1 ] || { echo "ABORT 零装箱形态不对（期望 1 处）"; exit 1; }
grep -qF 'let s = v.toString()' "$K/log/log.cj" && { echo "ABORT 旧装箱写法仍在 padTo 里"; exit 1; }
run "python3 $G/superset.py $PRE $S/main.cj" || { echo "ABORT 登记丢了既有面"; exit 1; }

build(){
  local n
  n=$(run "cd /home/zen/MiaoMeng/verify && cjpm build" 2>&1 | tee "$O/step177-build.log" \
      | sed -e 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
  [ "$n" = 1 ] || {
    echo "BUILD-FAIL（success 标记数=$n，坑 469）"
    sed -e 's/\x1b\[[0-9;]*m//g' "$O/step177-build.log" | grep -A6 'error:' | head -40
    return 1
  }
}

smoke(){
  local want=$1 out p f
  out=$(run "cd /home/zen/MiaoMeng/verify && VERIFY_ONLY=177A timeout 600 ./target/release/bin/main" 2>&1)
  p=$(echo "$out" | grep -oP '^pass=\K[0-9]+' | tail -1)
  f=$(echo "$out" | grep -oP 'fail=\K[0-9]+' | tail -1)
  echo "  177A pass=$p fail=$f"
  echo "$out" | grep '^FAIL' | head -20 | sed 's/^/    /'
  [ "$p" = "$want" ] && [ "$f" = 0 ] && echo "$out" | grep -q '^RESULT: PASS' && { echo "  ⇒ 冒烟符合期望"; return 0; }
  echo "  ⇒ 不符（期望 pass=$want fail=0 且 PASS）"
  return 1
}

echo "== 2) 构建 =="
build || { echo "ABORT 入树后构建不过"; exit 1; }

echo "== 3) 冒烟 ×3（177A 期望 $WANT_FACE 条）=="
for k in 1 2 3; do
  echo "  — 第 $k 趟"
  smoke "$WANT_FACE" || { echo "ABORT 177A 冒烟不达期望（第 $k 趟）"; exit 1; }
done

echo "== 4) NC177（三条注入必须变红）=="
bash "$G/nc177.sh" > "$O/nc177.log" 2>&1; r=$?
grep -E '^== NC|pass=|^    FAIL|NC177:|FATAL' "$O/nc177.log" | head -40
[ "$r" = 0 ] || echo "  ⇒ NC177 rc=$r"

echo "== 5) 静态门禁（纯优化：G1 .lock() 必须零增减，G2/G3 不得变化）=="
bash "$G/run_gate.sh" facts 177 2>&1 | tail -3
bash "$G/run_gate.sh" check g1,g2,g3 2>&1 | tail -12

echo "== 6) 入树后全量三轮（期望 pass=$WANT_FULL/轮 = 15242 + $WANT_FACE(177 批 #95)）=="
bash "$G/run_gate.sh" g0 2>&1 | tail -8
grep -E '^round' "$O/g0.log" | tail -3
bad=$(grep -cE '^round[0-9]+ rc=0 exc=0 pass='"$WANT_FULL"' fail=0' "$O/g0.log")

echo "STEP177: $([ "$r" = 0 ] && [ "$bad" = 3 ] && echo OK || echo NEEDS-LOOK)"
chown zen:zen "$O/g0"*.log "$O/step177"*.log "$O/nc177"*.log "$O/facts.177.json" 2>/dev/null
echo done
