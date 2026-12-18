// #95 的单价归因件（任务 #95 原方案"判级前移"已证伪，见下）。
//
// 为什么不是"判级前移"：
//   route.cj:722-753 的 /logs 订阅全局事件流后**自己按请求参数判级**（:730），
//   若在 Infoln/Debugln 前移全局级别门，全局 info 时 `/logs?level=debug` 就断流 ⇒ 行为回归；
//   而 printLog（log.cj:291-299）的级别门已在 FormatEventLine 之前 ⇒ 被过滤的行本来就没有格式化开销，
//   剩下的只是 Event 结构构造 + Iterable.Add 的 subs.load()==0 短路（批 170 #80 已做）。
// 所以本件量的是「**一条真要输出的日志**」的每行单价，拆成三对可分离的成本：
//   now      每条一次 DateTime.now()
//   padto    现件 FormatLogTimestamp：9 次 padTo，每次一个 v.toString() 装箱
//   tab      候选：数字→常量串表（零装箱），输出必须与 padto 逐字节相同
//   colorcur 现件 appendColoredMessage：toArray + String.fromUtf8 + toRuneArray 三趟 + 至多 44 次单空格 append
//   color1p  候选：一次 toArray 顺手数前导字节得码点数 + 空格补足改一次 append
//   flush    Console.stdOut.writeln + 显式 flush（现件语义，对齐 logrus 逐条直写）
//   noflush  只 writeln（看 flush 占多少；本臂只作对照，**不是候选改法**——合并 flush 是语义变更）
// 用法：bench95.bin [arm]；不带参数则各臂同轮交替（坑 454：只有同轮配对差值可信）。
// 正确性：eqcheck 臂把 padto/tab、colorcur/color1p 在样本集上逐字节对比，不等即计数进 SINK ⇒ SINK 非 0 本腿作废。
import std.console.Console
import std.time.DateTime

let N: Int64 = 120000
let REPS: Int64 = 5
let WIDTH = 44

// ---- 数字串表（进程启动时建一次，不在每条日志里建；循环填充避开构造器签名差异）----
func mkD1(): Array<String> {
    let a = Array<String>(10, repeat: "")
    var i: Int64 = 0
    while (i < 10) {
        a[i] = "${i}"
        i += 1
    }
    return a
}
func mkD2(): Array<String> {
    let a = Array<String>(100, repeat: "")
    var i: Int64 = 0
    while (i < 100) {
        a[i] = "${i / 10}${i % 10}"
        i += 1
    }
    return a
}
func mkSp(): Array<String> {
    // SP[k] = k 个空格（SP[0] 为空串），一次补足而不是循环 append 单空格
    let a = Array<String>(WIDTH + 1, repeat: "")
    var k: Int64 = 0
    while (k <= WIDTH) {
        var s = ""
        var i: Int64 = 0
        while (i < k) {
            s = "${s} "
            i += 1
        }
        a[k] = s
        k += 1
    }
    return a
}
let D1 = mkD1()
let D2 = mkD2()
let SP = mkSp()

// ---- 现件（逐字节抄自 src/log/log.cj:165-202 / :255-271）----
func padTo(sb: StringBuilder, v: Int64, width: Int64): Unit {
    let s = v.toString()
    var i = Int64(s.size)
    while (i < width) {
        sb.append("0")
        i += 1
    }
    sb.append(s)
}

func tsPadTo(dt: DateTime): String {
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
        let a = if (neg) {
            -offMs
        } else {
            offMs
        }
        sb.append(if (neg) {
            "-"
        } else {
            "+"
        })
        padTo(sb, a / 3600000, 2)
        sb.append(":")
        padTo(sb, (a % 3600000) / 60000, 2)
    }
    return sb.toString()
}

// ---- 候选：零装箱版（输出必须与上面逐字节相同）----
func padTab(sb: StringBuilder, v: Int64, width: Int64): Unit {
    var digits: Int64 = 1
    var t = v
    while (t >= 10) {
        t = t / 10
        digits += 1
    }
    if (digits > width) {
        // 现件此时不补零、直接输出全长数字
        sb.append(v.toString())
        return
    }
    var zeros = width - digits
    while (zeros >= 2) {
        sb.append(D2[0])
        zeros -= 2
    }
    if (zeros == 1) {
        sb.append(D1[0])
    }
    var rem = v
    var d = digits
    while (d > 1) {
        var p: Int64 = 1
        var k: Int64 = 0
        while (k < d - 2) {
            p *= 10
            k += 1
        }
        sb.append(D2[rem / p])
        rem = rem % p
        d -= 2
    }
    if (d == 1) {
        sb.append(D1[rem])
    }
}

