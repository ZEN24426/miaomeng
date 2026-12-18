# B 组 10 条跨模块 import 边静态取证与处置方案

- 仓库：/home/zen/MiaoMeng/miaomeng（分支 mutsumi），源码 /home/zen/MiaoMeng/miaomeng/src
- 映射表：tools/refactor-gate/gate/modules.map（最长点分前缀匹配）
- 关键前提（已全库验证）：`mihomo.common`（=mutsumi-base）下除 `common/convert`、`common/callback` 外，
  **没有任何包 import 上层**（constant/log/json/yaml 均无）→ E1/E2/E3 是 base 仅有的反向依赖。
- 反向方向事实：resolve 侧 `mihomo.dns`（client/doh/dot.cj）import `mihomo.tunnel` 与 `mihomo.component.tls`
  → resolve→core 模块对已存在。因此 E5/E6/E7 三条 core→resolve 边**必须全部消除**，否则模块级成环；
  处置只能是下沉抽象或倒置注入，不能靠"保留方向"混过去。

> **现值提示（批 175/#119）**：本件按旧 map 取证共 10 条。落 8 行归属改判后复算，**只剩 E4/E5/E7/E10 四条**，
> 其余 6 条随归属消失：E1（`common.callback` 归 contract 后与 constant 同模块）、
> E2/E3（`common.convert` 归 ctl 后 `ctl→schema`、`ctl→log` 都是顺向）、
> E6（`ntp` 归 core 后与 `component.tls` 同模块 —— 本件"必须消除 E6"的义务由改判兑现，不必再改代码）、
> E8（`component.resource` 归 core 后与 `rules.provider` 同模块）、
> E9（`component.memory` 归 base 后 `core→base` 转顺）。
> 上面那条"resolve→core 已存在"仍然成立，所以 **E5/E7 两条确实只能靠下沉/注入断掉**，
> 不能因为"包级图无环"就以为留着方向也行（模块级成环与包级成环是两件事，见工单第三节口径）。
> 逐条编号见 `STEP3-cut-edges.md` 第二节。

---

## E1 mutsumi-base -> mutsumi-contract：mihomo.common.callback -> mihomo.constant

**import 站点（1 处）**
- `src/common/callback/callback.cj:6`：`import mihomo.constant`（无成员级深 import）

**被引用的具体符号**（均在 `src/constant/adapters.cj`，被 callback.cj 全文 200+ 行使用）
| 符号 | 定义 | 种类 |
|---|---|---|
| constant.Conn | constant/adapters.cj:176 | public interface（<: net.ExtendedConn & Connection）|
| constant.PacketConn | constant/adapters.cj:179 | public interface |
| constant.Chain | constant/adapters.cj:135 | public class |
| constant.ProxyAdapter | constant/adapters.cj:204 | public interface |
| constant.Metadata | constant/metadata.cj:198 | public class（ResolveUDP 参数）|

**依赖性质判定**：**"这个包被划错了模块"**。callback 是 Conn/PacketConn 契约的装饰器
（firstWriteCallBack / closeCallback / closeCallbackPacketConn 三个类全部 `<: constant.Conn/PacketConn`），
它的存在意义就是契约类型；且其全部消费者在高层——adapter/outboundgroup/{urltest,fallback,loadbalance}.cj
（mutsumi-outbound）与 component/loopback/detector.cj（mutsumi-core），**base 内部没有任何包用它**。

**处置方案：(c) 改一行 modules.map：`mutsumi-contract	mihomo.common.callback`**。
为什么 (c) 而不是 (a)（把 Conn 等抽到 base）：Conn/PacketConn/Chain/ProxyAdapter/Metadata/Proxy 互相咬合
（Connection.AppendToChains 引 ProxyAdapter，Proxy `<: ProxyAdapter`），下沉等于把半个 contract 搬进 base、
掏空契约模块；而 callback→contract 迁移零代码改动，且迁移后 callback 只剩 contract→base 依赖
（buf/net/context 都是 base，constant 同模块）——**contract→base 对已存在，不产生任何新模块对**。
消费者侧：urltest.cj:21 与 detector.cj:15 本就直接 `import mihomo.constant`，outbound→contract、core→contract
均已成对，消边零副作用（还顺带消掉了 base 的一条反向依赖面）。

**风险与影响面**：0 个 .cj 文件改动，仅 map 1 行。不动热路径代码，运行期行为逐字节不变。风险≈0。

