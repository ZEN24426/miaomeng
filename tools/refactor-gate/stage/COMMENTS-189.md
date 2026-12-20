# 批 189 注释勘误工单（挂账 #177 / 任务 #172，出处 CA-T22-COMMENTS.md §表② 与 §结论）

范围：**只改注释措辞，一处论证都不删**。共 5 件、5–7 行。
执行前必读的三条硬约束：

1. **src 与 verify 同批改**——分开改会留下"仓内注释互相矛盾"的窗口期（正是 #107 当初立哨兵面的理由）。
2. **逐行替换，不增行不减行**：`lines` 基线与 `t_mutex180=9 / t_ruleset175=24` 两个 `check` 锚点计数
   都是按行数的（CA-T22 §结论 ①），行数一漂就要重算基线 + 改锚点，把一件措辞事做成一批账。
   注释块数量不变 ⇒ `lex_removed_ranges` / `lex_stripped_files` 不动（这两个键本就 `BASELINE_EXEMPT`）。
3. **按内容锚定，不按行号**（坑 644 一般化）：下面标的行号是**快照件**
   `/tmp/ca-sbox/work/snap188/…` 的行号，批 188 入树后 `tunnel.cj` 已 +N 行 ⇒ 用"改前"列的**整行原文**
   `grep -nF` 现取行号，命中数必须恰为 1 才动手（命中 0 或多处 ⇒ 停，别用记忆行号）。

改后必须复跑：三工程重建 + 工件 + `SHA256SUMS` 两行 + 全量三轮（**期望仍是 15659/轮**——只动措辞，
面没有增减，若数变了说明我删/加了判据，那是错的）+ 因 src 动过 ⇒ `lines` 会漂，按坑 637 走**归因放行**
（带 numstat 出处），并核 `lock_total 730` / `tunnel.lock 25` / `lockdial 0` 三账零动。

---

## ① `src/hub/executor/executor.cj`（快照行 389，改 1 行）

- 改前（整行原文，锚点）：
  `// updateRules 注入规则与规则 provider 到 tunnel（上游 updateRules）。` 之后的
  `// RP.SetRuleProviders：RuleSet 的取表口。上游经 Tunnel 拿，本仓不能照抄——matchRules 全程持`
- 问题：批 187 把 `matchRules` 降为调度器后，**只有扫描段（`scanOnce` 内）持 configMux**，
  `Rematch` 的 `DialContext` / `Close` 已在锁外（`tunnel.cj` 的 `while(true){scanOnce}` 那一段）。
  "全程持"三字失真（CA-T22 §1①）。
- 改后（长度可微调，行数不变）：
  `// RP.SetRuleProviders：RuleSet 的取表口。上游经 Tunnel 拿，本仓不能照抄——matchRules 的扫描段`
  （下一行 `// configMux，…` 起保持原样：`RuleProviders()` 取同一把锁、可重入是真、多递归一层、跨线程排队、发布点快照，
  这一串论证**全部成立**，不许动。）

## ② `src/rules/provider/provider.cj`（快照行 24，改 1 行）

- 改前：`// 注意：**当前零调用点**，且不能像上游那样在解析前注入——RuleSet 若在 matchRules 里经`
- 问题：同 ①，"在 matchRules 里"应精确到**扫描段（scanOnce 锁内）**；且这行与下一行
  `tunnel.RuleProviders() 取表，会对同一把 configMux 递归加锁` 是连句，改动别把句子切断。
- 改后：`// 注意：**当前零调用点**，且不能像上游那样在解析前注入——RuleSet 若在扫描段（scanOnce 锁内）经`

## ③ `src/tunnel/tunnel.cj`（快照行 573，改 1 行）

- 改前：`// 写成 `MatchStep.Dial(...)` 会被当成一个"持锁拨号站点"（本批实测，坑待立）。`
- 问题：**"坑待立"要实名**（CA-T22 §结论 ③：全仓仅此一处还挂着"坑待立"）。
- 改后：`// 写成 `MatchStep.Dial(...)` 会被当成一个"持锁拨号站点"（批 187 实测，坑 639）。`
- 注意：这行**含反引号**。`close191` 系链件有"双引号串内禁反引号"的规矩（坑 619/621），注释本身不受该约束，
  但若批 189 的收盘件要把这行固化进串清单，得先把反引号摘掉再进双引号串。

## ④ `verify/src/t_ruleset175.cj`（快照行 21-23，改 3 行——本票点名的旧口径残留）

