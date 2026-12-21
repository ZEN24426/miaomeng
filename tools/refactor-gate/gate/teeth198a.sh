#!/bin/bash
# 批 195 面+尺有牙反证（198A / vshape198 / 挂账 #205）：证明「SSH 出站主机密钥验签」这套
# 覆盖不是恒绿的，并且钉住**两条不同层面的主张**。
#
# 为什么要两把尺（这是 #205 与批 194 #176 的关键差别）：
#   · 行为面 198A 测的是 `VerifyHostKey` 这个**纯函数**认不认签名（条数由 $WANT 现取，向量由
#     openssl 4.1.1 外部签、我方验）；它结构上**看不见调用点**——本腿第 §0 条把这句话变成实测（面文件里
#     `handshake` 出现 0 处）。#205 的原缺陷恰恰是"函数在而没人用"（旧 `let _sig = rc.str()`
#     解析完就丢）⇒ 只补面会把 fail-open 遮成绿。
#   · 源形尺 vshape198 钉调用顺序/无条件/实参/归属函数（现取 15 条），它不需要重建，秒级。
#    ⇒ 两把尺的臂各管一层：A/B/C 臂打面（改 key.cj，要重建），D/F/G/H/I 臂打尺（改 transport.cj 副本）。
#
# 红集合**不是推出来的**，是扫测实测（$G/sweep198.sh 定形，$G/sweep198b.sh 在向量补牙后重扫面臂；
# 痕 out/sweep198.<臂>.red 与 out/sweep198b.<臂>.red）。旧 sweep198 的**面臂**红集合已作废——那轮
# sigblob.*/blob.* 挂的是 ecdsa-p521 宿主 blob，删闸后被"类型不匹配"后备门遮成拒 ⇒ 测出来的是假覆盖
# （C1_sigtrail 零红即其表现，新认坑 701）；尺臂只吃 transport.cj 副本，本轮 src 未动，结论仍有效。
#   源形尺臂（15 条尺，BASE 全绿）：
#     D_gate 验签搬进 if(hostKeys.size>0) 内 ⇒ 红 not-in-late-guard + order-monotonic（2 条）
#     F_arg  第三实参换成 hostKey           ⇒ 红 third-arg-is-h（1 条）
#     G_drop 调用整体删除                   ⇒ 红 callsite-exists 后**提前收尾**（尺在第一条就 FATAL 式停）
#     H_after_sessid 验签落到 sessionId 之后 ⇒ 红 order-monotonic + before-sessionid（2 条）
#     I_onlylog 失败只丢弃不返回             ⇒ 红 result-consumed（1 条）
#   行为面臂（面 $WANT 条）：见下表 MUST_*/NEVER_*，逐条来自 out/sweep198b.<臂>.red，不是推演。
#   ⇒ 注意 D_gate 这条：**面全绿而尺红**不是巧合，是"面上没有调用点通道"的直接证据（坑 489 的
#     反面：一条判据供养不了两层主张）。
#
# 每臂三关（坑 489/622/685）：①必红判据全在红集合里；②该臂「不许塌」清单逐条不塌；
#   ③恒等式 pass+fail==$WANT（面）或 条数==$NV（尺）且红臂 fail>=1、诱饵臂零红。
#   $WANT 由面文件实计（N_ROWS+5，与生成器同口径），**不是** grep 'check("hk198/' ——扫测实测
#   那样只得 6（向量判据是插值名 `"hk198/${v.name}"`，字面串压根不在盘上），新认坑 700。
# 臂间另核：红集合 sha256-12 两两不同（同集 ⇒ 注入没分开，一条判定供养两臂）。
# 收尾 restore：还原、两工程重建 success=1、key.cj/transport.cj/198A 三件 sha12 撞起点、
#   复跑 pass=$WANT fail=0、vshape 复跑 $NV 条全绿。
#
# 纪律：坑 435/563 本腿会把产品树临时改形，跑前必须确认没有套跑/入树/NC/扫测在飞；
#   坑 529/693 root 启动、构建与跑测一律 zen 经 runuser，写完立刻 chown；
#   坑 528 还原件已存在即 ABORT；坑 638 注入锚不唯一即 BUILD-FAIL（不许静默没落点）；
#   坑 640 must∩never 非空即 FATAL；坑 648① 臂数与条数一律现取；坑 649 事后补的断言只留干跑痕；
#   坑 651/659 判定行只引串；坑 655 sha12=sha256sum|cut -c1-12 且计数带尺名；
#   坑 656 落点自证（沙箱跑请同行前缀赋值 G=…）；坑 662/668 判定行反抽自证；
#   坑 684 timeout 只能 exec 外部命令（写在 runuser 内层串里）且每臂先验 RESULT 行存在；
#   坑 699（本批立账）「无条件」这类主张不能只查同行词元，必须用括号配平的嵌套锁窗——
#     扫测实测：只查同行的尺，在 D_gate 臂上 15 条只红 1 条（order-monotonic），搬闸形状全绿；
#   源码不留字面反引号（坑 619）。
set -u
export LC_ALL=C
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }
sha12(){ sha256sum "$1" | cut -c1-12; }