---

## E2 mutsumi-base -> mutsumi-schema：mihomo.common.convert -> mihomo.common.json

**import 站点（2 处）**
- `src/common/convert/converter.cj:6`：`import mihomo.common.json`
- `src/common/convert/v.cj:3`：`import mihomo.common.json`

**被引用的具体符号**
| 符号 | 定义 | 种类 | 使用点 |
|---|---|---|---|
| json.Parse | common/json/json.cj:35 | public func | v.cj:705 |
| json.ParseFirst | common/json/json.cj:46 | public func | converter.cj:297 |
| json.Null | common/json/json.cj:30（JsonNull 类 :15）| public let | converter.cj:316,322,328,463；v.cj:702 |

**依赖性质判定**：**"这个包被划错了模块"（兼大量悬空代码）**。converter.cj(812 行) 是
`ConvertsV2Ray`——base64 订阅/v2rayN 链接→代理选项 map 的解析器，属 CLI/config 域；v.cj(719 行)
是 JSON 动态值包装助手。全库检索 `import mihomo.common.convert` **只有 1 个消费者**：
`hub/entry/entry.cj:44` 的 `TryDecodeBase64`——而该函数在 base64.cj:38，**根本不需要 json/log**。
数据面（tunnel/rules/component/adapter.outbound*）零引用。

**处置方案：(c) 改一行 modules.map：`mortis-ctl	mihomo.common.convert`**。
为什么不是 (a)：Parse/Null 就是 mutsumi-schema 模块本体，不可能下沉进 base。
为什么 (c) 无副作用：迁移后 convert→json 变成 mortis-ctl→mutsumi-schema，该模块对**早已存在**
（mihomo.config 全量 import common.json）；base 侧无任何包依赖 convert，schema 侧也不依赖 ctl，
不引入新对、不成环。红线④满足：功能全部保留（CLI 订阅导入能力随 convert 一起归 ctl）。
（备选精细方案：把 base64.cj/util.cj 留在 base、converter.cj/v.cj 两文件代码搬去 mihomo.adapter 域，
同样消边但动 4 个文件，性价比不如一行 map。）

**风险与影响面**：0 个 .cj 改动，map 1 行。数据面热路径零接触。

---

## E3 mutsumi-base -> mutsumi-log：mihomo.common.convert -> mihomo.log

**import 站点（1 处）**
- `src/common/convert/converter.cj:7`：`import mihomo.log`

**被引用的具体符号**
| 符号 | 定义 | 种类 | 使用点 |
|---|---|---|---|
| log.Warnln | log/log.cj:65 | public func | converter.cj:272、479（逐行解析失败告警）|

**依赖性质判定**：与 E2 同包同因——真实使用（非死 import），但属 CLI 域日志告警，不是基础层能力。

**处置方案：(c)，与 E2 同一行解决**（convert → mortis-ctl 后，convert→log 变成 mortis-ctl→mutsumi-log，
该模块对已存在：hub/executor.cj:52、mihomo.config 均 import log）。不选 (a)（log 不可能进 base，
log 自己还 import base 的 common.utils/observable）、不选 (d)（Warnln 用到了，删了违反红线④）。

**风险与影响面**：0 个 .cj 改动（随 E2）。热路径零接触（订阅解析是启动期一次性动作）。

---

## E4 mutsumi-contract -> mutsumi-core：mihomo.constant -> mihomo.component.dialer

**import 站点（1 处）**
- `src/constant/adapters.cj:10`：`import mihomo.component.dialer`（该 import 在文件内仅服务 2 行）

**被引用的具体符号**
| 符号 | 定义 | 种类 | 使用点 |
|---|---|---|---|
| dialer.DefaultTCPTimeout | component/dialer/dialer.cj:31 | public let（=Duration.second*5）| constant/adapters.cj:107 |
| dialer.DefaultUDPTimeout | component/dialer/dialer.cj:32 | public let（=DefaultTCPTimeout）| constant/adapters.cj:108 |

**依赖性质判定**：**"只是拿两个常量"**。且两个事实坐实其为倒置：
1. dialer 自己的这两个 let 在**全库零消费者**（除本定义外无人引用 `dialer.Default*Timeout`）；
2. 常量真正的消费者是 `tunnel/tunnel.cj:840,1004`，用的是 **constant** 的别名——即权威值本来就应归 contract。

