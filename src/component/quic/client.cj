package mihomo.component.quic

// 纯仓颉 QUIC 客户端（握手最小闭环）：
// - UDP + Initial/Handshake 包保护（AES-128-GCM）
// - OpenSSL QUIC-TLS 完成 TLS 1.3，CRYPTO 帧双向搬运
// - ACK 生成、包号空间、乱序 CRYPTO 重组
// 流/1-RTT 数据面与 H3 在后续文件中使用本连接。

import std.collection.{ArrayList, HashMap}
import std.net.{IPAddress, IPSocketAddress, UdpSocket}
import std.sync.Mutex
import std.time.DateTime

import mihomo.common.crypto.{blake2b, cryptoRand}

// 与 TransportParams 中通告的初始窗口一致（QUIC 流量控制上限）。
let AppStreamWindow: Int64 = 16777216
let AppConnWindow: Int64 = 67108864

public class QuicClientOptions {
    public var serverName: String = ""
    public var alpn: String = "h3"
    public var verify: Bool = true
    public var handshakeTimeoutMs: Int64 = 10000
    public var idleTimeoutMs: UInt64 = 30000
    public var obfsPassword: Array<Byte> = Array<Byte>(0, repeat: 0)
    public var obfsType: String = "salamander"
    public var geckoMinPacket: Int64 = 512
    public var geckoMaxPacket: Int64 = 1200
    public var brutalRateBps: Int64 = 0

    public init() {
    }
}

public class QuicStreamState {
    public var seenAny: Bool = false
    public var data: ArrayList<Byte> = ArrayList<Byte>()
    public var recvOffset: Int64 = 0
    public var fin: Bool = false
    public var finOffset: Int64 = -1
    public var closed: Bool = false
    public var sendOffset: Int64 = 0
    public var consumed: Int64 = 0
    public var maxSent: Int64 = 0
    public var pending: HashMap<Int64, Array<Byte>> = HashMap<Int64, Array<Byte>>()
}

public class QuicClient {
    private let options: QuicClientOptions
    private var sock: Option<UdpSocket> = None
    private var serverAddr: IPSocketAddress = IPSocketAddress(IPAddress.parse("127.0.0.1"), UInt16(443))
    private var tls: Option<QuicTlsClient> = None
    private var dcid: Array<Byte> = Array<Byte>(0, repeat: 0)
    private var scid: Array<Byte> = Array<Byte>(0, repeat: 0)
    private var initialKeys: Option<PacketKeys> = None
    private var serverInitialKeys: Option<PacketKeys> = None
    private var hsRead: Option<PacketKeys> = None
    private var hsWrite: Option<PacketKeys> = None
    private var appRead: Option<PacketKeys> = None
    private var appWrite: Option<PacketKeys> = None
    private var appReadSecret: Array<Byte> = Array<Byte>(0, repeat: 0)
    private var appWriteSecret: Array<Byte> = Array<Byte>(0, repeat: 0)
    // RFC 9001 §6.1：key update 只更新 AEAD 密钥，header protection key 保持不变。
    private var appReadHp: Array<Byte> = Array<Byte>(0, repeat: 0)
    private var appWriteHp: Array<Byte> = Array<Byte>(0, repeat: 0)
    private var readKeyPhase: Bool = false
    private var recvDcidLen: Int64 = 0
    private var writeKeyPhase: Bool = false
    // level: 0=Initial, 1=Handshake, 2=Application
    private let spaces: Array<PacketNumberSpace> = [PacketNumberSpace(), PacketNumberSpace(), PacketNumberSpace()]
    private let cryptoRecv: Array<ArrayList<Byte>> = [ArrayList<Byte>(), ArrayList<Byte>(), ArrayList<Byte>()]
    private let cryptoRecvOffset: Array<Int64> = [0, 0, 0]
    private let cryptoSendOffset: Array<Int64> = [0, 0, 0]
    private let cryptoPending: Array<HashMap<Int64, Array<Byte>>> = [
        HashMap<Int64, Array<Byte>>(), HashMap<Int64, Array<Byte>>(), HashMap<Int64, Array<Byte>>()
    ]
    private var handshakeDone: Bool = false
    private var closed: Bool = false
    private var lastError: String = ""
    private var transportParams: Array<Byte> = Array<Byte>(0, repeat: 0)
    private let streams: HashMap<Int64, QuicStreamState> = HashMap<Int64, QuicStreamState>()
    private var nextBidiStream: Int64 = 0
    private var nextUniStream: Int64 = 2
    private var connConsumed: Int64 = 0
    private var connMaxSent: Int64 = 0
    private let lock: Mutex = Mutex()
    private var lastRecvMs: Int64 = 0
    private var ackPending2: Bool = false
    private var lastAckSentMs: Int64 = 0
    private let newUni: ArrayList<Int64> = ArrayList<Int64>()
    // 复用接收缓冲：每包新建 64KB 数组会带来巨大分配/清零开销。
    private let recvBuf: Array<Byte> = Array<Byte>(65535, repeat: 0)

