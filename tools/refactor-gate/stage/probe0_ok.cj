// 阳性对照：本件**必须**编译并运行通过。它不绿就说明工具链/目录/语法基线不成立，
// 于是同批探针报的「编译失败 ⇒ 形状不存在」全部作废（坑 508）。
// 写法刻意与探针共用同一批语法面：简单枚举成员（无 case）、手写 ==/!=、main() 不带 func、println(Bool)。
// 注意：本件只允许用**已知可行**的语法（纯 toString 比较）。上一版在这里写了 `this === other`，
// 结果对照件自己编译失败，把整批探针读成了「内建相等不存在」——对照件若依赖被测形状，它就不是对照件。
// `===` / getValue() 是否可用于枚举，改由 probe5/probe6 单独测（它们才是被测形状）。
enum P0 {
    Alpha | Beta

    public operator func ==(other: P0): Bool {
        return this.toString() == other.toString()
    }

    public operator func !=(other: P0): Bool {
        return !(this == other)
    }

    func toString(): String {
        match (this) {
            case P0.Alpha =>
                return "alpha"
            case P0.Beta =>
                return "beta"
        }
    }
}

main() {
    let a = P0.Alpha
    println(a == P0.Alpha)
    println(a != P0.Beta)
}
