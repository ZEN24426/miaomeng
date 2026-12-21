# 批 195 记录件 `HOSTKEY-198-205`：#205 SSH KEX_ECDH_REPLY 主机密钥验签的实测串（主张与推演见 `stage/SSH-198.md`）

本件只放**实测串**（跑出来的原文、条数、sha、红集合），不重复工单里的推演与口径。
本批起点 HEAD=`89a76fd`（= 批 194 收盘提交，commit 时刻 2026-12-21 11:40:01）、起点盘 `records/tree197.manifest` **69 条 / sha12 `9a75d9900676`**；
落点 `$O=/home/zen/cjtmp/gate/out`（坑 656：链件产物全由 `$O` 派生，沙箱跑必须同行前缀赋值 `G=`／`SWEEP198_EXPECT=`）。
行号与计数一律现取（坑 648①）；跨日志引用只引**串**、不引时刻（坑 651/659）。
分型：**重链批**（动 src 两件 + 新增一面 ⇒ 基线必须重定、工件必须重建）。

## 一、改动集与锚（现取，尺=`step198.sh` §0／§1／§1b／§1c／§1d／§2）

| 件 | 现值 | 尺名 |
|---|---|---|
| `src/transport/ssh/key.cj` | 批 194 锚 204 行 → **442 行 / `2bf0aa5afa75`**，`git diff --numstat HEAD` = **`+238/-0`**（净 +238，纯新增）：`VerifyHostKey`（按密钥类型验 `KEX_ECDH_REPLY` 签名 blob）+ `unhex`/`HK_ROWS` 表 + 三个纯函数入口 | `wc -l` / `sha256sum\|cut -c1-12` / numstat 首行两列 |
| `src/transport/ssh/transport.cj` | 批 194 锚 900 行 / `20277c90e98b` → **906 行 / `83fa80c7ea7b`**，numstat = **`+16/-10`**（净 +6）：`KEX_ECDH_REPLY` 分支把签名校验搬到 hostKey 比对之前且**无条件**执行，验签失败即 `throw` | 同上 |
| 树侧净额 | `lines` **128109 → 128353**（+244 = 238 + 6）；判定行原文 `lines 128109->128353` | §1b `基线键 × 两件 numstat 之和` |
| import 归因 | 新增 `+import ` **1 行**，发起方包 `mihomo.transport.ssh`；边账同步：包对涨 1 对 `mihomo.transport.ssh->mihomo.common.crypto 2->3`、模块对涨 1 对 `mutsumi-proto->mutsumi-base 176->177`，逐对 +1 且发起方包 ⊆ 单包 | §0 `git diff HEAD` 的 `+import` 行 × §1c 边账 |
| 新面 198A `verify/src/t_hostkey198.cj` | **177 行 / `190bdca829a4`**，执行态 **45** 条（向量 40 + 前提 3 + 表自洽 2），分组尺 **3/9/13/12/6/2**（合计 45） | `wc -l` / `sha256sum` / §1d 三把独立计数 |
| `verify/src/main.cj` | **1261 → 1276 行**（净增 15）；注册账 冒烟块 **1**（`VERIFY_ONLY=198A` :579-582）、`tHostKey198()` 调用点 **2**（:582、:1265）；起点 1261 由 `step197.log` 现取跨通道对撞等值 | §1d `锚 1261 vs 批 194 痕现取 1261` |
| 三账 / 旧六面 | `lock_total 730` / `tunnel.lock 25` / 发布点 6 **零动**；`tunnel.cj` 1337 行 / `581983240380` 零改；`S_lockdial total=0 站点账空`（facts × baseline 两路 python 交叉）；六面 sha **不换**：`185A aff532c3dbb6` / `189A 59634405ec69` / `190A 756aa1daa8a8` / `195A 63851cb005cf` / `196A 5f0768c231d8` / `197A d637fd3fa2b2`（197A 自本批起列入旧面账） | `gate.py` facts 现取 × `baseline.json` 交叉 / `sha256sum` |
| 基线漂键 | 50 键只漂 **5 条** `{array_index_writes_sites, head, lines, module_edges, pkg_edge_list}`，逐条自带独立锚：`head` 现取等值 `89a76fd`（环境快照键，不并账）；`netip.Addr` 覆盖向量**未漂**（复算命中 32 件、两侧同值，本批新面不含该 token）；反射**站点位移 12 条**逐条落在 git diff 阶梯窗内（歧义窗 0 条、净额对 6/238 与 `@@` 求和撞平）、**条数 1897 不变**、去行号后的符号集合不变 | step198 §1c 逐键 + 三把独立尺（坑 683） |
| 面树双尺 | `.cj` **138** 件／面件 **137** 件；时间尺自 `89a76fd`（commit 时刻）漂动 **2 件**，逐条命中归因清单 2/2、未登记 0；指纹尺 `faces.pre197.txt` 137 件 vs 现取 138 件 ⇒ 新增 1（`t_hostkey198.cj`）／sha 漂离 1（`main.cj`）／未登记 0（`comm rc=0`，左列 2 条·右列 2 条）；正证腿注入 1 条未登记路径实测越界 1 件（rc=0） | `find -newermt` / `sha256-12` 清单 `comm -13/join/comm -23` 双 `<(…)` |
| 属主闸（挂账 #211 首次进判定行） | `属主闸 在盘 16 件非 zen:zen 实测 0 件`、`全仓 root 件 0 个`（尺=`run_gate.sh owncount`）；**本闸在 r3 当场抓住我自己 `cp -p` 造出的 `step198.sh(root:root)`**，见 §七 | §0 逐件 `stat -c %U:%G` + `owncount` |
| 链件（台架==仓内 `cmp -s` 全等，**收盘终值**，尺=`sha256sum\|cut -c1-12` × `wc -l` × `cmp -s` 逐件现取） | `step198.sh 54913d93b0c9`/1093、`rebase198.sh 49281235ddf1`/400、`close198.sh de8ae65827a7`/1301、`art198.sh 6aa5aa13bba2`/667、`teeth198a.sh 3e514a4c60aa`/367、`order191.sh 0b04db3a9d2d`/266（本批**零动**）；NC 三件 `nc188.sh 94c60158a652`/95、`nc190.sh f421a5cc7f38`/89、`nc191.sh fd8d64e0b8e1`/101 ⇒ 九件台架与仓内**逐字节同值** | 同上 |
| 工单 | `stage/SSH-198.md`（六节：#205 取证 / 处置 / 净 +244 表 / 面 198A 与 teeth198a / 三账与红线 / 结转 #211） | `wc -l` / `sha256sum` |
| 工件起点（art198 开工前） | core `21d902a0b66d`／cli `d5cb38a1fca6`／wrapper `329280dcb2f1` 三枚与批 194 收盘锚**逐字同值**（§4b 原文：`工件起点（尺=sha256sum 前 12 现算于 /home/zen/MiaoMeng/artifacts/beta1）：core=21d902a0b66d cli=d5cb38a1fca6 wrapper=329280dcb2f1 三枚与批 194 收盘锚逐字同值`）；本批动 src ⇒ 重建在 `art198.sh`，新锚见 §六 | `sha256sum` 现算于 `artifacts/beta1` |

