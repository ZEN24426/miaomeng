# A 组交界边取证（控制面 ↔ 入站/出站，10 条）

- 仓库：/home/zen/MiaoMeng/miaomeng（分支 mutsumi），只读静态取证，未改任何源码。
- 模块归属依据 tools/refactor-gate/gate/modules.map（最长点分前缀匹配）。
- 记号：ctl = mortis-ctl，inb = mutsumi-inbound，out = mutsumi-outbound，core = mutsumi-core，contract = mutsumi-contract。

> **现值提示（批 175/#119）**：本件按派单时的旧 map 取证，共 10 条。`modules.map` 落 8 行改判后复算，
> **边 4（`hub.executor→listener.auth`）、边 8（`adapter.provider→adapter`）、边 9（`adapter.provider→component.resource`）
> 三条已随归属转顺而消失**，剩下 7 条（1/2/3/5/6/7/10）仍是 Step 3 的待改造接缝，编号见
> `STEP3-cut-edges.md` 第二节的新对照表。逐条 `file:line` 取证内容不受影响，仍可直接照做。

---

## 边 1：ctl -> inb ：mihomo.config -> mihomo.listener.inbound

**import 站点**
- src/config/config.cj:41 `import mihomo.listener.inbound as IN`
- 使用点：src/config/config.cj:668 `IN.ParseListener(mapping)`（parseListeners 内，逐条 listener 配置调用）

**被引用符号**
- `ParseListener`：src/listener/inbound/parse.cj:16，`public func`，签名 `(HashMap<String,Any>) -> constant.InboundListener`（match type 字符串分发到 13 个 `NewXxx` 协议构造器）。返回类型 `constant.InboundListener` 已在 contract（src/constant/listener.cj:18）。

**性质判定**
- "控制面需要数据面的实现体"：config（ctl）解析 YAML 时要产出具体入站实例。但注意：唯一被调的只是一个"类型字符串→实例"的工厂函数，且返回的就是 contract 接口；config 不需要知道 13 个协议类。文件头注释（parse.cj:4-6）也说明该函数是上游 listener/parse.go 的下沉搬运，属入站侧自注册性质。**不是**包划错（listener.inbound 全是入站监听器实现）。

**处置：(b) 依赖倒置（工厂注册）**
1. 在 mihomo.constant 新增小文件（如 `registry.cj`）：`public type ListenerParser = (HashMap<String, Any>) -> constant.InboundListener` + 包级 `SetListenerParser / GetListenerParser`（一次性写入，读多写一，无需锁）。
2. 注册点：最终装配入口（app 的 main/bootstrap，非任一被切模块内部）调一次 `constant.SetListenerListenerParser(...)` 绑定 `listener.inbound.ParseListener`；或在 listener.inbound 的包初始化里注册（cjpm 下显式 bootstrap 更稳）。
3. 查找点：config.cj:668 改为 `constant.GetListenerParser()(mapping)`。

**风险与影响面**：3 个文件（contract 新增、parse.cj 或 bootstrap、config.cj）。全在配置解析期，不触热路径；13 协议解析逻辑零改动（红线④满足）。

---

## 边 2：ctl -> inb ：mihomo.hub.executor -> mihomo.adapter.inbound

**import 站点**
- src/hub/executor/executor.cj:26 `import mihomo.adapter.inbound`
- 使用点（均 executor.cj）：204 `inbound.SkipAuthPrefixes()`、209 `AllowedIPs()`、214 `DisAllowedIPs()`、220 `Tfo()`、221 `MPTCP()`、263 `SetSkipAuthPrefixes(...)`、264 `SetAllowedIPs(...)`、265 `SetDisAllowedIPs(...)`、373 `NewListenConfig()`、484 `SetTfo(...)`、485 `SetMPTCP(...)`

**被引用符号**
- src/adapter/inbound/auth.cj:12 `SetSkipAuthPrefixes`（public func，包级全局变量读写）、:16 `SkipAuthPrefixes`
- src/adapter/inbound/ipfilter.cj:18/22 `SetAllowedIPs/SetDisAllowedIPs`、:26/30 `AllowedIPs/DisAllowedIPs`（public func，包级全局）
- src/adapter/inbound/listen.cj:55 `NewListenConfig`、:68/:73 `SetTfo/Tfo`、:78/:83 `SetMPTCP/MPTCP`（public；`ListenConfig <: constant.InboundListenConfig`，listen.cj:15）

