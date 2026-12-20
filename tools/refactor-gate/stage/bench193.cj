// 批 190 主线（工单 READSIDE-193 §3）的**红线①闸门件**：在动数据面之前，先把"读侧改走快照到底能省多少"
// 的**上界**量出来。现成性能腿测不到这件事——gperf85 的 cfg 里 rule-provider/anytls 各出现 0 次 ⇒
// 四条腿一行都不执行 matchRules；rs 腿自己的定性是"覆盖 + 粗保护"（每连接总成本 ms 级，省几对
// lock/unlock 是几十 ns 级）⇒ 3% 级结论出不来。所以本件是**微基准主证**，gperf 只作"不退化"旁证。
//
// 六臂的设计意图（每臂 = CONNS 条连接，每连接一次读数）：
//   lock5      现树读侧：每连接五次 configMux.lock()/unlock()（对应 currentMode / 两处嗅探位 /
//              取表口 / Rules() 交引用）+ 一次"把表引用交出去"的赋值；
//   load1      目标读侧：每连接一次 AtomicReference.load()，然后读**同样五个字段**；
//   walklock / walksnap  在上一对的基础上各加一次"遍历整表"——把**取表开销**与**取锁开销**分开，
//              否则量的是两件事的和。判据：d(walk) ≈ d(lock5,load1) ⇒ 差值确实来自取锁（归因自证）；
//   crowdl5 / crowdl1    在**另一线程定速发布快照**（GAP=200µs ⇒ 5000 次/秒；锁内拷表拍快照 +
//              出锁 swap，正是现树写侧形状）的压力下重跑那一对。这是收益真正可能存在的地方：
//              写侧临界区是 O(R) 的 µs 级，读侧每连接五次取锁意味着每条连接最多排五回队。
//              节奏必须由时钟驱动而不是"能发多快发多快"——v2 首跑实测饱和档下 crowdl5 的
//              pub=1 而 crowdl1 的 pub=822，两臂面对的竞争强度根本不是一回事，配对差没有意义。
//
// 已知偏差（不得当成"上界已封死"）：crowd 档的 5000 次/秒比真实 reload（几个/秒）高三个数量级
// ⇒ 给的是"现树最不利"的竞争上界而非生产期望；反过来生产的多核伪共享、上千并发连接、跨 NUMA
// 本件一个都没有。50µs 的 sleep 粒度会把发布节奏抖动 ±50µs，读数只用于定性档位判断。
// 结论只允许用于**决定做不做**，不进任何性能承诺（坑 504）。
//
// 防坑 500：sink 累加所有读数并打印，各臂读数参与运算 ⇒ 没被 hoist。
// 防坑 454：同轮内交替先后手跑 REPS 轮，只认同轮配对差值。
// 用法：不带参跑全部六臂 ×REPS 轮；带一个臂名只跑该臂 ×REPS 轮（供驱动做单臂复核）。
import std.sync.{Mutex, AtomicReference, AtomicInt64, AtomicBool}
import std.time.*

let R: Int64 = 200          // 规则表长度（perf167 的 cfg 只有 1 条规则，故另取一个常见量级）
let CONNS: Int64 = 20000    // 每臂模拟的连接数
let REPS: Int64 = 5
let CROWD_MS: Int64 = 200    // 竞争档：每臂固定跑这么长的墙钟时间，数跑完了多少条连接


// ---- 与现树同构的两份载体 ----
// State193 = tunnelState（可变，靠 mu 保护）；Snap193 = RuntimeSnapshot（let 字段，发布后不再就地改）
class State193 {
    var mode: Int64 = 0
    var sniffing: Bool = false
    var hasDispatch: Bool = false
    var proxyCount: Int64 = 0
    var rules: Array<Int64>

    init() {
        this.rules = Array<Int64>(R, repeat: 0)
        var i: Int64 = 0
        while (i < R) {
            this.rules[i] = i % 7
            i = i + 1
        }
    }
}

class Snap193 {
    let mode: Int64
    let sniffing: Bool
    let hasDispatch: Bool
    let proxyCount: Int64
    let ruleCount: Int64
    let rules: Array<Int64>

    init(mode!: Int64, sniffing!: Bool, hasDispatch!: Bool, proxyCount!: Int64, rules!: Array<Int64>) {
        this.mode = mode
        this.sniffing = sniffing
        this.hasDispatch = hasDispatch
        this.proxyCount = proxyCount
        this.ruleCount = rules.size
        this.rules = rules
    }
}

let mu = Mutex()
let st = State193()
let CURRENT = AtomicReference<Snap193>(Snap193(mode: 0, sniffing: false, hasDispatch: false,
    proxyCount: 0, rules: st.rules))

