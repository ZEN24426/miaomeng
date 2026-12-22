#!/bin/bash
# 批 197 入树链（脚本号 = 批号 + 3 ⇒ 200）：**轻链**（src 零字节 + verify 新面 1 张 + 台架链件若干）。
#
# ── 分型理由 ──
# 本批挂账 #216：SSH 出站字节层（消息分帧 / KEXINIT 协商表 / KEX_ECDH_REPLY 取字段 / auth 结果分支）
#   在批 194–196 只做了一件"编得过"的握手，**没有任何一条面把线上字节形状本身钉住**：
#   批 195 的签名校验（198A）与批 196 的游标判界（199A）各自吃的是**函数返回值**，
#   而"把 pad 算错一字节""把字符串长度写成负数""把 name-list 的逗号当成终止符"这三类
#   在返回值上全是 `Ok`。故本批只动面树：新增 200A（verify/src/t_sshwire200.cj，
#   937 行 / sha12 f070c70eca56 / 执行态 23 条 / 分组尺 3/5/4/3/4/4）+ main.cj 两处注册（1291→1307）。
# src 侧**零字节**（transport.cj 仍 962 行 / 72e38d75d0df，tunnel.cj 零动）。三条尺由此换向（批 193 同族）：
#   ① lines **不许漂**——facts.lines == baseline.lines == 128409 恒等式（src 只要动一行就当场上红）；
#   ② 基线漂键白名单收缩到两条（head + dirty）：lines / array_index_writes_sites / module_edges 一类
#      只要出现即 FATAL，不再走"带 numstat 出处的归因放行"（坑 637 的方向在这批是反的）；
#   ③ 工件**不重建**（K1 未触发）⇒ 本腿钉"起点工件未漂"，三枚现值撞批 196 收盘锚
#      core 4409a64e3457 / cli f863e9a19150 / wrapper 329280dcb2f1，Δ 账推到 art200。
#
# ── 本批新立的五条闸（写它的理由）──
#   A. §0 改动集**单一出处且落盘**（坑 649 的根治件 chglist.sh 接进判定行）：step 与 close 两腿
#      以前各算各的改动集，中间补一个文档就两边都绿而差异无处显形。本批起 $O/chglist.step200.txt
#      是**唯一出处**，判定行印的件数与该文件末行 n= 必须逐字同值，close200 拿文件做集合差。
#   B. §2 面树归因换口径成"**每一件至少被一把尺抓到**"（时间尺 ∪ 指纹盘差尺，坑 736）：
#      本批实测 200A 面件是 cp -p 落盘的，mtime 22:33:55 比起点提交 afc4574 的 22:37:23 **还早 4 分钟**
#      ⇒ `-newermt @commit_time` 对本批唯一的新交付件先天失明。只靠 mtime 尺会写出"本批只动了 main.cj"
#      这种假话（漏报＝假白名单，坑 638/646）。
#   C. §4c 把扫测现盘与入树 teeth 的 `.red` **逐臂撞等值**，并给扫测加"起点锚行非空且撞锚"的硬闸（坑 685/734/737）：
#      起因是旧 $SB/sweep.b197a 那一轮印的起点锚两个 sha 槽是**空的**（`起点 sha12 transport= 行数=962`），
#      于是它的 T2=6 红名单没有可引用的出处；修复轮（起点锚 72e38d75d0df 非空撞锚）实测 T2=1 红，
#      且 probe200 用同一份注入件在两条管线给出 **P1=P2=1**、两侧 .red 逐字节 SAME ⇒ 旧 6 红作废，
#      teeth200a 的 T2 必红项由 6 条改 1 条（只留 s200/pin.mismatch_with_good_sig）。
#   D. §4d 把 canary 腿的 **dn（dead-or-noteeth）态**写进判定行：T3（废 Cursor 判界）在修复三态尺之后
#      两条腿**同为 DEAD**（sweep/T3.state 与 canary/C2.state 尾串逐字一致：Out of memory），旧轮那个
#      "PASS" 是把「无 RESULT 行」折成 PASS 的假绿（坑 734），不是"另一种实测态"。仍不给 T3 钉死 DEAD 的理由
#      是硬的：判界一废的后果是**进程级**的（按对端长度分配 ⇒ OOM），落 DEAD 还是全绿取决于运行期内存态势，
#      不是判定尺能钉住的量（坑 658）；本批只钉"绝不允许红≥1"与"DEAD/全绿都算该臂闭上"（坑 735）。
#   E. §1d 的**横幅自称条数**对照尺换 python 字节安全口径：本批实测 `LC_ALL=C` 下
#      `grep -oE '// ===== 组[一二三四五六七八九十]+：…'` 这类含 CJK 字符类的尺**按字节取补**，
#      200A 的六条横幅只抽出 4 个数（[3 4 3 4]）⇒ 沿用旧尺等于"对照尺自己漏计"（坑 664 的 CJK 侧）。
#
# ── 保留的纪律闸 ──
#   root 守卫先于一切副作用（坑 179③/529）、落点自证（坑 656）、flock + busy 互斥（坑 435/454/563）、
#   [SELFTEST] 行首锚拒采信（坑 489/659）、判定行逐行 tee + 落盘验（坑 561/580）、
#   三账/八面/面树双尺、order191 九臂现盘自洽 + 牙串、全量三轮基数现取、单面冒烟恒等式、
#   归档不覆盖（坑 528）、判定行「先冻结再逐段反抽」（坑 662/669）、日志与判定行不做字节截断（clip，坑 677h/680）、
#   属主闸进判定行（坑 693）、槽位单表 SPECS + tcheck + 开局往返自校（坑 672/692）。
#
# 纪律（全程有效）：sha12 = sha256sum | cut -c1-12（坑 655）；判定行计数一律现取插值（坑 648①）；
#   整行锚定捕获组 + 单值断言（坑 648②/654）；零字节/缺件即 FATAL 并说明读不到，不许记成 0（坑 536）；
#   前置不齐不许空跑全量记绿（坑 499/649）；多流比较一律 <(...)，禁双 here-string（坑 660）；
#   C locale 下正则字符类只放 ASCII（坑 664），含 CJK 的尺一律走 python（本批 E 条）；
#   源码里不留字面反引号（坑 619）；一条反抽正则的替换段只认 \1..\9，超过 9 组必须拆尺（坑 669）；
#   **跨批出处号不改**：文中 196A／199A／step199.sh／批 193–196 的锚与对照件属别的批次，一律保留原号
#   （坑 651：固化串的出处只在写它的那一批有效，换号会把出处改成假的）。
set -u
export LC_ALL=C

# ---- 守卫①：root（本腿自带 runuser，先于一切副作用，坑 179/529）----
[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }

# ---- 守卫②：落点自证（坑 656）----
G=${G:-/home/zen/cjtmp/gate}
O=$G/out
LOG=$O/step200.log
EXPECT=${STEP200_EXPECT:-/home/zen/cjtmp}
case "$O" in
  "$EXPECT"/*) : ;;
  *) echo "FATAL 落点越界（坑 656）O=$O 不在前缀 $EXPECT 内；沙箱跑请同行前缀赋值 G=… 或 STEP200_EXPECT=…"; exit 1 ;;
esac
# ---- 守卫③：并发互斥（flock + busy 双闸，坑 435）----
exec 9>/tmp/step200.lock
flock -n 9 || { echo "FATAL 已有另一条 step200 持锁 ⇒ 坑 435 不许并发"; exit 1; }
mkdir -p "$O"
: > "$LOG"
say(){ printf '%s\n' "$*" | tee -a "$LOG"; }
die(){ say "FATAL $*"; exit 1; }
chknum(){ local nm=$1 v=$2
  [ -n "$v" ] || { die "抽取值 $nm 为空 ⇒ 上游实印形状变了（坑 646）"; }
  [ "$(printf '%s\n' "$v" | grep -c .)" = 1 ] || { die "抽取值 $nm=[$v] 多行 ⇒ 抽取没整行锚定（坑 648②）"; }
  case "$v" in ''|*[!0-9]*) die "抽取值 $nm=[$v] 非纯数字 ⇒ 抽取式带出了别列（坑 646）";; esac
}
chkhex(){ local nm=$1 v=$2
  [ "${#v}" = 12 ] || { die "抽取值 $nm=[$v] 非 12hex（尺名：字符串长度）⇒ 抽取错位（坑 646）"; }
  case "$v" in *[!0-9a-f]*) die "抽取值 $nm=[$v] 含非 16 进制字符（坑 646）";; esac
}
sha12_of(){ [ -s "$1" ] && sha256sum "$1" | cut -c1-12 || echo MISSING; }
# clip <串> <字符数>：字符安全的截短，只用于给人看的日志/die 前缀（闸 B，坑 677h／尾项 #202）。
# C locale 下 cut -c 与 ${v:0:N} 都按**字节**，含全角的串会被劈成非法 UTF-8（批 193 实测 art196.log:7）。
CSAFE=""
if locale -a 2>/dev/null | grep -qix -e 'C.UTF-8' -e 'C.utf8'; then CSAFE=C.UTF-8; fi
clip(){ local s=$1 n=$2
  [ -n "$CSAFE" ] || { printf '%s' "$s"; return; }
  printf '%s' "$s" | LC_ALL="$CSAFE" cut -c1-"$n"
}

RID="r$(date +%Y%m%d%H%M%S)-$$"
echo "$RID" > "$O/step200.rid"
DONE=0
# 坑 738：还原/兜底逻辑一律提成函数、trap 串只放调用，注册后立刻 trap -p 自证。本件是驱动，
#   异常退出若只留 stderr 一行痕，收盘腿事后无从判断判定行是"没跑"还是"跑坏"（坑 561/580）。
trap_needslook(){
  local rc=$?
  [ "$DONE" = 1 ] || printf 'STEP200: NEEDS-LOOK rid=%s (异常退出 rc=%s @%s，判定行由 trap 兜底，坑 561/580/738)\n' \
    "$RID" "$rc" "$(date +%T)" | tee -a "$LOG"
}
trap 'trap_needslook' EXIT
trap -p EXIT | grep -qF 'trap_needslook' \
  || { printf 'FATAL trap 未装载（trap -p EXIT=[%s]，坑 738）⇒ 本腿异常退出会静默\n' "$(trap -p EXIT)" | tee -a "$LOG"; exit 1; }

REPO=${REPO:-/home/zen/MiaoMeng/miaomeng}
GG=$REPO/tools/refactor-gate/gate
REC=$REPO/tools/refactor-gate/records
GST=$REPO/tools/refactor-gate/stage
VFACEROOT=${VFACEROOT:-/home/zen/MiaoMeng/verify}
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

# ---- 期望锚（出处逐条注明；判定行只插值实测值，坑 648①；本批全部现取于 22:5x–00:0x）----
BASE=${STEP200_BASE:-afc4574}              # 批 196 收盘提交③（基线重定入库）= 本批改动起点
TUN=$REPO/src/tunnel/tunnel.cj
WANT_TLSHA=${WANT_TLSHA:-581983240380}     # tunnel.cj sha256-12（批 189 起未漂）
WANT_TLINES=${WANT_TLINES:-1337}
WANT_NPUB=${WANT_NPUB:-6}                  # 发布点行级 6（出现 8）
WANT_LOCK=${WANT_LOCK:-730}
WANT_TLOCK=${WANT_TLOCK:-25}
WANT_LD=${WANT_LD:-0}                       # S_lockdial 基线 0（批 187 起）⇒ 新增即红
# 本批 src **零字节**：下面三枚是「起点=终点」的**零改动锚**（两侧同值才叫没动，批 193 口径）。
SRC1=src/transport/ssh/transport.cj
WANT_TRA_SHA=${WANT_TRA_SHA:-72e38d75d0df}   # 批 196 收盘形（962 行）——本批必须原样（也是 teeth200a 的还原锚）
WANT_TRA_LINES=${WANT_TRA_LINES:-962}
SRC2=src/transport/ssh/key.cj
WANT_KEY_SHA=${WANT_KEY_SHA:-2bf0aa5afa75}   # 442 行，批 195 起未漂
SRC3=src/adapter/outbound/ssh.cj
WANT_SSH_SHA=${WANT_SSH_SHA:-dcd49fda299e}   # 250 行，批 194 起未漂；本批再加一把零改动尺（三件同锚＝src 没动的第二通道）
# 八张旧面（199A 自批 197 起列入旧面账）——本批全部 sha **不换**
SHA185=${SHA185:-aff532c3dbb6}              # t_realnest185 491 行 / 40 条
SHA189=${SHA189:-59634405ec69}              # t_matchlock189 202 行 / 26 条
SHA190=${SHA190:-756aa1daa8a8}              # t_snapshot190 313 行 / 35 条
SHA195=${SHA195:-63851cb005cf}              # t_delay195 390 行 / 21 条
SHA196=${SHA196:-5f0768c231d8}              # t_sshsess196 275 行 / 12 条
SHA197=${SHA197:-d637fd3fa2b2}              # t_sshsess197 506 行 / 20 条
SHA198=${SHA198:-190bdca829a4}              # t_hostkey198 177 行 / 字面 check 6（执行态 45，基数尺另有其形）
SHA199=${SHA199:-44edfbc19d5d}              # t_cursor199 328 行 / 21 条
FACE200=${FACE200:-$VFACEROOT/src/t_sshwire200.cj}   # 新面（本批唯一新面件，手写件、无生成器）
SHA200_WANT=${SHA200_WANT:-f070c70eca56}    # 200A sha256-12（本批现取；改面必换）
WANT200=${WANT200:-23}                      # 执行态判据数（基数尺 = grep -c 'check("s200/'）
WANT_GROUPS=${WANT_GROUPS:-3/5/4/3/4/4}     # 分组尺：前提 3／happy 5／验签拒绝 4／pin 3／字节层 4／协商+auth 4
FACE200_LINES=${FACE200_LINES:-937}
MAIN200=${MAIN200:-$VFACEROOT/src/main.cj}  # 注册位
MAIN_PRE=${MAIN_PRE:-1291}                  # 注册前 = 批 196 收盘形（起点由 step199.log 的「199A 账」行现取，跨通道对撞）
MAIN_NOW=${MAIN_NOW:-1307}                  # 注册后（§1d 现取撞一次；净 +16 = 两个 hunk）
MAIN_SHA=${MAIN_SHA:-69d48c0b425c}          # 注册后 main.cj sha256-12（§1d 与 §2 的改面尺同值才是"改的就是注册"）
WANT_LINES=${WANT_LINES:-128409}            # src 零字节 ⇒ lines **恒等**（批 196 收盘基线键，out/baseline.json 现取同值）
WANT_SITES=${WANT_SITES:-1897}              # array_index_writes_sites 条数同样**不许漂**：漂了即 src 动过，与 §0 的 src 零字节尺互相戳穿
WANT_WLIST=${WANT_WLIST:-head,dirty}        # 本批漂键白名单收缩到两条（分型理由②）；lines/站点条数出现即 FATAL
ORDER_N=${ORDER_N:-9}                       # order191 臂数（§3 与驱动实测交叉；本批不变）
TE_N=${TE_N:-8}                             # 牙串条数（批 189 起冻结 5 + 追加 3）
TE_SHA_WANT=${TE_SHA_WANT:-c180609b2f4e}    # 牙串 sha12（$O/order191.log 的「牙串」行现取同值）
ORD_DRV_SHA=${ORD_DRV_SHA:-0b04db3a9d2d}    # order191.sh 台架 sha12（§3 另撞"台架==仓内"）
ORD_DRV_LINES=${ORD_DRV_LINES:-266}
EXPECT_FULL=${EXPECT_FULL:-15800}           # 15777（批 196 实测，痕 out/g0.log 三轮）+ 23；只做交叉，判定用现取
ART_FULL196=${ART_FULL196:-15777}           # 起点基数锚：out/g0.log.pre200 的 round1 必须等于它（§6 撞一次，坑 651）
NV199=${NV199:-21}                          # 旧面 199A 基数（批 196 收盘锚），§5b 旁证腿撞一次"旧面未被增删"
# 工件：**本批不重建**（src 零字节，K1 未触发）⇒ 本腿只钉"起点三枚未漂"，Δ 账推到 art200
ARTDIR=${ARTDIR:-/home/zen/MiaoMeng/artifacts/beta1}
ART_CORE=${ART_CORE:-4409a64e3457}          # 批 196 收盘锚（harbor-core-linux-x86_64 / 25481432 B）
ART_CLI=${ART_CLI:-f863e9a19150}            # miaomeng-cli-linux-x86_64 / 25650784 B
ART_WRAP=${ART_WRAP:-329280dcb2f1}          # miaomeng-cli / 550 B
# 台架件锚（§0 钉"改动集有单一出处"、§4/§4c/§4d 消费现盘，都要先撞这些尺本身没漂）
CHGLIST_SH=${CHGLIST_SH:-$G/chglist.sh}
CHGL=${CHGL:-$O/chglist.step200.txt}        # 本腿落盘的改动集（close200 拿它做集合差，坑 649）
CHGLIST_SHA=${CHGLIST_SHA:-707453c7203b}    # 117 行（末行头注释补 pre/padd/pchg 三槽口径＝坑 736 的"不给 PRE 不代表面树零改动"；旧 94f2988ce6e1/116 作废）
SWEEP_SH=${SWEEP_SH:-$G/sweep200.sh}
SWEEP_SHA=${SWEEP_SHA:-4dda2489740a}        # 197 行（含起点锚硬闸 + pre 盘保护 + 臂账闭合闸）
SWEEP_LINES=${SWEEP_LINES:-197}
CANARY_SH=${CANARY_SH:-$G/canary200.sh}
CANARY_SHA=${CANARY_SHA:-b165b87e6518}      # 162 行
CANARY_LINES=${CANARY_LINES:-162}
TEETH_SH=${TEETH_SH:-$G/teeth200a.sh}
TEETH_SHA=${TEETH_SHA:-a6ff8bb4e5dc}        # 356 行（T2 名单 6→1 的定案链见 §0f 与本批记录件 §四；坑 738 把 trap 改成函数形并加装载自证；旧痕 6fa998beb065/354 与 90aa3bfbc29f/343 都在"起点锚非空"闸之前，不作数）
TEETH_LINES=${TEETH_LINES:-356}
PROBE_SH=${PROBE_SH:-$G/probe200.sh}
PROBE_SHA=${PROBE_SHA:-ae24a0658c7c}        # 125 行（对照痕的条数改**现取**：上一版 118/2fdf4dadbf81 把"sweep200 日志 T2=6 红"写进判定痕，而它自己引的 sha 75c570bcc388 对应 1 条＝坑 648①/662；再上一版 104/3a99326e5d23 的还原网根本没装上＝坑 738，101/1d6b03625295 的红数被 say 吸进计数槽＝坑 648②，三版旧痕都不作数）
PROBE_LINES=${PROBE_LINES:-125}
SB=${SB:-/home/zen/cjtmp/stage200}          # 扫测/探针的沙箱根（§4c 只读它的落痕，不重跑）
PRE200=${PRE200:-$O/faces.pre199.txt}       # 起点盘（批 196 固化 139 条，只覆盖 verify/src 一层）
SELF=${STEP200_SELFTEST:-0}
# ---- 判定行模板与抽取尺：单一出处 + 开局自校（坑 672/662）------------------
# 反抽尺写坏的方向是「恒红」，而本腿的重活排在后面（重建 + 全量三轮），坏到最后 30 分钟才炸。
# 判定行由 $JTMPL 一处 printf 生成，抽取式 P0..P15 一处定义，开局就用同一组占位值跑往返自校。
# 段数 17（批 196 是 13）：本批把「改动集」与「chglist 单一出处」分两段（A 条）、canary 与扫测各占一段
#   （C/D 条）、面树段加"两把尺都没抓到"一槽（B 条）、台架段后加 trap 闸一段（坑 738）——判定行必须说得出本批新立的闸，否则只是换批号。
# 抽取尺的**字符类一律只放 ASCII**（坑 664 + 本批 E 条）：LC_ALL=C 下 `[^，]` 这类含全角字符的类
#   是按字节取补，会把整段吞掉或漏计（本批在 200A 横幅尺上实测漏 2 个组）。段界一律用字面 ｜ 定界。
JTMPL='STEP200: OK 改动集现取 %s 件（src 恰 %s 件，提交界 %s／未提交 %s 条）｜chglist 单一出处 SAME（盘上 %s 件＝现算 %s 件 起点盘 %s 供 新增 %s／漂离 %s）｜属主闸 在盘 %s 件非 zen:zen 实测 %s 件｜trap 闸 有网 %s 件 形尺过 %s 行 装载过 %s 行 牙 %s｜src 零字节三把尺 +%s/-%s 且 transport/key/ssh 现盘 %s/%s/%s 撞锚，lines %s->%s 恒等｜基线漂键实测 %s 条（%s）⊆ 白名单 %s 条，站点条数 %s->%s 恒等｜三账 %s/%s/%s 零动｜八面 sha 不换 %s/%s/%s/%s/%s/%s/%s/%s｜新面 200A %s 执行态 %s 条 分组 %s 行数 %s｜注册 冒烟 %s 调用点 %s main %s->%s 行｜面树 %s 件 时间尺漂动 %s 件 指纹新增 %s 改面 %s 两把尺都没抓到 %s 件 起点盘 %s 条 现盘 %s 条 对照 %s｜order191 锚 %s 臂 实测 %s/%s/%s 两侧同字节，牙串 %s 条 %s｜teeth200a %s 臂 有判定行 %s DEAD %s 红>=1 %s 诱饵零红 %s 无牙登记 %s 名单对撞 %s 臂 面基数 %s 恒等式 %s 互异 %s/%s 还原 %s/%s 复跑 %s｜canary C 臂红 %s got 带 X %s C2 态 %s；probe200 两管线红 %s/%s 还原复跑 %s/%s ⇒ T3 只钉 dn、T2 名单以起点锚非空且两侧 cmp SAME 那轮为准｜sweep200 臂账实测 %s 臂 态分布 RED %s PASS %s DEAD %s 与入树同名 .red 等值 %s 臂｜工件起点未漂 %s/%s/%s｜全量三轮 pass=%s/轮 fail=0（基数 %s+净增 %s）'
jbuild(){ printf "$JTMPL" "$@"; }
P0='s/^STEP200: OK 改动集现取 ([0-9]+) 件（src 恰 ([0-9]+) 件，提交界 ([0-9a-f]{7})／未提交 ([0-9]+) 条）｜.*/\1 \2 \3 \4/p'
P1='s/^.*｜chglist 单一出处 SAME（盘上 ([0-9]+) 件＝现算 ([0-9]+) 件 起点盘 ([A-Za-z0-9_.-]+) 供 新增 ([0-9]+)／漂离 ([0-9]+)）｜属主闸 .*/\1 \2 \3 \4 \5/p'
P2='s/^.*｜属主闸 在盘 ([0-9]+) 件非 zen:zen 实测 ([0-9]+) 件｜trap 闸 .*/\1 \2/p'
P2B='s/^.*｜trap 闸 有网 ([0-9]+) 件 形尺过 ([0-9]+) 行 装载过 ([0-9]+) 行 牙 ([0-9]+\/[0-9]+)｜src .*/\1 \2 \3 \4/p'
P3='s/^.*｜src 零字节三把尺 \+([0-9]+)\/-([0-9]+) 且 transport\/key\/ssh 现盘 ([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12}) 撞锚，lines ([0-9]+)->([0-9]+) 恒等｜.*/\1 \2 \3 \4 \5 \6 \7/p'
P4='s/^.*｜基线漂键实测 ([0-9]+) 条（([A-Za-z0-9_,.-]+)）⊆ 白名单 ([0-9]+) 条，站点条数 ([0-9]+)->([0-9]+) 恒等｜三账 .*/\1 \2 \3 \4 \5/p'
P5='s/^.*｜三账 ([0-9]+)\/([0-9]+)\/([0-9A-Za-z]+) 零动｜.*/\1 \2 \3/p'
P6='s/^.*｜八面 sha 不换 ([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})｜.*/\1 \2 \3 \4 \5 \6 \7 \8/p'
P7='s/^.*｜新面 200A ([0-9a-f]{12}) 执行态 ([0-9]+) 条 分组 ([0-9]+\/[0-9]+\/[0-9]+\/[0-9]+\/[0-9]+\/[0-9]+) 行数 ([0-9]+)｜.*/\1 \2 \3 \4/p'
P8='s/^.*｜注册 冒烟 ([0-9]+) 调用点 ([0-9]+) main ([0-9]+)->([0-9]+) 行｜.*/\1 \2 \3 \4/p'
P9='s/^.*｜面树 ([0-9]+) 件 时间尺漂动 ([0-9]+) 件 指纹新增 ([0-9]+) 改面 ([0-9]+) 两把尺都没抓到 ([0-9]+) 件 起点盘 ([0-9]+) 条 现盘 ([0-9]+) 条 对照 (SAME|新建固化)｜.*/\1 \2 \3 \4 \5 \6 \7 \8/p'
P10='s/^.*｜order191 锚 ([0-9]+) 臂 实测 ([0-9]+)\/([0-9]+)\/([0-9]+) 两侧同字节，牙串 ([0-9]+) 条 ([0-9a-f]{12})｜.*/\1 \2 \3 \4 \5 \6/p'
# P11/P11B 拆两把尺：sed 的替换段只认 \1..\9（坑 669）。teeth 段有 14 槽 ⇒ 前 9 走 P11、后 5 走 P11B，
#   两侧模式**各自整段重述**（不许用 .* 跨段，否则前一段的同类数字会被后一把尺再抽一次＝同值恒真，坑 668）。
P11='s/^.*｜teeth200a ([0-9]+) 臂 有判定行 ([0-9]+) DEAD ([0-9]+) 红>=1 ([0-9]+) 诱饵零红 ([0-9]+) 无牙登记 ([0-9]+) 名单对撞 ([0-9]+) 臂 面基数 ([0-9]+) 恒等式 ([A-Za-z0-9]+) 互异.*/\1 \2 \3 \4 \5 \6 \7 \8 \9/p'
P11B='s/^.*｜teeth200a [0-9]+ 臂 有判定行 [0-9]+ DEAD [0-9]+ 红>=1 [0-9]+ 诱饵零红 [0-9]+ 无牙登记 [0-9]+ 名单对撞 [0-9]+ 臂 面基数 [0-9]+ 恒等式 [A-Za-z0-9]+ 互异 ([0-9]+)\/([0-9]+) 还原 ([0-9a-f]{12})\/([0-9a-f]{12}) 复跑 ([A-Za-z0-9_/+-]+)｜canary .*/\1 \2 \3 \4 \5/p'
P12='s/^.*｜canary C 臂红 ([0-9]+) got 带 X ([A-Za-z0-9]+) C2 态 ([A-Z]+)；probe200 两管线红 ([A-Za-z0-9]+)\/([A-Za-z0-9]+) 还原复跑 ([A-Za-z0-9]+)\/([A-Za-z0-9]+) ⇒ .*｜sweep200 .*/\1 \2 \3 \4 \5 \6 \7/p'
P13='s/^.*｜sweep200 臂账实测 ([0-9]+) 臂 态分布 RED ([0-9]+) PASS ([0-9]+) DEAD ([0-9]+) 与入树同名 \.red 等值 ([0-9]+) 臂｜.*/\1 \2 \3 \4 \5/p'
P14='s/^.*｜工件起点未漂 ([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})｜全量.*/\1 \2 \3/p'
P15='s/^.*｜全量三轮 pass=([0-9]+)\/轮 fail=0（基数 ([0-9]+)\+净增 ([0-9]+)）$/\1 \2 \3/p'
jextract(){ local L=$1
  { sed -nE "$P0" <<<"$L"; sed -nE "$P1" <<<"$L"; sed -nE "$P2" <<<"$L"; sed -nE "$P2B" <<<"$L"; sed -nE "$P3" <<<"$L"
    sed -nE "$P4" <<<"$L"; sed -nE "$P5" <<<"$L"; sed -nE "$P6" <<<"$L"; sed -nE "$P7" <<<"$L"
    sed -nE "$P8" <<<"$L"; sed -nE "$P9" <<<"$L"; sed -nE "$P10" <<<"$L"
    sed -nE "$P11" <<<"$L"; sed -nE "$P11B" <<<"$L"; sed -nE "$P12" <<<"$L"; sed -nE "$P13" <<<"$L"
    sed -nE "$P14" <<<"$L"; sed -nE "$P15" <<<"$L"; } | tr '\n' ' ' | sed 's/ *$//'
}
# 槽位表：**一张表同时给变量名与类型**，顺序就是 $JTMPL 的 %s 顺序（坑 692）。
#   表长、模板 %s 位数、样板词元数三处各断言一次；段数另有一把 awk -F'｜' 的尺。
# 类型码：d=纯数字 h=sha256 前 12 c=提交界 7 位 g=斜杠分组 s=非空串
SPECS=(
  XNCHG:d XNSRC:d XBASE:c XUNCOM:d
  XCLN:d XCLNOW:d XPREF:s XPADD:d XPCHG:d
  XOWN:d XOWNBAD:d
  XTRAPF:d XTRAPK:d XTRAPR:d XTRAPT:g
  XADD:d XDEL:d XTR:h XKEY:h XSSH:h XLB:d XLN:d
  XKNT:d XKCSV:s XWL:d XSITE0:d XSITE1:d
  XLOCK:d XTLOCK:d XLD:d
  XF1:h XF2:h XF3:h XF4:h XF5:h XF6:h XF7:h XF8:h
  XSHA:h XNST:d XGRP:g XFL:d
  XSMOKE:d XCALL:d XMPRE:d XMNOW:d
  XVFILES:d XDRIFT:d XFXNEW:d XFXCHG:d XMISS:d XPREN:d XCURN:d XVST:s
  XORDN:d XON:d XOP:d XOF:d XTEN:d XTESHA:h
  XTNA:d XTNRES:d XTNDEAD:d XTNRED:d XTNZERO:d XTNNOTE:d XTNCOLL:d XTWANT:d XTNIDE:s
  XTNPAIR:d XTNPAIRN:d XTSHT:h XTSHF:h XTROUT:s
  XCRED:d XCXOK:s XC2ST:s XP1:s XP2:s XPR1:s XPR2:s
  XSWN:d XSWRED:d XSWPASS:d XSWDEAD:d XSWHIT:d
  XAC:h XAL:h XAW:h
  XPASS:d XFBASE:d XPLUS:d
)
VNAMES=(); VTYPES=()
for _sp in "${SPECS[@]}"; do VNAMES+=("${_sp%%:*}"); VTYPES+=("${_sp##*:}"); done
NSPC=${#SPECS[@]}
tcheck(){   # tcheck <词元数组名> <出处说明>：逐槽验形，错位会当场在这里红而不是留给下游
  local -n _arr=$1; local why=$2 i=0 v ty bad
  [ "${#_arr[@]}" = "$NSPC" ] || { say "FATAL $why 词元实测 ${#_arr[@]} ≠ 槽位表 $NSPC（坑 692）"; return 1; }
  for ty in "${VTYPES[@]}"; do
    v=${_arr[$i]}; bad=0
    case $ty in
      d) [[ $v =~ ^[0-9]+$ ]] || bad=1;;
      h) [[ $v =~ ^[0-9a-f]{12}$ ]] || bad=1;;
      c) [[ $v =~ ^[0-9a-f]{7}$ ]] || bad=1;;
      g) [[ $v =~ ^[0-9]+(/[0-9]+)+$ ]] || bad=1;;
      s) [ -n "$v" ] || bad=1;;
      *) say "FATAL 未知类型码 [$ty]（槽 $((i + 1))）⇒ 槽位表本身写坏（坑 646）"; return 1;;
    esac
    [ "$bad" = 0 ] || { say "FATAL $why 第 $((i + 1)) 槽 [${v:0:24}] 不合类型 $ty（尺=tcheck 逐槽正则，坑 646/692）"; return 1; }
    i=$((i + 1))
  done
  return 0
}
# 样板入参：92 个无空格、无百分号的词元（有 % 会撞 printf 的格式位；段数 17，槽数=各段之和）。
# 这些只是**开局往返自校用的假值**（唯一例外是段名/文案本身要与实测同形），不是实测值也不得进判定行（坑 648①）。
DJ=(11 0 afc4574 3
    11 11 faces.pre199.txt 1 1
    24 0 3 3 3 2/2
    0 0 72e38d75d0df 2bf0aa5afa75 dcd49fda299e 128409 128409
    2 head,dirty 2 1897 1897
    730 25 0
    aff532c3dbb6 59634405ec69 756aa1daa8a8 63851cb005cf 5f0768c231d8 d637fd3fa2b2 190bdca829a4 44edfbc19d5d
    f070c70eca56 23 3/5/4/3/4/4 937
    1 2 1291 1307
    140 1 1 1 0 139 140 SAME
    9 9 9 0 8 c180609b2f4e
    9 8 1 6 1 1 9 23 OK 8 0 72e38d75d0df f070c70eca56 pass23/fail0
    3 yes DEAD 1 1 0 0
    9 8 0 1 8
    4409a64e3457 f863e9a19150 329280dcb2f1
    15800 15777 23)
