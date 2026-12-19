# Step 3 工单：模块重切的最小割逐条处置（任务 #113 派单 / #119 落地，关联 #71/#114）

证据件：`records/mas_cut.json`（最小割 + 最优层序）+ `records/facts.full.json`（包级 import 全图）。
这三件由 `import.sh` 从台架 `out/` 同步进来，台架路径 `/home/zen/cjtmp/gate/out/` 只是原始现场。
逐条取证在 `records/edge113-A.md`（控制面与入站/出站交界）与 `records/edge113-B.md`（分层倒置）。

**现值以本文件第二节为准**：派单时（旧 map）最小割是 **20 条**；按第一节把 8 行归属改判后复跑求解器，
最小割降到 **11 条**（跨模块包边 631 → 636）。也就是说：**9 条边一行代码都不用改**，
剩下 11 条才需要动数据面/控制面的接缝。

## 一、便宜的那一半：8 行 `modules.map` 改判（0 行代码，实测消 9 条边）

`gate/modules.map` 按下表改（最长点分前缀匹配；同一模块可多行）。「实测」列是 `mas_abl.py` 从
同一基线单独加这一行的割变化，不是相加关系（见文末口径说明）：

| 包 | 现属 | 应属 | 实测割 | 依据 |
|---|---|---|---|---|
| `mihomo.adapter`（根包） | mortis-ctl | mutsumi-outbound | −1 | 实为出站 Proxy 包装 / ParseProxy 工厂，不是"适配层"泛件 |
| `mihomo.component.resource` | mortis-ctl | mutsumi-core | −1 | 被 outbound/geo/core/ctl 四方共用的运行时下载缓存；ctl 侧只有 `hub.executor` 用它的 ETag |
| `mihomo.component.profile` | mortis-ctl | mutsumi-core | ±0 | 随 resource 同批（本行不消边，但不挪就让 resource/profile 分属两层） |
| `mihomo.component.memory` | mortis-ctl | mutsumi-base | −1 | 只 import `std.fs`，ctl 侧零消费者 —— 纯数据面基础件 |
| `mihomo.listener.auth` | mutsumi-inbound | mutsumi-core | −1 | 仅 import `component.auth`，是 core 接口的全局单例持有者，不是入站实现体 |
| ~~`mihomo.ntp`~~ → **勘误见第四节** | mutsumi-resolve | **mutsumi-core**（不是 base） | −1 | 被 `component.tls` 当时钟源用；但 `ntp.ntp` 自己 import `log` 与 `constant`，落 base 必生 2 条逆向边（割 13），落 core 才转顺（割 11） |
| `mihomo.common.callback` | mutsumi-base | mutsumi-contract | −1 | base 反向依赖 constant 是唯一出口，归位即消边 |
| `mihomo.common.convert` | mutsumi-base | mortis-ctl | −2 | 它 import `common.json`(schema) 与 `log`，是控制面侧的转换器，不属最底层 |

**顺序硬约束**：这一步必须**早于 Step 4 改名**。`gen_rename_map.py` 的新包名 = 模块根名 + 尾巴，
改了模块归属就等于改了改名表 —— 先改名再挪包，rename-map 会整片作废。

改完 `modules.map` 必须复算，别拿本文件的 11 条当永久现值。两条命令都是可复现的（求解器从 CWD 读
`facts.full.json`，模块归属取该件里的 `pkg_module` 字段 ⇒ 换了 map 要先重采）：

```sh
cd tools/refactor-gate
python3 gate/gate.py --root ../.. > records/facts.full.json   # 重采（覆盖旧图，这本来就是现值件）
cd records
python3 ../gate/mas.py      # 最优层序 + 最小割条数，就地写 mas_cut.json
python3 ../gate/recut3.py   # 逐条切边：删它要动几行、删了是否承重（写 recut3.json）
python3 ../gate/bound.py    # G1 越界边逐条归因（写 bound.json，见第五节）
python3 ../gate/mas_abl.py ../records/facts.map1.json facts.full.json
                            # 逐行归因：每行各消几条；第 1 参数=改判前那份 facts，第 2 参数=现值件
                            # （基线与现值不同源时它会 FATAL，见坑 547）
```

## 二、需要动代码的 11 条（最终 map 下的实测残留，分 5 组）

`records/mas_cut.json`（最终 map 那一次跑的现值）逐条如下，`行数` 是该包对之间的 import 语句数：

| # | 切边 | 模块流向 | 行数 | 处置（见下） |
|---|---|---|---|---|
| 1 | `config → listener.inbound` | ctl → inbound | 1 | InboundManager 注册表 |
| 2 | `hub.executor → adapter.inbound` | ctl → inbound | 1 | 注册表 + 契约下沉 |
| 3 | `hub.executor → listener` | ctl → inbound | 1 | 注册表 |
| 4 | `hub.executor → listener.inner` | ctl → inbound | 1 | 注册表 |
| 5 | `hub.route → adapter.inbound` | ctl → inbound | 2 | 契约下沉（`listen`/FilterStore） |
| 6 | `hub.route → listener` | ctl → inbound | 1 | 注册表 |
| 7 | `component.dialer → component.resolver` | core → resolve | 2 | 窄接口下沉 contract + executor 注册全局槽 |
| 8 | `tunnel → component.resolver` | core → resolve | 2 | 同上，但**逐流热路径**（红线①） |
| 9 | `transport.smux → adapter.inbound` | proto → inbound | 1 | `Addition` 下沉 + 工厂回调注入 |
| 10 | `component.geodata → component.resource` | geo → core | 1 | 只能走下载器注入 |
| 11 | `constant → component.dialer` | contract → core | 1 | 被引常量归位 contract |

