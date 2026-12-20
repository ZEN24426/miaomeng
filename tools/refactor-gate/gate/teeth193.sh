#!/bin/bash
# TEETH193 —— mb193 这把尺子的反证腿（坑 489：正式腿记绿必须同时交出"注入错形状 ⇒ 当场红"）。
# 变异只落在**沙箱副本 / 人造读数副本**上，绝不碰 /home/zen/cjtmp/stage/bench193.cj 与仓内件（坑 528/656）。
#
# 两类臂，分得很清（坑 658）：
#   被测件臂（B/C/D/E）：改 $S/bench193.cj 的沙箱副本 ⇒ 真编译真跑 ⇒ 红/绿挂 judge 退出码；
#   判定尺臂（A_zero/A_sign）：**不碰被测件**，只把正式腿现盘的逐臂读数人造改写后喂给同一把
#     mb193judge.py ⇒ 期望值是**算出来的**（0 与原中位取负），不是量出来的 ⇒ 无计时噪声、逐批复现。
#
#   臂            注入                                        必须命中的红因 / 数值期望
#   A_zero       把 load1 的 nsconn 逐轮换成本轮 lock5 的值    plain 配对差中位必须恰为 0 且判"未超过噪声底"
#   A_sign       lock5 与 load1 的 nsconn 互换                 plain 配对差中位必须恰为 -(原中位) 且仍判"可测"
#   B_dropfield  快照臂少读一个字段                            C3 plain:两臂每连接读数不等
#   C_slowgap    发布节奏从 200µs 改成 50ms（档没建立）         C4 pub<200 ⇒ 竞争档两臂不可比
#   D_modevar    每一代携带递增 mode                            C2 每连接累加值逐轮不一（防 hoist 那条）
#   E_decoy      只加一行注释                                  必须仍绿且走到判定行（尺子不得对注释变红）
#
# 判据：红集合与预期**逐条相等**（多红、少红、红错臂都算本腿 FAIL）；臂数由 for 列表实测计数（坑 179①）。
#
# 为什么 **A_same 被删**（本批实测三连，不遮）：A_same 把两臂改成做同一件事，期望"plain 差塌到 30 ns 以下"。
# 三轮实测 -20 / -14 / **-31** ⇒ 门限与计时噪声同量级（正式腿轮间极差就有 89），这条牙**逐批不可复现**
# （第三次就红，而红因是噪声不是尺子坏）。数值反证若落在计时噪声尺度上，等价于把判据写成抛硬币（坑 563 同族），
# 故登记 **坑 658：反证的数值期望必须由被测件的输入算出，不得由真机计时测出**，并改造成 A_zero / A_sign 两臂。
set -u
G=${G:-/home/zen/cjtmp/gate}
S=${S:-/home/zen/cjtmp/stage}
SRC=/home/zen/MiaoMeng/miaomeng/tools/refactor-gate/stage/bench193.cj
O=$G/out
W=$G/work193t
EXPECT=${TEETH193_EXPECT:-/home/zen/cjtmp}
SRCRUN=${SRCRUN:-$O/mb193.run.log}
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
# 本仓所有 "sha12/sha256-12" 一律 **sha256 前 12**（order191/close19x 同尺，坑 655）：
# 本件首版误用 sha1sum 印在同一标签下，跨件对拍会失配 ⇒ 已改尺并重跑留痕。
cmp -s "$S/bench193.cj" "$SRC" || die "台架与仓内尺子不同源：$(sha256sum < "$S/bench193.cj" | cut -c1-12) vs $(sha256sum < "$SRC" | cut -c1-12)（尺=sha256 前 12）"
# 判定尺臂吃的是正式腿现盘：缺它或它不是六臂×5 轮，A_zero/A_sign 就没有"算得出期望值"的地基
[ -f "$SRCRUN" ] || die "缺正式腿逐臂读数盘 $SRCRUN（判定尺臂的输入地基；沙箱跑请同行前缀赋值 SRCRUN=…）"
NRUN=$(grep -c '^arm=' "$SRCRUN")
[ "$NRUN" = 30 ] || die "$SRCRUN 的逐臂行数 $NRUN ≠ 30 ⇒ 不是正式腿那把尺的完整读数，A_zero/A_sign 作废"
say "落点 O=$O W=$W 尺子 sha256-12=$(sha256sum < "$S/bench193.cj" | cut -c1-12)（台架==仓内）判定尺=$G/mb193judge.py 尺臂输入=$SRCRUN（逐臂 $NRUN 行）"

