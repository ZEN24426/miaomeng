#!/bin/bash
# 批 188 面有牙反证（190A / Step 3-②）：八臂证明"双写对拍"与"读侧无锁"两组主张都不是恒绿。
#
# 与 teeth189a 的形状差别（坑 588：尺子别照抄上一批）：批 187 的反证是"把 src 整件退回改前形状"，
#   而本批的改前形状**没有 RuntimeSnapshot**——退回 HEAD 后 190A 直接编译不过 ⇒ 退件法在这里没落点。
#   所以本批改测"发布点本身"：逐处删掉 publishSnapshot，删谁就必须红谁的专属臂。
#
# 八臂与期望红集合（判据名见 t_snapshot190.cj，面 35 条 = 分组尺 3/12/4/5/7/4）：
#   A1 删 UpdateProxies 的 publish  ⇒ 必红 proxies parity count / proxies parity lookup /
#                                    providers parity count / providers parity lookup（票 25 F6 补的
#                                    逐键内容臂在这里跟着红 ⇒ 证明"只核 size"那版确实少牙）
#   A2 删 UpdateListeners 的 publish ⇒ 必红 listeners parity count + listeners parity lookup
#   A3 删 UpdateRules 的 publish    ⇒ 必红 rules parity count / rules parity payload / subrules parity keys /
#                                    rule-providers parity count / rule-providers parity lookup /
#                                    match leaves snapshot generation intact（票 25 F1 勘正取点后的新牙）
#   A4 删 SetMode 的 publish        ⇒ 必红 mode parity 某条（哪条取决于进入本面的代际，故只钉"含 mode parity"）
#   A5 删 UpdateSniffer 的 publish  ⇒ 必红 dispatcher parity
#   A6 删 SetSniffing 的 publish    ⇒ 必红 sniffing parity
#   A7（面侧）snapProbe 的线程体先走一次持锁公开口 ⇒ **恰红** snapshot read free while scan holds lock 一条
#      其余全绿：证明组 4 的主证不是恒真位。A7 只能改面——若把 currentSnapshot 本身改成持锁，onMatch 的
#      同一临界区内 parityInside 会撞上不可重入的 Mutex（坑 107 已定案）直接挂死，取不到干净红。
#   A8（面侧）ResolveMetadata 之后注入一次 publishSnapshot(RuntimeSnapshot.empty()) ⇒ **恰红**
#      match leaves snapshot generation intact 一条：这条判据测的是"匹配过程不许偷偷重发布"，
#      六条删除臂全都删不到它（它们删的是"该发的没发"，这里要钉的是"不该发的发了"）⇒ 必须另开一臂。
#
# 坑 640（本批首轮实弹踩到的，写死在这里免得下批重犯）：首轮 A7 **永不合格**——它的 must 串
#   `190 snapshot read free while scan holds lock` 同时被写在 NEVER（不许塌）清单里，两条判据互相抵消，
#   于是"有牙"和"不许塌"不可能同时成立。这不是面没牙（实测 A7 恰红那一条），是**尺子自相矛盾**。
#   教训：must/never 是两张手写清单，交叉一次就废一臂 ⇒ 现在 run_arm 进门前先求 must∩never，
#   非空即 FATAL（把"要靠人眼发现"改成"机器当场拒绝"）。面侧臂的 never 另写 NEVER_FACE 而非复用删除臂的。
#
# 每臂三关（坑 489/622）：①"必红"判据全在红集合里；②组 0 三条前提 + 探针存活位不许跟着塌
#   （整片塌 = 尺子串味，说明红是编译或崩溃带出来的）；③恒等式 pass+fail==$WANT 且 fail>=1。
# 收尾 restore 必须还原两件、两工程重建 success=1、sha 与起点一致、复跑 pass=$WANT fail=0。
# 臂间另核一条：六条删除臂的红集合两两不同（同集 ⇒ 这些臂其实由同一次发布供养，没分开放）。
# 判定行（坑 489 + 票 24 F7）：合格臂数从**本轮** $O/teeth190a.<tag>.ok 标记文件数，不从 tee 日志 grep——
#   日志是 `exec > >(tee ...)` 追加打开的，上一轮的同名行会在本轮跑挂时被读成本轮合格；选中臂数另加 sort -u
#   （ARMS 里重复写 A1 会被数成两臂 ⇒ "8 臂闭合"可以是 4 个臂跑两遍）。本腿开跑即清旧 .ok/.red 并归档首轮读数。
#
# 纪律：坑 435/563 本腿会把产品树临时改形，跑前必须确认没有套跑/NC 在飞；坑 529 root 启动、构建与跑测
#   一律 zen 经 runuser；坑 528 还原件已存在即 ABORT；坑 536 零字节读数 FATAL；坑 541 zen 可写/可硬链；
#   坑 561/580 判定行 tee 落盘；坑 469 只认 cjpm build success 恰 1。
set -u
export LC_ALL=C
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
O=${O:-/home/zen/cjtmp/gate/out}
MM=${MM:-/home/zen/MiaoMeng/miaomeng}
VF=${VF:-/home/zen/MiaoMeng/verify}
T=$MM/src/tunnel/tunnel.cj
F=$VF/src/t_snapshot190.cj
BK=$O/tunnel.cj.post191
BKF=$O/t_snapshot190.cj.post191
WANT=${WANT:-35}
WANT_ARMS=${WANT_ARMS:-8}
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

