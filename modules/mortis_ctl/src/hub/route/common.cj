package mortis_ctl.hub.route

// 对齐 mihomo hub/route/common.go + render（metacubex/chi/render）消费面。
// 覆盖：
//   - getEscapeParam：路径参数 URL 反转义
//   - render.JSON / NoContent / PlainText / Status / DecodeJSON
//   - wsUpgrade：RFC6455 §4.1 握手校验 + Hijack + 101 应答
//   - wsWriteServerMessage / wsWriteServerText / wsWriteServerBinary
// 差异：
//   - render.JSON 经 common/json Marshal（RawJson 透传预序列化文本）
//   - wsUpgrade 校验失败时按上游逐条写 text/plain 错误响应（等价复刻）

import std.collection.HashMap
import std.convert.*

import mutsumi_schema.common.json
import mutsumi_base.common.net
import mutsumi_base.common.url

// getEscapeParam：路径参数反转义（上游注释：Golang 对部分转义串不解码，此处显式解码）。
func getEscapeParam(r: Request, paramName: String): String {
    let param = r.URLParam(paramName)
    return url.PathUnescape(param)
}

// ===== render =====

// renderJSON：写 JSON 响应（Content-Type: application/json）。
func renderJSON(w: ResponseWriter, r: Request, v: Any): Unit {
    w.Header().Set("Content-Type", "application/json")
    w.WriteString(json.Marshal(v))
}

// renderJSONText：写已序列化好的 JSON 文本（与 renderJSON 同头同语义，省一次 Marshal）。
func renderJSONText(w: ResponseWriter, r: Request, text: String): Unit {
    w.Header().Set("Content-Type", "application/json")
    w.WriteString(text)
}

// renderNoContent：204 无内容。
func renderNoContent(w: ResponseWriter, r: Request): Unit {
    w.WriteHeader(204)
}

// renderPlainText：纯文本响应。
func renderPlainText(w: ResponseWriter, r: Request, text: String): Unit {
    w.Header().Set("Content-Type", "text/plain; charset=utf-8")
    w.WriteString(text)
}

// decodeJSONBody：解析请求 body 为动态 JSON 树。
// 空 body 或非法 JSON 均返回 None，由调用方按 400 处理（对齐上游 DecodeJSON）。
func decodeJSONBody(r: Request): Option<Any> {
    if (r.Body.size == 0) {
        return None
    }
    return try {
        Some(json.Parse(String.fromUtf8(r.Body)))
    } catch (_: Exception) {
        None
    }
}

// ===== WebSocket =====

// wsUpgrade 将 HTTP 连接升级为 WebSocket（RFC6455 §4.1 完整校验链）。
// 成功：写 101 应答并返回接管的 net.Conn；失败：已写错误响应，返回 None。
func wsUpgrade(r: Request, w: ResponseWriter): Option<net.Conn> {
    let plainTextErr = { status: Int64, body: String =>
        w.Header().Set("Content-Type", "text/plain; charset=utf-8")
        w.Header().Set("Content-Length", "${body.size}")
        w.WriteHeader(status)
        w.WriteString(body)
    }
    let nonce: String
    if (r.Method != "GET") {
        let err = "handshake error: bad HTTP request method"
        plainTextErr(405, err)
        return None
    } else if (r.ProtoMajor < 1 || (r.ProtoMajor == 1 && r.ProtoMinor < 1)) {
        let err = "handshake error: bad HTTP protocol version"
        plainTextErr(505, err)
        return None
    } else if (r.Host == "") {
        let err = "handshake error: bad Host header"
        plainTextErr(400, err)
        return None
    } else {
        let u = r.Header.Get("Upgrade")
        if (u != "websocket" && lowerASCII(u) != "websocket") {
            let err = "handshake error: bad Upgrade header"
            plainTextErr(400, err)
            return None
        }
        let c = r.Header.Get("Connection")
        let cl = lowerASCII(c)
        if (c != "Upgrade" && !cl.contains("upgrade")) {
            let err = "handshake error: bad Connection header"
            plainTextErr(400, err)
            return None
        }
        let k = r.Header.Get("Sec-WebSocket-Key")
        if (k.size != 24) {
            let err = "handshake error: bad Sec-WebSocket-Key header"
            w.Header().Set("Content-Type", "text/plain; charset=utf-8")
            w.Header().Set("Content-Length", "${err.size}")
            w.WriteHeader(400)
            w.WriteString(err)
            return None
        }
        nonce = k
        let v = r.Header.Get("Sec-WebSocket-Version")
        if (v != "13") {
            let err = "handshake error: bad Sec-WebSocket-Version header"
            w.Header().Set("Content-Type", "text/plain; charset=utf-8")
            w.Header().Set("Content-Length", "${err.size}")
            if (v != "") {
                // RFC6455：版本不匹配 → 426 + Sec-WebSocket-Version: 13
                w.Header().Set("Sec-WebSocket-Version", "13")
                w.WriteHeader(426)
            } else {
                w.WriteHeader(400)
            }
            w.WriteString(err)
            return None
        }
    }

    // Hijack 连接并写 101 应答
    let conn = w.Hijack()
    let sb = StringBuilder()
    sb.append("HTTP/1.1 101 Switching Protocols\r\n")
    sb.append("Upgrade: websocket\r\n")
    sb.append("Connection: Upgrade\r\n")
    sb.append("Sec-WebSocket-Accept: ${net.GetWebSocketSecAccept(nonce)}\r\n")
    sb.append("\r\n")
    let data = sb.toString().toArray()
    var off: Int64 = 0
    while (off < data.size) {
        let (n, err) = conn.Write(data, off, data.size - off)
        if (err.isSome()) {
            return None
        }
        off += n
    }
    // 清除服务器侧 deadline（上游 conn.SetDeadline(time.Time{})）
    conn.SetDeadline(0)
    return Some(conn)
}

