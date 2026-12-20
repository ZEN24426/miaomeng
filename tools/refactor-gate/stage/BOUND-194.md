# 批 191 主线工单 BOUND-194（挂账 #71 / 计划 Step 3-③）：越界 30 条的分组处置与"减 G1 必伴 +R2"的对偶约束

取证时刻：2026-12-20 19:4x–20:1x，HEAD=`7c738d8`，`src` 面 481 件 / 128084 行 / 142 包（`work194b/facts.194.json` 现取）。
行号与计数一律**现取**（坑 648①）；本件只写"账在哪、每条处置要付什么、撞哪些判据、不裁决就不动"，不含已批准的实施。
**本批 `src`/`verify` 零字节改动**（理由见 §7），交付物是四把尺子 + 一张裁决票。

## 0. 一句话主张

#71 那 30 条越界边（93 个 import 行）里，**45 行只为一个 5 行的注解类**、**31 行是 `listener.config` 的归属争议**、
**只有 7 行是真正的"数据面伸进 schema"**。但三把尺子同值钉死一件事：**每减一条 G1 越界，就必涨 R2 的 ctl→契约层包对/边权**
（`mortis-ctl` 越权目标集合含 `mutsumi-contract`）⇒ 这不是"消依赖"，是"把依赖从红线① 那一侧挪到红线② 那一侧"。
所以本批**不入树**：放宽或重定 R2 棘轮属于业主裁决范围，我不自作主张（坑 489 的反面——判据有牙不等于有权改判据）。

## 1. 现账（全部现取，含出处）

| 读数 | 值 | 出处 |
|---|---|---|
| G1 越界 | **30 条 / 93 行** | `facts.194.json` 的 `boundary_violations` / `schema_import_sites_from_data`，与 `bound.py` 复算集合相等 |
| 符号站点 | **670 处** | `edges71.py` 现扫（四形站点尺，含 `Name[…]` 以覆盖 `@Tag["x"]`） |
| 模块最小割 | **0** | `scen71.py` 的 `cut_of`（mas.py 同尺序 DP）⇒ 包级图已是 DAG，越界是"归属命名"问题不是环 |
| R2 ctl→数据面 | **89 对 / 151 边** | `facts.194.json.module_edges` 的 `mortis-ctl->*` 非 CTL 目标求和 |
| 三账 | `lock_total 730` / `tunnel.lock 25` / `lockdial 0` | 副本树现采**逐字零动** ⇒ 本处置与锁账无关 |
| `unmapped_packages` | **0** | 但这把尺**被 map 的两层兜底遮成恒绿**，见 §5.2（新认坑 663） |

## 2. 分组表（30 条 / 93 行 / 670 站点，合计与现账逐字闭合）

按"这条越界边的 import 行由哪个处置单位构成"分组（尺 = `edges71.json.rows[].written`，`mv71.py` 同一分解）：

| 组 | 边 | 行 | 站点 | 构成（`from->to` 行/站） | 处置性质 |
|---|---|---|---|---|---|
| **A1 纯 `listener.config`** | 16 | 31 | 81 | `listener.inbound→config` **13/31** 是大头，余 15 条各 1–3 行 | 归属争议（#122 裁决 A 把它划 schema） |
| **B1 纯 `Tag`** | 2 | 19 | **176** | `listener.inbound→common.json` 17/138、`adapter.provider` 2/38 | **词汇归位**（注解类搬错包） |
| **B2 `Tag` + 其他** | 3 | 33 | **364** | `adapter.outbound` 23/324、`adapter.outboundgroup` 8/28、`rules.provider` 2/12 | 半归位（搬完 Tag 仍留他形） |
| **C1 纯 `OptVal`** | 1 | 1 | 4 | `adapter.outbound→common.structure` 1/4 | 词汇归位，**R2 汇率 0** |
| **C2 `OptVal` + 其他** | 1 | 2 | 30 | `adapter.provider→common.structure` 2/30 | 半归位 |
| **D 真越界** | 7 | 7 | **15** | `adapter→json` 1/2、`adapter→structure` 1/3、`outboundgroup→structure` 1/2、`listener→structure` 1/1、`inbound→structure` 1/3、`rules.provider→structure` 1/2、`rules.provider→yaml` 1/2 | 需要**接口下沉**，不是搬文件 |

