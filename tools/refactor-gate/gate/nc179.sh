#!/bin/bash
# 179A 面自检 + 三条反向对照（批 175 第一刀，任务 #117①：/logs 断连必须摘订阅）。
# 判据钉的是"订阅计数回落"这件确定性的事（探针走 Iterable.subs 原子读），不是"纤程变少"——
# 同 #114 的 Closed() 口径：会给时间门就会漂。
# 三臂分别打在 收尾位置(finally)、Release 站点、Retain 站点 三处承重上；
# 任何一臂不红，就说明那半条判据其实是空的（坑 489）。
# 纪律：坑 435 绝不与套跑/性能腿并发；坑 468/475 构建与跑测一律 zen；坑 469 只认 cjpm build success 恰 1；
#      坑 489 注入不红就是没判；坑 499 前置没做齐不许空跑记绿；坑 487 不编辑在跑的 .sh；
#      坑 516/526 注入件独立成 inj179.py；坑 529 本腿自带 runuser ⇒ root 闸 + 回滚自证都在开头；
#      坑 536 每条自检都拿真实产物验过非零读数；坑 537 pass 读数必须恰等于绿路径静态判据数；
#      坑 540 自带互斥锁 + 独立日志名；坑 541 开工前逐件验 zen 可写（编辑工具会把属主翻成 root）。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
RT=/home/zen/MiaoMeng/miaomeng/src/hub/route/route.cj
OB=/home/zen/MiaoMeng/miaomeng/src/common/observable/observable.cj
LG=/home/zen/MiaoMeng/miaomeng/src/log/log.cj
FACE=/home/zen/MiaoMeng/verify/src/t_logs179.cj
MAIN=/home/zen/MiaoMeng/verify/src/main.cj
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
BAK=$O/src179.bak
WANTN=8   # 绿路径判据数：A×2 + B×4 + C×2

run(){ runuser -u zen -- bash -c "$ENV; $1"; }

[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
run "true" >/dev/null 2>&1 || { echo "FATAL runuser -u zen 通道不通（坑 529）"; exit 1; }

LOCK=/tmp/nc179.lock
if ! mkdir "$LOCK" 2>/dev/null; then
  echo "FATAL 已有 NC179 实例在跑（$LOCK 存在）⇒ 不许并发；确认是中断残留后 rmdir $LOCK 再来（坑 540）"
  exit 1
fi

# 坑 541：注入腿与还原腿都要**写**这些件；构建/跑面只读，所以"基线全绿"完全兜不住属主被翻。
for f in "$RT" "$OB" "$LG" "$FACE" "$MAIN"; do
  run "test -w $f" || { echo "FATAL $f 在 zen 侧不可写（属主被翻，坑 541）⇒ 先 chown zen:zen 再来"; exit 1; }
done

miss=""
grep -qF '    } finally {' "$RT" 2>/dev/null || miss="$miss route.cj(fix117 的 finally 尚未入树)"
grep -q 'public func SubscriberCount' "$OB" 2>/dev/null || miss="$miss observable.cj(探针尚未入树)"
grep -q 'public func SubscriberCount' "$LG" 2>/dev/null || miss="$miss log.cj(探针转发尚未入树)"
grep -q 'func tLogs179' "$FACE" 2>/dev/null || miss="$miss t_logs179.cj(面未入树)"
grep -q '179A' "$MAIN" 2>/dev/null || miss="$miss main.cj(VERIFY_ONLY=179A 未登记)"
if [ -n "$miss" ]; then
  echo "NC179 ABORT：前置未就绪 ⇒$miss"
  echo "  未执行任何判据，不得记绿（坑 499）"
  exit 1
fi

build(){
  local n
  run "cd /home/zen/MiaoMeng/verify && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' > $O/nc179.build.log"
  n=$(grep -c 'cjpm build success' "$O/nc179.build.log")
  [ "$n" = 1 ] || { echo "BUILD-FAIL（success 标记数=$n，须恰为 1，坑 469；全文见 $O/nc179.build.log）"
                     grep -E 'error|ERROR|Killed|No space' "$O/nc179.build.log" | tail -4 | sed 's/^/    /'
                     return 1; }
}

face(){
  local want=$1 out rc bad
  # 本面会起一个控制器 HTTP 服务器（127.0.0.1:19079）并真的收发，超时给足。
  out=$(run "cd /home/zen/MiaoMeng/verify && VERIFY_ONLY=179A timeout 900 ./target/release/bin/main" 2>&1)
  bad=$(echo "$out" | grep -c '^FAIL')
  echo "  $(echo "$out" | grep -E '^pass=' | tr -d '\n')  fail行=$bad"
  echo "$out" | grep '^FAIL' | head -8 | sed 's/^/    /'
  if echo "$out" | grep -q '^RESULT: PASS'; then rc=PASS; else rc=FAIL; fi
  [ "$rc" = "$want" ] || { echo "  ⇒ 期望 $want，实得 $rc：不符"; return 1; }
  echo "  ⇒ 符合期望（$rc）"
  local got
  got=$(echo "$out" | sed -n 's/^pass=\([0-9]*\) fail=.*/\1/p' | tail -1)
  if [ "$want" = "PASS" ]; then
    # 坑 537：绿路径必须一条不少地跑完；少一条就是某段被静默跳过（例如服务器没起来、拨号失败）。
    [ "${got:-0}" = "$WANTN" ] || { echo "  FATAL pass 读数=$got ≠ 绿路径判据数=$WANTN ⇒ 有腿没跑到"; return 1; }
  else
    [ "${bad:-0}" -ge 1 ] || { echo "  FATAL 报 FAIL 却没有一条 ^FAIL 行：不是判据红，是跑挂了"; return 1; }
  fi
}

patch(){ run "python3 $G/inj179.py $1 $RT $OB"; }

landed(){
  case $1 in
    A) grep -qF '// NC-A: 收尾移出 finally' "$RT" ;;
    B) grep -qF '// NC-B: Release 摘除' "$OB" ;;
    C) grep -qF '// NC-C: Retain 摘除' "$OB" ;;
  esac
}

