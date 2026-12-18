// #81 的定向微基准（任务 #85 的补强腿）：同一份源码里放两种 StrategyHolder 写法，
// 逐臂单独跑，量「原子节点」相对「裸 var」的单价差。
//
// 为什么要有这条腿：gperf85 的 rs 腿是**每连接一次** RuleSet.Match（tunnel.cj:591），
// 每连接总成本 ms 级，而 holder 读侧差是 ns 级 ⇒ 那条腿只配说「覆盖 + 粗保护」（坑 510）。
// 精细结论必须换到没有 ms 级噪声的地方跑，就是这里。
//
// 判读口径（先写死，免得事后挑数字）：
//   1) **读腿天生不公平，不许拿来宣称加速**：x86-TSO 下裸 var 的读与 acquire load 是同一条
//      `mov`；而 raw 臂的读循环里没有写，LLVM 可以把不变量载入提出循环（atom 臂的原子 load
//      不许提出）。所以 raw 的读腿若明显低于 atom，第一解释是**被优化掉了**，不是更快。
//   2) 真正有意义的是写腿：#81 每次 set 多包一个 StrategyNode ⇒ 多一次堆分配。
//      这个差要用 set_nsop 与 minflt（页错误）两条一起看（bench83a 的同款办法，本机无 /usr/bin/time）。
//   3) 只有 |diff%| 大于轮间散布才许写进结论；写不出「每秒 set 次数 × 单价 = 端到端占比」
//      就不许写性能承诺（坑 504）。
//   4) 两臂 SINK 必须相同且非 0，否则两臂跑的根本不是同一条序列，本轮作废（坑 500）。
//
// 用法：bench81.bin <raw|atom>；读写比 RATIO 烤死在源码里（改比例要重编，别用参数传）。

import std.time.*
import std.sync.AtomicReference

class Payload81 {
    let id: Int64

    init(id: Int64) {
        this.id = id
    }
}

class Node81 {
    let v: Payload81

    init(v: Payload81) {
        this.v = v
    }
}

// 臂 1：#81 之前的形状（裸 var，跨线程零同步）。
class HolderRaw81 {
    private var raw: Payload81

    init(v: Payload81) {
        this.raw = v
    }

    func get(): Payload81 {
        return raw
    }

    func set(v: Payload81): Unit {
        raw = v
    }
}

// 臂 2：当前树的形状（不可变节点 + 原子引用）。
class HolderAtom81 {
    private let ref: AtomicReference<Node81>

    init(v: Payload81) {
        this.ref = AtomicReference<Node81>(Node81(v))
    }

    func get(): Payload81 {
        return ref.load().v
    }

    func set(v: Payload81): Unit {
        ref.store(Node81(v))
    }
}

let TOTAL: Int64 = 100000000          // 每臂 1e8 次 get
let ROUNDS: Int64 = 3                 // 轮内重复，外层还要再跑多轮取 min
// 读写比烤死在源码里（1 set : 8 get，贴近 rs 腿"每连接一次 Match、健康检查偶发刷新"的量级差）。
// 外层要换比例就重编一次：免得把"参数没传进去"读成"某个比例下没差异"。
let RATIO: Int64 = 8

func nowNs(): Int64 {
    return DateTime.now().toUnixTimeStamp().toNanoseconds()
}

// 混合腿：1 次 set 配 RATIO 次 get。set 的 id 依赖上一块 get 的累加值，
// 这样读的结果真的被下游消费，两臂至少都在做同一件事（不能保证 raw 不被提出，见口径 1）。
func mixRaw(): (Int64, Int64) {
    let h = HolderRaw81(Payload81(0))
    var acc: Int64 = 0
    var w: Int64 = 0
    let t0 = nowNs()
    while (w < TOTAL / RATIO) {
        h.set(Payload81(acc + w))
        var i: Int64 = 0
        while (i < RATIO) {
            // 掩码是必需的：set 的值取自上一块 acc ⇒ 不界住就是 acc *= 9 的指数增长，
            // 20 多块后爆 Int64 抛 OverflowException（实测）。两臂同形，不影响差值归因。
            acc = (acc + h.get().id) & 0x7FFFFFFF
            i = i + 1
        }
        w = w + 1
    }
    return (nowNs() - t0, acc)
}

func mixAtom(): (Int64, Int64) {
    let h = HolderAtom81(Payload81(0))
    var acc: Int64 = 0
    var w: Int64 = 0
    let t0 = nowNs()
    while (w < TOTAL / RATIO) {
        h.set(Payload81(acc + w))
        var i: Int64 = 0
        while (i < RATIO) {
            // 掩码是必需的：set 的值取自上一块 acc ⇒ 不界住就是 acc *= 9 的指数增长，
            // 20 多块后爆 Int64 抛 OverflowException（实测）。两臂同形，不影响差值归因。
            acc = (acc + h.get().id) & 0x7FFFFFFF
            i = i + 1
        }
        w = w + 1
    }
    return (nowNs() - t0, acc)
}

// 写腿（每轮 set + 紧跟一次 get）：隔离 #81 真正新增的成本——多一次节点分配 + 原子 store。
// 两臂都分配 Payload81，所以差值只剩 Node81 那一层，正是 #81 的代价所在。
func setRaw(): (Int64, Int64) {
    let h = HolderRaw81(Payload81(0))
    var acc: Int64 = 0
    var i: Int64 = 0
    let t0 = nowNs()
    while (i < TOTAL / RATIO) {
        h.set(Payload81(i))
        acc = acc + h.get().id   // 读一次让刚写进去的值必须真的落地，防整轮被删
        i = i + 1
    }
    return (nowNs() - t0, acc)
}

func setAtom(): (Int64, Int64) {
    let h = HolderAtom81(Payload81(0))
    var acc: Int64 = 0
    var i: Int64 = 0
    let t0 = nowNs()
    while (i < TOTAL / RATIO) {
        h.set(Payload81(i))
        acc = acc + h.get().id
        i = i + 1
    }
    return (nowNs() - t0, acc)
}

main(args: Array<String>) {
    var mode = "raw"
    if (args.size > 0) {
        mode = args[0]
    }
    let setOps = TOTAL / RATIO
    var sink: Int64 = 0
    var r1: Int64 = 0
    var r2: Int64 = 0
    var r0 = nowNs()
    var round: Int64 = 0
    while (round < ROUNDS) {
        var a: (Int64, Int64) = (0, 0)
        var b: (Int64, Int64) = (0, 0)
        if (mode == "atom") {
            a = mixAtom()
            b = setAtom()
        } else {
            a = mixRaw()
            b = setRaw()
        }
        // 逐轮也打一行，让外层能算轮间散布（没有散布就没有"差异"可言）。
        // 一律打**总 ns**、不在这里除：除法交给外层 python，避免单位口径在两处各写一遍写歪。
        println("r${round} mix_ns=${a[0]} set_ns=${b[0]}")
        r1 = r1 + a[0]
        r2 = r2 + b[0]
        sink = sink + a[1] + b[1]
        round = round + 1
    }
    let wall = nowNs() - r0
    println("mode=${mode} ratio=${RATIO} get_ops=${TOTAL * ROUNDS} set_ops=${setOps * ROUNDS} mix_ns=${r1} set_ns=${r2} wall_ms=${wall / 1000000} SINK=${sink}")
}