// 读侧交出去的"表引用"（现树 Rules() 返回 state.rules 原引用，这条语义被 190A 钉着）
var handed: Array<Int64> = st.rules

// 每连接要读的五个字段——两臂逐字相同，只有"怎么拿到它们"不同
func readFive(s: Snap193): Int64 {
    var acc: Int64 = s.mode
    if (s.sniffing) {
        acc = acc + 1
    }
    if (s.hasDispatch) {
        acc = acc + 2
    }
    acc = acc + s.proxyCount
    acc = acc + s.ruleCount
    return acc
}

func readFiveLocked(): Int64 {
    // 站点 1：currentMode
    mu.lock()
    var acc: Int64 = st.mode
    mu.unlock()
    // 站点 2/3：两处嗅探位
    mu.lock()
    if (st.sniffing) {
        acc = acc + 1
    }
    mu.unlock()
    mu.lock()
    if (st.hasDispatch) {
        acc = acc + 2
    }
    mu.unlock()
    // 站点 4：代理表长度
    mu.lock()
    acc = acc + st.proxyCount
    mu.unlock()
    // 站点 5：取表口（出锁后把引用交出去，正是 getRulesLocked → Rules() 的形状）
    mu.lock()
    acc = acc + st.rules.size
    handed = st.rules
    mu.unlock()
    return acc
}

func walkRules(a: Array<Int64>): Int64 {
    var acc: Int64 = 0
    var i: Int64 = 0
    while (i < a.size) {
        acc = acc + a[i]
        i = i + 1
    }
    return acc
}

var sink: Int64 = 0
var crowdDt: Int64 = 0    // 竞争臂实际跑掉的纳秒（窗口到期时多半已超出一批）
var crowdAcc: Int64 = 0   // 竞争臂自己的累加值（打印累计值会让"各轮 acc 相同"这条恒红）

// snapNowLocked + publishSnapshot 的同构体：锁内**拷一份新表**拍快照，出锁后 swap 发布
func publishOnce(): Unit {
    let cp = Array<Int64>(R, repeat: 0)
    var mode: Int64 = 0
    mu.lock()
    mode = st.mode
    var i: Int64 = 0
    while (i < R) {
        cp[i] = st.rules[i]
        i = i + 1
    }
    let snap = Snap193(mode: mode, sniffing: st.sniffing, hasDispatch: st.hasDispatch,
        proxyCount: st.proxyCount, rules: cp)
    mu.unlock()
    let _ = CURRENT.swap(snap)
}

let pubRun = AtomicBool(false)
let pubDone = AtomicBool(false)
let pubN = AtomicInt64(0)

// 计数只在发布线程退出时 store 一次：把 pubN.add(1) 放进循环里，快照臂就白白多付一次
// 跨线程 fetch_add 的缓存行争用 ⇒ 竞争的账会被记到被它保护的那件事上（本件要量的是"取锁"）。
let GAP_NS: Int64 = 200000   // 定速发布节奏：200µs 一次 ⇒ 5000 次/秒

func startPub(): Unit {
    pubDone.store(false)
    pubN.store(0)
    pubRun.store(true)
    spawn {
        var n: Int64 = 0
        var due = nsNow() + GAP_NS
        while (pubRun.load()) {
            let now = nsNow()
            if (now >= due) {
                publishOnce()
                n = n + 1
                due = due + GAP_NS
            } else {
                sleep(Duration.microsecond * 50)
            }
        }
        pubN.store(n)
        pubDone.store(true)
    }
}

func waitPub(ms: Int64): Bool {
    let t0 = nsNow()
    while (!pubDone.load()) {
        if (nsNow() - t0 > ms * 1000000) {
            return false
        }
        sleep(Duration.millisecond * 2)
    }
    return true
}

func stopPub(): Int64 {
    pubRun.store(false)
    if (!waitPub(2000)) {
        return -2   // 发布线程没退干净 ⇒ 本轮竞争档读数不可信（驱动侧据此作废）
    }
    return pubN.load()
}

// ---- 六臂 ----
func armLock5(): Int64 {
    var acc: Int64 = 0
    var i: Int64 = 0
    while (i < CONNS) {
        acc = acc + readFiveLocked()
        i = i + 1
    }
    return acc
}

func armLoad1(): Int64 {
    var acc: Int64 = 0
    var i: Int64 = 0
    while (i < CONNS) {
        let s = CURRENT.load()
        acc = acc + readFive(s)
        handed = s.rules
        i = i + 1
    }
    return acc
}

func armWalkLock(): Int64 {
    var acc: Int64 = 0
    var i: Int64 = 0
    while (i < CONNS) {
        acc = acc + readFiveLocked()
        acc = acc + walkRules(handed)
        i = i + 1
    }
    return acc
}