    public init(options: QuicClientOptions) {
        this.options = options
    }

    public func LastError(): String {
        return lastError
    }

    public func IsHandshakeDone(): Bool {
        return handshakeDone
    }

    public func IsClosed(): Bool {
        lock.lock()
        try {
            if (closed) {
                return true
            }
            // 服务端 10s keepalive + 30s idle；15s 无任何数据报即视为失效，触发适配层重连。
            if (lastRecvMs > 0 && DateTime.now().toUnixTimeStamp().toMilliseconds() - lastRecvMs > 15000) {
                closed = true
                return true
            }
            return false
        } finally {
            lock.unlock()
        }
    }

    public func DcidLen(): Int64 {
        return dcid.size
    }

    @OverflowWrapping
    public func Dial(server: IPSocketAddress): Option<Exception> {
        serverAddr = server
        var random = Array<Byte>(16, repeat: 0)
        for (i in 0..16) {
            random[i] = UInt8((DateTime.now().toUnixTimeStamp().toMilliseconds() + i * 37) & 0xff)
        }
        // 随机化：OpenSSL RAND_bytes 未直接暴露，用时间+地址混合初值后 SHA256 扩展。
        let seed = ArrayList<Byte>()
        let now = DateTime.now().toUnixTimeStamp().toMilliseconds()
        var x: UInt64 = UInt64(now) ^ UInt64(server.port)
        var i: Int64 = 0
        while (i < 32) {
            x = x * 6364136223846793005 + 1442695040888963407
            seed.add(UInt8((x >> 33) & 0xff))
            i += 1
        }
        var firstDcid: Array<Byte>
        try {
            scid = cryptoRand(8)
            firstDcid = cryptoRand(8)
        } catch (_: Exception) {
            scid = blake2b(seed.toArray(), 8)
            firstDcid = blake2b(seed.toArray(), 8)
        }
        recvDcidLen = scid.size
        dcid = firstDcid
        initialKeys = Some(InitialClientKeys(firstDcid))
        serverInitialKeys = Some(InitialServerKeys(firstDcid))
        if (options.brutalRateBps > 0) {
            congestion.ConfigureBrutal(options.brutalRateBps)
        }
        let tlsClient = QuicTlsClient(options.serverName, options.alpn, options.verify)
        if (!tlsClient.Valid()) {
            lastError = "tls bridge init failed"
            return Some(Exception(lastError))
        }
        tls = Some(tlsClient)
        let params = TransportParams()
        params.maxIdleTimeoutMs = options.idleTimeoutMs
        params.initialSourceConnectionId = scid
        transportParams = params.Encode()
        if (!tlsClient.SetTransportParams(transportParams)) {
            lastError = "transport params rejected"
            return Some(Exception(lastError))
        }
        try {
            let s = UdpSocket(bindAt: IPSocketAddress(IPAddress.parse("0.0.0.0"), UInt16(0)))
            s.bind()
            try {
                s.setSocketOptionIntNative(1, 8, IntNative(4 * 1024 * 1024))
                s.setSocketOptionIntNative(1, 7, IntNative(4 * 1024 * 1024))
            } catch (_: Exception) {}
            s.receiveTimeout = Some(Duration.millisecond * 200)
            sock = Some(s)
        } catch (e: Exception) {
            lastError = "udp socket: ${e.message}"
            return Some(e)
        }
        if (tlsClient.Handshake() < 0) {
            lastError = "tls handshake: ${tlsClient.LastError()}"
            return Some(Exception(lastError))
        }
        let ch = tlsClient.TakeCrypto()
        if (ch.size > 0) {
            cryptoSendOffset[0] = 0
            sendCrypto(0, ch)
        }
        sendPending(0, true)
        let deadline = now + options.handshakeTimeoutMs
        while (!handshakeDone && DateTime.now().toUnixTimeStamp().toMilliseconds() < deadline && !closed) {
            receiveOnce()
            pumpTls()
            retransmitExpired()
        }
        if (!handshakeDone) {
            lastError = if (lastError != "") { lastError } else { "handshake timeout" }
            return Some(Exception(lastError))
        }
        if (let Some(s) <- sock) {
            s.receiveTimeout = Some(Duration.millisecond * 1)
        }
        return None
    }

    public func SetBrutalRate(rateBps: Int64): Unit {
        lock.lock()
        try {
            if (rateBps > 0) {
                congestion.ConfigureBrutal(rateBps)
            } else {
                congestion.DisableBrutal()
            }
        } finally {
            lock.unlock()
        }
    }

    public func SetServer(addr: IPSocketAddress): Unit {
        serverAddr = addr
    }

