# #155 定标：`yaml.Marshal` 不认 OrderedMap —— 带嵌套块的 proxy-provider payload 让整份配置加载失败

发现于批 183 票 2（码道并行台架）。原件：`cjtmp/gate/out/realnest185.red.log`（定稿红带，未修态）、
`realnest185.smoke.1/2/3.log`（修后三轮 `pass=39 fail=0`）、`realnest185.red.v1.log`（首版作废，见 §四.1）、
`nc186.log`（五臂反向对照）。面 `verify/src/t_realnest185.cj`（39 条），修复 `src/common/yaml/yaml.cj`（+51/−1）。

## 一、缺陷定性与真链出处（五步，逐条对回原文）

1. **保序解析**：`config.UnmarshalRawConfig` 走 `yaml.UnmarshalOrderedWithPos` ⇒ 配置里**所有映射都是
   `OrderedMap<String,Any>`**，包括 `proxy-providers.<name>.payload` 的每个元素与其嵌套块。
2. **structure 只规范外层**：`ParseProxyProvider` 的解码把 `payload` 按 **typed 目标**
   `ArrayList<HashMap<String, Any>>` 处理——`common/structure/structure.cj:722`（toHashMap）把**元素**转成
   HashMap，`:667-671` 对 `Any` 值的 map"原样搬"（`:669-671` 的 `typed.add(k, v)` 不做二次规范）
   ⇒ **元素之内的值仍是 OrderedMap**。
3. **provider 把结构体交回 Marshal**：`adapter/provider/provider.cj:319`（file 型，`payload.size > 0` 才走）
   与 `:432`（inline 型，无条件）调用 `yaml.Marshal(schema)`。
4. **Marshal 的分派只认两种形状**：`appendMapValue`（`common/yaml/yaml.cj:1851`）原本只有
   `HashMap<String,Any>` 与 `ArrayList<Any>` 两条腿，其余全落 `scalarText`（:1993）
   ⇒ `throw IllegalArgumentException("yaml marshal: unsupported type")`（:2015）。
5. **后果不是"这一个 provider 降级"而是整份配置坏**：`config.Parse` 把它包成
   `parse proxy provider n185-pinl error: yaml marshal: unsupported type`（红带原文见
   `out/realnest185.red.log` 的 `chain.parse` 续行）⇒ 用户只是给 provider payload 的某块写了嵌套结构，
   程序直接起不来。

这是 **#36（批 181）同根缺口的第三个出口**：前两处是硬 `as HashMap` 恒 `None` 的**静默跳过**，
这里是硬 `is` 分派后的**显式抛**。既有 provider 面（`t_provider.cj` 等）一律手工构造 `HashMap` 喂进去，
从没让 OrderedMap 进到 Marshal 门口 ⇒ 覆盖缺口本身，而不是产品新退化。

## 二、修复口径与零回归论证

| 落点 | 位置 | 形状 |
| --- | --- | --- |
| import 追加 `AnyMapLen` | yaml.cj:5 | 与既有 `NewAnyMap/AnyMapSet/AnyMapContains/AnyMapPairs/IsAnyMap` 同括号 |
| Marshal 顶层腿 | :42–49（HashMap 分支后、ArrayList 分支前） | 空 → `"{}\n"`；否则 `marshalAnyMap(v, 0, sb)` |
| appendMapValue 嵌套腿 | :1862–1869 | 空 → `": {}\n"`；否则 `":\n"` + `marshalAnyMap(v, indent + 2, sb)` |
| 两个私有辅助 | :1908 `marshalAnyMap` / :1916 `marshalAnyMapInline` | 逐字照抄 `marshalMap`/`marshalMapInline`，只把 `sortKeys` 换成 `AnyMapPairs` 的插入序 |
| appendSeqEntry 内联腿 | :1940–1947 | 空 → `" {}\n"`；否则 `" "` + `marshalAnyMapInline(e, indent + 2, sb)` |

**为什么插入序而不是字典序**：这类映射是保序解析的产物，重序列化丢序即语义漂移
（与本仓 `AnyMapPairs` 的既有约定一致）。对照臂 D 就是把这条改判成 `sortKeys`，实测红 4 条（§五）。

零回归三条：

1. **HashMap 腿一行未动** ⇒ `sortKeys`（:1972）的字典序输出（对齐上游 yaml.v3 对无序 map 的排序）逐字保留；
   判据 `realnest185.marshal.hashmap_sorted` 在**未修态与修后都绿**，就是这条账的机器证据。
2. **新腿只在 `IsAnyMap` 为真时进入**，且该惯用法在 yaml.cj 内早有先例（:1027 的 `if (IsAnyMap(src)) {`），
   不引入新 API、不改任何既有分支的判定顺序。
3. **兜底 throw 未放宽**（:2015 原样）⇒ 不支持的类型仍然抛。`marshal.unsup_top` / `marshal.unsup_nested`
   双向绿（未修绿、修后也绿）证明"放开 OrderedMap ≠ 顺手吞下一切"；这条是臂 E 的靶子。

**红线①（数据面性能）不涉及**：`yaml.Marshal` 在**产品 `src/` 内**只有 provider.cj:319/432 两个调用点，都在控制面
⇒ 本批不跑 G4/G5/G6 性能腿，不是遗漏。（另有调用在 verify 面 `t_realnest185.cj:75` 的异常安全壳 `m185` 里，
属测试层不构成数据面性能项——CA-T4 审计把原措辞"全仓只有两处"判为不实，此处按范围改写。）

## 三、39 条判据分组

| 组 | 条数 | 断言的事 | 没牙会怎样 |
| --- | --- | --- | --- |
| `marshal.*` | 15 | 公开 API 单元层：顶层/嵌套/seq 三条 OrderedMap 腿的键序、空集合、引号、内联形状；`twin_*` 两组孪生对照（同一形状分别喂 HashMap 与 OrderedMap，钉"除序以外全同"）；`roundtrip` 走 Marshal→Unmarshal；`unsup_*` 两条钉兜底仍抛；`hashmap_sorted` 钉旧腿不动 | 只测"能出文本"就会放过丢序（臂 D）、放过 seq 腿缺失（臂 C）、放过把一切装箱 to-string 的假修复（臂 E） |
| `rawconfig.*` | 2 | `UnmarshalRawConfig` 对端到端配置与空 payload 配置都成功 | 解析层先坏，后面的红会被误读成 Marshal 的账 |
| `premis.*` | 7 | 真链前提：payload 键在位、元素数=2、**元素本身 `IsAnyMap` 且 `as OrderedMap` 有值而 `as HashMap` 无值**、`smux` 嵌套块同样是 OrderedMap | 若形态变了（例如哪天 structure 连值也规范成 HashMap），本面全部红成"没牙"——前提断言让它先红在 premiss 上（坑 608 口径） |
| `provider.*` | 12 | inline / file / flat / empty 四组各 3 条：构造不抛、代理计数、smux 字段穿过后再解析可见 | 只测单元层就测不到"整份配置加载失败"的真实后果；empty 组专门钉"抛的文案是 `file doesn't have any proxy` 而不是 marshal 错" |
| `chain.*` | 3 | `config.Parse` 端到端通过 + 代理数 + smux 可见 | 前四组全绿也可能整链坏 |
| 合计 | **39** | 绿路径 pass 读数须恰等 39（坑 537），早退分支的 `Stats.fail.fetchAdd` 随组递减（23 / 22） | |