**处置方案：(a) 常量下沉（实为"常量归位"）**：
- constant/adapters.cj:107-108 改为字面量 `public let DefaultTCPTimeout: Duration = Duration.second * 5`、
  `DefaultUDPTimeout = DefaultTCPTimeout`，删第 10 行 import；DefaultDropTime/DefaultTLSTimeout(:109-110) 原地不动。
- component/dialer/dialer.cj:31-32 两行 public let 删除（已证零引用；如需绝对保守可改为指向 constant 值，
  那会新增 dialer→constant import，core→contract 对已存在，也可行）。
为什么不是 (c)：mihomo.constant 是全仓契约枢纽（inbound/outbound/core/ctl 全依赖），整包挪进 core 等于取消
contract 模块，荒谬。源包不可动 → 只能动被依赖符号。

**风险与影响面**：2 个文件（adapters.cj、dialer.cj），编译期常量，无任何运行期成本变化。风险≈0。

---

## E5 mutsumi-core -> mutsumi-resolve：mihomo.component.dialer -> mihomo.component.resolver

**import 站点（2 处）**
- `src/component/dialer/dialer.cj:27`：`import mihomo.component.resolver`
- `src/component/dialer/options.cj:16`：`import mihomo.component.resolver`

**被引用的具体符号**
| 符号 | 定义 | 种类 | 使用点 |
|---|---|---|---|
| resolver.Resolver | component/resolver/resolver.cj:84 | public interface | dialer.cj:70；options.cj:43、105 |
| resolver.ProxyServerHostResolver | resolver.cj:27 | public var（全局槽）| dialer.cj:83 |
| resolver.LookupIPv4WithResolver | resolver.cj:104 | public func | dialer.cj:89 |
| resolver.LookupIPv6WithResolver | resolver.cj:168 | public func | dialer.cj:91 |
| resolver.LookupIPWithResolver | resolver.cj:236 | public func | dialer.cj:93 |
| resolver.LookupIP4P | ip4p.cj:26 | public func | dialer.cj:262 |
| resolver.SortationAddr | resolver.cj:385 | public func | dialer.cj:407 |

**依赖性质判定**：**"只需要一个接口 + 一个可注入槽"**，外加两个可下沉的纯函数。证据：
Resolver 接口的 Lookup 三方法签名只依赖 Context/netip/Exception（可进 contract），但完整接口含
`ExchangeContext(dnsmsg.Msg)`——dnsmsg 属 mutsumi-resolve，**整接口原样下沉会把 resolve 拖进 contract**。
`Lookup*WithResolver` 是薄壳（判 Option→调接口方法→随机取一个），dialer 侧可等价本地重写。
ProxyServerHostResolver 的**唯一赋值点在控制面 `hub/executor/executor.cj:313,359,361`**（bootstrap 注入，
注册语义天然）。因 dns→tunnel/tls 已成环方向（见文件头前提），core→resolve import 必须清零。

**处置方案：(a)+(b) 组合**：
1. (a) 在 mutsumi-contract（constant 下新文件或 context.cj）定义窄接口
   `HostResolver { func LookupIP/LookupIPv4/LookupIPv6(ctx, host): (Array<netip.Addr>, Option<Exception>) }`，
   三个方法均现有实现签名原样可用，resolve 各具体 resolver 已实现同名方法→**零新适配器**（cjpm 内加一行
   `::< HostResolver` 即可）。
2. (b) contract 增加槽 `public var ProxyServerHostResolver: Option<HostResolver> = None`；注册点：
   executor.cj:313/359/361 改为写 contract 槽；查找点：dialer.parseAddr(:83)。
3. (a) `SortationAddr`（resolver.cj:385-397，纯 ArrayList+netip）与 `LookupIP4P`（ip4p.cj:26，纯 addr/port
   字符串处理）**下沉 mutsumi-base**（建议 common.netip 新增文件）；resolver 包改为复用（resolve→base 方向合法）。
4. `Lookup*WithResolver` 三函数在 dialer.cj 本地化为等价私有函数（各 ~10 行），消除对 resolver 的函数依赖。

**风险与影响面**：约 7-8 个文件（dialer.cj、options.cj、resolver.cj、ip4p.cj、dnsmsg 无关、contract 新增 1、
executor.cj、common/netip 新增 1）。dialer 在建连路径（非逐包）：接口虚调用与槽读取本就是现状
（resolver 全局 var 读），**不新增锁、不新增分配**，红线①安全。

