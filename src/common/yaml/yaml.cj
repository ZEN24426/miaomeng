package mihomo.common.yaml

import std.collection.{ArrayList, HashMap}
import mihomo.common.json.{JsonNull, ParseFloatText}
import mihomo.common.utils.{NewAnyMap, AnyMapSet, AnyMapContains, AnyMapPairs, IsAnyMap}

public func Unmarshal(text: String): Any {
    return YParser(text).parse()
}

// 保序解析：所有映射产出 OrderedMap<String, Any>（其余行为与 Unmarshal 一致）。
// nameserver-policy 等有序优先级表依赖此模式（上游 go.yaml.in/yaml/v3 解码到
// *orderedmap.OrderedMap / yaml.MapSlice 的对应用法）。
public func UnmarshalOrdered(text: String): Any {
    return YParser(text, ordered: true).parse()
}

public func UnmarshalMap(text: String): HashMap<String, Any> {
    let v = YParser(text).parse()
    if (v is HashMap<String, Any>) {
        return (v as HashMap<String, Any>).getOrThrow()
    }
    throw IllegalArgumentException("yaml: expected mapping at document root")
}

public func Marshal(v: Any): String {
    if (v is HashMap<String, Any>) {
        let m = (v as HashMap<String, Any>).getOrThrow()
        if (m.size == 0) {
            return "{}\n"
        }
        let sb = StringBuilder()
        marshalMap(m, 0, sb)
        return sb.toString()
    }
    if (v is ArrayList<Any>) {
        let a = (v as ArrayList<Any>).getOrThrow()
        if (a.size == 0) {
            return "[]\n"
        }
        let sb = StringBuilder()
        marshalSeq(a, 0, sb)
        return sb.toString()
    }
    return scalarText(v) + "\n"
}

class YLine {
    let raw: String
    let indent: Int64
    let content: String
    let blank: Bool
    let no: Int64

    init(raw: String, indent: Int64, content: String, blank: Bool, no: Int64) {
        this.raw = raw
        this.indent = indent
        this.content = content
        this.blank = blank
        this.no = no
    }
}

class YParser {
    let lines: ArrayList<YLine> = ArrayList<YLine>()
    var pos: Int64 = 0
    let anchors: HashMap<String, Any> = HashMap<String, Any>()
    let ordered: Bool

    public init(text: String, ordered!: Bool = false) {
        this.ordered = ordered
        var parts = text.split("\n")
        if (parts.size > 0 && text.endsWith("\n") && parts[parts.size - 1] == "") {
            parts = parts[0..(parts.size - 1)]
        }
        var no: Int64 = 1
        var idx: Int64 = 0
        while (idx < parts.size) {
            var raw = stripCR(parts[idx])
            idx += 1
            // 多行 flow：行内引号外 [ { 未闭合时，向后吸收续行（跳过空行与整行注释），
            // 以空格拼接直至括号平衡（YAML flow 序列/映射允许跨行书写）。
            var bal = flowBalance(raw)
            var consumed: Int64 = 0
            while (bal > 0 && idx < parts.size) {
                let nxtRaw = stripCR(parts[idx])
                idx += 1
                consumed += 1
                if (isBlankStr(nxtRaw)) {
                    continue
                }
                // 注意：cjc 1.0.6 内置 String.trimStart() 实测为空操作，须用 trimW
                let nxtTrimmed = trimW(nxtRaw)
                if (nxtTrimmed.startsWith("#")) {
                    continue
                }
                raw = raw + " " + nxtTrimmed
                bal = flowBalance(raw)
            }
            let blank = isBlankStr(raw)
            let indent = countIndent(raw)
            let content = if (blank) {
                ""
            } else {
                let b = raw.toArray()
                if (b[indent] == 0x09) {
                    throw IllegalArgumentException("yaml: tab character in indentation at line ${no}")
                }
                String.fromUtf8(b[indent..b.size])
            }
            lines.add(YLine(raw, indent, content, blank, no))
            no += 1 + consumed
        }
    }

    private func stripCR(s: String): String {
        if (s.endsWith("\r")) {
            let b = s.toArray()
            return String.fromUtf8(b[0..(b.size - 1)])
        }
        return s
    }

    // 统计引号外未闭合的 flow 括号数量（[ { 计 +1，] } 计 -1）；
    // 单引号内 '' 为转义，双引号内 \ 为转义。
    private func flowBalance(s: String): Int64 {
        var depth: Int64 = 0
        let b = s.toArray()
        let n = b.size
        var i: Int64 = 0
        var inS = false
        var inD = false
        while (i < n) {
            let c = b[i]
            if (inS) {
                if (c == 0x27) {
                    if (i + 1 < n && b[i + 1] == 0x27) {
                        i += 2
                        continue
                    }
                    inS = false
                }
                i += 1
                continue
            }
            if (inD) {
                if (c == 0x5c) {
                    i += 2
                    continue
                }
                if (c == 0x22) {
                    inD = false
                }
                i += 1
                continue
            }
            if (c == 0x27) {
                inS = true
                i += 1
                continue
            }
            if (c == 0x22) {
                inD = true
                i += 1
                continue
            }
            if (c == 0x5b || c == 0x7b) {
                depth += 1
            } else if (c == 0x5d || c == 0x7d) {
                depth -= 1
            }
            i += 1
        }
        return depth
    }

