// #83 探针 5：枚举成员上 `===`（引用/恒等相等）到底可不可用。
// 为什么单独立一件：#83 的最优解取决于「有没有比 toString 更便宜且语义等价的写法」。上一轮把 `===`
// 混在阳性对照里（probe0），对照件自己编译失败，于是整批探针被读成「内建相等不存在」——那是把
// 被测形状当成了基线（坑 508）。本件只测这一个语法点，输出 3 行期望 true/true/true。
enum P5 {
    Alpha | Beta
}

main() {
    let a = P5.Alpha
    let b = P5.Beta
    println(a === P5.Alpha)
    println(a !== b)
    let x = P5.Alpha
    println(a === x)
}
