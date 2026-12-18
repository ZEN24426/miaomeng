# 重构门禁台架（mutsumi / mortis Step 1 验收底座）

这套脚本是**验收口径的可执行版本**：规范里"严禁劣化数据面性能 / 控制面不得越权阻塞核心 /
数据面内部不得拆跨进程 IPC / 保留全部已适配协议正确性"四条红线，落到这里就是能被复跑、
能被证伪的具体命令。没有它，"重构没改坏东西"只是叙述。

台架原先只活在验证机的 `~/cjtmp/{gate,stage}`，属于交付物缺口（任务 #88）⇒ 现在随分支入库。

## 目录

```
tools/refactor-gate/
├── gate/       腿脚本（*.sh）、驱动与判定（*.py）、腿输入（cfg/）、G1 白名单与映射表
├── stage/      注入用的替身源码 + 定向微基准（*.cj）
├── records/    已跑过的证据摘要：NC.md（反向对照判定行）、baseline.json、perf*.noise.json
├── install.sh  仓库 -> 目标机台架（落地时重写根路径 + 语法自检 + 重建 GC 探针）
└── import.sh   验证机台架 -> 仓库（修完腿回灌，单向覆盖 gate/ 与 stage/）
```

仓库里存的是**验证机上的原文**：脚本体内的绝对路径（`/home/zen/...`）不参与参数化，
因为大量路径写在单引号串里（`ENV='source /home/zen/cangjie/cangjie/envsetup.sh; ...'`），
那种位置 `${VAR}` 根本不展开——手改一遍就得到一批"从没被验证过"的腿。要换机器，跑
`install.sh`：它对副本做一次纯文本前缀替换，再 `bash -n` / `compileall` 自检。

重写是**先长后短两段 sed**（坑 520）：`$SRC/cjtmp` → TARGET，再 `$SRC/` → `$HOME`。
只换根是不够的——腿体里烤的是完整路径（`G=<前缀>/cjtmp/gate`、`gperf.sh` 里 python 内联的
`…/cjtmp/gate/perfcmp.py`），漏掉第一段的话副本会照样往现场那份 out/ 写证据。

**交付范围**：工装文本（腿/驱动/注入替身/输入 cfg/证据摘要）。**不含**性能腿的负载目录
（`cjtmp/perf167`、`cjtmp/hy2perf`）与 `out/` 里 411MB 的产物 ⇒ 新机器上可复跑的是
静态腿 G1–G3、全量 `g0`、各 NC 门槛腿；性能链要么在原验证机跑，要么自备负载。

## 五条铁律（都是踩过坑换来的，脚本里已写成闸门，但顺序错了仍会出假裁决）

1. **身份**（坑 515）：写产物的腿（`gperf.sh`、`gperf85.sh`）**必须以签账户跑**，脚本里有
   `[ "$(id -un)" = zen ]` 硬闸；自带 `runuser` 的腿（`nc17x.sh`、`ref85.sh`、`bench81.sh`、
   `step2x.sh`）**必须 root 启动**。搞反不一定报错，只会给你一条"读起来像结论"的空跑。
2. **一条命令只点一个腿**（坑 517）：并发闸靠 `pgrep -f '<脚本名>$'`，把几条腿串进同一条
   点火命令时，包装进程自己的 cmdline 就会命中闸门 ⇒ 后起的腿开局误报 ABORT。
3. **绝不并发跑两个全量套跑**（坑 435）：`run_gate.sh g0` 是 CPU 密集且要连 3 轮，性能腿与它
   互相插队会让两边的读数同时失去意义。各腿启动前都会等前序退出，等不到就自己排队。
4. **挡"自己的第二个实例"只能用 flock，不能用 pgrep**（坑 519/520）：等待闸的模式故意不匹配
   本脚本（否则点火时的 `bash -c` 包装进程会自匹配死等）。`gperf.sh` / `gperf85.sh` 开头抢
   `/tmp/cjgate.gperf.lock` / `/tmp/cjgate.gperf85.lock`——**锁放 /tmp 而不是 `$O`**：台架被
   `install.sh` 铺到第二个目录时两份 out/ 互不相干，锁若跟着 out/ 走就等于没有，而它们抢的是同一批端口。
5. **腿日志一次点火一份、判据行自己 `tee -a` 落独立文件**（坑 519 附带）：重复点火时第二遍的 `>`
   会把第一遍的明细截断覆盖，证据没了就无法复核（坑 489）。本台架的 `NC85: OK` 就是靠 `out/nc85.out` 保住的。

