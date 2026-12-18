package verify

// 177A 面：重构 Step2 追加一刀（任务 #95 归因后的定案）——`log.cj` 里 `padTo` 改「零装箱」。
// 判据是**逐字节等价**而非"格式看起来对"：`FormatLogTimestamp` 不只喂日志行，还喂面板 API
// （`route/connections.cj:85` 的 start、`route/rules.cj:31` 的日期串），形状是契约的一部分。
// 两段：
//   eq 段：参照实现 = 被替换掉的旧算法（`v.toString()` + 按其长度补零）原样抄在这里，与现件在
//          「瞬时 × 时区 × 纳秒」矩阵上对拍 ⇒ 覆盖月/日/时/分/秒 <10、纳秒 0/1/7/9 位、跨年翻月
//          （+05:45 与 +14:00 把日期推进下月/下年）、负偏移、半小时偏移、偏移 0→Z；
//   abs 段：绝对值断言钉住"参照自己也别错"（eq 段只证两实现互等，不证它们同对）。
// 反向对照（gate/nc177.sh，三条都必须变红）：
//   NC-A 删掉补零循环 ⇒ 凡有前导 0 的样本全红；
//   NC-B 纳秒宽度 9 写成 6 ⇒ 纳秒段红；
//   NC-C 先写数字再补零 ⇒ 全红（顺序反了，长度对但内容错）。
import mihomo.log
import std.time.{DateTime, TimeZone}

// ---- 参照：批 173 之前的现件，逐字节抄在这里，不参与热路径 ----
private func refPad(sb: StringBuilder, v: Int64, width: Int64): Unit {
    let s = v.toString()
    var i = Int64(s.size)
    while (i < width) {
        sb.append("0")
        i += 1
    }
    sb.append(s)
}

private func refTs(dt: DateTime): String {
    let sb = StringBuilder()
    refPad(sb, dt.year, 4)
    sb.append("-")
    refPad(sb, dt.monthValue, 2)
    sb.append("-")
    refPad(sb, dt.dayOfMonth, 2)
    sb.append("T")
    refPad(sb, dt.hour, 2)
    sb.append(":")
    refPad(sb, dt.minute, 2)
    sb.append(":")
    refPad(sb, dt.second, 2)
    sb.append(".")
    refPad(sb, dt.nanosecond, 9)
    let offMs = dt.zoneOffset.toMilliseconds()
    if (offMs == 0) {
        sb.append("Z")
    } else {
        let neg = offMs < 0
        let a = if (neg) { -offMs } else { offMs }
        sb.append(if (neg) { "-" } else { "+" })
        refPad(sb, a / 3600000, 2)
        sb.append(":")
        refPad(sb, (a % 3600000) / 60000, 2)
    }
    return sb.toString()
}

private func zone(offSec: Int64): TimeZone {
    return if (offSec == 0) {
        TimeZone.UTC
    } else {
        TimeZone("t177", Duration.second * offSec)
    }
}

// 固定瞬时 + 固定偏移 ⇒ 本面不依赖宿主时区，也不随时间漂移（跑三次必须给同一个数）
private func at(sec: Int64, nano: Int64, offSec: Int64): DateTime {
    return DateTime.fromUnixTimeStamp(Duration.second * sec + Duration.nanosecond * nano).inTimeZone(zone(offSec))
}

public func tLogTs177() {
    let secs: Array<Int64> = [0, 1, 32949, 946684799, 1709164800, 1757408949, 1797638399, 2147483647, 4102444799]
    let nanos: Array<Int64> = [0, 1, 7, 100000000, 123456789, 999999999]
    let offs: Array<Int64> = [0, 20700, -12600, 50400]
    for (o in offs) {
        for (s in secs) {
            for (n in nanos) {
                let dt = at(s, n, o)
                check("177A.eq-${o}-${s}-${n}", log.FormatLogTimestamp(dt), refTs(dt))
            }
        }
    }

    // ---- 绝对值：跨日界 / 跨月界 / 跨年界 / 负偏移 / 纳秒位数 ----
    check("177A.abs-epoch0-nano7-z", log.FormatLogTimestamp(at(0, 7, 0)), "1970-01-01T00:00:00.000000007Z")
    check("177A.abs-epoch0-p545", log.FormatLogTimestamp(at(0, 7, 20700)), "1970-01-01T05:45:00.000000007+05:45")
    check("177A.abs-epoch0-n330", log.FormatLogTimestamp(at(0, 7, -12600)), "1969-12-31T20:30:00.000000007-03:30")
    check("177A.abs-epoch0-p14", log.FormatLogTimestamp(at(0, 7, 50400)), "1970-01-01T14:00:00.000000007+14:00")
    check("177A.abs-2025-09-09", log.FormatLogTimestamp(at(1757408949, 0, 0)), "2025-09-09T09:09:09.000000000Z")
    check("177A.abs-2025-09-09-p14", log.FormatLogTimestamp(at(1757408949, 0, 50400)), "2025-09-09T23:09:09.000000000+14:00")
    check("177A.abs-leapday-n330", log.FormatLogTimestamp(at(1709164800, 123456789, -12600)), "2024-02-28T20:30:00.123456789-03:30")
    check("177A.abs-rollyear-p545", log.FormatLogTimestamp(at(4102444799, 100000000, 20700)), "2100-01-01T05:44:59.100000000+05:45")
    check("177A.abs-090909-nano1", log.FormatLogTimestamp(at(32949, 1, 0)), "1970-01-01T09:09:09.000000001Z")
    check("177A.abs-2038-nano999", log.FormatLogTimestamp(at(2147483647, 999999999, -12600)), "2038-01-18T23:44:07.999999999-03:30")

    // ---- 长度：偏移为 0 走 Z（1 字符），否则 ±HH:MM（6 字符）⇒ 差 5 ----
    check("177A.len-z", Int64(log.FormatLogTimestamp(at(0, 0, 0)).size), 30)
    check("177A.len-offset", Int64(log.FormatLogTimestamp(at(0, 0, 20700)).size), 35)
}