- 改前：
  `// 修法不能照抄上游：`tunnel.matchRules` 全程持 configMux，而 `tunnel.RuleProviders()``
  `// 取同一把锁（Cangjie Mutex 不可重入，任务 #41 已实测）⇒ 经 Tunnel 取表会让每条`
  `// RULE-SET 连接自死锁。所以改成在**发布点**（hub/executor.updateRules）把 providers`
- 问题：**这是全仓"Cangjie Mutex 不可重入⇒自死锁"旧口径的唯一实义残留**（CA-T22 §结论 1），
  与 #107 定案（同线程可重入、跨线程互斥，探针 `stage/mux180.cj`、面 `t_mutex180.cj`）直接冲突。
  旧结论的"不能照抄上游"这个**做法**依然成立，只是**理由**变了：不是自死锁，是热路径多递归一层 + 跨线程排队。
- 改后（三行，保持三行）：
  `// 修法不能照抄上游：`tunnel.matchRules` 的扫描段持 configMux，而 `tunnel.RuleProviders()``
  `// 取同一把锁（std.sync.Mutex 同线程可重入、跨线程互斥，任务 #107 定案）⇒ 经 Tunnel 取表会让每条`
  `// RULE-SET 连接在这把热路径锁上多递归一层、跨线程排队（不是自死锁）。所以改成在**发布点**（hub/executor.updateRules）把 providers`
  （第三行会变长 ⇒ 若嫌溢出，把"所以改成在**发布点**…"整句挪到第 24 行位置，但仍只占 3 行、
  第 24 行原本是 `// 交给 rules/provider 的无锁快照槽…`——那行也要跟着挪位，**动手前先把 21-25 行整体读一遍**。）

## ⑤ `verify/src/t_mutex180.cj`（快照行 8，改 1 行）

- 改前：`// （executor.cj:390 / provider.cj:25 写"不可重入⇒自死锁"，tunnel.cj:7 写"可重入"）。注释会烂，`
- 问题：**引用比现场旧**（CA-T22 §1④）——那两处现在写的已是可重入口径，按行号去读会对不上；
  真正仍写旧口径的是 `t_ruleset175.cj:22`（即本工单第 ④ 项）。
- 改后（CA-T22 建议措辞，一字不改照用）：
  `// （一度相反：executor.cj:390 / provider.cj:25 已改可重入口径；仅 t_ruleset175.cj:22 仍写"不可重入⇒自死锁"，待本批改；tunnel.cj:7 写"可重入"）。`
  ⇒ 本行**必须与 ④ 同批落地**，否则"待本批改"这句自己就成了新的失真。
  ⚠ 这一行会比改前长；若它与下一行 `// 语义不会：…` 的换行位置有讲究，宁可把 `（一度相反：…）` 拆成两句，
  也**不要**让 9 号锚点（`check` 计数）所在行发生位移——改完用 `grep -c 'check(' ` 复量 = 9。

---

## ⑥ `tools/refactor-gate/gate/teeth190a.sh`（行 30，改 1 行——票 26 F6，随本票同批）

- 改前：`#   非空即 FATAL（把"要靠人眼发现"改成"机器当场拒绝"）。面侧臂的 never 另写 NEVER_FACE 而非复用删除臂的。`
- 问题：代码里**没有** `NEVER_FACE` 这个变量，面侧臂实际复用了 `NEVER`（`:261`）。注释描述了一个不存在的抓手
  （坑 647 同族：注释会烂，而这条烂在门禁件自己身上）。
- 改后：`#   非空即 FATAL（把"要靠人眼发现"改成"机器当场拒绝"）。面侧臂的 never 复用同一个 NEVER（批 188 实测）。`
- 注意：这是 `tools/` 件，**不在 `lines` 账里**（只计 `src`），但改后必须重新 `cmp` 台架↔仓内两份（坑 542）；
  若与 #178 的 order191 补牙同批落，两件一起对拍，别只同步一份。

---

## 不在本工单范围内（CA-T22 §表① 已核为"成立"，别顺手改）

`shadowtls / hysteria2 / quic / hub` 各自的 `sessMux / recvMux / applyMux` 上那些"全程持"字样都是
**别的锁**，与 #177 无关；`executor.cj:144`「绝不移进任何持 configMux 的函数里」约束仍成立；
`provider.cj:25-31`、`tunnel.cj` 的 `matchRules`/`scanOnce` 注释段（快照 530-539、578）已是批 187 后的正确口径。
