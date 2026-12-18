#!/bin/bash
# 重构 Step2-④ 入树链（任务 #82）：ToLower/ToUpper 零分配早返回 + 173 等价性面对拍 + NC173 + 全量。
# 顺序仍「便宜先、贵后」：构建 → 冒烟 → NC（改的是内核热点 utils.cj，NC 不红就说明面没牙）→ 全量。
# 纪律：坑 435 不与套跑/性能腿并发（开头等）；坑 468/475 构建与跑测一律 zen；坑 469 只认
#      `cjpm build success` 恰好 1；坑 489/499 注入不红或从未执行都不得记绿；坑 487 不编辑在跑的 .sh；
#      坑 500 早返回的收益只认 G4/G5/G6 同轮 A/B，不认微基准。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
K=/home/zen/MiaoMeng/miaomeng/src
S=/home/zen/MiaoMeng/verify/src
D=/home/zen/cjtmp/stage
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
BAK=$O/step2d.bak
run(){ runuser -u zen -- bash -c "$ENV; $1"; }
# 坑 529 处置①：自带 runuser 的腿必须 root 启动，且"通道没通"要在点火前自己认。
# 非 root 时 run() 只打印 `runuser: may not be used by non-root users`，rc≠0 会被下游
# 判据误读成"登记丢了面 / 面没牙"（本轮就误读过一次），所以这里 FATAL 而不是往下走。
if [ "$(id -u)" != 0 ]; then
  echo "FATAL 本脚本内部自带 runuser，必须以 root 启动（坑 529）"; exit 1
fi
run "true" >/dev/null 2>&1 || { echo "FATAL runuser -u zen 通道不通（坑 529）"; exit 1; }

echo "== 等待前序套跑/性能腿/NC 退出（坑 435）=="
while pgrep -f 'run_gate\.sh g0$' >/dev/null || pgrep -f '(nc17[0-9]|ref85|bench81|bench83)\.sh$' >/dev/null \
   || pgrep -f 'step2[bc]\.sh$' >/dev/null || pgrep -f 'gate/(gperf|glog|gload|gctl|gstorm)[.]' >/dev/null; do sleep 15; done
echo "前序已退出 $(date +%T)"

build(){
  local n
  n=$(run "cd /home/zen/MiaoMeng/verify && cjpm build" 2>&1 | tee "$O/step2d-build.log" \
      | sed -e 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
  [ "$n" = 1 ] || {
    echo "BUILD-FAIL（success 标记数=$n，坑 469）"
    sed -e 's/\x1b\[[0-9;]*m//g' "$O/step2d-build.log" | grep -A6 'error:' | head -40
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

mkdir -p "$BAK" && cp -p "$K/common/utils/strings.cj" "$S/main.cj" "$BAK/" || { echo "FATAL 备份失败"; exit 1; }
chown -R zen:zen "$BAK"
rollback(){   # 坑 529：回滚本身也走 run()，身份/通道错了会静默失败 ⇒ 必须出声并自证
  run "cp -p $BAK/strings.cj $K/common/utils/ && cp -p $BAK/main.cj $S/ && rm -f $S/t_lower173.cj" \
    || { echo "FATAL 回滚命令失败（身份或通道问题，坑 529）⇒ 树状态未知，别当已还原"; return 1; }
  local bad=0
  cmp -s "$BAK/strings.cj" "$K/common/utils/strings.cj" || { echo "  FATAL 回滚后 strings.cj 仍与备份不同"; bad=1; }
  cmp -s "$BAK/main.cj" "$S/main.cj" || { echo "  FATAL 回滚后 main.cj 仍与备份不同"; bad=1; }
  [ -e "$S/t_lower173.cj" ] && { echo "  FATAL 回滚后 t_lower173.cj 仍在树里"; bad=1; }
  [ "$bad" = 0 ] || return 1
  echo "  回滚已自证（3 件与备份逐字节一致 / 面已移除）"
}

echo "== 0) 归档上一批的 g0 读数（g0 分支会就地覆盖 out/g0.log）=="
# 归档名按**实测 pass 数**生成且**绝不覆盖已有档**。原先写死 `.15174.log` 的后果：每批重跑都把
# 上一批的归档盖成本批读数、文件名却还指向上批基线（批 170 就这么把 15174 的档变成了 15198，
# 台账里「15174 出自 g0_r1.15174.log」那句当场失效）。
for f in g0.log g0_r1.log g0_r2.log g0_r3.log g0_build.log; do
  [ -f "$O/$f" ] || continue
  n=$(grep -oE 'pass=[0-9]+' "$O/$f" | tail -1 | cut -d= -f2)
  d="${O}/${f%.log}.${n:-nonum}.log"
  [ "$d" = "$O/$f" ] && continue
  if [ -e "$d" ]; then echo "  SKIP $f -> $(basename "$d")（归档已存在，不覆盖）"
  else cp -p "$O/$f" "$d"; echo "  归档 $f -> $(basename "$d")"; fi
done
ls -la "$O"/g0*.1[0-9]*.log 2>/dev/null | awk '{print "  ",$5,$9}'

echo "== 1) 入树（strings.cj + 173 面 + main.cj 双登记成套）=="
cp -p "$D/strings.cj" "$K/common/utils/strings.cj" || { echo "FATAL 拷 strings 失败"; exit 1; }
cp -p "$D/t_lower173.cj" "$S/t_lower173.cj" || { echo "FATAL 拷 173 面失败"; exit 1; }
cp -p "$D/main82.cj" "$S/main.cj" || { echo "FATAL 拷 main 失败"; exit 1; }
chown zen:zen "$K/common/utils/strings.cj" "$S/t_lower173.cj" "$S/main.cj"
run "python3 $G/superset.py $BAK/main.cj $S/main.cj" || { echo "ABORT 登记丢了面 ⇒ 回滚"; rollback; exit 1; }
grep -c 'hasAsciiIn' "$K/common/utils/strings.cj"

echo "== 2) 构建 =="
build || { echo "ABORT 入树后构建不过"; rollback; exit 1; }

echo "== 3) 冒烟 ×3（173A 期望 30 条；2026-12-18 给面补了 3 条多字节边界用例）=="
# 补的用例专门守早返回的长度口径（s.size 若是 rune 数而 s[i] 取字节，多字节后的字母会漏扫）。
for k in 1 2 3; do
  echo "  — 第 $k 趟"
  smoke 173 30 || { echo "ABORT 173A 冒烟不达期望（第 $k 趟）"; rollback; exit 1; }
done

echo "== 4) NC173（三条注入必须变红）=="
bash "$G/nc173.sh" > "$O/nc173.log" 2>&1; r=$?
grep -E '^== NC|pass=|^    FAIL|NC173:' "$O/nc173.log" | head -40
[ "$r" = 0 ] || echo "  ⇒ NC173 rc=$r"

echo "== 5) 入树后全量三轮（预期 pass=15228/轮 = 15174 + 24(175 批 #86) + 30(173)）=="
# 估数口径按 AGENTS.md：先 grep 上一批 g0*.log 实得值（15174 出自 03:21 的 §八十一），别拿记忆里的旧值。
bash "$G/run_gate.sh" g0 2>&1 | tail -6

echo "STEP2D: $([ "$r" = 0 ] && echo OK || echo NEEDS-LOOK)"
chown zen:zen "$O/g0"*.15174.log "$O/step2d"*.log "$O/nc173.log" "$O/g0"*.log "$O/g0-cli" 2>/dev/null
rm -rf "$BAK"
echo done
