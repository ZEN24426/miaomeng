import std.time.{DateTime, TimeZone}
main(_a: Array<String>) {
    let d = Duration.second * 1767139200
    let dt = DateTime.fromUnixTimeStamp(d)
    println("local ${dt.year}-${dt.monthValue}-${dt.dayOfMonth} ${dt.hour}:${dt.minute}:${dt.second}.${dt.nanosecond} off=${dt.zoneOffset.toSeconds()}")
    let z = TimeZone("TST", Duration.second * 19800)
    let dt2 = dt.inTimeZone(z)
    println("z+530 ${dt2.year}-${dt2.monthValue}-${dt2.dayOfMonth} ${dt2.hour}:${dt2.minute}:${dt2.second}.${dt2.nanosecond} off=${dt2.zoneOffset.toSeconds()}")
    let z0 = TimeZone.UTC
    let dt3 = dt.inTimeZone(z0)
    println("utc ${dt3.year}-${dt3.monthValue}-${dt3.dayOfMonth} ${dt3.hour}:${dt3.minute}:${dt3.second}.${dt3.nanosecond} off=${dt3.zoneOffset.toSeconds()}")
    let d7 = d + Duration.nanosecond * 7
    let dt4 = DateTime.fromUnixTimeStamp(d7).inTimeZone(TimeZone("NEG", Duration.second * -12600))
    println("neg ${dt4.year}-${dt4.monthValue}-${dt4.dayOfMonth} ${dt4.hour}:${dt4.minute}:${dt4.second}.${dt4.nanosecond} off=${dt4.zoneOffset.toSeconds()}")
    let z24 = TimeZone("P14", Duration.hour * 14)
    let dt5 = DateTime.fromUnixTimeStamp(Duration.second * 1).inTimeZone(z24)
    println("e1 ${dt5.year}-${dt5.monthValue}-${dt5.dayOfMonth} ${dt5.hour}:${dt5.minute}:${dt5.second}.${dt5.nanosecond} off=${dt5.zoneOffset.toSeconds()}")
    return 0
}
