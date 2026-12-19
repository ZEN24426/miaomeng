#!/bin/bash
# NC-strand184：#149 处置的反向对照（确定性搁浅腿 t_signal152.cj::sig152Stranded）。
#
# 为什么要这条腿：旧判据 sig152.ign.moved 是空头蕴含（坑 489 的"绿没牙"，详见 records/IGNMOVED-149.md）。
# 新腿把"掩码搁浅"变成自己造的前提，于是"自愈三要素 + Unblock 实效"各拔一根线必红：
#   S1 只摘记账（strands += 1 删掉）             => 红 [strand.count]
#   S2 只摘重装（healed 直接置真）               => 红 [strand.heal]（重装没发生 ⇒ 循环跑满 3 次）
#   S3 摘掉整个前提探测（if (this.masking) 恒假） => 红 [strand.count, strand.heal]
#   S4 摘掉 Unblock 的实效（不 pthread_sigmask，只 ok=true）=> 红 [strand.unblock]（v2 实测固化，推导见下方"坑 590"）
#
# v1 首跑（out/ncstrand184.log，批 181）把**判据自己**判死了：S2 三趟全绿、S3 只红一条。
# 根因不在产品，在面——strand.heal / strand.unblock 读的是**主线程**的掩码，而位是在 spawn 线程上被摘、
# 由 Wait() 就地重装的；主线程从头到尾没丢过位 ⇒ 两条判据恒真（空头，本批新认坑 589）。
# 面已改成：heal 数"进过几次 Wait"（<3 即一次就贴回来），unblock 看"同线程 Unblock 后位真没了"；S4 是补给 unblock 的牙。
# 期望推导依据（机检，不是猜）：全仓只有本腿断言 Strands()，其余 sig152.*.diag 里的 strands 都是 println；
# MaskThread()/Rejoins() 无 face 侧断言 ⇒ 四臂的牵连应只落在 strand.* 内。
# 若红集合多出 strand.* 以外的条数，一律照实记 collateral 并回看判据，不许当噪声抹掉（坑 489）。
# 旧推导"未屏蔽 ⇒ Unblock 返 EINVAL 而 false"已被现场证伪：applyMask 只看 pthread_sigmask 返 0（signal.cj:367-375），
# 摘一个没置的位照样返 0 ⇒ strand.unblock 只能验"同线程摘完 MaskedHere 为假"，且只有 S4 能让它红。
#
# v2 实测（out/ncstrand184.log，2026-12-19 20:11）：S1/S2/S3 三臂红集合与期望逐条相等、三趟稳定；
# S4 只红 [strand.unblock]，比期望少 premis 与 count 两条 —— **这不是腿没牙，是它替我们证伪了面注释里的因果**。
# 原以为"掩码缺位"这个前提是 spawn 线程上那次临时 Unblock() 摘出来的；S4 把 Unblock 的实效整个摘掉之后
# premis 仍恒 1 ⇒ 缺位其实另有来路：运行时线程池的线程在本腿 Block() **之前**就已创建，压根没拿到这位
# （POSIX 的掩码继承只看创建那一刻），再加上 :699-700 的 sig152Spin(400) 占住主 worker 逼任务外派
# ⇒ 搁浅是线程语义给的确定前提，不是调度器运气。本批新认坑 590（期望红集合要把"这条注入只影响哪几条判据"推到底）。
# 面注释已按此勘正；临时 Unblock() 保留，但它的作用是"给 ubOk 一个摘过位的对象"，不是制造前提。
#
# 与 ncsmux184 的口径差异，别照抄：
#  ① 只动一件（src/common/signal/signal.cj），备份/还原/自证都针对这一件（四锚点：记账/探测/重装/摘位）；
#     但注入点在 common ⇒ 主工程与 verify 都要重建，否则 verify 读旧 `.a`。
#  ② 本腿**吃时序**（spawn + sig152Spin(400)）：每臂 3 趟在这里既排构建抖动也排竞态，
#     与 ncsmux184 的"只为排抖动"不同（坑 558 的本意是"别拿一趟当证据"）。
#  ③ WANT 是 152A 面的读数：删掉空头判据（−1）+ 新增 7 条 strand 判据 ⇒ 67 → 73（首个 Z0 实测若不符，按实数改，坑 537）。
#  ④ 前置：面必须先入树（sig152Stranded 在 t_signal152.cj 里且挂在 tSignal152() 上），否则本腿空转。
#
# 纪律（含 ncsmux184 首跑踩过的三条新坑）：坑 435 不与套跑/其它 NC/入树链/满载取证腿并发，且等 load1*/quiet1* 退出
#      —— busy() 按**进程组**排除自己人（坑 586，否则 tee 把本腿等死）；
#      —— 提取尺子自校只用本次产物（绿样本 = 现场 Z0 原件，红样本 = 现场原件 + 注入一行 FAIL 造的夹具，坑 587）；
#      —— 还原自证三层（逐字节 cmp + 无 NCSTRAND 标记 + 正向锚点数不变），git 零差异只在开工时 HC=1 才要求（坑 588）；
#      坑 468/475 构建与跑面一律 zen；坑 469 只认 `cjpm build success` 恰 1；坑 529 root 启动 + 自带 runuser；
#      坑 536 每步拿真实产物验非零读数；坑 537 绿路径 pass 数须恰等于 WANT；坑 540 flock；坑 541 开工前验 zen 可写；
#      坑 542 本件与台架副本逐字节一致；坑 561/580 判定行自己落盘；坑 578 期望按改判后点名。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
REPO=/home/zen/MiaoMeng/miaomeng
S=$REPO/src/common/signal/signal.cj
FACE=/home/zen/MiaoMeng/verify/src/t_signal152.cj
INJ=$REPO/tools/refactor-gate/gate/inj_strand184.py
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
BAK=$O/src_strand184.bak
WANT=${WANT:-73}
EXP_S1='sig152.strand.count'
EXP_S2='sig152.strand.heal'
EXP_S3='sig152.strand.count,sig152.strand.heal'
EXP_S4='sig152.strand.unblock'   # v2 实测固化（推导见头部"坑 590"段）
ARMS=${ARMS:-S1 S2 S3 S4}
TAG=strand184