> **注（并行台票 9 回读后加，勿把这两件事混说）**：`pass=39 fail=0` 只证"台面跑通、无崩溃、无 early-return"，
> **一条无牙判据照样计入 39** ⇒ 它**证明不了**"39 条都有牙"。本面真正对 #155 有牙的是
> `marshal.*` 的序/形状腿、`provider.inline_smux`、`chain.*`（详见下 §九）；`provider.file_*`/`flat_*` 是
> **零回归位**（输入里本无 OrderedMap，未修态即绿），`premis.*`/`rawconfig.*` 是**前提/前置门**（不调 Marshal）。

## 四、定稿红带（未修态）与三处改判

主工程 + verify 双重建后跑 `VERIFY_ONLY=185A`：**`pass=21 fail=18`（=39 ✓）**，
18 条点名（`out/realnest185.red.log` 逐字）：

- `chain.parse`、`chain.count`、`chain.smux`（3）
- `provider.inline_noerr`、`provider.inline_count`、`provider.inline_smux`（3）
- `marshal.order`、`marshal.empty_top`、`marshal.nested_order`、`marshal.nested_empty`、
  `marshal.seq_onekey`、`marshal.seq_empty`、`marshal.seq_inline`、`marshal.three`、
  `marshal.twin_scalar`、`marshal.twin_quote`、`marshal.quote_has`、`marshal.roundtrip`（12）

零回归三腿 `marshal.hashmap_sorted` / `marshal.unsup_top` / `marshal.unsup_nested` 未修态即绿。
前提 diag 逐字：`elem_om=true elem_hm_none=true nested_present=true nested_om=true nested_hm_none=true`。

1. **首版作废（`realnest185.red.v1.log`）**：Marshal 腿直调 ⇒ 第一条判据把 verify 进程带崩，
   没有 `pass=/fail=`、没有 `RESULT:`（坑 536 的"零读数"形态）。改判据**红必须是逐条红而不是整轮 abort**：
   全部走异常安全壳 `m185`（`try { Marshal } catch { "THREW:${msg}" }`），`unsup_*` 的期望改成哨兵文本，
   `roundtrip` 加哨兵门（未修态不再进 Unmarshal，免二次抛）。
2. **`provider.empty_noerr` 是错判据**：空 payload 的 provider 上游同形即抛
   （`provider.cj:710`，既有口径见 `t_provider.cj:238`），不是"不该抛"。改判为
   `provider.empty_throws=true` + `empty_msg="file doesn't have any proxy"` + `empty_count=0`，
   并把该 provider 拆到只含它自己的 `y185CfgEmpty()`——留在端到端配置里会让 `config.Parse` 必坏、
   chain 三腿假红。