    public func Close(): Unit {
        lock.lock()
        try {
            closed = true
            if (let Some(s) <- sock) {
                try { s.close() } catch (_: Exception) {}
                sock = None
            }
            if (let Some(t) <- tls) {
                t.Close()
                tls = None
            }
        } finally {
            lock.unlock()
        }
    }


    private var saltCounter: UInt64 = 0
    private var geckoMsgId: UInt8 = 0
    private let geckoAssembler: GeckoAssembler = GeckoAssembler()
    private let congestion: Congestion = Congestion()

    @OverflowWrapping
    func sendUdp(packet: Array<Byte>): Unit {
        var wires = ArrayList<Array<Byte>>()
        if (options.obfsPassword.size > 0) {
            saltCounter += 1
            let seed = ArrayList<Byte>()
            let now = DateTime.now().toUnixTimeStamp().toMilliseconds()
            var x = UInt64(now) ^ (saltCounter * 6364136223846793005)
            var i: Int64 = 0
            while (i < 64) {
                x = x * 2862933555777941757 + 3037000493
                seed.add(UInt8((x >> 29) & 0xff))
                i += 1
            }
            if (options.obfsType == "gecko" && packet.size > 0 && (packet[0] & 0x80) != 0) {
                geckoMsgId += 1
                let fragments = GeckoFragment(packet, geckoMsgId, options.geckoMinPacket,
                    options.geckoMaxPacket, 8, seed.toArray())
                var fi: Int64 = 0
                for (frag in fragments) {
                    let saltInput = ArrayList<Byte>()
                    for (b in seed.toArray()) {
                        saltInput.add(b)
                    }
                    saltInput.add(UInt8(fi & 0xff))
                    let salt = blake2b(saltInput.toArray(), 8)
                    wires.add(SalamanderSeal(options.obfsPassword, frag, salt))
                    fi += 1
                }
            } else {
                let salt = blake2b(seed.toArray(), 8)
                wires.add(SalamanderSeal(options.obfsPassword, packet, salt))
            }
        } else {
            wires.add(packet)
        }
        if (let Some(s) <- sock) {
            try {
                for (wire in wires) {
                    s.sendTo(serverAddr, wire)
                }
            } catch (e: Exception) {
                lastError = "udp send: ${e.message}"
            }
        }
    }

    // RFC 5705 / TLS 1.3 exporter（TUIC v5 token 用）。
    public func AcceptUniStream(): Option<Int64> {
        lock.lock()
        try {
            if (newUni.size > 0) {
                return Some(newUni.remove(at: 0))
            }
            return None
        } finally {
            lock.unlock()
        }
    }

    public func ExportKeyingMaterial(label: Array<Byte>, context: Array<Byte>,
        length: Int64): Option<Array<Byte>> {
        // tls 由收包线程在锁内改写，快照后在锁外做导出（叶锁不嵌套）。
        lock.lock()
        let t = this.tls
        lock.unlock()
        match (t) {
            case Some(x) => return x.ExportKeyingMaterial(label, context, length)
            case None => return None
        }
    }

    // SendDatagram / TakeDatagrams 与 spawn 出去的 Poll 线程（hysteria2/tuic 客户端）
    // 共享 pendingFrames/inboundDatagrams，必须与其余公开入口一样持锁：
    // 一边 add 一边 iterate+clear 会让 size 与 backing buffer 脱节（IndexOutOfBounds/段错误）。
    // Go 侧对应 quic-go datagram_queue.go 的 sendMx/rcvMx。
    public func SendDatagram(payload: Array<Byte>): Bool {
        lock.lock()
        try {
            if (closed || appWrite.isNone()) {
                return false
            }
            pendingFrames[2].add(EncodeDatagramFrame(payload, true))
            sendPending(2, false)
            return true
        } finally {
            lock.unlock()
        }
    }

    public func TakeDatagrams(): ArrayList<Array<Byte>> {
        lock.lock()
        try {
            let out = ArrayList<Array<Byte>>()
            for (d in inboundDatagrams) {
                out.add(d)
            }
            inboundDatagrams.clear()
            return out
        } finally {
            lock.unlock()
        }
    }

    private func receiveOnce(): Bool {
        if (let Some(s) <- sock) {
            let buf = recvBuf
            try {
                let (_, n) = s.receiveFrom(buf)
                if (n <= 0) {
                    return false
                }
                lastRecvMs = DateTime.now().toUnixTimeStamp().toMilliseconds()
                var packet = buf[0..n]
                if (options.obfsPassword.size > 0) {
                    if (let Some(opened) <- SalamanderOpen(options.obfsPassword, packet)) {
                        packet = opened
                    } else {
                        return true
                    }
                }
                if (options.obfsType == "gecko" && packet.size > 0 && (packet[0] & 0x80) != 0) {
                    let now = DateTime.now().toUnixTimeStamp().toMilliseconds()
                    if (let Some(full) <- geckoAssembler.Accept(packet, now)) {
                        processDatagram(full)
                    }
                    return true
                }
                processDatagram(packet)
                return true
            } catch (_: Exception) {
                return false
            }
        }
        return false
    }

