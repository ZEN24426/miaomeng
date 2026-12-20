# 批 192 主线工单 DELAY-195（挂账 #68 / Step1-G12 面板对拍新认）：`/proxies/{name}/delay` 恒 504 的取消时序修复

取证时刻：2026-12-20 23:1x–00:1x，本批起点 HEAD=`178f329`、起点盘 `records/tree194.manifest` 38 条。
行号与计数一律**现取**（坑 648①），出处随条标注；本件写"缺陷在哪、修复改什么形状、面钉哪几条、哪些主张没牙"，
实测串（冒烟轮次、五臂红集合、还原后 sha）另见 `records/DELAY-195-68.md`。

## 0. 一句话主张

`renderProxyDelay` 把 `cancel()` 放在 `finally`，而 `Cancel()` 走的 `cancelFull(CanceledError)` 是一次**单向闩锁**
（`src/common/context/context.cj:95-99`：`if (canceled) return false; canceled = true; errOpt = Some(err)` ⇒ 置位不回退），
于是紧随其后的 `if (ctx.Err().isSome())` **恒真** ⇒ 该端点对任何输入返回 504，包括测速成功的请求。
修复只有三行净改动：**把 `ctx.Err()` 的求值搬到 `cancel()` 之前**，判定次序与上游逐字一致（504 → 503 → 成功）。
代价是必须新立一张面（195A，20 条）——此前 133 张面里**没有任何一条**触达 `getProxyDelay` / `renderProxyDelay`，
所以这条缺陷在仓内存活到 G12 面板对拍才被抓到（坑 489 的反面：没测的东西不会红，也不会绿）。

## 1. 根因链（四条代码证据，全部现取行号）

| 环节 | 出处 | 关键事实 |
|---|---|---|
| 取消即闩锁 | `src/common/context/context.cj:94-100` `cancelLocked` | `if (canceled) { return false }` 之后 `canceled = true; errOpt = Some(err)` ⇒ 一经置位**永不回退** |
| `Cancel()` 语义 | `src/common/context/context.cj:239-240` | `public func Cancel(): Unit { cancelFull(state, CanceledError) }` ⇒ 主动取消也会写 `errOpt` |
| `Err()` 语义 | `src/common/context/context.cj:227-228` | `Err()` 先 `expireIfDue(state)`（:145 起，到点则 `cancelFull(st, DeadlineExceededError)`）再回 `errOpt` ⇒ **惰性到期与主动取消在返回值上不可区分** |
| 缺陷落点 | `src/hub/route/proxies.cj`（批 191 版 `renderProxyDelay` 尾部） | `try { delay = proxy.URLTest(...) } finally { cancel() }` 之后才 `if (ctx.Err().isSome())` ⇒ 求值永远发生在取消之后 |

推论：这不是"超时判定太宽"，是**取值时机**错了。任何把 `cancel()` 留在 `finally`（或任何先于 `Err()` 的位置）的写法，
`Err()` 都不再回答"有没有到期"，而是回答"有没有取消过"——后者恒为真。

## 2. 上游对照（次序是硬口径，不是风格选择）

`/home/zen/MiaoMeng/mihomo-new/hub/route/proxies.go` 原文（行号现取）：

| 上游 | 行号 | 语义 |
|---|---|---|
| `defer cancel()` | **:126** | 取消发生在 **handler 返回时**，故其后的判定天然先于取消 |
| `if ctx.Err() != nil { 504 }` | **:129** | 超时判定**在成功渲染之前** |
| `if err != nil \|\| delay == 0 { 503 }` | **:135-136** | 失败判定其次，体内 `if err != nil && delay != 0` 才吐 err 文案（:138-142） |
| `render.M{"delay": delay}` | **:145-146** | 成功渲染**排在最后** |

⇒ 上游的优先级是 **504 → 503 → 成功**。本端口无 `defer`，所以只能靠"提前提取"来还原同一时序，
**不能改次序**。另经 oracle 复核一条曾经的怀疑并**证伪**：`adapter.go:275` 的 `satisfied`（`expected` 区间是否命中）
只影响 `state.alive`，**从不置 `err`**，且 `t == 0` 时被抬成 1 ⇒ 「`expected` 不匹配 ⇒ 503」这个对齐缺口不存在，
端口的吞异常形状与上游同判（故面 195A 不为它设腿）。

