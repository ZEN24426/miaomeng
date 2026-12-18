#!/bin/bash
# 174A 面自检 + 三条反向对照（重构 Step2-⑤，任务 #83：枚举相等改 ordinal）。
# 本面锁的是「ordinal 比较 ≡ 旧的 toString 比较」，所以：
#   A 注入 ordinal 非单射 ⇒ 必须红（这正是坑 503 同族的静默错 semantics）
#   B 注入 toString 非单射（将来加 case 复制粘贴忘改字面量）⇒ 必须红
#   C 删掉一个 ordinal 臂 ⇒ 必须 BUILD-FAIL（match 不穷尽）。这条判据在编译层不在断言层，
#     但它是「两份表脱节」最日常的形态，编译器接住了才算真安全；若构建反而成功 ⇒ 判据不成立（坑 489）。
# 反过来说清楚本面**不**咬什么：把 ordinal 的序号整体换序、或把 == 退回 toString 比较，
# 都不改变等价性 ⇒ 面不放红是正确的，别把它当漏洞。
# 纪律：坑 435 绝不与套跑/性能腿并发；坑 468/475 构建与跑测一律 zen；坑 469 只认 cjpm build success；
#      坑 489 判据不红就是没判；坑 499 前置没做齐不许空跑记绿；坑 487 不编辑在跑的 .sh。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
DNS=/home/zen/MiaoMeng/miaomeng/src/constant/dns.cj
FACE=/home/zen/MiaoMeng/verify/src/t_eneq174.cj
MAIN=/home/zen/MiaoMeng/verify/src/main.cj
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
BAK=$O/src174.bak
WANT=${WANT:-6470}

run(){ runuser -u zen -- bash -c "$ENV; $1"; }
# 坑 529 处置：本腿自带 runuser ⇒ 必须 root 启动，非 root 时 run() 只吐
# `runuser: may not be used by non-root users`（无 error 字样），会被下游判据读成假裁决。
if [ "$(id -u)" != 0 ]; then
  echo "FATAL 本脚本内部自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1
fi
run "true" >/dev/null 2>&1 || { echo "FATAL runuser -u zen 通道不通（坑 529）"; exit 1; }

miss=""
grep -q 'func ordinal(): Int64' "$DNS" 2>/dev/null || miss="$miss dns.cj(ordinal 改写尚未入树)"
[ -f "$FACE" ] || miss="$miss t_eneq174.cj(面未入树)"
grep -q '174A' "$MAIN" 2>/dev/null || miss="$miss main.cj(VERIFY_ONLY=174A 未登记)"
if [ -n "$miss" ]; then
  echo "NC174 ABORT：前置未就绪 ⇒$miss"
  echo "  未执行任何判据，不得记绿（坑 499）"
  exit 1
fi
mkdir -p "$BAK" && cp -p "$DNS" "$BAK/dns.cj" || { echo "FATAL 备份失败"; exit 1; }
chown -R zen:zen "$BAK"
restore(){ run "cp -p $BAK/dns.cj $DNS"; chown zen:zen "$DNS"; }