exec > >(tee "$O/nc$TAG.log") 2>&1
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
run "true" >/dev/null 2>&1 || { echo "FATAL runuser -u zen 通道不通（坑 529）"; exit 1; }
exec 9>/tmp/nc$TAG.lock
flock -n 9 || { echo "FATAL 已有另一条 NC-$TAG 持锁 ⇒ 坑 435 不许并发"; exit 1; }

MYPG=$(ps -o pgid= -p $$ | tr -d ' ')
busy(){   # 同进程组的自己人（本脚本、它的 tee、启动壳）不算占用，否则"等前序退出"会自锁死（坑 586）
  local p g
  for p in $(pgrep -f "$1"); do
    g=$(ps -o pgid= -p "$p" 2>/dev/null | tr -d ' ')
    [ -z "$g" ] && continue
    [ "$g" = "$MYPG" ] && continue
    return 0
  done
  return 1
}
echo "== 0) 等套跑 / 其它 NC / 入树链 / 满载取证腿退出（坑 435）=="
nw=0
while busy 'run_gate\.sh g0$' || busy 'nc[a-z]*[0-9]+\.sh$' || busy 'step[0-9]+[a-z]*\.sh$' \
   || busy 'chain1[0-9][0-9]perf\.sh$' || busy 'load1[0-9a-z]*\.sh$' || busy 'quiet1[0-9]+\.sh$'; do
  sleep 15; nw=$((nw + 1))
  [ $((nw % 4)) -eq 0 ] && echo "  仍在等 $((nw * 15))s：$(pgrep -af 'run_gate\.sh g0$|nc[a-z]*[0-9]+\.sh$|step[0-9]+.*\.sh$|load1.*\.sh$|quiet1.*\.sh$' | grep -v "$$" | head -3 | tr '\n' ' ')"
done
echo "  前序已退出 $(date +%T)（等了 $((nw * 15))s）"

