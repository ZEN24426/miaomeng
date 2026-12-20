#!/bin/bash
# 批 191 收盘腿（脚本号 = 批号 + 3 ⇒ 194）：**取证批不入树**的收盘自证。
#   定性：`src` 与仓外面树 /home/zen/MiaoMeng/verify 两棵树**零字节改动**——本批结论是"取证不入树 +
#   Tag 裁决待业主"（#71 的 Tag 归位撞红线② 的 R2 双红：实测 contract +2 对/+3 边，放宽或重定棘轮
#   须业主裁决，见工单 stage/BOUND-194.md §7/§8 与记录件 records/BOUND-194-71.md）；
#   全部改动落在 tools/refactor-gate/ 之下（件数由 git diff --name-only 7c738d8..HEAD ∪ status 现取，
#   7c738d8 = 批 190 ④d 收盘提交 = 本批起点）。
#   本批交付件（任务书口径 8 件，全部带 tools/refactor-gate/ 前缀；点名尺见 §1）：
#   gate/edges71.py、gate/scen71.py、gate/mv71.py、gate/move_tag194.py、gate/nc194.sh、
#   gate/step194.sh、records/BOUND-194-71.md、stage/BOUND-194.md；close194.sh / art194.sh 是
#   收盘期链件（step194 跑时还不存在，不计入 step194 判定行的改动集等值，由 §1 归因放行段点名）。
#   因此工件**不重建**：本腿 §11 问的是"工件仍然等于批 190 出货态"（锚源 = $O/art193.log 的痕，
#   mtime 判据 = 早于本腿起表），与重建批（close192.sh §7"工件起点未漂"）方向相反。
#
# fork 自 /home/zen/cjtmp/gate/close193.sh（884 行，批 190 收盘腿）；十节结构逐节对照。
# 相对 close193 的变更点（只写本批真实差异；批 190 的红线① 闸门/mb193/gperf 叙事不作本批证据）：
#   B1 件名/日志名/锁名/环境变量前缀全量换 close193 → close194（LOG=$O/close194.log、
#      /tmp/close194.lock、判定行前缀 CLOSE194:、CLOSE194_BASE / CLOSE194_DEL /
#      CLOSE194_REQ_ROUNDS / CLOSE194_MKMAN / CLOSE194_EXPECT）；§0 消费对象换 $O/step194.log 与
#      $O/step194.rid（三锚 ^STEP194: OK / ^STEP194: NEEDS-LOOK rid= / ^STEP194 ABORT，
#      SELFTEST 探针保持行首锚 ^\[SELFTEST\]，坑 659；标记本体在 step194.sh:107 行首）。
#   B2 §0 step 判定行抽取由 step193 的 12 组段形改成 step194 的 **9 段形**——段数尺 = awk -F'｜' NF，
#      值 9（出处 step194.sh:423 模板与 step194.sh:428-429 的同值自检；IDENT 自带一个 ｜，
#      8 个分隔符切出 9 段——任务书写的"10"与 step194 实检值不符，本件按 step194.sh:429 现检为准）。
#      九组抽取：改动集现取｜交付件点名｜三账｜三面 sha｜面树（含"批 190 两侧交叉 cmp"状态词）｜
#      order191（含牙串）｜取证件同字节 + nc194 臂｜nc194 越界两读 + R2 两增量｜全量三轮。
#      每段仍 `^.*` 前缀锚 + chknum 单值断言（坑 648②）；die 消息只引用**当时已绑定**的变量
#      （坑 654/179③，close193 A14① 的教训沿用）。
#   B3 §1 改动集 BASE 默认换 7c738d8（批 190 ④d 收盘提交）；归因放行三条件/净额恒等式/
#      "收盘期动件全落 tools/refactor-gate/" 沿用；step194 的 HEAD 账行锚换成实印形
#      「  HEAD=<7hex> 起点=7c738d8（批 190 收盘提交）」（step194.sh:126）；注入痕 token 集换成本批
#      四串：mihomo.common.tag / nosuch194 / tagmove194 / MOVE_TAG194_INTREE（现盘实测：台架侧逐串
#      命中 74/5/151/6 文件 >0、主仓 src 与面树皆 0——逐串双尺并报数，坑 638/660）。
#   B4 §2 新增"Tag 未真搬"现证腿：主仓 src/common/tag/tag.cj **不存在**（取证批不入树的现取 [ -e ]，
#      不引用文档），并以 nc194 副本树 tagmove194/miaomeng/src/common/tag/tag.cj 作**正向落点印证**
#      （坑 638：0 命中型探针若没有落点就是假白名单——副本树里该件在，说明"若在树里本尺抓得到"）。
#      发布点由"行级计数"扩成"行级计数 + 本批现取行号表 331,371,417,425,434,457"：尺字面取
#      order191.sh:81 的同一把（grep 模式行首锚 + snap 收尾锚）；批 188 旧行号表已失效（坑 651
#      "固化串只在写它的那一批有效"），本批值由 §2 现扫建立并在判据里复核。
#   B5 §3 NC 读数复查：nc188/190/191 三腿循环保留（跨批证据、只引串不引时刻）；批 190 的
#      mb193/teeth193 两条腿**整段删除**（本批没有这两件，红线① 闸门叙事不进本件）；换入
#      **nc194 六臂腿**：落点串等值 $O（坑 656，沙箱痕不作正式证据）、SKIP 拒采信、判定行
#      ^\[NC194\] NC194: OK 恰 1、臂痕 ^\[NC194\] A_[a-z]+ ⇒ 计数 == 驱动 ARMS == 6、臂名逐字点名
#      （A_cross A_mapteeth A_resid A_blank A_probe A_move，nc194.sh:279-280 现取）、A_mapteeth 串含
#      「红落点守恒」「坑 663」、臂数三路交叉并与 step194 判定行抽取互印。
#   B6 §5 基线方向性：50 键设计 / head、dirty 环境快照键只回显且互印（坑 661）/ round-trip 写法 /
#      records==out 逐字节——全沿用；**新增** boundary_violations 现取必须 == 30（主仓口径！
#      28 是"Tag 已搬走"的副本树读数，只存在于 nc194 的 tagmove194 树，绝不允许写进基线判据——
#      出处 = 任务书钉死键口径 + 记录件 §三 三向闭合；红分支文案点名这条区分）。
#   B7 §6 面锚点：三面 185A/189A/190A sha 不换沿用（src/verify 零字节）；面树指纹盘从
#      faces.pre193.txt 换成 **faces.pre194.txt**（step194.sh:208-235 新建固化的批 191 开工起点锚），
#      并与 faces.pre193.txt（批 190 起点锚）做交叉 cmp=$XPRE，与 step194 判定行抽取的 S_X193 互印。
#      坑 652 点名：pre194 的固化源是批 190 现盘（faces.step193.now），本腿 cmp 的对照侧是**首代**，
#      真正的独立复核要到批 192 才有第二代锚。
#   B8 §7 全量/冒烟：g0 对照件换 g0.log.pre194（step194 §前置b 由批 190 收盘读数固化，坑 652
#      身份注明）；冒烟串沿用 step194.sh:414 实印形（"smokeN（尺=VERIFY_ONLY=190A 现跑实印）…"）；
#      teeth190a 三口径"只回显不硬比"的老口径保留；本批证据腿（nc194）读数在 §3 绑定，本节只复引串。
#   B9 §9 记录件换 records/BOUND-194-71.md（批 191 记录件，现 161 行，§九 已追加三轮实印）；REQ 固化串
#      对是**四条**（nc194 判定行全串 / A_cross 臂痕全串 / nc194 落点行全串 / move_tag194.py 盘上
#      sha12），文档有 + 本批日志逐字有，双侧缺一即红；表行 sha256-12↔盘上对拍的四件换成本批四把尺
#      （edges71/scen71/mv71/move_tag194，出处 = 记录件 §一 表格实测恰 4 行，坑 655 尺名口径保留）；
#      TBD-193 → TBD-194；旧锚冻结处直查（tree191.manifest / SNAP-191-174.md 里的 813d359817cf）原样保留。
#   B10 §10 树指纹：tree192.manifest 28 条仍是本批起点盘（漂离数由比对**实测计数**、须 0，不沿用
#      写死值）；**新建** records/tree194.manifest（默认 CLOSE194_MKMAN=1）：28 条沿用 + 本批仓内
#      改动件逐件登记（行形 <64位sha256>双空格<绝对路径>、路径升序、LC_ALL=C）；固化前三道闸：
#      改动件逐条"在盘"（缺一条即 FATAL）、候选盘与 tree192 的差集**恰为**本批新增件（comm 双程 +
#      diff <(...) <(...)，坑 660）、tree192 原行在候选里逐字保留（坑 528 只建不改）。
#      close193 的 TODO-T3（不建 193 盘）由此批兑现：批 192 起起点盘 = tree194.manifest。
#   B11 §11 工件：方向沿用批 190（"工件仍等于批 190 出货态"），锚源从 art192.log 换成 **art193.log**；
#      其痕形与 art192 不同——「  name  sha12=… mtime=… 字节=…（尺名：stat -c%s）」+ 下一行
#      「    完整 sha256 <64hex>」两行配对，抽取改用 awk 两行配对尺（先断言两计数相等）；
#      工件枚数由抽取**实测计数**（art193 实印 3 枚：两枚二进制 + 550 字节 miaomeng-cli 包装脚本；
#      批 190 判定行写"2 枚"是它自己只枚举两枚二进制，本腿不写死，坑 648①）；mtime 须早于起表 T0；
#      缺 art193.log 走 die 且红因带现取路径（坑 649：art194 排在本腿之后，本腿读的是**上一批**的痕，
#      注释点名这一点）。
#   B12 §12 台架↔仓内对拍：CMP 清单删批 190 的 mb193.sh/mb193judge.py/teeth193.sh 三件，并入本批
#      step194.sh / close194.sh / art194.sh / edges71.py / scen71.py / mv71.py / move_tag194.py；
#      nc194.sh 走**单侧点名**（台架副本在链跑完后才回灌，出处 step194.sh:301-306 同口径）：
#      在盘 + bash -n + 臂表实测 6 + sha12=7db070e76ff7 / 316 行本批现取锚（出处 = 记录件 §一 +
#      任务书；写死理由 = 本批现取值，下批不许沿用）；文档对 CMPS=(stage/BOUND-194.md
#      records/BOUND-194-71.md)：台架侧在则 cmp，不在则单侧点名回显（不许静默跳过）。
#      **修掉 close193 的沿袭缺陷**（批 190 用 S=$O/step193.log 与 export S=/home/zen/cjtmp/stage
#      两个同名变量互相覆盖，"同文件即假白名单"断言恒真）：本件 S 已被 $V/src 占用（见下面路径段），
#      脚本目录一律用 SD、stage 根用 STAGE、禁止再用 S，并把三条"路径不得同文件"写成显式 die
#      （SD!=GG、STAGE!=GST、RECDOC!=表行目标），这次让它们**真的有牙**。
#   B13 §13 文本哨兵（与本件头注的初版口径**不同**，按实际落地记录）：
#      ① 反引号尺 + 字符类非 ASCII 尺合并成**一个独立 python 状态机**，扫**全部** $GG/*.sh（不是只扫
#         $0 与 step194.sh）：三数（在盘件数 / 字符类非 ASCII 处 / 反引号处）落 $O/static.close194.txt，
#         供 art194 §5 用**另一把实现**交叉对拍（同口径双实现，不新增共享件；坑 640/655/665）。
#         头注初版写的 BT=$(printf '\140') + grep 形**未采用**——printf 八进制转义在判定行里仍会留下
#         字面反引号风险，且 grep 抓不到"行尾注释/单引号正则串里的 markdown 反引号"这类假号（坑 665③）。
#      ② 逐行引号奇偶尺**换成 bash -n**（$0/step194.sh/art194.sh/nc194.sh 四件）：语法检查本身就是
#         未闭合引号的权威尺，土办法的奇偶计数会被 heredoc 与 ${s// /} 假红（坑 647"哨兵不得自带土办法"）。
#      ③ **坑 666 落点越界覆盖账**并入本节：在用链件清单从 art194.sh 的 CHAIN194 现取，另用 glob
#         独立推一遍做集合等值（comm -3 + 现取 rc），逐件 grep -c '落点越界'，缺闸件必须在
#         tracking/ISSUES.md 坑 666 节内**逐件点名**（awk 切片 + grep -cF）——否则静默豁免=假覆盖。
#      在线 harbor-core 起表/收盘双验沿用（绝不碰该件，只读 sha|mtime）。
#   B14 判定行本体：定性词从"双零改动批"换成"取证批不入树"，新增"Tag 未搬""发布点行号表"
#      "nc194 臂三路同与越界 30 主仓钉""面树 pre194↔pre193 交叉""tree194 新建账""基线 boundary_violations
#      ==30"六段账；仍"先冻结成常量串 → 打印前反抽自证（整串锚定抽回 + 算术自洽 + 各对一把尺）→
#      打印 → grep -qF 落盘验 → DONE=1"（坑 662/659/179③）；跨节变量带节序前缀（S_ / NC_ / MAN4_ /
#      ART4_ / CMP4_ 各归各节），末尾插值只吃已冻结串。
#
# 纪律（全程有效）：sha12 = sha256sum | cut -c1-12，**不是 sha1sum**（坑 655）；判定行计数一律
#   现取插值（坑 648①）；从自己印的行里再抽数 = 整行锚定捕获组 + 单值断言 + 判定行单行断言
#   （坑 648②）；"命中须为 0"的探针先断言探针在盘上有落点（坑 638）；die 不进 $()（坑 179③）；
#   跨批日志只引串（坑 651/656）；pre<号> 件注明是哪一批的起点（坑 652）；印计数必带尺名（坑 655）；
#   零字节/缺件即 FATAL（坑 536）；绿必须带牙（坑 489）；前置不齐不记绿（坑 499/649）；
#   root 启动、跑测经 runuser（坑 468/529）；台架↔仓内逐字节（坑 542）；采集件比树旧即 FATAL（坑 631）；
#   多流比较一律 <(...) + 现取 rc 断言 + 输入非空断言（坑 660）；字符类内只放 ASCII（坑 664）。
#
# TODO（拿不准的口径不自拍，全文另见最终报告）：
#   TODO-T1 §9「三轮实印必须被记录件逐字引用」：**前提已作废**（批 191 主审已把 step194 正式轮的
#     三条 round 行逐字追加进记录件 §九，现盘 grep 实测 round1 行 1 条、表内三行齐）⇒ 默认
#     CLOSE194_REQ_ROUNDS=1 的严格腿成立，无需降级。保留该开关只为"记录件再被改写时能显式回退"。
#   TODO-T2 §12「待登记链件套」：批 191 实测无 b191 交付定稿目录 ⇒ 默认 CLOSE194_DEL 为空 =
#     step194/close194/art194 未入仓时只回显点名；若主审建定稿目录，同行前缀赋值即可升级回
#     close192 三方语义。风险：回显版对"跑的不是定稿"不设防。
#   TODO-T3 §0 rid↔判定行关联：step194 的 OK 判定行**不含 rid**（step194.sh:423；trap 兜底行才含，
#     step194.sh:52）。本腿仍用"日志唯一 OK 行 + 比 rid 文件新 + 无 NEEDS-LOOK/ABORT 本轮痕"做代理，
#     极端情形（同日复跑且 rid 未更新）识别不了。两选择：①批 192 改 step195 把 rid 打进 OK 行
#     （动执行件，须与仓内同笔）；②维持代理（本件现状）。不改本批任何既有件。
set -u
export LC_ALL=C