---

## E6 mutsumi-core -> mutsumi-resolve：mihomo.component.tls -> mihomo.ntp

**import 站点（1 处）**
- `src/component/tls/reality_server.cj:43`：`import mihomo.ntp`

**被引用的具体符号**
| 符号 | 定义 | 种类 | 使用点 |
|---|---|---|---|
| ntp.Now | ntp/time.cj:23 | public func（DateTime）| reality_server.cj:79（Reality sid 时间戳）|

**依赖性质判定**：**"这个包被划错了模块"（教科书案例）**。`mihomo.ntp` 根包**只有 time.cj 一个文件**：
AtomicInt64 offset + Set/GetOffset/Now，import 仅 std.sync/std.time，**零 mihomo 依赖**——这是一个
"NTP 校正全局时钟"基础件；真正的 NTP 同步服务在子包 `mihomo.ntp.ntp`（ntp/ntp/service.cj，import
constant/log，它才是 resolve 域）。机械映射 `mutsumi-resolve mihomo.ntp` 把时钟也划了进去。
其余消费者：ntp/ntp/service.cj:20（resolve→? ）、hub/executor（ctl），全在 ntp 上层或平级。

**处置方案：(c) 改两行 modules.map**：
- `mutsumi-base	mihomo.ntp`（时钟根包归基础层）
- `mutsumi-resolve	mihomo.ntp.ntp`（前缀更长，同步服务留在 resolve）
可行性证据：mihomo.ntp 无任何 mihomo import → 不会把任何包带出新边；所有消费者方向
（resolve→base、core→base、ctl→base）均已存在且合法。备选 (b)（往 tls 注入 clock 闭包）要改 2 个代码文件
且给 reality 握手加间接层，明显劣于 (c)。不用 (d)：reality_server.cj:55 注释明示必须对齐上游 ntp.Now()
语义（钉住/校正时间戳），换 DateTime.now() 会在时钟偏移场景破坏 sid 正确性，触红线④。

**风险与影响面**：0 个 .cj 改动，map 2 行。Reality 握手路径代码一字不动（atomic load 无锁语义不变）。风险≈0。

---

## E7 mutsumi-core -> mutsumi-resolve：mihomo.tunnel -> mihomo.component.resolver

**import 站点（2 处）**
- `src/tunnel/tunnel.cj:31`：`import mihomo.component.resolver`
- `src/tunnel/dns_dialer.cj:20`：`import mihomo.component.resolver`

**被引用的具体符号**（tunnel.cj 引用行号在括号内）
| 符号 | 定义 | 种类 |
|---|---|---|
| resolver.MappingEnabled | component/resolver/enhancer.cj:33 | public func（门面，委托 DefaultHostMapper 槽 :9）|
| resolver.FindHostByIP | enhancer.cj:78 | public func |
| resolver.IsFakeIP | enhancer.cj:42 | public func |
| resolver.Enhancer | enhancer.cj:12 | public interface（仅依赖 common.netip！）|
| resolver.DefaultHostMapper | enhancer.cj:9 | public var 槽（注册点在 hub/executor.cj:311、353）|
| resolver.DefaultHosts | resolver.cj:54 | public var（Hosts 类 host.cj:40，Search :49；依赖 trie=geo）|
| resolver.RandIP | host.cj:159 | public func |
| resolver.DefaultDNSTimeout | resolver.cj:57 | public let |
| resolver.ResolveIP | resolver.cj:296 | public func |
| resolver.ErrIPNotFound / ErrIPVersion / ErrIPv6Disabled | resolver.cj:60 / 71 / 77 | public class <: Exception |
| resolver.Resolver | resolver.cj:84 | public interface（dns_dialer.cj:28、227）|
| resolver.ResolveIPWithResolver | resolver.cj:280 | public func（dns_dialer.cj:53,65,105,170）|

**依赖性质判定**：**"需要接口/契约 + 注册槽 + 错误类型"的复合**，且是 resolve↔core 环里最重的一条
（tunnel 是数据面最热线）。注意 `DNSDialer/NewDNSDialer` 并非死代码——其消费者在 resolve 侧
（dns/client.cj:202、doh.cj:407、dot.cj:211 传 `Option<resolver.Resolver>` 构造），即 A 组里的
resolve→core 边，B 组若留 core→resolve import 必成环。

