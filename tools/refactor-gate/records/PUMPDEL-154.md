# #154 挂账：152A 的"先发后挂位"进程级投递腿，满载各红 1/60（历史 0 红，两例皆首次）

发现于 #152 的满载取证腿（`cjtmp/gate/load149b.sh`，ROUNDS=60，40 个忙等进程压 16 核）。
批 181 已收盘（`CLOSE184: OK 20:56:12`，全量三轮 `pass=15557 fail=0`），本条**不回改批 181**，
单独立项给批 182——它与 #148（reloads 前提）、#149（ign.moved 空头）共用同一批满载/安静腿的读数原件，
但判据彼此独立。

## 一、读数（原件：`out/load149b.r60a.log` + 逐趟 raw `out/load149b.rounds.r60a/`）

| 项 | 读数 |
| --- | --- |
| 趟数 / 峰值负载 | 60 趟跑满，load 从起手 3.67 爬到的 ~40 峰值（16 核） |
| 所用产物 | `cli=18892cc4410b`（35,335,080B）＝ 批 181 收盘 Z1 那个 sha，见 `records/IGNMOVED-149.md` §六 |
| 红趟 | **1**：r23（21:04:52，load=29.89）`pass=72 fail=1`，红集合恒 `[sig152.pump.proc.delivered]` |
| 红现场 | `sig152.pump.proc h0=5 sent=1 wait=40 hits=5 leader=true maskHere=true leaderBlk=true` |
| 绿趟对照 | r24 `h0=5 sent=1 wait=1 hits=6`（同参数、同负载段） |
| 新腿 `sig152.strand.*` | **60/60 绿**，`premis` 恒 1、`heals` 恒 1、`caught` 恒 0、`masked` 恒 false |
| 投递腿的两种模式 | proc 57 趟（红 1）/ thread 3 趟（r21、r44、r55，全绿 `wait=2 hits=6`） |

要点是 **`sent=1` 而 `hits` 在 40 轮 Poll 里一动不动**：信号发出去了（记账成功），却没有任何一次被 `Wait` 取走。
`wait=40` 是循环上限（`verify/src/t_signal152.cj:574`，`while ((pump.Hits() == h0 || procSent.load() == 0) && w < 40)`），
所以这不是"慢"，是**这一发彻底没进来**。

## 一之二、复跑轮（同产物、同参数、另 60 趟）：红的是**另一条**判据

原件 `out/load149b.r60b.log` + `out/load149b.rounds.r60b/`。判定行 `LOAD149B: NEEDS-LOOK 红趟=1 红集合=[sig152.lead.gate]`。

| 项 | r60a（首跑） | r60b（复跑） |
| --- | --- | --- |
| 红判据 | `sig152.pump.proc.delivered`（r23） | **`sig152.lead.gate`**（r36，21:10:29，load=35.97） |
| 投递腿 `wait` 分布 | 55×1 / 4×2 / **1×40** | **60×1**（未复现） |
| `lead` 的 `tries` 分布 | 55×1 / 3×2 / 2×3 | 53×1 / 4×2 / 2×3 / **1×5** |
| `lead` 的 `caught` | 60/60 true | 59 true / **1 false** |
| 投递腿模式 | proc 57 / thread 3 | proc 60 / thread 0 |

r36 现场：`sig152.lead.diag leader=true tid=1972461 pid=1972461 caught=false signo=0 tries=5 leaderBlk=true leaderIgn=true`。

**两件事据此成立**：

1. **`pump.proc.delivered` 是偶发不是常量**：同产物同参数复跑 60 趟 0 次 ⇒ 首跑那 1/60 只能算"在案首例 + 未复现"，
   不能升级成"必现"。合账 **120 趟里 2 条不同判据各 1 次**。
