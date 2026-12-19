> **验收（批 181，本仓侧复核人：Qoder）** —— 复核办法：逐条 `文件:行号` 与真树比对（68 条唯一引用），
> 总量按交件自述口径 `grep -rnI '/home/' mm verify`（排除 `.git/target/out`）复现。
> - **可用**：全部引用起点行内容 100% 命中，含 §二 的「门控行」约定与 §八 的标准系统路径（后者不计入 #30）。
>   §六 的 1 处已坐实在 `verify/cjpm.toml:12`（`link-option` 把 `/home/zen/MiaoMeng/third_party/quictls` 烤进链接命令）；
>   `mm/cjpm.toml` 零命中。§九 内部自洽（10+67+44+1+411=533；69+464=533）。
> - **意见 ①**：两条区间尾行越界 ⇒ `verify/src/t_stls154c.cj:201-224`（实 217 行）、`verify/src/t_stls154h.cj:575-595`（实 591 行）。起点对、尾行写超。
> - **意见 ②**：文首「共 588 处字面量 / 505 行」与 §9.1「合计 533」是两个单位（字面量**处** vs **行**），须各自标注；
>   且交件快照已陈旧 ⇒ 真树现测 **621 处 / 532 行**（差值来自批 181 新加的 `ncstrand184.sh` 四臂与 `inj_strand184.py`，非交件错报）。
> - **意见 ③**：§二 那 6 处「静默门控」不是可移植性问题而是**假绿**问题，与 #149/坑 589 同族；
>   Step 4 改名前置处置时按「门控不成立必须显式 SKIP 计数」口径，别并进路径参数化一批。

# CA-T3（只读盘点）：仓内「烤死构建机绝对路径」站点清单（内部编号 #30）

> 只读盘点：全程未修改/新建/删除 `mm/`、`verify/` 下任何文件，未运行 `cjpm` 或任何构建/测试命令。
> 唯一产物：本文件。所有结论均带 `文件:行号` + 原文，可现场 `grep` 复核。
> 扫描命令（可复现）：`grep -rnI '/home/' mm verify`（`-I` 跳过二进制，如 `verify/item_data.dat`；`.git/` 元数据不计入）。
> 两棵树里 `/home/` 前缀**全部是 `/home/zen`（共 588 处字面量 / 505 行）**，`/root` 仅 2 处(全在 `refactor-gate/install.sh`)，`~/` 仅 1 处(`refactor-gate/README.md:7`)。另有大量 `/tmp/...`、`/usr/...`、`/etc/...`、`/proc/self/...` 绝对字面量，按口径分节处理。

## 一、分类口径（先定性，再列表）

### 1.1「烤死的绝对路径」如何界定
- 指代码/脚本/文档里写死的、以 `/`、`~/` 开头的**绝对路径字面量**，且其根是**某台具体构建机/具体用户**的（本仓即 `/home/zen/...`、`/root/...`、`~/cjtmp`、以及作者私有目录 `/tmp/deveco/...`）。
- 「手工构造」边界：只统计**字面量本身**。若同一条路径靠 `${VAR:-/home/zen/...}` 提供默认值，也算站点（默认值仍烤死），但在「建议」列注明「已部分参数化（仅默认值烤死）」。
- **边界（标准系统/运行时路径，非 #30）**：`/proc/self/...`、`/etc/hosts`、`/etc/resolv.conf`、`/usr/bin/*`、通用 `/tmp/<名字>`（非 `/tmp/deveco`）不是「某构建机私有」路径，跨 Linux 普遍成立，单列第 8 节，不计入 #30 主账（但列出以免漏项）。

### 1.2「类型」取值
产品源码（`mm/src/**`）/ 测试面（`verify/src/t_*.cj`）/ 台架脚本（`verify/run_*.sh`、`refactor-gate/gate/*.sh`、`install.sh`、`import.sh`）/ 构建脚本&配置（`verify/cjpm.toml`）/ 文档（`refactor-gate/records/*`、`README.md`；以及源码里的注释性路径）/ 其它（替身源码 `refactor-gate/stage/*.cj`）。

### 1.3「用途」取值
测试数据目录 / 产物输出路径 / 日志或临时目录 / 示例展示（注释里说明 oracle/生成器来源）/ 其它（系统文件、负向样本、规则匹配样本等）。

### 1.4「影响可移植性 / 建议处置」取值
- 影响：**会**（换机/换用户就崩，或静默少测/假绿）/ **不会**（只是注释或标准系统路径）/ **需人工判断**。
- 建议：**参数化**（环境变量/命令行）/ **改相对路径** / **留在文档里即可** / **需人工判断**。

### 1.5 分组约定
同一文件内**用途/处置完全相同**的多个命中合并一行，「位置」列**逐行列出每个行号**，均精确到该行；「原字面量」贴代表行原文（其余同型可按行号现场核对）。

---

## 二、最危险一族：路径不存在 → 不报错、只静默少测（先说重点）

> 这些站点**换机后不会红**，而是让「全套绿」里悄悄缺掉互通/资产/性能腿。是本票第一优先。