**性质判定**
- 两类混合：①auth/ipfilter/listen 的 Tfo/MPTCP 是"入站全局策略开关"，控制面读快照 + 写配置——"只需要一组状态存取契约"；②`NewListenConfig` 只是拿 socket 构造工具（listen.cj 自身仅依赖 common.*、component.dialer、constant，无任何入站语义）——工具放错了包。**非死 import**（11 处实用）。

**处置：(a)+(b) 组合**
- (a) 把 src/adapter/inbound/listen.cj 整文件移到 mihomo.component.listen（或并入 component.dialer）——按 modules.map 兜底 `mutsumi core` 归 core。接口 `constant.InboundListenConfig` 已在 contract，不动。9 个 NewListenConfig 使用方（listener 6 处、executor、route.cj、listen.cj 自身）只改 import 行。
- (b) 在 contract 新增 `public interface InboundFilterStore`（8 个 get/set 方法）+ 注册表；adapter.inbound 侧在 auth.cj/ipfilter.cj 加一个 `FilterStoreImpl` 并在 bootstrap 注册；executor/configs 经 `constant.GetInboundFilterStore()` 存取。

**风险与影响面**：约 8-12 个文件（多为 import 行）。热路径影响：SkipAuth/ipfilter 的读取方仍在入站本地（http/mixed/socks 直接读包内全局，不走接口），仅控制面走接口，连接级判定不变——不新增锁、不新增分配（红线①安全）。

---

## 边 3：ctl -> inb ：mihomo.hub.executor -> mihomo.listener

**import 站点**
- src/hub/executor/executor.cj:48 `import mihomo.listener`
- 使用点（均 executor.cj，19 处）：181 `GetPorts`、198 `GetTunConf`、199 `GetTuicConf`、200 `GetSsConfig`、201 `GetVmessConfig`、218 `AllowLan`、219 `BindAddress`、257 `PatchInboundListeners`、262 `SetAllowLan`、267 `SetBindAddress`、268-275 `ReCreateHTTP/Socks/Redir/TProxy/Mixed/ShadowSocks/Vmess/Tuic`、280 `ReCreateTun`、448 `PatchTunnel`、563 `Cleanup`

**被引用符号**
- 全部定义于 src/listener/listener.cj：`struct Ports`:54（public）、`AllowLan`:72、`BindAddress`:76、`SetAllowLan`:80、`SetBindAddress`:84、`ReCreateHTTP`:90、`ReCreateSocks`:121、`ReCreateMixed`:180、`PatchTunnel`:241、`PatchInboundListeners`:336、`GetPorts`:376、`ReCreateRedir`:405、`ReCreateTProxy`:433、`ReCreateShadowSocks`:481、`GetSsConfig`:523、`ReCreateVmess`:528、`GetVmessConfig`:537、`ReCreateTuic`:545、`ReCreateTun`:572、`GetTunConf`:578、`GetTuicConf`:583、`Cleanup`:588，均 public func。

**性质判定**
- "控制面需要数据面的实现体"，但形态是"监听器生命周期管理器"：executor 是热重载装配线，调用的是这个单例管理器的驱动/快照 API。返回类型 `constant.InboundListener`、入参 `Array<LC.Tunnel>` 分属 contract / listener.config（后者已归 ctl）。listener 根本身不可能划给 ctl（tun_impl.cj 等 600+ 行纯数据面收包逻辑）。

**处置：(b) 依赖倒置（管理器接口 + 注册）**
1. contract 新增 `public interface InboundManager`：上述 22 个方法一一映射（`GetPorts` 的 `Ports` 结以下沉到 mihomo.constant，它是 6 个 Int64 的纯数据）；`GetTunConf/GetTuicConf` 返回 `Option<Array<Byte>>` 式快照或经 sink 后直接引用 LC（LC 属 ctl，则接口方法改由 ctl 侧包装——建议 listener 实现内部转存原始 config，接口只回 `constant` 级类型）。
2. 注册点：bootstrap 调 `constant.RegisterInboundManager(listener.Manager())`；listener.cj 尾部加 4 行实现。
3. 查找点：executor.cj 与 configs.cj（见边 7）统一经 `constant.GetInboundManager()`。

**风险与影响面**：4 个文件（contract 新增接口+Ports、listener.cj、executor.cj、与边 7 共用）。调用全部发生在 ApplyConfig / PATCH /configs，频率秒级，不在 tunnel/statistic 热路径；接口动态派发一次开销可忽略。

