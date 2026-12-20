#!/bin/bash
# 批 190 收盘腿（脚本号 = 批号 + 3 ⇒ 193）：**双零改动批**的收盘自证。
#   定性：src 与仓外面树 /home/zen/MiaoMeng/verify 两棵树**零字节改动**（红线① 闸门实测读侧收益
#   上界只有 gperf 分辨力的四成 ⇒ 本批不动数据面，证据 = records/READSIDE-193-107.md）；
#   全部改动落在 tools/refactor-gate/ 之下（件数由 git diff --name-only 7f64c8c..HEAD 现取，
#   7f64c8c = 批 190 预备提交，其后 ee379aa / 5ebdf95 / f3ec0e4 三提交）。
#   因此工件**不重建**：本腿 §7 问的是"工件仍然等于批 189 出货态"（mtime 判据 = 早于本腿起表），
#   与批 189 收盘腿 §7（close192.sh:607-625，"工件起点未漂、漂不漂由 art 腿实测"）方向相反。
#
# fork 自 /home/zen/cjtmp/gate/close192.sh（698 行，批 189 收盘腿）；十节结构逐节对照。
# 相对 close192 的变更点（逐条带 close192 行号出处）：
#   A1 守卫段升级（close192.sh:93-99 只有 root+flock，无落点前缀自证）：本件按 step193.sh:36-55 /
#      art193.sh:67-75 的 H1 形——id → 落点前断言（坑 656）→ flock → 才 mkdir/:>$LOG/say；
#      两条 FATAL 走裸 echo（此刻 $LOG 不存在，坑 179③）。
#   A2 互斥等待（close192 全文无 BUSY_PATS 腿——工单说"照抄 close192"但现件实测没有，
#      本件改从 step193.sh:98-113 / art193.sh:90-109 取列表，pgid+$$ 双自排除保留，坑 435/454），
#      并加批 190 的 mb193\.sh$ / bench193[.]bin$ / teeth193\.sh$。
#   A3 §1 改动集换形（close192.sh:131-247）：批 189 是"三 src + 两面注释"⇒ 锚表 pre/post、
#      "sha 必须换"方向①、注释-only strip 等式、BAK 六件账全删（双零批没有改前/改后两态，
#      也没有可证的 numstat）；替换为本批形状——git diff $BASE..HEAD 全落 tools/refactor-gate/、
#      src//verify/ 前缀 0 件、**盘上工作区 == HEAD 提交态**（新增，见 A9）。
#   A4 §2 NC 读数复查（close192.sh:249-276）：臂账自洽逻辑一字不改地沿用（无写死数字）；
#      新鲜度仍靠 §0 的 "-nt baseline.json"（本批未重采基线，批 189 的绿仍有效）。
#   A5 §2b 顺序哨兵（close192.sh:278-331）→ 本件 §4：三锚只引**串**不引时刻（AGENTS 坑 656：
#      批 189 的 order191.log 时刻已不可复原；本批 order191.sh 守卫序修复后已 root 重跑九臂，
#      现盘 out/order191.log 是批 190 的）；close192.sh:303 "LEG==HEAD:order191.py" 已随入仓失效
#      （批 189 收盘后 order191.py 新尺已登记入仓，实测 HEAD blob==台架 afba6f6d2b93）⇒
#      换成"台架 order191.py == HEAD 同字节 + 旧尺 legacy != 新尺"两条现取。
#      牙串账新增第三路：records/order191.teeth.189.txt（批 189 收盘固化 8 条）与现盘 cmp 全等。
#   A6 §3 基线方向性（close192.sh:391-436）→ 本件 §5：判据不变（50 键是设计、非 head 键与
#      收盘重采同值、head 只回显、写法 round-trip、records==out 逐字节）；对照件 pre191 的语义
#      注释保留（坑 652：pre<号> 是"那一批开工前"不是"本批起点"）。
#   A7 §4 面锚点（close192.sh:438-502）→ 本件 §6：三面 sha 不换 + 条数/分组尺 + ruleset/mutex
#      算式照抄；**新增面树整体指纹腿**——复用 step193.sh:199-214 固化的 out/faces.pre193.txt
#      （批 190 开工起点锚，坑 652 注明其身份），close 侧另生成现取盘逐字节对拍 + 条数三路交叉
#      （find 实测 / 锚行数 / step193 判定行抽取值）。面树在仓外，git 改动集照不到它。
#   A8 §6 全量/冒烟/反证（close192.sh:580-604）→ 本件 §7：冒烟串改按 step193.sh:378 的实印形
#      （含「（尺=VERIFY_ONLY=190A 现跑实印）」中缀，不是 step192 的裸 "smokeN pass="）；
#      新增 mb193 / teeth193 两条本批证据腿（判定串只引串 + 臂数三路交叉 + run 实印 30 行）；
#      teeth190a 起点 sha==TUN_PRE 的 die 退为**只回显**（出处是批 188 的 BAK 锚表，本批无该表，
#      硬比会拿批 188 的 pre 冒充批 190 的起点）；g0 对照件从 g0.log.pre192 换成 g0.log.pre193。
#   A9 新节 §8「盘上工作区 == HEAD 提交态」+ §10 树指纹换向：tree192.manifest 28 条本批必须
#      **全部未漂**（漂离数由比对实测计数、不沿用上一批写死值，AGENTS 树指纹条 + 坑 648①），
#      而 28 条只覆盖 src 侧 ⇒ 本批真正动过的台架/记录件补"逐件 git show HEAD:<path> 盘上对拍"，
#      否则"起点未漂"对改动件恒真 = 假白名单（AGENTS 明令教训）。是否另立 tree193.manifest =
#      TODO-T3（见下）。
#   A10 §7 工件（close192.sh:606-625）→ 本件 §11：方向反转 + 锚源从 art191.log 换成 **art192.log**
#      （批 189 出货腿，出处 art193.sh:194-198 同锚）；新增 mtime<起表 判据（重建批问"起点未漂"，
#      沿用批问"仍等于上批出货态"）；四方同串/台账/链核重活明确留给 art193（art193.sh:152-276），
#      收盘腿不抢工件腿职责（坑 649 顺序耦合）。
#   A11 §8 台架↔仓内（close192.sh:627-676）→ 本件 §12：CMP 清单并入批 190 件；close192 的
#      "CMP 块与 step192 逐字节同源"腿删除——step193.sh 实测不带 CMP-BEGIN 块（它用 PAIRS 五对，
#      step193.sh:261-283），同源性改由 §4 台架 order191.sh==仓内 + 改动集全在 tools/ 下承担；
#      "待登记"三件套（step193/close193/art193）批 190 实测无 b190 交付定稿目录 ⇒ TODO-T2。
#   A12 §2c 记录件双侧回查（close192.sh:333-389）→ 本件 §9：RECDOC 换 READSIDE-193-107.md
#      （批 190 记录件）；固化串只留**该文档实际承诺**的本批串（MB193/闸门/TEETH193 全行 +
#      E_decoy + bench193 sha），批 189 的 ORDTEETH 固化对不迁移；新增"文档表格 sha256-12
#      ↔ 盘上文件"逐行现取对拍（该表即本批四件的新锚，出处 READSIDE §表 + 坑 655 口径更正段）。
#   A13 在线 harbor-core 红线自证（close192 无此腿；照 art193.sh:84-87/291-293）：开工/收盘各取
#      一次 sha|mtime 指纹，两值必须逐字同——本腿全程只读，这是给审计的"没碰"证据。
#   A14 主审逐行审后的四处修正（收盘实跑前落笔，每条问的都是"这条判据自己会不会骗人"）：
#      ① §0 order191 段的 die 消息引用了当时还没赋值的 ${ON}（要到 §4 才绑定）⇒ set -u 下红分支会
#         崩在 unbound variable 而不是印出预定红因（坑 654/179③），改成只引已绑定的 $S_ONT/$S_ON。
#      ② §1 注入痕是"命中须为 0"型探针却没有落点自证（close192.sh:151 同缺＝沿袭缺陷，坑 638/653）
#         ⇒ 改成逐串双尺：同一 token 必须在台架侧命中 >0 个文件、在真树/面树侧命中 0，串账现取全印。
#      ③ §1 的 [ "$NQ" = "$S_NCHG" ] 与「记录件须逐字引用本轮 round 行」(§9 TODO-T1) + 「工作区须干净」
#         (§2) 三者互斥成环 ⇒ 硬等值会让本腿当批永红；改为带出处的**归因放行**（坑 637 同口径）：
#         抽 step193 自己的 HEAD，断言祖先关系 + 收盘期动件全落 tools/refactor-gate/ + 净额恒等式
#         （|B|==|A|+|NEW\A|，直接加 NNEW 会因"收盘期改老件"假红）+ step193 轮的件一条没被撤掉。
#      ④ §5 基线判定痕把键数写死成"50 键"而 WANT_KEYS 是传参（坑 648①）⇒ print 随 want 插值，
#         下游 sed/grep 锚同步换成 `基线 [0-9]+ 键：`，否则改键数时这条腿假红、判定痕假白。
#   A15 §0 沙箱干跑（G 同值、日志只写 close193.dry.log）实测揪出三条**跑前看不出来**的洞：
#      ① SELFTEST 探针宽松串假红：step193.sh:258 的现盘账行写着「…、[SELFTEST]=无」——
#         "声明自己没有"的说明串被裸 grep -F 命中 ⇒ 入树版当批永红。改行首锚 ^\[SELFTEST\]
#         （标记本体由 step193.sh:105 印在行首），并两路并报数留痕。**立坑 659**。
#      ② 判定行中段抽取全部没锚行首：`s/｜三账 …/` 只替换命中段、**前缀原样保留**，
#         `read` 于是把 "STEP193:" 当成第一个字段 ⇒ chknum 当场红（这条有牙，是它把洞暴露的）。
#         七处中段抽取统一补 `^.*`（greedy 前缀 + 锚唯一，判定行每段只出现一次）。
#      ③ 新加的 comm 差集最初写成 `comm -23 <<<a <<<b`：两个 here-string 都指 stdin、只有后者生效
#         ⇒ comm 报 missing operand 且输出**空** ⇒ "收盘期没撤件"这条判据静默恒绿 = 假白名单。
#         改进程替换 + 现取退出码断言 + 输入非空断言。**立坑 660（多流命令禁双 here-string）**。
#   A16 §5 全链干跑实测的第二条假红：`hand` 只豁免 head，而 gate.py 还印 `dirty`（采集那一刻工作区
#      是否脏）。批 189 入库时链件未提交 ⇒ 基线 dirty=True；批 190 收盘前已 commit ⇒ 现采 False ⇒
#      非 head 键越界 1 条（['dirty']）当批永红。改法不是"再多豁免一个键"，而是把 head/dirty 一起
#      定性为**环境快照键**，并给 dirty 补一条**独立印证**（现采 dirty 必须 == (§2 未提交条数 ≠ 0)）
#      ——豁免若不带印证就是白名单。close192.sh:400 同形，批 189 侥幸同值而已 ⇒ 立 **坑 661**，
#      下批 step194/close194 若沿用该式必须同时改。
#   A17 首次**实跑**才暴露（干跑三轮都止于 §9 之前，而 §13 文本哨兵是最后一条腿）：本件 §9 的表行抽取
#      与 die 文案里留了字面反引号——一处是单引号安全态被"纯文本 grep 分不清引号嵌套"顺带钉住，
#      另一处在 die 的双引号串里（真洞：只在报红时执行，红因会被命令替换吞掉）。处置：全件不留
#      一个字面反引号（注释行另有 §13 的 # 起首豁免），BT=printf 定在起表段、四处改走 ${BT} 或「」。
#      **坑 619 第四次复发登记**，新口径是执行序而非文案规约：文本类哨兵（反引号 / 裸美元符 / 未闭合引号）
#      不许排在链尾等实跑，写完链件第一件事是把这几把尺抠出来单独干跑（只读文件、不跑被测件，成本近乎零）。
#
# 纪律（全程有效）：sha12 = sha256sum | cut -c1-12，**不是 sha1sum**（坑 655）；判定行计数一律
#   现取插值（坑 648①）；从自己印的行里再抽数 = 整行锚定捕获组 + 单值断言 + 判定行单行断言
#   （坑 648②）；"命中须为 0"的探针先断言探针在盘上有落点（坑 638）；die 不进 $()（坑 179③）；
#   跨批日志只引串（坑 651/656）；pre<号> 件注明是哪一批的起点（坑 652）；印计数必带尺名（坑 655）；
#   零字节/缺件即 FATAL（坑 536）；绿必须带牙（坑 489）；前置不齐不记绿（坑 499/649）；
#   root 启动、跑测经 runuser（坑 468/529）；台架↔仓内逐字节（坑 542）；采集件比树旧即 FATAL（坑 631）。
#
# TODO（拿不准的口径不自拍，全文另见最终报告）：
#   TODO-T1 §9「三轮实印必须被记录件逐字引用」：close192.sh:376-381 原样腿。现盘 READSIDE-193-107.md
#     （批 190 提交 f3ec0e4 时定稿）**没有** g0 round 行引用——step193 §5 的 g0.log 是收盘期才产出的。
#     选择①保持严格（本默认 CLOSE193_REQ_ROUNDS=1）：本腿当批红，逼主审在收盘文档追加引用后复跑；
#     选择②置 0 降级为回显：文档侧欠一笔"观测面同源"，下批补。两害相权请主审拍板，本件不改文档。
#   TODO-T2 §12「待登记三件套」：批 189 用 DEL=/home/zen/cjtmp/b189 三方对拍（close192.sh:660-667），
#     批 190 实测无 b190 目录 ⇒ 默认 CLOSE193_DEL 为空 = 未登记只回显点名；若主审建交付定稿目录，
#     同行前缀赋值即可升级回 close192 语义。风险：回显版对"跑的不是定稿"不设防。
#   TODO-T3 §10「盘号」：批 190 src 零改 ⇒ tree192.manifest 仍是全绿起点，本件默认**不**新建
#     records/tree193.manifest；下批 close194 若照惯例取 PREV=tree193.manifest 会缺件（选择①改其
#     PREV 指 192，盘号从此与脚本号脱钩；选择②本件补一份同字节 193 盘，代价是"193 盘"误导为
#     批 190 有 src 账）。请主审定，默认按"不建 + 判定行点名沿用 192"。
#   TODO-T4 §0 rid↔判定行关联：step193.sh 的 OK 判定行**不含 rid**（step193.sh:385；trap 兜底行才含，
#     step193.sh:384）。本腿用"日志唯一 OK 行 + 比 rid 文件新 + 无 NEEDS-LOOK/ABORT"做代理，
#     极端情形（同日复跑且 rid 未更新）识别不了。两选择：①下一批改 step193 把 rid 打进 OK 行
#     （动执行件，须与仓内同笔）；②维持代理（本件现状）。不改本批任何既有件。
set -u
export LC_ALL=C

