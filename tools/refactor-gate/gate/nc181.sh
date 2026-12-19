#!/bin/bash
# 181A 面自检 + 三条反向对照（批 178，任务 #134 / #123 边 3：入站元数据件下沉 transport.socks5）。
#
# 为什么这条 NC 必须有：本批消边靠的是"定义下沉 + adapter/inbound 留别名与单行转调壳"，
# 25 个 import 者的 108 处限定名一行没动 ⇒ 全部正确性押在"壳与下沉件等价"上，而壳写错（漏传参数、
# 转调错对象、边界条件退化）编译器一概不管。面把等价性钉成判据，NC 再钉掉"判据其实没咬"这种假绿（坑 489）。
# 三臂对应三种最常见的重构手滑：吞参数、张冠李戴、循环退化成单次。
#
# 与被测对象的关系：注入打在**仓内源码**（下沉件与其壳）上，不是面件 —— 所以每臂都要重建主工程 +
# verify 两个工程（verify 经 path 依赖吃主工程产物，只重建 verify 会读到旧 `.a`，白测一轮）。
#
# 纪律：坑 435 绝不与套跑/性能腿并发（开头等）；坑 468/475 构建与跑面一律 zen；坑 469 只认 cjpm build success 恰 1；
#      坑 489 注入不红就是没判；坑 499 前置没做齐不许空跑记绿；坑 516/526 注入件独立成 inj181.py；
#      坑 529 本腿自带 runuser ⇒ 必须 root 启动，还原要逐字节自证；坑 536 每条自检拿真实产物验非零读数；
#      坑 537 pass 读数必须恰等于绿路径静态判据数（8）；坑 540 自带互斥锁；坑 541 开工前逐件验 zen 可写；
#      坑 542 本件与 /home/zen/cjtmp/gate 台架副本必须逐字节一致；坑 558 每臂跑 3 趟不许只留单轮；
#      坑 562 别名只消源码边不消符号边 ⇒ 本腿之外还有 step181.sh 的 grep 主证与壳清单点名。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
K=/home/zen/MiaoMeng/miaomeng
FACE=/home/zen/MiaoMeng/verify/src/t_alias181.cj
MAIN=/home/zen/MiaoMeng/verify/src/main.cj
SOCK=$K/src/adapter/inbound/socket.cj
ADD=$K/src/adapter/inbound/addition.cj
META=$K/src/transport/socks5/metadata.cj
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
BAK=$O/src181.bak
WANTN=8   # 绿路径判据数：A181-1..8 各 1（本面无超时兜底站点，静态 check 站点亦 8）

run(){ runuser -u zen -- bash -c "$ENV; $1"; }