三点要记牢（都是本批现取，不是记忆）：
- **行数量级与站点量级不同向**：B2 只有 3 条边 / 33 行，却压着 **364 个使用站点**（占 670 的 54 %）⇒ "改 import 行"便宜、"改字段用法"极贵，工单不许把两者混成一句话。
- **D 组 7 条 / 7 行 / 15 站点**——修正了旧记忆里的"D 组 15 行 / 24 站点"（那是批 173 的口径，`#122` 改判后已漂）。
- **`listener.inbound` 一条边同时是 A1（13 行）和 B1（17 行）的头** ⇒ 它单文件占越界行数 30/93，任何分步处置都要先动它或绕开它。

## 3. 汇率表（`mv71.py`：逐处置单位的 G1 收益 × R2 代价）

单位集取 `written` 路径（整包与包内符号是**不同**处置单位）；`ctl 引入者`由现树扫（三形 import + 最长前缀回溯 + `strip_cj` 词法口径，与 `edges71`/`bound`/`judge` 同尺）。

| 处置单位 | 越界行 | 可消边 | R2 代价 | ctl 引入者分布 |
|---|---|---|---|---|
| `mihomo.common.json.Tag` | **45** | 2 | **+2 对 / +3 边** | `config×1`、`hub.route×2` |
| `mihomo.listener.config`（整包改判） | 31 | **16** | +3 对 / +4 边 | `config×2`、`hub.executor×1`、`hub.route×1` |
| `mihomo.common.json`（整包改判） | 8 | 1 | +3 对 / **+13 边** | `common.convert×2`、`config×1`、`hub.route×10` |
| `mihomo.common.structure`（整包改判） | 6 | 5 | +1 对 / +1 边 | `config×1` |
| `mihomo.common.structure.OptVal` | 2 | 1 | **+0 对 / +0 边** | 控制面零引入（实测） |
| `mihomo.common.yaml` | 1 | 1 | **+0 对 / +0 边** | 控制面零引入（实测） |

**重叠计量：同一行落进 ≥2 个单位的有 58 行**（整包动作确实含其符号动作）⇒ **本表列不可相加**，
逐单位独立核算才可用来选处置。这是 `mv71.py` 末行现印的，不是我在工单里手算的。

性价比排序由此表直接得出：**`OptVal` 与 `common.yaml` 是唯一 R2 汇率为 0 的两笔**（合计只减 3 行 / 2 条）；
**`Tag` 用最贵的一条换最大一行数收益**（45 行 = 越界行数 48 %，代价 +2 对/+3 边）；
**`common.json` 整包改判是陷阱**（只消 1 条却涨 13 边，因 `hub.route` 独自引 10 行）。

## 4. 选项实测表（`scen71.py`：同尺算 G1 / 割 / R2 三件后果）

基线自校：本件复现 `bound.json` 的 **30 条 / 93 行**（复现不了即 FATAL），故下表与现账同源。

| 场景 | 越界条 | 越界行 | 割 | R2 ctl→数据面 | 新增 |
|---|---|---|---|---|---|
| S0 基线（现账） | 30 | 93 | 0 | 89 对 / 151 边 | +0 对 / 边 +0 |
| S1 `Tag` 搬去 contract | **28** | **48** | 0 | 91 对 / 154 边 | **+2 对 / 边 +3** |
| S2 `OptVal` 搬去 contract | 29 | 91 | 0 | 89 对 / 151 边 | **+0 对 / 边 +0** |
| S3 `listener.config` 改判 inbound | 15 | 70 | 0 | 92 对 / 155 边 | +3 对 / 边 +4 |
| S4 `listener.config` 改判 contract | 15 | 70 | 0 | 92 对 / 155 边 | +3 对 / 边 +4 |
| S5 = S1 + S4 | 13 | 25 | 0 | 94 对 / 158 边 | +5 对 / 边 +7 |
| S6 = S5 + S2 | 12 | 23 | 0 | 94 对 / 158 边 | +5 对 / 边 +7 |
| S7 schema 整体归 contract | **0** | **0** | 0 | 97 对 / 170 边 | **+8 对 / 边 +19** |

