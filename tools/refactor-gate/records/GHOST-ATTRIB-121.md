# #121 定案：ghost 残差归因三条腿（2026-12-18，fix118 / brk118 同件复测）

批 175 的 #118 终局读数把 `/logs` 摘订阅判成 **PARTIAL**（ghost 臂残差 +3.64 % 超带）。
本件用三条腿把它拆开：**残差的 87 % 是对照臂自身的不不对称前置造成的混淆**，
CPU 判据在本机噪声下不可用，而**内存判据方向 3/3 一致且量级与机理对得上**
⇒ 本刀的价值仍然成立，但**记账口径要换**：从"每行单价恢复若干个百分点"改成"断连次数累积的滞留量被清零"。

受测件：`/home/zen/cjtmp/cand/miaomengcli.fix118`（sha256 前缀 `a822e206`，**等于** `artifacts/beta1/miaomeng-cli-linux-x86_64` 出货件，
腿腿开头都自证过，坑 454）与 `miaomengcli.brk118`（`inj179.py A`＝把 `log.UnSubscribe(sub)` 移出 `finally`）。
三腿都不重编（坑 469），`level=debug`、`k=600`、`idle=8`、`probe=300`、`settle=4`。

## 一、三条腿

| 腿 | 臂 | 关键读数 | 定性 |
|---|---|---|---|
| 一 `g10ghost2.sh` | none / ghost / **probe** / ghost0 | none 1003.0，带 ±1.66 %；ghost +3.57 %、**probe +3.12 %（超带）**、ghost0 +0.05 % | ghost 的残差里 87 % 是探针副作用；真残差 +0.46 % 落在带内 |
| 二 `g10ghost3.sh`（R=1） | probe / ghostnw | fix：981.8 / 972.7，带 ±6.94 %，差 −0.93 %；brk：996.0 / 1015.8，带 ±5.33 %，差 +1.99 % | 非 WS 单次断连在 CPU 上无牙（但口径成立） |
| 三 `g10ghost4.sh`（R=24） | probe / ghostnw | fix：990.9 / 977.2，带 ±4.74 %，差 −1.38 %；brk：968.2 / 993.8，带 ±9.71 %，差 +2.65 % | CPU 仍无牙；**RSS 方向 3/3 一致**（见第四节） |

## 二、为什么 WS 臂对 A 注入天然无牙（腿二之前没人说清的一件事）

`inj179.py A` 只把 `log.UnSubscribe(sub)` 从 `finally` 里挪到整段 `try/finally` 之后（还原修前语义）。而

- **WS 分支**的写失败是 `wsWriteServerText` **返回 `Option<Exception>`** ⇒ 循环里 `break` ⇒ 顺序往下走 ⇒ 修前也能走到那句摘除；
- **非 WS 分支**的 `w.WriteString` / `w.Flush` 是 **抛出 `WriteError`**（`httpserver.cj:181-208` 的 `writeAll`）⇒ 异常从循环中间逸出才跳过写在后面的 `UnSubscribe`。

⇒ 批 175 那条腿把 `brk118` 判成 NO-TEETH，**不是判据空洞，而是这条臂碰不到漏的那条分支**。
真漏现场在非 WS 流式客户端上（`curl /logs`、日志采集器正是走这条）。

## 三、为什么"累加"也量不出 CPU 牙（读码定案，比读数更硬）

非 WS 分支抛出之后，**读纤程本身死了**。于是每条日志剩下的代价只有
`Iterable.Add` 的取锁 + `process()` 往一个无人 `Take` 的 buffer 里 `append`——
`json.Marshal` 与写 socket 统统不再发生。⇒ 病灶形态不是"每行变贵"，而是
**"每断连一次永久多一个 listener"，代价随断连次数累积在内存里**。

CPU 侧还有个自打脸的证据必须记下来：冒烟（R=8）给出 ghostnw 1066.7 vs probe 957.6（**+11.4 %**），
看着像"随 R 单调上升"；可正式腿 R=24 只有 +2.65 %。**R 变大、差值反而变小 ⇒ 那个冒烟读数是噪声，
单调性不成立**。⇒ 本机日志单价的噪声带在 **±4.7 %…±9.7 %** 之间漂（腿一同口径 4 臂时只有 ±1.66 %，
腿二两侧 ±6.94 % / ±5.33 %，腿三 ±4.74 % / ±9.71 %），带不是常数 ⇒
**单价类判据在这台机器上撑不起 ≤10 % 的结论**，只能靠方向一致的多轮计数/内存判据（坑 504/510/550 同族）。

## 四、内存判据：3/3 同向，量级与机理对得上

每轮 `rss_after − rss_idle`（MB），同轮内 ghostnw 与 probe 直接对差：

