// #83 探针 3：裸枚举（未声明 Hashable）能否直接当哈希键 —— 决定删声明还是只删实现。
// 输出顺序（4 行，期望全 true）：size==2 / 命中 A / 未插入的 C 不在 / 重复 insert 返回 false 且新键 true。
import std.collection.*

enum P3 {
    A | B | C
}

main() {
    let s = HashSet<P3>()
    let i1 = s.insert(P3.A)
    let i2 = s.insert(P3.A)
    let i3 = s.insert(P3.B)
    println(s.size == 2)
    println(s.contains(P3.A))
    println(s.contains(P3.C))
    println(i1 && !i2 && i3)
}
