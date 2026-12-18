#!/bin/bash
# 173A 面自检 + 三条反向对照（重构 Step2-④，任务 #82）。
# 可测性边界：早返回是纯优化，「走哪条路径」本身不可观测，所以切换路径的注入预期就不红 ——
# 三条 NC 各打在不同**可观测**失误上：区间选错、早返回吐错值、上下界 off-by-one。
# 纪律：坑 435 绝不并发跑两个套跑实例；坑 468/475 构建与跑测一律 zen；坑 469 构建成功只认
#      `cjpm build success`；坑 489 判据不咬就是没判；坑 499 前置没做齐不许空跑记绿；
#      坑 487 运行中的 .sh 不许编辑；坑 500 别拿微基准假信号当性能结论。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
STR=/home/zen/MiaoMeng/miaomeng/src/common/utils/strings.cj
FACE=/home/zen/MiaoMeng/verify/src/t_lower173.cj
MAIN=/home/zen/MiaoMeng/verify/src/main.cj
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
BAK=$O/src173.bak

run(){ runuser -u zen -- bash -c "$ENV; $1"; }

miss=""
grep -q 'func hasAsciiIn' "$STR" 2>/dev/null || miss="$miss strings.cj(早返回尚未入树)"
[ -f "$FACE" ] || miss="$miss t_lower173.cj(面未入树)"
grep -q '173A' "$MAIN" 2>/dev/null || miss="$miss main.cj(VERIFY_ONLY=173A 未登记)"
if [ -n "$miss" ]; then
  echo "NC173 ABORT：前置未就绪 ⇒$miss"
  echo "  未执行任何判据，不得记绿（坑 499）"
  exit 1
fi

build(){
  local n
  n=$(run "cd /home/zen/MiaoMeng/verify && cjpm build" 2>&1 \
      | sed -e 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
  [ "$n" = 1 ] || { echo "BUILD-FAIL（无 cjpm build success 标记，坑 469）"; return 1; }
}

face(){
  local want=$1 out rc bad
  out=$(run "cd /home/zen/MiaoMeng/verify && VERIFY_ONLY=173A timeout 600 ./target/release/bin/main" 2>&1)
  bad=$(echo "$out" | grep -c '^FAIL')
  echo "  $(echo "$out" | grep -E '^pass=' | tr -d '\n')  fail行=$bad"
  echo "$out" | grep '^FAIL' | head -20 | sed 's/^/    /'
  if echo "$out" | grep -q '^RESULT: PASS'; then rc=PASS; else rc=FAIL; fi
  [ "$rc" = "$want" ] || { echo "  ⇒ 期望 $want，实得 $rc：不符"; return 1; }
  echo "  ⇒ 符合期望（$rc）"
}

patch(){
  run "STR=$STR MODE=$1 python3 - <<'PY'
import os
p, mode = os.environ['STR'], os.environ['MODE']
s = open(p, encoding='utf-8').read()
def sub(old, new):
    assert s.count(old) == 1, '锚点不唯一或丢了：%s' % old.strip()[:60]
    return s.replace(old, new)
if mode == 'A':      # 扫描区间挪到小写段：大写再也不会触发改写
    s = sub(s, 'if (!hasAsciiIn(s, 65, 90)) {', 'if (!hasAsciiIn(s, 91, 122)) {')
elif mode == 'B':    # 早返回吐空串：命中快路径的输入被清空
    s = sub(s, '    if (!hasAsciiIn(s, 65, 90)) {\n        return s\n    }',
               '    if (!hasAsciiIn(s, 65, 90)) {\n        return ""\n    }')
else:                # C：上界闭区间写成开区间 ⇒ 恰为 'Z'/'z' 的输入漏掉
    s = sub(s, 'if (v >= lo && v <= hi) {', 'if (v >= lo && v < hi) {')
open(p, 'w', encoding='utf-8').write(s)
print('injected', mode)
PY"
}

restore(){ run "cp -p $BAK/strings.cj $STR; cp -p $BAK/t_lower173.cj $FACE; cp -p $BAK/main.cj $MAIN"; }

mkdir -p "$BAK" || { echo "FATAL 备份目录建不起来"; exit 1; }
cp -p "$STR" "$FACE" "$MAIN" "$BAK/" || { echo "FATAL 备份失败"; exit 1; }
chown -R zen:zen "$BAK"
trap restore EXIT
rc_all=0

echo "== 0) 干净件必须先绿（否则后面所有 NC 都是空的）=="
build || { echo "NC173 ABORT：干净构建失败"; exit 1; }
face PASS || { echo "NC173 ABORT：173A 基线不绿，先修面再谈 NC"; exit 1; }

for m in A B C; do
  case $m in
    A) t="扫描区间错到小写段 ⇒ all-upper/boundary-* 必须红";;
    B) t="早返回吐空串 ⇒ pure-lower/digits-only/fold-* 必须红";;
    C) t="上界开区间 ⇒ boundary-Z / 173B.boundary-z 必须红";;
  esac
  echo "== NC-$m：$t =="
  if patch $m && build; then
    hit=0
    for k in 1 2 3; do
      echo "  第 $k 趟"
      if face FAIL; then hit=1; break; fi
    done
    [ "$hit" = 1 ] || { echo "  ⇒ 3 趟都没红：NC-$m 空洞，判据没牙（坑 489）"; rc_all=1; }
  else
    echo "  ⇒ 注入或构建没成，NC-$m 从未执行 ⇒ 不得记绿（坑 484/489）"; rc_all=1
  fi
  restore; build || { echo "NC173 ABORT：还原后构建失败"; exit 1; }
done

echo "== Z) 还原后必须重新全绿 =="
face PASS || rc_all=1

trap - EXIT
rm -rf "$BAK"
echo "NC173: $([ "$rc_all" = 0 ] && echo OK || echo FAIL)"
exit "$rc_all"