| 位置 | 原字面量 / 关键代码 | 类型 | 用途 | 影响可移植性 | 建议处置 |
| --- | --- | --- | --- | --- | --- |
| verify/src/t_reality_e2e.cj:123-125 | `if (env.getVariable("REALITY_E2E").isNone()) {`<br>`    return`<br>`}` | 测试面 | 互通 e2e 门控（对端 `/home/zen/cjtmp/interop/rserver-bin`） | 会（env 未设即静默 return，整段 reality 互通不跑仍绿） | 参数化（`run_reality_e2e.sh` 里 `WORK=/home/zen/cjtmp/interop` 烤死，换机无该 bin/env ⇒ 永远跳过） |
| verify/src/t_snell151b_e2e.cj:131-134 | `public func tSnell151BE2e(): Unit {`<br>`    if (env.getVariable("SNELL151B_E2E") != "1") {`<br>`        return` | 测试面 | 互通 e2e 门控（对端 `…/interop/snelltip-bin`） | 会（同上，静默少测） | 参数化 |
| verify/src/t_gost151c_e2e.cj:216-219 | `public func tGost151CE2e(): Unit {`<br>`    if (env.getVariable("GOST151C_E2E").isNone()) {`<br>`        return` | 测试面 | 互通 e2e 门控（对端 `…/interop/gostws-bin`） | 会（同上） | 参数化 |
| verify/src/t_stls154c.cj:201-224 | `let v1 = s154Env("STLS154C_PEER_V1")`<br>`if (v2 != "") { … }`<br>`if (bad != "") { … }`<br>`if (v1 != "") { … }` | 测试面 | 互通 e2e 门控（对端 `…/interop/stlspeer-bin`） | 会（env 空则三段互通腿全跳，仅留离线腿） | 参数化 |
| verify/src/t_stls154h.cj:575-595 | `let peer = stlsHEnv("STLS154H_PEER_V3")`<br>`if (peer != "") { … }`<br>`if (bad != "") { … }`<br>`if (ff != "") { … }` | 测试面 | 互通 e2e 门控（对端 `…/interop/stlspeer-bin -version 3`） | 会（同上） | 参数化 |
| verify/src/t_stls154f.cj:671-672（及 17 行注释） | `let listenV2 = s154Env("STLS154F_LISTEN_V2")`<br>`let backendV2 = s154Env("STLS154F_BACKEND_V2")` | 测试面 | 互通/入站门控（`STLS154F_SERVE=1` 才起；由 `run_stls154f_e2e.sh` 编排） | 会（Go 真客户端腿静默不跑；离线腿仍跑） | 参数化 |
| mm/tools/refactor-gate/gate/perfcmp.py:248 | `…（解析不了 = Step 2 会静默退回红线）。"""` | 台架脚本 | 性能门禁判定 | 会（噪声带 `perf.noise.json` 缺/坏 ⇒ 静默退回固定 3% 红线，变假精确） | 需人工判断（保留显式告警/缺失即红） |
| mm/tools/refactor-gate/gate/perfcmp.py:428 | `warns.append(f"{key}: 缺 cand 配对，跳过 A/B（基线只记绝对值）")` | 台架脚本 | 性能 A/B 判定 | 会（缺配对即跳过 A/B 只记绝对值，弱化判定） | 需人工判断 |

> 一句话：`verify/src` 里 5 个互通 e2e（reality / snell151b / gost151c / stls154c / stls154h）与 `t_stls154f` 的 Go 腿，
> 全靠**环境变量**开启，而这些 env 及其指向的 `…/interop/*-bin` 又来自 `verify/run_*.sh` 与注释里烤死的 `/home/zen/cjtmp/interop`。
> 换机后「没报错、少测一大半」——正是本票要抓的形态。

---

## 三、主表 A：产品源码 `mm/src`（共 10 处，均不影响可移植性）

| 位置 | 原字面量 | 类型 | 用途 | 影响可移植性 | 建议处置 |
| --- | --- | --- | --- | --- | --- |
| mm/src/transport/vmess/websocket.cj:16 | `// 用 Go 1.27 真库逐条对拍，向量见 verify 的 t_ws154d（oracle /home/zen/cjtmp/ws154d/main.go）。` | 产品源码(注释) | 示例展示（对拍来源） | 不会（仅注释） | 留在文档里即可 |
| mm/src/transport/vmess/websocket.cj:245 | `// 向量由 /home/zen/cjtmp/ws154d/main.go（Go 1.27 真库）对拍得到。` | 产品源码(注释) | 示例展示 | 不会 | 留在文档里即可 |
| mm/src/config/schema160.cj:6 | `// （批 160-B，生成器 /home/zen/cjtmp/ty160/gen/）。表里每一行是「配置路径 → Go` | 产品源码(注释) | 示例展示 | 不会 | 留在文档里即可 |
| mm/src/component/tls/x509build.cj:14 | `// 本文件的模板与 Go 的输出**逐字节一致**（oracle：/home/zen/cjtmp/certgen，` | 产品源码(注释) | 示例展示 | 不会 | 留在文档里即可 |
| mm/src/component/tls/hello_presets.cj:5 | `// **本文件由 /home/zen/cjtmp/reality150/gen_cj.py 自动生成，请勿手工编辑。**` | 产品源码(注释) | 示例展示 | 不会 | 留在文档里即可 |
| mm/src/component/tls/hello_native.cj:5,6 | `// **本文件由 /home/zen/cjtmp/native154k/gen_native.py 从`<br>`// /home/zen/cjtmp/stls154i/goch_v3native.bin 机械抽取，请勿手工编辑。**` | 产品源码(注释) | 示例展示 | 不会 | 留在文档里即可 |
| mm/src/common/signal/signal.cj:11 | `// 探针实证（sig_probe.cj / sig_probe5.cj / sig_probe6.cj，均在 /home/zen/cjtmp）：…` | 产品源码(注释) | 示例展示 | 不会 | 留在文档里即可 |
| mm/src/dns/system.cj:146 | `const resolvConf: String = "/etc/resolv.conf"` | 产品源码 | 其它（系统文件） | 不会（Linux 标准路径） | 需人工判断 |
| mm/src/component/resolver/hosts/hosts.cj:19 | `let hostsFilePath: String = "/etc/hosts"` | 产品源码 | 其它（系统文件） | 不会（Linux 标准路径） | 需人工判断 |

> 说明：产品源码里 `/home/zen/...` **全部在注释里**（生成器/oracle 溯源），运行期不读；`/etc/*` 是标准系统文件。故产品源码**零**「换机即崩」的烤死路径。

---

## 四、主表 B：测试面 `verify/src`（共 67 处 = 功能 41 + 注释 26）

### B1. 功能性绝对路径（真的会被读到 / 写 / 链接，共 41 处）