NDJ=${#DJ[@]}
[ "$NDJ" = "$NSPC" ] || die "样板词元实测 $NDJ ≠ 槽位表 $NSPC（尺=数组长度）⇒ 名表与实参脱钩（坑 692）"
[ "$(printf '%s' "$JTMPL" | grep -o '%s' | wc -l)" = "$NDJ" ] \
  || die "模板 %s 位数实测 $(printf '%s' "$JTMPL" | grep -o '%s' | wc -l) ≠ 样板词元 $NDJ ⇒ 判定行会漏位（坑 648②）"
for w in "${DJ[@]}"; do case "$w" in *'%'*) die "样板词元含百分号（[$w]）⇒ 会污染 printf 格式串（坑 669 同族）";; esac; done
DLINE=$(jbuild "${DJ[@]}")
DGOT=$(jextract "$DLINE")
[ "$DGOT" = "${DJ[*]}" ] || {
  say "  样板行：$DLINE"
  say "  抽  出：$DGOT"
  die "判定行抽取尺开局自校不过：抽出 ${#DGOT} 字节而样板 ${#DJ[*]} 字节（首个差异词元位 $(python3 -c "
a='${DJ[*]}'.split(); b='$DGOT'.split()
i=0
while i<min(len(a),len(b)) and a[i]==b[i]: i+=1
print(i+1)")，样板 $(clip "${DJ[*]}" 300) ／ 抽出 $(clip "$DGOT" 300)）⇒ 尺子与文案模板脱钩，本腿不配开跑（坑 672/648②）"; }
NSEGD=$(awk -F'｜' '{print NF}' <<<"$DLINE")
 [ "$NSEGD" = 17 ] || die "样板行段数实测 $NSEGD ≠ 17（尺=awk -F'｜' NF）⇒ 段数锚与判定行结构脱钩（坑 648②）"
[ "$NSPC" = "$NDJ" ] || die "槽位表实测 $NSPC 槽 ≠ 模板/样板 $NDJ 槽（尺=数组长度）⇒ 名表与 %s 位数脱钩（坑 692）"
read -r -a DSAMP <<<"$DGOT"
tcheck DSAMP "样板行反抽" || die "槽位表在样板上不成立 ⇒ 表与抽取尺有一侧坏了，本腿不配开跑（坑 672/692）"
[ "$NDJ" = "$(printf "%s" "$JTMPL" | grep -o "%s" | wc -l)" ] || die "自校后再数一遍 %s 位数与样板词元数不等（$NDJ）⇒ 尺与模板在自校之后又动了（坑 648①）"
say "  判定行往返自校：模板 %s 位数=$NDJ、槽位表 $NSPC 项逐槽验形通过、样板 $NDJ 词元经 jbuild->jextract 逐字回环（段数 $NSEGD/17、首个差异位无；截短走 clip，locale=${CSAFE:-整串}）（坑 672/692）"

say "落点 O=$O LOG=$LOG 前缀要求=$EXPECT RID=$RID selftest=$SELF 仓=$REPO 面树=$VFACEROOT 起点=$BASE"
say "机器 nproc=$(nproc) 负载 $(cat /proc/loadavg) uid=$(id -u)"

# ---- 守卫④：与全量/性能/反证腿互斥（与 step199.sh 同形，本批改三处腿名：sweep200 新立、
#     canary200/probe200 是本批新腿——它们都会 cjpm build，与本腿的 §5/§6 抢同一棵树（坑 435/454/563）。
#     注意 order191\.sh 与 teeth[0-9]+[a-z]*\.sh$ 两条模式**已在表内**，覆盖 teeth200a；probe200 是 .sh 且
#     名字不匹配 teeth 模式，必须单列，否则本腿会在探针还往树里注的时候开跑（假绿方向，坑 638）。----
MYPG=$(ps -o pgid= -p $$ | tr -d ' ')
busy(){ local p g; for p in $(pgrep -f "$1"); do [ "$p" = "$$" ] && continue; g=$(ps -o pgid= -p "$p" 2>/dev/null | tr -d ' '); [ -z "$g" ] && continue; [ "$g" = "$MYPG" ] && continue; return 0; done; return 1; }
BUSY_PATS=( 'run_gate\.sh g0$' 'step[0-9]+[a-z]*\.sh$' 'close[0-9]+[a-z]*\.sh$' 'chain1[0-9][0-9]perf\.sh$'
            'load1[0-9a-z]*\.sh$' 'quiet1[0-9]+\.sh$' 'teeth[0-9]+[a-z]*\.sh$' 'nc[a-z]*[0-9]+\.sh$' 'order191\.sh$'
            'sweep200[a-z]*\.sh$' 'canary200[a-z]*\.sh$' 'probe200[a-z]*\.sh$' )
say "== 守卫) 互斥等待 =="
if [ "$SELF" = 1 ]; then
  say "[SELFTEST] 本轮跳过互斥等待（台架语境自检）⇒ 本日志不得作为入树收盘证据，close 腿据此拒绝采信（坑 489）"
else
  nw=0
  while true; do
    hit=0
    for p in "${BUSY_PATS[@]}"; do busy "$p" && { hit=1; break; }; done
    [ "$hit" = 1 ] || break
    sleep 15; nw=$((nw + 1))
    [ $((nw % 4)) -eq 0 ] && say "  仍在等 $((nw * 15))s：$(pgrep -af 'run_gate\.sh g0$|teeth[0-9]+[a-z]*\.sh$|nc[a-z]*[0-9]+\.sh$|order191\.sh$' | grep -v "^$MYPG " | head -3 | clip 300 | tr '\n' ' ')"
  done
  say "  前序已退出 $(date +%T)（等了 $((nw * 15))s，尺=pgrep -f × BUSY_PATS 实测）"
fi

miss=""

# ============================================================================
say "== 0) 改动集**单一出处**（chglist 落盘）+ 轻链分型断言（src 零字节三把尺）+ 交付件点名 =="
git -C "$REPO" rev-parse --verify HEAD >/dev/null 2>&1 || die "$REPO 里 git 读不到 HEAD ⇒ 改动集尺空转（坑 588）"
git -C "$REPO" cat-file -e "$BASE^{commit}" 2>/dev/null || die "起点 $BASE 在仓内不存在 ⇒ diff 尺空转（坑 646）"
HEAD7=$(git -C "$REPO" rev-parse --short=7 HEAD)
BASE7=$(git -C "$REPO" rev-parse --short=7 "$BASE")

# 0a) 出处件本身必须先撞锚：chglist.sh 是"改动集"这把尺，尺漂了它给的件数就不是本批现取的那个口径（坑 631）。
#     起点盘必须在盘——盘差尺（第三源）没有对照侧时 chglist 会 FATAL，但**空盘**（零覆盖）才是真陷阱（坑 646）。
[ -s "$CHGLIST_SH" ] || die "读不到出处件 $CHGLIST_SH（坑 536）⇒ 改动集没有单一出处，本腿退回自己重算就是坑 649 的原形"
CSHA=$(sha12_of "$CHGLIST_SH"); chkhex CSHA "$CSHA"
[ "$CSHA" = "$CHGLIST_SHA" ] || die "chglist.sh 现盘 $CSHA != 锚 $CHGLIST_SHA ⇒ 本腿开跑后尺又被改过（判定串的口径作废，坑 631）"
[ -s "$PRE200" ] || die "起点盘 $PRE200 缺失/零字节（坑 536）⇒ 盘差尺没有对照侧"
PREN0=$(grep -c . "$PRE200")
[ "$PREN0" -gt 0 ] || die "起点盘 $PRE200 抽不出条目（实测 $PREN0，尺=grep -c .）⇒ 形变了（坑 646）"

# 0b) 落盘出处件（坑 528：本批同名文件已在盘时先留档再重写，不许静默覆盖上一轮的现盘）
if [ -s "$CHGL" ]; then
  ARC="$CHGL.b$(date +%H%M%S)"
  cp -p "$CHGL" "$ARC" && say "  注：$CHGL 在盘，已留档 $(basename "$ARC")（sha12 $(sha12_of "$ARC")）再重取"
fi
PRE="$PRE200" bash "$CHGLIST_SH" "$REPO" "$BASE" "$CHGL" "$VFACEROOT" >"$O/step200.chglist.out" 2>&1 \
  || die "chglist.sh 退出非零（原文见 $O/step200.chglist.out 末两行：$(tail -2 "$O/step200.chglist.out" | tr '\n' '|')）"
[ -s "$CHGL" ] || die "chglist 落盘件 $CHGL 缺失/零字节（坑 536）⇒ 出处件没写成"
CLTAIL=$(grep -c '^# CHGLIST ' "$CHGL")
[ "$CLTAIL" = 1 ] || die "末行标记实测 $CLTAIL 行 ≠ 1（尺=grep -c '^# CHGLIST '）⇒ 出处件被并过两次或半截（坑 648②/660）"
CLN=$(sed -nE 's/^# CHGLIST n=([0-9]+) repo=[0-9a-f]{7} base=[0-9a-f]{7} pre=\S+ padd=[0-9]+ pchg=[0-9]+$/\1/p' "$CHGL")
CLHEAD=$(sed -nE 's/^# CHGLIST n=[0-9]+ repo=([0-9a-f]{7}) base=[0-9a-f]{7} pre=\S+ padd=[0-9]+ pchg=[0-9]+$/\1/p' "$CHGL")
CLBASE=$(sed -nE 's/^# CHGLIST n=[0-9]+ repo=[0-9a-f]{7} base=([0-9a-f]{7}) pre=\S+ padd=[0-9]+ pchg=[0-9]+$/\1/p' "$CHGL")
CLPRE=$(sed -nE 's/^# CHGLIST n=[0-9]+ repo=[0-9a-f]{7} base=[0-9a-f]{7} pre=([A-Za-z0-9_.-]+) padd=[0-9]+ pchg=[0-9]+$/\1/p' "$CHGL")
CLADD=$(sed -nE 's/^# CHGLIST n=[0-9]+ repo=[0-9a-f]{7} base=[0-9a-f]{7} pre=\S+ padd=([0-9]+) pchg=[0-9]+$/\1/p' "$CHGL")
CLCHG=$(sed -nE 's/^# CHGLIST n=[0-9]+ repo=[0-9a-f]{7} base=[0-9a-f]{7} pre=\S+ padd=[0-9]+ pchg=([0-9]+)$/\1/p' "$CHGL")
for v in CLN CLADD CLCHG; do case "${!v:-x}" in ''|*[!0-9]*) die "从末行抽不出 $v（[${!v:-空}]，尺=整行锚定捕获组）⇒ 出处件形变了（坑 646/648②）";; esac; done
for v in CLHEAD CLBASE; do
  case "${!v}" in
    [0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]) : ;;
    *) die "从末行抽不出 $v 的 7 位短 sha（[${!v}]，尺=整行锚定捕获组）⇒ 出处件形变了（坑 646）";;
  esac
done
NBODY=$(grep -v '^#' "$CHGL" | grep -c .)
[ "$CLN" = "$NBODY" ] || die "出处件末行自称 $CLN 件而正文实测 $NBODY 行（尺=grep -v '^#' | grep -c .）⇒ 标记与正文不同源（坑 662 的判定行假话形）"
[ "$CLBASE" = "$BASE7" ] || die "出处件的提交界 $CLBASE != 本腿 $BASE7 ⇒ 拿的是别的批的改动集（坑 651）"
[ "$CLHEAD" = "$HEAD7" ] || die "出处件的 repo $CLHEAD != 现 HEAD $HEAD7 ⇒ 出处件落后于仓（本腿开跑后又提交了东西，须重取）"
[ "$CLPRE" = "$(basename "$PRE200")" ] || die "出处件用的起点盘 $CLPRE != 本腿 $PRE200（尺=basename 等值）⇒ 盘差尺两侧不同源（坑 668）"
say "  出处件落盘：$CHGL 正文 $NBODY 行（仓内 $(grep -c "^$REPO/src/" "$CHGL") 件 src／$(grep -c "^$VFACEROOT/" "$CHGL") 件面树）末行 n=$CLN pre=$CLPRE padd=$CLADD pchg=$CLCHG base=$CLBASE head=$CLHEAD"

# 0c) 仓内侧独立复算并与出处件对撞（集合差两侧都必须空——这是"单一出处"这条主张的**牙**，
#     不是再抄一遍 chglist 的读数：本侧只走 git 两把尺，出处件多出的一律必须落在面树根之下）。
CHGLIST=$( { git -C "$REPO" diff --name-only "$BASE"..HEAD
             git -C "$REPO" diff --name-only HEAD
             git -C "$REPO" status --porcelain | sed -E 's/^.{1,3}//; s/^.* -> //'
           } | sed '/^$/d' | sort -u )
NCHG=$(printf '%s\n' "$CHGLIST" | grep -c .)
[ "$NCHG" -gt 0 ] || die "git 侧改动集实测 0 件 ⇒ 要么本批没落盘，要么尺空转（坑 646）"
git -C "$REPO" status --porcelain | grep -c . >"$O/step200.uncom" 2>/dev/null
UNCOM=$(cat "$O/step200.uncom"); case "$UNCOM" in ''|*[!0-9]*) die "未提交条数抽不出（坑 646）";; esac
CLREPO=$(grep "^$REPO/" "$CHGL" | sed "s#^$REPO/##" | LC_ALL=C sort)
MISSING=$(comm -23 <(printf '%s\n' "$CHGLIST" | LC_ALL=C sort) <(printf '%s\n' "$CLREPO") | grep -c . || true)
EXTRA=$(comm -13 <(printf '%s\n' "$CHGLIST" | LC_ALL=C sort) <(printf '%s\n' "$CLREPO") | grep -c . || true)
[ "$MISSING" = 0 ] || die "git 侧有 $MISSING 件不在出处件里（尺=comm -23 两侧 <(sort)）⇒ 单一出处漏供，close200 的集合差会假绿：$(comm -23 <(printf '%s\n' "$CHGLIST" | LC_ALL=C sort) <(printf '%s\n' "$CLREPO") | head -3 | tr '\n' ' ')"
[ "$EXTRA" = 0 ] || die "出处件比 git 侧多 $EXTRA 件仓内件（尺=comm -13）⇒ 多出来的东西没有出处（盘差尺只该供仓外件，坑 736）"
# 出处件里仓外部分必须**全部**落在面树根之下（别的路径混进来＝有人往 $CHGL 里塞了白名单）
# 先剥注释行：末行 `# CHGLIST n=…` 是**尺的表头**不是路径，不剥就恒红（本批干跑实测，坑 648② 的"从自己刚印的行里再抽一次"同族）。
CLBODY=$(grep -v '^#' "$CHGL")
CLNOTV=$(printf '%s\n' "$CLBODY" | grep -v "^$REPO/" | grep -vc "^$VFACEROOT/" || true)
[ "$CLNOTV" = 0 ] || die "出处件有 $CLNOTV 件既不在仓内也不在面树根（尺=grep -vc 两把前缀，已剥 ^# 表头）⇒ 出处被污染：$(printf '%s\n' "$CLBODY" | grep -v "^$REPO/" | grep -v "^$VFACEROOT/" | head -3 | tr '\n' ' ')"

# 0d) 分型断言：本批是**轻链**（src 零字节）。三把尺方向与批 196 相反——不是"净额带出处放行"，而是"必须恒零"。
N_SRC=$(printf '%s\n' "$CHGLIST" | grep -c '^src/')
[ "$N_SRC" = 0 ] || die "本批主张 src **零字节**，而改动集里出现 $N_SRC 件 src/…（尺=^src/ 前缀计数）：$(printf '%s\n' "$CHGLIST" | grep '^src/' | tr '\n' ' ') ⇒ 分型作废，lines 恒等式与工件沿用两条都要重议（坑 637）"
read -r AS DS <<<"$(git -C "$REPO" diff --numstat "$BASE" -- src | awk '{a+=$1; d+=$2} END{print a+0, d+0}')"
for v in AS DS; do case "${!v:-x}" in ''|*[!0-9]*) die "从 git diff --numstat 抽不出 src 侧的增/删（[$AS/$DS]，尺=首行两列累加）⇒ 零字节尺没有读数（坑 536/646）";; esac; done
[ "$AS" = 0 ] && [ "$DS" = 0 ] \
  || die "src 侧 numstat +$AS/-$DS 非双零 ⇒ 「src 零字节」作废。注意**净额为 0 不算过**（+6/-6 也是 0，批 193 A 条口径）"
say "  src 零字节第一把尺（git）：$BASE..工作区 --numstat -- src ⇒ +$AS/-$DS，改动集 src 件 $N_SRC"
# 第二把尺：三件 src 的「$BASE blob ↔ 现盘」双通道同锚（起点=终点才叫没动；只看 git 干净不够，
#   工作区外改过而 git 看不见是坑 638 的方向 ⇒ blob 与现盘两条独立通道必须都等于收盘锚）。
zero_pair(){   # zero_pair <相对路径> <锚 sha12> <锚行数> <短名>：结果写全局 ZP，**不走 stdout**
               #（say 本身也往 stdout 印，用 $(...) 取返回值会把说明行一起吸进来＝槽位带出空格，坑 648②）
  local rel=$1 want=$2 wantl=$3 nm=$4
  [ -s "$REPO/$rel" ] || die "读不到 $REPO/$rel（坑 536）⇒ 零改动主张没有被测件"
  local blob blobl now nowl
  blob=$(git -C "$REPO" show "$BASE:$rel" | sha256sum | cut -c1-12); blobl=$(git -C "$REPO" show "$BASE:$rel" | wc -l)
  now=$(sha12_of "$REPO/$rel"); nowl=$(wc -l < "$REPO/$rel")
  chkhex "$nm-blob" "$blob"; chkhex "$nm-now" "$now"
  { [ "$blob" = "$want" ] && [ "$now" = "$want" ] && [ "$blobl" = "$wantl" ] && [ "$nowl" = "$wantl" ]; } \
    || die "$rel 零改动不成立：$BASE blob=${blobl}行/$blob 现盘=${nowl}行/$now 锚=${wantl}行/$want（尺=两条通道 sha256-12 + wc -l）⇒ 本批 src 件数与 lines 账要重议（坑 637）"
  say "  $rel 零改动（尺=git show blob ↔ 现盘）：${nowl}行/$now == 锚 ${wantl}行/$want"
  ZP=$now
}
zero_pair "$SRC1" "$WANT_TRA_SHA" "$WANT_TRA_LINES" TR; GOT_TRA=$ZP
zero_pair "$SRC2" "$WANT_KEY_SHA" 442 KEY;             GOT_KEY=$ZP
zero_pair "$SRC3" "$WANT_SSH_SHA" 250 SSH;             GOT_SSH=$ZP
# 第三把尺：热路径文件必须**不在**改动集（tunnel.cj 一动，order191 与快照盘两腿的前提同时作废）。
TUN_IN=$(printf '%s\n' "$CHGLIST" | grep -c '^src/tunnel/tunnel.cj$')
[ "$TUN_IN" = 0 ] || die "改动集里出现 tunnel.cj ⇒ 本批不动热路径的主张作废，须重跑 order191 与快照盘（坑 563）"

# 0e) 交付件点名：只要求「本腿开跑时就必须在盘」的件。close200/art200/记录件/工单排在后面，
#     在这里要求它们等于拿后置件给前置腿记绿（坑 649 的顺序耦合）。
DELIV=( tools/refactor-gate/gate/chglist.sh tools/refactor-gate/gate/sweep200.sh
        tools/refactor-gate/gate/canary200.sh tools/refactor-gate/gate/teeth200a.sh
        tools/refactor-gate/gate/probe200.sh tools/refactor-gate/gate/step200.sh
        tools/refactor-gate/gate/order191.sh )
