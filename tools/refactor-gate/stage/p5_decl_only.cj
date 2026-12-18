// 声明 Equatable & Hashable 但不写任何实现 —— 编译器会不会自动补齐（决定 #83 能否直接删 18×3 个函数）。
import std.collection.*
enum P5 <: Equatable<P5> & Hashable {
    A | B
}
main() {
    let m = HashMap<P5, Int64>()
    m[P5.A] = 1
    println(P5.A == P5.B)
    println(P5.A != P5.B)
    println(m.contains(P5.A))
}
