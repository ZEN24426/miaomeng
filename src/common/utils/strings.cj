package mihomo.common.utils

import std.collection.ArrayList

public func Reverse(s: String): String {
    let a = s.toRuneArray()
    let out = Array<Rune>(a.size, repeat: r' ')
    for (i in 0..a.size) {
        out[i] = a[a.size - 1 - i]
    }
    return String(out)
}

public func ToLower(s: String): String {
    let a = s.toRuneArray()
    let out = Array<Rune>(a.size, repeat: r' ')
    for (i in 0..a.size) {
        var c = a[i]
        if (c >= r'A' && c <= r'Z') {
            c = Rune(UInt32(c) + 32)
        }
        out[i] = c
    }
    return String(out)
}

public func EqualsFold(a: String, b: String): Bool {
    return ToLower(a) == ToLower(b)
}

public func ToUpper(s: String): String {
    let a = s.toRuneArray()
    let out = Array<Rune>(a.size, repeat: r' ')
    for (i in 0..a.size) {
        var c = a[i]
        if (c >= r'a' && c <= r'z') {
            c = Rune(UInt32(c) - 32)
        }
        out[i] = c
    }
    return String(out)
}

// TrimSpace 对齐 Go strings.TrimSpace：去除首尾 ASCII 空白。
public func TrimSpace(s: String): String {
    let a = s.toRuneArray()
    var start: Int64 = 0
    var end: Int64 = a.size
    while (start < end && isSpaceRune(a[start])) {
        start += 1
    }
    while (end > start && isSpaceRune(a[end - 1])) {
        end -= 1
    }
    if (start == 0 && end == a.size) {
        return s
    }
    let lo = start // 闭包捕获中转（不可捕获 var）
    let hi = end
    return String(Array<Rune>(hi - lo, { i => a[lo + i] }))
}

private func isSpaceRune(c: Rune): Bool {
    return c == Rune(32) || (c >= Rune(9) && c <= Rune(13)) // space, \t \n \v \f \r
}

// 返回 UTF-8 首字节对应的多字节序列长度；非法首字节返回 0。
// 采用 Unicode 标准的严格验证：排除 overlong（C0/C1/E0+80..9F/F0+80..9F）、
// 代理区（ED+A0..BF）、超 U+10FFFF（F4+90..BF）。
private func utf8SeqLen(b: Byte): Int64 {
    if (b >= 0xC2 && b <= 0xDF) {
        return 2
    }
    if (b >= 0xE0 && b <= 0xEF) {
        return 3
    }
    if (b >= 0xF0 && b <= 0xF4) {
        return 4
    }
    return 0
}

private func utf8SecondByteOk(b: Byte, c: Byte): Bool {
    // c 为第二字节，需满足首字节特定的额外约束
    if (b == 0xE0) {
        return c >= 0xA0 && c <= 0xBF
    }
    if (b == 0xED) {
        return c >= 0x80 && c <= 0x9F
    }
    if (b == 0xF0) {
        return c >= 0xA0 && c <= 0xBF
    }
    if (b == 0xF4) {
        return c >= 0x80 && c <= 0x8F
    }
    return c >= 0x80 && c <= 0xBF
}

// 容错式 UTF-8 解码：非法序列逐字节替换为 U+FFFD，
// 对齐 Go string([]byte) 的"永不失败"语义，供订阅解析等脏字节场景使用。
public func SafeFromUtf8(buf: Array<Byte>): String {
    let out = ArrayList<Byte>(buf.size)
    let n = buf.size
    var i: Int64 = 0
    while (i < n) {
        let b = buf[i]
        if (b < 0x80) {
            out.add(b)
            i += 1
            continue
        }
        let seqLen = utf8SeqLen(b)
        var valid = seqLen > 0 && (i + seqLen) <= n
        if (valid) {
            if (!utf8SecondByteOk(b, buf[i + 1])) {
                valid = false
            }
        }
        if (valid) {
            for (j in 2..seqLen) {
                let c = buf[i + j]
                if (c < 0x80 || c >= 0xC0) {
                    valid = false
                    break
                }
            }
        }
        if (valid) {
            for (j in 0..seqLen) {
                out.add(buf[i + j])
            }
            i += seqLen
        } else {
            // U+FFFD
            out.add(0xEF)
            out.add(0xBF)
            out.add(0xBD)
            i += 1
        }
    }
    return String.fromUtf8(out.toArray())
}
