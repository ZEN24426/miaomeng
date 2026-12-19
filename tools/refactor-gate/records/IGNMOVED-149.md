# #149 挂账：`sig152.ign.moved` 只在合成满载下红（全量历史 0 红，批 180 不处置）

发现于 #148 的定性腿：为了复现 `sig152.pump.reloads` 的偶发红而跑的满载臂（40 个忙等进程压满机器），
在**加固前**与**加固后**两套二进制上各红 1 次，红的都是 `sig152.ign.moved`，与 reloads 无关。
批 180 不收这条（混进来会让 reloads 的定性读数不可归因），单独立项。

## 一、读数（原件都在 `out/`）

| 腿 | 原件 | 满载规模 | 红 | 形态 |
| --- | --- | --- | --- | --- |
| 旧面满载 30 趟 | `out/152a.load.log:90` | load 峰 26.94 | 1 次（r30，`pass=65 fail=1`） | `hits=4 reloads=2 polls=8 strands=0 rejoins=0 onW=8 offW=0 leader=true` |
| 新面满载 30 趟 | `out/152a.load184.log:18` | load 峰 29.16（红在 r6，load≈10.44） | 1 次（`pass=66 fail=1`） | `hits=5 reloads=2 burst=3 polls=9 strands=0 rejoins=0 onW=9 offW=0 leader=true` |
| 新面安静 20 趟 | `out/152a.quiet184.log` | — | 0 | — |
| 批 180 全量三轮 | `out/g0_r*.log` | 机器正常负载 | **0** | 红的是 reloads（见 #148），不是这条 |

两次红的共同点很干净：**换了线程，但整场的 strands（搁浅计数）与 rejoins 都是 0，且 `leader=true`**。
同轮的 `sig152.ign.selfheal` 都是绿的（只有 1 条 FAIL 且点名 moved）。

## 二、判据在说什么

`verify/src/t_signal152.cj:628-631`：

```cj
let moved = signal.CurrentThread() != th0
let probe = g.Wait(timeoutNs: 50000000)
check("sig152.ign.selfheal", g.MaskedHere(), true)
check("sig152.ign.moved", !moved || g.Strands() > 0, true)
```

它的意图写在紧上面的注释里：自旋 200ms 不等于不会换线程（仓颉调度器会 preempt 长时间占 worker 的任务并派到别的线程），
所以不敢断言"驱动线程还停在 `Block()` 那条线程上"，改成断言一条**蕴含关系**：*若观察到换了线程，那掩码一定曾搁浅过
（`Strands() > 0`）*。

候选解释只有两个：

1. **前提本身过强（倾向这个）**：线程迁移与掩码搁浅是两件事。调度器把任务迁到别的 worker 时，掩码可以从未搁浅
   ——面自己的注释就承认"自旋会被 preempt 并派到别的线程"，只是把它当成小概率（"60 轮里 2 轮如此，那两轮 strands=1"）。
   满载下迁移概率上升，而 `strands=0` 的两场说明"迁移但没搁浅"是**合法态**，那么这条蕴含就是空头的：
   红的是面，不是产品。
2. **`g.Strands()` 漏计**：真的搁浅过一次却没计数。若成立，这是产品侧的观测缺口，值得入树修。

## 三、数据缺口（下一步先补这个，别先改判据）

满载臂的抓取式是 `grep -E '^pass=|^FAIL|sig152.pump.diag'`（见 `cjtmp/gate/load152.sh:23`），
**把 `sig152.ign.diag` 过滤掉了**——而那条恰好带 `strands=`（`t_signal152.cj:643-644`）。
所以现有原件只能证明"红时 pump 侧 strands=0"，证不了"ign 组的 `g.Strands()` 在红的瞬间是 0 还是随后才变 0"。
注意 `moved` 在 `:628` 读、`g.Strands()` 在 `:631` 读，中间隔了一次 `Wait`，这个先后本身就是待排除的干扰项。

处置步骤（按序，不许跳）：

1. 重跑满载臂，抓取式加上 `sig152.ign.diag`，并在 `:628` 之后**立刻**再读一次 `g.Strands()` 落进 diag
   （只加观测，不改判据 ⇒ 不算拔牙）；样本量 ≥60 趟，红率要在案。