func armWalkSnap(): Int64 {
    var acc: Int64 = 0
    var i: Int64 = 0
    while (i < CONNS) {
        let s = CURRENT.load()
        acc = acc + readFive(s)
        acc = acc + walkRules(s.rules)
        i = i + 1
    }
    return acc
}

// 竞争档臂：定时长内尽可能多跑，返回完成连接数；acc 走全局 sink
func crowdCount(f: () -> Int64): Int64 {
    // 一批 = CONNS 条连接（f 内部就跑这么多次），所以 n 要按 CONNS 累加而不是按"批数"。
    // 窗口到期后可能多跑一整批 ⇒ 读数用实际墙钟 dt 除以实际 conns，不拿名义窗口当分母。
    var n: Int64 = 0
    var acc: Int64 = 0
    let t0 = nsNow()
    var go = true
    while (go) {
        acc = acc + f()
        n = n + CONNS
        if (nsNow() - t0 >= CROWD_MS * 1000000) {
            go = false
        }
    }
    crowdDt = nsNow() - t0
    crowdAcc = acc
    sink = sink + acc
    return n
}

func nsNow(): Int64 {
    return DateTime.now().toUnixTimeStamp().toNanoseconds()
}


// crowd=true 时本臂自带一个饱和发布线程，且改"定时长数连接"（固定 CONNS 会让每轮撞到的发布次数
// 完全随机——v1 实测 pub 在 1638…27792 之间跳，配对差被发布者调度运气主导）
func runArm(name: String, rep: Int64, f: () -> Int64, crowd: Bool): Unit {
    if (crowd) {
        startPub()
        let n = crowdCount(f)
        let pub = stopPub()
        sink = sink + crowdAcc
        // pub==-2 ⇒ 发布线程没退净；pub 过小说明没起来 ⇒ 该轮竞争档作废（不许记成"无差异"）
        println("arm=${name} r=${rep} conns=${n} nsconn=${crowdDt / n} pub=${pub} acc=${crowdAcc}")
        return
    }
    let t0 = nsNow()
    let v = f()
    let dt = nsNow() - t0
    sink = sink + v
    println("arm=${name} r=${rep} conns=${CONNS} nsconn=${dt / CONNS} pub=${-1} acc=${v}")
}

func runPair(rep: Int64, first: String): Unit {
    // 三对：lock5/load1、walklock/walksnap、crowdl5/crowdl1；crowd 对 = 竞争档下复用同一批读函数
    if (first == "lock5") {
        runArm("lock5", rep, armLock5, false)
        runArm("load1", rep, armLoad1, false)
        runArm("walklock", rep, armWalkLock, false)
        runArm("walksnap", rep, armWalkSnap, false)
        runArm("crowdl5", rep, armLock5, true)
        runArm("crowdl1", rep, armLoad1, true)
    } else {
        runArm("load1", rep, armLoad1, false)
        runArm("lock5", rep, armLock5, false)
        runArm("walksnap", rep, armWalkSnap, false)
        runArm("walklock", rep, armWalkLock, false)
        runArm("crowdl1", rep, armLoad1, true)
        runArm("crowdl5", rep, armLock5, true)
    }
}

main(args: Array<String>) {
    st.mode = 3
    st.sniffing = true
    st.hasDispatch = true
    st.proxyCount = 12
    publishOnce()   // 初值代与后续各代同形（必须在设完 st 字段之后、任何计时之前）

    if (args.size > 0) {
        let want = args[0]
        match (want) {
            case "lock5" =>
                for (rep in 1..REPS + 1) {
                    runArm("lock5", rep, armLock5, false)
                }
            case "load1" =>
                for (rep in 1..REPS + 1) {
                    runArm("load1", rep, armLoad1, false)
                }
            case "walklock" =>
                for (rep in 1..REPS + 1) {
                    runArm("walklock", rep, armWalkLock, false)
                }
            case "walksnap" =>
                for (rep in 1..REPS + 1) {
                    runArm("walksnap", rep, armWalkSnap, false)
                }
            case "crowdl5" =>
                for (rep in 1..REPS + 1) {
                    runArm("crowdl5", rep, armLock5, true)
                }
            case "crowdl1" =>
                for (rep in 1..REPS + 1) {
                    runArm("crowdl1", rep, armLoad1, true)
                }
            case _ =>
                println("FATAL 未知臂名 ${want}（可用：lock5|load1|walklock|walksnap|crowdl5|crowdl1）")
        }
        println("SINK=${sink}")
        return
    }

    for (rep in 1..REPS + 1) {
        // 轮内先后手交替（坑 454）：奇数轮锁版在前，偶数轮快照版在前
        if (rep % 2 == 1) {
            runPair(rep, "lock5")
        } else {
            runPair(rep, "snap")
        }
    }
    println("SINK=${sink}")
}