    // 解析一个 UDP 数据报内可能合并的多个 QUIC 包。
    private func processDatagram(data: Array<Byte>): Unit {
        var pos: Int64 = 0
        while (pos < data.size && !closed) {
            let first = data[pos]
            if ((first & 0x80) == 0) {
                if (let Some(k) <- appRead) {
                    let sliced = data[pos..data.size]
                    let lengths = [recvDcidLen, 0, 4, 8, 12, 16, 20]
                    var decodedPn: Option<Int64> = None
                    var decodedFrames: Array<Byte> = Array<Byte>(0, repeat: 0)
                    var usedLen = recvDcidLen
                    for (lenTry in lengths) {
                        let (pp, ee) = OpenShortPacket(sliced, lenTry, k, spaces[2].largestReceived)
                        if (ee.isNone()) {
                            decodedPn = Some(pp.packetNumber)
                            decodedFrames = pp.frames
                            usedLen = lenTry
                            break
                        }
                        if (appReadSecret.size > 0) {
                            let nextReadSecret = ExpandLabel(appReadSecret, "quic ku", 32)
                            let nextRead = phaseKeys(nextReadSecret, appReadHp)
                            let (p2, e2) = OpenShortPacket(sliced, lenTry, nextRead,
                                spaces[2].largestReceived)
                            if (e2.isNone()) {
                                appReadSecret = nextReadSecret
                                appRead = Some(nextRead)
                                readKeyPhase = !readKeyPhase
                                if (appWriteSecret.size > 0) {
                                    appWriteSecret = ExpandLabel(appWriteSecret, "quic ku", 32)
                                    appWrite = Some(phaseKeys(appWriteSecret, appWriteHp))
                                    writeKeyPhase = !writeKeyPhase
                                }
                                decodedPn = Some(p2.packetNumber)
                                decodedFrames = p2.frames
                                usedLen = lenTry
                                break
                            }
                        }
                    }
                    if (decodedPn.isSome()) {
                        recvDcidLen = usedLen
                        let rpn = decodedPn.getOrThrow()
                        handlePacket(2, decodedFrames, rpn)
                        return
                    }
                    let (p1, e1) = OpenShortPacket(sliced, recvDcidLen, k, spaces[2].largestReceived)
                    lastError = e1.getOrThrow().message
                    return
                }
                return
            }
            if (data.size - pos < 7) {
                return
            }
            let version = (UInt32(data[pos + 1]) << 24) | (UInt32(data[pos + 2]) << 16) |
                (UInt32(data[pos + 3]) << 8) | UInt32(data[pos + 4])
            let typeBits = (first >> 4) & 0x03
            var p = pos + 5
            let dcidLen = Int64(data[p]); p += 1
            if (p + dcidLen > data.size) { return }
            let packetDcid = data[p..p + dcidLen]; p += dcidLen
            let scidLen = Int64(data[p]); p += 1
            if (p + scidLen > data.size) { return }
            let packetScid = data[p..p + scidLen]; p += scidLen
            if (version == 0) {
                lastError = "version negotiation not supported"
                return
            }
            if (typeBits == 3) {
                // Retry：token 到包尾前 16B 完整性标签；记录并重发 Initial。
                if (data.size - p < 16) { return }
                let token = data[p..data.size - 16]
                if (packetScid.size > 0) {
                    dcid = CopyBytes(packetScid)
                }
                // 重新派生 Initial 密钥并使用 Retry token。
                initialKeys = Some(InitialClientKeys(dcid))
                serverInitialKeys = Some(InitialServerKeys(dcid))
                sendInitialWithToken(token)
                return
            }
            if (typeBits == 0) {
                let tokenLenOpt = ReadVarint(data, p)
                if (tokenLenOpt.isNone()) { return }
                let (tokenLen, p1) = tokenLenOpt.getOrThrow()
                p = p1 + Int64(tokenLen)
            }
            let lenOpt = ReadVarint(data, p)
            if (lenOpt.isNone()) { return }
            let (payloadLen, p2) = lenOpt.getOrThrow()
            p = p2
            let end = p + Int64(payloadLen)
            if (end > data.size) { return }
            if (typeBits == 2) {
                if (let Some(k) <- hsRead) {
                    let (hp, err) = OpenLongPacket(data[pos..end], k, spaces[1].largestReceived)
                    if (err.isSome()) {
                        lastError = err.getOrThrow().message
                        return
                    }
                    // 服务端 SCID（可能为空）成为后续 DCID
                    dcid = hp.scid
                    handlePacket(1, hp.frames, hp.packetNumber)
                }
            } else if (typeBits == 0) {
                if (let Some(k) <- serverInitialKeys) {
                    let (hp, err) = OpenLongPacket(data[pos..end], k, spaces[0].largestReceived)
                    if (err.isSome()) {
                        lastError = err.getOrThrow().message
                        return
                    }
                    dcid = hp.scid
                    handlePacket(0, hp.frames, hp.packetNumber)
                }
            }
            pos = end
        }
    }