    public func parse(): Any {
        skipEmpty()
        if (pos >= lines.size) {
            return JsonNull()
        }
        let first = lines[pos]
        if (first.content == "---") {
            pos += 1
        }
        if (pos >= lines.size) {
            return JsonNull()
        }
        return parseNode(0)
    }

    private func skipEmpty(): Unit {
        while (pos < lines.size) {
            let ln = lines[pos]
            if (ln.content == "...") {
                pos = lines.size
                return
            }
            if (ln.blank || ln.content.startsWith("#")) {
                pos += 1
                continue
            }
            return
        }
    }

    private func parseNode(minIndent: Int64): Any {
        skipEmpty()
        if (pos >= lines.size) {
            return JsonNull()
        }
        let ln = lines[pos]
        if (ln.indent < minIndent) {
            return JsonNull()
        }
        if (isSeqEntry(ln.content)) {
            return parseSeq(ln.indent)
        }
        if (findKeyColon(ln.content).isSome()) {
            return parseMap(ln.indent)
        }
        pos += 1
        return parseFlowOrScalar(ln.content)
    }

    private func parseBlockAfterKey(keyIndent: Int64): Any {
        skipEmpty()
        if (pos >= lines.size) {
            return JsonNull()
        }
        let ln = lines[pos]
        if (ln.indent > keyIndent) {
            return parseNode(ln.indent)
        }
        if (ln.indent == keyIndent && isSeqEntry(ln.content)) {
            return parseSeq(ln.indent)
        }
        return JsonNull()
    }

    private func parseSeq(indent: Int64): ArrayList<Any> {
        let arr = ArrayList<Any>()
        while (true) {
            skipEmpty()
            if (pos >= lines.size) {
                break
            }
            let ln = lines[pos]
            if (ln.indent != indent || !isSeqEntry(ln.content)) {
                break
            }
            pos += 1
            processSeqEntry(ln.content, indent, arr)
        }
        return arr
    }

    private func parseSeqFrom(firstCol: Int64, firstContent: String): ArrayList<Any> {
        let arr = ArrayList<Any>()
        processSeqEntry(firstContent, firstCol, arr)
        while (true) {
            skipEmpty()
            if (pos >= lines.size) {
                break
            }
            let ln = lines[pos]
            if (ln.indent != firstCol || !isSeqEntry(ln.content)) {
                break
            }
            pos += 1
            processSeqEntry(ln.content, firstCol, arr)
        }
        return arr
    }

    private func processSeqEntry(content: String, indent: Int64, arr: ArrayList<Any>): Unit {
        let after = subRuneStr(content, 1, content.size)
        let trimmedAfter = trimW(after)
        if (trimmedAfter == "" || trimmedAfter.startsWith("#")) {
            skipEmpty()
            if (pos < lines.size && lines[pos].indent > indent) {
                arr.add(parseNode(lines[pos].indent))
            } else {
                arr.add(JsonNull())
            }
            return
        }
        if (trimmedAfter.startsWith("|") || trimmedAfter.startsWith(">")) {
            arr.add(parseBlockScalar(trimmedAfter, indent))
            return
        }
        let restCol = indent + 1 + countLeadWs(after)
        if (findKeyColon(trimmedAfter).isSome()) {
            arr.add(parseMapFrom(restCol, trimmedAfter))
            return
        }
        if (isSeqEntry(trimmedAfter)) {
            arr.add(parseSeqFrom(restCol, trimmedAfter))
            return
        }
        arr.add(parseFlowOrScalar(trimmedAfter))
    }

    private func parseMap(indent: Int64): Any {
        let firstContent = lines[pos].content
        pos += 1
        return parseMapFrom(indent, firstContent)
    }

    private func parseMapFrom(firstCol: Int64, firstContent: String): Any {
        let entries = NewAnyMap(ordered)
        let merges = ArrayList<Any>()
        processKeyVal(firstContent, firstCol, entries, merges)
        while (true) {
            skipEmpty()
            if (pos >= lines.size) {
                break
            }
            let ln = lines[pos]
            if (ln.indent != firstCol) {
                break
            }
            if (isSeqEntry(ln.content)) {
                break
            }
            if (findKeyColon(ln.content).isNone()) {
                break
            }
            pos += 1
            processKeyVal(ln.content, firstCol, entries, merges)
        }
        applyMerges(entries, merges)
        return entries
    }

