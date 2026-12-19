# 批 185 ④ #165 `S_lockdial` 哨兵（数据面持锁跨网络拨号，守挂账 #106）+ 词法口径统一

跑于 2026-12-20，台架 `/home/zen/cjtmp/gate/`，全程 **zen 身份**（`runuser -u zen`）。
依据：微内核红线①（热路径不得持锁跨网络）+ 挂账 #106（`matchRules` 持锁 `DialContext`，批 181 起挂账）。
本件是该挂账的**门禁腿**：不修代码，先把"再新增一处持锁拨号就红"钉住。

## 一、改动四件（台架 ↔ 仓内已 `cmp` 逐字节一致）

1. **`gate.py`（462 行）新增 S_lockdial 状态机**（现 :309-333）：
   - `RE_FUNC`（函数头）**复位持锁位**——跨函数不复用 `held`，避免"上个函数 lock 没解锁、下个函数的
     Dial 被记成持锁拨号"这种跨函数误挂；
   - `RE_DIAL = \bDial[A-Za-z_]*\s*\(|\B\.Dial\s*\(`（覆盖 `Dial` / `DialContext` / `DialTimeout`）；
     `RE_LOCK = \.lock\s*\(`、`RE_UNLOCK = \.unlock\s*\(`；
   - 顺序是**先判"持锁中拨号"、再更新持锁位**——同一行写 `mux.lock(); dial()` 不会被记（宁紧勿松的
     边界只在"锁行在前、拨号行在后"时生效，诱饵形态必须照此写，见 §四 J 臂）；
   - `defer unlock` 无独立形态可辨 ⇒ 按"整个函数后半段都持锁"处理（**近似不是别名分析**，代价是可能
     多算，不会漏算）；
   - scope = **数据面**（`module_of(pkg) ∈ CTL_SIDE` 的件不采——控制面同步等外部连接不是红线①的对象）；
   - 新键：`lockdial_sites`（带行号，给人看）/ `lockdial_total` / `lockdial_map`（归一化键 + 计数，**判据走这个**）
     / `lockdial_by_file` / `lockdial_pattern`（把尺子本身随 facts 交出，坑 623）。
2. **`gate.py` 词法口径统一**（本批最大改动，独立成节见 §五-1）：`strip_cj` 前移到主循环之前，
   `RE_IMPORT / RE_LOCK / RE_MUTEX / RE_IDXW / RE_XVAR / RE_XCALL` 一律改吃 `code[rel]`；
   `RE_FQN` **例外**（它数的正是字符串字面量里的 FQN，剥掉串就没得数），继续吃原文。
3. **`judge.py`（306 行）**：g1 段 R3 之后接 S_lockdial 五条判据 + `LEG_KEYS["g1"]` 补 5 个键
   （`lockdial_sites/total/map/by_file/pattern`）。判据形状：
   facts 缺 `lockdial_map` ⇒ **红**（旧采集件）；baseline 缺 ⇒ **红**（未起账，不许拿 `None` 当零基线放过）；
   新归一化站点 ⇒ **红**；同站点次数上升 ⇒ **红**；类消除或 total 下降 ⇒ **绿 + NOTE 要求重定基线**。
4. **`teeth165.py`（235 行，11 臂 A–K）**：facts 层 7 臂 + 树层 4 臂，见 §四。

## 二、现树基线：两处持锁拨号（都真，都不是误报）

```bash
cd /home/zen/cjtmp/gate
time runuser -u zen -- python3 gate.py --root /home/zen/MiaoMeng/miaomeng > out/facts.188.ld3.json
```

```
lockdial_total=2
lockdial_sites = [
  'src/adapter/outbound/ssh.cj:61->70:dialerV.DialContext(ctx, "tcp", addrV)',
  'src/tunnel/tunnel.cj:533->553:connOpt = Some(rematchProxy.DialContext(context.Background(), metadata))'
]
lockdial_by_file = {'src/adapter/outbound/ssh.cj': 1, 'src/tunnel/tunnel.cj': 1}
```