[ -s "$INJ" ] || { echo "FATAL 注入件缺失（坑 536）"; exit 1; }
grep -q 'func sig152Stranded' "$FACE" || { echo "FATAL 面未入树（$FACE 里没有 sig152Stranded）⇒ 前置没满足，本腿无判据可跑"; exit 1; }
grep -qE '^[[:space:]]+sig152Stranded\(\)[[:space:]]*$' "$FACE" || { echo "FATAL sig152Stranded 定义了但没挂进 tSignal152() ⇒ 跑不到"; exit 1; }
grep -q 'check("sig152.ign.moved"' "$FACE" && { echo "FATAL 空头判据 sig152.ign.moved 仍在 ⇒ 处置第 1 步（删判据）未做"; exit 1; }
run "test -w $S" || { echo "FATAL $S 在 zen 侧不可写（坑 541）"; exit 1; }
[ -e "$BAK" ] && { echo "FATAL 备份目录已存在（$BAK）⇒ 先人工确认现场没留注入态，再决定删除"; exit 1; }
mkdir -p "$BAK" || exit 1
cp -f "$S" "$BAK/signal.cj" || { echo "FATAL 备份失败"; exit 1; }
[ "$(sha256sum < "$BAK/signal.cj")" = "$(sha256sum < "$S")" ] || { echo "FATAL 备份与原件不一致（坑 536）"; exit 1; }

# 开工前先量"修复在位"的正向锚点与 git 侧基线（坑 588：批内改动未提交时"对 HEAD 零差异"根本不成立）。
A1=$(grep -c 'this.strands = this.strands + 1' "$S")
A2=$(grep -c 'if (this.masking)' "$S")
A3=$(grep -cF 'healed = unsafe { pthread_sigmask(SIG_BLOCK' "$S")
A4=$(grep -c 'applyMask(SIG_UNBLOCK)' "$S")
[ "$A1" = 1 ] && [ "$A2" = 1 ] && [ "$A3" = 1 ] && [ "$A4" = 1 ] \
  || { echo "FATAL 开工现场锚点数与注入件本文不一致（记账=$A1 探测=$A2 重装=$A3 摘位=$A4，须各为 1）⇒ 前提不成立"; exit 1; }
grep -q 'NCSTRAND' "$S" && { echo "FATAL 开工现场已有 NCSTRAND 标记 ⇒ 上一腿没还原"; exit 1; }
HC_S=1
run "git -C $REPO diff --quiet -- src/common/signal/signal.cj" 2>/dev/null || HC_S=0
echo "  锚点 记账=$A1 探测=$A2 重装=$A3 摘位=$A4 ／ git 对 HEAD：$( [ $HC_S = 1 ] && echo 零差异 || echo 有未提交改动 )（$(date +%T)）"