2. 若红时 `ign.diag strands=0` 恒成立 ⇒ 判为解释 1，把 `moved` 降级为 diag 观测并删掉断言。
   删之前必须确认产品性质仍有人守：`sig152.ign.selfheal`（掩码搁浅后下次进等待位前会自愈）已在两次红现场都是绿的，
   它才是产品真正依赖的那条。
3. 若红时出现过 `strands>0`（即计数在 `:631` 之后才涨）⇒ 是面的取数时刻错了，改成"在 `moved` 同一时刻取 strands 快照"，
   判据不删。
4. 无论走 2 还是 3，都要配一条 NC 臂证明"自愈坏掉必红"（坑 489）——否则第 2 步就是无声拔牙。
   判据数若因此变化，`step183.sh:30` 的 `WANT_FULL` 与 AGENTS.md 三份副本的基线要同批改（坑 549）。

### 批 180 收盘前已做的半步（只动台架，不动面）

第 1 步的**抓取式**已改，三条满载/安静腿（`cjtmp/gate/{load152,load184,quiet184}.sh`）的 `grep -E`
末尾都加了 `sig152.ign.diag`，`bash -n` 各过；同时把趟数从写死的 30/20 改成 `${ROUNDS:-30}` /
`${ROUNDS:-20}`，这样批 181 跑 ≥60 趟不必再改一件。**面侧那条"同刻再读一次 `g.Strands()`"没做**：
`t_signal152.cj` 的 sha 已被 `close183.sh` 作为第 13 条逐字 pin 住（`#148` 的加固态），
批 180 收盘前改面 ⇒ 收盘判据当场红，且会把 reloads 的读数坐标系一起带脏。留批 181 与判据改动同批落。
故本工单**下一步仍从第 1 步的后半句开始**，抓取式那半句不必再查。

## 四、与 #148 的边界

#148 是"突发三发必落 busy 期"这个前提不成立，已用逐发确认（`burstSent`）+ 窗口排空把它变成可核对的断言；
本条是"换线程必记搁浅"这个前提存疑，尚无证据说明产品有缺陷。两者共用同一批满载/安静腿的读数原件，
但判据彼此独立，所以分两个工单。

## 五、批 181 的开工件（观测补丁，写在这里但**未应用**）

`verify/src/t_signal152.cj` 的 sha 已被批 180 的 `close183.sh` 当第 13 条逐字 pin 住，批 180 收盘前动它
等于自己把收盘判据点红。所以补丁先落成文字，批 181 与判据处置同批应用：

```cj
    sig152Spin(200)
    let moved = signal.CurrentThread() != th0
    let s0 = g.Strands()                                     // 与 moved 同一时刻取，排掉"计数晚涨"这个干扰项
    let probe = g.Wait(timeoutNs: 50000000)
    check("sig152.ign.selfheal", g.MaskedHere(), true)
    check("sig152.ign.moved", !moved || g.Strands() > 0, true)
```

并把 `:643-644` 的 diag 加两个字段（只加观测，**不加断言**）：

```cj
    println("sig152.ign.diag retained=${retained} leader=${signal.IsLeaderThread()} "
        + "strands=${g.Strands()} s0=${s0} moved=${moved} pid=${signal.SelfPid()}")
```

读数口径（跑 ≥60 趟满载后按这四元组分桶，别再只看 `pass=/FAIL`）：

| `moved` | `s0`（同刻） | `strands`（`:631` 时刻） | 结论 |
| --- | --- | --- | --- |
| true | 0 | 0 | 解释 1 成立 ⇒ 蕴含是空头的，`moved` 降级为 diag |
| true | 0 | >0 | 解释 2 不成立、是取数时刻问题 ⇒ 判据改用 `s0`（第 3 步） |
| true | >0 | — | 判据本就成立，那次红必是别的原因，回来重看红行 |

三件事必须一起记住：① 只加观测 ⇒ **判据数不变**，`WANT_FULL` 仍 15527，别去改基线；
② 但面件 sha 变了 ⇒ 批 181 的收盘件要把第 13 条的 pin 换成新 sha（照抄批 180 的 ⓪ 段口径，坑 549）；
③ 抓取式已在台架侧备好（见 §三 末），批 181 直接 `ROUNDS=60 bash load184.sh` 即可。