DMISS=""
for f in "${DELIV[@]}"; do grep -qxF "$f" <<<"$CHGLIST" || DMISS="$DMISS $f"; done
NDLV=${#DELIV[@]}
[ -z "$DMISS" ] || die "本批交付件在改动集里缺点名：$DMISS（尺=grep -qxF 整行于 git 并集；数组长度实测 $NDLV）"
# 台架↔仓内必须同字节：§4/§4c/§4d 消费的是 $G 落痕，而**出货**的是仓内件——不同字节就等于"跑的尺不是入库的尺"（坑 585/640）。
NCMP=0; CCMISS=""
for f in "${DELIV[@]}"; do
  bn=$(basename "$f"); [ -s "$GG/$bn" ] || { CCMISS="$CCMISS $bn(缺)"; continue; }
  cmp -s "$G/$bn" "$GG/$bn" && NCMP=$((NCMP + 1)) || CCMISS="$CCMISS $bn"
done
[ -z "$CCMISS" ] || die "台架↔仓内不同字节/缺件：$CCMISS（尺=cmp -s，同名件实测同字节 $NCMP/$NDLV）⇒ 先 cp -p 回灌再跑本腿（坑 585）"
# 0f) **台架尺锚四条**（本批新补的洞，坑 489/631）：chglist 有锚尺（0a），order191 有锚尺（§3），
#     而 sweep200 / canary200 / teeth200a / probe200 四条腿的锚常量**声明了却没人撞**＝空头账。
#     §4/§4c/§4d 吃的是它们留下的现盘痕，若驱动在本腿开跑前被改形，那些读数就不是本批的（旧形恒绿）。
BA=""
for triple in "$SWEEP_SH:$SWEEP_SHA:$SWEEP_LINES:sweep200" "$CANARY_SH:$CANARY_SHA:$CANARY_LINES:canary200" \
              "$TEETH_SH:$TEETH_SHA:$TEETH_LINES:teeth200a" "$PROBE_SH:$PROBE_SHA:$PROBE_LINES:probe200"; do
  bf=${triple%%:*}; rest=${triple#*:}; bwant=${rest%%:*}; rest=${rest#*:}; bln=${rest%%:*}; bnm=${rest##*:}
  [ -s "$bf" ] || die "读不到台架腿件 $bf（坑 536）⇒ 它留下的现盘读数没有对照的尺（§4/§4c/§4d 之一）"
  bg=$(sha12_of "$bf"); bl=$(wc -l < "$bf")
  chkhex "$bnm-sha" "$bg"; chknum "$bnm-lines" "$bl"
  [ "$bg" = "$bwant" ] || die "$bnm.sh 台架现盘 $bg != 锚 $bwant（尺=sha256-12）⇒ 驱动在本腿开跑前又改形，它的现盘痕是旧臂表的读数（坑 631/563）"
  [ "$bl" = "$bln" ] || die "$bnm.sh 行数 $bl != 锚 $bln（尺=wc -l）⇒ 与常量声明不同源（坑 651）"
  BA="$BA $bnm=$bg/$bl"
done
say "  台架尺锚四条撞等值（尺=sha256-12 + wc -l 逐件现取）：$BA"
# 0g) **trap 装载尺**（坑 738 本批新立；形尺 + 真注册实测 + 函数在盘 + 两条牙，全部走同一把尺）：
#     本批 probe200 的旧版把 if/printf 整段写进 trap 的单引号串里并内嵌单引号，实测 bash 报三连
#     "trap: …: invalid signal specification"——还原逻辑**一条都没进 trap**，而脚本照跑到尾（错误痕只有
#     开局三行，被后续 tail 忽略）。`bash -n` 抓不到它（语法本身合法），人眼配引号也抓不到（坑 647 同族：
#     凡"看着像装上的方向盘"必须实测装载）。三条口径：
#       ① 形尺：trap 行必须恰是 `trap '<函数名>' <EXIT|ERR>`——体内不得有引号、分号、命令替换；
#       ② 装载实测：把该行喂给一个干净 bash 真注册，`trap -p <SIG>` 必须回显 `trap -- '<fn>' <SIG>`
#          （回显后立刻 `trap - <SIG>`，故 harness 里处理函数从不被调用、无副作用）；
#       ③ 函数在盘：该函数必须在本件里有定义（^<fn>()），否则触发即 command-not-found＝空方向盘。
#     覆盖面：注入**入树**的 probe200（改 $MM/transport.cj）与 teeth200a（改 $MM+$VF）加本驱动自身
#     必须有三网；sweep200/canary200 只动沙箱 $SB ⇒ 本批允许无网，挂账 #228 下批补齐并把尺改成全件必有。
TRAPRE="^[[:space:]]*trap '[A-Za-z_][A-Za-z0-9_]*' (EXIT|ERR)\$"
trap_gate(){ # trap_gate <文件>：三查共用一把尺。stdout **只**印 "总数 形尺过 装载过"，说明行一律走 $LOG——
             #   本函数被 $(trap_gate) 取返回值，say 的 tee 会把整句说明吸进计数槽（坑 648② 本批第二次复发）。
  local f=$1 all=0 nf=0 nr=0 line fn sig reg
  all=$(grep -cE "^[[:space:]]*trap ['\"]" "$f")
  [ "${all:-0}" -ge 1 ] || { printf '0 0 0\n'; return 0; }
  while IFS= read -r line; do
    if ! printf '%s\n' "$line" | grep -qE "$TRAPRE"; then
      printf '    形尺红：[%s]（口径=trap 串只放一个函数名，体内不得有引号／分号／命令替换，坑 738）\n' "$(clip "$line" 90)" >> "$LOG"
      continue
    fi
    fn=$(sed -nE "s/^[[:space:]]*trap '([A-Za-z_][A-Za-z0-9_]*)' (EXIT|ERR)\$/\1/p" <<<"$line")
    sig=$(sed -nE "s/^[[:space:]]*trap '([A-Za-z_][A-Za-z0-9_]*)' (EXIT|ERR)\$/\2/p" <<<"$line")
    [ -n "$fn" ] && [ -n "$sig" ] || { printf '    抽取红：形尺已过却没抽出函数名或信号（[%s]，尺=sed 两槽）（坑 646）\n' "$(clip "$line" 90)" >> "$LOG"; continue; }
    nf=$((nf + 1))
    grep -qE "^${fn}\(\)" "$f" || { printf '    函数缺定义：%s 里没有 %s() 的定义 ⇒ 触发即 command-not-found，方向盘是空的（坑 738）\n' "${f##*/}" "$fn" >> "$LOG"; continue; }
    reg=$( { printf '%s\n' "$line"; printf 'OUT=$(trap -p %s)\ntrap - %s\nprintf "%%s" "$OUT"\n' "$sig" "$sig"; } | bash 2>&1)
    [ "$reg" = "trap -- '$fn' $sig" ] || { printf '    装载红：真注册后 trap -p %s =[%s] ≠ 期望 [trap -- %s]（坑 738）\n' "$sig" "$(clip "$reg" 90)" "'$fn' $sig" >> "$LOG"; continue; }
    nr=$((nr + 1))
  done < <(grep -E "^[[:space:]]*trap ['\"]" "$f")
  printf '%s %s %s\n' "$all" "$nf" "$nr"
  [ "$all" = "$nr" ]
}
NTRAPF=0; NTRAPK=0; NTRAPR=0; TRAPNONET=""
for tf in "$PROBE_SH:入树必网" "$TEETH_SH:入树必网" "$G/step200.sh:驱动必网" "$SWEEP_SH:沙箱可免" "$CANARY_SH:沙箱可免"; do
  tpath=${tf%%:*}; twhy=${tf##*:}
  [ -s "$tpath" ] || die "读不到 $tpath（坑 536）⇒ trap 尺没有分母"
  tres=$(trap_gate "$tpath"); trc=$?
  read -r tall tk tr <<<"$tres"
  for v in tall tk tr; do chknum "trap-$v" "${!v:-x}"; done
  [ "$tall" = 0 ] || [ "$tall" = 1 ] || die "$tpath 的 trap 行数实测 $tall ∉ {0,1}（尺=grep -cE 行首 trap+引号）⇒ 本批口径是一件一网，多网要先重问尺（坑 648①）"
  [ "$tall" = "$tk" ] || die "$tpath 有 $((tall - tk)) 条 trap 不合形尺（实测 总 $tall／形尺过 $tk，尺=trap_gate 两计数相减；红因见 $LOG）⇒ 坑 738 那一形会静默丢还原逻辑（rc=$trc）"
  [ "$tk" = "$tr" ] || die "$tpath 形尺过 $tk 条而装载+定义实测只过 $tr 条（尺=trap_gate 两计数）⇒ 网装了却回显不符或函数没定义（红因见 $LOG，坑 738）"
  case $twhy in *必网) [ "$tall" = 1 ] || TRAPNONET="$TRAPNONET ${tpath##*/}" ;; esac
  [ "$tall" = 0 ] || { NTRAPF=$((NTRAPF + 1)); NTRAPK=$((NTRAPK + tr)); NTRAPR=$((NTRAPR + tr)); }
  say "  trap 尺（$twhy）${tpath##*/}：trap 行 $tall 条｜形尺过 $tk｜装载+定义过 $tr（尺=trap_gate 三查，同把尺）"
done
[ -z "$TRAPNONET" ] || die "入树/驱动件缺 EXIT 还原网：$TRAPNONET（尺=trap_gate 行数实测）⇒ 半途退出会把注入留在产品树上，本腿不配开跑（坑 738/561/528）"
# 两条牙（坑 489）：诱饵件必须吃**同一把** trap_gate 并当场红，且红因点名到对应那一查。
TMUT=$O/trapmut
[ -e "$TMUT" ] && die "诱饵目录已在盘：$TMUT（坑 528）"
mkdir -p "$TMUT"
python3 - "$TMUT/badquote.sh" <<'PYT'
import sys
open(sys.argv[1], "w", encoding="utf-8").write(
    "trap_clean(){ :; }\n" + "trap 'x=1; printf '[MARK] %s\\n' 1 >> /dev/null; y=2' EXIT\n")
PYT
python3 - "$TMUT/nofn.sh" <<'PYT'
import sys
open(sys.argv[1], "w", encoding="utf-8").write("trap 'trap_ghost' EXIT\n")
PYT
NTEETH_TRAP=0
mres=$(trap_gate "$TMUT/badquote.sh"); mrc=$?
read -r mall mform mreg <<<"$mres"
[ "$mrc" != 0 ] && [ "$mall" = 1 ] && [ "$mform" = 0 ] \
  || die "trap 牙①失效：坑 738 的旧形（体内嵌引号）应被形尺拒，实测 rc=$mrc 总 $mall 形尺过 $mform ⇒ 形尺没牙，旧形会一路蒙混（坑 489）"
grep -q '形尺红' "$LOG" || die "trap 牙①红了但红因没点名形尺（尺=grep 于 $LOG）⇒ 抽到的是别的错（坑 646）"
NTEETH_TRAP=$((NTEETH_TRAP + 1))
say "  trap 牙①：体内嵌引号的旧形喂进同一把尺 ⇒ 形尺当场拒（总 1／过 0）"
mres2=$(trap_gate "$TMUT/nofn.sh"); mrc2=$?
read -r mall2 mform2 mreg2 <<<"$mres2"
[ "$mrc2" != 0 ] && [ "$mform2" = 1 ] && [ "$mreg2" = 0 ] \
  || die "trap 牙②失效：形尺合规但函数没定义的诱饵应「形尺过 1／装载过 0」，实测 rc=$mrc2 总 $mall2 形 $mform2 装 $mreg2 ⇒ 第二查没牙（坑 489）"
grep -q '函数缺定义' "$LOG" || die "trap 牙②红了但红因没点名函数缺定义（尺=grep 于 $LOG）⇒ 两查混成一条（坑 646）"
NTEETH_TRAP=$((NTEETH_TRAP + 1))
say "  trap 牙②：合规形但函数缺定义的诱饵 ⇒ 装载+定义查当场红（形 1／装 0）"
rm -rf "$TMUT"
[ -e "$TMUT" ] && die "诱饵目录没删净：$TMUT（坑 528）"
[ "$NTRAPF" = 3 ] && [ "$NTRAPK" = 3 ] && [ "$NTRAPR" = 3 ] && [ "$NTEETH_TRAP" = 2 ] \
  || die "trap 尺总账不对：有网 $NTRAPF 件／形尺过 $NTRAPK 行／装载过 $NTRAPR 行／牙 $NTEETH_TRAP（期望 3/3/3/2，尺=上面逐件实测相加）⇒ 覆盖面或口径变了（坑 648①）"
say "  trap 闸（坑 738）：有网 $NTRAPF 件（入树两件 + 驱动）｜形尺过 $NTRAPK 行｜装载+定义实测过 $NTRAPR 行｜牙 $NTEETH_TRAP/2（诱饵走同一把尺）"
# 面侧两件（新面 + 注册位）必须出现在出处件里（它们不在 git 里，只有 chglist 的第二/第三源看得见——
#   本批实测 mtime 尺对 cp -p 落盘的 200A **失明**，这条点名靠的是盘差尺，坑 736）。
FACE_IN=$(grep -cxF "$FACE200" "$CHGL")
MAIN_IN=$(grep -cxF "$MAIN200" "$CHGL")
[ "$FACE_IN" = 1 ] || die "出处件里没有新面 $FACE200（尺=grep -cxF 整行）⇒ 200A 没落盘或盘差尺没供上，PLUS 没有出处（坑 536/736）"
[ "$MAIN_IN" = 1 ] || die "出处件里没有注册位 $MAIN200 ⇒ 面没接线，全量套跑里根本没跑这张面（假绿账，坑 638）"
say "  HEAD=$HEAD7 起点=$BASE（$BASE7）｜改动集 出处件 $CLN 件 = 正文 $NBODY 行（仓内 git 侧 $NCHG 件全供上、仓外 $(grep -c "^$VFACEROOT/" "$CHGL") 件）｜分型 src 零字节（git +$AS/-$DS、三件撞锚、tunnel 不在集）｜交付件点名 $NDLV/$NDLV 且台架==仓内 $NCMP/$NDLV｜新面+注册位均在盘"
printf '%s\n' "$CHGL" | sed 's/^/    /' | tee -a "$LOG"
# 属主闸（坑 541/693）：出处件里有件属主不是 zen ⇒ protected_hardlinks=1 下 zen 侧 `cp -al` 会以
#   rc=1 报错并**静默少那一件**（批 194 实测：nc188 副本 481 件 / 真树 482 件，四条臂集体错判）。
#   本批清单直接取出处件的正文（绝对路径），因此**面树两件也在闸内**——批 196 只走 git 侧时面件从不被审。
ROWN=$(ROOT="$REPO" bash "$G/run_gate.sh" owncount | sed -nE 's/^OWNCOUNT ([0-9]+)$/\1/p')
case "$ROWN" in ''|*[!0-9]*) die "从 run_gate.sh owncount 抽不出数字（[$ROWN]，尺=整行锚定 OWNCOUNT ([0-9]+)）⇒ 全仓属主尺没读数（坑 536/646）";; esac
NOWN=0; NOWNBAD=0; OWNMISS=""
while IFS= read -r abs; do
  [ -z "$abs" ] && continue
  [ -e "$abs" ] || continue
  NOWN=$((NOWN + 1))
  own=$(stat -c '%U:%G' "$abs") || die "$abs stat 取不到属主（尺=stat -c %U:%G）⇒ 属主闸没有读数（坑 536）"
  if [ "$own" != "zen:zen" ]; then NOWNBAD=$((NOWNBAD + 1)); OWNMISS="$OWNMISS ${abs##*/}($own)"; fi
done < <(grep -v '^#' "$CHGL")
[ "$NOWN" -gt 0 ] || die "属主闸实测在盘件数 $NOWN = 0 ⇒ 这把尺空转（坑 646）"
# 分母不能被「在盘」过滤悄悄缩小（坑 744 的邻形）：出处件自称几件，stat 就必须吃到几件，
#   否则判定行「在盘 N 件」与改动集枚数脱钩，缺的那几件成了没人 stat 的盲区。
[ "$NOWN" = "$CLN" ] || die "属主闸分母缩水：出处件自称 $CLN 件而实际在盘 $NOWN 件（缺 $((CLN - NOWN)) 件）⇒ 有件被列出却不在盘上，而 stat 只覆盖在盘的那些（尺=循环计数 vs 表头 n）（坑 646/744）"
if [ "$ROWN" != 0 ] || [ "$NOWNBAD" != 0 ]; then
  die "属主闸红：出处件内非 zen:zen 实测 $NOWNBAD 件（在盘 $NOWN/$CLN）⇒$OWNMISS｜$REPO 全仓 root 件 $ROWN 个（尺=run_gate.sh owncount）⇒ 台架 cp -al 副本会静默少件、NC 会 PermissionError 而链上记 DONE，先 chown zen:zen 再跑（坑 484/541/693）"
fi
say "  属主闸（坑 541/693）：出处件 $CLN 件里在盘 $NOWN 件逐件 stat，非 zen:zen 实测 $NOWNBAD 件｜全仓 root 件 $ROWN 个（尺=run_gate.sh owncount）"
# lines / 站点条数的恒等式在 §1b（那两把尺吃的是 facts 重采，与这里的 git 通道独立）。
# ============================================================================
say "== 1) 三账零动 + tunnel.cj 零改 + 八面 sha 不换（全部现取；199A 自批 197 起列入旧面账）=="
[ -s "$TUN" ] || die "读不到 $TUN（坑 536）⇒ 三账没有被测对象"
TLINES_GOT=$(wc -l < "$TUN"); TSHA_GOT=$(sha12_of "$TUN")
[ "$TLINES_GOT" = "$WANT_TLINES" ] || miss="$miss tunnel.cj 行数 $TLINES_GOT ≠ 锚 $WANT_TLINES（尺=wc -l）"
[ "$TSHA_GOT" = "$WANT_TLSHA" ] || miss="$miss tunnel.cj sha256-12 $TSHA_GOT ≠ 锚 $WANT_TLSHA ⇒ 本批不该动热路径"
LOCK_GOT=$(grep -rn --include='*.cj' -o '\.lock()' "$REPO/src" | wc -l)
TLOCK_GOT=$(grep -o '\.lock()' "$TUN" | wc -l)
[ "$LOCK_GOT" = "$WANT_LOCK" ] || miss="$miss lock_total $LOCK_GOT ≠ 锚 $WANT_LOCK（尺=grep -rn --include='*.cj' -o '.lock()' 于 src）⇒ seam 若真加了锁这条必须重议，不许改锚凑绿（坑 590）"
[ "$TLOCK_GOT" = "$WANT_TLOCK" ] || miss="$miss tunnel.cj .lock() $TLOCK_GOT ≠ 锚 $WANT_TLOCK"
NPUB_GOT=$(grep -c '^[[:space:]]*publishSnapshot(snap)$' "$TUN")
[ "$NPUB_GOT" = "$WANT_NPUB" ] || miss="$miss 发布点行级 $NPUB_GOT ≠ 锚 $WANT_NPUB ⇒ 现树处于改形态（坑 435/563）"
# 出现数（含定义与注释各一）是另一把尺：行级锚只钉"调用形状"，出现数钉"这个标识符在热路径里没被搬来搬去"。
#   批 194 收盘形实测 8（AGENTS 锚），只加这一把 say/miss，不占判定行槽（判定行槽数已按 64 定档）。
WANT_NPUB_APP=${WANT_NPUB_APP:-8}
NPUB_APP=$(grep -c 'publishSnapshot' "$TUN")
[ "$NPUB_APP" = "$WANT_NPUB_APP" ] || miss="$miss 发布点出现 $NPUB_APP ≠ 锚 $WANT_NPUB_APP（尺=grep -c 标识符，含定义/注释）⇒ 六处发布点之外多出/少了引用（坑 648①）"
FACE_GOT=()
for pair in "t_realnest185.cj:$SHA185" "t_matchlock189.cj:$SHA189" "t_snapshot190.cj:$SHA190" "t_delay195.cj:$SHA195" "t_sshsess196.cj:$SHA196" "t_sshsess197.cj:$SHA197" "t_hostkey198.cj:$SHA198" "t_cursor199.cj:$SHA199"; do
  fn=${pair%%:*}; want=${pair##*:}
  fp=$(find "$VFACEROOT/src" -name "$fn" | head -1)
  [ -n "$fp" ] && [ -s "$fp" ] || die "面树找不到 $fn（坑 536）⇒「sha 不换」没有被测对象"
  got=$(sha12_of "$fp")
  [ "$got" = "$want" ] || miss="$miss 旧面 $fn sha $got ≠ 锚 $want ⇒ 本批主张旧面零字节"
  FACE_GOT+=("$got")
done
[ "${#FACE_GOT[@]}" = 8 ] || die "FACE_GOT 实测 ${#FACE_GOT[@]} 枚 ≠ 八面账 8 枚（尺=数组长度）⇒ 面表加了而判定行槽位没跟上（坑 648①）"
say "  三账现取：lock_total=$LOCK_GOT tunnel.lock=$TLOCK_GOT 发布点=$NPUB_GOT（出现 $NPUB_APP）｜tunnel.cj ${TLINES_GOT}行/$TSHA_GOT"
say "  八面 sha 现取（尺=sha256sum 前 12）：185A=${FACE_GOT[0]} 189A=${FACE_GOT[1]} 190A=${FACE_GOT[2]} 195A=${FACE_GOT[3]} 196A=${FACE_GOT[4]} 197A=${FACE_GOT[5]} 198A=${FACE_GOT[6]} 199A=${FACE_GOT[7]}"

say "== 1b) facts 重采 + lines/站点 **恒等式**（src 零字节 ⇒ 不漂才是对的；批 193 的换向口径）=="
FR=$O/facts.200.json
bash "$G/run_gate.sh" facts 200 >"$O/step200.facts.out" 2>&1 || die "facts 重采失败（$(tail -2 "$O/step200.facts.out" | tr '\n' ' ')）⇒ §1b 没有读数"
[ -s "$FR" ] || die "facts.200.json 缺失/零字节（坑 536）"
[ -s "$O/baseline.json" ] || die "读不到 $O/baseline.json（坑 536）⇒ 基线对照断了"
chown zen:zen "$FR" 2>/dev/null
LINES_NEW=$(python3 -c "import json,sys;print(json.load(open(sys.argv[1]))['lines'])" "$FR")
LINES_BASE=$(python3 -c "import json,sys;print(json.load(open(sys.argv[1]))['lines'])" "$O/baseline.json")
for v in LINES_NEW LINES_BASE; do chknum "$v" "${!v:-x}"; done
[ "$LINES_BASE" = "$WANT_LINES" ] || miss="$miss 基线 lines $LINES_BASE ≠ 锚 $WANT_LINES（尺=baseline.json 键现取）⇒ 入库的基线不是批 196 收盘那份（坑 651）"
[ "$LINES_NEW" = "$WANT_LINES" ] || miss="$miss facts lines $LINES_NEW ≠ 锚 $WANT_LINES ⇒ src 零字节作废：本批动了 src 而 §0 的三把尺没抓到（坑 638 的漏报形）"
say "  lines 恒等（尺=baseline.json × facts.200 两路 python 交叉 × §0 的 src numstat 三通道）：$LINES_BASE -> $LINES_NEW == 锚 $WANT_LINES"

say "== 1c) 逐键比对：漂键集合**实测得出**且必须 ⊆ 白名单（批 197 收缩到 head+dirty 两条，坑 661/683/686）=="
# 与批 196 的差别就一句：那边 src 动了一件 ⇒ 漂键走"AUTO 实测 + 逐条归因放行"；本批 src 零字节 ⇒
#   漂键**只许**是环境快照键（head / dirty），任何计数键（lines / array_index_writes_sites /
#   module_edges / pkg_edge_list / boundary_violations / fqn_vector_verify_coverage …）出现即 FATAL。
#   归因放行在这批是错的：净额为 0 的改动（+6/-6）也能把 sites 的内容挪位，而 §0 的 git 尺看不出来 ⇒
#   这里额外钉一条**站点内容逐条相同**（不只是条数相同），把这条洞堵上（批 193 只有条数尺，坑 637 补强）。
# exempt 两键（lex_stripped_files / lex_removed_ranges）按 judge.py:51 BASELINE_EXEMPT 只进 facts 不进基线
#   ⇒ 它们出现在 facts 而不在 baseline 是设计，不计漂（坑 636：52 键整刷入库才是事故）。
KEYPY=$O/step200.keys.py
cat >"$KEYPY" <<'PY'
import json, sys
fp, bp, head7, uncom, want_lines, want_sites, wlist, want_lock = sys.argv[1:9]
f = json.load(open(fp, encoding="utf-8")); b = json.load(open(bp, encoding="utf-8"))
EXEMPT = {"lex_stripped_files", "lex_removed_ranges"}
wl = [x for x in wlist.split(",") if x and x != "-"]
leak = sorted(EXEMPT & set(b))
assert not leak, "baseline 里出现 exempt 键 %s ⇒ 上一批把 52 键采集件整刷入库了（坑 636）" % leak
assert len(b) == 50, "基线键数 %d != 50（尺=len(baseline)）⇒ 键序/口径与批 196 收盘不一致（坑 636）" % len(b)
for k in ("lockdial_total", "lockdial_sites", "lock_total", "lines", "array_index_writes_sites", "head", "dirty"):
    assert k in f and k in b, "%s 键缺（facts %d 键 / baseline %d 键）⇒ 50 键口径断了，比较器没有分母（坑 536）" % (k, len(f), len(b))
assert f["lockdial_total"] == b["lockdial_total"] == 0, "lockdial_total facts=%s baseline=%s ≠ 0 ⇒ 批 187 起基线 0，新增即红" % (f["lockdial_total"], b["lockdial_total"])
assert f["lockdial_sites"] == [] and b["lockdial_sites"] == [], "站点账非空 facts=%s ⇒ 新增持锁跨网络拨号" % (f["lockdial_sites"],)
assert f["lock_total"] == b["lock_total"] == int(want_lock), "lock_total facts=%s baseline=%s ≠ %s" % (f["lock_total"], b["lock_total"], want_lock)
assert f["lines"] == b["lines"] == int(want_lines), "lines facts=%s baseline=%s ≠ 锚 %s ⇒ src 零字节主张作废" % (f["lines"], b["lines"], want_lines)
keys = sorted(set(f) | set(b))
drift = [k for k in keys if k not in EXEMPT and f.get(k) != b.get(k)]
extra = [k for k in drift if k not in wl]
assert not extra, "白名单外还在漂：%s（白名单 %s，尺=基线 50 键逐键比对 facts.200）⇒ 本批不许动任何计数键，先归因再入库（坑 683）" % (extra, wl)
for k in drift:   # 每条漂键带独立印证（坑 661：豁免不等于空头）
    if k == "head":
        assert str(f["head"]) == head7, "head 漂值 %s != 现取 HEAD %s ⇒ 基线与仓不同源（TODO-M1 口径未拍板）" % (f["head"], head7)
    elif k == "dirty":
        got = str(f["dirty"]).lower() == "true"
        assert got == (int(uncom) > 0), "dirty=%s 与工作区实测未提交 %s 条不符 ⇒ 空头豁免（坑 661）" % (f["dirty"], uncom)
sb, bb = f["array_index_writes_sites"], b["array_index_writes_sites"]
assert len(sb) == len(bb) == int(want_sites), "站点条数 facts=%d baseline=%d ≠ 锚 %s" % (len(sb), len(bb), want_sites)
assert sorted(sb) == sorted(bb), "站点**内容**两侧不同而条数相同（%d 条）⇒ src 零字节却有 +N/-N 型改写：差集 %s" % (
    len(sb), sorted(set(sb) - set(bb))[:3] + sorted(set(bb) - set(sb))[:3])
fv = [k for k in ("module_edges", "pkg_edges", "pkg_edge_list", "boundary_violations", "fqn_vector_verify_coverage",
                  "ipc_total", "files", "packages", "unmapped_packages") if f.get(k) != b.get(k)]
assert not fv, "结构性计数键漂移但不在漂键集合里（逻辑不应发生）：%s" % fv
print("KEYS n=%d csv=%s wl=%d site0=%d site1=%d kf=%d kb=%d" % (
    len(drift), ",".join(drift) if drift else "-", len(wl), len(bb), len(sb), len(f), len(b)))
PY
[ -s "$KEYPY" ] || die "比较器没写成 $KEYPY（坑 536）"
KEYOUT=$(python3 "$KEYPY" "$FR" "$O/baseline.json" "$HEAD7" "$UNCOM" "$WANT_LINES" "$WANT_SITES" "$WANT_WLIST" "$LOCK_GOT" 2>"$O/step200.keys.err") \
  || { [ -s "$O/step200.keys.err" ] && sed 's/^/    /' "$O/step200.keys.err" | tee -a "$LOG"; die "§1c 断言不过（原文见上，$O/step200.keys.err）"; }
[ "$(printf '%s\n' "$KEYOUT" | grep -c .)" = 1 ] || die "比较器输出 $(( $(printf '%s\n' "$KEYOUT" | grep -c .) )) 行 ≠ 1（尺=grep -c .）⇒ 判定行会从一行里再抽一次数字（坑 648②）"
KLINE=$(printf '%s' "$KEYOUT" | sed -nE 's/^KEYS n=([0-9]+) csv=([A-Za-z0-9_,.-]+) wl=([0-9]+) site0=([0-9]+) site1=([0-9]+) kf=([0-9]+) kb=([0-9]+)$/OK \1 \2 \3 \4 \5 \6 \7/p')
[ "${KLINE%% *}" = OK ] || die "抽不出比较器整行（[$(clip "$KEYOUT" 160)]，尺=整行锚定七槽）⇒ 输出形变了（坑 646）"
read -r _ XKNT XKCSV XWL XKSITE0 XKSITE1 XKF XKRB <<<"$KLINE"
for v in XKNT XWL XKSITE0 XKSITE1 XKF XKRB; do chknum "$v" "${!v:-x}"; done
[ "$XKSITE0" = "$XKSITE1" ] || die "站点条数两侧不等（$XKSITE0 vs $XKSITE1）⇒ 与上面 sorted 全等断言矛盾，比较器坏了（坑 646）"
[ "$XKF" = 52 ] || die "facts 键数实测 $XKF ≠ 52（尺=python len(facts)）⇒ 采集面变了，exempt 两键的口径要重议（坑 636）"
[ "$XKRB" = 50 ] || die "baseline 键数实测 $XKRB ≠ 50（尺=python len(baseline)）⇒ 基线入库形变了（坑 636）"

# §1c 的**牙**（坑 489「绿必须带牙」）：五臂 —— 四臂人造漂必须当场红且红因点名到**它那一道**，
#   第五臂只动 exempt 键必须**仍绿**（反证腿不许恒红，坑 563 同族）。
#   不注入到真 facts（那会污染 §1b 与后面所有读数），只喂 $O 里的副本（坑 656 落点自证 + 528 不覆盖）。
#   臂形是批 197 首跑改的：原先两臂都拿「白名单外还在漂」当期望，而比较器的断言有先后 ——
#     :641 lines 等值 → :645 白名单漂键 → :653 站点条数 → :654 站点内容
#   lines+1 在第一道就 abort、站点改动在第三/四道之前先被漂键尺拦住 ⇒ 两条期望**结构上到不了**，
#   红因不点名 ≠ 尺没牙（坑 646 先怀疑尺）。现按"每臂钉它真正撞得上的那道"重排，并且给内容尺/条数尺
#   另喂一份**把 sites 放进白名单**的合成 wl，让漂键尺放行，红因才能落到被测那道上（正式腿仍用 $WANT_WLIST）。
WL_SITE="head,dirty,array_index_writes_sites"   # 只给 siteswap/sitecount 两臂用（合成 wl，不进判定行）
WANT_TOOTH=4
declare -a REDLINE=()
NRED=0
for arm in lines pkgedge siteswap sitecount; do
  MF=$O/step200.facts.mut.$arm.json
  MO=$O/step200.keys.mut.$arm.txt
  [ -e "$MF" ] && die "诱饵副本已在盘：$MF（坑 528）"
  : > "$MO"
  case $arm in
    siteswap|sitecount) AWL=$WL_SITE ;;
    *) AWL=$WANT_WLIST ;;
  esac
  LND=$(python3 - "$FR" "$MF" "$arm" <<'PY'
import json, sys
fp, out, kind = sys.argv[1:4]
d = json.load(open(fp, encoding="utf-8"))
if kind == "lines":                                   # 计数键漂一条（+6/-6 型 src 改动的读数量）
    old, new = d["lines"], d["lines"] + 1
    d["lines"] = new
elif kind == "pkgedge":                               # 结构性计数键漂一条，走漂键尺而非等值尺
    old, new = d["pkg_edges"], d["pkg_edges"] + 1
    d["pkg_edges"] = new
elif kind == "siteswap":                              # 条数不变、内容换一条（条数尺看不见的形，坑 637）
    s = list(d["array_index_writes_sites"])
    old, new = s[0][:48], "mutated"
    s[0] = "src/mutated/mut200.cj:1:arr[0] = UInt8(0)"
    d["array_index_writes_sites"] = s
elif kind == "sitecount":                             # 条数 +1（钉 :653 那条尺）
    s = list(d["array_index_writes_sites"])
    old, new = len(s), len(s) + 1
    s.append("src/mutated/mut200.cj:2:arr[1] = UInt8(1)")
    d["array_index_writes_sites"] = s
else:
    raise SystemExit("未知臂 %s" % kind)
json.dump(d, open(out, "w", encoding="utf-8"), ensure_ascii=True)
print("MUTLANDED arm=%s old=%s new=%s" % (kind, old, new))
PY
) || { rm -f "$MF"; die "$arm 注入腿自己红了（$(printf '%s' "$LND" | tail -1)）⇒ 副本没写成，臂静默没落点（坑 536/638）"; }
  case $LND in MUTLANDED\ arm=$arm\ *) : ;; *) rm -f "$MF"; die "$arm 注入没落点（现取 [$LND]，尺=python 打印 old/new）⇒ 臂是空的（坑 638）";; esac
  [ -s "$MF" ] || { rm -f "$MF"; die "$arm 诱饵副本没写成（坑 536）"; }
  printf '%s\n' "$LND" >> "$MO"
  if python3 "$KEYPY" "$MF" "$O/baseline.json" "$HEAD7" "$UNCOM" "$WANT_LINES" "$WANT_SITES" "$AWL" "$LOCK_GOT" >>"$MO" 2>&1; then
    rm -f "$MF"; die "§1c 比较器**恒绿**：$arm 诱饵（人造漂）没让它红 ⇒ 这把尺没有牙，白名单是假白名单（坑 489/646）"
  fi
  rm -f "$MF"
  # 整行锚定：一个臂只许有一条 AssertionError（多条说明红因不止一道，"点名"就失去意义，坑 648②）
  NA=$(grep -c '^AssertionError' "$MO")
  [ "$NA" = 1 ] || { die "$arm 臂的 AssertionError 实测 $NA 条 ≠ 1（尺=grep -c 行首锚）⇒ 红因无法唯一定位（坑 648②）"; }
  RL=$(grep -m1 '^AssertionError' "$MO")
  case $arm in
    lines)    [[ $RL == "AssertionError: lines facts=$((WANT_LINES + 1)) baseline=$WANT_LINES ≠ 锚 $WANT_LINES"* ]] || die "$arm 红因没点名 lines 等值尺（现取 [$(clip "$RL" 120)]，期望前缀=AssertionError: lines facts=$((WANT_LINES + 1)) baseline=$WANT_LINES）⇒ 撞上了别道错，尺仍不可信（坑 646）";;
    pkgedge)  [[ $RL == "AssertionError: 白名单外还在漂：['pkg_edges']（白名单 "* ]] || die "$arm 红因没点名漂键尺的 pkg_edges（现取 [$(clip "$RL" 120)]）⇒ 漂键集合尺没有落点（坑 683）";;
    siteswap) [[ $RL == "AssertionError: 站点**内容**两侧不同而条数相同（$WANT_SITES 条）"* ]] || die "$arm 红因没点名站点内容尺（现取 [$(clip "$RL" 120)]）⇒ 条数尺之外的洞还开着（坑 637）";;
    sitecount) [[ $RL == "AssertionError: 站点条数 facts=$((WANT_SITES + 1)) baseline=$WANT_SITES "* ]] || die "$arm 红因没点名站点条数尺（现取 [$(clip "$RL" 120)]）⇒ 条数尺没牙（坑 648①）";;
  esac
  REDLINE+=("$RL")
  NRED=$((NRED + 1))
  say "  §1c 牙 $arm：人造漂喂进比较器 ⇒ 当场红、红因点名本臂那一道（wl=$( [ "$AWL" = "$WANT_WLIST" ] && echo 正式 || echo 合成含sites )，副本已删，真 facts 未动）"