func tsTab(dt: DateTime): String {
    let sb = StringBuilder()
    padTab(sb, dt.year, 4)
    sb.append("-")
    padTab(sb, dt.monthValue, 2)
    sb.append("-")
    padTab(sb, dt.dayOfMonth, 2)
    sb.append("T")
    padTab(sb, dt.hour, 2)
    sb.append(":")
    padTab(sb, dt.minute, 2)
    sb.append(":")
    padTab(sb, dt.second, 2)
    sb.append(".")
    padTab(sb, dt.nanosecond, 9)
    let offMs = dt.zoneOffset.toMilliseconds()
    if (offMs == 0) {
        sb.append("Z")
    } else {
        let neg = offMs < 0
        let a = if (neg) {
            -offMs
        } else {
            offMs
        }
        sb.append(if (neg) {
            "-"
        } else {
            "+"
        })
        padTab(sb, a / 3600000, 2)
        sb.append(":")
        padTab(sb, (a % 3600000) / 60000, 2)
    }
    return sb.toString()
}

func appendColorMsgCur(sb: StringBuilder, msg: String): Unit {
    let bytes = msg.toArray()
    var end = bytes.size
    if (end > 0 && bytes[end - 1] == 0x0a) {
        end -= 1
    }
    let body = String.fromUtf8(bytes[0..end])
    sb.append(" ")
    sb.append(body)
    var n = Int64(body.toRuneArray().size)
    while (n < WIDTH) {
        sb.append(" ")
        n += 1
    }
    sb.append(" ")
}

func appendColorMsg1p(sb: StringBuilder, msg: String): Unit {
    let bytes = msg.toArray()
    var end = bytes.size
    if (end > 0 && bytes[end - 1] == 0x0a) {
        end -= 1
    }
    var runes: Int64 = 0
    var i = 0
    while (i < end) {
        let c = Int32(UInt8(bytes[i]))
        if ((c & 0xC0) != 0x80) {
            runes += 1
        }
        i += 1
    }
    sb.append(" ")
    sb.append(String.fromUtf8(bytes[0..end]))
    let short = if (runes >= WIDTH) { 0 } else { WIDTH - Int64(runes) }
    sb.append(SP[short])
    sb.append(" ")
}

func padInt(sb: StringBuilder, v: Int64, width: Int64): Unit {
    var digits: Int64 = 1
    var t = v
    while (t >= 10) {
        t = t / 10
        digits += 1
    }
    var z = width - digits
    while (z > 0) {
        sb.append("0")
        z -= 1
    }
    sb.append(v)
}

func tsInt(dt: DateTime): String {
    let sb = StringBuilder()
    padInt(sb, dt.year, 4)
    sb.append("-")
    padInt(sb, dt.monthValue, 2)
    sb.append("-")
    padInt(sb, dt.dayOfMonth, 2)
    sb.append("T")
    padInt(sb, dt.hour, 2)
    sb.append(":")
    padInt(sb, dt.minute, 2)
    sb.append(":")
    padInt(sb, dt.second, 2)
    sb.append(".")
    padInt(sb, dt.nanosecond, 9)
    let offMs = dt.zoneOffset.toMilliseconds()
    if (offMs == 0) {
        sb.append("Z")
    } else {
        let neg = offMs < 0
        let a = if (neg) {
            -offMs
        } else {
            offMs
        }
        sb.append(if (neg) {
            "-"
        } else {
            "+"
        })
        padInt(sb, a / 3600000, 2)
        sb.append(":")
        padInt(sb, (a % 3600000) / 60000, 2)
    }
    return sb.toString()
}

