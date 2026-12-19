> **入库与出处（批 181）** —— 原件在码道沙箱 `/tmp/ca-sbox/work/CA-T2-FINDINGS.md`（tmpfs，33559 字节 / 242 行）。
> 沙箱按承诺"用完即删"，故本仓留逐字节副本作长期凭据（`sha256 592717bd4609493d…`）；票面见 `records/CA-T2.md`。
> 本仓侧抽样验收（读数出处见 `records/SMUX-184.md` §五）：引用行号逐字命中 11 个文件、`adapter.ParseProxy(`
> 调用数机检 **72 = 交件声称 72**、`diff -rq` 证快照与 `/home/zen/MiaoMeng/verify` 零差异（只读纪律守住）。
> 待办：23 处「手工构造且喂带嵌套块的入口」高危面按本清单逐批改（批 182 起，`t_upstream148.cj:261,277` 已知在列）。

# CA-T2 盘点：verify 面「手工构造映射（/数组/标量）直接喂解析器」的判据点清单

> 只读盘点。全程未修改 `mm/`、`verify/` 任何文件，未运行 `cjpm`/构建/测试。产物仅本文件。
> 背景缺口 #36：`config.UnmarshalRawConfig → yaml.UnmarshalOrderedWithPos` 保序解析，嵌套映射运行时类型是
> `mihomo.common.orderedmap.OrderedMap<String,Any>`（不是 `std.collection.HashMap`）；`mm/src/adapter/parser.cj`
> 旧写法 `as HashMap<String,Any>` 恒失败并静默跳过。测试若手工 `HashMap().add(...)` 喂 `ParseProxy`/`ParseProxyProvider`，
> 天然绕开真装载链，测不到此类缺陷。

## 一、分类口径（先定性，再列表）

### 1.1 「手工构造」怎么界定
- **手工 `HashMap().add`**：测试代码里 `let m = HashMap<String,Any>()` 后逐键 `m.add(...)`；或经由做同样事情的辅助函数
  （`adpProxyMap`/`ogMap`/`ovMap`/`b151Map`/`w154dProxy`/`directEntry` 等，它们内部都是 `HashMap().add`）。嵌套块若也这么写，
  嵌套值同样是 `HashMap`。
- **内联字面量**：在调用点直接写出的数组/标量/JSON 字符串字面量（如 `ArrayList<String>([...])`、`structure.UnmarshalInto("{\"...\"}")`）。
- **由真 YAML 文本解出**：入参是 YAML 文本（`y(...)`/`yc(...)`/字符串拼装），交给 `config.Parse` / `config.UnmarshalRawConfig`。
- **由 `UnmarshalRawConfig` 产出 / 混合**：入参取自 `RawConfig` 字段或 `raw.Proxy` 里的映射（真链产出），或外层真链、内层另有手工。
- **边界判定规则**：
  - 「走真装载链」= 入参的映射/结构确实由 YAML 文本经 `UnmarshalRawConfig`/`Parse` 解码得到（保序、嵌套 OrderedMap）。
  - 只要被测映射是测试代码 `HashMap().add` 现场造的，即使随后送进 `ParseProxy`，也算「手工 / 不走真链」。
  - 直接 `structure.UnmarshalInto(JSON字符串, ...)` 属「内联字面量 / 不走 YAML 装载链」（它是解码器本体，且顶层 JSON 落 `HashMap`）。
  - `config.parseXxx(...)` 一类**低层辅助**（吃已解码的 typed 结构 / `ArrayList<String>` / `OrderedMap`）单列附表 H：它们位于装载链下游，
    不承载「代理嵌套块 → OrderedMap」这条 #36 路径，故不并入主表计数（见 H 说明）。

### 1.2 表格组织约定
- 同一 `func`/同一文件里**构造方式完全相同**的多个调用点，合并为一行，但「位置」列**逐行列出每一个调用行号**（均精确到调用那一行）。
- 「依据」列贴原文并带行号；合并行给出代表调用原文，其行号均落在「位置」列枚举内，可现场核对。
- 「能否测到嵌套类型这类缺陷」：手工 `HashMap` 且含嵌套块 → **不能**（嵌套值是 HashMap，`as HashMap` 恒成功）；手工但无嵌套块 →
  **不能**（该调用根本没有嵌套块可测）；真链 → **能**（保序链保留 OrderedMap）；无法从现场判定 → **需人工看**（写明卡点）。

### 1.3 入口清单（主表覆盖的七类「原语装载入口」）
`adapter.ParseProxy`、`provider.ParseProxyProvider`、`outboundgroup.ParseProxyGroup`（其它）、`config.UnmarshalRawConfig`、
`config.Parse`、`config.ParseRawConfig`、`structure.UnmarshalInto`（`structure.Decode` 的姊妹入口；`structure.Decode` 本身在 verify 内**仅有注释提及、无调用**）。

---

## 二、主表

### A. `adapter.ParseProxy`（共 72 处调用）

辅助函数原文（所有 `adpProxyMap(...)` 站点的构造本质）：

```
t_adapter.cj
49: func adpProxyMap(entries: Array<(String, Any)>): HashMap<String, Any> {
50:     let m = HashMap<String, Any>()
51:     for ((k, v) in entries) {
52:         m.add(k, v)
53:     }
54:     return m
55: }
```

