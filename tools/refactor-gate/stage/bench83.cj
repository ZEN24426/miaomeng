// #83 的前置定量件：把「toString 内容比较」与「ordinal 整数比较」的**单次单价**量出来。
// 为什么先量再改：探针已证本 SDK 枚举**没有**内建相等/哈希（p5 显示声明 Equatable 也不自动补齐），
// 所以 #83 只能走手写 ordinal；而 ordinal 究竟值不值得动 18 处，取决于每次比较省了多少纳秒。
// 关键事实：树内 toString() 返回的是**字面量**（`return "tcp"`），不产生堆分配 ⇒ 省下来的只是
// 「一次 match 分派 + 字符串内容比较」而不是「两次 malloc」。按坑 504 的教训，没量出效应量就不许
// 声称加速；这条腿的结论只用于**决定做不做**，不进任何性能承诺。
// 防坑 500：输入用 LCG 生成的变序（不是常量 ⇒ 不会被 hoist），累加器 sink 必须打印出来。
// 防坑 454：同一进程内交替先后手跑 REPS 轮，只认同轮配对差值。
import std.time.*

enum BStr {
    TCP | UDP | ALLNet | InvalidNet

    func toString(): String {
        match (this) {
            case BStr.TCP =>
                return "tcp"
            case BStr.UDP =>
                return "udp"
            case BStr.ALLNet =>
                return "all"
            case BStr.InvalidNet =>
                return "invalid"
        }
    }

    public operator func ==(other: BStr): Bool {
        return toString() == other.toString()
    }

    public operator func !=(other: BStr): Bool {
        return toString() != other.toString()
    }
}

enum BOrd <: Equatable<BOrd> & Hashable {
    TCP | UDP | ALLNet | InvalidNet

    func ordinal(): Int64 {
        match (this) {
            case BOrd.TCP =>
                return 0
            case BOrd.UDP =>
                return 1
            case BOrd.ALLNet =>
                return 2
            case BOrd.InvalidNet =>
                return 3
        }
    }

    public operator func ==(other: BOrd): Bool {
        return ordinal() == other.ordinal()
    }

    public operator func !=(other: BOrd): Bool {
        return ordinal() != other.ordinal()
    }

    public func hashCode(): Int64 {
        return ordinal()
    }
}

let N: Int64 = 20000000
let REPS: Int64 = 5
let VALS = [BStr.TCP, BStr.UDP, BStr.ALLNet, BStr.InvalidNet]
let VALS2 = [BOrd.TCP, BOrd.UDP, BOrd.ALLNet, BOrd.InvalidNet]

// 状态放外面，两个测量函数共用同一条序列 ⇒ 比较的只是"怎么比"，不是"比什么"。
var seed: Int64 = 12345

func nextIdx(): Int64 {
    // 乘数刻意小：1.1e9 * 1.07e9 ≈ 1.2e18 < Int64 上限，避开溢出 panic。
    seed = (seed * 1103515245 + 12345) % 1073741824
    return seed % 4
}

func benchStr(): Int64 {
    var hits: Int64 = 0
    var i: Int64 = 0
    seed = 12345
    while (i < N) {
        let a = VALS[nextIdx()]
        let b = VALS[nextIdx()]
        if (a == b) {
            hits = hits + 1
        }
        if (a != b) {
            hits = hits + 2
        }
        i = i + 1
    }
    return hits
}

func benchOrd(): Int64 {
    var hits: Int64 = 0
    var i: Int64 = 0
    seed = 12345
    while (i < N) {
        let a = VALS2[nextIdx()]
        let b = VALS2[nextIdx()]
        if (a == b) {
            hits = hits + 1
        }
        if (a != b) {
            hits = hits + 2
        }
        i = i + 1
    }
    return hits
}

func nsNow(): Int64 {
    return DateTime.now().toUnixTimeStamp().toNanoseconds()
}

main() {
    var sink: Int64 = 0
    // 交替先后手：r 为奇数先跑 str，偶数先跑 ord（坑 454：只有同轮配对差值可信）。
    for (r in 1..REPS + 1) {
        let strFirst = r % 2 == 1
        var nsStr: Int64 = 0
        var nsOrd: Int64 = 0
        if (strFirst) {
            let t0 = nsNow()
            sink = sink + benchStr()
            nsStr = nsNow() - t0
            let t1 = nsNow()
            sink = sink + benchOrd()
            nsOrd = nsNow() - t1
        } else {
            let t1 = nsNow()
            sink = sink + benchOrd()
            nsOrd = nsNow() - t1
            let t0 = nsNow()
            sink = sink + benchStr()
            nsStr = nsNow() - t0
        }
        // 每轮两行：ns/op（每次比较 = 两个 operator 调用 ⇒ 除以 2N）。
        // 差值必须先算进变量：仓颉的单行字符串不允许跨行插值（写在这里会让整件编译失败，
        // 而 bench83.sh 只报「编译失败 ⇒ 不可判定」，白丢一条腿）。
        let strNs = nsStr / (2 * N)
        let ordNs = nsOrd / (2 * N)
        let diffPct = (100 * (nsStr - nsOrd)) / nsStr
        println("r${r} str_nsop=${strNs} ord_nsop=${ordNs} diff_pct=${diffPct}")
    }
    println("SINK=${sink}")
}