`mas_cut.json` 的源包汇总：`hub.executor` 3、`hub.route` 2、`config` 1、`component.dialer` 1、
`tunnel` 1、`transport.smux` 1、`component.geodata` 1、`constant` 1。

### 二·补 每条切边的**用法站点数**（#119 收盘实测，性能腿跑完之后才扫的盘）

「行数」是 import 语句数（= 要删的那一行），「站点」是把该包的引用搬到窄接口/注册表上时要改的
**表达式出现点**数。合计 import 14 行 / 站点 **94** 处：

| # | 切边 | 行数 | 站点 | 站点分布（前几名） |
|---|---|---|---|---|
| 1 | `config → listener.inbound` | 1 | **1** | `config.cj:×1`（别名 `IN`）|
| 2 | `hub.executor → adapter.inbound` | 1 | 11 | `executor.cj:×11` |
| 3 | `hub.executor → listener` | 1 | **21** | `executor.cj:×21` |
| 4 | `hub.executor → listener.inner` | 1 | 1 | `executor.cj:×1` |
| 5 | `hub.route → adapter.inbound` | 2 | 5 | `configs.cj:×3`、`route.cj:×2` |
| 6 | `hub.route → listener` | 1 | 14 | `configs.cj:×14` |
| 7 | `component.dialer → component.resolver` | 2 | 9 | `dialer.cj:×7`、`options.cj:×2` |
| 8 | `tunnel → component.resolver` | 2 | **24** | `tunnel.cj:×17`、`dns_dialer.cj:×7` |
| 9 | `transport.smux → adapter.inbound` | 1 | 4 | `server.cj:×4` |
| 10 | `component.geodata → component.resource` | 1 | 2 | `init.cj:×2` |
| 11 | `constant → component.dialer` | 1 | 2 | `adapters.cj:×2` |

**这张表改变了工单的工量口径**：`14 行 import` 只是"图论上删得掉"，真实工量是 94 个引用点。
按站点数重排优先级 ⇒ **边 1/4/10/11（各 1–2 处）先做**，`hub.executor` 的三条（边 2/3/4）虽同属
"注册表"一组，但要搬的是 33 个站点；最贵的是**边 8（24 站点）且落在逐流热路径**、边 3（21 站点）
在配置期。所以"11 条互不冗余、可逐条验收"仍然成立，但"每条都不重"是错的。
口径：别名解析后按 `alias.` / `alias(` 计数，剔除 import 行与 `//` 注释行（坑 550 —— 直接用
`inbound.` 这类尾巴去 grep 会把 `config.cj` 里 14 处**局部变量** `inbound.Port` 算成边 1 的站点，
而真站点是别名 `IN` 的那 1 处；`import ... as X` 在本仓很常见）。

- **InboundManager 注册表（边 1/3/4/6，共用一套基建）**：`hub.executor` / `hub.route` / `config`
  现在直接 import `listener*` 实现体。改为数据面自注册到 registry，控制面只按接口取用。
  `listener` 的 22 个方法面很宽，但**全在配置期**，不在热路径 ⇒ 倒置不碰红线①。
- **FilterStore + `listen` 下沉（边 2/5）**：`adapter.inbound` 的契约件
  （ListenConfig/auth/socket/ipfilter）下沉到 `mutsumi.inbound.api`（改名表里已有这条 override），
  `hub.*` 只依赖契约。
- **smux 的会话装配（1 条 `transport.smux → adapter.inbound`，最棘手）**：`Addition` 别名下沉
  contract + 由调用方注入 `NewSocket`/`NewPacket` 工厂回调。**不能**把 `transport.smux` 整体划进
  inbound —— 实测会新增 `outbound→inbound`、`proto→inbound` 两条反向边，割反而变大。
  它贴热路径，方案已论证零新增锁、零逐包分配。
- **`component.dialer → resolver` 与 `tunnel → resolver`（2 条，次棘手）**：下沉窄接口 + 错误类型到
  contract，全局槽由 executor 注册。`tunnel` 那条是复合依赖（enhancer 门面 + Hosts + 3 个错误类型 +
  `Resolver` 接口）且落在**逐流热路径**，任何"包一层回调"都要先证明不引入每流分配（红线①）。
- **geodata 下载器注入（1 条 `component.geodata → component.resource`）**：注意连锁 —— resource 挪进
  core 之后，这条变成 `geo → core`（rules/common 已有 `core→geo`），所以它**只能走注入**，
  不会随 resource 迁移自动消失。
- **`constant → component.dialer`（1 条）**：把被引的常量归位到 contract 即可，属单向搬迁。

