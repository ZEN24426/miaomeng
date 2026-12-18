package verify

import std.sync.AtomicInt64

import mihomo.common.atomic.{NewPointer, Pointer}
import mihomo.common.utils.WaitGroup

// 重构 Step 2-①（任务 #79）：`common/atomic.Pointer<T>` 从 Mutex 版换底到
// std.sync.AtomicOptionReference<T>（去叶锁）。换底后必须仍然满足两件事：
//   A 段 —— 四个方法的语义与 Mutex 版逐条一致（含 None 可表达、Swap 返回旧值）；
//   D 段 —— 没有锁之后，「读侧看不到半构造对象」「并发 Swap 不丢更新」这两条
//          由原子性而不是由互斥区来保证。anytls 的写路径正是靠这两条
//          （writeMux 内 Load/Store padding，见 transport/anytls/anytls.cj:540,660）。
//
// 反向对照：见 gate/nc170.sh 两条注入（都必须变红，否则本面没牙，坑 489）——
//   NC-A Swap 恒返回 None ⇒ A 段 swap-returns-old 与 D2 的两条一起红（实测 3 条红）；
//   NC-B Swap 拆成 load+store（丢原子性）⇒ D2.no-lost-update 红（实测第 1 趟就抓到）。

class Pad170 {
    let id: Int64
    let sum: Int64
    let blob: Array<Int64>

    init(id: Int64) {
        this.id = id
        this.sum = id * 2
        this.blob = Array<Int64>(8, repeat: id)
    }

    // 对象整体构造完才被发布，所以读到撕裂就是换底没做对。
    func torn(): Bool {
        if (sum != id * 2) {
            return true
        }
        for (x in blob) {
            if (x != id) {
                return true
            }
        }
        return false
    }
}

func id170(o: Option<Pad170>): Int64 {
    match (o) {
        case Some(x) => return x.id
        case None => return -999
    }
}

class Reader170 {
    let p: Pointer<Pad170>
    let goal: Int64
    let done: AtomicInt64
    var seen: Int64 = 0
    var torn: Int64 = 0
    var stalled: Bool = false

    init(p: Pointer<Pad170>, goal: Int64, done: AtomicInt64) {
        this.p = p
        this.goal = goal
        this.done = done
    }

    // 读满 goal 次才算完（不是"写到停我就停"）：上一版让读侧跟着写侧的窗口跑，
    // 4 万次 Store 只要 2ms 就结束，读数成了纯调度竞赛，全量第 3 轮就把空洞守卫撞红
    // （坑 480/481：判据贴着噪声）。改成读侧定量化，写侧跟着读侧的进度收尾。
    // spins 上限是防呆闸：万一 Load 永远拿不到 Some，宁可记下 stalled 让断言变红，也不吊死整套跑。
    func run(): Unit {
        var spins: Int64 = 0
        while (seen < goal && spins < goal * 500) {
            let o = p.Load()
            match (o) {
                case Some(x) =>
                    seen += 1
                    if (x.torn()) {
                        torn += 1
                    }
                case None =>
                    ()
            }
            spins += 1
        }
        stalled = seen < goal
        done.fetchAdd(1)
    }
}

class Publisher170 {
    let p: Pointer<Pad170>
    let done: AtomicInt64
    let nthr: Int64
    var last: Int64 = 0
    var stores: Int64 = 0

    init(p: Pointer<Pad170>, done: AtomicInt64, nthr: Int64) {
        this.p = p
        this.done = done
        this.nthr = nthr
    }

    func run(): Unit {
        var i: Int64 = 0
        while (done.load() < this.nthr) {
            i += 1
            p.Store(Pad170(i))
        }
        this.last = i
        this.stores = i
    }
}

class Swapper170 {
    let p: Pointer<Pad170>
    let base: Int64
    let rounds: Int64
    var out: Array<Int64>

    init(p: Pointer<Pad170>, base: Int64, rounds: Int64) {
        this.p = p
        this.base = base
        this.rounds = rounds
        this.out = Array<Int64>(rounds, repeat: -999)
    }

