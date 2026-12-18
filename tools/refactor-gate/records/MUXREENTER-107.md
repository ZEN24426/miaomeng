# #107 定案：`std.sync.Mutex` 同线程**可重入**（owner + 递归计数），仓内两处注释结论相反（2026-12-18，cjc 1.0.6 / cjnative）

批 168 的任务 #41 留下一条"实测不可重入"的结论，`executor.cj:390` 与 `provider.cj:25-26` 按它写注释，
`tunnel.cj:7-8` 却写"实测同线程可重入"——**同一把锁、两种说法，且都自称实测**。本件用仓内探针
`tools/refactor-gate/stage/mux180.cj`（可 `cjc` 单文件直编，不依赖内核树）把真值钉死，并给出改判清单。

## 一、逐字读数（`cjc mux180.cj -o mux180.bin && ./mux180.bin core`，zen 跑）

```
CORE: 同线程二次 lock 立即返回 ⇒ Mutex **可重入**（有 owner + 计数）
  B 深度 2 时非属主 tryLock=false（期望 false，否则互斥失效）
  D 解一层后非属主 tryLock=false（期望 false ⇒ 递归 lock 确实计数；true ⇒ 没计数）
  E 解两层后非属主 tryLock=true（期望 true）
rc=0

XOWNER: 非属主 unlock => THROW:Mutex is not locked by current thread.；其后本线程 tryLock=false（true ⇒ 那次非法 unlock 真把锁放掉了）
rc=0
```

CORE 段另复跑两轮，判据点 3/3 一致（坑 558：不留单轮）。四条语义一次定齐：

1. 同一 Cangjie 线程递归 `lock()` **不阻塞**；
2. 递归**有计数**（解一层仍不放出，`D=false`）；
3. 跨线程**互斥仍然成立**（`B=false`）⇒ 可重入 ≠ 无锁；
4. 属主校验存在：非属主 `unlock()` 抛 `IllegalSynchronizationStateException`（消息
   `Mutex is not locked by current thread.`）且**不会**把锁放掉 ⇒ `tunnel.cj` 的 `PeekHandoff` 单向交接
   原语（避免"主线程 lock、嗅探线程 unlock"）是**必需的**，那条结论成立。

## 二、二进制侧旁证（与实测同向，但只作旁证）

SDK 不随包 `.cj` 源码（`modules/linux_x86_64_cjnative/std/` 只有 `.bc/.cjo`），故只能反汇编看形状：
`libcangjie-std-sync.a:sync.o` 的 `Mutex.lock` 快路径是 `lock cmpxchg`，owner 记在 +0x8、递归计数在 +0x10；
`libcangjie-runtime.so` 的 `MCC_MutexLockSlowPath` 先比 owner，同 owner 直接 `add 1,[+0x10]` 后返回。
⚠ 这条**不能单独作证据**（坑 458 同族：反汇编读出的字段含义是解释出来的），本件的凭据是第一节的运行读数；
二进制只用来解释"为什么可重入"，并提示实现按 target 特化（源文件名 `mutex_cjnative.cj`）
⇒ **结论只对 cjc 1.0.6 / linux_x86_64_cjnative 负责**，换 target 或升 SDK 必须重跑本探针。

## 三、谁错：两处注释的因果写反了（改法本身要保留）

| 位置 | 现注释 | 判定 | 该怎么写 |
|---|---|---|---|
| `src/tunnel/tunnel.cj:7-8` | "std.sync.Mutex（实测同线程可重入，匹配读重入语义；跨线程互斥正常）" | **对** | 不动，补一句"仓内探针 `stage/mux180.cj` 复验" |
| `src/tunnel/tunnel.cj:13-15` | 跨线程 unlock 抛 `IllegalSynchronizationStateException`，`/tmp/deveco/probe-multi` 实证 | **对，但出处已失效**（/tmp 目录早清掉，clone 后无从查） | 出处换成本件 + `stage/mux180.cj`（坑 555） |
| `src/hub/executor/executor.cj:390` | "matchRules 全程持 configMux，而 `tunnel.RuleProviders()` 也要这把锁（**Cangjie Mutex 不可重入**）⇒ 每条 RULE-SET 连接**自死锁**" | **结论错** | 死锁不会发生；真代价是**递归持锁 + 跨线程串行竞争**（一把热路径锁被同线程反复进出，别的连接全排在后面）⇒ 快照改法保留，理由换成这个 |
| `src/rules/provider/provider.cj:25-26` | 同上，并写"实测见任务 #41" | **结论错 + 引用不可追** | 同上；#41 那次"实测"的现场件已不存在，须标"未经复核的历史记录"，由本件替代 |