### 与派单时那 20 条取证的对账（`edge113-A.md` / `edge113-B.md` 不用重写）

派单时 A 组 10 条 + B 组 10 条 = 20。改判后存活的 11 条**正好落在既有取证条目上**：

| 存活切边 | 取证条目 | | 被 8 行改判消掉的 9 条 | 取证条目 |
|---|---|---|---|---|
| `config→listener.inbound` | A1 | | `hub.executor→listener.auth` | A4（auth 归 core 后转顺） |
| `hub.executor→adapter.inbound` | A2 | | `adapter.provider→adapter` | A8（adapter 归 outbound 后成同模块） |
| `hub.executor→listener` | A3 | | `adapter.provider→component.resource` | A9（resource 归 core 后转顺） |
| `hub.executor→listener.inner` | A5 | | `common.callback→constant` | B-E1（callback 归 contract） |
| `hub.route→adapter.inbound` | A6 | | `common.convert→common.json` / `→log` | B-E2 / B-E3（convert 归 ctl） |
| `hub.route→listener` | A7 | | `component.tls→ntp` | B-E6（ntp 归 core） |
| `transport.smux→adapter.inbound` | A10 | | `rules.provider→component.resource` | B-E8 |
| `constant→component.dialer` | B-E4 | | `tunnel.statistic→component.memory` | B-E9（memory 归 base 后 `core→base` 转顺） |
| `component.dialer→component.resolver` | B-E5 | | | |
| `tunnel→component.resolver` | B-E7 | | | |
| `component.geodata→component.resource` | B-E10 | | | |

**双向对账通过**：这 11 条在 A/B 取证里的 import 站点计数是 A{1,1,1,1,2,1,1} + B{1,2,2,1} = **14**，
与 `recut3.py` 从包边图独立算出的 **14 行**逐条相符（图论侧与人工取证侧两个来源同数）。
所以 #119 的"用法站点计数"不需要重新扫盘：每条的 `file:line` 与调用点已经在 A/B 里，
工单第二节只是给它们重新编号。剩下要扫 src 的只有一个可选的聚合数（各条调用点总数），
仍按纪律排在 `#118` 之后（跑动期内扫盘会污染 ghost 臂读数）。

## 三、口径与自证

- **单行归因相加（−8）≠ 合并数（−9）**：一条边可能被两行改判同时消掉，而挪包也会**新增**跨模块边
  （`adapter`/`listener.auth`/`callback`/`convert` 各自都让跨模块边数上升）。出货口径以合并数为准，
  所以 `mas_abl.py` 末行强制把"合并解析"与"现 map 采集件"逐包对账，不一致直接 `sys.exit`。
- 全仓无"纯死 import"可用来消边（曾疑 `route.cj` 的备份件，那是 `src/hub/route/route.cj.117bak`，
  不参与编译，已归档到台架）。所以别指望删几行 import 就做完 Step 3。
- **`recut3.py` 的逐边判定（本批新取证）**：11 条切边合计只涉及 **14 行 import 语句**（边 5/7/8 各 2 行，
  其余 1 行），且**每条单独删掉都把割从 11 降到 10** ⇒ 11 条互不冗余：少做一条，割就降不到底，
  反过来每条都能独立验收、可以按第二节顺序一条条做。
  「承重 0 条」这一列**不是新发现**，它是 #108（包级图是 DAG，本件顺手用 Kahn 复核：142/142 全取出）
  的必然推论 —— 无环图里删任何一条边都不会造环。留着它是当哨兵：哪天树里冒出包级循环依赖，
  这一列会立刻变响，那时"删一行 import"就不再等于"断开一条逆向边"，得先下沉接口破环。
  所以 Step 3 的性质是：**11 个单向接缝改造**，不是"先破环再分层"。但它**不等于工作量小**：
  全仓无死 import，14 行每行背后都是真实的用法站点搬迁（`hub.executor` 一处就要搬 3 条边的用法）。
  用法站点：11 条的 `file:line` 与调用点已在 `edge113-A.md` / `edge113-B.md` 逐条取证（见第二节末对账）；
  只剩一个可选的**聚合调用点数**要扫 src，仍按纪律排在 `#118` 性能腿跑完之后（跑动期内扫盘会污染 ghost 臂读数）。


## 四、本次复算抓到的四处工具缺陷（都已修，记录在此是因为工单曾经引用过错的数）

1. **`gate.py` 不产 `pkg_edge_list` / `pkg_module`**：当初那份 `facts.full.json` 的两个键是一次性
   heredoc 补上去的。于是本节原先写的"重采 facts 再复跑"其实是空指针 —— 换人照做会 `KeyError`。
   现已把两键归位到采集层，并验证：用旧 map 复跑，`pkg_edge_list` 与归档件的边集**逐条一致**、
   `mas.py` 复现 631/20。
2. **`mas.py` 的明细方向写反**：标题「最少边数」用 DP 算，是对的；下面「按此层序需要切断的模块对」
   却按 `pos[a] > pos[b]` 过滤，列出的恰是**顺向可保留**的那 600 多条。修成 `pos[a] < pos[b]` 后，
   旧 map 复跑与归档 `mas_cut.json` 完全一致（10 组 / 20 条，边集逐条相同）。
   教训：一个脚本里"标题数"与"明细表"必须能互相对账，否则明细会一路骗到底。
