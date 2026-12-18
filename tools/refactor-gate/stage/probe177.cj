import std.time.{DateTime, Duration, TimeZone}
main(_args: Array<String>) {
    let d0 = Duration.second * 1767139200
    let dt = DateTime.fromUnixTimeStamp(d0)
    println("A ${dt.toIsoDateString()} nanosecond=${dt.nanosecond} zoneOffset=${dt.zoneOffset.toSeconds()}")
    let z0 = TimeZone.UTC
    println("B ${z0.toString()}")
    let z1 = TimeZone(Duration.second * 19800)
    let dt2 = dt.inTimeZone(z1)
    println("C ${dt2.toIsoDateString()} off=${dt2.zoneOffset.toSeconds()}")
    let d1 = d0 + Duration.nanosecond * 7
    println("D ${DateTime.fromUnixTimeStamp(d1).inTimeZone(z0).nanosecond}")
    return 0
}