## 腿清单

| 命令 | 管什么 | 绿的标准 |
| --- | --- | --- |
| `run_gate.sh facts <tag>` / `baseline` / `check <g1,g2,g3>` | G1 锁计数、G2 模块边界、G3 跨层依赖 | 与 `records/baseline.json` 比对，只降不升；G1 白名单 `gate/lock_allowlist.txt` **只减不增** |
| `run_gate.sh g0` | 全量 verify 回归面 | 连 3 轮 `fail=0` 且 pass 数与预期一致（估数先 grep 上一批日志，别拿记忆值） |
| `gperf.sh collect\|baseline\|check\|nc` | G4 吞吐 / G5 延迟 / G6 每连接开销 | 同件两趟先建噪声带，再看差值是否超出散布 |
| `gperf85.sh baseline` / `full <tag>` / `judge <tag>` | #85 补腿：`ay`=anytls 吞吐（能量化 #79）、`rs`=rule-provider 连接（覆盖 #81/#86） | `rs` 腿三档反向对照必须先过（hit 必成、miss 必败、缺 payload 必败） |
| `ref85.sh` | 造 REF 件（把当前改动逐字节还原后重编） | `REF85: OK`，且 REF≠CAND（同件即 FAIL） |
| `bench81.sh` | StrategyHolder 的定向微基准（ns/次 + 页错误） | 两臂 SINK 一致且非 0；读腿**不做加速宣称** |
| `nc170.sh … nc175.sh` | 每条改动的批内门槛：注入违规 ⇒ 对应断言必须变红 | `NCxxx: OK` 且各注入组的红集合**互不重叠**（否则判据是空洞的） |
| `run_gate.sh g7..g12` / `ncg7..ncg12` | 风暴、洪流、泄漏单调性、无订阅者日志开销、满载面板、Go oracle 对拍 | 各自判据 + 反向对照不空洞 |
| `step2b.sh … step2g.sh` | 入树链：面 3 轮 + NC + 全量 + 重建工件 | 三绿才允许进下一批 |

## 铺设的验收（别只跑一次 install 就宣称可用）

`install.sh <目标目录>` 之后至少做两件事：

1. 看"路径残留"自检是否为空。同机安装（`KIT_SRC == $HOME`）只核对 `$SRC/cjtmp` 有没有重定向到
   TARGET；异机安装才查 `$SRC/` 的全量残留——否则 `…/MiaoMeng/artifacts/…`、`…/cangjie/…` 这类
   **本来就该指回原前缀**的绝对路径（被测树与 SDK 没搬家）会报假警（坑 520）。
2. 从副本跑一条**只读**腿并核对 out/ 隔离：`bash <目标>/gate/run_gate.sh check g1,g2,g3`，
   确认新 out/ 长出 `facts.cur.json`/`check.*.log`，且现场 out/ 的 mtime 没变（证据被抹是坑 489 同族）。
   实测 `/tmp/kit88`：`VERDICT: GREEN legs=3 red=0`、`G1 .lock() 734 → 730`、`rc=0`。

性能腿（`gperf.sh` / `gperf85.sh`）与自带 runuser 的门槛腿（`nc17x.sh` 等）**尚未在副本上跑过**，
交付时按"只读腿已验、写产物的腿未验"如实说明，别拿一次 `check` 绿覆盖全套。

## 判读红线（写结论时的口径，不是脚本细节）

- 两臂跑的不是同一条序列 ⇒ 整腿作废（`SINK` 校验，坑 500）。
- 采不到读数就作废，**不许补零**（坑 489/499）。
- `|差值| ≤ 轮间散布` ⇒ 只许写"未检出差异"（坑 510：先知道这条腿能分辨多少，再谈 3% 红线）。
- 微基准的 ns 级差值要进承诺，必须先换算成端到端占比（次数 × 单价，说不清就只作观测，坑 504）。
- x86-TSO 下裸读的差值首先怀疑被 LLVM 折叠（读腿不许宣称加速，坑 510/513）。

## 已闭合的证据在哪

`records/NC.md` 是最近一轮各 NC 腿的判定行摘要（含 `pass=/fail=` 与还原后的全绿），
`records/baseline.json` 是 G1–G3 的静态基线，`perf.noise.json` / `perf85.noise.json` 是两条
性能链各自的噪声带。批次叙述（为什么改、改成什么样）在 `../../../tracking/HANDOVER.md`，
台架自身的坑账在 `../../../tracking/ISSUES.md`——本目录只负责"可复跑"。
