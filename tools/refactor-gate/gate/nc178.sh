#!/bin/bash
# 178A 面自检 + 三条反向对照（批 174 第一刀，任务 #109 取证 → #114 落地：reload 关旧 provider）。
# 这一刀的可测性边界说清楚：Close 只置 ctx 取消位，"纤程已回收"要等下一轮循环自行退出，
# 拿时间门去判会漂 ⇒ 判据钉"取消位已置位"这件确定性的事（见 HealthCheck.closed / Fetcher.Closed）。
# 三臂分别打在调用点、身份判定、身份戳三处承重上；任何一臂不红，就说明那半条判据其实是空的。
# 纪律：坑 435 绝不与套跑/性能腿并发；坑 468/475 构建与跑测一律 zen；坑 469 只认 cjpm build success 恰 1；
#      坑 489 注入不红就是没判；坑 499 前置没做齐不许空跑记绿；坑 487 不编辑在跑的 .sh；
#      坑 516/526 注入件独立成 inj178.py；坑 529 本腿自带 runuser ⇒ root 闸 + 回滚自证都在开头；
#      坑 536 每条自检都拿真实产物验过非零读数，不写凭记忆的匹配式。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
EX=/home/zen/MiaoMeng/miaomeng/src/hub/executor/executor.cj
IF=/home/zen/MiaoMeng/miaomeng/src/constant/provider/interface.cj
FACE=/home/zen/MiaoMeng/verify/src/t_provclose178.cj
MAIN=/home/zen/MiaoMeng/verify/src/main.cj
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
BAK=$O/src178.bak

run(){ runuser -u zen -- bash -c "$ENV; $1"; }

[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
run "true" >/dev/null 2>&1 || { echo "FATAL runuser -u zen 通道不通（坑 529）"; exit 1; }

# 坑 541：编辑工具是以 root 落盘，且写文件走"新建 inode"而非就地写 ⇒ 改过的件属主翻成 root:root。
# 构建与跑面只读不受影响，于是"干净件全绿"照样过，一直到注入腿要写文件时才 PermissionError，
# 而且还原腿紧接着报同一个错（还原也要写）⇒ 树态未知。本腿三臂全靠 zen 可写，开工前逐件验写权限。
for f in "$EX" "$IF" "$FACE" "$MAIN"; do
  run "test -w $f" || { echo "FATAL $f 在 zen 侧不可写（属主被翻，坑 541）⇒ 先 chown zen:zen 再来"; exit 1; }
done

# 互斥闸：注入腿改的是在树文件，两个实例并存会互相同步/还原对方的改动，读数全废（坑 435 同族，
# 本腿 18:23 就自伤过一次：前一次运行的子进程没死干净，与后一次共写同一份 build.log）。
LOCK=/tmp/nc178.lock
if ! mkdir "$LOCK" 2>/dev/null; then
  echo "FATAL 已有 NC178 实例在跑（$LOCK 存在）⇒ 不许并发；确认是中断残留后 rmdir $LOCK 再来"
  exit 1
fi

miss=""
grep -q 'closeStale(staleProviders, cfg.Providers)' "$EX" 2>/dev/null || miss="$miss executor.cj(closeStale 调用点尚未入树)"
grep -q 'return providerSerial.fetchAdd(1)' "$IF" 2>/dev/null || miss="$miss interface.cj(身份戳取号尚未入树)"
grep -q 'func tProvClose178' "$FACE" 2>/dev/null || miss="$miss t_provclose178.cj(面未入树)"
grep -q '178A' "$MAIN" 2>/dev/null || miss="$miss main.cj(VERIFY_ONLY=178A 未登记)"
if [ -n "$miss" ]; then
  echo "NC178 ABORT：前置未就绪 ⇒$miss"
  echo "  未执行任何判据，不得记绿（坑 499）"
  exit 1
fi

build(){
  local n
  run "cd /home/zen/MiaoMeng/verify && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' > $O/nc178.build.log"
  n=$(grep -c 'cjpm build success' "$O/nc178.build.log")
  [ "$n" = 1 ] || { echo "BUILD-FAIL（success 标记数=$n，须恰为 1，坑 469；全文见 $O/nc178.build.log）"
                     grep -E 'error|ERROR|Killed|No space' "$O/nc178.build.log" | tail -4 | sed 's/^/    /'
                     return 1; }
}

face(){
  local want=$1 out rc bad
  out=$(run "cd /home/zen/MiaoMeng/verify && VERIFY_ONLY=178A timeout 600 ./target/release/bin/main" 2>&1)
  bad=$(echo "$out" | grep -c '^FAIL')
  echo "  $(echo "$out" | grep -E '^pass=' | tr -d '\n')  fail行=$bad"
  echo "$out" | grep '^FAIL' | head -6 | sed 's/^/    /'
  if echo "$out" | grep -q '^RESULT: PASS'; then rc=PASS; else rc=FAIL; fi
  [ "$rc" = "$want" ] || { echo "  ⇒ 期望 $want，实得 $rc：不符"; return 1; }
  echo "  ⇒ 符合期望（$rc）"
  # 坑 536：读数必须与面里的静态判据数对得上，否则说明有腿被静默跳过。
  local got wantn=17
  got=$(echo "$out" | sed -n 's/^pass=\([0-9]*\) fail=.*/\1/p' | tail -1)
  if [ "$want" = "PASS" ]; then
    [ "${got:-0}" = "$wantn" ] || { echo "  FATAL pass 读数=$got ≠ 面内静态判据数=$wantn ⇒ 有腿没跑到"; return 1; }
  fi
}

patch(){ run "python3 $G/inj178.py $1 $EX $IF"; }

# 落地校验：注入"跑成功了"不等于"注入了想要的东西"。三臂各查一条只有正确 payload 才会出现的字面量。
landed(){
  case $1 in
    A) grep -qF '// NC-A: closeStale call removed' "$EX" ;;
    B) grep -qF 'if (true) {' "$EX" ;;
    C) grep -qF 'return UInt64(0)' "$IF" ;;
  esac
}

