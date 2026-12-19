# 批 181 #36/#147：184A 覆盖面（24 条）+ 同根暴露面穷举 + NC-smux184 四臂

一句话：**根因不在 smux 分支本身，在装载器的保序产物类型**（详见 `SMUX-GAP-36.md` §一）。
本件记的是"修完之后拿什么证明修对了、以及同一根因在仓里还有哪些同形站点"。

## 一、覆盖面 t_smux184.cj（VERIFY_ONLY=184A，pass=24）

关键取舍：**一条判据都不许手工构造 `HashMap`**。#36 从批 101 活到批 180，正是因为旧面
（`t_vmess*.cj:788-831`、`t_proxies166.cj:256`）拿 `adpProxyMap()` 手搓 `HashMap<String,Any>`
再调 `ParseProxy` ⇒ 天然绕开"嵌套块是 OrderedMap"这一环。本面全部走
「YAML 文本 → `yaml.UnmarshalOrderedWithPos` → 解码进 `RawConfig` → 取回装载器原样产出的映射 → `ParseProxy`」。

| 组 | 条数 | 断言的事 | 没牙会怎样 |
| --- | --- | --- | --- |
| `premis.*`（anymap / not_hashmap / present） | 3 | **前提**：`smux:` 块运行时是产品自己的 `mihomo.common.orderedmap.OrderedMap`，`IsAnyMap` 认它、`as HashMap` 不认它 | 前提腿一旦恒真就变成噪声；哪天装载器改成递归规整，这组红 ⇒ 提示重估整面 |
| `rawconfig.ok` | 1 | 配置确实经 `UnmarshalOrderedWithPos` 装进 `RawConfig` | 绕开装载器 ⇒ 退回旧面的假绿 |
| `chain.*`（parse / plain / smux） | 3 | `config.Parse` 全链：无 smux 的普通代理不受扰，带 `smux:{enabled:true}` 的 `ProxyInfo().SMUX==true` | 主缺口 |
| `enabled.*`（noerr / smux / type / name / udp） | 5 | 包装后 `Type()` 仍是内层类型、名字不变、UDP 腿仍可用（`NewSingMux` 真接上而非只置字段）、且包装不报错 | 只置字段不改接线 |
| `disabled.*`（noerr / smux）、`absent.smux`、`emptymap.smux`、`scalar.*`（noerr / smux） | 6 | 边界：`enabled:false` 不包装、无 `smux:` 键不包装、空映射不报错、标量形态（`smux: "yes"`）须按 IsAnyMap 早退不误包装 | 早退摘掉后会误包装或误报 |
| `badproto.err`、`brutal.err` | 2 | 参数校验的错误**能回传**（不是被吞） | 注：这两条挂在 smux 分支内部，臂 A 一退回整分支进不去 ⇒ 连带红（见 §三） |
| `provider.*`（expr_throws / expr_msg / mapped / normal_nothrow） | 4 | 第二缺口：provider 的 `override-expr` 必须**抛**且文案对；正常 provider 不误抛 | 静默丢弃用户配置 |

## 二、同根暴露面穷举（净 **46** 处，还原后实测）

尺子（写死在这里，别凭记忆估数）：

```
cd /home/zen/MiaoMeng/miaomeng/src && grep -rnoE '(as|is) HashMap<String, ?Any>' --include='*.cj' .
```

正则必须带 `String, ?Any` 的空格可选——先前记的"35 处"就是漏了 `String,Any`（无空格）变体，
以及把实现层 `common/utils/anymap.cj` 排除在外；这两条都在本批勘误。

**测量时机**：NC 臂在跑时现场在注入↔还原之间翻转（臂 A 给 `adapter/parser.cj` +1、臂 B 给
`adapter/provider/parser.cj` +2）。本批实测：臂 A 态 47、臂 B 态 48、四臂跑完还原后 **46**（已复验，同时对 NC 备份逐字节一致、
注入痕 grep 为 0）。⇒ **站点清单只能在还原后取**，臂中读数会把注入痕算成暴露面。

分层（46 = 实现层 25 + 非保序消费层 21）：