3. **`quote_has` 期望写错**：`quoteStr`（:2060）只在含 `\n`/`\t`/`\r`/`"`/`\` 时才用双引号，
   `x: y` 走单引号 ⇒ 改判 `contains("'x: y'")`。
4. **头注推断被红带推翻两处**（记此以免照抄旧推断）：① `premiss.*` 不调 Marshal，未修态也绿（原写"必红"）；
   ② 面内 :344 的注释"载荷元素本身就是 OrderedMap ⇒ 顶层/seq 腿在真链上同样可达"只对**未经 structure 的
   raw 形态**成立；`chain` 走的是 typed 目标，元素已被规范成 HashMap ⇒ 真链可达腿只有 `appendMapValue`
   的嵌套腿（可达性边界见 §六，该注释已随本件订正）。

修后：`VERIFY_ONLY=185A` 连 3 轮 `pass=39 fail=0 RESULT: PASS`（`realnest185.smoke.1/2/3.log`）。

## 五、NC-186 五臂反向对照（坑 489：绿必须带牙）

注入件 `gate/inj186.py`（锚点命中数≠1 即 `exit 2`，不许"静默注不上却回 0"），
驱动 `gate/nc186.sh`：每臂注入后**先重建主工程再重建 verify**（否则链旧 `.a` 读的是上一臂，坑 469/536），
每臂 3 趟且红集合三趟一致且**恰等于**点名集（红多红少都算不符，坑 558）。

| 臂 | 拔掉的形状 | 期望红集合（逐字照抄 `nc186.sh` 的 `arm_set`） | 实跑 |
| --- | --- | --- | --- |
| A | `Marshal` 顶层 `IsAnyMap(v)` 分支 | `realnest185.marshal.empty_top`、`.order`、`.twin_quote`、`.twin_scalar`（4） | 实跑=期望（4 条，三趟一致，`out/nc186.log:55`） |
| B | `appendMapValue` 的 `IsAnyMap(v)` 分支 | `realnest185.chain.count`、`.parse`、`.smux`、`realnest185.marshal.nested_empty`、`.nested_order`、`.quote_has`、`.roundtrip`、`.three`、`realnest185.provider.inline_count`、`.inline_noerr`、`.inline_smux`（11） | 实跑=期望（11 条，三趟一致，`out/nc186.log:97`） |
| C | `appendSeqEntry` 的 `IsAnyMap(e)` 分支 | `realnest185.marshal.roundtrip`、`.seq_empty`、`.seq_inline`、`.seq_onekey`、`.three`（5） | 实跑=期望（5 条，三趟一致，`out/nc186.log:139`） |
| D | AnyMap 两腿改走字典序 | `realnest185.marshal.nested_order`、`.order`、`.seq_inline`、`.three`（4） | 实跑=期望（4 条，三趟一致，`out/nc186.log:181`） |
| E | `scalarText` 兜底不抛 | `realnest185.marshal.unsup_nested`、`.unsup_top`（2） | 实跑=期望（2 条，三趟一致，`out/nc186.log:214`） |

期望集合是**逐条读 39 判据推导**出来的断言，不是某次实跑的集合（坑 611）：`twin_*` 的 OrderedMap 侧在顶层
⇒ 随 A 而不随 B；`roundtrip` 的 `rootD` 同时含嵌套 map 腿与 `ArrayList→OrderedMap` 腿 ⇒ B 与 C 都能让它红；
`unsup_nested` 的载荷是 `HashMap{k: N185Opaque}`，删掉 B 腿照样落兜底 ⇒ 只有 E 能让它红。

五臂**推导值与实跑逐字相同**（含 D 臂——它首跑因注入件语法 BUILD-FAIL 从未实测，本轮修好注入件后
实跑仍是那 4 条）。判定行 `NC186: OK 五臂红集合各自命中，基线与还原后均 pass=39/fail=0`（`out/nc186.log` 末行），
每臂之后都过了"备份逐字节 cmp + `git diff` 内容哈希 == 开工钉值"的双尺还原自证（坑 588）。

五臂红集合**互不完全覆盖**（各臂都有别的臂碰不到的红：A 独占 twin_*、C 独占 seq_onekey/seq_empty、
D 独占"插入序≠字典序"的语义、E 独占 unsup_*）⇒ 四段分支 + 兜底一段都不能少。
**只做 B（最容易想到的一段）会漏掉 A/C 两段真分支、D 的顺序语义与 E 的"别顺手吞下一切"。**


## 六、真链可达性边界（哪些是单元层覆盖，写清别混）

- **真链可达**：`appendMapValue` 的嵌套腿。typed `Payload` 之后仍是 OrderedMap 的只有"元素之内的值"，
  红带的 `provider.inline_*` + `chain.*` 6 条就是它。
- **真链不可达、单元层可达**：`Marshal` 顶层（两个调用点的 `schema` 顶层都是 `HashMap<String, Any>`，
  provider.cj:317/430 建、:319/432 才调 Marshal）与
  `appendSeqEntry`（payload 元素被规范成 HashMap，seq 里不会出现 OrderedMap）。
  修它们不是凑数：`yaml.Marshal` 是 **公开 API**，provider 之外随时有人拿保序解析的产物直接调；
  两条腿分别由臂 A 与臂 C 独占证明"在树且被判"。
- 覆盖层级不同的代价是**读数的解释口径不同**：A/C 的红只在单元层出现，不能拿去说"用户会撞到"。

## 七、落地件与本批尺子

- 面 `verify/src/t_realnest185.cj`（39 条）+ `verify/src/main.cj`（`VERIFY_ONLY=185A` 分支 + 全量面表挂 `tRealNest185()`）。
- 修复 `src/common/yaml/yaml.cj`（+51/−1）。
- 台架 `gate/inj186.py`、`gate/nc186.sh`（判定行 `NC186: OK|FAIL` 自落 `out/nc186.log`）。
- **本批是"动 src"形状 ⇒ 还原自证的尺子必须换**（坑 588 / 坑 529）：不能用"对 HEAD 零差异"，
  那会把合法的 +51/−1 修复当成注入态残留。`nc186.sh` 用双尺：
  ① 与开工备份 `out/src186.bak/yaml.cj` 逐字节 `cmp`；
  ② `git diff -- src/common/yaml/yaml.cj` 的**内容哈希**（`out/nc186.pinned`，本轮 `c53749312a431a4e`）
  与开工钉值相等——git 侧走对象库，不经过台架的 `cp`，两尺互相独立。
- 计数：批 182 全量实测 `pass=15558`×3（`out/g0.log`），本批 +39 ⇒ `WANT_FULL=15597`。
- **出货链其余三条腿（本件初稿只写了 inj/nc，收盘后补齐）**：`gate/step186.sh`（判定行带本轮 `rid`，
  写 `out/step186.rid`）、`gate/close186.sh`（双尺 + 面锚点 + `out/tree186.manifest` **20 条** + 工件起点自证）、
  `gate/art186.sh`（core/cli 漂离旧值 + `SHA256SUMS` 恰 4 行硬断言 + 包体台账）。四条判定行原文见
  `out/{nc186,step186,close186,art186}.log`，台账摘录见 `artifacts/beta1/BUILDINFO` 的"批 183 closeout"段。

## 八、未证 / 不确定（不当结论用）

- 未测 `yaml.Marshal` 在**大 payload**（数千键）下的单价变化：新腿把 `sortKeys` 换成 `AnyMapPairs` 直读，
  理论上更省，但没跑数值腿（本批不做性能账，见 §二 红线①）。
- 未穷举 structure 对其它 typed 目标（`ArrayList<ArrayList<...>>`、`[N]` 数组）的规范化边界——
  本面只钉住 provider payload 这一条真链，其它调用者若换形态，前提断言 `premis.*` 会先红。
- `marshal.roundtrip` 只证"再解析回来的键序与 smux 值"，不证全部字段往返等价（上游 yaml.v3 本身也不是逐字节往返）。

## 九、牙齿账与批 184 补牙输入（并行台票 9 / 票 10 回读，2026-12-20 00:58 归档）

产出与验收件在 `cjtmp/gate/out/CA-T9-TEETH.md` / `CA-T10-TEETH-FIX.md` / `CA-T8-T9-VERIFY.md` / `CA-T10-VERIFY.md`。

- **牙口分布**（票 9 用的是 **强 / 中 / 弱** 三档，不是"有牙/没牙"二分）：`marshal.*` 15 条 =
  **强 3**（`nested_order`、`seq_inline`、`three`）+ **中 9**（`order`、`empty_top`、`nested_empty`、`seq_onekey`、
  `seq_empty`、`quote_has`、`roundtrip`、`unsup_top`、`unsup_nested`）+ **弱 3**（`hashmap_sorted` 是零回归位、
  `twin_scalar`(:279)/`twin_quote`(:287) 只断"两腿输出相等"——任何对两腿同等施加的错都绿，且 twin 的键集
  b,f,i,n,s,u 恰为升序 ⇒ 对丢序也无牙）。provider 组里真对缺陷有牙的**只有 `inline_smux` 一条**
  （`inline_noerr` 只抓"抛"、漏"静默丢"，`inline_count` 漏 smux 丢失），加上 `chain.*` 3 条。
  〔**主审订正**：本件初稿此处写成"除 `twin_*` 外 13 条有牙"，是把三档压成二分的脑内换算，
  顺手把弱档的 `hashmap_sorted` 也算成了有牙——同坑 611/612 那一族（**没回读产出件原文**）。〕
- **无牙约 15 条（本面承认为无牙，不是缺陷）**：`rawconfig.*` 2 + `premis.*` 7 共 9 条**不调 Marshal**；
  `provider.file_*` 3 + `flat_*` 3 共 6 条**输入里本无 OrderedMap ⇒ 未修态即绿**；
  外加 `file_smux`/`flat_smux`/`empty_count` 期望恒为常量、近乎恒真。
  其中 `premis.elem_orderedmap`(:359) 与 `nested_orderedmap`(:365) 是**有真用途的前提哨兵**：
  structure 若改深规范化（连值也转 HashMap）它们先红，其余 5 条只是 setup 守卫（价值在早退防崩）。
- **票 10 的处置（批 184 落地口径，39 → 40）**：
  ① `provider.file_*` **改输入**——把 `n185-pfile` 的 payload 元素加 `smux:` 嵌套块（可行性依据：`structure.cj:667-671`
  只规范元素**顶层**，元素之内的 `Any` 值原样搬 ⇒ file 与 inline 走同一个 `Payload: ArrayList<HashMap<String, Any>>`，
  现件未修即绿的唯一原因是它纯标量）；同时 `file_smux` 期望 `0 → 1`。
  ② **删** `provider.flat_smux`(:393)（结构恒真、被 `flat_count` 完全覆盖）。`flat_*` 其余两条**保留为零回归位**，
  不许改造成有牙（改了就不再是零回归哨兵）。
  ③ 新增 `marshal.order_multi`（6 键跨 ASCII 的插入序 vs 字典序 vs 桶序三向不同）与
  `marshal.leaf_types`（文本逐字 + 解回 `Int64`/`Bool`/`HashMap` 三者 AND，钉"Int 被引号包住 / Bool 变 yes-no / 嵌套 map 塌陷成标量"）。
  ④ 两条新判据各需**新增一臂**：**F 臂**（`marshalAnyMap`/`marshalAnyMapInline` 改灌 `HashMap` 走桶序）与
  **G 臂**（`scalarText` 的 `Bool` 渲染改 `yes/no`、`Int64` 加引号）——现有 A–E 五臂互不完全覆盖这两个盲区（§五 的结论）。
  ⑤ 账：`marshal` 15→**17**、`provider` 12→**11**、`rawconfig`/`premis`/`chain` 不变 ⇒ **40 条**，
  `WANT_FULL = 15558 + 40 = 15598`、`WANT185 = 40`；**§七 的 `tree186.manifest` 20 条仍是批 184 的 `PREV`**
  （清单数源件，判据增减不动它）。
  ⑥ **主审补一条票 9/票 10 都没提的硬耦合**（本批读面件时发现，`out/t_realnest185.cj.pre187` 为批 184 起点快照，
  sha `7ffd7a6cfc08` / 429 行）：面件有**两处早退补偿** —— `:334 Stats.fail.fetchAdd(23)`（`rawconfig.ok` 红即 return）
  与 `:341 Stats.fail.fetchAdd(22)`（`premis.provider_mapped` 红即 return）。这两个数是**按"该点之后还剩几条判据"**
  手算写死的（现态 39 条：`rawconfig.ok` 是第 16 条 ⇒ 余 23；`provider_mapped` 第 17 条 ⇒ 余 22）。
  ⇒ 批 184 把两条新判据插进 `marshal` 组（早退点**之前**）后，二者必须同时 **−1 改为 22 / 21**；
  漏改不会让面变红，而是让**冒烟腿的 pass+fail 总数对不上 40**（坑 537 的口径正是"pass 恰等判据数"）——
  即这是一条**只有自洽尺能抓到的隐藏账**，改完必须核 `pass + fail == 40` 而不是只看 `fail=0`。

- **两条不许当成已证的**（票 10 自己标 `推断:`）：
  ① `ProxyInfo().SMUX` 的判据 —— **主审已于 00:58 坐实**：`probe185` 数的是 `p.ProxyInfo().SMUX`
  （面件 :167-180），全仓只有三处赋值 —— `outbound/base.cj:131` 置 `false`、`outbound/singmux.cj:102` 置 `true`、
  `gost_relay.cj:243` 取 `option.Mux`；而 provider payload 经 `parser(buf)` 落到
  `adapter/parser.cj:326-343`：`mapping.get("smux")` → `IsAnyMap` → `Decode` 进 `SingMuxOption` →
  **`if (sopt.Enabled)` 才 `NewSingMux` 包装**。⇒ 票 10 那段样例（`smux.enabled: true`）确实会产出
  `SMUX=true` 的代理 ⇒ **`file_smux` 期望 `0→1` 是真牙**，但**前提是 `enabled: true` 必须写进样例块**，
  写成 `enabled: false` 就仍是恒真判据。
  ② Cangjie `std.collection.HashMap` 的哈希/桶扩张未读 ⇒ `order_multi` 的键集必须先微探针实测
  "桶序≠插入序≠字典序"再固化（坑 611），**未实测前不许把票 10 给的 `m,c,x,a,q,k` 当结论**。
  〔**批 183 收盘后实测订正（01:00，`stage/bucketprobe187/`，读数 `out/bucketprobe.a.log` + `.r{1,2,3}.raw`）**：
  探针已跑，**这条"未实测"已闭合，但结论与票 10 相反** —— Cangjie 1.0.6 `std.collection.HashMap` 的迭代序
  **恒等于插入序**：K 腿 9/9 组 `bucket!=inserted=false`（含 `h97` 97 键散列大表，跨多次扩容），
  R 腿（同键集正向 vs 反向插入）9/9 `revIns==reverse(fwd)=true`、`revIns==fwd=false`
  ⇒ 机制是**跟着插入走**而非内容定桶；三趟独立进程读数逐字一致（坑 558 同族，无进程级随机种子）。
  **推论两条**：
  - ③ 的"三向不同"这一维**不存在**（没有可观察的第三种序），`order_multi` 的语义须**收窄为两向**：
    插入序 vs 字典序。键集改用实测行 **`smux_keys`**（7 键生产形状：`enabled,protocol,max-inbound-buffer,`
    `max-outbound-buffer,keep-alive,keep-alive-interval,sub-pool`，实测 `bucket!=lex=true`）——
    它比面内 2 键形状宽、且就是 `marshalAnyMap` 在生产里真会遇到的形态；票 10 的 `m,c,x,a,q,k` 也满足两向不同，
    但它只是离散单字符，**不必照抄**。
  - ④ 的 **F 臂（灌 `HashMap` 走桶序）是恒等变异**：灌 HashMap 后 marshal 输出与修复后**逐字相同**，
    该臂永远不会红 ⇒ NC 表里若填出"F 臂红集合"只能是编的。**批 184 必须换 F 臂的注入法**，
    建议改测真正的顺序扰动：**F′ 臂** = 把 `marshalAnyMap`/`marshalAnyMapInline` 的迭代改成"先收 keys 再逆序输出"
    （最小且必然可观察的顺序变异，恒不等回文）⇒ 应红 `marshal.order` / `order_multi` / `nested_order` / `three`。
  由此**新认坑 614**：反向对照的臂在设计期就要证明"它会改变输出"，否则是恒等臂（票 489"绿必须带牙"的臂侧亚型）。〕
- **引用口径**：票 9 的行号是我订正面件头注**之前**的快照（`:354` 前 +10、后 +13，位移自洽非错引）；
  票 10 的行号与现件**逐字吻合**（面 429 行 / yaml.cj 2089 行）。票 10 唯一失效的是它 Q4 第 5 条"三份 AGENTS 未补批 183"
  ——收盘后已同步 ⇒ 立**坑 613**（活树引用要带 行数 + sha + 时刻 的现场指纹）。

## 十、批 184 补牙落地 + NC187 七臂期望（含两处改判，2026-12-20 01:30）

### 10.1 补牙四条（已实测）
① 新增 `marshal.order_multi`（7 键 `smux_keys`，插入序明显偏离字典序）；② 新增 `marshal.leaf_types`
（一条 AND 住**文本逐字** + 解回 `Int64`/`Bool`/`HashMap` 三种类型）；③ `provider.file_smux` 期望 0→**1**
（输入 `:121-131` 真加了 `smux:\n  enabled: true\n  protocol: yamux`）；④ 删结构恒真的 `provider.flat_smux`。
⇒ 分组尺 **marshal 17 / rawconfig 2 / premis 7 / provider 11 / chain 3 = 40**；两处早退补偿随之
`fetchAdd(23)→(22)`、`fetchAdd(22)→(21)`（新判据插在早退点**之前**）。三趟冒烟 `pass=40 fail=0 RESULT: PASS`。

### 10.2 七臂期望红集合（**本表是 close187 的独立对照源**，形状固定为 `ARMSET <臂>: <逗号串>`）
每串按 `sort -u` 字典序写死（驱动逐字比字符串），条目名带 `realnest185.` 前缀：

```
ARMSET A: realnest185.marshal.empty_top,realnest185.marshal.leaf_types,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar
ARMSET B: realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.leaf_types,realnest185.marshal.nested_empty,realnest185.marshal.nested_order,realnest185.marshal.quote_has,realnest185.marshal.roundtrip,realnest185.marshal.three,realnest185.provider.file_count,realnest185.provider.file_noerr,realnest185.provider.file_smux,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux
ARMSET C: realnest185.marshal.roundtrip,realnest185.marshal.seq_empty,realnest185.marshal.seq_inline,realnest185.marshal.seq_onekey,realnest185.marshal.three
ARMSET D: realnest185.marshal.leaf_types,realnest185.marshal.nested_order,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.seq_inline,realnest185.marshal.three
ARMSET E: realnest185.marshal.unsup_nested,realnest185.marshal.unsup_top
ARMSET F: realnest185.marshal.leaf_types,realnest185.marshal.nested_order,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.seq_inline,realnest185.marshal.three,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar
ARMSET G: realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.leaf_types,realnest185.marshal.three,realnest185.provider.file_count,realnest185.provider.file_noerr,realnest185.provider.file_smux,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux
```

条数 **6 / 15 / 5 / 6 / 2 / 8 / 11**；每臂另核恒等式 `pass + fail == 40`（只有红态才验得出 `fetchAdd` 补偿数，坑 537 扩展）。

### 10.3 两处改判（首跑 NC187 抓出来的，依据是源码回读而不是抄读数）
- **B 由 12 改 15**（坑 615）。我原本按"批 183 的 11 条 + 新增 `leaf_types`"做增量账，漏了
  ③ 补牙把 `smux` 块加进 **file 腿输入**这件事本身改变了该腿的敏感度：
  `NewProxySetProvider`（`adapter/provider/provider.cj:312`，`Marshal` 在 `:319`）对
  `schema=HashMap{proxies:[elem HashMap]}` 做 marshal，`elem.smux` 是 OrderedMap ⇒ 经 ② 那一段 ⇒
  删 ② 后 `threwF=true` ⇒ `provider.file_noerr` / `file_count` / `file_smux` 三条一起红。
  首跑实测 `pass=25 fail=15` 三趟一致，红集合与本表逐字相同（并行台票 11 独立推出同一集合）。
- **G 由 2 改 11**（坑 616）。原判"provider/chain 不红"的依据是 `decodeBoolValue` 的注释
  「上游 Bool 目标另收 YAML 1.1 词」——但那条分支的门是 `if (data is String && option.GoYamlMode)`
  （`common/structure/structure.cj:552`），而全仓 `GoYamlMode: true` 只有 `config/rawconfig.cj:729` 一处，
  proxy 侧用的是 `adapter/parser.cj:78` 的 `structure.Option(TagName:"proxy", WeaklyTypedInput:true, …)`
  （`structure.cj:82` 默认 `false`）⇒ `enabled: yes` 落 String 后直接 throw ⇒
  `provider.inline_*` + `provider.file_*` + `chain.*` 九条全红；marshal 组仍只有把 `true` 写进期望串的
  `three` 与 `leaf_types` 红（`twin_scalar` 两侧同过 `scalarText` ⇒ 同变 ⇒ 不红；`roundtrip` 只判能否解回 map ⇒ 不红；
  `hashmap_sorted` 值无 Bool ⇒ 不红；`flat_*`/`empty_*` 输入里既无 `smux` 块也无 Bool ⇒ 不红）。
  **门控一改即须改判**：若将来 `parser.cj:78` 开 `GoYamlMode`，G 须缩回 2 条。

### 10.4 本表与驱动件的分工（口径说老实）
`nc187.sh` 的 `arm_set` 与本表的 `ARMSET` 行由 `close187.sh` §2 逐字对拍，但它管的是**记账一致**
（读文档的人拿到的期望 == 执行件里的期望，改判两处必须同时落），**不是**推导对错的证据——两份都是我写的。
真正拦"推错"的是 NC 实跑：红集合由被测代码决定，本批 B/G 两臂首跑不符就是这么抓出来的（坑 615/616）。

### 10.5 状态
首跑 NC187 判 **FAIL**（A/C/D/E/F 命中、B 与 G 因上述两处推错不符）⇒ 按本表改 `arm_set` 后**整轮重跑**，
以 `NC187: OK` 作为 `step187.sh` 的硬前置（坑 499）。

## 十一、票 13 复audit 的处置记录（2026-12-20 01:50）

票 13 审的是"票 12 那七项处置改完之后有没有新洞"（产出 `/tmp/ca-sbox/out/CA-T13-REAUDIT.md`，193 行）。
验收（坑 612）：它自报 step187=240 / close187=342 与实读吻合；抽查 5 处引用回原件全命中
（`nc187.sh:140` 的裸 `sort -u`、`close187.sh:40/136/314-316`、`HANDOVER.md:6105` 的出货行形状）。

| 它的编号 | 判定 | 我的处置 | 依据（实测，不是它的说法） |
|---|---|---|---|
| R1 `-nt` 粒度 | 无害（最坏假红） | **不改**，保留严格 `-nt` | 实测 `/home/zen/cjtmp` 在 **btrfs**（`stat -f`），mtime 带纳秒（`%.9Y`=`…493.794893029`）；`[ a -nt b ]` 在 mtime 相等时实测为**假**。`mv` 保留旧 mtime、本轮 `g0.log` 必新 ⇒ 相等情形不可达。它建议的 `! -ot` 会把"相等"放行，方向上不如现状安全，故不采纳 |
| R2 `LC_ALL=C` 钉错脚本 | 潜在假红（真缺陷） | **待办**：NC 本轮终判后给制串侧 `nc187.sh:140` 钉 `LC_ALL=C`，并**再重跑一轮**（尺子变了要重跑对照，坑 588/542） | 实测 `nc187.sh` 内 `LC_ALL` 命中数 **0**，且正在跑的 nc187 进程环境 `LANG=en_US.UTF-8`。旁证：本轮 A/C/D/E/F 五臂的实得串与我按 C 码点序手写的期望**逐字相同** ⇒ 这批红集合上两种序恰好重合，不是普适成立 |
| R3 计数钉只数"匹配到的行" | 潜在假绿（静默） | **已修** `close187.sh` §2a'：加"疑似期望行"探针（允许缩进/多余空格/全角冒号）与 `## 十、` 语境钉，两者数量不等即 FATAL | 四形状干跑验牙：正常件 rc=0；单行缩进漂移 rc=1（疑似 7 / 严格 6）；整份平行表 rc=1（命中 14 条）；**它指出的静默路径**（坏一条 + 别处补一条凑满 7）rc=1（疑似 8 / 严格 7），且 `PYTHONOPTIMIZE=1` 下同样拦 |
| R4 `grep "$f.*$s"` 无界 | 潜在假绿（尺偏松） | **已修**：改 `"${f}[^[:alnum:]]{0,8}${s}"` | 实测正例两条均命中（core/cli 出货行是"名 + `` ` ** `` 4 个非字母数字 + sha"）；反例"core 名配 cli 的 sha"不再命中 |
| R5 退出路径 | 无害 | **不改**（trap 挪到 `exec` 之后的收益低于改动成本） | 它自己数过：step187 首个 `exit 1` 在 47（`exec` 在 46 之后）、close187 首个在 70（`exec` 在 64 之后），无裸 `exit` 落在 tee 之前；`DONE=1` 已在判定行之后 ⇒ 判定行恒唯一一条 |