[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
run "true" >/dev/null 2>&1 || { echo "FATAL runuser -u zen 通道不通（坑 529）"; exit 1; }

LOCK=/tmp/nc181.lock
if ! mkdir "$LOCK" 2>/dev/null; then
  echo "FATAL 已有 NC181 实例在跑（$LOCK 存在）⇒ 不许并发；确认是中断残留后 rmdir $LOCK 再来（坑 540）"
  exit 1
fi

# 自指闸：pgrep 的匹配式含本腿名（nc1[0-9][0-9] 罩住 nc181），故必须把本进程剔出去再判，
# 否则等待门永真、整条腿卡在第 0 步空转（首跑实测卡 40 分钟，日志只出一行）。
busy(){ pgrep -f "$1" | grep -vx "$$" | grep -q .; }
echo "== 0) 等套跑 / 其它 NC / 入树链退出（坑 435；busy() 已排除本腿自身）=="
while busy 'run_gate\.sh g0$' || busy 'nc1[0-9][0-9]\.sh$' || busy 'step1[0-9][0-9]\.sh$'; do sleep 15; done
echo "  前序已退出 $(date +%T)"

# 坑 541：注入与还原都要**写**仓内源码；构建只读，基线全绿兜不住属主被翻。
for f in "$SOCK" "$ADD" "$META" "$FACE" "$MAIN"; do
  run "test -w $f" || { echo "FATAL $f 在 zen 侧不可写（属主被翻，坑 541）⇒ 先 chown zen:zen 再来"; exit 1; }
done
[ -f "$G/inj181.py" ] || { echo "FATAL 注入件未同步到台架（坑 542）：$G/inj181.py 不存在"; exit 1; }
cmp -s "$G/inj181.py" "$K/tools/refactor-gate/gate/inj181.py" \
  || { echo "FATAL 台架注入件与仓内件不一致（坑 542）"; exit 1; }
cmp -s "$G/nc181.sh" "$K/tools/refactor-gate/gate/nc181.sh" \
  || { echo "FATAL 台架 nc181.sh 与仓内件不一致（坑 542）"; exit 1; }

miss=""
grep -q 'func tAlias181' "$FACE" 2>/dev/null || miss="$miss t_alias181.cj(面未入树)"
grep -q 'VERIFY_ONLY") == "181A"' "$MAIN" 2>/dev/null || miss="$miss main.cj(VERIFY_ONLY=181A 未登记)"
grep -q '^    tAlias181()$' "$MAIN" 2>/dev/null || miss="$miss main.cj(全量面表未挂 tAlias181)"
grep -q 'public type Addition = socks5.Addition' "$ADD" 2>/dev/null || miss="$miss addition.cj 别名壳不在位 ⇒ 三臂锚点无意义"
grep -q 'return socks5.NewSocket(target, conn, source, additions)' "$SOCK" 2>/dev/null || miss="$miss socket.cj 转调壳锚点变了（注入件需同步改）"
grep -q 'return socks5.WithDstAddr(addr)' "$ADD" 2>/dev/null || miss="$miss addition.cj WithDstAddr 锚点变了"
grep -q 'while (h.endsWith("."))' "$META" 2>/dev/null || miss="$miss metadata.cj trimFQDN 锚点变了"
if [ -n "$miss" ]; then
  echo "NC181 ABORT：前置未就绪 ⇒$miss"
  echo "  未执行任何判据，不得记绿（坑 499）"
  exit 1
fi

build(){   # 注入在仓内源码 ⇒ 主工程与 verify 都得重建，否则 verify 读旧 `.a`
  local n m v
  run "cd $K && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' > $O/nc181.build-core.log"
  n=$(grep -c 'cjpm build success' "$O/nc181.build-core.log")
  [ "$n" = 1 ] || { echo "BUILD-FAIL 主工程（success 标记数=$n，须恰为 1，坑 469；全文见 $O/nc181.build-core.log）"
                     grep -E 'error|ERROR|Killed|No space' "$O/nc181.build-core.log" | tail -4 | sed 's/^/    /'
                     return 1; }
  run "cd /home/zen/MiaoMeng/verify && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' > $O/nc181.build-verify.log"
  m=$(grep -c 'cjpm build success' "$O/nc181.build-verify.log")
  [ "$m" = 1 ] || { echo "BUILD-FAIL verify（success 标记数=$m，坑 469）"
                     grep -E 'error|ERROR|Killed|No space' "$O/nc181.build-verify.log" | tail -4 | sed 's/^/    /'
                     return 1; }
  v=$(sha256sum /home/zen/MiaoMeng/verify/target/release/bin/main | cut -c1-12)
  echo "  两工程构建 OK，面二进制 sha=${v}"
}

face(){
  local want=$1 out rc bad got
  out=$(run "cd /home/zen/MiaoMeng/verify && VERIFY_ONLY=181A timeout 300 ./target/release/bin/main" 2>&1)
  bad=$(echo "$out" | grep -c '^FAIL')
  echo "  $(echo "$out" | grep -E '^pass=' | tr -d '\n')  fail行=$bad"
  echo "$out" | grep '^FAIL' | head -10 | sed 's/^/    /'
  if echo "$out" | grep -q '^RESULT: PASS'; then rc=PASS; else rc=FAIL; fi
  [ "$rc" = "$want" ] || { echo "  ⇒ 期望 $want，实得 $rc：不符"; return 1; }
  if [ "$want" = "PASS" ]; then
    got=$(echo "$out" | sed -n 's/^pass=\([0-9]*\) fail=.*/\1/p' | tail -1)
    # 坑 537：绿路径必须一条不少地跑完；少一条就是某段被静默跳过。
    [ "${got:-0}" = "$WANTN" ] || { echo "  FATAL pass 读数=$got ≠ 绿路径判据数=$WANTN ⇒ 有腿没跑到"; return 1; }
  else
    [ "${bad:-0}" -ge 1 ] || { echo "  FATAL 报 FAIL 却没有一条 ^FAIL 行：不是判据红，是跑挂了"; return 1; }
  fi
  echo "  ⇒ 符合期望（$rc）"
}

arm_target(){ case $1 in A) echo "$SOCK";; B) echo "$ADD";; C) echo "$META";; esac; }
patch(){ run "python3 $G/inj181.py $1 $(arm_target $1)"; }