2. **`lead` 段那句"重发至多 5 次必收到"的前提，被满载证伪了**。`t_signal152.cj:208-211` 的原文是：
   > 一发"进程级 kill + 之后才挂等待位"有极小概率被内核丢掉（60 轮实测 1 轮：leader=true、leaderBlk=true、
   > leaderIgn=true 却没取到）。这正是第 7 条那个窗口的真实形态，产品的答案是"操作员会重发"，
   > 所以回归照同样的时序重发至多 5 次：组长那一侧必须重发内收到……

   r36 就是"leader=true、leaderBlk=true、leaderIgn=true、**连发 5 发全空**"。
   而 `tries≥2` 在两轮里各占 5/60 与 7/60 —— **重发次数分布有长尾**，不是"极小概率"那个量级。
   所以 `lead.gate` 与 `pump.proc.delivered` 是**同一个洞的两张脸**：
   两段的时序都是"先发后挂位"（`lead` 段每次 `SelfSignal()` 紧跟一次 `p.Wait()`，发的那一刻必然**不在**
   `sigtimedwait` 里），于是"重发 N 次"只是把单次丢失概率压成 N 次连丢，**没有把窗口关掉**。

   ⇒ 本工单的处置对象从"一条判据"扩成"**152A 里所有采用『先发后挂位』时序的进程级投递腿**"（`lead` 段 + `pump` 段），
   §四 的观测件要同时挂到两段。

## 二、红率凭据要说得比"历史没红过"更窄

- **能说的**：`^FAIL` 行在历史四条腿里是全收的（抽取式 `grep -E '^pass=|^FAIL|sig152.pump.diag|sig152.ign.diag'`），
  合计 **230 趟满载/安静（30+30+20+150）里 0 条** `sig152.pump.proc.delivered`；全量三轮（`out/g0_r*.log`）也 0 条。
  ⇒ r23 是**在案首例**。
  同口径复算 `sig152.lead.gate`：四条历史腿 + 全量三轮同样 **0 条**（实测 `grep -c '^FAIL sig152\.lead\.gate'`
  七份日志全 0）⇒ r36 也是首例。**两条判据的历史红率都是 0/230，本次各出 1/60。**
- **不能说的**：这四条历史腿**一条 `sig152.pump.proc` 的 diag 行都没收**（上面那个抽取式里就没有这一项，
  实测 `grep -c 'pump\.proc' ` 四份日志全 0）。所以"wait 从未用满"这句**没有出处**，只能引到本次 60 趟。
  这正是坑 597 的同一个形状：*收得到 FAIL 行 ≠ 收得到支撑结论的那一行*。
  本次起 `load149b.sh` 逐趟存整段 raw，此坑在这条腿上不再存在。

## 三、判据在说什么，以及它为什么可能红

`t_signal152.cj:545-556` 这段的注释**早就把失败来路写明了**（原文口径，不是我推的）：

> 生产形态是进程级 kill，但进程级投递有两个硬前提（signal.cj 头部第 6、7 条）：等待位站在**线程组组长**上，
> 而且投递那一刻**正挂在** sigtimedwait 上。……
> 进程级信号若落在"没挂在 sigtimedwait 上"的那几微秒里，内核扫线程时组长因 blocked 被跳过、
> 第一个不屏蔽它的运行时线程被选为投递对象并按 SIG_IGN 就地吃掉，**而且不会为下一次挂载留队**
> （8 轮里 2 轮连发 20 次轮询都取不到）；挂上之后投就稳定命中（F/G 段 318/320）。

本探针的选路是 `let procMode = signal.IsLeaderThread()`（`:557`）：落在组长上就走 `SelfSignal()`（进程级，
生产时序），没落在就退回 `pthread_kill` 定向投给占等待位的线程。而**发送侧的时序保障只有一个 30ms 的
`sleep`**（`:561-562`，"30ms 足够让驱动任务进入下一轮 Poll 并挂上等待位"）。

于是候选解释只有两条：

1. **前提过强（倾向这条）**：满载下 40 个忙等进程抢 16 核，驱动任务在 `sleep(30ms)` 到期时**未必真的挂在**
   `s.timedwait` 上（可能被抢占、可能正处两轮 Poll 之间）。按上面的注释，这种时刻投出去的进程级 SIGHUP
   会被某条不屏蔽它的线程按 `SIG_IGN` 就地吃掉且不留队 ⇒ `hits` 永不涨 ⇒ 红。
   这就是 #148 处理过的同一类东西：**"发出去"与"取到"之间只有一个时间假设，没有观测**。