- **实现层 25 处**（不是缺口，是"认得 HashMap"这件事的实现本身）
  - `common/utils/anymap.cj:20,25,26,38,39,49,50,60,61,71,72`（11）——`IsAnyMap`/`AnyMapContains` 自身
  - `common/yaml/yaml.cj:26,27,33,34,1844,1845,1889,1890`（8）
  - `common/structure/structure.cj:120,124,668,723,724,847`（6）——`toHashMap` 两形态都吃
- **非保序路径消费层 8 处**：`adapter/provider/provider.cj:659,660,668,671`、`rules/provider/provider.cj:425,426,450,453`
  ⇒ 上游是 `yaml.Unmarshal`（`provider.cj:658`、`rules/provider.cj:424,449`），**不是** `UnmarshalOrderedWithPos`，
  顶层与嵌套都落 HashMap ⇒ 转换成立。**前瞻账**：哪天 provider 文件解析为保序换成保序装载，这 8 处立刻同形变红。
- **JSON 路径消费层 13 处**：`adapter/adapter.cj:141`、`common/convert/converter.cj:298`、
  `common/convert/v.cj:43,711`、`common/json/marshal.cj:52`、`hub/route/rules.cj:77,78`、
  `hub/route/configs.cj:271,400,667,696,748`、`hub/route/proxies.cj:116`
  ⇒ `common/json/json.cj:121` 的对象产出本就是 HashMap，不是同根。
- **已修 2 处**（本批，清单里不再出现）：`adapter/parser.cj:327`（smux 包装分支）、
  `adapter/provider/parser.cj:82`（override-expr 前置拦截）。

结论支撑：全仓 `UnmarshalOrdered*` 系**只有一个调用点**（`config/rawconfig.cj:712`），
所以"保序产物"这个根只可能污染经 `RawConfig` 下来的路径 ⇒ 同根缺口确实只有已修的两处，其余 44 处是同形不同根。

## 三、NC-smux184 四臂反向对照（原件 `out/ncsmux184.log`）

台架：`tools/refactor-gate/gate/ncsmux184.sh` + 注入件 `gate/inj_smux184.py`（锚点命中数须恰 1，否则拒注入）。
四臂各拔一根线，每臂 3 趟（排构建抖动，非排竞态），期望红集合按臂给：

| 臂 | 破坏点 | 期望红集合 | 实测 |
| --- | --- | --- | --- |
| A | `adapter/parser.cj` 的 `IsAnyMap` 退回 `as HashMap` | 5 条（`chain.smux`、`enabled.smux`、`enabled.udp` + 连带 `badproto.err`、`brutal.err`） | **命中**：三趟均 `pass=19 fail=5`，红集合与期望逐字相等 |
| B | `adapter/provider/parser.cj` 的 `IsAnyMap` 退回 `is HashMap` | 2 条（`provider.expr_msg`、`provider.expr_throws`） | **命中**：红集合与期望逐字相等，且不外溢（`provider.mapped`/`normal_nothrow` 仍绿） |
| C | `if (sopt.Enabled)` 强置恒假（断包装接线） | 同 A | **命中**：三趟均 `pass=19 fail=5`，红集合与 A 逐字相同 ⇒ 面验的是"真接上 `NewSingMux`"，不是"字段读到了" |
| D | 摘掉 `IsAnyMap` 早退（探索臂） | 2 条（`scalar.noerr`、`scalar.smux`） | **命中且没白设计**：三趟均 `pass=22 fail=2`，恰红这两条 ⇒ `toHashMap` 对非 map 形态**不是**静默给空表，那条早退在本面上确有判据可守 |
| Z | 还原重建 | 全绿 pass=24 | **命中**：Z1 三趟 `pass=24 fail=0`，且产物 sha `2af7dca76223` 与 Z0 的 `2af7dca76223` **同一个值** ⇒ 还原不止"看着像"，构建输出可复算 |

判定行：`NCSMUX184: OK 四臂红集合各与期望相等（A/B/C/D），还原已自证 19:34:05`。
每臂还原后都单独过了"逐字节 cmp 备份 + 无 `NC184` 标记 + `IsAnyMap` 锚点数不变"三层（坑 588 的修法在实跑里生效）。