// ---- 整行（非着色臂要真的走 needsQuoting，故消息含空格）----
func needsQuoting(text: String): Bool {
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

func linePlain(dt: DateTime, msg: String): String {
    let sb = StringBuilder()
    sb.append("time=\"")
    sb.append(tsPadTo(dt))
    sb.append("\" level=")
    sb.append("info")
    sb.append(" msg=")
    if (!needsQuoting(msg)) {
        sb.append(msg)
    } else {
        sb.append("\"${msg}\"")   // 粗替身：只为让 needsQuoting 分支有活干，不参与判读
    }
    return sb.toString()
}

func lineColor2(dt: DateTime, msg: String, tsMode: Int64, msgMode: Int64): String {
    let sb = StringBuilder()
    sb.append("\u{1b}[36mINFO\u{1b}[0m[")
    if (tsMode == 0) {
        sb.append(tsPadTo(dt))
    } else if (tsMode == 1) {
        sb.append(tsTab(dt))
    } else {
        sb.append(tsInt(dt))
    }
    sb.append("]")
    if (msgMode == 0) {
        appendColorMsgCur(sb, msg)
    } else {
        appendColorMsg1p(sb, msg)
    }
    return sb.toString()
}

var sink: Int64 = 0

func benchNow(times: Int64): Unit {
    var i: Int64 = 0
    while (i < times) {
        let dt = DateTime.now()
        sink += dt.year
        i += 1
    }
}

func benchTs(dt: DateTime, mode: Int64, times: Int64): Unit {
    var i: Int64 = 0
    while (i < times) {
        let s = if (mode == 0) {
            tsPadTo(dt)
        } else if (mode == 1) {
            tsTab(dt)
        } else {
            tsInt(dt)
        }
        sink += s.size
        i += 1
    }
}

func benchColor(msg: String, tsMode: Int64, msgMode: Int64, times: Int64): Unit {
    let dt = DateTime.now()
    var i: Int64 = 0
    while (i < times) {
        let s = lineColor2(dt, msg, tsMode, msgMode)
        sink += s.size
        i += 1
    }
}

func benchPlain(msg: String, times: Int64): Unit {
    let dt = DateTime.now()
    var i: Int64 = 0
    while (i < times) {
        sink += linePlain(dt, msg).size
        i += 1
    }
}

func benchWrite(line: String, doFlush: Bool, times: Int64): Unit {
    var i: Int64 = 0
    while (i < times) {
        Console.stdOut.writeln(line)
        if (doFlush) {
            Console.stdOut.flush()
        }
        i += 1
    }
    if (!doFlush) {
        Console.stdOut.flush()
    }
}

// 等价性：不等即计坏样本
func eqCheck(): Int64 {
    var bad: Int64 = 0
    let vals = [0, 1, 7, 9, 10, 42, 99, 100, 123, 999, 1000, 2026, 99999, 1000000, 999999999, 123456789]
    let widths = [2, 4, 9]
    for (w in widths) {
        for (v in vals) {
            let a = StringBuilder()
            let b = StringBuilder()
            padTo(a, Int64(v), Int64(w))
            padTab(b, Int64(v), Int64(w))
            if (a.toString() != b.toString()) {
                bad += 1
                println("  MISMATCH padTab w=${w} v=${v}: '${a.toString()}' vs '${b.toString()}'")
            }
            let c = StringBuilder()
            padInt(c, Int64(v), Int64(w))
            if (a.toString() != c.toString()) {
                bad += 1
                println("  MISMATCH padInt w=${w} v=${v}: '${a.toString()}' vs '${c.toString()}'")
            }
        }
    }
    let msgs = ["", "plain ascii", "中文混排 message", "trailing newline\n", "xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx",
        "很长的中文消息用于把四十四列的补位区间都覆盖到所以肯定超过四十四码点"]
    for (m in msgs) {
        let a = StringBuilder()
        let b = StringBuilder()
        appendColorMsgCur(a, m)
        appendColorMsg1p(b, m)
        if (a.toString() != b.toString()) {
            bad += 1
            println("  MISMATCH msg='${m[0..16]}' cur=${a.toString().size} 1p=${b.toString().size}")
        }
    }
    let dt = DateTime.now()
    if (tsPadTo(dt) != tsTab(dt)) {
        bad += 1
        println("  MISMATCH ts 现场：'${tsPadTo(dt)}' vs '${tsTab(dt)}'")
    }
    return bad
}

func nowNs(): Int64 {
    return DateTime.now().toUnixTimeStamp().toNanoseconds()
}

func runArm(name: String, times: Int64): Int64 {
    let dt = DateTime.now()
    let msg = "time=\"2026-12-18T12:00:00.000000000Z\" level=info msg=direct connection to 1.1.1.1:443"
    let line = lineColor2(dt, msg, 0, 0)
    let t0 = nowNs()
    match (name) {
        case "now" => benchNow(times)
        case "padto" => benchTs(dt, 0, times)
        case "tab" => benchTs(dt, 1, times)
        case "tabint" => benchTs(dt, 2, times)
        case "colorcur" => benchColor(msg, 0, 0, times)
        case "color1p" => benchColor(msg, 0, 1, times)
        case "colorint" => benchColor(msg, 2, 0, times)
        case "colorboth" => benchColor(msg, 2, 1, times)
        case "plain" => benchPlain(msg, times)
        case "flush" => benchWrite(line, true, times)
        case "noflush" => benchWrite(line, false, times)
        case _ => println("unknown arm ${name}")
    }
    return (nowNs() - t0) / times
}

main(args: Array<String>) {
    let bad = eqCheck()
    println("eqcheck mismatches=${bad} SINK=")
    if (bad != 0) {
        println("SINK=INVALID")
        return 1
    }
    let arms = ["now", "padto", "tab", "tabint", "colorcur", "color1p", "colorint", "colorboth", "plain", "flush", "noflush"]
    if (args.size >= 1) {
        let only = args[0]
        let nsop = runArm(only, N)
        println("single arm=${only} nsop=${nsop} SINK=${sink}")
        return 0
    }
    var r: Int64 = 0
    while (r < REPS) {
        var parts: String = ""
        for (a in arms) {
            let nsop = runArm(a, N)
            parts = "${parts} ${a}=${nsop}"
        }
        println("round=${r}${parts}")
        r += 1
    }
    println("SINK=${sink}")
    return 0
}