---

## 边 4：ctl -> inb ：mihomo.hub.executor -> mihomo.listener.auth

**import 站点**
- src/hub/executor/executor.cj:49 `import mihomo.listener.auth as authStore`
- 使用点：executor.cj:183 `authStore.Default.Authenticator()`（GetGeneral 汇总用户名）、executor.cj:519 `authStore.Default.SetAuthenticator(...)`（updateUsers）

**被引用符号**
- `Default`：src/listener/auth/auth.cj:43，`public let Default: auth.AuthStore`（DefaultAuthStore 单例；AuthStore 接口定义在 src/component/auth/auth.cj:19，属 mihomo.component.auth → **core**）。

**性质判定**
- "只是拿一个全局单例句柄"，且该单例类型是 core 接口 `component.auth.AuthStore`。listener.auth 整个包只 import mihomo.component.auth 一个 mihomo 包——它本质是 core 接口的全局持有者，被划进 inbound 是切分瑕疵（上游 mihomo 里 listener/auth 也仅是共享 store）。其余使用方（listener/http、mixed、socks×2、listener/inbound/auth.cj）本就同时 import component.auth 与 listener.auth。

**处置：(c) 重新划归模块（改 modules.map 一行）**
- 追加 `mutsumi-core	mihomo.listener.auth`（长前缀压过 `mutsumi-inbound mihomo.listener`）。零代码改动。executor 的引用变成 ctl→core（executor.cj:31 已 import mihomo.component.auth，方向合法）。长期可再把这个单例并进 component.auth 包，但解边不需要。

**风险与影响面**：0 个源文件，仅 map 1 行。无热路径触碰（Authenticator 读取仍走 inbound→core 直连）。

---

## 边 5：ctl -> inb ：mihomo.hub.executor -> mihomo.listener.inner

**import 站点**
- src/hub/executor/executor.cj:51 `import mihomo.listener.inner`
- 使用点：executor.cj:176 `inner.New(tunnel.Tunnel)`（initInnerTcp，ApplyConfig 里调用）

**被引用符号**
- `New`：src/listener/inner/inner.cj:25，`public func New(t: constant.Tunnel): Unit`——只是把 tunnel 写入包内全局（:29 GetTunnel 回读），供 HandleTcp/HandleUdp 用。HandleTcp 调用方：listener/reality:102,158、listener/shadowtls:78,116（均 inbound 内部）。

**性质判定**
- "控制面做数据面内部自装配"——这一行本质是启动/重载期的依赖注入动作，且是 inner 包 New 的**全仓唯一外部调用**（listener/inner/inner.cj 自身 import adapter.inbound，把 inner 挪出 inbound 反而造新边，故不可 (c)）。属装配职责错放在 executor。

**处置：(b) 依赖倒置（并入边 3 的管理器）**
1. 在 `InboundManager` 接口（边 3 产物）加一个方法 `InitInner(t: constant.Tunnel)`；listener 包实现内调 `inner.New(t)`（listener.cj 与 inner 同属 inbound，包内互引合法）。
2. executor.cj:176 改为 `GetInboundManager().InitInner(tunnel.Tunnel)`，删除 import。
   （更廉价的变体：把 initInnerTcp 移到数据面 bootstrap——ApplyConfig 重载时 tunnel 不变则本可只跑一次；但接口化与边 3 共享基建、不留时序隐患。）

**风险与影响面**：3 个文件（executor.cj、listener 实现、contract 接口各加一行级）。一次性调用，无热路径。

---

## 边 6：ctl -> inb ：mihomo.hub.route -> mihomo.adapter.inbound

**import 站点**
- src/hub/route/route.cj:18 `import mihomo.adapter.inbound`；使用点 :545、:568（startTCP/startTLS 里 `inbound.NewListenConfig()` + `SetRouteMark` 监听 external-controller 自身端口）
- src/hub/route/configs.cj:17 `import mihomo.adapter.inbound`；使用点 :295/:301/:307（PATCH /configs 写 `SetSkipAuthPrefixes/SetAllowedIPs/SetDisAllowedIPs`）
- src/hub/route/route.cj.117bak:18 —— 备份文件，非 `.cj` 后缀，不参与编译，建议顺手删除（不计入站点）。