## 二、正式腿四轮与跑测数据（现取）

`step198.sh` 正式腿跑了**四轮**才拿到一条干净的 `STEP198: OK`；四轮的被测件（src／面）逐字未动，红因全在尺子与自己手上的操作：

| 轮 | rid / 痕 | 结局与红因（原文） |
|---|---|---|
| r1 | 痕 `out/step198.log.b195a`（65 行，止于 §6 round3，17:26:38／17:29:30／17:32:23 三轮 `pass=15756 fail=0`） | §6 之后判定段死；**该轮 driver 日志被同名重定向 `> out/step198.rerun.console` 覆盖，死因原文不复原**（坑 528 的反面：归档名要带轮次号）。与 r2 同形（同 65 行、同停在 §6 之后）⇒ 同族推定，非实证 |
| r2 | rid `r20261221180751-3704793`，痕 `out/step198.log.b195r2` + `out/step198.rerun.console.b195r2` | `step198.sh: line 1045: XCSV: unbound variable` ⇒ §7 判定槽名笔误（坑 695/692 复发），已改 `XKCSV` 三处；三轮跑测数据本身全绿（18:00:59／18:03:50／18:06:42） |
| r3 | rid `r20261221182118-3743997`，痕 `out/step198.log.b195r3`（24 行） | `FATAL 属主闸红：改动集内非 zen:zen 实测 1 件（在盘 16/16）⇒ tools/refactor-gate/gate/step198.sh(root:root)｜/home/zen/MiaoMeng/miaomeng 全仓 root 件 1 个（尺=run_gate.sh owncount）` —— 我以 root 身份 `cp -p` 入仓留下的件被新闸当场抓住；`chown zen:zen` 后放行 |
| r4 | rid `r20261221182309-3744678`，痕 `out/step198.log`（现盘，本件引用来源） | `STEP198: OK`（判定行 861 字节、13 段、66 槽；开局往返自校原文见下） |