# ---- 守卫①：root（先于一切副作用，坑 529/179③；此刻 $LOG 不存在，FATAL 不走 say）----
[ "$(id -u)" = 0 ] || { echo "CLOSE193: FAIL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
G=${G:-/home/zen/cjtmp/gate}
O=$G/out
LOG=$O/close193.log
EXPECT=${CLOSE193_EXPECT:-/home/zen/cjtmp}
# ---- 守卫②：落点前缀自证（坑 656：只 cd 到沙箱不等于落点在沙箱，产物全由 $O 派生）----
case "$O" in
  "$EXPECT"/*) : ;;
  *) echo "CLOSE193: FAIL 落点越界（坑 656）O=$O 不在前缀 $EXPECT 内；沙箱跑请同行前缀赋值 G=… 或 CLOSE193_EXPECT=…"; exit 1 ;;
esac
# ---- 守卫③：并发互斥（坑 435）----
exec 9>/tmp/close193.lock
flock -n 9 || { echo "CLOSE193: FAIL 已有另一条 close193 持锁 ⇒ 坑 435 不许并发"; exit 1; }
mkdir -p "$O"; : > "$LOG"
say(){ printf '%s\n' "$*" | tee -a "$LOG"; }
die(){ say "CLOSE193: FAIL $*"; exit 1; }
DONE=0
trap 'rc=$?; [ "$DONE" = 1 ] || printf "CLOSE193: FAIL (异常退出 rc=$rc @%s，判定行由 trap 兜底，坑 561/580)\n" "$(date +%T)" | tee -a "$LOG"' EXIT
T0=$(date +%s)   # 起表时刻：§11 工件 mtime 判据的基准（沿用批方向，见 A10）
# 反引号一律经此变量取值：字面反引号写进双引号串会被 bash 当命令替换（坑 619），
# 而 §13 的文本哨兵是纯文本 grep、分不清单引号安全态 ⇒ 全件不留一个字面反引号才不假红。
BT=$(printf '\140')
# 红线①自证（A13）：起表先取在线 harbor-core 指纹（只读），收盘复验——照 art193.sh:84-87/291-293
ONLINE=/home/zen/MihomoHarbor/build-linux/harbor-core
ON0=$(printf '%s|%s' "$(sha256sum "$ONLINE" 2>/dev/null | cut -c1-16)" "$(stat -c %Y "$ONLINE" 2>/dev/null)")

# ---- 路径与常量锚（每条注出处；判定一律"现取 + 与锚比对"）----
K=${K:-/home/zen/MiaoMeng/miaomeng}
V=/home/zen/MiaoMeng/verify
S=$V/src
GG=$K/tools/refactor-gate/gate
REC=$K/tools/refactor-gate/records
GST=$K/tools/refactor-gate/stage
ART=/home/zen/MiaoMeng/artifacts/beta1
DEL=${CLOSE193_DEL:-}                       # TODO-T2：批 190 实测无 b190 定稿目录
BASE=${CLOSE193_BASE:-7f64c8c}              # 批 190 预备提交（任务书 + git log 实测：ee379aa/5ebdf95/f3ec0e4 在其后）
SRC174=src/tunnel/tunnel.cj
FACE185=$S/t_realnest185.cj
FACE189=$S/t_matchlock189.cj
FACE190=$S/t_snapshot190.cj
MAN192=$REC/tree192.manifest                 # 批 189 收盘固化的 28 条盘（AGENTS"批 189 起的新锚"段）
FACES=$O/faces.pre193.txt                    # 批 190 开工起点的面树指纹（step193.sh:199-214 新建固化；坑 652）
RECDOC=${RECDOC:-$REC/READSIDE-193-107.md}   # 批 190 记录件（红线① 闸门定案）
SHA185=${SHA185:-aff532c3dbb6}               # AGENTS 批 183 起；step193.sh:81 同锚
SHA189=${SHA189:-59634405ec69}               # AGENTS 批 187 起；step193.sh:82
SHA190=${SHA190:-756aa1daa8a8}               # AGENTS 批 188 起；step193.sh:83
WANT185=${WANT185:-40}                       # close192.sh:69（批 184 补牙后 17/2/7/11/3）
WANT189=${WANT189:-26}                       # close192.sh:70（八组尺 3/3/4/3/2/4/4/3）
WANT190=${WANT190:-35}                       # close192.sh:71（六组尺 3/12/4/5/7/4）
WANT_RSCHK=${WANT_RSCHK:-24}                 # close192.sh:72
WANT_MUCHK=${WANT_MUCHK:-9}                  # close192.sh:73
WANT_KEYS=${WANT_KEYS:-50}                   # judge.py:51 BASELINE_EXEMPT（坑 636）；close192.sh:74
WANT_LOCK=${WANT_LOCK:-730}                  # AGENTS 批 190 段「三账不动」；step193.sh:78
WANT_TLOCK=${WANT_TLOCK:-25}                 # 同上；step193.sh:79
WANT_LD=${WANT_LD:-0}                        # S_lockdial 基线 0（AGENTS：新增即红）；step193.sh:80
WANT_FILES=${WANT_FILES:-481}                # close192.sh:78（本批 src 零字节 ⇒ 件数账同值）
WANT_NPUB=${WANT_NPUB:-6}                    # 发布点行级 6（AGENTS：行级 6 / 字面 6 / 出现 8）
WANT_TLSHA=${WANT_TLSHA:-581983240380}       # AGENTS 批 189 收盘锚（本批不许漂）
WANT_TLINES=${WANT_TLINES:-1337}             # 同上
EXPECT_FULL=${EXPECT_FULL:-15659}            # AGENTS 批 188 起基线且批 189/190 均 15659；§0 现取交叉
TEETH_SHA_WANT=${TEETH_SHA_WANT:-c180609b2f4e}   # AGENTS 批 189 收盘 + 现盘实测（step193.sh:85）
ORDER191_N=${ORDER191_N:-9}                  # 九臂（AGENTS 批 189 条目；§4 另与驱动实测交叉）
# 顺序哨兵的三条串锚——**只引串不引时刻**（AGENTS 坑 656 明令；出处 = 批 190 root 重跑后的现盘
# out/order191.log，串本身是批 189 立形的逐字延续）
S_ARMS='臂数 9 通过 9 失败 0'
S_GUARD='[GUARD] 现树 tunnel.cj sha12=581983240380 期望=581983240380 行数=1337 发布点行级=6'
S_VERD='ORDER191: OK 9 臂'
OLDANCHOR_TUNNEL=${OLDANCHOR_TUNNEL:-813d359817cf}   # 批 188 旧锚，冻结处直查用（AGENTS：不要回填；close192.sh:83）
REQ_ROUNDS=${CLOSE193_REQ_ROUNDS:-1}         # TODO-T1：默认严格（close192.sh:376-381 原口径）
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

# ---- 守卫④：与全量/性能腿互斥（A2；列表 = step193.sh:100-101 ∪ art193.sh:101-103 + teeth193）----
MYPG=$(ps -o pgid= -p $$ | tr -d ' ')
busy(){ local p g; for p in $(pgrep -f "$1"); do [ "$p" = "$$" ] && continue; g=$(ps -o pgid= -p "$p" 2>/dev/null | tr -d ' '); [ -z "$g" ] && continue; [ "$g" = "$MYPG" ] && continue; return 0; done; return 1; }
BUSY_PATS=( 'run_gate\.sh g0$' 'step[0-9]+[a-z]*\.sh$' 'close[0-9]+[a-z]*\.sh$' 'chain1[0-9][0-9]perf\.sh$'
            'load1[0-9a-z]*\.sh$' 'quiet1[0-9]+\.sh$' 'teeth[0-9]+[a-z]*\.sh$' 'nc[a-z]*[0-9]+\.sh$'
            'order191\.sh$' 'mb193\.sh$' 'bench193[.]bin$' 'teeth193\.sh$' )
anybusy(){ local p; for p in "${BUSY_PATS[@]}"; do busy "$p" && return 0; done; return 1; }
say "== 守卫) 落点/互斥 =="
say "  落点 O=$O LOG=$LOG 前缀要求=$EXPECT 仓=$K 面树=$V 起表 T0=$T0 uid=$(id -u) 负载 $(cat /proc/loadavg)（尺名：/proc/loadavg 现取）"
nw=0
while anybusy; do
  sleep 15; nw=$((nw + 1))
  [ $((nw % 4)) -eq 0 ] && say "  仍在等 $((nw * 15))s：占用者 $(pgrep -af 'run_gate\.sh g0$|step1[0-9]+.*\.sh$|close1[0-9]+.*\.sh$|mb193\.sh$|teeth193\.sh$|order191\.sh$' | grep -v "$MYPG" | head -3 | tr '\n' ' ')"
done
say "  前序已退出 $(date +%T)（等了 $((nw * 15))s，尺名：pgrep -f × BUSY_PATS 实测）"

# ============================================================================
say "== 0) 链前置（坑 499）+ step193 判定行现取复读 =="
SL=$O/step193.log
RID=$(cat "$O/step193.rid" 2>/dev/null)
[ -n "$RID" ] || die "读不到 $O/step193.rid ⇒ 无法判定 step193 是否本轮跑过（先跑 step193.sh）"
wt=0
# TODO-T4：step193 的 OK 行不含 rid（step193.sh:385），故终止条件取三态之一，OK 侧靠"唯一 OK 行 +
#   日志比 rid 新 + 无 NEEDS-LOOK/ABORT 本轮痕"做代理。
until grep -qaE '^STEP193: OK |^STEP193: NEEDS-LOOK rid='"$RID"'|^STEP193 ABORT' "$SL" 2>/dev/null; do
  sleep 20; wt=$((wt + 20))
  [ "$wt" -lt 21600 ] || die "等 step193 判定行超 6h（rid=$RID）⇒ 它多半被硬杀/没起，不收盘"
done
if grep -qaE "^STEP193: NEEDS-LOOK rid=$RID|^STEP193 ABORT" "$SL"; then
  die "step193 本轮未绿：$(grep -aE '^STEP193: NEEDS-LOOK|^STEP193 ABORT' "$SL" | tail -1 | cut -c1-200)"
fi
# SELFTEST 探针必须**行首锚定**（坑 659，本批实测逼出来的假红）：step193.sh:258 的现盘账行自己写着
#   「…、[SELFTEST]=无」——那是"声明自己没有"的说明串。裸 grep -F '[SELFTEST]' 会命中它 ⇒ 入树版永红。
#   标记本身由 step193.sh:105 的 say "[SELFTEST] …" 印在**行首** ⇒ 锚 ^\[SELFTEST\] 才是那条标记。
#   两侧现取并报数（宽松串命中数 / 行首锚命中数），红分支只由行首锚触发，宽松串只做留痕。
nSelfLoose=$(grep -acF '[SELFTEST]' "$SL")
nSelf=$(grep -acE '^\[SELFTEST\]' "$SL")
if [ "$nSelf" != 0 ]; then
  die "step193.log 含行首 [SELFTEST] 标记 $nSelf 行（尺名：grep -cE 行首锚）⇒ 自检轮不得作收盘证据（坑 489/AGENTS），实跑再来"
fi
[ "$nSelfLoose" = "$nSelf" ] || say "  注：宽松串 [SELFTEST] 在 step193.log 命中 $nSelfLoose 行而行首锚标记 0 行 ⇒ 命中的是「[SELFTEST]=无」这类说明行（坑 659），采信行首锚"
nOKline=$(grep -acE '^STEP193: OK ' "$SL")
[ "$nOKline" = 1 ] || die "step193.log 的 OK 判定行实测 $nOKline 行（尺名：grep -cE 行首锚，须恰 1）⇒ 日志被复跑污染或截半（坑 648）"
[ "$SL" -nt "$O/step193.rid" ] || die "step193.log 不比 step193.rid 新 ⇒ 疑似读了半截旧日志（TODO-T4 代理判据之一）"
OKLINE=$(grep -aE '^STEP193: OK ' "$SL" | tail -1)
# 判定行分字段整行锚定抽取（坑 648②：每字段一条带唯一字面锚的 sed，抽完即单值断言）
S_NCHG=$(sed -nE 's/^STEP193: OK 改动集现取 ([0-9]+) 件（src\/verify 零改）｜.*/\1/p' <<<"$OKLINE");  chknum S_NCHG "$S_NCHG"
read -r S_LOCK S_TLOCK S_LD <<<"$(sed -nE 's/^.*｜三账 ([0-9]+)\/([0-9]+)\/([0-9]+) 零动｜.*/\1 \2 \3/p' <<<"$OKLINE" | tail -1)"
for v in S_LOCK S_TLOCK S_LD; do chknum "$v" "${!v}"; done
read -r S_F185 S_F189 S_F190 <<<"$(sed -nE 's/^.*｜三面 sha 不换 ([0-9a-f]{12})\/([0-9a-f]{12})\/([0-9a-f]{12})｜.*/\1 \2 \3/p' <<<"$OKLINE" | tail -1)"
{ [ ${#S_F185} = 12 ] && [ ${#S_F189} = 12 ] && [ ${#S_F190} = 12 ]; } \
  || die "从 step193 判定行抽三面 sha 失败（[$S_F185/$S_F189/$S_F190]，须各 12hex，坑 646）"
read -r S_VF S_VDRIFT S_VANCH S_VST <<<"$(sed -nE 's/^.*｜面树 ([0-9]+) 件（尺=find \*\.cj\|wc -l）起点后漂动 ([0-9]+) 件、指纹盘锚 ([0-9]+) 件 cmp=(SAME|新建固化)｜.*/\1 \2 \3 \4/p' <<<"$OKLINE" | tail -1)"
for v in S_VF S_VDRIFT S_VANCH; do chknum "$v" "${!v}"; done
case "${S_VST:-}" in SAME|新建固化) : ;; *) die "step193 判定行的面树指纹状态=[$S_VST]（须 SAME|新建固化，出处 step193.sh:385）⇒ 实印形变了（坑 646）";; esac
# step193 判定行该段实印为「order191 ${ON} 臂 ${ON}/${OP}/${OF} 牙串 ${TEN} 条 ${SHA}」⇒ 六个捕获、六个 read 字段
read -r S_ONT S_ON S_ONP S_OF S_TEN S_TSHA <<<"$(sed -nE 's/^.*｜order191 ([0-9]+) 臂 ([0-9]+)\/([0-9]+)\/([0-9]+) 牙串 ([0-9]+) 条 ([0-9a-f]{12})｜.*/\1 \2 \3 \4 \5 \6/p' <<<"$OKLINE" | tail -1)"
for v in S_ONT S_ON S_ONP S_OF S_TEN; do chknum "$v" "${!v}"; done
[ "$S_ONT" = "$S_ON" ] || die "step193 判定行 order191 段的第一、二个数自重复不等（[$S_ONT]/[$S_ON]，尺名：整行锚定六个捕获）⇒ 抽取错位（坑 646）"
[ ${#S_TSHA} = 12 ] || die "step193 判定行的牙串 sha=[$S_TSHA] 非 12hex（坑 646）"
S_NPAIR=$(sed -nE 's/^.*｜([0-9]+) 对同字节｜.*/\1/p' <<<"$OKLINE" | tail -1);                 chknum S_NPAIR "$S_NPAIR"
read -r S_NARM3 S_V3 <<<"$(sed -nE 's/^.*｜mb193 逐臂 ([0-9]+) \+ teeth193 臂 ([0-9]+) 串命中｜.*/\1 \2/p' <<<"$OKLINE" | tail -1)"
for v in S_NARM3 S_V3; do chknum "$v" "${!v}"; done
read -r S_PASS S_BASE S_PLUS <<<"$(sed -nE 's/^.*｜全量三轮 pass=([0-9]+)\/轮 fail=0（基数现取 ([0-9]+)\+净增 ([0-9]+)）$/\1 \2 \3/p' <<<"$OKLINE" | tail -1)"
for v in S_PASS S_BASE S_PLUS; do chknum "$v" "${!v}"; done
[ "$S_PASS" = "$EXPECT_FULL" ] || die "step193 判定行 pass=$S_PASS ≠ 期望常量 $EXPECT_FULL（AGENTS 批 188 起基线）⇒ 先对账再收盘"
[ "$S_PLUS" = 0 ] || die "step193 自报净增 $S_PLUS ≠ 0 ⇒「批 190 面零增减」定性在入树腿里就不是 0，本腿不适用"
[ "$S_LOCK" = "$WANT_LOCK" ] && [ "$S_TLOCK" = "$WANT_TLOCK" ] && [ "$S_LD" = "$WANT_LD" ] \
  || die "step193 判定行三账 $S_LOCK/$S_TLOCK/$S_LD ≠ 锚 $WANT_LOCK/$WANT_TLOCK/$WANT_LD ⇒ 入树腿量的不是这棵树的账"
# NC 三腿前置（close192.sh:123-128 原样：日志在盘、OK、新于基线）
for pair in "nc188:NC188" "nc190:NC190" "nc191:NC191"; do
  lg=${pair%%:*}; tag=${pair##*:}
  [ -s "$O/$lg.log" ] || die "缺 $O/$lg.log 或零字节（坑 536）"
  grep -q "^$tag: OK" "$O/$lg.log" || die "$lg.log 无 $tag: OK 判定行"
  [ "$O/$lg.log" -nt "$O/baseline.json" ] || die "$lg.log 不比 baseline.json 新 ⇒ 读的是旧基线的绿（本批未重采基线，批 189 的绿必须仍晚于它）"
done
say "  链前置：STEP193: OK 恰 1 行（rid=$RID，无 SELFTEST）；判定行 12 组字段整行锚定抽取全中；三账/基数/净增与锚同值；NC188/190/191 三 OK 且新于基线（尺名：grep -cE 行首锚现取）"

# ============================================================================
say "== 1) 改动集双尺（A3：批 190 = 全落 tools/refactor-gate/ 的台架批）=="
git -C "$K" rev-parse --verify HEAD >/dev/null 2>&1 || die "$K 里 git 读不到 HEAD ⇒ 改动集尺是空转的（坑 588）"
git -C "$K" cat-file -e "${BASE}^{commit}" 2>/dev/null || die "改动集起点 $BASE 在仓内不可达（实测 rc=$?）⇒ diff 尺空转（坑 646：先怀疑尺）"
HEAD7=$(git -C "$K" rev-parse --short=7 HEAD)
CHGLIST=$(git -C "$K" diff --name-only "${BASE}"..HEAD | sed '/^$/d' | sort -u)
NQ=$(printf '%s\n' "$CHGLIST" | grep -c .)   # 件数实测计数（坑 648①）
[ "$NQ" -gt 0 ] || die "改动集实测 $NQ 件（尺名：git diff --name-only ${BASE}..HEAD 行数）⇒ 批 190 的台架提交不在界内"
N_SRCV=$(printf '%s\n' "$CHGLIST" | grep -cE '^(src|verify)/'); N_OUT=$((NQ - N_SRCV - $(printf '%s\n' "$CHGLIST" | grep -cE '^tools/refactor-gate/')))
[ "$N_SRCV" = 0 ] || { printf '%s\n' "$CHGLIST" | grep -E '^(src|verify)/' | sed 's/^/    /' | tee -a "$LOG"; die "改动集出现 src//verify/ 前缀 $N_SRCV 件（尺名：过滤后行数）⇒「双零改动批」前提塌了"; }
[ "$N_OUT" = 0 ] || { printf '%s\n' "$CHGLIST" | grep -vE '^(tools/refactor-gate/|src/|verify/)' | sed 's/^/    /' | tee -a "$LOG"; die "改动集有 $N_OUT 件（尺名：NQ−src/verify−tools 三段差）不在 tools/refactor-gate/ 下 ⇒ 归因链断"; }
# ---- 跨腿改动集对照：**带出处的归因放行**（坑 637），不用硬等值 ----
# 为什么不能等值（批 190 实形）：记录件 §三 要逐字引用**本轮** g0 的 round 行（TODO-T1 严格腿）、
#   链件套 step193/close193/art193 也只在跑完 step193 之后才回灌入仓（§12 的"待登记"分支实证过）
#   ⇒ 收盘态必然比 step193 那一轮多出"收盘期补提交"。硬等值会逼出死循环：补记录件 ⇒ §2 的
#   「工作区干净」尺红 ⇒ 必须 commit ⇒ 改动集 +1 而 step193 判定行仍是旧数 ⇒ :249 永红。
# 放行三条件同时成立才计放行，缺一即红：
#   ① step193 当时的 HEAD 由它**自己的日志**整行锚定抽出，且是当前 HEAD 的祖先；
#   ② 两次之间的新增件（尺 = git diff $S_HEAD..HEAD）**全部**落在 tools/refactor-gate/ 下并逐条点名；
#   ③ 三段实测相加自洽：|diff BASE..S_HEAD| == step193 自报数，|diff BASE..HEAD| == 前两者之和，
#      且 step193 那轮的件**一条都没被撤掉**（comm 差集须空）。
S_HEAD=$(sed -nE 's/^  HEAD=([0-9a-f]{7,40}) 起点='"$BASE"'（批 190 预备提交）$/\1/p' "$SL" | tail -1)
[ -n "$S_HEAD" ] || die "从 step193.log 抽不出它那一轮的 HEAD（实印形「  HEAD=<7hex> 起点=$BASE（批 190 预备提交）」，尺名：整行锚定 sed）⇒ 归因放行没有基准（坑 646/653）"
git -C "$K" merge-base --is-ancestor "$S_HEAD" HEAD 2>/dev/null \
  || die "step193 的 HEAD $S_HEAD 不是当前 HEAD $HEAD7 的祖先（实测 rc=$?）⇒ 两腿不在同一条提交线上（坑 631）"
ALIST=$(git -C "$K" diff --name-only "${BASE}".."${S_HEAD}" | sed '/^$/d' | sort -u)
NA=$(printf '%s\n' "$ALIST" | grep -c .)
[ "$NA" = "$S_NCHG" ] || die "按 step193 自己的 HEAD 现算改动集 $NA 件 ≠ 它判定行自报 $S_NCHG 件（尺名：两段 git diff 各自行数）⇒ 它那一轮还并了未提交件（status 并集），跨腿对照作废（坑 499/648①）"
NEWLIST=$(git -C "$K" diff --name-only "${S_HEAD}"..HEAD | sed '/^$/d' | sort -u)
NNEW=$(printf '%s\n' "$NEWLIST" | grep -c .)
NNEW_OUTER=$(printf '%s\n' "$NEWLIST" | grep -vE '^tools/refactor-gate/' | grep -c .)
if [ "$NNEW" -gt 0 ]; then
  printf '%s\n' "$NEWLIST" | sed 's/^/    收盘期新增: /' | tee -a "$LOG"
fi
[ "$NNEW_OUTER" = 0 ] || die "收盘期新增 $NNEW_OUTER 件（尺名：git diff $S_HEAD..HEAD 过滤计数）不在 tools/refactor-gate/ 下 ⇒「双零改动批」定性被收盘期改动破坏，不许放行"
# 恒等式只能用**净额**：git 的 --name-only 集是去重的，收盘期若改的是 step193 轮已在册的老件
#   （本批实况：records/READSIDE-193-107.md 与 stage/READSIDE-193.md 都是"先提交、收盘再补引用"）
#   ⇒ |B| = |A| + |NEW \ A|，直接加 NNEW 会假红（臂 back 实测：8 ≠ 8+3，真值是 8+1）。
NEWONLY=$(comm -13 <(printf '%s\n' "$ALIST") <(printf '%s\n' "$NEWLIST")); rcN=$?
[ "$rcN" = 0 ] || die "comm 净额尺退出码 $rcN ⇒ 输入流没接上，这条恒等式空转（坑 638/660）"
NNEWONLY=$(printf '%s\n' "$NEWONLY" | grep -c .)
if [ "$NNEWONLY" -gt 0 ]; then printf '%s\n' "$NEWONLY" | sed 's/^/    收盘期净新增: /' | tee -a "$LOG"; fi
[ "$NQ" = "$((NA + NNEWONLY))" ] || die "改动集三段不自洽：现取 $NQ ≠ step193 轮 $NA + 收盘期净新增 $NNEWONLY（新增 $NNEW 件里 $((NNEW - NNEWONLY)) 件是改老件；尺名：三段 git diff 各自行数 + comm 净额）⇒ 起点漂了或有件被回滚（坑 499/631）"
# 等式在算完处**冻结成常量串**：JLINE 到文件末尾才插值，跨节同名变量会把判定行改成假话
#   （坑 662 实测：§11 用 NA 数工件枚数 ⇒ 判定行印成「净额恒等式 2+3==11」，而 §1 的校验当时是 8+3==11 真绿的）
IDENT="净额恒等式 $NA+$NNEWONLY==$NQ"
# 差集必须用**进程替换**取两个输入流：`comm -23 <<<a <<<b` 里两个 here-string 都指向 stdin，
#   只有最后一个生效 ⇒ comm 报 missing operand、输出空 ⇒ 这条"没被撤件"判据静默恒绿（假绿，本批干跑实测）。
LOST=$(comm -23 <(printf '%s\n' "$ALIST") <(printf '%s\n' "$CHGLIST")); rcC=$?
[ "$rcC" = 0 ] || die "comm 差集尺本身退出码 $rcC（尺名：$?）⇒ 输入流没接上，这条判据是空转的（坑 638）"
[ -n "$ALIST" ] || die "step193 轮改动集 $ALIST 为空却前面算出 NA=$NA 件 ⇒ 两把尺不同源（坑 646）"
NLOST=$(printf '%s\n' "$LOST" | grep -c .)
if [ "$NLOST" -gt 0 ]; then printf '%s\n' "$LOST" | sed 's/^/    被撤掉: /' | tee -a "$LOG"; fi
[ "$NLOST" = 0 ] || die "step193 轮在册而收盘轮不在的件 $NLOST 条（尺名：comm -23 差集行数）⇒ 收盘期把入树腿的件撤掉了（坑 499）"
printf '%s\n' "$CHGLIST" | sed 's/^/    /' | tee -a "$LOG"
# 注入痕探针（串集抄 close192.sh:151；实测 teeth193/mb193 只改 $W 副本树里的 bench193.cj、
#   order191/nc191/teeth190a 只改 work191/ 沙箱 ⇒ 本探针语义 = "反证臂写穿真树"哨兵）。
# 加**逐串落点自证**（坑 638/653，close192 同处缺这条＝沿袭缺陷）：0 命中型探针若串本身已经烂在
#   台架里，"真树 0 命中"就是假白名单 ⇒ 同一串集必须在台架侧命中 >0 文件，逐条点名。
TOKENS='__nc191_|NC191 诱饵|NC-191-|__order191_|TEETH190A 注入'
nMark=0; nTokBad=0; tokAcc=""
IFS='|' read -ra TARR <<<"$TOKENS"
for t in "${TARR[@]}"; do
  nt=$(grep -rlF -- "$t" "$G" 2>/dev/null | wc -l)          # 落点尺：台架侧
  nm=$(grep -rlF -- "$t" "$K/src" "$S" 2>/dev/null | wc -l) # 判据尺：产品树 + 面树
  [ "$nt" -gt 0 ] || { say "  FATAL 注入痕串「$t」在台架侧命中 $nt 文件（尺名：grep -rlF 行数）⇒ 探针没有落点，真树的 0 命中是假白名单（坑 638）"; nTokBad=$((nTokBad + 1)); }
  [ "$nm" = 0 ] || { say "  FATAL 串「$t」在真树/面树命中 $nm 文件（尺名：grep -rlF 行数）⇒ 反证臂写穿了真树（坑 489/620）"; nMark=$((nMark + nm)); }
  tokAcc="$tokAcc $t:$nt/$nm"
done
[ "$nTokBad" = 0 ] || die "注入痕探针的串有 $nTokBad/$(( ${#TARR[@]} )) 条在台架侧无落点（尺名：上面循环实测计数）⇒ 本尺空转（坑 638）"
[ "$nMark" = 0 ] || die "产品树/面树累计注入痕 $nMark 处（尺名：逐串 grep -rlF 相加）⇒ 双零批若有注入痕即假零"
say "  改动集 $NQ 件（尺名：git diff ${BASE}..HEAD 去重行数）全落 tools/refactor-gate/；跨腿归因：step193 轮 HEAD=$S_HEAD 现算 $NA 件==自报 $S_NCHG、收盘期动 $NNEW 件（净新增 $NNEWONLY、界外 $NNEW_OUTER）、撤掉 $NLOST 件、净额恒等式自洽；src//verify/ 前缀 $N_SRCV 件、界外 $N_OUT 件、注入痕 $nMark 件（判据皆须 0）；串账 台架命中/真树命中：${tokAcc# }"

# ============================================================================
say "== 2) 数据面三账 + tunnel 锚点：盘上 == HEAD 提交态（A9 新判据）=="
# 为什么本批加这一节：AGENTS 教训——"树指纹盘必须覆盖本批全部改动件，否则'起点未漂'对没登记的件
#   恒真 = 假白名单"。tree192.manifest 只登 28 件 src/verify 侧；批 190 真正动过的是上面现取的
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
  die "工作区存在未提交改动 $NWT 条（尺名：git status --porcelain 行数，逐条已点名）⇒ 批 190 主张收盘态==提交态，破了"
else
  NWT=0
fi
# 三账树侧现取（尺同 step193.sh:140-147，收盘态再量一遍，防 step193 之后树又被动）
TUN=$K/$SRC174
[ -s "$TUN" ] || die "读不到 $TUN（坑 536）⇒ 三账没有被测对象"
TLINES_GOT=$(lines_of "$TUN"); TSHA_GOT=$(sha12_of "$TUN")
[ "$TLINES_GOT" = "$WANT_TLINES" ] || die "tunnel.cj 行数现取 $TLINES_GOT（尺名：wc -l）≠ 锚 $WANT_TLINES（AGENTS 批 189 收盘锚）⇒ 双零批的 src 动了"
[ "$TSHA_GOT" = "$WANT_TLSHA" ] || die "tunnel.cj sha256-12 现取 $TSHA_GOT（尺名：sha256sum|cut -c1-12，坑 655）≠ 锚 $WANT_TLSHA ⇒ src 漂了"
LOCK_GOT=$(grep -rn --include='*.cj' -o '\.lock()' "$K/src" | wc -l)
TLOCK_GOT=$(grep -o '\.lock()' "$TUN" | wc -l)
[ "$LOCK_GOT" = "$WANT_LOCK" ] || die "lock_total 现取 $LOCK_GOT（尺名：grep -rn --include=*.cj -o '.lock()' 于 src）≠ 锚 $WANT_LOCK"
[ "$TLOCK_GOT" = "$WANT_TLOCK" ] || die "tunnel.cj .lock() 现取 $TLOCK_GOT ≠ 锚 $WANT_TLOCK"
{ [ "$LOCK_GOT" = "$S_LOCK" ] && [ "$TLOCK_GOT" = "$S_TLOCK" ]; } \
  || die "收盘现取锁账 $LOCK_GOT/$TLOCK_GOT ≠ step193 判定行抽取 $S_LOCK/$S_TLOCK ⇒ 两腿间树被动（坑 631）"
# 发布点账（AGENTS：行级 6 / 字面 6 / 出现 8；close192.sh:488-491 同尺）
pub_lh=$(grep -cE '^[[:space:]]*publishSnapshot\(snap\)' "$TUN")
pub_oc=$(grep -o 'publishSnapshot' "$TUN" | wc -l)
{ [ "$pub_lh" = "$WANT_NPUB" ] && [ "$pub_oc" = "$((WANT_NPUB + 2))" ]; } \
  || die "发布点账漂了：行级 $pub_lh(须$WANT_NPUB)/出现 $pub_oc(须$((WANT_NPUB + 2))：定义+注释各一)（尺名：grep -cE/grep -o|wc -l 现取）"
# S_lockdial：facts.192.ld.json × baseline.json 两路交叉（step193.sh:150-171 同尺；本批 src 零字节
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
[ "${LD_GOT:-NONE}" = "$S_LD" ] || die "收盘 lockdial $LD_GOT ≠ step193 抽取 $S_LD ⇒ 两腿读数不同批"
say "  盘上==HEAD：$NHIT/$NQ 件逐条 sha256 对拍全中（尺名：git show HEAD:path ↔ sha256sum 实测计数）；未提交改动现取 0 条（尺名：git status --porcelain 行数）"
say "  三账/tunnel 锚收盘现取（尺名同各步文案）：tunnel ${TLINES_GOT}行/$TSHA_GOT｜lock $LOCK_GOT/$TLOCK_GOT/$LD_GOT｜发布点 行级$pub_lh/出现$pub_oc｜全部==AGENTS 批 189 收盘锚==step193 判定行抽取"

# ============================================================================
say "== 3) NC 读数复查（A4：close192.sh:249-276 自洽臂账逻辑原样沿用，无写死数字）=="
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
  say "  $lg 臂账 [$line] 自洽（OK $nOK / BAD $nBAD 现计；出处：批 189 腿日志，本批未重跑——双零批的 NC 绿仍归批 189，只引串不引时刻）"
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
say "  NC 三腿臂账全自洽（$nt91 条 nc191 牙串逐字命中，尺名：grep -c . 现取）"

# ============================================================================
say "== 4) 顺序哨兵（A5：三锚只引串；close192.sh:278-331 换批 190 现盘）=="
OL=$O/order191.log
TE=$O/order191.teeth.txt
TEHIST=$REC/order191.teeth.188.txt
TE189=$REC/order191.teeth.189.txt
[ -s "$OL" ] || die "缺 $OL 或零字节（坑 536）⇒「锁内拍快照、出锁后发布」退回纯文字主张"
[ -s "$TE" ] || die "缺牙串清单 $TE ⇒ 顺序牙账断了（坑 536）"
grep -qaF "$S_ARMS" "$OL" || die "order191.log 缺串「$S_ARMS」（出处 AGENTS 批 190 段；只引串不引时刻，坑 656）"
grep -qaF "$S_GUARD" "$OL" || die "order191.log 缺串「$S_GUARD」（同上；串里的 sha/行数/发布点与本腿 §2 现取值同值才算与现树同批）"
grep -qaF "$S_VERD" "$OL" || die "order191.log 缺判定行前缀串「$S_VERD」⇒ 顺序臂未闭合（坑 489）"
oline=$(grep -aE '^臂数 [0-9]+ 通过 [0-9]+ 失败 [0-9]+$' "$OL" | tail -1)
read -r ON OP OF <<<"$(sed -nE 's/^臂数 ([0-9]+) 通过 ([0-9]+) 失败 ([0-9]+)$/\1 \2 \3/p' <<<"$oline")"
for v in ON OP OF; do chknum "ORDER191.$v" "${!v}"; done
[ "$ON" -gt 0 ] && [ "$OP" = "$ON" ] && [ "$OF" = 0 ] || die "ORDER191 臂账 [$oline] 不自洽（须 通过=臂数、失败=0、臂数>0）"
[ "$ON" = "$ORDER191_N" ] || die "臂账 $ON ≠ 锚 $ORDER191_N（AGENTS 批 189 起九臂）⇒ 驱动增删臂没走批次"
[ "$ON" = "$S_ON" ] || die "现盘臂账 $ON ≠ step193 抽取 $S_ON ⇒ 两腿读的不是同一份 order191.log 轮次"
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
cmp -s "$TE" "$TE189" || die "现盘牙串与 records/order191.teeth.189.txt 不逐字节同 ⇒ 批 190 主张牙串零动，破了"
TE_SHA12=$(sha12_of "$TE")
[ "$TE_SHA12" = "$TEETH_SHA_WANT" ] || die "牙串 sha12=$TE_SHA12 ≠ 锚 $TEETH_SHA_WANT（AGENTS 批 189 收盘）⇒ 台账与盘不同源"
[ "$ont" = "$S_TEN" ] && [ "$TE_SHA12" = "$S_TSHA" ] \
  || die "牙串现取 $ont 条/$TE_SHA12 ≠ step193 抽取 $S_TEN 条/$S_TSHA ⇒ 两腿不同轮"
obad=0
while IFS= read -r probe; do
  [ -n "$probe" ] || continue
  grep -qaF "$probe" "$O"/order191.*.out 2>/dev/null || { say "  FATAL 各臂读数缺串「$probe」"; obad=1; }
done < "$TE"
[ "$obad" = 0 ] || die "顺序牙串未在臂读数逐字命中 ⇒ 该臂实际输出与验收记录不符（坑 638 的落点探针：$TE 本身 $ont 条已在盘，非空转）"
say "  ORDER191 ${ON} 臂全过（臂账自洽==驱动实测 ${NDRV}==锚 ${ORDER191_N}==step193 抽取 ${S_ON}）；三串逐字命中；order191.sh 三向同 $bs；牙串 ${ont} 条（冻结 ${OLDN} + 追加 ${APPEND_N}）sha12=$TE_SHA12==批 189 固化盘"

# ============================================================================
say "== 5) 基线方向性（A6：close192.sh:391-436 原口径；本批未重定基线）=="
[ -s "$O/baseline.json.pre191" ] || die "缺 $O/baseline.json.pre191（坑 536）。注意出处（坑 652）：它是**批 188 开工前**的盘，不是批 190 起点；本批只拿它做键序/历史对照"
run "cd $G && python3 gate.py --root $K > $O/facts.close193.json" || die "gate.py 收盘重采失败"
[ -s "$O/facts.close193.json" ] || die "收盘采集件零字节（坑 536）"
python3 - "$O/baseline.json" "$REC/baseline.json" "$O/facts.close193.json" "$K" "$WANT_KEYS" "$BASE" "$NWT" 2>&1 <<'PY' | tee -a "$LOG"
import json, subprocess, sys
b, rec_b, fa = (json.load(open(p, encoding="utf-8")) for p in sys.argv[1:4])
repo, want, base, nwt = sys.argv[4], int(sys.argv[5]), sys.argv[6], int(sys.argv[7])
assert len(b) == want, f"键数 {len(b)} ≠ {want} ⇒ 基线键数是设计（坑 636），加/删哨兵键须先立批号"
assert list(b) == list(rec_b), "键序与入库件不同 ⇒ 按上一批键序重排再入库（坑 636）"
# head 与 dirty 都是**采集那一刻的环境快照**，不是被审的树的性质：dirty 记"那一刻工作区有无未提交
#   改动"，批 189 入库时链件还没提交 ⇒ True；批 190 收盘时已提交 ⇒ False。把它们算进"必须同值"，
#   这条判据在每个"收盘前已 commit"的批次都假红（本批 §5 干跑实测：['dirty']）。
#   但不许裸豁免：现采 dirty 必须与 §2 的 git status --porcelain 计数互相印证（干净⇔False）。
env_keys = ("head", "dirty")
hand = [k for k in b if k in fa and k not in env_keys and b[k] != fa[k]]
assert not hand, f"基线有 {len(hand)} 个非环境快照键与收盘现采不同值 ⇒ 双零批的树动过或基线是手改的：{hand}"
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
print(f"  基线 {want} 键：head={b['head']}（HEAD={head}，祖先校验过，只回显不并账）；dirty 入库={b.get('dirty')!r}→现采={fa.get('dirty')!r}（未提交 {nwt} 条，两路印证过，只回显不并账）；核对 0 键越界 / {len(core)} 个钉死键与收盘现采同值")
assert len(lines) > 0, f"与非 head 现采同值的键实测 {len(lines)} 个 ⇒ 两路采集根本没交集，比对空转（坑 638）"
PY
[ "${PIPESTATUS[0]}" = 0 ] || die "基线方向性不符（双零批任何非 head 键漂动都是红）"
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
say "  基线入库自证：records == out 逐字节（$WANT_KEYS 键）；环境快照键外的越界现取 0（尺名：§5 python 双路比对计数）、$PND 个钉死键与收盘现采同值；head/dirty 只回显且 dirty 与 §2 未提交 $NWT 条互印"

# ============================================================================
say "== 6) 面锚点与面树指纹（A7：close192.sh:438-502 + faces.pre193.txt 复用对拍）=="
for ent in "$FACE185|$WANT185|$SHA185" "$FACE189|$WANT189|$SHA189" "$FACE190|$WANT190|$SHA190"; do
  IFS='|' read -r fp want sh <<<"$ent"
  [ -s "$fp" ] || die "面件 $fp 缺/零字节（坑 536）⇒「sha 不换」没有被测对象"
  s=$(sha12_of "$fp")
  [ "$s" = "$sh" ] || die "旧面 $(basename "$fp") sha=$s ≠ 锚 $sh（条数账 $want 在下面分组核）⇒ 双零批主张「未动面一字不换」破了"
done
[ "$S_F185" = "$SHA185" ] && [ "$S_F189" = "$SHA189" ] && [ "$S_F190" = "$SHA190" ] \
  || die "step193 判定行抽取的三面 sha $S_F185/$S_F189/$S_F190 ≠ 锚 $SHA185/$SHA189/$SHA190 ⇒ 入树腿当时就量偏了"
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
# 面树整体：复用 step193 固化的起点锚（出处注：faces.pre193.txt = step193 §1 在"时间尺绿"前提下
#   新建固化，即**批 190 开工起点**，坑 652 语义正确），close 侧现取盘逐字节对拍 + 条数三路交叉
[ -s "$FACES" ] || die "缺面树起点锚 $FACES（step193 §1 固化）⇒ 面零增减的字节对照侧断了（坑 536/587）"
VTMP=$O/faces.close193.now
: > "$VTMP"
while read -r f; do
  printf '%s  %s\n' "$(sha256sum < "$f" | cut -c1-12)" "$f" >> "$VTMP"
done < <(find "$S" -name '*.cj' | LC_ALL=C sort)
cmp -s "$VTMP" "$FACES" || die "面树现取盘与 $FACES 不逐字节同（实测差异 $(cmp -l "$VTMP" "$FACES" 2>/dev/null | wc -l) 字节 / 现取 $(grep -c . "$VTMP") 件 vs 锚 $(grep -c . "$FACES") 件，尺名：cmp -l / grep -c .）⇒ 三面之外的面动了，PLUS=0 前提塌"
VF=$(find "$S" -name '*.cj' | wc -l)
VA=$(find "$S" -name 't_*.cj' | wc -l)
VNANCH=$(grep -c . "$FACES")
[ "$VF" = "$VNANCH" ] || die "面树件数 find 实测 $VF ≠ 锚行数 $VNANCH（两把尺同数才许记；坑 655）"
[ "$VF" = "$S_VF" ] || die "面树件数现取 $VF ≠ step193 抽取 $S_VF ⇒ 两腿之间面树被动（134 是 step193 §1 实印锚）"
[ "$VA" = 133 ] || die "面件 t_*.cj 现取 $VA ≠ 133（尺名：find -name t_*.cj|wc -l；锚出处 step193 §1 判定痕 + 任务书）"
FT0=$(git -C "$K" log -1 --format=%ct "$BASE")
VLAST=$(find "$S" -name '*.cj' -printf '%TY-%Tm-%Td_%TH:%TM %p\n' | sort -r | head -1)
VD=$(find "$S" -name '*.cj' -newermt "@$FT0" | wc -l)
[ "$VD" = 0 ] || die "面树在起点提交 $BASE（$(date -d "@$FT0" '+%F %T')）后有 $VD 件 .cj mtime 更新（尺名：find -newermt @epoch；最新 [$VLAST]）⇒ 双零批面侧动了"
say "  三面 sha 一字不换（$SHA185/$SHA189/$SHA190 现取==锚==step193 三路）+ 分组尺全中（$WANT185=17/2/7/11/3、$WANT189=八组、$WANT190=六组）+ 算式 ruleset$rs_lh/$rs_oc、mutex$mu_lh/$mu_oc 闭合"
say "  面树指纹：$FACES（批 190 开工起点锚）与现取盘逐字节 SAME；件数三路交叉 $VF/$VNANCH/$S_VF、面件 $VA、起点后 mtime 漂动 $VD 件（三把尺现取，判据 0/SAME）"

# ============================================================================
say "== 7) 全量/冒烟/本批证据腿读数（A8）=="
[ -s "$O/g0.log" ] || die "缺 $O/g0.log 或零字节（坑 536）"
G0P=$O/g0.log.pre193
[ -s "$G0P" ] || die "缺 $G0P ⇒ 批 190 基数对照断了。出处注（坑 652）：它是 step193 §前置b 固化的**批 189 收盘读数**（批 190 开工起点），不是本批新读数"
[ "$O/g0.log" -nt "$G0P" ] || die "g0.log 不比 g0.log.pre193 新 ⇒ 判的是上一批遗留读数（坑 499）"
FRB=$(grep -cE '^round[0-9]+ rc=0 exc=0 pass=[0-9]+ fail=0 [0-9]{2}:[0-9]{2}:[0-9]{2}$' "$G0P")
[ "$FRB" = 3 ] || die "g0.log.pre193 合格实印行 $FRB ≠ 3（尺名：整行锚定 grep -cE）⇒ 对照侧本身不自洽"
FULL_BASE=$(sed -nE 's/^round1 rc=0 exc=0 pass=([0-9]+) fail=0 .*$/\1/p' "$G0P" | head -1)
chknum FULL_BASE "$FULL_BASE"
[ "$FULL_BASE" = "$S_BASE" ] || die "对照基数现取 $FULL_BASE ≠ step193 抽取 $S_BASE ⇒ 两腿读的对照件不同版本"
WANT_FULL=$((FULL_BASE + S_PLUS))
[ "$WANT_FULL" = "$EXPECT_FULL" ] || die "现取基数 $FULL_BASE + 净增 $S_PLUS = $WANT_FULL ≠ AGENTS 期望 $EXPECT_FULL ⇒ 基数链断，先对账"
ng=$(grep -cE "^round[0-9]+ rc=0 exc=0 pass=$WANT_FULL fail=0 [0-9]{2}:[0-9]{2}:[0-9]{2}$" "$O/g0.log")
[ "$ng" = 3 ] || die "g0.log 合格轮=$ng（须 3 轮 pass=$WANT_FULL fail=0，尺名：整行锚定 grep -cE）"
np=$(grep -oE "^round[0-9]+ rc=0 exc=0 pass=[0-9]+ fail=0" "$O/g0.log" | awk '{split($4,a,"=");print a[2]}' | sort -u | wc -l)
[ "$np" = 1 ] || die "三轮 pass 读数不唯一（$np 种）⇒ 跑测期间树被动过（坑 648 读侧）"
PASSGOT=$(sed -nE 's/^round1 rc=0 exc=0 pass=([0-9]+) fail=0 .*$/\1/p' "$O/g0.log" | head -1)
chknum PASSGOT "$PASSGOT"
[ "$PASSGOT" = "$WANT_FULL" ] || die "本轮全量实印 pass=$PASSGOT ≠ 现取期望 $WANT_FULL（基数 $FULL_BASE + 净增 $S_PLUS）"
[ "$PASSGOT" = "$S_PASS" ] || die "g0.log 现取 pass=$PASSGOT ≠ step193 判定行抽取 $S_PASS ⇒ 收盘日志与入树腿不同轮（坑 499）"
# 冒烟：step193.sh:378 的实印形（含「（尺=…）」中缀，与 step192 裸形不同，见 A8）
nsmoke=$(grep -acE '^  smoke[0-9]+（尺=VERIFY_ONLY=190A 现跑实印）pass=[0-9]+ fail=0 RESULT: PASS 恒等式 pass\+fail=[0-9]+ 判据数 [0-9]+' "$O/step193.log")
# 注：不用 ERE 回指（GNU grep -E 的 \2 不可靠）；恒等式 pass+fail==判据数 由下面两条现取值断言承担
[ "$nsmoke" = 3 ] || die "step193.log 冒烟合格轮=$nsmoke（须 3 轮，尺名：grep -cE 整行锚）⇒ 形状或轮数变了（坑 646）"
SPASS=$(sed -nE 's/^  smoke1（尺=VERIFY_ONLY=190A 现跑实印）pass=([0-9]+) fail=0 RESULT: PASS 恒等式 pass\+fail=([0-9]+) 判据数 ([0-9]+)$/\1 \2 \3/p' "$O/step193.log" | head -1)
read -r SPASS S_IDT S_CNT <<<"$SPASS"
for v in SPASS S_IDT S_CNT; do chknum "$v" "${!v}"; done
[ "$S_IDT" = "$SPASS" ] && [ "$S_CNT" = "$SPASS" ] \
  || die "冒烟恒等式三列不等（pass=$SPASS 实印和=$S_IDT 判据数=$S_CNT）⇒ 现印形变了（坑 646/648②）"
[ "$SPASS" = "$WANT190" ] || die "冒烟 pass=$SPASS ≠ 190A 判据数 $WANT190 ⇒ 恒等式右端漂了"
# mb193 / mb193.run（本批新证据腿；串已在 §9 与记录件双侧回查，这里只核形状与计数现取）
ML=$O/mb193.log; TL3=$O/teeth193.log; RUNL=$O/mb193.run.log
for f in "$ML" "$TL3" "$RUNL" "$O/teeth193.log.b190a"; do
  [ -s "$f" ] || die "缺现盘证据件 $f（坑 536；b190a 的出处 = READSIDE-193-107.md §翻案段）"
done
m1=$(grep -cE '^MB193: OK' "$ML"); [ "$m1" = 1 ] || die "mb193.log '^MB193: OK' 命中 $m1 ≠ 1（尺名：grep -cE 行首锚）"
m2=$(grep -cE '^闸门：上界 .* ⇒ 本批不动数据面（红线① 前提不成立）$' "$ML"); [ "$m2" = 1 ] || die "mb193.log 闸门判定行命中 $m2 ≠ 1 ⇒ 红线① 定案串不在盘"
NARM193=$(grep -c '^arm=' "$RUNL")
[ "$NARM193" = 30 ] || die "mb193.run.log '^arm=' 实测 $NARM193 ≠ 30（六臂×5 轮，尺名：grep -c；锚出处 step193.sh:294 同尺）"
[ "$NARM193" = "$S_NARM3" ] || die "逐臂现取 $NARM193 ≠ step193 抽取 $S_NARM3 ⇒ 两腿不同轮"
m3=$(grep -cE "^逐臂行数（尺子实印，出处 mb193\\.run\\.log）$NARM193 期望 6×5=$NARM193" "$ML")
[ "$m3" = 1 ] || die "mb193.log 逐臂行数行（含现取值 $NARM193）命中 $m3 ≠ 1 ⇒ 日志与 run 读数不同批或文案变了（坑 655/653）"
# teeth193：判定行 + 臂账行 + 驱动三路臂数交叉（say 自带 [TEETH] 前缀，工单原文的前缀差异按实印钉，坑 653）
t1=$(grep -cE '^\[TEETH\] TEETH193: OK 臂数 [0-9]+' "$TL3")
[ "$t1" = 1 ] || die "teeth193.log 判定行命中 $t1 ≠ 1（尺名：grep -cE，含 [TEETH] 前缀实测形）"
V3=$(sed -nE 's/^\[TEETH\] TEETH193: OK 臂数 ([0-9]+)｜.*/\1/p' "$TL3" | head -1)
A3=$(sed -nE 's/^\[TEETH\] 臂账（for 列表实测计数）：臂数 ([0-9]+)｜.*/\1/p' "$TL3" | head -1)
chknum teeth193.V3 "$V3"; chknum teeth193.A3 "$A3"
[ "$V3" = "$A3" ] || die "teeth193 臂数两路不交叉：判定行 $V3 ≠ 臂账行 $A3（两把尺同数才许记）"
[ "$V3" = "$S_V3" ] || die "teeth193 臂数现取 $V3 ≠ step193 抽取 $S_V3"
N3DRV=$(tr ' ' '\n' <<<"$(sed -n 's/^ARMS="\(.*\)"/\1/p' "$G/teeth193.sh" | head -1)" | grep -c .)
[ "$N3DRV" -gt 0 ] || die "从 $G/teeth193.sh 数不出 ARMS 臂（抽取式失效，坑 646；先怀疑尺）"
[ "$V3" = "$N3DRV" ] || die "teeth193 臂数 $V3 ≠ 驱动 ARMS 实测 $N3DRV ⇒ 尺子改过没重跑（坑 499）"
for m in "红集合恰为 B_dropfield C_slowgap D_modevar" "绿集合恰为 E_decoy" "数值牙恰为 A_zero A_sign"; do
  grep -qF "$m" "$TL3" || die "teeth193.log 缺点名串「$m」（出处：批 190 翻案定稿 f3ec0e4 的判定形，坑 658）"
done
[ "$TL3" -nt "$G/teeth193.sh" ] || die "teeth193.log 不比 teeth193.sh 新 ⇒ 反证腿改过没重跑（坑 499）"
[ "$ML" -nt "$G/mb193.sh" ] || die "mb193.log 不比台架 mb193.sh 新 ⇒ 尺子改过没重跑（坑 499；step193.sh:313 同尺，仓内侧同字节由 §12 对拍承担）"
[ "$ML" -nt "$G/mb193judge.py" ] || die "mb193.log 不比判定尺 mb193judge.py 新 ⇒ 判定尺改过没重跑（坑 499）"
# teeth190a（批 188 立账）：三口径互等保留；起点 sha 只回显不 die（A8，出处是批 188 BAK 锚表，本批无该表）
TL0=$O/teeth190a.log
[ -s "$TL0" ] || die "缺 $TL0（坑 536）"
narm=$(grep -cE '^A[1-9][0-9]*: OK（有牙且红集合受控）' "$TL0")
nred=$(ls "$O"/teeth190a.A*.red 2>/dev/null | wc -l)
nokf=$(ls "$O"/teeth190a.A*.ok 2>/dev/null | wc -l)
{ [ "$narm" -gt 0 ] && [ "$narm" = "$nred" ] && [ "$nred" = "$nokf" ]; } \
  || die "teeth190a 账目不齐：OK行=$narm 红文件=$nred 合格文件=$nokf（三口径现取须互等）"
t0sha=$(sed -nE 's/^TEETH190A: 起点 sha tunnel=([0-9a-f]{12}) face190=([0-9a-f]{12})$/\1 \2/p' "$TL0" | head -1)
say "  全量三轮 pass=$PASSGOT fail=0 唯一（$np 种）+ 对照基数 $FULL_BASE(pre193)+净增 $S_PLUS==$EXPECT_FULL + 冒烟 $SPASS/轮×$nsmoke + mb193 $m1/$m2/$m3 串全恰1 + 逐臂 $NARM193 + teeth193 臂 $V3/$A3/$N3DRV 三路同 + 红绿点名 3 串中 + teeth190a 三口径 $narm/$nred/$nokf（起点行现取[$t0sha]只回显，出处批 188）"

# ============================================================================
say "== 8)（占位说明）本腿无「注释-only strip 等式」节 =="
say "  close192.sh:131-247 的锚表/strip 等式/方向①对批 190 无对象（src/verify 零字节，无改前改后两态）⇒"
say "  该职责由 §1（改动集界内 0 件 src/verify）+ §2（盘上==HEAD + 三账现取）+ §6（面树指纹）三节合取承担（A3）。"

# ============================================================================
say "== 9) 记录件 ↔ 本批日志双侧回查（A12：RECDOC=$RECDOC）=="
[ -s "$RECDOC" ] || die "缺批 190 记录件 $RECDOC（坑 536）⇒ 文档没写就先别收盘；若另起文件名，用 RECDOC=<路径> 指给本腿"
SRCSET="step193.log g0.log mb193.log mb193.run.log teeth193.log order191.log nc188.log nc190.log nc191.log close193.log"
MB_OK=$(grep -aE '^MB193: OK' "$ML" | tail -1)
GATE_L=$(grep -aE '^闸门：上界 .* ⇒ 本批不动数据面（红线① 前提不成立）$' "$ML" | tail -1)
TE_OK=$(grep -aE '^\[TEETH\] TEETH193: OK 臂数 [0-9]+' "$TL3" | tail -1)
benchsha=$(sha12_of "$GST/bench193.cj")
REQ=(
  "$MB_OK|mb193.log"
  "$GATE_L|mb193.log"
  "$TE_OK|teeth193.log"
  "E_decoy|teeth193.log"
  "$benchsha|step193.log"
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
# 记录件 §表 的 sha256-12 列 ↔ 盘上文件逐行对拍（该表是批 190 四件的新锚；口径 = sha256-12，
#   出处 = 文档"口径更正（坑 655 当场复发）"段明示第一列 sha256-12 为准）
ntbl=0; ntblbad=0
while IFS= read -r row; do
  rel=$(sed -E "s/^\| ${BT}([^${BT}]+)${BT}.*/\1/" <<<"$row")
  anch=$(grep -oE "${BT}[0-9a-f]{12}${BT}" <<<"$row" | head -1 | tr -d "${BT}")
  [ -n "$rel" ] && [ ${#anch} = 12 ] || { say "  FATAL 表行抽取失败 [$row]（坑 646）"; ntblbad=$((ntblbad + 1)); continue; }
  tgt=$K/tools/refactor-gate/$rel
  [ -s "$tgt" ] || { say "  FATAL 表内件 $rel 在盘缺失（坑 536）"; ntblbad=$((ntblbad + 1)); ntbl=$((ntbl + 1)); continue; }
  cur=$(sha12_of "$tgt")
  [ "$cur" = "$anch" ] || { say "  FATAL $rel 盘上 $cur ≠ 文档锚 $anch（尺名：sha256|cut -c1-12，坑 655）⇒ 文档表与交付件分叉"; ntblbad=$((ntblbad + 1)); }
  ntbl=$((ntbl + 1))
done < <(grep -E "^\| ${BT}(stage|gate)/" "$RECDOC")
[ "$ntblbad" = 0 ] || die "记录件表↔盘上对拍失败 $ntblbad/$ntbl 行（尺名：上面循环实测计数）"
[ "$ntbl" = 4 ] || die "记录件表行实测 $ntbl（尺名：grep -E 行首「反引号 stage/|gate/」行数）≠ 4（bench193/mb193/mb193judge/teeth193，出处 step193.sh:263-266 PAIRS 前四对）⇒ 表加了行，先对工单再改本尺"
# TODO-T1：三轮实印引用腿（close192.sh:376-381 原口径）。现盘 READSIDE 没有 round 行 ⇒ 默认严格时
#   本腿当批红。两种选择的后果写在头部 TODO-T1；主审定稿前本件不改文档也不放宽默认。
if [ "$REQ_ROUNDS" = 1 ]; then
  for k in 1 2 3; do
    rl=$(grep -E "^round$k rc=0 exc=0 pass=$WANT_FULL fail=0 [0-9]{2}:[0-9]{2}:[0-9]{2}$" "$O/g0.log" | tail -1)
    [ -n "$rl" ] || die "g0.log 取不到 round$k 实印整行（pass=$WANT_FULL 带时间戳；尺名：grep -E 整行锚，坑 646）"
    grep -qF "$rl" "$RECDOC" || die "记录件未逐字引用 g0.log 实印行「$rl」（TODO-T1：追加引用后复跑，或主审拍板置 CLOSE193_REQ_ROUNDS=0 降级为回显）"
  done
else
  say "  WARN CLOSE193_REQ_ROUNDS=0：三轮实印引用腿被降级为回显（TODO-T1 待主审确认此选择的书面依据）"
fi
ntbd=$(grep -cF 'TBD-193' "$RECDOC")
[ "$ntbd" = 0 ] || die "记录件仍留 TBD-193 占位 $ntbd 处（尺名：grep -cF 现取）⇒ 现采读数没填完就收盘（坑 489）"
# 旧锚冻结处直查（close192.sh:384-388 原样：不进固化对，防拿跨批日志凑绿）
grep -q "^$OLDANCHOR_TUNNEL" "$REC/tree191.manifest" \
  || die "tree191.manifest 里 tunnel.cj 行不再是旧锚 $OLDANCHOR_TUNNEL ⇒ 冻结锚被回填（AGENTS 明令禁止）"
grep -qF "$OLDANCHOR_TUNNEL" "$REC/SNAP-191-174.md" \
  || die "SNAP-191-174.md 丢了旧锚 $OLDANCHOR_TUNNEL ⇒ 批 188 收盘记录被改写，归因链断了"
say "  记录件 $nf 条固化串双侧命中（文档有 + 本批日志逐字有）+ 表行 $ntbl 条 sha256-12 与盘上逐件对拍全中 + TBD-193 占位 $ntbd + 旧锚 $OLDANCHOR_TUNNEL 冻结两处未回填（三轮实印引用腿状态：REQ_ROUNDS=$REQ_ROUNDS）"

# ============================================================================
say "== 10) 树指纹盘：28 条全部未漂（A9：漂离数实测计数，不沿用写死值）=="
[ -s "$MAN192" ] || die "缺起点盘 $MAN192（批 189 收盘固化，AGENTS 锚；坑 536）"
PREV_N=$(wc -l < "$MAN192")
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
[ "$MDR" = 0 ] || die "批 190 主张 src 零字节，但 tree192.manifest 漂离 $MDR/$MN 条（实测计数）⇒ 归因链塌（与 §1 改动集 $N_SRCV=0 交叉矛盾）"
say "  起点盘 $MN 条（尺名：$MAN192 循环实测计数）漂离 $MDR 条（实测）⇒ 全部未漂成立；盘号选择见 TODO-T3（默认不新建 tree193.manifest，下批沿用/改名由主审定）"

# ============================================================================
say "== 11) 工件仍等于批 189 出货态（A10：只读起点核；四方同串/台账重活归 art193）=="
[ -s "$ART/SHA256SUMS" ] || die "缺 $ART/SHA256SUMS（坑 536）"
[ -s "$O/art192.log" ] || die "缺 $O/art192.log ⇒ 批 189 出货 sha 没有原件可引（坑 587），本腿不凭记忆写死 64hex"
OLD_CORE=$(sed -nE 's/^  harbor-core-linux-x86_64 sha256 ([0-9a-f]{64})$/\1/p' "$O/art192.log" | tail -1)
OLD_CLI=$(sed -nE 's/^  miaomeng-cli-linux-x86_64 sha256 ([0-9a-f]{64})$/\1/p' "$O/art192.log" | tail -1)
for pair in "OLD_CORE:$OLD_CORE" "OLD_CLI:$OLD_CLI"; do
  v=${pair#*:}
  [ ${#v} = 64 ] || die "从 art192.log 抽不出 ${pair%%:*}（64hex 校验失败 [len=${#v}]）⇒ 抽取式与实印不同源（坑 646）"
done
[ "$(grep -cE '^  (harbor-core|miaomeng-cli)-linux-x86_64 sha256 [0-9a-f]{64}$' "$O/art192.log")" = 2 ] \
  || die "art192.log 的 sha 判定行不是恰两条 ⇒ 判定区被改过或日志截半（坑 648）"
NART=0
for pair in "harbor-core-linux-x86_64:$OLD_CORE" "miaomeng-cli-linux-x86_64:$OLD_CLI"; do
  f=${pair%%:*}; want=${pair##*:}; NART=$((NART + 1))
  [ -s "$ART/$f" ] || die "工件 $ART/$f 缺/零字节（坑 536）"
  got=$(awk -v F="$f" '$2==F{print $1}' "$ART/SHA256SUMS")
  real=$(sha256sum "$ART/$f" | cut -d' ' -f1)
  [ "$got" = "$want" ] || die "$f 在 SHA256SUMS 里是 ${got:0:12}… ≠ 批 189 出货 ${want:0:12}… ⇒ 出货态被换过"
  [ "$real" = "$got" ] || die "$f 盘上实算 ${real:0:12}… ≠ SUMS 记录 ${got:0:12}… ⇒ 记录与实际不联动"
  mte=$(stat -c %Y "$ART/$f"); mt=$(stat -c %y "$ART/$f")
  # 沿用批方向（A10，与重建批相反）：mtime **必须早于本腿起表**——盘上工件自收盘腿起表以来没被动过
  [ "$mte" -lt "$T0" ] || die "$f mtime=$mt($mte) 不早于本腿起表 T0=$T0 ⇒ 收盘期间工件被重建/替换，「工件不重建」定性破了"
  say "  $f ${got:0:16}… 字节=$(stat -c%s "$ART/$f")（尺名：stat -c%s；三方/四方同串与 §11 表字节锚等值由 art193.sh §2/§3 承担，本腿不抢工件腿职责，坑 649 顺序耦合）mtime=$mt"
done
say "  工件起点核：$NART 枚二进（尺名：本腿循环实测计数）实算==SUMS==批 189 出货锚（出处 $O/art192.log 恰 2 行）三向等值，mtime 均早于起表"

# ============================================================================
say "== 12) 台架 ↔ 仓内逐字节对拍（A11）=="
# CMP-BEGIN（本块与 close192.sh:633-639 同源扩批；step193 无 CMP 块，同源性腿退役，见 A11）
CMP=( gate.py judge.py lex_strip.py test_lex_strip.py facts_guard.py teeth163.py teeth164.py teeth165.py
      nc188.py nc188.sh nc189.py nc189.sh step189.sh close189.sh teeth189a.sh
      nc190.py nc190.sh step190.sh close190.sh teeth190a.sh
      nc191.py nc191.sh step191.sh close191.sh order191.py order191.sh order191.legacy188.py
      step192.sh close192.sh art192.sh
      step193.sh close193.sh art193.sh mb193.sh mb193judge.py teeth193.sh )
# CMP-END
NLIST=${#CMP[@]}
dup=$(printf '%s\n' "${CMP[@]}" | sort | uniq -d | tr '\n' ' ')
[ -z "${dup// }" ] || die "CMP 清单有重复件 [$dup]（尺名：sort|uniq -d 现取）"
fail8=0; n8=0; nUNREG=0; UNREG=""
for f in "${CMP[@]}"; do
  [ -s "$G/$f" ] || { say "  FATAL 缺台架件 $G/$f（坑 536）"; fail8=1; continue; }
  if [ -s "$GG/$f" ]; then
    cmp -s "$G/$f" "$GG/$f" || { say "  FATAL $f 已登记入仓但与台架不一致（坑 542）"; fail8=1; }
  elif [ -n "$DEL" ] && [ -s "$DEL/$f" ]; then
    cmp -s "$G/$f" "$DEL/$f" || { say "  FATAL $f 台架副本 ≠ 交付定稿 $DEL/$f（坑 542）"; fail8=1; }
  else
    # 未登记：批 190 的链件套在收盘 commit 才入仓（step193.sh/close193.sh/art193.sh 实测如此）。
    # TODO-T2：DEL 未设 ⇒ 只回显点名；建了 b190 定稿目录即自动升级 close192 三方语义。
    case "$f" in
      step193.sh|close193.sh|art193.sh)
        nUNREG=$((nUNREG + 1)); UNREG="$UNREG $f";;
      *) say "  FATAL $f 既不在仓内也不在交付定稿 ⇒ 台账里它早该登记（坑 536/542）"; fail8=1;;
    esac
  fi
  n8=$((n8 + 1))
done
[ "$fail8" = 0 ] || die "台架↔仓内对拍不过"
[ "$n8" = "$NLIST" ] || die "对拍计数 $n8 ≠ 清单实测长度 $NLIST"
say "  台架↔仓内 $n8 件走账（长度实测，勿写死，坑 648①），其中未登记待收盘 commit 的链件套 $nUNREG 件：[$UNREG]（TODO-T2）"

# ============================================================================
say "== 13) 链件文本自证（close192.sh:678-689 同尺；清单随批 190 更新）=="
BT=$(printf '\140')
bad9=
for p in teeth190a.sh nc191.sh order191.sh step193.sh close193.sh art193.sh mb193.sh teeth193.sh; do
  [ -f "$G/$p" ] || continue
  hits=$(grep -nP "\"[^\"]*$BT" "$G/$p" | grep -vE '^[0-9]+:[[:space:]]*#' | head -3)
  [ -z "$hits" ] || bad9="$bad9
$(printf '  %s 第 %s 行：双引号串内有反引号' "$p" "$(printf '%s' "$hits" | cut -d: -f1 | paste -sd/ -)" | cut -c1-120)"
done
[ -z "$bad9" ] || die "链件双引号串内出现反引号（坑 619/621）：$bad9"
say "  坑 619 哨兵：链件双引号串内零反引号"

# ---- 红线①自证：在线 harbor-core 双验复读（A13；ONLINE/ON0 起表段已取）----
on1=$(printf '%s|%s' "$(sha256sum "$ONLINE" 2>/dev/null | cut -c1-16)" "$(stat -c %Y "$ONLINE" 2>/dev/null)")
if [ "${ON0:-}" != "$on1" ]; then
  die "在线 $ONLINE 指纹 ${ON0:-起表未取} → $on1：本腿不许碰在线件，撞红线（真正有牙的是收盘复验，坑 621 同源）"
fi
say "  在线件指纹复验 OK（$on1，与起表逐字同）"

chown zen:zen "$LOG" "$O/facts.close193.json" "$O/faces.close193.now" "$O/order191.teeth.head.tmp" 2>/dev/null
DONE=1
JLINE="CLOSE193: OK 双零改动批（改动集 $NQ 件全落 tools/refactor-gate/；跨腿归因：step193 轮 $S_NCHG 件按 HEAD=$S_HEAD 现算同值 + 收盘期动 $NNEW 件（净新增 $NNEWONLY、界外 $NNEW_OUTER、撤掉 $NLOST）$IDENT；src/verify 前缀 $N_SRCV、界外 $N_OUT、注入痕 $nMark 三账现取皆 0）+ 盘上==HEAD $NHIT/$NQ + 未提交 $NWT 条 + 三账 $LOCK_GOT/$TLOCK_GOT/$LD_GOT 与 tunnel ${TLINES_GOT}行/$TSHA_GOT 与发布点 $pub_lh/$pub_oc 零动（三向==AGENTS 锚==step193 抽取）+ NC 三腿臂账自洽 + ORDER191 ${ON} 臂==驱动 ${NDRV}、三串逐字命中、牙串 ${ont} 条 sha12=$TE_SHA12==批 189 固化盘 + 基线越界 0 且 $PND 钉死键与现采同值（head/dirty 只回显、dirty 与 §2 未提交 $NWT 条互印）+ 三面 $SHA185/$SHA189/$SHA190 不换 + 面树指纹 SAME（$VF/$VNANCH/$S_VF 三路交叉、漂动 $VD）+ 全量三轮 pass=$PASSGOT 唯一（基数 $FULL_BASE+净增 $S_PLUS）+ 冒烟 $SPASS×$nsmoke + mb193 三串恰1 逐臂 $NARM193 + teeth193 臂 $V3 三路同 + 记录件 $nf 串双侧 + 表行 $ntbl 条对拍中 + 树指纹 $MN 条漂离实测 $MDR + 工件 $NART 枚==批 189 出货锚且 mtime 早于起表 + $n8 件走账（待登记 $nUNREG）+ 无反引号 + 在线件未碰 $(date +%T)"
# 判定行必须恰一行（坑 648）
[ "$(printf '%s\n' "$JLINE" | grep -c '^CLOSE193: OK ')" = 1 ] || die "判定行含换行或不以 CLOSE193: OK 起头 ⇒ 抽取没整行锚定（坑 648），此行不得作收盘锚"
[ "$(printf '%s' "$JLINE" | wc -l)" = 0 ] || die "判定行含换行（坑 648），此行不得作收盘锚"
# 判定行**反抽自证**（坑 648② + 坑 662）：把要印的等式串从 JLINE 里整行锚定抽回来，
#   现算算术并核对左值 == step193 自报件数 ⇒ 变量被后续节覆写时，红在打印之前而不是之后。
IDS=$(printf '%s\n' "$JLINE" | grep -oE '净额恒等式 [0-9]+\+[0-9]+==[0-9]+')
[ "$(printf '%s\n' "$IDS" | grep -c .)" = 1 ] || die "JLINE 里的净额恒等式抽出不止一条或零条（实测 [$IDS]，尺名：grep -oE 整串锚定）⇒ 判定行文案漂了（坑 648②）"
set -- $(printf '%s' "$IDS" | sed -E 's/净额恒等式 ([0-9]+)\+([0-9]+)==([0-9]+)/\1 \2 \3/')
[ "$#" = 3 ] || die "恒等式三数抽取后参数个数为 $3（原文 [$IDS]）⇒ 抽取错位（坑 646）"
[ "$(( $1 + $2 ))" = "$3" ] || die "判定行自己的等式不自洽：[$IDS]（尺名：反抽三数后 $1+$2 现算）⇒ 变量在 §1 之后被覆写（坑 662）"
[ "$1" = "$S_NCHG" ] || die "判定行 step193 轮件数 $1 ≠ §1 现算并自报 $S_NCHG ⇒ JLINE 插值时 NA 已不是 §1 那个数（坑 662）"
[ "$3" = "$NQ" ] || die "判定行现取改动集 $3 ≠ §1 现取 $NQ ⇒ 同一把尺两个值（坑 646）"
say "$JLINE"
grep -q '^CLOSE193: OK ' "$LOG" || { echo "FATAL 判定行没落盘（坑 179③：逐行 tee 后仍要现盘复核）LOG=$LOG"; exit 1; }
say done
exit 0
