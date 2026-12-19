#!/bin/bash
# NC-smux184：批 181 新面 t_smux184.cj 的反向对照（工单 #147 / 挂账 #36）。
#
# 为什么要这条腿：#36 的坏法是**静默跳过**（OrderedMap 硬 cast 成 None ⇒ 既不报错也不包装），
# 这类缺口只有"改坏必红"成立时，绿读数才算证据（坑 489）。四臂各拔一根线：
#   A 主缺口回退（as HashMap）      => [smux184.badproto.err, smux184.brutal.err, smux184.chain.smux,
#                                       smux184.enabled.smux, smux184.enabled.udp]
#      （批 181 首跑实测：硬 cast 一退回，整条 smux 分支连"参数校验错误回传"都到不了 ⇒
#       badproto/brutal 两条是**有因的连带红**，不是噪声，故写进期望而不是放行；
#       这也反证 184A 的错误腿确实挂在包装分支上。）
#   B 第二缺口回退（is HashMap）    => [smux184.provider.expr_msg, smux184.provider.expr_throws]
#   C 包装接线断开（Enabled 恒假）  => 同 A（若 A 红而 C 不红 ⇒ 面只读了字段、没验 NewSingMux 真接上）
#   D 摘掉 IsAnyMap 早退            => [smux184.scalar.noerr, smux184.scalar.smux]
# 臂 D 是**探索臂**：若它全绿，说明解码器对非 map 形态静默给空表，那条早退在本面无判据可守 ⇒ 照实记"没牙"，
# 不许因为"其余臂都红"就把 D 记成绿证据。
#
# 与 nc184 的关键不同，别照抄：
#  ① 动两件（adapter/parser.cj + adapter/provider/parser.cj），备份/还原/自证都要覆盖两件；
#     漏一件的后果与 nc183 同形：还原环节留注入态，而注入态是**静默退化**（不崩、不报错）。
#     ⇒ 还原自证两条链：逐字节 cmp（对备份）+ `git diff --quiet -- <两件>`（对 HEAD）。
#  ② 四臂红集合互不相同 ⇒ EXPECT 按臂给，不能像 nc184 那样全局一个串。
#  ③ 绿路径判据数 WANT=24（本面新增，全量基线因此从 15527 变 15551，坑 537/549 同批改）。
#  ④ 本面不吃时序：四臂各 3 趟是为了排"构建产物抖动"，不是排竞态（坑 558）。
#
# 纪律：坑 435 不与套跑/其它 NC/入树链/满载取证腿并发，且必须等 load1*/quiet1* 退出（它们读
#      verify/target/release/bin/main）；坑 468/475 构建与跑面一律 zen；坑 469 只认 `cjpm build success` 恰 1；
#      坑 529 root 启动 + 自带 runuser；坑 536 每步拿真实产物验非零读数；坑 537 绿路径 pass 数须恰等于 WANT；
#      坑 540 flock；坑 541 开工前验 zen 可写；坑 542 本件与台架副本逐字节一致；坑 558 每臂 3 趟；
#      坑 580 判定行自己落盘；坑 585 提取件跑臂前先自校（空读数会让"改坏必红"永假）。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
REPO=/home/zen/MiaoMeng/miaomeng
P=$REPO/src/adapter/parser.cj
Q=$REPO/src/adapter/provider/parser.cj
INJ=$REPO/tools/refactor-gate/gate/inj_smux184.py
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
BAK=$O/src_smux184.bak
WANT=${WANT:-24}
EXP_A='smux184.badproto.err,smux184.brutal.err,smux184.chain.smux,smux184.enabled.smux,smux184.enabled.udp'
EXP_B='smux184.provider.expr_msg,smux184.provider.expr_throws'
EXP_C="$EXP_A"
EXP_D='smux184.scalar.noerr,smux184.scalar.smux'
ARMS=${ARMS:-A B C D}

