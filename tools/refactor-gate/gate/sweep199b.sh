#!/bin/bash
# sweep199b：批 196 的 **S3 尺臂重扫腿**（坑 720 的处置件）。
#
# 为什么要单独重扫（而不是复用 sweep199.log）：sweep199 的 S3_verify_before_guard 实测 rc=0、红 0 条。
#   定位后是**注入器没把判定搬成**：它先删掉 KEXG 段，又把同一段插回 `let verifyErr = VerifyHostKey(...)`
#   **之前**——与改前同序，副本只多了一行注释。于是这条臂名义上测"判定排在验签之前"，实际什么都没测。
#   危害不是"少一条红"，而是名单会写成 MUST_S3=（空）或干脆漏掉这条主张 ⇒ 尺子的 kexreply-guard-before-verify
#   这一格是**无牙的绿**（坑 489 反面）。所以必须修注入器再重扫，名单只能来自有牙的那次测量（坑 685）。
#   修形时又踩一条（坑 653 的正面用法）：命中 0 先怀疑探针而不是被测件——本文件首稿写"整段互换"
#   `rep(s, KEXG+VER, VER+KEXG)`，实测锚计数 0。现取行号（尺=`grep -n` 对基线副本）：guard=641、
#   verify=655，**两者不相邻**（中间隔着 x25519Shared/k 计算/…），所以互换成不了锚。改成两步：
#   原位删 guard，再把 guard 整段插到 verify 行**之后**（判定语义仍是"搬到验签之后"，落点由 ③ 现取行号自证）。
#
# 新立的口径（坑 720）：**搬移形反证臂必须先自证"搬成了"再谈红**。判据是现取两个锚的行号比大小，
#   不是 diff 非空——本例的坏注入 diff 也非空（多了一行注释），却恒绿。落点自证失败即 INJECT-FAIL 退出，
#   不许把"没搬成"记成"尺没牙"或"臂零红"。
#
# 只吃副本，不碰产品树：基线副本 + 修形后的 S3 副本各跑一遍 vshape199（秒级，无重建）。
set -u
export LC_ALL=C
G=${G:-/home/zen/cjtmp/gate}
O=$G/out
EXPECT=${SWEEP199B_EXPECT:-/home/zen/cjtmp}
case "$O" in
  "$EXPECT"/*) : ;;
  *) echo "FATAL 落点越界（坑 656）O=$O 不在前缀 $EXPECT 内；沙箱跑请同行前缀赋值 G=/tmp/…" >&2; exit 1 ;;
esac
MM=${MM:-/home/zen/MiaoMeng/miaomeng}
T=$MM/src/transport/ssh/transport.cj
BK=$O/transport.cj.pre199sweep
LOG=$O/sweep199b.log
FINAL_SHA=${FINAL_SHA:-72e38d75d0df}   # 批 196 终形锚（可覆盖）；漂了说明产品树没还原净，重扫作废
# 守卫必须先于任何副作用（坑 656/179③）：此刻 $LOG 还不存在，走 tee 会把 FATAL 痕丢进 stderr 之外
#   还顺手把上一轮的现盘清空。所以这段用**裸 echo + exit**，落点/前置全过之后才 mkdir 并开日志。
gdie(){ printf 'FATAL %s\n' "$*" >&2; exit 1; }
sha12(){ sha256sum "$1" | cut -c1-12; }
[ -f "$BK" ] || gdie "还原件不在盘：$BK（扫测没跑过，基线副本无从建，坑 536）"
[ -f "$G/vshape199.py" ] || gdie "源形尺不在盘：$G/vshape199.py"
pgrep -x cjpm >/dev/null && gdie "有 cjpm 在飞（sweep199 未退净），此刻产品树是被注入的临时形 ⇒ 重扫作废（坑 435）"
SH_T=$(sha12 "$T")
[ "$SH_T" = "$FINAL_SHA" ] || gdie "产品树现盘 $SH_T ≠ 终形 $FINAL_SHA ⇒ 未还原净，不许开重扫（坑 528）"
mkdir -p "$O"; : > "$LOG"
say(){ printf '%s\n' "$*" | tee -a "$LOG"; }
die(){ say "FATAL $*"; exit 1; }
say "[守卫前置自证] cjpm 在飞=$(pgrep -xc cjpm) 产品树现盘 sha12=$SH_T==终形锚（尺=守卫段裸 echo，落此刻才开日志）"
say "[落点自证] LOG=$LOG O=$O 基线件=$BK 产品树现盘 sha12=$SH_T（尺=sha256sum|cut -c1-12）"

build_copy() {  # $1=tag  $2=mode(base|S3) → 落点写全局 TREE，返回值即状态；**不往 stdout 印东西**
  #   （首稿把注入器的话经 `tee -a` 混进命令替换 ⇒ $DB/$D3 变成"注入日志 + 路径"两行，probe 拿到的是半截路径）
  local d="$O/sweep199b.$1.tree"
  TREE=""
  rm -rf "$d"; mkdir -p "$d/src/transport/ssh"
  cp -p "$BK" "$d/src/transport/ssh/transport.cj"
  { MODE=$2 python3 - "$d/src/transport/ssh/transport.cj" <<'PY'
import os, sys
mode = os.environ["MODE"]
t = sys.argv[1]
if mode == "base":
    sys.exit(0)
MARK = "SWEEP199B " + mode
s = open(t).read()

def rep(s, old, new, n=1):
    if s.count(old) != n:
        print("FATAL %s 锚点计数 %d != %d（锚前 40 字=%r）" % (mode, s.count(old), n, old[:40]))
        sys.exit(2)
    return s.replace(old, new, n)

KEXG = "        if (rc.overflowed()) {\n            return Some(Exception(\"ssh: malformed KEX_ECDH_REPLY\"))\n        }\n"
VER = "        let verifyErr = VerifyHostKey(hostKey, sigBlob, h)\n"
# 修形：原位删掉判定，再把整段插到 verifyErr **之后**（sweep199 里错写成插到之前 ⇒ 顺序未变）。
#   标记写成**独立整行注释**而不是行尾注释：verifyErr 那一行必须逐字节不变，否则源形尺对
#   "验签行"的锚可能整条找不到 ⇒ 红的是"锚没了"而不是"次序反了"（坑 720 的红因不纯）。
s = rep(s, KEXG, "")
s = rep(s, VER, VER + "        // " + MARK + " 判定搬到验签之后\n" + KEXG)
open(t, "w").write(s)
print("inject %s ok（副本：判定段搬到 VerifyHostKey 之后）" % mode)
PY
  } >> "$LOG" 2>&1
  local irc=$?
  # 注入器的话已在日志里（坑 653：命中 0 先怀疑探针 ⇒ 失败时必须能看到锚计数实测值）
  [ "$irc" = 0 ] || { tail -n 3 "$LOG" >&2; say "$1: INJECT-FAIL rc=$irc（细节见 $LOG）"; return 2; }
  TREE="$d"
  return 0
}

probe() {  # $1=树目录  → 印 "guard行 verify行"
  python3 - "$1/src/transport/ssh/transport.cj" <<'PY'
import re, sys
ls = open(sys.argv[1], encoding="utf-8").read().splitlines()
g = [i + 1 for i, x in enumerate(ls) if re.search(r'if\s*\(\s*rc\.overflowed\s*\(\s*\)\s*\)', x)]
v = [i + 1 for i, x in enumerate(ls) if re.search(r'\bVerifyHostKey\s*\(hostKey', x)]
print((g[0] if len(g) == 1 else -1), (v[0] if len(v) == 1 else -1))
PY
}

run_ruler() {  # $1=tag $2=树目录
  local sh lines rc red n
  sh=$(sha12 "$2/src/transport/ssh/transport.cj"); lines=$(wc -l < "$2/src/transport/ssh/transport.cj")
  EXPECT_TRANSPORT_SHA="$sh" EXPECT_LINES="$lines" python3 "$G/vshape199.py" "$2" > "$O/sweep199b.$1.vshape" 2>&1
  rc=$?
  red=$(grep -oE '^\[BAD\] vshape199\.[a-z0-9-]+' "$O/sweep199b.$1.vshape" | sed 's/^\[BAD\] //' | sort)
  n=$(printf '%s\n' "$red" | grep -c .)
  printf '%s\n' "$red" > "$O/sweep199b.$1.red"
  say "$1: rc=$rc 红 $n 条（尺=同名 .red 的 grep -c .；副本 sha12=$sh 行数=$lines）"
  printf '%s\n' "$red" | sed 's/^/    红: /' | tee -a "$LOG"
  return $rc
}

# ---- ① 基线副本：不注入，必须 24 条全绿（否则"红来自注入"这个前提不成立，坑 638）----
build_copy base base || die "基线副本构建失败"
DB=$TREE
run_ruler base "$DB" && [ "$(grep -c '^\[BAD\]' "$O/sweep199b.base.vshape")" = 0 ] \
  || die "基线副本非全绿（见 $O/sweep199b.base.vshape）⇒ 副本形制与产品树不等价，本腿作废"
NV=$(grep -oE '^条数 [0-9]+' "$O/sweep199b.base.vshape" | grep -oE '[0-9]+')
say "基线副本：$NV 条全绿（尺=vshape199 自印计数）"

# ---- ② S3 修形臂：先落点自证，再谈红 ----
build_copy S3_verify_before_guard S3 || die "S3 副本注入失败"
D3=$TREE
read -r GB VB <<<"$(probe "$DB")"
read -r GI VI <<<"$(probe "$D3")"
[ "$GB" -gt 0 ] && [ "$VB" -gt 0 ] && [ "$GI" -gt 0 ] && [ "$VI" -gt 0 ] \
  || die "落点自证取不到锚（基线 guard=$GB verify=$VB / 注入后 guard=$GI verify=$VI，各须恰 1 处）⇒ 锚文本变了，先改尺再重扫（坑 653）"
[ "$GB" -lt "$VB" ] || die "基线副本的判定并不在验签之前（$GB vs $VB）⇒ 起点假设错，本臂主张无出处（坑 638）"
[ "$GI" -gt "$VI" ] || die "S3 注入没把判定搬到验签之后（guard=$GI ≤ verify=$VI）⇒ INJECT-FAIL，不许记零红（坑 720）"
say "落点自证：基线 guard=$GB < verify=$VB ｜注入后 guard=$GI > verify=$VI ⇒ 方向确已反转（尺=对副本现取行号）"
run_ruler S3_verify_before_guard "$D3"; rc3=$?
[ $rc3 = 1 ] || die "S3 修形后仍全绿 ⇒ kexreply-guard-before-verify 这条主张无牙（坑 489），须改尺或改臂而不是入名单"
grep -v '^$' "$O/sweep199b.S3_verify_before_guard.red" > "$O/.tmp199b.red"
NS3=$(grep -c . "$O/.tmp199b.red")
[ "$NS3" = 1 ] || die "S3 实测红 $NS3 条（期望恰 1）⇒ 注入连带踩到别的判据，红因不纯（坑 657）"
ONLY=$(cat "$O/.tmp199b.red")
[ "$ONLY" = "vshape199.kexreply-guard-before-verify" ] \
  || die "S3 红名是 [$ONLY] 而非 vshape199.kexreply-guard-before-verify ⇒ 臂测错了主张（坑 657）"
rm -f "$O/.tmp199b.red"

# ---- ③ 旧痕归档（坑 528：不覆盖、不删除，另存后缀）----
#   判据必须是**红条数**而不是**文件是否非空**：扫测里 `printf '%s\n' "$red"` 对空 red 仍写一个换行
#   ⇒ 旧零红痕是"非零字节 / 零红"，用 `-s` 分流会把"零红"读成"与扫测矛盾"（本腿首稿即如此，文案自相矛盾）。
OLD="$O/sweep199.S3_verify_before_guard.red"
ARCH="$O/sweep199.S3_verify_before_guard.red.b196nop"
if [ -f "$OLD" ]; then
  NOLD=$(grep -c . "$OLD")
  NOLD_BYTES=$(wc -c < "$OLD")
  if [ "$NOLD" != 0 ]; then
    say "旧痕实测红 $NOLD 条（字节 $NOLD_BYTES）⇒ 与扫测记录『红 0 条』矛盾，先人工核对再处置，本腿不动它"
  elif [ -e "$ARCH" ]; then
    say "旧零红痕已归档：$ARCH（字节 $(wc -c < "$ARCH")）"
  else
    cp -p "$OLD" "$ARCH" || die "归档旧零红痕失败：$OLD → $ARCH"
    say "旧零红痕归档：$ARCH（尺=同名 .red 现取 红 $NOLD 条 / $NOLD_BYTES 字节，非零字节零红即扫测里的空集合写法；保留字节与 mtime 由 cp -p 保证）"
  fi
fi
SH_T2=$(sha12 "$T")
[ "$SH_T2" = "$FINAL_SHA" ] || die "重扫结束时产品树漂了：$SH_T2 vs $FINAL_SHA（本腿声明只吃副本，动过即作废，坑 528）"
chown zen:zen "$LOG" "$O"/sweep199b.* 2>/dev/null
say "SWEEP199B: DONE S3 修形臂红 1 条（$ONLY）｜落点自证 $GB<$VB → $GI>$VI｜基线副本 $NV 条全绿｜产品树未动（$SH_T2）"
exit 0
