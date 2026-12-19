# #148：`sig152.pump.reloads` 偶发红 —— 定性、加固与反向对照（批 180 收盘前必修）

结论：**不是内核回归，是 152-A 面自己的时序前提在负载下不成立**。处置走"改面把前提变成可核对的断言 + NC 臂保住精确判据"，
不拔牙求绿（坑 489）。`src/` 零改 ⇒ 出货工件指纹不变。

## 一、现象与红率读数

红现场（批 180 全量三轮的第一轮，当时是 `out/g0_r1.log:311-314`；现已按实测数固化成
`out/g0_r1.15525.log` 与副本 `out/g0_r1.needlook183.log`——`g0_r1.log` 会被后续全量腿重写，别拿它当原件）：

```
sig152.pump.diag hits=4 reloads=3 slow=2 polls=5 hupSent=1 strands=2 rejoins=80 intr=0 onW=0 offW=5 leader=false
FAIL sig152.pump.reloads
  got : 3
  want: 2
pass=15525 fail=1
```

盘上可复算的 diag 样本聚合（`out/152a.shape.log` 就是用这段命令现算的，不是手抄）：

| 口径 | 趟数 | `reloads` 偏离 2 | 备注 |
| --- | --- | --- | --- |
| 旧面：全量套跑 3 趟 + 安静 20 趟 + 满载 30 趟 | 53 | **1**（全量 g0_r1） | 红率 ≈ 1.9% |
| 旧面：满载复现臂（40 个忙等，load 峰 26.94，30 趟） | 30 | **0** | `hits=4` 出现 8 次仍全绿 |
| 新面（加固后）：安静 20 + 满载 30（load 峰 29.16） | 50 | **0** | `hits=5 reloads=2 burst=3` 恒成立 |

两条关键反证，直接否掉两个想当然的归因：

1. **`hits=4` 不是因**。旧面 `hits` 在 3~5 间随机抖动，红的那次是 `hits=4`，但满载臂里 `hits=4` 出现 8 次、`hits=5`
   出现 1 次，`reloads` 全是 2。根上：标准信号（SIGHUP）在内核 pending 位图里本来就会合并，所以 `hits` 从来不是
   "发送次数"的探针，拿它当突发前提的凭据是错的。
2. **纯 CPU 压力不足以复现**。压到 load 26.94 跑 30 趟 0 红；红轮的形态是 `leader=false offW=5 strands=2 rejoins=80`
   ——要"晚取"成立，得同时落到非组长 / stranded 的调度态。所以"把 400ms 改长"这条路是错的，改多长都只是把
   1.9% 压成 0.2%，判据依旧没有依据。

## 二、根因链

`src/hub/entry/entry.cj`：

- `:357-358` `SignalPump.take()` 先 `hits.fetchAdd(1)` 再 `RequestReload(...)`；
- `:366-378` `RequestReload` 的合并语义：`reloadBusy.swap(1)` 抢到 0 才 `spawn` 重载任务，否则只 `reloadReq.store(1)`；
  重载任务收尾时 `while (reloadReq.swap(0) != 0) { reload() }` 把 busy 期内的请求补装成一次。

`RequestReload` 是 **`func` 而非 `pub`** ⇒ verify 侧无法直接调用做确定性单测，152-A 只能靠"突发三发必落 busy 期"这个
**间接前提**。旧面的突发段裸调三次 `signal.SignalThread(parkedThread(), SIGHUP)`，慢重载只睡 400ms 就 `reloadBusy.store(0)`
放 busy。负载下最后一发的 `take` 跨过窗口结尾（busy 已释放）⇒ 自己 `spawn` 一次独立重载 ⇒ `reloads=3`，精确判据
`reloads == 2` 红。红的是面，不是合并语义。

## 三、加固（三处，全部落在 verify 面 `verify/src/t_signal152.cj`，`src/` 零改）

1. **突发段逐发确认取走**：裸调三次改成 `inject()`（每发等到 `pump.Hits()` 变化，最多 12 次重试），成功计数写
   `burstSent`，三发跑完置 `burstDone`。于是"三发都被取走"从假设变成事实。
2. **慢重载收工条件由"睡够 400ms"改成"窗口对齐"**：睡满 400ms 后等 `burstDone` 已置 → 再看 `pump.Hits()` 连续
   4×5ms 不再变化（排空）→ 最后留 50ms 余量压住 "hits 自增 → `reloadReq` 置位" 之间的空档，才 `slow.store(2)`。
   即 busy 只在突发真的落进窗口后才释放。
3. **新增前提断言**（紧跟 `sig152.pump.hup.sent`）：

   ```cj
   // 突发段的前提必须被核对而不是被假设：三发都要被泵真正取走（inject 逐发确认 hits 变化）。
   // 缺发时 reloads 会因为"没信号可合并"而假好，正是这条断言要挡住的假绿。
   check("sig152.pump.burst.sent", burstSent.load(), 3)
   ```

   diag 行同步加 `burst=${burstSent.load()}`，红的时候能直接看出是前提塌了还是合并塌了。

读数后果：152-A 面判据数 **66 → 67**，全量基线 **15526 → 15527**（`gate/step183.sh:30` 已改，注释写明 +1 出处）。
新面 50 趟的形态不变量是 `hits=5 ∧ reloads=2 ∧ burst=3`（`polls / strands / rejoins / leader` 会随调度浮动，**不是**判据，
别写进断言）。

## 四、反向对照 NC184（精确判据必须有牙）

加固后 `reloads == 2` 是**精确判据**而不是放宽区间 ⇒ 只有"改坏必红"成立，这条绿才算数（坑 489）。
`gate/nc184.sh` + `gate/inj184.py` 把 `entry.cj` 的合并语义改坏两臂，两臂都必须**恰**红在 `sig152.pump.reloads` 上：