开局自校（r4 首行，坑 672/692）：`判定行往返自校：模板 %s 位数=66、槽位表 66 项逐槽验形通过、样板 66 词元经 jbuild->jextract 逐字回环（段数 13/13、首个差异位无；截短走 clip，locale=C.UTF-8）`。

| 腿 | 实测串（原文，尺名随注） |
|---|---|
| 两工程重建 | `[main] 重建 success 行数=1（尺=grep -c 'cjpm build success'）`、`[verify] 重建 success 行数=1`（§5，本批真改 src ⇒ 必须重建） |
| 198A 冒烟三轮 | `smoke1/2/3（尺=VERIFY_ONLY=198A 现跑实印）pass=45 fail=0 RESULT: PASS 恒等式 pass+fail=45 判据数 45` |
| 197A 旁证 | `197A 旁证一轮（尺=VERIFY_ONLY=197A 现跑）：pass=20 fail=0（旧面未受动，只证现树跑测仍绿）` |
| 全量三轮 | `round1 rc=0 exc=0 pass=15756 fail=0 18:29:52`／`round2 rc=0 exc=0 pass=15756 fail=0 18:32:44`／`round3 rc=0 exc=0 pass=15756 fail=0 18:35:35`；判定行钉 `全量三轮 pass=15756/轮 fail=0（基数 15711+净增 45）`。日志里 round1/round2 各成双是 §6 先 `tee` 流、后 `tail -8` 回显同一文件所致，非跑了两遍 |
| order191 | `order191 现盘账：臂账 9/9/0=驱动实测 9（锚 9）｜GUARD 命中 1 判定行 1｜日志比 tunnel.cj 新=是｜台架 sha12=0b04db3a9d2d 仓内 0b04db3a9d2d｜牙串 8 条 c180609b2f4e` |
| 前置点名（§4b） | `前置点名通过（改动集 16 件且 src 恰 2 件｜交付件 6/6 齐｜三账 730/25/0 零动｜tunnel.cj 1337行/581983240380｜六面 sha 不换｜198A sha=190bdca829a4 分组 3/9/13/12/6/2｜基线 50 键只漂 [array_index_writes_sites head lines module_edges pkg_edge_list]（lines 净额 244、站点位移 12 条）｜面树双尺漂动 2 件全归因、指纹新增 1 改面 1 未登记 0（正证腿越界 1）｜…）` |

## 三、面 198A 与源形尺（为什么两条都要有）

面测的是 `VerifyHostKey` 这个**纯函数**认不认签名，它测不到调用点：若有人把调用搬回 `if (hostKeys.size > 0)` 之内、或改成 `if !InsecureIgnoreHostKey { … }`、或把第三实参从 `h` 换成别的串，**198A 整张面依旧全绿**（#205 的原缺陷正是"解析完就丢"，函数在而没人用）。所以次序主张进源形尺 `vshape198.py`。

现跑（本件收盘前最后一次，尺=`vshape198.py <仓根>`，被测件 `83fa80c7ea7b`/906 行）：

```
[OK ] vshape198.def-in-key-cj: key.cj 里 public func VerifyHostKey 定义 1 处（期望恰 1）
条数 15 通过 15 失败 0  ⇒ 恒等式 pass+fail==15: True（尺=vshape198 实测计数，非写死）
被测件 sha12=83fa80c7ea7b 行数=906
VSHAPE198: OK 15 条｜无条件+先于 hostKeys 比对（#205）
```

词法一律 `strip_cj`（坑 640/647），且断言剥离前后行数不变；起点自证**不计入判定条数**（它是闸不是主张，漂了直接 FATAL 而非记红）。

## 四、面有牙反证 `teeth198a.sh`（十臂：面 5 + 尺 5）

判定行（`out/teeth198a.log` 现盘，原文）：

```
TEETH198A: OK 臂数 10（面臂 5 条红串 E_decoy=0 A_bytes32=1 B_oid=2 C1_sigtrail=1 C2_hktrail=3 /
尺臂 5 条红串 D_gate=2 F_arg=1 G_drop=1 H_after_sessid=2 I_onlylog=1）
+ 恒等式面 pass+fail==45 尺条数==15 + 面盲区自证 handshake 出现 0 处 + 红集合互异 10/10
+ 还原后三件 sha12 与起点同值 2bf0aa5afa75/83fa80c7ea7b/190bdca829a4
```