| 位置 | 原字面量 | 类型 | 用途 | 影响可移植性 | 建议处置 |
| --- | --- | --- | --- | --- | --- |
| verify/src/t_mmdb.cj:18 | `let TESTDATA_DIR: String = "/home/zen/MiaoMeng/verify/testdata"` | 测试面 | 测试数据目录（**全仓 ~20 处 testdata 用例的公共根**） | 会（换机后所有 `TESTDATA_DIR` 派生用例取不到夹具） | 参数化（env）/改相对 |
| verify/src/t_geo163.cj:62 | `let dir = "/home/zen/cjtmp/rss162"` | 测试面 | 测试数据目录（`geosite.dat` 真实资产） | 会（62-68 行 `fs.File.readFrom(dat)` 无存在性守卫，缺即抛错崩） | 参数化/改相对 |
| verify/src/t_quicpoll168.cj:151,152 | `opts.certFile = "/home/zen/MiaoMeng/verify/testdata/quic/server.crt"`<br>`opts.keyFile  = ".../quic/server.key"` | 测试面 | 测试数据目录（证书） | 会 | 参数化/改相对 |
| verify/src/t_hy2queue161.cj:64,65,204,205 | `opts.certFile/keyFile = "/home/zen/MiaoMeng/verify/testdata/quic/server.crt/.key"`（两组） | 测试面 | 测试数据目录（证书） | 会 | 参数化/改相对 |
| verify/src/t_hy2_server.cj:45,46,128,129 | `let cert = "/home/zen/MiaoMeng/verify/testdata/quic/server.crt"`<br>`let key  = ".../server.key"`（两组） | 测试面 | 测试数据目录（证书） | 会 | 参数化/改相对 |
| verify/src/t_hy2_bulk.cj:54,55 | `opts.certFile/keyFile = "/home/zen/MiaoMeng/verify/testdata/quic/server.crt/.key"` | 测试面 | 测试数据目录（证书） | 会 | 参数化/改相对 |
| verify/src/t_doh3.cj:84,85 | `opts.certFile/keyFile = "/home/zen/MiaoMeng/verify/testdata/quic/server.crt/.key"` | 测试面 | 测试数据目录（证书） | 会 | 参数化/改相对 |
| verify/src/t_ruleset175.cj:59,60 | `let ipPath = "/tmp/deveco/verify_ruleset175_ip.txt"`<br>`let domPath = "/tmp/deveco/verify_ruleset175_dom.txt"` | 测试面 | 临时/工作目录（含私有名 `deveco`） | 会（`/tmp/deveco` 不存在则写失败） | 参数化/改相对 |
| verify/src/t_strategy172.cj:140 | `let path = "/tmp/deveco/verify_strategy172.txt"` | 测试面 | 临时/工作目录 | 会（同上） | 参数化/改相对 |
| verify/src/t_rules.cj:967,993 | `let tmpPath = "/tmp/deveco/verify_ruleset.txt"`<br>`let tmpPath = "/tmp/deveco/verify_fetcher.txt"` | 测试面 | 临时/工作目录 | 会（同上） | 参数化/改相对 |
| verify/src/t_entry.cj:211,261 | `let home = "/tmp/deveco/entry-main"`<br>`let home = "/tmp/deveco/entry-e2e"` | 测试面 | 临时/工作目录 | 会（含私有名 `deveco`；有 `if !exists create` 兜底但根仍烤死） | 参数化/改相对 |
| verify/src/t_unix.cj:12,47 | `let path = "/tmp/mihomo-unix-verify.sock"` | 测试面 | 日志或临时目录 | 需人工判断（通用 `/tmp`，Windows 无） | 可留（临时）/改相对 |
| verify/src/t_ui.cj:88,98,127 | `let dir = "/tmp/mm-ui-verify"`<br>`fs.File.writeTo("/tmp/mm-ui-secret.txt", ...)`<br>`fs.remove("/tmp/mm-ui-secret.txt")` | 测试面 | 日志或临时目录 | 需人工判断（通用 `/tmp`） | 可留（临时） |
| verify/src/t_quic.cj:161 | `fs.File.writeTo("/tmp/tp.bin", tpz.Encode())` | 测试面 | 日志或临时目录 | 需人工判断（通用 `/tmp`） | 可留（临时） |
| verify/src/t_hub.cj:333,340 | `hub.WithExternalControllerUnix("/tmp/mm.sock")(cfg)`<br>`…, "/tmp/mm.sock")` | 测试面 | 日志或临时目录（unix sock） | 需人工判断（通用 `/tmp`） | 可留（临时） |
| verify/src/t_http.cj:197,219,239 | `let path = "/tmp/mm_http_vehicle_test.txt"` / `"/tmp/mm_geo_download_test.dat"` / `"/tmp/mm_http_etag_test.txt"` | 测试面 | 日志或临时目录 | 需人工判断（通用 `/tmp`） | 可留（临时） |
| verify/src/t_adapter.cj:372 | `let caPath = "/tmp/mm-verify-ca-${...}.pem"` | 测试面 | 日志或临时目录 | 需人工判断（通用 `/tmp`） | 可留（临时） |
| verify/src/t_rules.cj:601,603,625,627 | `RC.Process("/usr/bin/ss-local", ...)` / `m3.ProcessPath = "/usr/bin/ss-local"` / `RC.Process("/usr/bin/*", ...)` / `m8.ProcessPath = "/usr/bin/curl"` | 测试面 | 示例展示（规则匹配样本，不真读文件） | 不会（只是匹配串/样本） | 可留 |
| verify/src/t_provider.cj:404 | `ovEntry("path", "/etc/passwd")` | 测试面 | 其它（"越界路径"负向样本） | 不会（负向样本，标准路径） | 可留 |

### B2. 注释性路径（生成器/oracle 溯源，共 26 处，均"不会"）