    private func processKeyVal(content: String, keyIndent: Int64, entries: Any, merges: ArrayList<Any>): Unit {
        let colonOpt = findKeyColon(content)
        if (colonOpt.isNone()) {
            throw IllegalArgumentException("yaml: bad mapping entry at line ${lines[pos - 1].no}: ${content}")
        }
        let ci = colonOpt.getOrThrow()
        let keyPart = trimW(subRuneStr(content, 0, ci))
        let key = parseKeyText(keyPart)
        let rest = trimW(subRuneStr(content, ci + 1, content.size))
        var anchorName = ""
        var rr = rest
        if (rr.startsWith("&")) {
            let sp = firstSpaceIdx(rr)
            if (sp.isNone()) {
                anchorName = subRuneStr(rr, 1, rr.size)
                rr = ""
            } else {
                anchorName = subRuneStr(rr, 1, sp.getOrThrow())
                rr = trimW(subRuneStr(rr, sp.getOrThrow(), rr.size))
            }
        }
        var v: Any
        if (rr.startsWith("*")) {
            v = lookupAnchor(anchors, trimW(subRuneStr(rr, 1, rr.size)))
        } else if (rr.startsWith("|") || rr.startsWith(">")) {
            v = parseBlockScalar(rr, keyIndent)
        } else if (rr == "" || rr.startsWith("#")) {
            v = parseBlockAfterKey(keyIndent)
        } else {
            v = parseFlowOrScalar(rr)
        }
        if (anchorName != "") {
            anchors.add(anchorName, v)
        }
        if (key == "<<") {
            merges.add(v)
        } else {
            AnyMapSet(entries, key, v)
        }
    }

    private func parseBlockScalar(header: String, keyIndent: Int64): String {
        let h = header.toRuneArray()
        let style = h[0]
        var chomp: Int64 = 0
        var explicit: Int64 = 0
        var i: Int64 = 1
        while (i < h.size) {
            let c = h[i]
            if (c == r'-') {
                chomp = -1
            } else if (c == r'+') {
                chomp = 1
            } else if (c >= r'1' && c <= r'9') {
                explicit = Int64(UInt32(c) - UInt32(r'0'))
            } else {
                break
            }
            i += 1
        }
        var blockIndent: Int64 = -1
        if (explicit > 0) {
            blockIndent = keyIndent + explicit
        }
        var end = pos
        while (end < lines.size) {
            let ln = lines[end]
            if (ln.blank) {
                end += 1
                continue
            }
            if (blockIndent < 0) {
                if (ln.indent <= keyIndent) {
                    break
                }
                blockIndent = ln.indent
            }
            if (ln.indent < blockIndent) {
                break
            }
            end += 1
        }
        let bodyLines = ArrayList<String>()
        var lastNonBlank: Int64 = -1
        var j = pos
        while (j < end) {
            let ln = lines[j]
            let text = stripToIndent(ln.raw, blockIndent)
            bodyLines.add(text)
            if (text != "") {
                lastNonBlank = j - pos
            }
            j += 1
        }
        let trailing = end - pos - (lastNonBlank + 1)
        pos = end
        if (lastNonBlank < 0) {
            if (chomp == 1) {
                return repeatN("\n", trailing)
            }
            return ""
        }
        let body = if (style == r'|') {
            literalJoin(bodyLines, lastNonBlank)
        } else {
            foldLines(bodyLines, lastNonBlank)
        }
        if (chomp == -1) {
            return body
        }
        if (chomp == 1) {
            return body + repeatN("\n", trailing + 1)
        }
        return body + "\n"
    }

    private func parseFlowOrScalar(s: String): Any {
        if (s.startsWith("&")) {
            let sp = firstSpaceIdx(s)
            var name = ""
            var rest = ""
            if (sp.isNone()) {
                name = subRuneStr(s, 1, s.size)
            } else {
                name = subRuneStr(s, 1, sp.getOrThrow())
                rest = trimW(subRuneStr(s, sp.getOrThrow(), s.size))
            }
            var v: Any = JsonNull()
            if (rest != "") {
                v = parseFlowOrScalar(rest)
            }
            anchors.add(name, v)
            return v
        }
        if (s.startsWith("*")) {
            return lookupAnchor(anchors, trimW(subRuneStr(s, 1, s.size)))
        }
        if (s.startsWith("[") || s.startsWith("{")) {
            return FlowParser(s, anchors, ordered: ordered).parseRoot()
        }
        if (s.startsWith("\"") || s.startsWith("'")) {
            let (v, _) = scanQuoted(s.toRuneArray(), 0)
            return v
        }
        return resolveScalar(stripPlainComment(s))
    }
}

class FlowParser {
    let r: Array<Rune>
    var i: Int64 = 0
    let anchors: HashMap<String, Any>
    let ordered: Bool

    init(text: String, anchors: HashMap<String, Any>, ordered!: Bool = false) {
        r = text.toRuneArray()
        this.anchors = anchors
        this.ordered = ordered
    }

