# SSHWIRE-200-216 —— 批 197 前置：200A 假服务端链路面（挂账 #205 成功侧 / #216 A 档）

现取时刻：2026-12-21（批 196 收盘链跑完的同一晚）。本件记的是**中间态**：
200A 在沙箱首次全绿，但**尚未入树、尚未做反向对照** ⇒ 这把绿现在还没有牙（坑 489），
不许在任何对外口径里当"SSH 出站链路已被覆盖"引用。

## 一、本件答的题

#205 的修复（`transport.cj` 无条件校验 `KEX_ECDH_REPLY` 签名 + `key.cj` 立 `VerifyHostKey`）
在批 195 只有 198A 一张面撑着，而 198A 的 40 条向量是 **openssl 外部签、我方验**——它测的是
"验签函数本身对不对"，测不到"握手真的走完、签名真的被采信之后通道能不能用"。
196A/197A 测会话生命周期、199A 测游标边界，四张面合起来仍缺**成功侧**：
验签通过 ⇒ 加密通道可用 ⇒ 通道能开 ⇒ 数据能读 ⇒ 关闭幂等。

补牙的唯一前提（批 193 收盘时就是这么写的）是 **in-process 假服务端**。本件即该前提的落地：
`net.Pipe` 双端 + 面内自写一套 SSH 帧读写，不占端口、不碰网络。

## 二、沙箱现场（现取值）

| 件 | 值 |
| --- | --- |
| 面件 | `/home/zen/cjtmp/stage200/t_sshwire200.cj`，**937 行 / sha256-12 `f070c70eca56`** |
| 沙箱副本 | `$SB/build/verify/src/t_sshwire200.cj`（与上面同形，`cmp` 已验） |
| 沙箱产品副本 | `$SB/build/miaomeng/src/transport/ssh/transport.cj` **962 行 / `72e38d75d0df`**，与产品树 `cmp` 全等 |
| 注册 | 沙箱 `build/verify/src/main.cj` 末段已含 `tSshWire200()`；仓外正式树**未注册** |
| 判据 | 执行态 **23 条**，六组尺 **3/5/4/3/4/4**（`check(` 实测 23 处，无 `want: "skip"` 的自证形） |
| 跑测 | `s200.r9.log`：**pass=23 fail=0 / RESULT: PASS**；冒烟三轮 `s200.r9s{1,2,3}.log` 同为 23/0 |
| 二进制 | `$SB/build/verify/target/release/bin/main`（不在 `stage200/target/…`，r8 首轮就是栽在这个路径上，rc=127） |

## 三、真因：`recvPacket` 明文分支的下标（本轮从恒红到全绿唯一的一处改动）

改前（面内服务端）：

```
let plen = len - 1 - pad
return (s200Head(body, 1 + plen), true)
```

`s200Head(b, n)` 取的是 `b[0..n]`，而 `body[0]` 是 **pad_len**、payload 从 `body[1]` 起
⇒ 返回的"包"头部多留了一个 pad_len 字节，`pkt[0]` 恒不等于 `msgKexInit(20)`。
客户端 `:534-580` 的收包循环是"读 banner → 发 KEXINIT → 循环 `recvPacket` 等 20"，
于是永远命不中，两侧各自 5s 读超时退出。r8 的读数正是这个形状：

```
FAIL s200/happy.connect      got : err:i/o timeout
FAIL s200/happy.server_trail got : bad:banner=1 kexinit=0 ecdh=0 ... err=0 hlen=0
```

`banner=1`（服务端读到了客户端 banner）+ `kexinit=0`（永远认不出 KEXINIT）+ `err=0`
（协议层一条错都没记）⇒ 按面内 `ioDead→ioEnd / protoErr→srvErr` 的语义，
这个组合本身就是**"读失败"而非"协议错落"**的判据。

改后与 GCM 分支同形（逐字节搬移，剥掉 pad_len）：

```
let plen = len - 1 - pad
let out = Array<Byte>(plen, repeat: 0)
for (i in 0..plen) {
    out[i] = body[1 + i]
}
return (out, true)
```

r9 即 `pass=23 fail=0`。面内其余三处 `s200Head` 用处（`:495`/`:498`/`:502`）是**刻意的截断形**
（喂 `hugehost` / `truncqs` / `truncsig` 三种畸形包），不动。

坑 733 的完整表述由此定型：**读超时只是止血，真因通常在我方集包/拆包的下标。**

## 四、扫测腿 sweep200.sh（九臂，红集合一律实测）