**V1 偏离与回退（新认坑 671）**：本工单首版实现把成功渲染提到 504 之前，并在注释里断言"优先级对齐上游"——
`VERIFY_ONLY=195A` 三轮 `pass=20 fail=0`、反证臂也各自红得整齐，**面完全测不出这处偏离**：两序只在
「`delay != 0` 且 ctx 已过期」这一格分岔，而 `URLTest` 把 `SetDeadline` 设成同一个 ctx 截止时刻 ⇒ 该格取不到干净样本，
硬造就违反坑 658（数值型反证的期望不得来自真机计时）。⇒ 已回退为"只搬取值时机、次序一字不改"，
并把"两序在可达腿上等价"作为**非牙项**写进 §6。

## 3. 修复形状（净 `+11 / −5`，`git diff --numstat HEAD -- src` 现取）

改后 `renderProxyDelay` 尾部的骨架（三件事，缺一不可）：

1. `let timedOut = ctx.Err().isSome()` —— **先取值**，不做类型收窄（上游是 `ctx.Err() != nil`；
   收窄成 `is DeadlineExceededException` 会在 #110 把 `Request` 接上 ctx 之后偏离上游：客户端断连也该判 504）；
2. `cancel()` —— 取值之后才取消；两处之间无可抛语句，故不再需要 `finally` 兜底；
3. 判定次序 `if (timedOut) 504` → `if (testErr.isSome() || delay == UInt16(0)) 503` → 成功渲染，与上游 :129/:135/:145 同序。

不动的东西（本批刻意零改动，防止顺手扩大面）：`findProxy` 的 404 路径、三条 400 入参校验、
`ErrRequestTimeout` / `ErrBadRequest` 文案、`unfixedProxy` / `updateProxy`。
影响面核对：`renderProxyDelay` 是 `src` 内 `ErrRequestTimeout` 与 504 的**唯一**使用者（站点 1 处），
且 `getProxyDelay` 与 provider 嵌套路由的 `renderProxyDelay` 复用同一函数 ⇒ 一处修复两条路由同效。

## 4. 新面 195A `verify/src/t_delay195.cj`（20 条，分组尺 3/4/3/3/4/3）

六组腿义：

| 组 | 条数 | 主张 | 修复前后 |
|---|---|---|---|
| 0 前提 | 3 | hub 起得来 / 代理查得到（走 `tunnel.Proxies()` 不经 hub 层，避免与主证同源）/ sink 端口有效 | 两侧同绿；**这三条绿不代表主证有牙** |
| 1 主证 | 4 | 测速成功 ⇒ `200` + 含 `delay` 键 + `delay>=1` + 不含 `Timeout` 串 | **修复前四条一起红** |
| 2 超时 | 3 | sink `/hang` 不回包 ⇒ ctx 惰性到期 ⇒ 恰 504 + `Timeout` 文案 + 无 `delay` 键 | 504 腿两侧同值 ⇒ 它是"超时仍可达"的钉子（坑 638） |
| 3 失败 | 3 | sink `/close` 读完请求头立即关 ⇒ `delay==0` 且未到期 ⇒ 503 + `An error occurred in the delay test` | 修复前红 |
| 4 入参 | 4 | `timeout=abc` / 缺 `timeout` / `expected=abc` ⇒ 400（三条两侧同绿，是"不改既有形状"的旁证）；空 `url` ⇒ 503 | 空 url 那条是**唯一分岔锚**，见下 |
| 5 无残留 | 3 | 超时/失败之后成功仍 200、连续成功都 200、未知代理 404 | 钉"取消只影响本请求"——若把 ctx 做成包级复用，504 之后的 200 会红 |