**臂 D 的教训值得留一句**：立腿时预设两种可能（有牙 / 静默给空表），实跑落在"有牙"一侧 ⇒
早退不是装饰；但记录里必须留原预设，否则下次遇到"全绿的探索臂"就没有对照基准。

臂 A 的**连带红是有因的，不是噪声**（首跑实测）：`as HashMap` 一退回，整条 smux 分支根本进不去，
`badproto.err`/`brutal.err` 那两条的报错来自分支内的 `NewSingMux` ⇒ 分支不进就不报。
写进期望而不是放行，反证这两条确实挂在包装分支上；臂 C 与 A 同集 ⇒ 说明面验的是"真接上"而非"字段读到"。
**臂 D 是探索臂**：若它全绿，则 `toHashMap` 对非 map 形态静默给空表，那条早退在本面无判据可守 —— 照实记"没牙"，
不许因为"其余臂都红"就把 D 记成绿证据。

## 四、本批新认坑（批 181 共 **13** 条：586–598，同步进坑账 `tracking/ISSUES.md`）

- **586 台架自锁**：`busy 'ncsmux'` 这类模式会匹配到脚本自己 `exec > >(tee …)` 的 tee 与启动壳，
  `grep -vx "$$"` 只排除脚本 PID ⇒ "等前序退出"把自己等死（首跑白等 1320s）。
  处置：按**进程组**排除自己人（`ps -o pgid= -p $$`）+ 模式带 `$` 锚点。
- **587 自校样本可变**：提取尺子的"已知红样本"引历史日志（`out/g0_r1.log`），而该文件会被后续全量腿重写
  （批 180 的 step183 已把它刷成全绿）⇒ 自校名存实亡。**自校只能依赖本次运行自己产出的东西**：
  绿样本用现场 Z0 原件，红样本用现场原件 + 注入一行 `FAIL` 造的夹具。
- **588 还原自证的 git 口径**：批内改动尚未提交时，"还原后 `git diff --quiet` 对 HEAD 零差异"根本不成立
  （修复本身就是未提交改动）⇒ 首跑被误判成"静默留在注入态"，现场其实已逐字节还原。
  处置：还原自证三层（逐字节 cmp 备份 + 无 `NC184` 标记 + `IsAnyMap` 正向锚点数不变），
  git 零差异只在**开工时**就对 HEAD 零差异（`HC_*` 门）才作要求。另加"备份目录已存在即拒绝开工"守卫。
- **589 / 590** 是搁浅腿（#149）认的两条：观测点站错线程、以及"我给前提编的来路"被注入证伪 ⇒
  详 `records/IGNMOVED-149.md` §六，本件不重述。
- **591 选择器没命中时判据不喊"我没取到"**：`close184.sh` §5 按 `grep "harbor-core$"` 去 `SHA256SUMS` 取 sha，
  而清单里的真件名是 `harbor-core-linux-x86_64` / `miaomeng-cli-linux-x86_64`（`g0-cli` 这名字压根不存在）
  ⇒ 提出来是空串，判据只报"BUILDINFO/SHA256SUMS 不自洽（s=）"，读起来像现场问题，实际那条自洽检查
  **从写下起一次都没执行过**。同族第二处在工件腿开工前拦下：`CLIBIN=$(ls target/release/bin|head -1)` 靠字母序挑，
  目录里同时躺着 `main`(ELF) 与 `miaomengcli.cjo`(8KB)，哪天排序一变就把 `.cjo` 拷成出货工件，而 `[ -s ]` 照样放行。
  处置：`awk '$2==n'` 精确列匹配 + 取不到即单报"清单缺件还是尺子写错名"；`CLIBIN` 先滤掉 `.cjo/.o/.a`，
  落盘后再验**前 4 字节是 ELF**。⇒ 本批那两条真 WARN（BUILDINFO 记 `06bd16c8…`、盘上重建前是 `79a61103…`）
  由 art184 重建 + 文档四件闭合，不带悬空 WARN 进 commit。