    private func handlePacket(level: Int64, payload: Array<Byte>, pn: Int64): Unit {
        if (spaces[level].Contains(pn)) {
            return
        }
        let (frames, err) = DecodeFrames(payload)
        if (err.isSome() && frames.size == 0) {
            // 无法解析的数据包不能确认；等待对端重传，避免 ACK 后出现不可恢复缺口。
            if (pn > spaces[level].largestReceived) {
                spaces[level].largestReceived = pn
            }
            return
        }
        var ackEliciting = false
        try {
        for (f in frames) {
            if (f.kind == FramePadding || f.kind == FrameAck || f.kind == FrameAckEcn) {
                if (f.kind == FrameAck || f.kind == FrameAckEcn) {
                    var acked: Int64 = 0
                    var largestPn: Int64 = -1
                    var rtt: Int64 = 0
                    let now = DateTime.now().toUnixTimeStamp().toMilliseconds()
                    for (r in f.ackRanges) {
                        var pn = r.start
                        while (pn <= r.end) {
                            if (let Some(sp) <- spaces[level].sent.get(pn)) {
                                acked += sp.size
                                if (pn > largestPn) {
                                    largestPn = pn
                                    if (now >= sp.sentAtMs) {
                                        rtt = now - sp.sentAtMs
                                    }
                                }
                            }
                            pn += 1
                        }
                    }
                    spaces[level].OnAckReceived(f.ackRanges)
                    if (acked > 0) {
                        congestion.OnAck(acked, rtt)
                    }
                }
                continue
            }
            ackEliciting = true
            if (f.kind == FrameCrypto) {
                feedCrypto(level, f.offset, f.data)
            } else if (f.kind == FrameConnectionClose || f.kind == FrameConnectionCloseApp) {
                lastError = "connection closed by peer: ${f.reason}"
                closed = true
                return
            } else if (f.kind == FrameHandshakeDone) {
                handshakeDone = true
            } else if (f.kind == FrameNewConnectionId) {
                // 保持握手期服务端 SCID 作为 DCID；服务端必须接受原 CID。
                // 不切换可避免对端/解析异常导致 DCID 被改写成无效值。
            } else if (f.kind >= FrameStream && f.kind <= 0x0f) {
                let st = streamState(f.streamId)
                if (!st.seenAny) {
                    st.seenAny = true
                    // 服务端发起的单向流（TUIC quic-relay 的 UDP 回包）
                    if ((f.streamId & 0x3) == 3) {
                        lock.lock()
                        try { newUni.add(f.streamId) } finally { lock.unlock() }
                    }
                }
                if (st.closed) {
                    continue
                }
                var start: Int64 = 0
                if (f.offset < st.recvOffset) {
                    start = st.recvOffset - f.offset
                }
                if (start < f.data.size) {
                    let abs = f.offset + start
                    let chunk = f.data[start..f.data.size]
                    if (abs > st.recvOffset) {
                        // 同一 offset 可能因分片/重传出现长短两段，必须保留更长的，否则合并后留下缺口。
                        if (let Some(exist) <- st.pending.get(abs)) {
                            if (chunk.size > exist.size) {
                                st.pending.add(abs, chunk)
                            }
                        } else {
                            st.pending.add(abs, chunk)
                        }
                    } else {
                        for (b in chunk) {
                            st.data.add(b)
                        }
                        st.recvOffset = abs + chunk.size
                        var advanced = true
                        while (advanced) {
                            advanced = false
                            if (let Some(next) <- st.pending.remove(st.recvOffset)) {
                                for (b in next) {
                                    st.data.add(b)
                                }
                                st.recvOffset += next.size
                                advanced = true
                            } else {
                                // 起点早于 recvOffset 但覆盖它的段：从中间接上。
                                var bestKey: Int64 = -1
                                var bestEnd: Int64 = -1
                                for ((k, v) in st.pending) {
                                    if (k < st.recvOffset && k + v.size > st.recvOffset && k + v.size > bestEnd) {
                                        bestKey = k
                                        bestEnd = k + v.size
                                    }
                                }
                                if (bestKey >= 0) {
                                    if (let Some(v) <- st.pending.remove(bestKey)) {
                                        var vi = st.recvOffset - bestKey
                                        while (vi < v.size) {
                                            st.data.add(v[vi])
                                            vi += 1
                                        }
                                        st.recvOffset = bestEnd
                                                advanced = true
                                    }
                                }
                            }
                        }
                        if (st.finOffset >= 0 && st.recvOffset >= st.finOffset) {
                            st.fin = true
                        }
                    }
                }
                if (f.fin) {
                    // FIN 可能先于缺口数据到达；只有收齐到 FIN 偏移才算流结束。
                    let fo = f.offset + f.data.size
                    if (fo > st.finOffset) {
                        st.finOffset = fo
                    }
                    if (st.recvOffset >= st.finOffset) {
                        st.fin = true
                    }
                }
            } else if (f.kind == FrameDatagram || f.kind == FrameDatagramLen) {
                inboundDatagrams.add(f.data)
            } else if (f.kind == FrameStreamDataBlocked) {
                // 窗口更新可能丢包；对端报阻塞时按当前消费量补发更高的上限。
                let st = streamState(f.streamId)
                let limit = st.consumed + AppStreamWindow
                if (limit > st.maxSent) {
                    st.maxSent = limit
                    pendingFrames[2].add(EncodeMaxStreamDataFrame(f.streamId, UInt64(limit)))
                }
            } else if (f.kind == FrameDataBlocked) {
                let limit = connConsumed + AppConnWindow
                if (limit > connMaxSent) {
                    connMaxSent = limit
                    pendingFrames[2].add(EncodeVarintFrame(FrameMaxData, UInt64(limit)))
                }
            }
        }
        } catch (_: Exception) {
            // 处理异常时不确认该 PN，等对端重传。
            return
        }
        spaces[level].MarkReceived(pn)
        spaces[level].ackElicitingPending = true
        if (level < 2) {
            // 仅对 ack-eliciting（如 CRYPTO）握手包回 ACK，避免 ACK 乒乓。
            if (ackEliciting) { sendPending(level, false) }
        } else {
            if (ackEliciting) {
                ackPending2 = true
            }
            if (pendingFrames[2].size > 0) {
                // 控制帧（MAX_DATA/MAX_STREAM_DATA 等）需要尽快发出。
                sendPending(2, false)
                ackPending2 = false
            }
        }
    }

