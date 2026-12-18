# #120 基线重定（Step 3 归属改判之后）—— 2026-12-18 20:07

## 为什么必须重定，又为什么不能"顺手"重定

`judge.py` 的 G1 首判是「`facts.boundary_violations` 相对基线有没有**新增**」。
而 `boundary_violations` 的定义是 `mod[a] ∉ CTL_SIDE ∧ mod[b] ∈ CTL_SIDE`（`bound.py:34`）——
**它随 `modules.map` 变，不随代码变**。本批 `modules.map` 改了 10 个包的归属，于是：

- 拿 Step 1 的 `baseline.json`（de040cf，越界 34）比现树 ⇒ 报 2 条"新增越界"，但代码一行没退步（**假红**）；
- 反过来若不写本件就重定基线 ⇒ 把"越界数下降 4 条"当成进展入账（**假绿**，坑 466/499 同族）。

⇒ 顺序固定为：**先算清"尺子账"，再重定基线**，两份判定日志都留档（坑 528/551）。

## 一、三份读数（同一棵树 / 同一把尺子 两个轴分开取）

| 读数 | 代码树 | map | G1 越界 |
|---|---|---|---|
| Step 1 基线 | de040cf | HEAD（改判前） | 34 |
| 现码树 + 旧 map | acbf6dd + 工作树 | HEAD（`git show HEAD:…/modules.map` 复算） | **34** |
| 现码树 + 新 map | acbf6dd + 工作树 | 工作树（本批） | **30** |

**关键结论：批 174（provider 关旧）+ 批 175（/logs 摘订阅）这两刀，在 G1 越界判据上减了 0 条。**
34 → 30 的净 −4 **全部来自 map 改判**。这两刀的性质是"资源泄漏闭合"，本来就不动跨层边，
所以这不是缺陷而是事实——但台账若写成"越界 34 → 30"而不注明尺子效应，就是给下一次改判开了抹账的口子。

## 二、尺子账（逐条，`bound.py --against` 同口径）

本批改判的 10 个包：`adapter`→outbound、`common.callback`→contract、`common.convert`→mortis-ctl、
`component.memory`→base、`component.profile[.cachefile]`→core、`component.resource`→core、
`listener.auth`→core、`ntp[.ntp]`→core。

消失 6 条（**没有一条是代码还债**）：

| 消失的越界边 | 机制 |
|---|---|
| `adapter.provider → adapter` | 被引包 `adapter` 由 `mortis-ctl` 划到 `mutsumi-outbound` ⇒ 出了 ctl 侧，不再算越界 |
| `adapter.provider → component.resource` | 被引包 `component.resource` 由 `mortis-ctl` 划到 `mutsumi-core` ⇒ 同上 |
| `rules.provider → component.resource` | 同上 |
| `component.geodata → component.resource` | 同上 |
| `tunnel.statistic → component.memory` | 被引包 `component.memory` 由 `mortis-ctl` 划到 `mutsumi-base` ⇒ 同上 |
| `common.convert → common.json` | 引用方 `common.convert` 划进 `mortis-ctl` ⇒ 与 `common.json` 同侧，越界定义不再覆盖"控制面内部"的这条边 |

新增 2 条（**也不是代码退步**，是尺子在另一头变紧）：

| 新增的越界边 | 机制 |
|---|---|
| `adapter → common.json` | 引用方 `adapter` 从 `mortis-ctl`（其出边不计）搬到 `mutsumi-outbound`（数据面）⇒ 它指向 ctl 侧 `mutsumi-schema` 的边开始计数 |
| `adapter → common.structure` | 同上 |

⇒ 改判把 `adapter` 承认为数据面件，代价是它原有的 2 条出边进入台账；收益是 4 个"控制面成员"
（`adapter`/`resource`/`memory`/`profile`）承认为数据面件后，指向它们的 5 条边不再计数。
**这两侧都是重划边界，不是消边**。真正消边要等 Step 3 的接缝改造（工单 §二 11 条 / §六 2 条）。

## 三、重定动作与留档

```sh
runuser -u zen -- /home/zen/cjtmp/gate/run_gate.sh baseline    # 连采 2 次自洽 → out/baseline.json → check
```

- `facts[b1]`/`facts[b2]` 两次采集 `SELF-CHECK diff keys: none`（head=acbf6dd、142 包、locks=730、viol=30）；
- 新基线下的 `check g1,g2,g3`：**VERDICT: GREEN**（G1 PASS、G2 PASS、G3 仍 WARN=`OptVal` 未覆盖，属 #70 结转，与本批无关）
  → 原文见本文第六节附录（磁盘件 `check.baseline120.log`，`.log` 不入库）；
