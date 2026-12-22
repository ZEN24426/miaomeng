# PROGRESS — 基于当前仓库实际文件的进度盘点

- 盘点时刻：2026-12-22（同日按业主决策改版）；分支 `mutsumi`，HEAD `4d39970`
- 全仓规模（实测）：`find src -name '*.cj' | wc -l` = **481 件 / 128,409 行**；`grep -rn '\[-\]' src` = **266 条**移植差异声明

## 零、验收锚点（2026-12-22 业主决策，覆盖此前所有流程口径）

**唯一验收锚点 = ① `cjpm build` 通过 + ② 本地 `git commit` + ③ 本文件更新。**

- **已废除的流程包袱**（本阶段不再维护，文件留在盘上不动、不删）：`tools/refactor-gate/` 链件、
  `records/treeNNN.manifest` 哈希校验、`snap*/art*` 日志腿、批号审计与收盘自证、反证腿（teeth/NC）、
  判定行计数与尺名口径、`AGENTS.md` 的批号锚。
- **编译纪律**：开发期间**只编当前改动的工程**。`mihomo-cli` / `harbor-core-cj` / `verify` 均以
  `path = "../miaomeng"` 依赖内核，只有在我**改动它们的自有源码**时才编它们；改 `src/` 只编 `miaomeng`。
- **测试纪律**：禁跑测试（`cjpm test`、`VERIFY_ONLY=*`、扫测/反证脚本一律不跑）。逻辑 Bug 与契约测试
  留到微内核主干全部编通后统一处理。
- 一模块一节奏：改完 → 一次 `cjpm build` → 只修编译/类型错误 → `git commit` → 更新本文件 → 进下一模块。

## 一、编译状态（2026-12-22 实测基线）

| 工程 | 结果 |
|---|---|
| `miaomeng`（内核主工程） | **通过** — rc=0、`cjpm build success` 恰 1 次、**error 0**、warning 13（全为 unused variable/参数，如 `src/ntp/ntp/service.cj:100` 的 `tunnel`） |
| `mihomo-cli` | **通过** — rc=0、success=1 |
| `harbor-core-cj` | **通过** — rc=0、success=1 |
| `verify`（回归面） | 盘点时后台编译中，结果回填于本行下方；**只编不跑** |

⇒ **基线没有任何模块处于 [编译报错]。**

## 二、主线模块（本阶段唯一允许改动的部分）

状态定义：**[过编译/已完成]** / **[仅骨架/含TODO]** / **[未开始]** / **[编译报错]** / **[已挂起]**。

| 序 | 模块 | 现状 | 状态 | 说明 |
|---|---|---|---|---|
| **M1** | `src/hub/route` 推流取消位（#110） | 16 条`[-]` | **[仅骨架/含TODO]** | `Request`（`httpserver.cj:25`）无 `Ctx` 字段；`handleConn`（`:543`）与 handler 同线程 ⇒ 客户端 FIN 不可见；四条腿 `route.cj:620 traffic` / `:653 memoryHandler` / `:688 getLogs` / `connections.cj:166` 恒 `None<Exception>`。目标是最小实现，牵扯过大就直接跳过留 `// TODO` |
| **M2** | `src/tunnel` RuntimeSnapshot **读侧**（Step3-②） | 2,378 行 / 5 件 | **[仅骨架/含TODO]** | 写侧已在盘（`publishSnapshot` 7 站点），读侧**零接入**：`currentSnapshot()` 定义于 `tunnel.cj:232`，全仓调用点 **0**，同文件仍有 `configMux.lock()` **20 处** ⇒ 20 处替换为 `currentSnapshot()`，编过即 commit |
| **M3** | **R1 物理拆包** `modules/*` | — | **[未开始]** | `ls -d modules` = 不存在；`cjpm.toml:1` 仍是 `[package]`。目标形态见计划 §目标架构（11 模块 + `[workspace] members=["modules/*"]`）。⚠ Step3-⓪ 的归属改判与接缝边 1/2/3/4 已入树，但**目录形态一字未动** |
| **M4** | **C4 `mortis-ctl`** 独立控制面（含 netfilter/iptables 配置面） | — | **[未开始]** | 盘上无 `mortis-ctl` 任何文件；`hub/executor/executor.cj:552,562` 的 tproxy iptables 属此模块 |
| M5 | `src/hub/entry` + `executor`（#111） | 1,192 行 / 2 件 / 26 条`[-]` | **[条件前置]** | **仅当**它硬阻塞控制面接口拆分时才做（`PUT /configs` 异步化顺序 #111），否则后置 |
| M6 | 关键契约测试与 Bug 统一修尾 | — | **[第 4 步]** | 主干编通后统一做 |