done
# 第五臂（不许恒红）：只动 exempt 键 ⇒ 比较器必须仍绿，否则 52/50 键的设计差被算成漂（坑 636 的反面）
MF=$O/step200.facts.mut.exempt.json
MO=$O/step200.keys.mut.exempt.txt
[ -e "$MF" ] && die "exempt 诱饵副本已在盘：$MF（坑 528）"
: > "$MO"
ELND=$(python3 - "$FR" "$MF" <<'PY'
import json, sys
fp, out = sys.argv[1:3]
d = json.load(open(fp, encoding="utf-8"))
old, new = d["lex_stripped_files"], d["lex_stripped_files"] + 7
d["lex_stripped_files"] = new
json.dump(d, open(out, "w", encoding="utf-8"), ensure_ascii=True)
print("MUTLANDED arm=exempt old=%s new=%s" % (old, new))
PY
) || { rm -f "$MF"; die "exempt 注入腿自己红了（坑 536）"; }
[ -s "$MF" ] || { rm -f "$MF"; die "exempt 诱饵副本没写成（坑 536）"; }
printf '%s\n' "$ELND" >> "$MO"
if python3 "$KEYPY" "$MF" "$O/baseline.json" "$HEAD7" "$UNCOM" "$WANT_LINES" "$WANT_SITES" "$WANT_WLIST" "$LOCK_GOT" >>"$MO" 2>&1; then
  EXGREEN=1
else
  EXGREEN=0
fi
rm -f "$MF"
[ "$EXGREEN" = 1 ] || die "只动 exempt 键（lex_stripped_files +7）也被拒 ⇒ 漂键尺把 facts 52 键 / baseline 50 键的设计差算成漂（坑 636 反面）⇒ 这把尺恒红，正式腿的绿没有意义（坑 563）"
say "  §1c 牙 exempt：只动 exempt 键 ⇒ 比较器仍绿（尺=同一把 $KEYPY 双跑，证明前四臂不是恒红凑出来的）"
# 红因互异尺：四臂各钉一道不同的断言，若两条红因逐字相同 ⇒ 有两臂其实撞在同一道上（另一臂静默失配）
NDIST=$(printf '%s\n' "${REDLINE[@]}" | sort -u | grep -c .)
[ "$NRED" = "${#REDLINE[@]}" ] || die "红臂计数 $NRED ≠ 红因数组 ${#REDLINE[@]}（尺=数组长度）⇒ 计数与集合不同源（坑 648①）"
[ "$NRED" = "$WANT_TOOTH" ] || die "反证腿实测红臂 $NRED != 期望 $WANT_TOOTH（尺=循环实测计数，坑 648①）⇒ 四条牙没都闭上"
[ "$NDIST" = "$NRED" ] || die "红因去重后 $NDIST 条 < 臂数 $NRED（尺=sort -u × grep -c）⇒ 至少两臂撞在同一道断言上，被点名那道之外的尺仍没牙"
say "  §1c 牙 $((NRED + 1)) 臂（红 $NRED／互异 $NDIST／exempt 仍绿 1）：四道尺 lines 等值、白名单漂键、站点条数、站点内容各有独立落点（副本全删，真 facts 未动）"
say "  漂键实测 $XKNT 条（$XKCSV）⊆ 白名单 $XWL 条（$WANT_WLIST）｜站点 $XKSITE0->$XKSITE1 条数与内容两侧全等（尺=parsed facts×baseline 双读 + sorted 全等）｜键数 facts $XKF / baseline $XKRB"
# 三账的第三格（S_lockdial）另走一条通道现取：§1c 比较器的**输出必须恰 1 行**（坑 648②），
#   所以 lockdial 不能搭在那把尺的 stdout 上；这里单独读 facts.200.json 取数（等值断言已在 §1c 的 python 里，
#   两侧与 baseline.json 交叉），本行只负责给判定行那一格一个有出处的读数（坑 536：取不到就 FATAL）。
LD_GOT=$(python3 -c "import json,sys;d=json.load(open(sys.argv[1],encoding='utf-8'));assert 'lockdial_total' in d,'%s 缺 lockdial_total 键 ⇒ 不是 50 键口径的采集件（坑 636）'%sys.argv[1];print(d['lockdial_total'])" "$FR")
chknum LD_GOT "${LD_GOT:-x}"
[ "$LD_GOT" = "$WANT_LD" ] || die "S_lockdial facts 实测 $LD_GOT != 锚 $WANT_LD（尺=facts.200.json 键现取）⇒ 批 187 起基线 0，新增持锁跨网络拨号即红"
say "== 1d) 新面 200A 登记：sha12 + 执行态判据数 + 横幅分组尺 3/5/4/3/4/4（手写件、无生成器；自称条数走 python 字节安全尺＝本批 E 条）=="
[ -s "$FACE200" ] || die "新面件 $FACE200 缺失/零字节（坑 536）⇒ PLUS 没有出处"
SHA200_GOT=$(sha12_of "$FACE200")
chkhex SHA200_GOT "$SHA200_GOT"
[ "$SHA200_GOT" = "$SHA200_WANT" ] || die "200A sha12 现取 $SHA200_GOT ≠ 锚 $SHA200_WANT ⇒ 面在本腿开跑后又改过，判定串与一切以面为参照的腿（§4 反证、§4c 扫测、§5b 冒烟）同时作废（坑 631）"
F200_LINES=$(wc -l < "$FACE200")
chknum F200_LINES "$F200_LINES"
[ "$F200_LINES" = "$FACE200_LINES" ] || miss="$miss 200A 行数 $F200_LINES ≠ 锚 $FACE200_LINES（尺=wc -l）⇒ 面件与本批登记不一致"
# 基数尺：200A 与 199A 同族（手写件、无向量表），23 条全是字面 check("s200/<组>.<名>", …) ⇒
#   基数尺只能是 grep -c 'check("s200/'。批 196 那把 HkVec 行数尺在本件上实测恒得 0
#   （下句现取），留着它就是一把没有落点的空尺（坑 638）；生成器叙述随批 197 无生成件一并删除。
OLD_MEASURE=$(grep -c 'HkVec(' "$FACE200")
[ "$OLD_MEASURE" = 0 ] || miss="$miss 旧基数尺（HkVec 行数）在 200A 上实测 $OLD_MEASURE ≠ 0 ⇒ 本批面里混进了向量形，基数尺口径要重议（坑 638）"
N_EXEC=$(grep -c 'check("s200/' "$FACE200")
[ "$N_EXEC" -gt 0 ] || die "抽不出 check(\"s200/ 行数（实测 $N_EXEC）⇒ 面形变了，基数尺没有落点（坑 646）"
[ "$N_EXEC" = "$WANT200" ] || miss="$miss 200A 执行态判据实计 $N_EXEC ≠ 锚 $WANT200（尺=grep -c 'check(\"s200/'）⇒ 恒等式基数与面不一致（坑 648①）"
# 分组尺：**由注释横幅定界**，不数 check id 的第二段——本件实测 id 前缀 7 种（下句现取）而横幅组是 6 组
#   （组六「协商 / auth」把一个前缀拆不到组里：kex 2 + auth 2），拿前缀当组会并组还凑得出总数（坑 700 同族）。
PRE_FIX=$(grep -oE 'check\("s200/[a-z]+\.' "$FACE200" | sed -E 's/.*"s200\/([a-z]+)\./\1/' | sort -u | tr '\n' ' ')
N_PRE=$(wc -w <<<"$PRE_FIX")
say "  id 前缀实测 $N_PRE 种（[${PRE_FIX% }]）⇒ 与横幅组数不同维，分组尺只吃横幅（坑 700）"
# 横幅定界尺（awk 的 index() 吃**字面串**，LC_ALL=C 下按字节匹配是稳的）：
N_HEADCHK=$(awk 'index($0,"// ===== 组")>0{exit} index($0,"check(\"s200/")>0{n++} END{print n+0}' "$FACE200")
[ "$N_HEADCHK" = 0 ] || miss="$miss 第一个横幅之前还有 $N_HEADCHK 条判据 ⇒ 分组尺会把它算进组外，条数账对不上（坑 648①）"
MEAS=$(awk 'index($0,"// ===== 组")>0{if(seen)printf "%d ",c; c=0; seen=1; next} index($0,"check(\"s200/")>0{c++} END{if(seen)printf "%d\n",c}' "$FACE200")
[ -n "$MEAS" ] || die "横幅定界实测为空（尺=awk 数 // ===== 组 之间的 check 行）⇒ 面里横幅形制变了，分组尺没落点（坑 646）"
NGB=$(wc -w <<<"$MEAS")
[ "$NGB" = 6 ] || miss="$miss 横幅组实测 $NGB 组 ≠ 6 组（尺=awk 分段计数，值=[${MEAS// /,}]）⇒ 分组尺的维度与锚不一致（坑 648②）"
SUMG=$(awk '{s=0; for(i=1;i<=NF;i++)s+=$i; print s}' <<<"$MEAS")
[ "$SUMG" = "$N_EXEC" ] || miss="$miss 六组合计 $SUMG ≠ 基数 $N_EXEC（尺=横幅分段求和 vs 全局 grep -c）⇒ 有判据没归组，分组尺遮住了它（坑 700）"
# 对照尺（横幅自称的「（N 条）」必须与实测同值）：**改 python 逐行正则**，不再用 grep -oE '[一二三四…]'
#   ——批 197 现取：LC_ALL=C 下含全角字符的方括号类是按字节取补，本件六条横幅实测只抽出 4 个数
#   （组三/组五 的括号前有全角字符），尺子会静默漏计（坑 664 同族，本批 E 条）。
OLD_CLAIM=$(grep -oE '// ===== 组[一二三四五六七八九十]+：[^（]*（[0-9]+' "$FACE200" | grep -oE '[0-9]+$' | wc -w)
CLAIMS=$(FACE=$FACE200 python3 - <<'PY'
import os, re
pat = re.compile(r"// ===== 组[一二三四五六七八九十]+：.*?（(\d+) 条")
out = []
with open(os.environ["FACE"], encoding="utf-8") as f:
    for ln in f:
        m = pat.search(ln)
        if m:
            out.append(m.group(1))
print(" ".join(out))
PY
)
say "  E 条留痕（同一份面两把尺对撞）：LC_ALL=C 下含全角的方括号类尺只抽出 $OLD_CLAIM 个，python 逐行正则抽出 ${CLAIMS} 个 ⇒ 前一把会静默漏计，本批不拿它做判据（坑 664）"
[ -n "${CLAIMS:-}" ] || die "横幅自称条数抽不出（尺=python 逐行正则（N 条））⇒ 对照尺没有读数（坑 536）"
[ "$(wc -w <<<"$CLAIMS")" = "$NGB" ] \
  || miss="$miss 横幅自称条数抽出 $(wc -w <<<"$CLAIMS") 个 ≠ 组数 $NGB（值=[${MEAS// /,}] vs 自称=[$CLAIMS]，尺=python 正则）⇒ 对照尺没落点（坑 648②/665）"
if [ "$(tr ' ' '/' <<<"$MEAS" | sed 's#/$##')" != "$(tr ' ' '/' <<<"$CLAIMS" | sed 's#/$##')" ]; then
  miss="$miss 横幅自称条数 [$CLAIMS] ≠ 实测 [$MEAS]（尺=「（N 条）」python 抽取 vs 横幅间 check 行实数）⇒ 注释在骗人，分组尺的对照腿红（坑 648①）"
fi
GRP="$(tr ' ' '/' <<<"$MEAS" | sed 's#/*$##')"
[ "$GRP" = "$WANT_GROUPS" ] || miss="$miss 分组尺实测 $GRP ≠ 锚 $WANT_GROUPS（尺=横幅定界后逐组数 check 行）"
for gv in $MEAS; do
  [ "$gv" -gt 0 ] || miss="$miss 有一组实测 $gv 条 ⇒ 这一组空转（假白名单方向，坑 638）"
done
# 注册位：冒烟块 1 处 + 全量尾巴 1 处；只写冒烟块而漏全量尾巴 = 面在套跑里根本没跑（假绿账）
N_SMOKE=$(grep -cF 'VERIFY_ONLY") == "200A"' "$MAIN200")
N_SMOKECALL=$(grep -cE '^        tSshWire200\(\)[[:space:]]*$' "$MAIN200")
N_TAILCALL=$(grep -cE '^    tSshWire200\(\)[[:space:]]*$' "$MAIN200")
N_CALL=$((N_SMOKECALL + N_TAILCALL))
[ "$N_SMOKE" = 1 ] || miss="$miss main.cj 的 200A 冒烟块实测 $N_SMOKE ≠ 1（尺=grep -cF 字面锚）"
# 两把尺各自整行锚定（8 空格 vs 4 空格互斥），而不是宽松子串数出 2：否则缩进一变两臂互相顶包、账还是 2（坑 724 同族）。
[ "$N_SMOKECALL" = 1 ] || miss="$miss main.cj 冒烟块内 tSshWire200() 调用点实测 $N_SMOKECALL ≠ 1（尺=grep -cE 行首 8 空格整行锚）⇒ 面只在套跑里跑，冒烟侧没接线"
[ "$N_TAILCALL" = 1 ] || miss="$miss main.cj 全量尾巴 tSshWire200() 调用点实测 $N_TAILCALL ≠ 1（尺=grep -cE 行首 4 空格整行锚，与 8 空格锚互斥）⇒ 面在全量套跑里根本没跑（假绿账）"
MAIN_NOW_LN=$(wc -l < "$MAIN200")
chknum MAIN_NOW_LN "$MAIN_NOW_LN"
[ "$MAIN_NOW_LN" = "$MAIN_NOW" ] || miss="$miss main.cj 现盘 $MAIN_NOW_LN 行 ≠ 锚 $MAIN_NOW（尺=wc -l；注册前锚 $MAIN_PRE）⇒ 注册形与本批登记不一致"
MAIN_SHA_GOT=$(sha12_of "$MAIN200"); chkhex MAIN_SHA_GOT "$MAIN_SHA_GOT"
[ "$MAIN_SHA_GOT" = "$MAIN_SHA" ] || miss="$miss main.cj 现盘 sha12 $MAIN_SHA_GOT ≠ 锚 $MAIN_SHA ⇒ §2 的「改面」尺与这里的注册尺不是同一份形（坑 651）"
# MAIN_PRE / MAIN_NOW 若都只是常量，"注册净增 16 行"就是自己掩护自己（坑 651/668）。
#   起点另取一条通道：批 196 的 step199.log「199A 账」行印着当时的注册后行数，那正是本批的注册前值。
#   尺尾留 `.*` 而不是 `$`：那行行尾还有「（起点由 step198.log 现取）」一句，钉死行尾会抽空（坑 653）。
M199L=$(grep -c '^  199A 账' "$O/step199.log" 2>/dev/null)
[ "${M199L:-0}" = 1 ] || die "批 196 痕 $O/step199.log 里「199A 账」行实测 $M199L 条 ≠ 1（整行前缀锚定）⇒ 起点行数没有出处，MAIN_PRE 退回裸常量（坑 638/648②）"
MAIN_PRE_LOG=$(sed -nE 's/^  199A 账.*｜main [0-9]+->([0-9]+) 行.*$/\1/p' "$O/step199.log")
[ "$(printf '%s\n' "$MAIN_PRE_LOG" | grep -c .)" = 1 ] \
  || die "从 step199.log 抽出的起点行数不是单值（实测 $(printf '%s\n' "$MAIN_PRE_LOG" | grep -c .) 条，值=[${MAIN_PRE_LOG}]）⇒ 捕获组没整行锚定，会把判定痕里的别的数一并带出（坑 648②）"
chknum MAIN_PRE_LOG "$MAIN_PRE_LOG"
[ "$MAIN_PRE_LOG" = "$MAIN_PRE" ] \
  || miss="$miss 注册前锚 $MAIN_PRE ≠ 批 196 痕现取 $MAIN_PRE_LOG（尺=两条通道：常量锚 vs step199.log 的 199A 账行内）⇒ 起点被中途改过，或本批锚抄错批（坑 651）"
[ "$((MAIN_NOW_LN - MAIN_PRE_LOG))" = 16 ] \
  || miss="$miss 注册净增 $((MAIN_NOW_LN - MAIN_PRE_LOG)) 行 ≠ 16（尺=现盘 wc -l 减批 196 痕现取值）⇒ main.cj 里除了 200A 注册还有别的改动没记账"