2. **产品侧真有缺口**：`Wait` 的挂载/摘位时序在某些线程形状下让"正挂在等待位"这件事迟迟不成立
   （红现场 `maskHere=true leaderBlk=true` 说明主线程此刻确实挡着位）。若成立，产品在生产上也会出现
   "reload 信号被吃掉 ⇒ 配置不生效"，那是真事故，必须入树修。

现有数据**分不开这两条**——分开的钥匙是"被吃掉"这个中间态可不可观测（§四 第 1 步）。

## 四、处置步骤（按序，不许跳；与 #149 同一套纪律）

1. **只加观测，不改判据**（两段一起加，见 §一之二 第 2 条）：
   - `pump` 段：diag 补 `parked`（发送前驱动任务是否已确认挂上等待位）；
   - `lead` 段：每发之前记一次"上一发是第几次、当时在 `Wait` 内还是外"（现有 `tries` 只给总数，给不出逐发窗口）；
   - 两段红瞬间都读 `/proc/self/status` 的 `SigPnd/ShdPnd`（这一发是**挂起中**还是**已被取走**）。
   判据数不变 ⇒ 全量基线仍 15557，但**面件 sha 会变** ⇒ 批 182 收盘要把 pin 到新 sha（坑 549）。
2. 复跑满载 ≥60 趟（`ROUNDS=60 bash load149b.sh`，抓取已含整段 raw），把红次数与 `parked`/`ShdPnd` 四元组分桶。
3. 若红都落在 `parked=0`（发早了）⇒ 判为解释 1，**照 #148 的 `burstSent` 先例把时序变成可核对的观测**：
   发送侧自旋等驱动任务回报"已挂上等待位"再投，而不是睡 30ms 赌一把。这样 `delivered` 的前提从概率变成前提。
4. 若红时 `ShdPnd` 仍带 SIGHUP 位（挂起却没派发）⇒ 是产品侧的挂载/掩码时序，入树修，别改判据。
5. 无论走 3 还是 4，都要配一条 NC 臂证明"投递坏掉必红"（坑 489），且改判据数要同批改
   `step18x.sh` 的 `WANT_FULL` 与 AGENTS.md 三份副本的基线（坑 549）。

## 五、本批（批 181）已顺手做的台架半步

- **判定行补牙（新认坑 600）——当场兑现**：`load149b.sh` 原来的 OK 条件只数 `strand.*` 与 `premis`，于是首跑那份日志里
  `红趟=1` 与 `LOAD149B: OK … 新腿零抖动` 并存——"零抖动"字面盖住了整场。现改成 **`red=0` 才算 OK**，
  并把红集合打进判定行（`red>0` 却取不到红名字 ⇒ 直接 FAIL，坑 591）。
  复跑轮正是靠这一改动才把**新面孔** `sig152.lead.gate` 收进结论层：该趟摘要行的 `strand[...]`/`proc[...]` 两栏全绿，
  旧口径会把它印成 `OK`（⇒ 坑 600 的"取证腿必须对整场负责"不是抽象说法，是这一趟的红）。
- **投递腿按模式分桶（新认坑 601）**：diag 行名随 `procMode` 在 `pump.proc` / `pump.thread` 之间变，
  而判据名恒为 `sig152.pump.proc.*`。原先按 `pump.proc` grep 观测会把 thread 模式的趟**静默丢掉**
  （本次 60 趟里就丢了 3 趟，样本 57）。新段两态都收并断言样本和 = 趟数，不等就打 WARN。
- `hadBit` 的分桶结论归 `records/IGNMOVED-149.md` §六（本腿同时把它那句"确定前提"的口径收窄了）。

## 六、与 #148 / #149 的边界