exec > >(tee "$O/teeth190a.log") 2>&1
mkdir -p "$O"
[ "$(id -u)" = 0 ] || { echo "FATAL 本腿必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
run "true" >/dev/null 2>&1 || { echo "FATAL runuser -u zen 通道不通（坑 529）"; exit 1; }
[ -s "$BK" ] && { echo "ABORT：$BK 已存在（坑 528 不覆盖还原件）"; exit 1; }
[ -s "$BKF" ] && { echo "ABORT：$BKF 已存在（坑 528 不覆盖还原件）"; exit 1; }
# 互斥闸（坑 435/563）：只认**真在跑的腿**，不认命令行里刚好提到这些文件名的旁观者。
#   上一版写的是 `pgrep -f '...|nc19[0-9]\.'`，结果一条 `until [ -s out/nc191.py ]` 的监视器
#   就把本腿判成"NC 在飞"而 ABORT（坑 586 同族：台架自锁）。所以①锚定"解释器 + 脚本名"的形状，
#   ②按进程组排除自己这一族（含启动我的那条 bash -c 包装），③跑测二进制只认 argv 结尾。
MYPG=$(ps -o pgid= -p $$ | tr -d ' ')
pids_of(){ pgrep -f "$1" 2>/dev/null | while read -r p; do
             g=$(ps -o pgid= -p "$p" 2>/dev/null | tr -d ' '); [ -z "$g" ] && continue
             [ "$g" = "$MYPG" ] && continue; printf '%s\n' "$p"; done; }
BUSY=$( { pids_of '(^|[[:space:]]/|[[:space:]])(bash|sh|python3)([[:space:]]+[^[:space:]]+)*[[:space:]]+[^[:space:]]*(step|close|nc|teeth)[0-9]+[a-z]*\.sh([[:space:]]|$)'
          pids_of 'target/release/bin/main$'
          pids_of '(^|[[:space:]])(runuser[[:space:]]+-[[:space:]]+zen[[:space:]]+--)?bash[[:space:]]+-c[[:space:]].*cjpm[[:space:]]+build'
          pgrep -x cjpm 2>/dev/null; } | sort -u | tr '\n' ' ')
if [ -n "${BUSY// }" ]; then
  echo "ABORT：疑似有套跑/入树/NC 腿在飞（坑 435/563），本腿要临时改形产品树 pids=$(echo $BUSY)"
  for p in $BUSY; do printf '    %s\n' "$(tr '\0' ' ' < /proc/$p/cmdline 2>/dev/null | cut -c1-150)"; done
  exit 1
fi
[ -s "$T" ] && [ -s "$F" ] || { echo "FATAL 待改件零字节（坑 536）"; exit 1; }
cp -p "$T" "$BK"; cp -p "$F" "$BKF"
chown zen:zen "$BK" "$BKF"
SHA_T0=$(sha256sum "$T" | cut -c1-12)
SHA_F0=$(sha256sum "$F" | cut -c1-12)
echo "TEETH190A: 起点 sha tunnel=$SHA_T0 face190=$SHA_F0"
# 发布点形状闸（坑 638 同族）：六臂是"逐处删 publishSnapshot(snap)"，若 src 里冒出第 7 处发布点而本腿
#   没加臂 ⇒ 那处发布永远没人证"删了就红"，账面却是绿的。字面/行级两个口径都钉（字面含定义与注释行，
#   实测本批 行级 6 / 字面 6 / 出现 8；teeth 窗口里行级会掉到 5——那正是被注掉的那一处，故本闸只在起点核一次）。
NPUB_LINE=$(grep -c '^[[:space:]]*publishSnapshot(snap)$' "$T")
NPUB_RAW=$(grep -c 'publishSnapshot(snap)' "$T")
[ "$NPUB_LINE" = 6 ] && [ "$NPUB_RAW" = 6 ] \
  || { echo "FATAL 发布点形状 行级=$NPUB_LINE 字面=$NPUB_RAW ≠ 6/6 ⇒ 六臂覆盖不住现树发布点，先改臂再来跑"; exit 1; }
echo "TEETH190A: 发布点形状 行级=$NPUB_LINE 字面=$NPUB_RAW（六臂各删一处，出现处数 $(grep -c 'publishSnapshot' "$T") 含定义+注释）"
# 本轮读数必须只来自本轮（坑 489）：上一轮的 .ok/.red 若留着，跑挂的臂会被 DUP-CHECK 读成"有读数"、
#   判定行会被 grep 日志的写法读成"合格"。旧读数归档而非删除（首轮记录已在 run190a.run1）。
mkdir -p "$O/run190a.prev"
for f in "$O"/teeth190a.A*.ok "$O"/teeth190a.A*.red; do
  [ -e "$f" ] || continue
  mv -f "$f" "$O/run190a.prev/$(basename "$f").$(date +%s)" \
    || { echo "FATAL 旧读数归档失败：$f"; exit 1; }
done

# 标记口径**开跑自检**（坑 643）：本批首轮八臂全部"有牙且红集合受控"、DUP-CHECK 也 OK，判定行却报
#   "合格 0 臂"——根因是标记用 `: >` 建零字节文件、判定行按 `[ -s ]`（须非零字节）计数，两边口径相反。
#   这是坑 640 的同族（尺子自相矛盾 ⇒ 该臂永不可能合格），而代价是 20 分钟臂跑全烧掉才看出来。
#   故先用**判定行同一把尺**探一次：写带内容的标记、要求 [ -s ] 为真；探不过直接 FATAL，不进臂。
PROBE="$O/teeth190a.PROBE.ok"
printf 'PROBE\n' > "$PROBE" || { echo "FATAL 合格标记写不下去（$PROBE）"; exit 1; }
[ -s "$PROBE" ] || { echo "FATAL 标记落下去是零字节而判定行按 [ -s ] 计数 ⇒ 口径相反，八臂会全被判成不合格（坑 643）"; exit 1; }
rm -f "$PROBE"

DONE=0
restore() {
  local rc=$?
  [ "$DONE" = 1 ] || echo "[RESTORE] 异常退出 rc=$rc，仍执行还原（坑 561）"
  cp -p "$BK" "$T"; cp -p "$BKF" "$F"
  chown zen:zen "$T" "$F"
  local b v
  b=$(run "cd $MM && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
  v=$(run "cd $VF && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
  echo "[RESTORE] 重建 success 行数 main=$b verify=$v（两值都须为 1，坑 469）"
  local st sf
  st=$(sha256sum "$T" | cut -c1-12); sf=$(sha256sum "$F" | cut -c1-12)
  echo "[RESTORE] sha tunnel=$st face190=$sf（须等于起点 $SHA_T0 / $SHA_F0）"
  [ "$st" = "$SHA_T0" ] && [ "$sf" = "$SHA_F0" ] || echo "[RESTORE] FATAL sha 与起点不一致 ⇒ 还原没做净"
  local out
  out=$(run "cd $VF && VERIFY_ONLY=190A timeout 300 ./target/release/bin/main 2>&1" | sed 's/\x1b\[[0-9;]*m//g')
  echo "[RESTORE] 还原后复跑 190A：$(echo "$out" | grep -E '^pass=' | tail -1) $(echo "$out" | grep -E '^RESULT' | tail -1)（须 pass=$WANT fail=0）"
  [ "$DONE" = 1 ] || echo "TEETH190A: NEEDS-LOOK（臂腿未全部走完，见上方判定行）"
}
trap restore EXIT

# del_publish <函数名>：注掉该函数体内那一行 publishSnapshot(snap)（每函数恰一处，已核）。
del_publish() {
  FN=$1 python3 - "$T" <<'PY'
import os, sys
p, fn = sys.argv[1], os.environ["FN"]
s = open(p).read()
i = s.index("public func %s(" % fn)
j = s.index("publishSnapshot(snap)", i)
if s.index("\npublic func ", i + 10) < j:
    print("FATAL 发布点落在下一个 public func 之后，锚点选错"); sys.exit(2)
a = s.rindex("\n", 0, j) + 1
b = s.index("\n", j)
open(p, "w").write(s[:a] + "// TEETH190A " + s[a:b] + s[b:])
print("del_publish %s @line %d" % (fn, s[:j].count("\n") + 1))
PY
  chown zen:zen "$T"
}
# A7：snapProbe 线程体先走一次持锁公开口（等价于"读侧仍要拿锁"）。
patch_face_probe() {
  python3 - "$F" <<'PY'
import sys
p = sys.argv[1]
s = open(p).read()
old = '        let s = tunnel.currentSnapshot()\n        let _ = s.lookupProxy("DIRECT")'
new = '        let _lk = tunnel.IsSniffing() // TEETH190A A7\n' + old
if s.count(old) != 1:
    print("FATAL A7 锚点不唯一 count=%d" % s.count(old)); sys.exit(2)
open(p, "w").write(s.replace(old, new))
print("patch_face_probe -> locking read inside probe")
PY
  chown zen:zen "$F"
}
# A8：ResolveMetadata 之后注入一次"空代重发布"，钉 `match leaves snapshot generation intact`。
#   这条判据测的是"匹配路径不许偷偷换代"，六条删除臂全删不到它（它们证的是"该发的没发"）；
#   而注入点在组 5 末尾、后续只剩收尾发布 ⇒ 期望恰红那一条，红多了就是注入串味。
patch_face_regen() {
  python3 - "$F" <<'PY'
import sys
p = sys.argv[1]
s = open(p).read()
anchor = '    check("190 match no err", ek.isNone(), true)\n'
if s.count(anchor) != 1:
    print("FATAL A8 锚点不唯一 count=%d" % s.count(anchor)); sys.exit(2)
open(p, "w").write(s.replace(anchor, anchor + '    let _a8 = tunnel.publishSnapshot(tunnel.RuntimeSnapshot.empty()) // TEETH190A A8\n'))
print("patch_face_regen -> empty generation republished after match")
PY
  chown zen:zen "$F"
}

# run_arm <tag> <desc> <scope:src|face> <不许塌的位(换行分隔)> <必红的位(换行分隔)>
FAILTAG=""
run_arm() {
  local tag=$1 desc=$2 scope=$3 never=$4 must=$5
  local b v out red n summ
  # 坑 640：must（必红）与 never（不许塌）是两张手写清单，一旦交叉该臂**不可能合格**——首轮 A7 就是这样
  #   自锁的（实测恰红 1 条却被打成 NEEDS-LOOK）。判据名是子串匹配，所以两个方向都要查，
  #   不能只比整行相等（否则 never 写成短前缀时这把尺又没牙了）。
  local m nn cross=""
  while IFS= read -r m; do
    [ -n "$m" ] || continue
    while IFS= read -r nn; do
      [ -n "$nn" ] || continue
      case "$m" in *"$nn"*) cross="$cross [must:$m 命中 never:$nn]";; esac
      case "$nn" in *"$m"*) cross="$cross [never:$nn 命中 must:$m]";; esac
    done <<E_NEVER
$never
E_NEVER
  done <<E_MUST
$must
E_MUST
  if [ -n "$cross" ]; then
    echo "$tag: FATAL must∩never 非空 ⇒ 本臂永不合格（坑 640）：$cross"
    FAILTAG="$FAILTAG $tag"; return 1
  fi
  if [ "$scope" = src ]; then
    b=$(run "cd $MM && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
    [ "$b" = 1 ] || { echo "$tag: BUILD-FAIL main=$b（$desc）"; FAILTAG=$tag; return 1; }
  fi
  v=$(run "cd $VF && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
  [ "$v" = 1 ] || { echo "$tag: BUILD-FAIL verify=$v（$desc）"; FAILTAG=$tag; return 1; }
  out=$(run "cd $VF && VERIFY_ONLY=190A timeout 300 ./target/release/bin/main 2>&1" | sed 's/\x1b\[[0-9;]*m//g')
  summ=$(echo "$out" | grep -E '^pass=' | tail -1)
  echo "$out" | grep -qE '^RESULT' || { echo "$tag: FATAL 无判定行（跑挂了？）$summ"; FAILTAG=$tag; return 1; }
  echo "$summ" | grep -qE "pass=[0-9]+ fail=[0-9]+" || { echo "$tag: FATAL 判定行畸形：$summ"; FAILTAG=$tag; return 1; }
  local pp ff
  pp=$(echo "$summ" | sed -E 's/.*pass=([0-9]+).*/\1/'); ff=$(echo "$summ" | sed -E 's/.*fail=([0-9]+).*/\1/')
  [ $((pp + ff)) -eq "$WANT" ] || { echo "$tag: FATAL 恒等式不成立 $summ（须 $WANT）"; FAILTAG=$tag; return 1; }
  red=$(echo "$out" | grep -E '^FAIL' | sed -E 's/^FAIL[[:space:]]*:?[[:space:]]*//' | sort)
  n=$(printf '%s\n' "$red" | grep -c .)
  printf '%s' "$red" > "$O/teeth190a.$tag.red"
  echo "$tag: desc=$desc $summ 红条数=$n"
  printf '%s\n' "$red" | sed 's/^/    红: /'
  [ "$n" -ge 1 ] || { echo "$tag: NEEDS-LOOK 红集合为空 ⇒ 该处发布没被这条尺钉住（面没牙）"; FAILTAG=$tag; return 1; }
  local m
  while IFS= read -r m; do
    [ -n "$m" ] || continue
    grep -qF "$m" "$O/teeth190a.$tag.red" || { echo "$tag: NEEDS-LOOK 必红判据没红 -> $m"; FAILTAG=$tag; return 1; }
  done <<EOF
$must
EOF
  while IFS= read -r m; do
    [ -n "$m" ] || continue
    if grep -qF "$m" "$O/teeth190a.$tag.red"; then
      echo "$tag: NEEDS-LOOK 前提/无锁位跟着塌 -> $m（整片塌=红来自崩溃而非主张）"; FAILTAG=$tag; return 1
    fi
  done <<EOF
$never
EOF
  case "$tag" in
    A7|A8)
      [ "$n" = 1 ] || { echo "$tag: NEEDS-LOOK 面侧臂须恰红一条，实测 $n（红多了=注入串味，红 0=没牙）"; FAILTAG="$FAILTAG $tag"; return 1; }
      ;;
  esac
  # 标记**必须带内容**：判定行按 `[ -s ]`（非零字节）计数，早前这里写 `: > "$f"` 建的是零字节文件
  #   ⇒ 两边口径相反，八臂全部 OK 也被读成"合格 0 臂"（坑 643，本批首轮实测）。带 tag 前缀还能挡住
  #   同名残留文件冒充本轮读数。
  printf '%s %s red=%s at=%s\n' "$tag" "$summ" "$n" "$(date +%FT%T)" > "$O/teeth190a.$tag.ok" \
    || { echo "$tag: FATAL 合格标记写不下去（判定行改从标记文件计数，坑 489）"; FAILTAG="$FAILTAG $tag"; return 1; }
  [ -s "$O/teeth190a.$tag.ok" ] || { echo "$tag: FATAL 合格标记落下去是零字节 ⇒ 与判定行的 [ -s ] 口径相反（坑 643）"; FAILTAG="$FAILTAG $tag"; return 1; }
  echo "$tag: OK（有牙且红集合受控）"
  return 0
}

export ARMS=${ARMS:-A1 A2 A3 A4 A5 A6 A7 A8}
want(){ case " $ARMS " in *" $1 "*) return 0;; *) echo "$1: SKIP（ARMS 未选）"; return 1;; esac; }

