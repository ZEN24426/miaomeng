# 批 185 ② #163 R2 边权棘轮（`mortis-ctl` 反向伸进数据面只许减不许增）

跑于 2026-12-20 03:1x–03:3x，台架 `/home/zen/cjtmp/gate/`，全程 **zen 身份**（`runuser -u zen`）。
依据：票 19 采纳口径 + 微内核红线②（`mortis-ctl` 不得越权阻塞核心）。
与既有判据的方向互补关系：`boundary_violations` 管「数据面不许 import 控制面」，本条管
「控制面别把触手伸得更深、或换个门继续伸」——前者只盯反向 import 的**存在性**，后者盯**边权与包对集合**。

## 一、改动两件（台架 ↔ 仓内已 `cmp` 逐字节一致）

`gate/gate.py`（采集层交出口径，#163）：`out` 字典在 `module_edges` 之后新增

```python
"ctl_side": sorted(CTL_SIDE),
```

理由：方向判定需要「哪些模块算控制面侧」这个集合。写死在 `judge.py` 里会变成两处口径各自漂移
（`gate.py:21` 一改、`judge.py` 不知道 ⇒ 棘轮静默换向）。

`gate/judge.py`：新增 `CTL_MODULE = "mortis-ctl"` 与 `ctl_reach_delta(facts_me, base_me, ctl_side)`
（`judge.py:32-62`），接在 g1 段 `schema_import_sites_from_data` 之后（`judge.py:158-167`）：

- `pkg_edges` **上升** ⇒ FAIL「R2 ctl 边权上升」；
- 出现基线里没有的**包对** ⇒ FAIL「R2 ctl 越权新增包对」（这条专治「总边数不变、换条路继续伸」）；
- 目标模块 ∈ `ctl_side`（如 `mortis-ctl->mutsumi-schema`）⇒ **不判**（控制面内部连通不是越权）；
- 收窄/整组消除 ⇒ 只出 NOTE「须重定基线」，**不自动改基线**（否则棘轮会一直报旧账，且改基线必须是显式动作）；
- facts **缺 `ctl_side`**（旧采集件）⇒ FAIL「R2 无法判定」，**不静默跳过**——
  静默跳过等于「凭空少一条判据」，与 #162 修的 allowlist 缺失同形（坑 466/489 家族）。

`LEG_KEYS["g1"]` 同步补 `"module_edges", "ctl_side"`（注：`LEG_KEYS` 目前仍是**定义无引用的死代码**，
接线成存在性断言另计，见 §五）。

## 二、尺子没变（先自证再谈牙）

```bash
runuser -u zen -- python3 /home/zen/cjtmp/gate/gate.py --root /home/zen/MiaoMeng/miaomeng \
  > /home/zen/cjtmp/gate/out/facts.188.pre.json
```

`out/facts.188.pre.json` vs 上批 `out/facts.187.json`（提取式：两键集差 + 逐键值差）：

```
键集合差: ['ctl_side'] []          # 只多一个新键
值不同的键: ['head']               # 936af9b -> 9ddf81e（提交推进），其余 45 组 module_edges 全等
files 481 / pkg_edges 789 / module_edges 45   # 两件相同
```

⇒ 本批**没换尺子**（批 179 的 #120 那类「尺子变了」型基线漂移已排除）。既有键
（`lock_total` / `xsync_*` / `module_edges`）一律不动，符合 `probe161/NOTES.md` §六 口径。

## 三、R2 基线现值（独立复现，与票 19 自报值逐字相符）

提取式：`python3 -c` 读 `out/baseline.json` 与 `out/facts.188.pre.json` 的 `module_edges`，取 `mortis-ctl->` 前缀。
两边 **9 组逐组相同**（170 边 / 97 对；其中**纳入棘轮的 8 组 = 151 边 / 89 对**，`->mutsumi-schema` 那
19 边 / 8 对被方向过滤排除），故「等值臂」为绿：

| 组 | `pkg_edges` | 包对数 | 是否纳入棘轮 |
|---|---|---|---|
| `mortis-ctl->mutsumi-base` | 45 | 19 | ✔ |
| `mortis-ctl->mutsumi-core` | 43 | 32 | ✔ |
| `mortis-ctl->mutsumi-contract` | 19 | 8 | ✔ |
| `mortis-ctl->mutsumi-schema` | 19 | 8 | ✘（目标 ∈ `ctl_side`，控制面内部） |
| `mortis-ctl->mutsumi-log` | 16 | 7 | ✔ |
| `mortis-ctl->mutsumi-outbound` | 11 | 9 | ✔ |
| `mortis-ctl->mutsumi-inbound` | 7 | 6 | ✔ |
| `mortis-ctl->mutsumi-resolve` | 7 | 5 | ✔ |
| `mortis-ctl->mutsumi-geo` | 3 | 3 | ✔ |

**基线整体仍是 48 组、现树 45 组**（`mutsumi-contract->mutsumi-core`、`mutsumi-proto->mutsumi-inbound`、
`mutsumi-schema->mutsumi-core` 三组已在历批收窄中消失；另有 9 组非 ctl 出向边权漂移，如
`mutsumi-proto->mutsumi-base` 172→176、`mutsumi-core->mutsumi-contract` 63→67）。
⇒ 口径写清楚：**R2 只盯 `mortis-ctl` 出向、目标非控制面侧的组**；其余组的边权归 #113/#123 的割处置与
`STEP3-cut-edges.md` 跟踪，本批不因它们变红。要不要把 R2 扩到「任意模块出向」是另一个决定（§五）。