- #148：**突发三发必落 busy 期**这个前提不成立 ⇒ 已用逐发确认（`burstSent`）+ 窗口排空变成可核对断言。
- #149：**换线程必记搁浅**这条蕴含是空头的 ⇒ 已删判据，改由 `sig152Stranded()` 四臂做确定性取证。
- #154（本条）：**发出去必在轮询/重发之内被取走**这个前提，现在有两处独立反例——
  `pump` 段的 40 轮 Poll（r23）与 `lead` 段的 5 次重发（r36）。两段的时序都是"先发后挂位"，
  而该时刻只有 `sleep(30ms)`（pump）与"重发 5 次"（lead）在担保；后者尤其要说清：
  **重发是把单次丢失概率压成 N 次连丢，不是把窗口关掉**，所以它是缓解、不是闸门。
  修法大概率与 #148 同形（把时间假设换成观测），
  但**必须先用 §四 第 1–2 步排除解释 2**——否则可能把产品侧的真缺陷改判成台架瑕疵。
  另需注意 `lead.gate` 断的是 `landed == leader`（非组长侧 5 发全空**也是判据的一部分**），
  所以不能简单"再多重发几次"了事：那样会把组长侧与非组长侧一起压成绿，判据失去区分力（坑 489 的反向形态）。

## 七、r60c：pump 腿已定性（解释 1，直接观测），lead 腿换了候选解释

带 §四 第 1 步观测件的第三轮满载腿（`ROUNDS=60 bash load149b.sh`，原件 `out/load149b.rounds.r60c/`、
摘要 `out/load149b.r60c.log.keep`）**又红 1 次**，红的还是 `sig152.pump.proc.delivered`：

```
r2 pass=72 fail=1 FAILn=1 … pump[proc h0=5 sent=1 wait=40 hits=5 parked=0 pended=0 pendNow=0] 21:22:47 load=10.94
```

`§6b) 投递腿分桶` 一整场只有四桶，而红**只落在 parked=0 那一侧**：

| `[parked, pended, pendNow, 是否 stalled]` | 趟数 |
| --- | --- |
| parked=0 pended=0 pendNow=0 **stall** | **1** ← 红趟 |
| parked=0 pended=0 pendNow=0 ok | 1 |
| parked=1 pended=0 pendNow=0 ok | 17 |
| parked=1 pended=1 pendNow=0 ok | 41 |

**这张表是我用修好的提取式对 raw 重算出来的，不是日志里原样印的那份**——原轮的 §6b 把 `pendNow`
写成 `substr($k,10)` 而键名只有 8 个字符，整列被截成空串，日志里渲染成 `pendNow=ok `（那其实是 stall 列）。
我第一版抄的就是那份错列读数，`pendNow` 那一列当时是**空白却被我当成 0 写进了结论**（值碰巧没错，
出处是错的）⇒ 本批新认**坑 603**。脚本已改成 `sub(/^pendNow=/,"")` 去键名（不再依赖键名长度），
取不到值时显式打 `NA` 并 WARN，桶键同时补上 `spin` 列。

⇒ `parked=1` 的 **58 趟 0 红**，`parked=0` 的 2 趟里 1 趟红。按 §四 第 3 步的口径这就是**解释 1**：
发送那一刻等待位上根本没挂着线程，`sleep(30ms)` 只是个代理条件而不是前提。
同时第 4 步（解释 2，产品侧入队未派发）**被排除**——它的签名是 `pendNow=1`（40 轮 Poll 之后 SIGHUP 位
仍在 `SigPnd/ShdPnd` 里），而全场 60 趟 `pendNow` 恒 0，红趟也是 0。
`pended` 与"几轮才取到"强相关却不严格同侧（实测 `(wait,pended)` 联合分布：
`wait=1` 43 趟 → `pended=1` 41 趟 + `pended=0` 2 趟；`wait=2` 16 趟、`wait=40` 1 趟全是 `pended=0`）：
那一列只说明"读得早、还没被取走"，**不是派发证据**，别把它误当成解释 2 的读数——
真正有判别力的是红瞬间的 `pendNow`。