| 位置 | 原字面量（代表） | 类型 | 用途 | 影响可移植性 | 建议处置 |
| --- | --- | --- | --- | --- | --- |
| verify/src/main.cj:703,733 | `// 字节级对拍（向量由 /home/zen/cjtmp/mlkem154i/gen_test.py 从 Go oracle 生成）。` / `// （/home/zen/cjtmp/vec154g）；…` | 测试面(注释) | 示例展示 | 不会 | 留在文档里即可 |
| verify/src/t_signal152.cj:21,758 | `// /home/zen/cjtmp/sigtest/cycle2.sh 与 traffic2.sh 覆盖…` / `// C 语言探针（/home/zen/cjtmp/probeC.c）…` | 测试面(注释) | 示例展示 | 不会 | 留在文档里即可 |
| verify/src/t_proxies166.cj:4 | `// 金标准由 /home/zen/cjtmp/perf162/fx166.py 从…` | 测试面(注释) | 示例展示 | 不会 | 留在文档里即可 |
| verify/src/t_geo163.cj:5 | `// 资产目录 /home/zen/cjtmp/rss162（geosite.dat 4,372,649B …）。` | 测试面(注释) | 示例展示 | 不会 | 留在文档里即可 |
| verify/src/t_x509mini.cj:5 | `// **本文件由 /home/zen/cjtmp/x509b/x509_gen.py 自动生成…**` | 测试面(注释) | 示例展示 | 不会 | 留在文档里即可 |
| verify/src/t_ws154d.cj:6 | `// streamWebsocketConn 的请求构造，见 /home/zen/cjtmp/ws154d/main.go）…` | 测试面(注释) | 示例展示 | 不会 | 留在文档里即可 |
| verify/src/t_tls13b.cj:5 | `// **本文件由 /home/zen/cjtmp/tls13b/gen_cj.py 从 rfc8448.json 自动生成…**` | 测试面(注释) | 示例展示 | 不会 | 留在文档里即可 |
| verify/src/t_stls154h.cj:18 | `// 对端是 /home/zen/cjtmp/interop/stlspeer-bin 以 -version 3 -listen 起的` | 测试面(注释) | 示例展示 | 不会 | 留在文档里即可 |
| verify/src/t_stls154g.cj:13,45 | `// …（oracle：/home/zen/cjtmp/vec154g，` / `// ---- Go oracle 向量（/home/zen/cjtmp/vec154g/out.txt…` | 测试面(注释) | 示例展示 | 不会 | 留在文档里即可 |
| verify/src/t_stls154c.cj:11 | `// 对端是 /home/zen/cjtmp/interop/stlspeer-bin —— 直接 import 上游` | 测试面(注释) | 示例展示 | 不会 | 留在文档里即可 |
| verify/src/t_snell151b_e2e.cj:5 | `// 对端 /home/zen/cjtmp/interop/snelltip-bin 直接编译自上游 tip…` | 测试面(注释) | 示例展示 | 不会 | 留在文档里即可 |
| verify/src/t_reality_e2e.cj:5 | `// 对端是 /home/zen/cjtmp/interop/rserver-bin：…` | 测试面(注释) | 示例展示 | 不会 | 留在文档里即可 |
| verify/src/t_reality150f.cj:10 | `// 两条都在 /home/zen/cjtmp/interop 上…实测对拍过` | 测试面(注释) | 示例展示 | 不会 | 留在文档里即可 |
| verify/src/t_reality150e.cj:5 | `// oracle 是 Go：/home/zen/cjtmp/certgen 用` | 测试面(注释) | 示例展示 | 不会 | 留在文档里即可 |
| verify/src/t_reality150d.cj:5 | `// **本文件由 /home/zen/cjtmp/realmangle/gen.py 自动生成…**` | 测试面(注释) | 示例展示 | 不会 | 留在文档里即可 |
| verify/src/t_reality150c.cj:5 | `// **本文件由 /home/zen/cjtmp/reality150/gen_cj.py 自动生成…**` | 测试面(注释) | 示例展示 | 不会 | 留在文档里即可 |
| verify/src/t_native154lg.cj:5 | `// **由 /home/zen/cjtmp/native154k/gen_native.py … 生成…**` | 测试面(注释) | 示例展示 | 不会 | 留在文档里即可 |
| verify/src/t_native154l.cj:15,16 | `// 金标准：Go 侧真发出去的整条记录 /home/zen/cjtmp/stls154i/goch_v3native.bin，` / `// 由 /home/zen/cjtmp/native154k/gen_native.py 机械抽成两份…` | 测试面(注释) | 示例展示 | 不会 | 留在文档里即可 |
| verify/src/t_mlkem154i.cj:5,6 | `// **本文件的向量由 /home/zen/cjtmp/mlkem154i/gen_test.py 从 Go oracle 生成**` / `// （oracle 源码 /home/zen/cjtmp/mlkem154i/oracle/main.go…` | 测试面(注释) | 示例展示 | 不会 | 留在文档里即可 |
| verify/src/t_gost151c_e2e.cj:5 | `// 对端是 /home/zen/cjtmp/interop/gostws-bin：…` | 测试面(注释) | 示例展示 | 不会 | 留在文档里即可 |
| verify/src/t_gost151c.cj:7 | `// …Go 真库互通见 /home/zen/cjtmp/interop（gobwas/ws + metacubex/smux）。` | 测试面(注释) | 示例展示 | 不会 | 留在文档里即可 |

（以上注释共 26 行，覆盖 21 个文件；行号以本表「位置」列为准。）

---

## 五、主表 C：台架脚本 `verify/run_*.sh`（共 44 处，均"会"）

> 这些 `run_*.sh` 是 e2e 编排脚本。多处已用 `${VAR:-/home/zen/...}` 提供默认值，但**默认值仍烤死**，且 `cd /home/zen/MiaoMeng/verify`、`source /home/zen/cangjie/.../envsetup.sh`、`LD_LIBRARY_PATH=...` 是硬写。

