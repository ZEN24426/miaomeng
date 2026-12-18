import std.time.{DateTime, TimeZone}

main(): Int64 {
    let dt = DateTime.now()
    println("${dt.year}-${dt.monthValue} ns=${dt.nanosecond} off=${dt.zoneOffset.toMilliseconds()}")
    let sb = StringBuilder()
    sb.append("abc".toArray())
    let s = "中文ab"
    var n = 0
    for (r in s) { n += 1 }
    let arr = s.toArray()
    var lead = 0
    for (b in arr) {
        let c = Int32(UInt8(b))
        if ((c & 0xC0) != 0x80) { lead += 1 }
    }
    println("${sb.toString()} runes=${n} bytes=${arr.size} sz=${s.size} lead=${lead} slice=${String.fromUtf8(arr[0..3])}")
    return 0
}