三个结论：
1. **割恒 0** ⇒ 所有场景都不产生环，越界纯粹是"模块命名归属"层的账；
2. **G1 与 R2 严格反向**：S7 把 G1 一次清到 0，代价是 R2 涨 **+8 对 / +19 边**——正好是"schema 那 30 条越界换成 ctl 伸进契约层 8 个包对"；
3. **S3 与 S4 读数逐字相同**（15/70、+3 对/+4 边）⇒ `listener.config` 改判去 inbound 还是 contract，在 G1/R2/割三把尺下**完全不可区分**，这个决策只能是语义裁决（#122 已裁 A 归 schema），数据给不出答案。

## 5. 对偶约束与 map 的两层兜底

### 5.1 减 G1 必伴 +R2（量化）

`judge.py:ctl_reach_delta` 对每个 `mortis-ctl->X` 键判两条：**新增包对即红**、`pkg_edges` 边权上升即红。
而 `CTL = {mortis-ctl, mutsumi-schema}` ⇒ `mutsumi-contract` 是 R2 的**越权目标**。于是把 schema 侧的类型词汇
搬到契约层，只是把红从"G1 数据面→schema"改写成"R2 ctl→contract"。副本树实测（`tagmove194`）：

```
mortis-ctl->mutsumi-contract：包对 8 → 10（+2）、边权 19 → 22（+3）
新增包对恰为：mihomo.config->mihomo.common.tag、mihomo.hub.route->mihomo.common.tag
其余七个 ctl 键逐字零动
```

⇒ **本批不做任何"R2 放宽"或"baseline 重定"的自作主张**；三选项见 §8。

### 5.2 新认坑 663：`unmapped_packages` 被 map 的两层兜底遮成恒绿

首版 `nc194 A_mapteeth` 的判据是"map 少 `mutsumi-contract<TAB>mihomo.common.tag` 一行 ⇒ `unmapped_packages` 必须恰 1"，
**实测当场红**——不是尺子写错，是门禁真有兜底：

- `modules.map:68` `mutsumi-base<TAB>mihomo.common`
- `modules.map` 末尾 `mutsumi-core<TAB>mihomo`（终极兜底，覆盖整棵 `mihomo.*`）

现取四读（同一棵已搬 Tag 的副本树，只换 map）：

| map 变体 | `mihomo.common.tag` 归属 | `unmapped_packages` | G1 越界 | ctl→base | ctl→contract |
|---|---|---|---|---|---|
| 无 tag 行 | `mutsumi-base` | **[]** | 28 条 / 48 行 | 21 对 / 48 边 | 8 对 / 19 边 |
| 有 tag 行 | `mutsumi-contract` | **[]** | 28 条 / 48 行 | 19 对 / 45 边 | 10 对 / 22 边 |
| 再删 :68 | `mutsumi-core` | **[]** | 28 条 / 48 行 | 0 对 / 0 边 | 8 对 / 19 边 |
| 连终极兜底一起删 | `UNMAPPED` | **33 件** | 28 条 / 48 行 | — | — |

四条口径由此定死：
1. **忘写 map 行不会红**，只会被静默算进 `mutsumi-base`；把 :68 撤了还会掉进 `mutsumi-core`（红线② 更该守的地方）；
2. **那一行 map 是 R2 红落点的唯一开关**：红量守恒 ±2 对/±3 边（base 减的正是 contract 加的，含 `tag` 的包对两读均是那两条）⇒ 没有多算也没有漏算；
3. **G1 越界读数对 map 归属行完全不敏感**（四读恒 28/48）⇒ 入树时 G1 的减账**只来自 `src` 搬运**，§9 的 baseline 口径据此写；
4. `unmapped_packages` 这把尺本身在终极兜底之下**是有牙的**（撤两层立刻炸 33 件），平时恒绿——
   所以"新包归属必须显式登记"这条**不能**用 `unmapped==0` 守，必须改钉"本批新增包的归属模块 == map 里那条显式行"（挂账 §10）。