**处置方案：(a)+(b)**：
1. (a) **enhancer 门面包整体搬进 mutsumi-contract**：enhancer.cj 仅 import common.netip，把
   Enhancer 接口 + DefaultHostMapper 槽 + 门面函数（~110 行）原样移入 contract 新文件，
   resolver 不再 re-export。注册点不变（executor.cj:311/353 改写 contract 槽），fakeip 实现方
   （mutsumi-resolve 内）仍实现同一接口。
2. (a) ErrIPNotFound/ErrIPVersion/ErrIPv6Disabled + DefaultDNSTimeout 移入 contract
   （constant 已有同类先例：adapters.cj 的 ErrNotSupport）。
3. (b) hosts 查询：在 contract 定义 `HostValue` 的只读视图接口（如 `HostRecord { func RandIP… }` 或
   直接下沉 `class HostValue`——host.cj:91 的 HostValue 本身不依赖 trie，只有 Hosts 存储类依赖）+
   槽 `var DefaultHostStore: Option[HostsLike]`；实现/注册仍由 resolver 完成（现状 DefaultHosts 也由
   config/executor 启动期填充）。**不把 host.cj 整包塞进 contract**：Hosts 依赖
   mihomo.component.trie（mutsumi-geo），会新增 contract→geo 对。
4. dns_dialer.cj 的 `Option<resolver.Resolver>`/ResolveIPWithResolver 全部改用 E5 的 contract 窄接口
   `HostResolver`；ResolveIP(ctx,host)（tunnel.cj:416）走 contract 槽
   `var DefaultResolver: Option<HostResolver>`（注册点 executor/config bootstrap）。

**红线①专项论证**：以上改动只作用于**每条新连接**的元数据解析阶段（resolveMetadata、DNSDialer.Dial），
不在逐包转发循环内；替换前后都是"全局 var 读 + 接口虚调用"，**无新增互斥锁、无逐包堆分配、无
YAML/JSON/HTTP 逻辑**。is 判断错误类型改为 contract 类型，语义与成本不变。

**风险与影响面**：本组最大：约 8 个文件（tunnel.cj、dns_dialer.cj、enhancer.cj 迁移、resolver.cj、
host.cj、contract 新增 1-2 文件、executor.cj、fakeip 注册行）。中风险——需要保证 fakeip/hosts 语义
逐一对齐，回归跑现有 tunnel/statistic 全量套跑。

---

## E8 mutsumi-core -> mortis-ctl：mihomo.rules.provider -> mihomo.component.resource

**import 站点（2 处，均成员级深 import）**
- `src/rules/provider/parse.cj:11`：`import mihomo.component.resource.{DefaultHttpTimeout, FileVehicle, HTTPVehicle}`（使用 :54、:63-64）
- `src/rules/provider/provider.cj:18`：`import mihomo.component.resource.Fetcher`（使用 :110、:127）

**被引用的具体符号**（均在 `src/component/resource/resource.cj`）
| 符号 | 定义 | 种类 |
|---|---|---|
| resource.DefaultHttpTimeout | resource.cj:27 | public let |
| resource.FileVehicle | resource.cj:67 | public class `<: P.Vehicle` |
| resource.HTTPVehicle | resource.cj:102 | public class `<: P.Vehicle` |
| resource.Fetcher<V> | resource.cj:176 | public class（泛型轮询加载器）|
| resource.Parser<V> | resource.cj:33 | public type |
| resource.httpGet | http_client.cj:268 | public func（E10 用）|

**依赖性质判定**：**"这个包被划错了模块"——高置信**。核查结论：
- resource 自身 import 全是**数据面**：component.dialer / proxydialer / tls / tunnel / slowdown /
  constant(.provider) / log / common.*（http_client.cj:15-23、resource.cj:19-24）——它划给 mortis-ctl
  意味着"控制面包反向被 tunnel 级代码 import"，且若真独立成工程，ctl 将拖入整个数据面（触红线②）。
- 它是什么：**规则集/geo 文件/proxy-provider 的通用远程加载器**（Fetcher+Vehicle+ETag+最小 HTTP 客户端），
  纯数据面基础能力，启动/刷新期使用。