| 位置 | 面函数 | 被喂的入口 | 构造方式 | 是否走真装载链 | 能否测到"嵌套类型"缺陷 | 依据（原文含行号） |
| --- | --- | --- | --- | --- | --- | --- |
| t_smux184.cj:132 | parse184()（供 tSmux184 各腿） | adapter.ParseProxy | 由 `UnmarshalRawConfig` 产出（`rawProxy184(rc,...)` 取 `rc.Proxy`） | 是 | 能（保序链，嵌套 smux 值确为 OrderedMap，见同文件 premis 腿） | `131: private func parse184(m: HashMap<String, Any>): (...)`<br>`132:     return adapter.ParseProxy(m, Array<adapter.ProxyOption>(0, repeat: adapter.ProxyOption()))`<br>`158: let mA = rawProxy184(rc, "s184-a").getOrThrow()` |
| t_null155.cj:62 | tNull155() | adapter.ParseProxy | 由 `UnmarshalRawConfig` 产出（`rawN1.Proxy.get(0)`）→ **部分**（外层真链、无嵌套块） | 部分 | 需人工看（走真链但该 vless 仅 `flow:` 空标量，无嵌套块可验） | `56: let proxyMap = (rawN1.Proxy.get(0)).getOrThrow()`<br>`62: let (p1, perr1) = adapter.ParseProxy(proxyMap, Array<adapter.ProxyOption>())` |
| t_null155.cj:74 | tNull155() | adapter.ParseProxy | 手工 `HashMap().add`（`mapEmpty`，全标量） | 否 | 不能（纯标量，无嵌套块；手工构造） | `67: let mapEmpty = HashMap<String, Any>()`<br>`73: mapEmpty.add("flow", "")`<br>`74: let (p2, perr2) = adapter.ParseProxy(mapEmpty, Array<adapter.ProxyOption>())` |
| t_ws154d.cj:872 | tWsOutboundOpts154D() | adapter.ParseProxy | 手工 `HashMap().add`（`w154dProxy()`，含嵌套 `ws-opts`→`headers` 两层 HashMap） | 否 | 不能（嵌套 `ws-opts`/`headers` 均为 `HashMap().add`，`as HashMap` 恒成功） | `857: let ws = HashMap<String, Any>()`<br>`863: let hdr = HashMap<String, Any>()`<br>`866: m.add("ws-opts", ws)`<br>`872: let (pOpt, perr) = adapter.ParseProxy(w154dProxy(kind), Array<adapter.ProxyOption>())` |
| t_ws.cj:390 | tWsV2rayUpgrade（面函数见注释 375「配置解析」） | adapter.ParseProxy | 手工 `HashMap().add`（含嵌套 `plugin-opts`） | 否 | 不能（`plugin-opts` 为手工 HashMap） | `384: let po = HashMap<String, Any>()`<br>`389: m.add("plugin-opts", po)`<br>`390: let (_, perr) = adapter.ParseProxy(m, Array<adapter.ProxyOption>())` |
| t_ws.cj:528 | tWsV2rayPlugin（面函数见注释 514） | adapter.ParseProxy | 手工 `HashMap().add`（含嵌套 `plugin-opts`） | 否 | 不能（`plugin-opts` 为手工 HashMap） | `523: let po = HashMap<String, Any>()`<br>`527: m.add("plugin-opts", po)`<br>`528: let (pOpt, perr) = adapter.ParseProxy(m, Array<adapter.ProxyOption>())` |
| t_vmess.cj:717,734,749,762,834 | tVmessParseProxy() | adapter.ParseProxy | 手工 `HashMap().add`（`adpProxyMap(...)`，均全标量） | 否 | 不能（无嵌套块；手工构造） | `717: let (p1, e1) = adapter.ParseProxy(adpProxyMap([`<br>`718:     adpEntry("type", "vmess"),`<br>`725: ]), emptyProxyOptions())` `<br>`（834 同型：`834: let (_, e4) = adapter.ParseProxy(adpProxyMap([`） |
| t_vmess.cj:775,789,805,818 | tVmessParseProxy() | adapter.ParseProxy | 手工 `HashMap().add`（含嵌套 `grpc-opts` / `smux` 手工 `adpProxyMap`） | 否 | 不能（`smux`/`grpc-opts` 嵌套值为手工 HashMap，正是 #36 复现不了的写法） | `783: adpEntry("grpc-opts", adpProxyMap([adpEntry("grpc-service-name", "Gun")]))`<br>`796: adpEntry("smux", adpProxyMap([`<br>`789: let (mx, mxe) = adapter.ParseProxy(adpProxyMap([` |
| t_vless.cj:626,643,655,668,679,714,725,738,749,762,775,786 | tVlessParseProxy() | adapter.ParseProxy | 手工 `HashMap().add`（`adpProxyMap(...)`，均全标量） | 否 | 不能（无嵌套块；手工构造） | `626: let (p1, e1) = adapter.ParseProxy(adpProxyMap([`<br>`627:     adpEntry("type", "vless"),`<br>`633: ]), emptyProxyOptions())` |
| t_vless.cj:690 | tVlessParseProxy() | adapter.ParseProxy | 手工 `HashMap().add`（含嵌套 `grpc-opts` 手工 `adpProxyMap`） | 否 | 不能（`grpc-opts` 为手工 HashMap） | `690: let (_, e4c) = adapter.ParseProxy(adpProxyMap([`<br>`697:     adpEntry("grpc-opts", adpProxyMap([adpEntry("grpc-service-name", "Gun")]))` |
| t_trojan.cj:474,490,501,524,566,581 | tTrojanParseProxy() | adapter.ParseProxy | 手工 `HashMap().add`（`adpProxyMap(...)`，均全标量） | 否 | 不能（无嵌套块；手工构造） | `474: let (p1, e1) = adapter.ParseProxy(adpProxyMap([`<br>`481: ]), emptyProxyOptions())` |
| t_trojan.cj:512,535,551 | tTrojanParseProxy() | adapter.ParseProxy | 手工 `HashMap().add`（含嵌套 `grpc-opts` / `ss-opts` 手工 `adpProxyMap`） | 否 | 不能（`ss-opts`/`grpc-opts` 为手工 HashMap） | `541: adpEntry("ss-opts", adpProxyMap([`<br>`535: let (p4, e4) = adapter.ParseProxy(adpProxyMap([` |
| t_ss.cj:527,544,556,570,583,595 | tSsParseProxy() | adapter.ParseProxy | 手工 `HashMap().add`（`adpProxyMap(...)`，均全标量；`plugin` 仅为字符串） | 否 | 不能（无嵌套块；手工构造） | `527: let (p1, e1) = adapter.ParseProxy(adpProxyMap([`<br>`563:     adpEntry("plugin", "obfs-local")` |
| t_snell6.cj:120,130,141 | tSnellV6Config() | adapter.ParseProxy | 手工 `HashMap().add`（`m`/`deflt`/`short`，全标量） | 否 | 不能（无嵌套块；手工构造） | `112: let m = HashMap<String, Any>()`<br>`120: let (pOpt, perr) = adapter.ParseProxy(m, Array<adapter.ProxyOption>())` |
| t_snell151b.cj:433,438,447 | b151ParseProxy() | adapter.ParseProxy | 手工 `HashMap().add`（`b151Map()`，全标量） | 否 | 不能（无嵌套块；手工构造） | `418: func b151Map(version: Int64, userKey: String): HashMap<String, Any> {`<br>`433: let (okOpt, okErr) = adapter.ParseProxy(b151Map(snell.Version6, "alice-key"),` |
| t_snell.cj:386 | tSnellOutbound（面内 `m` 见 379–385） | adapter.ParseProxy | 手工 `HashMap().add`（全标量） | 否 | 不能（无嵌套块；手工构造） | `379: let m = HashMap<String, Any>()`<br>`386: let (pOpt, perr) = adapter.ParseProxy(m, Array<adapter.ProxyOption>())` |
| t_snell.cj:485,499 | tSnellObfsOptions() | adapter.ParseProxy | 手工 `HashMap().add`（含嵌套 `obfs-opts` 手工 `HashMap`） | 否 | 不能（`obfs-opts` 为手工 HashMap） | `481: let oo = HashMap<String, Any>()`<br>`484: m.add("obfs-opts", oo)`<br>`485: let (_, e1) = adapter.ParseProxy(m, Array<adapter.ProxyOption>())` |
| t_outboundproto.cj:186,206,217,230 | tOutboundParse() | adapter.ParseProxy | 手工 `HashMap().add`（`adpProxyMap(...)`，全标量） | 否 | 不能（无嵌套块；手工构造） | `186: let (p1, e1) = adapter.ParseProxy(adpProxyMap([`<br>`194: ]), emptyProxyOptions())` |
| t_obfs.cj:159 | tObfsOutboundParse() | adapter.ParseProxy | 手工 `HashMap().add`（含嵌套 `plugin-opts` 手工 `HashMap`） | 否 | 不能（`plugin-opts` 为手工 HashMap） | `155: let po = HashMap<String, Any>()`<br>`158: m.add("plugin-opts", po)`<br>`159: let (pOpt, perr) = adapter.ParseProxy(m, Array<adapter.ProxyOption>())` |
| t_obfs.cj:172 | tObfsOutboundParse() | adapter.ParseProxy | 手工 `HashMap().add`（`bad`，全标量） | 否 | 不能（无嵌套块；手工构造） | `164: let bad = HashMap<String, Any>()`<br>`172: let (_, berr) = adapter.ParseProxy(bad, Array<adapter.ProxyOption>())` |
| t_gost154b.cj:411 | g154Parse() | adapter.ParseProxy | 手工 `HashMap().add`（含嵌套 `ws-opts`→`headers` 两层 HashMap） | 否 | 不能（`ws-opts`/`headers` 为手工 HashMap） | `405: let ws = HashMap<String, Any>()`<br>`407: let hd = HashMap<String, Any>()`<br>`410: m.add("ws-opts", ws)`<br>`411: let (pOpt, perr) = adapter.ParseProxy(m, Array<adapter.ProxyOption>())` |
| t_gost151c.cj:449,464 | g151Defaults() | adapter.ParseProxy | 手工 `HashMap().add`（含嵌套 `plugin-opts` 手工 `HashMap`） | 否 | 不能（`plugin-opts` 为手工 HashMap） | `446: let po = HashMap<String, Any>()`<br>`448: m.add("plugin-opts", po)`<br>`449: let (_, perr) = adapter.ParseProxy(m, Array<adapter.ProxyOption>())` |
| t_anytls.cj:131,139 | （面函数内"出站配置解析"） | adapter.ParseProxy | 手工 `HashMap().add`（`m`/`bad`，全标量） | 否 | 不能（无嵌套块；手工构造） | `123: let m = HashMap<String, Any>()`<br>`131: let (pOpt, perr) = adapter.ParseProxy(m, Array<adapter.ProxyOption>())` |
| t_upstream148.cj:250 | tUpstream148SmuxInvalid() | adapter.ParseProxy | 手工 `HashMap().add`（`base`，全标量） | 否 | 不能（无嵌套块；手工构造） | `246: let base = adpProxyMap([`<br>`250: let (okOpt, okErr) = adapter.ParseProxy(base, emptyProxyOptions())` |
| t_upstream148.cj:261,277 | tUpstream148SmuxInvalid() | adapter.ParseProxy | 手工 `HashMap().add`（含嵌套 `smux` / `smux`→`brutal-opts` 手工 `adpProxyMap`） | 否 | 不能（`smux`/`brutal-opts` 为手工 HashMap） | `256: adpEntry("smux", adpProxyMap([`<br>`261: let (pOpt, pErr) = adapter.ParseProxy(badProto, emptyProxyOptions())`<br>`274: adpEntry("brutal-opts", adpProxyMap([adpEntry("enabled", true)])),` |
| t_stls.cj:337 | tShadowTLS() | adapter.ParseProxy | 手工 `HashMap().add`（含嵌套 `plugin-opts` 手工 `HashMap`） | 否 | 不能（`plugin-opts` 为手工 HashMap） | `331: let po = HashMap<String, Any>()`<br>`336: m.add("plugin-opts", po)`<br>`337: let (pOpt, perr) = adapter.ParseProxy(m, Array<adapter.ProxyOption>())` |
| t_adapter.cj:62 | adpParse()（被多面复用） | adapter.ParseProxy | 手工 `HashMap().add`（`adpProxyMap(entries)`，全标量；`adpParse` 的入参 `entries` 各处为 `adpEntry` 字面量） | 否 | 不能（无嵌套块；手工构造） | `61: func adpParse(entries: Array<(String, Any)>): (constant.Proxy, Option<Exception>) {`<br>`62:     let (p, e) = adapter.ParseProxy(adpProxyMap(entries), emptyProxyOptions())` |
| t_adapter.cj:178,186,192,207 | tAdapterParseProxy() | adapter.ParseProxy | 手工 `HashMap().add`（`adpProxyMap([...])`，全标量） | 否 | 不能（无嵌套块；手工构造） | `178: let (m3Opt, m3Err) = adapter.ParseProxy(adpProxyMap([adpEntry("type", "rematch"),`<br>`186: let (e1Opt, e1Err) = adapter.ParseProxy(adpProxyMap([adpEntry("name", "x")]), emptyProxyOptions())` |