G=${G:-/home/zen/cjtmp/gate}
O=$G/out
MM=${MM:-/home/zen/MiaoMeng/miaomeng}
VF=${VF:-/home/zen/MiaoMeng/verify}
K=$MM/src/transport/ssh/key.cj
T=$MM/src/transport/ssh/transport.cj
F=$VF/src/t_hostkey198.cj
BK=$O/key.cj.post195pre
BKT=$O/transport.cj.post195pre
LOG=$O/teeth198a.log

say(){ echo "$@" | tee -a "$LOG"; }
die(){ say "TEETH198A: FATAL $*"; exit 1; }

# ---- §0 落点自证（坑 656）：判定痕与副本必须落在期望目录内，先印再断言 ----
mkdir -p "$O"
[ "$(cd "$O" && pwd)" = "/home/zen/cjtmp/gate/out" ] || die "落点不在台架 out：$(cd "$O" && pwd)（沙箱跑请同行前缀赋值 G=…）"
: > "$LOG"
say "[落点自证] LOG=$LOG  O=$O  尺=teeth198a"

# ---- §1 起点与基数（全部现取，坑 648①/655）----
[ -e "$BK" ] && die "还原件已存在：$BK（上次没还原净，先核对 sha 再手工处置，坑 528）"
[ -e "$BKT" ] && die "还原件已存在：$BKT（同上）"
for f in "$K" "$T" "$F"; do [ -f "$f" ] || die "被测件不在盘：$f"; done
INFLIGHT=$(pgrep -x cjpm 2>/dev/null | tr '\n' ' ')
[ -z "$INFLIGHT" ] || die "有 cjpm 在飞（pid: $INFLIGHT）⇒ 本腿要临时改产品树，必须等它结束（坑 435/563）"
SH_K0=$(sha12 "$K"); SH_T0=$(sha12 "$T"); SH_F0=$(sha12 "$F")
say "起点 sha12：key.cj=$SH_K0 transport.cj=$SH_T0 t_hostkey198.cj=$SH_F0"

N_ROWS=$(grep -c '^    HkVec(' "$F")
WANT=$((N_ROWS + 5))
say "面基数 WANT=$WANT（尺=对 $F 现取 HkVec 行数 $N_ROWS + 前提 3 + 表自洽 2；**不是** grep 'check(\"hk198/'，那样只得 $(grep -c 'check("hk198/' "$F")，坑 700）"