    // 乱序 CRYPTO：只追加连续部分；重复/重叠字节丢弃。
    private func feedCrypto(level: Int64, offset: Int64, data: Array<Byte>): Unit {
        if (offset < cryptoRecvOffset[level]) {
            let skip = cryptoRecvOffset[level] - offset
            if (skip >= data.size) {
                return
            }
            cryptoPending[level].add(offset, data[skip..data.size])
        } else {
            cryptoPending[level].add(offset, data)
        }
        // 按序拼接并喂给 TLS
        while (true) {
            let want = cryptoRecvOffset[level]
            let chunkOpt = cryptoPending[level].remove(want)
            if (chunkOpt.isNone()) {
                break
            }
            let chunk = chunkOpt.getOrThrow()
            for (b in chunk) {
                cryptoRecv[level].add(b)
            }
            cryptoRecvOffset[level] = want + chunk.size
            if (let Some(t) <- tls) {
                let fr = t.Feed(chunk)
                if (fr < 0) {
                    lastError = "tls feed: ${t.LastError()}"
                    return
                }
            }
        }
    }

    public let inboundDatagrams: ArrayList<Array<Byte>> = ArrayList<Array<Byte>>()

    // 从 TLS 拉取新密钥、待发送握手数据，并推进握手。
    private func pumpTls(): Unit {
        if (let Some(t) <- tls) {
            for (sec in t.TakeSecrets()) {
                installSecret(sec.level, sec.direction, sec.data)
            }
            let out = t.TakeCrypto()
            if (out.size > 0) {
                // 选择当前可用的最高写保护级别
                var level: Int64 = 0
                if (hsWrite.isSome()) {
                    level = 1
                }
                sendCrypto(level, out)
                sendPending(level, false)
            }
            if (t.IsDone() && !handshakeDone) {
                handshakeDone = true
                sendPending(2, false)
            }
            let alert = t.AlertCode()
            if (alert != 0) {
                lastError = "tls alert ${alert}"
            }
        }
    }

    private func phaseKeys(secret: Array<Byte>, hp: Array<Byte>): PacketKeys {
        return PacketKeys(ExpandLabel(secret, "quic key", 16), ExpandLabel(secret, "quic iv", 12), hp)
    }

    private func installSecret(level: UInt32, direction: UInt32, secret: Array<Byte>): Unit {
        // OSSL_RECORD_PROTECTION_LEVEL_HANDSHAKE=2, APPLICATION=3
        let keys = KeysFromSecret(secret)
        if (level == 2) {
            if (direction == 0) {
                hsRead = Some(keys)
            } else {
                hsWrite = Some(keys)
            }
        } else if (level == 3) {
            if (direction == 0) {
                appRead = Some(keys)
                appReadSecret = secret
                appReadHp = keys.hp
            } else {
                appWrite = Some(keys)
                appWriteSecret = secret
                appWriteHp = keys.hp
            }
        }
    }