| 位置 | 原字面量（代表 + 全行号） | 类型 | 用途 | 影响可移植性 | 建议处置 |
| --- | --- | --- | --- | --- | --- |
| verify/run_stls154f_e2e.sh:15,16,26,27,69,70,71,72 | `WORK=/home/zen/cjtmp/interop`（15）；`LOGDIR=/home/zen/cjtmp/e2e/stls154f`（16）；`GOCACHE=/home/zen/cjtmp/gocache GOMODCACHE=/home/zen/go/pkg/mod`（26）；`TMPDIR=/home/zen/cjtmp`（27,71）；`cd /home/zen/MiaoMeng/verify || exit 1`（69）；`source /home/zen/cangjie/cangjie/envsetup.sh`（70）；`LD_LIBRARY_PATH=/home/zen/cangjie/...`（72） | 台架脚本 | 产物输出/测试数据/临时/SDK | 会 | 参数化（env） |
| verify/run_stls154c_e2e.sh:8,9,20,21,63,64,65,66 | `WORK=/home/zen/cjtmp/interop`；`LOGDIR=/home/zen/cjtmp/e2e/stls154c`；`GOCACHE/GOMODCACHE`；`TMPDIR`；`cd /home/zen/MiaoMeng/verify`；`source …/envsetup.sh`；`LD_LIBRARY_PATH` | 台架脚本 | 同上 | 会 | 参数化 |
| verify/run_snell151b_e2e.sh:8,9,59,60,61,62 | `BIN=${SNELLTIP_BIN:-/home/zen/cjtmp/interop/snelltip-bin}`（8，已部分参数化）；`LOGDIR=/home/zen/cjtmp/e2e/snell151b`；`cd /home/zen/MiaoMeng/verify`；`source …envsetup.sh`；`TMPDIR`；`LD_LIBRARY_PATH` | 台架脚本 | 同上 | 会 | 参数化 |
| verify/run_reality_e2e.sh:7,8,21,22,45,46,47 | `WORK=/home/zen/cjtmp/interop`；`LOGDIR=/home/zen/cjtmp/e2e`；`GOPROXY="file:///home/zen/go/pkg/mod/cache/download"`（21）；`TMPDIR`；`cd /home/zen/MiaoMeng/verify`；`source …envsetup.sh` | 台架脚本 | 同上 | 会 | 参数化 |
| verify/run_mlkem154iw_e2e.sh:10,11,12,17,18,20,21 | `WORK=${WORK:-/home/zen/cjtmp/mlkem154i/e2e}`（10）；`VERIFY=${VERIFY:-/home/zen/MiaoMeng/verify}`（11）；`PEER_DIR=/home/zen/cjtmp/interop/stlspeer`（12）；`source …envsetup.sh`；`TMPDIR`；`GOCACHE=${GOCACHE:-…}`；`GOMODCACHE=${GOMODCACHE:-…}` | 台架脚本 | 同上 | 会（默认值烤死） | 参数化 |
| verify/run_gost151c_e2e.sh:8,9,20,21,60,61,62,63 | `WORK=/home/zen/cjtmp/interop`；`LOGDIR=/home/zen/cjtmp/e2e/gost151c`；`GOCACHE/GOMODCACHE`；`TMPDIR`；`cd /home/zen/MiaoMeng/verify`；`source …envsetup.sh`；`LD_LIBRARY_PATH` | 台架脚本 | 同上 | 会 | 参数化 |

> 补充：`run_mlkem154iw_e2e.sh:23` `if [ ! -x "$WORK/stlspeer-bin" ]; then (cd "$PEER_DIR" && go build …) || { echo "FAIL: build go peer"; exit 1; }` —— 该守卫是**硬失败**（非静默），但依赖 `$PEER_DIR=/home/zen/cjtmp/interop/stlspeer`（换机无源码即 FAIL）。

---

## 六、主表 D：构建脚本 & 配置 `verify/cjpm.toml`（1 处，必改）

| 位置 | 原字面量 | 类型 | 用途 | 影响可移植性 | 建议处置 |
| --- | --- | --- | --- | --- | --- |
| verify/cjpm.toml:12 | `link-option = "-l:libssl.so.4 -l:libcrypto.so.4 -L/home/zen/MiaoMeng/third_party/quictls -l:libquictlsbridge.so -rpath=/home/zen/MiaoMeng/third_party/quictls"` | 构建脚本&配置 | 链接器库搜索/-rpath | **会**（他机无该 third_party 目录 ⇒ `cjpm build` 链接即失败；`-rpath` 还会把运行期库路径钉死） | 参数化（env/相对仓库内 third_party） |

> `mm/cjpm.toml` 无任何绝对路径；`verify/config.yaml` 仅 `mixed-port: 7890`，无路径。

---

## 七、主表 E：台架工装 `mm/tools/refactor-gate`（共 411 处，含 `/home/zen` 410 + `~/` 1）

> 性质：这是「重构门禁台架」，**按其设计**仓库存的是验证机原文，路径**不在仓内参数化**，改机时靠 `install.sh` 做前缀重写（README 明说过原因：大量路径在单引号串里，`${VAR}` 不展开）。详见 `install.sh:1-15` 与 `README.md:20-30`。
> 因此分类上属「台架工装」——**会**（若在非验证机上直接跑原脚本则崩/假裁决），但**有既定的安装期参数化机制**，故建议多为「用 install.sh 重写根路径（已有机制）」；其中 `records/`、`stage/`、`README` 为文档/替身，可留。

### E1. `gate/*.sh` 腿脚本（台架/构建脚本，共 315 处）
> 统一形态：`G=/home/zen/cjtmp/gate`、`ENV='source /home/zen/cangjie/cangjie/envsetup.sh …; LD_LIBRARY_PATH=/home/zen/cangjie/...; TMPDIR=/home/zen/cjtmp'`、`cd /home/zen/MiaoMeng/verify && cjpm build` 等。下表「行号」为该文件全部命中行，代表字面量取首行。

