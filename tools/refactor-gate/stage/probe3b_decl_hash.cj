// #83 探针 3b：只声明 `<: Hashable`、不写 hashCode，编译器是否补齐哈希实现。
// 期望（4 行全 true）：size==2 / 命中 A / 未插入的 C 为 false / insert 返回值序列。
// 与 probe3 的分工：probe3 测「裸枚举能否当哈希键」（已答否，约束不满足），本件测「声明之后有没有实现」。
// 两件合起来才决定 #83 是「删实现保留声明」还是「必须手写 ordinal+hashCode」。
import std.collection.*

enum P3b <: Hashable {
    A | B | C
}

main() {
    let s = HashSet<P3b>()
    let i1 = s.insert(P3b.A)
    let i2 = s.insert(P3b.A)
    let i3 = s.insert(P3b.B)
    println(s.size == 2)
    println(s.contains(P3b.A))
    println(s.contains(P3b.C) == false)
    println(i1 && !i2 && i3)
}