step198 §4 只读现盘并做**三处同源**核对（`out/step198.log` 原文）：
`臂账三处同源：ARMS 数组 10 ＝ 调用行 10（面 5 ＋ 尺 5）｜诱饵臂名现取 E_decoy（尺=sed 末参 1）`、
`teeth198a 现盘账（尺全现取）：臂 10（面 5＋尺 5；驱动三处 10/10/10）｜红串 面[5条=0/1/2/1/3] 尺[5条=2/1/1/2/1] 逐臂撞同名 .red 全等｜恒等式 面 45==45 尺 15==15｜盲区 handshake 0 处（0）｜互异 10/10（判定行 10/10）｜诱饵 E_decoy 红 0、有牙臂 9｜还原三枚 2bf0aa5afa75/83fa80c7ea7b/190bdca829a4 == 现盘 2bf0aa5afa75/83fa80c7ea7b/190bdca829a4｜产品树注入痕 transport=0 key=0`。

扫测侧留档（红集合**由扫出定**，不预设）：`out/sweep198.log` 末行 `SWEEP198: DONE 源形尺臂 5 条 / 行为面臂 5 条`、`out/sweep198b.log` 末行 `SWEEP198B: DONE 行为面臂 5 条｜WANT=45`，两者均带 `[RESTORE] key.cj 还原后 sha12=2bf0aa5afa75（须等于起点）`。

判定行的**开局往返自校 + 打印前反抽**另有干跑腿 `out/step198.c1drv.log`：`C1DRV: OK 腿数 11 通过 11 失败 0（尺=RES 实测计数）`——其中一条反证腿故意把 diff 件换成另一件，尺当场红：
`AssertionError: 件 src/transport/ssh/transport.cj 的 @@ 头净额求和 +12 ≠ numstat 净额 +6（尺=两条独立通道：@@ 四列相减求和 vs --numstat 两列相减）⇒ 位移窗与改动量脱钩，diff 件不是这件（坑 668）`。

## 五、§7 三通道尺的干跑腿（坑 638/657：每条 die 必须有落点）

`sbx198/t7.sh`（正 1 + 反 7 + 三条取值自证，共 11 腿）：`T7: OK 腿数 11 通过 11 失败 0（尺=RES 实测计数）`。
反腿逐条注入变异件并断言红因子串命中：`通道 A/B 不等` / `≠ 行内自报 nch 3 × 2` / `通道 B 命中 0 行` / `痕内 Δ 自相矛盾` / `wrapper 锚 329280dcb2f2 ≠ 常量` / `≠ 本腿常量 ARTSHA_PRE` / `抽出 5 枚 12 位 sha`；变异件只写沙箱、现盘 `$ARTDIR` 全程只读。
正腿三条：`VALS NCH7=2 NAP=4 NB7=2 N7=3 nP7=3 A_C=21d902a0b66d A_S=d5cb38a1fca6 W12=329280dcb2f1 STATE=pre`（整串撞平锚）、`MISS[]`（pre 态零红）、判定痕单行落盘（`grep -c '^  工件起点账（尺='` 必须 =1，坑 648②）。

## 六、工件腿与批 196 锚（待 `art198.sh` 正式跑后回填）

本批动了 src ⇒ 工件必须重建（`art198.sh`）。旧锚**三通道换形**（照抄 close198 §7 同口径，坑 640；批 194 的 `art197.log` 里**没有**批 192/193 那种两行配对块 ⇒ 旧尺不可照抄）：
A = §5 箭头行 `^  漂移实测 nch=[0-9]+ `（枚数与 sha 同源不同形，词元实计必须 = nch×2）；
B = `BUILDINFO/README 要抄的唯一出处：` 行按件名取 64 位 sha，前 12 必须撞平 A；
C = `^  name 旧=[0-9]+ 新=[0-9]+ Δ=-?[0-9]+$` 包体账行，且痕内 `Δ == 新 − 旧`（痕自证）；
wrapper 一枚不在 `art197.log` 里（批 194 只重建 core/cli）⇒ 取 `out/art196.log` 的 `^  wrapper 锚撞平：… 字节… == 现盘…` 行，并与起点常量 `ARTWRAP_PRE=329280dcb2f1`、现盘 `SHA256SUMS`、现盘 `sha256sum` 三处对撞。
另加**跨腿对撞**：从 `out/close198.log` 的 `^  工件起点账（尺=` 行抽 `起点 core= cli= wrapper=` 三枚，必须与本腿现取逐字同值（两套账 = 本腿停）。