mk(){ # $1=臂名：读 $S/bench193.cj（缩样），写 $W/$1.cj
  local a=$1 f=$W/$1.cj
  sed -e 's/^let REPS: Int64 = 5/let REPS: Int64 = 2/' \
      -e 's/^let CROWD_MS: Int64 = 200/let CROWD_MS: Int64 = 60/' "$S/bench193.cj" > "$f" || die "拷 $a 失败"
  case "$a" in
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

# doctor $1=臂名 $2=zero|swap：只改写**读数副本**，被测件与正式腿现盘都不动；顺带把期望值算出来写 $3
doctor(){
  local a=$1 mode=$2 perr=$W/$a.doctor.err
  python3 - "$SRCRUN" "$W/$a.run.log" "$W/$a.expect" "$mode" 2> "$perr" <<'PZ'
import io,re,sys,statistics
src,dst,expf,mode=sys.argv[1:5]
RE=re.compile(r'arm=(\w+) r=(\d+) conns=(-?\d+) nsconn=(-?\d+) pub=(-?\d+) acc=(-?\d+)$')
rows=[]
for l in io.open(src,encoding='utf-8'):
    g=RE.match(l.strip())
    if g: rows.append(g.groups())
L={r[1]:int(r[3]) for r in rows if r[0]=='lock5'}
D={r[1]:int(r[3]) for r in rows if r[0]=='load1'}
if len(L)<2 or len(D)<2: sys.exit("lock5/load1 轮数不足，算不出期望值")
orig=statistics.median([L[k]-D[k] for k in sorted(L,key=int)])
want = 0.0 if mode=='zero' else -orig
# 逐行**原位**改写：SINK= 与空行之类非臂行必须原样留着（judge 靠 SINK 行过 C 门，丢了就恒红）
if mode=='zero':
    new={('load1',r):str(L[r]) for r in L}          # 快照臂读数逐轮换成锁臂的 ⇒ 配对差必须归零
else:
    new={('load1',r):str(L[r]) for r in L}          # 互换：快照臂拿锁臂的读数、锁臂拿快照臂的
    new.update({('lock5',r):str(D[r]) for r in L})   # ⇒ 配对差必须变号（写成各自原值就是恒等映射，没牙）
out=[]; nchg=0
for l in io.open(src,encoding='utf-8'):
    t=l.rstrip('\n'); g=RE.match(t.strip())
    if g:
        k=(g.group(1),g.group(2))
        if k in new:
            # 只数"值真的变了"的行：改写又改回同值不算落点（首版就靠这条假绿）
            nt="arm=%s r=%s conns=%s nsconn=%s pub=%s acc=%s"%(g.group(1),g.group(2),g.group(3),new[k],g.group(5),g.group(6))
            if nt!=t: nchg+=1
            t=nt
    out.append(t)
io.open(dst,'w',encoding='utf-8').write("\n".join(out))
io.open(expf,'w',encoding='utf-8').write("%.1f %.1f\n"%(want,orig))
if nchg==0: sys.exit("改写后没有一行的值真的变了 ⇒ 注入没落点（坑 638）")
if orig==0.0: sys.exit("输入盘的 plain 配对差中位本来就是 0 ⇒ 这条数值牙恒真，没有落点（坑 489）")
# 该变几行是**算**出来的：zero 只动快照臂，swap 两臂都动；本来就同值的轮不改（不算漏）
nz=sum(1 for r in L if L[r]!=D[r])
want_chg=nz if mode=='zero' else 2*nz
if nz==0: sys.exit("两臂读数逐轮本来就同值 ⇒ 这两条数值牙没有落点（坑 489）")
if nchg!=want_chg: sys.exit("改写行数 %d ≠ 应改 %d（nz=%d mode=%s）⇒ 有轮次没落上"%(nchg,want_chg,nz,mode))
PZ
  [ $? = 0 ] || die "$a 的读数改写失败（锚/格式漂了或这条牙恒真，不是被测形状）：$(tr '\n' ' ' < "$perr" | cut -c1-160)"
}

ARMS="A_zero A_sign B_dropfield C_slowgap D_modevar E_decoy"
WANT_ARMS=6
WANT_RED="B_dropfield C_slowgap D_modevar"
WANT_GREEN="E_decoy"
WANT_NUM="A_zero A_sign"
NCOUNT=0
REDSET=""
GREENSET=""
NUMSET=""
for a in $ARMS; do
  NCOUNT=$((NCOUNT + 1))
  : > "$W/$a.judge.log"
  case "$a" in
    A_zero|A_sign)
      # 判定尺臂：不编译、不跑被测件 ⇒ 期望值由 $SRCRUN 的读数**算**出来（0 / -原中位），与机器噪声无关
      if [ "$a" = A_zero ]; then doctor "$a" zero; else doctor "$a" swap; fi
      runuser -u zen -- python3 "$G/mb193judge.py" "$W/$a.run.log" > "$W/$a.judge.log" 2>&1
      rc=$?
      [ "$rc" = 0 ] || die "$a 改写读数后 judge 仍红：$(grep -o 'FAIL .*' "$W/$a.judge.log" | head -1 | cut -c1-110) ⇒ 六臂/同值/pub 这些门被连带打破了，人造输入不成立"
      # die 不能在命令替换里调用（$() 的子 shell 退出≠本脚本退出，FATAL 还会被吞进变量）⇒ 这里内联展开
      LINE=$(grep -m1 '^闸A\[plain\]' "$W/$a.judge.log")
      [ -n "$LINE" ] || die "$a 的 judge 输出里没有 闸A[plain] 行（判定行单行断言，坑 648②）"
      MD=$(printf '%s\n' "$LINE" | sed -n 's/^闸A\[plain\] 配对差中位 \([^ ]*\) ns\/连接 .*$/\1/p')
      [ -n "$MD" ] || die "$a：从判定行提不出差值中位（整行锚定失败）⇒ 文案漂了：$LINE"
      [ -s "$W/$a.expect" ] || die "$a 没算出期望值文件 $W/$a.expect（零字节当场可辨，坑 179②）"
      set -- $(cat "$W/$a.expect"); WANT=$1; ORIG=$2
      [ -n "$WANT" ] && [ -n "$ORIG" ] || die "$a 的期望值文件不是两列（want orig）：$(cat "$W/$a.expect")"
      awk -v x="$MD" -v w="$WANT" 'BEGIN{ d=x-w; if(d<0)d=-d; exit (d<=0.05)?0:1 }' \
        || die "$a：配对差中位实测 $MD ≠ 期望 $WANT（期望由 $SRCRUN 读数算出）⇒ 闸A 的数值不是两臂读数相减得来的"
      NUMSET="$NUMSET $a"
      if [ "$a" = A_zero ]; then
        grep -q '^闸A\[plain\].*未超过噪声底' "$W/$a.judge.log" || die "A_zero：两臂读数被改成逐轮相等却仍判「可测」⇒ 判定尺自己造差"
        say "A_zero ⇒ lock5/load1 读数逐轮对齐后 配对差中位 $MD（期望 $WANT）且判「未超过噪声底」⇒ 闸A 的数确实来自配对相减"
      else
        grep -q '^闸A\[plain\].*可测（差 > 轮间极差）' "$W/$a.judge.log" || die "A_sign：两臂读数互换后判据没跟着翻（原中位取负）⇒ 相减方向没钉住"
        say "A_sign ⇒ 两臂读数互换后 配对差中位 $MD（期望 $WANT＝原中位取负）⇒ 相减方向钉死为「锁臂 − 快照臂」"
      fi
      continue ;;
  esac
  mk "$a"
  cerr="$W/$a.cjc.log"
  run "cjc $W/$a.cj -o $W/$a.bin" > "$cerr" 2>&1 || die "$a 编译失败（变异破坏了语法，不是被测形状）：$(sed -e 's/\x1b\[[0-9;]*m//g' "$cerr" | grep -m2 -A1 'error:' | tr '\n' ' ' | cut -c1-160)｜$W 属主 $(stat -c %U:%G "$W" 2>/dev/null)"
  chown zen:zen "$W/$a.bin" 2>/dev/null
  : > "$W/$a.run.log"
  run "$W/$a.bin" > "$W/$a.run.log" 2>&1 || die "$a 运行失败"
  runuser -u zen -- python3 "$G/mb193judge.py" "$W/$a.run.log" > "$W/$a.judge.log" 2>&1
  rc=$?
  if [ "$rc" = 0 ]; then GREENSET="$GREENSET $a"; else REDSET="$REDSET $a"; fi
  case "$a" in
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

say "臂账（for 列表实测计数）：臂数 $NCOUNT｜红 $(echo $REDSET | wc -w) 条 =${REDSET# }｜绿 $(echo $GREENSET | wc -w) 条 =${GREENSET# }｜数值牙 $(echo $NUMSET | wc -w) 条 =${NUMSET# }"
[ "$NCOUNT" = "$WANT_ARMS" ] || die "臂数实测 $NCOUNT ≠ 臂表声明 $WANT_ARMS ⇒ 臂表与判据漂移"
[ "${REDSET# }" = "$WANT_RED" ] || die "红集合与预期不等：实测[${REDSET# }] 期望[$WANT_RED]"
[ "${GREENSET# }" = "$WANT_GREEN" ] || die "绿集合与预期不等：实测[${GREENSET# }] 期望[$WANT_GREEN]"
[ "${NUMSET# }" = "$WANT_NUM" ] || die "数值牙集合与预期不等：实测[${NUMSET# }] 期望[$WANT_NUM]"
say "TEETH193: OK 臂数 $NCOUNT｜红集合恰为 $WANT_RED｜绿集合恰为 ${GREENSET# }｜数值牙恰为 ${NUMSET# }（期望由正式腿读数算出，非计时测出：坑 658）"
exit 0