### B. `provider.ParseProxyProvider`（共 8 处调用）

辅助函数原文：

```
t_provider.cj
42: func ovMap(entries: Array<(String, Any)>): HashMap<String, Any> {
43:     let m = HashMap<String, Any>()
44:     for ((k, v) in entries) {
45:         m.add(k, v)
46:     }
47:     return m
48: }
```

| 位置 | 面函数 | 被喂的入口 | 构造方式 | 是否走真装载链 | 能否测到"嵌套类型"缺陷 | 依据（原文含行号） |
| --- | --- | --- | --- | --- | --- | --- |
| t_smux184.cj:138 | probe184()（供 tSmux184 provider 腿） | provider.ParseProxyProvider | 由 `UnmarshalRawConfig` 产出（`rc.ProxyProvider.get(...)`） | 是 | 能（`override`/`override-expr` 嵌套块在真 YAML 下为 OrderedMap，判据 13/14 专门钉此） | `136: private func probe184(name: String, m: HashMap<String, Any>): (Bool, String) {`<br>`138:     let pd = provider.ParseProxyProvider(name, m, None)`<br>`197: let px = rc.ProxyProvider.get("s184-px")` |
| t_provider.cj:357 | tProviderParseProxyProvider() | provider.ParseProxyProvider | 手工 `HashMap().add`（`inlineMap`，含嵌套 `health-check` 手工 `ovMap`） | 否 | 不能（`health-check` 为手工 HashMap） | `348: let inlineMap = ovMap([`<br>`351:     ovEntry("health-check", ovMap([`<br>`357: let pd = provider.ParseProxyProvider("myinline", inlineMap, None)` |
| t_provider.cj:367 | tProviderParseProxyProvider() | provider.ParseProxyProvider | 手工 `HashMap().add`（`ovMap([ovEntry("type","foo")])`，标量） | 否 | 不能（无嵌套块；手工构造） | `367: let _ = provider.ParseProxyProvider("bad", ovMap([ovEntry("type", "foo")]), None)` |
| t_provider.cj:376 | tProviderParseProxyProvider() | provider.ParseProxyProvider | 手工 `HashMap().add`（含嵌套 `override`→`override-expr` 手工 `ovMap`） | 否 | 不能（**这正是 #36 provider 侧**：`override-expr` 手工 HashMap ⇒ `is HashMap` 恒真 ⇒ 缺陷测不到） | `376: let _ = provider.ParseProxyProvider("exprpd", ovMap([`<br>`378:     ovEntry("override", ovMap([ovEntry("override-expr", "x")]))` |
| t_provider.cj:387 | tProviderParseProxyProvider() | provider.ParseProxyProvider | 手工 `HashMap().add`（`ovMap`，全标量） | 否 | 不能（无嵌套块；手工构造） | `387: let filePd = provider.ParseProxyProvider("filepd",`<br>`388:     ovMap([ovEntry("type", "file"), ovEntry("path", "./provider.yaml")]), None)` |
| t_provider.cj:392 | tProviderParseProxyProvider() | provider.ParseProxyProvider | 手工 `HashMap().add`（`ovMap`，全标量） | 否 | 不能（无嵌套块；手工构造） | `392: let httpPd = provider.ParseProxyProvider("httppd", ovMap([`<br>`394:     ovEntry("url", "http://127.0.0.1:9/sub"),` |
| t_provider.cj:402 | tProviderParseProxyProvider() | provider.ParseProxyProvider | 手工 `HashMap().add`（`ovMap`，全标量） | 否 | 不能（无嵌套块；手工构造） | `402: let _ = provider.ParseProxyProvider("unsafe", ovMap([`<br>`404:     ovEntry("path", "/etc/passwd")` |
| t_provider.cj:412 | tProviderParseProxyProvider() | provider.ParseProxyProvider | 手工 `HashMap().add`（含嵌套 `health-check` 手工 `ovMap`） | 否 | 不能（`health-check` 为手工 HashMap） | `412: let noHcPd = provider.ParseProxyProvider("nohcpd", ovMap([`<br>`415:     ovEntry("health-check", ovMap([ovEntry("enable", false), ovEntry("url", "")]))` |