    public func parseRoot(): Any {
        skipWs()
        let v = parseValue()
        skipWs()
        if (i < r.size && r[i] != r'#') {
            throw IllegalArgumentException("yaml: trailing characters in flow node")
        }
        return v
    }

    private func skipWs(): Unit {
        while (i < r.size && (r[i] == r' ' || r[i] == r'\t')) {
            i += 1
        }
    }

    private func parseValue(): Any {
        skipWs()
        if (i >= r.size) {
            return JsonNull()
        }
        let c = r[i]
        if (c == r'[') {
            return parseSeq()
        }
        if (c == r'{') {
            return parseMap()
        }
        if (c == r'"') {
            let (v, n) = scanQuoted(r, i)
            i = n
            return v
        }
        if (c == r'\'') {
            let (v, n) = scanQuoted(r, i)
            i = n
            return v
        }
        if (c == r'*') {
            i += 1
            return lookupAnchor(anchors, readPlainWord())
        }
        if (c == r'&') {
            i += 1
            let name = readPlainWord()
            skipWs()
            let v = parseValue()
            anchors.add(name, v)
            return v
        }
        return resolveScalar(readPlain())
    }

    private func parseSeq(): ArrayList<Any> {
        i += 1
        let arr = ArrayList<Any>()
        skipWs()
        if (i < r.size && r[i] == r']') {
            i += 1
            return arr
        }
        while (true) {
            skipWs()
            if (i >= r.size) {
                throw IllegalArgumentException("yaml: unterminated flow sequence")
            }
            arr.add(parseValue())
            skipWs()
            if (i >= r.size) {
                throw IllegalArgumentException("yaml: unterminated flow sequence")
            }
            if (r[i] == r',') {
                i += 1
                skipWs()
                if (i < r.size && r[i] == r']') {
                    i += 1
                    break
                }
                continue
            }
            if (r[i] == r']') {
                i += 1
                break
            }
            throw IllegalArgumentException("yaml: bad flow sequence at offset ${i}")
        }
        return arr
    }

    private func parseMap(): Any {
        i += 1
        let m = NewAnyMap(ordered)
        skipWs()
        if (i < r.size && r[i] == r'}') {
            i += 1
            return m
        }
        while (true) {
            skipWs()
            if (i >= r.size) {
                throw IllegalArgumentException("yaml: unterminated flow mapping")
            }
            var key = ""
            if (r[i] == r'"' || r[i] == r'\'') {
                let (k, n) = scanQuoted(r, i)
                key = k
                i = n
            } else {
                key = trimW(readPlainKey())
            }
            skipWs()
            var v: Any = JsonNull()
            if (i < r.size && r[i] == r':') {
                i += 1
                skipWs()
                if (i < r.size && r[i] != r',' && r[i] != r'}') {
                    v = parseValue()
                }
            }
            AnyMapSet(m, key, v)
            skipWs()
            if (i >= r.size) {
                throw IllegalArgumentException("yaml: unterminated flow mapping")
            }
            if (r[i] == r',') {
                i += 1
                skipWs()
                if (i < r.size && r[i] == r'}') {
                    i += 1
                    break
                }
                continue
            }
            if (r[i] == r'}') {
                i += 1
                break
            }
            throw IllegalArgumentException("yaml: bad flow mapping at offset ${i}")
        }
        return m
    }

    private func readPlain(): String {
        let start = i
        while (i < r.size) {
            let c = r[i]
            if (c == r',' || c == r']' || c == r'}') {
                break
            }
            if (c == r'#' && i > start && (r[i - 1] == r' ' || r[i - 1] == r'\t')) {
                break
            }
            i += 1
        }
        return trimW(String(r[start..i]))
    }

    private func readPlainKey(): String {
        let start = i
        while (i < r.size) {
            let c = r[i]
            if (c == r':' || c == r',' || c == r'}' || c == r']') {
                break
            }
            i += 1
        }
        return String(r[start..i])
    }

    private func readPlainWord(): String {
        let start = i
        while (i < r.size) {
            let c = r[i]
            if (c == r' ' || c == r'\t' || c == r',' || c == r']' || c == r'}') {
                break
            }
            i += 1
        }
        return String(r[start..i])
    }
}

private func isSeqEntry(content: String): Bool {
    if (content == "-") {
        return true
    }
    if (content.startsWith("- ")) {
        return true
    }
    if (content.startsWith("-\t")) {
        return true
    }
    return false
}