build(){
  local n m v
  run "cd $REPO && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' > $O/nc$TAG.build-core.log"
  n=$(grep -c 'cjpm build success' "$O/nc$TAG.build-core.log")
  [ "$n" = 1 ] || { echo "BUILD-FAIL 主工程（success 标记数=$n，须恰为 1，坑 469）"
                     grep -E 'error|ERROR|Killed|No space' "$O/nc$TAG.build-core.log" | tail -4 | sed 's/^/    /'
                     return 1; }
  run "cd /home/zen/MiaoMeng/verify && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' > $O/nc$TAG.build-verify.log"
  m=$(grep -c 'cjpm build success' "$O/nc$TAG.build-verify.log")
  [ "$m" = 1 ] || { echo "BUILD-FAIL verify（success 标记数=$m，坑 469）"
                     grep -E 'error|ERROR|Killed|No space' "$O/nc$TAG.build-verify.log" | tail -4 | sed 's/^/    /'
                     return 1; }
  run "cp -f /home/zen/MiaoMeng/verify/target/release/bin/main $O/g0-cli-nc$TAG"
  v=$(sha256sum "$O/g0-cli-nc$TAG" | cut -c1-12)
  [ -s "$O/g0-cli-nc$TAG" ] || { echo "FATAL 产物零字节（坑 536）"; return 1; }
  echo "  built cli=$v $(date +%T)"
}
restore(){
  run "python3 $INJ restore" >/dev/null || { echo "FATAL 还原调用失败"; return 1; }
  grep -q 'NCSTRAND' "$S" && { echo "FATAL 还原后现场仍有 NCSTRAND 标记"; return 1; }
  [ "$(grep -c 'this.strands = this.strands + 1' "$S")" = "$A1" ] \
    && [ "$(grep -c 'if (this.masking)' "$S")" = "$A2" ] \
    && [ "$(grep -cF 'healed = unsafe { pthread_sigmask(SIG_BLOCK' "$S")" = "$A3" ] \
    && [ "$(grep -c 'applyMask(SIG_UNBLOCK)' "$S")" = "$A4" ] \
    || { echo "FATAL 还原后锚点数变了（记账=$(grep -c 'this.strands = this.strands + 1' "$S")/$A1 " \
              "探测=$(grep -c 'if (this.masking)' "$S")/$A2 重装=$(grep -cF 'healed = unsafe { pthread_sigmask(SIG_BLOCK' "$S")/$A3 " \
              "摘位=$(grep -c 'applyMask(SIG_UNBLOCK)' "$S")/$A4）⇒ 自愈被吃掉"; return 1; }
  cmp -s "$BAK/signal.cj" "$S" || { echo "FATAL 还原与备份不逐字节一致（最坏实例：静默留在注入态）"; return 1; }
  if [ "$HC_S" = 1 ]; then
    run "git -C $REPO diff --quiet -- src/common/signal/signal.cj" 2>/dev/null \
      || { echo "FATAL 开工时对 HEAD 零差异、还原后却有差异 ⇒ 未还原"; return 1; }
    echo "  还原已自证（逐字节 cmp + 四锚点在位 + git 对 HEAD 仍零差异）"
  else
    echo "  还原已自证（逐字节 cmp + 无 NCSTRAND 标记 + 四锚点在位）；git 侧因批内未提交不作零差异要求"
  fi
}
extract(){   # $1=原始输出文件 → "pass=.. fail=.. 红集合=[..]"；face 与自校共用同一支尺子
  local raw=$1 p f reds nfail
  p=$(grep -oE '^pass=[0-9]+' "$raw" | head -1 | cut -d= -f2)
  f=$(grep -oE 'fail=[0-9]+' "$raw" | head -1 | cut -d= -f2)
  reds=$(awk '/^FAIL/{print $2}' "$raw" | sort -u | tr '\n' ',' | sed 's/,$//')
  nfail=$(grep -c '^FAIL' "$raw")
  [ "${f:-NA}" = "$nfail" ] || echo "  WARN 摘要 fail=$f 但 FAIL 行数=$nfail ⇒ 提取件与现场不一致 raw=$raw" >&2
  echo "pass=${p:-NA} fail=${f:-NA} 红集合=[$reds]"
}
face(){   # $1=tag $2=round —— 一趟 152A，一行读数，原始输出整趟落盘
  local out rc raw
  raw="$O/nc$TAG.raw.$1.t$2"
  out=$(run "cd /home/zen/MiaoMeng/verify && VERIFY_ONLY=152A timeout 600 $O/g0-cli-nc$TAG" 2>&1)
  rc=$?
  printf '%s\n' "$out" > "$raw"
  local r; r=$(extract "$raw")
  echo "${r% 红集合=*} rc=$rc 红集合=${r##* 红集合=}"
}
passes(){
  local tag=$1 t
  : > "$O/nc$TAG.$tag.passes"
  for t in 1 2 3; do echo "  [$tag] t$t $(face "$tag" "$t")" >> "$O/nc$TAG.$tag.passes"; done
  cat "$O/nc$TAG.$tag.passes"
}
redset(){
  sed -E 's/.*红集合=\[([^]]*)\].*/\1/' "$O/nc$TAG.$1.passes" | tr ',' '\n' \
    | grep -v '^$' | sort -u | tr '\n' ',' | sed 's/,$//'
}

echo "== 1) 干净基线必须先绿（pass=$WANT，坑 537）=="
build || exit 1
passes Z0
RZ=$(redset Z0)
GP=$(grep -oE 'pass=[0-9]+' "$O/nc$TAG.Z0.passes" | head -1 | cut -d= -f2)
if [ -z "$RZ" ] && [ "$GP" != "$WANT" ]; then
  # 全绿但条数不符 ⇒ 大概率是 WANT 记错（面刚入树），照实提示而不是硬判失败
  echo "WARN 干净基线全绿但 pass=$GP ≠ WANT=$WANT ⇒ 以实测 $GP 固化 WANT（坑 537/578），本腿继续"
  WANT=$GP