### C. `outboundgroup.ParseProxyGroup`（「其它」入口，共 15 处调用）

辅助函数原文：

```
t_outboundgroup.cj
208: func ogMap(entries: Array<(String, Any)>): HashMap<String, Any> {
209:     let m = HashMap<String, Any>()
210:     for ((k, v) in entries) {
211:         m.add(k, v)
212:     }
213:     return m
214: }
```

| 位置 | 面函数 | 被喂的入口 | 构造方式 | 是否走真装载链 | 能否测到"嵌套类型"缺陷 | 依据（原文含行号） |
| --- | --- | --- | --- | --- | --- | --- |
| t_outboundgroup.cj:239 | ogTryParse()（被多腿复用） | outboundgroup.ParseProxyGroup | 手工 `HashMap().add`（透传入参 `mapping`，各调用点均为 `ogMap(...)`） | 否 | 不能（分组 map 只有标量/数组，无嵌套映射块；且全手工） | `236: func ogTryParse(mapping: HashMap<String, Any>, ...) {`<br>`239:         let _ = outboundgroup.ParseProxyGroup(mapping, proxyMap, providersMap, [], [])` |
| t_outboundgroup.cj:253,313,323,333,373,382,392,404 | tOGParseProxyGroup() | outboundgroup.ParseProxyGroup | 手工 `HashMap().add`（`ogMap(...)`，含 `ogStrList` 手工数组） | 否 | 不能（全手工；无嵌套映射块） | `253: let sel = outboundgroup.ParseProxyGroup(ogMap([`<br>`254:     ogEntry("name", "sel"),`<br>`256:     ogEntry("proxies", ogStrList([...]))` |
| t_outboundgroup.cj:349 | tOGParseProxyGroup() | outboundgroup.ParseProxyGroup | 手工 `HashMap().add`（`dupMap` 于 344–348 构造） | 否 | 不能（全手工；无嵌套映射块） | `344: let dupMap = ogMap([`<br>`349: let _ = outboundgroup.ParseProxyGroup(dupMap, pm3, pdm3, [], [])` |
| t_proxies166.cj:290,295,300,305,311 | p166Proxies() | outboundgroup.ParseProxyGroup | 手工 `HashMap().add`（`ogMap([...])`，全手工） | 否 | 不能（全手工；无嵌套映射块） | `290: m.add("gsel", adapter.NewProxy(outboundgroup.ParseProxyGroup(ogMap([`<br>`291:     ogEntry("name", "gsel"),` |