say "  main 起点跨通道对撞（尺=锚 $MAIN_PRE vs 批 196 痕现取 $MAIN_PRE_LOG）：等值通过，注册净增 $((MAIN_NOW_LN - MAIN_PRE_LOG)) 行（两个 hunk）"
say "  200A 账（尺全现取）：sha12=$SHA200_GOT 行数=$F200_LINES 判据 $N_EXEC 条（grep -c 'check(\"s200/'，横幅 $NGB 组实测 [${MEAS// /,}]、自称 [$CLAIMS]）分组 $GRP｜注册 冒烟块 $N_SMOKE 调用点 $N_CALL（冒烟侧 $N_SMOKECALL + 全量尾巴 $N_TAILCALL，两把整行锚互斥）｜main ${MAIN_PRE_LOG}->${MAIN_NOW_LN} 行 sha12=$MAIN_SHA_GOT（起点由 step199.log 现取）"

# ============================================================================
say "== 2) 面树双尺 + 每件交付件「至少被一把尺抓到」（本批 mtime 尺对 cp -p 件实测失明＝坑 736，挂账 #227）=="
VROOT_SRC=$VFACEROOT/src
[ -d "$VROOT_SRC" ] || die "面树目录不存在（坑 536）"
FT0=$(git -C "$REPO" log -1 --format=%ct "$BASE")
[ -n "${FT0:-}" ] || die "取不到 $BASE 的 commit 时刻 ⇒ 时间尺空转（坑 646）"
chknum FT0 "$FT0"
VFILES=$(find "$VROOT_SRC" -name '*.cj' | wc -l)
VFACE=$(find "$VROOT_SRC" -name 't_*.cj' | wc -l)
for v in VFILES VFACE; do chknum "$v" "${!v:-x}"; done
[ "$VFACE" -gt 0 ] || die "面件实测 $VFACE 张 ⇒ find 的 -name t_\\*.cj 没落点（坑 646）"
DRIFTLIST=$(find "$VROOT_SRC" -name '*.cj' -newermt "@$FT0" | LC_ALL=C sort)
NDRIFT=$(printf '%s\n' "$DRIFTLIST" | grep -c .)
chknum NDRIFT "$NDRIFT"
# 归因清单（面侧交付件，相对 $VFACEROOT）：本批两件 = 新面 + 注册位。
VF_DEL=( "src/main.cj" "src/t_sshwire200.cj" )
NDV=${#VF_DEL[@]}
ABS_DEL=$(printf '%s\n' "${VF_DEL[@]/#/$VFACEROOT/}" | LC_ALL=C sort)
NABS=$(printf '%s\n' "$ABS_DEL" | grep -c .)
[ "$NABS" = "$NDV" ] || die "归因清单右列实测 $NABS 件 ≠ 数组 $NDV 件 ⇒ 右列没成型，comm 的差集会静默少一列（坑 691）"
# **时间尺的方向换了**：批 196 是「漂动件必须=归因清单」，本批退成「漂动件必须 ⊆ 归因清单」。
# 理由是本批现取实测（不是记忆）：$FACE200 的 mtime=$(date -d "@$(stat -c %Y "$FACE200")" '+%F %T')
#   早于 $BASE 的 commit 时刻 $(date -d "@$FT0" '+%F %T')（面在收盘提交**之前**就 cp 落盘），
#   而它在起点盘里没有条目 ⇒ find -newermt 这把尺对"早于提交落盘 / cp -p 保时间戳"的件**先天失明**
#   （坑 736）。所以绿只能由两把尺的**并集**给，且每件交付件要单独点名它被哪把尺抓到。
EXTRA=$(comm -23 <(printf '%s\n' "$DRIFTLIST") <(printf '%s\n' "$ABS_DEL")); rcx=$?
[ "$rcx" = 0 ] || die "时间尺子集 comm -23 rc=$rcx ≠ 0 ⇒ 这把尺没跑，读数不许记 0（坑 660/691）"
NEXTRA=$(printf '%s\n' "$EXTRA" | grep -c .)
[ "$NEXTRA" = 0 ] || miss="$miss 时间尺抓到 $NEXTRA 件**未登记**的漂动：$(echo "$EXTRA" | tr '\n' ' ')（尺=comm -23 漂动集 减 归因清单，rc=$rcx）⇒ 清单不全 = 起点盘漏件（假白名单）"
VTMP=$O/faces.step200.now
: > "$VTMP"
while read -r fn; do printf '%s  %s\n' "$(sha256sum < "$fn" | cut -c1-12)" "$fn" >> "$VTMP"; done < <(find "$VROOT_SRC" -name '*.cj' | LC_ALL=C sort)
VCUR=$(grep -c . "$VTMP")
chknum VCUR "$VCUR"
[ "$VCUR" = "$VFILES" ] || die "指纹盘条数 $VCUR ≠ find 件数 $VFILES（尺=两把独立计数）⇒ 盘是半截件（坑 536/646）"
VFP=$PRE200
[ -s "$VFP" ] || die "缺起点盘 $VFP（坑 528/536）⇒ 指纹尺没有对照侧，不许只靠时间尺记绿"
XPREN=$(grep -c . "$VFP")
chknum XPREN "$XPREN"
[ "$XPREN" -gt 0 ] || die "起点盘 $VFP 抽不出条目（实测 $XPREN，尺=grep -c .）⇒ 空盘＝零覆盖的假白名单（坑 646）"
NEWONLY=$(comm -13 <(awk '{print $2}' "$VFP" | LC_ALL=C sort) <(awk '{print $2}' "$VTMP" | LC_ALL=C sort))
NN=$(printf '%s\n' "$NEWONLY" | grep -c .)
# join 的键与被检维度必须同源（坑 654/745）：本腿 export LC_ALL=C，所以现盘不报；但 `sort -k2`（键取到行尾）
#   配不带 LC_ALL 的 join 在非 C 语言的沙箱里实测会报 "input is not in sorted order"（批 197 干跑）——
#   口径写死成「LC_ALL=C join ＋ sort -k2,2」才不靠环境，也不靠下一层 2>/dev/null 兜。
CHANGED=$(LC_ALL=C join -1 2 -2 2 <(LC_ALL=C sort -k2,2 "$VFP") <(LC_ALL=C sort -k2,2 "$VTMP") | awk '$2!=$3{print $1}' | LC_ALL=C sort)
NC=$(printf '%s\n' "$CHANGED" | grep -c .)
# 本批主张：面树只新增 1 件（200A）+ 只改 1 件（main.cj 注册），且**改的就是注册**（sha 撞 §1d 的锚）。
[ "$NN" = 1 ] || miss="$miss 指纹尺新增实测 $NN 件 ≠ 1（值=[$(echo "$NEWONLY" | tr '\n' ' ')]，尺=comm -13 起点盘 减 现盘 的路径列）⇒ 与本批主张（只加 200A）不符"
[ "$NC" = 1 ] || miss="$miss 指纹尺 sha 漂离实测 $NC 件 ≠ 1（值=[$(echo "$CHANGED" | tr '\n' ' ')]，尺=join 两侧后按 sha 列不等计数）⇒ main 之外还有件被改而没记账（坑 637）"
grep -qxF "$FACE200" <<<"$NEWONLY" || miss="$miss 新增件里没有 200A（尺=grep -qxF 整行于 comm 输出）⇒ 面没落盘或落在别处：$(echo "$NEWONLY" | tr '\n' ' ')"
grep -qxF "$MAIN200" <<<"$CHANGED" || miss="$miss sha 漂离件里没有 main.cj（尺=grep -qxF 整行于 join 输出）⇒ 注册没落盘：$(echo "$CHANGED" | tr '\n' ' ')"
# 盘的列形是「sha12␣␣路径」（§2 建盘那行 printf 定死）⇒ 值取 $1、路径比 $2；写成 $3 是抄错列（批 197 首跑实测）
MAIN_FP_SHA=$(awk -v p="$MAIN200" '$2==p{print $1}' "$VTMP")
[ -n "$MAIN_FP_SHA" ] || die "现盘指纹里抽不出 main.cj 的 sha（尺=awk 按 $2==路径 取 $1，盘 $(grep -c . "$VTMP") 行）⇒ 列形或路径口径变了，本腿拒绝猜（坑 646）"
[ "${MAIN_FP_SHA:-}" = "$MAIN_SHA" ] || miss="$miss 指纹盘里 main.cj 的 sha $MAIN_FP_SHA ≠ §1d 锚 $MAIN_SHA（尺=两条通道：现取盘行 vs 注册尺）⇒ 改的不是注册那份形（坑 651）"
LEFTD=$( { printf '%s\n' "$NEWONLY"; printf '%s\n' "$CHANGED"; } | LC_ALL=C sort )
NLLEFT=$(printf '%s\n' "$LEFTD" | grep -c .)
[ "$NLLEFT" = "$((NN + NC))" ] || die "左列实测 $NLLEFT 条 ≠ 新增 $NN + 漂离 $NC ⇒ 两集有重件或有条目被吞（坑 691）"
# 改动集的双尺并集（坑 744，批 197 实弹在 §7 自相矛盾闸上炸出来的）：仓内侧走 git 三把尺 $NCHG，
#   面树侧走指纹尺左列 $NLLEFT（新增 ∪ sha 漂离）。出处件自 chglist.sh 入仓起把面树件也计进 n
#   （本批实测 13＝仓内 11＋面树 2），而旧口径拿「git 侧现算」填判定行的"现算"那一格 ⇒
#   判定行会印成「盘上 13 件＝现算 11 件」的假话；闸把它拦住了，但拦在最后一节＝白跑一轮全量。
#   这里**不用** $NDRIFT 代面树侧：坑 736 已证时间尺对「早于提交落盘 / cp -p 保时间戳」的件先天失明
#   （本批时间尺只抓到 main.cj 一件，200A 靠指纹尺才被抓到）。
UNION_GOT=$((NCHG + NLLEFT))
[ "$UNION_GOT" = "$CLN" ] && [ "$CLN" = "$NBODY" ] \
  || die "改动集三通道不同值：本腿 git 并集 $NCHG ＋ 面树指纹并集 $NLLEFT = $UNION_GOT／出处件表头自称 $CLN／正文实测 $NBODY（尺=三条各自现取）⇒ 两条腿不同刻，或面树侧有一把尺漏计（坑 744/736/668）"
OFFDISK=$(comm -23 <(printf '%s\n' "$LEFTD") <(printf '%s\n' "$ABS_DEL")); rcoff=$?
[ "$rcoff" = 0 ] || die "指纹差集 comm -23 rc=$rcoff ≠ 0 ⇒ 这把尺根本没跑，读数不许记 0（坑 660/691）"
NOFF=$(printf '%s\n' "$OFFDISK" | grep -c .)
[ "$NOFF" = 0 ] || miss="$miss 指纹盘有 $NOFF 件漂离不在归因清单：$(echo "$OFFDISK" | tr '\n' ' ')（尺=comm 现取，新增 $NN / 改面 $NC）"
# 正证腿（坑 489/691）：往左列塞一条不在归因清单上的路径，同一把尺必须报越界 1 件。
SPOOFD=$( { printf '%s\n' "$LEFTD"; printf '%s\n' "$VFACEROOT/src/t_step200_spoof736.cj"; } | LC_ALL=C sort )
SOD=$(comm -23 <(printf '%s\n' "$SPOOFD") <(printf '%s\n' "$ABS_DEL")); rcsp=$?
[ "$rcsp" = 0 ] || die "正证腿 comm rc=$rcsp ≠ 0（坑 691）"
SNOFF=$(printf '%s\n' "$SOD" | grep -c .)
[ "$SNOFF" = 1 ] || die "正证腿实测越界 $SNOFF ≠ 1 ⇒ 这把尺在本机没牙，未登记 $NOFF 的绿作废（坑 489）"
# **B 条闸（本批新立，坑 736 的正脸）**：每件交付件必须至少被一把尺抓到。
#   只钉"两把尺各自全绿"会漏掉最阴的一形——时间尺失明、指纹尺也漏登记（起点盘本身少件）⇒ 两侧互相圆场。
NMISS=0; MISSLIST=""
for rel in "${VF_DEL[@]}"; do
  abs=$VFACEROOT/$rel
  ct=0; cf=0
  grep -qxF "$abs" <<<"$DRIFTLIST" && ct=1
  grep -qxF "$abs" <<<"$LEFTD" && cf=1
  mt=NA; [ -e "$abs" ] && mt=$(date -d "@$(stat -c %Y "$abs")" '+%F %T')
  say "  $(basename "$rel")：时间尺 $([ "$ct" = 1 ] && echo 抓到 || echo 失明)（mtime=$mt vs $BASE 时刻 $(date -d "@$FT0" '+%F %T')）｜指纹尺 $([ "$cf" = 1 ] && echo 抓到 || echo 未漂)"
  [ "$((ct + cf))" -gt 0 ] || { NMISS=$((NMISS + 1)); MISSLIST="$MISSLIST $rel"; }
done
chknum NMISS "$NMISS"
[ "$NMISS" = 0 ] || miss="$miss 有 $NMISS 件交付件**两把尺都没抓到**（$MISSLIST，尺=逐件 ct+cf 实测计数）⇒ 改动没落盘，或起点盘漏登记把洞藏成了双绿（坑 736/646）"
V200=$O/faces.pre200.txt
if [ -s "$V200" ]; then
  if cmp -s "$VTMP" "$V200"; then VST=SAME
  else miss="$miss 本批起点盘 $V200 与现取盘不等（差异 $(cmp -l "$VTMP" "$V200" 2>/dev/null | wc -l) 字节）⇒ 起点盘被中途改过（坑 528 只建不改）"; VST=漂; fi
else
  NCOVER=0; [ "$NOFF" = 0 ] && [ "$NEXTRA" = 0 ] && [ "$NMISS" = 0 ] && NCOVER=1
  [ "$NCOVER" = 1 ] || die "两把尺已红（未登记漂动 $NEXTRA／指纹越界 $NOFF／双尺失明 $NMISS）而起点盘缺失 ⇒ 没有资格固化本批锚（坑 528/646）"
  cp -p "$VTMP" "$V200"; VST=新建固化
fi
chkhex MAIN_FP_SHA "${MAIN_FP_SHA:-x}"
say "  面树账（双尺现取）：.cj $VFILES 件／面件 $VFACE 件｜时间尺自 $BASE（$(date -d "@$FT0" '+%F %T')）漂动 $NDRIFT 件，未登记 $NEXTRA 件（comm rc=$rcx）⇒ 本批方向是「⊆」而非「＝」（坑 736）"
say "  指纹尺（锚 $VFP $XPREN 件 vs 现取 $VCUR 件，尺=comm -13/join/comm -23 双 <(…) 且 rc 现取）：新增 $NN（$(echo "$NEWONLY" | tr '\n' ' ')）／sha 漂离 $NC（$(echo "$CHANGED" | tr '\n' ' ')）／未登记 $NOFF（comm rc=$rcoff，左列 $NLLEFT 条·右列 $NABS 条）｜正证腿注入 1 条未登记路径实测越界 $SNOFF 件（rc=$rcsp）｜双尺失明 $NMISS 件｜$V200=$VST"

# ============================================================================
say "== 3) 顺序哨兵现盘自洽（$O/order191.log）+ order191.sh 台架↔仓内同字节 + 驱动锚 $ORD_DRV_SHA/$ORD_DRV_LINES 行 =="
# 本批不动 tunnel.cj ⇒ order191 只作**现盘自洽**复核（不重跑九臂）；新鲜度尺换成
# 「日志必须不比 tunnel.cj 旧」而不是「必须比某驱动新」（批 193 没改驱动，旧尺是恒真的空话，坑 668）。
OL=$O/order191.log
TEF=$O/order191.teeth.txt
[ -s "$OL" ] || die "缺 $OL 或零字节（坑 536）⇒「锁内拍快照、出锁发布」退回纯文字主张"
[ -s "$TEF" ] || die "缺 $TEF 或零字节（坑 536）"
nSelfLoose=$(grep -acF '[SELFTEST]' "$OL")
nSelf=$(grep -acE '^\[SELFTEST\]' "$OL")
[ "$nSelf" = 0 ] || die "order191.log 含行首 [SELFTEST] 标记 $nSelf 行（尺=grep -cE 行首锚）⇒ 自检轮不作入树证据（坑 489/659）"
[ "$nSelfLoose" = "$nSelf" ] || say "  注：宽松串命中 $nSelfLoose 行而行首锚 0 行 ⇒ 那是说明行不是标记本体（坑 659），采信行首锚"
PAT_GUARD="^\[GUARD\] 现树 tunnel\.cj sha12=$TSHA_GOT 期望=$WANT_TLSHA 行数=$WANT_TLINES 发布点行级=$NPUB_GOT$"
n1=$(grep -cE "$PAT_GUARD" "$OL")
[ "$n1" = 1 ] || miss="$miss order191.log 的 GUARD 锚整行命中 $n1 ≠ 1（模式见上）⇒ 日志与本批不同树（坑 646/631）"
oline=$(sed -nE 's/^臂数 ([0-9]+) 通过 ([0-9]+) 失败 ([0-9]+)$/\1 \2 \3/p' "$OL" | tail -1)
read -r ON OP OF <<<"$oline"
case "${ON:-x}${OP:-x}${OF:-x}" in ''|*[!0-9]*) miss="$miss ORDER191 臂账抽取失败（[$oline]）⇒ 汇总行形变了（坑 646）"; ON="";; *)
  [ "$((OP + OF))" = "$ON" ] && [ "$OF" = 0 ] && [ "$ON" -gt 0 ] || miss="$miss ORDER191 臂账 [$oline] 不自洽（须 通过+失败==臂数、失败=0）";; esac
NDRV=$(awk '/^ARMS=\(/{f=1} f{print} f && /\)$/{f=0}' "$GG/order191.sh" | grep -oE '"[A-Z][A-Za-z0-9_]*:' | wc -l)
[ "$NDRV" -gt 0 ] || miss="$miss 从仓内 order191.sh 数不出 ARMS 臂数（驱动形状变了，坑 646）"
[ -z "${ON:-}" ] || [ "$ON" = "$NDRV" ] || miss="$miss ORDER191 臂账 $ON ≠ 驱动实测 $NDRV ⇒ 尺子改过没重跑（坑 499）"
[ "$NDRV" = "$ORDER_N" ] || miss="$miss 驱动实测臂数 $NDRV ≠ 锚 $ORDER_N（尺=ARMS 数组行内大写名计数）"
n3=$(grep -cE '^ORDER191: OK ' "$OL")
[ "$n3" = 1 ] || miss="$miss order191.log 判定行命中 $n3 ≠ 1（坑 561）"
[ "$OL" -nt "$TUN" ] || miss="$miss order191.log 不比 tunnel.cj 新 ⇒ 热路径改过而九臂没重跑（坑 499）"
[ -s "$G/order191.sh" ] || die "缺台架件 $G/order191.sh（坑 536）⇒ 台架↔仓内对拍没有对照侧"
# 驱动自身的锚：本批不重跑九臂、只吃批 196 的现盘痕 ⇒ 前提是那把尺**没换形**。
#   尺一换形，旧日志的「臂数 9 通过 9 失败 0」就不再是本批的读数（坑 631/563 同族）。
DSHA=$(sha12_of "$G/order191.sh"); DLN=$(wc -l < "$G/order191.sh")
chkhex DSHA "$DSHA"; chknum DLN "$DLN"
[ "$DSHA" = "$ORD_DRV_SHA" ] || miss="$miss order191.sh 台架现盘 $DSHA != 锚 $ORD_DRV_SHA ⇒ 驱动在本腿开跑前被改过，$OL 是旧尺读数（须重跑九臂再入树，坑 631）"
[ "$DLN" = "$ORD_DRV_LINES" ] || miss="$miss order191.sh 行数 $DLN != 锚 $ORD_DRV_LINES（尺=wc -l）⇒ 与批 196 收盘形不一致"
cmp -s "$G/order191.sh" "$GG/order191.sh" || miss="$miss order191.sh 台架($(sha12_of "$G/order191.sh"))≠仓内($(sha12_of "$GG/order191.sh"))（尺=cmp -s）⇒ 跑的不是入仓件（坑 542）"
for c in "$G/order191.sh" "$GG/order191.sh"; do
  cg=$(grep -c '落点越界' "$c")
  [ "$cg" -ge 1 ] || miss="$miss $c 的落点越界闸实测 $cg = 0 ⇒ #188 的处置没回灌到这一侧（坑 666）"
done
TE_SHA=$(sha12_of "$TEF"); TEN=$(grep -c . "$TEF")
[ "$TE_SHA" = "$TE_SHA_WANT" ] || miss="$miss 牙串 sha $TE_SHA ≠ 锚 $TE_SHA_WANT（批 189 收盘锚）⇒ 既有牙串不许改"
[ "$TEN" = "$TE_N" ] || miss="$miss 牙串条数 $TEN ≠ 锚 $TE_N（尺=grep -c .）"
say "  order191 现盘账：驱动锚 $ORD_DRV_SHA/$ORD_DRV_LINES 行（台架实测 $DSHA/$DLN，仓内 $(sha12_of "$GG/order191.sh")/$(wc -l < "$GG/order191.sh")）｜臂账 ${ON:-?}/${OP:-?}/${OF:-?}=驱动实测 $NDRV（锚 $ORDER_N）｜GUARD 命中 $n1 判定行 $n3｜日志比 tunnel.cj 新=$([ "$OL" -nt "$TUN" ] && echo 是 || echo 否)｜台架 sha12=$(sha12_of "$G/order191.sh") 仓内 $(sha12_of "$GG/order191.sh")｜牙串 $TEN 条 $TE_SHA"

# ============================================================================
say "== 4) 面有牙反证现盘（$O/teeth200a.log；本腿只读不重跑，臂账一律由驱动现取）=="
# 批 197 相对批 196 的三处形状差（判定行 P11/P11B 随之改）：
#   ①teeth200a **只有面臂**（无源形尺臂）⇒ 红串不再是"面臂/尺臂"两段压缩串，改成逐臂
#     「$nm 态=$st 红 $nr 条」行 + 盘上同名 .red 现取（判定行不印每臂条数 ⇒ 条数只能我自己数，
#     否则那一格没有第二通道，坑 662）；②新增 **dn** 态（坑 735）⇒ 无牙侧与 DEAD 侧只会出现一侧，
#     本腿钉「NNOTEETH + NDEAD == 驱动 dn/noteeth 声明数」而**不钉 T3 落哪一侧**（钉具体侧＝拿真机
#     内存态势当期望值，坑 658）；③名单对撞从"引用日志一句话"改成"逐臂把驱动 MUST 撞盘上 .red"。
TL=$O/teeth200a.log
[ -s "$TL" ] || die "缺 $TL 或零字节（坑 536）⇒「200A 不是恒绿面」退回纯文字主张（坑 489）"
[ -s "$G/teeth200a.sh" ] || die "缺驱动件 $G/teeth200a.sh（坑 536）⇒ 臂账没有出处，本腿只能吃日志自报（假绿方向）"
L0=$(sed -nE 's/^\[落点自证\] LOG=[^ ]+  O=([^ ]+)  尺=teeth200a  SB=[^ ]+$/\1/p' "$TL" | head -1)
[ -n "$L0" ] || die "teeth200a.log 抽不出落点行（首行形变了，坑 646）⇒ 无法证明这份痕属于本轮台架"
[ "$L0" = "$O" ] || die "teeth200a.log 的落点是 [$L0] 而本轮 \$O 是 [$O]（尺=整行锚定 + 等值）⇒ 沙箱痕不得作正式证据（坑 656/660）"
nOKt=$(grep -cE '^TEETH200A: OK ' "$TL")
[ "$nOKt" = 1 ] || die "teeth200a 判定行命中 $nOKt ≠ 1（尺=grep -cE 行首锚）⇒ 没有判定痕或有份数不明，本腿拒绝记绿（坑 561）"
nBX=$(grep -cE '^TEETH200A: 反抽自证通过 ' "$TL")
[ "$nBX" = 1 ] || miss="$miss teeth200a 反抽自证行命中 $nBX ≠ 1（尺=行首锚）⇒ 判定行的臂账没做同刻同源反抽（坑 662）"
nFTt=$(grep -cE '^TEETH200A: FATAL' "$TL")
[ "$nFTt" = 0 ] || miss="$miss teeth200a.log 含 FATAL $nFTt 行 ⇒ 与 OK 判定行并存即本轮作废（还原没净，坑 561/662）"
nTR=$(grep -cE '^\[TRAP-RESTORE\]' "$TL")
[ "$nTR" = 0 ] || miss="$miss teeth200a.log 含 [TRAP-RESTORE] $nTR 行 ⇒ 上一腿是异常退出的，起点 sha 须人工复核（坑 561）"
nIJ=$(grep -cE ': INJECT-FAIL ' "$TL")
[ "$nIJ" = 0 ] || miss="$miss teeth200a.log 含 INJECT-FAIL $nIJ 行 ⇒ 注入痕有他臂残留，红集合是并集（坑 724）"
# ---- 驱动侧臂账（现取，不写死）----
# 行首的两个空格必须剥掉：键带空格而后面 `for anm in $ARMLIST` 会被分词剥掉 ⇒ set -u 当场崩（批 197 首跑实测）
ARMROWS=$(sed -nE "/^ARMS=\(/,/^\)/p" "$G/teeth200a.sh" | grep -E "^[[:space:]]+'" | tr -d "'" | sed -E 's/^[[:space:]]+//')
NARMS_DRV=$(printf '%s\n' "$ARMROWS" | grep -c .)
chknum NARMS_DRV "$NARMS_DRV"
[ "$NARMS_DRV" -gt 0 ] || die "从 $G/teeth200a.sh 的 ARMS 块数不出臂（实测 $NARMS_DRV）⇒ 驱动形变了，臂账尺没落点（坑 646）"
NARMS_UNIQ=$(printf '%s\n' "$ARMROWS" | cut -d'|' -f1 | LC_ALL=C sort -u | grep -c .)
[ "$NARMS_UNIQ" = "$NARMS_DRV" ] || die "ARMS 里臂名去重后 $NARMS_UNIQ ≠ 行数 $NARMS_DRV ⇒ 有重名臂，逐臂读日志会串行（坑 646）"
declare -A ST_DECL MUST NEVER
ARMLIST=""; RED_DECL=0; ZERO_DECL=0; NOTE_DECL=0; DN_DECL=0; DEAD_DECL=0
while IFS='|' read -r anm atgt ast amust anever; do
  [ -n "$anm" ] || continue
  case "$ast" in
    red) RED_DECL=$((RED_DECL + 1));;
    zerored) ZERO_DECL=$((ZERO_DECL + 1));;
    noteeth) NOTE_DECL=$((NOTE_DECL + 1));;
    dn) DN_DECL=$((DN_DECL + 1));;
    dead) DEAD_DECL=$((DEAD_DECL + 1));;
    *) die "臂 $anm 的声明态 [$ast] 未知（尺=驱动第 3 段）⇒ 臂表与消费端口径脱钩（坑 646）";;
  esac
  ST_DECL[$anm]=$ast; MUST[$anm]=$amust; NEVER[$anm]=$anever; ARMLIST="$ARMLIST $anm"