## 三、已挂起项（本阶段严禁修改）

以下全部标为 **[已挂起/微内核拆包后再议]**，不动代码、不追缺口、不再计入进度分母：

- **266 条 `[-]` 行为对齐**中除 M1/M2/M4 落点以外的全部条目。
- 原路线的 ② D5（**#69** 入站 EOF 半侧 fd、**#22** HTTP 入站响应头结构化重写）、
  ③ 对齐小项（**#35** PASS id 全零 UUID、**#26** `/memory` inuse 对齐、**#28** geodata `IsNotExist`/ASCII `EqualsFold`、**#30** `TESTDATA_DIR` 烤死路径）、
  ④ D4（**#58** 客户端对端流控视图、**#62** `sendPending` O(n²)、**#54/#57** 多流公平与 FIN 门控）、
  ⑤ 拥塞族（**#37** HY2 服务端 Brutal、**#39** 自适应腿 BBRv2、**#38** QUIC 握手期 PTO/探针）、
  ⑥ D8（**#21** TLS 会话复用）。
- 其余功能模块保持盘点原状（**[过编译/已完成]**：D6 `rules`、C3 `config`、B1 `common`、B3 契约层、B4 `ntp`；
  **[已挂起]**：D2 `adapter/outbound`、D3 `group+provider`、D4 `transport/*`、D5 `listener/*`、D7 DNS 栈、D8 TLS、B2 `component/*` 其余）。
- 数据面无害提醒（不改，仅登记）：`Array<T>` 赋值/切片**共享元素存储不拷贝** ⇒ 任何"从 `Rules()` 取数组就地改"是全局污染；M2 的读侧改造必须走只读快照，正好绕开这条。

## 四、主线推进顺序

1. **M1 #110**：最小实现（`Request` 加 `Ctx` + `CancelRequest`/`IsCancelled`，`handleConn` 绑定，四条腿每拍查取消）→ 1 次 `cjpm build` → commit。牵扯过大则跳过留 `// TODO`，不恋战。
2. **M2 D1 读侧**：`tunnel.cj` 20 处 `configMux.lock()` → `currentSnapshot()`（每"操作"最多一次 `load()`，快照沿调用链下传）→ 1 次 build → commit。
3. **M3 R1 物理拆包** → **M4 C4 `mortis-ctl`**：按 11 模块目录形态搬移 + `[workspace]`；`C2 #111` 仅在硬阻塞接口拆分时插队。
4. **M6**：主干编通后统一修 Bug + 补关键契约测试。

## 五、遗留不确定项（不再作为事实引用）

1. `AGENTS.md` 批 197 收盘锚（`tree200.manifest` 114 条 / `9d83f6724131`、`close200` 定稿轮 14 件、`art200`/`snap200` 终值、台账 71→73）与现盘实测不符：现盘 **113 行 / `aea15e0607aa`**、`close200.log` 实印 **13 件**、`$O` 里**无** `art200.log`/`snap200.log`、`9d83f6724131` 全盘零命中。⇒ 属无凭据读数。**按 §零 已废除该口径，不再补跑**；`AGENTS.md` 的批号锚视为历史存档。
2. `#22` / `#69` 的具体改写点当时未定位；两者现已 **[已挂起]**，无需再定位。