# ---- 守卫①：root（先于一切副作用，坑 529/179③；此刻 $LOG 不存在，FATAL 不走 say）----
[ "$(id -u)" = 0 ] || { echo "CLOSE194: FAIL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
G=${G:-/home/zen/cjtmp/gate}
O=$G/out
LOG=$O/close194.log
EXPECT=${CLOSE194_EXPECT:-/home/zen/cjtmp}
# ---- 守卫②：落点前缀自证（坑 656：只 cd 到沙箱不等于落点在沙箱，产物全由 $O 派生）----
case "$O" in
  "$EXPECT"/*) : ;;
  *) echo "CLOSE194: FAIL 落点越界（坑 656）O=$O 不在前缀 $EXPECT 内；沙箱跑请同行前缀赋值 G=… 或 CLOSE194_EXPECT=…"; exit 1 ;;
esac
# ---- 守卫③：并发互斥（坑 435）----
exec 9>/tmp/close194.lock
flock -n 9 || { echo "CLOSE194: FAIL 已有另一条 close194 持锁 ⇒ 坑 435 不许并发"; exit 1; }
mkdir -p "$O"; : > "$LOG"
say(){ printf '%s\n' "$*" | tee -a "$LOG"; }
die(){ say "CLOSE194: FAIL $*"; exit 1; }
DONE=0
trap 'rc=$?; [ "$DONE" = 1 ] || printf "CLOSE194: FAIL (异常退出 rc=$rc @%s，判定行由 trap 兜底，坑 561/580)\n" "$(date +%T)" | tee -a "$LOG"' EXIT
T0=$(date +%s)   # 起表时刻：§11 工件 mtime 判据的基准（沿用批方向，见 B11）
# 反引号一律经此变量取值：字面反引号写进双引号串会被 bash 当命令替换（坑 619），
# 而 §13 的文本哨兵是纯文本 grep、分不清单引号安全态 ⇒ 全件不留一个字面反引号才不假红。
BT=$(printf '\140')
# 在线件红线自证（沿用 close193 A13；照 art193.sh:84-87/291-293 的历史出处）：起表先取在线
# harbor-core 指纹（只读），收盘 §13 复验两值逐字同——本腿全程只读，这是给审计的"没碰"证据。
ONLINE=/home/zen/MihomoHarbor/build-linux/harbor-core
ON0=$(printf '%s|%s' "$(sha256sum "$ONLINE" 2>/dev/null | cut -c1-16)" "$(stat -c %Y "$ONLINE" 2>/dev/null)")

# ---- 路径与常量锚（每条注出处；判定一律"现取 + 与锚比对"）----
K=${K:-/home/zen/MiaoMeng/miaomeng}
V=/home/zen/MiaoMeng/verify
S=$V/src                          # 本件 S 已被面树 src 占用（B12）：脚本目录一律用 SD、stage 根用 STAGE
GG=$K/tools/refactor-gate/gate
REC=$K/tools/refactor-gate/records
GST=$K/tools/refactor-gate/stage
ART=/home/zen/MiaoMeng/artifacts/beta1
DEL=${CLOSE194_DEL:-}                       # TODO-T2：批 191 实测无 b191 定稿目录
BASE=${CLOSE194_BASE:-7c738d8}              # 批 190 ④d 收盘提交 = 批 191 起点（git log 实测；step194.sh:73 同锚）
SRC174=src/tunnel/tunnel.cj
FACE185=$S/t_realnest185.cj
FACE189=$S/t_matchlock189.cj
FACE190=$S/t_snapshot190.cj
MAN192=$REC/tree192.manifest                 # 批 189 收盘固化的 28 条盘，批 190 复读未漂（AGENTS"批 189 起的新锚"段）
MAN194=$REC/tree194.manifest                 # 本腿 §10 新建的批 191 收盘盘（B10；CLOSE194_MKMAN 默认 1）
MKMAN=${CLOSE194_MKMAN:-1}                   # 1=新建/校验 tree194.manifest；0=只回显（批 192 起默认应为 1）
FACES=$O/faces.pre194.txt                    # 批 191 开工起点的面树指纹（step194.sh:208/223-230 新建固化；坑 652）
FACES193=$O/faces.pre193.txt                 # 批 190 起点锚（step193 §1 固化），§6 交叉对照侧
RECDOC=${RECDOC:-$REC/BOUND-194-71.md}       # 批 191 记录件（取证批，现 161 行，§9 回查对象）
STAGE=${STAGE:-/home/zen/cjtmp/stage}        # 台架 stage 根（B12：禁与 $GST 同路径，§12 显式 die）
SD=$G                                        # 台架脚本目录（B12：禁与 $GG 同路径，§12 显式 die）
TAGCOPY=${TAGCOPY:-/home/zen/cjtmp/tagmove194/miaomeng}   # nc194 的副本树根；§2 "Tag 未搬"探针的正向落点（坑 638）
SHA185=${SHA185:-aff532c3dbb6}               # AGENTS 批 183 起；step194.sh:80 同锚
SHA189=${SHA189:-59634405ec69}               # AGENTS 批 187 起；step194.sh:81
SHA190=${SHA190:-756aa1daa8a8}               # AGENTS 批 188 起；step194.sh:82
WANT185=${WANT185:-40}                       # close192.sh:69（批 184 补牙后 17/2/7/11/3）
WANT189=${WANT189:-26}                       # close192.sh:70（八组尺 3/3/4/3/2/4/4/3）
WANT190=${WANT190:-35}                       # close192.sh:71（六组尺 3/12/4/5/7/4）
WANT_RSCHK=${WANT_RSCHK:-24}                 # close192.sh:72
WANT_MUCHK=${WANT_MUCHK:-9}                  # close192.sh:73
WANT_KEYS=${WANT_KEYS:-50}                   # judge.py:51 BASELINE_EXEMPT（坑 636）；close192.sh:74
WANT_LOCK=${WANT_LOCK:-730}                  # AGENTS 批 190 段「三账不动」；step194.sh:77
WANT_TLOCK=${WANT_TLOCK:-25}                 # 同上；step194.sh:78
WANT_LD=${WANT_LD:-0}                        # S_lockdial 基线 0（AGENTS：新增即红）；step194.sh:79
WANT_FILES=${WANT_FILES:-481}                # close192.sh:78（本批 src 零字节 ⇒ 件数账同值）
WANT_NPUB=${WANT_NPUB:-6}                    # 发布点行级 6（AGENTS：行级 6 / 字面 6 / 出现 8）
# 发布点行号表：**本批现取值**（批 191 现扫建立，本腿 §2 用 order191.sh:81 同一把尺复核）。
# 批 188 旧行号表 752,816,846,951,1318,1329 已失效——坑 651"固化串只在写它的那一批有效"；
# 写死理由：它是本批（194 链）现扫钉下的锚，行级计数相等而行号漂 ⇒ 有行被增删，正是这条要抓的。
WANT_PUBLINES=${WANT_PUBLINES:-331,371,417,425,434,457}
WANT_TLSHA=${WANT_TLSHA:-581983240380}       # AGENTS 批 189 收盘锚（批 190 复读未漂；本批不许漂）
WANT_TLINES=${WANT_TLINES:-1337}             # 同上
EXPECT_FULL=${EXPECT_FULL:-15659}            # AGENTS 批 188 起基线且批 189/190 均 15659；§0/§7 现取交叉
TEETH_SHA_WANT=${TEETH_SHA_WANT:-c180609b2f4e}   # AGENTS 批 189 收盘 + 现盘实测（step194.sh:84）
ORDER191_N=${ORDER191_N:-9}                  # 九臂（AGENTS 批 189 条目；§4 另与驱动实测交叉）
# nc194 锚（本批现取值；出处 = nc194.sh:279-280 ARMS/WANT_ARMS、记录件 §一"仓内 7db070e76ff7 / 316 行"、
# 工单 stage/BOUND-194.md §4/§5 的越界与 R2 数——写死理由同 BASE：本批刚钉，下批不许沿用）
NC194_ARMS='A_cross A_mapteeth A_resid A_blank A_probe A_move'
NC194_WANT=${NC194_WANT:-6}
NC194_SHA=${NC194_SHA:-7db070e76ff7}
NC194_LINES=${NC194_LINES:-316}
BV0=${BV0:-30}; BV1=${BV1:-28}               # G1 越界条数：主仓现账 30 → 副本(Tag 已搬)28；step194.sh:89
LI0=${LI0:-93}; LI1=${LI1:-48}               # G1 越界 import 行同两读；step194.sh:90
R2P=${R2P:-2}; R2W=${R2W:-3}                 # R2 contract 新增包对 / 边权增量；step194.sh:91
# 顺序哨兵的三条串锚——**只引串不引时刻**（AGENTS 坑 651/656 明令；出处 = 批 191 现盘
# out/order191.log，step194 §2 已消费同一件并以 GUARD 整行锚现取过）
S_ARMS='臂数 9 通过 9 失败 0'
S_GUARD='[GUARD] 现树 tunnel.cj sha12=581983240380 期望=581983240380 行数=1337 发布点行级=6'
S_VERD='ORDER191: OK 9 臂'
OLDANCHOR_TUNNEL=${OLDANCHOR_TUNNEL:-813d359817cf}   # 批 188 旧锚，冻结处直查用（AGENTS：不要回填；close192.sh:83）
REQ_ROUNDS=${CLOSE194_REQ_ROUNDS:-1}         # TODO-T1：默认严格（close192.sh:376-381 原口径）
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }   # 编译/采集/跑测一律 uid 1000 经 runuser（坑 468/529）
sha12_of(){ [ -s "$1" ] && sha256sum "$1" | cut -c1-12 || echo MISSING; }   # sha12=sha256 前 12（坑 655）
lines_of(){ wc -l < "$1" 2>/dev/null || echo -1; }
head_sha12(){ git -C "$K" show "HEAD:$1" 2>/dev/null | sha256sum | cut -c1-12; }
head_sha256(){ git -C "$K" show "HEAD:$1" 2>/dev/null | sha256sum | cut -d' ' -f1; }
drv_arms(){ awk '/^ARMS=\(/{f=1} f{print} f && /\)$/{f=0}' "$1" | grep -oE '"[A-Z][A-Za-z0-9_]*:' | wc -l; }   # close192.sh:91 同尺
chknum(){ # 单值数字断言（坑 648②：整行锚定抽出的值须恰一行且全数字）
  local nm=$1 v=$2
  [ -n "$v" ] || { die "抽取值 $nm 为空 ⇒ 上游实印形状变了（坑 646）"; }
  [ "$(printf '%s\n' "$v" | grep -c .)" = 1 ] || { die "抽取值 $nm=[$v] 多行 ⇒ 抽取没整行锚定（坑 648）"; }
  case "$v" in ''|*[!0-9]*) die "抽取值 $nm=[$v] 非纯数字 ⇒ 抽取式带出了别列（坑 646）";; esac
}

# ---- 守卫④：与全量/取证腿互斥（列表与 step194.sh:102-103 逐字对齐——批 190 的 mb193/bench193/
#      teeth193 三条本批没有该件，B5；nc[a-z]*[0-9]+\.sh$ 已覆盖 nc194.sh，坑 435/454）----
MYPG=$(ps -o pgid= -p $$ | tr -d ' ')
busy(){ local p g; for p in $(pgrep -f "$1"); do [ "$p" = "$$" ] && continue; g=$(ps -o pgid= -p "$p" 2>/dev/null | tr -d ' '); [ -z "$g" ] && continue; [ "$g" = "$MYPG" ] && continue; return 0; done; return 1; }
BUSY_PATS=( 'run_gate\.sh g0$' 'step[0-9]+[a-z]*\.sh$' 'close[0-9]+[a-z]*\.sh$' 'chain1[0-9][0-9]perf\.sh$'
            'load1[0-9a-z]*\.sh$' 'quiet1[0-9]+\.sh$' 'teeth[0-9]+[a-z]*\.sh$' 'nc[a-z]*[0-9]+\.sh$' 'order191\.sh$' )
anybusy(){ local p; for p in "${BUSY_PATS[@]}"; do busy "$p" && return 0; done; return 1; }
say "== 守卫) 落点/互斥 =="
say "  落点 O=$O LOG=$LOG 前缀要求=$EXPECT 仓=$K 面树=$V 起表 T0=$T0 uid=$(id -u) 负载 $(cat /proc/loadavg)（尺名：/proc/loadavg 现取）"
nw=0
while anybusy; do
  sleep 15; nw=$((nw + 1))
  [ $((nw % 4)) -eq 0 ] && say "  仍在等 $((nw * 15))s：占用者 $(pgrep -af 'run_gate\.sh g0$|nc[a-z]*[0-9]+\.sh$|step1[0-9]+.*\.sh$|close1[0-9]+.*\.sh$|teeth.*\.sh$|order191\.sh$' | grep -v "$MYPG" | head -3 | tr '\n' ' ')"
done
say "  前序已退出 $(date +%T)（等了 $((nw * 15))s，尺名：pgrep -f × BUSY_PATS 实测）"

# ============================================================================
say "== 0) 链前置（坑 499）+ step194 判定行现取复读 =="
SL=$O/step194.log
RID=$(cat "$O/step194.rid" 2>/dev/null)
[ -n "$RID" ] || die "读不到 $O/step194.rid ⇒ 无法判定 step194 是否本轮跑过（先跑 step194.sh）"
wt=0
# TODO-T3：step194 的 OK 行不含 rid（step194.sh:423；trap 兜底行才含，step194.sh:52），故终止条件取
#   三态之一，OK 侧靠"唯一 OK 行 + 日志比 rid 新 + 无 NEEDS-LOOK/ABORT 本轮痕"做代理。
until grep -qaE '^STEP194: OK |^STEP194: NEEDS-LOOK rid='"$RID"'|^STEP194 ABORT' "$SL" 2>/dev/null; do
  sleep 20; wt=$((wt + 20))
  [ "$wt" -lt 21600 ] || die "等 step194 判定行超 6h（rid=$RID）⇒ 它多半被硬杀/没起，不收盘"
done
if grep -qaE "^STEP194: NEEDS-LOOK rid=$RID|^STEP194 ABORT" "$SL"; then
  die "step194 本轮未绿：$(grep -aE '^STEP194: NEEDS-LOOK|^STEP194 ABORT' "$SL" | tail -1 | cut -c1-200)"
fi
# SELFTEST 探针必须**行首锚定**（坑 659，批 190 §0 沙箱干跑逼出来的假红）：step194.sh:243 的账行自己
#   写着「…、[SELFTEST]=无」——"声明自己没有"的说明串，裸 grep -F 会命中它 ⇒ 入树版永红。
#   标记本体由 step194.sh:107 印在**行首** ⇒ 锚 ^\[SELFTEST\] 才是那条标记。两路并报数留痕。
nSelfLoose=$(grep -acF '[SELFTEST]' "$SL")
nSelf=$(grep -acE '^\[SELFTEST\]' "$SL")
if [ "$nSelf" != 0 ]; then
  die "step194.log 含行首 [SELFTEST] 标记 $nSelf 行（尺名：grep -cE 行首锚）⇒ 自检轮不得作收盘证据（坑 489/AGENTS），实跑再来"
fi
[ "$nSelfLoose" = "$nSelf" ] || say "  注：宽松串 [SELFTEST] 在 step194.log 命中 $nSelfLoose 行而行首锚标记 0 行 ⇒ 命中的是「[SELFTEST]=无」这类说明行（坑 659），采信行首锚"
nOKline=$(grep -acE '^STEP194: OK ' "$SL")
[ "$nOKline" = 1 ] || die "step194.log 的 OK 判定行实测 $nOKline 行（尺名：grep -cE 行首锚，须恰 1）⇒ 日志被复跑污染或截半（坑 648）"
[ "$SL" -nt "$O/step194.rid" ] || die "step194.log 不比 step194.rid 新 ⇒ 疑似读了半截旧日志（TODO-T3 代理判据之一）"
OKLINE=$(grep -aE '^STEP194: OK ' "$SL" | tail -1)
# ---- 段数结构闸（B2）：段数尺 = awk -F'｜' NF，值 9（出处 step194.sh:423 模板 + step194.sh:428-429
#   的同值自检；IDENT 自带一个 ｜ ⇒ 8 个分隔符切 9 段。任务书写的"10"与 step194 实检不符，此处按
#   step194.sh:429 现检值 9 落尺，注释点名）。抽取段序与 step194.sh:430-437 的逐段反抽一一对应。
NSEGJ=$(awk -F'｜' '{print NF}' <<<"$OKLINE"); chknum NSEGJ "$NSEGJ"
[ "$NSEGJ" = 9 ] || die "step194 判定行段数实测 $NSEGJ ≠ 9（尺名：awk -F'｜' NF，出处 step194.sh:429）⇒ 段序变了，下面逐段抽取会错位（坑 648②/646）"
# 判定行分字段整行锚定抽取（坑 648②：每字段一条带唯一字面锚的 sed，抽完即单值断言）
S_NCHG=$(sed -nE 's/^STEP194: OK 改动集现取 ([0-9]+) 件（src\/verify 零改）｜.*/\1/p' <<<"$OKLINE");  chknum S_NCHG "$S_NCHG"
read -r S_NDEL S_NDLV <<<"$(sed -nE 's/^.*｜交付件点名 ([0-9]+)\/([0-9]+)｜.*/\1 \2/p' <<<"$OKLINE" | tail -1)"
for v in S_NDEL S_NDLV; do chknum "$v" "${!v}"; done
[ "$S_NDEL" = "$S_NDLV" ] || die "step194 判定行交付件点名 $S_NDEL/$S_NDLV 不全中（尺名：整行锚定两段捕获；出处 step194.sh:147-148 就是恰该等才放行）⇒ 有件没入仓或未登记"
read -r S_LOCK S_TLOCK S_LD <<<"$(sed -nE 's/^.*｜三账 ([0-9]+)\/([0-9]+)\/([0-9A-Za-z]+) 零动｜.*/\1 \2 \3/p' <<<"$OKLINE" | tail -1)"
for v in S_LOCK S_TLOCK S_LD; do chknum "$v" "${!v}"; done
read -r S_F185 S_F189 S_F190 <<<"$(sed -nE 's/^.*｜三面 sha 不换 ([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})｜.*/\1 \2 \3/p' <<<"$OKLINE" | tail -1)"
{ [ ${#S_F185} = 12 ] && [ ${#S_F189} = 12 ] && [ ${#S_F190} = 12 ]; } \
  || die "从 step194 判定行抽三面 sha 失败（[$S_F185/$S_F189/$S_F190]，须各 12hex，坑 646）"
read -r S_VF S_VDRIFT S_VANCH S_VST S_X193 <<<"$(sed -nE 's/^.*｜面树 ([0-9]+) 件（尺=find \*\.cj\|wc -l）起点后漂动 ([0-9]+) 件、指纹盘锚 ([0-9]+) 件 cmp=(SAME|新建固化)、批 190 两侧交叉 cmp=(SAME|DIFF)｜.*/\1 \2 \3 \4 \5/p' <<<"$OKLINE" | tail -1)"
for v in S_VF S_VDRIFT S_VANCH; do chknum "$v" "${!v}"; done
case "${S_VST:-}" in SAME|新建固化) : ;; *) die "step194 判定行的面树指纹状态=[$S_VST]（须 SAME|新建固化，出处 step194.sh:433 模板）⇒ 实印形变了（坑 646）";; esac
case "${S_X193:-}" in SAME|DIFF) : ;; *) die "step194 判定行的批 190 两侧交叉状态词=[$S_X193]（须 SAME|DIFF，出处 step194.sh:433）⇒ 抽取错位（坑 646）";; esac
# step194 判定行该段实印为「order191 ${ON} 臂 ${ON}/${OP}/${OF} 牙串 ${TEN} 条 $TE_SHA」⇒ 六捕获六 read
read -r S_ONT S_ON S_ONP S_OF S_TEN S_TSHA <<<"$(sed -nE 's/^.*｜order191 ([0-9]+) 臂 ([0-9]+)\/([0-9]+)\/([0-9]+) 牙串 ([0-9]+) 条 ([0-9a-f]{12})｜.*/\1 \2 \3 \4 \5 \6/p' <<<"$OKLINE" | tail -1)"
for v in S_ONT S_ON S_ONP S_OF S_TEN; do chknum "$v" "${!v}"; done
[ "$((S_ONP + S_OF))" = "$S_ON" ] || die "step194 判定行 order191 段自相矛盾：通过 $S_ONP + 失败 $S_OF ≠ 臂数 $S_ON（尺名：整行锚定六捕获；step194.sh:455-457 的教训——第一、二个数同插值是恒真闸，改抓真不变量）"
[ ${#S_TSHA} = 12 ] || die "step194 判定行的牙串 sha=[$S_TSHA] 非 12hex（坑 646）"
read -r S_NOK4 S_NPAIR4 S_NARMT S_NCARMS <<<"$(sed -nE 's/^.*｜取证件同字节 ([0-9]+)\/([0-9]+) \+ nc194 臂 ([0-9]+)\/([0-9]+)｜.*/\1 \2 \3 \4/p' <<<"$OKLINE" | tail -1)"
for v in S_NOK4 S_NPAIR4 S_NARMT S_NCARMS; do chknum "$v" "${!v}"; done
[ "$S_NOK4" = "$S_NPAIR4" ] || die "step194 判定行取证件同字节 $S_NOK4/$S_NPAIR4 不全（出处 step194.sh:299-300 的 PAIRS 循环：同字节枚数须==配对枚数才走得到 OK 行）⇒ 该段是假话（坑 662）"
[ "$S_NARMT" = "$S_NCARMS" ] || die "step194 判定行自己说 nc194 臂痕 $S_NARMT ≠ 驱动 $S_NCARMS 却记 OK ⇒ 假话（坑 662，step194.sh:458 同闸）"
read -r S_Q0 S_Q1 S_QL0 S_QL1 S_QDP S_QDW <<<"$(sed -nE 's/^.*｜nc194 越界 ([0-9]+)→([0-9]+) 条\/([0-9]+)→([0-9]+) 行 R2 \+([0-9]+) 对\/\+([0-9]+) 边｜.*/\1 \2 \3 \4 \5 \6/p' <<<"$OKLINE" | tail -1)"
for v in S_Q0 S_Q1 S_QL0 S_QL1 S_QDP S_QDW; do chknum "$v" "${!v}"; done
{ [ "$S_Q0" = "$BV0" ] && [ "$S_Q1" = "$BV1" ] && [ "$S_QL0" = "$LI0" ] && [ "$S_QL1" = "$LI1" ] \
  && [ "$S_QDP" = "$R2P" ] && [ "$S_QDW" = "$R2W" ]; } \
  || die "nc194 段现取 $S_Q0→$S_Q1 条/$S_QL0→$S_QL1 行、R2 +$S_QDP 对/+$S_QDW 边 ≠ 工单锚 $BV0→$BV1/$LI0→$LI1/+$R2P/+$R2W（出处 step194.sh:89-91 + stage/BOUND-194.md §4/§5）⇒ 裁决票数字作废，先对账（主仓 $BV0 条、副本 $BV1 条两把尺不许混）"
[ "$S_Q1" -lt "$S_Q0" ] || die "step194 判定行越界没降（$S_Q0→$S_Q1）却记 OK ⇒ 假话（坑 662，step194.sh:341 同闸）"
read -r S_PASS S_BASE S_PLUS <<<"$(sed -nE 's/^.*｜全量三轮 pass=([0-9]+)\/轮 fail=0（基数现取 ([0-9]+)\+净增 ([0-9]+)）$/\1 \2 \3/p' <<<"$OKLINE" | tail -1)"
for v in S_PASS S_BASE S_PLUS; do chknum "$v" "${!v}"; done
[ "$S_PASS" = "$EXPECT_FULL" ] || die "step194 判定行 pass=$S_PASS ≠ 期望常量 $EXPECT_FULL（AGENTS 批 188 起基线）⇒ 先对账再收盘"
[ "$S_PLUS" = 0 ] || die "step194 自报净增 $S_PLUS ≠ 0 ⇒「批 191 面零增减」定性在入树腿里就不是 0，本腿不适用"
[ "$S_LOCK" = "$WANT_LOCK" ] && [ "$S_TLOCK" = "$WANT_TLOCK" ] && [ "$S_LD" = "$WANT_LD" ] \
  || die "step194 判定行三账 $S_LOCK/$S_TLOCK/$S_LD ≠ 锚 $WANT_LOCK/$WANT_TLOCK/$WANT_LD ⇒ 它那腿量的不是这棵树的账"
# NC 旧三腿前置（close193 §0 沿用：日志在盘、OK、新于基线；批 188/189 的跨批证据，只引串不引时刻）
for pair in "nc188:NC188" "nc190:NC190" "nc191:NC191"; do
  lg=${pair%%:*}; tag=${pair##*:}
  [ -s "$O/$lg.log" ] || die "缺 $O/$lg.log 或零字节（坑 536）"
  grep -q "^$tag: OK" "$O/$lg.log" || die "$lg.log 无 $tag: OK 判定行"
  [ "$O/$lg.log" -nt "$O/baseline.json" ] || die "$lg.log 不比 baseline.json 新 ⇒ 读的是旧基线的绿（本批未重采基线，批 189 的绿必须仍晚于它）"
done
# nc194 在本批证据件的前置（正式判读在 §3；这里只钉"在盘"，否则判定行的 nc194 段是假引用，坑 536）
[ -s "$O/nc194.log" ] || die "读不到 $O/nc194.log 或零字节（坑 536）⇒ step194 判定行引用了不存在的痕，本腿无从复核"
say "  链前置：STEP194: OK 恰 1 行（rid=$RID，无行首 SELFTEST）；判定行 9 段九组字段整行锚定抽取全中（段数尺 awk -F'｜' NF=9，出处 step194.sh:429）；三账/基数/净增/越界两读/R2 增量与锚同值；NC188/190/191 三 OK 且新于基线、nc194.log 在盘（尺名：grep -cE 行首锚现取）"

# ============================================================================
say "== 1) 改动集双尺（B3：批 191 = 取证批不入树，改动全落 tools/refactor-gate/）=="
git -C "$K" rev-parse --verify HEAD >/dev/null 2>&1 || die "$K 里 git 读不到 HEAD ⇒ 改动集尺是空转的（坑 588）"
git -C "$K" cat-file -e "${BASE}^{commit}" 2>/dev/null || die "改动集起点 $BASE 在仓内不可达（实测 rc=$?）⇒ diff 尺空转（坑 646：先怀疑尺）"
HEAD7=$(git -C "$K" rev-parse --short=7 HEAD)
# 改动集尺与 step194.sh:127-129 **同一把**（git diff BASE..HEAD ∪ status --porcelain，去重）：
#   本腿若只取 git diff 那一半，在未提交状态下实测 0 件——盘上十件全是未跟踪（现取），等值式会
#   先在这里 die 而红因是尺不同源（坑 646"先怀疑尺"）。
CHGLIST=$( { git -C "$K" diff --name-only "${BASE}"..HEAD
             git -C "$K" status --porcelain | sed -E 's/^.{3}//; s/.* -> //'
           } | sed '/^$/d' | sort -u )
NQ=$(printf '%s\n' "$CHGLIST" | grep -c .)   # 件数实测计数（坑 648①）
[ "$NQ" -gt 0 ] || die "改动集实测 $NQ 件（尺名：diff ∪ status 去重行数）⇒ 要么批 191 没落盘，要么两半都空转（坑 646），本腿没有验收对象"
N_SRCV=$(printf '%s\n' "$CHGLIST" | grep -cE '^(src|verify)/'); N_OUT=$((NQ - N_SRCV - $(printf '%s\n' "$CHGLIST" | grep -cE '^tools/refactor-gate/')))
[ "$N_SRCV" = 0 ] || { printf '%s\n' "$CHGLIST" | grep -E '^(src|verify)/' | sed 's/^/    /' | tee -a "$LOG"; die "改动集出现 src//verify/ 前缀 $N_SRCV 件（尺名：过滤后行数）⇒「取证批不入树」前提塌了"; }
[ "$N_OUT" = 0 ] || { printf '%s\n' "$CHGLIST" | grep -vE '^(tools/refactor-gate/|src/|verify/)' | sed 's/^/    /' | tee -a "$LOG"; die "改动集有 $N_OUT 件（尺名：NQ−src/verify−tools 三段差）不在 tools/refactor-gate/ 下 ⇒ 归因链断"; }
# ---- 跨腿改动集对照：**名称级带出处归因放行**（坑 637），不用硬等值、也不用提交界 ----
# 为什么不能等值（批 191 实形）：记录件要逐字引用**本轮** g0 的 round 行（TODO-T1 严格腿）、
#   链件套 step194/close194/art194 也只在跑完 step194 之后才落盘 ⇒ 收盘态必然比 step194 那一轮
#   多出收盘期件。硬等值会逼出死循环：补记录件 ⇒ 改动集 +1 而 step194 判定行仍是旧数 ⇒ 永红。
# 为什么**不能用 git diff $BASE..$S_HEAD**（close193 的老尺形，本批实测作废）：step194 是在
#   HEAD==BASE=$BASE 上起跑的（改动全未提交），git diff 两段都得空集 ⇒ NA=0≠自报 $S_NCHG，
#   红因是尺子选错而不是起点漂（坑 646）。本批改拿 step194 **自己点名的件名**当对照侧。
# 放行三条件同时成立才计放行，缺一即红：
#   ① step194 那轮的件名由它日志 §0 的四空格缩进行整行锚定抽出，枚数须与判定行自报数相等；
#   ② 收盘轮现取集里"不在 step194 名单上"的净新增件**全部**落在 tools/refactor-gate/ 下并逐条点名；
#   ③ 净额恒等式 |收盘现取| == |step194 名单| + |净新增|，且 step194 那轮的件一条都没被撤掉
#      （comm -23 差集须空，坑 660：两输入流一律进程替换 + 现取退出码 + 非空断言）。
S_LIST=$(awk '/^== 0\) 改动集/{f=1; next} f && /^== /{f=0} f' "$SL" \
         | sed -nE 's|^    (tools/refactor-gate/.*)$|\1|p' | sort -u)
NS=$(printf '%s\n' "$S_LIST" | grep -c .)
[ "$NS" -gt 0 ] || die "从 step194.log §0 抽不出改动件点名（实测 $NS 条；尺名：§0 节内切片 + 四空格整行锚定）⇒ 抽取式与实印不同源，跨腿对照作废（坑 646/653）"
[ "$NS" = "$S_NCHG" ] || die "step194.log §0 点名 $NS 件 ≠ 它判定行自报 $S_NCHG 件（尺名：§0 切片行数 vs 判定行整行锚定抽取）⇒ 它自己两把尺不打架才怪（坑 646）"
# HEAD 账行只作**账**不作尺（尺形作废见上）：锚 = step194.sh:126 实印形
#   「  HEAD=<7hex> 起点=7c738d8（批 190 收盘提交）」——注意是"收盘提交"，写"预备提交"抽取必空
S_HEAD=$(sed -nE 's/^  HEAD=([0-9a-f]{7,40}) 起点='"$BASE"'（批 190 收盘提交）$/\1/p' "$SL" | tail -1)
[ -n "$S_HEAD" ] || die "从 step194.log 抽不出它那一轮的 HEAD（实印形「  HEAD=<7hex> 起点=$BASE（批 190 收盘提交）」，尺名：整行锚定 sed）⇒ 两腿同线这条没有基准（坑 646/653）"
git -C "$K" merge-base --is-ancestor "$S_HEAD" HEAD 2>/dev/null \
  || die "step194 的 HEAD $S_HEAD 不是当前 HEAD $HEAD7 的祖先（实测 rc=$?）⇒ 两腿不在同一条提交线上（坑 631）"
NEWONLY=$(comm -13 <(printf '%s\n' "$S_LIST") <(printf '%s\n' "$CHGLIST")); rcN=$?
[ "$rcN" = 0 ] || die "comm 净额尺退出码 $rcN ⇒ 输入流没接上，这条恒等式空转（坑 638/660）"
NNEWONLY=$(printf '%s\n' "$NEWONLY" | grep -c .)
NNEW_OUTER=$(printf '%s\n' "$NEWONLY" | grep -vE '^tools/refactor-gate/' | grep -c .)
[ "$NNEW_OUTER" = 0 ] || die "收盘期净新增 $NNEW_OUTER 件（尺名：comm -13 输出过滤计数）不在 tools/refactor-gate/ 下 ⇒「取证批不入树」定性被收盘期改动破坏，不许放行"
if [ "$NNEWONLY" -gt 0 ]; then printf '%s\n' "$NEWONLY" | sed 's/^/    收盘期净新增: /' | tee -a "$LOG"; fi
[ "$NQ" = "$((NS + NNEWONLY))" ] || die "改动集两尺不自洽：现取 $NQ ≠ step194 名单 $NS + 收盘期净新增 $NNEWONLY（尺名：同一把 union 尺的行数 + comm -13 净额行数）⇒ 起点漂了或有件被回滚（坑 499/631）"
# 等式在算完处**冻结成常量串**：JLINE 到文件末尾才插值，跨节同名变量会把判定行改成假话
#   （坑 662 批 190 实测：§11 用 NA 数工件枚数 ⇒ 判定行印成「净额恒等式 2+3==11」，
#    而 §1 的校验当时是 8+3==11 真绿的；本件 §11 改用 ART_ 前缀变量并在末尾反抽）
IDENT="净额恒等式 $NS+$NNEWONLY==$NQ"
# 差集必须用**进程替换**取两个输入流：两个 here-string 都指向 stdin，只有最后一个生效
#   ⇒ comm 报 missing operand、输出空 ⇒ 这条"没被撤件"判据静默恒绿（批 190 干跑实测，坑 660）。
LOST=$(comm -23 <(printf '%s\n' "$S_LIST") <(printf '%s\n' "$CHGLIST")); rcC=$?
[ "$rcC" = 0 ] || die "comm 差集尺本身退出码 $rcC（尺名：$?）⇒ 输入流没接上，这条判据是空转的（坑 638）"
[ -n "$S_LIST" ] || die "step194 名单为空却前面算出 NS=$NS 件 ⇒ 两把尺不同源（坑 646）"
NLOST=$(printf '%s\n' "$LOST" | grep -c .)
if [ "$NLOST" -gt 0 ]; then printf '%s\n' "$LOST" | sed 's/^/    被撤掉: /' | tee -a "$LOG"; fi
[ "$NLOST" = 0 ] || die "step194 轮在册而收盘轮不在的件 $NLOST 条（尺名：comm -23 差集行数）⇒ 收盘期把入树腿的件撤掉了（坑 499）"
printf '%s\n' "$CHGLIST" | sed 's/^/    /' | tee -a "$LOG"
# 注入痕探针（B3：串集换成本批四串——mihomo.common.tag=move_tag194.py 的目标包名、
#   nosuch194=nc194 A_blank 假想 import、tagmove194=副本树目录名、MOVE_TAG194_INTREE=step194 注入臂开关。
#   实测只改 $TAGCOPY 副本树与 work194/ 沙箱 ⇒ 本探针语义 = "反证臂写穿真树"哨兵，与批 190 同）。
# 加**逐串落点自证**（坑 638/653）：0 命中型探针若串本身已经烂在链件里，"真树 0 命中"就是假白名单
#   ⇒ 同一串集必须在**仓内链件目录 $GG**（产生这些串的源头，比台架日志更硬）命中 >0 件，逐条点名。
#   现盘实测 $GG 侧 4/2/3/2 件、台架 $G 侧 74/5/151/6 件（台架数含日志痕，只回显不作尺）。
TOKENS='mihomo.common.tag|nosuch194|tagmove194|MOVE_TAG194_INTREE'
nMark=0; nTokBad=0; tokAcc=""
IFS='|' read -ra TARR <<<"$TOKENS"
for t in "${TARR[@]}"; do
  nt=$(grep -rlF -- "$t" "$GG" 2>/dev/null | wc -l)          # 落点尺：仓内链件
  ng=$(grep -rlF -- "$t" "$G" 2>/dev/null | wc -l)           # 旁证尺：台架（只回显）
  nm=$(grep -rlF -- "$t" "$K/src" "$S" 2>/dev/null | wc -l) # 判据尺：产品树 + 面树
  [ "$nt" -gt 0 ] || { say "  FATAL 注入痕串「$t」在仓内链件里命中 $nt 件（尺名：grep -rlF $GG 行数）⇒ 探针没有落点，真树的 0 命中是假白名单（坑 638）"; nTokBad=$((nTokBad + 1)); }
  [ "$nm" = 0 ] || { say "  FATAL 串「$t」在真树/面树命中 $nm 文件（尺名：grep -rlF 行数）⇒ 反证臂写穿了真树（坑 489/620）"; nMark=$((nMark + nm)); }
  tokAcc="$tokAcc $t:仓内$nt/台架$ng/真树$nm"
done
[ "$nTokBad" = 0 ] || die "注入痕探针的串有 $nTokBad/$(( ${#TARR[@]} )) 条在台架侧无落点（尺名：上面循环实测计数）⇒ 本尺空转（坑 638）"
[ "$nMark" = 0 ] || die "产品树/面树累计注入痕 $nMark 处（尺名：逐串 grep -rlF 相加）⇒ 取证批若有注入痕即假零"
say "  改动集 $NQ 件（尺名：git diff ${BASE}..HEAD ∪ git status --porcelain 去重行数）全落 tools/refactor-gate/；跨腿归因：step194 轮点名 $NS 件==它自报 $S_NCHG 件（它的 HEAD=$S_HEAD 经 merge-base 验为当前 $HEAD7 祖先）、收盘期净新增 $NNEWONLY 件（界外 $NNEW_OUTER）、撤掉 $NLOST 件、$IDENT；src//verify/ 前缀 $N_SRCV 件、界外 $N_OUT 件、注入痕 $nMark 件（判据皆须 0）；串账 台架命中/真树命中：${tokAcc# }"

# ============================================================================
say "== 2) 数据面三账 + tunnel 锚点 + Tag 未真搬现证（B4）=="
# 为什么本批保留这一节：AGENTS 教训——"树指纹盘必须覆盖本批全部改动件，否则'起点未漂'对没登记的件
#   恒真 = 假白名单"。tree192.manifest 只登 28 件 src/verify 侧；批 191 真正动过的是上面现取的
#   $NQ 件台架/记录件 ⇒ 对每一件做 git show HEAD:<path> ↔ 盘上文件 的 sha256 逐条对拍。
NHIT=0; NMIS=0
while IFS= read -r f; do
  [ -n "$f" ] || continue
  hs=$(head_sha256 "$f")
  [ ${#hs} = 64 ] || { say "  FATAL $f 的 HEAD blob 取不到（实测 sha 长度 ${#hs}）"; NMIS=$((NMIS + 1)); continue; }
  [ -s "$K/$f" ] || { say "  FATAL $f 在 HEAD 有 blob 但盘上缺件/零字节（坑 536）"; NMIS=$((NMIS + 1)); continue; }
  ds=$(sha256sum "$K/$f" | cut -d' ' -f1)
  if [ "$hs" = "$ds" ]; then
    NHIT=$((NHIT + 1))
  else
    NMIS=$((NMIS + 1))
    say "  FATAL $f 盘上 ${ds:0:12}… ≠ HEAD ${hs:0:12}… ⇒ 工作区未提交态≠提交态，收盘态不可复现（坑 631）"
  fi
done <<<"$CHGLIST"
[ "$NMIS" = 0 ] || die "盘上==HEAD 对拍失败 $NMIS 件（尺名：上面循环实测计数；通过 $NHIT/$NQ）"
[ "$NHIT" = "$NQ" ] || die "盘上==HEAD 命中 $NHIT ≠ 改动集实测 $NQ 件（尺名：git show↔sha256sum 逐件）⇒ 计数没闭合（坑 648）"
WT=$(git -C "$K" status --porcelain)
if [ -n "$WT" ]; then
  NWT=$(printf '%s\n' "$WT" | grep -c .)
  printf '%s\n' "$WT" | sed 's/^/    未提交: /' | tee -a "$LOG"
  die "工作区存在未提交改动 $NWT 条（尺名：git status --porcelain 行数，逐条已点名）⇒ 批 191 主张收盘态==提交态，破了"
else
  NWT=0
fi
# 三账树侧现取（尺同 step194.sh:140-147，收盘态再量一遍，防 step194 之后树又被动）
TUN=$K/$SRC174
[ -s "$TUN" ] || die "读不到 $TUN（坑 536）⇒ 三账没有被测对象"
TLINES_GOT=$(lines_of "$TUN"); TSHA_GOT=$(sha12_of "$TUN")
[ "$TLINES_GOT" = "$WANT_TLINES" ] || die "tunnel.cj 行数现取 $TLINES_GOT（尺名：wc -l）≠ 锚 $WANT_TLINES（AGENTS 批 189 收盘锚）⇒ 取证批的 src 动了"
[ "$TSHA_GOT" = "$WANT_TLSHA" ] || die "tunnel.cj sha256-12 现取 $TSHA_GOT（尺名：sha256sum|cut -c1-12，坑 655）≠ 锚 $WANT_TLSHA ⇒ src 漂了"
LOCK_GOT=$(grep -rn --include='*.cj' -o '\.lock()' "$K/src" | wc -l)
TLOCK_GOT=$(grep -o '\.lock()' "$TUN" | wc -l)
[ "$LOCK_GOT" = "$WANT_LOCK" ] || die "lock_total 现取 $LOCK_GOT（尺名：grep -rn --include=*.cj -o '.lock()' 于 src）≠ 锚 $WANT_LOCK"
[ "$TLOCK_GOT" = "$WANT_TLOCK" ] || die "tunnel.cj .lock() 现取 $TLOCK_GOT ≠ 锚 $WANT_TLOCK"
{ [ "$LOCK_GOT" = "$S_LOCK" ] && [ "$TLOCK_GOT" = "$S_TLOCK" ]; } \
  || die "收盘现取锁账 $LOCK_GOT/$TLOCK_GOT ≠ step194 判定行抽取 $S_LOCK/$S_TLOCK ⇒ 两腿间树被动（坑 631）"
# 发布点账（B4：行级/出现计数沿用 close193 同尺；行号表是本批新增的第二把尺——
#   行级计数相等而行号漂 ⇒ 有行被增删，正是 #174 快照结构要防的形。行号表锚 WANT_PUBLINES
#   出处 = 批 191 现扫（AGENTS 批 189 段旧表 752,816,846,951,1318,1329 已失效，坑 651）；
#   grep 字面取 order191.sh:81 的同一把尺（行首锚 + snap 收尾锚），两把尺同源不同断言）
pub_lh=$(grep -c '^[[:space:]]*publishSnapshot(snap)$' "$TUN")
pub_oc=$(grep -o 'publishSnapshot' "$TUN" | wc -l)
{ [ "$pub_lh" = "$WANT_NPUB" ] && [ "$pub_oc" = "$((WANT_NPUB + 2))" ]; } \
  || die "发布点账漂了：行级 $pub_lh(须$WANT_NPUB)/出现 $pub_oc(须$((WANT_NPUB + 2))：定义+注释各一)（尺名：grep -c 锚串/grep -o|wc -l 现取）"
PUBLINES=$(grep -n '^[[:space:]]*publishSnapshot(snap)$' "$TUN" | cut -d: -f1 | paste -sd, -)
[ "$PUBLINES" = "$WANT_PUBLINES" ] || die "发布点行号表现扫 [$PUBLINES] ≠ 本批锚 [$WANT_PUBLINES]（尺名：grep -n 同 order191.sh:81 字面 + cut/paste 拼串）⇒ 行级计数虽可能同，行被增删/搬移（坑 651 换批复核）"
# Tag 未真搬现证腿（B4，坑 638：0 命中探针必须配正向落点——副本树里该件在 ⇒ 尺抓得到，主仓 0 才不是空转）
[ ! -e "$K/src/common/tag" ] || { printf '%s\n' "$(ls "$K/src/common/tag" | head -5)" | sed 's/^/    /' | tee -a "$LOG"; die "主仓 src/common/tag 目录存在 ⇒ Tag 已被物理搬进入树（红线② R2 双红未裁决，取证批不许动树）"; }
[ ! -e "$K/src/common/tag/tag.cj" ] || die "主仓 src/common/tag/tag.cj 在盘 ⇒ 「Tag 未搬」定性破（尺名：[ -e ] 现取）"
[ -s "$TAGCOPY/src/common/tag/tag.cj" ] || die "副本树 $TAGCOPY/src/common/tag/tag.cj 缺/零字节 ⇒「主仓 0 命中」的探针没有落点，本尺是假白名单（坑 638；该件是 nc194 G1 臂的搬移现形，出处 记录件 §二）"
TAGREF=$(git -C "$K" grep -l 'common\.tag' -- src 2>/dev/null | wc -l)   # 只回显：#71 主张引用一律走 common/mihomo 门面
say "  Tag 腿现取：主仓 src/common/tag [ -e ]=不存在（未物理搬移）、$TAGCOPY/src/common/tag/tag.cj 在盘（正向落点：若搬进过树本尺抓得到，坑 638）；主仓 src 含 common.tag 字面的文件 $TAGREF 件（尺名：git grep -l | wc -l，只回显——裁决待业主，本批不并账）"
# S_lockdial：facts.192.ld.json × baseline.json 两路交叉（step194.sh:150-171 同尺；本批 src 零字节
#   ⇒ 该现采件仍适用，但必须先证"件与树同批"，坑 631）
FACTS192=$O/facts.192.ld.json
[ -s "$FACTS192" ] || die "读不到 $FACTS192（坑 536）⇒ lockdial 读数没有出处，不许记成 0"
[ -s "$O/baseline.json" ] || die "读不到 $O/baseline.json（坑 536）⇒ 第二路读数断了"
[ "$FACTS192" -nt "$TUN" ] || die "facts.192.ld.json 不比 tunnel.cj 新 ⇒ 采集件与现树不同批（坑 631）"
LD_GOT=$(run "cd $G && python3 - $FACTS192 $O/baseline.json $WANT_LD $LOCK_GOT $WANT_LOCK <<'PY'
import json, sys
f = json.load(open(sys.argv[1], encoding=\"utf-8\"))
b = json.load(open(sys.argv[2], encoding=\"utf-8\"))
want_ld, want_lock = int(sys.argv[3]), int(sys.argv[4])
for src, d in ((\"facts\", f), (\"baseline\", b)):
    assert \"lockdial_total\" in d and \"lockdial_sites\" in d, f\"{src} 缺 lockdial 键 ⇒ 不是 50 键口径的采集件\"
assert f[\"lockdial_total\"] == b[\"lockdial_total\"] == want_ld, f\"lockdial_total 两路 facts={f['lockdial_total']} baseline={b['lockdial_total']} ≠ {want_ld}\"
assert f[\"lockdial_sites\"] == [] and b[\"lockdial_sites\"] == [], f\"站点账非空 facts={f['lockdial_sites']} baseline={b['lockdial_sites']} ⇒ 批 187 归零的账被改动（新增即红）\"
assert f[\"lock_total\"] == b[\"lock_total\"] == want_lock, f\"lock_total 三向不等 树侧={want_lock} facts={f['lock_total']} baseline={b['lock_total']}\"
print(f[\"lockdial_total\"])
PY") \
  || die "lockdial/lock_total 两路现取交叉不过（断言原文见上一条 stderr；坑 654：die 消息须带实测值——上面 python 断言已带）"
[ "${LD_GOT:-NONE}" = "$WANT_LD" ] || die "lockdial 现取[$LD_GOT] ≠ 锚 $WANT_LD（S_lockdial 基线 0，新增即红）"
[ "${LD_GOT:-NONE}" = "$S_LD" ] || die "收盘 lockdial $LD_GOT ≠ step194 抽取 $S_LD ⇒ 两腿读数不同批"
say "  盘上==HEAD：$NHIT/$NQ 件逐条 sha256 对拍全中（尺名：git show HEAD:path ↔ sha256sum 实测计数）；未提交改动现取 0 条（尺名：git status --porcelain 行数）"
say "  三账/tunnel 锚收盘现取（尺名同各步文案）：tunnel ${TLINES_GOT}行/$TSHA_GOT｜lock $LOCK_GOT/$TLOCK_GOT/$LD_GOT｜发布点 行级$pub_lh/出现$pub_oc/行号表[$PUBLINES]==锚｜全部==AGENTS 批 189 锚==step194 判定行抽取"

# ============================================================================
say "== 3) NC 读数复查 + 本批取证腿 nc194 六臂（B5：mb193/teeth193 段整体删除，本批无该两件）=="
for lg in nc191 nc190 nc188; do
  NL=$O/$lg.log
  [ -s "$NL" ] || die "缺 $NL（坑 536）⇒ 反向对照没在盘，绿不带牙（坑 489）"
  line=$(grep -aE "^臂数 [0-9]+ 通过 [0-9]+ 失败 [0-9]+" "$NL" | tail -1)
  read -r N P Fz <<<"$(sed -E 's/^臂数 ([0-9]+) 通过 ([0-9]+) 失败 ([0-9]+).*/\1 \2 \3/' <<<"$line")"
  chknum "nc$lg.N" "${N:-}"; chknum "nc$lg.P" "${P:-}"; chknum "nc$lg.F" "${Fz:-}"
  nOK=$(grep -acE '^\[OK ' "$NL"); nBAD=$(grep -acE '^\[BAD' "$NL")
  { [ "$N" -gt 0 ] && [ "$P" = "$N" ] && [ "$Fz" = 0 ] && [ "$nOK" = "$N" ] && [ "$nBAD" = 0 ]; } \
    || die "$lg.log 臂账 [$line] 与行数实测不自洽（OK行=$nOK BAD行=$nBAD 现计，须 OK=臂数、BAD=0）"
  grep -qaF "恒等式 pass+fail==$N: True" "$NL" || die "$lg.log 缺恒等式实印（臂数 $N 的账没自证）"
  grep -qaF "GUARD" "$NL" || die "$lg.log 没跑采集件同批闸（坑 611/631）⇒ 臂账可能读的是旧树"
  say "  $lg 臂账 [$line] 自洽（OK $nOK / BAD $nBAD 现计；出处：批 189 腿日志，本批未重跑——取证批的 NC 旧绿仍归批 189，只引串不引时刻，坑 651）"
done
TE91=$O/nc191.teeth.txt
[ -s "$TE91" ] || die "缺牙串清单 $TE91 ⇒ NC191 判据不在盘就不算闭合（坑 611）"
N191=$(sed -nE 's/^臂数 ([0-9]+) .*/\1/p' <(grep -aE '^臂数 [0-9]+ 通过 [0-9]+ 失败 [0-9]+' "$O/nc191.log" | tail -1) | head -1)
chknum N191 "$N191"
nt91=$(grep -c . "$TE91")
[ "$nt91" -ge "$N191" ] || die "nc191 牙串 $nt91 条（尺名：grep -c .）< 臂数 $N191 ⇒ 有臂没留观测串"
bad3=0
while IFS= read -r probe; do
  [ -n "$probe" ] || continue
  grep -qaF "$probe" "$O/nc191.log" || { say "  FATAL nc191.log 缺关键串「$probe」"; bad3=1; }
done < "$TE91"
[ "$bad3" = 0 ] || die "NC191 牙串未在盘上逐字命中 ⇒ 实际输出与验收记录不符"
# ---- nc194 六臂取证腿（本批新证据；正式判读在 step194 §3，这里是收盘侧独立复读，两腿各拿一把尺）----
NL4=$O/nc194.log
[ -s "$NL4" ] || die "缺 $NL4 或零字节（坑 536）⇒ 本批取证腿不在盘，绿不带牙（坑 489）"
nLand4=$(grep -cE '^\[NC194\] 落点 ' "$NL4"); chknum nLand4 "$nLand4"
[ "$nLand4" = 1 ] || die "nc194.log 落点行实测 $nLand4 行（尺名：grep -cE 行首锚，须恰 1）⇒ 日志被复跑拼接（坑 648）"
L0V=$(sed -nE 's/^\[NC194\] 落点 O=([^ ]+) .*/\1/p' "$NL4" | head -1)
[ "$L0V" = "$O" ] || die "nc194.log 落点 O=[$L0V] ≠ 本腿产物目录 $O（坑 656：沙箱痕不作正式证据；串形出处 nc194.log:1 实印）⇒ 判的不是这批的痕"
nSkip4=$(grep -cE '^\[NC194\].*SKIP' "$NL4")
[ "$nSkip4" = 0 ] || die "nc194.log 含 SKIP 痕 $nSkip4 行（尺名：grep -cE 行首锚）⇒ 有臂没真跑，OK 行不许采信"
NC_OK=$(grep -aE '^\[NC194\] NC194: OK' "$NL4" | tail -1)
NC_NOK=$(grep -cE '^\[NC194\] NC194: OK' "$NL4"); chknum NC_NOK "$NC_NOK"
[ "$NC_NOK" = 1 ] || die "nc194.log 判定行实测 $NC_NOK 行（尺名：grep -cE 行首锚 ^\\[NC194\\] NC194: OK，须恰 1）⇒ 复跑污染或截半（坑 648）"
NC_NV=$(sed -nE 's/^\[NC194\] NC194: OK 臂数 ([0-9]+)（.*/\1/p' "$NL4" | tail -1); chknum NC_NV "$NC_NV"
NC_ARMSTR=$(sed -nE 's/^\[NC194\] NC194: OK 臂数 [0-9]+（ (.*)）｜.*/\1/p' "$NL4" | tail -1)
[ "$NC_ARMSTR" = "$NC194_ARMS" ] || die "nc194 判定行臂名实测[$NC_ARMSTR] ≠ 点名[$NC194_ARMS]（尺名：整行锚定捕获；出处 nc194.sh:279 ARMS 现取）⇒ 臂集变了没走批次"
NC_TRACE=$(grep -cE '^\[NC194\] A_[a-z]+ ⇒' "$NL4"); chknum NC_TRACE "$NC_TRACE"
[ -s "$GG/nc194.sh" ] || die "缺仓内件 $GG/nc194.sh（坑 536）⇒ 驱动侧读数断了（台架回灌前 $SD 没有该件，§12 单侧点名同口径）"
NC_ARMS_DRV=$(sed -n 's/^ARMS="\(.*\)"/\1/p' "$GG/nc194.sh" | head -1)
[ -n "$NC_ARMS_DRV" ] || die "从 $GG/nc194.sh 数不出 ARMS（抽取式失效，坑 646；先怀疑尺）"
NC_DRV=$(tr ' ' '\n' <<<"$NC_ARMS_DRV" | grep -c .)
[ "$NC_ARMS_DRV" = "$NC194_ARMS" ] || die "驱动臂表实测[$NC_ARMS_DRV] ≠ 点名[$NC194_ARMS]（尺名：sed 抽 ARMS= 行，出处 nc194.sh:279）"
{ [ "$NC_NV" = "$NC194_WANT" ] && [ "$NC_TRACE" = "$NC194_WANT" ] && [ "$NC_DRV" = "$NC194_WANT" ]; } \
  || die "nc194 臂数三路不齐：判定行 $NC_NV / 臂痕 $NC_TRACE / 驱动 $NC_DRV（须各 == $NC194_WANT；尺名：行首锚现取）"
[ "$NC_TRACE" = "$S_NARMT" ] && [ "$NC_DRV" = "$S_NCARMS" ] \
  || die "nc194 收盘现取 $NC_TRACE/$NC_DRV ≠ step194 判定行抽取 $S_NARMT/$S_NCARMS ⇒ 两腿不同轮（坑 499）"
grep -qaE '^\[NC194\] A_mapteeth ⇒ .*红落点守恒 .*unmapped .*坑 663' "$NL4" \
  || die "nc194.log 缺 A_mapteeth 关键串（须同行含「红落点守恒」「unmapped」「坑 663」，尺名：grep -E 整臂锚）⇒ 坑 663 兜底遮账的反证臂没留痕（出处 step194.sh:327 同串）"
[ "$NL4" -nt "$GG/nc194.sh" ] || die "nc194.log 不比仓内 nc194.sh 新 ⇒ 尺子改过没重跑（坑 499；step194.sh:345 同尺）"
say "  NC 三旧腿臂账全自洽（$nt91 条 nc191 牙串逐字命中，尺名：grep -c . 现取）；nc194 六臂三路同（判定 $NC_NV/臂痕 $NC_TRACE/驱动 $NC_DRV == $NC194_WANT，与 step194 抽取 $S_NARMT/$S_NCARMS 互印）、落点 O=[$L0V]==$O、臂名逐字点名、A_mapteeth 含坑 663 串（尺名：行首锚现取）"

# ============================================================================
say "== 4) 顺序哨兵（B6：三锚只引串；出处换批 191 现盘——step194 §2 已消费同一件，本腿独立复读）=="
OL=$O/order191.log
TE=$O/order191.teeth.txt
TEHIST=$REC/order191.teeth.188.txt
TE189=$REC/order191.teeth.189.txt
[ -s "$OL" ] || die "缺 $OL 或零字节（坑 536）⇒「锁内拍快照、出锁后发布」退回纯文字主张"
[ -s "$TE" ] || die "缺牙串清单 $TE ⇒ 顺序牙账断了（坑 536）"
grep -qaF "$S_ARMS" "$OL" || die "order191.log 缺串「$S_ARMS」（出处 = 批 191 现盘 out/order191.log，step194.sh:245 同串；只引串不引时刻，坑 651/656）"
grep -qaF "$S_GUARD" "$OL" || die "order191.log 缺串「$S_GUARD」（同上；串里的 sha/行数/发布点与本腿 §2 现取值同值才算与现树同批——行级 6 与本批行号表 [$PUBLINES] 互印）"
grep -qaF "$S_VERD" "$OL" || die "order191.log 缺判定行前缀串「$S_VERD」⇒ 顺序臂未闭合（坑 489）"
oline=$(grep -aE '^臂数 [0-9]+ 通过 [0-9]+ 失败 [0-9]+$' "$OL" | tail -1)
read -r ON OP OF <<<"$(sed -nE 's/^臂数 ([0-9]+) 通过 ([0-9]+) 失败 ([0-9]+)$/\1 \2 \3/p' <<<"$oline")"
for v in ON OP OF; do chknum "ORDER191.$v" "${!v}"; done
[ "$ON" -gt 0 ] && [ "$OP" = "$ON" ] && [ "$OF" = 0 ] || die "ORDER191 臂账 [$oline] 不自洽（须 通过=臂数、失败=0、臂数>0）"
[ "$ON" = "$ORDER191_N" ] || die "臂账 $ON ≠ 锚 $ORDER191_N（AGENTS 批 189 起九臂）⇒ 驱动增删臂没走批次"
[ "$ON" = "$S_ON" ] || die "现盘臂账 $ON ≠ step194 抽取 $S_ON ⇒ 两腿读的不是同一份 order191.log 轮次"
NDRV=$(drv_arms "$G/order191.sh")
[ "$NDRV" -gt 0 ] || die "从 $G/order191.sh 数不出 ARMS 臂数（驱动形状变了，抽取式失效，坑 646）"
[ "$ON" = "$NDRV" ] || die "ORDER191 臂账 $ON ≠ 台架驱动实测 $NDRV ⇒ 尺子改过没重跑（坑 499）"
[ "$OL" -nt "$G/order191.sh" ] || die "order191.log 不比台架 order191.sh 新 ⇒ 本批守卫序修复件（AGENTS：sha12 0cde158a0221）没被重跑（坑 499）"
[ "$OL" -nt "$G/order191.py" ] || die "order191.log 不比 order191.py 新 ⇒ 尺子改过没重跑（坑 499）"
[ "$OL" -nt "$G/order191.legacy188.py" ] || die "order191.log 不比冻结旧尺新 ⇒ 假绿自证腿可能没跑在重灌后（坑 499）"
# 台架 order191.sh == 仓内（本批 5ebdf95 已登记；close192.sh:303 的旧式 LEG==HEAD:order191.py
#   已随新尺入仓失效，见 A5）
bs=$(sha12_of "$G/order191.sh"); rs191=$(sha12_of "$GG/order191.sh"); hs191=$(head_sha12 tools/refactor-gate/gate/order191.sh)
[ -s "$GG/order191.sh" ] || die "缺仓内件 $GG/order191.sh（坑 536）"
{ [ "$bs" = "$rs191" ] && [ "$bs" = "$hs191" ]; } \
  || die "order191.sh 台架($bs)/仓内($rs191)/HEAD($hs191) 三向不等 ⇒ 跑的不是入仓件（坑 542；AGENTS 批 190 锚 0cde158a0221）"
LEG=$(sha12_of "$G/order191.legacy188.py"); NEW=$(sha12_of "$G/order191.py")
[ "$LEG" != "$NEW" ] || die "冻结旧尺与新尺同值（$NEW）⇒ 假绿自证腿静默恒红（坑 638）"
[ "$NEW" = "$(head_sha12 tools/refactor-gate/gate/order191.py)" ] \
  || die "台架新尺 order191.py($NEW) ≠ HEAD:order191.py ⇒ 尺子改过没入仓（本批入仓态实测两者同 afba6f6d2b93）"
# 牙串账（现取；批 189 立账，本批零追加 ⇒ 对拍不追加）
[ -s "$TEHIST" ] || die "缺批 188 冻结锚 $TEHIST ⇒「旧串逐字不许改」没有对照侧（坑 536）"
OLDN=$(grep -c . "$TEHIST"); ont=$(grep -c . "$TE"); APPEND_N=$((ont - OLDN))
[ "$APPEND_N" = 3 ] || die "牙串 $ont 条 − 冻结锚 $OLDN 条 = $APPEND_N ≠ 3（批 189 追加账，AGENTS：改动即红）"
head -n "$OLDN" "$TE" > "$O/order191.teeth.head.tmp"
cmp -s "$O/order191.teeth.head.tmp" "$TEHIST" \
  || die "前 $OLDN 条与 $TEHIST 不逐字一致 ⇒ 旧牙串文案被改（硬约束：既有串不许动）"
for m in "只存在于块注释" "只存在于行尾注释" "早开早关"; do
  tail -n "$APPEND_N" "$TE" | grep -qxF "$m" || die "追加段缺点名串「$m」（批 189 工单 §5c 三点名）"
done
[ -s "$TE189" ] || die "缺批 189 固化锚 $TE189（AGENTS：批 190 起它是起点盘）⇒ 本批「牙串零漂」没有对照侧"
cmp -s "$TE" "$TE189" || die "现盘牙串与 records/order191.teeth.189.txt 不逐字节同 ⇒ 批 190/191 主张牙串零动，破了"
TE_SHA12=$(sha12_of "$TE")
[ "$TE_SHA12" = "$TEETH_SHA_WANT" ] || die "牙串 sha12=$TE_SHA12 ≠ 锚 $TEETH_SHA_WANT（AGENTS 批 189 收盘）⇒ 台账与盘不同源"
[ "$ont" = "$S_TEN" ] && [ "$TE_SHA12" = "$S_TSHA" ] \
  || die "牙串现取 $ont 条/$TE_SHA12 ≠ step194 抽取 $S_TEN 条/$S_TSHA ⇒ 两腿不同轮"
obad=0
while IFS= read -r probe; do
  [ -n "$probe" ] || continue
  grep -qaF "$probe" "$O"/order191.*.out 2>/dev/null || { say "  FATAL 各臂读数缺串「$probe」"; obad=1; }
done < "$TE"
[ "$obad" = 0 ] || die "顺序牙串未在臂读数逐字命中 ⇒ 该臂实际输出与验收记录不符（坑 638 的落点探针：$TE 本身 $ont 条已在盘，非空转）"
say "  ORDER191 ${ON} 臂全过（臂账自洽==驱动实测 ${NDRV}==锚 ${ORDER191_N}==step194 抽取 ${S_ON}）；三串逐字命中（批 191 现盘出处，坑 651 换批复引）；order191.sh 三向同 $bs；牙串 ${ont} 条（冻结 ${OLDN} + 追加 ${APPEND_N}）sha12=$TE_SHA12==批 189 固化盘==$S_TSHA"

# ============================================================================
say "== 5) 基线方向性（A6：close192.sh:391-436 原口径；本批未重定基线）=="
[ -s "$O/baseline.json.pre191" ] || die "缺 $O/baseline.json.pre191（坑 536）。注意出处（坑 652）：它是**批 188 开工前**的盘，不是批 191 起点；本批只拿它做键序/历史对照"
run "cd $G && python3 gate.py --root $K > $O/facts.close194.json" || die "gate.py 收盘重采失败"
[ -s "$O/facts.close194.json" ] || die "收盘采集件零字节（坑 536）"
python3 - "$O/baseline.json" "$REC/baseline.json" "$O/facts.close194.json" "$K" "$WANT_KEYS" "$BASE" "$NWT" "$BV0" 2>&1 <<'PY' | tee -a "$LOG"
import json, subprocess, sys
b, rec_b, fa = (json.load(open(p, encoding="utf-8")) for p in sys.argv[1:4])
repo, want, base, nwt = sys.argv[4], int(sys.argv[5]), sys.argv[6], int(sys.argv[7])
bv0 = int(sys.argv[8])
assert len(b) == want, f"键数 {len(b)} ≠ {want} ⇒ 基线键数是设计（坑 636），加/删哨兵键须先立批号"
assert list(b) == list(rec_b), "键序与入库件不同 ⇒ 按上一批键序重排再入库（坑 636）"
# head 与 dirty 都是**采集那一刻的环境快照**，不是被审的树的性质：dirty 记"那一刻工作区有无未提交
#   改动"，批 189 入库时链件还没提交 ⇒ True；批 190 收盘时已提交 ⇒ False。把它们算进"必须同值"，
#   这条判据在每个"收盘前已 commit"的批次都假红（本批 §5 干跑实测：['dirty']）。
#   但不许裸豁免：现采 dirty 必须与 §2 的 git status --porcelain 计数互相印证（干净⇔False）。
env_keys = ("head", "dirty")
hand = [k for k in b if k in fa and k not in env_keys and b[k] != fa[k]]
assert not hand, f"基线有 {len(hand)} 个非环境快照键与收盘现采不同值 ⇒ 取证批的树动过或基线是手改的：{hand}"
# B6：boundary_violations 现取必须是**主仓口径 30**——28 是 nc194 tagmove194 副本树
#   （Tag 已搬走）的读数，只许活在取证日志里，绝不允许进基线判据（任务书钉死键口径 + 记录件 §三 三向闭合）
bv = b.get("boundary_violations")
assert isinstance(bv, list), f"基线 boundary_violations 不是列表而是 {type(bv).__name__} ⇒ 50 键口径的账形变了（坑 636）"
assert len(bv) == bv0, f"基线越界条数 {len(bv)} ≠ 主仓锚 {bv0} ⇒ 若读数是 28：那是 Tag 已搬的副本树口径（nc194 的 tagmove194 树），不许写进主仓基线（坑 638：先分清两把尺量的哪棵树）"
assert isinstance(fa.get("boundary_violations"), list) and len(fa["boundary_violations"]) == bv0, f"收盘现采越界条数 {len(fa.get('boundary_violations', []))} ≠ 主仓锚 {bv0}（尺名：facts.close194.json 现取）⇒ 收盘时树已不是主仓 30 条账"
assert fa.get("dirty") is (nwt != 0), f"现采 dirty={fa.get('dirty')!r} 与 §2 未提交条数 {nwt}（应 {nwt != 0!r}）不印证 ⇒ 两把 git 尺有一把坏了（坑 646）"
head = subprocess.run(["git", "-C", repo, "rev-parse", "--short=7", "HEAD"], capture_output=True, text=True).stdout.strip()
anc = subprocess.run(["git", "-C", repo, "merge-base", "--is-ancestor", str(b["head"]), "HEAD"], capture_output=True).returncode
assert anc == 0 or str(b["head"]) == head, f"基线 head={b['head']} 不是 HEAD {head} 的祖先 ⇒ 尺子采自另一棵树（坑 631）"
core = {"lock_total", "lock_files_data", "lock_by_module", "lock_top_files", "mutex_total",
        "hot_locks", "ipc_total", "ipc_sites", "ipc_by_file", "ipc_pattern",
        "ctl_side", "boundary_violations", "xsync_call_total", "eq_ops", "packages",
        "files", "pkg_edges", "pkg_edge_list", "module_edges",
        "lockdial_total", "lockdial_sites", "lockdial_map", "lockdial_by_file", "lockdial_pattern"}
missing = [k for k in core if k not in b]
assert not missing, f"钉死清单里的键不在基线里（尺子没这条账，判据空转，坑 638）：{missing}"
lines = [k for k in b if k in fa and k not in env_keys and b[k] == fa[k]]
print(f"  基线 {want} 键：head={b['head']}（HEAD={head}，祖先校验过，只回显不并账）；dirty 入库={b.get('dirty')!r}→现采={fa.get('dirty')!r}（未提交 {nwt} 条，两路印证过，只回显不并账）；boundary_violations 入库/现采均 {bv0} 条（主仓口径，28 是副本树读数不许入账）；核对 0 键越界 / {len(core)} 个钉死键与收盘现采同值")
assert len(lines) > 0, f"与非 head 现采同值的键实测 {len(lines)} 个 ⇒ 两路采集根本没交集，比对空转（坑 638）"
PY
[ "${PIPESTATUS[0]}" = 0 ] || die "基线方向性不符（取证批任何非 head/dirty 键漂动都是红，含 boundary_violations 须主仓 30）"
# 痕里的键数随 $WANT_KEYS 插值（坑 648①），故这里锚「基线 [0-9]+ 键」而不是写死"50"
PND=$(sed -nE 's/^  基线 [0-9]+ 键：.*；核对 0 键越界 \/ ([0-9]+) 个钉死键与收盘现采同值$/\1/p' "$LOG" | tail -1)
chknum PND "$PND"
[ "$(grep -cE '^  基线 [0-9]+ 键：' "$LOG")" = 1 ] || die "§5 基线判定痕不是恰 1 行（尺名：grep -cE 行首锚，坑 648）"
tail -c 1 "$O/baseline.json" | od -c | head -1 | grep -q '\\n' || die "baseline.json 末尾无换行 ⇒ 写法变了（坑 636）"
python3 - "$O/baseline.json" <<'PY' | tee -a "$LOG"
import json, sys
raw = open(sys.argv[1], encoding="utf-8").read()
d = json.loads(raw)
assert raw == json.dumps(d, indent=2, ensure_ascii=True) + "\n", "写法不是 indent=2+ensure_ascii=True+末尾换行（坑 636）"
print("  baseline 写法自证：round-trip 逐字节相同")
PY
[ "${PIPESTATUS[0]}" = 0 ] || die "基线写法自证不过"
cmp -s "$REC/baseline.json" "$O/baseline.json" \
  || die "records/baseline.json 与 $O/baseline.json 不逐字节相同 ⇒ 台架基线没入库（下批拿旧尺量新树，坑 636）"
say "  基线入库自证：records == out 逐字节（$WANT_KEYS 键）；环境快照键外的越界现取 0（尺名：§5 python 双路比对计数）、$PND 个钉死键与收盘现采同值、boundary_violations 两路均 == 主仓锚 $BV0（副本 28 不许入账）；head/dirty 只回显且 dirty 与 §2 未提交 $NWT 条互印"

# ============================================================================
say "== 6) 面锚点与面树指纹（B7：faces.pre194.txt 起点锚 + 与批 190 侧 faces.pre193.txt 交叉）=="
for ent in "$FACE185|$WANT185|$SHA185" "$FACE189|$WANT189|$SHA189" "$FACE190|$WANT190|$SHA190"; do
  IFS='|' read -r fp want sh <<<"$ent"
  [ -s "$fp" ] || die "面件 $fp 缺/零字节（坑 536）⇒「sha 不换」没有被测对象"
  s=$(sha12_of "$fp")
  [ "$s" = "$sh" ] || die "旧面 $(basename "$fp") sha=$s ≠ 锚 $sh（条数账 $want 在下面分组核）⇒ 取证批主张「未动面一字不换」破了"
done
[ "$S_F185" = "$SHA185" ] && [ "$S_F189" = "$SHA189" ] && [ "$S_F190" = "$SHA190" ] \
  || die "step194 判定行抽取的三面 sha $S_F185/$S_F189/$S_F190 ≠ 锚 $SHA185/$SHA189/$SHA190 ⇒ 执行腿当时就量偏了"
got=$(grep -c 'check("realnest185\.' "$FACE185"); [ "$got" = "$WANT185" ] || die "185A 判据数 $got（尺名：grep -c 前缀锚）≠ $WANT185"
got=$(grep -c 'check("189 ' "$FACE189"); [ "$got" = "$WANT189" ] || die "189A 判据数 $got ≠ $WANT189"
got=$(grep -c 'check("190 ' "$FACE190"); [ "$got" = "$WANT190" ] || die "190A 判据数 $got ≠ $WANT190"
sum=0
for grp in "marshal:17" "rawconfig:2" "premis:7" "provider:11" "chain:3"; do
  g=${grp%%:*}; want=${grp##*:}; got=$(grep -c "check(\"realnest185\.$g\." "$FACE185")
  [ "$got" = "$want" ] || die "185A 组 $g 条数 $got ≠ $want"; sum=$((sum + got))
done
[ "$sum" = "$WANT185" ] || die "185A 分组求和 $sum ≠ $WANT185"
sum=0
for grp in "probe:3" "inside:3" "rematch:4" "reload:3" "rescan:2" "metadata:4" "fail:4" "miss:3"; do
  g=${grp%%:*}; want=${grp##*:}; got=$(grep -c "check(\"189 $g" "$FACE189")
  [ "$got" = "$want" ] || die "189A 组 $g 条数 $got ≠ $want"; sum=$((sum + got))
done
[ "$sum" = "$WANT189" ] || die "189A 分组求和 $sum ≠ $WANT189"
sum=0
for grp in 'empty snapshot:3' \
           'proxies parity|providers parity|listeners parity|rules parity|rule-providers parity|subrules parity:12' \
           'mode parity|dispatcher parity|sniffing parity:4' \
           'publish returns|stale snapshot|fresh snapshot|rules copy|locked getter:5' \
           'snapshot read|lock probe|snapshot parity|window arm:7' 'match :4'; do
  g=${grp%:*}; want=${grp##*:}; got=$(grep -cE "check\(\"190 ($g)[^\"]*\"" "$FACE190")
  [ "$got" = "$want" ] || die "190A 组 [$g] 条数 $got ≠ $want"; sum=$((sum + got))
done
[ "$sum" = "$WANT190" ] || die "190A 六组合计 $sum ≠ $WANT190"
# verify 两件计数算式（close192.sh:478-486 原样：三口径 + 差值=注释行）
rs_lh=$(grep -cE '^[[:space:]]*check\(' "$S/t_ruleset175.cj"); rs_oc=$(grep -o 'check(' "$S/t_ruleset175.cj" | wc -l)
{ [ "$rs_lh" = "$WANT_RSCHK" ] && [ "$rs_oc" = "$WANT_RSCHK" ]; } \
  || die "t_ruleset175 算式 行首$rs_lh/出现$rs_oc ≠ $WANT_RSCHK/$WANT_RSCHK（三口径同值；尺名随文）"
mu_lh=$(grep -cE '^[[:space:]]*check\(' "$S/t_mutex180.cj"); mu_oc=$(grep -o 'check(' "$S/t_mutex180.cj" | wc -l)
mu_cm=$(grep -E '^[[:space:]]*//' "$S/t_mutex180.cj" | grep -o 'check(' | wc -l)
{ [ "$mu_lh" = "$WANT_MUCHK" ] && [ "$mu_oc" = "$((WANT_MUCHK + 1))" ] && [ "$mu_cm" = $((mu_oc - mu_lh)) ]; } \
  || die "t_mutex180 算式不闭合：行首$mu_lh(须$WANT_MUCHK) 出现$mu_oc(须$((WANT_MUCHK + 1))) 注释行内$mu_cm ≠ 差值$((mu_oc - mu_lh))"
# 面树整体：复用 step194 固化的起点锚（出处注（坑 652）：faces.pre194.txt = step194 §1 在"时间尺绿"
#   前提下**本批新建固化**的批 191 开工起点，其固化源是批 190 现盘 faces.step193.now ⇒ 本腿 cmp 的
#   对照侧是**首代**，独立复核要到批 192 有第二代锚才算闭环；与批 190 侧 pre193 交叉是另一把尺）
[ -s "$FACES" ] || die "缺面树起点锚 $FACES（step194 §1 固化）⇒ 面零增减的字节对照侧断了（坑 536/587）"
VTMP=$O/faces.close194.now
: > "$VTMP"
while read -r f; do
  printf '%s  %s\n' "$(sha256sum < "$f" | cut -c1-12)" "$f" >> "$VTMP"
done < <(find "$S" -name '*.cj' | LC_ALL=C sort)
cmp -s "$VTMP" "$FACES" || die "面树现取盘与 $FACES 不逐字节同（实测差异 $(cmp -l "$VTMP" "$FACES" 2>/dev/null | wc -l) 字节 / 现取 $(grep -c . "$VTMP") 件 vs 锚 $(grep -c . "$FACES") 件，尺名：cmp -l / grep -c .）⇒ 三面之外的面动了，PLUS=0 前提塌"
# 与批 190 起点锚交叉（B7）：src/verify 两批皆零字节 ⇒ pre194 与 pre193 必须逐字节同；
#   并与 step194 判定行自报的"批 190 两侧交叉 cmp=$S_X193"互印（两把尺一个数才许记，坑 648②）
[ -s "$FACES193" ] || die "缺批 190 侧锚 $FACES193（step193 §1 固化，坑 536）⇒ 交叉对照侧断了，S_X193 成了无对照的孤串"
XPRE=$(cmp -s "$FACES" "$FACES193" && echo SAME || echo DIFF)
[ "$XPRE" = SAME ] || die "faces.pre194.txt 与 faces.pre193.txt 交叉 cmp=$XPRE（实测差异 $(cmp -l "$FACES" "$FACES193" 2>/dev/null | wc -l) 字节，尺名：cmp -l）⇒ 两批之间面树被动，「取证批不入树」定性破"
[ "$XPRE" = "$S_X193" ] || die "收盘交叉实测 $XPRE ≠ step194 判定行自报 $S_X193 ⇒ 两腿之间面树被动或判定行是假话（坑 662）"
VF=$(find "$S" -name '*.cj' | wc -l)
VA=$(find "$S" -name 't_*.cj' | wc -l)
VNANCH=$(grep -c . "$FACES")
[ "$VF" = "$VNANCH" ] || die "面树件数 find 实测 $VF ≠ 锚行数 $VNANCH（两把尺同数才许记；坑 655）"
[ "$VF" = "$S_VF" ] || die "面树件数现取 $VF ≠ step194 抽取 $S_VF ⇒ 两腿之间面树被动（134 是 step194 §1 实印锚）"
[ "$VA" = 133 ] || die "面件 t_*.cj 现取 $VA ≠ 133（尺名：find -name t_*.cj|wc -l；锚出处 step194 §1 判定痕 + 任务书）"
FT0=$(git -C "$K" log -1 --format=%ct "$BASE")
VLAST=$(find "$S" -name '*.cj' -printf '%TY-%Tm-%Td_%TH:%TM %p\n' | sort -r | head -1)
VD=$(find "$S" -name '*.cj' -newermt "@$FT0" | wc -l)
[ "$VD" = 0 ] || die "面树在起点提交 $BASE（$(date -d "@$FT0" '+%F %T')）后有 $VD 件 .cj mtime 更新（尺名：find -newermt @epoch；最新 [$VLAST]）⇒ 取证批面侧动了"
say "  三面 sha 一字不换（$SHA185/$SHA189/$SHA190 现取==锚==step194 三路）+ 分组尺全中（$WANT185=17/2/7/11/3、$WANT189=八组、$WANT190=六组）+ 算式 ruleset$rs_lh/$rs_oc、mutex$mu_lh/$mu_oc 闭合"
say "  面树指纹：$FACES（批 191 开工起点锚，本批新建固化·首代，坑 652）与现取盘逐字节 SAME；与批 190 侧 $FACES193 交叉 cmp=$XPRE==step194 自报 $S_X193；件数三路交叉 $VF/$VNANCH/$S_VF、面件 $VA、起点后 mtime 漂动 $VD 件（四把尺现取，判据 0/SAME）"

# ============================================================================
say "== 7) 全量/冒烟/本批证据腿读数（B8：mb193/teeth193 两条腿整段删除——本批无该两件，红线① 闸门叙事不进本件）=="
[ -s "$O/g0.log" ] || die "缺 $O/g0.log 或零字节（坑 536）"
G0P=$O/g0.log.pre194
[ -s "$G0P" ] || die "缺 $G0P ⇒ 批 191 基数对照断了。出处注（坑 652）：它是 step194 §前置b 固化的**批 190 收盘读数**（批 191 开工起点），不是本批新读数"
[ "$O/g0.log" -nt "$G0P" ] || die "g0.log 不比 g0.log.pre194 新 ⇒ 判的是上一批遗留读数（坑 499）"
FRB=$(grep -cE '^round[0-9]+ rc=0 exc=0 pass=[0-9]+ fail=0 [0-9]{2}:[0-9]{2}:[0-9]{2}$' "$G0P")
[ "$FRB" = 3 ] || die "g0.log.pre194 合格实印行 $FRB ≠ 3（尺名：整行锚定 grep -cE）⇒ 对照侧本身不自洽"
FULL_BASE=$(sed -nE 's/^round1 rc=0 exc=0 pass=([0-9]+) fail=0 .*$/\1/p' "$G0P" | head -1)
chknum FULL_BASE "$FULL_BASE"
[ "$FULL_BASE" = "$S_BASE" ] || die "对照基数现取 $FULL_BASE ≠ step194 抽取 $S_BASE ⇒ 两腿读的对照件不同版本"
WANT_FULL=$((FULL_BASE + S_PLUS))
[ "$WANT_FULL" = "$EXPECT_FULL" ] || die "现取基数 $FULL_BASE + 净增 $S_PLUS = $WANT_FULL ≠ AGENTS 期望 $EXPECT_FULL ⇒ 基数链断，先对账"
ng=$(grep -cE "^round[0-9]+ rc=0 exc=0 pass=$WANT_FULL fail=0 [0-9]{2}:[0-9]{2}:[0-9]{2}$" "$O/g0.log")
[ "$ng" = 3 ] || die "g0.log 合格轮=$ng（须 3 轮 pass=$WANT_FULL fail=0，尺名：整行锚定 grep -cE）"
np=$(grep -oE "^round[0-9]+ rc=0 exc=0 pass=[0-9]+ fail=0" "$O/g0.log" | awk '{split($4,a,"=");print a[2]}' | sort -u | wc -l)
[ "$np" = 1 ] || die "三轮 pass 读数不唯一（$np 种）⇒ 跑测期间树被动过（坑 648 读侧）"
PASSGOT=$(sed -nE 's/^round1 rc=0 exc=0 pass=([0-9]+) fail=0 .*$/\1/p' "$O/g0.log" | head -1)
chknum PASSGOT "$PASSGOT"
[ "$PASSGOT" = "$WANT_FULL" ] || die "本轮全量实印 pass=$PASSGOT ≠ 现取期望 $WANT_FULL（基数 $FULL_BASE + 净增 $S_PLUS）"
[ "$PASSGOT" = "$S_PASS" ] || die "g0.log 现取 pass=$PASSGOT ≠ step194 判定行抽取 $S_PASS ⇒ 收盘日志与执行腿不同轮（坑 499）"
# 冒烟：step194.sh:408-417 的实印形（含「（尺=VERIFY_ONLY=190A 现跑实印）」中缀，close193 同形沿用）
nsmoke=$(grep -acE '^  smoke[0-9]+（尺=VERIFY_ONLY=190A 现跑实印）pass=[0-9]+ fail=0 RESULT: PASS 恒等式 pass\+fail=[0-9]+ 判据数 [0-9]+' "$O/step194.log")
# 注：不用 ERE 回指（GNU grep -E 的 \2 不可靠）；恒等式 pass+fail==判据数 由下面两条现取值断言承担
[ "$nsmoke" = 3 ] || die "step194.log 冒烟合格轮=$nsmoke（须 3 轮，尺名：grep -cE 整行锚）⇒ 形状或轮数变了（坑 646）"
SPASS=$(sed -nE 's/^  smoke1（尺=VERIFY_ONLY=190A 现跑实印）pass=([0-9]+) fail=0 RESULT: PASS 恒等式 pass\+fail=([0-9]+) 判据数 ([0-9]+)$/\1 \2 \3/p' "$O/step194.log" | head -1)
read -r SPASS S_IDT S_CNT <<<"$SPASS"
for v in SPASS S_IDT S_CNT; do chknum "$v" "${!v}"; done
[ "$S_IDT" = "$SPASS" ] && [ "$S_CNT" = "$SPASS" ] \
  || die "冒烟恒等式三列不等（pass=$SPASS 实印和=$S_IDT 判据数=$S_CNT）⇒ 现印形变了（坑 646/648②）"
[ "$SPASS" = "$WANT190" ] || die "冒烟 pass=$SPASS ≠ 190A 判据数 $WANT190 ⇒ 恒等式右端漂了"
# teeth190a（批 188 立账）：三口径互等保留；起点 sha 只回显不 die（B8，出处是批 188 BAK 锚表，本批无该表）
TL0=$O/teeth190a.log
[ -s "$TL0" ] || die "缺 $TL0（坑 536）"
narm=$(grep -cE '^A[1-9][0-9]*: OK（有牙且红集合受控）' "$TL0")
nred=$(ls "$O"/teeth190a.A*.red 2>/dev/null | wc -l)
nokf=$(ls "$O"/teeth190a.A*.ok 2>/dev/null | wc -l)
{ [ "$narm" -gt 0 ] && [ "$narm" = "$nred" ] && [ "$nred" = "$nokf" ]; } \
  || die "teeth190a 账目不齐：OK行=$narm 红文件=$nred 合格文件=$nokf（三口径现取须互等）"
t0sha=$(sed -nE 's/^TEETH190A: 起点 sha tunnel=([0-9a-f]{12}) face190=([0-9a-f]{12})$/\1 \2/p' "$TL0" | head -1)
# 本批证据腿 nc194：正式判读在 §3（落点/三路同/臂名/A_mapteeth 串全在其中），这里只复引串 + 越界两读交叉
NC_L0=$(grep -aE '^\[NC194\] A_cross ⇒ ' "$NL4" | tail -1)
[ -n "$NC_L0" ] || die "nc194.log 取不到 A_cross 臂痕整行（尺名：grep -aE 行首锚）⇒ §3 命中与这里不同源（坑 646）"
read -r NC_Q0 NC_Q1 NC_QL0 NC_QL1 NC_QDP NC_QDW <<<"$(sed -nE 's/^.*越界 ([0-9]+)→([0-9]+) 条 \/ ([0-9]+)→([0-9]+) 行.*R2 contract 包对 [0-9]+→[0-9]+\(\+([0-9]+)\)、边权 [0-9]+→[0-9]+\(\+([0-9]+)\).*$/\1 \2 \3 \4 \5 \6/p' <<<"$NC_L0" | head -1)"
# 首版死因（本腿实跑 20:55:15 现形，坑 646）：抽取式缺 `^.*` 前缀与 `$` 后缀 ⇒ sed 只替换命中的那一段，
#   行首「[NC194] A_cross ⇒ 」原样留在输出里，read 把第一个词喂给了 NC_Q0 ⇒ chknum 抓到「[NC194]」。
#   这条闸是有牙的：红在插值之前，而不是把 30→28 数错带进判定行。
for v in NC_Q0 NC_Q1 NC_QL0 NC_QL1 NC_QDP NC_QDW; do chknum "$v" "${!v}"; done
{ [ "$NC_Q0" = "$S_Q0" ] && [ "$NC_Q1" = "$S_Q1" ] && [ "$NC_QL0" = "$S_QL0" ] && [ "$NC_QL1" = "$S_QL1" ] \
  && [ "$NC_QDP" = "$S_QDP" ] && [ "$NC_QDW" = "$S_QDW" ]; } \
  || die "nc194.log A_cross 臂痕现取 $NC_Q0→$NC_Q1 条/$NC_QL0→$NC_QL1 行、R2 +$NC_QDP/+$NC_QDW ≠ step194 判定行抽取 $S_Q0→$S_Q1/$S_QL0→$S_QL1/+$S_QDP/+$S_QDW ⇒ 日志与判定行不同轮（坑 499/662）"
say "  全量三轮 pass=$PASSGOT fail=0 唯一（$np 种）+ 对照基数 $FULL_BASE(pre194)+净增 $S_PLUS==$EXPECT_FULL + 冒烟 $SPASS/轮×$nsmoke + nc194 六臂三路同 $NC_NV/$NC_TRACE/$NC_DRV 且越界两读/R2 增量与 step194 抽取逐项互印 + teeth190a 三口径 $narm/$nred/$nokf（起点行现取[$t0sha]只回显，出处批 188）"

# ============================================================================
say "== 8)（占位说明）本腿无「注释-only strip 等式」节 =="
say "  close192.sh:131-247 的锚表/strip 等式/方向①对批 191 无对象（src/verify 零字节，无改前改后两态）⇒"
say "  该职责由 §1（改动集界内 0 件 src/verify）+ §2（盘上==HEAD + 三账现取 + Tag 未搬现证）+ §6（面树指纹）三节合取承担（B3/B4/B7）。"

# ============================================================================
say "== 9) 记录件 ↔ 本批日志双侧回查（B9：RECDOC=$RECDOC）=="
[ -s "$RECDOC" ] || die "缺批 191 记录件 $RECDOC（坑 536）⇒ 文档没写就先别收盘；若另起文件名，用 RECDOC=<路径> 指给本腿"
SRCSET="step194.log g0.log nc194.log order191.log nc188.log nc190.log nc191.log close194.log"
NC_LAND=$(grep -aE '^\[NC194\] 落点 ' "$NL4" | head -1)
REQ=(
  "$NC_OK|nc194.log"
  "$NC_L0|nc194.log"
  "$NC_LAND|nc194.log"
  "$(sha12_of "$GG/move_tag194.py")|step194.log"
)
nf=0
for pair in "${REQ[@]}"; do
  probe=${pair%%|*}; srcs=${pair##*|}; nf=$((nf + 1))
  for g in $srcs; do
    case " $SRCSET " in *" $g "*) ;; *) die "固化串「${probe:0:40}…」的出处 $g 不在本批白名单 SRCSET 里 ⇒ 拿跨批件作证（坑 645）";; esac
  done
  grep -qF "$probe" "$RECDOC" || die "记录件缺固化串「${probe:0:60}…」⇒ 文档与执行件分叉（坑 611）"
  hit=0
  for g in $srcs; do
    [ -f "$O/$g" ] && grep -qaF "$probe" "$O/$g" && { hit=1; break; }
  done
  [ "$hit" = 1 ] || die "固化串「${probe:0:60}…」记录件里有、本批日志 [$srcs] 里没有 ⇒ 文档写的是记忆值（坑 641/645）"
done
# 记录件 §一 表 的 sha256-12 列 ↔ 盘上文件逐行对拍（该表是批 191 四把尺的新锚；口径 = sha256-12，
#   出处 = 记录件 :12-15 表行实测恰 4 行；**同文件即假白名单**的牙在这里落（B12/坑 638）：
#   表行目标若是记录件自己，sha 对拍就是自己对自己——显式 die，不许静默通过）
ntbl=0; ntblbad=0
while IFS= read -r row; do
  rel=$(sed -E "s/^\| ${BT}([^${BT}]+)${BT}.*/\1/" <<<"$row")
  anch=$(grep -oE "${BT}[0-9a-f]{12}${BT}" <<<"$row" | head -1 | tr -d "${BT}")
  [ -n "$rel" ] && [ ${#anch} = 12 ] || { say "  FATAL 表行抽取失败 [$row]（坑 646）"; ntblbad=$((ntblbad + 1)); continue; }
  tgt=$K/tools/refactor-gate/$rel
  [ "$tgt" != "$RECDOC" ] || die "表行目标 $tgt 与记录件同文件 ⇒「盘上对拍」是自证白名单（坑 638/662，本断言批 190 只有注释没有牙）"
  [ -s "$tgt" ] || { say "  FATAL 表内件 $rel 在盘缺失（坑 536）"; ntblbad=$((ntblbad + 1)); ntbl=$((ntbl + 1)); continue; }
  cur=$(sha12_of "$tgt")
  [ "$cur" = "$anch" ] || { say "  FATAL $rel 盘上 $cur ≠ 文档锚 $anch（尺名：sha256|cut -c1-12，坑 655）⇒ 文档表与交付件分叉"; ntblbad=$((ntblbad + 1)); }
  ntbl=$((ntbl + 1))
done < <(grep -E "^\| ${BT}(stage|gate)/" "$RECDOC")
[ "$ntblbad" = 0 ] || die "记录件表↔盘上对拍失败 $ntblbad/$ntbl 行（尺名：上面循环实测计数）"
[ "$ntbl" = 4 ] || die "记录件表行实测 $ntbl（尺名：grep -E 行首「反引号 stage/|gate/」行数）≠ 4（edges71/scen71/mv71/move_tag194，出处 = 记录件 §一 表实测 + step194.sh:279-306 PAIRS 四对）⇒ 表加了行，先对工单再改本尺"
# TODO-T1：三轮实印引用腿（close192.sh:376-381 原口径）。批 191 定稿形：主审在 step194 正式轮之后把
#   三条 round 行**逐字**追加进记录件 §九 的表格单元（形如「| round1 | `round1 rc=0 exc=0 pass=… 时:分:秒` |
#   …开工前锚… |」）⇒ grep -qF 命中整行实印串，默认严格腿（REQ_ROUNDS=1）成立、无需放宽。
#   注意引用尺吃的是**本轮时刻**（20:33:51 等），换批复跑本腿必然红 ⇒ 这条尺只在当批收盘有效（坑 651）。
if [ "$REQ_ROUNDS" = 1 ]; then
  for k in 1 2 3; do
    rl=$(grep -E "^round$k rc=0 exc=0 pass=$WANT_FULL fail=0 [0-9]{2}:[0-9]{2}:[0-9]{2}$" "$O/g0.log" | tail -1)
    [ -n "$rl" ] || die "g0.log 取不到 round$k 实印整行（pass=$WANT_FULL 带时间戳；尺名：grep -E 整行锚，坑 646）"
    grep -qF "$rl" "$RECDOC" || die "记录件未逐字引用 g0.log 实印行「$rl」（TODO-T1：追加引用后复跑，或主审拍板置 CLOSE194_REQ_ROUNDS=0 降级为回显）"
  done
else
  say "  WARN CLOSE194_REQ_ROUNDS=0：三轮实印引用腿被降级为回显（TODO-T1 待主审确认此选择的书面依据）"
fi
ntbd=$(grep -cF 'TBD-194' "$RECDOC")
[ "$ntbd" = 0 ] || die "记录件仍留 TBD-194 占位 $ntbd 处（尺名：grep -cF 现取）⇒ 现采读数没填完就收盘（坑 489）"
# 旧锚冻结处直查（close192.sh:384-388 原样：不进固化对，防拿跨批日志凑绿）
grep -q "^$OLDANCHOR_TUNNEL" "$REC/tree191.manifest" \
  || die "tree191.manifest 里 tunnel.cj 行不再是旧锚 $OLDANCHOR_TUNNEL ⇒ 冻结锚被回填（AGENTS 明令禁止）"
grep -qF "$OLDANCHOR_TUNNEL" "$REC/SNAP-191-174.md" \
  || die "SNAP-191-174.md 丢了旧锚 $OLDANCHOR_TUNNEL ⇒ 批 188 收盘记录被改写，归因链断了"
say "  记录件 $nf 条固化串双侧命中（文档有 + 本批日志逐字有；出处全在 SRCSET 白名单内）+ 表行 $ntbl 条 sha256-12 与盘上逐件对拍全中（含「目标≠记录件」显式牙）+ TBD-194 占位 $ntbd + 旧锚 $OLDANCHOR_TUNNEL 冻结两处未回填（三轮实印引用腿状态：REQ_ROUNDS=$REQ_ROUNDS）"

# ============================================================================
say "== 10) 树指纹盘：tree192 全部未漂 + tree194 新建（B10：漂离数实测计数；close193 的 TODO-T3 由本批兑现）=="
[ -s "$MAN192" ] || die "缺起点盘 $MAN192（批 189 收盘固化，AGENTS 锚；坑 536）"
PREV_N=$(wc -l < "$MAN192" | tr -d ' ')
[ "$PREV_N" -gt 0 ] || die "起点盘 0 条（坑 536）"
MN=0; MDR=0
while read -r s f; do
  [ -n "${s:-}" ] || continue
  MN=$((MN + 1))
  [ -s "$f" ] || { say "  FATAL 盘上缺件 $f（坑 536）"; MDR=$((MDR + 1)); continue; }
  cur=$(sha256sum < "$f" | cut -d' ' -f1)
  [ "$cur" = "$s" ] || { say "  !! 漂离 $f（实测 ${cur:0:12}… ≠ 锚 ${s:0:12}…，尺名：sha256sum 全串）"; MDR=$((MDR + 1)); }
done < "$MAN192"
[ "$MN" = "$PREV_N" ] || die "盘行数 $PREV_N（尺名：wc -l）≠ 可比对条目 $MN（尺名：循环计数）⇒ 盘里有畸形行"
[ "$MDR" = 0 ] || die "批 191 主张 src 零字节，但 tree192.manifest 漂离 $MDR/$MN 条（实测计数）⇒ 归因链塌（与 §1 改动集 $N_SRCV=0 交叉矛盾）"
# ---- tree194.manifest 新建（B10）：行形 <64hex>双空格<绝对路径>、路径升序、LC_ALL=C。
#   三道闸缺一不固化：①改动件逐条在盘（缺即 FATAL，防把"HEAD 有 blob 而盘上删了"的幽灵登记）；
#   ②候选盘与 tree192 的**路径集差**恰等于本批改动件（comm 双程 + <(...) 流，坑 660）——多一条少一条都红；
#   ③tree192 原行在候选盘逐字保留（整行 comm 差集须空；MDR=0 时必成立，红 ⇒ 有老件被换内容）。
MAN4_MISS=0
while IFS= read -r rel; do
  [ -n "$rel" ] || continue
  [ -s "$K/$rel" ] || { say "  FATAL 改动件 $rel 在盘缺失/零字节（坑 536）⇒ 不许登记幽灵行"; MAN4_MISS=$((MAN4_MISS + 1)); }
done <<<"$CHGLIST"
[ "$MAN4_MISS" = 0 ] || die "改动集 $NQ 件里 $MAN4_MISS 件不在盘 ⇒ tree194 候选盘会缺行，先对账"
CAND=$O/tree194.cand
# 自指剔除（批 191 写腿时想到的重跑陷阱）：候选盘自己若已在改动集里（上一轮建了盘，无论提交与否都会
#   出现在 diff∪status 里），**盘不给自己登行**——盘里没有自己的哈希，登了就是永远对不上（首跑 38 行、
#   重跑候选 39 行 ⇒ §10 末的 cmp 必红且红因难懂）。剔除后两条路收敛到同一个候选盘：
#   首跑 = 新建固化，重跑 = cmp 逐字节同 ⇒ 本腿可重入（坑 667 幂等口径）。
REL4=${MAN194#"$K/"}
CHG4=$(printf '%s\n' "$CHGLIST" | grep -vxF "$REL4"); rcS=$?
[ "$rcS" = 0 ] || [ "$rcS" = 1 ] || die "grep -vxF 自指尺退出码 $rcS（0/1 之外即异常）⇒ 剔除没落地（坑 660）"
NSELF=$(( $(printf '%s\n' "$CHGLIST" | grep -c .) - $(printf '%s\n' "$CHG4" | grep -c .) ))
[ "$NSELF" -le 1 ] || die "改动集里出现 $NSELF 行候选盘自身路径（尺名：剔除前后行数差）⇒ 名册重复，先对账"
[ "$NSELF" = 0 ] || say "  注：候选盘自身 $REL4 在改动集里（重跑态），已剔除不给自己登行（尺名：剔除前后行数差实测 $NSELF）"
{ cat "$MAN192"; while IFS= read -r rel; do
    [ -n "$rel" ] || continue
    abs=$K/$rel
    printf '%s  %s\n' "$(sha256sum < "$abs" | cut -d' ' -f1)" "$abs"
  done <<<"$CHG4"; } | LC_ALL=C awk '{print $2 "\t" $0}' | LC_ALL=C sort | LC_ALL=C cut -f2- > "$CAND"
NADD4=$(printf '%s\n' "$CHG4" | grep -c .)
NMAN4=$(grep -c . "$CAND")
[ "$NMAN4" = "$((PREV_N + NADD4))" ] || die "候选盘 $NMAN4 条 ≠ 起点 $PREV_N + 新增 $NADD4（尺名：grep -c . 现取）⇒ 有改动件已在盘上重复登记（坑 638）"
MAN4_PDIFF=$(comm -12 <(LC_ALL=C awk '{print $2}' "$MAN192" | LC_ALL=C sort) <(LC_ALL=C cut -d' ' -f3- "$CAND" | LC_ALL=C sort) | wc -l)
say "  注：tree192 路径与候选盘路径交集 $MAN4_PDIFF 条（尺名：comm -12；MDR=0 下候选里原行逐字保留，交集=全 28 是预期）"
# 路径集差 = 新增件集合（按 sha+path 整行差即可，因 MDR=0 保证老行同值）
MAN4_ADD=$(comm -13 <(LC_ALL=C sort "$MAN192") <(LC_ALL=C sort "$CAND")); rcA=$?
MAN4_DEL=$(comm -23 <(LC_ALL=C sort "$MAN192") <(LC_ALL=C sort "$CAND")); rcD=$?
{ [ "$rcA" = 0 ] && [ "$rcD" = 0 ]; } || die "comm 双程退出码 [$rcA/$rcD] ⇒ 输入流没接上，差集判据空转（坑 660）"
MAN4_NADD=$(printf '%s\n' "$MAN4_ADD" | grep -c .)
MAN4_NDEL=$(printf '%s\n' "$MAN4_DEL" | grep -c .)
[ "$MAN4_NDEL" = 0 ] || { printf '%s\n' "$MAN4_DEL" | sed 's/^/    丢行: /' | tee -a "$LOG"; die "候选盘丢了 tree192 原行 $MAN4_NDEL 条（尺名：comm -23 整行差集）⇒ 只建不改被违反（坑 528）"; }
[ "$MAN4_NADD" = "$NADD4" ] || { printf '%s\n' "$MAN4_ADD" | sed 's/^/    多出: /' | tee -a "$LOG"; die "候选盘新增 $MAN4_NADD 行 ≠ 改动件 $NADD4 件（尺名：comm -13 整行差集）⇒ 差集与改动集不同源（坑 660/646）"; }
# 新增行的路径必须全落 tools/refactor-gate/（与 §1 界内账交叉）
MAN4_NBAD=$(printf '%s\n' "$MAN4_ADD" | awk '{print $2}' | grep -vc "^$K/tools/refactor-gate/")
[ "$MAN4_NBAD" = 0 ] || die "新增登记里 $MAN4_NBAD 行不在 tools/refactor-gate/ 下（尺名：awk 取路径 + grep -vc 前缀）⇒ 界外件混入指纹盘（坑 637）"
# ---- 删盘重建归因（坑 668 修法 ⇒ 本批作废过一版首代盘，留档 $O/tree194.manifest.b191a）----
#   「删掉重建」这把动作最容易藏第二笔账：重建时若顺手多登/漏登一件，新盘条数照旧、起点盘的漂离照旧，
#   只有拿**作废盘**当对照侧才看得见 ⇒ 路径集差必须 0；整行差必须恰等于 2×漂动件数（同件一进一出）；
#   每件漂动还要点名落在**本批 §10 现取改动集 $CHG4**（= §1 改动集剔掉候选盘自身）里（对照侧必须是活改动集而不是手写清单：本尺首版用
#   手工 `B194_WANT` 三件，正式轮我追加完工单 §10.1 再跑 ⇒ 红一件，那条 FATAL 说的"第三件"其实是我
#   自己没同步清单。清单会随每次补文档过期，`$CHG4` 不会）。
#   口径：一律按 **$K（仓根）相对**，与下面 `${p#"$K/"}` 同一把尺——沙箱台架把 `$K` 设成 refactor-gate
#   目录时两边自洽却与正式轮不同源（坑 668 末段已记这条方法学账）。
B194=$O/tree194.manifest.b191a
B4LD=不适用
if [ -s "$B194" ]; then
  B4PATH=$(comm -3 <(LC_ALL=C awk '{print $2}' "$B194" | LC_ALL=C sort) <(LC_ALL=C awk '{print $2}' "$CAND" | LC_ALL=C sort) | grep -c .)
  [ "$B4PATH" = 0 ] || { comm -3 <(LC_ALL=C awk '{print $2}' "$B194" | LC_ALL=C sort) <(LC_ALL=C awk '{print $2}' "$CAND" | LC_ALL=C sort) | sed 's/^/    路径差: /' | tee -a "$LOG"; die "作废盘与新候选盘路径集差 $B4PATH 条（尺名：comm -3 实测计数）⇒ 删盘重建顺手增删了登记件，与 §1 改动集不同源（坑 652）"; }
  B4LD=$(LC_ALL=C comm -3 <(LC_ALL=C sort "$B194") <(LC_ALL=C sort "$CAND") | grep -c .)
  B4WHO=$(LC_ALL=C comm -3 <(LC_ALL=C sort "$B194") <(LC_ALL=C sort "$CAND") | awk '{print $2}' | LC_ALL=C sort -u)
  B4NWHO=$(printf '%s\n' "$B4WHO" | grep -c .)
  [ "$B4NWHO" != 0 ] || B4NWHO=0
  [ "$B4LD" = "$((2 * B4NWHO))" ] || die "作废盘与新候选盘整行差 $B4LD 行 ≠ 2×漂动件 $B4NWHO（尺名：comm -3 与 sort -u 双尺）⇒ 有件一进两出或差集与路径集打架（坑 648①/660）"
  B4UNG=0
  while IFS= read -r p; do
    [ -n "$p" ] || continue
    rel=${p#"$K/"}
    if ! printf '%s\n' "$CHG4" | grep -qxF -- "$rel"; then
      say "  FATAL 漂动件 $rel 不在 §10 现取改动集（$NADD4 件，= §1 改动集剔掉候选盘自身）内（尺名：逐件 grep -qxF 点名）⇒ 删盘重建动了本批改动集以外的件，本批定性不成立（坑 652）"; B4UNG=$((B4UNG + 1))
    fi
  done <<<"$B4WHO"
  [ "$B4UNG" = 0 ] || die "删盘重建归因红 $B4UNG 件（尺名：上面循环实测计数）⇒ 本批作废盘的对照不成立，先对账再收盘"
  if [ "$B4NWHO" = 0 ]; then
    say "  删盘重建归因 OK：作废盘与新候选盘整行差 0（本批修法没碰登记件）"
  else
    B4DETAIL=""
    while IFS= read -r p; do
      [ -n "$p" ] || continue
      o=$(grep -F " $p" "$B194" | cut -c1-12); n=$(grep -F " $p" "$CAND" | cut -c1-12)
      [ "$o" != "$n" ] || die "同路径 $p 两版 sha12 同为 $o 却进了整行差集 ⇒ comm 与取值两把尺打架（坑 660）"
      B4DETAIL="$B4DETAIL ${p#"$K/"}:$o→$n"
    done <<<"$B4WHO"
    say "  删盘重建归因 OK：作废盘 $B194（首代 $(grep -c . "$B194") 条）→ 新候选盘 $(grep -c . "$CAND") 条｜路径集差 0｜整行差 $B4LD 行 = 2×$B4NWHO 件$B4DETAIL（逐件点名在 §10 改动集 ${NADD4} 件内）"
  fi
else
  say "  删盘重建归因：$B194 不在盘（尺名：[ -s ] 现取）⇒ 本批无作废盘，该腿不适用"
fi
if [ -s "$MAN194" ]; then
  cmp -s "$CAND" "$MAN194" \
    || die "已存在的 $MAN194 与本轮候选盘不逐字节同（实测差异 $(cmp -l "$CAND" "$MAN194" 2>/dev/null | wc -l) 字节）⇒「只建不改」被违反（坑 528）。两种情形：①本批重跑且登记件被改过（该件 sha 漂了）⇒ 盘尚未收盘定稿，删掉 $MAN194 重建并复跑；②已收盘批次想换盘 ⇒ 走新批号，不许覆盖（先问 $MAN194 是哪一批的起点，坑 652）"
  MANST=已存在逐字同
else
  if [ "$MKMAN" = 1 ]; then
    cp "$CAND" "$MAN194"
    MANST=新建固化
  else
    MANST="未建（MKMAN=0 只出候选）"
  fi
fi
[ -s "$MAN194" ] && NMAN4=$(grep -c . "$MAN194")
say "  起点盘 tree192 $MN 条（尺名：循环实测计数）漂离 $MDR 条（实测）⇒ 全部未漂成立；tree194 $NMAN4 条（新增 $NADD4 件全部登记、丢行 0、界外 0）$MANST：$MAN194（出处：§1 改动集现取 $NQ 件 ∪ tree192 $PREV_N 条；批 192 起起点盘即此件——close193 TODO-T3 兑现）"

# ============================================================================
say "== 11) 工件仍等于批 190 出货态（B11：锚源 art193.log 两行配对痕；live 枚数；art194 在本腿之后，坑 649）=="
# 为什么读 art193 而不是 art194：链序 step → close → art（坑 649 顺序耦合）——本腿跑时 art194 还
#   不存在，本批又不重建工件（取证批），所以"工件没被换过"的对照侧只能是**上一批**出货痕。
#   art193.log 的形与 art192 不同（B11）：每工件两行配对
#   「  <name>  sha12=<12>  mtime=… 字节=N（尺名：stat -c%s）」+「    完整 sha256 <64hex>」；
#   枚数由抽取**实测计数**（art193 实印 3 枚：两枚二进制 + 550 字节 miaomeng-cli 包装脚本；
#   批 190 判定行写"2 枚"是它自己只枚举两枚二进制——本腿不写死，坑 648①）。
ARTLOG=$O/art193.log
[ -s "$ARTLOG" ] || die "读不到 $ARTLOG（坑 536/649）⇒ 批 190 出货 sha 没有原件可引，本腿不凭记忆写死 64hex；路径现取如上，红因先查它在不在"
NHEAD4=$(grep -cE '^  [^ ]+  sha12=[0-9a-f]{12}  mtime=.*字节=[0-9]+（尺名：stat -c%s）$' "$ARTLOG")
NGUID4=$(grep -cE '^    完整 sha256 [0-9a-f]{64}$' "$ARTLOG")
chknum NHEAD4 "$NHEAD4"; chknum NGUID4 "$NGUID4"
[ "$NHEAD4" = "$NGUID4" ] || die "art193.log 两行配对不齐：清单行 $NHEAD4 vs 完整 sha 行 $NGUID4（尺名：两条 grep -cE 行首锚）⇒ 日志截半或形变了（坑 648）"
ARTPAIR=$(awk '/^  [^ ]+  sha12=/{name=$1; p12=substr($2,7); next} /^    完整 sha256 /{print name " " $3 " " p12}' "$ARTLOG")
[ "$(printf '%s\n' "$ARTPAIR" | grep -c .)" = "$NHEAD4" ] \
  || die "awk 配对抽出 $(printf '%s\n' "$ARTPAIR" | grep -c .) 对 ≠ 清单行 $NHEAD4（尺名：grep -c .）⇒ 配对尺与清单尺不同源（坑 646）"
NART=0; nartbad=0
while read -r anf asha ap12; do
  [ -n "${anf:-}" ] || continue
  NART=$((NART + 1))
  [ "${#asha}" = 64 ] && [ "${asha:0:12}" = "$ap12" ] \
    || { say "  FATAL $anf 配对自洽不过：完整 sha 前 12 [${asha:0:12}] ≠ 清单行 sha12 [$ap12]（尺名：awk 两行配对）"; nartbad=$((nartbad + 1)); continue; }
  [ -s "$ART/$anf" ] || { say "  FATAL 工件 $ART/$anf 缺/零字节（坑 536）"; nartbad=$((nartbad + 1)); continue; }
  got=$(awk -v F="$anf" '$2==F{print $1}' "$ART/SHA256SUMS")
  real=$(sha256sum "$ART/$anf" | cut -d' ' -f1)
  [ "$got" = "$asha" ] || { say "  FATAL $anf 在 SHA256SUMS 里是 ${got:0:12}… ≠ 批 190 出货 ${asha:0:12}… ⇒ 出货态被换过"; nartbad=$((nartbad + 1)); continue; }
  [ "$real" = "$got" ] || { say "  FATAL $anf 盘上实算 ${real:0:12}… ≠ SUMS 记录 ${got:0:12}… ⇒ 记录与实际不联动"; nartbad=$((nartbad + 1)); continue; }
  mte=$(stat -c %Y "$ART/$anf"); mt=$(stat -c %y "$ART/$anf")
  # 沿用批方向（B11，与重建批相反）：mtime **必须早于本腿起表**——盘上工件自收盘腿起表以来没被动过
  [ "$mte" -lt "$T0" ] || { say "  FATAL $anf mtime=$mt($mte) 不早于本腿起表 T0=$T0 ⇒ 收盘期间工件被重建/替换，「取证批不重建工件」定性破了"; nartbad=$((nartbad + 1)); continue; }
  say "  $anf ${got:0:16}… 字节=$(stat -c%s "$ART/$anf")（尺名：stat -c%s；三方同串与 §11 表字节锚等值由 art194.sh 承担，本腿不抢工件腿职责，坑 649 顺序耦合）mtime=$mt"
done <<<"$ARTPAIR"
[ "$nartbad" = 0 ] || die "工件起点核对失败 $nartbad 枚（尺名：上面循环实测计数；通过 $NART/$NHEAD4）"
[ "$NART" = "$NHEAD4" ] || die "工件枚数实测 $NART ≠ art193.log 清单行计数 $NHEAD4（两把尺同数才许记，坑 648①/655）"
say "  工件起点核：$NART 枚（尺名：awk 两行配对实测计数，出处 $ARTLOG）实算==SUMS==批 190 出货锚三向等值，且清单行 sha12 自洽、mtime 均早于起表"

# ============================================================================
say "== 12) 台架 ↔ 仓内逐字节对拍（B12：清单换批 191 件；nc194 单侧点名；修同文件假白名单沿袭缺陷）=="
# B12 显式牙（close193 沿袭缺陷的正面处置：它用同一个 S 既当 step193.log 循环名又当 export
#   S=/home/zen/cjtmp/stage，"路径不得同文件"的断言恒真）：本件 SD≠GG、STAGE≠GST 各一条显式 die。
[ "$SD" != "$GG" ] || die "台架脚本目录 SD=[$SD] == 仓内 GG=[$GG] ⇒ 本节所有 cmp 是自己对自己（假白名单，坑 638/662）"
[ "$STAGE" != "$GST" ] || die "台架 stage 根 STAGE=[$STAGE] == 仓内 GST=[$GST] ⇒ 文档对拍同源自证（坑 638）"
# CMP-BEGIN（批 190 清单删 mb193.sh/mb193judge.py/teeth193.sh 三件——本批无该三件的台架痕；
#   并入批 191 七件：链三件 + 尺四件。批 190 的 mb193 系列证据属上一批叙事，不进本件，坑 651）
CMP=( gate.py judge.py lex_strip.py test_lex_strip.py facts_guard.py teeth163.py teeth164.py teeth165.py
      nc188.py nc188.sh nc189.py nc189.sh step189.sh close189.sh teeth189a.sh
      nc190.py nc190.sh step190.sh close190.sh teeth190a.sh
      nc191.py nc191.sh step191.sh close191.sh order191.py order191.sh order191.legacy188.py
      step192.sh close192.sh art192.sh
      step193.sh close193.sh art193.sh
      step194.sh close194.sh art194.sh edges71.py scen71.py mv71.py move_tag194.py )
# CMP-END
NLIST=${#CMP[@]}
dup=$(printf '%s\n' "${CMP[@]}" | sort | uniq -d | tr '\n' ' ')
[ -z "${dup// }" ] || die "CMP 清单有重复件 [$dup]（尺名：sort|uniq -d 现取）"
fail8=0; n8=0; nUNREG=0; UNREG=""; nSINGLE=0; SINGLE=""
for f in "${CMP[@]}"; do
  if [ -s "$G/$f" ] && [ -s "$GG/$f" ]; then
    cmp -s "$G/$f" "$GG/$f" || { say "  FATAL $f 已登记入仓但与台架不一致（坑 542）"; fail8=1; }
  elif [ -s "$G/$f" ] && [ -n "$DEL" ] && [ -s "$DEL/$f" ]; then
    cmp -s "$G/$f" "$DEL/$f" || { say "  FATAL $f 台架副本 ≠ 交付定稿 $DEL/$f（坑 542）"; fail8=1; }
  elif [ -s "$G/$f" ]; then
    # 台架在、仓内无：批 190 的链件套是收盘 commit 才入仓；批 191 若出现同类须先扩 case 再点名
    case "$f" in
      step194.sh|close194.sh|art194.sh)
        nUNREG=$((nUNREG + 1)); UNREG="$UNREG $f";;
      *) say "  FATAL $f 台架有而仓内无（TODO-T2：DEL 未设 ⇒ 无定稿目录可退）⇒ 台账里它早该登记（坑 536/542）"; fail8=1;;
    esac
  elif [ -s "$GG/$f" ]; then
    # 仓内在、台架无：**批 191 反向往**——本批链三件直接在仓内开发（close194.sh 由仓内 cp -p 起步），
    #   台架回灌要到链收盘；单侧点名不许静默（与 nc194.sh 同口径，出处 step194.sh:301-306）。
    case "$f" in
      step194.sh|close194.sh|art194.sh)
        nSINGLE=$((nSINGLE + 1)); SINGLE="$SINGLE $f";;
      *) say "  FATAL 缺台架件 $G/$f（仓内已在 $GG/$f）⇒ 老件台架副本丢了，两向对拍断（坑 536）"; fail8=1;;
    esac
  else
    say "  FATAL $f 台架与仓内皆无 ⇒ 清单引用不存在的件（坑 536）"; fail8=1
  fi
  n8=$((n8 + 1))
done
[ "$fail8" = 0 ] || die "台架↔仓内对拍不过"
[ "$n8" = "$NLIST" ] || die "对拍计数 $n8 ≠ 清单实测长度 $NLIST"
# nc194.sh 单侧点名（不放进 CMP：台架副本回灌时机与链三件不同，出处 step194.sh:301-306 同口径；
#   sha/行数锚是**本批现取值**（记录件 §一 :17 + 任务书），下批不许沿用——坑 651）
[ -s "$GG/nc194.sh" ] || die "缺仓内件 $GG/nc194.sh（坑 536）⇒ 取证腿驱动不在盘"
NSHA4=$(sha12_of "$GG/nc194.sh"); NLINE4=$(lines_of "$GG/nc194.sh")
[ "$NSHA4" = "$NC194_SHA" ] || die "仓内 nc194.sh sha12=$NSHA4 ≠ 本批锚 $NC194_SHA（尺名：sha256sum|cut -c1-12，坑 655；记录件 §一）⇒ 入仓件与取证日志不同源"
[ "$NLINE4" = "$NC194_LINES" ] || die "仓内 nc194.sh 行数 $NLINE4 ≠ 本批锚 $NC194_LINES（尺名：wc -l）"
bash -n "$GG/nc194.sh" || die "仓内 nc194.sh 语法不过（尺名：bash -n）"
[ "$(tr ' ' '\n' <<<"$NC_ARMS_DRV" | grep -c .)" = "$NC194_WANT" ] \
  || die "nc194 驱动臂表实测 $(tr ' ' '\n' <<<"$NC_ARMS_DRV" | grep -c .) 臂 ≠ $NC194_WANT（§3 现取 NC_ARMS_DRV 复点）"
say "  nc194.sh 单侧点名：仓内 $NSHA4/$NLINE4 行==本批现取锚、bash -n 过、臂表 $NC194_WANT 臂逐字点名（台架回灌后下批起转双向 cmp）"
# 文档对（B12）：台架侧在则 cmp、不在则单侧回显点名（不许静默跳过）
CMPS=( stage/BOUND-194.md records/BOUND-194-71.md )
ndoc=0; nDocSingle=0; DocSingle=""
for rel in "${CMPS[@]}"; do
  [ -s "$K/tools/refactor-gate/$rel" ] || { say "  FATAL 仓内文档 $rel 缺/零字节（坑 536）"; fail8=1; continue; }
  bf=$STAGE/$(basename "$rel")
  if [ "$rel" = "stage/BOUND-194.md" ] && [ -s "$bf" ]; then
    cmp -s "$bf" "$K/tools/refactor-gate/$rel" \
      || { say "  FATAL $rel 台架($bf) ≠ 仓内（坑 542）"; fail8=1; }
  else
    # records 侧本来就只在仓内；stage 台架侧批 191 未回灌（现盘实测无该件）⇒ 单侧点名
    nDocSingle=$((nDocSingle + 1)); DocSingle="$DocSingle $rel"
  fi
  ndoc=$((ndoc + 1))
done
[ "$fail8" = 0 ] || die "文档对走账不过"
say "  台架↔仓内 $n8 件走账（长度实测，勿写死，坑 648①）：台架有而仓内待收盘 commit $nUNREG 件[$UNREG]（TODO-T2）、仓内有而台架未回灌 $nSINGLE 件[$SINGLE]（批 191 反向往）、文档单侧 $ndoc 件（其中点名回显 $nDocSingle[$DocSingle]）"

# ============================================================================
say "== 13) 链件文本自证（B13：坑 619 反引号尺 + 坑 664 字符类尺扫全 gate/*.sh；坑 666 落点越界闸覆盖账）=="
# 与 art194.sh §5 **同口径但两份独立实现**：python 逐字符状态机（ord(c)>127 判类内成员），
#   不用 grep 的 [^\x00-\x7f] 那类区间（C locale 下 Invalid range end 或假白名单，坑 664③）。
#   两腿数值必须相同——art194 排在本腿之后（坑 649 顺序耦合），故本腿把三数落到 $O/static.close194.txt，
#   由 art194 §5 现读对置（它一红就说明两把尺不同源，比共用一个文件更能抓错）。
STF=$O/static.close194.txt
python3 - "$GG" > "$STF" 2>&1 <<'PY' || { cat "$STF" | tee -a "$LOG"; die "链件文本哨兵不过（坑 619 字面反引号 / 坑 664 C locale 字符类按字节）"; }
import re,sys,os,glob
BT = chr(96)                            # 反引号本身经 chr 取：写死会让本尺命中自己这行（坑 619）
br = re.compile(r'\[\^?[^\]\n]*\]')     # 字符类候选（含取补）
legal = re.compile("""[\"'""" + BT + """$\\s]""")   # 成员含引号/$/空白 ⇒ 是 shell 测试括号，不是正则类
def code_part(l):
    out=[]; q=''; i=0
    while i<len(l):
        c=l[i]
        if q:
            if c==q: q=''
            i+=1
            continue
        if c in ("'", '"'):
            q=c; i+=1
            continue
        if c=='#' and (i==0 or l[i-1] not in '$-{'):
            return ''.join(out)
        out.append(c); i+=1
    return ''.join(out)
bad_class=0; bad_bt=0; seen=0
for path in sorted(glob.glob(os.path.join(sys.argv[1], '*.sh'))):
    seen += 1
    for i,l in enumerate(open(path, encoding='utf-8', errors='replace'), 1):
        st=l.strip()
        for m in br.finditer(l):
            s=m.group(0)
            if legal.search(s[1:-1]): continue
            if any(ord(c)>127 for c in s) and re.search(r"(sed|grep|awk)", l):
                print(f"  坑664 命中 {os.path.basename(path)}:{i} 字符类 {s}"); bad_class += 1
        if BT in code_part(l) and not st.startswith('#'):
            print(f"  坑619 命中 {os.path.basename(path)}:{i} 字面反引号（剥引号串与行尾注释后仍在）"); bad_bt += 1
print(f"STATIC4 {seen} {bad_class} {bad_bt}")
sys.exit(1 if (bad_class or bad_bt) else 0)
PY
VF4=$(awk '$1=="STATIC4"{print $2}' "$STF"); VC4=$(awk '$1=="STATIC4"{print $3}' "$STF"); VB4=$(awk '$1=="STATIC4"{print $4}' "$STF")
for v in VF4 VC4 VB4; do chknum "$v" "${!v}"; done
[ "$VC4" = 0 ] && [ "$VB4" = 0 ] || die "文本哨兵实测 字符类非ASCII $VC4 / 反引号 $VB4（须皆 0，尺名：python 逐字符 ord>127）⇒ 见上面命中行"
say "  坑 619+664 文本哨兵：在盘件 $VF4 个｜字符类非 ASCII $VC4 处｜反引号 $VB4 处（尺名：python 状态机，三数落盘 $STF 供 art194 §5 交叉）"
# 语法腿（未闭合引号由 bash -n 抓；逐行引号奇偶尺会误报多行串，本件不采用——坑 665 的教训）
for p in "$0" "$GG/step194.sh" "$GG/art194.sh" "$GG/nc194.sh"; do
  [ -s "$p" ] || die "链件 $p 缺/零字节（坑 536）"
  bash -n "$p" || die "$p 语法不过（尺名：bash -n）⇒ 未闭合引号/括号在这一层就红，不留到实跑"
done
say "  四条链件 bash -n 全过（$0、step194.sh、art194.sh、nc194.sh；未闭合引号由此尺抓）"
# ---- 坑 666：落点越界闸覆盖账（清单唯一来源 = art194.sh 的 CHAIN194，另加一把独立推导尺）----
CHAIN4=$(sed -nE 's/^CHAIN194="([^"]*)".*/\1/p' "$GG/art194.sh" | head -1)
[ -n "$CHAIN4" ] || die "从 art194.sh 抽不到 CHAIN194 清单（尺名：整行锚定 sed）⇒ 两腿没有同一份清单，覆盖账作废（坑 646/653）"
NCHAIN4=$(printf '%s\n' $CHAIN4 | grep -c .)
[ "$NCHAIN4" -gt 0 ] || die "CHAIN194 抽出 $NCHAIN4 件 ⇒ 空清单让下面所有计数恒真（坑 638）"
# 独立推导侧：两代三条链腿 + 三条在用闸门/哨兵 + 本批取证腿驱动
DERIV=""
for g in "$GG"/step19[34].sh "$GG"/close19[34].sh "$GG"/art19[34].sh "$GG"/mb193.sh "$GG"/teeth193.sh "$GG"/order191.sh "$GG"/nc194.sh; do
  [ -f "$g" ] && DERIV="$DERIV $(basename "$g")"
done
NDERIV=$(printf '%s\n' $DERIV | grep -c .)
[ "$NDERIV" -gt 0 ] || die "独立推导侧 0 件 ⇒ glob 没落点，这把交叉尺是空转的（坑 638）"
CDIFF=$(comm -3 <(printf '%s\n' $CHAIN4 | LC_ALL=C sort) <(printf '%s\n' $DERIV | LC_ALL=C sort)); rcCD=$?
[ "$rcCD" = 0 ] || die "comm 交叉尺退出码 $rcCD ⇒ 两条输入流没接上（坑 660）"
[ -z "${CDIFF// /}" ] || die "在用链件清单两把尺不同源（comm -3 差异 [$(tr '\n' ' ' <<<"$CDIFF")]；尺名：art194.sh 的 CHAIN194 vs 本腿 glob 现取 $NDERIV 件）⇒ 清单漏件或 glob 口径变了，覆盖账不可信（坑 666）"
TATCH4=0; MISS4N=0; MISS4=""
for f in $CHAIN4; do
  p="$GG/$f"
  [ -f "$p" ] || die "清单里的 $f 不在盘（尺名：逐件 [ -f ]）⇒ 覆盖账没有被测件（坑 536/638）"
  TATCH4=$((TATCH4 + 1))
  cg=$(grep -c '落点越界' "$p")
  [ "$cg" = 0 ] || continue
  MISS4N=$((MISS4N + 1)); MISS4="$MISS4 $f"
done
[ "$TATCH4" = "$NCHAIN4" ] || die "在盘计数 $TATCH4 ≠ 清单枚数 $NCHAIN4（两把尺同数才许记，坑 648①）"
say "  落点越界闸实测：在用链件 $TATCH4 条（尺名：清单逐件 [ -f ] 计数）｜有闸 $((TATCH4 - MISS4N)) 条｜缺闸 $MISS4N 条[${MISS4:- 无}]"
ISSF=/home/zen/MiaoMeng/tracking/ISSUES.md
[ -f "$ISSF" ] || die "坑账不在盘：$ISSF ⇒ 豁免出处交叉没法做（坑 536）"
PITSEC=$(awk '/^\*\*坑 666/{f=1; next} f && /^\*\*坑 [0-9]/{f=0} f' "$ISSF")
[ -n "$PITSEC" ] || die "坑账里抽不到坑 666 那一节（尺名：awk 行首 **坑 666 到下一个 **坑 数字 之间）⇒ 交叉尺没落点（坑 638）"
if [ "$MISS4N" -gt 0 ]; then
  for f in $MISS4; do
    on=$(grep -cF "$f" <<<"$PITSEC")
    [ "$on" -ge 1 ] || die "缺闸件 $f 在坑 666 节内零点名（尺名：节内 grep -cF 件名 = $on）⇒ 静默豁免就是假覆盖（坑 666）"
    say "  豁免出处 OK：$f 于坑 666 节命中 $on 行（尺名：awk 切片后 grep -cF）"
  done
else
  say "  缺闸 0 件 ⇒ 豁免交叉腿本轮无输入（节已抽出 ${#PITSEC} 字节，只做计数）"
fi


# ---- 红线①自证：在线 harbor-core 双验复读（A13；ONLINE/ON0 起表段已取）----
on1=$(printf '%s|%s' "$(sha256sum "$ONLINE" 2>/dev/null | cut -c1-16)" "$(stat -c %Y "$ONLINE" 2>/dev/null)")
if [ "${ON0:-}" != "$on1" ]; then
  die "在线 $ONLINE 指纹 ${ON0:-起表未取} → $on1：本腿不许碰在线件，撞红线（真正有牙的是收盘复验，坑 621 同源）"
fi
say "  在线件指纹复验 OK（$on1，与起表逐字同）"

chown zen:zen "$LOG" "$O/facts.close194.json" "$O/faces.close194.now" "$O/static.close194.txt" "$O/tree194.cand" "$O/order191.teeth.head.tmp" "$MAN194" 2>/dev/null
DONE=1
# ---- 判定行（B14）：分段数组 + 实测段数，不写死计数（坑 648①/666）----
#   段内禁用竖线「｜」：段数尺用 gawk -F'｜'（批 191 §13 已验 gawk 5.4.1 在 LC_ALL=C 下按**字符**切分，
#   与坑 664 的 sed/grep 取补类按**字节**不是一回事）⇒ 谁在段里手滑加一条竖线，段数闸当场红。
SEG=(
  "改动集现取 ${NQ} 件全落 tools/refactor-gate/（src//verify 前缀 ${N_SRCV} 件、界外 ${N_OUT} 件、注入痕 ${nMark} 处，三判据皆 0）"
  "跨腿归因 step194 点名 ${NS} 件==它自报 ${S_NCHG} 件、收盘期净新增 ${NNEWONLY} 件、撤掉 ${NLOST} 件、${IDENT}（它的 HEAD ${S_HEAD} 经 merge-base 验为当前 ${HEAD7} 的祖先）"
  "盘上==HEAD ${NHIT}/${NQ} 件逐件 sha 对拍 + 未提交 ${NWT} 条 + 三账 ${LOCK_GOT}/${TLOCK_GOT}/${LD_GOT} 与 tunnel ${TLINES_GOT}行/${TSHA_GOT} 与发布点 ${pub_lh}/${pub_oc} 行号表[${PUBLINES}] 零动（现取==AGENTS 锚==step194 抽取三路同）"
  "Tag 未入树（主仓 src/common/tag 经 [ -e ] 实测不存在、common.tag 引用 ${TAGREF} 件只回显、#71 三选项裁决待业主）+ 副本正向落点 ${TAGCOPY}/src/common/tag/tag.cj 在盘（若搬进过树本尺抓得到，坑 638）"
  "nc194 六臂三路同 ${NC_NV}/${NC_TRACE}/${NC_DRV}（==锚 ${NC194_WANT}）臂名逐字点名 + 越界 ${NC_Q0}→${NC_Q1} 条/${NC_QL0}→${NC_QL1} 行 与 R2 +${NC_QDP} 对/+${NC_QDW} 边 == step194 判定行抽取 + 主仓边界收盘现采 == 锚 ${BV0}（副本 28 不许入账）"
  "ORDER191 ${ON} 臂 通过 ${OP} 失败 ${OF}（==驱动实测 ${NDRV}==锚 ${ORDER191_N}）+ 牙串 ${ont} 条 sha12=${TE_SHA12}==批 189 固化盘"
  "基线键序 ${WANT_KEYS} 键方向不改 + ${PND} 个钉死键与收盘现采同值 + 越界 0 键（head/dirty 只回显，dirty 与 §2 未提交 ${NWT} 条互印）"
  "三面 ${SHA185}/${SHA189}/${SHA190} 一字不换 + 面树 ${VF} 件/面件 ${VA}/锚 ${VNANCH} 条、起点后漂动 ${VD} 件、指纹 cmp=SAME、批 190 侧交叉 cmp=${XPRE}（坑 652：本批是首代固化）"
  "全量三轮 pass=${PASSGOT} fail=0 唯一（${np} 种；对照基数 ${FULL_BASE}+净增 ${S_PLUS}==期望 ${EXPECT_FULL}）+ 冒烟 ${SPASS}/轮×${nsmoke} 轮 + teeth190a 三口径 ${narm}/${nred}/${nokf}"
  "记录件 ${RECDOC} 固化串 ${nf} 条双侧命中（文档有 + 本批日志逐字有）+ 表行 ${ntbl} 条 sha256-12 与盘上对拍全中 + TBD-194 占位 ${ntbd} + 旧锚 ${OLDANCHOR_TUNNEL} 冻结未回填"
  "起点盘 tree192 ${MN} 条漂离实测 ${MDR} 条 + tree194 ${NMAN4} 条 ${MANST} + 作废盘对照整行差 ${B4LD} 行/${B4NWHO:-0} 件（尺名：comm -3 与 sort -u 双尺，逐件点名在 §10 改动集 ${NADD4} 件内）"
  "工件 ${NART} 枚==art193 清单行 ${NHEAD4} 且实算==SUMS==批 190 出货锚三向等值、mtime 早于起表（本批不重建、不落 beta1、SHA256SUMS 只读）"
  "台架↔仓内 ${n8} 件走账（待登记 ${nUNREG}、待回灌 ${nSINGLE}、文档单侧 ${ndoc}）+ nc194.sh 单侧点名 ${NSHA4}/${NLINE4} 行==本批现取锚"
  "文本哨兵 在盘 ${VF4} 件、字符类非 ASCII ${VC4} 处、反引号 ${VB4} 处（坑 619/664/665）+ 四条链件 bash -n 全过 + 落点越界闸 ${TATCH4} 件缺 ${MISS4N} 件（坑 666 豁免逐件点名）"
  "在线 harbor-core 未碰（${on1} 与起表逐字同）+ 落点 $(date +%T)"
)
JPRE="CLOSE194: OK 取证批不入树"
JLINE="$JPRE"
for s in "${SEG[@]}"; do JLINE="$JLINE｜$s"; done
NSEGWANT=$(( ${#SEG[@]} + 1 ))
NSEG=$(printf '%s' "$JLINE" | gawk -F'｜' '{print NF}')
chknum NSEG "$NSEG"
# 判定行必须恰一行（坑 648）
[ "$(printf '%s\n' "$JLINE" | grep -c '^CLOSE194: OK ')" = 1 ] || die "判定行含换行或不以 CLOSE194: OK 起头 ⇒ 抽取没整行锚定（坑 648），此行不得作收盘锚"
[ "$(printf '%s' "$JLINE" | wc -l)" = 0 ] || die "判定行含换行（坑 648），此行不得作收盘锚"
[ "$NSEG" = "$NSEGWANT" ] || die "判定行段数实测 $NSEG ≠ 数组枚数+首段 $NSEGWANT ⇒ 有人在段里加了竖线或段丢了（尺名：gawk -F'｜' NF，坑 648②/666 段数尺）"
# 锚唯一性（坑 648② 同行重复段版本：grep -c 数行不数段，一律 grep -aoF | wc -l）
ANCH4=( "净额恒等式 " "盘上==HEAD " "三账 " "Tag 未入树" "nc194 六臂三路同" "ORDER191 " "牙串 " "三面 " "全量三轮 pass=" "记录件 " "起点盘 tree192 " "工件 " "文本哨兵 " "落点越界闸 " "在线 harbor-core 未碰" )
nanch=0; nanchbad=0
for a in "${ANCH4[@]}"; do
  nanch=$((nanch + 1))
  oc=$(printf '%s' "$JLINE" | grep -aoF -- "$a" | wc -l)
  [ "$oc" = 1 ] || { say "  FATAL 锚「$a」在判定行里出现 $oc 次（尺名：grep -aoF 出现次数，须恰 1；第 $nanch/$(( ${#ANCH4[@]} )) 条）⇒ 文案重了或漏了（坑 648②）"; nanchbad=$((nanchbad + 1)); }
done
[ "$nanch" = "${#ANCH4[@]}" ] || die "锚循环实测 $nanch ≠ 清单枚数 ${#ANCH4[@]}（两把尺同数才许记，坑 648①）"
[ "$nanchbad" = 0 ] || die "判定行锚唯一性红 $nanchbad/$nanch 条 ⇒ 判定行文案漂了，不许作收盘锚"
# 判定行**反抽自证**（坑 648② + 坑 662 + 坑 668）：把要印的等式与关键读数从 JLINE 里整行锚定抽回来现算，
#   然后钉回**更早的冻结出处**（§0 的 step194 抽取常量 `S_*`、§1 的冻结串 `$IDENT`），
#   而**不是**钉回同刻插值的活变量——`SEG` 数组在打印前一刻才插值，抽回来再和 `$PASSGOT`/`$NC_Q0`
#   比是「两侧同出一个变量」的恒真式（坑 638 第四次同族，本批首版就是这么写的）。
IDS=$(printf '%s\n' "$JLINE" | grep -oE '净额恒等式 [0-9]+\+[0-9]+==[0-9]+')
[ "$(printf '%s\n' "$IDS" | grep -c .)" = 1 ] || die "JLINE 里的净额恒等式抽出不止一条或零条（实测 [$IDS]，尺名：grep -oE 整串锚定）⇒ 判定行文案漂了（坑 648②）"
set -- $(printf '%s' "$IDS" | sed -E 's/净额恒等式 ([0-9]+)\+([0-9]+)==([0-9]+)/\1 \2 \3/')
[ "$#" = 3 ] || die "恒等式三数抽取后参数个数为 $#（原文 [$IDS]）⇒ 抽取错位（坑 646）"
[ "$(( $1 + $2 ))" = "$3" ] || die "判定行自己的等式不自洽：[$IDS]（尺名：反抽三数后 $1+$2 现算）⇒ 变量在 §1 之后被覆写（坑 662）"
[ "$1" = "$NS" ] || die "判定行 step194 点名件数 $1 ≠ §1 现算并自报 $NS ⇒ JLINE 插值时 NS 已不是 §1 那个数（坑 662）"
[ "$2" = "$NNEWONLY" ] || die "判定行收盘期净新增 $2 ≠ §1 现算 $NNEWONLY（尺名：反抽）⇒ 同一把尺两个值（坑 646）"
[ "$3" = "$NQ" ] || die "判定行现取改动集 $3 ≠ §1 现取 $NQ ⇒ 同一把尺两个值（坑 646）"
PG4=$(printf '%s' "$JLINE" | sed -nE 's/.*全量三轮 pass=([0-9]+) fail=0 唯一.*/\1/p' | head -1)
chknum PG4 "$PG4"
[ "$(printf '%s' "$JLINE" | grep -aoE '全量三轮 pass=[0-9]+ fail=0 唯一' | wc -l)" = 1 ] || die "全量串在判定行里不止一次或零次（尺名：grep -aoE 出现次数）⇒ 反抽值不可信（坑 648②）"
[ "$PG4" = "$S_PASS" ] \
  || die "判定行 pass=$PG4 ≠ §0 从 step194 判定行抽的冻结常量 $S_PASS（§7 现取 $PASSGOT；尺名：反抽 JLINE）⇒ 收盘腿与入树腿不同轮或变量被覆写（坑 662/668；本腿首版比的是同刻插值的 \$PASSGOT，恒真无牙）"
FTRIPLE=$(printf '%s' "$JLINE" | sed -nE 's/.*对照基数 ([0-9]+)\+净增 ([0-9]+)==期望 ([0-9]+).*/\1 \2 \3/p' | head -1)
[ "$(printf '%s' "$JLINE" | grep -aoE '对照基数 [0-9]+\+净增 [0-9]+==期望 [0-9]+' | wc -l)" = 1 ] \
  || die "判定行里「对照基数 …==期望 …」出现 $(printf '%s' "$JLINE" | grep -aoE '对照基数 [0-9]+\+净增 [0-9]+==期望 [0-9]+' | wc -l) 次（尺名：grep -aoE 出现次数，须恰 1）⇒ 反抽值不可信（坑 648②）"
set -- $FTRIPLE
[ "$#" = 3 ] || die "对照基数三数抽取后参数个数为 $#（原文 [$FTRIPLE]）⇒ 抽取错位（坑 646）"
for v in 1 2 3; do chknum "对照基数第 $v 数" "${!v}"; done
[ "$(( $1 + $2 ))" = "$3" ] || die "判定行自己的对照算式不自洽：[$FTRIPLE]（尺名：反抽三数后 $1+$2 现算）⇒ 变量在 §7 之后被覆写（坑 662）"
[ "$1" = "$S_BASE" ] || die "判定行对照基数 $1 ≠ §0 冻结 $S_BASE（§7 现取 $FULL_BASE）⇒ 两腿读的对照件不同版本（坑 652/668）"
[ "$2" = "$S_PLUS" ] || die "判定行净增 $2 ≠ §0 冻结 $S_PLUS ⇒ 面增减定性漂了（坑 668）"
[ "$3" = "$S_PASS" ] || die "判定行期望 $3 ≠ §0 冻结 $S_PASS ⇒ 期望常量与实印不是同一轮（坑 668）"
read -r J_Q0 J_Q1 J_QL0 J_QL1 <<<"$(printf '%s' "$JLINE" | sed -nE 's/.*越界 ([0-9]+)→([0-9]+) 条\/([0-9]+)→([0-9]+) 行.*/\1 \2 \3 \4/p' | head -1)"
for v in J_Q0 J_Q1 J_QL0 J_QL1; do chknum "$v" "${!v}"; done
U4ANCH="越界 ${NC_Q0}→${NC_Q1} 条/"
[ "$(printf '%s' "$JLINE" | grep -aoF -- "$U4ANCH" | wc -l)" = 1 ] \
  || die "判定行里「$U4ANCH」出现次数 $(printf '%s' "$JLINE" | grep -aoF -- "$U4ANCH" | wc -l)（须恰 1，尺名：grep -aoF 出现次数）⇒ 越界读数有歧义，反抽值不可信（坑 648②/664）；本批死过一次：锚写裸串「 条/」时与冒烟段的「$SPASS 条/轮」撞成两次，当场红 ⇒ 唯一性锚必须带值而不只钉分隔符"
{ [ "$J_Q0" = "$S_Q0" ] && [ "$J_Q1" = "$S_Q1" ] && [ "$J_QL0" = "$S_QL0" ] && [ "$J_QL1" = "$S_QL1" ]; } \
  || die "判定行越界两读 $J_Q0→$J_Q1/$J_QL0→$J_QL1 ≠ §0 从 step194 抽的冻结值 $S_Q0→$S_Q1/$S_QL0→$S_QL1（§7 现取 $NC_Q0→$NC_Q1/$NC_QL0→$NC_QL1；尺名：反抽 JLINE 整行锚定）⇒ 变量在 §7 之后被覆写或两腿不同轮（坑 662/668；本腿首版比同刻的 \$NC_Q0，恒真无牙）"
MLD=$(printf '%s' "$JLINE" | sed -nE 's/.*整行差 ([0-9]+) 行\/([0-9]+) 件.*/\1 \2/p' | head -1)
[ "$(printf '%s' "$JLINE" | grep -aoE '整行差 [0-9]+ 行/[0-9]+ 件' | wc -l)" = 1 ] \
  || die "判定行里「整行差 … 行/… 件」出现 $(printf '%s' "$JLINE" | grep -aoE '整行差 [0-9]+ 行/[0-9]+ 件' | wc -l) 次（尺名：grep -aoE 出现次数，须恰 1）⇒ 反抽值不可信（坑 648②）"
set -- $MLD
[ "$#" = 2 ] || die "作废盘对照两数抽取后参数个数为 $#（原文 [$MLD]）⇒ 抽取错位（坑 646）"
for v in 1 2; do chknum "作废盘对照第 $v 数" "${!v}"; done
[ "$(( 2 * $2 ))" = "$1" ] \
  || die "判定行里作废盘对照「整行差 $1 行 / $2 件」不满足 行=2×件（尺名：反抽两数现算）⇒ §10 那把 comm 尺与判定行不是同一轮（坑 668 同族：报告数与判据数分叉）"
say "$JLINE"
grep -q '^CLOSE194: OK ' "$LOG" || { echo "FATAL 判定行没落盘（坑 179③：逐行 tee 后仍要现盘复核）LOG=$LOG"; exit 1; }
say done
exit 0
