# 边 3 前置探针 #133：跨包类型别名再导出（批 178 侦察，代码未动）

复跑：`runuser -u zen -- bash tools/refactor-gate/stage/probe180/run.sh` ⇒ 末行 `PROBE133: OK`。
探针件在 `stage/probe180/`（`single/` = 单工程三包，镜像今天的 miaomeng；`cross/` = protolib+app 两个
path 依赖包，镜像 Step 4 workspace 化之后的模块布局）。包名映射：`leaf`≈待下沉的定义、
`mid`≈`mihomo.adapter.inbound`、`consumer`≈`mihomo.transport.smux/server.cj`（**consumer 恒不 import leaf**）。

## 一、结论：别名方向成立，且跨 `.a` 也成立

| 腿 | 测什么 | 实测 |
|---|---|---|
| A1 single | `public type Addition = leaf.Addition` 后，consumer 用 `mid.Addition` 声明形参、**写 lambda 字面量**（参数类型来自未 import 的 leaf）、调 mid 的转调壳拿回 `leaf.Meta` 并直接取字段 | `P1 from-consumer/8080` + `P1c ok` |
| A2 cross | 同上，但 leaf/mid 在**另一个 cjpm 包**（protolib，path 依赖） | 同上两行全出 |
| A2 追加 | 穿过别名调下层类的**构造器**（`mid.Meta()`）、写它的 `public var`；mid 自己的类 `<:` `mid.Speaker`（接口别名）后交给 leaf 的函数吃 | `P457 alias-new / local-via-alias` |
| A4 负面对照 | 拔掉 mid 的别名行 | 如预期变红：`error: undeclared type name 'Addition'` ×2 |

⇒ 批 177 在 `constant/auth.cj` 写 `public type AuthenticatorT = Authenticator` 那次"碰巧能用"，现在有归因：
**Cangjie 允许把「来自未导出可见路径的下层类型」经 `public type` 别名交给第三方可用**，函数类型、class、
interface、泛型实例别名（`public type MetaWrap = leaf.Wrap<leaf.Meta>`）都吃这一套；泛型别名只验到
"类型位置可解析"，没验穿过别名调泛型构造器（下批若要依赖，先补这条）。
所以 **3a 类改法不必改 21 个消费者文件的 108 处 `inbound.Addition`**——留一条别名即可，这是它相对 3b 的十倍便宜所在。

## 二、代价（坑 562）：别名只消**源码 import 边**，不消**符号依赖**

A3 读数：cross 的 app 二进制里 `protolib.leaf` 符号 **120 处**，而 consumer 源码对 leaf 的 import 是 **0 行**。
⇒ `gate.py` 是按 `import` 语句建包级图的，所以"加别名"能把最小割读数直接刷下来，而真实耦合纹丝不动。
这是坑 549 的反向同族（549 是 map 换向造成假降，562 是别名造成假降），**下一批若用别名消边，割数本身不算证据**。
补判据的口径（写在这里，落地在 `gate.py`/`recut3.py`）：
1. 割读数下降时，必须同时出**别名/转调壳清单**（`public type X = pkg.Y` 与"函数体内只有一句转调"的壳），逐条点名；
2. 别名只有当**新方向合法**时才记为真消边——即 consumer→新落点的模块层级必须 ≤ 原路径；若别名把向上的边藏起来
   （consumer→mid→leaf，而 leaf 比 mid 高），割数会假降，必须判红；
3. 符号面旁证用 `nm -C` 计数（本探针 A3 就是这个用法），别只看 `cjpm tree`。

## 三、边 3 的实测承重（**纠正 §七**）

`records/STEP3-cut-edges.md` §七 把这条写成「2 处」，实测是 **4 处，全在 `src/transport/smux/server.cj`**：
`:226`/`:294` 的 `additions: Array<inbound.Addition>`，`:241` `inbound.NewSocket(...)`，`:273` `inbound.NewPacket(...)`。
上一版只点了类型位、漏了两个工厂调用——又是坑 550 同族（按符号尾巴数站点）。**这条纠正很关键**：
只下沉 `Addition` 的"3a 原案"根本消不掉边，smux 照样得 import `adapter.inbound` 拿那两个工厂。

配套数字（`grep` 实测，含仓内全部 `inbound.` 限定名）：

| 符号 | 站点 | 文件 | 定义处 |
|---|---|---|---|
| `Addition` | 108 | 23 | `adapter/inbound/addition.cj:9` |
| `NewSocket` | 11 | 9 | `adapter/inbound/socket.cj:10` |
| `NewPacket` | 14 | 11 | `adapter/inbound/packet.cj:10` |
| `ApplyAdditions` | 10 | 5 | `addition.cj:12` |
| `With*` 八件 | 11/14/11/3/5/0/0/0 | — | `addition.cj` |
| `parseSocksAddr` | 4 处引用（`http.cj`/`packet.cj`/`socket.cj`/定义） | — | `adapter/inbound/util.cj:22` |
| `import mihomo.adapter.inbound` | 26 行 | 26 | — |

## 四、落点选择（模块归属推演，未动代码）

`modules.map`：`mihomo.transport` → **mutsumi-proto**（第 22 行），`mihomo.adapter.inbound` → **mutsumi-inbound**（28），
`mihomo.constant` → mutsumi-contract（19），`mihomo.common` → mutsumi-base（68）。层序（计划 §Step3-⓪）
`base < contract < log < geo < schema < core < resolve < proto < outbound < ctl < inbound`。
待下沉四件的依赖只有：`std.net` / `mihomo.common.net` / `mihomo.constant` / `mihomo.transport.socks5`。