| 臂 | 注入 | 预期 `reloads` | 期望红集合 |
| --- | --- | --- | --- |
| A | 删掉补装循环（`while (reloadReq.swap(0) != 0) { reload() }` → 注释） | 1（只有首发） | `[sig152.pump.reloads]` |
| B | 不做合并（`reloadBusy.swap(1) == 0` → `>= 0`） | 4（首发 + 三发各起一次） | `[sig152.pump.reloads]` |

台架纪律：只动一件（注入件自带锚点计数，命中 ≠1 直接拒改，且拒绝在已有 `NC184` 标记的文件上叠加注入）；注入在仓内
`src` ⇒ 主工程与 verify **各建一次**（否则 verify 读旧 `.a`，NC 就成了没牙的绿，坑 469 各断言 `cjpm build success` 恰 1）；
每臂跑 3 趟取红集合的并集（坑 558，单轮不算读数）；还原走双链自证（对 `out/src184.bak` 逐字节 `cmp` +
`git diff --quiet -- src/hub/entry/entry.cj`，坑 529 最坏实例是静默留在注入态）；`Z0`/`Z` 两条绿腿必须 `pass=67 fail=0`
（坑 537）；判定行自己落 `out/nc184.log`（坑 580）。

实测读数（`out/nc184.log`，判定 17:37:48）：

```
  自校通过：红样本 [sig152.pump.reloads]（该行 pass=15525 fail=1）/ 绿样本 []（20 趟全绿）17:27:39
  [Z0] t1..t3 pass=67 fail=0 rc=0 红集合=[]
  [A]  t1..t3 pass=66 fail=1 rc=0 红集合=[sig152.pump.reloads]      A 红集合=[sig152.pump.reloads]（期望 [sig152.pump.reloads]）
  [B]  t1..t3 pass=66 fail=1 rc=0 红集合=[sig152.pump.reloads]      B 红集合=[sig152.pump.reloads]（期望 [sig152.pump.reloads]）
  [Z]  t1..t3 pass=67 fail=0 rc=0 红集合=[]
NC184: OK 两臂各恰红 1 项（sig152.pump.reloads），还原已自证 17:37:48
```

两臂 3/3 确定复现、红集合**恰**一项（没有连带红），`Z0`/`Z` 各 3 趟全绿 ⇒ 加固后的 `reloads == 2` 确实有牙：
合并语义被改成"不补装"（A）或"不合并"（B）都必红，且只红这一条。还原三条链齐（`还原已自证` 出现 2 次、
`entry.cj` 对 HEAD 零差异、注入痕 grep=0、`out/src184.bak` 已删）。

**本腿踩到的坑 585（已入台账）**：首版 `nc184.sh` 的红集合提取是 `grep '^FAIL' | sed 's/^FAIL //' | awk '{print $2}'`
——`sed` 已经把前缀吃掉，再取 `$2` 等于往右错一列 ⇒ 红集合恒为 `[]`。A 臂明明 `pass=66 fail=1` 三趟稳定复现，
腿却把它读成"没红"，判定会是 FAIL，而这条 FAIL 的第一解释恰恰是"注入没生效"，会把人引向加长 sleep / 换注入点
这类错方向。坏腿读数留档 `out/nc184.{log,Z0.passes,A.passes}.bad1`，处置件是第 0b 步的跑臂前自校
（已知红样本须提出 `[sig152.pump.reloads]`、已知绿样本须为空，两头对上才许开臂）+ 每趟原始输出落
`out/nc184.raw.<tag>.t<n>` + 摘要 `fail=` 与 `^FAIL` 行数交叉校验。


## 五、残留：`sig152.ign.moved` → #149

合成满载下新出现另一种红（旧面 30 趟 1 次、新面 50 趟 1 次），断言在 `t_signal152.cj:631`：

```cj
check("sig152.ign.moved", !moved || g.Strands() > 0, true)
```

即"若处理线程换了，就必须记到 strands"。全量历史从未红过，且它与 reloads 是两条独立前提，混进本批会让 reloads 的
定性读数变得不可归因 ⇒ 单独立项 **#149**，批 180 不处置。

## 六、原件清单（读数和结论都要能回到文件）

- `out/152a.flake.log`：旧面安静 20 趟，全绿（`pass=66`）
- `out/152a.load.log`：旧面满载 30 趟（load 峰 26.94），0 次 reloads 红，1 次 `sig152.ign.moved`
- `out/152a.quiet184.log` / `out/152a.load184.log`：新面 20 / 30 趟，`pass=67`
- `out/152a.shape.log`：`SIG152-SHAPE:` 摘要行（计数由上述原件即时复算）
- `out/g0_r1.log`（+ 固化副本 `g0_r1.needlook183.log`、按实测数归档的 `g0_r1.15525.log`）：红现场；`out/step183.log` 的 `STEP183: NEEDS-LOOK` 是它的直接后果。**引用红行请以 `g0_r1.15525.log` 为准**：step183 的全量腿会重写 `g0_r1.log`，加固后的三轮里它是 `pass=15527 fail=0`；同名文件内容随批漂移正是坑 528 要归档的理由（三份副本已逐字节核对，都含 `FAIL sig152.pump.reloads` 那行）
- `out/nc184.log`、`out/nc184.{Z0,A,B,Z}.passes`：NC184 判定行与每臂三趟明细
- 构建/驱动件：`gate/nc184.sh`、`gate/inj184.py`（入树）、`cjtmp/gate/{build184,quiet184,load184,load152}.sh`（台架，仓外）