## 6. 可行性探针与有牙腿

### 6.1 `Tag` 试搬（整树副本，主仓零动）

处置件 `gate/move_tag194.py` 在 `/home/zen/cjtmp/tagmove194/miaomeng` 上落盘：**改 59 件 + 新建 `src/common/tag/tag.cj`（10 行）**，
`cjpm build` 全绿（`out/tagmove194.build.log` 现取 4028 行）。件内另有两道闸：主仓下笔必须 `MOVE_TAG194_INTREE=1`、
非幂等（新包已存在即 FATAL 且**早于任何写盘**）。收尾自证用两把尺交叉——严格尺（裸引 + 大括号分形）与宽松尺
（`import mihomo.common.json` 行内含 `\bTag\b`）件集必须相等：**首版大括号正则写成 `(^|, )Tag` 恒不命中，
被这条闸当场抓出 `structure.cj` 漏计**（坑 653 的正面用法）。

### 6.2 三版探针工程（行为不变的面板对拍）

`base`（旧包）与 `cand`（新包）逐字节相同、`decoy`（异包同名注解）必须不同 ⇒ 对拍不是恒真。
现取串（`out/tagprobe194.run.log`，三腿各一行）：

```
M1={"renamed":7,"leaf":{"ln":41},"plain":3}
U1={"renamed":9,"om":"x","leaf":{"lname":"L","ln":42},"plain":4}
U2={"renamed":11,"leaf":{"ln":7},"plain":3}
```

`base ≡ cand` 三腿逐字相同；`decoy` 同三腿印成 `{"a":7,"b":"","d":"hidden","e":{"name":"","n":41},"plain":N}` ⇒
**注解一旦不是同一个 `Tag`，marshal 出来的字段名整块改变**——这正是"`Tag` 是两侧共同词汇而非 schema 私产"的
行为级证据。**首版探针把类字段漏写成非 `public`，三腿全成 `{}`**：那是一条零信息假对拍，靠 `A_probe`
的"空对象即红"臂当场抓住 ⇒ 探针腿的"非空"本身也要一条判据守着，不能只看 `cmp` 相等。

### 6.3 六臂有牙腿 `gate/nc194.sh`（本批尺子的自证）

`A_cross`（三把尺同值）`A_mapteeth`（§5.2 的 map 兜底三读）`A_resid`（不幂等 + 零副作用）
`A_blank`（锚失效必须响亮死）`A_probe`（§6.2 的从零重建）`A_move`（越界尺对搬家必须有感）。
判定串与时刻照抄在 `records/BOUND-194-71.md` §三；本件不预判红绿，也不引用未跑完的日志（坑 651）。

## 7. 本批不入树的理由

1. **红线② 双红已定量**（§5.1）：`Tag` 入树即 `contract` 新增 2 包对、边权 +3 ⇒ `judge.py` 的 R2 判据当批必红，
   而放宽 R2 越权目标集合 / 带归因重定 `baseline.json` 都不是我该替业主拍的板。
2. **`verify` 面要跟着换 sha**：`t_struct165.cj:13`、`t_fqn182.cj:81` 引的是旧包限定名 ⇒ 165A / 182A 两张面 sha 必换，
   且按坑 636/637 要重排基线键序 + 重跑 NC 腿（尺子变了，旧日志的绿作废）。
3. **本批没有性能诉求**（红线① 不适用）：这是纯结构性搬运，`lock_total 730` / `tunnel.lock 25` / `lockdial 0` 三账副本实测零动，
   工件必须重建但不会漂收益 ⇒ 与批 190 的 mb193 定案（"上界低于 gperf 分辨力就不动数据面"）不同类，本批的闸门是**裁决**不是**测量**。
4. **D 组 7 条根本不在"搬文件"能解决的范围内**（§2），把它和 B 组捆在一批做只会让工单变成一锅账。

## 8. 裁决票（三选项，只要一个）

