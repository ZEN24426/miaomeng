#!/bin/bash
# NC184：152-A 面加固后的反向对照（批 180，任务 #148）。
#
# 为什么要这条腿：加固后的 `sig152.pump.reloads == 2` 是"精确判据"（不是放宽区间），
# 精确判据只有在"改坏必红"成立时才算绿（坑 489）。本腿把 entry.cj 的合并语义改坏两次
# （删补装循环 / 不做合并），两臂都必须**恰**红在 sig152.pump.reloads 上。
#
# 与 nc183 的关键不同，别照抄：
#  ① 只动一件：src/hub/entry/entry.cj（注入件 inj184.py 自带锚点计数，命中≠1 直接拒改）。
#  ② 两臂都期望 FAIL，没有正证臂（nc183 的 H 臂那种"期望全绿"属 #70 的查表次序，本腿不涉及）。
#  ③ 绿路径判据数从 66 变 **67**：加固给 152-A 补了一条 burst 前提断言（坑 537 的读数跟着动）。
#  ④ 还原自证两条链：逐字节 cmp（对备份）+ `git diff --quiet -- <entry.cj>`（对 HEAD）。
#  ⑤ 臂前先自校提取件（坑 585）：本腿上一版把 `sed 's/^FAIL //'` 与 `awk '{print $2}'` 串用，
#     前缀被吃掉后字段整体左移 ⇒ 红集合恒为 []，A 臂明明 `pass=66 fail=1` 也被判成"没红"。
#     判定行落盘（坑 580）救不了空读数：**一条恒为空的提取件会让"改坏必红"这条断言永假**，
#     于是 NC 的 FAIL 反而看起来像"注入没生效"，把真问题藏成噪声。所以跑臂前必须
#     拿已知红样本量出非空、拿已知绿样本量出空，两头都对上才许开臂。
#
# 纪律：坑 435 不与套跑/其它 NC/入树链并发，且必须等 load184/quiet184 这类会读
#      verify/target/release/bin/main 的腿退出（否则本腿的构建会把它们的二进制换掉，读数就不是它们的了）；
#      坑 468/475 构建与跑面一律 zen；坑 469 只认 `cjpm build success` 恰 1；坑 529 root 启动 + 自带 runuser；
#      坑 536 每步拿真实产物验非零读数；坑 537 绿路径 pass 数须恰等于 WANT；坑 540 flock；
#      坑 541 开工前验 zen 可写；坑 558 每臂跑 3 趟；坑 580 判定行自己落盘；坑 585 提取件跑臂前先自校。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
REPO=/home/zen/MiaoMeng/miaomeng
ENTRY=$REPO/src/hub/entry/entry.cj
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
BAK=$O/src184.bak
WANT=${WANT:-67}
EXPECT='sig152.pump.reloads'

exec > >(tee "$O/nc184.log") 2>&1
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
run "true" >/dev/null 2>&1 || { echo "FATAL runuser -u zen 通道不通（坑 529）"; exit 1; }
exec 9>/tmp/nc184.lock
flock -n 9 || { echo "FATAL 已有另一条 NC184 持锁 ⇒ 坑 435 不许并发"; exit 1; }

busy(){ pgrep -f "$1" | grep -vx "$$" | grep -q .; }
echo "== 0) 等套跑 / 其它 NC / 入树链 / 定性腿退出（坑 435）=="
nw=0
while busy 'run_gate\.sh g0$' || busy 'nc1[0-9][0-9]\.sh$' || busy 'step[0-9]+[a-z]*\.sh$' \
   || busy 'chain1[0-9][0-9]perf\.sh$' || busy 'load1[0-9]+\.sh$' || busy 'quiet1[0-9]+\.sh$'; do
  sleep 15; nw=$((nw + 1))
  [ $((nw % 4)) -eq 0 ] && echo "  仍在等 $((nw * 15))s：$(pgrep -f 'run_gate\.sh g0$|nc1[0-9][0-9]\.sh$|step[0-9]+[a-z]*\.sh$|chain1[0-9][0-9]perf\.sh$|load1[0-9]+\.sh$|quiet1[0-9]+\.sh$' | grep -vx "$$" | tr '\n' ' ')"
