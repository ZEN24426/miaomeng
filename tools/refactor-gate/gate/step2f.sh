#!/bin/bash
# 重构 Step2-⑥ 入树链（任务 #84）：ColorsEnabled 的环境探测缓存 + 176A 行为面 + NC176 + 全量。
# 命名说明（批 172 自报）：本腿最初叫 step2e.sh，而 `tools/refactor-gate/gate/step2e.sh` 在批 170 已入库
#   （是 #79/#80/#81 的性能腿收口链）⇒ 拷进去时把人家覆盖了。已 `git checkout HEAD --` 恢复原件、本腿改名
#   step2f.sh；已产出的链日志仍叫 `out/step2e.172.log`（内含标记行 `STEP2E: OK`），不改写、不复制，按此对齐。
# 顺序「便宜先、贵后」：入树 → 构建 → 冒烟×3 → NC（缓存这一刀改的是每条日志都要走的路径，
# NC 不红就说明面没牙）→ 全量三轮。
# 纪律：坑 435 不与套跑/性能腿并发（开头等）；坑 468/475 构建与跑测一律 zen；坑 469 只认 cjpm build success；
#      坑 489/499 注入不红或前置没做齐都不许记绿；坑 487 不编辑在跑的 .sh；
#      坑 529 本腿自带 runuser ⇒ root 闸 + run 通道自检 + 回滚 cmp 自证，三样都在开头/回滚里；
#      坑 528 归档名按实测 pass 数生成、绝不覆盖已有档。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
K=/home/zen/MiaoMeng/miaomeng/src
S=/home/zen/MiaoMeng/verify/src
D=/home/zen/cjtmp/stage
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
BAK=$O/step2f.bak
WANT_FACE=${WANT_FACE:-14}
WANT_FULL=${WANT_FULL:-15242}
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

# ---- 坑 529：点火前先认身份与通道，别把 runuser 的报错喂给下游判据 ----
if [ "$(id -u)" != 0 ]; then
  echo "FATAL 本脚本内部自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1
fi
run "true" >/dev/null 2>&1 || { echo "FATAL runuser -u zen 通道不通（坑 529）"; exit 1; }

# ---- 前置件齐不齐，缺一件就空跑记绿是假的（坑 499）----
miss=""
[ -f "$D/log176.cj" ] || miss="$D log176.cj(改法件缺失)"
[ -f "$D/t_logenv176.cj" ] || miss="$D t_logenv176.cj(面件缺失)"
[ -f "$D/main176.cj" ] || miss="$D main176.cj(登记件缺失)"
[ -f "$G/nc176.sh" ] || miss="$G nc176.sh(NC 腿缺失)"
[ -f "$G/inj176.py" ] || miss="$G inj176.py(注入器缺失)"
[ -f "$G/superset.py" ] || miss="$G superset.py(登记校验缺失)"
if [ -n "$miss" ]; then
  echo "ABORT：前置件缺失 ⇒$miss"; echo "  未执行任何判据，不得记绿（坑 499）"; exit 1
fi

echo "== 等待前序套跑/性能腿/NC 退出（坑 435）=="
while pgrep -f 'run_gate\.sh g0$' >/dev/null || pgrep -f '(nc17[0-9]|ref85|bench8[134])\.sh$' >/dev/null \
   || pgrep -f 'step2[bcd]\.sh$' >/dev/null || pgrep -f 'gate/(gperf|glog|gload|gctl|gstorm)[.]' >/dev/null; do sleep 15; done
echo "前序已退出 $(date +%T)"