台账同源扩散（同样要改，但属另一批文档动作）：`tracking/HANDOVER.md` 批 168 段、
`tracking/features.md` 批 168 段、`artifacts/beta1/README.md` 里"不可重入"的表述。

## 四、真实现场的两条同锁嵌套链（**能跑通本身就是可重入的反证**）

若"不可重入"成立，这两条链早该在第一次命中时挂死；它们今天每天在绿的全量回归里跑过
⇒ 反过来证明第一节的读数是可用的。

1. **QUIC 客户端**：`client.cj:1133` `processChunks` 持 `lock` → `:1140 processDatagram` →
   `:483/543/553` → `handlePacket` 在 `:621-622` 对**同一把** `lock` 再次 `lock()`。
2. **规则匹配 → DNS**：`tunnel.cj:533 matchRules` 持 `configMux` → `:537 scanRulesLocked` →
   `rules/provider/strategies.cj:159-161 RuleSet.Match` 调 `helper.ResolveIP()` →
   `dns/doh.cj:407` / `dns/dot.cj:211` → `tunnel/dns_dialer.cj:71/81/190` 回到
   `ResolveMetadata` / `Proxies()` → `tunnel.cj:204/216/192` **重入 `configMux`**
   （DoH/DoT 配置里 `proxy-name` 指向某代理即触发）。

顺带排掉两条误判：
- **日志面不重入**：`observable.cj:168-176 process()` 锁的是 Observable 自己的 monitor，`sub.Emit` 锁各
  Subscriber 的 monitor（不同对象、单向 A→B）；`callback.cj:36-49 Emit` 更是先解锁再 spawn。
- **无 ABBA**：`executor.cj:98-105` 只有 `applyMux → configMux` 单向，未见反向路径。

## 五、次生风险：`utils.Cond.Wait()` 与"可重入"合起来才成立

`src/common/utils/cond.cj:36-50` 的 `Wait()` 只 `lock.unlock()` **一层**、醒来后 `lock.lock()` 补一层。
在"不可重入"的世界里调用方不可能嵌套 `Lock()`，这段代码是安全的；**改判成可重入之后**，
一旦某处 `Lock(); Lock(); Wait()`，挂起期间仍持有 depth 1 ⇒ 需要同一把锁才能 `Signal()` 的一方永久阻塞
⇒ 死锁方向变了（从"调用方自死锁"变成"Wait 不释放导致的握手死锁"）。
**当前不构成缺陷**：全仓 `grep -rn "\.Lock()\|\.Unlock()" src/` 命中 **0** 处，
`Cond` 只在 `component/nat/table.cj:69` 被 `LoadOrStoreFn` 造出来、经 `constant/adapters.cj:347`
的接口声明，**没有任何 `Wait/Signal/Lock` 调用点**（`Broadcast()` 命中的 6 处是 `IPNet.Broadcast()`）。
⇒ 处置二选一，须由业主定：① 删掉 `utils.Cond` 这条死移植（Go 里它服务 tun 的 conn-reuse 等待，本仓未接）；
② 保留但在 `Wait()` 里加"进入时 depth 必须为 1"的守卫断言并补 verify 面。

## 六、结转

- **#107 关闭**：真值、错处、现场链、次生风险均已钉；两处注释改写 + 台账三处同源表述 → 随下一批（含全量 3 轮）。
- **新立坑 559**：一条"运行期语义"级别的结论（可重入 / 属主校验）被写成注释散布在四个文件里，
  其中两个方向相反，且**都自称"实测"**却一处可追、一处不可追 ⇒ 立口径：凡注释里出现"实测/不可/会死锁"
  这类运行期断言，必须同时给**仓内可重跑的探针件路径**，只给任务编号或 `/tmp` 现场一律按未证处理（坑 555 的延长线）。
- **建议新增 verify 面 `t_mutex180`**（179 已被 logs 占用）：把本件四条语义钉进回归，
  断言 (a) 同线程二次 lock 立即返回；(b) 深度 2 时非属主 `tryLock()==false`；
  (c) 解一层后仍 `false`、解两层后 `true`；(d) 非属主 `unlock()` 抛异常且不释放。
  挂死即证伪 ⇒ 顺带成为"SDK/target 升级后行为变了"的哨兵。入面即触发全量基线 +N（按台账口径估数前先 grep 上一批）。