- mortis-ctl 侧依赖统计：全仓 import resource 的 6 个文件中，ctl 侧**只有 1 个包**
  （mihomo.hub.executor，仅用 ETag()/SetETag() 两个函数：executor.cj:247、509）；数据面侧有 3 个包
  （rules.provider、component.geodata、adapter.provider）。`mihomo.component.memory` 的 ctl 侧依赖数为 **0**。

**处置方案：(c) 改两行 modules.map**：
- `mihomo.component.resource`：mortis-ctl → **mutsumi-core**
- `mihomo.component.profile`（resource.cj:21 依赖 cachefile，是唯一把 resource 拴在 ctl 的绳子）：
  mortis-ctl → **mutsumi-core**
安全性核查：cachefile.cj 仅 import common.once/common.utils（纯 base），无 ctl 依赖，不会带出别的包；
resource 其余依赖（dialer/tls/tunnel/slowdown=core，constant=contract，log，common.*=base）迁移后全部
同向或同模块。连带收益：adapter/provider(=outbound)→resource 变 outbound→core（该对已存在：
adapter/outbound 大量 import component.dialer/tls/loopback）；hub/executor→resource 变 ctl→core（已存在）。
E10（geo→resource）不因此自动消——见下条，必须配合注入，否则造出 geo↔core 环
（rules/common/geoip.cj:9 已是 core→geo）。

**风险与影响面**：0 个 .cj 改动（若 executor 里 resource 的 import 行不需变——包名不变，只换模块归属）。
风险低；需回归验证 provider 刷新（冷路径）。

---

## E9 mutsumi-core -> mortis-ctl：mihomo.tunnel.statistic -> mihomo.component.memory

**import 站点（1 处）**
- `src/tunnel/statistic/statistic.cj:23`：`import mihomo.component.memory`

**被引用的具体符号**
| 符号 | 定义 | 种类 | 使用点 |
|---|---|---|---|
| memory.MemoryInfoStat | component/memory/memory.cj:10 | public struct | statistic.cj:164（返回类型）、196（构造）|
| memory.GetMemoryInfo | memory.cj:23 | public func | **全仓零调用**（statistic 在 :162-199 自带内联 /proc/self/statm 读取，注释明说 std 无 getpid 而延迟自实现）|

**依赖性质判定**：**"这个包被划错了模块"（决定性证据）**。mihomo.component.memory 仅 import std.fs，
**零 mihomo 依赖**，是"读 /proc 的进程内存探针"——数据面/系统基础件，与 CLI 毫无关系；mortis-ctl 侧
没有任何包 import 它，唯一消费者就是热路径统计。把基础件放 ctl 纯属机械映射误差。

**处置方案：(c) 改一行 modules.map：`mutsumi-base	mihomo.component.memory`**（放 core 亦可）。
零 import → 迁移不带出任何新边；消费者 tunnel.statistic(core)→base 方向已普遍存在。
为何不选 (d)"删 import、把 MemoryInfoStat struct 内联进 statistic"：可行但动热路径源文件，且
GetMemoryInfo(pid) 作为按 pid 探针是留给 ctl/debug 的既有能力（红线④不建议删）。(c) 更便宜、零代码。

**风险与影响面**：0 个 .cj 改动。statistic 每秒 ticker 路径（updateMemory→/proc 读）代码不变，
不新增锁/分配，红线①零触染。风险≈0。

---

## E10 mutsumi-geo -> mortis-ctl：mihomo.component.geodata -> mihomo.component.resource

**import 站点（1 处）**
- `src/component/geodata/init.cj:11`：`import mihomo.component.resource`
- 使用：init.cj:81-82（`resource.httpGet(url, HashMap<String,String>(), resource.DefaultHttpTimeout, 0, "")`，
  注释 :4/:75 明示"geoip/geosite 首启远端下载"）

**被引用的具体符号**
| 符号 | 定义 | 种类 |
|---|---|---|
| resource.httpGet | component/resource/http_client.cj:268 | public func（最小 HTTP/1.1 客户端）|
| resource.DefaultHttpTimeout | resource.cj:27 | public let |

**依赖性质判定**：**"只想要一个下载回调"** + 原属向错误。geodata 只在初始化/更新期用一次 httpGet，
其余 geodata 文件全部只依赖 base/contract/geo 内部（attr/loader/router/strmatcher 无 resource 引用）。
E8 把 resource 移入 core 后，本边变 geo→core；但 **core→geo 已存在**
（rules/common/geoip.cj:9、geosite.cj、ipasn.cj 都 import geodata），留着就成 geo↔core 环——
所以这一条 (c) 单解无效，必须消掉 import 本身。

