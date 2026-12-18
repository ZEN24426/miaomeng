main(): Int64 {
    let sb = StringBuilder()
    sb.append(42)
    sb.append(Int64(7))
    println("ok '${sb.toString()}'")
    return 0
}