**主证唯一性**：这条缺陷只有「200 + delay>=1」能证伪；只测 504/503/400 的写在旧代码下也全绿
（400 三条在 `WithTimeout` 之前，旧代码根本走不到缺陷点）。⇒ 面若少了组 1，就是恒绿面。

**分岔锚 `empty-url-503`（新认坑 670 的判别依据）**：空 `url` 在 `URLTest` 内部因 scheme 不支持被吞 ⇒ `delay==0`
且未到期 ⇒ 走 503；而"恒 504"必然把它一起染红。⇒ **台架自身慢**造成的假 504 红 **9** 条、
**被测缺陷**造成的真 504 红 **10** 条，差的正是这一条 ⇒ 首轮的 `fail=9` 靠条数差定位到面自己的 sink
（`d195ReadAll` 等 EOF/烧完 5s 读超时才应答，比 `URLTest` 的 deadline 慢），而非误判成"修复没生效"。
口径：对拍面的超时预算必须满足 `sink 应答上界 < 被测侧 timeout < 客户端读上界`。

**口径依赖**（必须显式处理，否则腿义漂移）：`adapter.UnifiedDelay`（`src/adapter/adapter.cj:30` 包级 `AtomicBool`）
为真时 `URLTest` 发两次 HEAD ⇒ 面开局 `store(false)`、收尾还原；sink 走明文 `http://` 并边读边判 `\r\n\r\n`
（新增 `d195HeadDone` / `d195ReadHead`），收尾 `route.ReCreateServer(cfgOff)` 关 hub 监听。

## 5. 反证五臂 `gate/teeth195a.sh`（每臂：注入 → 两工程重建 → 跑 195A → 三关 → 还原）

恒等式基数不写死：开局用 `grep 'check("delay195/' | grep -vc parse-config` 现取与 `$WANT` 撞一次
（静态 21 条里有 1 条是"配置解析失败即早退"的守卫腿，本轮不可达 ⇒ 执行态 20 条）。
`parse-config` 那条若不剔，恒等式腿会把自己的面判成畸形。

| 臂 | 注入（锚点唯一性开局断言 1/1/1/1/1） | 期望红 | 期望红集合 | 主张 |
|---|---|---|---|---|
| A1 | `cancel()` 搬回 `ctx.Err()` 之前 | **10** | 组 1 四 + 组 3 三 + `empty-url-503` + 组 5 两（组 2 三条**不许塌**） | 删掉修复 ⇒ 必须红（主证腿） |
| A2 | 504 判定换恒假哨兵 `delay == UInt16(65535)` | **2** | `timeout-504` + `timeout-body` | 504 分支不是死分支（`timeout-not-200` 不塌：503 错误体也没有 `delay` 键） |
| A3 | 503 判定换恒假哨兵 `delay == UInt16(65534)` | **3** | `fail-503` + `fail-body` + `empty-url-503` | 503 门槛有牙（`fail-not-timeout` 不塌：200 体里没 `Timeout`） |
| A4 | 只在 `timedOut` 那行上面加一行注释 | **0** | —— | 注释诱饵不许红（坑 489） |
| A5 | **面侧**：sink 的 `startsWith("/hang")` 打成 `/hangx` | **3** | 组 2 三条 | 504 的成因是"拖到 ctx 到期"，不是连接本身失败（失配后落进秒答分支 ⇒ 200） |