一句必须收窄的话（本文 §一 原来写的是"压满机器才红"）：这趟红发生在**起手第 2 趟、瞬时 load 只有 10.94**
（40 个忙等进程刚起、load 还在爬到峰值 ~40 的路上）。三轮各红在自己的位置上（r60a 的 r23、r60c 的 r2），
所以**别说"峰值负载专属"**；本腿能说的是"在合成满载腿里出过 2/180，全量三轮 0/3"。

### 处置（已入树，走第 3 步）

`t_signal152.cj` pump 段：把 `sleep(Duration.millisecond * 30)` 换成**自旋等 `pump.WaiterThread() != 0`**，
上限 40×5ms=200ms；**到点仍没挂位也照发**（否则这条腿会在"真挂不上位"时静默通过，那是坑 489 的反面）。
新增纯观测量 `spin=<圈数>` 进同一条 diag，`parked` 保留作自旋是否兑现的核对。
⇒ **判据数 +1**（152A 73→**74**、全量基线 15557→**15558**；多的那条是给处置件补的前提断言
`sig152.pump.proc.premise`，**不是新面**，口径照批 180 的 #148 —— 起因见下面 NC 臂第 3 条：
D2 实测证伪了"自旋用满会被看到"这个预期，前提不落成时 `delivered` 仍然绿，没有判据就是没牙）。
**面件 sha 也已变** ⇒ 批 182 收盘第 13 条 pin 换新 sha（坑 549）。
台架侧 `load149b.sh` 同步：摘要栏 `pump[...]` 带上 `spin`，新增 `== 6d)` 自旋圈数分布，
判定行的 OK 条件加一条 `spinmax=0`（自旋用满 ⇒ 处置件在该趟退回旧行为，不许混进"全绿"）。

**r60d 已跑，验收通过**（原件：`out/load149b.r60d.log.keep` + 逐趟 raw `out/load149b.rounds.r60d/`，
60 趟 `grep -c '^FAIL'` 全为 0）。判定行原文：

```
  跑满 60/60 趟，红趟=0，其中 strand.* 红=0，premis≠1 趟=0，moved=true 趟=0，spin 用满趟=0
LOAD149B: OK 满载 60 趟**全绿**（红趟=0；premis 恒 1、strand.* 恒绿、自旋没用满 ⇒ 挂位前提每次真的成立）
```

`== 6b)` 桶表（口径已是修好的 `sub()` 提取式，坑 603 之后那一版）：

| [parked, pended, spin, pendNow, stall] | 趟数 |
|---|---|
| parked=1 pended=0 spin=0 pendNow=0 ok | 20 |
| parked=1 pended=0 spin=14 pendNow=0 ok | 1 |
| parked=1 pended=0 spin=17 pendNow=0 ok | 1 |
| parked=1 pended=1 spin=0 pendNow=0 ok | 38 |

`== 6d)` 自旋分布：`spin=0` 58 趟、`spin=14` 1 趟、`spin=17` 1 趟、**`spin=40` 0 趟**。
`== 6)` 模式分桶：proc 58 / thread 2，两态各自 `wait 用满=0`、`hits 未涨=0`。

三条对照 r60c 的读法：

1. **`parked` 从 58/60 变 60/60**，且那 2 趟 `parked=0` 没有再来第二次 ⇒ 自旋确实把"发早了"这一形堵住了（不是样本凑巧）。
2. **`spin` 有非零样本（14、17）却没到 40**，这比"60 趟全 spin=0"更有说服力：它说明等待位**有时真的要晚 70~85ms 才挂上**，
   旧口径里那 30ms 定长 sleep 正是在这种趟上翻车的；自旋的上限没被吃到，处置件没退回旧行为。
3. **`pended` 从 r60c 的 0/60 变 38/60，而 `pendNow` 仍 0/60**：发送时刻位上有人之后，"排队位被观测到"变得常见，
   但"发完 40 轮后仍留队"依旧一次没有 ⇒ 再次印证 §七 的判别式（`pended` 只反映读得早晚，`pendNow` 才是派发证据）。