3. **`recut.py` 贪心打摆**：它把 `dns` 在 base ↔ core 之间来回搬了 60 轮，耗光搬移预算，
   脚本自己末行会打印「重复搬移(说明贪心在打摆)：['dns']」——但没人看那行。**别再拿它当凭据**。
4. **`records/recut.json` 的出处与代价函数符号错**：这件其实由 `recut2.py` 产出（键是
   `moved`/`residual`，`recut.py` 写的是 `moves`/`log`），工单原先把它说成 `recut.py` 的结果是错的。
   更要紧的是退火里 `delta = 1 if tgt==ORIG[p] else (-1 if old==ORIG[p] else 0)` 符号写反
   （把包搬**回**原位应当减移动数，这里反而加），于是"最小代价"被优化成了"最多搬移"，
   它给出的 142 搬移 / residual 10 不是最优解。工单原先描述 recut 系为
   "逐边复切：哪几条真删得掉、掉了会不会成环"名不副实，现已从证据件栏降级为待重写。
   ⇒ 后续要"逐边可删性"，得新写一件：对每条切边试删、重跑割看边际与承重（已写：`gate/recut3.py`）。
   `recut.py` / `recut2.py` 两件已从台架 `gate/` 移进 `gate/attic/`，`import.sh` 只拷 `gate/*.py` ⇒
   它们**不再进仓库**，免得下一个按工单复跑的人把打摆的贪心当成求解器。要替代它们的是：
   逐边可删性 = `recut3.py`；"只改 map 还能不能更省" = `mapsearch.py`（束搜索，输出候选供人工裁决）。

## 五、改判 `modules.map` 的判据副作用：G1 越界数会变，`baseline.json` 必须重定

越界与否取决于"包属哪个模块"，所以**动 map 等于动尺子**。`bound.py`（本批新写，`CTL_SIDE` 直接
`import gate` 取，不在此再抄一份）实测：

```sh
cd /home/zen/cjtmp/gate/out && python3 ../bound.py facts.full.json --against <旧 map 那份 facts>
```

- 越界边 **34 → 30**（净 −4），涉及 import 行 100 → 93；包点对与逐边行数两份一致 ⇒ 这是**纯 map 效应**。
- 消除 6 条：`adapter.provider→adapter`、`adapter.provider→component.resource`、
  `common.convert→common.json`、`component.geodata→component.resource`、
  `rules.provider→component.resource`、`tunnel.statistic→component.memory`。
- **新增 2 条**：`adapter → common.json`、`adapter → common.structure`。这不是代码退步——
  `adapter` 原先算 ctl 侧成员，自己 import schema 不计越界；挪进 `mutsumi-outbound` 后就成了数据面越界。
  它是**真债务被照亮**：出站工厂在解析配置时才需要 JSON/structure，属配置期依赖，
  处置并入 #71 的"JSON/结构 12 条"组（把解析结果以结构体传给工厂，而非让工厂自己 parse）。

**因此**：`judge.py` 拿旧 `baseline.json`（旧 map 采的）一比，`new_v` 非空就报"新增越界" ⇒ 假红。
收尾必须按这个顺序：**先重定 baseline，再跑 `run_gate.sh check g1`**，且重定的理由要像上面这样逐条写清
（坑 466/499 同族：重定基线是最容易把真退步一起抹掉的动作，只有"边集一致 + 逐条归属变化"这两条能证明
这次变的只是尺子）。重定动作本身在 **#120** 里做：`run_gate.sh baseline`（两采自洽才落盘），且必须晚于 #118、早于 commit。

剩余越界按源模块分布（最终 map、现树）：`mutsumi-inbound` 19、`mutsumi-outbound` 8、`mutsumi-core` 3；
被引包集中在 `listener.config` 16 与 `common.{json,structure}` 13 —— 这正是 #71 那四组的头两组。


## 六、"只改 map 的下限"实测：**11 → 2**（CTL_SIDE 守恒），但这不是"该改 map"的证明

第二节的 11 条只在**当前这 8 行改判**成立。本批用 `gate/mapsearch.py`（束搜索，只加 map 行、不动代码）
+ `gate/evalmap.py`（语义复评）把"只改归属"的下限查到底：

```sh
cd tools/refactor-gate/records
python3 ../gate/mapsearch.py /home/zen/cjtmp/gate/out/facts.full.json 12 5 --keep-ctl
python3 ../gate/evalmap.py   /home/zen/cjtmp/gate/out/facts.full.json "mihomo.X→mutsumi-Y" …
```

**`--keep-ctl` 是必须的**：不带它，束搜索给的 8/8 个"割=2"候选**全部**靠把 `mihomo.listener.config`
搬出 ctl 侧取得——那 16 条 `→ listener.config` 越界**不动一行代码**凭空消失（`evalmap.py` 的
"挪尺子"红旗 16/16 就是报这个）。那不是还债，是把尺子挪走（坑 549/551）。`--keep-ctl` 禁止任何
"移进/移出 `CTL_SIDE`（`mortis-ctl`、`mutsumi-schema`）"的动作，于是每个读数都保持 G1 越界 = 30 不变。