// wsWriteServerMessage 以服务端身份写 WebSocket 帧（FIN+opcode，无掩码）。
func wsWriteServerMessage(w: net.Conn, op: UInt8, p: Array<Byte>): Option<Exception> {
    let dataLen = p.size
    var bts = Array<Byte>(14, repeat: 0)
    bts[0] = 0x80 | UInt8(op) // FIN + OPCODE
    var n: Int64 = 0
    if (dataLen < 126) {
        bts[1] = UInt8(dataLen)
        n = 2
    } else if (dataLen < 65536) {
        bts[1] = 126
        bts[2] = UInt8((dataLen >> 8) & 0xFF)
        bts[3] = UInt8(dataLen & 0xFF)
        n = 4
    } else {
        bts[1] = 127
        var i: Int64 = 0
        while (i < 8) {
            bts[2 + i] = UInt8((dataLen >> (8 * (7 - i))) & 0xFF)
            i += 1
        }
        n = 10
    }
    let head = bts[0..n]
    var off: Int64 = 0
    while (off < head.size) {
        let (wn, err) = w.Write(head, off, head.size - off)
        if (err.isSome()) {
            return err
        }
        off += wn
    }
    off = 0
    while (off < p.size) {
        let (wn, err) = w.Write(p, off, p.size - off)
        if (err.isSome()) {
            return err
        }
        off += wn
    }
    return None
}

// wsWriteServerText：文本帧。
func wsWriteServerText(w: net.Conn, p: Array<Byte>): Option<Exception> {
    return wsWriteServerMessage(w, 0x1, p)
}

// wsWriteServerBinary：二进制帧。
func wsWriteServerBinary(w: net.Conn, p: Array<Byte>): Option<Exception> {
    return wsWriteServerMessage(w, 0x2, p)
}

// wsWatchDisconnect：WS 分支的取消源。wsUpgrade 接管后本层只写不读，对端 FIN/RST 只能由
// 读侧感知；起一条只读丢弃腿，读到 EOF/错误即置本请求的取消位。
// 服务端不消费客户端帧（四条推流腿只发不收），故丢弃是安全的，也不会与写侧抢字节；
// 腿收尾时 wsConn.Close() 会让本腿的 Read 返回并自行退出。
func wsWatchDisconnect(r: Request, c: net.Conn): Unit {
    spawn {
        let p = Array<Byte>(512, repeat: 0)
        while (true) {
            let (n, err) = c.Read(p, 0, 512)
            if (err.isSome() || n <= 0) {
                break
            }
        }
        r.CancelRequest()
    }
}