# 删除臂（A1–A6）不许跟着塌的位：组 0 三条前提 + 组 4 的探针存活/无锁/持锁三位。
#   探针两位（alive/started）是新加的**机制前提**：它们若跟着塌，说明红来自崩溃而不是主张（坑 622）。
NEVER='190 empty snapshot
190 snapshot read free when idle
190 snapshot read free while scan holds lock
190 lock probe blocked while scan holds lock
190 lock probe alive when idle
190 lock probe thread started inside window'
# A7 的 must 串正是"持锁窗口内快照读自由"这条 ⇒ 它的 never 清单必须把该条摘掉（坑 640 的根因就在这）。
NEVER_A7='190 empty snapshot
190 snapshot read free when idle
190 lock probe blocked while scan holds lock
190 lock probe alive when idle
190 lock probe thread started inside window'

reset_src(){ cp -p "$BK" "$T"; chown zen:zen "$T"; }
reset_face(){ cp -p "$BKF" "$F"; chown zen:zen "$F"; }

if want A1; then
reset_src
del_publish UpdateProxies
run_arm A1 "删 UpdateProxies 的 publish" src "$NEVER" \
'190 proxies parity count
190 proxies parity lookup
190 providers parity count
190 providers parity lookup' || FAILTAG="$FAILTAG A1"
fi