### D. `config.UnmarshalRawConfig`（共 26 处调用，全部真链）

| 位置 | 面函数 | 被喂的入口 | 构造方式 | 是否走真装载链 | 能否测到"嵌套类型"缺陷 | 依据（原文含行号） |
| --- | --- | --- | --- | --- | --- | --- |
| t_smux184.cj:149 | tSmux184() | config.UnmarshalRawConfig | 由真 YAML 文本（`b184(y184Proxies())`，文本含 `smux:` 嵌套块） | 是 | 能（后续 premis 腿证明嵌套值为 OrderedMap 且 `as HashMap` 失败） | `149: let (rc, uerr) = config.UnmarshalRawConfig(b184(y184Proxies()))`<br>`162: let asHM = smuxVal as HashMap<String, Any>`<br>`165: check("smux184.premis.not_hashmap", asOM.isSome() && asHM.isNone(), true)` |
| t_enum159.cj:16 | enum159Err()（被 enum159 各向量复用） | config.UnmarshalRawConfig | 由真 YAML 文本（`enum159Bytes(text)`，`text` 为配置串） | 是 | 能（真链解码，枚举/类型错误可复现） | `15: func enum159Err(text: String): String {`<br>`16:     let (_, err) = config.UnmarshalRawConfig(enum159Bytes(text))` |
| t_config.cj:193,300,333,350,354,363,374,384,399,404,528,571,595,606,618,632,655,999 | tRawConfigDefaults / tRawConfigOverrides / tTunnelDualForm / tParseHosts / tParseDNS / tParseSniffer / tParseAndInit 等 | config.UnmarshalRawConfig | 由真 YAML 文本（`y("...")` 配置串） | 是 | 能（真链；含 tunnels/dns/sniffer/hosts 等嵌套块，保序 OrderedMap） | `193: let (raw, err) = config.UnmarshalRawConfig(y("{}"))`<br>`300: let (raw, err) = config.UnmarshalRawConfig(y(`<br>`363: let (raw1, err1) = config.UnmarshalRawConfig(y("tunnels:\n  - tcp,127.0.0.1:8080,127.0.0.1:80\n"))`<br>`999: let (raw, _) = config.UnmarshalRawConfig(y("mixed-port: 7890\n"))` |
| t_null155.cj:53,79,103,116,122,126 | tNull155() | config.UnmarshalRawConfig | 由真 YAML 文本（`y(null155YamlN1())`/`y("...")`） | 是 | 能（真链；含 `sniffer.sniff`/`hosts`/`dns` 嵌套块） | `53: let (rawN1, errN1) = config.UnmarshalRawConfig(y(null155YamlN1()))`<br>`79: let (rawP, errP) = config.UnmarshalRawConfig(y(null155YamlP()))`<br>`103: let (rawBogus, errBogus) = config.UnmarshalRawConfig(y(` |