| 站点 | 定性 | 出处 |
|---|---|---|
| `src/tunnel/tunnel.cj:533->553` | **= 挂账 #106**：`matchRules` 在持锁段内 `rematchProxy.DialContext`，配置更新与每连接热路径互相阻塞 | #106 记录件 / 本探针为真阳性确认 |
| `src/adapter/outbound/ssh.cj:61->70` | **新认**：`ensureSession` 于 `sessMux.lock()` 内 `dialerV.DialContext(ctx,"tcp",addrV)`（:61 加锁，:69-70 拨号在 `try` 块内） | 已立 **#170** |

**排查过的两个疑似漏报，都排除**：
- `tryLock` 形态：全仓 `tryLock(` **仅 1 处**（`src/component/quic/client.cj:1178`），块内无 `Dial*` ⇒ 不构成漏报；
  `RE_LOCK` 不含 `tryLock` 是有意的——tryLock 失败即走非阻塞分支，本就不是"持锁等待"。
- 跨方法间接拨号（`lock()` 后调用一个内部会 Dial 的私有方法）：行级状态机**看不见**，
  这是本哨兵的**已知局限**，不假装覆盖。要覆盖得走 AST/调用图，另开票，别在 `gate.py` 里堆正则。

## 三、尺子没变（换口径零漂移）+ 采集耗时三段

`out/facts.188.ld.json`（换口径前）对 `out/facts.188.ld3.json`（换口径后）逐键比：

```
键集差:     []
值变动键:   ['lockdial_sites']        # 且只变"展示片段"：'dialerV.DialContext(ctx, "   ", addrV)' -> '…(ctx, "tcp", addrV)'
计数类键全等：files=481  lock_total=730  xsync_call_total=25  ipc_total=0
            lockdial_total=2  array_index_writes_data=1897  lex_removed_ranges=21006
```

⇒ **换词法口径没有产生基线漂移**，`lock_total` 现树 raw 与 code 口径逐键同值（#161 §四：730/730/730）。
中途 `array_index_writes_sites` 一度整列变化（串内容被剥成空格），不是误报而是展示退化 ⇒
定案为"**判定吃剥离文本、展示吃原文**"（`idx_writes` / `ipc_sites` / `lockdial_sites` 三处同款），
修完该键也回到同值。**但 `lockdial_map` 的键仍来自剥离文本**——键里带尾注释的话，改一句注释就会
假"新增站点"（I 臂证的就是这条：行号平移 24 行，`map` 逐键相同而 `sites` 全体平移 ⇒ 仍绿）。

**采集耗时（同一台架同一棵树，各 3 次实跑，`bash` 内建 `time`）**：

```
HEAD 版 gate.py（无剥离）        ：0.508 / 0.510 / 0.511 s
#164 版（剥离 + R3）             ：1.626 / 1.628 / 1.648 s
#165 版（口径统一 + S_lockdial） ：2.295 / 2.299 / 2.327 s
⇒ 本批净增 ≈0.67s；累计 ≈3.7×，仍在"门禁跑一次几秒"量级，不进 CI 热路径
```

## 四、基线重定（40 → 50 键，可复跑）

```bash
cp out/baseline.json out/baseline.json.pre188      # 旧基线备份，留 F 臂做对照件
# 以 out/facts.188.ld3.json 为准重写，格式沿用旧基线（indent=2 + ensure_ascii=True + 末尾换行）
```

```
pre 键数 40 -> new 50
新增 10 键：ctl_side, ipc_total, ipc_sites, ipc_by_file, ipc_pattern,
          lockdial_sites, lockdial_total, lockdial_map, lockdial_by_file, lockdial_pattern
删除键: []      旧键值变动: []      键序相同（comm 显示 40a41,50）
```

格式这条不是讲究：逐一试探 `indent=6/4/2/1/compact`，只有 **`indent=2` + `ensure_ascii=True` + 末尾换行**
与 `baseline.json.pre188` 逐字节 round-trip。按其他写法重排会把整份基线变成 diff 噪声，
"只追加 10 键、旧键零改动"这件事就没法用 `comm` 一眼证明。