### 1) 下限读数（现 map：跨模块包边 636 / 最小割 11 / G1 越界 30）

| 深度 | 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|
| 最好割（挪 n 个包） | 7 | 5 | 4 | 3 | **2** |

| 改判行 | 单移割 | 单移边际 | 目标层是否唯一最小 | 语义依据（出边集合，不是割数） |
|---|---|---|---|---|
| `mutsumi-schema  mihomo.listener.config` | 7 | −4 | **唯一**（ctl 侧内只剩 schema） | 自己 import `common.json` **8 行**（#71 "JSON/结构"组的源头）、被 19 个包引、出边仅 6 条 ⇒ 配置形状件，不是控制面实现体 |
| `mutsumi-core    mihomo.dns` | 9 | −2 | 三并列（core/outbound/proto 同为 9） | 出边 25（含 `tunnel`/`component.tls`/`quic`/`http2`/`iface`/`dhcp`）、**入边只有 3** ⇒ 它是 DNS 服务器**实体**、坐在 core 之上，不是解析基础件；选 core 而非 outbound/proto 是**语义裁**（割数分不出来） |
| `mutsumi-core    mihomo.component.geodata` | 10 | −1 | **唯一** | 出边只 1 条越界（`component.resource`）、被 `rules.common`(3)/`config`(2)/`hub.*` 用 ⇒ 共享装载服务；geo 层留 `trie`/`mmdb`/`cidr`/`wildcard` 等纯结构件 |
| `mutsumi-base    mihomo.component.auth` | 11 | **0** | 四并列（base/contract/geo/log） | **出边 0 条**（纯叶件），入边 9 个包来自 ctl(2)/core(1)/inbound(4)/proto(2) ⇒ 放最底层零逆向风险，放 contract/geo/log 同样"不产生逆向边"但语义错位 |
| `mutsumi-base    mihomo.component.ratelimit` | 11 | **0** | 四并列（base/contract/geo/log） | 出边只 `common.io` 1 行（base 内）、入边 4 ⇒ 同上 |

- **只采前 3 行 ⇒ 割 11→4、跨模块包边 636→634、越界 30→30。**
- **采满 5 行 ⇒ 割 11→2、跨模块包边 635、越界 30→30**（现场读数裁档在 **`trial2-readout.md`**、
  切边明细在 **`trial2.mas_cut.json`**，两件都在本目录里 ⇒ 仓库内可核；
  `/home/zen/cjtmp/gate/out/trial2/` 只是产出它们的临时工作目录，可随时按本节命令重建，不作为凭据地址）。
  层规模变成 `core 36、base 33、proto 21、inbound 20、contract 6、geo 6、outbound 4、resolve 4、schema 4、ctl 7、log 1`
  （dns+geodata 进 core、auth+ratelimit 出 core，core 恰好抵消）。
- 对照实验（必须记着，否则会有人拿它当"进展"）：`listener.config→mutsumi-contract` 同样把割压到 7，
  但越界 30→15 ⇒ 纯挪尺子，**作废**；不限 `--keep-ctl` 时割可到 2，但 `evalmap --top 8` 复评 8/8 全是挪尺子。

### 2) 剩下 2 条切边（5 行版，`trial2-readout.md` 的 recut3 段）

| # | 切边 | 模块流向 | import 行 | 用法站点（§二·补） |
|---|---|---|---|---|
| 1 | `transport.smux → adapter.inbound` | proto → inbound | 1 | 4 处（`smux.cj`）|
| 2 | `constant → component.dialer` | contract → core | 1 | 2 处 |

即原第二节的边 1–8、10 会随这 5 行改判**自动转顺**（含逐流热路径的边 8），Step 3 的代码接缝从
"11 条 / 14 行 / 94 站点"缩到"**2 条 / 2 行 / 约 6 站点**"。这是本节最重要的工量结论。

### 3) 为什么本节仍不等于"照此改 map"（三条口径，缺一不可）

1. **割的下界本身没有信息量**：包级图是 DAG（#108 实测 142 包 / 793 边），所以"逐包各立一层"永远
   得到割 0。有意义的命题只有"**在保住这 11 个语义层、且不重划控制面边界的前提下**割能到哪"。
   本节报 2，前提就是这两条约束。
2. **每行必须各自有语义依据**，不能拿组合收益给单行背书：`auth`/`ratelimit` 两行**单移边际 = 0**，
   且目标层四并列——它们的依据是"出边 ⊆ base（auth 甚至 0 出边）⇒ 归 base 不新增任何逆向边"，
   与割数无关。`dns` 三并列同理（选 core 是语义判断）。⇒ `evalmap.py` 本批已把这两类盲区
   显式打印（新增"单移各自能减几割"列 + "单移不减割 / 归属歧义"两处提示），因为原来的三红旗
   只挡"腾空层 / 挪尺子 / 跨边变多"，挡不住"往并列层里塞实现件"（坑 552）。