# 面盲区自证：这张面看不见调用点，是结构事实而非运气（D_gate 臂"面全绿"的解释侧）
N_HS=$(grep -c 'handshake' "$F")
N_VK=$(grep -c 'VerifyHostKey' "$F")
[ "$N_HS" = 0 ] || die "面文件里出现 handshake $N_HS 处 ⇒「面测不到调用点」这条前提不再成立，本腿的臂划分要重问"
say "面盲区自证：handshake 出现 $N_HS 处 / VerifyHostKey 出现 $N_VK 处（尺=grep 现取）⇒ 调用点层只能由 vshape198 钉"

# vshape198 的条数由尺子自己印（现取），本腿只吃它的 BAD 名单
[ -f "$G/vshape198.py" ] || die "源形尺不在盘：$G/vshape198.py"

cp -p "$K" "$BK"; cp -p "$T" "$BKT"
restore_clean(){ cp -p "$BK" "$K"; cp -p "$BKT" "$T"; chown zen:zen "$K" "$T"; }

# ---- §2 基线自洽腿：注入前先确认两把尺都绿（否则后面每臂的"红"都无法归因）----
b=$(run "cd $MM && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
v=$(run "cd $VF && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
[ "$b" = 1 ] && [ "$v" = 1 ] || die "基线重建失败 main=$b verify=$v（坑 469 只认 success 恰 1）"
base_out=$(run "cd $VF && VERIFY_ONLY=198A timeout 300 ./target/release/bin/main 2>&1" | sed 's/\x1b\[[0-9;]*m//g')
echo "$base_out" | grep -qE '^RESULT' || die "基线面没判定行（坑 684）"
base_sum=$(echo "$base_out" | grep -E '^pass=' | tail -1)
[ "$base_sum" = "pass=$WANT fail=0" ] || die "基线面非全绿：现取 [$base_sum] 而基数尺算出 [$WANT] ⇒ 基数口径或面注册漂了"
say "基线面：$base_sum OK"
base_shape=$(python3 "$G/vshape198.py" "$MM" 2>&1); src_rc=$?
[ "$src_rc" = 0 ] || { printf '%s\n' "$base_shape" | sed 's/^/    /' | tee -a "$LOG"; die "基线源形尺非全绿 rc=$src_rc"; }
NV=$(printf '%s\n' "$base_shape" | grep -oE '^条数 [0-9]+' | grep -oE '[0-9]+')
[ -n "$NV" ] || die "读不到源形尺条数（判定行畸形：$(printf '%s\n' "$base_shape" | tail -2 | tr '\n' '|')）"
say "基线源形尺：$NV 条全绿（尺=vshape198 自印计数，非写死）"

# ---- §3 注入器 ----
# 面臂（改 key.cj ⇒ 必须重建）
inject_face() {
  restore_clean
  MODE=$1 python3 - "$K" <<'PY'
import os, sys
mode = os.environ["MODE"]
k = sys.argv[1]
MARK = "TEETH198A " + mode

def rep(s, old, new, n=1, mark=True):
    if s.count(old) != n:
        print("FATAL %s 锚点计数 %d != %d（锚前 40 字=%r）" % (mode, s.count(old), n, old[:40])); sys.exit(2)
    if mark and MARK not in new:
        print("FATAL %s 注入串缺标记痕" % mode); sys.exit(2)
    return s.replace(old, new)

s = open(k).read()
if mode == "A_bytes32":
    # ed25519 公钥取法退回本批修掉的缺陷：bytes(32) 读到的是 4 字节长度前缀 + 前 28 字节
    s = rep(s, "        let pubOpt = hc.str()\n",
            "        let pubOpt = hc.bytes(32) // " + MARK + " 缺陷复刻\n")
elif mode == "B_oid":
    # SEC G 两条 OID 的 base-128 退回算错值（132 写成 84 04 而非 81 04）
    s = rep(s, "let oidSecp384r1: Array<Byte> = [0x2b, 0x81, 0x04, 0x00, 0x22]",
            "let oidSecp384r1: Array<Byte> = [0x2b, 0x84, 0x04, 0x00, 0x22] // " + MARK)
    s = rep(s, "let oidSecp521r1: Array<Byte> = [0x2b, 0x81, 0x04, 0x00, 0x23]",
            "let oidSecp521r1: Array<Byte> = [0x2b, 0x84, 0x04, 0x00, 0x23] // " + MARK)
elif mode == "C1_sigtrail":
    # 删掉"签名 blob 尾部残料必须拒"那条闸（sigblob.extra_str 的落点）
    s = rep(s, '    if (sc.off != sigBlob.size) { return Some(Exception("ssh: signature blob has trailing data")) }\n',
            "    // " + MARK + " 尾部残料闸被删\n", mark=False)
elif mode == "C2_hktrail":
    # 删掉 host key 的三处 off != size 闸（ed25519 / rsa / ecdsa 各一条）
    s = rep(s, "if (pubOpt.isNone() || hc.off != hostKey.size) {", "if (pubOpt.isNone()) { // " + MARK + " ed")
    s = rep(s, "if (eOpt.isNone() || nOpt.isNone() || hc.off != hostKey.size) {",
            "if (eOpt.isNone() || nOpt.isNone()) { // " + MARK + " rsa")
    s = rep(s, "if (idOpt.isNone() || pointOpt.isNone() || hc.off != hostKey.size) {",
            "if (idOpt.isNone() || pointOpt.isNone()) { // " + MARK + " ec")
elif mode == "E_decoy":
    s = rep(s, "public func VerifyHostKey(hostKey: Array<Byte>, sigBlob: Array<Byte>,\n",
            "// " + MARK + " 只加一行注释，判定逻辑一字不动。\n"
            "public func VerifyHostKey(hostKey: Array<Byte>, sigBlob: Array<Byte>,\n")
else:
    print("FATAL 未知 mode=%s" % mode); sys.exit(2)
open(k, "w").write(s)
print("inject %s ok（key.cj）" % mode)
PY
  local irc=$?
  chown zen:zen "$K"
  return $irc
}

# 尺臂（改 transport.cj 的副本 ⇒ 不重建，秒级）
inject_shape() {
  local d=$1
  mkdir -p "$d/src/transport/ssh"
  cp -p "$T" "$K" "$d/src/transport/ssh/"
  MODE=$2 python3 - "$d/src/transport/ssh/transport.cj" <<'PY'
import os, sys
mode = os.environ["MODE"]
t = sys.argv[1]
MARK = "TEETH198A " + mode
CALL = "        let verifyErr = VerifyHostKey(hostKey, sigBlob, h)\n        if (verifyErr.isSome()) { return verifyErr }\n"
GATE = "        if (hostKeys.size > 0) {\n"

def rep(s, old, new, n=1):
    if s.count(old) != n:
        print("FATAL %s 锚点计数 %d != %d" % (mode, s.count(old), n)); sys.exit(2)
    return s.replace(old, new)

s = open(t).read()
if mode == "D_gate":
    s = rep(s, CALL + GATE, GATE + "            // " + MARK + " 验签搬进闸内（fail-open 复刻）\n" + CALL)
elif mode == "F_arg":
    s = rep(s, "let verifyErr = VerifyHostKey(hostKey, sigBlob, h)",
            "let verifyErr = VerifyHostKey(hostKey, sigBlob, hostKey) // " + MARK)
elif mode == "G_drop":
    s = rep(s, CALL, "        // " + MARK + " 调用被删（回到 #205 原缺陷）\n")
elif mode == "H_after_sessid":
    s = rep(s, CALL, "        // " + MARK + " 验签从原位移走（落到 sessionId 之后）\n")
    s = rep(s, "        let sessionId = h\n", "        let sessionId = h\n" + CALL)
elif mode == "I_onlylog":
    s = rep(s, "        if (verifyErr.isSome()) { return verifyErr }\n",
            "        // " + MARK + " 失败不返回（只丢弃结果）\n")
else:
    print("FATAL 未知 mode=%s" % mode); sys.exit(2)
open(t, "w").write(s)
PY
  local irc=$?
  [ $irc = 0 ] || { say "$2: INJECT-FAIL（尺臂）"; return 1; }
  return 0
}

# ---- §4 两跑器 ----
FACE=""      # 累计面臂判定串
SHAPE=""     # 累计尺臂判定串
BADTAG=""

face_arm() {                       # 面臂：注入→重建→跑面→对撞红集合
  local tag=$1 desc=$2 mustred=$3 never=$4 zerored=$5
  local m nn red n ff pp out summ
  local -a mustarr=()
  read -ra mustarr <<<"$mustred"
  # 非诱饵臂必须带必红名单：名单为空时"红集合非空"这条闸会静默退化成"只要红就算过"（坑 638 家族）
  if [ "$zerored" != 1 ]; then
    [ "${#mustarr[@]}" -ge 1 ] || die "$tag: 必红名单为空 ⇒ 本臂没有主张可钉（诱饵臂才允许空名单）"
  fi
  for m in "${mustarr[@]}"; do
    for nn in $never; do
      case "$m" in *"$nn"*) die "$tag: must∩never 非空（must=$m ∩ never=$nn）⇒ 本臂永不合格（坑 640）";; esac
      case "$nn" in *"$m"*) die "$tag: must∩never 非空（never=$nn ∩ must=$m）⇒ 本臂永不合格（坑 640）";; esac
    done
  done
  inject_face "$tag" || { say "$tag: INJECT-FAIL"; BADTAG="$BADTAG $tag"; return 1; }
  local b v
  b=$(run "cd $MM && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
  [ "$b" = 1 ] || { say "$tag: BUILD-FAIL main=$b（$desc）"; BADTAG="$BADTAG $tag"; return 1; }
  v=$(run "cd $VF && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
  [ "$v" = 1 ] || { say "$tag: BUILD-FAIL verify=$v（$desc）"; BADTAG="$BADTAG $tag"; return 1; }
  out=$(run "cd $VF && VERIFY_ONLY=198A timeout 300 ./target/release/bin/main 2>&1" | sed 's/\x1b\[[0-9;]*m//g')
  echo "$out" | grep -qE '^RESULT' || { say "$tag: FATAL 无判定行 ⇒ 红集合作废不记零红（坑 684）"; BADTAG="$BADTAG $tag"; return 1; }
  summ=$(echo "$out" | grep -E '^pass=' | tail -1)
  echo "$summ" | grep -qE '^pass=[0-9]+ fail=[0-9]+$' || { say "$tag: FATAL 判定行畸形 [$summ]"; BADTAG="$BADTAG $tag"; return 1; }
  pp=${summ%% *}; pp=${pp#pass=}; ff=${summ##*fail=}
  [ $((pp + ff)) -eq "$WANT" ] || { say "$tag: FATAL 恒等式不成立 [$summ]（须 pass+fail==$WANT）"; BADTAG="$BADTAG $tag"; return 1; }
  red=$(echo "$out" | grep -E '^FAIL' | sed -E 's/^FAIL[[:space:]]*:?[[:space:]]*//' | sort)
  n=$(printf '%s\n' "$red" | grep -c .)
  printf '%s\n' "$red" > "$O/teeth198a.$tag.red"
  [ "$ff" = "$n" ] || { say "$tag: FATAL 两处红计数不一致：判定行 fail=$ff 而 .red 实计 $n 行（坑 648②）"; BADTAG="$BADTAG $tag"; return 1; }
  if [ "$zerored" = 1 ]; then
    [ "$n" = 0 ] || { say "$tag: NEEDS-LOOK 诱饵臂竟红 $n 条（首条 $(printf '%s\n' "$red" | head -1)）⇒ 面把无谓变动放大成红"; BADTAG="$BADTAG $tag"; return 1; }
  else
    [ "$n" -ge 1 ] || { say "$tag: NEEDS-LOOK 红集合为空 ⇒ 这条缺陷形状没被面钉住（面没牙）"; BADTAG="$BADTAG $tag"; return 1; }
  fi
  for m in "${mustarr[@]}"; do
    grep -qxF "$m" "$O/teeth198a.$tag.red" || { say "$tag: NEEDS-LOOK 必红判据没红 -> $m"; BADTAG="$BADTAG $tag"; return 1; }
  done
  for nn in $never; do
    grep -qxF "$nn" "$O/teeth198a.$tag.red" && { say "$tag: NEEDS-LOOK 不许塌的位塌了 -> $nn"; BADTAG="$BADTAG $tag"; return 1; }
  done
  say "$tag: 面臂合格 $desc 红 $n 条（必红 ${#mustarr[@]} 条全中、不许塌 $(printf '%s\n' $never | grep -c .) 条未塌、$(echo "$summ" | grep -oE 'fail=[0-9]+')）"
  FACE="$FACE $tag=$n"
  return 0
}

shape_arm() {                      # 尺臂：副本注入→vshape→对撞 BAD 名单
  local tag=$1 desc=$2 mustred=$3 never=$4
  local d="$O/teeth198a.$tag.tree"
  rm -rf "$d"
  inject_shape "$d" "$tag" || return 1
  local sh lines
  sh=$(sha12 "$d/src/transport/ssh/transport.cj")
  lines=$(wc -l < "$d/src/transport/ssh/transport.cj")
  # 起点闸必须跟着改动件走：否则尺子在 FATAL 处退出，"主张"一条都没跑（假绿，坑 638 家族）
  EXPECT_TRANSPORT_SHA="$sh" EXPECT_LINES="$lines" python3 "$G/vshape198.py" "$d" > "$O/teeth198a.$tag.vshape" 2>&1
  local rc=$?
  [ "$rc" = 0 ] && { say "$tag: NEEDS-LOOK 注入后源形尺仍全绿 ⇒ 该形状没被尺钉住（尺没牙）"; BADTAG="$BADTAG $tag"; return 1; }
  local red n m nn
  red=$(grep -oE '^\[BAD\] vshape198\.[a-z-]+' "$O/teeth198a.$tag.vshape" | sed 's/^\[BAD\] //' | sort)
  n=$(printf '%s\n' "$red" | grep -c .)
  printf '%s\n' "$red" > "$O/teeth198a.$tag.red"
  for m in $mustred; do
    grep -qxF "vshape198.$m" "$O/teeth198a.$tag.red" || { say "$tag: NEEDS-LOOK 必红判据没红 -> vshape198.$m"; BADTAG="$BADTAG $tag"; return 1; }
  done
  for nn in $never; do
    grep -qxF "vshape198.$nn" "$O/teeth198a.$tag.red" && { say "$tag: NEEDS-LOOK 不许塌的位塌了 -> vshape198.$nn"; BADTAG="$BADTAG $tag"; return 1; }
  done
  # 恒等式：尺子自印"条数"与 BAD 行数必须同尺同源
  local printed
  printed=$(grep -oE '^条数 [0-9]+ 通过 [0-9]+ 失败 [0-9]+' "$O/teeth198a.$tag.vshape")
  [ "$(printf '%s' "$printed" | grep -oE '失败 [0-9]+' | grep -oE '[0-9]+')" = "$n" ] \
    || { say "$tag: FATAL 尺子自印失败数与 .red 实计不一致：[$printed] vs $n（坑 648②）"; BADTAG="$BADTAG $tag"; return 1; }
  say "$tag: 尺臂合格 $desc 红 $n 条（$printed）"
  SHAPE="$SHAPE $tag=$n"
  return 0
}

# ---- §5 十臂表（必红名单逐条来自扫测实测，坑 685：面臂=out/sweep198b.<臂>.red，尺臂=out/sweep198.<臂>.vshape）----
# 面臂表（TBD 未填即拒跑）。sweep198b 实测红计：E_decoy 0 / A_bytes32 1 / B_oid 2 / C1_sigtrail 1 / C2_hktrail 3
# （尺=同名 .red 的 grep -c .，WANT=45；痕 out/sweep198b.log，还原后 key.cj sha12=2bf0aa5afa75 与起点同值）。
MUST_A='hk198/ed25519.ok'
NEVER_A='hk198/ed25519.tamper_sig hk198/rsa-sha2-256.ok hk198/ecdsa-sha2-nistp256.ok hk198/sigblob.extra_str'
MUST_B='hk198/ecdsa-sha2-nistp384.ok hk198/ecdsa-sha2-nistp521.ok'
NEVER_B='hk198/ecdsa-sha2-nistp256.ok hk198/ecdsa-sha2-nistp384.tamper_sig hk198/ed25519.ok hk198/rsa-sha2-256.ok'
MUST_C1='hk198/sigblob.extra_str'
NEVER_C1='hk198/sigblob.empty hk198/sigblob.trunc hk198/ed25519.ok hk198/rsa-sha2-256.ok'
MUST_C2='hk198/ed25519.trailing hk198/rsa.trailing hk198/ecdsa.trailing'
NEVER_C2='hk198/sigblob.extra_str hk198/ed25519.ok hk198/ssh-rsa.ok hk198/table.want_mix'
# 尺臂表（已实测）
MUST_D='not-in-late-guard order-monotonic'
NEVER_D='unconditional third-arg-is-h inside-handshake before-sessionid'
MUST_F='third-arg-is-h'
NEVER_F='not-in-late-guard unconditional order-monotonic inside-handshake'
MUST_G='callsite-exists'
NEVER_G=''
MUST_H='order-monotonic before-sessionid'
NEVER_H='not-in-late-guard third-arg-is-h unconditional'
MUST_I='result-consumed'
NEVER_I='not-in-late-guard third-arg-is-h unconditional order-monotonic'

ARMS=(E_decoy A_bytes32 B_oid C1_sigtrail C2_hktrail D_gate F_arg G_drop H_after_sessid I_onlylog)
N=${#ARMS[@]}
[ "$N" = 10 ] || die "臂账不符：ARMS 实测 $N 而声明 10（坑 638/#179：臂数由列表现取并独立断言）"
case "$MUST_A$MUST_B$MUST_C1$MUST_C2" in *TBD*) die "面臂必红名单还是 TBD ⇒ 先跑 $G/sweep198b.sh 拿实测红集合，别拿推演值入判据（坑 685）";; esac

# ---- §6 跑臂 ----
face_arm E_decoy "注释诱饵（语义一字未动）" "" "" 1
face_arm A_bytes32 "ed25519 公钥取法退回 bytes(32)（本批修掉的原缺陷）" "$MUST_A" "$NEVER_A" 0
face_arm B_oid "SEC G 两条 OID 退回 base-128 错值" "$MUST_B" "$NEVER_B" 0
face_arm C1_sigtrail "删签名 blob 尾部残料闸" "$MUST_C1" "$NEVER_C1" 0
face_arm C2_hktrail "删三处 host key 尾部残料闸" "$MUST_C2" "$NEVER_C2" 0
shape_arm D_gate "验签搬进 if(hostKeys.size>0) 内（#205 原形状）" "$MUST_D" "$NEVER_D"
shape_arm F_arg "第三实参从 h 换成 hostKey" "$MUST_F" "$NEVER_F"
shape_arm G_drop "删掉 VerifyHostKey 调用（解析完就丢）" "$MUST_G" "$NEVER_G"
shape_arm H_after_sessid "验签落到 sessionId 之后" "$MUST_H" "$NEVER_H"
shape_arm I_onlylog "失败只丢弃不终止握手" "$MUST_I" "$NEVER_I"

# ---- §7 红集合互异（五臂面 + 五臂尺同盘比对）----
RD=""; NU=0; TOT=0
for tag in "${ARMS[@]}"; do
  [ -f "$O/teeth198a.$tag.red" ] || { say "NEEDS-LOOK $tag 无 .red 落盘"; BADTAG="$BADTAG $tag"; continue; }
  TOT=$((TOT + 1))
  RD="$RD $(sha12 "$O/teeth198a.$tag.red")"
done
NU=$(printf '%s\n' $RD | sort -u | grep -c .)
say "红集合互异 $NU/$TOT（尺=同名 .red 的 sha256-12；诱饵臂空集与其余不撞）"

# ---- §8 还原自证 + 复跑 ----
restore_clean
b=$(run "cd $MM && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
v=$(run "cd $VF && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
[ "$b" = 1 ] && [ "$v" = 1 ] || die "还原后重建失败 main=$b verify=$v"
[ "$(sha12 "$K")" = "$SH_K0" ] || die "还原后 key.cj sha12 漂了：$(sha12 "$K") vs $SH_K0"
[ "$(sha12 "$T")" = "$SH_T0" ] || die "还原后 transport.cj sha12 漂了：$(sha12 "$T") vs $SH_T0"
[ "$(sha12 "$F")" = "$SH_F0" ] || die "面文件被本腿动过：$(sha12 "$F") vs $SH_F0（本腿只该改 src，面是只读对照）"
grep -q 'TEETH198A' "$K" && die "还原后 key.cj 仍留注入痕（坑 536/619）"
grep -q 'TEETH198A' "$T" && die "还原后 transport.cj 仍留注入痕"
out=$(run "cd $VF && VERIFY_ONLY=198A timeout 300 ./target/release/bin/main 2>&1" | sed 's/\x1b\[[0-9;]*m//g')
summ=$(echo "$out" | grep -E '^pass=' | tail -1)
[ "$summ" = "pass=$WANT fail=0" ] || die "还原后复跑非全绿：[$summ]"
python3 "$G/vshape198.py" "$MM" > "$O/teeth198a.shape.restore" 2>&1 || die "还原后源形尺不绿"
NP=$(grep -oE '^条数 [0-9]+' "$O/teeth198a.shape.restore" | grep -oE '[0-9]+')
[ "$NP" = "$NV" ] || die "源形尺条数在腿内漂了：起点 $NV 而还原后 $NP（尺子被改？坑 651）"
say "[RESTORE] 还原复跑 面 $summ / 尺 $NP 条全绿，三件 sha12 与起点逐字同值"

# ---- §9 判定行（模板与尺子单一出处 + 反抽自证，坑 662/668）----
[ -z "$BADTAG" ] || die "有臂不合格：$BADTAG"
NA=$(printf '%s\n' $FACE | grep -c .)
NS=$(printf '%s\n' $SHAPE | grep -c .)
JLINE="TEETH198A: OK 臂数 $N（面臂 $NA 条红串 ${FACE# } / 尺臂 $NS 条红串 ${SHAPE# }）+ 恒等式面 pass+fail==$WANT 尺条数==$NV + 面盲区自证 handshake 出现 $N_HS 处 + 红集合互异 $NU/$TOT + 还原后三件 sha12 与起点同值 $SH_K0/$SH_T0/$SH_F0"
say "$JLINE"
printf '%s\n' "$JLINE" | grep -qE "^TEETH198A: OK 臂数 [0-9]+（面臂 [0-9]+ 条红串( [A-Za-z0-9_]+=[0-9]+)+ / 尺臂 [0-9]+ 条红串( [A-Za-z0-9_]+=[0-9]+)+）" \
  || die "判定行反抽自证失败（模板没匹配上自己的输出，坑 662）"
[ "$(printf '%s\n' "$JLINE" | grep -c '^TEETH198A')" = 1 ] || die "判定行被灌成多行（坑 648②）"
grep -q '^TEETH198A: OK' "$LOG" || die "判定行没落盘（坑 561/580）"
exit 0
