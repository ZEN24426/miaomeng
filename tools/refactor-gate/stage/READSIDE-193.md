# 批 190 主线工单 READSIDE-193（挂账 #107 / 计划 Step 3-② 后半）：热路径读侧改走 `currentSnapshot()`

取证时刻：2026-12-20 18:4x，HEAD=`7f64c8c`（批 190 预备），`src/tunnel/tunnel.cj` **1337 行 / sha12 `581983240380`**。
行号一律**现取**（坑 644/648①）；本件只写"改哪里、会撞哪些判据、达不到前提就停"，不含已批准的实施。

## 0. 一句话主张

批 188 立了不可变 `RuntimeSnapshot` 与六处写侧发布，但**读侧一行没动** ⇒ 今天每条 TCP 连接/UDP 会话
仍在**五次取 `configMux`**。本批要把读侧换成 `currentSnapshot()`（原子 load、无锁），
并**同轮**交出 A/B 证据——红线①：**没有可测的 A/B 前提就不许动数据面**，所以本工单第 3 节是**闸门**而不是附注。

## 1. 现取事实（我自己复验过的）

- `currentSnapshot()` 在 `tunnel.cj:232-234`，内部是 `CURRENT.load()`，`CURRENT` 是
  `AtomicReference<RuntimeSnapshot>`（`:227`）⇒ **不持锁**；`src` 内调用点现取 **0**
  （只有 `:229` 注释与 `verify/src/t_snapshot190.cj`、`gate/teeth190a.sh` 引用）⇒ 确是批 188 留的口子。
- 快照九字段（`:84-92`）由 `snapNowLocked`（`:244-249`）从 `tunnelState` 一一对位拷入 ⇒ **字段不缺**，
  缺的是**访问器形状**：只给了 `ruleAt/ruleCount` 这类逐项口，没有 `getRulesLocked` 需要的整表口、
  也没有 `currentDispatcher` 需要的裸 `Option<sniffer.Dispatcher>`。
- `configMux.lock()` 全文现取 **20 处**：`327 339 349 356 365 375 387 399 412 421 429 440 453 480 487 583 653 688 698 771`。
  其中**每连接必经**的读点是 `440`(`currentMode`) / `480`/`487`(嗅探位) / `583`/`653`/`688`/`698`(取表口) / `771`(`scanOnce` 锁窗)；
  冷/ctl 侧是 `338 IsSniffing` / `348 Rules` / `355 Listeners` / `374 ProxiesFn` / `386 ProvidersFn` / `398 RuleProvidersFn`。
  `matchRules` 是 `:731` 的调度器（批 187 已把拨号与 `Close()` 搬锁外），`scanOnce:770`、
  `scanRulesLocked:807`、`getRulesLocked:852`、`directOrError:794` 是锁窗内的实际取表者。
- 消费侧：`src/hub/route/rules.cj:35` 与 `:107` 走 `tunnel.Rules()`（**返回 `state.rules` 原引用**，
  这条语义被 190A 钉着，见 §2）。

## 2. 会撞的判据（**这一节决定本批的形状，抄批 189 的方向必红**）

**必须换 sha（面要跟行为走，不是"补面"）**

| 件 | 现锚 | 撞在哪 |
|---|---|---|
| `verify/src/t_matchlock189.cj`（189A，**202 行 / `59634405ec69`**） | `:116 check("189 probe blocked while scan holds lock", held.load(), false)` | 这条钉的是"**扫描窗口内抱着 configMux ⇒ 探针拿不到**"。读侧一旦走快照，锁窗消失 ⇒ 探针拿得到 ⇒ **该条当场红**。改法是把主张**反过来**（扫描走快照 ⇒ 探针畅通），并保留"若改回持锁扫描必须红"的反证臂 |
| `verify/src/t_snapshot190.cj`（190A，**313 行 / `756aa1daa8a8`**） | `:293 check("190 match resolves via locked path", …)`；组 4 的锁窗内对拍（`:252-267` `snapProbe`） | "匹配经锁路径"这句在改造后是**假话**；组 4 的"锁窗内走锁的口拿不到、走快照的拿得到"要重新定义（没有锁窗就无从对照） |

