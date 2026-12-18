// #83 的分配对照件：把「toString 内容比较」与「ordinal 整数比较」的**堆行为**分开量，而不是只量时间。
// 为什么单独立一件：bench83 只测到省 1 ns/次，这个量级不足以解释「热路径禁逐包堆分配」这条红线，
// 于是必须回答另一问——`toString()` 返回字面量时到底分不分配。若不分配，#83 就没有内存收益，
// 只为 1 ns 去动 18 处枚举相等不值得；若分配，那才是它真正的价。判据用 minor fault 与峰值 RSS。
// 用法：bench83a.bin <str|ord>，两种模式各由外层脚本跑多轮取最小（页错误受启动噪声影响，取 min 更稳）。
enum AStr {
    TCP | UDP | ALLNet | InvalidNet

    func toString(): String {
        match (this) {
            case AStr.TCP =>
                return "tcp"
            case AStr.UDP =>
                return "udp"
            case AStr.ALLNet =>
                return "all"
            case AStr.InvalidNet =>
                return "invalid"
        }
    }

    public operator func ==(other: AStr): Bool {
        return toString() == other.toString()
    }

    public operator func !=(other: AStr): Bool {
        return toString() != other.toString()
    }
}

enum AOrd <: Equatable<AOrd> & Hashable {
    TCP | UDP | ALLNet | InvalidNet

    func ordinal(): Int64 {
        match (this) {
            case AOrd.TCP =>
                return 0
            case AOrd.UDP =>
                return 1
            case AOrd.ALLNet =>
                return 2
            case AOrd.InvalidNet =>
                return 3
        }
    }

    public operator func ==(other: AOrd): Bool {
        return ordinal() == other.ordinal()
    }

    public operator func !=(other: AOrd): Bool {
        return ordinal() != other.ordinal()
    }

    public func hashCode(): Int64 {
        return ordinal()
    }
}

let N: Int64 = 20000000
let LOOPS: Int64 = 12
let V1 = [AStr.TCP, AStr.UDP, AStr.ALLNet, AStr.InvalidNet]
let V2 = [AOrd.TCP, AOrd.UDP, AOrd.ALLNet, AOrd.InvalidNet]

var seed: Int64 = 12345

func nextIdx(): Int64 {
    seed = (seed * 1103515245 + 12345) % 1073741824
    return seed % 4
}

func runStr(): Int64 {
    var hits: Int64 = 0
    var i: Int64 = 0
    while (i < N) {
        let a = V1[nextIdx()]
        let b = V1[nextIdx()]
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

func runOrd(): Int64 {
    var hits: Int64 = 0
    var i: Int64 = 0
    while (i < N) {
        let a = V2[nextIdx()]
        let b = V2[nextIdx()]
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

main(args: Array<String>) {
    // 仓颉没有 C 风格的 `cond ? a : b`（写上去报 "expected '.', '(', '[', '{' or '?' after '?'"，
    // 看着像三元语法缺失其实是被当成可选链）⇒ 这里一律用 if/else 语句。
    var only = "str"
    if (args.size > 0) {
        only = args[0]
    }
    var sink: Int64 = 0
    var k: Int64 = 0
    while (k < LOOPS) {
        if (only == "str") {
            sink = sink + runStr()
        } else {
            sink = sink + runOrd()
        }
        k = k + 1
    }
    println("mode=${only} sink=${sink}")
}