if want A2; then
reset_src
del_publish UpdateListeners
run_arm A2 "删 UpdateListeners 的 publish" src "$NEVER" \
'190 listeners parity count
190 listeners parity lookup' || FAILTAG="$FAILTAG A2"
fi

if want A3; then
reset_src
del_publish UpdateRules
run_arm A3 "删 UpdateRules 的 publish" src "$NEVER" \
'190 rules parity count
190 rules parity payload
190 subrules parity keys
190 rule-providers parity count
190 rule-providers parity lookup
190 match leaves snapshot generation intact' || FAILTAG="$FAILTAG A3"
fi

if want A4; then
reset_src
del_publish SetMode
run_arm A4 "删 SetMode 的 publish" src "$NEVER" \
'190 mode parity' || FAILTAG="$FAILTAG A4"
fi

if want A5; then
reset_src
del_publish UpdateSniffer
run_arm A5 "删 UpdateSniffer 的 publish" src "$NEVER" \
'190 dispatcher parity' || FAILTAG="$FAILTAG A5"
fi

if want A6; then
reset_src
del_publish SetSniffing
run_arm A6 "删 SetSniffing 的 publish" src "$NEVER" \
'190 sniffing parity' || FAILTAG="$FAILTAG A6"
fi

if want A7; then
reset_src
reset_face
patch_face_probe
run_arm A7 "snapProbe 改走持锁读（面侧）" face "$NEVER_A7" \
'190 snapshot read free while scan holds lock' || FAILTAG="$FAILTAG A7"
reset_face
fi