| 选项 | 内容 | 后果（现取数据支撑） | 我的评估 |
|---|---|---|---|
| **A 维持红线② 现状** | 不动 `src`、不动 map，Tag 继续留在 schema 包 | G1 恒 30/93；**B/C 组（63 行 / 540 站点）永无解**，只剩 D 组 7 条可谈 | 保守，代价是把"词汇归位"永久挂起 |
| **B 把 `mutsumi-contract` 从 R2 越权目标集合剔除** | `judge.py` 的 `CTL` 只留 `mortis-ctl`；配 NC188 型反证臂保证 `core`/`base` 的 R2 仍红 | S1 直接可做（越界 30→28 条 / 93→48 行、站点零改），S2 免费再减 1 条；S5/S6 才需要另议 | **推荐**。依据是 `records/trial2-readout.md:243` 既有定案原话「mortis-ctl 对数据面只剩 contract 抽象与既有 ctl→out 合法装配边」——契约层本就是 ctl 的合法词汇来源，把它当"越权目标"是口径遗留 |
| **C 带归因重定 `baseline.json`** | 保留 `CTL` 定义，把 `contract` 的 2 对/3 边写进基线 | 账面上"绿"，但**棘轮被这次开口子后就有下一次**；且坑 637 要求每个键带 numstat 出处 | **不推荐**：等于用基线洗白一个本应回答的架构问题 |

补充一句免得被误读：选 B **不等于** R2 失效——`mortis-ctl→mutsumi-core` / `→mutsumi-base` 两条棘轮照旧单向，
本批的 B 臂反证腿（`nc194`）会钉"删掉 `contract` 那行 map 后红落点必须换到 `base`"，即尺子对两侧都仍有感。

## 9. 入树时要撞的判据清单（谁批了谁照单执行）

1. `src`：新建 `src/common/tag/tag.cj`（10 行）+ `move_tag194.py` 改 59 件（副本实测 `+59 / −66` = 净 **−7**，
   加新件 10 行 ⇒ 全树净 **+3**，`lines 128084 → 128087`，numstat 出处在 `records/BOUND-194-71.md` §二）；
   主仓下笔必须 `MOVE_TAG194_INTREE=1`。
2. `modules.map`：加 `mutsumi-contract<TAB>mihomo.common.tag`（**必须同批**，否则静默归 base，§5.2）。
3. `verify` 面：`t_struct165.cj:13`、`t_fqn182.cj:81` 的旧包限定名改写 ⇒ **165A / 182A 面 sha 必换**（不是"不换也行"）。
4. `records/baseline.json`：按上一批键序重排 + 剥 `BASELINE_EXEMPT` 两键 + `indent=2`/`ensure_ascii=True`/末尾换行（坑 636），
   `G1.boundary_violations` 30→28、`schema_import_sites_from_data` 93→48 **带归因放行**（坑 637）；
   R2 键随 §8 的裁决结果变（选 B ⇒ `CTL` 改定义即"尺子变了"型，须重跑全部 NC 腿；选 C ⇒ 边权棘轮键 +3）。
5. 全量 verify 连 3 轮 `fail=0`（批 188 起基线 15659/轮，本批面 sha 换但不增条数 ⇒ 预计仍 15659，**估数前先 grep 上一批 `full*.log`**）。
6. 重建三工程 → `harbor-core` 落 `artifacts/beta1` → 重算 `SHA256SUMS` → 更新 `BUILDINFO`/`README`/`features`/`HANDOVER` → **L3 0 findings** → push → `mm-workspace` 快照。
7. 链件：`step19x → close19x → art19x` 顺序不许倒（坑 649）；`art` 本批是**改动腿**而非沿用证明腿；
   `tree*.manifest` 必须覆盖全部改动件（含 `src/common/json/json.cj`、`marshal.cj`、`structure.cj` 与 59 件里的每一个）（坑 528/646）。
8. `nc194` 本腿入树后会走 `NC194: SKIP` 分支（仓内 map 已含 tag 行 ⇒ 改前/改后对照作废）⇒
   届时要按 §6 换成入树版锚，别把 SKIP 当绿引用（坑 659 行首锚同理）。