    private func sendCrypto(level: Int64, data: Array<Byte>): Unit {
        let frames = EncodeCryptoFrame(cryptoSendOffset[level], data)
        cryptoSendOffset[level] += data.size
        pendingFrames[level].add(frames)
    }

    private let pendingFrames: Array<ArrayList<Array<Byte>>> = [
        ArrayList<Array<Byte>>(), ArrayList<Array<Byte>>(), ArrayList<Array<Byte>>()
    ]

    private func inflightBytes(): Int64 {
        var total: Int64 = 0
        for (space in spaces) {
            for ((_, sp) in space.sent) {
                total += sp.size
            }
        }
        return total
    }

    private func sendPending(level: Int64, padInitial: Bool): Unit {
        if (level == 0 && initialKeys.isNone()) {
            return
        }
        if (level == 1 && hsWrite.isNone()) {
            return
        }
        if (level == 2 && appWrite.isNone()) {
            return
        }
        let space = spaces[level]
        let frames = ArrayList<Byte>()
        // ACK
        var hasAck = false
        if (space.ackRanges.size > 0) {
            if (let Some(ack) <- space.BuildAckFrame(UInt64(0), false)) {
                for (b in ack) {
                    frames.add(b)
                }
                hasAck = true
            }
        }
        var hasData = false
        for (f in pendingFrames[level]) {
            for (b in f) {
                frames.add(b)
            }
            hasData = true
        }
        if (hasData && !congestion.CanSend(inflightBytes(), frames.size + 64)) {
            return
        }
        pendingFrames[level].clear()
        if (frames.size == 0 && !padInitial) {
            return
        }
        if (level == 0 && padInitial) {
            // 客户端 Initial 至少 1200 字节（含 IP/UDP 由链路保证，这里按 QUIC 包）
            var overhead: Int64 = 1 + 4 + 1 + dcid.size + 1 + scid.size + 2 + 2 + 4 + 16
            var need = 1280 - overhead - frames.size
            while (need > 0) {
                frames.add(0)
                need -= 1
            }
        }
        if (frames.size == 0) {
            return
        }
        let pn = space.NextPacketNumber()
        var packet = Array<Byte>(0, repeat: 0)
        if (level == 0) {
            if (let Some(k) <- initialKeys) {
                packet = SealLongPacket(0xc0, UInt32(1), dcid, scid, Array<Byte>(0, repeat: 0), pn,
                    frames.toArray(), k)
            }
        } else if (level == 1) {
            if (let Some(k) <- hsWrite) {
                packet = SealLongPacket(0xe0, UInt32(1), dcid, scid, Array<Byte>(0, repeat: 0), pn,
                    frames.toArray(), k)
            }
        } else {
            if (let Some(k) <- appWrite) {
                packet = SealShortPacket(dcid, pn, frames.toArray(), k, writeKeyPhase)
            }
        }
        if (packet.size == 0) {
            return
        }
        // ACK-only 包不是 ack-eliciting：不计入在途/拥塞窗口，也不等待其 ACK。
        let ackEliciting = hasData || (padInitial && level == 0)
        if (ackEliciting) {
            space.sent.add(pn, SentPacket(pn, DateTime.now().toUnixTimeStamp().toMilliseconds(), true, packet.size, frames.toArray()))
        }
        if (level == 2 && hasAck) {
            lastAckSentMs = DateTime.now().toUnixTimeStamp().toMilliseconds()
            ackPending2 = false
        }
        if (level == 2) {
        }
        sendUdp(packet)
    }

    public func OpenStream(): Int64 {
        lock.lock()
        try {
            let id = nextBidiStream
            nextBidiStream += 4
            // 清理久已完成/关闭的流状态，避免长连接内存增长。
            let stale = ArrayList<Int64>()
            for ((k, st) in streams) {
                if (st.closed && k < id - 8) {
                    stale.add(k)
                }
            }
            for (k in stale) {
                streams.remove(k)
            }
            return id
        } finally {
            lock.unlock()
        }
    }

    // CloseStream 释放应用已关闭流的数据缓冲；此后该流只返回 EOF。
    public func CloseStream(id: Int64): Unit {
        lock.lock()
        try {
            if (let Some(st) <- streams.get(id)) {
                // 已收未消费的字节不再需要缓冲；计入连接级消费并补发 MAX_DATA，
                // 避免多次中止后连接窗口被“占住”。
                let unread = st.recvOffset - st.consumed
                if (unread > 0) {
                    st.consumed = st.recvOffset
                    connConsumed += unread
                    if (connConsumed + AppConnWindow - connMaxSent >= AppConnWindow / 2) {
                        connMaxSent = connConsumed + AppConnWindow
                        pendingFrames[2].add(EncodeVarintFrame(FrameMaxData, UInt64(connMaxSent)))
                        sendPending(2, false)
                    }
                }
                // 整体替换以释放 ArrayList/HashMap 保留的大容量。
                st.data = ArrayList<Byte>()
                st.pending = HashMap<Int64, Array<Byte>>()
                st.fin = true
                st.closed = true
            }
        } finally {
            lock.unlock()
        }
    }