restore(){
  run "cp -p $BAK/executor.cj $EX && cp -p $BAK/interface.cj $IF && cp -p $BAK/t_provclose178.cj $FACE && cp -p $BAK/main.cj $MAIN" \
    || { echo "  FATAL 还原命令失败（身份或通道问题，坑 529）⇒ 树状态未知，别当已还原"; return 1; }
  local bad=0
  cmp -s "$BAK/executor.cj" "$EX" || { echo "  FATAL 还原后 executor.cj 仍与备份不同（坑 529）"; bad=1; }
  cmp -s "$BAK/interface.cj" "$IF" || { echo "  FATAL 还原后 interface.cj 仍与备份不同（坑 529）"; bad=1; }
  cmp -s "$BAK/t_provclose178.cj" "$FACE" || { echo "  FATAL 还原后面文件与备份不同（坑 529）"; bad=1; }
  cmp -s "$BAK/main.cj" "$MAIN" || { echo "  FATAL 还原后 main.cj 仍与备份不同（坑 529）"; bad=1; }
  [ "$bad" = 0 ] || return 1
  echo "  还原已自证（4 件与备份逐字节一致）"
}

mkdir -p "$BAK" || { echo "FATAL 备份目录建不起来"; exit 1; }
cp -p "$EX" "$BAK/executor.cj" && cp -p "$IF" "$BAK/interface.cj" \
  && cp -p "$FACE" "$BAK/" && cp -p "$MAIN" "$BAK/" || { echo "FATAL 备份失败"; exit 1; }
chown -R zen:zen "$BAK"
cleanup(){ restore; rmdir "$LOCK" 2>/dev/null; }
trap cleanup EXIT
rc_all=0

echo "== 0) 干净件必须先绿（否则后面所有 NC 都是空的）=="
build || { echo "NC178 ABORT：干净构建失败"; exit 1; }
face PASS || { echo "NC178 ABORT：178A 基线不绿，先修面再谈 NC"; exit 1; }

for m in A B C; do
  case $m in
    A) t="注释掉 ApplyConfig 里两处 closeStale 调用 ⇒ 旧的没被关，B 腿必须红";;
    B) t="把身份判定写成同名就关 ⇒ 在用的也被杀，C 腿必须红";;
    C) t="身份戳恒发 0（新旧同号）⇒ 该关的不关，B 腿必须红";;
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
  restore || { echo "NC178 ABORT：臂间还原不自证，后续读数不可信"; exit 1; }
  build || { echo "NC178 ABORT：还原后构建失败"; exit 1; }
done

echo "== Z) 还原后必须重新全绿 =="
face PASS || rc_all=1

trap - EXIT
rm -rf "$BAK"
rmdir "$LOCK" 2>/dev/null
echo "NC178: $([ "$rc_all" = 0 ] && echo OK || echo FAIL)"
exit "$rc_all"