恒假哨兵为何取 65535/65534：`delay` 是 `timeout` 毫秒内的实测耗时（本面 `timeout<=3000`），故该值不可达；
**不拿 `testErr.isSome()` 当恒假前提**——端口是否抛异常是实现细节，用它当代价就是坑 638（注入静默没落点而臂照样绿）。
红集合互异性只比 A1/A2/A3/A5 四臂（A4 的零红集是另一把尺）；**A5 的形状是换序的代价**：V1 下"把 `timedOut` 注成恒真"
与 A1 同集（10 条），换到上游次序后失去独立落点——这条判定**已于 r4 实测成立**：A5 红恰 3 条（组 2 三条），
与 A1 的 10 条不撞车，四臂红集合 sha12 互异 **4/4**（现取序 `e7f9381470be / 221549c20efa / bf3a4c1c0efc / 9dc19d525bfd`）。
r4 判定行整串：`TEETH195A: OK 臂数 5 全部合格（A1 cancel 先于 Err 复刻恒 504 红 10 条 / A2 废 504 判定红 2 条 /
A3 废 503 判定红 3 条 / A5 hang 分支失配红 3 条 / A4 注释诱饵零红）+ 恒等式逐臂 pass+fail==20 + 四臂红集合互异 4/4 +
还原后 sha12 与起点同值`；收尾 `[RESTORE] sha12 proxies=a350446be9c7 face195=63851cb005cf` 与现盘逐字同值、
`还原后复跑 195A：pass=20 fail=0 RESULT: PASS`。前两轮（r2 坏尺、r3 由坑 528 正确拦截）的痕留 `out/teeth195a.log.b192r2`。

## 6. 非牙项（写清楚，免得下批当成有牙）

1. **判定次序**：两序在全部可达腿上等价 ⇒ 面与五臂都测不出次序偏离；这条主张只能由 §2 的 oracle 行号对照供养（坑 671）。
2. **`expected` 区间不匹配**：上游与我方同判（`satisfied` 不置 `err`），**不建腿**——建了就是一张测自己实现细节的恒绿腿。
3. **`UnifiedDelay=true` 的两次 HEAD 路径**：本面刻意压成 false，true 侧的行为差异无覆盖（若要覆盖须另立一腿，未做）。
4. **#110 四条推流腿无取消位**：`Request` 至今没有 ctx 字段，本修复未触碰 `/traffic`、`/memory`、`/logs`、`/connections`；
   若日后接上请求 ctx，§3 第 1 条"不做类型收窄"是这条腿的前置（客户端断连 ⇒ `Canceled` ⇒ 仍应 504）。

## 7. 本批其余交付与不动的东西

- 挂账 **#188** 一并处置：`gate/order191.sh` 补 `EXPECT=${ORDER191_EXPECT:-/home/zen/cjtmp}` + `$O` 前缀断言，
  排在 `id` 守卫之后、`exec 9>` 与 `mkdir` 之前（净 `+8/0`）；坑 666 已改闭账，现取缺闸 **0 件**（尺名：逐件 `grep -c '落点越界'`）。
- 三账预期零动（`lock_total 730` / `tunnel.lock 25` / `lockdial 0`）：本批 src 改动只在 `hub/route`，不碰 `tunnel.cj`
  ⇒ `tunnel.cj` 仍 **1337 行 / `581983240380`**、六处发布点零动；旧面 185A/189A/190A 三 sha 不换。
- 全量基线预期 **15659 + 20 = 现取**（每加一条面就 +N，估数前先 grep 上一批的 `full*.log`）。
- 链件本轮新增：**`step195.sh → rebase195.sh → close195.sh → art195.sh`**。`rebase195` 是本批新插的基线重定腿，
  它必须排在 close **之前**（坑 649 的正用）：close195 §8 要求三条 NC 日志新于 `records/baseline.json`，
  而尺子（基线）本身在本批要换 ⇒ 先重定、再复验 `check g1,g2,g3` GREEN、再重跑 NC188/190/191 三条腿，
  最后才轮到 close 消费这些"新于新基线"的痕。`art195` 是**重建腿**（本批动了判定逻辑 ⇒ 工件必须重建，K1 硬闸）。
- §5b/§8b 的落点闸清单必须按批重列（批 191 写死十件；本批在用件已多 `rebase195.sh` 与 `teeth195a.sh`）。
- 本批 src 改动件锚：`src/hub/route/proxies.cj` 现 **243 行 / sha12 `a350446be9c7`**（numstat `+11/-5`、净额 `+6`）；
  新面 `verify/src/t_delay195.cj` 现 **390 行 / sha12 `63851cb005cf`**。两值同时是 `art195` 与 `close195` 的硬锚。
- 不动在线 `harbor.service` / `build-linux/harbor-core`；push 前须 L3 且 0 findings（#146 等业主放行，本批只落 commit）。