    func run(): Unit {
        for (i in 0..rounds) {
            out[i] = id170(p.Swap(Pad170(base + i)))
        }
    }
}

public func tAtomic170() {
    // ---- A 段：四方法逐个对齐 Mutex 版 ----
    let p = Pointer<Pad170>()
    check("170A.init-none", p.Load().isNone(), true)
    p.Store(Pad170(1))
    check("170A.store-load", id170(p.Load()), 1)
    p.Store(Pad170(2))
    check("170A.store-overwrite", id170(p.Load()), 2)
    let old2 = p.Swap(Pad170(5))
    check("170A.swap-returns-old", id170(old2), 2)
    check("170A.swap-new-visible", id170(p.Load()), 5)
    p.StoreNone()
    check("170A.storenone", p.Load().isNone(), true)
    let oldNone = p.Swap(Pad170(9))
    check("170A.swap-from-none", oldNone.isNone(), true)
    check("170A.swap-from-none-now", id170(p.Load()), 9)
    check("170A.newpointer", id170(NewPointer<Pad170>(Pad170(7)).Load()), 7)

    // ---- D1：1 写 4 读，读侧不许看到半构造对象，且读数必须是定量的 ----
    let pub = Pointer<Pad170>()
    pub.Store(Pad170(0))
    let goal: Int64 = 2000
    let nread: Int64 = 4
    let done = AtomicInt64(0)
    let readers = [
        Reader170(pub, goal, done), Reader170(pub, goal, done),
        Reader170(pub, goal, done), Reader170(pub, goal, done)
    ]
    let pubber = Publisher170(pub, done, nread)
    let wg1 = WaitGroup()
    wg1.Add(nread + 1)
    for (r in readers) {
        spawn {
            r.run()
            wg1.Done()
        }
    }
    spawn {
        pubber.run()
        wg1.Done()
    }
    wg1.Wait()
    var tornAll: Int64 = 0
    var seenAll: Int64 = 0
    var stalledAll: Int64 = 0
    for (r in readers) {
        tornAll += r.torn
        seenAll += r.seen
        if (r.stalled) {
            stalledAll += 1
        }
    }
    println("170D1.seen=${seenAll}/${goal * nread} stores=${pubber.stores} last=${pubber.last}")
    // 空洞守卫（坑 482）：读数必须是精确的 goal*nread，谁没读满就红——这条不再依赖调度运气。
    check("170D1.readers-actually-read", seenAll, goal * nread)
    check("170D1.no-reader-stalled", stalledAll, 0)
    check("170D1.no-torn-read", tornAll, 0)
    check("170D1.last-store-visible", id170(pub.Load()), pubber.last)

    // ---- D2：4 线程互相抢 Swap，旧值不许重复（重复 = 丢更新） ----
    let mix = Pointer<Pad170>()
    mix.Store(Pad170(0))
    let nthr: Int64 = 4
    let swaps: Int64 = 2000
    let swappers = [
        Swapper170(mix, 1, swaps), Swapper170(mix, swaps + 1, swaps),
        Swapper170(mix, 2 * swaps + 1, swaps), Swapper170(mix, 3 * swaps + 1, swaps)
    ]
    let wg2 = WaitGroup()
    wg2.Add(4)
    for (s in swappers) {
        spawn {
            s.run()
            wg2.Done()
        }
    }
    wg2.Wait()
    let total = nthr * swaps
    let freq = Array<Int64>(total + 1, repeat: 0)
    var got: Int64 = 0
    var maxDup: Int64 = 0
    for (s in swappers) {
        for (v in s.out) {
            if (v >= 0 && v <= total) {
                freq[v] += 1
                if (freq[v] > maxDup) {
                    maxDup = freq[v]
                }
            }
            got += 1
        }
    }
    check("170D2.swap-count", got, total)
    check("170D2.no-lost-update", maxDup, 1)
    check("170D2.initial-displaced-once", freq[0], 1)
}