if want A8; then
reset_src
reset_face
patch_face_regen
run_arm A8 "match 之后注入空代重发布（面侧）" face "$NEVER" \
'190 match leaves snapshot generation intact' || FAILTAG="$FAILTAG A8"
reset_face
fi

# 臂间红集合两两不同（只对六条删除臂核，A7/A8 是面侧不同族）
python3 - "$O" <<'PY'
import os, sys
O = sys.argv[1]
sets = {}
arms = [a for a in os.environ.get("ARMS", "").split() if a in ("A1", "A2", "A3", "A4", "A5", "A6")]
for t in arms:
    p = os.path.join(O, "teeth190a.%s.red" % t)
    if not os.path.exists(p) or os.path.getsize(p) == 0:
        print("DUP-CHECK: FATAL 缺臂读数 %s（坑 536）" % t); sys.exit(3)
    sets[t] = frozenset(x for x in open(p).read().splitlines() if x)
bad = []
ks = sorted(sets)
for i in range(len(ks)):
    for j in range(i + 1, len(ks)):
        if sets[ks[i]] == sets[ks[j]]:
            bad.append("%s==%s" % (ks[i], ks[j]))
if len(sets) < 2:
    print("DUP-CHECK: SKIP 已走删除臂不足两条（ARMS 子集）"); sys.exit(0)