### E. `config.Parse`（共 17 处调用，全部真链）

| 位置 | 面函数 | 被喂的入口 | 构造方式 | 是否走真装载链 | 能否测到"嵌套类型"缺陷 | 依据（原文含行号） |
| --- | --- | --- | --- | --- | --- | --- |
| t_smux184.cj:211 | tSmux184() | config.Parse | 由真 YAML 文本（`b184(y184Chain())`，含 `smux:` 嵌套块） | 是 | 能（端到端全链，判据钉 `chain.smux`） | `211: let (cfgOpt, cerr) = config.Parse(b184(y184Chain()))`<br>`225: check("smux184.chain.smux", chainSmux, true)` |
| t_config.cj:1007 | tParseAndInit() | config.Parse | 由真 YAML 文本（`y("mixed-port: 7890\n")`） | 是 | 能（真链全链） | `1007: let (cfgOpt2, errOpt2) = config.Parse(y("mixed-port: 7890\n"))` |
| t_geo158.cj:89,102,111,122,132,142 | tGeo158（各腿） | config.Parse | 由真 YAML 文本（`yc(geo158Cfg(...))`） | 是 | 能（真链全链） | `89: let (_, eA) = config.Parse(yc(geo158Cfg("true",` |
| t_cert156c.cj:54,60,63,68,71,76,79,81 | tCert156C() | config.Parse | 由真 YAML 文本（`yc(cert156Base(...))`） | 是 | 能（真链全链，证书 unset 校验） | `54: let (_, e1) = config.Parse(yc(cert156Base("hysteria2", "")))` |
| t_listener.cj:261 | tListenerDuplicateName() | config.Parse | 由真 YAML 文本（`yaml.toArray()`，`yaml` 为 `listeners:` 配置串） | 是 | 能（真链全链，listeners 嵌套块） | `252: let yaml = "listeners:\n" +`<br>`261: let (cfgOpt, errOpt) = config.Parse(yaml.toArray())` |

### F. `config.ParseRawConfig`（共 1 处调用，真链）

| 位置 | 面函数 | 被喂的入口 | 构造方式 | 是否走真装载链 | 能否测到"嵌套类型"缺陷 | 依据（原文含行号） |
| --- | --- | --- | --- | --- | --- | --- |
| t_config.cj:1000 | tParseAndInit() | config.ParseRawConfig | 由 `UnmarshalRawConfig` 产出（`raw` 来自 999 行） | 是 | 能（真链产出的 RawConfig 再走全链 parse） | `999: let (raw, _) = config.UnmarshalRawConfig(y("mixed-port: 7890\n"))`<br>`1000: let (cfgOpt, errOpt) = config.ParseRawConfig(raw)` |

### G. `structure.UnmarshalInto`（`structure.Decode` 姊妹入口，共 7 处调用）

> 说明：`structure.Decode` 在 `verify/src/*.cj` 内**无调用**，仅注释提及（`t_struct165.cj:3`、`t_null155.cj:9`、`main.cj:369`）。  
> `structure.UnmarshalInto` 直接吃 JSON 文本字面量：不走 YAML 装载链；且 `t_fqn182` 注释明确「JSON 顶层落 `HashMap`」，故其嵌套 `om` 亦非 OrderedMap。

| 位置 | 面函数 | 被喂的入口 | 构造方式 | 是否走真装载链 | 能否测到"嵌套类型"缺陷 | 依据（原文含行号） |
| --- | --- | --- | --- | --- | --- | --- |
| t_fqn182.cj:213,222,232,241,256 | tFqn182 组 C | structure.UnmarshalInto | 内联 JSON 字符串字面量 | 否 | 需人工看（它测 structure 解码器本身；嵌套 `om` 由 JSON 解码落 HashMap，非 OrderedMap——见 251–254 注释） | `213: structure.UnmarshalInto("{\"b\":true,\"s\":\"x\"}", o1)`<br>`256: structure.UnmarshalInto("{\"om\":{\"a\":\"1\",\"b\":\"2\",\"c\":\"3\"}}", o5)` |
| t_gost151c.cj:421,429 | g151Defaults() | structure.UnmarshalInto | 内联 JSON 字符串字面量 | 否 | 需人工看（测 ShadowSocksObfsOption 默认值，不涉代理嵌套装载链） | `421: structure.UnmarshalInto("{\"mode\":\"websocket\"}", o1)`<br>`429: structure.UnmarshalInto(`<br>`430:     "{\"mode\":\"websocket\",\"mux\":false,\"host\":\"h.test\",\"path\":\"/p\"}", o2)` |

