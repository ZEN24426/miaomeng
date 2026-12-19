#141 对齐工单：40 处 `omitempty` 永不生效 —— 分诊与处置口径

## 一、尺子（为什么"永不生效"）

`src/common/json/marshal.cj:529-581` 的 `isEmptyValue` 是**白名单**：落不到任何一条 `if` 就 `return false`
⇒ 该字段的键**永远照写**，`omitempty` 是装饰而非判据（坑 570）。白名单（按 qn 逐字比较）：

```
String / Bool / Int64 Int32 Int16 Int8 / UInt64 UInt32 UInt16 UInt8 / Float64 Float32
mihomo.common.json.JsonNull
前缀 std.collection.ArrayList< / std.collection.HashSet< / std.collection.HashMap<
前缀 mihomo.common.structure.OptVal<
```

扫描件：`tools/refactor-gate/gate/omitempty_scan.py`（只读，不改任何件）
读数件：`tools/refactor-gate/records/OMITEMPTY-141.tsv`（447 行 = 407 EFFECTIVE + 40 NEVER_EFFECTIVE，
字段=file/line/field/type/verdict）—— 跟着工单一起入仓，因为 out/ 下的原件不在快照的日志窗口里，
外用工单会指到一个不存在的文件（坑 561 同族：结论可核，前提是读数件也入库）。

⚠ 两个把统计做歪的坑（都实测踩过，写进坑 579）：
① tag 在**上一行**，必须按"tag 行 + 首个字段行"配对，整文件 grep 会把 struct 级 tag 与注释字面量算进去；
② 声明处写**简单名**（`ArrayList<Int64>`），`isEmptyValue` 比的是**全限定名前缀**
   （`std.collection.ArrayList<`）⇒ 首跑 447 站点误报 99 处永不生效，补映射后归位到 40
   （差额 59 = ArrayList 30 + OptVal 16 + HashMap 13）。

## 二、分诊（Go oracle 侧同名字段的实际形态）

对 `/home/zen/MiaoMeng/mihomo-new` 逐条比对（按字段名大小写不敏感匹配，含 `WsOpts→WSOpts`、
`H2Opts→HTTP2Opts` 两处命名差异）：

| 类别 | 处数 | 含义 | 结论 |
|---|---|---|---|
| Go 侧是**值类型** struct/map | **36** | Go 的 `encoding/json` 对值类型 struct 的 `omitempty` 同样永不生效 | **同形装饰，不是对齐缺口** ⇒ 不改 |
| Go 侧存在**指针**形态 | **4** | oracle 确有 `*RealityOptions` / `*map[string]string` 的 nil-即-省略写法 | 曾列真候选；**§三 出口核验后一并归入不改** |

四处指针形态的现场（⚠ 它们**不在顶层 Option 上**，挂在嵌套结构体里，且 tag 是 `proxy:` 不是 `json:`）：

```
mihomo-new/adapter/outbound/vless.go:118  DownloadSettings *XHTTPDownloadSettings `proxy:"download-settings,omitempty"`
                              vless.go:134  Headers       *map[string]string  `proxy:"headers,omitempty"`
                              vless.go:145  RealityOpts   *RealityOptions   `proxy:"reality-opts,omitempty"`
                              trojan.go:64 / vless.go:77 / vmess.go:75  同名字段是**值**形态
```

⇒ 「同名同形」不等于「同一个出口」：指针那一份属于 `XHTTPDownloadSettings`（xhttp 下载参数），
值那一份才是顶层 `VlessOption`。我方四处对应的是**顶层 Option**（值形态，与 oracle 的顶层一致）。

## 三、出口核验（2026-12-19 已证）：这 40 处的 tag 只服务**解码入口**，没有任何反射序列化路径

⚠ 本节首记写着「`proxy:` 是配置导出用」——**错了**。`proxy:` 在 oracle 里是**解码器**的 tag 名：

```
mihomo-new/adapter/parser.go:11-12   decoder := structure.NewDecoder(structure.Option{TagName: "proxy", …})
mihomo-new/common/structure/structure.go:497-532   omitempty 只在"映射里有键、结构体无对应字段"时
                                                   决定要不要报 unused-key ⇒ 纯解码语义，与编码无关
```