private func findKeyColon(content: String): Option<Int64> {
    let r = content.toRuneArray()
    if (r.size == 0) {
        return None
    }
    if (r[0] == r'[' || r[0] == r'{') {
        return None
    }
    var i: Int64 = 0
    var inQ = false
    var q: Rune = r' '
    while (i < r.size) {
        let c = r[i]
        if (inQ) {
            if (q == r'\'') {
                if (c == r'\'') {
                    if (i + 1 < r.size && r[i + 1] == r'\'') {
                        i += 2
                        continue
                    }
                    inQ = false
                }
            } else {
                if (c == r'\\') {
                    i += 2
                    continue
                }
                if (c == r'"') {
                    inQ = false
                }
            }
        } else {
            if (c == r'"' || c == r'\'') {
                inQ = true
                q = c
            } else if (c == r'[' || c == r'{') {
                return None
            } else if (c == r':') {
                if (i + 1 >= r.size || r[i + 1] == r' ' || r[i + 1] == r'\t') {
                    return Some(i)
                }
            } else if (c == r'#' && i > 0 && (r[i - 1] == r' ' || r[i - 1] == r'\t')) {
                return None
            }
        }
        i += 1
    }
    return None
}

private func parseKeyText(keyPart: String): String {
    if (keyPart.startsWith("\"") || keyPart.startsWith("'")) {
        let (s, _) = scanQuoted(keyPart.toRuneArray(), 0)
        return s
    }
    return keyPart
}

private func lookupAnchor(anchors: HashMap<String, Any>, name: String): Any {
    if (!anchors.contains(name)) {
        throw IllegalArgumentException("yaml: unknown anchor '${name}'")
    }
    return (anchors.get(name)).getOrThrow()
}

private func applyMerges(entries: Any, merges: ArrayList<Any>): Unit {
    for (src in merges) {
        applyOneMerge(entries, src)
    }
}

private func applyOneMerge(entries: Any, src: Any): Unit {
    // 合并源与目标均可为 HashMap 或 OrderedMap；仅目标未含的键生效（YAML merge 语义）
    if (IsAnyMap(src)) {
        for ((k, v) in AnyMapPairs(src)) {
            if (!AnyMapContains(entries, k)) {
                AnyMapSet(entries, k, v)
            }
        }
        return
    }
    if (src is ArrayList<Any>) {
        let a = (src as ArrayList<Any>).getOrThrow()
        for (e in a) {
            applyOneMerge(entries, e)
        }
        return
    }
    throw IllegalArgumentException("yaml: merge key requires a mapping or list of mappings")
}

private func scanQuoted(r: Array<Rune>, start: Int64): (String, Int64) {
    if (r[start] == r'\'') {
        return scanSQ(r, start)
    }
    return scanDQ(r, start)
}

private func scanSQ(r: Array<Rune>, start: Int64): (String, Int64) {
    let out = ArrayList<Rune>()
    var i: Int64 = start + 1
    while (i < r.size) {
        if (r[i] == r'\'') {
            if (i + 1 < r.size && r[i + 1] == r'\'') {
                out.add(r'\'')
                i += 2
                continue
            }
            return (String(out.toArray()), i + 1)
        }
        out.add(r[i])
        i += 1
    }
    throw IllegalArgumentException("yaml: unterminated single-quoted scalar")
}

private func scanDQ(r: Array<Rune>, start: Int64): (String, Int64) {
    let out = ArrayList<Rune>()
    var i: Int64 = start + 1
    while (i < r.size) {
        let c = r[i]
        if (c == r'"') {
            return (String(out.toArray()), i + 1)
        }
        if (c != r'\\') {
            out.add(c)
            i += 1
            continue
        }
        i += 1
        if (i >= r.size) {
            break
        }
        let e = r[i]
        if (e == r'n') {
            out.add(r'\n')
        } else if (e == r't') {
            out.add(r'\t')
        } else if (e == r'r') {
            out.add(r'\r')
        } else if (e == r'"') {
            out.add(r'"')
        } else if (e == r'\\') {
            out.add(r'\\')
        } else if (e == r'a') {
            out.add(Rune(7))
        } else if (e == r'b') {
            out.add(Rune(8))
        } else if (e == r'f') {
            out.add(Rune(12))
        } else if (e == r'v') {
            out.add(Rune(11))
        } else if (e == r'e') {
            out.add(Rune(27))
        } else if (e == r'0') {
            out.add(Rune(0))
        } else if (e == r'x' || e == r'u' || e == r'U') {
            let n = if (e == r'x') {
                2
            } else if (e == r'u') {
                4
            } else {
                8
            }
            var code: UInt32 = 0
            var d: Int64 = 0
            while (d < n) {
                if (i + 1 >= r.size) {
                    throw IllegalArgumentException("yaml: bad escape in double-quoted scalar")
                }
                i += 1
                let hv = digitValBase(r[i], 16)
                if (hv < 0) {
                    throw IllegalArgumentException("yaml: bad escape in double-quoted scalar")
                }
                code = code * 16 + UInt32(hv)
                d += 1
            }
            if (code >= 0xD800 && code <= 0xDFFF) {
                if (code <= 0xDBFF && i + 6 < r.size && r[i + 1] == r'\\' && r[i + 2] == r'u') {
                    var code2: UInt32 = 0
                    var d2: Int64 = 0
                    while (d2 < 4) {
                        let hv = digitValBase(r[i + 3 + d2], 16)
                        if (hv < 0) {
                            throw IllegalArgumentException("yaml: bad surrogate escape")
                        }
                        code2 = code2 * 16 + UInt32(hv)
                        d2 += 1
                    }
                    i += 6
                    let cp = 0x10000 + ((code - 0xD800) * 0x400) + (code2 - 0xDC00)
                    out.add(Rune(cp))
                } else {
                    out.add(Rune(0xFFFD))
                }
            } else {
                out.add(Rune(code))
            }
        } else {
            out.add(e)
        }
        i += 1
    }
    throw IllegalArgumentException("yaml: unterminated double-quoted scalar")
}

