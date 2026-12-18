#!/bin/bash
# 重构 Step2-⑤ 入树链（任务 #83）：18 处 `toString() == other.toString()` 改 ordinal 整数比较
# + 174 等价性面 + NC174 + 全量三轮。
# 便宜先、贵后：静态对账 → 改写 → 构建 → 冒烟 → NC → 全量。
# 纪律：坑 435 不与套跑/性能腿并发（开头等）；坑 468/475 构建与跑测一律 zen；坑 469 只认
#      `cjpm build success` 恰好 1；坑 489/499 注入不红或从未执行都不得记绿；坑 487 不编辑在跑的 .sh；
#      坑 503 本改写的全部前提是「toString 单射」，ord83.py 不满足就拒绝写盘；
#      性能口径：本腿不产生性能结论，「不退化」仍要等 gperf 同轮 A/B（坑 454/504）。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
K=/home/zen/MiaoMeng/miaomeng
S=/home/zen/MiaoMeng/verify/src
D=/home/zen/cjtmp/stage
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
BAK=$O/step2g.bak
run(){ runuser -u zen -- bash -c "$ENV; $1"; }
# 坑 529 处置：本腿自带 runuser ⇒ 必须 root 启动，非 root 时 run() 只吐
# `runuser: may not be used by non-root users`（无 error 字样），会被下游判据读成假裁决。
if [ "$(id -u)" != 0 ]; then
  echo "FATAL 本脚本内部自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1
fi
run "true" >/dev/null 2>&1 || { echo "FATAL runuser -u zen 通道不通（坑 529）"; exit 1; }

echo "== 等待前序套跑/性能腿/入树链退出（坑 435）=="
while pgrep -f 'run_gate\.sh g0$' >/dev/null || pgrep -f 'nc17[0-9]\.sh$' >/dev/null \
   || pgrep -f 'step2[a-f]\.sh$' >/dev/null || pgrep -f 'gate/(gperf|glog|gload|gctl|gstorm)[.]' >/dev/null; do sleep 15; done
echo "前序已退出 $(date +%T)"

[ -f "$D/t_eneq174.cj" ] || { echo "FATAL 面源码不在 $D/t_eneq174.cj（先跑 ord83.py --gen-face）"; exit 1; }
# main83.cj 必须**临跑现生成**：reg83.py 读的是仓库当前 main.cj。若沿用早前 stage 的那份，
# 而 #82 的 173 登记是在那之后入树的 ⇒ 拷贝 main83.cj 会把 173 面从全量列表里**静默抹掉**
# （面消失、pass 数照旧变小、照样 fail=0 记绿，坑 489/499 的正形）。
python3 "$G/reg83.py" > "$O/step2g-reg.log" 2>&1 || { echo "FATAL reg83.py 拒绝登记"; tail -6 "$O/step2g-reg.log"; exit 1; }
[ -f "$D/main83.cj" ] || { echo "FATAL main83.cj 不在（reg83.py 没写出来）"; exit 1; }

build(){
  local n
  n=$(run "cd /home/zen/MiaoMeng/verify && cjpm build" 2>&1 | tee "$O/step2g-build.log" \
      | sed -e 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
  [ "$n" = 1 ] || {
    echo "BUILD-FAIL（success 标记数=$n，坑 469）"
    sed -e 's/\x1b\[[0-9;]*m//g' "$O/step2g-build.log" | grep -A6 'error:' | head -40
    return 1
  }
}

smoke(){
  local want=$2 out p f
  out=$(run "cd /home/zen/MiaoMeng/verify && VERIFY_ONLY=$1A timeout 600 ./target/release/bin/main" 2>&1)
  p=$(echo "$out" | grep -oP '^pass=\K[0-9]+' | tail -1)
  f=$(echo "$out" | grep -oP 'fail=\K[0-9]+' | tail -1)
  echo "  ${1}A pass=$p fail=$f"
  echo "$out" | grep '^FAIL' | head -20 | sed 's/^/    /'
  [ "$p" = "$want" ] && [ "$f" = 0 ] && echo "$out" | grep -q '^RESULT: PASS' && { echo "  ⇒ 冒烟符合期望"; return 0; }
  echo "  ⇒ 不符（期望 pass=$want fail=0 且 PASS）"
  return 1
}

# 断言条数由 ord83.py 从成员表算出（与面源码同源），绝不手填；必须在 --apply 之前取，
# 因为改写后 toString-eq 站点归零、plan 变空 ⇒ --count 会返回 0，那 0 不是断言数而是「已改写过」的信号。
FACE=$(python3 "$G/ord83.py" --count)
case "$FACE" in ''|0) echo "FATAL --count 得到 '$FACE' ⇒ 要么改写已入树（本链只该跑一次），要么站点解析失败；不许带着 0 往下跑"; exit 1;; esac
echo "本面每轮断言条数 = $FACE（成员表推导，非手填）"

