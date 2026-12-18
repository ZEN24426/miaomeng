#!/bin/bash
# 重构 Step2-① 收尾 + Step2-③ 入树链（任务 #79/#81）。串行、独占，绝不与另一条全量并发（坑 435）。
# 顺序：等前序腿退出 → 备份 → 入树（新 170 面 + provider 原子化 + 172 面 + main 登记）→ 构建 →
#       两面冒烟 → NC170 复验 → NC172 → 含新面全量三轮。任一步不达期望就把日志留在盘上并回滚源码。
# 纪律：坑 469 构建成功只认 `cjpm build success` 恰好 1；坑 484 root 属主须交回 zen；
#      坑 489/499 判据不咬或从未执行都不得记绿；坑 487 不编辑正在跑的 .sh。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
K=/home/zen/MiaoMeng/miaomeng/src
S=/home/zen/MiaoMeng/verify/src
D=/home/zen/cjtmp/stage
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
BAK=$O/step2b.bak
run(){ runuser -u zen -- bash -c "$ENV; $1"; }
# 坑 529 处置：本腿自带 runuser ⇒ 必须 root 启动，非 root 时 run() 只吐
# `runuser: may not be used by non-root users`（无 error 字样），会被下游判据读成假裁决。
if [ "$(id -u)" != 0 ]; then
  echo "FATAL 本脚本内部自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1
fi
run "true" >/dev/null 2>&1 || { echo "FATAL runuser -u zen 通道不通（坑 529）"; exit 1; }

echo "== 等待前序套跑/NC 退出（坑 435）=="
while pgrep -f 'run_gate\.sh g0$' >/dev/null || pgrep -f 'nc17[0-9]\.sh$' >/dev/null || pgrep -f 'cand_step2\.sh' >/dev/null; do sleep 10; done
echo "前序已退出 $(date +%T)"

build(){
  local n
  n=$(run "cd /home/zen/MiaoMeng/verify && cjpm build" 2>&1 | tee "$O/step2b-build.log" \
      | sed -e 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
  [ "$n" = 1 ] || {
    echo "BUILD-FAIL（success 标记数=$n，坑 469）"
    # 只打 error 行及其上下文：`tail` 会被几十条 deprecated warning 挤掉真正的错误
    sed -e 's/\x1b\[[0-9;]*m//g' "$O/step2b-build.log" | grep -A6 'error:' | head -40
    return 1
  }
}

# $1=面号 $2=期望 pass 条数；跑 VERIFY_ONLY=$1A，要求 RESULT: PASS 且 pass= 读数等于 $2
smoke(){
  local want=$2 out p f
  out=$(run "cd /home/zen/MiaoMeng/verify && VERIFY_ONLY=$1A timeout 900 ./target/release/bin/main" 2>&1)
  p=$(echo "$out" | grep -oP '^pass=\K[0-9]+' | tail -1)
  f=$(echo "$out" | grep -oP 'fail=\K[0-9]+' | tail -1)
  echo "  ${1}A pass=$p fail=$f"
  echo "$out" | grep '^FAIL' | head -20 | sed 's/^/    /'
  [ "$p" = "$want" ] && [ "$f" = 0 ] && echo "$out" | grep -q '^RESULT: PASS' && { echo "  ⇒ 冒烟符合期望"; return 0; }
  echo "  ⇒ 不符（期望 pass=$want fail=0 且 PASS）"
  return 1
}

mkdir -p "$BAK" && cp -p "$S/t_atomic170.cj" "$S/main.cj" "$K/rules/provider/provider.cj" "$BAK/" || { echo "FATAL 备份失败"; exit 1; }
chown -R zen:zen "$BAK"
rollback(){
  run "cp -p $BAK/t_atomic170.cj $S/; cp -p $BAK/main.cj $S/; cp -p $BAK/provider.cj $K/rules/provider/; rm -f $S/t_strategy172.cj"
}

echo "== 1) 入树 =="
cp -p "$D/t_atomic170.cj" "$S/t_atomic170.cj" || { echo "FATAL 拷面失败"; exit 1; }
cp -p "$D/provider.cj" "$K/rules/provider/provider.cj" || { echo "FATAL 拷 provider 失败"; exit 1; }
cp -p "$D/t_strategy172.cj" "$S/t_strategy172.cj" || { echo "FATAL 拷 172 面失败"; exit 1; }
cp -p "$D/main.cj" "$S/main.cj" || { echo "FATAL 拷 main 失败"; exit 1; }
chown zen:zen "$S/t_atomic170.cj" "$S/t_strategy172.cj" "$S/main.cj" "$K/rules/provider/provider.cj"
ls -la "$S/t_strategy172.cj" "$K/rules/provider/provider.cj" | awk '{print "  ",$1,$3,$4,$9}'

echo "== 2) 构建 =="
if ! build; then echo "ABORT 入树后构建不过"; rollback; exit 1; fi

echo "== 3) 冒烟 ×3 趟（170A 期望 16 条、172A 期望 22 条，每趟都必须 fail=0）=="
# 为什么必须多趟：树内旧 170 面在全量第 3 轮红过 `170D1.readers-actually-read`，
# 根因是发布者跑固定 rounds 轮就退出、读者可能一条都没读到（盘上 g0_r3.log:235）。
# 单趟绿不能证明新版的「读者跟发布者互相收尾」真的成立。
for k in 1 2 3; do
  echo "  — 第 $k 趟"
  smoke 170 16 || { echo "ABORT 170A 冒烟不达期望（第 $k 趟）"; rollback; exit 1; }
  smoke 172 22 || { echo "ABORT 172A 冒烟不达期望（第 $k 趟）"; rollback; exit 1; }
done

rc_all=0
echo "== 4) NC170 复验（新 170 面的两条注入必须仍变红）=="
bash "$G/nc170.sh" > "$O/nc170b.log" 2>&1; r=$?
tail -25 "$O/nc170b.log" | sed 's/^/  /'
[ "$r" = 0 ] || { echo "  ⇒ NC170 rc=$r"; rc_all=1; }

echo "== 5) NC172（三条注入必须变红）=="
bash "$G/nc172.sh" > "$O/nc172.log" 2>&1; r=$?
tail -30 "$O/nc172.log" | sed 's/^/  /'
[ "$r" = 0 ] || { echo "  ⇒ NC172 rc=$r"; rc_all=1; }

echo "== 6) 入树后全量 verify 三轮（预期 pass=15174/轮 = 15151 +1(170) +22(172)）=="
bash "$G/run_gate.sh" g0 2>&1 | tail -6
echo "NC170rc/NC172rc 汇总 rc_all=$rc_all"
echo "STEP2B: $([ "$rc_all" = 0 ] && echo OK || echo NEEDS-LOOK)"
chown zen:zen "$O"/step2b*.log "$O"/nc170b.log "$O"/nc172.log "$O"/g0*.log "$O"/g0-cli 2>/dev/null
rm -rf "$BAK"
echo done