done < <(printf '%s\n' "$ARMROWS")
NDECL=$((RED_DECL + ZERO_DECL + NOTE_DECL + DN_DECL + DEAD_DECL))
[ "$NDECL" = "$NARMS_DRV" ] || die "声明态分桶实测 $NDECL ≠ 臂数 $NARMS_DRV（尺=逐臂 case 计数）⇒ 有臂没进账（坑 648①）"
# ---- 判定行反抽：两把尺（坑 669 替换段只认 \1..\9；两侧各自整段重述，不用 .* 跨段重复抽，坑 668）----
JB=$(sed -nE 's/^TEETH200A: OK 臂数 ([0-9]+)（有判定行 ([0-9]+)、DEAD ([0-9]+)；其中红>=1 的 ([0-9]+) 臂、诱饵零红 ([0-9]+) 臂、无牙登记 ([0-9]+) 臂）｜面基数 ([0-9]+) 恒等式.*/\1 \2 \3 \4 \5 \6 \7/p' "$TL" | tail -1)
JB2=$(sed -nE 's/^TEETH200A: OK .*｜互异 ([0-9]+) 对 ([0-9]+) 相同｜还原两件 sha12 ([0-9a-f]{12})\/([0-9a-f]{12}) 撞起点、复跑 pass=([0-9]+) fail=([0-9]+)$/\1 \2 \3 \4 \5 \6/p' "$TL" | tail -1)
[ -n "$JB" ] || die "teeth 判定行段 1 反抽不中（尺=sed 整行锚定）⇒ 文案与尺子脱钩，本腿拒绝记绿（坑 648②）：$(clip "$(grep -m1 '^TEETH200A: OK ' "$TL")" 200)"
[ -n "$JB2" ] || die "teeth 判定行段 2 反抽不中（尺=sed 行尾锚「复跑 pass=N fail=M」）：$(clip "$(grep -m1 '^TEETH200A: OK ' "$TL")" 200)（坑 648②）"
read -r jNA jNRES jNDEAD jNRED jNZERO jNNOTE jWANT <<<"$JB"
read -r jNPAIR jNSAME jSHT jSHF jRPASS jRFAIL <<<"$JB2"
for v in jNA jNRES jNDEAD jNRED jNZERO jNNOTE jWANT jNPAIR jNSAME jRPASS jRFAIL; do chknum "$v" "${!v}"; done
for v in jSHT jSHF; do chkhex "$v" "${!v}"; done
[ "$jNA" = "$NARMS_DRV" ] || die "teeth 判定行臂数 $jNA ≠ 驱动 ARMS 实测 $NARMS_DRV（尺=两处独立现取）⇒ 名单改过没重跑（坑 499/662）"
[ $((jNRES + jNDEAD)) = "$jNA" ] || miss="$miss teeth 臂账不自洽：有判定行 $jNRES + DEAD $jNDEAD ≠ 臂数 $jNA（坑 648②）"
[ $((jNRED + jNZERO + jNNOTE)) = "$jNRES" ] || miss="$miss teeth 红账不自洽：红>=1 $jNRED + 诱饵零红 $jNZERO + 无牙 $jNNOTE ≠ 有判定行 $jNRES（坑 648②）"
[ "$jWANT" = "$WANT200" ] || miss="$miss teeth 面基数 $jWANT ≠ §1d 面文件实计 $WANT200（尺=两条通道：teeth 现取 vs grep -c 'check(\"s200/'）⇒ 基数口径漂了（坑 648①）"
[ "$jSHT" = "$WANT_TRA_SHA" ] || miss="$miss teeth 还原锚 transport $jSHT ≠ 本批零改动锚 $WANT_TRA_SHA（尺=§0 同一条锚）⇒ 反证腿跑的不是本批产品树形（坑 651）"
[ "$jSHF" = "$SHA200_WANT" ] || miss="$miss teeth 还原锚 face $jSHF ≠ 200A 锚 $SHA200_WANT ⇒ 反证腿跑的不是入树那份面（坑 651）"
NSTATE=$(grep -cE '^[A-Za-z0-9_]+ 态=' "$TL")
[ "$NSTATE" = "$jNA" ] || miss="$miss 逐臂态行实测 $NSTATE ≠ 臂数 $jNA（尺=grep -cE 行首锚 + 驱动实测）⇒ 有臂没走完没落痕（坑 536）"
# ---- 逐臂对撞：日志行 ↔ 盘上 .red ↔ 驱动声明（MUST 落点、NEVER 不塌、恒等式、诱饵零红）----
NLIN=0; NREDM=0; NZEROM=0; NNTEM=0; NDEADM=0; NIDOK=0; NCOLL=0; ARMBAD=""
declare -A ARMSHA=()
for anm in $ARMLIST; do
  st=${ST_DECL[$anm]:-}
  [ -n "$st" ] || die "逐臂对撞取不到臂 [$anm] 的声明态（尺=驱动 ARMS 第 3 段，名单共 $(wc -w <<<"$ARMLIST") 词）⇒ 键名与名单不同源，红账会串（批 197 首跑教训：行首空格没剥，坑 646）"
  ln=$(grep -E "^$anm 态=" "$TL" | tail -1)
  [ -n "$ln" ] || { ARMBAD="$ARMBAD $anm(缺态行)"; continue; }
  NLIN=$((NLIN + 1))
  case "$ln" in
    *" 态=DEAD "*)
      NDEADM=$((NDEADM + 1))
      [ -e "$O/teeth200a.$anm.red" ] || { ARMBAD="$ARMBAD $anm(DEAD 无 .red 空件)"; continue; }
      [ "$(grep -c . "$O/teeth200a.$anm.red")" = 0 ] || { ARMBAD="$ARMBAD $anm(DEAD 却有非空 .red)"; continue; }
      case "$st" in dead|dn) : ;; *) ARMBAD="$ARMBAD $anm(实测 DEAD 而声明 $st)";; esac
      [ -s "$O/teeth200a.$anm.dead" ] || ARMBAD="$ARMBAD $anm(DEAD 无痕件)"
      continue ;;
  esac
  gnr=$(sed -nE "s/^$anm 态=[a-z]+ 红 ([0-9]+) 条 .*/\1/p" <<<"$ln")
  gst=$(sed -nE "s/^$anm 态=([a-z]+) 红 .*/\1/p" <<<"$ln")
  chknum gnr "${gnr:-x}"
  [ "$gst" = "$st" ] || { ARMBAD="$ARMBAD $anm(日志态 $gst ≠ 声明 $st)"; continue; }
  rf=$O/teeth200a.$anm.red
  [ -e "$rf" ] || { ARMBAD="$ARMBAD $anm(盘上无 $rf)"; continue; }
  wcnt=$(grep -c . "$rf")
  [ "$wcnt" = "$gnr" ] || { ARMBAD="$ARMBAD $anm(日志红 $gnr ≠ 盘上 $wcnt)"; continue; }
  ARMSHA[$anm]=$(sha256sum "$rf" | cut -c1-12)
  if [ -s "$O/teeth200a.$anm.run.log" ]; then
    rp=$(grep -oP '^pass=\K[0-9]+' "$O/teeth200a.$anm.run.log" | tail -1)
    rfx=$(grep -oP '^pass=[0-9]+ fail=\K[0-9]+' "$O/teeth200a.$anm.run.log" | tail -1)
    if [ -n "${rp:-}" ] && [ -n "${rfx:-}" ]; then
      chknum rp "$rp"; chknum rfx "$rfx"
      # 恒等式**我自己复算**（不吃 teeth 的判定行）：pass+fail 必须恰等于 §1d 的基数
      if [ $((rp + rfx)) = "$WANT200" ] && [ "$rfx" = "$gnr" ]; then NIDOK=$((NIDOK + 1)); else ARMBAD="$ARMBAD $anm(恒等式复算不过 pass=$rp fail=$rfx 红=$gnr 基数=$WANT200)"; fi
    fi
  fi
  case "$st" in
    red)
      NREDM=$((NREDM + 1))
      [ "$gnr" -ge 1 ] || ARMBAD="$ARMBAD $anm(声明 red 而实测 0 红)"
      missm=""
      for c in ${MUST[$anm]}; do grep -qxF "$c" "$rf" || missm="$missm $c"; done
      [ -z "$missm" ] || ARMBAD="$ARMBAD $anm(必红未落[$missm])"
      NCOLL=$((NCOLL + 1))
      ;;
    zerored)
      NZEROM=$((NZEROM + 1))
      [ "$gnr" = 0 ] || ARMBAD="$ARMBAD $anm(诱饵臂实测红 $gnr 条 ⇒ 面吃形状不吃主张)"
      ;;
    noteeth|dn)
      NNTEM=$((NNTEM + 1))
      [ "$gnr" = 0 ] || ARMBAD="$ARMBAD $anm($st 臂实测红 $gnr 条 ⇒ 盲区口径要改写)"
      ;;
  esac
  for c in ${NEVER[$anm]}; do
    if [ -s "$rf" ] && grep -qxF "$c" "$rf"; then ARMBAD="$ARMBAD $anm(不许塌 $c 塌了)"; fi
  done
done
[ -z "$ARMBAD" ] || miss="$miss teeth200a 逐臂对撞红：$ARMBAD（尺=驱动声明×日志态行×盘上 .red 三侧同刻）⇒ 反证腿读数不可采信（坑 685/662）"
[ "$NLIN" = "$jNA" ] || miss="$miss 逐臂读数成功实测 $NLIN ≠ 臂数 $jNA（尺=循环内实测计数，坑 648①）"
[ "$NIDOK" = "$jNRES" ] || miss="$miss 恒等式独立复算通过 $NIDOK ≠ 有判定行的臂 $jNRES（尺=我自己从每臂 run.log 现取 pass/fail 相加撞基数）⇒ teeth 那句「恒等式逐臂成立」没有第二通道（坑 662）"
[ "$NREDM" = "$jNRED" ] || miss="$miss 我实测红臂 $NREDM ≠ 判定行 $jNRED（尺=逐臂 .red 现数）"
[ "$NZEROM" = "$jNZERO" ] || miss="$miss 我实测零红臂 $NZEROM ≠ 判定行 $jNZERO（同上）"
[ "$NDEADM" = "$jNDEAD" ] || miss="$miss 我实测 DEAD 臂 $NDEADM ≠ 判定行 $jNDEAD（同上）"
[ "$NNTEM" = "$jNNOTE" ] || miss="$miss 我实测无牙臂 $NNTEM ≠ 判定行 $jNNOTE（同上）"
[ "$RED_DECL" = "$jNRED" ] || miss="$miss 驱动声明 red 臂 $RED_DECL ≠ 实测红臂 $jNRED ⇒ dn/noteeth 臂其实有牙（记录件 §四 的盲区口径须改写，坑 735）"
[ "$ZERO_DECL" = "$jNZERO" ] || miss="$miss 驱动声明 zerored 臂 $ZERO_DECL ≠ 实测零红 $jNZERO ⇒ 诱饵臂没零红或被别的臂顶了（坑 489）"
[ $((NOTE_DECL + DN_DECL)) = "$((jNNOTE + jNDEAD))" ] || miss="$miss 「无牙 + DEAD」实测 $((jNNOTE + jNDEAD)) ≠ 驱动 dn/noteeth 声明数 $((NOTE_DECL + DN_DECL))（尺=分桶相加）⇒ 有一侧被静默折掉：本批只钉可复现主张，不钉 T3 落哪一侧（坑 735/658）"
NCOLLLINE=$(grep -cE ' 名单对撞：扫测实测红 [0-9]+ 条 / 本腿必红 [0-9]+ 条' "$TL")
[ "$NCOLLLINE" = "$RED_DECL" ] || miss="$miss 名单对撞行实测 $NCOLLLINE ≠ 驱动 red 声明 $RED_DECL（尺=grep -cE 整段锚）⇒ 有 red 臂没做扫测同源校验（坑 685）"
# ---- 互异（我自己按盘上 .red 的 sha 复算，不比 teeth 的 REDSHA 表）----
KELIG=0; PAIRME=0; DUPME=0; KEYS=""
for anm in $ARMLIST; do
  [ -n "${ARMSHA[$anm]:-}" ] || continue
  case "${ST_DECL[$anm]}" in noteeth|dn) continue ;; esac
  KEYS="$KEYS $anm"; KELIG=$((KELIG + 1))
done
for a in $KEYS; do for b in $KEYS; do
  [[ "$a" < "$b" ]] || continue
  PAIRME=$((PAIRME + 1))
  [ "${ARMSHA[$a]}" = "${ARMSHA[$b]}" ] && DUPME=$((DUPME + 1))
done; done
[ $((PAIRME)) = "$((KELIG * (KELIG - 1) / 2))" ] || miss="$miss 互异对数实测 $PAIRME ≠ C($KELIG,2)=$((KELIG * (KELIG - 1) / 2))（尺=双循环现数 + 组合数闭式）⇒ 我的键集自己都不自洽（坑 648②）"
[ "$PAIRME" = "$jNPAIR" ] || miss="$miss 我复算互异对数 $PAIRME ≠ teeth 判定行 $jNPAIR（尺=$KELIG 个入组臂两两）⇒ 判定行那格没出处（坑 662）"
[ "$DUPME" = "$jNSAME" ] || miss="$miss 我复算同集对数 $DUPME ≠ teeth 判定行 $jNSAME ⇒ 相同集没被发现（红集合遮了两臂）"
[ "$jNSAME" = 0 ] || miss="$miss teeth 判定行自报同集 $jNSAME 对 ⇒ 一条判定供养两臂（坑 489）"
[ "$jRPASS" = "$WANT200" ] && [ "$jRFAIL" = 0 ] || miss="$miss teeth 还原复跑 pass=$jRPASS fail=$jRFAIL ≠ $WANT200/0（尺=判定行反抽）⇒ 还原件不是全绿基线"
for pairf in "$REPO/$SRC1" "$FACE200"; do
  [ -e "$pairf" ] || die "还原态复核时读不到 $pairf（坑 536）"
  lk=$(grep -c 'TEETH200A' "$pairf")
  [ "$lk" = 0 ] || miss="$miss 还原后 $pairf 仍有注入痕 $lk 行（尺=grep -c 字面 MARK）⇒ 反证腿没还原净，本批所有以这两件为参照的账作废（坑 724）"
done
say "  teeth200a 现盘账（尺全现取）：臂 $jNA（驱动 ARMS $NARMS_DRV＝态行 $NSTATE＝读数成功 $NLIN）｜分桶 红 $jNRED(驱动声明 $RED_DECL／我数 $NREDM) 诱饵零红 $jNZERO($ZERO_DECL/$NZEROM) 无牙 $jNNOTE($((NOTE_DECL + DN_DECL)) 声明含 dn／我数 $NNTEM) DEAD $jNDEAD($NDEADM)｜名单对撞行 $NCOLLLINE 条（$NCOLL 臂逐条撞 MUST ⊆ 盘上 .red、NEVER 零塌）｜恒等式逐臂复算 $NIDOK/$jNRES 通过（基数尺 $WANT200=§1d 面件现取）｜互异 $PAIRME/$DUPME（入组臂 $KELIG，C($KELIG,2)=$PAIRME）｜还原两件 $jSHT/$jSHF 撞本批锚、复跑 pass=$jRPASS fail=$jRFAIL｜注入痕残留 0 件（两件 grep -c 现取）"

# ============================================================================
say "== 4c) 扫测现盘（$SB/sweep/sweep200.log）：起点锚行必须**非空**、三态由 .state 现数、与入树同名 .red 逐臂撞等值 =="
# 这条腿的**起因**（本批定案，坑 737）：旧 $SB/sweep.b197a/sweep200.log 第 2 行印的是
#   「起点 sha12 transport= 行数=962 face= 行数=937」——两个 sha 槽是**空的**（那轮跑的是修好的
#   sweep200 之前那一版，sha 取形没落地）。空槽意味着"起点未撞锚"这条主张当时**没有读数**，
#   于是它的 T2=6 红集合不能当名单出处。本批把"起点锚行非空且撞锚"写成硬闸：抽不出 12hex 就 FATAL。
SWD=$SB/sweep
SWL=$SWD/sweep200.log
[ -s "$SWL" ] || die "缺扫测痕 $SWL 或零字节（坑 536）⇒ teeth 的必红名单没有实测出处（坑 685）"
[ -d "$SWD" ] || die "扫测目录不存在：$SWD（坑 536）"
SW0=$(sed -nE 's/^起点 sha12 transport=([0-9a-f]{12}) 行数=([0-9]+) face=([0-9a-f]{12}) 行数=([0-9]+)（尺名=.*$/\1 \2 \3 \4/p' "$SWL" | head -1)
[ -n "$SW0" ] || die "扫测日志的起点锚行抽不出四个值（首行形变了或 sha 槽为空，坑 646/737）：$(clip "$(grep -m1 '^起点 sha12' "$SWL" || echo 无该行)" 160)"
read -r SWTR SWTRL SWFA SWFAL <<<"$SW0"
chkhex SWTR "$SWTR"; chkhex SWFA "$SWFA"; chknum SWTRL "$SWTRL"; chknum SWFAL "$SWFAL"
[ "$SWTR" = "$WANT_TRA_SHA" ] || die "扫测起点 transport=$SWTR ≠ 本批零改动锚 $WANT_TRA_SHA（尺=sha256-12）⇒ 扫测跑的不是入树那份 src，红集合不可引用（坑 651）"
[ "$SWFA" = "$SHA200_WANT" ] || die "扫测起点 face=$SWFA ≠ 200A 锚 $SHA200_WANT ⇒ 同上"
[ "$SWTRL" = "$WANT_TRA_LINES" ] && [ "$SWFAL" = "$FACE200_LINES" ] || die "扫测起点行数 $SWTRL/$SWFAL ≠ 锚 $WANT_TRA_LINES/$FACE200_LINES（尺=wc -l）⇒ 锚行是拼出来的不是现取的（坑 648①）"
swOK=$(grep -cE '^SWEEP200: OK 臂数 ([0-9]+)' "$SWL")
[ "$swOK" = 1 ] || die "扫测判定行命中 $swOK ≠ 1（尺=grep -cE 行首锚）⇒ 扫测没善终（坑 684）"
SWNA=$(sed -nE 's/^SWEEP200: OK 臂数 ([0-9]+).*/\1/p' "$SWL" | tail -1)
chknum SWNA "$SWNA"
swFT=$(grep -cE '^FATAL ' "$SWL")
[ "$swFT" = 0 ] || miss="$miss 扫测日志含 FATAL $swFT 行而判定行仍 OK ⇒ 本轮读数作废（坑 561/662）"
# 三态分布**由 .state 现数**（不吃日志那一行），再与判定行臂数撞：少一件臂就是没跑
NSTATEF=$(find "$SWD" -maxdepth 1 -name 'T?.state' | wc -l)
chknum NSTATEF "$NSTATEF"
[ "$NSTATEF" = "$SWNA" ] || miss="$miss 态件实测 $NSTATEF 个 ≠ 判定行臂数 $SWNA（尺=find -name T?.state）⇒ 有臂没落态件（假绿方向，坑 646）"
SWREDN=$(grep -l '^RED ' "$SWD"/T?.state 2>/dev/null | wc -l)
SWPASSN=$(grep -l '^PASS ' "$SWD"/T?.state 2>/dev/null | wc -l)
SWDEADN=$(grep -l '^DEAD ' "$SWD"/T?.state 2>/dev/null | wc -l)
for v in SWREDN SWPASSN SWDEADN; do chknum "$v" "${!v:-x}"; done
[ $((SWREDN + SWPASSN + SWDEADN)) = "$SWNA" ] || miss="$miss 三态相加 $SWREDN+$SWPASSN+$SWDEADN ≠ 臂数 $SWNA（尺=.state 首词分类现数）⇒ 有臂态形不认识，静默漏计（坑 734/648②）"
# 态件里的红条数与同名 .red 行数必须自洽（DEAD 臂的 .red 必须存在且为空——不许"没落盘"当 0）
SWCNTBAD=""
for sf in "$SWD"/T?.state; do
  [ -e "$sf" ] || continue
  k=$(basename "$sf" .state)
  head -1 "$sf" | grep -qE '^RED [0-9]+$' || continue
  claim=$(sed -nE 's/^RED ([0-9]+)$/\1/p' "$sf" | head -1)
  chknum "claim-$k" "$claim"
  [ -e "$SWD/$k.red" ] || { SWCNTBAD="$SWCNTBAD $k(无 .red)"; continue; }
  gotc=$(grep -c . "$SWD/$k.red")
  [ "$gotc" = "$claim" ] || SWCNTBAD="$SWCNTBAD $k(态件 $claim ≠ .red $gotc)"
done
[ -z "$SWCNTBAD" ] || miss="$miss 扫测态件与红集合不自洽：$SWCNTBAD（尺=.state 首行 vs 同名 .red 行数）⇒ 红条数没出处（坑 648①）"
# **与入树同名 .red 逐臂撞等值**：这是"红集合可跨构建拓扑引用"的实测前提（probe200 定案后才有意义）。
SWHIT=0; SWMIS=""; SWSKIP=""
for anm in $ARMLIST; do
  sk=${anm%%_*}
  trf=$O/teeth200a.$anm.red
  swf=$SWD/$sk.red
  [ -e "$trf" ] || { SWMIS="$SWMIS $anm(入树侧无 .red)"; continue; }
  [ -e "$swf" ] || { SWMIS="$SWMIS $sk(扫测侧无 .red)"; continue; }
  if cmp -s "$swf" "$trf"; then
    SWHIT=$((SWHIT + 1))
    [ -s "$swf" ] || [ "${ST_DECL[$anm]}" = dn ] || [ "${ST_DECL[$anm]}" = noteeth ] || [ "${ST_DECL[$anm]}" = zerored ] \
      || SWMIS="$SWMIS $sk(两侧同为空集而声明 red ⇒ 撞等值是恒真，坑 489)"
  else
    if [ "${ST_DECL[$anm]}" = dn ]; then SWSKIP="$SWSKIP $sk"; else SWMIS="$SWMIS $sk(两侧不等: 扫测$(grep -c . "$swf")/入树$(grep -c . "$trf"))"; fi
  fi
done
chknum SWHIT "$SWHIT"
[ -z "$SWMIS" ] || miss="$miss 扫测与入树的同名 .red 有臂不等：$SWMIS（尺=逐臂 cmp -s，映射=臂名截首段）⇒ 红集合不能跨构建拓扑引用，名单出处要回查（坑 734/737）"
[ "$SWHIT" = "$NARMS_DRV" ] || miss="$miss 撞等值实测 $SWHIT 臂 ≠ 驱动臂数 $NARMS_DRV（尺=循环内 cmp 计数；dn 两侧不同态另计 $SWSKIP）⇒ 有臂没对撞（坑 648①）"
say "  扫测现盘账（尺全现取）：$SWL 起点锚 $SWTR/${SWTRL}行 + $SWFA/${SWFAL}行 撞本批锚｜判定行臂数 $SWNA＝态件 $NSTATEF｜态分布 RED $SWREDN／PASS $SWPASSN／DEAD $SWDEADN（相加 $((SWREDN + SWPASSN + SWDEADN))）｜态件↔.red 自洽 0 处不合｜与入树同名 .red 等值 $SWHIT/$NARMS_DRV 臂（dn 两侧异态跳过 [$SWSKIP ]）"

# ============================================================================
say "== 4d) 生效闸与两管线分歧定案（canary200 / probe200 现盘）=="
# canary 的作用是排除"陈旧构建"这条解释：C 臂只改错误串 ⇒ got 必须带 X；C2 臂同时废判界 + 改串，
#   若 got 仍带 X ⇒ 判界注入进了二进制却进程 DEAD ⇒ T3 的正确态是 DEAD 而不是"0 红=无牙"，
#   反之若 got 无 X ⇒ 判界注入没进二进制 ⇒ sweep 的 T3 读数作废。两种结果都**不放松** teeth 的臂表，
#   而是把 T3 钉成 dn（只钉"绝不允许红>=1"这条可复现主张，坑 735/658）。
CWD=$SB/canary
CLG=$CWD/canary200.log
[ -s "$CLG" ] || die "缺 canary 痕 $CLG 或零字节（坑 536）⇒ T3 的 dn 定性没有出处（坑 735）"
cOK=$(grep -cE '^CANARY200: OK ' "$CLG")
[ "$cOK" = 1 ] || die "canary 判定行命中 $cOK ≠ 1 ⇒ 两臂没跑完（坑 684）"
cFT=$(grep -cE '^FATAL ' "$CLG")
[ "$cFT" = 0 ] || miss="$miss canary 日志含 FATAL $cFT 行而判定行仍 OK ⇒ 本轮读数作废（坑 561）"
C0=$(sed -nE 's/^起点（还原态）sha12 transport=([0-9a-f]{12}) 行数=([0-9]+) face=([0-9a-f]{12}) 行数=([0-9]+)（尺名=.*$/\1 \3/p' "$CLG" | head -1)
[ -n "$C0" ] || die "canary 起点锚行抽不出（坑 646/737）：$(clip "$(grep -m1 '^起点' "$CLG" || echo 无该行)" 160)"
read -r CTR CFA <<<"$C0"
chkhex CTR "$CTR"; chkhex CFA "$CFA"
[ "$CTR" = "$WANT_TRA_SHA" ] && [ "$CFA" = "$SHA200_WANT" ] \
  || miss="$miss canary 起点 $CTR/$CFA ≠ 本批锚 $WANT_TRA_SHA/$SHA200_WANT（尺=锚行现取）⇒ canary 跑的不是还原态基准（坑 651）"
