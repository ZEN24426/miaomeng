// 任务 #107 取证：Cangjie `std.sync.Mutex` 到底可不可重入（本仓三处注释结论相反）。
// 只读探针，不进 verify 面、不入内核树；用法 `mux180.bin [core|xowner]`。
// 拆两个 mode 的理由：跨属主 unlock 很可能是 panic（直接终止进程），不能让它污染核心判据的读数。
import std.sync.{Mutex, AtomicBool}
import std.time.*

let depth2 = AtomicBool(false)      // H：第二次 lock 是否返回
let halfReleased = AtomicBool(false)
let fullyReleased = AtomicBool(false)
let peerDone = AtomicBool(false)    // M → H：可以去解第一层
let peerDone2 = AtomicBool(false)   // M → H：可以去解第二层

func nsNow(): Int64 {
    return DateTime.now().toUnixTimeStamp().toNanoseconds()
}

func waitTrue(f: AtomicBool, ms: Int64): Bool {
    let t0 = nsNow()
    while (!f.load()) {
        if (nsNow() - t0 > ms * 1000000) {
            return false
        }
        sleep(Duration.millisecond * 10)
    }
    return true
}

func xowner() {
    // 跨属主 unlock 的行为（抛 / 静默放行 / 终止进程）
    let m = Mutex()
    let held = AtomicBool(false)
    let mainDone = AtomicBool(false)
    let hDone = AtomicBool(false)
    spawn {
        m.lock()
        held.store(true)
        if (waitTrue(mainDone, 8000)) {
            m.unlock()
        }
        hDone.store(true)
    }
    if (!waitTrue(held, 8000)) {
        println("XOWNER: FATAL 持有者没起锁")
        return
    }
    var outcome = "NO-THROW"
    try {
        m.unlock()
    } catch (e: Exception) {
        outcome = "THROW:${e.message}"
    }
    mainDone.store(true)
    // 若那次非法 unlock 已经把锁放掉，这里就能立刻拿到；拿不到说明它没放
    let after = m.tryLock()
    if (after) {
        m.unlock()
    }
    waitTrue(hDone, 8000)
    println("XOWNER: 非属主 unlock => ${outcome}；其后本线程 tryLock=${after}（true ⇒ 那次非法 unlock 真把锁放掉了）")
}

func core() {
    let m = Mutex()
    spawn {
        m.lock()
        m.lock()               // ← 可重入性判据点
        depth2.store(true)
        if (waitTrue(peerDone, 8000)) {
            m.unlock()
            halfReleased.store(true)
            if (waitTrue(peerDone2, 8000)) {
                m.unlock()
                fullyReleased.store(true)
            }
        }
    }
    if (!waitTrue(depth2, 8000)) {
        println("CORE: 同线程二次 lock 阻塞 8s ⇒ Mutex **不可重入**")
        return
    }
    println("CORE: 同线程二次 lock 立即返回 ⇒ Mutex **可重入**（有 owner + 计数）")
    let t1 = m.tryLock()
    if (t1) {
        m.unlock()
    }
    println("  B 深度 2 时非属主 tryLock=${t1}（期望 false，否则互斥失效）")
    peerDone.store(true)
    if (!waitTrue(halfReleased, 8000)) {
        println("  D FATAL 持有者没解第一层")
        return
    }
    let t2 = m.tryLock()
    if (t2) {
        m.unlock()
    }
    println("  D 解一层后非属主 tryLock=${t2}（期望 false ⇒ 递归 lock 确实计数；true ⇒ 没计数）")
    peerDone2.store(true)
    if (!waitTrue(fullyReleased, 8000)) {
        println("  E FATAL 持有者没解第二层")
        return
    }
    let t3 = m.tryLock()
    if (t3) {
        m.unlock()
    }
    println("  E 解两层后非属主 tryLock=${t3}（期望 true）")
}

main(args: Array<String>) {
    if (args.size > 0 && args[0] == "xowner") {
        xowner()
    } else {
        core()
    }
}