- **592 对照两侧集合不同形 ⇒ 判据永假**：`close184.sh` §3 的"摘掉本批必变件、其余逐条比 sha"只把筛选作用在
  `now` 侧（11 条），`prev` 侧仍沿用 `PREV` 全 13 条 ⇒ 被摘的 `main.cj`/`t_signal152.cj` 以"被删除行"身份永在 diff 里，
  首跑因此 FAIL（而 11 件同集合实测 sha **零漂移**）。这是坑 489「绿没牙」的对偶：报错，但报的是尺子的错。
  处置：`awk 'NR==FNR{k[$0]=1;next} ($2 in k)'` 把 prev 侧也筛到同一集合 + 断言两侧条数相等（不等 ⇒ 清单里有
  筛选器认不出的写法）；失败原件留 `out/close184.abort1.log`（按 `import.sh` 的 `*.abort*` 排除规则不进 NC.md）。
- **593 跨 uid 的输出目录**：工件腿按坑 529 以 root 启动、按坑 468/475 以 `runuser zen` 跑构建，
  而 `$BUILD`（`out/art184`）是脚本自己用 **root** 建的 `755` ⇒ `build-core-cj.sh` 末尾那句
  `cp … $BUILD/harbor-core` 报 `Permission denied`。损失不在算力（`cjpm` 有增量缓存，重跑两次工程构建各几十秒），
  **在形状**：整条工件腿连 §0 的树指纹复验从头再来，而真错误被吸收进 `BUILD-FAIL harbor-core` 这行文案里
  （`tail -12` 把它印出来了，但印在结论**之后**，第一解释会被引向"源码/SDK 坏了"）。
  处置：`run "mkdir -p $BUILD && test -w $BUILD"`（建目录的人必须与写目录的人同一个 uid）+ 构建失败与落盘失败分开报。
  现场：`out/art184.abort1.log` 与 `out/art184-harbor.log`——后者 `cjpm build success` 与那句 `cp` 报错同时在场，
  是这条坑最省话的证据。
- **594 新腿另起一份同名台账**：`art184.sh` §5 把包体账 `printf` 进 `artifacts/beta1/SIZES.csv`（列式
  `name,size,sha,batch`），而 #25 的正式台账一直是 `tracking/SIZES.csv`（`date,batch,artifact,bytes,delta,note`，
  批 168 起由 `tracking/tools/sizeledger.py record` 追加，批 168–172 断档刚由 #132 回填）。危害不在重复行，
  在**闸门**："增量 > 65536B 必须带 note，否则退出非 0" 这条判定只活在工具里，腿绕过工具直接写文件 ⇒
  涨幅再离谱也"成功"。处置：§5 改调 `sizeledger.py record --batch 181 --dir "$ART" --note …`，
  并断言台账非注释行数 `$n0+2`（"工具退出 0"不等于"写了那份文件"——落点由 `SIZES_CSV` 环境变量决定）；
  重复件删除并在本件留一句"为什么只剩正式台账"。批 181 两件实测 Δ **−224 / −4320**（净减），
  与 `size -A` 的 Total −1208（`.text −1072` / `.cjmetadata −144` / `.eh_frame +8`）同向可对账。
- **595 探针旗标不存在 ⇒ 异常文本被当读数**：§3 那句 `版本串` 原本喂 `--version`，而 `hub/entry/entry.cj:109`
  的 `parseFlags` 只声明 `-d/-f/-config/-age-secret-key/-ext-ctl*/-secret/-post-up/-post-down/-m/-v/-t`
  ⇒ 走到 `std.argopt` 抛 `ArgumentParseException: Unknown option: version`（`entry.cj:133`）。
  拿批 180 旧件跑同一旗标抛的是同一段栈 ⇒ 与工件无关；而 `| head -1` 把写着 `Unknown option` 的第二行切掉了，
  日志里只剩一句像"新二进制起不来"的文案。正确旗标 `-v`，现件读数
  `Mihomo Meta 1.10.0 linux x86_64 with cangjie unknown time`。处置：改成 `-v` + 形状断言
  （不以 `Mihomo Meta ` 开头即单报"探针旗标变了还是工件跑不起来"）。与坑 591 是镜像：591 取到空串，
  这条取到一段错误文本——**没有形状断言的探针，报的错看起来像现场的答案**。