两件链件的现值指纹（台架 `cmp` 逐字节一致，坑 542）：
`step187.sh` 240 行 `77f0336db4d4`、`close187.sh` **357** 行 **`27614cb38941`**（本轮 R3/R4 处置后）、
`nc187.sh` **240** 行 **`98a2f02592bb`**（`arm_set` 两处改判后）。

另记两票的落点（旁证只当旁证，坑 611）：票 15 盘出全仓 9 个 `structure.Option` 站点里只有
`config/rawconfig.cj:729` 开了 `GoYamlMode`，6 个 YAML 子解码点全关 ⇒ 挂账 **#160**（本表 §10.3 那条
"门控一改即须改判"的推广面）；票 14 把 `bound.json` 的 30 条越界边逐条归因完（A21/B7/C2）⇒ 记入 **#71**。

## 十二、票 13 处置后的自查（2026-12-20 02:00，NC 重跑期间）

本轮重跑是"尺子变了要重跑对照"（坑 588）落地的第一次，跑的过程里又抓出**两件我自己造成的**缺陷：

| 编号 | 症状 | 定性 | 处置 |
|---|---|---|---|
| 坑 **619** | `nc187.log` 里 B/G 臂的说明文本缺字（「批 184 补牙给面件␣␣加了␣␣块」），stderr 冒 `line 217: :129-131: command not found` | `nc187.sh:217/222` 的 `t="…"` 双引号串里写了 markdown 反引号 ⇒ bash 命令替换。**口径已订正（票 18 Q3 抓到本节这一行与 §十三 自相矛盾）**：后果分两档——轻档是把改判依据（源码行号、块名）**静默削掉**、坏的是审计件；重档是 `:222` 里包的那个词被**真的执行**（`yes` 无限输出灌进 `tee`）⇒ bash 本体 anon-rss **3.7GB**、02:03 被全局 OOM 杀掉整轮（`rc=137`、日志停在半臂、零判定行、SIGKILL 下 trap 不跑），所以它不是"判定不受影响"，它是第二轮中断的**直接原因**，坑 621 由此而立 | ① **待办**：NC 本轮终判后把 217/222 两串里的反引号去掉（脚本正在被 bash 边读边执行，中途不可改）；② **已落** `close187.sh` 新增 §9 静态哨兵：扫三件链件的"双引号串内含反引号（排除整行注释）"，命中即 FAIL。干跑有牙——当前唯一命中就是 217/222 这两处真缺陷，`step187/close187` 自身零误报；判据里那个字符用 `printf '\140'` 取，避免本件命中自己 |
| 坑 **620** | 票 15 交件自报「`src/common/yaml/yaml.cj` 实读 2103 行 vs 票面 2090，漂移 +13」 | **假信号**：派票那一刻我方 NC187 正在跑，活树是注入态（实测 `git diff` 显示 `// NC-187-C: 删除该分支`；`git show HEAD:` = 2089 行）⇒ 漂移量等于一次删块注入的行数，不是有人偷改产品树 | ① 票 15 的 +13 从"漂移"**改判为"注入态误读"**，不记入活树漂移账；② 票 17 的指纹表一律取 **HEAD 口径**并在票面注明原因；③ 坑 613 补口径：取指纹前先证活树干净（`git status --porcelain src` 空 + `pgrep -f nc[0-9]+\.sh` 无活体），否则改用 HEAD 并注明 |