---

## 三、附表 H：`config.parseXxx(...)` 低层辅助入口（边界说明 + 明细）

> **为什么单列**：这些函数吃的是**已解码的 typed 结构**（`RawConfig`/`RawTun`/`RawTuicServer`/`DNS`/`General`）、`OrderedMap` 或 `ArrayList<String>`，
> 位于 `UnmarshalRawConfig`/`Parse` **下游**，不再承载「外层代理 map 的嵌套块 → OrderedMap」这条 #36 路径，故不计入主表 N/M/K。
> 但按任务「（或数组/标量）」的口径，它们确属「手工构造数组/结构体喂配置解析入口」，一并列出供核对。

| 位置 | 面函数 | 被喂的入口 | 构造方式 | 是否走真装载链 | 能否测到"嵌套类型"缺陷 | 依据（原文含行号） |
| --- | --- | --- | --- | --- | --- | --- |
| t_config.cj:342 | tRawConfigOverrides() | config.parseGeneral | 手工构造结构体（`DefaultRawConfig()`+改 `Mode`） | 否 | 不能（typed 结构直喂，绕开 YAML 嵌套） | `338: let badParseRaw = config.DefaultRawConfig()`<br>`342:         let _ = config.parseGeneral(badParseRaw)` |
| t_config.cj:412,413,414,415,416 | tParseDNS 向量前 | config.parsePureDNSServer | 内联标量字面量 | 否 | 不能（纯字符串标量） | `412: check("pure system", config.parsePureDNSServer("system"), "system://")` |
| t_config.cj:419,426,431,436,440,445,450,455,460,462,466,470,474,477,483 | tParseDNS 向量 | config.parseNameServer | 内联 `ArrayList<String>` 字面量 | 否 | 不能（字符串数组，非映射块） | `419: let ns1 = config.parseNameServer(ArrayList<String>(["114.114.114.114"]), false, false)` |
| t_config.cj:496,510 | tParseNameServerPolicy() | config.parseNameServerPolicy | 手工 `OrderedMap().Set`（DNS 域名→ns 映射） | 否 | 不能（DNS 策略，非代理嵌套块） | `493: let om = OrderedMap<String, Any>()`<br>`496: let policy = config.parseNameServerPolicy(om, "dns.nameserver-policy", emptyRuleProviders(),` |
| t_config.cj:522 | tParseHosts() | config.parseHosts | 默认 typed 结构（`config.RawConfig()`） | 否 | 不能（typed RawConfig，非 YAML 产物） | `522: let tree1 = config.parseHosts(config.RawConfig())` |
| t_config.cj:529 | tParseHosts() | config.parseHosts | 由 `UnmarshalRawConfig` 产出（`raw2` 来自 528） | 是 | 能（真链产出的 Hosts 映射再 parse；但嵌套类型已在上游定型） | `528: let (raw2, _) = config.UnmarshalRawConfig(y("hosts:\n  'example.com': 1.2.3.4\n"))`<br>`529: let tree2 = config.parseHosts(raw2)` |
| t_config.cj:537,550,562 | tParseHosts() | config.parseHosts | 手工构造结构体（`RawConfig()`+改 `Hosts`） | 否 | 不能（typed 结构直喂） | `535: let raw3 = config.RawConfig()`<br>`536: raw3.Hosts.add("a.com", "b.com")`<br>`537: let tree3 = config.parseHosts(raw3)` |
| t_config.cj:582,598,610,622 | tParseDNS() | config.parseDNS | 由 `UnmarshalRawConfig` 产出（raw/raw2/raw3/raw4） | 是 | 能（真链产出） | `582: let d = config.parseDNS(raw, emptyRuleProviders())` |
| t_config.cj:642,659 | tParseSniffer() | config.parseSniffer | 由 `UnmarshalRawConfig` 产出（`raw.Sniffer`/`raw2.Sniffer`） | 是 | 能（真链产出） | `642: let sc = config.parseSniffer(raw.Sniffer, emptyRuleProviders())` |
| t_config.cj:678,692 | tParseTunAndTuic() | config.parseTun | 手工构造结构体（`config.RawTun()`+改字段；692 为默认 `RawTun()`） | 否 | 不能（typed 结构直喂） | `672: let rawTun = config.RawTun()`<br>`678: config.parseTun(rawTun, dnsCfg, general)` |
| t_config.cj:702 | tParseTunAndTuic() | config.parseTuicServer | 手工构造结构体（`RawTuicServer()`+改字段） | 否 | 不能（typed 结构直喂） | `697: let rawTuic = config.RawTuicServer()`<br>`702: config.parseTuicServer(rawTuic, general3)` |
| t_config.cj:715,723,730,741,757 | tParseRulesVector() | config.parseRules | 内联 `ArrayList<String>` 字面量 | 否 | 不能（字符串数组） | `715: let rules = config.parseRules(ArrayList<String>(["DOMAIN-SUFFIX,google.com,PROXY"]),` |
| t_config.cj:752 | tParseRulesVector() | config.parseSubRules | 手工构造结构体（`RawConfig()`+改 `SubRules`） | 否 | 不能（typed 结构直喂） | `750: let rawSub = config.RawConfig()`<br>`752: let subRules = config.parseSubRules(rawSub, proxies, subRuleProviders)` |
| t_config.cj:763,768 | tParseRulesVector() | config.parseAuthentication | 内联 `ArrayList<String>` 字面量 | 否 | 不能（字符串数组） | `763: let users = config.parseAuthentication(ArrayList<String>(["user:pass", "a:b:c"]))` |
| t_dns.cj:1415,1596 | （resolver/dhcp 全链） | config.parseNameServer | 手工 `ArrayList<String>`（`servers.add(...)`） | 否 | 不能（字符串数组） | `1413: let servers = ArrayList<String>()`<br>`1414: servers.add("tls://127.0.0.1:${dotPort6}#skip-cert-verify=true")`<br>`1415: let nss = config.parseNameServer(servers, false, false)` |
| t_null155.cj:88,108 | tNull155() | config.parseSniffer | 由 `UnmarshalRawConfig` 产出（`rawP.Sniffer`/`rawBogus.Sniffer`） | 是 | 能（真链产出） | `88: let scP = config.parseSniffer(rawP.Sniffer, emptyRuleProviders())`<br>`108: let _ = config.parseSniffer(rawBogus.Sniffer, emptyRuleProviders())` |