PREV=$(grep -hoP '^pass=\K[0-9]+' "$O"/g0_r3*.log 2>/dev/null | tail -1)
[ -n "$PREV" ] || { echo "FATAL 提不到上一批全量 pass（out/g0_r3*.log）⇒ 不许拿记忆里的基线（AGENTS 口径）"; exit 1; }
EXPECT=$((PREV + FACE))
echo "全量预期 pass=$EXPECT/轮 = 上批 $PREV + 面 $FACE"

mkdir -p "$BAK" && cp -p "$S/main.cj" "$BAK/main.cj" || { echo "FATAL 备份失败"; exit 1; }
chown -R zen:zen "$BAK"
rollback(){ python3 "$G/ord83.py" --restore >/dev/null 2>&1; run "cp -p $BAK/main.cj $S/main.cj"; chown zen:zen "$S/main.cj"; }

echo "== 1) 改写 + 静态对账（ord83.py --apply：单射性不合格会直接拒绝写盘）=="
python3 "$G/ord83.py" --apply > "$O/step2g-apply.log" 2>&1 || { echo "FATAL ord83.py --apply 拒绝/失败"; tail -12 "$O/step2g-apply.log" | sed 's/^/  /'; exit 1; }
grep -E '写入|枚举站点' "$O/step2g-apply.log" | tail -4 | sed 's/^/  /'
chown -R zen:zen "$D/ord83.bak"
RES=$(grep -rc 'toString() == other.toString()' "$K/src" 2>/dev/null | grep -v ':0$' | wc -l)
NORD=$(grep -rc 'public func ordinal(): Int64' "$K/src" 2>/dev/null | grep -v ':0$' | awk -F: '{s+=$2} END{print s+0}')
echo "  残留 toString-eq 文件数=$RES（应为 0）  ordinal 定义数=$NORD（应为 18）"
if [ "$RES" != 0 ] || [ "$NORD" != 18 ]; then
  echo "ABORT 改写对账不过 ⇒ 回滚，不带半成品进构建"
  rollback; exit 1
fi

echo "== 2) 入树（174 面 + main.cj 双登记成套）=="
cp -p "$D/t_eneq174.cj" "$S/t_eneq174.cj" || { echo "FATAL 拷面失败"; rollback; exit 1; }
cp -p "$D/main83.cj" "$S/main.cj" || { echo "FATAL 拷 main 失败"; rollback; exit 1; }
chown zen:zen "$S/t_eneq174.cj" "$S/main.cj"
echo "  tEnumEq174() 登记点=$(grep -c 'tEnumEq174()' "$S/main.cj")（应为 2：单跑分支 + 全量列表）"
# 覆盖式拷贝最阴的失败：**少**了别的面。拿备份逐条比对全量调用行与 VERIFY_ONLY 分支，
# 新集必须是旧集的超集（判据本身写成独立文件，别嵌 heredoc——坏掉的判据会被当成通过）。
run "python3 $G/superset.py $BAK/main.cj $S/main.cj" || { echo "ABORT 登记丢了面 ⇒ 回滚"; rollback; exit 1; }


echo "== 3) 构建 =="
build || { echo "ABORT 入树后构建不过 ⇒ 回滚"; rollback; exit 1; }

echo "== 4) 冒烟 ×3（174A 期望 $FACE 条）=="
for k in 1 2 3; do
  echo "  — 第 $k 趟"
  smoke 174 "$FACE" || { echo "ABORT 174A 冒烟不达期望（第 $k 趟）⇒ 回滚"; rollback; exit 1; }
done

echo "== 5) NC174（A/B 必须变红、C 必须编译失败、还原必须变绿）=="
WANT=$FACE bash "$G/nc174.sh" > "$O/nc174.log" 2>&1; r=$?
grep -E '^== |^  [ABC]：|^  基线|^  ⇒|NC174:' "$O/nc174.log" | head -30
[ "$r" = 0 ] || { echo "  ⇒ NC174 rc=$r ⇒ 面没有牙，174 的绿不作数"; }

echo "== 6) 入树后全量三轮（预期 pass=$EXPECT/轮）=="
bash "$G/run_gate.sh" g0 2>&1 | tail -6

echo "STEP2G: $([ "$r" = 0 ] && echo OK || echo NEEDS-LOOK)"
chown zen:zen "$O/step2g"*.log "$O/nc174.log" "$O/g0"*.log 2>/dev/null
echo done