- 旧基线下的 `check`：**VERDICT: RED（G1 那 2 条假红）** → 原文见本文第六节附录（磁盘件 `check.vs-step1-baseline.log`，`.log` 不入库），
  本文第二节就是它的逐条说明；
  ⚠ 之所以把日志**原文抄进本件**而不是只写文件名：仓库 `.gitignore:8` 排 `*.log`，
  "留档 X.log"这类引用在 clone 出来之后是打不开的空指针（坑 555）。判定日志这种几 KB 的关键凭据，
  口径应是"要么改扩展名入库，要么原文进 md"，不能只留一个路径。
- 旧基线本体另存 `baseline.step1-de040cf.json`（Step 1 验收凭据，不覆盖、不改写），
  `baseline.json` 换成本次的 30 条版。此后各批的 G1 下降都以新基线为起点，且**任何再次改 `modules.map`
  都必须重走本件**（先算尺子账，再重定，两份日志分别留档）。

## 四、本件顺带修掉的门禁自身缺陷（坑 553）

`run_gate.sh` 的 `check` 分支以前是 `python3 judge.py … | tee log`：管道退出码取自 `tee`，
于是 **`run_gate.sh check` 恒返回 0**，而 `baseline` 分支里唯一的闸门
`"$G/run_gate.sh" check g1,g2,g3 || exit 1` 就从来没咬过——RED 也能落基线。
现改为传 `${PIPESTATUS[0]}` 并额外要求日志里有 `^VERDICT: GREEN` 标记行，二者缺一即 rc=1。
复验：拿旧基线跑 `check` → `rc=1`（修前是 rc=0）；拿新基线跑 `baseline` → rc=0 且日志 GREEN。

## 五、台账编号自证（坑 554，本件编号的出处）

本件叫 **#120** 是账实的：`#119` 是 map 改判（工单 §六 的下限实测），改判之后才谈重定基线；
`#121`（ghost 残差回查）/`#122`（3/5 行方案裁决）/`#123`（剩余接缝落地）排在其后。
⚠ 收盘时发现**这批编号在另一份并发台账里被征用为别的条目**，且本批同类条目曾拿到 `#174/#175` 号
⇒ 单引编号不可寻址。此后约定（已写进 `tracking/ISSUES.md` 坑 554）：结转**编号 + 一句话标题同写**，
引用前先验标题。本件涉及的三句硬约束，按标题读而不是按编号读：

- **裁决未出之前**：不改 `modules.map`、不改 rename-map、不开 Step 4 改名；
- **任何再次改 `modules.map`**：必须重走本件（先算尺子账，再重定基线，RED/GREEN 两份日志分别留档）；
- **G1 越界下降的记账**：先分清"代码还债"与"尺子搬家"，只有前者能写进批次进展。

## 六、两份判定日志原文（坑 555：凭据进文，不留路径）

新基线下 `run_gate.sh check g1,g2,g3`（`VERDICT: GREEN`，即本批基线的入账凭据）：

```
facts[b1] head=acbf6dd branch=mutsumi files=475 pkgs=142 locks=730 viol=30
facts[b2] head=acbf6dd branch=mutsumi files=475 pkgs=142 locks=730 viol=30
SELF-CHECK diff keys: none
baseline -> /home/zen/cjtmp/gate/out/baseline.json (20:07:31)
facts[cur] head=acbf6dd branch=mutsumi files=475 pkgs=142 locks=730 viol=30
[PASS] G1-boundary
    . .lock() 730 -> 730
[PASS] G2-shape
    . toString-eq 18 -> 18
[WARN] G3-contract
    - S1 缺口：FQN 向量在 verify 无覆盖 ['OptVal']
VERDICT: GREEN  legs=3 red=0  head=acbf6dd branch=mutsumi dirty=True
```

同一棵现码树套 **Step 1 旧基线**（de040cf，越界 34）的 `check`（`VERDICT: RED`，即第一节那 2 条假红）：

```
facts[cur] head=acbf6dd branch=mutsumi files=475 pkgs=142 locks=730 viol=30
[FAIL] G1-boundary
    - 新增数据面->控制面跨层边 2 条：['mihomo.adapter -> mihomo.common.json', 'mihomo.adapter -> mihomo.common.structure']
    . 已消除跨层边 6 条
    . .lock() 734 -> 730
[PASS] G2-shape
    . toString-eq 18 -> 18
[WARN] G3-contract
    - S1 缺口：FQN 向量在 verify 无覆盖 ['OptVal']
VERDICT: RED  legs=3 red=1  head=acbf6dd branch=mutsumi dirty=True
```

读这两段要注意三点：① `dirty=True` 是本批工作树有未提交改动（改判与面件），所以 head 仍写 `acbf6dd`
——重定基线发生在 commit 之前，这是 #120 的顺序定义而非异常；② 两份的 `viol=30` 相同而结论一绿一红，
差别只在 `--baseline` 取哪件，正是"尺子 vs 代码"的分离证据；③ `.lock() 734 -> 730` 那行出现在 **RED** 件里，
它是 Step 1 基线的累计差（批 170 #79 的还债），**不是本批新增**——把它抄进批次进展就是错账（坑 551）。