⇒ AGENTS 里"旧面 185A/189A/190A 三 sha 一字不换"这条**从批 190 起对 189A/190A 失效**，
185A（`aff532c3dbb6…`，marshal 面）仍不换。换 sha 时必须同步改面号尺（189A 八组尺、190A 六组尺 3/12/4/5/7/4）
与 `records/` 登记，且**换面与换 src 同批**（批 186 那种"动 src 而面零字节 ⇒ 新挂账 #176"就是反面教材）。

**必须零动**

- `gate/order191.py` 的 WANT 六函数集 + 行级 `publishSnapshot(snap)` == **6**（`order191.sh:79-80`、
  `close192.sh:488-491` 消费）：**读侧改造不许新增/移动发布点**，也不许把 `publishSnapshot` 搬回锁内。
- `gate/teeth190a.sh:165-176` 的 A8 锚（`check("190 match no err"…)`）：若我在读侧引入锁外 `publishSnapshot`
  或改了这条 check 的文本，A8 会**因错因红**。
- 锁账三件：`lock_total 730`、`lockdial_total 0` 且 `sites=[]`（**新增即红**，AGENTS 口径）、`files 481`。
  读侧改造会让 `configMux.lock()` 的 20 处**降下来** ⇒ `lock_total` 会漂 ⇒ 这是**预期漂离**，
  必须在 close 腿带 numstat 出处走**归因放行**（坑 637），并把新值写进下批基线（不能沿用 730 当"零动"判据）。
- `tunnel.cj` 的 `.lock()` 计数 25 同理：本批**该漂**，漂多少由现取。

**需要随批改锚（不是判据，是常数）**：`order191.sh:78 EXPECT_TUNNEL_SHA`（现 581983240380）、
行数锚（现 1337）、`records/tree193.manifest` 对应行、AGENTS 的 `[GUARD] sha12=…` 串。

## 3. 红线① 的闸门：**先测上界，再决定动不动 src**

现成性能腿测不到这件事——`gate/gperf85.sh:4-8` 自己写着：`/home/zen/cjtmp/perf167/cfg/*.yaml` 里
`rule-provider` 与 `anytls` 各出现 **0 次** ⇒ gperf 的 dl/up/udp/lat 四腿**一行都不执行 `matchRules`**，
"四腿无退化"对本批不构成证据（坑 511 同族）。`gperf85.sh` 的 `rs` 腿虽然造了 rule-provider 连接，
但它自己的定性是"**覆盖 + 粗保护**"：规则匹配每连接一次，而每连接总成本 ms 级，
省几对 `lock/unlock` 是几十 ns 量级 ⇒ **3% 级结论出不来**（坑 510：别拿低分辨力腿证小效应）。

所以本批第一步是**建尺子，不是改代码**：

1. 写 `stage/bench193.cj`（照 `stage/bench95.cj` / `bench81.cj` 的形状：多臂、**同轮交替**、
   不带参跑全部臂、带参只跑一臂、末行印 `SINK=`），臂至少三条：
   - `lock5`：模拟现树"每连接五次 `configMux.lock()/unlock()`"（含一次引用赋值）；
   - `load1`：一次 `AtomicReference<RuntimeSnapshot>.load()`；
   - `mixed`：五取锁 + 一次遍历 `ruleCount/ruleAt` vs 一次 load + 同样遍历（把"取表"开销与"取锁"开销分离，
     否则量的是两件事的和）。
   驱动 `gate/mb193.sh`：必须 root 启动、内部 `runuser -u zen` 调 `cjc`（坑 514/529），
   且**开跑第一动作印 `$O` 并断言落点**（坑 656 新规矩）。
2. **上界换算**：`每连接可省 ≈ (lock5 − load1)`，再乘以"每连接总成本"实测值给出百分比。
   判定门：若上界 **< 微基准噪声底**（同轮配对方差），则**本批不动数据面**，
   改做别的（候选：#71 越界边 30 条处置、#176、Step3-⑤ 推流取消位），并把"读侧收益低于噪声底"写成定案——
   **这本身是有价值的结论**，比硬上一次改不动的读侧强。
