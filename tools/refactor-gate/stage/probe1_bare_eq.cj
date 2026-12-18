// #83 探针 1：裸枚举（未声明 Equatable/Hashable、未写自定义 ==）是否本来就有内建相等。
// 这是「删掉那 18 处 toString-eq」这条路的第一块地基。刻意只用 let / == / != / println(Bool)，
// 不引入插值、String 拼接等无关语法——探针失败必须只因为它要测的那件事。
// 输出第 1 行 = 相等用例（期望 true），第 2 行 = 不等用例（期望 true）。
enum ProbeBare {
    Alpha | Beta | Gamma
}

main() {
    let a = ProbeBare.Alpha
    let b = ProbeBare.Beta
    let eq = a == ProbeBare.Alpha
    let ne = a != b
    println(eq)
    println(ne)
}