lead 腿在 r60d 的形状不变（`== 6c)`：`caught=true` 60/60，tries 分布 54/3/1/1/1，`parkedSends=0` 恒成立），
故 lead 一侧仍是"等下一次红带 `pendedAfter`"，本批不动它。

### NC 臂（第 5 步，坑 489：改完必须证明这条腿仍有牙）——probe 实测 + 一条被证伪的预期

原件：`out/ncpump185.probe.log.keep` + 逐趟 raw `out/ncpump185.arms.probe/`（判定行
`NCPUMP185: PROBE … EXPECT 仍是 TBD ⇒ 按实测固化后再取 OK（坑 592）` 于 21:41:51；
同轮 `Z1 t1/t2/t3 pass=73 fail=0`、还原三层自证通过，注入前后 sha 回到
`signal.cj 1651e9ab778b` / `entry.cj 0969685c50b3`）。

1. **臂 D1「发出去了却没被取到」——设计成立，已固化为全等之外的必含 + 形状**。
   把 `SelfSignal()` 的 `kill()` 摘掉（返回值仍 `true`），三趟同形：
   `pass=71 fail=2` 红集合 `[sig152.lead.gate sig152.pump.proc.delivered]`，diag `parked=1 spin=0`。
   ⇒ ① `sent` 仍绿而 `delivered` 红：判据分得开"发出去了"与"被取到了"；
   ② `lead.gate` 是同根附带红（lead 段也用 `SelfSignal`），不是意外放行，写进必含；
   ③ **`parked=1 spin=0` 是本臂最值钱的一格**：位真挂上了却没送到 ⇒ 新加的自旋前提没有把真丢包粉饰成绿。
2. **臂 D2「永不进等待位」——原预期被实测证伪**（⇒ 坑 604）。
   原口径写的是"diag 首次出现 `spin=40 parked=0`"，实测三趟皆 `spin=-1 parked=-1`：
   驱动侧退出条件 `(hits==h0 || procSent==0) && w < 40`（`t_signal152.cj:620`），Poll 一摘掉阻塞
   就在几十微秒内跑满 40 轮 ⇒ diag 抢在 spawn 落观测件之前打印，读到的是哨兵。
   红集随之不稳：t1/t2 红 9 条、t3 多一条 `proc.sent`（同一竞态，落账赶上就绿）。
   新判据入面后复跑（`out/ncpump185.arms.r2fix/`）三趟同形 `pass=63 fail=11`：那 9 条恒红，
   再加 `proc.sent` 与 `proc.premise`。这两条**是同一竞态的两面**（观测没落地 ⇒ 既没落 `procSent`
   也只读到哨兵），红不红取决于 spawn 有没有赶上 diag 打印，**不取决于判据有没有牙**
   ⇒ 都留在白名单、不升进 must；premise 的牙由 D3 单独证。
   所以 D2 实际证明的是"**整个泵不取信号 ⇒ delivered 与一片 pump.* 一起红**"（附带红名单见 `inj_pump185.py` 头注），
   它**证明不了自旋前提**——这条缺口不能靠"预期里写了 spin=40"糊过去，也不能靠把 t3 那条红删掉凑成全等。