`art198.sh` 出货后须为批 196 留下可直接引用的锚形：§5 箭头行、§7 两行包体账、§5 `  wrapper 锚撞平：… 字节 … == 现盘 …（尺名=…）` 行、末行 `BUILDINFO/README 要抄的唯一出处` 含两枚 64 位 sha ⇒ 批 196 的 `close199 §7` 可把 `ART_PREV` 指 `out/art198.log`、`ART_WRAPLOG` 从 `art196.log` 迁到 `art198.log`。

| 槽 | 收盘终值（现取尺名随文） |
|---|---|
| 新锚 core / cli | `harbor-core-linux-x86_64` **25490392 B / sha256 `d0cb51ad552b69fb95c7cba007f173884d773b70b6671c14c7272b052b4d57e4`**（前 12 `d0cb51ad552b`）、`miaomeng-cli-linux-x86_64` **25659712 B / sha256 `0f4213d501b084f2ef0559f643a71ec8c071c7a22a4199bd58a7968eaf6b4fad`**（前 12 `0f4213d501b0`）；旧锚→新锚箭头行原文 `漂移实测 nch=2 / 比锚 2 枚（尺名=§5 逐枚前 12 位比对）：core 21d902a0b66d→d0cb51ad552b cli d5cb38a1fca6→0f4213d501b0` |
| wrapper | 零漂 `329280dcb2f1` / **550 B**，原文 `wrapper 锚撞平：329280dcb2f1 字节 550 == 现盘 550（尺名=hex12 vs /home/zen/cjtmp/gate/out/art196.log 锚行；本批不重建壳件 ⇒ 零漂硬闸）` |
| `SHA256SUMS` 行数账 | 整份 `10:10`（旧:新）**行数差 4 == 2×nch**；复验 `sha256sum -c SHA256SUMS` 失败行 **0**（尺=计数现取） |
| 包体台账 | `73 → 75 含表头非注释行（76 → 78 总行）`；`Δ` 与 `stat -c%s` 逐枚等值 **core=24296 / cli=24240**（尺名随文，三把尺互差表头/# 头，不许混引，坑 655） |
| 链核（独立口径，坑 625） | `git 批号 37 个（起 158）｜台账覆盖 38 个`、`链核结论：无漏记（RED 0 条）`、判定段 `链核 ok：RED 0 条｜清单行 2 条在盘｜批 195 已退出清单（实测 0）` |
| 收盘链四件 sha12/行数 | 见 §一 链件行（九件台架==仓内 `cmp -s` 全等）：`step198 54913d93b0c9`/1093、`rebase198 49281235ddf1`/400、`close198 de8ae65827a7`/1301、`art198 6aa5aa13bba2`/667、`teeth198a 3e514a4c60aa`/367、NC 三件 `94c60158a652`/95・`f421a5cc7f38`/89・`fd8d64e0b8e1`/101、`order191 0b04db3a9d2d`/266 |
| 台架回灌 / 落点越界 | `台架回灌 12 件 cmp 全等`、`落点越界闸 8 件缺 0 件`（尺=`cmp -s` 逐件 + 清单现取） |
| 批 196 引用锚形 | `ART_PREV=out/art198.log`、`ART_WRAPLOG=out/art198.log`（本件已含 §5 箭头行、§5 wrapper 撞平行、§7 两行包体账、末行「唯一出处」两枚 64 位 sha ⇒ 不必再回退到 `art196.log`） |


## 七、本批新认与复发的坑（全文见 `tracking/ISSUES.md`）

- **复发（坑 695/692 同族）：判定槽名笔误在 §7 才炸**。`XCSV` ⇒ `XKCSV` 三处；r2 三轮跑测数据全绿却在判定段 `unbound variable`。口径不变：判定行的槽名必须经开局 `jbuild->jextract` 回环，**回环样本要覆盖到最后一个槽**，否则笔误只会在链尾现形。
- **新认（坑 709）：`cp -p` 以 root 入仓 = 给下一轮造雷，且属主闸第一次实战就有牙**。挂账 #211 补的属主闸在 r3 抓住 `tools/refactor-gate/gate/step198.sh(root:root)`（红因文本自带后果说明：`台架 cp -al 副本会静默少件、NC 会 PermissionError 而链上记 DONE`）。口径：**每次 `cp` 入仓同行 `chown zen:zen` 并 `chmod 755` 两侧**，收盘前 `run_gate.sh owncount` 必须为 0。
  本批这条口径随后又复发两次，且第二形更隐蔽：**任何以 root 身份"改写"已存在件的动作都会把属主换成 root**——
  `cp -p` 改链件是一形，编辑器写 `tracking/ISSUES.md` 与记录件本身是另一形（`ls -l` 当场变 `root root`）。
  ⇒ 扩成：**改完立刻 `stat -c %U:%G` 复验**，不只看 `cp`。本批收盘前实测三处 root 件计数
  （尺=`find <根> -user root`，排除 `.git`）：仓内 **0**、`verify` 树 **0**、`artifacts` **0**。