我方同构：`@Tag` 是 `adapter/parser.cj` 那套 `decoder.Decode(mapping, option)` 的键名映射，
四处站点的 tag 原文与引用面（逐条实测）：

```
src/adapter/outbound/http.cj:225-226    @Tag["headers,omitempty"]     Headers     Option<HashMap<String,String>> = None
src/adapter/outbound/trojan.cj:411-412  @Tag["reality-opts,omitempty"] RealityOpts RealityOptions = RealityOptions()
src/adapter/outbound/vless.cj:518-519   同上
src/adapter/outbound/vmess.cj:414-415   同上
src/adapter/parser.cj:148/174/187/200   VmessOption()/VlessOption()/HttpOption()/TrojanOption() 后紧跟 decoder.Decode(…)
```

⇒ 除 parser（解码方向）外全仓无其它引用点（按类名 grep；`listener/inbound/*.cj` 里的同名
`TrojanOption`/`VlessOption` 是**入站配置类**，与这四条无关，别混）。四个 outbound 文件内
`MarshalJSON|WriteMapping|ConfigString` 命中数 = **0**。

面板与 `/configs` 两条出口都是手工拼键，不吃反射 tag：

```
src/hub/route/proxies.cj:73 → src/adapter/adapter.cj:134 WriteJSONInto（逐键 m.Put，无 reality-opts/headers）
src/adapter/outbound/base.cj:146-149 WriteMapping → 只写 "type"、"id"
src/hub/route/configs.cj:122-126 getConfigs → 手工 HashMap（不含 proxies）
oracle 侧 adapter/outbound/base.go:128 MarshalJSON 亦手写 map[string]string{type,id}，
        vless/trojan/vmess/http.go 内没有 MarshalJSON
```

⇒ 结论：这 4 处「多写一个空对象键」**不可被外部观察**（既不在面板反射路径上，本仓也没有配置导出通道；
oracle 的 `proxy:` 通道同样只解码）。40 处**全部不改**，#141 到此定案。

## 四、将来若真要扩 `isEmptyValue`，前置三件（红线① + 坑 489；**本工单不触发**）

1. `verify/src/t_fqn182.cj` 的 **B6 读数**现锁的是"类字段挂 `omitempty` 永不省略"这一**现行为**
   （`omitempty 不生效` 那句断言，`step182.sh` 的前置专门点名它，删了会 ABORT）⇒ 对齐 = 翻 B6，
   必须先改面再改产，且新读数要有 NC 臂拔断（改坏 `isEmptyValue` 必红），否则绿是没牙的绿；
2. **G12 面板对拍基线**要重定：键多一个少一个会动 diff，旧基线不能再当"不退化"的参照；
3. `isEmptyValue` 在 marshal **热路径**上（每个字段调一次）⇒ 扩白名单等于给每字段加一次比较，
   须与新基线同批出 A/B 单价（gperf 腿），不能只凭"逻辑上很轻"记账。

## 五、判定（2026-12-19 定案）

- **40 处不成立为 40 个缺陷，本工单零改动关闭**：36 处与 Go 同形（值类型 struct/map，两侧 `omitempty`
  都永不生效）；余 4 处经 §三 出口核验后同样不改——它们的 tag 只在**解码**方向被消费，
  面板与 `/configs` 都是手工拼键，多写的空键不可被外部观察。
- 留下的可复用口径（写进坑 584）：**分诊 `omitempty` 这类 tag，判据是"谁读它"，不是"谁写它"**。
  先看 tag 名属于哪个通道（`proxy:`=解码器、`json:`=编码），再顺着结构体名 grep 全仓引用，
  落在 `Decode(...)` 上的装饰与面板 diff 无关；同一语义在 oracle 里值/指针两种写法并存时，
  要认清"我们对应的是哪一个结构体"，不是"有没有同名指针"。
- 读数件 `OMITEMPTY-141.tsv` 已随工单入仓，且尺子可复跑：`gate/omitempty_scan.py` 重跑 **447 行逐字复现**
  （先前一次"相同"是拿旧 `out/` 件比现成件，不算复现——真跑要先把 `out/omitempty141.tsv` 属主交回 zen，
  root 留件会让 zen 侧 `open(...,'w')` PermissionError，坑 541 同族）。
- 本工单**不属于批 180**（批 180 是 #70 的六臂反向对照，src 零改）；此处只落分诊件、出口核验与前置口径。