链件现值刷新（台架 `cmp` 逐字节一致，坑 542）：`close187.sh` 357 → **373** 行 **`dbfc7c2b4588`**（§9 哨兵入体）；
`nc187.sh` 240 行 `98a2f02592bb`、`step187.sh` 240 行 `77f0336db4d4` 未变。

**NC 重跑中途读数（本轮已闭臂的实得 vs 固化）**：A 臂 6 条、B 臂 **15** 条均「符合期望」——
即 §10.3 那两处改判（B=15 / G=11，依据是源码回读）与实跑**双向对上**（坑 611 口径，不是抄读数）。

**票 16 已交件并按坑 612 验收通过**：`/tmp/ca-sbox/out/CA-T16-CANCELLEG.md`（28KB）——
自报的 4 个票面文件 + 5 个补充文件行数与我方实读**全部一致（零漂移）**，抽查 4 处引用逐字命中
（`hub/route/common.cj:147` 的 `conn.SetDeadline(0)`、`common/observable/observable.cj:111-113` 无 timeout 的
`mon.wait(cid)`、`hub/route/route.cj:638-647` 非 WS 分支把 err 硬编码成 `None<Exception>`、
`hub/route/httpserver.cj:555` 的 `catch (_: WriteError)`）。三条真值吸收进 **#110**：
①四条腿全无主动取消位，只靠写失败被动探测；②WS 分支事后 `SetDeadline(0)` 清掉写超时 ⇒ 半开黑洞时永久阻塞而非报错，
探测底座本身有洞；③`/logs` 的 `sub.Take()` 无超时 ⇒ 无新日志时 `finally` 永不执行、订阅永不摘除，
是唯一"真泄漏"腿，且**不在** `#117`（批 175 的 try/finally）覆盖范围内。