- **新认：driver 日志同名重定向会覆盖失败轮的痕**。r1 的 `> out/step198.rerun.console` 被 r3 复用同名覆盖 ⇒ r1 死因只剩"痕文件行数与停止位置"这类间接证据。口径：重跑腿的 console 归档名**必须带轮次号**（`.b<批>r<n>`），与坑 528 同源。
- **换形留痕：旧锚配对块尺在批 194 的痕上命中 0 行**。`art197.sh` §2 的两行配对块 awk 状态机（`^  [^ ]+  sha12=…  mtime=` + `^    完整 sha256 …`）对 `out/art197.log` 恒不命中 ⇒ 照抄只会 die「配不出工件对」，而树没问题：**尺过期不是盘过期**（坑 653）。因此批 195 起换三通道，`close198 §7` 与 `art198 §2` 同口径（坑 640）。
- **留档说明：`out/faces.pre198.txt` 首固于 r1（17:19:52），r4 得 `=SAME`**。批 196 引用它时，对照侧覆盖的是批 195 的 r1 时点状态（r1 之后 src／面逐字未动，r4 现取件数 138 与之一致，`stat -c%s` 同 7951 字节）——不是"本批开工前"。
- **新认（链第二腿 rebase198 的四轮，坑 705–708）**：首跑 §1–§4 全绿、§5 红在 NC 腿的同批闸上。四条串：
  ① 假绿形 `NC188: OK 三哨兵×三臂 10/10 全过` 与日志第 1 行 `FATAL facts.191.ld.json 比当前树旧（坑 631）：module_edges: …` 并存
  （`|| die` 挂在 tee 上 ⇒ 取 `${PIPESTATUS[0]}`；消费侧另加 `grep -cE '^FATAL ' == 0`）＝**坑 705**；
  ② 红因是腿的 `FACTS` 默认件（批 191 现树采集）过期——本批新增一条 import 边就把它冲了，批 192–194 没冲上＝**坑 706**
  （两向控制实测：传件 rc=0 `[GUARD] facts.rebase198.json 与现树同批（8 键全等，坑 631）`、默认旧件 rc=1）；
  ③ §3 已入库使 §1/§3 不可重入，重跑若把新基线当"重定前对照侧"就是自己跟自己比＝**坑 707**
  （三闸实测串：`归档沿用：… 与 git show HEAD 里的基线逐字节同（sha12=2fe544ce6a46…）`、`仓内侧归档沿用 … sha12=abeb7ecbf097`、`入库点重入：records/baseline.json 已等于本轮投影件`）；
  ④ `rebase198.sh: line 303: GATE: unbound variable`（本件仓内侧变量是 `GG`）＝**坑 708**，`bash -n` 查不出。
  轮次痕一律带号不覆盖：`out/rebase198.log.b195r1`（§5 nc190 红）、`.b195r2`（§1 cp 后 cmp 自炸）、
  `.b195r3`（§3 入库前 cmp 自炸）、`.b195r4`（§5 变量名）、`.b195r5`（**首条 `REBASE198: OK`**：NC 三腿判定计数 10/6/6、
  入库件 sha12 `abeb7ecbf097`，但 §1 说明行把变量写进命令替换 `$(OLDS)` ⇒ 归档侧槽静默印空＝坑 708 第二形）、
  `.b195r6`（修尺后的**正式轮**，实测 32 行 / 4989 B / `^FATAL `＋`REBASE198: FAIL` 痕 **0**：说明行三槽全非空
  `起点等值实测（尺=cmp -s）：records abeb7ecbf097｜台架侧 abeb7ecbf097｜归档侧 2fe544ce6a46｜…`，判定行与 r5 同值
  （NC 三腿 `10/6/6`、入库 sha12 `abeb7ecbf097`、lines `128109->128353`）；与 r5 的痕差**恰 3 行**＝前序退出的时钟、
  归档侧槽补上、nc191 归档行改印「存在即跳过、不覆盖」（坑 656 的正面处置））。
  三件台架↔仓内 `cmp -s` 全等并入仓：`nc188.sh 94c60158a652`/95、`nc190.sh f421a5cc7f38`/89、`rebase198.sh 49281235ddf1`/400（收盘终值以本件 §一 链件表为准）。
