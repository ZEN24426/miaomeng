package verify

// 批 175 面（任务 #117①，取证于批 174）：/logs 的客户端**异常断开**后必须把订阅摘掉。
//
// 修的是什么：route.cj 的 getLogs 里 `log.UnSubscribe(sub)` 写在 while 循环**之后**。非 WS 分支的
// `w.WriteString` / `w.Flush` 在连接已断时是 **throw** WriteError（httpserver.cj:260-269），异常从
// 循环中间逸出就跳过那行收尾——而它是 `observable.UnSubscribe` 在全仓的唯一调用点。于是面板每异常
// 断开一次 /logs，`listeners` 就永久多一个成员：此后每条日志都在 `process()` 的 mutex 内对它 Emit，
// 而它的 `items` 再没有人 Take ⇒ 持锁常态化 + 缓冲只增不减。这正好把 #80 挣来的「无订阅者零锁短路」
// 变成一次性权益。
//
// 为什么判据是「计数回落」而不是「纤程数下降」：与 #114 同一口径。Close 之后纤程何时真正回收取决于
// 调度，时间门会漂；而 `Iterable.subs`（AtomicInt64，Subscribe 时 Retain / UnSubscribe 时 Release）
// 是**确定性**的：UnSubscribe 走到就必然减回来。探针走这个数还有一层用意——它正是 #80 里
// `Add` 判 `subs.load() == 0` 用的同一个数，所以面直接钉的是"零锁短路能否恢复"，不是旁证。
//
// 为什么必须走真实 HTTP 而不是直接调 log.Subscribe：泄漏发生在 handler 的异常路径上，
// 只有端到端才会让 NC-A（把 finally 拆回顺序写）变红（坑 489/499：不许记没有牙的绿）。
//
// 三段腿：
//   A 对照 —— 手工 Subscribe/UnSubscribe，探针必须 +1 再回 0。钉"探针不是恒真也不是恒零"，
//            否则 B/C 的"回落"可能只是"从来没涨过"。
//   B 单连接异常断开 —— 开 /logs、不读直接 close、再持续推日志把服务端写炸 ⇒ 计数必须回到基线。
//   C 四次开合 —— 四条同时挂在 /logs 上再全断 ⇒ 计数必须回到基线（泄漏会累积，NC-A 下这条更稳）。
//
// 已知未覆盖（留给 #110）：若断开后**再没有新日志**，handler 仍阻塞在 `sub.Take()`（observable.cj 的
// `mon.wait` 无超时）⇒ 计数不会回落。那是取消位缺失的问题，不是本腿的回收问题，所以本面**必须**在
// 循环里主动推日志，且不许把这条写成判据（写成判据就会红）。
//
// 判据数：**绿色路径执行 8 条**（A×2 + B×4 + C×2），另有 1 处 else 兜底站点
// （"B leg not skipped"，拨号失败才走）⇒ 静态 `check(` 站点 9 处。nc179.sh 的 face() 硬绑的是
// **8**（坑 537：读数对不上就是没跑到；兜底站点不计入绿路径，别把两个数混成一个）。
import std.collection.ArrayList
import std.net.TcpSocket
import mihomo.hub.route
import mihomo.log

private let L179_PORT: UInt16 = 19079
private let L179_SECRET = "l179-test-secret"

// l179Open：拨一条 /logs（非 WS 分支，正是会 throw 的那一支）。发出请求头就返回，不读 body——
// 本腿要的是"服务端已经 Subscribe 且随后写炸"，不是响应内容。
private func l179Open(): Option<TcpSocket> {
    let sOpt = rtDial(L179_PORT)
    if (let Some(s) <- sOpt) {
        let req = "GET /logs HTTP/1.1\r\nHost: h\r\nAuthorization: Bearer ${L179_SECRET}\r\n\r\n"
        // 本 SDK 的 Socket.write 返回 Unit（写失败走 throw），所以成功判据是"没抛"，不是字节数。
        let ok = try {
            s.write(req.toArray())
            true
        } catch (_: Exception) {
            false
        }
        if (ok) {
            return Some(s)
        }
        s.close()
    }
    return None
}

// l179WaitDelta：等订阅计数变成 want（每 50ms 轮询，最多 rounds 轮）。
private func l179WaitDelta(base: Int64, want: Int64, rounds: Int64): Bool {
    var i: Int64 = 0
    while (i < rounds) {
        if (log.SubscriberCount() - base == want) {
            return true
        }
        sleep(Duration.millisecond * 50)
        i += 1
    }
    return false
}

// l179PushUntil：一直推日志并等计数回落到 base；返回是否回落。
// 必须"边推边等"而不是"推一次再等"：写炸需要**至少一次**写落在断掉的连接上，
// 而对端 close 后第一笔写常常还在内核缓冲里悄悄成功。
private func l179PushUntil(base: Int64, rounds: Int64): Bool {
    var i: Int64 = 0
    while (i < rounds) {
        log.Infoln("l179-probe-${i}")
        if (log.SubscriberCount() - base == 0) {
            return true
        }
        sleep(Duration.millisecond * 50)
        i += 1
    }
    return false
}

func tLogs179(): Unit {
    // A：对照腿。s0 用差值而不是绝对值——全量跑时 t_route 的 /logs 腿可能已经留下订阅，
    // 断言"恰好 0"会把邻居的状态烤进本面（坑 538 同族：别把上游/邻居注入的个数写进判据）。
    let s0 = log.SubscriberCount()
    let subA = log.Subscribe()
    check("l179 A subscribe raises probe", log.SubscriberCount() - s0, 1)
    log.UnSubscribe(subA)
    check("l179 A unsubscribe drops probe", log.SubscriberCount() - s0, 0)

    let cfg = route.Config()
    cfg.Addr = "127.0.0.1:19079"
    cfg.Secret = L179_SECRET
    route.ReCreateServer(cfg)
    check("l179 B server up", rtWaitServer(L179_PORT), true)

    // B：单连接异常断开。
    let sockOpt = l179Open()
    check("l179 B client dial ok", sockOpt.isSome(), true)
    if (let Some(sk) <- sockOpt) {
        // 服务端订阅到位才算这条腿真的接上了（最多 2s）。
        let raised = l179WaitDelta(s0, 1, 40)
        check("l179 B handler subscribed before close", raised, true)
        sk.close()
        let back = l179PushUntil(s0, 60)
        check("l179 B subscription released after abrupt close", back, true)
    } else {
        check("l179 B leg not skipped", false, true)
    }

    // C：四次开合（泄漏会累积 ⇒ NC-A 下这条比 B 更稳地红）。
    var opened: Int64 = 0
    var socks = ArrayList<TcpSocket>()
    while (opened < 4) {
        if (let Some(s2) <- l179Open()) {
            socks.add(s2)
        }
        opened += 1
    }
    let allRaised = l179WaitDelta(s0, 4, 60)
    for (s3 in socks) {
        s3.close()
    }
    let allBack = if (allRaised) {
        l179PushUntil(s0, 80)
    } else {
        false
    }
    check("l179 C four handlers subscribed", allRaised, true)
    check("l179 C all four released", allBack, true)

    // 收尾：关掉控制器，别把服务器留给后续面（t_route 结尾也是这么摘的）。
    let off = route.Config()
    off.Addr = ""
    route.ReCreateServer(off)
}