落点纪律：只改 `$SB` 之下的沙箱副本，**产品树与仓外面树一个字都不碰**；开局印 `$SB`
并断言它落在 `/home/zen/cjtmp` 之内（坑 656）。构建/跑测一律 zen 经 `runuser`，
`timeout` 写在内层串（坑 684）。件：`/home/zen/cjtmp/stage200/sweep200.sh`。

| 臂 | 注入点 | 主张 |
| --- | --- | --- |
| T1 | `transport.cj` `if (verifyErr.isSome())` 加 `&& false` | #205 缺陷复刻：验完不用 |
| T2 | `if (!matched) {` 加 `&& false` | pin 比较失效（证 pin 不是替代品） |
| T3 | `Cursor.want` 的条件改 `if (false) {` | #218 缺陷复刻：判界整体失效 |
| T4 | `if (rc.overflowed())`（`:641`）加 `&& false` | 只废 KEX_ECDH_REPLY 那一处收尾 |
| T5 | `if (cur.overflowed())`（`:597`）加 `&& false` | 只废 KEXINIT 那一处收尾 |
| T6 | kex 协商 `!listContains(serverKex, ...)` 加 `&& false` | 协商判定失效 |
| T7 | `if (pkt[0] == msgUserAuthFailure)` 加 `&& false` | auth 失败分支失效 |
| T8 | 面件 `out[i] = body[1 + i]` 改 `out[i] = body[i]` | 本轮真因复刻（第三节） |
| T9 | 只加一行注释 | 诱饵：必须零红（坑 489） |

**判定必须三态**（本腿写之前就现形了一条新坑）：T3 干跑实测不是"红若干条"，而是

```
An exception has occurred:
    Out of memory
```

日志只有 2 行、**没有 RESULT 行**，rc=1。把"无 RESULT 行"记成 0 红就是假绿——而这恰恰是
#218 的主张本身：判界被删的后果不是报错，是按对端给定的长度分配把进程打爆。
故 `base_run` 改为 `RED / DEAD / PASS` 三态，`DEAD` 落 `$O/<臂>.state` 且**计为有牙**。
这条推论同时说明 199A 的盲区（`handshake=0 recvLoop=0 failSession=0`）只能由 200A 这类
链路面补上——单测游标看不到"越界即 OOM"这件事在真实链路上的形状。

## 五、下一步（批 197 正式做）

1. ✅ 由 `sweep200.sh` 实测红集合回填 `teeth200a.sh` 的必红/必不塌名单（坑 685：不许推演整组）——
   定案过程与改判见第七节；
2. ✅ `t_sshwire200.cj` 入 `/home/zen/MiaoMeng/verify/src`（现盘 937 行 / sha12 `f070c70eca56`）
   ＋ `main.cj` 注册（1291 → **1307** 行，`tSshWire200` 出现 2 处：定义与调用）
   ⇒ 全量基线 15777 → 15800（正式腿读数见 `out/step200.log`）；
3. teeth197a 第七条臂（R5 恒复用形）；
4. 可选：亚马逊真机（`ec2-user@52.64.149.26`）interop 旁证腿——只作台架证据、不入树、
   **不得写进任何性能宣称**。

## 六、两处实话

- 本件第 2/3 节的 23/0 在**写下那一刻**是沙箱读数：当时仓外面树里还没有 `t_sshwire200.cj`，
  `main.cj` 也没有 `tSshWire200()`，所以批 196 的 15777/轮**不包含**这 23 条；别把 200A 的绿并进批 196 的台账。
  （现状：200A 已于批 197 入面树，见第七节 §五 第 2 项与 `out/step200.log` 的全量三轮。）
- `facecheck.sh` 现在仍报 144 ↔ 540 全中，正是因为它查的是"登记表 ↔ 面件定义"两侧同源；
  等 200A 入树时**必须同批**既拷面件又改 `main.cj`，否则坑 581 会当场抓住（快照复原即编译失败）。

## 七、名单定案（sweep200 重扫 ＋ probe200 ＋ canary200 三条腿合供）

§五 第 1 项已完成，但**不是**照旧轮抄的——旧轮读数作废，理由写在下面第一条。

1. **旧扫测轮（`$SB/sweep.b197a`）作废**：它的起点锚行原文是
   `起点 sha12 transport= 行数=962 face= 行数=937`——两个 sha 槽**是空的**，于是它每臂后面那句
   `Tx 还原 cmp 全等` 是"空＝空"的恒真式，即该轮的还原自证没有尺（坑 737）。
   从这一轮抄来的两条读数随后都被推翻：`T2=6 红`（名单里带组三五条）与 `T3=PASS`。