| 落点 | 方向合法性 | 备注 |
|---|---|---|
| **`mihomo.transport.socks5`（推荐，记作 3c）** | 与 smux **同模块**（proto）⇒ 模块图里这条边直接消失，不是靠别名藏的 | 不新增 cjpm 包 ⇒ 不触发坑 261 的 `.a` 清单/`restore.sh` 映射；`socks5` 现有 import 已含 `common.net`/`common.netip`/`constant`/`component.auth`，搬进来的件不带新模块边 |
| 新建 `mihomo.transport.inbound` | 同样合法（最长前缀命中 22 行） | 新包 ⇒ 坑 261 三处清单要同批改（`build-core-cj.sh`、`mm-workspace/restore.sh:3-18`、verify 深包 import 表） |
| `mihomo.constant` | **不合法**：`socket.cj`/`packet.cj` 的签名吃 `socks5.Addr` ⇒ 造 `constant → transport` 逆向边，正是本批刚消掉的"边 4" | 只有 `Addition`/`ApplyAdditions`/`With*` 能进 constant，工厂进不去 ⇒ 边 3 消不掉 |
| `mihomo.common.net` | **不合法**：base→contract 逆向 | — |

**3c 的改动量估算**（下一步若批准就做）：物理移动 3~4 个文件 + `package`/`import` 行；
`adapter/inbound` 留 1 条别名 + 约 11 个单行转调壳（`NewSocket`/`NewPacket`/`ApplyAdditions`/`With*`×8）；
`transport/smux/server.cj` 改 **4 处限定名 + 删 1 行 import**（该文件 `:19` 已 import `transport.socks5`，不用加新引）；
其余 25 个 import 者**一行不动**。
红线① 判定：属"纯搬迁 + 限定名替换"，生成码应逐字节等价，但 smux 在逐包热路径上 ⇒ **仍须 G4/G5/G6 同轮 A/B +
全量三轮 fail=0**，不许拿"应该等价"过关（坑 489/499 同族口径：主证必须是复算 + 实测，不是推理）。

## 五、探针自身的两个坑（写下来是因为它们让脚本差点假绿）

① 入口件恒是 `target/release/bin/main`，同目录还有 `app.cjo` —— 用 `ls | head -1` 取二进制会抓到 `.cjo`，
`nm` 读数恒 0，四条腿照样打 OK。② `want_run` 第一版在报完 FAIL 之后仍无条件打 `PROBE133-RUN ok`。
两者都是坑 521 的同族（脚本自证必须有名有姓的标记行 + 缺件即失败），已在 `run.sh` 里修：`[ -x "$B2" ]` 显式判定、
读数缺一就不打 ok 并置 `fail=1`。

## 六、落地后的点名与公开面等价性核对（批 178 实测，代码已改）

§二 的口径 ① 要求"割数下降必须逐条点名别名/转调壳"，本节的读数就是那条例。
`adapter/inbound` 侧对 `socks5.` 的引用共 16 处，逐符号分布：

| 符号 | 处数 | 形态 |
|---|---|---|
| `socks5.Addr` | 5 | 类型位置引用（壳的形参/返回类型，非转调） |
| `socks5.parseSocksAddr` | 2 | `http.cj` 改引下沉件（原 `util.cj` 自带定义已删） |
| `socks5.WithDstAddr / WithSrcAddr / WithInAddr / WithInName / WithInUser / WithDSCP / WithSpecialRules / WithSpecialProxy / Placeholder / ApplyAdditions` | 各 1 | 单行转调壳（8 个 `With*` + `Placeholder` + `ApplyAdditions`） |
| `socks5.NewSocket / NewPacket` | 各 1 | 单行转调壳 |
| `socks5.trimFQDN` | 1 | `util.cj` 的 `parseHTTPAddr` 改引下沉件 |
| `socks5.Addition` | 1 | **唯一那条别名** `public type Addition = socks5.Addition`（108 处限定名的支点） |

按件看规模（壳确实薄）：`addition.cj` 53 行 / 11 处、`socket.cj` 17 行 / 2 处、`packet.cj` 17 行 / 2 处、
`util.cj` 44 行 / 1 处、`http.cj` 36 行 / 5 处。

**公开面等价性**（旧 `adapter/inbound/{addition,socket,packet,util}.cj` 的 15 个 `public` 声明逐个追落点）：

- 14 个在 `adapter/inbound` 侧**仍可见**（`Addition` 走别名，其余走壳）⇒ 25 个 import 者 / 108 处限定名一行没动；
- 1 个 **不再从 inbound 可见**：`parseSocksAddr`。零调用者已证：
  `grep -rn 'inbound\.parseSocksAddr' src verify/src mihomo-cli/src` **无命中**，且两工程 `cjpm build success`；
  外部若要它，走 `socks5.parseSocksAddr`（已在 `socks5` 侧 `public`）；
- 两侧都丢失的：**0 个**；`socks5` 侧新可见的旧名：14 个（另有 `trimFQDN` 等下沉件自带的原私有名转 `public`）。

⇒ 结论：本批是**真消边**（源码边 + 方向合法 + 无公开面丢失），不是 §二 说的别名假消边；
符号面仍在（`socks5.*` 符号照常链入）是别名的固有代价，`step181.sh` §4 的 `nm -C` 读数出在
`out/step181.log`，**要多少抄多少、别照本节填空**（那是链上产物，本件写时还没跑）。