| 文件 | 行号 | 代表字面量 |
| --- | --- | --- |
| gate/step2g.sh | 10,12,13,14,15,39,50 | `G=/home/zen/cjtmp/gate` |
| gate/step2f.sh | 13,15,16,17,18,49,60 | `G=/home/zen/cjtmp/gate` |
| gate/step2e.sh | 6,8,10,11 | `BASE=${BASE:-/home/zen/MiaoMeng/artifacts/beta1/miaomeng-cli-linux-x86_64}` |
| gate/step2d.sh | 8,10,11,12,13,31,42 | `G=/home/zen/cjtmp/gate` |
| gate/step2c.sh | 6,8,10,11 | `CANDDIR=/home/zen/cjtmp/cand` |
| gate/step2b.sh | 8,10,11,12,13,29,42 | `G=/home/zen/cjtmp/gate` |
| gate/step1_udpdiag.sh | 8,29 | `--bin "${UDIAG_BIN:-/home/zen/MiaoMeng/artifacts/beta1/miaomeng-cli-linux-x86_64}"` |
| gate/step1_requeue6.sh | 7 | `G=/home/zen/cjtmp/gate` |
| gate/step1_requeue4.sh | 9 | `G=/home/zen/cjtmp/gate` |
| gate/step1_requeue3.sh | 11 | `G=/home/zen/cjtmp/gate` |
| gate/step1_requeue2.sh | 6 | `G=/home/zen/cjtmp/gate` |
| gate/step1_requeue.sh | 8,12 | `G=/home/zen/cjtmp/gate` |
| gate/step183.sh | 22,24,26,28,104,108,109,144,156 | `G=/home/zen/cjtmp/gate` |
| gate/step182.sh | 20,22,24,26,113,125 | `G=/home/zen/cjtmp/gate` |
| gate/step181.sh | 19,21,23,26,138,150,165 | `G=/home/zen/cjtmp/gate` |
| gate/step180.sh | 14,16,18,20,83,95 | `G=/home/zen/cjtmp/gate` |
| gate/step179.sh | 10,12,13,14,61,70 | `G=/home/zen/cjtmp/gate` |
| gate/step177.sh | 10,12,13,14,16,69,80 | `G=/home/zen/cjtmp/gate` |
| gate/snap183.sh | 24,25 | `L=/home/zen` |
| gate/run_gate.sh | 25,27,28,32,189,191,194 | `G=/home/zen/cjtmp/gate` |
| gate/ref85.sh | 19,21,22,24,43,47,96 | `G=/home/zen/cjtmp/gate` |
| gate/quiet184.sh | 3,4,5,6,9 | `source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1` |
| gate/probe83.sh | 9,10,11 | `S=/home/zen/cjtmp/stage` |
| gate/nc184.sh | 25,27,29,65,70,86 | `G=/home/zen/cjtmp/gate` |
| gate/nc183.sh | 30,32,33,34,38,111,116,125 | `G=/home/zen/cjtmp/gate` |
| gate/nc182.sh | 27,29,30,31,34,98,103,111 | `G=/home/zen/cjtmp/gate` |
| gate/nc181.sh | 16,19,21,22,23,27,80,85,91 | `# 坑 542 本件与 /home/zen/cjtmp/gate 台架副本必须逐字节一致…` |
| gate/nc180.sh | 17,19,21,22,23,24,44,46,63,72 | `G=/home/zen/cjtmp/gate` |
| gate/nc179.sh | 13,15,16,17,18,19,20,54,64 | `G=/home/zen/cjtmp/gate` |
| gate/nc178.sh | 11,13,14,15,16,17,53,62 | `G=/home/zen/cjtmp/gate` |
| gate/nc177.sh | 9,11,12,13,14,34,43 | `G=/home/zen/cjtmp/gate` |
| gate/nc176.sh | 9,11,12,13,14,39,48 | `G=/home/zen/cjtmp/gate` |
| gate/nc175.sh | 19,21,22,23,24,25,49,57 | `G=/home/zen/cjtmp/gate` |
| gate/nc174.sh | 13,15,16,17,18,45,52,87,111 | `G=/home/zen/cjtmp/gate` |
| gate/nc173.sh | 9,11,12,13,14,39,48 | `G=/home/zen/cjtmp/gate` |
| gate/nc172.sh | 10,12,13,14,15,39,47 | `G=/home/zen/cjtmp/gate` |
| gate/nc171.sh | 7,9,10,11,24,32,61,64 | `G=/home/zen/cjtmp/gate` |
| gate/nc170.sh | 7,9,10,23,31 | `G=/home/zen/cjtmp/gate` |
| gate/load184.sh | 5,6,7,8,9,22 | `O=/home/zen/cjtmp/gate/out` |
| gate/load152.sh | 5,6,7,8,9,22 | `O=/home/zen/cjtmp/gate/out` |
| gate/gperf85.sh | 4,31,43,44,45,69,70 | `# …/home/zen/cjtmp/perf167/cfg/*.yaml 里…` |
| gate/gperf.sh | 20,23,24,25,41,42,321,323 | `G=/home/zen/cjtmp/gate` |
| gate/g6_lat.sh | 7,9,10,11,19,20 | `G=/home/zen/cjtmp/gate` |
| gate/g10ghost4.sh | 22,24,28,29,30,39 | `G=/home/zen/cjtmp/gate` |
| gate/g10ghost3.sh | 25,27,31,32,33,41 | `G=/home/zen/cjtmp/gate` |
| gate/g10ghost2.sh | 17,19,23,24,25,33 | `G=/home/zen/cjtmp/gate` |
| gate/g10ghost.sh | 19,21,25,29,36,74 | `G=/home/zen/cjtmp/gate` |
| gate/g10ab.sh | 13,15,16,21 | `G=/home/zen/cjtmp/gate` |
| gate/facecheck.sh | 17 | `S=${1:-/home/zen/mm-workspace}` |
| gate/close183.sh | 35,36,37,38,39,122 | `O=/home/zen/cjtmp/gate/out` |
| gate/close182.sh | 22,23,24,25 | `O=/home/zen/cjtmp/gate/out` |
| gate/build184.sh | 3,4,5,6,8,9 | `source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1` |
| gate/bench84.sh | 13,14,16 | `S=/home/zen/cjtmp/stage` |
| gate/bench83.sh | 9,10,11 | `S=/home/zen/cjtmp/stage` |
| gate/bench81.sh | 20,21,22,23 | `S=/home/zen/cjtmp/stage` |
| gate/baseline_run.sh | 10,26 | `G=/home/zen/cjtmp/gate` |

> 其余 `gate/*.sh`（nc170–nc184、step1xx、step2x、g10*、bench*、close*、build*、load*、gperf*、ref85、snap183、quiet184、facecheck、run_gate、baseline_run、g6_lat、probe83）**逐行命中**见上表各行「行号」列，均落在 `mm/tools/refactor-gate/gate/` 下。
> 复核：`grep -rnI '/home/' mm/tools/refactor-gate/gate/*.sh`（315 行）。

### E2. `gate/*.py` 驱动/判定脚本（共 52 处）