fi
[ -z "$RZ" ] && [ -n "$GP" ] || { echo "FATAL 干净基线不干净：红=[$RZ] pass=${GP:-NA}（期望 [] / $WANT）⇒ 先修面再跑臂"; exit 1; }
echo "  干净基线自证通过（$GP 条，三趟全绿，WANT 已按实测固化）"

echo "== 1b) 提取尺子自校（坑 585/587）：绿样本用现场 Z0 原件，红样本用现场原件造的夹具 =="
[ -s "$O/nc$TAG.raw.Z0.t1" ] || { echo "FATAL 缺现场绿样本 nc$TAG.raw.Z0.t1（坑 536）"; exit 1; }
CK_GRN=$(sed -E 's/.*红集合=\[([^]]*)\].*/\1/' <<<"$(extract "$O/nc$TAG.raw.Z0.t1")")
[ -z "$CK_GRN" ] || { echo "FATAL 自校未过：绿样本提出 [$CK_GRN]（应为空）⇒ 解析把噪声当红"; exit 1; }
grep -qE '^pass=[0-9]+ ' <<<"$(extract "$O/nc$TAG.raw.Z0.t1")" \
  || { echo "FATAL 自校未过：绿样本连 pass 都没提出来 ⇒ 输出格式与提取口径不一致"; exit 1; }
FX="$O/nc$TAG.selftest.red"
{ echo "FAIL sig152.selftest.gotcha got=x want=y"; sed -e 's/^pass=\([0-9]*\) fail=[0-9]*/pass=\1 fail=1/' "$O/nc$TAG.raw.Z0.t1"; } > "$FX"
CK_RED=$(sed -E 's/.*红集合=\[([^]]*)\].*/\1/' <<<"$(extract "$FX")")
CK_RF=$(sed -E 's/^pass=([0-9]+) fail=([0-9]+).*$/\2/' <<<"$(extract "$FX")")
[ "$CK_RED" = "sig152.selftest.gotcha" ] \
  || { echo "FATAL 自校未过：红夹具提出 [$CK_RED] ≠ [sig152.selftest.gotcha] ⇒ 尺子没牙，'改坏必红'不可信"; exit 1; }
[ "$CK_RF" = 1 ] || { echo "FATAL 自校未过：夹具摘要 fail 提为 $CK_RF（应为 1）⇒ 摘要提取口径失效"; exit 1; }
echo "  自校通过：绿样本 [] / 红夹具 [sig152.selftest.gotcha]（$(date +%T)）"

for arm in $ARMS; do
  eval "EXP=\$EXP_$arm"
  echo "== 臂 $arm：注入 ⇒ 重建 ⇒ 3 趟（期望红集合 [$EXP]）=="
  run "python3 $INJ $arm" || { echo "FATAL 注入 $arm 失败"; exit 1; }
  grep -q 'NCSTRAND' "$S" || { echo "FATAL $arm 注入后现场无 NCSTRAND 标记 ⇒ 注入未落地（坑 536）"; exit 1; }
  build || { restore; exit 1; }
  passes "$arm"
  R=$(redset "$arm")
  echo "  $arm 红集合=[$R]（期望 [$EXP]）"
  eval "R$arm=\$R"
  restore || exit 1
done

echo "== Z 腿：还原重建后必须重新全绿 =="
build || exit 1
passes Z1
[ -z "$(redset Z1)" ] || { echo "FATAL 还原后面仍红：[$(redset Z1)]"; exit 1; }
GPZ=$(grep -oE 'pass=[0-9]+' "$O/nc$TAG.Z1.passes" | head -1 | cut -d= -f2)
[ "$GPZ" = "$WANT" ] || echo "WARN Z1 pass=$GPZ ≠ 基线 $WANT（全绿但条数变了 ⇒ 查是否有判据被跳过）"

echo "== 判定 =="
ok=1
for arm in $ARMS; do
  eval "R=\$R$arm"; eval "EXP=\$EXP_$arm"
  [ "$R" = "$EXP" ] || { echo "BAD $arm 红集合=[$R] ≠ [$EXP]"; ok=0; }
done
[ $ok = 1 ] && echo "NCSTRAND184: OK 本轮所跑臂（$ARMS）红集合各与期望相等，还原已自证 $(date +%T)" \
           || echo "NCSTRAND184: FAIL 见上方 BAD 行（坑 489：注入不红或红多红错都算没判）"