landed(){
  case $1 in
    A) grep -qF '// NC-A: 壳吞掉 additions' "$SOCK" ;;
    B) grep -qF '// NC-B: 壳张冠李戴' "$ADD" ;;
    C) grep -qF '// NC-C: 只裁一个尾点' "$META" ;;
  esac
}

restore(){
  local bad=0 pair f d
  for pair in "socket.cj:$SOCK" "addition.cj:$ADD" "metadata.cj:$META"; do
    f=${pair%%:*}; d=${pair#*:}
    [ -f "$BAK/$f" ] || { echo "  FATAL 备份件 $BAK/$f 缺失 ⇒ 无法自证还原"; bad=1; continue; }
    run "cp -p '$BAK/$f' '$d'" || { echo "  FATAL 还原命令失败（身份或通道，坑 529）⇒ 树状态未知"; bad=1; continue; }
    cmp -s "$BAK/$f" "$d" || { echo "  FATAL 还原后 $d 与备份不同（坑 529）"; bad=1; }
  done
  [ "$bad" = 0 ] || return 1
  echo "  还原已自证（3 件与备份逐字节一致）"
}

mkdir -p "$BAK" || { echo "FATAL 备份目录建不起来"; exit 1; }
cp -p "$SOCK" "$ADD" "$META" "$BAK/" || { echo "FATAL 备份失败"; exit 1; }
chown -R zen:zen "$BAK"
cleanup(){ restore; rmdir "$LOCK" 2>/dev/null; }
trap cleanup EXIT
rc_all=0

echo "== 1) 干净件必须先绿（否则后面所有 NC 都是空的）=="
build || { echo "NC181 ABORT：干净构建失败"; exit 1; }
face PASS || { echo "NC181 ABORT：181A 基线不绿，先修面再谈 NC"; exit 1; }

for m in A B C; do
  case $m in
    A) t="壳转调把 additions 换成空数组（模拟重构漏传参数）⇒ 只 A181-3 应红";;
    B) t="WithDstAddr 壳转调 WithSrcAddr（模拟张冠李戴）⇒ 只 A181-5 应红";;
    C) t="trimFQDN 的 while 改 if（模拟边界条件退化成单次）⇒ 只 A181-6 应红";;
  esac
  echo "== NC-$m) $t =="
  if patch $m; then
    if landed $m; then
      if build; then
        hit=0
        for k in 1 2 3; do
          echo "  第 $k 趟"
          if face FAIL; then hit=1; break; fi
        done
        [ "$hit" = 1 ] || { echo "  ⇒ 3 趟都没红：NC-$m 空洞，判据没牙（坑 489/558）"; rc_all=1; }
      else
        echo "  ⇒ 注入后构建没成，NC-$m 从未执行 ⇒ 不得记绿（坑 484）"; rc_all=1
      fi
    else
      echo "  ⇒ 注入未落地：payload 在传输途中被改（坑 516/526）"; rc_all=1
    fi
  else
    echo "  ⇒ 注入脚本自身失败，NC-$m 从未执行 ⇒ 不得记绿（坑 484/489）"; rc_all=1
  fi
  restore || { echo "NC181 ABORT：臂间还原不自证，后续读数不可信"; exit 1; }
  build || { echo "NC181 ABORT：还原后构建失败"; exit 1; }
done

echo "== Z) 还原后必须重新全绿 =="
face PASS || rc_all=1

trap - EXIT
rm -rf "$BAK"
rmdir "$LOCK" 2>/dev/null
echo "NC181: $([ "$rc_all" = 0 ] && echo OK || echo FAIL)"
exit "$rc_all"
