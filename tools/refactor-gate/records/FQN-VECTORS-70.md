# #70 FQN 反射向量：9 处分档与改名脆弱性（批 179 立档）

背景：Step 4 的改名（`mihomo.*` → `mutsumi.*` / `mortis.*`）不改语义、只改包名。
但仓里有 **9 处把包全限定名当字符串字面量写进了运行期判据**（`gate.py` 的 `fqn_reflection_sites`
采集，`facts.full.json` 同名键）。改名时漏改这些字面量，编译器一声不响——它们只是 `String`——
而坏法几乎全是**静默退化**（输出形状变胖 / 值丢失）而不是崩溃，所以必须先分档再补面。

本档只记**静态读码**结论 + 落成的判据；带 ⚠ 的行是"须由 182A 实测确认"的断言，
在 `verify/src/t_fqn182.cj` 绿之前不当既成事实用（坑 466：判据要咬在缺口上，结论要咬在读数上）。

## 一、9 处分档

| # | 位置 | 字面量 / 判据 | 档位 | 漏改后的坏法 |
| --- | --- | --- | --- | --- |
| 1 | `src/common/json/marshal.cj:425` | `qn == "mihomo.common.json.JsonNull"` | 单点·必坏 | 字段值从 `null` 退化成反射对象（`{}` 或字段展开） |
| 2 | `src/common/json/marshal.cj:429` | `qn == "mihomo.common.json.RawJson"` | 单点·必坏 | 原文片段被当普通对象再 marshal，输出双转义 |
| 3 | `src/common/json/marshal.cj:495` | `qn.startsWith("mihomo.common.structure.OptVal<")` | 单点·必坏 | 已设值输出成 `{"value":…}` 反射壳而非裸值 |
| 4 | `src/common/json/marshal.cj:566` | `isEmptyValue` 同 JsonNull | 单点·必坏 | `omitempty` 认不出空值 ⇒ 该省略的键冒出来 |
| 5 | `src/common/json/marshal.cj:575` | `isEmptyValue` 同 OptVal 前缀 | 单点·必坏 | 同上（未设的 `OptVal` 键不再省略，响应变胖） |
| 6 | `src/common/structure/structure.cj:365` | `qn.startsWith("mihomo.common.structure.OptVal<") \|\| qn.startsWith("OptVal<")` | 单点·必坏 | 解码抛 `type … not support`，整字段解不出 |
| 7 | `src/common/structure/structure.cj:377` | `qn.startsWith("mihomo.common.orderedmap.OrderedMap<") \|\| …"OrderedMap<"` | 单点·必坏 | 同上，且有序性丢失 |
| 8 | `src/config/rawconfig.cj:590-593` | `RegisterTextDecoder` 的 FQN 键（Prefix / Addr） | 双保险·可达 | FQN 键失配后仍可由简单名键兜住（见下） |
| 9 | `src/common/structure/structure.cj:386` | `textDecoderRegistry.contains(target.name)` | 兜底机制本体 | 与 #8 合起来构成唯一真能自承改名的路径 |

为什么 json 包非用字符串不可：json **不能** import structure（`structure.cj:6-7` 已 import json 与
OrderedMap，`structure.cj:107` 的注释明写"因 Cangjie 禁止包循环依赖而置于 structure 包"），
所以 #1–#5 无法换成类型判据，只能靠字面量。
⇒ 这 5 处是真单点，改名那一天必须与 `apply_rename.py` 的字符串改写同时成立。

## 二、三条反直觉结论（结论 1/2 ⚠ 待 182A 实测；结论 3 已静态量出，B6 钉现行为）

1. **`structure.cj:365/377` 的简单名前缀"兜底"是死代码。**
   两行各带一个 `|| qn.startsWith("OptVal<")` / `"OrderedMap<"`，看起来两层保险，实际永不命中：
   自有包类型的 `qualifiedName` 恒带包前缀 ⇒ `startsWith("OptVal<")` 永假。
   ⚠ 判据：`t_fqn182 A1b` 断言 `qnOpt.startsWith("OptVal<") == false`。
   后果：不能把 #6/#7 当"改名安全"，这两处与 #1–#5 同级。