exec > >(tee "$O/ncsmux184.log") 2>&1
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
run "true" >/dev/null 2>&1 || { echo "FATAL runuser -u zen 通道不通（坑 529）"; exit 1; }
exec 9>/tmp/ncsmux184.lock
flock -n 9 || { echo "FATAL 已有另一条 NC-smux184 持锁 ⇒ 坑 435 不许并发"; exit 1; }

MYPG=$(ps -o pgid= -p $$ | tr -d ' ')
busy(){   # 同进程组的自己人（本脚本、它的 tee、启动壳）不算占用，否则"等前序退出"会自锁死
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
while busy 'run_gate\.sh g0$' || busy 'nc[0-9]+\.(sh|184\.sh)$' || busy 'nc[a-z]+[0-9]+\.sh$' || busy 'step[0-9]+[a-z]*\.sh$' \
   || busy 'chain1[0-9][0-9]perf\.sh$' || busy 'load1[0-9a-z]*\.sh$' || busy 'quiet1[0-9]+\.sh$'; do
  sleep 15; nw=$((nw + 1))
  [ $((nw % 4)) -eq 0 ] && echo "  仍在等 $((nw * 15))s：$(pgrep -af 'run_gate\.sh g0$|nc[0-9]+.*\.sh$|step[0-9]+.*\.sh$|load1.*\.sh$|quiet1.*\.sh$' | grep -v "$$" | head -3 | tr '\n' ' ')"
done
echo "  前序已退出 $(date +%T)（等了 $((nw * 15))s）"

[ -s "$INJ" ] || { echo "FATAL 注入件缺失（坑 536）"; exit 1; }
for f in "$P" "$Q"; do run "test -w $f" || { echo "FATAL $f 在 zen 侧不可写（坑 541）"; exit 1; }; done
[ -e "$BAK" ] && { echo "FATAL 备份目录已存在（$BAK）⇒ 先人工确认两件没留注入态，再决定删除"; exit 1; }
mkdir -p "$BAK" || exit 1
cp -f "$P" "$BAK/adapter_parser.cj" && cp -f "$Q" "$BAK/provider_parser.cj" || { echo "FATAL 备份失败"; exit 1; }
[ "$(sha256sum < "$BAK/adapter_parser.cj")" = "$(sha256sum < "$P")" ] \
  && [ "$(sha256sum < "$BAK/provider_parser.cj")" = "$(sha256sum < "$Q")" ] \
  || { echo "FATAL 备份与原件不一致（坑 536）"; exit 1; }
echo "  两件备份就位 P=$(sha256sum < "$BAK/adapter_parser.cj" | cut -c1-12) Q=$(sha256sum < "$BAK/provider_parser.cj" | cut -c1-12)"
# 开工前先量"修复在位"的正向锚点与 git 侧基线：批内改动尚未提交时，"对 HEAD 零差异"根本不成立
# （坑 588：首跑就是被这条误判成"静默留在注入态"，而现场其实已逐字节还原）。
ANYP=$(grep -c 'utils.IsAnyMap' "$P"); ANYQ=$(grep -c 'utils.IsAnyMap' "$Q")
[ "$ANYP" -ge 1 ] && [ "$ANYQ" -ge 1 ] || { echo "FATAL 开工现场就没有 IsAnyMap 锚点（P=$ANYP Q=$ANYQ）⇒ 本腿对照的前提不成立"; exit 1; }
HC_P=1; HC_Q=1
run "git -C $REPO diff --quiet -- src/adapter/parser.cj" || HC_P=0
run "git -C $REPO diff --quiet -- src/adapter/provider/parser.cj" || HC_Q=0
echo "  锚点 P:IsAnyMap=$ANYP Q:IsAnyMap=$ANYQ ／ git 对 HEAD：P=$( [ $HC_P = 1 ] && echo 零差异 || echo 有未提交改动 ) Q=$( [ $HC_Q = 1 ] && echo 零差异 || echo 有未提交改动 )"

build(){   # 注入在仓内源码 ⇒ 主工程与 verify 都要重建，否则 verify 读旧 `.a`
  local n m v
  run "cd $REPO && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' > $O/ncsmux.build-core.log"
  n=$(grep -c 'cjpm build success' "$O/ncsmux.build-core.log")
  [ "$n" = 1 ] || { echo "BUILD-FAIL 主工程（success 标记数=$n，须恰为 1，坑 469）"
                     grep -E 'error|ERROR|Killed|No space' "$O/ncsmux.build-core.log" | tail -4 | sed 's/^/    /'
                     return 1; }
  run "cd /home/zen/MiaoMeng/verify && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' > $O/ncsmux.build-verify.log"
  m=$(grep -c 'cjpm build success' "$O/ncsmux.build-verify.log")
  [ "$m" = 1 ] || { echo "BUILD-FAIL verify（success 标记数=$m，坑 469）"
                     grep -E 'error|ERROR|Killed|No space' "$O/ncsmux.build-verify.log" | tail -4 | sed 's/^/    /'
                     return 1; }
  run "cp -f /home/zen/MiaoMeng/verify/target/release/bin/main $O/g0-cli-ncsmux"
  v=$(sha256sum "$O/g0-cli-ncsmux" | cut -c1-12)
  [ -s "$O/g0-cli-ncsmux" ] || { echo "FATAL 产物零字节（坑 536）"; return 1; }
  echo "  built cli=$v $(date +%T)"
}
restore(){
  run "python3 $INJ restore" >/dev/null || { echo "FATAL 还原调用失败"; return 1; }
  grep -q 'NC184' "$P" "$Q" && { echo "FATAL 还原后现场仍有 NC184 标记（坑 529）"; return 1; }
  [ "$(grep -c 'utils.IsAnyMap' "$P")" = "$ANYP" ] && [ "$(grep -c 'utils.IsAnyMap' "$Q")" = "$ANYQ" ] \
    || { echo "FATAL 还原后 IsAnyMap 锚点数变了（现 P=$(grep -c 'utils.IsAnyMap' "$P")/期望 $ANYP，" \
              "Q=$(grep -c 'utils.IsAnyMap' "$Q")/期望 $ANYQ）⇒ 修复被吃掉"; return 1; }
  cmp -s "$BAK/adapter_parser.cj" "$P" && cmp -s "$BAK/provider_parser.cj" "$Q" \
    || { echo "FATAL 还原与备份不逐字节一致（坑 529 最坏实例：静默留在注入态）"; return 1; }
  if [ "$HC_P$HC_Q" = 11 ]; then
    run "git -C $REPO diff --quiet -- src/adapter/parser.cj src/adapter/provider/parser.cj" \
      || { echo "FATAL 开工时对 HEAD 零差异、还原后却有差异 ⇒ 未还原"; return 1; }
    echo "  还原已自证（逐字节 cmp + 锚点在位 + git 对 HEAD 仍零差异）"
  else
    echo "  还原已自证（逐字节 cmp + 无 NC184 标记 + 锚点在位）；git 侧因批内未提交不作零差异要求"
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
face(){   # $1=tag $2=round —— 一趟 184A，一行读数，原始输出整趟落盘
  local out rc raw
  raw="$O/ncsmux.raw.$1.t$2"
  out=$(run "cd /home/zen/MiaoMeng/verify && VERIFY_ONLY=184A timeout 300 $O/g0-cli-ncsmux" 2>&1)
  rc=$?
  printf '%s\n' "$out" > "$raw"
  local r; r=$(extract "$raw")
  echo "${r% 红集合=*} rc=$rc 红集合=${r##* 红集合=}"
}
passes(){
  local tag=$1 t
  : > "$O/ncsmux.$tag.passes"
  for t in 1 2 3; do echo "  [$tag] t$t $(face "$tag" "$t")" >> "$O/ncsmux.$tag.passes"; done
  cat "$O/ncsmux.$tag.passes"
}
redset(){
  sed -E 's/.*红集合=\[([^]]*)\].*/\1/' "$O/ncsmux.$1.passes" | tr ',' '\n' \
    | grep -v '^$' | sort -u | tr '\n' ',' | sed 's/,$//'
}

echo "== 1) 干净基线必须先绿（pass=$WANT，坑 537）=="
build || exit 1
passes Z0
RZ=$(redset Z0)
GP=$(grep -oE 'pass=[0-9]+' "$O/ncsmux.Z0.passes" | head -1 | cut -d= -f2)
[ -z "$RZ" ] && [ "$GP" = "$WANT" ] || { echo "FATAL 干净基线不干净：红=[$RZ] pass=$GP（期望 [] / $WANT）⇒ 先修面再跑臂"; exit 1; }
echo "  干净基线自证通过（$GP/$WANT，三趟全绿）"

echo "== 1b) 提取尺子自校（坑 585）：绿样本用现场 Z0 原件，红样本用现场原件造的夹具 =="
# 不再引用可变的历史日志（坑 587：批 180 的 step183 把 g0_r1.log 覆盖成全绿，
# 于是"已知红样本"名存实亡 ⇒ 自校必须只依赖本次运行自己产出的东西）。
[ -s "$O/ncsmux.raw.Z0.t1" ] || { echo "FATAL 缺现场绿样本 ncsmux.raw.Z0.t1（坑 536）"; exit 1; }
CK_GRN=$(sed -E 's/.*红集合=\[([^]]*)\].*/\1/' <<<"$(extract "$O/ncsmux.raw.Z0.t1")")
[ -z "$CK_GRN" ] || { echo "FATAL 自校未过：绿样本提出 [$CK_GRN]（应为空）⇒ 解析把噪声当红"; exit 1; }
grep -qE '^pass=[0-9]+ ' <<<"$(extract "$O/ncsmux.raw.Z0.t1")" \
  || { echo "FATAL 自校未过：绿样本连 pass 都没提出来 ⇒ 输出格式与提取口径不一致"; exit 1; }
FX="$O/ncsmux.selftest.red"
{ echo "FAIL smux184.selftest.gotcha got=x want=y"; sed -e 's/^pass=\([0-9]*\) fail=[0-9]*/pass=\1 fail=1/' "$O/ncsmux.raw.Z0.t1"; } > "$FX"
CK_RED=$(sed -E 's/.*红集合=\[([^]]*)\].*/\1/' <<<"$(extract "$FX")")
CK_RF=$(sed -E 's/^pass=([0-9]+) fail=([0-9]+).*$/\2/' <<<"$(extract "$FX")")
[ "$CK_RED" = "smux184.selftest.gotcha" ] \
  || { echo "FATAL 自校未过：红夹具提出 [$CK_RED] ≠ [smux184.selftest.gotcha] ⇒ 尺子没牙，'改坏必红'不可信"; exit 1; }
[ "$CK_RF" = 1 ] || { echo "FATAL 自校未过：夹具摘要 fail 提为 $CK_RF（应为 1）⇒ 摘要提取口径失效"; exit 1; }
echo "  自校通过：绿样本 [] / 红夹具 [smux184.selftest.gotcha]（$(date +%T)）"

for arm in $ARMS; do
  eval "EXP=\$EXP_$arm"
  echo "== 臂 $arm：注入 ⇒ 重建 ⇒ 3 趟（期望红集合 [$EXP]）=="
  run "python3 $INJ $arm" || { echo "FATAL 注入 $arm 失败"; exit 1; }
  grep -q "NC184" "$P" "$Q" || { echo "FATAL $arm 注入后现场无 NC184 标记 ⇒ 注入未落地（坑 536）"; exit 1; }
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

echo "== 判定 =="
ok=1
for arm in $ARMS; do
  eval "R=\$R$arm"; eval "EXP=\$EXP_$arm"
  [ "$R" = "$EXP" ] || { echo "BAD $arm 红集合=[$R] ≠ [$EXP]"; ok=0; }
done
[ $ok = 1 ] && echo "NCSMUX184: OK 四臂红集合各与期望相等（A/B/C/D），还原已自证 $(date +%T)" \
           || echo "NCSMUX184: FAIL 见上方 BAD 行（坑 489：注入不红或红多红错都算没判）"