3. **补臂 D3「位挂得上却被告知没挂上」+ 新判据 `sig152.pump.proc.premise`**。
   D3 只改 `SignalPump.WaiterThread()` 恒回 0、`Poll` 一字不动 ⇒ 自旋必然用满 40、`parked=0`，
   而信号仍被正常取走 ⇒ `delivered` **仍绿**，红只应由前提断言出。
   为什么必须新增判据而不是只加臂：前提不成立时产品侧的表现只是"多等 200ms"，`delivered` 抓不到，
   没有判据就没有牙（照批 180 #148 的"+1 前提断言"先例，**不是新面**）⇒
   152A 判据 **73 → 74**、全量基线 **15557 → 15558**，AGENTS.md 三份副本的基线数随批改。
   新判据的口径：`parkedAt == 1 && 0 <= spinAt < 40`，**哨兵 -1 也算红**（观测没落地本身就是 D2 那个形）。
   不常红的依据是 r60d 实测：满载 60 趟 `parked=1` 60/60、`spin` 最大 17（上限 40），无一趟用满。
   **D3 已实测固化**（单臂 probe 轮，原件 `out/ncpump185.arms.d3probe/`，判定行
   `NCPUMP185: PROBE …（D3）` 于 21:52:32）：三趟同形 `pass=73 fail=1`，
   红集合 **[sig152.pump.proc.premise]** ——只有这一条，diag 形状 `parked=0 spin=40`，
   而 `proc.sent` / `hit` / `polls` / `proc.delivered` 全绿。
   ⇒ 这三件事合起来才是本轮要的证据：**信号真的被取走了（投递腿没坏），前提却确实不成立，
   而回归面只由前提断言报红**。若 `premise` 是 `delivered` 的别名，这一格必然全绿。
   同轮还原自校 `Z1 t1/t2/t3 pass=74 fail=0`（74 = 新判据入面后的 152A 条数，与 §处置 的账对得上）。

固化口径因此从"红集合全等"改成两条独立断言：**必含 ⊆ 实测 ⊆ 必含 ∪ 白名单** + **diag 形状**
（D1 必含 `lead.gate`+`proc.delivered`、白名单空、形状 `parked=1 spin=0`；
D2 必含那 9 条、白名单 `proc.sent`/`proc.premise` 两个竞态项、形状 `parked=-1 spin=-1`；
D3 必含只有 `proc.premise`、白名单空、形状 `parked=0 spin=40`）。
形状与红集分开判，是为了别让"条数对上了"掩盖"取到的是哨兵"——D2 那一格正是靠形状才看清
"红是竞态红，不是自旋用满红"（坑 604）。

**三臂合跑已取 OK**（原件 `out/ncpump185.log` + 归档 `out/ncpump185.ok.log.keep`，逐趟 raw `out/ncpump185.arms/`）：

```
NCPUMP185: OK 本轮所跑臂（D1 D2 D3）各过「必含 ⊆ 实测 ⊆ 必含∪白名单」与「diag 形状」两条断言，还原已自证 21:59:31
```

D1 `pass=72 fail=2` ×3、D2 `pass=63 fail=11` ×3、D3 `pass=73 fail=1` ×3，形状分别是
`parked=1 spin=0` / `parked=-1 spin=-1` / `parked=0 spin=40`，与固化口径逐条同值；
D3 在单臂 probe 轮（21:51）与本轮（21:58）**两次独立跑到同一形状与同一红集** ⇒ 这条不是巧合红。
还原自校 `Z1 t1/t2/t3 pass=74 fail=0`、两件 sha 回到 `1651e9ab778b` / `0969685c50b3`、`git status --porcelain -- src` 为空。

### 入树链与收盘（批 182 的账，原件 `out/step185.log` / `out/close185.log`）

```
152A pass=74 fail=0 ×3（diag `parked=1 spin=0`）
round1 rc=0 exc=0 pass=15558 fail=0 22:05:15   round2 … 22:08:00   round3 … 22:10:46
STEP185: OK  (全量合格轮 3/3，pass 期望 15558，本批零新面，+1 是前提断言)
VERDICT: GREEN  legs=3 red=0  head=2a64c85 branch=mutsumi dirty=True
CLOSE185: OK 注入态双尺自证 + 面锚点原位 + 16 条沿用零改 + manifest 18 条 + 工件沿用相符 22:10:58
```

- **判据数账**：152A 73→**74**、全量 15557→**15558**，两处只 +1 且是同一件事——给处置件补的前提断言
  `sig152.pump.proc.premise`，**不是新面**（照批 180 #148 口径）。AGENTS.md 三份副本基线随之改。