private func stripPlainComment(s: String): String {
    let r = s.toRuneArray()
    var i: Int64 = 0
    while (i < r.size) {
        if (r[i] == r'#') {
            if (i == 0 || r[i - 1] == r' ' || r[i - 1] == r'\t') {
                return trimW(String(r[0..i]))
            }
        }
        i += 1
    }
    return s
}

private func resolveScalar(text: String): Any {
    if (text == "") {
        return JsonNull()
    }
    if (text == "~" || text == "null" || text == "Null" || text == "NULL") {
        return JsonNull()
    }
    if (text == "true" || text == "True" || text == "TRUE") {
        return true
    }
    if (text == "false" || text == "False" || text == "FALSE") {
        return false
    }
    let iv = parseYamlInt(text)
    if (iv.isSome()) {
        return iv.getOrThrow()
    }
    if (looksLikeFloat(text)) {
        var norm = text
        if (norm.startsWith("+")) {
            norm = subRuneStr(norm, 1, norm.size)
        }
        if (norm.startsWith(".")) {
            norm = "0" + norm
        }
        if (norm.endsWith(".")) {
            norm = norm + "0"
        }
        try {
            return ParseFloatText(norm)
        } catch (e: Exception) {
            return text
        }
    }
    return text
}

private func parseYamlInt(text: String): Option<Int64> {
    let r = text.toRuneArray()
    var i: Int64 = 0
    var neg = false
    if (i < r.size && (r[i] == r'+' || r[i] == r'-')) {
        neg = r[i] == r'-'
        i += 1
    }
    if (i >= r.size) {
        return None
    }
    var base: Int64 = 10
    if (r[i] == r'0' && i + 1 < r.size) {
        let c = r[i + 1]
        if (c == r'x' || c == r'X') {
            base = 16
            i += 2
        } else if (c == r'o' || c == r'O') {
            base = 8
            i += 2
        } else if (c == r'b' || c == r'B') {
            base = 2
            i += 2
        }
    }
    if (i >= r.size) {
        return None
    }
    var v: Int64 = 0
    while (i < r.size) {
        let d = digitValBase(r[i], base)
        if (d < 0) {
            return None
        }
        if (v > (9223372036854775807 - d) / base) {
            return None
        }
        v = v * base + d
        i += 1
    }
    if (neg) {
        return Some(-v)
    }
    return Some(v)
}

private func looksLikeFloat(text: String): Bool {
    let r = text.toRuneArray()
    var i: Int64 = 0
    if (i < r.size && (r[i] == r'+' || r[i] == r'-')) {
        i += 1
    }
    var digits: Int64 = 0
    while (i < r.size && isDigitRune(r[i])) {
        i += 1
        digits += 1
    }
    if (i < r.size && r[i] == r'.') {
        i += 1
        while (i < r.size && isDigitRune(r[i])) {
            i += 1
            digits += 1
        }
    }
    if (digits == 0) {
        return false
    }
    if (i < r.size && (r[i] == r'e' || r[i] == r'E')) {
        i += 1
        if (i < r.size && (r[i] == r'+' || r[i] == r'-')) {
            i += 1
        }
        var ed: Int64 = 0
        while (i < r.size && isDigitRune(r[i])) {
            i += 1
            ed += 1
        }
        if (ed == 0) {
            return false
        }
    }
    return i == r.size
}

private func literalJoin(bodyLines: ArrayList<String>, lastNonBlank: Int64): String {
    let sb = StringBuilder()
    var k: Int64 = 0
    while (k <= lastNonBlank) {
        if (k > 0) {
            sb.append("\n")
        }
        sb.append((bodyLines.get(k)).getOrThrow())
        k += 1
    }
    return sb.toString()
}