**被引用符号**
- `NewListenConfig` listen.cj:55、`SetRouteMark`（listen.cj 内 ListenConfig 方法）；`SetSkipAuthPrefixes` auth.cj:12、`SetAllowedIPs` ipfilter.cj:18、`SetDisAllowedIPs` ipfilter.cj:22（定义同边 2）。

**性质判定**
- route.cj 用法是"只是拿一个 socket 构造工具"（API server 的 TCP 监听，与入站语义零关系）；configs.cj 用法是"控制面写数据面全局过滤器状态"。同边 2 的复合，无新符号。

**处置：(a) 下沉 listen 工具 + (b) 复用边 2 的 InboundFilterStore**
- route.cj 改用移入 core 后的 `component.listen.NewListenConfig`（import 行 1 处 + 调用 2 处）；configs.cj 改用 `constant.GetInboundFilterStore()`（import 行 1 处 + 调用 3 处）。

**风险与影响面**：2 个 route 文件（外加 .117bak 清理）。API 服务器建监听是一次性动作；PATCH 走配置路径，不触热路径。

---

## 边 7：ctl -> inb ：mihomo.hub.route -> mihomo.listener

**import 站点**
- src/hub/route/configs.cj:26 `import mihomo.listener`（:27 的 `listener.config` 属 ctl→ctl，不在本边）
- 使用点（configs.cj，14 处）：289 `SetAllowLan`、312 `SetBindAddress`、330 `GetPorts`、333/335/337/339/341 `ReCreateHTTP/Socks/Redir/TProxy/Mixed`、343 `GetTunConf`+`ReCreateTun`、346 `ReCreateShadowSocks`、349 `ReCreateVmess`、351 `GetTuicConf`+`ReCreateTuic`

**被引用符号**
- 与边 3 完全同一批 listener.cj 定义（行号见边 3 清单），无额外符号。

**性质判定**
- 同边 3：控制面（REST PATCH /configs）驱动数据面监听器管理器。两个 ctl 包（executor、route）指向同一个实现体——一个接口即可双杀。

**处置：(b) 复用边 3 的 InboundManager 注册表**
- configs.cj 删除 import，14 个调用点前缀替换为 `GetInboundManager().`。无新增基建。

**风险与影响面**：1 个文件（configs.cj，纯替换）。PATCH 频度低，无热路径。

---

## 边 8：ctl <-> out ：mihomo.adapter.provider -> mihomo.adapter

**import 站点**
- src/adapter/provider/provider.cj:24 `import mihomo.adapter`
- 使用点：:599 `adapter.ProxyOption()`、:600 `adapter.WithProviderName(...)`、:602 `adapter.WithTunnelForAPI(...)`、:604 `adapter.ParseProxy(mapping, opts)`

（模块方向勘误：按 map，源包 mihomo.adapter.provider→out、目标包 mihomo.adapter→ctl，故真实违规方向是**数据面 provider 反向依赖控制面包**，与红线②冲突，任务标签 "ctl->out" 是模块对命名而非依赖流向。）

**被引用符号**
- `ProxyOption`：src/adapter/parser.cj:20 public class；`WithProviderName`:41、`WithTunnelForAPI`:35 public func；`ParseProxy`:75 public func（YAML map→constant.Proxy 工厂，内部 import mihomo.adapter.outbound 构造具体出站）；配套 `Proxy` 类 adapter.cj:55、`NewProxy` adapter.cj:337。

**性质判定**
- **包被切错了模块（最便宜的一条）**：mihomo.adapter 根包 = `Proxy` 包装器（延迟/历史状态）+ `ParseProxy` 出站工厂，import 的是 adapter.outbound —— 它是地地道道的出站数据面装配层，跟 hub/CLI 毫无关系；map 里 `mortis-ctl mihomo.adapter` 是历史误划。其余引用方 config.cj:20、executor.cj:25、route/proxies.cj:14 全部本就 import mihomo.adapter.outbound/provider（ctl→out 边早已存在，不新增方向）。

**处置：(c) 重新划归模块**
- modules.map：`mortis-ctl	mihomo.adapter` 改为 `mutsumi-outbound	mihomo.adapter`。零代码。E8 变 outbound 内部边；provider→adapter 消失。

**风险与影响面**：0 个源文件。需复跑割求解器确认（adapter 根包 import common.json 属 schema——out→schema 边在 adapter/outbound 已大量存在，预计无新增割边）。

---

