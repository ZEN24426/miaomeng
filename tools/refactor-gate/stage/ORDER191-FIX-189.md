# 批 189 工单：顺序哨兵 order191 补牙（挂账 #178 / 结转 #179，出处 `records/SNAP-191-174.md` §五b-补 与 §八）

## 0. 已实证的洞（不是推测）

批 188 用三个退化副本对量过（两件对量件已入库：`stage/o191pair.py` 配平新尺、`stage/o191prove.py` 三形对照，
副本一律落 `tempfile.mkdtemp` 临时目录、跑完自行清理，不写产品树）：**旧尺三形全绿、配平新尺三形全红**。

| 形状 | 构造（以 `SetMode` 为样） | 旧尺 `order191.py` |
|---|---|---|
| 块注释伪装 | 删真 `configMux.unlock()`，留 `/* configMux.unlock() */` | rc=0（绿） |
| 行尾注释冒充 | `publishSnapshot(snap) // configMux.unlock()` | rc=0（绿） |
| 早开早关 | `lock; state.mode=m; unlock; let snap = snapNowLocked(state); lock; unlock; publish` | rc=0（绿） |

根因（逐行）：`order191.py:39` `code()` 只认 `strip().startswith("//")`；`:45/:53/:54/:55` 用**子串**命中 +
不剥注释；`:60` 的 `any(k < s for k in lk)` 只要求"s 之前有过一次 lock"，`:62` 取"s 之后第一个 unlock"⇒
多锁段时 snap 可以整段在锁外；`:18` `FN` 只认单修饰符 `func`。

## 1. 改法（三条，逐条带反证臂）

1. **词法口径统一（消块注释 / 行尾注释两洞）**：删掉 `code()`，改在 `check()` 入口一次性
   `stripped = strip_cj(raw)[0].splitlines()`，站点判定一律用 `stripped[i-1]`（行号回显仍用原文件的 `i`）。
   必须 `assert len(stripped) == len(lines)`——`strip_cj` 若改变行数，锚点全线错位（坑 646 同族：先验尺子再用尺子）。
   `sys.path.insert` 指同目录，与 `nc190.py:36` 同一把 `lex_strip`。
2. **配平锁窗取代"历史上 lock 过"（消早开早关洞）**：把 `lk/uk` 按行号归并做深度扫描，
   取深度 0→1 的 `open` 与回到 0 的 `close` 组成窗口表 `wins`；判据改为
   **存在唯一窗口 `(o, c)` 使 `o < s < c`**（否则红，文案见 §2 新串），且 `publish` 必须 `p > c`、
   `(c, p)` 之间不得再有 `lock`、同一窗口内 `snap` 恰一个。
3. **切体放宽**：`FN = ^(?:\w+ )*func\b`。放宽前先只换正则空跑一次，确认六函数命中集合不变
   （批 188 已实测：放宽版仍 6/6、站点行号不变），并核 `snapNowLocked`/字符串里不含 `func` 误切。

## 2. 臂账：6 → 9 臂（新增三臂各钉一条主张，且必须自带红）

沿用现臂名与现文案，新增：

- `G_blockcmt`（`SetSniffing`）：真 unlock 换成块注释 ⇒ **必须红**，点名
  `锁窗配平失败` 且报出"snap 不在 lock/unlock 窗口内"。
- `H_trailing`（`UpdateSniffer`）：unlock 挪成 publish 行尾注释 ⇒ **必须红**（同上分支，但**函数名不同**⇒
  两条红集合可区分；若两臂红集合相同，按坑 611 改判成"派生红"再决定是否合并）。
- `I_earlyclose`（`UpdateProxies`）：早开早关 + 另起一对锁 ⇒ **必须红**。
- 另加一条**恒绿自证**（假绿自证，坑 628）：`I_earlyclose` 的副本必须"原尺绿 / 新尺红"，
  把 `stage/o191prove.py` 的对照表落进 `order191.log`，否则下批看不见这把尺曾经没牙。

⚠ 硬约束（违反就会把本批证据弄成孤儿）：

- 现有 **5 条牙串文案逐字不许改**（`close191.sh` §2b 按 `order191.teeth.txt` 双向回查，批 188 的
  `c7d57804b0c8` 是历史证据锚）；只**追加**新串，追加后 `order191.teeth.txt` 的 sha 必须换、`close192` 的
  固化串清单同步 +3。
