package mihomo.log

import std.console.Console
import mihomo.common.observable
import std.time.{DateTime, TimeZone}
import std.env.getVariable

type LogLevelT = LogLevel

private let logIterable: observable.Iterable<Event> = observable.Iterable<Event>()
private let logSource: observable.Observable<Event> = observable.Observable<Event>(logIterable)
private var level: LogLevel = LogLevel.INFO
// 颜色开关（对照 logrus EnvironmentOverrideColors：Cangjie std 无 isatty 检测，
// 默认关闭；SetColors(true) 或环境变量 CLICOLOR_FORCE 非 0 时启用）
private var colorsForced: Bool = false

public struct Event {
    public let LogLevel: LogLevelT
    public let Payload: String

    public init(logLevel: LogLevelT, payload: String) {
        this.LogLevel = logLevel
        this.Payload = payload
    }

    public func Type(): String {
        return LogLevel.toString()
    }
}

public func Infoln(msg: String): Unit {
    let event = Event(LogLevel.INFO, msg)
    logIterable.Add(event)
    printLog(event)
}

public func Warnln(msg: String): Unit {
    let event = Event(LogLevel.WARNING, msg)
    logIterable.Add(event)
    printLog(event)
}

public func Errorln(msg: String): Unit {
    let event = Event(LogLevel.ERROR, msg)
    logIterable.Add(event)
    printLog(event)
}

public func Debugln(msg: String): Unit {
    let event = Event(LogLevel.DEBUG, msg)
    logIterable.Add(event)
    printLog(event)
}

public func Fatalln(msg: String): Unit {
    println(msg)
    Console.stdOut.flush()
    throw Exception(msg)
}

public func Subscribe(): observable.Subscription<Event> {
    return logSource.Subscribe()
}

public func UnSubscribe(sub: observable.Subscription<Event>): Unit {
    logSource.UnSubscribe(sub)
}

public func Level(): LogLevelT {
    return level
}

public func SetLevel(newLevel: LogLevelT): Unit {
    level = newLevel
}

// ---------------------------------------------------------------------------
// 颜色控制
// ---------------------------------------------------------------------------

public func SetColors(enabled: Bool): Unit {
    colorsForced = enabled
}

public func ColorsEnabled(): Bool {
    if (colorsForced) {
        return true
    }
    match (getVariable("CLICOLOR_FORCE")) {
        case Some(v) =>
            return v != "" && v != "0"
        case None =>
            return false
    }
}

// ---------------------------------------------------------------------------
// 时间戳：对照 mihomo logrus TimestampFormat "2006-01-02T15:04:05.000000000Z07:00"
// （纳秒精度 ISO8601 + 本地时区偏移；偏移为 0 时输出 Z）
// Cangjie DateTimeFormat 无 Z07:00 等价模式（O 仅 +hh），故手工拼装。
// ---------------------------------------------------------------------------

private func padTo(sb: StringBuilder, v: Int64, width: Int64): Unit {
    let s = v.toString()
    var i = Int64(s.size)
    while (i < width) {
        sb.append("0")
        i += 1
    }
    sb.append(s)
}

public func FormatLogTimestamp(dt: DateTime): String {
    let sb = StringBuilder()
    padTo(sb, dt.year, 4)
    sb.append("-")
    padTo(sb, dt.monthValue, 2)
    sb.append("-")
    padTo(sb, dt.dayOfMonth, 2)
    sb.append("T")
    padTo(sb, dt.hour, 2)
    sb.append(":")
    padTo(sb, dt.minute, 2)
    sb.append(":")
    padTo(sb, dt.second, 2)
    sb.append(".")
    padTo(sb, dt.nanosecond, 9)
    let offMs = dt.zoneOffset.toMilliseconds()
    if (offMs == 0) {
        sb.append("Z")
    } else {
        let neg = offMs < 0
        let a = if (neg) { -offMs } else { offMs }
        sb.append(if (neg) { "-" } else { "+" })
        padTo(sb, a / 3600000, 2)
        sb.append(":")
        padTo(sb, (a % 3600000) / 60000, 2)
    }
    return sb.toString()
}

// ---------------------------------------------------------------------------
// 行构造：对照 logrus TextFormatter
//   非 TTY: time="..." level=info msg=...（msg 按 logrus needsQuoting 白名单加引号）
//   TTY:    \x1b[<color>m<LEVL>\x1b[0m[<ts>] <payload>
// ---------------------------------------------------------------------------

// logrus needsQuoting：非 [a-zA-Z0-9-._/@^+] 的任一字节即加引号（含空格、中文等）
private func needsQuoting(text: String): Bool {
    if (text.size == 0) {
        return true
    }
    for (b in text.toArray()) {
        let c = Int32(UInt8(b))
        let ok = (c >= 97 && c <= 122) || (c >= 65 && c <= 90) || (c >= 48 && c <= 57) ||
            c == 45 || c == 46 || c == 95 || c == 47 || c == 64 || c == 94 || c == 43
        if (!ok) {
            return true
        }
    }
    return false
}

private func appendValue(sb: StringBuilder, text: String): Unit {
    if (!needsQuoting(text)) {
        sb.append(text)
        return
    }
    var hasEscape = false
    for (b in text.toArray()) {
        if (b == 0x22 || b == 0x5c) {
            hasEscape = true
            break
        }
    }
    if (!hasEscape) {
        sb.append("\"")
        sb.append(text)
        sb.append("\"")
        return
    }
    var out = "\""
    for (b in text.toArray()) {
        if (b == 0x22) {
            out += "\\\""
        } else if (b == 0x5c) {
            out += "\\\\"
        } else {
            out += String.fromUtf8(Array<Byte>(1, repeat: b))
        }
    }
    out += "\""
    sb.append(out)
}

// logrus 颜色：debug=gray(37) warning=yellow(33) error=red(31) info=blue(34)
// levelText = 大写前 4 位（DEBU/INFO/WARN/ERRO）
private func levelColorAndText(l: LogLevel): (Int64, String) {
    match (l) {
        case LogLevel.DEBUG =>
            return (37, "DEBU")
        case LogLevel.INFO =>
            return (34, "INFO")
        case LogLevel.WARNING =>
            return (33, "WARN")
        case LogLevel.ERROR =>
            return (31, "ERRO")
        case LogLevel.SILENT =>
            return (37, "SILE")
    }
}

public func FormatEventLine(data: Event): String {
    if (ColorsEnabled()) {
        let (color, levelText) = levelColorAndText(data.LogLevel)
        return "\u{1b}[${color}m${levelText}\u{1b}[0m[${FormatLogTimestamp(DateTime.now())}] ${data.Payload}"
    }
    let sb = StringBuilder()
    sb.append("time=\"")
    sb.append(FormatLogTimestamp(DateTime.now()))
    sb.append("\" level=")
    sb.append(data.LogLevel.toString())
    sb.append(" msg=")
    appendValue(sb, data.Payload)
    return sb.toString()
}

private func printLog(data: Event): Unit {
    if (LogLevelValue(data.LogLevel) < LogLevelValue(level)) {
        return
    }
    // println 走缓冲写：重定向到文件时 tail 有延迟、进程被 kill 还会丢日志。
    // 上游 logrus 逐条直写 os.Stderr，这里用 Console.stdOut + 显式 flush 对齐。
    Console.stdOut.writeln(FormatEventLine(data))
    Console.stdOut.flush()
}