CLINE=$(grep -E '^C 态=' "$CLG" | tail -1)
XCRED=$(sed -nE 's/^C 态=[A-Z]+ ?[0-9]* 红 ([0-9]+) 条 .*/\1/p' <<<"$CLINE")
chknum XCRED "${XCRED:-x}"
[ -e "$CWD/C.red" ] || die "缺 $CWD/C.red（坑 536）⇒ C 臂红数没有第二通道"
CREDW=$(grep -c . "$CWD/C.red")
[ "$CREDW" = "$XCRED" ] || miss="$miss canary C 臂判定痕红 $XCRED ≠ 盘上 C.red 实计 $CREDW（尺=grep -c .）⇒ 判定行是假话（坑 662）"
[ "$XCRED" -ge 1 ] || miss="$miss canary C 臂（只改错误串）实测红 0 条 ⇒ 沙箱构建没吃改动，C2 与 sweep 的 T3 读数一律作废（坑 735）"
CXN=$(grep -c 'KEX_ECDH_REPLYX' "$CWD/C.got" 2>/dev/null)
chknum CXN "$CXN"
if [ "$CXN" -ge 1 ]; then XCXOK=yes; else XCXOK=no; fi
[ "$CXN" -ge 1 ] || miss="$miss canary C 臂 got 里新串命中 $CXN 条（尺=grep -c 于 $CWD/C.got）⇒「注入生效」这条前提不成立，C2 的 DEAD 归因不唯一（坑 735）"
C2LINE=$(grep -E '^C2 态=' "$CLG" | tail -1)
XC2ST=$(sed -nE 's/^C2 态=([A-Z]+).*/\1/p' <<<"$C2LINE")
case "$XC2ST" in PASS|RED|DEAD) : ;; *) die "canary C2 态抽出 [$XC2ST] 不在三态之内（尺=整行锚定）⇒ 读数形变了（坑 646/734）";; esac
[ -n "$C2LINE" ] || die "canary 日志里没有 C2 态行（坑 646）⇒ T3 的 dn 定性没有出处"
if [ "$XC2ST" = DEAD ]; then
  say "  C2 态=DEAD 且痕含 Out of memory（$(grep -c 'Out of memory' "$CWD/run.C2.log" 2>/dev/null) 行，尺名=grep -c 于 run.C2.log）⇒ 判界废的后果是进程级，sweep 把「无 RESULT 行」折成 PASS 的旧口径已作废（坑 734）"
elif [ "$XC2ST" = PASS ]; then
  say "  C2 态=PASS ⇒ :642 在判界已废时未被走到，sweep 的 T3=0 红是**真无牙**（牙在 199A 的 R2_overflowed_lie）；两种实测态都只允许 T3 钉 dn（坑 735）"
else
  say "  C2 态=RED 红 $(sed -nE 's/^C2 态=RED ?[0-9]* 红 ([0-9]+) 条 .*/\1/p' <<<"$C2LINE") 条 ⇒ 判界一废 200A 就有牙，记录件 §四 的盲区口径须改写（不许静默放行，坑 735）"
fi
# probe200：同一份注入件走两条构建管线，定案"红集合分歧来自哪一侧"。
PLG=$O/probe200.log
[ -s "$PLG" ] || die "缺探针痕 $PLG 或零字节（坑 536）⇒ T2 名单只能靠单侧读数，跨拓扑主张没有出处（坑 737）"
pOK=$(grep -cE '^PROBE200: OK ' "$PLG")
[ "$pOK" = 1 ] || die "探针判定行命中 $pOK ≠ 1（尺=行首锚）⇒ 上一版探针在还原复跑处 FATAL（reds 的 say 混进计数槽，坑 648②），旧痕不作数"
pFT=$(grep -cE '^FATAL ' "$PLG")
[ "$pFT" = 0 ] || miss="$miss 探针日志含 FATAL $pFT 行而判定行仍 OK ⇒ 读数作废（坑 561）"
PLINE=$(grep -E '^PROBE200: OK ' "$PLG" | tail -1)
read -r XP1 XP2 XPR1 XPR2 PANCH <<<"$(sed -nE 's/^PROBE200: OK P1=([A-Za-z0-9]+) P2=([A-Za-z0-9]+) 还原复跑 R1=([A-Za-z0-9]+) R2=([A-Za-z0-9]+) 两件 sha12 撞锚 ([0-9a-f]{12})$/\1 \2 \3 \4 \5/p' <<<"$PLINE")"
for v in XP1 XP2 XPR1 XPR2; do [ -n "${!v:-}" ] || die "探针判定行抽不出 $v（[$PLINE]，尺=整行锚定五槽）⇒ 文案与尺子脱钩（坑 648②/646）"; done
chkhex PANCH "${PANCH:-x}"
[ "$PANCH" = "$WANT_TRA_SHA" ] || miss="$miss 探针撞锚 $PANCH ≠ 本批 transport 锚 $WANT_TRA_SHA ⇒ 探针跑的不是入树那份形（坑 651）"
[ "$XPR1" = 0 ] && [ "$XPR2" = 0 ] || miss="$miss 探针还原复跑 R1=$XPR1 R2=$XPR2 ≠ 0/0 ⇒ 两侧有残留，P1/P2 读数作废（本探针的还原腿是唯一「没污染」证明）"
[ "$XP1" = "$XP2" ] || miss="$miss 两条管线红数不等 P1=$XP1 P2=$XP2（尺=判定行反抽）⇒ 红集合确实不能跨构建拓扑引用，名单必须只由入树侧供养（坑 737）"
# 探针 P1 的名单必须与入树 teeth 的 T2 .red 同值（这才是"T2 名单由入树拓扑供养"的实测句）
P1R=$O/probe200.P1.red
if [ "$XP1" = 0 ]; then
  PC=$(grep -c . "$P1R" 2>/dev/null); chknum PC "${PC:-x}"
else
  PC=$(grep -c . "$P1R"); chknum PC "$PC"
fi
[ "$PC" = "$XP1" ] || miss="$miss 探针 P1 判定值 $XP1 ≠ 盘上 $P1R 实计 $PC（尺=grep -c .）⇒ 计数与盘不同源（坑 662）"
T2NM=""; for anm in $ARMLIST; do case "$anm" in T2_*) T2NM=$anm ;; esac; done
[ -n "$T2NM" ] || die "驱动里没有 T2_* 臂（现取 [$ARMLIST]）⇒ 撞名单这条尺没落点（坑 638）"
if cmp -s "$P1R" "$O/teeth200a.$T2NM.red"; then PMATCH=SAME; else PMATCH=DIFF; fi
[ "$PMATCH" = SAME ] || miss="$miss 探针 P1 名单与入树 teeth 的 $T2NM .red 不等（尺=cmp -s）⇒ 同一注入在入树侧给出两种名单，T2 的必红项要重问（坑 737）"
say "  canary/probe 现盘账（尺全现取）：canary 起点 $CTR/$CFA 撞锚、C 臂红 $XCRED 条（盘上 C.red $CREDW）、got 带新串 $CXN 处、C2 态=$XC2ST｜probe P1=$XP1 P2=$XP2 还原复跑 R1=$XPR1/R2=$XPR2、锚 $PANCH、P1 名单 vs 入树 $T2NM 名单=$PMATCH（$(paste -sd, "$P1R")）"

# ============================================================================
# ============================================================================
say "== 4b) 工件起点未换（本批 src 零字节 ⇒ K1 未触发、工件**不重建**；Δ 账推到 art200）=="
[ -d "$ARTDIR" ] || die "工件目录 $ARTDIR 不存在（坑 536）⇒ 起点锚没有被测对象"
AC=$(sha12_of "$ARTDIR/harbor-core-linux-x86_64"); AL=$(sha12_of "$ARTDIR/miaomeng-cli-linux-x86_64"); AW=$(sha12_of "$ARTDIR/miaomeng-cli")
for v in AC AL AW; do chkhex "$v" "${!v}"; done
[ "$AC" = "$ART_CORE" ] || miss="$miss 工件 harbor-core 现盘 $AC ≠ 批 196 收盘锚 $ART_CORE（尺=sha256-12）⇒ 本腿之前已有人重建过工件，起点账要重定"
[ "$AL" = "$ART_CLI" ] || miss="$miss 工件 cli 现盘 $AL ≠ 锚 $ART_CLI（同上）"
[ "$AW" = "$ART_WRAP" ] || miss="$miss 工件 wrapper 现盘 $AW ≠ 锚 $ART_WRAP（同上）"
# 字节数一起印：sha 撞等值已经钉住"未换"，但 art200 的 Δ 账需要一个有出处的起点（坑 648①）。
ACS=$(stat -c %s "$ARTDIR/harbor-core-linux-x86_64"); ALS=$(stat -c %s "$ARTDIR/miaomeng-cli-linux-x86_64"); AWS=$(stat -c %s "$ARTDIR/miaomeng-cli")
for v in ACS ALS AWS; do chknum "$v" "${!v:-x}"; done
say "  工件起点（尺=sha256sum 前 12 + stat -c %s，现算于 $ARTDIR）：core=$AC/${ACS}B cli=$AL/${ALS}B wrapper=$AW/${AWS}B 三枚与批 196 收盘锚逐字同值 ⇒ 本批不重建（src 零字节，K1 未触发）"

# ============================================================================
if [ -n "$miss" ]; then
  say "STEP200 ABORT：前置未就绪 ⇒$miss"
  say "  未执行构建与全量套跑，不得记绿（坑 499/649）"
  exit 1
fi
say "  前置点名通过（改动集双尺现算 $UNION_GOT 件＝出处件自称 $CLN 件＝正文 $NBODY 行（仓内 git $NCHG＋面树指纹 $NLLEFT）且 src 恰 $N_SRC 件｜交付件点名 $NDLV/$NDLV、台架==仓内 $NCMP 件、台架尺锚[$BA]｜trap 闸 有网 $NTRAPF 件／形尺 $NTRAPK／装载实测 $NTRAPR／牙 $NTEETH_TRAP/2（坑 738）｜三账 ${LOCK_GOT}/${TLOCK_GOT}/${LD_GOT} 零动｜tunnel.cj ${TLINES_GOT}行/$TSHA_GOT 发布点 ${NPUB_GOT}/出现 ${NPUB_APP}｜八面 sha 不换｜200A sha=$SHA200_GOT ${NGB} 组 $GRP 判据 $N_EXEC 条｜基线 50 键只漂 [$XKCSV]（lines $LINES_BASE->$LINES_NEW 恒等、站点条数与内容两侧全等 $XKSITE0->$XKSITE1）｜面树双尺：时间漂动 $NDRIFT、指纹新增 $NN／改面 $NC／未登记 $NOFF、双尺失明 $NMISS（正证腿越界 $SNOFF）｜order191 锚 $ORDER_N＝驱动 $NDRV＝日志 $ON 臂、牙串 $TEN 条 $TE_SHA｜teeth200a $jNA 臂（红 $jNRED／诱饵零红 $jNZERO／无牙 $jNNOTE／DEAD $jNDEAD）互异 $jNPAIR 对 $jNSAME 相同、名单对撞 $NCOLL 臂、恒等式复算 $NIDOK/$jNRES｜扫测 $SWNA 臂与入树同名 .red 等值 $SWHIT 臂｜canary C 红 $XCRED 且 got 带新串、probe 两管线 $XP1/$XP2 同值｜工件起点三枚未换）"
run "test -w $O" || die "$O zen 侧不可写（坑 541）⇒ §6 套跑会 Permission denied"

# ============================================================================
say "== 5) 构建两工程（本批 src 零字节：verify 侧因面注册**必须**重建，main 侧只是「现树可构建」存在性腿）=="
# 这句话与 §4b 的「工件**不**重建」不矛盾，两件事（坑 649 的顺序耦合正在这儿，批 193 母本同口径）：
#   工件 = artifacts/beta1 三枚出货件，src 没动 ⇒ 不重编、不落盘、SHA256SUMS 只读；
#   跑测载体 = $VFACEROOT/target/release/bin/main，200A 是**仓外面树**新件，不重编就进不了载体
#   ⇒ §5b 的 VERIFY_ONLY=200A 与 §6 的全量都在读旧二进制（假绿，批 193 实测过这个方向）。
for pair in "$REPO:main" "$VFACEROOT:verify"; do
  d=${pair%%:*}; nm=${pair##*:}
  [ -d "$d" ] || die "§5 的工程目录 [$d] 不存在（尺名=[ -d ]）⇒ 拆解又漂了（坑 646）"
  bin=$d/target/release/bin/main
  before=$(stat -c %Y "$bin" 2>/dev/null || echo 0)
  b=$(run "cd '$d' && cjpm build 2>&1" | sed 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success')
  [ "$b" = 1 ] || miss="$miss $nm 工程重建 cjpm build success 行数 $b ≠ 1（尺=去色后 grep -c 字面串，坑 469）⇒ §6 用的是旧二进制"
  after=$(stat -c %Y "$bin" 2>/dev/null || echo 0)
  chknum "${nm}-mtime" "$after"
  say "  [$nm] 重建 success 行数=$b（尺=grep -c 'cjpm build success'）载体 mtime $before -> $after"
  if [ "$nm" = verify ]; then
    # 增量构建判定"无需重编"时 mtime 不动 ⇒ 不能拿 before<after 当唯一闸（那会把正常的增量判成红）。
    #   真主张是「跑测载体不比新面旧」：载体旧于 $FACE200 ⇒ 200A 没进二进制，冒烟读的是旧形（坑 638）。
    [ -s "$bin" ] || die "verify 载体 $bin 缺失/零字节而 cjpm 报 success（坑 536）"
    [ "$bin" -nt "$FACE200" ] \
      || miss="$miss verify 载体($(stat -c %Y "$bin")) 不比新面 $FACE200($(stat -c %Y "$FACE200")) 新 ⇒ 200A 可能没进跑测二进制（假绿方向，坑 638/499）"
    say "  [$nm] 载体比新面新=$([ "$bin" -nt "$FACE200" ] && echo 是 || echo 否)（尺=-nt，两侧 mtime 现取）｜重编=$([ "$before" != "$after" ] && echo 是 || echo 否)"
  fi
done
[ -z "$miss" ] || { say "STEP200: NEEDS-LOOK rid=$RID 构建未过 ⇒$miss"; exit 1; }

say "== 5b) 单面冒烟三轮（VERIFY_ONLY=200A，恒等式 pass+fail==$WANT200）+ 199A 旧面旁证一轮 =="
# 冒烟本身**就是**"新面进了载体"的证明：面名没接进去时 VERIFY_ONLY=200A 会退回跑全套
#   ⇒ pass 数远大于基数、恒等式当场红（批 193 母本口径，故不再另加 strings 尺——实测二进制里
#   id 与相邻字面量拼成一条串，23 条只捞到 12 条，那把尺本身没牙）。
for r in 1 2 3; do
  out=$(run "cd $VFACEROOT && VERIFY_ONLY=200A timeout 300 ./target/release/bin/main 2>&1" | sed -e 's/\x1b\[[0-9;]*m//g')
  pl=$(grep -E '^pass=' <<<"$out" | tail -1); rs=$(grep -E '^RESULT' <<<"$out" | tail -1)
  p1=$(sed -nE 's/^pass=([0-9]+) fail=([0-9]+)$/\1/p' <<<"$pl"); f1=$(sed -nE 's/^pass=([0-9]+) fail=([0-9]+)$/\2/p' <<<"$pl")
  case "${p1:-x}${f1:-x}" in ''|*[!0-9]*) miss="$miss 200A 冒烟第 $r 轮 pass/fail 抽取失败（[$(clip "$pl" 80)]）⇒ 跑测输出形变了（坑 646）"; continue;; esac
  say "  smoke$r（尺=VERIFY_ONLY=200A 现跑实印）$pl $rs 恒等式 pass+fail=$((p1 + f1)) 判据数 $N_EXEC"
  { [ "$f1" = 0 ] && [ "$((p1 + f1))" = "$N_EXEC" ] && grep -q 'PASS' <<<"$rs"; } \
    || miss="$miss 200A 冒烟第 $r 轮不是 fail=0 且 pass+fail==$N_EXEC（实得 [$(clip "$pl" 60)] [$(clip "$rs" 40)]）"
done
out199=$(run "cd $VFACEROOT && VERIFY_ONLY=199A timeout 300 ./target/release/bin/main 2>&1" | sed -e 's/\x1b\[[0-9;]*m//g')
pl199=$(grep -E '^pass=' <<<"$out199" | tail -1)
p2=$(sed -nE 's/^pass=([0-9]+) fail=([0-9]+)$/\1/p' <<<"$pl199"); f2=$(sed -nE 's/^pass=([0-9]+) fail=([0-9]+)$/\2/p' <<<"$pl199")
case "${p2:-x}${f2:-x}" in ''|*[!0-9]*) miss="$miss 199A 旁证抽取失败（[$(clip "$pl199" 80)]）（坑 646）";; *)
  [ "$f2" = 0 ] || miss="$miss 199A 旁证 fail=$f2 ≠ 0 ⇒ 本批注册伤到上一批的面（红线：保留既有测试）"
  [ "$((p2 + f2))" = "$NV199" ] || miss="$miss 199A 旁证 pass+fail=$((p2 + f2)) ≠ 旧面基数 $NV199（尺=批 196 收盘锚）⇒ 旧面被增删判据而未登记（坑 648①）";; esac
say "  199A 旁证一轮（尺=VERIFY_ONLY=199A 现跑）：$pl199（上一批新面未受动，只证现树跑测仍绿 + 基数未漂）"
say "== 6) 全量三轮（基数现取自批 196 收盘痕 g0.log + 净增由 200A 面文件实计）=="
# 基数不走 AGENTS 里的常量：那把尺换批必漂（坑 637 的"零并账换批不复用"）。$EXPECT_FULL 只做交叉。
G0P=$O/g0.log.pre200
if [ ! -s "$G0P" ]; then
  [ -s "$O/g0.log" ] || die "既无 $G0P 又无 $O/g0.log ⇒ 基数对照断了（坑 536），不许凭空记基数"
  FR0=$(grep -cE '^round[0-9]+ rc=0 exc=0 pass=[0-9]+ fail=0 [0-9]{2}:[0-9]{2}:[0-9]{2}$' "$O/g0.log")
  [ "$FR0" = 3 ] || die "现盘 g0.log 合格实印行 $FR0 ≠ 3（整行锚定）⇒ 对照侧不是三轮全绿，本腿拒绝采信"
  [ "$O/g0.log" -nt "$O/g0.log.pre199" ] || die "现盘 g0.log 不比批 195 的起点锚 g0.log.pre199（=批 195 读数）新 ⇒ 它是旧批读数，不能当批 196 收盘痕固化成批 197 起点（坑 652）"
  cp -p "$O/g0.log" "$G0P"; say "  固化起点 $O/g0.log -> $G0P（坑 528 只建不改）"
fi
FR=$(grep -cE '^round[0-9]+ rc=0 exc=0 pass=[0-9]+ fail=0 [0-9]{2}:[0-9]{2}:[0-9]{2}$' "$G0P")
[ "$FR" = 3 ] || die "$(basename "$G0P") 合格实印行 $FR ≠ 3（整行锚定）⇒ 对照侧本身不是三轮全绿"
FULL_BASE=$(sed -nE 's/^round1 rc=0 exc=0 pass=([0-9]+) fail=0 .*$/\1/p' "$G0P" | head -1)
case "${FULL_BASE:-x}" in ''|*[!0-9]*) die "抽不出 round1 pass 数（抽取式与实印不同源，坑 646）";; esac
[ "$(sed -nE 's/^round[0-9]+ rc=0 exc=0 pass=([0-9]+) fail=0 .*$/\1/p' "$G0P" | sort -u | wc -l)" = 1 ] \
  || die "$(basename "$G0P") 三轮 pass 数不唯一 ⇒ 对照侧不自洽（坑 648②）"
[ "$FULL_BASE" = "$ART_FULL196" ] || miss="$miss 起点基数 $FULL_BASE ≠ 批 196 收盘锚 $ART_FULL196（尺=g0.log.pre200 的 round1 现取）⇒ 对照侧不是上一批那一轮（坑 651）"
PLUS=$N_EXEC
WANT_FULL=$((FULL_BASE + PLUS))
[ "$WANT_FULL" = "$EXPECT_FULL" ] || say "  WARN 基数 $FULL_BASE + 净增 $PLUS = $WANT_FULL ≠ 期望常量 $EXPECT_FULL（AGENTS 基线）⇒ 判定用现取值，先核对照件"
if [ -f "$O/g0.log" ] && ! cmp -s "$O/g0.log" "$G0P"; then
  tgt="$O/g0.log.200pre"; [ -e "$tgt" ] && tgt="$O/g0.log.200pre.$(date +%H%M%S)"
  mv "$O/g0.log" "$tgt"; say "  摘走开工前读数 -> $(basename "$tgt")（不覆盖锚，坑 528）"
fi
bash "$G/run_gate.sh" g0 2>&1 | tee -a "$LOG" | tail -8; rc0=${PIPESTATUS[0]}
[ "$rc0" = 0 ] || die "run_gate.sh g0 退出码 $rc0 ⇒ 不许拿旧读数判绿（坑 499）"
[ -s "$O/g0.log" ] || die "g0 退出码 0 但 $O/g0.log 缺失/零字节（坑 536）"
bad=$(grep -cE "^round[0-9]+ rc=0 exc=0 pass=$WANT_FULL fail=0 [0-9]{2}:[0-9]{2}:[0-9]{2}$" "$O/g0.log")
PASSGOT=$(sed -nE 's/^round[0-9]+ rc=0 exc=0 pass=([0-9]+) fail=0 .*$/\1/p' "$O/g0.log" | head -1)
UNIQP=$(sed -nE 's/^round[0-9]+ rc=0 exc=0 pass=([0-9]+) fail=0 .*$/\1/p' "$O/g0.log" | sort -u | wc -l)
[ "$bad" = 3 ] || miss="$miss 全量合格轮 $bad/3 ≠ 3（整行锚定，pass 期望 $WANT_FULL 现取）"
[ "${PASSGOT:-x}" = "$WANT_FULL" ] || miss="$miss 全量实印 pass=${PASSGOT:-取不到} ≠ 现取期望 $WANT_FULL（基数 $FULL_BASE + 净增 $PLUS）"
[ "$UNIQP" = 1 ] || miss="$miss 本轮 g0 三轮 pass 数不唯一（$UNIQP 个值）⇒ 面数自己在漂（坑 648②）"
# 「200A 在全量里真跑了」这条**不能**用逐判据行来钉：run_gate.sh g0 的单轮日志只印 FAIL 行
#   （批 196 现盘实测 g0_r*.log 里 c199/ 命中 0 而 pass=15777），拿它当尺子恒真（坑 668）。
#   本腿的真出处是两处：**净增 == 面文件实计**（下面的全量恒等式）＋ §1d 的注册位调用点
#   main.cj 全量尾巴那一条（行首锚，只有注册了才存在）。这里只留实测读数不作红因（坑 638 的漏报形）。
SUITOT=0; SUFN=""
for f in "$O"/g0_r1.log "$O"/g0_r2.log "$O"/g0_r3.log; do
  [ -e "$f" ] || continue
  [ "$f" -nt "$G0P" ] || continue
  SUFN="$SUFN $(basename "$f")"
  c=$(grep -c 's200/' "$f"); chknum "sui-$(basename "$f")" "$c"; SUITOT=$((SUITOT + c))
done
say "  单轮日志里 s200/ 命中合计 $SUITOT（尺=grep -c 于本轮$SUFN）；为 0 是**已知口径**（g0 只印 FAIL 行，批 196 同形）⇒ 不作红因，200A 入全量的出处是净增恒等式 + §1d 注册位"
chown zen:zen "$O/step200"*.log "$O/step200"*.err "$O/step200"*.out "$O/step200"*.py \
  "$O/step200.keys.mut."*.txt "$O/step200.facts.mut."*.json \
  "$O/step200.rid" "$O/facts.200.json" "$O/chglist.step200.txt" "$O/chglist.step200.txt.b"* \
  "$O/teeth200a."*.red "$O/teeth200a."*.dead "$O/g0.log" "$O/g0_r"*.log \
  "$O/g0.log.pre200" "$O/g0.log.200pre"* "$O/faces.pre200.txt" "$O/faces.step200.now" \
  "$O/sweep200."* "$O/probe200."* "$O/order191."* 2>/dev/null
[ -z "$miss" ] || { say "STEP200: NEEDS-LOOK rid=$RID 后置未闭合 ⇒$miss"; exit 1; }