3. **采纳的连带成本**：这三/五行各自是一次分层宣布（"resolve 层不含 DNS 服务器本体""geo 层不含装载服务"
   "`listener.config` 属配置契约层""认证/限流属基础件"），#71 的四组归属要重述，Step 4 改名表要重生成
   （§一顺序硬约束），且 `facts.full.json` / `mas_cut.json` / `recut3.json` / `bound.json` 四件必须重采重算、
   单独开一批走 §五 的基线口径——**不能混进 #116 这次出货**。
⇒ 已列 **#122 归属改判裁决**待业主定（选项 A=采 3 行/割 4，B=采 5 行/割 2，C=维持现状/割 11）。
   裁决前 Step 3 的工量口径一律以第二节为准，且**不得动 `modules.map` / rename-map / Step 4 改名**；
   本节只是把"如果只动 map，地板在哪"量出来，供裁决时不靠猜。
   ⚠ 编号按标题读：这批 `#121/#122/#123` 在另一份并发台账里被征用为别的条目（坑 554），裸编号不可寻址。

**顺手修的口径错**：§五 末行原写"重定 baseline 在 `#116` 的收尾腿里做"——错。`art179.sh` 只做工件，
基线重定是 **#120** 的独立动作，且必须晚于 #118（已收盘）而早于 commit。
## 七、边 3（`transport.smux → adapter.inbound`）的实测承重与两条候选改法（批 177 侦察，代码未动）

边 1/2/4 已随批 177 落地，A 版残留只剩这一条，所以下一批的全部工量就是本节。**先纠一处读数**：
§六·2 的表格把这条写成「4 处（`smux.cj`）」，实测是 **2 处、都在 `transport/smux/server.cj`**
（`:226` 与 `:294` 的 `additions: Array<inbound.Addition>` 形参）—— 上一批那 4 处是把 `ApplyAdditions`
与 `With*` 工厂一起点了，而那些站点**不在 smux 侧**。这是坑 550 的同族复发（按包名尾巴 grep 数站点），
所以本节的数全部走"解析 `import … as X` 后逐别名取值"的口径。

依赖形态（决定改法）：`adapter/inbound/addition.cj` 只 import `mihomo.common.net` 与
`mihomo.constant`，被引的类型 `Metadata` **本来就在契约层** ⇒ 这条边没有任何逆向支撑，属于纯错位引用。

- **3a 只下沉别名**：`constant` 里定义 `public type Addition`，`addition.cj` 改引它、工厂留在原包。
  改动最小（2 文件），但 Cangjie 的包不会把 import 进来的类型自动再导出 ⇒ 其余 21 个文件的
  `inbound.Addition` 是否仍能解析**未经实测**，不许按"应该可以"下结论（坑 536 同族）。
- **3b 整件搬迁**：`adapter/inbound/addition.cj` → `src/constant/addition.cj`（package 改 `mihomo.constant`），
  承重实测为 **23 个文件 / 108 处 `Addition` 站点 + 12 处 `ApplyAdditions` + 若干 `With*` 工厂站点**，
  `import mihomo.adapter.inbound` 共 26 行。纯机械替换、不触碰任何逐包逻辑 ⇒ 生成码等价，但**红线①**
  要求 A/B 实测背书（G4/G5/G6 同轮），且 `smux` 是逐包路径 ⇒ 本批刻意不做。

下一批开工前置：先跑 3a 的可见性探针（一个 `stage/` 件即可判定 Cangjie 是否允许跨包转引），
探针结论决定走 3a 还是 3b —— 别一上来就改 108 个站点。

## 八、批 177 落地读数：#122=A 的三条接缝做完，最小割 4 → 1（越界恒 30）

边 1/2/4 已入树，边 3 按 §七 结论留下一批。本节是**收盘凭据**，全部读数出自同一次 `step180.sh` 整链。

- **改动面**：`src` 侧 19 个文件改 + 2 个新入树（`constant/auth.cj`、`constant/limit.cj`），
  `git diff --stat` 为 **+77 / −106**；删除行只有搬走的定义（`Authenticator` / `AuthStore` /
  `LimitFallback` 类体 / `DefaultTCPTimeout` / `DefaultUDPTimeout`），新增行全是 `constant.X` 限定名
  与归位常量 ⇒ **本批无逻辑改动**，这也是不跑性能腿就能出货的理由（红线① 靠"未触碰逐包路径"成立）。
- **起点件 vs 现值件**（同 map 校验通过，归属差异 0 条）：
  `facts.cut4base.json` 475 件 / 142 包 / **793** 条包边 / 割 **4**
  → `facts.full.json` 477 件 / 142 包 / **790** 条包边 / 割 **1**。
  边数 −3 = 边 1（`listener.config→component.auth`）+ 边 2（`listener.config→component.ratelimit`）
  + 边 4（`constant→component.dialer`）各消 1 条，**差值与消边数咬平**才算落地，不数 import 行数。
- **剩下的 1 条**（`mas_cut.json`）：`mutsumi-proto → mutsumi-inbound`，明细恰为
  `mihomo.transport.smux → mihomo.adapter.inbound` 一条、1 行 import；`recut3.py` 承重 **0 条**
  ⇒ 这条切边没有替代路径，必须真改代码（§七 的 3a/3b），不许用"再改一行 map"糊过去。