done
echo "  前序已退出 $(date +%T)（等了 $((nw * 15))s）"

[ -s "$REPO/tools/refactor-gate/gate/inj184.py" ] || { echo "FATAL 注入件缺失（坑 536）"; exit 1; }
run "test -w $ENTRY" || { echo "FATAL $ENTRY 在 zen 侧不可写（坑 541）"; exit 1; }
cp -f "$ENTRY" "$BAK" || { echo "FATAL 备份失败"; exit 1; }
[ "$(sha256sum < "$BAK")" = "$(sha256sum < "$ENTRY")" ] || { echo "FATAL 备份与原件不一致（坑 536）"; exit 1; }
echo "  备份就位 sha=$(sha256sum < "$BAK" | cut -c1-12) $BAK"

build(){   # 注入在仓内源码 ⇒ 主工程与 verify 都要重建，否则 verify 读旧 `.a`（同 nc183）
  local n m v
  run "cd $REPO && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' > $O/nc184.build-core.log"
  n=$(grep -c 'cjpm build success' "$O/nc184.build-core.log")
  [ "$n" = 1 ] || { echo "BUILD-FAIL 主工程（success 标记数=$n，须恰为 1，坑 469；全文见 $O/nc184.build-core.log）"
                     grep -E 'error|ERROR|Killed|No space' "$O/nc184.build-core.log" | tail -4 | sed 's/^/    /'
                     return 1; }
  run "cd /home/zen/MiaoMeng/verify && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' > $O/nc184.build-verify.log"
  m=$(grep -c 'cjpm build success' "$O/nc184.build-verify.log")
  [ "$m" = 1 ] || { echo "BUILD-FAIL verify（success 标记数=$m，坑 469）"
                     grep -E 'error|ERROR|Killed|No space' "$O/nc184.build-verify.log" | tail -4 | sed 's/^/    /'
                     return 1; }
  run "cp -f /home/zen/MiaoMeng/verify/target/release/bin/main $O/g0-cli184nc"
  v=$(sha256sum "$O/g0-cli184nc" | cut -c1-12)
  [ -s "$O/g0-cli184nc" ] || { echo "FATAL 产物零字节（坑 536）"; return 1; }
  echo "  built cli=$v $(date +%T)"
}
restore(){
  run "python3 $REPO/tools/refactor-gate/gate/inj184.py restore" >/dev/null \
    || { echo "FATAL 还原调用失败"; return 1; }
  cmp -s "$BAK" "$ENTRY" && run "git -C $REPO diff --quiet -- src/hub/entry/entry.cj" \
    && echo "  还原已自证（与备份逐字节一致，且 git 侧对 HEAD 零差异）" \
    || { echo "FATAL 还原自证未过（坑 529 最坏实例：静默留在注入态）"; return 1; }
}
# 一趟 152-A：一行读数（原始输出整趟落盘，否则"红集合=[]"这类空读数无从回看）
face(){   # $1=tag $2=round
  local out rc p f reds raw
  raw="$O/nc184.raw.$1.t$2"
  out=$(run "cd /home/zen/MiaoMeng/verify && VERIFY_ONLY=152A timeout 300 $O/g0-cli184nc" 2>&1)
  rc=$?
  printf '%s\n' "$out" > "$raw"
  p=$(grep -oE '^pass=[0-9]+' "$raw" | head -1 | cut -d= -f2)
  f=$(grep -oE 'fail=[0-9]+' "$raw" | head -1 | cut -d= -f2)
  reds=$(awk '/^FAIL/{print $2}' "$raw" | sort -u | tr '\n' ',' | sed 's/,$//')
  # 交叉校验：判据行自己数一遍 FAIL 条数，与摘要 fail= 不符 ⇒ 提取件与现实脱节（别拿空数组当绿）
  local nfail; nfail=$(grep -c '^FAIL' "$raw")
  [ "${f:-NA}" = "$nfail" ] || echo "  WARN 摘要 fail=$f 但 FAIL 行数=$nfail ⇒ 提取件与现场不一致"
  echo "pass=${p:-NA} fail=${f:-NA} rc=$rc 红集合=[$reds]"
}
# 三趟明细落盘（坑 558 单轮不算读数；坑 536 读数要有真实产物可回看）
passes(){
  local tag=$1 t
  : > "$O/nc184.$tag.passes"
  for t in 1 2 3; do echo "  [$tag] t$t $(face "$tag" "$t")" >> "$O/nc184.$tag.passes"; done
  cat "$O/nc184.$tag.passes"
}
redset(){
  sed -E 's/.*红集合=\[([^]]*)\].*/\1/' "$O/nc184.$1.passes" | tr ',' '\n' \
    | grep -v '^$' | sort -u | tr '\n' ',' | sed 's/,$//'
}

