// #83 探针 2b：只声明 `<: Equatable<P2b>`、不写 ==/!=，编译器是否自动补齐。
// 为什么把 probe2 拆开：原 probe2 同时含「Equatable+Hashable 声明」与「HashMap<P2,Int64>() 用法」两个
// 未知点，一旦报错就分不清是声明不被支持还是键类型约束没满足——一个失败遮蔽另一个（坑 508 同族）。
// 本件刻意不碰任何集合，输出 2 行期望 true/true。
enum P2b <: Equatable<P2b> {
    Http | Https
}

main() {
    let a = P2b.Http
    println(a == P2b.Http)
    println(a != P2b.Https)
}