- `order191.sh` 的 `N=$WANT_ARMS` 恒真自证一并修（#179 ②③）：`N` 改由 `for` 列表实测计数，
  再断言 `N == WANT_ARMS`；判定行的"六臂"改成 `$N 臂`，且 `step191`/`close191` 侧只 grep 静态前缀
  `ORDER191: OK`（已如此，勿改成含数字全串，坑 645）。
- `order191.sh:48` 补 `rm -f "$O"/order191.*.out "$O"/order191.*.mut`，每臂 `mut191` 前先 `: > "$O/order191.$tag.out"`（#179 ①）。
- busy 正则对齐 step191（`nc[a-z]*[0-9]+\.sh$`），`nc191.sh` 补 `order191\.sh$`（#179 ⑤）。

## 3. 验收口径

- order191 **纯源码形状、不编译** ⇒ 改完直接实跑，秒级；但改的是 `tools/` 件 ⇒
  step19x 的"台架↔仓内 26 件 cmp"清单里 `order191.py/.sh` 两份必须同步落盘后再跑（坑 542）。
- 改 src 与否：本工单**不动 src**；若与 #177 的注释勘误同批，`lines` 归因按坑 637 走带 numstat 的放行，
  全量期望值 **15659 不变**（面没有增减，改的是门禁台架）。
- 必须复跑并留日志：`order191.sh`（九臂）→ `step19x §5b` 消费端 → `close19x §2b` 固化串回查 100%。
  三处任一没重跑 ⇒ 这批"补牙"没有证据，只是改了个文件（坑 489）。

## 4. 参考实现（批 188 实测可用，落地时按上面三条改造进 `order191.py`）

```python
from lex_strip import strip_cj
FN = re.compile(r'^(?:\w+ )*func ([A-Za-z_][A-Za-z0-9_]*)')

def windows(lk, uk):                 # 深度配平 ⇒ [(open_idx, close_idx), …]
    depth, op, wins = 0, None, []
    for k in sorted(lk + uk):
        if k in lk:
            if depth == 0:
                op = k
            depth += 1
        else:
            depth -= 1
            if depth == 0:
                wins.append((op, k))
    return wins
# check() 内：s 必须落在唯一窗口 (o, c) 内；p > c；(c, p) 无 lock；窗内 snap 恰一个
```

现树复核读数（新尺实测，六函数逐条，`站点 6/6 断链 0`）：
`SetSniffing 327/329/330/331`、`UpdateRules 365/369/370/371`、`UpdateProxies 412/415/416/417`、
`UpdateListeners 421/423/424/425`、`UpdateSniffer 429/432/433/434`、`SetMode 453/455/456/457`
（顺序为 lock / snap / unlock / publish，每函数锁窗数=1）。

## 5. 台架 v2 验收（候选件已交付，**未回灌**）

产出落 `/home/zen/cjtmp/o191v2/`（`order191.py`、`order191.sh`、`order191v2.log`、`NOTES.md`、
`out/`、`work/`、`order191.py.orig-ref`）；仓内件与 `cjtmp/gate/` 原件零写入。

实跑两轮，判定行除时间戳外逐字一致（去时间戳后 `diff` 仅差 `[SELFTEST]` 行留下的一行空行）：

| 轮次 | 启动身份 | 互斥分支 | 臂账 | 结果 |
|---|---|---|---|---|
| 17:36 | root | 跳（`ORDER191_SELFTEST=1`，日志带 `[SELFTEST]` ⇒ 不得作入树证据） | `臂数 9 通过 9 失败 0` | `ORDER191: OK 9 臂 9/9 全过` |
| 17:38（本验收复跑） | root | 走（`ORDER191_SELFTEST=0`，静默窗口 `pgrep` 空） | `臂数 9 通过 9 失败 0` | 同上，逐字一致 |

已核到条的验收点：

- **N 实测**：`order191.sh:182` 用 `N=${#ARMS[@]}`，`:188` 断言恒等式、`:189` 再单独断言 `N == WANT_ARMS`
  ——#179②③ 的"双双恒真"已解除；判定行数字随 `$N` 插值，静态前缀 `ORDER191: OK` 保留（坑 645）。
