# Step 4 改名前置核验（批 178 现树实测）

目的：#112 认的三道闸到批 178 已隔了两个改动包归属的批次，改名腿开工前必须重新量一遍。
本件只记**本次运行**的读数（坑 528 同族：抄来的数一定盖掉现场），用法：
`cd tools/refactor-gate/gate && python3 gate.py --root ../../.. --prefix <前缀>`。

## 闸①：`gate.py --prefix` 已接通，且错前缀不会静默出空 facts

| 臂 | 命令 | 读数 | 退出码 |
| --- | --- | --- | --- |
| 对 | `--prefix mihomo` | packages=142 / pkg_edges=789（源件 481） | 0 |
| 错 | `--prefix mutsumi`（现树还没改名，用它等于空图） | `FATAL packages=142 pkg_edges=0 … 前缀 'mutsumi' 下采不到包边 ⇒ 多半是改名没带 --prefix（#112①）` | 1 |

⇒ 「采不到边」会 **报错退出**而不是写一份全零 facts 进 records —— 这是 G1「越界边只降不升」判据
不会因为改名而假绿的根因。默认前缀仍是 `mihomo`，改名当天必须把 `--prefix mutsumi` 写进采集命令，
否则同一条腿会从"绿"翻成"红在尺子上"。

## 闸②：可见名站点硬编码旧名，改名后不 re-base 基线一定 FAIL（不会假绿）

`gate.py:232-238` 的 `visible_names` 五站点，匹配串里带旧名的有三条：

- `path_name`：`constant/path.cj` 的 `String("mihomo")`（另有宽松兜底分支 `|let Name`）
- `version_name`：`constant/version.cj` 的 `MihomoName`
- `banner`：`hub/entry/entry.cj` 的 `println("Mihomo Meta`

判定侧 `judge.py:33-38 name_value()`：站点取不到时返回 `None`，而 `judge.py:139-141` 拿
`(文件, 行内容)` 元组与基线比 ⇒ 基线有值、现值 `None` 即不等即 **FAIL**。
所以改名当天 G3 的可见名腿**必然先红**，正确处置是「改代码 → 重采 facts → 重定 `baseline.json`
的 visible_names」，而不是把腿注掉（`#120` 定 over-bound 口径时同理：尺子变了就重定基线，别改判据）。

## 闸③：rename-map 已按现树重算，但发现 HEAD 那份带着旧计数

`gen_rename_map.py` 重算读数：144 行（2 行注释头 + **142 个包全覆盖**）、新名唯一 142 个、
verify 深包 import **594 条 / 103 个包**（成员级切分后；原始串 133 种）全部命中表内。
模块分布：mutsumi-core=40、mutsumi-base=31、mutsumi-proto=21、mutsumi-inbound=20、mortis-ctl=7、
mutsumi-contract=6、mutsumi-outbound=4、mutsumi-resolve=4、mutsumi-geo=4、mutsumi-schema=4、mutsumi-log=1。

与 HEAD（批 177 `ddc8113` 提交的那份）差 **6 行**，逐条来路：

- `mihomo.constant` files_declaring **11 → 13**：`src/constant/auth.cj`、`src/constant/limit.cj`
  正是 **`ddc8113` 本批新落树**的两件（`git log -1 -- src/constant/auth.cj` = ddc8113）。
  ⇒ 批 177 的表是在那两件落树**之前**生成的，回灌时没重跑生成器，于是"入库件 ≠ 入库树"。
- `mihomo.transport.socks5` 3 → 5、`mihomo.adapter.inbound` verify 引用 4 → 5、
  `common.net` 55 → 56、`common.netip` 28 → 29、`constant` verify 引用 39 → 42：批 178 边 3 的
  包归属改动（四件下沉 socks5 + `t_alias181.cj` 新面）带来的正常校准。
- `component.ratelimit` verify 引用 2 → 1：**表是对的，我的 grep 是错的**——裸
  `grep -c 'component\.ratelimit' verify/src/*.cj` 得 2，其中 `main.cj:950` 那条是注释里的路径提及，
  真实 import 只有 `t_ratelimit150e6.cj:16` 一条。别拿 grep 行数当表读数。

⇒ **新立的规矩**：改名提交前，`gen_rename_map.py` 必须是**最后一个跑的工具**（任何动 src 包归属或
verify 面的腿在它之后重跑它），并把它的 diff 与改名代码放同一个提交；否则 Step 4 会带着上批的旧计数走。
表头已声明「生成物，勿手改」，改规则只动 `gen_rename_map.py` + `modules.map`。

## 仍未清的改名前置（2026-12-19 复核）

- ~~**#70**：`OptVal` 的 FQN 反射向量在 verify 侧零覆盖~~ —— **已关**：批 179 落 `t_fqn182.cj`（182A，17 条）
  把六类向量全覆盖（`facts.full.json` 的 `fqn_vector_verify_coverage` 六项各 ≥1 件），并有
  NC182 四臂（A–D）+ 批 180 六臂（E–J）共十条反证钉着"改坏必红"。
  ⇒ 剩下的改名前置只有两道：**registry 化** 与 **分目录**。
- 计划口径：`registry 化 → 改名 → 切 workspace → 分目录`，**改名与切 workspace 两个可独立回滚的提交**。
- ⚠ 改名当天还要顺带清的两处（都是"尺子跟着被测物一起动"型）：
  ① `gate/omitempty_scan.py:31-32` 把 `isEmptyValue` 的白名单前缀逐字抄了一遍
  （`mihomo.common.structure.OptVal<` 等，另有简单名→全限定名的映射表）；改名后须同步，
  否则 #141 那 447 行读数里 407 条 EFFECTIVE 会一夜翻成"永不生效"（尺子自己动，被测物没动，坑 549）。
  `gate.py` 本身不含 `OptVal<` 字面量（实测 grep=0），前缀只走 `--prefix`（闸①）——别改错文件。
  ② `records/FQN-VECTORS-70.md` 第五节的 9 处字面量清单是**逐字抄的现树**，改名提交里它必须与代码同批改，
  否则 `close1NN` 的锚点计数会红在尺子上（坑 549 同族）。