# ---- 判定行：模板一处生成（坑 672），现值表与槽位表同源，打印前逐位对齐 + 逐槽验形（坑 662/668/692）----
# 旧形是"jbuild 手抄 N 个实参 + read M 个名字 + 另一串名字喂 chknum"三张平行表，任一处漏项就串位
#   （批 194 首跑：键名 CSV 落进数字槽，chknum 当场 FATAL）。新形只有一张 SPECS 表（名:类型），
#   实参按序 ap，槽数由尺子互撞；批 197 把段数从 13 提到 16（改动集/单一出处、canary+probe 定案、
#   面树双尺失明槽），所以**组装段与独立主张段整体重写**，不是换批号。
NOWL=()
# 批 198（坑 746）：推入必须是函数体**唯一**语句——jlint.py:216 的推入尺只认
#   `nm(){ NOWL+=("$1"); }` 这一形，多行带闸的体在它眼里等于"盘上找不到推入函数"⇒ 严格件判红、
#   close200 开局腿必崩。两道闸一处搬组装出口（下方 zi 循环）、一处交尺（多词调用点静态可抓）。
ap(){ NOWL+=("$1"); }
# 段 1–3：改动集（本腿双尺并集／出处件表头自称／正文实测同值见 §2 的 UNION_GOT 闸）+ 属主闸
ap "$UNION_GOT"; ap "$N_SRC"; ap "$BASE7"; ap "$UNCOM"
ap "$CLN"; ap "$UNION_GOT"; ap "$CLPRE"; ap "$CLADD"; ap "$CLCHG"
ap "$NOWN"; ap "$NOWNBAD"
ap "$NTRAPF"; ap "$NTRAPK"; ap "$NTRAPR"; ap "$NTEETH_TRAP/2"
# 段 4–5：src 零字节三把尺 + 基线漂键（§1c 比较器实测）
ap "$AS"; ap "$DS"; ap "$GOT_TRA"; ap "$GOT_KEY"; ap "$GOT_SSH"; ap "$LINES_BASE"; ap "$LINES_NEW"
ap "$XKNT"; ap "$XKCSV"; ap "$XWL"; ap "$XKSITE0"; ap "$XKSITE1"
# 段 6–7：三账 + 八面（§1 现取，顺序 = FACE_GOT 的配对表顺序）
ap "$LOCK_GOT"; ap "$TLOCK_GOT"; ap "$LD_GOT"
[ "${#FACE_GOT[@]}" = 8 ] || die "FACE_GOT 实测 ${#FACE_GOT[@]} 枚 ≠ 八面账 8 枚（尺=数组长度）⇒ 面表加了而判定行没跟上（坑 648①）"
for _f in "${FACE_GOT[@]}"; do ap "$_f"; done
# 段 8–10：新面 200A + 注册 + 面树双尺（含"两把尺都没抓到"槽＝坑 736 的正式闸）
ap "$SHA200_GOT"; ap "$N_EXEC"; ap "$GRP"; ap "$F200_LINES"
ap "$N_SMOKE"; ap "$N_CALL"; ap "$MAIN_PRE_LOG"; ap "$MAIN_NOW_LN"
ap "$VFILES"; ap "$NDRIFT"; ap "$NN"; ap "$NC"; ap "$NMISS"; ap "$XPREN"; ap "$VCUR"; ap "$VST"
# 段 11–12：order191 现盘 + teeth200a 九臂（14 槽，JB 与 JB2 两把尺拼一条完整段）
ap "$ORDER_N"; ap "$ON"; ap "$OP"; ap "$OF"; ap "$TEN"; ap "$TE_SHA"
ap "$jNA"; ap "$jNRES"; ap "$jNDEAD"; ap "$jNRED"; ap "$jNZERO"; ap "$jNNOTE"; ap "$NCOLL"
ap "$jWANT"; ap "$NIDOK"; ap "$jNPAIR"; ap "$jNSAME"; ap "$jSHT"; ap "$jSHF"; ap "pass${jRPASS}/fail${jRFAIL}"
# 段 13：canary 生效闸 + probe 两管线定案（坑 735/737 的判定痕）
ap "$XCRED"; ap "$XCXOK"; ap "$XC2ST"; ap "$XP1"; ap "$XP2"; ap "$XPR1"; ap "$XPR2"
# 段 14–16：扫测臂账 + 工件起点 + 全量三轮
ap "$SWNA"; ap "$SWREDN"; ap "$SWPASSN"; ap "$SWDEADN"; ap "$SWHIT"
ap "$AC"; ap "$AL"; ap "$AW"
ap "$PASSGOT"; ap "$FULL_BASE"; ap "$PLUS"
NNOW=${#NOWL[@]}
[ "$NNOW" = "$NDJ" ] || die "现值表实测 $NNOW 项 ≠ 模板 $NDJ 槽（尺=数组长度）⇒ 判定行会漏位/串位（坑 692）"
for ((zi = 0; zi < NNOW; zi++)); do
  [ -n "${NOWL[$zi]}" ] || die "判定行第 $((zi + 1)) 槽取到空值 ⇒ 上游那把尺没读数，宁可 FATAL 也不许记成 0（坑 536；闸由 ap 内联搬到组装出口，批 198 坑 746 口径）"
done
if printf '%s\n' "${NOWL[@]}" | grep -qE '[[:space:]]'; then
  die "现值表里有项含空白 ⇒ 反抽按空格分词必然串位，槽位与数值会假性对齐（坑 648②）：[$(printf '%s\n' "${NOWL[@]}" | grep -nE '[[:space:]]' | tr '\n' ' ' | cut -c1-160)]"
fi
JLINE=$(jbuild "${NOWL[@]}")
NSEG=$(awk -F'｜' '{print NF}' <<<"$JLINE")
[ "$NSEG" = "$NSEGD" ] || die "判定行段数实测 $NSEG ≠ 样板 $NSEGD ⇒ 有段在本腿中途被改形（坑 648②）"
EXLINE=$(jextract "$JLINE")
NEXL=$(printf '%s\n' "$EXLINE" | grep -c .)
[ "$NEXL" = 1 ] || die "反抽结果 $NEXL 行 ≠ 1 ⇒ 判定行没落在单行上，下游整行锚定会读到半截（坑 648②）"
read -r -a EX <<<"$EXLINE"
[ "${#EX[@]}" = "$NDJ" ] || die "反抽词元实测 ${#EX[@]} ≠ $NDJ ⇒ 抽取尺少捕/多捕（坑 646）"
tcheck EX "判定行反抽" || die "判定行反抽值逐槽验形不过 ⇒ 槽位与数值对不上，拒绝记绿（坑 646/692）"
# 槽位表→真名的绑定环：名字只有一个出处（SPECS 首列），赋值只有一个循环；漏名在下面的"名数==槽数"上直接红。
for _i in "${!VNAMES[@]}"; do printf -v "${VNAMES[$_i]}" '%s' "${EX[$_i]}"; done
[ "${#VNAMES[@]}" = "$NDJ" ] || die "名字表实测 ${#VNAMES[@]} 项 ≠ 模板 $NDJ 槽 ⇒ 绑定环会漏名（坑 692）"
for _v in "${VNAMES[@]}"; do
  [ -n "${!_v:-}" ] || die "槽位名 [$_v] 绑定后仍为空 ⇒ 该槽的反抽或赋值断了（坑 692）"
done
# 反抽==现值：两侧同源，单看是恒真（坑 668）；它钉的是「JTMPL/jextract 在开局自校之后又被改形」，留着。
[ "${EX[*]}" = "${NOWL[*]}" ] || die "判定行反抽值与现取值不等：抽[$(clip "${EX[*]}" 400)] / 现[$(clip "${NOWL[*]}" 400)]（坑 662）"

# ---- 判定行自己的话有没有说反（每条都是独立主张，不是恒真不变量）----
# (1) 分型三格必须互相咬合：件数=0、numstat 双零、lines 恒等且撞锚。
[ "$XNSRC" = 0 ] || die "判定行印 src 恰 $XNSRC 件，而本批主张**零字节** ⇒ 分型作废，lines 恒等与工件沿用两条要重议（尺=判定行反抽）（坑 637/662）"
[ "$XADD" = 0 ] && [ "$XDEL" = 0 ] \
  || die "判定行 src 侧 numstat +$XADD/-$XDEL 非双零，却写着「src 零字节三把尺」（尺=判定行反抽两槽）⇒ 净额为 0 的 +N/-N 同形也算动了 src（坑 637）"
[ "$XLB" = "$XLN" ] || die "判定行 lines $XLB->$XLN 不恒等而 src 计数为零 ⇒ src 之外有东西改了行数（尺=判定行反抽两槽）（坑 637）"
[ "$XLB" = "$WANT_LINES" ] && [ "$XLN" = "$WANT_LINES" ] \
  || die "判定行 lines [$XLB->$XLN] 未撞批 196 收盘锚 $WANT_LINES（尺=§0 锚 × 判定行反抽）⇒ 基线不是上一批那份（坑 651）"
# (2) 单一出处：判定行的"盘上/现算"两格来自两条独立尺——出处件末行的自称 vs
#     本腿自己算的双尺并集（git 三把尺 ∪ 面树指纹差）。旧口径把右格填成 git 单边数，
#     而 chglist 入仓后 n 含面树件 ⇒ 两格天生不等，闸在 §7 才炸＝白跑一轮全量（坑 744）。
[ "$XCLN" = "$XCLNOW" ] || die "判定行自相矛盾：出处件末行自称 $XCLN 件而本腿双尺现算 $XCLNOW 件（尺=判定行反抽两槽，两条通道 §0/§2 各自现取）⇒ 单一出处断了（坑 649/662/744）"
[ "$XNCHG" = "$XCLN" ] || die "判定行段 1 的「改动集现取」$XNCHG 件 ≠ 段 2 的出处件自称 $XCLN 件（尺=判定行反抽两槽）⇒ 同一个数在一条判定行里有两个出处（坑 662/744）"
[ "$XPREF" = "$(basename "$PRE200")" ] || die "判定行的起点盘名 [$XPREF] ≠ 本腿用的 $PRE200（尺=判定行反抽 × basename）⇒ 盘差尺两侧不同源（坑 668）"
[ "$XPADD" = "$XFXNEW" ] || die "判定行自相矛盾：chglist 盘差尺新增 $XPADD 件 ≠ §2 自己算的指纹新增 $XFXNEW 件（尺=两条独立 comm 现取）⇒ 同一件被数了两次或一次都没数（坑 736/662）"
[ "$XPCHG" = "$XFXCHG" ] || die "判定行自相矛盾：chglist 盘差尺漂离 $XPCHG 件 ≠ §2 指纹改面 $XFXCHG 件（同上）⇒ 面树账有两个出处且不同值（坑 662）"
# (3) 属主闸：本批 src 零字节 ⇒ 下界不能再用"src 件数"（那是恒真），换成面树两件必须被 stat 到。
[ "$XOWN" -ge 2 ] || die "判定行属主闸在盘 $XOWN 件 < 2 ⇒ 面树交付件（新面 + 注册位）没被 stat 到：批 196 的清单只走 git 侧，面件从不进分母（尺=判定行反抽）（坑 541/736）"
[ "$XOWN" -le "$XNCHG" ] || die "判定行属主闸自相矛盾：在盘 $XOWN 件 > 改动集双尺并集 $XNCHG 件 ⇒ 分母混入了改动集之外的件（尺=判定行反抽两槽）（坑 662/744）"
[ "$XOWNBAD" = 0 ] || die "判定行印的非 zen:zen 实测 $XOWNBAD 件 ≠ 0，而 §0 的 die 本应先炸 ⇒ 该槽错位或闸被绕过（坑 541/662）"
# (3b) trap 闸（坑 738）：四槽互咬，"件数 × 每件一行"这条账只能由实测成立。
[ "$XTRAPF" = 3 ] || die "判定行有网卡 $XTRAPF 件 ≠ 3（入树两件 probe200/teeth200a + 驱动 step200 自身，尺=trap_gate 逐件实测有 trap 行的件数）⇒ §0g 覆盖面变了（坑 738）"
[ "$XTRAPK" = "$XTRAPR" ] || die "判定行自相矛盾：形尺过 $XTRAPK 行而装载实测过 $XTRAPR 行 ⇒ 有 trap 装了却回显不符／函数缺定义（§0g 本应先炸，坑 662）"
[ "$XTRAPK" = 3 ] || die "判定行形尺过 $XTRAPK 行 ≠ 3 ⇒ 三件各一行的账不成立（尺=§0g 逐件计数相加）"
[ "$XTRAPT" = "2/2" ] || die "判定行 trap 牙 $XTRAPT ≠ 2/2 ⇒ 形尺牙或装载牙有一条没闭上（坑 489/738）"
# (4) 漂键白名单：条数与键名串同源；且本批任何**计数键**出现在串里都算判定行说反话。
KCNT2=$([ "$XKCSV" = "-" ] && echo 0 || printf '%s\n' "$XKCSV" | tr ',' '\n' | grep -c .)
chknum KCNT2 "$KCNT2"
[ "$XKNT" = "$KCNT2" ] || die "判定行漂键条数 $XKNT ≠ 键名串实计 $KCNT2（[$XKCSV]，尺=串内切分）⇒ 计数与集合不同源（坑 648①）"
[ "$XKNT" -le "$XWL" ] || die "判定行自相矛盾：漂键 $XKNT 条 > 白名单 $XWL 条（尺=判定行反抽两槽）⇒ §1c 的 ⊆ 断言与判定行不同值（坑 683）"
KBAD=""
for k in lines array_index_writes_sites module_edges pkg_edges pkg_edge_list boundary_violations fqn_vector_verify_coverage ipc_total lock_total lockdial_total; do
  case ",$XKCSV," in *",$k,"*) KBAD="$KBAD $k" ;; esac
done
[ -z "$KBAD" ] || die "判定行写着「src 零字节」而漂键串里出现计数键：$KBAD（尺=逐键名在串内检索）⇒ §0 的 git 尺漏报或白名单写宽（坑 637/661）"
case ",$XKCSV," in
  *,head,*) [ "$XKNT" -ge 1 ] || die "漂键串含 head 而条数 $XKNT = 0（尺=串内检索）⇒ 计数与集合不同源（坑 648①）" ;;
esac
[ "$XSITE0" = "$XSITE1" ] || die "判定行站点条数 $XSITE0->$XSITE1 不恒等而 src 计数为零（尺=判定行反抽两槽）⇒ src 动过而 §0 没抓到（坑 637）"
[ "$XSITE0" = "$WANT_SITES" ] || die "判定行站点起点 $XSITE0 ≠ 锚 $WANT_SITES（尺=§1c 从 baseline.json 现取）⇒ 基线换了而锚没跟着改（坑 651）"
# (5) 三账 + 八面（逐格撞 §1 的锚数组，顺序与 FACE_GOT 配对表一致）
[ "$XLOCK" = "$WANT_LOCK" ] || die "判定行 lock_total $XLOCK ≠ 锚 $WANT_LOCK（尺=判定行反抽）"
[ "$XTLOCK" = "$WANT_TLOCK" ] || die "判定行 tunnel.lock $XTLOCK ≠ 锚 $WANT_TLOCK"
[ "$XLD" = "$WANT_LD" ] || die "判定行 lockdial $XLD ≠ 锚 $WANT_LD（批 187 起基线 0，新增即红）"
FACE_WANT=( "$SHA185" "$SHA189" "$SHA190" "$SHA195" "$SHA196" "$SHA197" "$SHA198" "$SHA199" )
[ "${#FACE_WANT[@]}" = 8 ] || die "FACE_WANT 实测 ${#FACE_WANT[@]} 枚 ≠ 判定行八面槽 8（尺=数组长度）⇒ 面表加了而槽位表没跟上（坑 648①）"
FBAD=""
for i in 1 2 3 4 5 6 7 8; do
  gotv="XF$i"; want=${FACE_WANT[$((i - 1))]}
  [ "${!gotv}" = "$want" ] || FBAD="$FBAD 第${i}面(${!gotv}≠$want)"
done
[ -z "$FBAD" ] || die "判定行八面 sha 有格没撞锚：$FBAD（尺=槽位序号撞 §1 的配对表）⇒ 旧面被改而账上写着不换（坑 631/662）"
# (6) 新面账：sha / 基数 / 分组（分组求和必须等于基数，这是判定行内部的一条自洽尺）
[ "$XSHA" = "$SHA200_WANT" ] || die "判定行 200A sha $XSHA ≠ 锚 $SHA200_WANT（尺=判定行反抽）⇒ 面在本腿开跑后又被改（坑 631）"
[ "$XSHA" = "$SHA200_GOT" ] || die "判定行 200A sha $XSHA ≠ §1d 现盘 $SHA200_GOT ⇒ 反抽与现取不同刻（坑 668）"
[ "$XNST" = "$WANT200" ] || die "判定行 200A 执行态 $XNST ≠ 面文件实计 $WANT200（尺=两条通道：判定行反抽 vs grep -c 'check(\"s200/'）⇒ 印的判据数不是数出来的（坑 648①）"
GSUM=$(printf '%s' "$XGRP" | tr '/' '\n' | awk '{s+=$1} END{print s}')
[ "$GSUM" = "$XNST" ] || die "判定行分组尺 $XGRP 求和 $GSUM ≠ 执行态 $XNST 条（尺=串内切分求和）⇒ 有判据没归组，分组尺遮住了它（坑 700/648②）"
[ "$XGRP" = "$WANT_GROUPS" ] || die "判定行分组尺 $XGRP ≠ 锚 $WANT_GROUPS（尺=§1d 横幅定界现取）"
[ "$XFL" = "$FACE200_LINES" ] || die "判定行 200A 行数 $XFL ≠ 锚 $FACE200_LINES（尺=wc -l）"
# (7) 注册账：冒烟块 1 处、调用点 2 处、main 净增 16 行且起点由 step199.log 现取
[ "$XSMOKE" = 1 ] || die "判定行 VERIFY_ONLY=200A 冒烟块实测 $XSMOKE ≠ 1（尺=整行锚定 grep -cF）⇒ 注册没落或落重（坑 648②）"
[ "$XCALL" = 2 ] || die "判定行调用点 $XCALL ≠ 2（冒烟侧 + 全量尾巴各一，尺=两条行首锚相加）⇒ 全量里不会跑这张面（假绿账，坑 638）"
[ "$XMPRE" = "$MAIN_PRE_LOG" ] || die "判定行 main 起点 $XMPRE ≠ step199.log 现取的 $MAIN_PRE_LOG（尺=两条通道）⇒ 起点是抄锚不是读上一批痕（坑 668）"
[ "$((XMNOW - XMPRE))" = "$((MAIN_NOW - MAIN_PRE))" ] \
  || die "判定行 main 净增 $((XMNOW - XMPRE)) ≠ 锚定净增 $((MAIN_NOW - MAIN_PRE))（尺=反抽两槽 vs §1d 常量）⇒ 注册改动比预期多/少（坑 648①）"
# (8) 面树双尺（坑 736 的正式闸）：现盘 = 起点盘 + 新增；时间尺只许是子集；失明必须 0。
[ "$XCURN" = "$((XPREN + XFXNEW))" ] || die "判定行面树账不自洽：现盘 $XCURN ≠ 起点盘 $XPREN ＋ 指纹新增 $XFXNEW（尺=判定行反抽三槽自洽）⇒ 有件凭空出现或消失（坑 648②）"
[ "$XDRIFT" -le "$((XFXNEW + XFXCHG))" ] \
  || die "判定行自相矛盾：时间尺漂动 $XDRIFT 件 > 指纹尺新增 $XFXNEW ＋ 改面 $XFXCHG（尺=两条独立尺）⇒ 面树有未登记改动（坑 736/638）"
[ "$XMISS" = 0 ] || die "判定行「两把尺都没抓到」$XMISS 件 ≠ 0 ⇒ 交付件绕过归因清单（本批正证腿实测该闸有牙）（坑 736/489）"
case "$XVST" in SAME|新建固化) : ;; *) die "判定行的起点盘对照 [$XVST] 不在 {SAME,新建固化}（尺=整行锚定）⇒ §2 的固化态形变了（坑 646）";; esac
if [ "$XDRIFT" != "$((XFXNEW + XFXCHG))" ]; then
  say "  注：时间尺漂动 $XDRIFT 件 < 指纹尺 $((XFXNEW + XFXCHG)) 件 ⇒ 本批交付件是 cp -p 落盘、mtime 早于起点提交（坑 736 实测形），采信指纹尺"
fi
# (9) order191：锚＝驱动＝日志，失败必为 0，牙串不换。
[ "$XORDN" = "$ORDER_N" ] || die "判定行 order191 锚槽 $XORDN ≠ 声明锚 $ORDER_N ⇒ 反抽错位（坑 690）"
[ "$XORDN" = "$XON" ] || die "判定行 order191 锚 $XORDN 臂 ≠ 日志实测 $XON 臂 ⇒ 臂账换了而锚没跟着改（坑 690）"
[ "$XON" = "$NDRV" ] || die "判定行 order191 实测 $XON 臂 ≠ §3 从驱动 ARMS 现取的 $NDRV 臂（尺=两条通道）⇒ 尺子改过没重跑（坑 499）"
[ "$((XOP + XOF))" = "$XON" ] || die "判定行 order191 段自相矛盾：通过 $XOP ＋ 失败 $XOF ≠ 臂数 $XON（坑 662）"
[ "$XOF" = 0 ] || die "判定行 order191 失败 $XOF 臂 ≠ 0（尺=判定行反抽）"
[ "$XTEN" = "$TE_N" ] || die "判定行牙串 $XTEN 条 ≠ 锚 $TE_N（批 189 起冻结 5 ＋ 追加 3）"
[ "$XTESHA" = "$TE_SHA_WANT" ] || die "判定行牙串 sha $XTESHA ≠ 锚 $TE_SHA_WANT ⇒ 既有牙串被改（坑 631）"
[ "$XTESHA" = "$TE_SHA" ] || die "判定行牙串 sha $XTESHA ≠ §3 现盘 $TE_SHA ⇒ 反抽与现取不同刻（坑 668）"
# (10) teeth 段：臂账闭合、红臂=名单对撞臂、恒等式复算臂=有判定行臂、还原两件撞本批锚。
[ "$XTNA" = "$NARMS_DRV" ] || die "判定行 teeth 臂数 $XTNA ≠ 驱动 ARMS 实测 $NARMS_DRV（尺=两条通道）⇒ 名单改过没重跑（坑 499）"
[ $((XTNRES + XTNDEAD)) = "$XTNA" ] || die "判定行 teeth 臂账不自洽：有判定行 $XTNRES ＋ DEAD $XTNDEAD ≠ 臂数 $XTNA（尺=判定行反抽三槽）（坑 648②）"
[ $((XTNRED + XTNZERO + XTNNOTE)) = "$XTNRES" ] \
  || die "判定行 teeth 红账不自洽：红>=1 $XTNRED ＋ 诱饵零红 $XTNZERO ＋ 无牙 $XTNNOTE ≠ 有判定行 $XTNRES（同上）"
[ "$XTNRED" = "$XTNCOLL" ] || die "判定行自相矛盾：红臂 $XTNRED ≠ 名单对撞 $XTNCOLL 臂（尺=判定行反抽两槽）⇒ 有红臂没做扫测同源校验（坑 685）"
[ "$XTNIDE" = "$XTNRES" ] || die "判定行恒等式复算 $XTNIDE ≠ 有判定行的臂数 $XTNRES（尺=判定行反抽两槽；$NIDOK 是我自己从每臂 run.log 现取 pass/fail 相加撞基数）⇒ teeth 那句「恒等式逐臂成立」没有第二通道（坑 662）"
[ "$XTNPAIRN" = 0 ] || die "判定行自报相同红集 $XTNPAIRN 对 ⇒ 一条判定供养两臂（坑 489）"
[ "$XTNPAIR" = "$jNPAIR" ] && [ "$XTNPAIR" = "$PAIRME" ] \
  || die "判定行互异对数 $XTNPAIR ≠ teeth 判定行 $jNPAIR / 我复算 $PAIRME（尺=三处对同一集合）⇒ 那一格没出处（坑 662）"
[ "$XTSHT" = "$WANT_TRA_SHA" ] || die "判定行 teeth 还原锚 transport $XTSHT ≠ 本批零改动锚 $WANT_TRA_SHA ⇒ 反证腿跑的不是入树那份 src（坑 651）"
[ "$XTSHF" = "$SHA200_WANT" ] || die "判定行 teeth 还原锚 face $XTSHF ≠ 200A 锚 $SHA200_WANT ⇒ 反证腿跑的不是入树那份面（坑 651）"
[ "$XTROUT" = "pass${WANT200}/fail0" ] || die "判定行 teeth 还原复跑 [$XTROUT] ≠ pass${WANT200}/fail0（尺=反抽撞基数）⇒ 还原件不是全绿基线（坑 700）"
# (11) canary / probe 段（坑 735/737 的判定痕）：C 臂必须有牙、got 必须带新串、两管线必须同值。
[ "$XCRED" -ge 1 ] || die "判定行 canary C 臂红 $XCRED = 0 ⇒ 注入没生效（C.got 未带新串），C 臂的绿不作数（坑 489）"
[ "$XCXOK" = yes ] || die "判定行 canary「got 带 X」= $XCXOK ⇒ 注入未落到二进制读数，T3 的 dn 定性失去出处（坑 735）"
[ "$XP1" = "$XP2" ] || die "判定行 probe 两管线红数不等 P1=$XP1 P2=$XP2（尺=判定行反抽两槽）⇒ 红集合确实不能跨拓扑引用，sweep 名单不作出处（坑 737）"
for v in XP1 XP2 XPR1 XPR2; do case "${!v:-}" in ''|*[!0-9]) die "判定行 probe 槽 $v=[${!v:-空}] 不是数字 ⇒ 该臂 DEAD/缺读数，两管线定案作废（坑 734/737）";; esac; done
[ "$XPR1" = 0 ] && [ "$XPR2" = 0 ] || die "判定行 probe 还原复跑 $XPR1/$XPR2 ≠ 0/0 ⇒ 两侧有残留，P1/P2 读数作废（坑 561）"
# (12) 扫测段：臂账与 teeth 同臂数（两条腿吃同一份注入表），三态闭合，与入树等值必须覆盖全臂。
[ "$XSWN" = "$XTNA" ] || die "判定行自相矛盾：扫测臂账 $XSWN ≠ teeth 臂数 $XTNA（尺=两条独立现取）⇒ 两条腿跑的不是同一张注入表（坑 685）"
[ $((XSWRED + XSWPASS + XSWDEAD)) = "$XSWN" ] \
  || die "判定行扫测态分布不闭合：RED $XSWRED ＋ PASS $XSWPASS ＋ DEAD $XSWDEAD ≠ 臂数 $XSWN（尺=.state 现数）⇒ 有臂态形不认识，静默漏计（坑 734/648②）"
[ "$XSWRED" = "$XTNRED" ] || die "判定行自相矛盾：沙箱侧红臂 $XSWRED ≠ 入树侧红臂 $XTNRED（尺=两条通道同注入表）⇒ 红集合跨拓扑分歧又出现了（坑 737）"
[ "$XSWHIT" = "$XSWN" ] || die "判定行「与入树同名 .red 等值」$XSWHIT 臂 < 臂数 $XSWN（尺=逐臂 cmp 计数）⇒ 有臂没对撞（坑 648①）"
# (13) 工件与全量：本批不重建 ⇒ 三枚必须撞批 196 锚；全量净增必须恰等于 200A 基数。
[ "$XAC" = "$ART_CORE" ] && [ "$XAL" = "$ART_CLI" ] && [ "$XAW" = "$ART_WRAP" ] \
  || die "判定行工件起点三枚 [$XAC/$XAL/$XAW] 未全撞批 196 锚（尺=判定行反抽）⇒ 本腿之前有人重建工件，起点账要重定（坑 651）"
[ "$((XFBASE + XPLUS))" = "$XPASS" ] || die "判定行全量恒等式断：基数 $XFBASE ＋ 净增 $XPLUS ≠ pass $XPASS（尺=判定行反抽三槽）（坑 662）"
[ "$XPLUS" = "$XNST" ] || die "判定行净增 $XPLUS ≠ 200A 执行态 $XNST（尺=判定行反抽两槽）⇒ 全量涨了但不是这张面涨的（坑 648①）"
[ "$XPASS" = "$EXPECT_FULL" ] || say "  注：判定行 pass=$XPASS ≠ 期望常量 $EXPECT_FULL ⇒ 采信反抽值，先核对照件（坑 651）"
# 日志合法性自证（非法 UTF-8 会让下游整行锚定假绿，坑 677h/尾项 #202）
if iconv -f UTF-8 -t UTF-8 < "$LOG" >/dev/null 2>&1; then UL=OK; else UL=BAD; fi
[ "$UL" = OK ] || die "step200.log 出现非法 UTF-8（尺=iconv 往返）⇒ 有处仍在按字节截断，下游整行锚定 grep 会假绿（坑 677h／尾项 #202）"
say "$JLINE"
grep -q '^STEP200: OK ' "$LOG" || { echo "FATAL 判定行没落盘（坑 179③：逐行 tee 后仍要现盘复核）LOG=$LOG"; exit 1; }
DONE=1
echo done