| 文件 | 行号 | 代表字面量 |
| --- | --- | --- |
| gate/udpdiag.py | 170,172,189 | `ap.add_argument("--bin", default="/home/zen/MiaoMeng/artifacts/beta1/miaomeng-cli-linux-x86_64",` |
| gate/reg83.py | 6,12,13 | `DST = "/home/zen/cjtmp/stage/main83.cj"` |
| gate/probe_delay.py | 27,28 | `env["LD_LIBRARY_PATH"] = "/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative:" + …` |
| gate/pre83.py | 13 | `ROOT = "/home/zen/MiaoMeng/miaomeng"` |
| gate/perfcmp.py | 23 | `G = "/home/zen/cjtmp/gate"` |
| gate/patch_perfcmp85.py | 20,21 | `TGT = "/home/zen/cjtmp/gate/perfcmp.py"` |
| gate/ord83.py | 12,22,23 | `ROOT = "/home/zen/..."`（写前备份到 /home/zen/cjtmp/stage/ord83.bak/） |
| gate/omitempty_scan.py | 17,23,24 | `OUT = "/home/zen/cjtmp/gate/out/omitempty141.tsv"` |
| gate/noise85.py | 17 | `O = "/home/zen/cjtmp/gate/out"` |
| gate/nc_static.py | 13,14 | `ROOT = os.environ.get("ROOT", "/home/zen/MiaoMeng/miaomeng")` |
| gate/judge.py | 45 | `for line in open("/home/zen/cjtmp/gate/lock_allowlist.txt", encoding="utf-8"):` |
| gate/inj184.py | 21,22 | `ENTRY = "/home/zen/MiaoMeng/miaomeng/src/hub/entry/entry.cj"` |
| gate/inj175.py | 16,17 | `PROV = '/home/zen/MiaoMeng/miaomeng/src/rules/provider/provider.cj'` |
| gate/gstorm.py | 31,32 | `env["LD_LIBRARY_PATH"] = "/home/zen/cangjie/..." + …` |
| gate/goracle.py | 5,14,31,38,39,305 | `GO_BIN = "/home/zen/..."`（enum 拼写对拍） |
| gate/glog.py | 32,33 | `env["LD_LIBRARY_PATH"] = "/home/zen/cangjie/..." + …` |
| gate/gload.py | 38,39 | `env["LD_LIBRARY_PATH"] = "/home/zen/cangjie/..." + …` |
| gate/gen_rename_map.py | 14,166,167 | `a.add_argument("--root", default="/home/zen/MiaoMeng/miaomeng")` |
| gate/gctl.py | 38,39 | `env["LD_LIBRARY_PATH"] = "/home/zen/cangjie/..." + …` |
| gate/gate.py | 14 | `SRC_DEFAULT = "/home/zen/MiaoMeng/miaomeng"` |
| gate/fix118.py | 28,29 | `TGT = os.environ.get("GLOG", "/home/zen/cjtmp/gate/glog.py")` |
| gate/fix117.py | 13 | `…（实测 /home/zen/cjtmp/fin179/a.cj：` |
| gate/f173.py | 10,11,70 | `O = '/home/zen/cjtmp/gate/out'` |
| gate/apply_rename.py | 32,33 | `REPO = "/home/zen/MiaoMeng/miaomeng"` |

> 复核：`grep -rnI '/home/' mm/tools/refactor-gate/gate/*.py`（52 行）。其中 `nc_static.py:13`、`fix118.py:29`、`gen_rename_map.py:166-167`、`udpdiag.py:170/172` 用 `os.environ.get/default=` 提供默认值（可 env 覆盖，但默认值烤死）。

### E3. `records/*` 证据/文档（共 22 处，文档类，可留）

| 文件 | 行号 | 代表字面量 |
| --- | --- | --- |
| records/NC.md | 1,928,929,930,931,932,933,1004 | `# 门禁记录（由 import.sh 从 /home/zen/cjtmp/gate/out 摘要…` |
| records/STEP3-cut-edges.md | 4,183,211,212,237 | `…台架路径 /home/zen/cjtmp/gate/out/ 只是原始现场。` |
| records/trial2-readout.md | 5 | `§六 原来把现场写成 /home/zen/cjtmp/gate/out/trial2/…` |
| records/facts.cut4base.json | 7626 | `"_error": "verify src not found: /home/zen/cjtmp/mapcheck/verify/src"`（历史错误记录，非活路径） |
| records/edge113-A.md | 3 | `- 仓库：/home/zen/MiaoMeng/miaomeng（分支 mutsumi）…` |
| records/edge113-B.md | 3 | `- 仓库：/home/zen/MiaoMeng/miaomeng … 源码 /home/zen/MiaoMeng/miaomeng/src` |
| records/OMITEMPTY-141.md | 28 | `对 /home/zen/MiaoMeng/mihomo-new 逐条比对…` |
| records/GHOST-ATTRIB-121.md | 8,90 | `受测件：/home/zen/cjtmp/cand/miaomengcli.fix118 …` |
| records/BASELINE-rebase-120.md | 57,100 | `runuser -u zen -- /home/zen/cjtmp/gate/run_gate.sh baseline` |

### E4. `stage/*` 替身源码/微基准（共 14 处：`*.cj` 10 + `probe180/run.sh` 4）

| 文件 | 行号 | 代表字面量 |
| --- | --- | --- |
| stage/main.cj | 571,601 | `// 字节级对拍（向量由 /home/zen/cjtmp/mlkem154i/gen_test.py …`（verify/main.cj 的替身副本，仅注释） |
| stage/main83.cj | 584,614 | 同上（注释） |
| stage/main82.cj | 597,627 | 同上（注释） |
| stage/main177.cj | 623,653 | 同上（注释） |
| stage/main176.cj | 610,640 | 同上（注释） |
| stage/probe180/run.sh | 14,15,16,17 | `source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1` / `TMPDIR=/home/zen/cjtmp` / `mktemp -d /home/zen/cjtmp/probe180.XXXXXX` |

### E5. 台架安装/导入脚本 + README（共 4+1+2+1(~/)=8 处）

| 位置 | 原字面量 | 类型 | 用途 | 影响可移植性 | 建议处置 |
| --- | --- | --- | --- | --- | --- |
| install.sh:5,11,21,68 | `SRC="${KIT_SRC:-/home/zen}"`（21，默认值烤死，可 `KIT_SRC=` 覆盖）；其余为注释（说明为何不仓内参数化） | 台架脚本 | 安装期前缀重写（参数化机制本体） | 会（默认 `/home/zen`）/ 机制自身 | 用 `install.sh` 重写根（已有机制，`KIT_SRC=` 可覆盖） |
| install.sh:17,27 | `# /root 并把 out/ 属主刷成 root…` / `…台架会铺进 /root…` | 台架脚本(注释) | 文档/防护说明（防止以 root 跑） | 不会（注释） | 留在文档里即可 |
| import.sh:8 | `# 用法：MM_BENCH=/home/zen/cjtmp bash import.sh     # 从台架目录同步` | 台架脚本(注释) | 示例展示 | 不会（注释） | 留在文档里即可 |
| README.md:20,21 | `仓库里存的是**验证机上的原文**：脚本体内的绝对路径（/home/zen/...）不参与参数化…` | 文档 | 示例展示（设计说明） | 不会 | 留在文档里即可 |
| README.md:7 | `台架原先只活在验证机的 `~/cjtmp/{gate,stage}`…` | 文档 | 示例展示 | 不会 | 留在文档里即可 |