## 边 9：ctl <-> out ：mihomo.adapter.provider -> mihomo.component.resource

**import 站点**
- src/adapter/provider/parser.cj:17 `import mihomo.component.resource`；使用点 :128 `resource.DefaultHttpTimeout`、`resource.HTTPVehicle`、:137 `resource.FileVehicle`
- src/adapter/provider/provider.cj:26 `import mihomo.component.resource`；使用点 :208/:212/:327 `resource.Fetcher<Array<constant.Proxy>>`、:313/:429/:615 `resource.Parser<...>`
- （方向勘误同边 8：resource 按 map 属 ctl，又是数据面反依赖控制面。）

**被引用符号**
- src/component/resource/resource.cj:27 `DefaultHttpTimeout`（public let）、:33 `Parser<V>`（public type 别名）、:67 `FileVehicle` / :102 `HTTPVehicle`（public class <: constant.provider.Vehicle）、:176 `Fetcher<V>`（public class 泛型）；:37/:41 `ETag/SetETag`（executor 用的 ctl 侧访问器）。

**性质判定**
- **包被切错了模块（第二例）**：component.resource 是"周期下载+ETag 缓存+解析"运行时组件，被四类模块共用：provider(out)、rules/provider(core)、geodata(geo)、executor(ctl)。把它划给 mortis-ctl 使 geo/core/outbound 全部反向依赖 ctl（rules→resource、geodata→resource 两条不在本组的违规边也是同一个根因）。resource 自身依赖面：common.*、constant(.provider)、tunnel、dialer、proxydialer、tls、slowdown、profile(.cachefile)、log —— 除 profile 外全是 core/contract/base。

**处置：(c) 重新划归模块（两行）**
- `mutsumi-core	mihomo.component.resource`；连带 `mutsumi-core	mihomo.component.profile`（resource.cj:21 import component.profile.cachefile；profile/cachefile 仅依赖 common.once/utils，是运行期选择持久化组件，归 ctl 同样是误划；其 import 方 executor/route.groups/route.storage 走 ctl→core 合法）。零代码。

**风险与影响面**：0 个源文件，2 行 map。需复跑求解器顺带清掉 core→ctl（rules→resource）与 geo→ctl（geodata→resource）两条隐藏违规边。

---

## 边 10：proto -> inb ：mihomo.transport.smux -> mihomo.adapter.inbound

**import 站点**
- src/transport/smux/server.cj:14 `import mihomo.adapter.inbound`
- 使用点：:226 `serveStream(..., additions: Array<inbound.Addition>)`、:241 `inbound.NewSocket(socks5.Addr(target), conn, tp, additions)`、:273 `inbound.NewPacket(socks5.Addr(dst), pkt, tp, additions)`、:294 `ServeConn(..., additions: Array<inbound.Addition>)`（全仓 smux→adapter.inbound 仅此一处 import）

**被引用符号**
- `Addition`：src/adapter/inbound/addition.cj:9，`public type Addition = (constant.Metadata) -> Unit`（纯 contract 级函数别名；With* 系列 :17-:69 亦只依赖 constant + common.net）
- `NewSocket`：src/adapter/inbound/socket.cj:10 public func（socks5.Addr→(net.Conn, constant.Metadata) 的元数据装配，无入站状态）
- `NewPacket`：src/adapter/inbound/packet.cj:10 public func（同上，UDP 形态）
- 间接 `parseSocksAddr`：util.cj:22（包内私有）

**性质判定**
- "结构性耦合"：smux 服务端要为每条复用流构造入站会话元数据，被 vmess/vless/trojan 入站（listener/vmess/server.cj:513、vless:366、trojan:346 调 `smux.ServeConn`）驱动。判定**不是 (c)**：smux 若整体划入 inbound，则 adapter/outbound/singmux.cj:18（用 smux.Client/常量 :61-:198）变 out→inb、transport/gost/mux.cj（用 XSmux* / Client）变 proto→inb——两条新反向边，比原边更贵；拆 smux 文件又违反题设"不拆碎"约束。