2. **重扫轮（`$SB/sweep/sweep200.log`，起点锚非空且撞锚
   `transport=72e38d75d0df 行数=962 face=f070c70eca56 行数=937`）九臂现盘**：

   | 臂 | 态 | 红条数 | `.red` sha12 |
   | --- | --- | --- | --- |
   | T1 | RED | 5 | `fbb97fa10778` |
   | T2 | RED | 1 | `75c570bcc388` |
   | T3 | **DEAD** | —（`rc=1 tail=An exception has occurred:\|    Out of memory\|`） | `e3b0c44298fc`（空） |
   | T4 | RED | 3 | `89746a291c3d` |
   | T5 | RED | 1 | `7284142f2a62` |
   | T6 | RED | 1 | `be195ee84d0c` |
   | T7 | RED | 1 | `344b73158de5` |
   | T8 | RED | 20 | `1d7326c0dcfc` |
   | T9 | PASS | 0 | —（诱饵必须零红） |

   臂账判定串：`SWEEP200: OK 臂数 9`，态分布 `RED=7 PASS=1 DEAD=1`（三态相加＝臂数，尺=`.state` 首词现数）。
3. **T2 的 6 红不是跨拓扑的必然**：`probe200.sh` 拿同一份注入件（sha12 `9c315887cdea`，只废 `pin` 比较）
   分别走进树管线（建 `$MM` ＋ 建 `$VF`）与沙箱管线（只建 `$SB/build/verify`），
   实测 **P1=1 条 / P2=1 条**且名单同值 ⇒ 红集合的拓扑无关性成立，旧 6 红是那一轮起点/还原自证缺尺的残渣。
   探针判定串：`PROBE200: OK P1=1 P2=1 还原复跑 R1=0 R2=0 两件 sha12 撞锚 72e38d75d0df`；
   对照痕 `sweep/T2.red sha12=75c570bcc388` ＝＝ `out/teeth200a.T2_dead_pin.red sha12=75c570bcc388`（`cmp` 全等）。
   ⇒ `teeth200a.sh` 的 T2 必红项由 **6 条改 1 条**（只留 `s200/pin.mismatch_with_good_sig`），
   并把 T1 的必红项 `pin.match_but_badsig` 放进 T2 的 NEVER——两臂若同集会被互异尺当场抓住（坑 489）。
4. **T3 钉成 dn（dead-or-noteeth），不钉 DEAD 也不钉 PASS**（坑 735）：重扫后 `sweep/T3.state` 与
   `canary/C2.state` **同为 DEAD**、尾串逐字一致，旧轮那句"两种态"已作废；但 DEAD 的成因是**分配行为**
   （判界一废就按对端长度分配），落 OOM 还是全绿取决于运行期内存态势 ⇒ 是真机噪声（坑 658 同族），
   不判定尺能钉。本臂只钉一条可复现主张：**绝不允许红 ≥ 1**。
   canary200 另两臂给前提：C 臂（只把 `:642` 错误串尾追 `X`）红 **3 条且 got 全带 `X`**
   ⇒ 沙箱构建确实吃改动，DEAD 不能归因成"陈旧产物"。
5. **首撞留痕**：`out/teeth200a.log`（23:15 那一轮）的 FATAL 原文
   `TEETH200A: FATAL T2_dead_pin：必红未落[ s200/pin.match_but_badsig s200/verify.algspoof_rejected
   s200/verify.badsig_rejected s200/verify.empty_sig_rejected s200/verify.flipsig_rejected]（实测红 1 条）`
   —— 这条红是**对的**：它抓住了"名单来自一张没有尺的读数"。同轮尾行
   `[TRAP-RESTORE] rc=1 退出时处于注入态，已按起点盘还原` 是坑 738 修好后的行为（旧版 trap 根本没装载）。
6. 注入件 sha 两侧不同形（teeth `e29ac69e0786` vs sweep `9c315887cdea`）是**设计**：`teeth200a.sh` 的注入
   与 `sweep200.sh` 逐字同形、只额外尾随一段 `TEETH200A <臂名>` 标记注释。因此任何"注入件 sha 必须等值"的
   断言都只能比 **replace 之前的锚点计数**（本件用 `rep()` 的 `count(old) != n ⇒ exit 2`），不能比整件 sha。