> 附表 H 中「由 `UnmarshalRawConfig` 产出」的腿（t_config:529,582,598,610,622,642,659；t_null155:88,108）本质仍是真链产物，
> 但嵌套类型在上游已定型，下游 parse 不改变；其余为手工 typed 结构 / 字符串数组。

---

## 四、汇总计数

### 4.1 主表（七类原语装载入口，共 146 处调用）
| 归类 | 条数 | 说明 |
| --- | --- | --- |
| **走真链** | **46** | D `UnmarshalRawConfig` 26 + E `config.Parse` 17 + F `ParseRawConfig` 1 + `ParseProxy`(t_smux184:132) 1 + `ParseProxyProvider`(t_smux184:138) 1 |
| **部分** | **1** | `t_null155.cj:62`（`ParseProxy` 入参为 `UnmarshalRawConfig` 的外层 map，但该用例无嵌套块） |
| **手工** | **99** | A `ParseProxy` 手工 70 + B `ParseProxyProvider` 手工 7 + C `ParseProxyGroup` 手工 15 + G `structure.UnmarshalInto` 内联字面量 7 |
| **无法判定** | **0** | 主表所有行均可现场核对（文件:行号+原文） |

即：**走真链 46 条 / 手工 99 条 / 无法判定 0 条（另 1 条部分真链）**，合计 146。

### 4.2 高危面：「手工且喂的是带嵌套块的入口」
共 **23 处**调用，分布在 **12 个文件**（这些用例明明在测嵌套块，却用 `HashMap().add` 造嵌套值，`as HashMap` 恒成功 ⇒ 测不到 #36 这类缺陷）：

| 文件 | 行号（调用点） | 嵌套块 |
| --- | --- | --- |
| t_vmess.cj | 775,789,805,818 | `grpc-opts`、`smux` |
| t_vless.cj | 690 | `grpc-opts` |
| t_trojan.cj | 512,535,551 | `grpc-opts`、`ss-opts` |
| t_snell.cj | 485,499 | `obfs-opts` |
| t_obfs.cj | 159 | `plugin-opts` |
| t_gost154b.cj | 411 | `ws-opts`→`headers` |
| t_gost151c.cj | 449,464 | `plugin-opts` |
| t_upstream148.cj | 261,277 | `smux`、`brutal-opts` |
| t_stls.cj | 337 | `plugin-opts` |
| t_ws.cj | 390,528 | `plugin-opts` |
| t_ws154d.cj | 872 | `ws-opts`→`headers` |
| t_provider.cj | 357,376,412 | `health-check`、`override`→`override-expr`（provider 侧 #36） |

> 佐证：#36 的病灶文件 `t_smux184.cj` 顶部注释原话即点名——`10: 既有面（t_vmess.cj:788-831、t_proxies166.cj:256、t_provider.cj 的 override-expr 腿）都是手工构造` / `11: HashMap 再喂 ParseProxy/ParseProxyProvider，天然绕开这条路径`。

### 4.3 附表 H（低层 `config.parseXxx`，独立计数，不计入主表）
- 共约 40 个调用点：其中「由 `UnmarshalRawConfig` 产出」的真链腿 9 处（t_config:529,582,598,610,622,642,659；t_null155:88,108），
  其余为**手工 typed 结构 / 字符串数组 / OrderedMap 字面量**（如 t_config:342,412–483,496,510,522,537,550,562,678,692,702,715–768；t_dns:1415,1596）。
- 这些入口不吃「代理嵌套映射块」，故对 #36 的嵌套类型缺陷**均不能**（或「需人工看」）；列此仅为满足「数组/标量」口径的完整性。

---

## 五、核对提示
- 主表 72 处 `adapter.ParseProxy` 的行号即 `adapter.ParseProxy(` 所在行；同一 `adpProxyMap([...])` 多行实参的收尾在相邻数行，可按「位置」列行号 + 依据列片段现场定位。
- 判定为「能测到嵌套类型」的依据统一为：入参经 `config.UnmarshalRawConfig`/`config.Parse` 保序解码，嵌套块为 `OrderedMap`（最直接的实证见 `t_smux184.cj:162-165` 的 `asHM.isNone()` / `asOM.isSome()` 断言）。
- 附表 H 中标注「需人工看」者已给出卡点（typed 结构/字符串数组，或未逐行核实 raw 来源），未以猜测填结论。