**处置：(a)+(b) 组合（回调注入会话工厂）**
1. (a) 把 `Addition` 类型别名（及可选的 With* 便捷构造器，依赖仅 constant+common.net）下沉到 mihomo.constant（mutsumi-contract）；adapter.inbound 处留 `public type Addition = constant.Addition` 转发别名，26 个既有 import 方不动（红线④零波及）。
2. (b) smux 包内定义 `public typealias StreamStarter = (Array<Byte>, net.Conn, constant.Type, Array<constant.Addition>) -> Unit`（或 (server.cj) 直接把 NewSocket/NewPacket 换成 ServeConn 新增的两个函数参数）；调用方 vmess/vless/trojan 三个 server.cj 传 `{ (tgt, c, tp, adds) => { let (cc, md) = inbound.NewSocket(socks5.Addr(tgt), c, tp, adds); tunnel.HandleTCPConn(cc, md) } }`（它们本就 import adapter.inbound，方向 inb→proto 是既有合法边）。server.cj 删除 :14 import。

**风险与影响面**：5 个文件（constant 别名 1、server.cj、3 个 listener server.cj；NewSocket/NewPacket 本体不动）。**触热路径但零成本增量**：每流一次闭包调用替代一次跨包直接调用，无新增 Mutex、无新增逐包堆分配（additions 数组沿用现有分配）、无 YAML/JSON/HTTP 逻辑（红线①安全）；协议正确性与 XUDP/MagicDestination 语义完全不变（红线④）。

---

## 汇总

| # | 边 | 站点数(import/使用) | 性质 | 处置 | 影响文件数 | 风险 |
|---|---|---|---|---|---|---|
| 1 | config→listener.inbound | 1/1 | 需要实现体（工厂） | (b) 解析器注册表 | 3 | 低，配置期 |
| 2 | executor→adapter.inbound | 1/11 | 全局状态契约+工具错放 | (a)listen 下沉 core +(b)FilterStore | 8-12 | 中，读取方仍在入站本地直连 |
| 3 | executor→listener | 1/19 | 需要实现体（管理器） | (b)InboundManager 接口+注册 | 4 | 中，接口面宽(22 法) |
| 4 | executor→listener.auth | 1/2 | 拿单例句柄，**包划错** | (c) map 一行 →core | 0 | 低 |
| 5 | executor→listener.inner | 1/1 | 装配动作错放 ctl | (b) 并入 InboundManager | 3 | 低 |
| 6 | route→adapter.inbound | 2/5(+1 bak) | 工具+状态写 | 复用 2 的 (a)+(b) | 2 | 低 |
| 7 | route→listener | 1/14 | 同边 3 | 复用 3 的 (b) | 1 | 低 |
| 8 | provider→adapter | 1/4 | **包划错**（数据面被划给 ctl） | (c) map 一行 →out | 0 | 低，需重跑割 |
| 9 | provider→component.resource | 2/9 | **包划错**（共享运行时组件被划给 ctl） | (c) map 两行 →core（含 profile） | 0 | 低-中，连带解 geo/core→ctl |
| 10 | smux→adapter.inbound | 1/4 | 结构性耦合（会话装配） | (a)Addition 下沉 contract +(b)工厂回调 | 5 | 中-高，贴热路径但零成本增量 |

**最小改动顺序**（先 map 后代码，先公共基建后散点）：
1. **E4、E8、E9** —— 纯 modules.map 3-4 行，零代码；改完立刻复跑最小割，验证 ctl↔out 反向边清零、且 E4 使边 4 消失（若求解器把 profile 连带新边计入，按结果微调）。
2. **E1** —— contract 加 Parser 注册表 + 3 处小改，独立可验。
3. **E3 先行基建**（InboundManager + Ports 下沉），随后 **E5、E7** 直接复用（各自只是删 import + 换前缀）。
4. **E2 先行基建**（FilterStore 接口 + listen.cj 迁 core），随后 **E6** 复用收尾；listen.cj 迁移顺带清掉 listener 侧 6 处 NewListenConfig 的 import 行。
5. **E10 最后** —— 唯一贴热路径的一条；前三步已让模块图无环，此步做完即可切独立 cjpm 工程，验证时重点回归 vmess/vless/trojan + sing-mux 既有用例（红线④）。

**"包划错模块"认定（重点）**：E8 的 mihomo.adapter 根包、E9 的 mihomo.component.resource（连带 component.profile）、E4 的 mihomo.listener.auth —— 三条边全部可用 map 一行解决，共 10 条里最便宜的 30%；其余 7 条是真实的控制面越界调用，按 (b) 注册表收敛后，mortis-ctl 对数据面只剩 contract 抽象与既有 ctl→out 合法装配边，红线②（ctl 不得越权阻塞数据面核心）在切工程后由依赖方向天然保证。
