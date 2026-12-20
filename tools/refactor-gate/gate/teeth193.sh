#!/bin/bash
# TEETH193 —— mb193 这把尺子的反证腿（坑 489：正式腿记绿必须同时交出"注入错形状 ⇒ 当场红"）。
# 四条变异各钉一条判据，外加一条"注释诱饵 ⇒ 不许红"的假红对照（坑 611/647 同族）。
# 变异只落在**沙箱副本**上，绝不碰 /home/zen/cjtmp/stage/bench193.cj 与仓内件（坑 528/656）。
#
#   臂           注入                                    必须命中的红因
#   A_same       锁臂改成与快照臂逐字同一件事             plain 配对差中位必须塌到 30ns 以下（正式腿同尺 ~108）
#   B_dropfield  快照臂少读一个字段                      C3 plain:两臂每连接读数不等
#   C_slowgap    发布节奏从 200µs 改成 50ms（档没建立）   C4 pub<200 ⇒ 竞争档两臂不可比
#   D_modevar    每一代携带递增 mode                      C2 每连接累加值逐轮不一（防 hoist 那条）
#   E_decoy      只加一行注释                            必须仍绿且走到判定行（尺子不得对注释变红）
#
# 判据：红集合与预期**逐条相等**（多红、少红、红错臂都算本腿 FAIL）；臂数由 for 列表实测计数（坑 179①）。
# A_same 是**数值牙**而非退出码牙：它的注入连带改了 walk 对的分母 ⇒ 追它的 rc 或闸B 文案，
# 红因就落在噪声边界上下批复现不了（坑 563）；故它不进红/绿集合，另由 plain 差值断言负责。
set -u
G=${G:-/home/zen/cjtmp/gate}
S=${S:-/home/zen/cjtmp/stage}
SRC=/home/zen/MiaoMeng/miaomeng/tools/refactor-gate/stage/bench193.cj
O=$G/out
W=$G/work193t
EXPECT=${TEETH193_EXPECT:-/home/zen/cjtmp}
LOG=$O/teeth193.log
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