build(){
  local n
  n=$(run "cd /home/zen/MiaoMeng/verify && cjpm build" 2>&1 | tee "$O/step2f-build.log" \
      | sed -e 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
  [ "$n" = 1 ] || {
    echo "BUILD-FAIL（success 标记数=$n，坑 469）"
    sed -e 's/\x1b\[[0-9;]*m//g' "$O/step2f-build.log" | grep -A6 'error:' | head -40
    return 1
  }
}

smoke(){
  local want=$2 out p f
  out=$(run "cd /home/zen/MiaoMeng/verify && env -u CLICOLOR_FORCE -u CLICOLOR VERIFY_ONLY=176A timeout 600 ./target/release/bin/main" 2>&1)
  p=$(echo "$out" | grep -oP '^pass=\K[0-9]+' | tail -1)
  f=$(echo "$out" | grep -oP 'fail=\K[0-9]+' | tail -1)
  echo "  176A pass=$p fail=$f"
  echo "$out" | grep '^FAIL' | head -20 | sed 's/^/    /'
  [ "$p" = "$want" ] && [ "$f" = 0 ] && echo "$out" | grep -q '^RESULT: PASS' && { echo "  ⇒ 冒烟符合期望"; return 0; }
  echo "  ⇒ 不符（期望 pass=$want fail=0 且 PASS）"
  return 1
}

mkdir -p "$BAK" && cp -p "$K/log/log.cj" "$S/main.cj" "$BAK/" || { echo "FATAL 备份失败"; exit 1; }
chown -R zen:zen "$BAK"
rollback(){   # 坑 529：回滚也走 run()，错了会静默失败 ⇒ 出声并逐字节自证
  run "cp -p $BAK/log.cj $K/log/ && cp -p $BAK/main.cj $S/ && rm -f $S/t_logenv176.cj" \
    || { echo "FATAL 回滚命令失败（身份或通道问题，坑 529）⇒ 树状态未知，别当已还原"; return 1; }
  local bad=0
  cmp -s "$BAK/log.cj" "$K/log/log.cj" || { echo "  FATAL 回滚后 log.cj 仍与备份不同"; bad=1; }
  cmp -s "$BAK/main.cj" "$S/main.cj" || { echo "  FATAL 回滚后 main.cj 仍与备份不同"; bad=1; }
  [ -e "$S/t_logenv176.cj" ] && { echo "  FATAL 回滚后 t_logenv176.cj 仍在树里"; bad=1; }
  [ "$bad" = 0 ] || return 1
  echo "  回滚已自证（2 件与备份逐字节一致 / 面已移除）"
}

echo "== 0) 归档上一批的 g0 读数（按实测 pass 数命名，绝不覆盖已有档，坑 528）=="
for f in g0.log g0_r1.log g0_r2.log g0_r3.log g0_build.log; do
  [ -f "$O/$f" ] || continue
  n=$(grep -oE 'pass=[0-9]+' "$O/$f" | tail -1 | cut -d= -f2)
  d="${O}/${f%.log}.${n:-nonum}.log"
  [ "$d" = "$O/$f" ] && continue
  if [ -e "$d" ]; then echo "  SKIP $f -> $(basename "$d")（归档已存在，不覆盖）"
  else cp -p "$O/$f" "$d"; echo "  归档 $f -> $(basename "$d")"; fi
done

echo "== 1) 入树（log.cj + 176 面 + main.cj 双登记成套）=="
cp -p "$D/log176.cj" "$K/log/log.cj" || { echo "FATAL 拷 log 失败"; exit 1; }
cp -p "$D/t_logenv176.cj" "$S/t_logenv176.cj" || { echo "FATAL 拷 176 面失败"; exit 1; }
cp -p "$D/main176.cj" "$S/main.cj" || { echo "FATAL 拷 main 失败"; exit 1; }
chown zen:zen "$K/log/log.cj" "$S/t_logenv176.cj" "$S/main.cj"
run "python3 $G/superset.py $BAK/main.cj $S/main.cj" || { echo "ABORT 登记丢了面 ⇒ 回滚"; rollback; exit 1; }
echo -n "  envColorRef 出现次数 = "; grep -c 'envColorRef' "$K/log/log.cj"
[ "$(grep -c 'envColorRef' "$K/log/log.cj")" = 3 ] || { echo "ABORT 缓存件形态不对（期望 声明+load+store = 3 处）⇒ 回滚"; rollback; exit 1; }

echo "== 2) 构建 =="
build || { echo "ABORT 入树后构建不过"; rollback; exit 1; }

echo "== 3) 冒烟 ×3（176A 期望 $WANT_FACE 条）=="
for k in 1 2 3; do
  echo "  — 第 $k 趟"
  smoke 176 "$WANT_FACE" || { echo "ABORT 176A 冒烟不达期望（第 $k 趟）"; rollback; exit 1; }
done

echo "== 4) NC176（三条注入必须变红）=="
bash "$G/nc176.sh" > "$O/nc176.log" 2>&1; r=$?
grep -E '^== NC|pass=|^    FAIL|NC176:|FATAL' "$O/nc176.log" | head -40
[ "$r" = 0 ] || echo "  ⇒ NC176 rc=$r"

echo "== 5) 入树后全量三轮（期望 pass=$WANT_FULL/轮 = 15228 + $WANT_FACE(176 批 #84)）=="
bash "$G/run_gate.sh" g0 2>&1 | tail -8

echo "STEP2F: $([ "$r" = 0 ] && echo OK || echo NEEDS-LOOK)"
chown zen:zen "$O/g0"*.log "$O/step2f"*.log "$O/nc176"*.log 2>/dev/null
rm -rf "$BAK"
echo done
