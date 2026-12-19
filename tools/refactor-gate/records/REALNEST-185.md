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