`lockdial_map` 现基线（两键各 1 次，即 §二 两处）：

```json
{"src/adapter/outbound/ssh.cj:dialerV.DialContext(ctx,\"\",addrV)": 1,
 "src/tunnel/tunnel.cj:connOpt=Some(rematchProxy.DialContext(context.Background(),metadata))": 1}
```

## 五、十一臂反向对照（`gate/teeth165.py`，实跑 rc=0）

```bash
runuser -u zen -- python3 /home/zen/cjtmp/gate/teeth165.py
```

| 臂 | 层 | 注入 | 期望 | 实测红话术 / 绿证据 |
|---|---|---|---|---|
| A 等值（真树） | facts | 无 | 绿 | NOTE `S_lockdial 站点 2 处（基线同值）` 且无 S_lockdial 红 |
| B 同站点次数上升 | facts | 既有键 +1、total +1 | 红 | `- S_lockdial 同站点次数上升：['src/tunnel/tunnel.cj:connOpt=Some(…)+1']` |
| C 新增站点 | facts | 全新 `src/proxy/proxy.cj` 键 | 红 | `- S_lockdial 新增持锁拨号 1 类（红线①/挂账 #106）：['src/proxy/proxy.cj:newConn=Dialer.Dial(ctx,"",addr)']` |
| D 收窄（挂账 #106 已修的形状） | facts | 摘掉 tunnel 键 | 绿 | NOTE `S_lockdial 收窄 2 -> 1，消除 1 类 […] ⇒ 须重定基线` |
| E facts 缺键 | facts | `facts.188.r3.json`（有 ipc 无 lockdial） | 红 | `- S_lockdial 无法判定：facts 缺 lockdial_map（旧采集件）⇒ 用带 strip_cj 的 gate.py 重采` |
| F baseline 未起账 | base | `baseline.json.pre188` | 红 | `- S_lockdial 无法判定：baseline 未起账 lockdial_map⇒ 显式重定基线…不许拿 None 当零基线放过` |
| G 基线键换文件 | base | 键写成 `src/other/file.cj:x.Dial(…)` | 红 | `- S_lockdial 新增持锁拨号 1 类`：**键含 rel**，别的文件同形代码不算已有 |
| H 真树端到端 | 树 | 无 | 绿 | `lockdial_total=2` 与基线同值 |
| **I 行号平移** | 树 | 文件头插 24 行探针 | 绿 | `map 逐键相同而 sites 平移：src/adapter/outbound/ssh.cj:85->94:dialerV.DialConte…` |
| **J 注释/串诱饵** | 树 | 6 段诱饵（行注释 ×2 / **嵌套块注释** / raw 串 / `"""` 多行串 / 异常消息串） | 绿 | **注入区段 raw 口径 4 条 / 同段剥离后 0 条 / 全树 code 口径 2 条 / removed 21006→21012** |
| K 真码注入（持锁 Dial） | 树 | `ncGuard.lock()` + `ncDialer.Dial(routeCtx,"tcp",targetAddrV)` | 红 | `lockdial_total=3`，新站点 `src/adapter/outbound/ssh.cj:223->224:ncDialer.Dial(routeCtx, "tcp", targetAddrV)` |

```
臂数 11 通过 11 失败 0
```

配套复跑（**加哨兵键的同一次改动里必须把所有验牙件跑一遍**，坑 627① 第二次踩）：
`teeth163.py 臂数 7 通过 7 失败 0`、`teeth164.py 臂数 10 通过 10 失败 0`；
`judge.py --legs all` 真树 **`VERDICT: GREEN legs=3 red=0 head=9ddf81e branch=mutsumi dirty=True`**；
`git status --porcelain src` 为 **0 行**（树层只写 `cp -al` 副本，注入前 `os.remove(tgt)` 断链）。
`work165/` 独占（非硬链接）仅 12 个文件，表观 6.3MiB。

## 六、三条自纠（都算账）