2. **顶层 `Marshal` 测不到 #1/#2/#3——而且这条比原先记的更普遍：它对「所有类实例」都成立。**
   `Marshal(v: Any)` 进的是 `marshalValue`：先一串类型快路（`marshal.cj:73-78` 的 `v as RawJson` /
   `v is JsonNull`），落到末尾时对类实例**直接** `marshalClassFields`（`:170-182`），
   于是 `Marshal(json.Null)` / `Marshal(RawJson(…))` / **`Marshal(OptVal<Bool>())`**
   统统不进 `marshalTyped`，:425/:429/**:495** 一处都碰不到。
   ⇒ 只有**字段态**（`marshalClassFields` 用 `vi.typeInfo` 调 `marshalTyped`）才走那张 FQN 判据表。
   本面首版把 B1 写成顶层 `Marshal(OptVal<Bool>())`，等于同一个坑在同一个面里踩了两次（坑 567 已补记）。
   ⚠ 判据：JsonNull / RawJson / OptVal 一律当**类字段**过——`FqnVec182.J` 无 omitempty 强走 :425、
   `.R` 走 :429；`FqnTwo182.{U,D}` 两个**无** omitempty 的 OptVal 走 :495（未设 ⇒ `null`、已设 ⇒ 内层值）；
   另立 `FqnNull182.Jn,omitempty` 单独咬 :566。
   后果：此前若只测顶层，"覆盖了 JsonNull/RawJson"这句话是假的。
3. **`omitempty` 对类字段根本不生效，而仓里有 40 处正是这么写的**（读 `isEmptyValue` 全文时撞见，坑 570）。
   `marshal.cj:528-584` 只认 `String` / `Bool` / `Int8|16|32|64` / `UInt8|16|32|64` / `Float32|64` /
   `mihomo.common.json.JsonNull` / `std.collection.{ArrayList,HashSet,HashMap}`（反射读 `size`）/
   `mihomo.common.structure.OptVal<` 前缀，**末尾 `return false`**。
   Go `encoding/json` 对 `reflect.Struct` 是"逐字段递归判零、全零即空"⇒ 形状分歧。
   实测统计（对全仓 463 处 `omitempty` tag 逐处取下一直陈行判类型）：
   **407 处生效、40 处永不生效**（1 处命中的是 `marshal.cj:4` 注释，已剔）。永不生效的集中在配置结构体：
   `RealityOptions`（vless/vmess/trojan 出站）、各 `*-ws-opts` / `*-h2-opts` / `*-grpc-opts`、
   `ShadowTLS` / `ShadowsocksSimpleObfs` / `RealityConfigOption` / `RealityLimitFallbackOption` /
   `BrutalOption` / `GostRelayWSOption`、`provider/parser.cj` 的 `healthCheckSchema` / `overrideSchema`、
   `adapter/outbound/http.cj:225` 的 `Option<HashMap<String, String>>`。
   后果：回写/echo 配置时这些键**该消失却留着**，写出来是一整块零值对象
   （如 `"reality-opts":{"fingerprint":"","public-key":…}`），而 Go 侧整键不出现
   ⇒ 面板对拍在零值用例上必不一致。
   ⚠ 判据：`t_fqn182 B6` 断言 `Marshal(FqnEmpty182()) == {"t":{"mark":""}}`（类留着、空集合掉掉）。
   本批只钉现行为、**不改语义**（改它属对齐工单，另立任务 #141）。

## 三、verify 面 `t_fqn182.cj`（17 条）

- 组 A（6 条锚点，A1/A1b/A2/A3/A4/A5）：钉死上述字面量的**匹配前提**——运行期 `qualifiedName` 的实际形状
  （OptVal 带前缀、JsonNull/RawJson 精确串、OrderedMap 带前缀、本地载体类也带包前缀）。
  A5 存在的原因：C 组刻意用 verify 包内本地类，须先证明本地类的 qn 同样带前缀，否则测的是另一套口径。
- 组 B（6 条 marshal，**全部字段态**）：B1 `FqnTwo182` 两态 `{"u":null,"d":true}`（:495 的 unset/set 两侧）；
  B2 字段态 `{"j":null,"r":{"n":1}}`；
  B3 未设 OptVal 被 omitempty 整键省略 `{}`；B4 已设保留 `{"b":true}`；B5 JsonNull 的 omitempty `{}`；
  B6 = 结论 3 的现行为哨兵（`{"t":{"mark":""}}`：类字段留着、空 `ArrayList` 掉掉）。
  ⚠ B6 **不是对齐判据**，它登记的正是与 Go 分歧的那一侧；若将来给 `isEmptyValue` 补 struct 递归支，
  B6 必红 ⇒ 连它一起翻，并回去重定 G12 面板对拍基线（那 40 处类字段 `omitempty` 的输出形状全会变）。
- 组 C（5 条解码 / 注册表）：C1 OptVal 解码取值；C2 显式 `null` 不误置 `isSet`；
  C3 Prefix 经 **FQN 注册键**（`rawconfig:590`）；C4 简单名注册兜底可达（`structure:386`，用只注册简单名的
  `Tick182` 证明）；C5 OrderedMap 字段态命中 + 取值 & 插入序保序（**两段一条判据**，串 `"3:2:3:a:c"`）。
  ⚠ C5 的"保序"**不能**经 `UnmarshalInto` 断言：JSON 顶层落 `HashMap`（`structure.cj:118-125`）、类级
  `Decode` 又 `toHashMap` 摊平（`:722-734`）⇒ 喂进去的本就没有插入序，那样写**即使绿也是假绿**；
  序改经 `DecodeValue`（`:310-312`）+ `ClassTypeInfo.of(OrderedMap<String, Any>())` 喂。
  另 `FqnDec182.Om` 值型必须是 `Any`（`decodeOrderedMapValue:400-406` 只放行 `Any`），写 `Int64` 会
  在 :377 命中后立刻抛 ⇒ 红在载体选型而非前缀。这两条都是 **NC182 首跑**（`pass=16 fail=1`）逮的，
  全文见坑 572。
- 载体一律用 verify 包内本地类（`FqnBox182` / `FqnDec182` / `FqnVec182` / `FqnNull182` / `FqnEmpty182` /
  `FqnTick182` / `Tick182`）：
  生产类的字段集与 tag 会随功能漂移，本面测的是"包前缀参与运行期判据"这件事本身，
  载体越干净，改名那一天的红/绿越只归因到字面量（坑 549 同族）。
- **marshal 载体与解码载体必须分开**（`FqnBox182` 只留两个 `OptVal`，`Prefix`/`OrderedMap` 搬到
  无 `omitempty` 的 `FqnDec182`）：首版把 `pfx,omitempty` / `om,omitempty` 塞进同一个载体，
  于是按结论 3，`Marshal(FqnBox182())` 永远不会等于 `{}` —— B3/B4 的红只是坑 570 那条分歧，
  跟 `:495`/`:575` 的字面量毫无关系。这是"期望串写死前先确认判空覆盖面"的现场教训。
- 基线影响：判据 17 ⇒ 全量 pass 基线 `15509 → 15526`，`WANT182=17`。

## 四、反向对照（`nc182.sh`，坑 489：绿必须带牙）

注入形态统一取"**字面量与树的包名不同源**"：把 FQN 前缀串改成 Step 4 改名后的目标名
（现树还没改名，于是判据必然失配）。这等价于真实失败模式"Step 4 漏改/改错某处字面量"，
而"删分支"那种形态在树上根本不会出现，注入它只能证明判据存在、证明不了它咬的是前缀。

| 臂 | 改动 | 期望红集合 |
| --- | --- | --- |
| A | `marshal.cj:495` 前缀 → `mutsumi.schema.structure.OptVal<` | B1、**B4**（已设值改走反射壳） |
| B | `marshal.cj:575` 前缀同样改坏 | **B3、B4**（`isEmptyValue` 认不出 ⇒ 未设键不再省略。B4 与 B3 同用 `FqnBox182`，载体里还有一个**未设**的 `s,omitempty` ⇒ 实得 `{"b":true,"s":null}`。首跑实测 `pass=15 fail=2`，2026-12-19 定案） |
| C | `structure.cj:365` 的 **FQN 半**改坏、简单名半原样留着 | C1、C2 |
| D | `structure.cj:377` 的 **FQN 半**改坏、简单名半原样留着 | 只 C5 |

C/D 臂刻意**只改 FQN 半**：这正是结论 1 的正证——若 `|| qn.startsWith("OptVal<")` 真能兜住，
改坏 FQN 后 C1 应仍绿；实测红 ⇒ 兜底确实是死代码。
A 臂首版设计写成"只红 B1"是错的：`B4` 也经 `marshalTyped:495`（已设的 `OptVal` 字段），
红集合必须按可达路径算，不能按"我改了哪一行"猜。
**同一个形状在 B 臂又踩了一次**（首跑 `pass=15 fail=2`，期望却写的"只 B3"）：`isEmptyValue:575` 被拔断后，
`FqnBox182` 里**每一个**未设的 `OptVal` 都不再省略，而 B4 的断言是"已设的 `b` 保留、其余不掉"⇒
它实得 `{"b":true,"s":null}` 一起变红。⇒ 判据共用载体时，红集合要按**载体的全部字段**展开算，
不能只看"我改的那条支对应哪一条判据"；设计期漏算一次，NC 腿就会把**有牙**误判成**红错条**。
本腿因此把 `got/want` 一并打进出件（只看红集合无法区分"红在兄弟字段"与"误红"）。
`catch` 分支写恒红读数（口径同 `t_gost151c`），否则解码抛异常会**中断整轮 verify**，
拿不到"红哪几条"的读数。

## 五、Step 4 改名时必须同步的字面量清单（按 `rename-map.tsv` 现表）

⚠ 关键形状：`mihomo.common.*` **不是**统一降成 `mutsumi.base.*`——
`json`/`structure`/`yaml` 归 **schema**、`orderedmap`/`netip` 归 **base**。
所以这 9 处不能用"整串前缀替换"处理，必须逐条按表查最长前缀。
`apply_rename.py:76-88` 的 `longest_prefix()` 是从最长候选往下试（正确），
且字面量里的 token 是 `mihomo.common.structure.OptVal`（`<` 不属于 token），
命中 `mihomo.common.structure` 后尾串 `.OptVal` 原样保留 ⇒ 期望产物如下表。

| 位置 | 现字面量 | 改名后必须是 |
| --- | --- | --- |
| `marshal.cj:425`、`:566` | `"mihomo.common.json.JsonNull"` | `"mutsumi.schema.json.JsonNull"` |
| `marshal.cj:429` | `"mihomo.common.json.RawJson"` | `"mutsumi.schema.json.RawJson"` |
| `marshal.cj:495`、`:575` | `"mihomo.common.structure.OptVal<"` | `"mutsumi.schema.structure.OptVal<"` |
| `structure.cj:365` | 同上（FQN 半） | `"mutsumi.schema.structure.OptVal<"` |
| `structure.cj:377` | `"mihomo.common.orderedmap.OrderedMap<"` | `"mutsumi.base.orderedmap.OrderedMap<"` |
| `rawconfig.cj:590`/`:592` | `"mihomo.common.netip.Prefix"` / `".Addr"` | `"mutsumi.base.netip.Prefix"` / `".Addr"` |
| `rawconfig.cj:591`/`:593` | `"Prefix"` / `"Addr"`（简单名） | 不动 |
| `structure.cj:365`/`:377` 简单名半 | `"OptVal<"` / `"OrderedMap<"` | 不动（但见结论 1：它们本来就不命中） |

⇒ 改名腿的收口判据：Step 4 之后 `t_fqn182` 17 条全绿 + `gate.py --prefix mutsumi` 的
`fqn_reflection_sites` 与 `fqn_vector_verify_coverage` 计数与本档一致（本档即对照起点）。
`apply_rename.py:185-224` 的 selftest 能自证 `"{pk}.OptVal<"` 这类串会被改写，
但那是**改写器的自证**，不等价于运行期没退化——两者要一起看。

## 六、尚未闭合的缺口（批 180 补臂）

#1/#2/#4（`marshal.cj:425/429/566`）与 #8/#9（rawconfig + `structure:386`）本批只有覆盖面、
没有拔断臂 ⇒ "改名必坏"目前只是运行期绿读数，缺"改坏必红"的反证。
批 180 补：E 臂 `:425` 改坏（期望 B2 的 `j` 退化）、F 臂 `:429` 改坏（期望 B2 的 `r` 退化）、
G 臂 `:566` 改坏（期望 B5 键冒出）、H 臂 `rawconfig:590/592` 的 FQN 键改坏（期望 C3 红而 C4 绿，
用来正面证明双保险不对称）、I 臂 `:591/593` 简单名键同改坏（期望 C3/C4 齐红，证明兜底不是无条件存在）。

⚠ 落 E–I 前先改 `nc182.sh` 两处，否则会在**还原**环节出事而不是判据环节：
① 备份清单现在只有 `$MAR`/`$STR` 两件（`nc182.sh:157` 的 `cp -p "$MAR" "$STR" "$BAK/"`，
还原比对待在 `:145` 的 `for pair in "marshal.cj:$MAR" "structure.cj:$STR"`），
H/I 臂动的是 `src/config/rawconfig.cj` ⇒ 两处都要加，`landed()`（`:134-141`）也要加对应锚点，
否则注入态残留在树上（坏法是 `RegisterTextDecoder` 键失配，静默而非崩溃，正是本档第 8 行的形状）；
② E/F/G 三臂与 A/B 同动 `marshal.cj`，`arm_target()` 已覆盖，但 **H/I 要新分支**，
且 `arm_set()` 的期望红集合要按可达路径重算（H 只红 C3、I 红 C3+C4），别照抄本批 C/D 的形态。
E/F 都落进 B2 是同一条判据（它把 `j`、`r` 写在一起）⇒ 红集合相同并不矛盾，
区分靠"注入的是哪一臂"；若将来要拆成两条判据，判据数会从 17 变 18，
`WANT182`/`WANT_FULL`/本档基线行与 `AGENTS.md` 要一起改（别只改面）。
