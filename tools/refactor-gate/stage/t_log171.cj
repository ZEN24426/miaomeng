package verify

import std.sync.AtomicBool
import mihomo.common.observable
import mihomo.common.utils.WaitGroup
import mihomo.log

// 重构 Step 2-②（任务 #80）：日志面。两件事必须同时成立——
//   A 段 —— `level` 从 `private var` 换成 AtomicUInt32 之后，控制面写、数据面读的
//          跨线程可见性（不取锁，也不读到非法值）；
//   B/C 段 —— `Iterable.Add` 加了「无订阅者直接返回」的短路之后，**有订阅者时一条不许丢、
//          一条不许迟到、多订阅者都要收到**（§3.3 零锁遥测的前提就是这个门没关错方向）。
// 注意：事件流本身不受 level 过滤（只有 printLog 过滤），C 段故意把 level 压到 SILENT
// 再验投递，这样「把过滤前移到 Add」这种假优化会立刻被本面咬住。
//
// 反向对照见 gate/nc171.sh：NC-A 把短路条件写反、NC-B 让 SetLevel 变空操作、
// NC-C 让 Retain 变空操作——三条都必须让本面变红。

class LogWriter171 {
    let tag: String
    let n: Int64

    init(tag: String, n: Int64) {
        this.tag = tag
        this.n = n
    }

    func run(): Unit {
        for (i in 0..this.n) {
            log.Debugln("mm171-w${this.tag}-${i}")
        }
    }
}

// 在 ms 毫秒内把订阅队列抽干，返回（命中 token 的条数, 抽到的总条数）。
// 总条数是坑 482 的空洞守卫：一条都没抽到的话，"没命中"是白给的。
func drain171(sub: observable.Subscription<log.Event>, token: String, ms: Int64): (Int64, Int64) {
    var hit: Int64 = 0
    var all: Int64 = 0
    var waited: Int64 = 0
    while (waited < ms) {
        let o = sub.Poll()
        if (o.isSome()) {
            all += 1
            if (o.getOrThrow().Payload.contains(token)) {
                hit += 1
            }
        } else {
            sleepFor(2)
            waited += 2
        }
    }
    return (hit, all)
}

// 抽到命中为止（最多 ms 毫秒），返回是否命中。
func wait171(sub: observable.Subscription<log.Event>, token: String, ms: Int64): Bool {
    var waited: Int64 = 0
    while (waited < ms) {
        let o = sub.Poll()
        if (o.isSome()) {
            if (o.getOrThrow().Payload.contains(token)) {
                return true
            }
        } else {
            sleepFor(2)
            waited += 2
        }
    }
    return false
}

public func tLog171() {
    let saved = log.Level()

    // ---- A 段：level 的存取语义 + 跨线程可见 ----
    let levels = [log.LogLevel.DEBUG, log.LogLevel.INFO, log.LogLevel.WARNING,
        log.LogLevel.ERROR, log.LogLevel.SILENT]
    for (l in levels) {
        log.SetLevel(l)
        check("171A.roundtrip-${l.toString()}", log.Level().toString(), l.toString())
        check("171A.value-${l.toString()}", log.LogLevelValue(log.Level()), log.LogLevelValue(l))
    }
    var ordered = true
    for (i in 1..levels.size) {
        if (!(log.LogLevelValue(levels[i - 1]) < log.LogLevelValue(levels[i]))) {
            ordered = false
        }
    }
    check("171A.order-strict", ordered, true)

    // 控制面（这里是子线程）写、数据面（主线程）读：不许看到旧值钉死。
    log.SetLevel(log.LogLevel.WARNING)
    let handed = AtomicBool(false)
    spawn {
        log.SetLevel(log.LogLevel.SILENT)
        handed.store(true)
    }
    var seenRemote = false
    var spins: Int64 = 0
    while (spins < 500 && !seenRemote) {
        if (handed.load() && log.Level() == log.LogLevel.SILENT) {
            seenRemote = true
        }
        sleepFor(2)
        spins += 1
    }
    check("171A.cross-thread-visible", seenRemote, true)
    log.SetLevel(saved)
    check("171A.restore", log.Level().toString(), saved.toString())

    // ---- B 段：有订阅者时必须投递；订阅之前的历史不许迟到 ----
    // 噪声线程保证「抽到东西」这件事不是白给的（坑 482）；期间 stdout 静音，
    // 免得几百条噪声盖住 FAIL 读数（事件流本身不受级别过滤，见文件头）。
    log.SetLevel(log.LogLevel.SILENT)
    let noiseStop = AtomicBool(false)
    spawn {
        var i: Int64 = 0
        while (!noiseStop.load()) {
            log.Infoln("mm171-noise-${i}")
            i += 1
            sleepFor(2)
        }
    }
    sleepFor(30)
    log.Debugln("mm171-before-marker")   // 订阅之前打的那条：新订阅者不该收到
    let sub1 = log.Subscribe()
    let (hitBefore, polledBefore) = drain171(sub1, "mm171-before", 200)
    check("171B.pipeline-alive", polledBefore > 0, true)
    check("171B.no-backdated-delivery", hitBefore, 0)
    log.Errorln("mm171-after-marker")
    check("171B.delivered-while-subscribed", wait171(sub1, "mm171-after-marker", 1000), true)

    // 多订阅者各自都要收到（Observable 是广播，不是抢消息）
    let sub2 = log.Subscribe()
    log.Errorln("mm171-broadcast-marker")
    let b1 = wait171(sub1, "mm171-broadcast-marker", 1000)
    let b2 = wait171(sub2, "mm171-broadcast-marker", 1000)
    check("171B.broadcast-both", b1 && b2, true)
    noiseStop.store(true)
    log.UnSubscribe(sub1)
    log.UnSubscribe(sub2)

    // ---- C 段：并发写不丢、且级别过滤前移到 Add 的假优化会被咬住 ----
    let writers = [
        LogWriter171("0", 500), LogWriter171("1", 500),
        LogWriter171("2", 500), LogWriter171("3", 500)
    ]
    let wg = WaitGroup()
    wg.Add(writers.size)
    let sub3 = log.Subscribe()
    log.SetLevel(log.LogLevel.SILENT)   // stdout 静音，事件流不许跟着静音
    for (w in writers) {
        spawn {
            w.run()
            wg.Done()
        }
    }
    wg.Wait()
    var got: Int64 = 0
    var budget: Int64 = 0
    while (got < writers.size * 500 && budget < 4000) {
        let o = sub3.Poll()
        if (o.isSome()) {
            if (o.getOrThrow().Payload.contains("mm171-w")) {
                got += 1
            }
        } else {
            sleepFor(2)
            budget += 2
        }
    }
    check("171C.no-lost-event", got, writers.size * 500)
    log.SetLevel(saved)
    log.UnSubscribe(sub3)

    // 全部退订后：新订阅者不该收到退订期间打的日志，但订阅照常生效（门没焊死）。
    log.Debugln("mm171-quiet-marker")
    let sub4 = log.Subscribe()
    log.Errorln("mm171-reopen-marker")
    let reopened = wait171(sub4, "mm171-reopen-marker", 1000)
    let stale = wait171(sub4, "mm171-quiet-marker", 300)
    check("171C.resubscribe-works", reopened, true)
    check("171C.quiet-while-unsubscribed", stale, false)
    log.UnSubscribe(sub4)
}