echo "== 0b) 提取件自校：先用已知红/绿原件验 face 的解析有牙（坑 536）=="
# 为什么要这一道：本腿上一版的 reds 先把 "FAIL " 前缀 sed 掉再取 awk $2，字段整体左移一位
# ⇒ 红集合恒为 []，注入臂明明 pass=66 fail=1 却被判成"没红"。判定行落盘救不了空读数，
#   尺子必须在跑臂之前拿真实红样本量一次非空、拿真实绿样本量一次空。
[ -s "$O/g0_r1.log" ] || { echo "FATAL 缺已知红样本 $O/g0_r1.log（坑 536：自校没有原件）"; exit 1; }
CK_RED=$(awk '/^FAIL/{print $2}' "$O/g0_r1.log" | sort -u | tr '\n' ',' | sed 's/,$//')
[ "$CK_RED" = "$EXPECT" ] \
  || { echo "FATAL 提取件自校未过：红样本 g0_r1.log 提出 [$CK_RED] ≠ [$EXPECT] ⇒ 先修解析再跑臂"; exit 1; }
[ -s "$O/152a.quiet184.log" ] || { echo "FATAL 缺已知绿样本 $O/152a.quiet184.log（坑 536）"; exit 1; }
CK_GRN=$(awk '/^FAIL/{print $2}' "$O/152a.quiet184.log" | sort -u | tr '\n' ',' | sed 's/,$//')
[ -z "$CK_GRN" ] || { echo "FATAL 提取件自校未过：绿样本 quiet184 提出 [$CK_GRN]（应为空）⇒ 解析把噪声当红"; exit 1; }
CK_PASS=$(grep -oE '^pass=[0-9]+' "$O/g0_r1.log" | head -1 | cut -d= -f2)
echo "  自校通过：红样本 [$CK_RED]（该行 pass=$CK_PASS fail=1）/ 绿样本 []（$(grep -c 'pass=67 fail=0' "$O/152a.quiet184.log") 趟全绿）$(date +%T)"

echo "== 1) 干净基线必须先绿（pass=$WANT，坑 537）=="
build || exit 1
passes Z0

echo "== 2) A 臂：删补装循环（busy 期内请求全丢）=="
run "python3 $REPO/tools/refactor-gate/gate/inj184.py A" || { echo "FATAL 注入 A 失败"; exit 1; }
build || { restore; exit 1; }
passes A
RA=$(redset A)
echo "  A 红集合=[$RA]（期望 [$EXPECT]）"
restore || exit 1

echo "== 3) B 臂：不做合并（每发各起一次重载）=="
run "python3 $REPO/tools/refactor-gate/gate/inj184.py B" || { echo "FATAL 注入 B 失败"; exit 1; }
build || { restore; exit 1; }
passes B
RB=$(redset B)
echo "  B 红集合=[$RB]（期望 [$EXPECT]）"
restore || exit 1

echo "== 4) Z 腿：还原重建后必须重新全绿 =="
build || exit 1
passes Z

echo "== 5) 判定 =="
ok=1
[ "$RA" = "$EXPECT" ] || { echo "BAD A 红集合=[$RA] ≠ [$EXPECT]"; ok=0; }
[ "$RB" = "$EXPECT" ] || { echo "BAD B 红集合=[$RB] ≠ [$EXPECT]"; ok=0; }
[ $ok = 1 ] && echo "NC184: OK 两臂各恰红 1 项（$EXPECT），还原已自证 $(date +%T)" \
           || echo "NC184: FAIL 见上方 BAD 行（坑 489：注入不红或红多红错都算没判）"
rm -f "$BAK"
