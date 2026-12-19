# #36 归因：proxy 级 `smux:` 块不产生 SingMux 包装 —— 根因是 YAML 保序产出的嵌套类型

结论先说：**不是 smux 实现坏了，是 `adapter/parser.cj` 那一处手工类型转换在真配置路径上必然失败，
且失败被写成静默跳过**。改动与覆盖面归批 181，本件只落根因链与处置口径。

## 一、根因链（逐环实测/实读，2026-12-19）

1. 配置解析用**保序**模式：`src/config/rawconfig.cj:712` 调 `yaml.UnmarshalOrderedWithPos(text)`，
   而 `src/common/yaml/yaml.cj:11-16` 写明「保序解析：**所有映射**产出 `OrderedMap<String, Any>`」。
   工厂在 `src/common/utils/anymap.cj:11-17`（`NewAnyMap(ordered=true)` ⇒ OrderedMap）。
2. `RawConfig.Proxy` 是 `ArrayList<HashMap<String, Any>>`（`rawconfig.cj:533`）。解码到这一层时，
   `structure.cj:649-694 decodeMapValue()` 会先 `toHashMap(data)` **规范外层**，
   然后走 `vName == "Any"` 分支把值 **逐条原样搬过去**（`typed.add(k, v)`）⇒
   **外层是 HashMap，嵌套的 `smux:` 值仍是 OrderedMap**。不做递归转换是刻意的（保序语义 + 装载期开销）。
3. 于是 `src/adapter/parser.cj:321-342` 这段：

   ```cj
   let smuxRaw = mapping.get("smux")
   if (smuxRaw.isSome()) {
       match (smuxRaw.getOrThrow() as HashMap<String, Any>) {   // ← 真配置下恒 None
           case Some(mm) => decoder.Decode(mm, sopt) … if (sopt.Enabled) { NewSingMux(…) }
           case None     => ()                                   // ← 静默跳过，无报错
       }
   }
   ```

   `as HashMap<String, Any>` 对 OrderedMap 取不到值 ⇒ 走 `case None => ()` ⇒ **既不包装也不报错**，
   面板上 `smux/udp/uot` 全 false。这正是 #36 观察到的形状（Go 侧 `adapter/parser.go:234`
   是 `mapping["smux"].(map[string]any)`，Go 的 yaml.v3 只产出一种 map，所以不会错）。
4. 为什么**别的块**都正常：`reality-opts` / `ws-opts` / `grpc-opts` / `h2-opts` 等都是
   `decoder.Decode(mapping, option)` 一次解到底，而 `Decode(src: Any, …)` 内部就调
   `toHashMap(src)`（`structure.cj:304-307`）——**它本来就吃 OrderedMap**。
   全仓只有两处绕开解码器直接 `as HashMap<String, Any>` 读配置派生的嵌套 map（见 §二）。

## 二、同族的第二处（同一根因，症状相反）

`src/adapter/provider/parser.cj:79-85`：

```cj
let ovRaw = mapping.get("override")
if (ovRaw.isSome() && ovRaw.getOrThrow() is HashMap<String, Any>) {   // ← YAML 路径恒 false
    let ov = (ovRaw.getOrThrow() as HashMap<String, Any>).getOrThrow()
    if (ov.contains("override-expr")) { throw UnsupportedException("override-expr not supported …") }
}
```

这里的意图写在注释上：「[-] expr 引擎未移植，**静默丢弃用户配置不可接受**」。
但真配置（YAML 保序）下这条前置拦截**从不触发** ⇒ `override-expr` 被静默丢弃，
恰好是它想防的那件事。⇒ #36 实际是**两条**缺口，第二条此前没入账。

不受影响的：`src/adapter/provider/provider.cj:659-671`、`src/rules/provider/provider.cj:425-453`
读的是**非保序**解析的产物（`provider.cj:658` / `rules/provider.cj:424,449` 调的是 `yaml.Unmarshal`，
不是 `UnmarshalOrderedWithPos`；`provider.cj:687` 的失败回退 `convert.ConvertsV2Ray` 才走 JSON）。
无序路径的顶层与嵌套都落 `HashMap<String, Any>`（`common/json/json.cj:121` 同理）⇒ 转换成立，不是同族。
**但这是一条前瞻账**：这 8 处之所以有牙，全靠"provider 文件解析不保序"这个前提；哪天为了保订阅顺序把
`provider.cj:658` 换成保序装载，它们立刻变成与 §一 完全同形的缺口，且同样是**静默跳过**。

## 三、处置（批 181，改动面很小但有前置）

1. `adapter/parser.cj`：删掉手工 cast，直接按 AnyMap 判定后交给解码器 ——
   `if (smuxRaw.isSome() && utils.IsAnyMap(smuxRaw.getOrThrow()))` + `decoder.Decode(smuxRaw.getOrThrow(), sopt)`
   （`Decode` 已接 `Any` 并内部 `toHashMap`，**不需要新增 helper**，也不动 `SingMuxOption` 的 `@Tag`）。
2. `adapter/provider/parser.cj`：`is HashMap<String, Any>` → `utils.IsAnyMap`，
   `ov.contains(...)` → `utils.AnyMapContains(...)`。
3. **覆盖面必须走真路径**：现有面（`verify/src/t_vmess*.cj:788-831`、`t_proxies166.cj:256`）
   是用 `adpProxyMap()` **手工构造** `HashMap<String, Any>` 再调 `ParseProxy` ⇒ 天然绕开了 §一 第 2 环，
   这就是 #36 从批 101 活到今天的原因。新面要写成
   「YAML 文本 → `yaml.UnmarshalOrderedWithPos` → 解码进 `RawConfig` → `ParseProxy(rc.Proxy[i])`」
   全链，断言 `ProxyInfo().SMUX == true` 且 `Type()` 仍是内层类型；provider 那条断言 `override-expr` **抛错**。
4. 反向对照（坑 489）：把第 1 步的判定改回 `as HashMap<String, Any>` ⇒ 新面必红。
   这条 NC 是必须的——否则"绿"只证明手工 map 能用。
5. 依赖关系：**#142 的 singmux 性能腿排在这之后**。批 178 性能栏那句「smux 侧改直调在 gperf 四腿上
   测不到」的根因就是本件——配置根本进不了 SingMux 包装器，magic addr 自然一次都不触发。
   修完 #36，客户端配置里 `smux: {enabled: true}` 即是腿的入口，不必再手写 mux 客户端；
   补腿属"换尺子"，须与新的 `perf.baseline.json` / `perf.noise.json` 同批落（坑 549），别在批中途加。

## 四、风险与边界

- 红线①：`ParseProxy` 是**装载期**路径（每代理一次），不在每连接热路径上 ⇒ 本改动不影响数据面单价；
  性能栏只需沿用"整套栈端到端不退化"的既有旁证。
- 不改 `isEmptyValue` / `omitempty` 白名单，与 #141（40 处不改）无交集。
- 全量基线：批 179 起 15526/轮，新增面后按 §三 第 3 条的条数 +N 同步 `WANT_FULL` 与 `AGENTS.md`。