1. **坑 628 立账：同一份采集器里两套词法口径并存**。新键走剥离文本、老 `lock_total` 走原文时，
   J 臂第一版直接变红，红话术是**老判据**给的：
   `- .lock() 总数上升 730 -> 734` / `- 单文件 .lock() 上升（白名单外）：[('src/adapter/outbound/ssh.cj', 2, 6)]`
   ——谁在注释里写一句"这里以前是 mux.lock() 里 Dial"，门禁就红。修法见 §三（口径前移统一 + 先自证零漂移）。
2. **J 臂第一版是恒真自证**：原本用"整份文件 raw 命中 > 0"证明诱饵写进去了，但该文件本身有 1 处真码
   持锁拨号，`raw=2 / code=2` 同值也算过——诱饵根本没起验证作用。修法：只在**注入区段**上比两种口径
   （`lockdial_hits(region)` vs `lockdial_hits(strip_cj(region))`），且状态机顺序对齐 `gate.py`。
   顺带一条：诱饵把 `.lock()` 与 `Dial(` 写在**同一行**时，raw 口径自己也是 0（先判 Dial 后置 held），
   必须拆成"锁行在前、拨号行在后"两行。
3. **NOTE 话术收紧**：旧写法在 total 已上升的分支里仍打印"（基线同值）"，等于在红 verdict 里附一句安抚。
   现改为只在 `lockdial_total` 与类数双双相等时说同值，否则打 `（基线 2 处 / 2 类 ⇒ 上升见上）`。
4. **`grew` 与 `new` 双报（由 #166 的 NC188 双向核对抓到，立坑 629）**：旧 `grew` 用
   `bm.get(k, 0)`，把"基线没有这个站点"当成"基线 0 次"，于是一处**全新**持锁拨号同时报
   `新增持锁拨号 1 类` 与 `同站点次数上升：[…新站点…+1]`——后者自相矛盾（基线里没它）。
   现改为 `k in bm` 才算。改后 §五 的 11 臂与 NC188 的 10 臂同时全绿（见 `NC188-166.md` §四）。
   ⇒ 本件的"话术"债不是笔误级：红清单里多一条无从排查的行，与少一条判据一样会让下一次排查走偏。

**改判一条原口径**：#164 记录件 §五 写的「既有键（`lock_total` / `xsync_*` / `module_edges`）本批**不动**，
避免"尺子变了"型基线漂移」——本批实测**推翻**：不动口径的代价是注释能造红，比尺子漂移更坏。
改为「**统一吃剥离文本，但换尺子必须先自证零漂移**」（提取式见 §三：键集差 + 共有键值差，实测
`键集差 []`、计数类键全等，唯一变化是展示串）。引坑 628。

## 七、遗留 / 结转

- **#170 已立项**：处置 `src/adapter/outbound/ssh.cj:61-70` 的 `ensureSession` 持锁拨号。三条候选
  （Dial 挪锁外 / double-checked + tryLock / 注释说明理由并承认现状）；**改完须让 §五 D 臂的形状在真树成立
  并重定基线**（哨兵的绿语义是"收窄 ⇒ NOTE 要求重定基线"，不是自动放行）。
- 局限随件记账：行级状态机只看**同函数体内** lock→Dial；跨方法间接拨号、`tryLock` 后未判失败即拨号
  这两类看不见。放宽到 AST/调用图是另一张票，不在 `gate.py` 里堆正则。
- `strip_cj` 单函数净耗时仍未单独量（本批只给差值口径），承 #164 §二 同一句遗留。
- 台架 ↔ 仓内：`gate.py` / `judge.py` / `teeth165.py` 已 `cmp` 逐字节一致；
  `out/facts.188.ld3.json`（当前尺子）、`out/baseline.json`（50 键）、`out/baseline.json.pre188`（40 键备份）
  留在台架 `out/`，随 #167 的文档一并归档口径。
- #166 的 NC188「注释诱饵臂」可直接引 `teeth165.py:DECOYS`（6 条形）与 `teeth164.py:DECOYS`（5 条形），
  以及注入树 `work165/decoy/`、`work164/decoy/`。