- **静态图不退化**：`src` 零改 ⇒ 与批 181 收盘件（`out/facts.181base.json`，取自
  `git show HEAD:tools/refactor-gate/records/facts.full.json`）逐项比：包归属差异 **0 条**、包边数相等。
  这条尺子专抓"顺手改了 map 或别的件"。
- **收盘双尺**（本批与批 181 的根本差别）：批 181 动了 src ⇒ "对 HEAD 零差异"那把尺子失效，换成 NC 备份比对
  （坑 588）；本批只动 verify 面 ⇒ 它**重新有效**，所以是 `git diff --name-only HEAD -- src` 为空 + 三个注入痕
  （`NC184` / `NCSTRAND` / `NCPUMP`）grep 各 0。两批的收盘腿不许互相照抄。
- **`tree185.manifest` 是 18 条**（16 沿用 + 新 `t_signal152.cj` + **首次登记的 `src/hub/entry/entry.cj`，
  它是 D2/D3 的注入件**）⇒ **批 183 收盘腿里对 PREV 条目数的断言按 18 写**；且批 183 若动 src，
  尺子要像批 181 那样换回 NC 备份比对。面 sha `0dc3274b7cec… → 7f7039fc71ae…`（批 183 拿这条比零改）。
- **工件零动**：`SHA256SUMS rc=0，OK 10/10 行`，`harbor-core f59fac24861e…` / `miaomeng-cli 515a7996f218…`
  与批 181 出货逐字相同（本批不重建 ⇒ 逐字 pin；漂了就是有人在本批里偷偷重建了工件却没记账）。

### lead 腿：迁移假说被 180 趟否掉，换候选解释等下一次红

r60c 的 lead 段 60 趟全绿（`caught=true` 60/60），所以 r60b 那次 `sig152.lead.gate` 的红本轮没复现。
但本轮排掉了一个我曾当成主要嫌疑的解释：**任务被调度器迁出组长线程**（#149 那个现象）。
`sig152.lead.diag` 自带 `tid=` 与 `pid=`，三轮 180 趟里 **`tid == pid` 恒成立（0 例外，含 r60b 的红趟 r36：
`leader=true tid=1972461 pid=1972461 caught=false tries=5 leaderBlk=true leaderIgn=true`）**
⇒ 红趟确实还在组长线程上，迁移不是它的成因（这条以后不必再猜）。

剩下的唯一候选：**另一条不屏蔽 SIGUSR2 的运行时线程把它从 shared pending 里取走并按 SIG_IGN 就地丢弃**，
判别式已经在树里：`pendedAfter`（每发 `Wait` 超时后读一次 `SigPnd/ShdPnd`）。
`pendedAfter > 0` ⇒ 入队了却没派发（产品侧，入树修）；`pendedAfter = 0` ⇒ 被吃掉不留队（与 §三 那条注释同形）。
r60c 里 `pendedAfter` 恒 0、但 60 趟全绿，所以这只是"绿趟的形状"，**不能拿它给 r60b 的红定性**（坑 597 同族：
没收到红瞬间的读数，就不能替红说话）。lead 腿的定性只能等下一次红带着 `pendedAfter` 落地，
或另跑一腿专门把 lead 的 `tries` 上限放开、量"第几发才中"的分布（`tries` 分布 51×1 / 6×2 / 3×3 已说明
首发丢失率约 15%，远高于 §二 里那句"极小概率"，所以 r60b 的 5 连丢是**相关态**而不是独立小概率——
这句是本腿给的唯一新线索）。

另记一条自报：我给 lead 加的 `parkedSends` **不是钥匙**。本段时序构造上就是"`Wait` 返回之后立刻投"，
投的那一刻驱动线程在等待位之外，所以它 60/60 恒 0；换句话说 lead 的窗口是**这段设计要测的对象本身**
（不像 pump 段那样有独立的挂位窗口可以等），拿"等挂位再投"去修 lead 会把它要测的东西改掉。
所以 lead 的修法只剩两条：放开 `tries`（会把组长侧与非组长侧一起压绿，§六 已否），或改判据形状（未定）。