# ---- 守卫先于一切副作用（坑 179/529/656）----
[ "$(id -u)" = 0 ] || { echo "FATAL [TEETH] 必须以 root 启动（内部 runuser 到 zen 调 cjc），uid=$(id -u)"; exit 1; }
case "$O" in
  "$EXPECT"/*) : ;;
  *) echo "FATAL [TEETH] 落点越界（坑 656）O=$O 不在前缀 $EXPECT 内"; exit 1 ;;
esac
exec 9>/tmp/teeth193.lock
flock -n 9 || { echo "FATAL [TEETH] 已有另一条 teeth193 持锁 ⇒ 坑 435"; exit 1; }
mkdir -p "$O" "$W"
chown zen:zen "$W"   # cjc 由 runuser 的 zen 跑，产物目录必须对 zen 可写（坑 484）
: > "$LOG"
rm -f "$W"/*.cj "$W"/*.bin "$W"/*.log
say(){ printf '[TEETH] %s\n' "$*" | tee -a "$LOG"; }
die(){ say "FATAL $*"; exit 1; }

[ -f "$S/bench193.cj" ] || die "缺尺子件 $S/bench193.cj"
[ -f "$SRC" ] || die "缺仓内尺子 $SRC"
[ -f "$G/mb193judge.py" ] || die "缺判定尺 $G/mb193judge.py（牙与正式腿必须同尺，坑 640）"
# 台架尺子 ↔ 仓内尺子必须同源，否则牙试的不是正式腿那把尺
cmp -s "$S/bench193.cj" "$SRC" || die "台架与仓内尺子不同源：$(sha1sum < "$S/bench193.cj" | cut -c1-12) vs $(sha1sum < "$SRC" | cut -c1-12)"
say "落点 O=$O W=$W 尺子 sha12=$(sha1sum < "$S/bench193.cj" | cut -c1-12)（台架==仓内）判定尺=$G/mb193judge.py"

mk(){ # $1=臂名：读 $S/bench193.cj（缩样），写 $W/$1.cj
  local a=$1 f=$W/$1.cj
  sed -e 's/^let REPS: Int64 = 5/let REPS: Int64 = 2/' \
      -e 's/^let CROWD_MS: Int64 = 200/let CROWD_MS: Int64 = 60/' "$S/bench193.cj" > "$f" || die "拷 $a 失败"
  case "$a" in
    A_same)
      python3 - "$f" <<'P1'
import io,sys
p=sys.argv[1]; s=io.open(p,encoding='utf-8').read()
old='''    while (i < CONNS) {
        acc = acc + readFiveLocked()
        i = i + 1
    }
    return acc
}

func armLoad1(): Int64 {'''
new='''    while (i < CONNS) {
        // A_same 变异：锁臂与快照臂做**同一件事** ⇒ 配对差应当掉进轮间散布
        acc = acc + readFive(CURRENT.load())
        i = i + 1
    }
    return acc
}

func armLoad1(): Int64 {'''
if s.count(old)!=1: sys.exit("锚不在（armLock5 主循环）")
io.open(p,'w',encoding='utf-8').write(s.replace(old,new))
P1
      [ $? = 0 ] || die "A_same 注入失败" ;;
    B_dropfield)
      python3 - "$f" <<'P2'
import io,sys
p=sys.argv[1]; s=io.open(p,encoding='utf-8').read()
old='''    acc = acc + s.proxyCount
    acc = acc + s.ruleCount'''
new='''    acc = acc + s.proxyCount   // B_dropfield 变异：少读一个字段 ⇒ 两臂不再同值'''
if s.count(old)!=1: sys.exit("锚不在（readFive 尾部两行）")
io.open(p,'w',encoding='utf-8').write(s.replace(old,new))
P2
      [ $? = 0 ] || die "B_dropfield 注入失败" ;;
    C_slowgap)
      python3 - "$f" <<'P3'
import io,sys
p=sys.argv[1]; s=io.open(p,encoding='utf-8').read()
old='let GAP_NS: Int64 = 200000'
new='let GAP_NS: Int64 = 50000000   // C_slowgap 变异：50ms 一次 ⇒ 60ms 窗口里几乎没竞争'
if s.count(old)!=1: sys.exit("锚不在（GAP_NS）")
io.open(p,'w',encoding='utf-8').write(s.replace(old,new))
P3
      [ $? = 0 ] || die "C_slowgap 注入失败" ;;
    D_modevar)
      python3 - "$f" <<'P4'
import io,sys
p=sys.argv[1]; s=io.open(p,encoding='utf-8').read()
old='''    mode = st.mode
    var i: Int64 = 0'''
new='''    // D_modevar 变异：每一代携带递增 mode ⇒ 每连接累加值逐轮漂移，防 hoist 那条必须抓到
    st.mode = st.mode + 1
    mode = st.mode
    var i: Int64 = 0'''
if s.count(old)!=1: sys.exit("锚不在（publishOnce 取 mode 处）")
io.open(p,'w',encoding='utf-8').write(s.replace(old,new))
P4
      [ $? = 0 ] || die "D_modevar 注入失败" ;;
    E_decoy)
      printf '// E_decoy：只有注释，行为零动 ⇒ 尺子不得变红\n' >> "$f" ;;
    *) die "未知臂 $a" ;;
  esac
  cmp -s "$f" "$S/bench193.cj" && die "$a 的副本与原件全等 ⇒ 注入没落点（坑 638）"
  return 0
}

ARMS="A_same B_dropfield C_slowgap D_modevar E_decoy"
WANT_ARMS=5
WANT_RED="B_dropfield C_slowgap D_modevar"
WANT_GREEN="E_decoy"
NCOUNT=0
REDSET=""
GREENSET=""
for a in $ARMS; do
  NCOUNT=$((NCOUNT + 1))
  mk "$a"
  run "cjc $W/$a.cj -o $W/$a.bin" >/dev/null 2>&1 || die "$a 编译失败（变异破坏了语法，不是被测形状）"
  chown zen:zen "$W/$a.bin" 2>/dev/null
  : > "$W/$a.run.log"; : > "$W/$a.judge.log"
  run "$W/$a.bin" > "$W/$a.run.log" 2>&1 || die "$a 运行失败"
  runuser -u zen -- python3 "$G/mb193judge.py" "$W/$a.run.log" > "$W/$a.judge.log" 2>&1
  rc=$?
  # A_same 不进红/绿集合：它的注入同时把 walk 对的两臂改成同值 ⇒ 闸B 的分母跟着变，
  # 红不红落在噪声边界上（坑 563）。它只由下面那条**数值**断言负责。
  if [ "$a" = A_same ]; then :; elif [ "$rc" = 0 ]; then GREENSET="$GREENSET $a"; else REDSET="$REDSET $a"; fi
  case "$a" in
    A_same)
      # 这条不挂 judge 的退出码，也不挂"未超过噪声底"那句措辞：两臂被改成做同一件事后，
      # 配对差中位本身必须塌掉（正式腿实测 ~108 ns）。缩样副本 REPS=2 噪声大，若去追
      # "judge 是否 FAIL / 闸B 是否顺带触发"，红因就落在噪声边界上 ⇒ 下批复现不了（坑 563 同族）。
      LINE=$(grep -m1 '^闸A\[plain\]' "$W/$a.judge.log")
      [ -n "$LINE" ] || die "A_same 的 judge 输出里没有 闸A[plain] 行（判定行单行断言，坑 648②）"
      MD=$(printf '%s\n' "$LINE" | sed -n 's/^闸A\[plain\] 配对差中位 \(-\{0,1\}[0-9][0-9]*\)\.[0-9]* .*/\1/p')
      [ -n "$MD" ] || die "A_same：从判定行提不出差值中位（整行锚定失败）⇒ 文案漂了：$LINE"
      ABS=${MD#-}
      [ "$ABS" -lt 30 ] || die "A_same 变异（两臂同一件事）后 plain 对仍报 $MD ns ⇒ 闸A 没牙"
      say "A_same ⇒ 配对差塌到 $MD ns/连接（正式腿同尺实测 ~108）⇒ 闸A 的数值确实来自配对相减" ;;
    E_decoy)
      [ "$rc" = 0 ] || die "E_decoy（纯注释）变红 ⇒ 尺子把注释当行为（坑 647）：$(grep -o 'FAIL .*' "$W/$a.judge.log" | head -1 | cut -c1-90)"
      grep -q '^MB193: OK' "$W/$a.judge.log" || die "E_decoy 没走到判定行"
      say "E_decoy ⇒ 绿（注释诱饵不误伤）" ;;
    *)
      [ "$rc" = 1 ] || die "$a 变异后 judge 仍绿 ⇒ 那条判据恒绿（坑 489）"
      grep -q '^MB193: FAIL' "$W/$a.judge.log" || die "$a rc=1 但没有 FAIL 判定行"
      say "$a ⇒ 红：$(grep -o 'MB193: FAIL .*' "$W/$a.judge.log" | head -1 | cut -c1-110)" ;;
  esac
  rm -f "$W/$a.bin"
done

say "臂账（for 列表实测计数）：臂数 $NCOUNT｜红 $(echo $REDSET | wc -w) 条 =${REDSET# }｜绿 $(echo $GREENSET | wc -w) 条 =${GREENSET# }"
[ "$NCOUNT" = "$WANT_ARMS" ] || die "臂数实测 $NCOUNT ≠ 臂表声明 $WANT_ARMS ⇒ 臂表与判据漂移"
[ "${REDSET# }" = "$WANT_RED" ] || die "红集合与预期不等：实测[${REDSET# }] 期望[$WANT_RED]"
[ "${GREENSET# }" = "$WANT_GREEN" ] || die "绿集合与预期不等：实测[${GREENSET# }] 期望[$WANT_GREEN]"
say "TEETH193: OK 臂数 $NCOUNT｜红集合恰为 $WANT_RED｜绿集合恰为 ${GREENSET# }｜A_same 另由数值断言钉（两臂同一件事 ⇒ plain 差塌到 30 ns 以下）"
exit 0