3. 若上界可测：才按 §4 施工，性能栏 = **`mb193` 微基准为主证 + gperf 四腿为"不退化"旁证**，
   符号相反时必须先定案再写性能栏（批 173 的 #105 教训）。

## 4. 施工顺序（闸门通过后）

⓪ 建尺子（§3.1）+ 上界定案 → ① 补快照访问器（整表口 + 裸 `Option<sniffer.Dispatcher>` 口，纯新增，行为零动）→
② 读侧改走快照：`scanOnce` 的锁窗 `:771-788` 拆掉，`getRulesLocked`/`scanRulesLocked`/`directOrError`
改收快照参数（参数沿调用链下传，**被调函数内不许再 load 第二次**，`:229-231` 的硬规则）→
③ 同批改 189A/190A 两张面（**sha 必换**）+ 反证臂（把读侧改回持锁 ⇒ 新面必须红；否则尺子没牙，坑 489）→
④ 全量三轮（基线可能 ±N：面改动作废/新增 check 会带数，估数前先 grep 批 189 的 `full*.log`）→
⑤ 三工程重建 + 工件 + `SHA256SUMS`（本批工件**必须漂离**，方向同批 186/187/188）→
⑥ `step193 → close193 → art193` 链（顺序耦合，坑 649；`art193` 印计数带尺名，坑 655）→
⑦ 文档四件 + AGENTS 换锚（189A/190A 新 sha、`lock_total` 新值、`tree193.manifest`）→ commit。

## 5. 未证实项（按"待核"处理，不得写进判定行）

- 调研 agent 报的 `:686`/`:698`/`:1016-1161` 等分散行号，我只复核了 `configMux.lock()` 的 20 处总账与
  §1 里点名的函数首行 ⇒ 施工前逐条 `grep -n` 现取，不抄本报告。
- "每连接五次取锁"这个说法来自 `:229-231` 的注释（批 188 自己写的），**注释会烂**（坑 647）：
  实际次数要由 `mb193` 的调用计数或 `ltrace` 级探针实测后再进文档。

## 6. 闸门结论（批 190 实测；**§4 的施工顺序整节不启动**）

判定门是开跑前写死的（§3），跑完不挑口径。实跑 `gate/mb193.sh` 出：

```
闸门：上界 119 ns/连接 在 T=10µs 档 = 1.190% vs 门限 3.0% ⇒ 低于 gperf 分辨力 ⇒ 本批不动数据面（红线① 前提不成立）
MB193: OK 六臂齐、每连接同值自证通过、上界 119 ns/连接
```

⇒ 走 §3.2 的第二分支：**src 零改动**，§4 的 ①~⑦（补访问器、拆 `:771-788` 锁窗、改 189A/190A 两张面、
换工件、`step193/close193/art193`、AGENTS 换锚）**本批一律不做**；两张面 sha 仍不换、`lock_total 730`
与 `tunnel.cj .lock() 25` 不动、工件不重建。尺子与结论入仓见 `records/READSIDE-193-107.md`
（四件 sha256-12 为准：`stage/bench193.cj` `da6a4337548e`、`gate/mb193.sh` `3c4e0b9d7896`、
`gate/mb193judge.py` `0e88f2aa9eef`、`gate/teeth193.sh` `8a15ae9a030b`；本仓 "sha12" 标签历来是
`sha256sum | cut -c1-12`，初版此处误用 sha1sum，已按坑 655 更正；反证腿 `TEETH193: OK 臂数 6`）。

§5 的两条"待核"随本节作废：`configMux.lock()` 的 20 处总账只用于说明现状，不再有改动要跟它对齐；
"每连接五次取锁"由尺子按**形状**镜像（五处独立锁窗），其真实次数不再是任何判据的前提。

新认两条（不属本工单，已另立）：读侧持锁把写侧发布**饿死**（定速档同窗口完成连接 148 万 vs 1180 万，
~8×）归 #107 续账；取表 ≈3.0µs/连接 ≫ 取锁 ≈110–150ns ⇒ 读路径成本不在锁上，见记录件 §七。