build(){
  local n
  n=$(run "cd /home/zen/MiaoMeng/verify && cjpm build" 2>&1 | tee "$O/nc174.build.tmp" \
      | sed -e 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
  [ "$n" = 1 ] || { echo "BUILD-FAIL（无 cjpm build success，坑 469）"; return 1; }
}

face_red(){
  local tag=$1 out bad p
  out=$(run "cd /home/zen/MiaoMeng/verify && VERIFY_ONLY=174A timeout 600 ./target/release/bin/main" 2>&1)
  bad=$(echo "$out" | grep -c '^FAIL')
  p=$(echo "$out" | grep -oP '^pass=\K[0-9]+' | tail -1)
  echo "  ${tag}：pass=${p:-无} FAIL行=${bad} $(echo "$out" | grep -oE '^RESULT: \w+' | tail -1)"
  echo "$out" | grep '^FAIL' | head -6 | sed 's/^/    /'
  [ "$bad" -gt 0 ] || { echo "  ⇒ 注入 ${tag} 未变红 ⇒ 面没有牙（坑 489）"; return 1; }
  echo "  ⇒ 变红，判据咬得住"
}

patch(){
  run "DNS=$DNS MODE=$1 python3 - <<'PY'
import os
p, mode = os.environ['DNS'], os.environ['MODE']
s = open(p, encoding='utf-8').read()
def sub(s, old, new):
    assert s.count(old) == 1, '锚点不唯一或丢了：%s' % old.strip()[:70]
    return s.replace(old, new)
if mode == 'A':      # DNSHosts 与 DNSNormal 撞成同一个 ordinal ⇒ 两成员被判相等
    s = sub(s, 'case DNSMode.DNSHosts =>\n                return 3',
               'case DNSMode.DNSHosts =>\n                return 0')
elif mode == 'B':    # 两个成员的 toString 撞成同一个字面量（ordinal 仍不同）
    # 同 nc173：字面量的双引号不能直写，payload 外层是双引号 shell 串会被吃掉（坑 516/525）
    q = chr(34)
    s = sub(s, 'case DNSMode.DNSMapping =>\n                return ' + q + 'redir-host' + q,
               'case DNSMode.DNSMapping =>\n                return ' + q + 'hosts' + q)
else:                # C：删掉 DNSMapping 的 ordinal 臂 ⇒ 应触发 match 不穷尽
    s = sub(s, '            case DNSMode.DNSMapping =>\n                return 2\n', '')
open(p, 'w', encoding='utf-8').write(s)
print('patched', mode)
PY"
}

red=0
echo "== 基线：注入前面必须是绿的（否则下面三条红的都无意义）=="
build || { echo "NC174 ABORT：基线构建失败"; restore; exit 1; }
out=$(run "cd /home/zen/MiaoMeng/verify && VERIFY_ONLY=174A timeout 600 ./target/release/bin/main" 2>&1)
p=$(echo "$out" | grep -oP '^pass=\K[0-9]+' | tail -1)
f=$(echo "$out" | grep -oP 'fail=\K[0-9]+' | tail -1)
echo "  基线 pass=$p fail=$f（期望 pass=$WANT fail=0）"
if [ "$p" != "$WANT" ] || [ "$f" != 0 ] || ! echo "$out" | grep -q '^RESULT: PASS'; then
  echo "  ⇒ 基线不达期望 ⇒ 面或改写没跑对，三条注入的判读全部无效（坑 501）"
  echo "$out" | grep '^FAIL' | head -10 | sed 's/^/    /'
  restore; exit 1
fi

for m in A B; do
  echo "== 注入 $m（预期变红）=="
  patch "$m" >/dev/null || { echo "  patch $m 失败 ⇒ 锚点丢失"; red=$((red + 1)); break; }
  if build; then face_red "$m" || red=$((red + 1)); else echo "  $m 构建失败（不该）"; red=$((red + 1)); fi
  restore
done

echo "== 注入 C（预期 BUILD-FAIL：match 不穷尽）=="
patch C >/dev/null || { echo "  patch C 失败"; red=$((red + 1)); }
if build; then echo "  ⇒ C 竟然构建成功 ⇒ 穷尽性没兜住，漏臂会静默降级（坑 489）"; red=$((red + 1));
     else echo "  ⇒ 构建被拒（预期行为）：$(sed -e 's/\x1b\[[0-9;]*m//g' "$O/nc174.build.tmp" | grep -m1 -iE 'not exhaustive|exhaustive|error:')"; fi
restore

echo "== 收尾：还原后必须重新变绿 =="
build && { out=$(run "cd /home/zen/MiaoMeng/verify && VERIFY_ONLY=174A timeout 600 ./target/release/bin/main" 2>&1);
  echo "  $(echo "$out" | grep -E '^pass=' | tail -1)"; echo "$out" | grep -q '^RESULT: PASS' || { echo "  ⇒ 还原后仍红 ⇒ 恢复不彻底"; red=$((red + 1)); }; }
chown zen:zen "$O"/nc174.build.tmp 2>/dev/null; rm -f "$O/nc174.build.tmp"
echo "NC174: $([ "$red" = 0 ] && echo 'OK（基线绿 + A/B 变红 + C 编译拒绝 + 还原绿）' || echo "FAIL（$red 项不符）")"
[ "$red" = 0 ] || exit 1