    public func OpenUniStream(): Int64 {
        lock.lock()
        try {
            let id = nextUniStream
            nextUniStream += 4
            return id
        } finally {
            lock.unlock()
        }
    }

    private func streamState(id: Int64): QuicStreamState {
        if (let Some(st) <- streams.get(id)) {
            return st
        }
        let st = QuicStreamState()
        streams.add(id, st)
        return st
    }

    public func WriteStream(id: Int64, data: Array<Byte>, fin: Bool): Bool {
        lock.lock()
        try {
            if (closed || appWrite.isNone()) {
                return false
            }
            let st = streamState(id)
            let frame = EncodeStreamFrame(id, st.sendOffset, data, fin, true)
            st.sendOffset += data.size
            pendingFrames[2].add(frame)
            sendPending(2, false)
            return true
        } finally {
            lock.unlock()
        }
    }

    public func ReadStream(id: Int64): Option<Array<Byte>> {
        lock.lock()
        try {
        if (let Some(st) <- streams.get(id)) {
            if (st.closed) {
                return Some(Array<Byte>(0, repeat: 0))
            }
            if (st.data.size == 0 && !st.fin) {
                return None
            }
            let out = Array<Byte>(st.data.size, repeat: 0)
            for (i in 0..st.data.size) {
                out[i] = st.data[i]
            }
            let hadLarge = st.data.size > 65536
            st.data.clear()
            // 大块读走后整体替换，释放 ArrayList 保留的容量，避免长连接内存累积。
            if (hadLarge) {
                st.data = ArrayList<Byte>()
            }
            // 应用消费后按半窗粒度上调流级/连接级接收窗口，避免大文件在 16MB 处停住。
            let n = out.size
            st.consumed += n
            if (st.consumed + AppStreamWindow - st.maxSent >= AppStreamWindow / 2) {
                st.maxSent = st.consumed + AppStreamWindow
                pendingFrames[2].add(EncodeMaxStreamDataFrame(id, UInt64(st.maxSent)))
                sendPending(2, false)
            }
            connConsumed += n
            if (connConsumed + AppConnWindow - connMaxSent >= AppConnWindow / 2) {
                connMaxSent = connConsumed + AppConnWindow
                pendingFrames[2].add(EncodeVarintFrame(FrameMaxData, UInt64(connMaxSent)))
                sendPending(2, false)
            }
            if (st.fin && st.data.size == 0 && st.pending.size == 0) {
                st.closed = true
                st.pending = HashMap<Int64, Array<Byte>>()
            }
            return Some(out)
        }
        return None
        } finally {
            lock.unlock()
        }
    }

    public func Poll(): Unit {
        lock.lock()
        try {
            var drained = 0
            while (drained < 512 && receiveOnce()) {
                drained += 1
            }
            pumpTls()
            retransmitExpired()
            if (ackPending2) {
                let now = DateTime.now().toUnixTimeStamp().toMilliseconds()
                if (drained >= 16 || now - lastAckSentMs >= 2) {
                    ackPending2 = false
                    lastAckSentMs = now
                    sendPending(2, false)
                }
            }
        } finally {
            lock.unlock()
        }
    }

    private func retransmitExpired(): Unit {
        let now = DateTime.now().toUnixTimeStamp().toMilliseconds()
        var level: Int64 = 0
        while (level < 3) {
            let lost = spaces[level].RetransmitExpired(now, 1000, 3)
            if (lost.size > 0) {
                congestion.OnLoss()
                for (payload in lost) {
                    pendingFrames[level].add(payload)
                }
                sendPending(level, level == 0)
            }
            level += 1
        }
    }

    private func sendInitialWithToken(token: Array<Byte>): Unit {
        // Retry 后重新发送 ClientHello（新 Initial 密钥，携带 token）。
        if (let Some(k) <- initialKeys) {
            let space = spaces[0]
            let frames = ArrayList<Byte>()
            // 重新发送已缓存的 CRYPTO（ClientHello）
            if (cryptoSendOffset[0] > 0) {
                // 无法从 TLS 再次取出，保留原 CH：从 cryptoRecv 不适用；由上层重新 Dial 更稳妥。
            }
            let pn = space.NextPacketNumber()
            var overhead: Int64 = 1 + 4 + 1 + dcid.size + 1 + scid.size + 2 + 2 + 4 + 16
            var need = 1280 - overhead - frames.size
            while (need > 0) {
                frames.add(0)
                need -= 1
            }
            var packet = SealLongPacket(0xc0, UInt32(1), dcid, scid, token, pn, frames.toArray(), k)
            sendUdp(packet)
        }
    }
}