- **越界归因**（`bound.py --against facts.cut4base.json`）：旧 **30** → 新 **30**（净 **+0**）。
  这就是 #122 选 A 的代价：A 版只消割不消越界，越界边要等 §71 那四组处置才动得起来。
- **门禁**：`run_gate.sh facts 180` + `check g1,g2,g3` ⇒ `VERDICT: GREEN legs=3 red=0`；
  G3 仍有一条既有 WARN（S1 缺口：FQN 向量在 verify 无覆盖 `['OptVal']`）= 结转项 **#70**，非本批新增。
- **回归**：180A 冒烟 `pass=6 fail=0` ×3 趟；全量 `round1/2/3 rc=0 exc=0 pass=15501 fail=0`
  （基线由 15495 → **15501**，+6 = 180A 面的六条判据；三份 `AGENTS.md` 已同步改数）。
  `NC180: OK`，三臂红集合互不覆盖（A 红 1 / B 红 2 / C 红 4，逐字读数见 `records/NC.md` 与
  `verify/src/t_mutex180.cj` 头部注释）。
- **复现**（链自身一条命令，root 启动、内部自带 runuser）：
  `bash tools/refactor-gate/gate/step180.sh`；只想重取割读数则
  `runuser -u zen -- bash -c '<envsetup + LD_LIBRARY_PATH + TMPDIR>; cd tools/refactor-gate/records && python3 ../gate/gate.py --root ../../.. > facts.full.json && python3 ../gate/mas.py && python3 ../gate/recut3.py && python3 ../gate/bound.py --against facts.cut4base.json'`。
  `gate.py` 的 map 恒取脚本同目录的 `modules.map`，所以"同 map"由构造保证、不由记忆保证。

**本节复算过程中抓到的三个链缺陷**（都已修，写在这里是因为前两个一度让"4→1"看起来已证，第三个让"链闭合"在仓内根本不可见）：
① 一开始拿 `facts.map8.json` 当起点件 —— 它是 **8 行改判版 map** 的采集件（§一 那版），与现 map 差 5 条归属，
同 map 校验直接 FATAL 才拦住（`import.sh` 已把它的角色改注为"历史上限腿"）；起点改用
`records/facts.cut4base.json` + `records/cut4base.mas_cut.json`。
起点件本身已复验：拿 `facts.cut4base.json` 重跑 `mas.py`，输出与入树的 `cut4base.mas_cut.json` **逐字节一致**
（3 组 / 合计 4 条 = `listener.config→{component.auth, component.ratelimit}` 2 条、
`transport.smux→adapter.inbound` 1 条、`constant→component.dialer` 1 条）⇒ 起点不是手抄的。
**别拿改动前的 `mas_cut.json`（入树 HEAD 那版）当起点**：它是 #122 改判**前**那个 map 的读数（5 组），
混用会把起点读成 5、于是"4→1"变成"5→1"。
② 割断言写在 `python3 - … <<'PY'` 里却引用了 `$REC` —— 单引号 heredoc 不展开变量，Python 拿到字面串直接
`FileNotFoundError`，而退出码又取到了上一条 `echo` 的 0 ⇒ 判据空跑。**立坑 560**（口径：quoted heredoc
体内一个 `$` 都不许出现，路径一律走 `sys.argv`；命令替换取码必须紧邻；新判据先故意喂错确认它会红）。
③ **记录层的标记匹配式写死位数**（收盘跑 `import.sh` 时才发现）：白名单里是
   `STEP[0-9][A-Z]?: ?(OK|FAIL)`，只吃 1–2 位数字，而批 173 起标记随批号变成三位
   ⇒ `STEP177: OK` / `STEP179: OK` / `STEP180: OK` **一条都没进过 `records/NC.md`**。
   仓里能看到 `pass=` 与 `round` 的中间读数，看不到"链闭合"那半条证据 —— 记录层自己在制造
   "可以自称绿过"的空间（坑 555 同族：`.gitignore` 挡 `*.log` 也是同一个洞的另一半）。
   已改 `STEP[0-9]+` 并重跑 `import.sh`，三条历史标记一并找回（`grep -n 'STEP1[0-9][0-9]: OK' records/NC.md`）。
   **立坑 561**（口径：汇总正则的编号位数一律写 `+`；跑完记录腿必须按**本批标记名**反查命中数，
   光看 `IMPORT ok` 不算；`|| true` 只用于"整条腿可选"，不许用于"这行可能没命中"）。

## 九、边 3 的下一刀已经有实证落点了（批 178 侦察 #133，代码仍未动）

探针已入仓并跑通：`runuser -u zen -- bash tools/refactor-gate/stage/probe180/run.sh` ⇒ `PROBE133: OK`
（四条腿：single 别名 / cross 跨 `.a` 别名 / `nm` 符号面 / 拔掉别名的负面对照真变红）。
逐条读数、三条落点的模块归属推演、以及**对 §七"2 处"的纠正（实测 4 处：`server.cj:226/241/273/294`，
漏的是 `inbound.NewSocket` / `inbound.NewPacket` 两个工厂调用）**，都写在
**`records/EDGE3-VISIBILITY-133.md`**，本节只留结论，避免两处数字各说各话：

