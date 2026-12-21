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

1. 由 `sweep200.sh` 实测红集合回填 `teeth200a.sh` 的必红/必不塌名单（坑 685：不许推演整组）；
2. `t_sshwire200.cj` 入 `/home/zen/MiaoMeng/verify/src` + `main.cj` 注册 ⇒ 全量基线 15777 → 15800；
3. teeth197a 第七条臂（R5 恒复用形）；
4. 可选：亚马逊真机（`ec2-user@52.64.149.26`）interop 旁证腿——只作台架证据、不入树、
   **不得写进任何性能宣称**。

## 六、两处实话

- 本件的 23/0 是**沙箱**读数：仓外面树里没有 `t_sshwire200.cj`，`main.cj` 也没有 `tSshWire200()`，
  所以批 196 的 15777/轮**不包含**这 23 条；别把 200A 的绿并进批 196 的台账。
- `facecheck.sh` 现在仍报 144 ↔ 540 全中，正是因为它查的是"登记表 ↔ 面件定义"两侧同源；
  等 200A 入树时**必须同批**既拷面件又改 `main.cj`，否则坑 581 会当场抓住（快照复原即编译失败）。
