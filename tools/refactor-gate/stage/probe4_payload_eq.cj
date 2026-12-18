// #83 探针 4：带载荷的枚举，内建 == 是否逐载荷比较（若 18 处里有带载荷的，这条决定能否一并删）。
// 语法按树内实测：载荷用位置参数（`| Str(String)`，见 mmdb/maxminddb.cj:18），具名 `One(v: Int64)` 本 SDK 无先例。
// 输出顺序：第 1 行同载荷相等(true)、第 2 行异载荷不等(true)、第 3 行不同 case 不等(true)。
enum P4 {
    | One(Int64)
    | Two
}

main() {
    let a = P4.One(7)
    let b = P4.One(7)
    let c = P4.One(8)
    println(a == b)
    println(a == c)
    println(a != P4.Two)
}