- **close198 的四轮 pre + 一轮 post（坑 710–713）**：判定行只引串，轮次痕一律带号不覆盖（`out/close198.log.b195pre1`／`.b195pre2`／`.b195pre2x`／`.b195pre3`、`out/close198.console.b195pre{,2,3,4}`、`out/close198.console.b195post1`；起点盘 `out/tree198.manifest.b195pre1`（`790eea5179e1`/89）与 `.b195pre3`）。被测件（src 两件、198A、vshape198.py）四轮逐字未动，红因全在尺子。
  ① **pre1** 两条红因并列：`源形尺条数实测 17 ≠ 锚 15（尺=grep -cE 行首 rule 锚…）` 与 `step198 印红集合互异 10/10、并集 10 条 ≠ 本腿实测 10/13（尺=同名 .red 的 sha256-12 去重计数）`＝**坑 710**——对照两侧量的不是同一个量：前者把"出现数"当"判据条数"（`vshape198.py` 的 `before-sessionid`/`def-in-key-cj` 各在 if/else 两分支出现 ⇒ 行锚 17、去重 15），后者拿 step198「互异」的**分母**当**并集条数**。处置：并集两槽各自撞 `$TEETH_N` + 界内恒等式 `MAXARM ≤ NRD ≤ NTOT_RED`。
  ② **pre2** 仍红 `源形尺判据条数实测 17 ≠ 锚 15（尺=rule 名去重现取…）`：第一版修尺只写 `LC_ALL=C sort` 却在红因文案里自称"去重现取"＝**坑 712**（红因文案与算法各说各话）。处置：`sort` + `uniq` 两级，并现取 `NA`（抽取命中）／`VS_OCC`（行锚）／`VS_GOT`（去重）三量互撞 + 非空闸 + 重名 ≤2 闸；干跑自量 `行锚 17 / 命中 17 / 去重 15` 才让这条腿有落点。
  ③ **pre3** 红 `FATAL 判定行逐臂串 [6] 的项数 ≠ 红臂清单 0 条（尺=按 / 切分实测）`：两条从 close197 遗传的旧槽形断言（那时逐臂串在 C3B）引用的 `$ARMS_RED` 在本件**从未定义**，而 `set -u` 在 `$(…)` 子 shell 里只炸子 shell ⇒ 父进程拿到空串、`grep -c .` 得 0，红因自己印假话＝**坑 713**。处置：断言改吃本件实有的 `$C3C` + 臂表 `$NAA`（§2 已钉 `NAA==TEETH_N`）；另以静态审计尺（引用集 − 赋值/`read`/`for`/`printf -v` 声明集）复扫全件，除已修项无其它真未定义名。
  ④ **未爆先修的结构性洞**：`JTMPL` 41 槽 vs `jbuild` 调用位 37 值、`read` 只 37 槽名——`printf` 缺位补空串、`read` 整体左移，而开局 `DJ` 样板往返自校（模板⇄抽取尺 41/41）**看不见**调用位＝**坑 711**。处置：调用位改数组 `JA` + `${#JA}==${#DJ}` 闸 + 空值闸 + 槽名补齐 41；JLINE 打印前再加逐尺词元闸（`P0..P7` 各尺命中词元数 == 该尺 `\<digit>` 捕获组去重数，合计 == 模板槽数）。pre4 实测 `判定行往返自校 41 词元/10 段 通过`、八尺 `6/5/7/5/7/1/6/4 组 == 6/5/7/5/7/1/6/4 词元，合计 41`。
  ⑤ **pre4 首条绿**（35 行 / `^FATAL ` 0 / rc=0）：`CLOSE198: OK … 新盘 tree198 89 条（新建固化）｜工件态 pre 3 枚 旧锚 21d902a0 新锚 未换`；41 槽反抽↔现取逐位等值。**post** 轮（art198 之后重跑，同样 41 槽）：`CLOSE198: OK … 改动集现取 26 件（仓内 24 件 / 面树归因 2 件）… 新盘 tree198 89 条（SAME）｜工件态 post 3 枚 旧锚 21d902a0 新锚 d0cb51ad`，36 行 / FATAL 0 / rc=0。**两态差额只有一处**：仓内 23→24（post 时 `close198.sh` 自身的修尺改动已入仓），槽形与其余各槽逐字同值。