---

## 八、边界：标准系统 / 运行时绝对路径（非 #30 构建机私有，列出免漏）

> 这些是 Linux 标准位置或运行时自指，不是「某构建机专属」，换 Linux 机普遍成立。**不计入 #30 主账**，仅备案。

| 位置 | 原字面量 | 说明 |
| --- | --- | --- |
| mm/src/dns/system.cj:146 | `/etc/resolv.conf` | 标准系统文件 |
| mm/src/component/resolver/hosts/hosts.cj:19 | `/etc/hosts` | 标准系统文件 |
| verify/src/t_rules.cj:601,603,625,627 | `/usr/bin/ss-local`、`/usr/bin/*`、`/usr/bin/curl` | 规则匹配样本串（不真读文件） |
| verify/src/t_provider.cj:404 | `/etc/passwd` | "越界路径"负向样本 |
| verify/src/t_geo163.cj:20 | `/proc/self/status` | 运行时自指 |
| verify/src/t_signal152.cj:68 | `/proc/self/task/${tid}/status` | 运行时自指 |
| verify/src/t_deps.cj:614 | `/proc/self/cmdline` | 运行时自指 |
| mm/src/tunnel/statistic/statistic.cj:167 | `/proc/self/statm` | 运行时自指 |
| verify/src 多处 `/tmp/<名字>` | `/tmp/mihomo-unix-verify.sock`、`/tmp/mm-ui-verify`、`/tmp/tp.bin`、`/tmp/mm.sock`、`/tmp/mm_http_*.txt`、`/tmp/mm-verify-ca-*.pem` | 通用临时目录（已在 B1 计入，处置"可留（临时）"） |

---

## 九、汇总

### 9.1 总量与类型分布（按"行出现次数"计）
| 类型 | 条数 | 备注 |
| --- | --- | --- |
| 产品源码（`mm/src`） | 10 | 8 注释(`/home/zen`)+2 标准 `/etc`；运行期零烤死 |
| 测试面（`verify/src`） | 67 | 功能 41 + 注释 26 |
| 台架脚本（`verify/run_*.sh`） | 44 | 6 个 e2e 脚本 |
| 构建脚本&配置（`verify/cjpm.toml`） | 1 | link-option/-rpath |
| 台架工装（`mm/tools/refactor-gate`） | 411 | gate/*.sh 315 + gate/*.py 52 + records/* 22 + stage/* 14 + install/import/README 8（含 `~/` 1） |
| **合计** | **533** | `/home/zen` 505 行 + `/root` 2 + `~/` 1 + `/tmp/deveco` 等 25 |

（另：标准系统/运行时路径见第八节，不并入上表。）

### 9.2「必须改」清单（会崩 / 假绿，且属交付被测面或构建；共 69 条）
1. `verify/cjpm.toml:12` —— 构建链接路径（1 条，**最高优先，否则他机 `cjpm build` 直接失败**）。
2. `verify/src` 功能路径：`t_mmdb.cj:18`、`t_geo163.cj:62`、`t_quicpoll168.cj:151,152`、`t_hy2queue161.cj:64,65,204,205`、`t_hy2_server.cj:45,46,128,129`、`t_hy2_bulk.cj:54,55`、`t_doh3.cj:84,85`（16 条 `/home/zen` 测试数据根）；`t_ruleset175.cj:59,60`、`t_strategy172.cj:140`、`t_rules.cj:967,993`、`t_entry.cj:211,261`（8 条 `/tmp/deveco`）。
3. `verify/run_*.sh` 全部 44 条（6 个 e2e 编排脚本；含 `${VAR:-/home/zen/...}` 默认值烤死者）。
4. **隐性必改**：第二节「静默少测族」的 6 处 env 门控（`t_reality_e2e:123`、`t_snell151b_e2e:132`、`t_gost151c_e2e:217`、`t_stls154c:201-224`、`t_stls154h:575-595`、`t_stls154f:671`）——它们是「必须改」的实际受害者，与上列 `/home/zen` 路径同源，需一并参数化，否则永远静默跳过。

> "必须改"合计口径：1 + 16 + 8 + 44 = **69 条路径字面量**（静默门控 6 处为行为缺陷，另列，不重复计数）。

### 9.3「可以先留」清单（共 464 条）
- 产品源码注释 8 条、产品源码 `/etc` 2 条（标准系统路径）。
- 测试面注释 26 条（生成器/oracle 溯源，删了反而丢失可复现线索）。
- 测试面通用 `/tmp` 12 条、`/usr/bin` 4 条、`/etc/passwd` 1 条（临时目录/样本）。
- 台架工装 `mm/tools/refactor-gate` 411 条 —— **按设计**仓内不参数化，改用 `install.sh` 安装期重写（`KIT_SRC=` 可覆盖根）；`records/`(22)、`stage/`(14 的 .cj 部分)、`README`(3) 属文档/替身可直接留；`gate/*.sh|*.py` 需在新机执行 `install.sh` 后才能跑。
  合计：8+2+26+12+4+1+411 = **464 条**。

### 9.4 校验口径
- 69（必须改）+ 464（可先留）= 533（总），与 9.1 一致。
- 全部条目均给出 `文件:行号` + 原文；第 2/3/4/7 节为代表行原文 + 全量行号枚举，可按 `grep -rnI '/home/' <路径>`、`grep -rnI '/tmp/deveco\|~/|/root' mm verify` 现场逐条复核。
- 未证实项：无（凡未逐行展开的 `gate/*.sh` 已在其行「行号」列穷举全部命中行，可用上述 grep 核对；无凭印象转述条目）。
