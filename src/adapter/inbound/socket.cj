package mihomo.adapter.inbound

// 对齐 mihomo adapter/inbound/socket.go。

import mihomo.common.net
import mihomo.constant
import mihomo.transport.socks5

// NewSocket：接收 TCP 入站，返回 (Conn, Metadata)。
public func NewSocket(target: socks5.Addr, conn: net.Conn, source: constant.Type,
    additions: Array<Addition>): (net.Conn, constant.Metadata) {
    let metadata = parseSocksAddr(target)
    metadata.NetWork = constant.NetWork.TCP
    metadata.Type = source
    ApplyAdditions(metadata, [WithSrcAddr(conn.RemoteAddr()), WithInAddr(conn.LocalAddr())])
    ApplyAdditions(metadata, additions)
    return (conn, metadata)
}