**待办（NC 终判后按序做）**：① `nc187.sh:140` 制串侧钉 `LC_ALL=C`（坑 617/R2）；② 去掉 217/222 的反引号（坑 619）；
③ `cp -p` 同步台架 + `chown zen:zen` + `cmp`；④ **再重跑一轮 NC** 至 `NC187: OK`，
验牙看新日志里 `smux:` / `GoYamlMode` / `:129-131` 三个 token 原样落盘。

## 十三、第二轮 NC 中断定案（2026-12-20 02:08）与四条待办的落地

上一节写"本轮重跑会跑完七臂"是**未成立的乐观口径**，按实弹结果订正：第二轮跑到 G 臂赋值处就被全局 OOM 杀掉，
后台任务 **rc=137**，日志停在 A–F 六节 + 7 处「符合期望」而**零判定行**（归档 `out/nc187.oom1.log` / `nc187.oom1.console`）。

根因正是坑 619：`nc187.sh:222` 说明串里的 `` `yes` `` 被命令替换**真的执行**（`yes` 无限输出）⇒ bash 本体
anon-rss **3.7GB**（`journalctl -k` 02:03:02 点名 pid 3106040）。叠加当时的并行台（12 个码道通道各 ~600MB 常驻）。
所以坑 619 不是"只削字不出症状"，它是本轮中断的**直接原因**——已在 `ISSUES.md` 就地订正，并单立坑 **621**
（中断的失效形状是"停在半臂 + 零判定行"，且 SIGKILL 下 trap 不跑 ⇒ 活树可能留注入态）。

四条待办的落地情况（本轮实际做完，非计划）：

| 待办 | 落地 | 现值 |
|---|---|---|
| ① locale 钉 | **改法变了**：不在 `:140` 单点钉，而在 `nc187.sh:46` 的 `set -u` 之后统一 `export LC_ALL=C`，`step187.sh:25` 同形（`close187.sh:40` 早有）——三件口径一致，将来新增任何一次比较都不会重犯坑 617 | |
| ② 去反引号 | 217 / 222 两串的五个反引号对全部裸写；§9 哨兵干跑**三件全干净** | `nc187.sh` 240→**254** 行 `74ac12d1c435`；`step187.sh` 240→**242** 行 `1ab4a8ce8090`；`close187.sh` 357→373→**375** 行 **`e1d855c1fac9`**（§9 的注释与判据文本按 619 订正重写：旧文本把本坑写成"零症状削字"，是错的） |
| ③ 同步台架 | `cp -p` + `chown zen:zen` + 三件 `cmp` 逐字节一致（坑 542）；`bash -n` 三件通过 | |
| ④ 重跑 | 清掉 SIGKILL 残留的 `/tmp/nc187.lock`、确认 `git status --porcelain src` 空且 src 内 `NC-187` 标记零命中 ⇒ 02:07:35 起第三轮（pid 3268285，新日志首行即「开工内存余量 MemAvailable=9809MB」） | **已收终判**：`out/nc187.log` 347 行，7 个 `== NC-` 节 + 9 处「符合期望」+ 恰 1 条判定行 `NC187: OK 七臂红集合各自命中，基线与还原后均 pass=40/fail=0`（归档 `out/nc187.ok187.log`） |

