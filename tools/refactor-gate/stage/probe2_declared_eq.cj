// #83 探针 2：显式声明 `<: Equatable<P2> & Hashable` 但**不写** ==/!=，编译器是否自动补齐。
// 这正是树内 sniffer.cj:28 `public enum Type <: Equatable<Type> & Hashable` 的形状：
// 若这一条过，删掉自定义 toString-eq 后保留声明即可；若不过，就得改成「裸枚举」或手写 ordinal。
// 输出顺序：第 1 行相等(true)、第 2 行不等(true)、第 3 行哈希命中(true)。
import std.collection.*

enum P2 <: Equatable<P2> & Hashable {
    Http | Https
}

main() {
    let a = P2.Http
    let m = HashMap<P2, Int64>()
    m[a] = 1
    println(a == P2.Http)
    println(a != P2.Https)
    println(m.contains(P2.Http))
}