## 四、七臂反向对照（`gate/teeth163.py`，全部实跑，rc=0）

```bash
cd /home/zen/cjtmp/gate
runuser -u zen -- python3 teeth163.py                                    # 台架副本
runuser -u zen -- python3 /home/zen/MiaoMeng/miaomeng/tools/refactor-gate/gate/teeth163.py \
  /home/zen/cjtmp/gate/out                                               # 仓内副本（同一 out）
```

每臂只改 `module_edges` / `ctl_side`，其余键不动 ⇒ 变红只能来自 R2。实测：

| 臂 | 注入 | 期望 | 实测 | 红话术 / NOTE |
|---|---|---|---|---|
| ① equal | 不注入 | 绿 | **GREEN** rc=0 | 0 条 R2 行 |
| ② edge_up | `->core` 边 43→44 | 红 | **RED** rc=1 | `R2 ctl 边权上升 mortis-ctl->mutsumi-core：43 -> 44（红线②只许减）` |
| ③ pair_swap | 边数不变、删 1 对加 1 对新包对 | 红 | **RED** rc=1 | `R2 ctl 越权新增包对 1（… 43->43 边）：['mortis-ctl.x->mihomo.NEWDOOR']` |
| ④ narrow | 边 43→42、消 1 对 | 绿 + NOTE | **GREEN** | `R2 … 收窄：边 43->42，消除包对 1 […] ⇒ 须重定基线` |
| ⑤ group_gone | 整组删（`->geo` 3 边/3 对） | 绿 + NOTE | **GREEN** | `R2 mortis-ctl->mutsumi-geo 整组消除（3 边 / 3 对）⇒ 须重定基线` |
| ⑥ ctl_internal | `->mutsumi-schema` 边 +3 | 绿（不许假红） | **GREEN** | 0 条 R2 行 |
| ⑦ no_ctl_side | 删 `ctl_side` 键 | 红 | **RED** rc=1 | `R2 无法判定：facts 缺 ctl_side（旧采集件）⇒ 用新 gate.py 重采 facts` |

```
臂数 7 通过 7 失败 0
```

整体判决（不带注入，全三条腿）：

```
[PASS] G1-boundary / [PASS] G2-shape / [PASS] G3-contract
VERDICT: GREEN  legs=3 red=0  head=9ddf81e branch=mutsumi dirty=True
```

（`dirty=True` 是 `tools/refactor-gate/` 自身的未提交改动：`gate.py` `judge.py` `teeth163.py`
`rename-map.tsv` `records/REALNEST-185.md`；`git status --porcelain src` **为空**，src 零改动。）

**臂设计教训（写进记录，别改第二次）**：④⑤ 第一版判「绿 ⇒ 不许有任何 R2 行」，于是把
「收窄 NOTE」误判成 BAD——NOTE 与 FAIL 共用 `- ` / `. ` 前缀，断言必须**分栏**取
（本脚本 `run()` 已按 `- `=fails、`. `=notes 分开）。「期望绿」有两类：
**该出账的**（④⑤ 须含「须重定基线」）与**该安静的**（⑥ 不许出任何 R2 行），不能合并成一个期望。

## 五、结转（不阻塞本批出货）

1. `judge.py:11-24` 的 `LEG_KEYS` 仍是死代码（定义但全仓零引用）。把「本腿需要哪些 facts 键」
   接成进入 `judge()` 前的**存在性断言**，才能让所有腿都享受臂⑦ 那种「缺键即红」——
   现在只有 R2 一处有这个防护。已另立挂账任务。
2. `out/baseline.json` 尚无 `ctl_side` 键（判定只用 facts 侧，故不影响）；下次显式重定基线时一并写入。
3. 收窄后的**重定基线动作是显式的**（④⑤ 只出 NOTE）：`baseline_run.sh` 重采后须人工核 NOTE 列表，
   把「须重定基线」逐条落账，不许让棘轮长期报旧账——报旧账的棘轮等于没有棘轮。
4. 是否把 R2 从「`mortis-ctl` 出向」扩到「任意模块出向、只许减不许增」待定：§三 已实测现树有 9 组
   非 ctl 边权在涨（`mutsumi-proto->mutsumi-base` +4 等），扩了立刻要 9 条账；本批不扩，
   留给 #167 文档收口时和 Step 3 割处置一起定口径。

## 六、词法口径衔接（#161 → #163）

R2 吃的是 `import` 行与模块归属（`modules.map` 最长点分前缀），**不涉及** `.lock(` / `Dial(` 这类
行内正则；`probe161/NOTES.md` §四 的 16 行注释诱饵里 `ctl_import` 三口径均为 **0**
（`^import\s+mortis\.ctl` raw=0 / linecut=0 / code=0）⇒ 本判据无假红源，不强制过 `strip_cj`。
但 #164 / #165 两条哨兵（`Dial` 147→146、`socket(` 8→3、`fork` 2→0）**必须**先剥离再匹配。