- 3a 原案（只下沉 `Addition`，2 文件）**不成立**：smux 还吃那两个工厂，别名救不了没下沉的东西。
- 3b（整件搬迁，108 站点 + 20 个工厂站点）能成，但把纯机械替换摊到 23 个文件上，红线① 的 A/B 面反而更难归因。
- **推荐 3c**：把 `addition.cj` / `socket.cj` / `packet.cj` / `parseSocksAddr` 下沉到既有包
  `mihomo.transport.socks5` —— 它与 `transport.smux` **同属 mutsumi-proto**，所以割数下降是**真消边**（方向合法、
  不靠别名遮），且 `adapter/inbound` 只需留 1 条类型别名 + 约 11 个单行转调壳，25 个 import 者一行不动，
  也不新增 cjpm 包（避开坑 261 的三处清单）。落 `constant` 与 `common.net` 都会造逆向边，已排除。
- 代价与防伪：见 **坑 562**。本批用别名是为了省 108 处站点，不是为了让割数好看；
  真消边的证据是"smux 不再 import `adapter.inbound`"这条 grep，而非 `mas_cut.json` 的数字本身。

## 十、批 178 落地读数：3c 做完，最小割 **1 → 0**（#123 四条接缝全部闭合）

- 入树形态（`src` 10 件）：`adapter/inbound/{addition,socket,packet}.cj` 以 **`git mv`** 移到
  `transport/socks5/`（历史可追），`parseSocksAddr` / `trimFQDN` 自 `adapter/inbound/util.cj` 摘出成
  `transport/socks5/metadata.cj`（43 行）；原位置留 **1 条别名 + 12 处单行转调壳**
  （壳件 53 / 17 / 17 行，`util.cj` −34 行、两处定义归一），改引侧 `adapter/inbound/http.cj`、
  `transport/smux/server.cj`（§七 纠正过的那 4 处：`:226/241/273/294`）。`modules.map` **一字未改**
  —— 改 map 就是换尺子（坑 549），本批要的是代码效应。
- 三道闸（`step181.sh` §1/§5，全文 `cjtmp/gate/out/step181.log`）：
  ① 起点件自 `git show HEAD:records/facts.full.json` 刻（`facts.cut1base.json`），且**用内容验而非 stamp**
  （坑 565）：`git archive HEAD src` 抽树重跑 `gate.py` ⇒ 归属差异 **0** 条、`pkg_edges` **790 == 790**、
  割 **1** 条且恰为 `mutsumi-proto → mutsumi-inbound`；
  ② 现值 481 件 / 142 包 / **789** 边、同 map 142/142、归属差异 **0** ⇒ 边差 **−1** 恰等于本批消掉的条数；
  ③ `mas_cut.json` 割 **0**，且 `smux/server.cj` 内 `adapter.inbound` 引用 **False**、起点边不在模块图
  ⇒ 坑 489/562 的"条数 + 引用清零"两条一起满足。
- 假消边指纹（必须留在台账里）：`nm -C` 在面二进制里仍读到 `mihomo.transport.socks5.*` 符号 **2 处**
  ⇒ 源码 import 边已为 0、**符号依赖仍在**。所以"割 0"是**模块图口径**达成，不是依赖消失：
  链接面上 `adapter.inbound` 依旧拽着 `transport.socks5`。要真正断开得等 ②③（快照化 / 规则展平）把类型本身搬走。
- 越界账：`bound.py --against facts.cut1base.json` ⇒ 旧 **30** → 新 **30**（净 +0）、`added=[]`、`removed=[]`，
  但 `pkg_pairs_identical=false`。两条口径别混：`bound.json` 的 30 条只统计**数据面引控制面**（`CTL_SIDE`），
  而边 3 是 `proto → inbound` 的**反向**边，本就不在这 30 条里；`pkg_edge_list` 少一条是**全量包边**的差。
  越界要降仍得等 **#71** 的四组处置。`viol_lines` 现值 93。
- 静态门禁：`facts 181` = 481 件 / 142 包 / `locks=730` / `viol=30`；`check g1,g2,g3` ⇒ **GREEN legs=3 red=0**
  （G1 `.lock() 730→730`、G2 `toString-eq 18→18`、G3 唯一 WARN 仍是结转 **#70** 的 `OptVal`）。
- 全量：**3 轮 `rc=0 exc=0 pass=15509 fail=0`**（15501 + 181A 面 8 条）；`NC181: OK`（三臂各只红一条，
  红集合互不覆盖）；`STEP181: OK`。
- 结转：**#123 到此收口**（边 1/2/4 = 批 177，边 3 = 批 178）。Step 3 的 ⓪① 达成，剩下的是
  ②`RuntimeSnapshot` 快照化、③规则展平、④`configMux` 退役、⑤拨号/DNS 挪出锁、⑦PUT /configs 异步化、
  ⑧`DomainMap` 跳索引 —— 这些才是把符号依赖也拆掉的活。Step 4 前置见 `records/STEP4-PREP.md`。