- **坑 528/656 的一次自家复发**：post 轮起跑前我把 pre3 痕归档了，却没先归档 **pre4 的 `out/close198.log`**（本件开局 `: > "$LOG"` 直接截断）⇒ pre4 的正式日志被 post 覆盖。事后核对：pre4 全文（含 `CLOSE198: OK` 判定行）仍完整保存在 `out/close198.console.b195pre4`（`say` 同步 tee 到 console），本件记录因此只引串不引时刻。口径补一条：**撤下 / 重跑同一条腿之前，先把上一轮的 `$LOG` 本身带号归档**，归档 console 不算归档 log。
- **结转不变**：#208 SPECS 单表（本批只落 `step198.sh`，词锚现取 `SPECS=5 tcheck=4`、槽位表 66 项；
  `close198`／`art198`／`rebase198`／`teeth198a` 词锚各 `0/0`）；#219＝坑 711 的"模板⇄调用位⇄槽名"三侧同源
  闸推广到 `art19x`／`rebase19x`（本批实测 `art198` 30 槽 == 调用位 11+8+11、`rebase198` 11==11，仍是手抄而无闸）；
  #215 只欠 `$O` 旧 scratch 归口（root 件计数常态闸已随 #211 落地）；#182/#197/#199/#202 余项照旧。
  **#211 不在结转列**——三项本批全落，原判读见 §八。

## 八、收盘后勘误（推送 `mutsumi` 之后自查发现的两处文字假话，全部现取重证）

推完盘我按「文档说的和树里的一样吗」回查挂账结转列，抓到两条假话。**判据全绿而文案是假话**属坑 662 一族，
而这一族第二次复发在同一件挂账（#211）上——上一批我为它立账，本批自己又踩。

1. **「`run_gate.sh owncheck` 子命令未落」是假话。**
   - 根因：我把**子命令名**记成了 `owncheck`（那是 `run_gate.sh:43` 的**函数**名），按不存在的名字 `grep` ⇒
     零命中 ⇒ 直接记「未落」。现取：`run_gate.sh:68` 有子命令 `owncount) echo "OWNCOUNT $(owncount)";;`，
     `:40` 注释点名「挂账 #211：这把"全仓 root 件计数"的尺此前在三处各抄一遍 find（本件、`close192.sh:174`、
     `step198.sh` §0）」，`:96` 仍按原语义调 `owncheck`（FATAL+exit，供 `nc`/`ncall` 用）。
   - 口径：**写「某项未落」之前必须先 `grep -n` 出被测标识符的行号**；查不到时先怀疑名字写错，不许立刻判被测件没做。
2. **「NC 四件副本完整性对撞没进判定尺」是假话。**
   - 我把「臂内实测 11 件全同字节」误当成「尺未生效」。现取：尺在 `gate/copycheck.py`——`:26` 真树侧 0 件即
     `FATAL … 这把尺空转，没资格给副本记绿`（坑 646 反空跑），`:32-35` 不同树即 `raise SystemExit`
     （**中断该腿**，不是记一笔绿账）；接线 `nc188.py:130`／`nc189.py:82`／`nc190.py:87`／`nc191.py:103` 各一次，
     另 `art198.sh`／`close198.sh` 同调；日志现取串 `files=481/481`，真树侧 `find src -name '*.cj' | wc -l`
     现取同为 **481**。
3. **计数尺的子串误命中（记为坑 712 的第二形，不另立号）**：我核 #208 时用 `grep -c 'SPECS\|tcheck'` 得到
   `close198.sh:0 / step198.sh:9`，又把 `art198.sh` 的 4 当成落地——那 4 处全是日志文件名 `artcheck198.log`
   里的 `tcheck` 子串。词锚重计（`\bSPECS\b`、`(^|[^a-z])tcheck`）后：`step198.sh` `SPECS=5 tcheck=4`、
   其余四件 `0/0`。口径：**哨兵词一律词锚**，否则计数凭空多，「已落／未落」两句都可能写反。

**净结果**：#211 三项本批全落 ⇒ 从结转列删除；结转列补入 #208 的真实缺口（close／art／rebase／teeth 四件侧
未接 SPECS 单表）与 #215 的残余（只欠 `$O` 旧 scratch 归口，root 件计数常态闸已随本条落地）。四件文档
（HANDOVER §一百零八、features、BUILDINFO、README）与三份 AGENTS 的结转行同步改写完。