新增的第三条门禁（坑 621 的处置件）：开工 `MemAvailable>=4096MB` 才启动，**每臂开跑前**再要 `>=3072MB`，
不足则主动打印 `NC187: FAIL …` 判定行后退出（trap 自还原）——宁可留一条可读的 FAIL，也不要"停在半臂零判定行"。

## 十四、第三轮 NC 终判后的七臂对账 + step187 首发的假红（2026-12-20 02:32）

### 14.1 七臂红集合：期望（票 11 独立推导 / 票 12 改判）× 实测 × 恒等式，三方全对齐

> **本表初版是错的**：我当时凭记忆写臂义，把 A 写成"恒等臂"、把 B 写成"顶层翻 `GoYamlMode`"。
> 跑完 `close187` 拿原件复核对不上（原件 A 臂是 6 条红、不是 0）⇒ 下表**逐字取自 `out/nc187.log` 的 `== NC-X)` 行与
> `out/close187.log` 的 §2 复查行**，不是转述。教训并入坑 612（引用行号回原件）的同类：**臂义也要回原件**。

| 臂 | 注入内容（原件 `== NC-X)` 行原文口径） | 期望红 | 实测 `pass/fail`（三趟恒等） | 命中 |
|---|---|---|---|---|
| 基线 | 未注入（`nc187.log:14`） | 0 | `40/0` | 是 |
| A | 删 `Marshal` **顶层**的 `IsAnyMap` 分支 ⇒ 旧 4 条 + 批 184 新增的 `order_multi`/`leaf_types` 都在顶层 | 6 | `34/6` | 是 |
| B | 删 `appendMapValue` 的 `IsAnyMap` 分支 ⇒ 嵌套形状 5 + `provider.inline_*` 3 + `provider.file_*` 3 + `chain.*` 3 + `leaf_types` | **15**（票 12 F15 改判） | `25/15` | 是 |
| C | 只删 `appendSeqEntry` 的 `IsAnyMap` 分支 ⇒ `seq_*` 3 + `three` + `roundtrip` | 5 | `35/5` | 是 |
| D | `AnyMap` 腿改走**字典序**（丢插入序）⇒ 旧 4 条 + `order_multi` + `leaf_types`；`twin_*` 键升序故不红 | 6 | `34/6` | 是 |
| E | `scalarText` 末尾 `throw` 换成占位文本 ⇒ `unsup_top`/`unsup_nested` | 2 | `38/2` | 是 |
| F | `AnyMap` 腿改走**逆插入序**（方向维，替代被 `bucketprobe187` 证伪的 HashMap 桶序臂）⇒ D 的 6 条 + `twin_scalar`/`twin_quote` | 8 | `32/8` | 是 |
| G | `scalarText` 的 `Bool` 渲染成 `yes`/`no` ⇒ `marshal.three`/`leaf_types` + `provider.file_*` 3 + `provider.inline_*` 3 + `chain.*` 3 | **11**（票 12 F16 改判，与票 11 独立推导同判） | `29/11` | 是 |
| Z | 还原后（`nc187.log:345`） | 0 | `40/0` + `git status --porcelain src` 空 | 是 |

恒等式 `pass + fail == 40` 在全部臂次上无一例外（`close187.log` §2 逐臂打印"红 N 条逐字命中 arm_set，pass+fail=40 自洽"）；
`close187` 的记账尺另独立证明**记录件 §十 的七条 ARMSET 与仓内 `arm_set` 逐字相同（6/15/5/6/2/8/11 条）**。
坑 619 修复的有牙证据是六个 token
（`yaml.cj:129-131` / `smux 块` / `structure.cj:552` / `option.GoYamlMode` / `adapter/parser.cj:78` / `回解 yes 到 Bool`）
在新日志里**各恰 1 次原样落盘**，且 `command not found|No such file or directory` 计数 **0**（旧日志被反引号吃掉的就是这些）。


### 14.2 step187 第一次实弹：门禁自己造出一个假红（坑 622）

02:29:54 首发即 `STEP187 ABORT：provider.flat_smux 没删净`，`rc=1`、`NEEDS-LOOK rid=r20261220022954-3468015`、未执行任何判据。
实读证伪：`verify/src/t_realnest185.cj` 里 `check("realnest185.provider.flat_smux"` 命中 **0**（补牙确实删净了），
被数到的那一次是 `:452` 的说明注释——它写的正是「批 184 删 `provider.flat_smux`（原期望 0）」这件事本身。
即**"证明已删"的尺子与"解释为何删"的注释共用同一字面量**，该门禁永远不可能过。
同处还有反向的那半边：`smux:` 的"输入前提在位"只给存在性判据，顶部注释 `:13` 也能满足它（假绿向）。

处置（三件同步改，坑 622 已入 `ISSUES.md`）：

| 件 | 改动 | 现值 |
|---|---|---|
| `step187.sh` | `:111` 删净门禁改钉调用点 `check("realnest185\.provider\.flat_smux"`；`:117` 前提门禁改钉 `smux:\\n` 且给下限 ≥2（不再用裸名 + 存在性）；`:186` 诊断输出同口径 | 242→**245** 行 `1b9dbdc6a801` |
| `close187.sh` | `:245-249` 同一处尺改调用点口径，`smux 块` 下限 ≥2（与 step187 保持同图案，否则两把尺会给出互相矛盾的结论） | 375→**377** 行 `b10ea0c64eee` |
| 台架 | 两件 `cp -p` + `chown zen:zen` + `cmp` 逐字节一致（坑 542）；`bash -n` 通过；§9 反引号哨兵干跑三件仍全干净 | `nc187.sh` 254 行未动 |

干跑复核（拿**改完之后**的面，即坑 622 的规避③）：`flat_smux 调用点=0`、`smux 输入块=2`、`file_smux 期望1=1` ⇒ 三件门全过。
02:32:41 起第二轮 step187（pid 3468977，`out/step187.run2.console`），前置点名已通过。

## 十五、票 18（`CA-T18-LEDGER`）验收 + 它抓出的两条台账缺口（2026-12-20 02:40）

**验收（坑 612）**：交件 163 行；`§0` 指纹核对表把 `ISSUES.md`（2963→2977）、`CA-CREDITS-PLAN.md`（41→48）、
本件（354→393）三处不符全部**正确定性为"派票侧并行编辑"**（它甚至读到了我刚写进去的坑 622 与本节之前的 §十四），
sha 一律诚实标 `UNVERIFIED`（沙箱不可穿越 `/home/zen`，与票 16/17 同形）。抽查引用**逐条命中原件**：
`HANDOVER.md:6146`（#142 改判结转批 184）、`:6043`（批 183 收盘订正）、`:5347`（`#174` 是并发会话对 `#121` 的重复登记号，见坑 554）、
`^## §八十二` 重号（`:4242` 与 `:4591` 两节同名）、`^## §七十一` 命中 0（缺号）、`ISSUES.md:2910` 坑 619 标题旧口径、
本件 `:311` 与 `:340` 自相矛盾 ⇒ **六处全对，无编造**。