private func foldLines(bodyLines: ArrayList<String>, lastNonBlank: Int64): String {
    let sb = StringBuilder()
    var prevMoreIndented = false
    var breakCount: Int64 = 0
    var first = true
    var k: Int64 = 0
    while (k <= lastNonBlank) {
        let ln = (bodyLines.get(k)).getOrThrow()
        if (ln == "") {
            breakCount += 1
            k += 1
            continue
        }
        if (!first) {
            if (breakCount > 0) {
                sb.append(repeatN("\n", breakCount))
            } else {
                if (ln.startsWith(" ") || prevMoreIndented) {
                    sb.append("\n")
                } else {
                    sb.append(" ")
                }
            }
        }
        breakCount = 0
        sb.append(ln)
        prevMoreIndented = ln.startsWith(" ")
        first = false
        k += 1
    }
    return sb.toString()
}

private func stripToIndent(raw: String, blockIndent: Int64): String {
    if (isBlankStr(raw)) {
        return ""
    }
    let b = raw.toArray()
    let n = if (blockIndent < 0) {
        0
    } else {
        blockIndent
    }
    if (n >= b.size) {
        return ""
    }
    return String.fromUtf8(b[n..b.size])
}

private func countIndent(raw: String): Int64 {
    let b = raw.toArray()
    var i: Int64 = 0
    while (i < b.size && b[i] == 0x20) {
        i += 1
    }
    return i
}

private func isBlankStr(raw: String): Bool {
    let b = raw.toArray()
    var i: Int64 = 0
    while (i < b.size) {
        let c = b[i]
        if (c != 0x20 && c != 0x09) {
            return false
        }
        i += 1
    }
    return true
}

private func countLeadWs(s: String): Int64 {
    let r = s.toRuneArray()
    var i: Int64 = 0
    while (i < r.size && (r[i] == r' ' || r[i] == r'\t')) {
        i += 1
    }
    return i
}

private func trimW(s: String): String {
    let r = s.toRuneArray()
    var a: Int64 = 0
    var z: Int64 = r.size
    while (a < z && (r[a] == r' ' || r[a] == r'\t' || r[a] == r'\r')) {
        a += 1
    }
    while (z > a && (r[z - 1] == r' ' || r[z - 1] == r'\t' || r[z - 1] == r'\r')) {
        z -= 1
    }
    if (a == 0 && z == r.size) {
        return s
    }
    return String(r[a..z])
}

private func subRuneStr(s: String, a: Int64, b: Int64): String {
    let r = s.toRuneArray()
    if (a >= b || a >= r.size || a < 0) {
        return ""
    }
    let bb = if (b > r.size) {
        r.size
    } else {
        b
    }
    return String(r[a..bb])
}

private func firstSpaceIdx(s: String): Option<Int64> {
    let r = s.toRuneArray()
    var i: Int64 = 0
    while (i < r.size) {
        if (r[i] == r' ' || r[i] == r'\t') {
            return Some(i)
        }
        i += 1
    }
    return None
}

private func isDigitRune(c: Rune): Bool {
    let u = UInt32(c)
    return u >= UInt32(r'0') && u <= UInt32(r'9')
}

private func digitValBase(c: Rune, base: Int64): Int64 {
    var d: Int64 = -1
    let u = UInt32(c)
    if (u >= UInt32(r'0') && u <= UInt32(r'9')) {
        d = Int64(u - UInt32(r'0'))
    } else if (u >= UInt32(r'a') && u <= UInt32(r'f')) {
        d = Int64(u - UInt32(r'a')) + 10
    } else if (u >= UInt32(r'A') && u <= UInt32(r'F')) {
        d = Int64(u - UInt32(r'A')) + 10
    }
    if (d < 0 || d >= base) {
        return -1
    }
    return d
}

private func repeatN(s: String, n: Int64): String {
    if (n <= 0) {
        return ""
    }
    let sb = StringBuilder()
    var k: Int64 = 0
    while (k < n) {
        sb.append(s)
        k += 1
    }
    return sb.toString()
}

private func marshalMap(m: HashMap<String, Any>, indent: Int64, sb: StringBuilder): Unit {
    let keys = sortKeys(m)
    for (k in keys) {
        appendIndent(sb, indent)
        sb.append(scalarText(k))
        appendMapValue((m.get(k)).getOrThrow(), indent, sb)
    }
}

private func marshalMapInline(m: HashMap<String, Any>, indent: Int64, sb: StringBuilder): Unit {
    let keys = sortKeys(m)
    var first = true
    for (k in keys) {
        if (!first) {
            appendIndent(sb, indent)
        }
        sb.append(scalarText(k))
        appendMapValue((m.get(k)).getOrThrow(), indent, sb)
        first = false
    }
}

private func appendMapValue(v: Any, indent: Int64, sb: StringBuilder): Unit {
    if (v is HashMap<String, Any>) {
        let mv = (v as HashMap<String, Any>).getOrThrow()
        if (mv.size == 0) {
            sb.append(": {}\n")
        } else {
            sb.append(":\n")
            marshalMap(mv, indent + 2, sb)
        }
        return
    }
    if (v is ArrayList<Any>) {
        let av = (v as ArrayList<Any>).getOrThrow()
        if (av.size == 0) {
            sb.append(": []\n")
        } else {
            sb.append(":\n")
            marshalSeq(av, indent + 2, sb)
        }
        return
    }
    sb.append(": ")
    sb.append(scalarText(v))
    sb.append("\n")
}

