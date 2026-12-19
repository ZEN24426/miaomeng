# CA 票 2（只读盘点）：verify 面里"手工构造映射喂解析器"的站点清单

## 背景（自足，不依赖任何对话历史）

这是一套用仓颉（Cangjie）语言实现的 Clash 类代理 mihomo。代码在两棵树里：

- `/tmp/ca-sbox/work/mm`：产品源码（包名 `mihomo.*`，入口 `src/`）
- `/tmp/ca-sbox/work/verify`：回归测试面（包名 `verify`，`src/t_*.cj`，判据函数都调 `check(名字, 实测, 期望)`）

我们刚定案了一个真实缺口（内部编号 #36）：

- 配置装载走 `config.UnmarshalRawConfig` → `yaml.UnmarshalOrderedWithPos`，**保序**解析 ⇒ 嵌套映射块的运行时类型是
  `mihomo.common.orderedmap.OrderedMap<String, Any>`，**不是** `std.collection.HashMap`；
- 产品代码 `mm/src/adapter/parser.cj` 旧写法是 `smuxRaw.getOrThrow() as HashMap<String, Any>`，对 OrderedMap 恒取不到值，
  且失败分支写成"静默跳过"⇒ 用户配了 `smux:` 却永远不生效，也不报错；
- **这个缺口活了很久没被抓到**，原因就在测试侧：不少判据是**手工构造一个 `HashMap`**（`HashMap<String,Any>()` 然后 `.add(...)`）
  直接喂给 `adapter.ParseProxy` / `provider.ParseProxyProvider`，天然绕开了真装载链，于是"嵌套类型不是 HashMap"这类缺陷测不到。
  已知例子：`verify/src/t_vmess.cj`、`verify/src/t_proxies166.cj`、`verify/src/t_provider.cj`。

## 你的任务（纯只读分析，产出一张可核对的表）

在 `/tmp/ca-sbox/work/verify/src/*.cj` 中找出**所有**"手工构造映射（或数组/标量）后直接喂给配置/代理解析入口"的判据点，
写出结论表到 `/tmp/ca-sbox/work/CA-T2-FINDINGS.md`。每行至少包含：

| 字段 | 要求 |
| --- | --- |
| 位置 | `文件:行号`，必须精确到调用那一行 |
| 面函数 | 所在的 `func` 名（例如 `tVmess()`） |
| 被喂的入口 | `adapter.ParseProxy` / `provider.ParseProxyProvider` / `config.Parse` / `config.UnmarshalRawConfig` / `structure.Decode` / 其它（写明） |
| 构造方式 | 手工 `HashMap().add` / 内联字面量 / 由真 YAML 文本解出 / 由 `UnmarshalRawConfig` 产出 / 混合 / 无法判定 |
| 是否走真装载链 | 是 / 否 / 部分 |
| 能否测到"嵌套类型"这类缺陷 | 能 / 不能 / 需人工看（写一句理由） |
| 依据 | 贴 2–6 行原文（含行号），不许凭印象转述 |

另外在表之前先写清你用的**分类口径**（"手工构造"到底怎么界定、边界情况怎么算），并在表末给出汇总计数：
走真链 N 条 / 手工 M 条 / 无法判定 K 条，以及"手工且喂的是带嵌套块的入口"（即真正的高危面）几条、分别是哪些文件。

## 纪律（违反即作废）

1. **只读**：不许修改、创建、删除 `mm/` 与 `verify/` 下的任何文件；不许运行 `cjpm`、不许跑构建或测试；
   唯一允许写的文件是 `/tmp/ca-sbox/work/CA-T2-FINDINGS.md`。
2. 每条结论必须能在现场核对（文件:行号 + 原文引用）。给不出引用的条目请标"未证实"，不要写成结论。
3. 分不清的地方就写"需人工看"并说明卡在哪，**不要用猜测填空**。
4. 报告用中文。