**处置方案：(b) 依赖倒置（下载器注入）**：
- 在 mutsumi-contract（constant 新增小文件）定义槽：
  `public var GeoDownloader: Option<(String, HashMap<String,String>, Duration, Int64, String) -> Option<Array<Byte>>>`
  （或窄接口 `Downloader`，对齐 httpGet 签名与 HttpResponse.body 语义）。
- 注册点：hub/executor.cj（它同时 import geodata 与 resource，geo 初始化本就在 ctl bootstrap 编排）
  把 `resource.httpGet` 适配后写入槽；查找点：geodata/init.cj:81 DownloadToPath。
- 备选方案（不推荐）：把 geodata 的下载代码（init.cj 一个函数）搬到 resource/provider 侧——违反
  "geodata 自治"直觉且动 2 个包的公开 API；(b) 3 个文件搞定。

**风险与影响面**：3 个文件（geodata/init.cj、contract 新增、hub/executor/executor.cj）。
geo 下载是一次性冷路径，间接调用不在任何转发循环内，红线①无涉。风险低。

---

## 汇总

| # | 边（模块对） | 站点数 | 性质 | 处置 | 影响文件数 | 风险 |
|---|---|---|---|---|---|---|
| 1 | base→contract（callback→constant）| 1 | 包划错模块（契约装饰器）| (c) callback→contract | 0（map 1 行）| ≈0 |
| 2 | base→schema（convert→json）| 2 | 包划错模块（CLI 订阅解析器）| (c) convert→mortis-ctl | 0（map 1 行）| ≈0 |
| 3 | base→log（convert→log）| 1 | 同 E2 | (c) 随 E2 消 | 0 | ≈0 |
| 4 | contract→core（constant→dialer）| 1 | 只拿两个常量（且 dialer 侧零消费者）| (a) 常量归位 contract | 2 | ≈0 |
| 5 | core→resolve（dialer→resolver）| 2 | 只要接口+注入槽 | (a)窄接口入 contract + (b)槽 + 纯函数下沉 base | ~7-8 | 中 |
| 6 | core→resolve（tls→ntp）| 1 | 包划错模块（纯 std 时钟件）| (c) mihomo.ntp→base、ntp.ntp 留 resolve | 0（map 2 行）| ≈0 |
| 7 | core→resolve（tunnel→resolver）| 2 | 接口+槽+错误类型复合 | (a)enhancer 门面/错误类型入 contract + (b)hosts/resolver 槽 | ~8 | 中（需热路径回归）|
| 8 | core→ctl（rules.provider→resource）| 2 | 包划错模块（数据面加载器）| (c) resource+profile→core | 0（map 2 行）| 低 |
| 9 | core→ctl（statistic→memory）| 1 | 包划错模块（/proc 探针，ctl 侧 0 依赖；GetMemoryInfo 全仓 0 调用）| (c) memory→base | 0（map 1 行）| ≈0 |
| 10 | geo→ctl（geodata→resource）| 1 | 只要一个下载回调（E8 后成 geo↔core 环，必须消 import）| (b) contract 注入 GeoDownloader | 3 | 低 |

**最小改动顺序**：
1. 纯 map 重划（零代码）：E1、E2/E3、E6、E9，共 6 行——一次 commit 即可让 base 回归零上仰、并拆掉两条 ctl 反向边；
2. E8 两行 map（resource+profile→core）——顺带把 adapter/provider、rules/provider、executor 三条跨模块边转为同向；
3. E4（1-2 个文件的小改动）解掉 contract 唯一倒置；
4. E5+E7 打包做（共用 contract 的 HostResolver/槽/错误类型，5+8 文件），先下沉 enhancer 与纯函数，再改 tunnel/dialer 引用，最后把 executor 注册点指向 contract 槽；跑全量套跑回归；
5. E10（3 文件）收尾，最后删掉 geodata 对 resource 的 import。

**判定要点回顾（四条分层倒置）**：E1/E2/E3 均判 (c)——源包（callback/convert）本就不是基础层公民，
被依赖方（constant 契约、json 解析器、log）绝不可能下沉；E4 判 (a)——因为源包 mihomo.constant 是全仓
契约枢纽不可挪，反过来只是 dialer 的两个无人消费的常量借住，把它归位 contract 即可。