private func marshalSeq(a: ArrayList<Any>, indent: Int64, sb: StringBuilder): Unit {
    for (e in a) {
        appendIndent(sb, indent)
        appendSeqEntry(e, indent, sb)
    }
}

private func marshalSeqInline(a: ArrayList<Any>, indent: Int64, sb: StringBuilder): Unit {
    var first = true
    for (e in a) {
        if (!first) {
            appendIndent(sb, indent)
        }
        appendSeqEntry(e, indent, sb)
        first = false
    }
}

private func appendSeqEntry(e: Any, indent: Int64, sb: StringBuilder): Unit {
    sb.append("-")
    if (e is HashMap<String, Any>) {
        let mv = (e as HashMap<String, Any>).getOrThrow()
        if (mv.size == 0) {
            sb.append(" {}\n")
            return
        }
        sb.append(" ")
        marshalMapInline(mv, indent + 2, sb)
        return
    }
    if (e is ArrayList<Any>) {
        let av = (e as ArrayList<Any>).getOrThrow()
        if (av.size == 0) {
            sb.append(" []\n")
            return
        }
        sb.append(" ")
        marshalSeqInline(av, indent + 2, sb)
        return
    }
    sb.append(" ")
    sb.append(scalarText(e))
    sb.append("\n")
}

private func appendIndent(sb: StringBuilder, n: Int64): Unit {
    var k: Int64 = 0
    while (k < n) {
        sb.append(" ")
        k += 1
    }
}

private func sortKeys(m: HashMap<String, Any>): Array<String> {
    let arr = ArrayList<String>()
    for ((k, _) in m) {
        arr.add(k)
    }
    let out = arr.toArray()
    let n = out.size
    var i: Int64 = 1
    while (i < n) {
        let x = out[i]
        var j: Int64 = i - 1
        while (j >= 0 && out[j] > x) {
            out[j + 1] = out[j]
            j -= 1
        }
        out[j + 1] = x
        i += 1
    }
    return out
}

private func scalarText(v: Any): String {
    if (v is String) {
        return plainOrQuote((v as String).getOrThrow())
    }
    if (v is Bool) {
        if ((v as Bool).getOrThrow()) {
            return "true"
        }
        return "false"
    }
    if (v is Int64) {
        return "${(v as Int64).getOrThrow()}"
    }
    if (v is UInt64) {
        return "${(v as UInt64).getOrThrow()}"
    }
    if (v is Float64) {
        return "${(v as Float64).getOrThrow()}"
    }
    if (v is JsonNull) {
        return "null"
    }
    throw IllegalArgumentException("yaml marshal: unsupported type")
}

private func plainOrQuote(s: String): String {
    if (needsQuote(s)) {
        return quoteStr(s)
    }
    return s
}

private func needsQuote(s: String): Bool {
    if (s == "") {
        return true
    }
    if (s != trimW(s)) {
        return true
    }
    if (s.contains("\n") || s.contains("\t") || s.contains("\r")) {
        return true
    }
    let resolved = resolveScalar(s)
    if (!(resolved is String)) {
        return true
    }
    let r = s.toRuneArray()
    let c = r[0]
    if (c == r'!' || c == r'&' || c == r'*' || c == r'[' || c == r']' || c == r'{' || c == r'}' ||
        c == r'#' || c == r'|' || c == r'>' || c == r'@' || c == r'`' || c == r'"' || c == r'\'' ||
        c == r'%' || c == r',') {
        return true
    }
    if (c == r'-' || c == r'?' || c == r':') {
        if (r.size == 1 || r[1] == r' ') {
            return true
        }
    }
    if (s.contains(": ") || s.contains(" #")) {
        return true
    }
    if (s.endsWith(":")) {
        return true
    }
    return false
}

private func quoteStr(s: String): String {
    if (s.contains("\n") || s.contains("\t") || s.contains("\r") || s.contains("\"") || s.contains("\\")) {
        let r = s.toRuneArray()
        let out = ArrayList<Rune>()
        out.add(r'"')
        for (c in r) {
            if (c == r'"') {
                out.add(r'\\')
                out.add(r'"')
            } else if (c == r'\\') {
                out.add(r'\\')
                out.add(r'\\')
            } else if (c == r'\n') {
                out.add(r'\\')
                out.add(r'n')
            } else if (c == r'\t') {
                out.add(r'\\')
                out.add(r't')
            } else if (c == r'\r') {
                out.add(r'\\')
                out.add(r'r')
            } else {
                out.add(c)
            }
        }
        out.add(r'"')
        return String(out.toArray())
    }
    return "'" + s.replace("'", "''") + "'"
}