## 10. 结转（本批新认，全部待办）

- **坑 663 处置件**：给 `close19x` 加一条"本批新增包的归属必须由 map **显式行**决定"的尺（现取 `pkg_module[X]` 与 map 行比对），
  替代 `unmapped_packages==0` 这种被兜底行遮住的恒绿判据。
- `modules.map` 的 `mutsumi-core<TAB>mihomo` 终极兜底是否该删（删了立刻有 33 件要显式登记）——**结构性问题，待裁决**，本批只立账不动。
- D 组 7 条 / 15 站点：需要接口下沉（`structure` 的 `Opt`/`OptVal` 与 `yaml` 的 `Marshal`），单独开工单，不与词汇归位混做。
- B2 组 364 站点：`Tag` 搬完只改 import，字段用法零改 ⇒ 但 `adapter.outbound` 那 23 行里还剩 `JsonMapping`/`Marshal` 形态，归 A/D 之间，待 §8 定案后再拆。
- **坑 666 处置件（挂账 #188）**：给 `gate/order191.sh` 补"落点前缀自证"断言（坑 656 同形，该件产物全由 `$G/out` 派生）；
  批 191 现取十条在用链件的越界闸账为 **9 有 1 缺**（尺名：逐件 `grep -c '落点越界'`），缺者已在本件与坑账点名，
  `art194.sh` §5b 已把"缺闸件必须有坑账点名"钉成尺 ⇒ 批 192 补完闸后要把 §5b 的缺闸集合转 0 并回填实测。
- **坑 664/665 处置件**：`close194.sh` §13 起用两条静态尺——① 链件正则字符类内出现非 ASCII 字节即点名、
  ② 裸用反引号（命令替换）即点名（扫法：python 状态机剥引号串与行尾注释，**不得**用 `grep` 反斜杠区间）；
  尺自身须带"它本该抓到的诱饵"，否则函数少一个 `continue` 会让判据静默恒真。
- 旧账 #171 / #110 / #182 / #146 结转不变（#181 已于批 190–191 闭，其尾项转入上面的 #188）。

### 10.1 收盘账（批 191 落笔即此，下批起点）

- 链件三件（台架==仓内，`cmp -s` 由批 192 的 close19x 复验）：`gate/step194.sh`、`gate/close194.sh`、`gate/art194.sh`
  的最终 sha256-12/行数一律**现取**（`sha256sum | cut -c1-12` 与 `wc -l`），本文不钉死值（坑 651/655）。
- 起点盘：`records/tree194.manifest` **38 条**（= `tree192.manifest` 28 条 ∪ 本批改动件，自指行剔除；改动集由 §1 现取）；
  首代作废盘留档台架 `$O/tree194.manifest.b191a`，两版差与漂动件数由 close194 §10 **现取**（判据 `行 == 2×件`、
  路径集差 0、每件点名在 §10 改动集 `$CHG4` 内），本文不钉死（坑 651/655；本批末了又给工单和记录件补了账，
  钉死的数下一轮就过期——这正是 §10 从手写清单改成活改动集的原因）。
- 本批新认坑账：**663**（map 两层兜底遮 `unmapped`）、**664**（C locale 下 sed/grep 取补类按字节）、
  **665**（静态尺自造假号，三层修法）、**666**（覆盖账换批必须重扫，`order191.sh` 缺落点闸＝挂账 #188）、
  **667**（写账工具不幂等 ⇒ 前置零命中 + 后置精确枚数）、**668**（判定行反抽两侧同刻同源＝恒真）、
  **669**（sed 替换段 `\10` 起退化 ⇒ 一条 sed 最多 9 组）。
- 判定行闸的牙全部留痕在沙箱（`/tmp/jline194`、`/tmp/b194`、`/tmp/art194j`），**不作正式证据**（坑 656）；
  正式证据只在 `$O/{step194,nc194,close194,art194}.log` 现盘，跨批引用只引串（坑 651）。
- 待业主的两件事不变：**§8 三选项裁决**（Tag 是否入树）与 **#146**（L3 → push mutsumi → mm-workspace 快照）。