```
brk118-r1  probe +7   ghostnw(R=24) +26   ⇒ +19
brk118-r2  probe +9   ghostnw(R=24) +21   ⇒ +12
brk118-r3  probe +17  ghostnw(R=24) +24   ⇒ +7      修前三轮 ghostnw 全部高于 probe
fix118-r1  probe +12  ghostnw(R=24) +8    ⇒ -4
fix118-r2  probe +8   ghostnw(R=24) +7    ⇒ -1
fix118-r3  probe +10  ghostnw(R=24) +7    ⇒ -3      修后三轮 ghostnw 全部不高于 probe
```

均值：修前 ghostnw +23.7 MB vs probe +11.0 MB；修后 ghostnw +7.3 MB vs probe +10.0 MB。
机理对账：24 个滞留订阅者各自从"自己断连之后"开始堆积，累计约 `Σ ≈ 24×3000` 行日志对象
⇒ 十几 MB 量级正合适（每行含 payload 字符串）。**修后同一测法反而比 probe 更省**
（只剩最后一个尚未被唤醒的订阅者，首行日志即摘）。
`fd 8→8` 两侧全一致 ⇒ 连接半侧已回收（`wsConn.Close()` 那条腿有效），滞留的是订阅者对象而不是 fd。

## 五、定案（要改的账）

1. **批 175 性能栏的 PARTIAL 判定改判**：就每行 CPU 而言，WS 路径的 ghost 残差 87 % 是探针混淆，
   真残差 +0.46 % 在带内 ⇒ 无可测残差。原写"恢复 = +2.44 个百分点"一句**正式作废**（本件给实测依据）。
2. **本刀的收益按内存/滞留量记账**：24 次非 WS 断连，修前多驻留 ~13 MB（且随断连次数线性累积、永不回收），
   修后清零。正确性凭据仍是 verify 面 `t_logs179` 的 `SubscriberCount()` 回落。
3. **brk118 的 NO-TEETH 从"判据空洞"改述为"分支不可达"**，并留 `ghostnw` 臂作为该分支的专用臂（已入 `glog.py`）。
4. 结转 **#110（四条推流腿无取消位）** 的优先级上调，但**不要把本件的结论套到另三条腿上**：
   全仓 `Subscribe(` 只有 `route.cj:722/760`（`getLogs`）一处调用点（已 grep 自证），
   所以"每断连一次永久多一个 listener"是 `/logs` 独有的形态。`/connections`、`/traffic`、`/memory`
   的同类问题是**没有取消位**（`Request` 无 ctx 字段 ⇒ 对端已走仍继续产帧/持缓冲），
   病灶在纤程与缓冲而非订阅者计数——要另立臂，不能拿 `ghostnw` 的数据替它们说话。

## 六、本件顺带立的口径（已写进 `tracking/ISSUES.md`）

- **对照臂的前置动作不对称 ⇒ 它自己就是一个混淆项**：凡是"先做 X 再计量"的臂，基线臂必须同样做 X
  （本例 `probe` 臂 = 只跑探针、全程无订阅）。缺了这条，`+3.64 %` 会被记成"修得不彻底"。
- **口径不成立的臂不得参与结论计算**：作废要整腿作废（`exit 3`），不能只打一行警告再把无效读数算成
  看起来正常的结论——`records/GHOSTNW-VOID121.md` 就是那次现场的逐字裁档。
- **单调性自检**：改变自变量（这里是 R）而效应不随之变大 ⇒ 该效应不可信，先当噪声处理。

## 七、凭据入库清单（坑 555：clone 视角必须打得开）

| 件 | 仓内路径 | 内容 |
|---|---|---|
| 腿一分析结果 | `tools/refactor-gate/records/g10ghost2.json` | 4 臂均值、`band_pct=1.665`、`confound_probe_pct=3.117`、`ghost0_pct=0.050`、四臂 RSS 增量 |
| 腿二分析结果 | `tools/refactor-gate/records/g10ghost3.json` | R=1 的 probe/ghostnw 均值与带（fix −0.93 %／brk +1.99 %） |
| 腿三分析结果 | `tools/refactor-gate/records/g10ghost4.json` | R=24 同上（fix −1.38 %／brk +2.65 %）+ `marginal_pct_per_listener` |
| 驱动 | `tools/refactor-gate/gate/g10ghost{2,3,4}.sh` | 与 `/home/zen/cjtmp/gate/` 实弹件逐字节相同（`cmp -s` 已自证） |
| 台架 | `tools/refactor-gate/gate/glog.py` | 新增 `probe` / `ghost0` / `ghostnw` 三臂 + `--nw-repeat` + `got200` 红线（默认 `--arms none,ws` 一字未动） |

⚠ 每轮的 `out/g10.gh121*-*.log` 与 `out/glog.gh121*-*.json`（逐臂原始读数）是台架临时产物，收盘已删；
本件第四节的 RSS 逐轮原文即从这些 json 抄出，**引用一律指本 md，不指 `.log` 路径**。