**采纳并落地三条（旧口径同步，票 18 Q3）**：① 本件 `:311` 的坑 619 定性已重写为"两档后果"（见上）；
② `ISSUES.md:2910` 标题改为"症状分两档——轻则静默削字，重则被真执行致整轮 OOM 中断"；
③ `CA-CREDITS-PLAN.md` 的 T13 票行补 OOM 一句。**坑账侧**另核出：`ISSUES.md` 550–622 标题连续、无同号两条（它给的 73 个是我 86 个标题里 ≥550 的那一段，两条口径都对，差别在起点）。

**它抓出的两条真缺口（我方账，非它的错）**：

| 缺口 | 事实 | 处置 |
|---|---|---|
| **#142**（smux 直连 A/B 性能腿，magic-addr 未解） | §九十六 明写"改判结转批 184"，但批 184 的 `REALNEST-185.md` 与本票池文件对 `#142` **零命中** | 批 184 确实没做 ⇒ **第二次改判结转批 185**，须在 §九十七 明写"结转两次、理由各是什么"，不许再空转一次 |
| **#23**（SHA1/HMAC 接 OpenSSL `EVP_sha1`） | 批 183 只做了定标闭合，`features.md:4561` 记"立项批 184"，但批 184 无落点 | 同上：§九十七 须明写"立项未实施 ⇒ 结转批 185"，并把定标结论与实现分离记账 |

**勘正我方票面（写进 `CA-CREDITS-PLAN.md`）**：T18 票面 §Q1 说「`#156 #157 #158 #159` 属'只在 CA-CREDITS 出现'一类」——
它实读 `#15[6-9]\b` 在 `tracking/`+`records/` 全范围命中：**只有 `#156` 存在（孤儿），`#157/#158/#159` 根本不存在**。
那三个号是我方**任务列表**的 id（本批 step187 三条腿），不是挂账号 ⇒ 票面把它们当挂账候选是我的口径混淆，退件条件里要加"号段先证存在"。

## 十六、批 184 入树链收口：三段终判逐字（原件均取自 `/home/zen/cjtmp/gate/out/`，坑 611/587）

| 腿 | 原件 | 终判行（逐字） |
|---|---|---|
| NC187 七臂 | `out/nc187.log`（347 行）`:346` | `NC187: OK 七臂红集合各自命中，基线与还原后均 pass=40/fail=0` |
| step187（第二轮） | `out/step187.log`（90 行）`:89` | `STEP187: OK rid=r20261220023241-3468977  (全量合格轮 3/3，pass 期望 15598=基线 15597 + 净增 1)` |
| close187 | `out/close187.log`（66 行）`:65` | `CLOSE187: OK 零改动三尺 + NC187 七臂逐字复查(每趟 pass+fail=40，与记录件 §十 的 ARMSET 记账一致) + 面锚点 17/2/7/11/3 + 19 条沿用零改 + manifest 20 条（面 sha 已换）+ 全量三轮 15598 + 工件沿用相符 02:45:13` |

三段各恰 **1** 条判定行、0 条 `NEEDS-LOOK` / `ABORT`（第一轮 step187 的假红见 §14.2，归档在 `out/step187.run1.console`）。

**读数出处（原件行号）**：
- `step187.log:6` `185A 判据数=40(须40)`；`:18/:21/:24` 冒烟三趟 `185A pass=40 fail=0 合计=40（须 40）红集=0条`；
  `:81/:83/:85` 全量三轮 `rc=0 exc=0 pass=15598 fail=0`（02:39:16 / 02:42:04 / 02:44:50）；
  `:75–78` 按**实测数**归档上一批 g0 读数 `g0*.log -> g0*.15597.log`（坑 528 新名不覆盖），`:79` 对已存在的归档名 `SKIP` 而不是覆盖。
- `close187.log:5` 尺② 零改动 `差异哈希=e3b0c44298fc1c14 = 钉值`（空差异哈希，证明 src 未动）；
  `:24` 坑 622 新口径的三件门 `flat_smux 残留=0(须0) file_smux 期望1=1(须1) 输入含 smux 块=2(须≥2)`；
  `:49` `面 sha 已换：7ffd7a6cfc08… → aff532c3dbb6…（补牙确实落盘）`；`:28/:50` `tree187.manifest` **20 条**且台架↔仓内逐字节一致；
  `:56` `SHA256SUMS rc=0，OK 10/10 行`；`:57/:58` 工件沿用 `harbor-core-linux-x86_64 2886ef7e661e…` / `miaomeng-cli-linux-x86_64 c159f8599d69…`；
  `:64` 坑 619 哨兵 `链件双引号串内零反引号`。

**台账同步**：`records/bound.json` 的 `head` `5925c14 → 936af9b`、`against_head` `2a64c85 → 5925c14`，
`packages 142 / viol_total 30 / viol_lines 93` **不变**且 `added=[] removed=[]` ⇒ 本批（src 零改动）静态图不退化；
`records/facts.full.json` 随 step187 重采。**批 185 的 PREV 计数按 20 写**（`close187.log:28` 已就地提醒）。

**台架↔仓内对拍（本批收尾）**：~~全量盘查 **一致 137 / 不一致 0 / 仅台架 0**~~ ⇒ **本行读数作废，订正见下**（坑 **624**：
那三个数是我**从未跑过**的读数——`close187.sh` §8 只对拍了 4 件链件，我把抽验写成了全量）。
03:0x 实跑双向盘查（`os.listdir` 取两侧普通文件集 + `filecmp.cmp(shallow=False)`）：**同名 141 / 逐字节一致 140 /
不一致 1 / 仅台架 9 / 仅仓内 0**。不一致件 = `gate/rename-map.tsv`（第 6 列 `verify_import_refs` 六行各差 1，
台架侧停在 12-19 12:39、仓内侧 22:12，两侧都落后于当前 verify 树）；
仅台架 9 件 = `config.yaml` `draft184_strand.cj` `draft_SMUX-184.md` `facts_probe.json` `gcspy.so`
`glog.py.118bak` `gperf.sh.v1.bak` `probe.err` `t_logs179.cj`（两份 .bak、一份 draft、一份 .so、一枚探针输出）。
处置：`gen_rename_map.py` 现采重生成（144 行、包 142/142、verify 深包 import 613 条 / 103 包，sha `65c8e52fc5db…`）
⇒ **同步覆盖两侧**，复测 **同名 141 / 一致 141 / 不一致 0 / 仅台架 9 / 仅仓内 0**；
判定无副作用（`judge.py --facts out/facts.187.json` 仍是 `VERDICT: GREEN legs=3 red=0 head=936af9b`）。
台架独有件 `diag186.sh`（65 行，批 183 诊断腿）已 `cp -p` 入库为 `tools/refactor-gate/gate/diag186.sh`；
草稿 `draft_inj_strand184.py`(72) / `draft_inj_strand184_v2.py`(86) 移入 `/home/zen/cjtmp/gate/archive/`（未删——正式版
`inj_strand184.py` / `ncstrand184.sh` 已在仓内且台架=仓内一致）。


**未推**：本批改动全在工作树（`M REALNEST-185.md / M bound.json / M facts.full.json / ?? 五件 gate 脚本 + tree187.manifest + facts.183base.json`），
连同前 6 个未推提交一起等业主放行（挂账 #146：push 前须先 L3 深度审查 0 findings）。