print("DUP-CHECK: 六臂红集合尺 %s" % ", ".join("%s=%d" % (k, len(sets[k])) for k in ks))
if bad:
    print("DUP-CHECK: NEEDS-LOOK 红集合相同 ⇒ 这两处发布由同一次发布供养，尺子没分开放 %s" % bad); sys.exit(3)
print("DUP-CHECK: OK（六臂红集合两两不同）")
PY
[ $? = 0 ] || FAILTAG="$FAILTAG DUP"

DONE=1
# 判定行必须有牙（坑 489 + 票 24 F7 + 坑 640）：
#   ①合格臂数从**本轮** $O/teeth190a.<tag>.ok 标记文件数——早先这里是 `grep -c '^A[1-7]: OK' "$O/teeth190a.log"`，
#     而本腿日志是 `exec > >(tee ...)` 打开的：上一轮留下的同名行会在本轮跑挂时冒充本轮合格（首轮就是这样
#     把 6 臂读成了"6/7"，实际 A7 是被尺子自相矛盾卡死的）。本腿开跑已清旧标记，故计数只可能来自本轮。
#   ②选中臂数另加 sort -u：ARMS="A1 A1 A2..." 里重复的臂名不许凑成"八臂闭合"。
nOk=0; miss=""
for t in $(printf '%s\n' $ARMS | sort -u); do
  # 除了非零字节，还核标记首词是本臂：标记名撞车/别处残留的文件不许凑成"八臂闭合"。
  if [ -s "$O/teeth190a.$t.ok" ] && head -1 "$O/teeth190a.$t.ok" | grep -q "^$t "; then nOk=$((nOk + 1)); else miss="$miss $t"; fi
done
sel=$(printf '%s\n' $ARMS | grep -cE '^A[1-8]$')
selU=$(printf '%s\n' $ARMS | grep -E '^A[1-8]$' | sort -u | wc -l)
if [ "$selU" != "$WANT_ARMS" ] || [ "$nOk" != "$WANT_ARMS" ]; then
  echo "TEETH190A: NEEDS-LOOK 子集/缺臂运行（ARMS 去重 $selU 臂、合格 $nOk 臂、未合格:${miss:-无}，须各 $WANT_ARMS）⇒ 不得读成八臂闭合 ARMS=$ARMS"
elif [ "$sel" != "$selU" ]; then
  echo "TEETH190A: NEEDS-LOOK ARMS 有重名臂（原样 $sel、去重 $selU）⇒ 臂数不是这么凑的（票 24 F7）"
elif [ -z "$FAILTAG" ]; then
  echo "TEETH190A: GREEN（八臂全部有牙：六条删除臂红集合两两不同、面侧两臂各恰红一条、前提与探针位未塌）"
else
  echo "TEETH190A: NEEDS-LOOK 问题臂 = $FAILTAG"
fi