restore(){
  run "cp -p $BAK/route.cj $RT && cp -p $BAK/observable.cj $OB && cp -p $BAK/log.cj $LG && cp -p $BAK/t_logs179.cj $FACE && cp -p $BAK/main.cj $MAIN" \
    || { echo "  FATAL 还原命令失败（身份或通道问题，坑 529）⇒ 树状态未知，别当已还原"; return 1; }
  local bad=0
  cmp -s "$BAK/route.cj" "$RT" || { echo "  FATAL 还原后 route.cj 仍与备份不同（坑 529）"; bad=1; }
  cmp -s "$BAK/observable.cj" "$OB" || { echo "  FATAL 还原后 observable.cj 仍与备份不同（坑 529）"; bad=1; }
  cmp -s "$BAK/log.cj" "$LG" || { echo "  FATAL 还原后 log.cj 仍与备份不同（坑 529）"; bad=1; }
  cmp -s "$BAK/t_logs179.cj" "$FACE" || { echo "  FATAL 还原后面文件与备份不同（坑 529）"; bad=1; }
  cmp -s "$BAK/main.cj" "$MAIN" || { echo "  FATAL 还原后 main.cj 仍与备份不同（坑 529）"; bad=1; }
  [ "$bad" = 0 ] || return 1
  echo "  还原已自证（5 件与备份逐字节一致）"
}

mkdir -p "$BAK" || { echo "FATAL 备份目录建不起来"; exit 1; }
cp -p "$RT" "$BAK/route.cj" && cp -p "$OB" "$BAK/observable.cj" && cp -p "$LG" "$BAK/log.cj" \
  && cp -p "$FACE" "$BAK/" && cp -p "$MAIN" "$BAK/" || { echo "FATAL 备份失败"; exit 1; }
chown -R zen:zen "$BAK"
cleanup(){ restore; rmdir "$LOCK" 2>/dev/null; }
trap cleanup EXIT
rc_all=0

echo "== 0) 干净件必须先绿（否则后面所有 NC 都是空的）=="
build || { echo "NC179 ABORT：干净构建失败"; exit 1; }
face PASS || { echo "NC179 ABORT：179A 基线不绿，先修面再谈 NC"; exit 1; }

for m in A B C; do
  case $m in
    A) t="把 UnSubscribe 从 finally 挪回 try 之后（= 修前形态）⇒ 抛出路径跳过收尾，B/C 腿必须红";;
    B) t="UnSubscribe 里摘掉 iterable.Release() ⇒ 摘了 listener 却不减计数，A 对照腿与 B/C 全红";;
    C) t="Subscribe 里摘掉 iterable.Retain() ⇒ 计数根本不涨，A 对照腿必须红（钉对照组有牙）";;
  esac
  echo "== NC-$m：$t =="
  if patch $m; then
    if landed $m; then
      if build; then
        hit=0
        for k in 1 2 3; do
          echo "  第 $k 趟"
          if face FAIL; then hit=1; break; fi
        done
        [ "$hit" = 1 ] || { echo "  ⇒ 3 趟都没红：NC-$m 空洞，判据没牙（坑 489）"; rc_all=1; }
      else
        echo "  ⇒ 注入后构建没成，NC-$m 从未执行 ⇒ 不得记绿（坑 484）"; rc_all=1
      fi
    else
      echo "  ⇒ 注入未落地：payload 在传输途中被改（坑 516/526）"; rc_all=1
    fi
  else
    echo "  ⇒ 注入脚本自身失败，NC-$m 从未执行 ⇒ 不得记绿（坑 484/489）"; rc_all=1
  fi
  restore || { echo "NC179 ABORT：臂间还原不自证，后续读数不可信"; exit 1; }
  build || { echo "NC179 ABORT：还原后构建失败"; exit 1; }
done

echo "== Z) 还原后必须重新全绿 =="
face PASS || rc_all=1

trap - EXIT
rm -rf "$BAK"
rmdir "$LOCK" 2>/dev/null
echo "NC179: $([ "$rc_all" = 0 ] && echo OK || echo FAIL)"
exit "$rc_all"