- **词法口径统一**：`order191.py:20` 复用 `lex_strip.strip_cj`（与 nc188/190/191 同尺，坑 640），
  `code()` 土办法删除；`:51` 入口一次性剥离、`:54` 断"剥离不改行数"（实测 1337→1337）。
- **配平锁窗**：`windows(lk, uk)` 按参考实现落地；三新臂红集合两两可区分
  （G=块注释/SetSniffing、H=行尾注释/UpdateSniffer、I=早开早关/UpdateProxies），无派生红。
- **假绿自证在盘**：`order191v2.log:23-25` 三行 `原尺 rc=0(绿) / 新尺 rc=1(红)`，旧尺以只读
  `/home/zen/cjtmp/gate/order191.py` 调用（`:199`），未改动。
- **牙串**：v2 `out/order191.teeth.txt` 前 5 行与 `gate/out/order191.teeth.txt`（锚 `c7d57804b0c8`）
  `cmp` 全等；追加两条注释形 + 早开早关后共 **8 条**，新 sha12=**`c180609b2f4e`** —— sha 已换（工单 §2）。
- **FN 放宽**：先只换正则空跑，旧尺输出逐字节不变；命中 52 处 func 头，六函数行号不变。

### 5b. 验收新认——回灌批必须一并改的消费端（六处硬编码臂账）

`gate/` 现件把 order191 的臂数钉死成 6，补牙后不改就是**新尺绿、消费端红**的双向卡：

| 件:行 | 现文案 | 回灌后要改成 |
|---|---|---|
| `close191.sh:196` | `ORDER191: OK 六臂'`（grep 串） | `ORDER191: OK 九臂'` 或退回静态前缀 |
| `close191.sh:199` | `ORDER191 臂账 [$oline] ≠ 6/6/0` | `≠ 9/9/0` |
| `close191.sh:217` | 判定叙述"ORDER191 六臂闭合" | 九臂 |
| `close191.sh:238` | `ORDER191: OK 六臂\|order191.log`（固化对照表行） | 九臂 |
| `step191.sh:288` | `ORDER191: OK 六臂'` | 九臂 |
| `step191.sh:293` | `ORDER191 臂账 [$oline] ≠ 6/6/0（恒等式一并核）` | `≠ 9/9/0` |

注意 `close191.sh:225` 自己已经立过口径"order191 那条只引静态前缀：判定行里的 6/6 是插值，
抄全串则下批改臂数双红"——上表六处正是这条口径的违例存量，而且**两处 grep 串上方的注释（
`close191.sh:195`、`step191.sh:286`）自称"只 grep 静态前缀"，实际串里却带着臂数词"六臂"**：
注释与代码互相打脸，正是坑 645 那类"差一个字符"的现场。批 189 的处置不是把 6 换成 9，而是：

- 判定行探测退回真静态前缀 `'ORDER191: OK'`；
- 臂账改成**自洽断言**（现读现核）：`ON==OP 且 OF==0 且 ON>0`，再从 `order191.sh` 现取
  `WANT_ARMS` 对一次 `ON`；写死任何数字（含 9）都会在下次增删臂时变成假红或假白名单（坑 648①）。

### 5c. 尚未做（定稿批要接）

- `nc191.sh` 侧 busy 正则补 `order191\.sh$`（#179⑤）：agent 守"仓只读"未动；v2 驱动自身已对齐。
- `close192` §2b 固化清单 +3 串（`只存在于块注释` / `只存在于行尾注释` / `早开早关`）。
- 回灌后按坑 650 补**双向对拍**（含数据件 `order191.teeth.txt`、`baseline.json`），单向 `cp` 会把台架留在旧值。
- 配平尺的两个顺带分支（多余 unlock 孤儿、窗内多 snap）目前无专属反证臂 ⇒ 若要钉死需臂账 9→11，本批止于九臂。
- 小缺陷：`order191.sh` 的清理腿（`:36` `rm -f "$O"/order191.*.{out,mut}`）排在 uid 守卫（`:47`）之前
  ⇒ 目录属主与启动 uid 不一致时先喷一串 permission denied 再 FATAL，真实原因被淹。守卫应先于副作用。