- **596 对照侧留档不验"已存在"**：§1 的 `cp -p "$ART/$f" "$PRE/$f"` 名义上是留档，实质是包体账的**对照侧**；
  无守卫 ⇒ 在 `ART184: OK` 之后重跑本腿，`pre184/` 会被本批新件覆盖，Δ 恒 0 且**不可逆**
  （旧件 sha 只在被覆盖前量过一次）。本批首跑因坑 593 重跑过一回，旧件没脏纯属运气（失败发生在 §2）。
  处置：`[ -e "$PRE/$f" ] && FATAL` + 文案写清"先把旧目录改名归档再开工"以及为什么不可逆（坑 528 的新站点）。

- **597 通配收得到文件，正则认不出行**：`art184b.log` 的 `ART184B: OK` 在 `records/NC.md` 里命中 **0**，
  而 `art184b.sh` 头注还写着"`art1[0-9][0-9]*.log` 通配已补 ⇒ 命名不用改"。通配确实命中了文件（小节标题都在），
  缺的是抽取正则 `ART[0-9]+: ?(OK|FAIL)` 不认冒号前的字母后缀（同式的 `STEP[0-9]+[A-Z]?:`/`CLOSE[0-9]+[A-Z]?:` 都认）。
  处置：正则补 `[A-Z]?` + 自证段新增第四条 `art1xx` 循环。⇒ **"进得来"和"认得出"是两道闸**，坑 583 的另一半。
- **598 自证段从未跑到底**：`import.sh` 有 `set -euo pipefail`，而四处取值写 `v=$(grep … | tail -1)` ⇒
  `grep` 无命中时管道退 1、赋值失败、脚本被带走（NC.md 在它之前已写好，所以只表现为"自证那行从不出现"）。
  加 `|| true` 跑到底后又冒出一条**假** WARN：`CLOSE184: FAIL 在 out/close184.abort1.log 里却没进 NC.md`
  ——那是坑 592 的失败原件，生成侧按 `*.abort*` 故意不收 ⇒ 自证与生成读的不是同一集合（坑 592 报到了尺子自己头上）。
  处置：取值补 `|| true` + 自证循环共用 `skip_abort()`。现在 `import.sh` 退 0 且打出自证行。

## 五、票 2 侧证（同源盘点，码道只读票）

凭据在仓内 `records/CA-T2-FINDINGS.md`（34272 字节 / 248 行 = 交件 242 行 + 本仓侧验收说明 6 行；
`sha256 592717bd4609493d…`）。**原件是码道沙箱 `/tmp/ca-sbox/work/CA-T2-FINDINGS.md`（tmpfs，33559 字节 / 242 行），
沙箱按承诺批 181 收盘后删除 ⇒ 引用一律指仓内副本，别再指 `/tmp`（那是重启即散的，坑 526 的"留 `out/`"在这里不成立）。**
盘的是"覆盖面到底走没走真链"：
主表 **146 处**构造映射调用 —— 走真链 46（`UnmarshalRawConfig` 26 + `config.Parse` 17 + `ParseRawConfig` 1 +
`t_smux184.cj:132/138` 各 1）/ 部分 1（`t_null155.cj:62`）/ 手工构造 99 / 无法判定 0；
**高危"手工且喂带嵌套块入口"23 处、12 个文件**，其中新发现 `t_upstream148.cj:261,277`（smux、brutal-opts）。
本批已抽样验收：引用行号逐字命中 11 个文件，`adapter.ParseProxy(` 调用数机检实测 **72 = 声称 72**，
`diff -rq` 证快照与 `/home/zen/MiaoMeng/verify` 零差异（只读纪律守住）。
⇒ §一 的"不许手工构造"这条口径从此有全仓账可查，剩余 23 处高危面按票 2 清单逐批改。
票面（交件口径原文）同批入库：`records/CA-T2.md`、`records/CA-T3.md`。
