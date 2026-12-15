package mihomo.adapter.inbound

// 对齐 mihomo adapter/inbound/packet.go。

import mihomo.common.net
import mihomo.constant
import mihomo.transport.socks5

// NewPacket：PacketAdapter 生成器（UDP 入站）。
public func NewPacket(target: socks5.Addr, packet: constant.UDPPacket, source: constant.Type,
    additions: Array<Addition>): (constant.UDPPacket, constant.Metadata) {
    let metadata = parseSocksAddr(target)
    metadata.NetWork = constant.NetWork.UDP
    metadata.Type = source
    metadata.RawSrcAddr = packet.LocalAddr()
    if (let Some(ua) <- metadata.UDPAddr()) {
        let dst: net.Addr = ua
        metadata.RawDstAddr = Some(dst)
    }
    ApplyAdditions(metadata, [WithSrcAddr(packet.LocalAddr())])
    if (let Some(p) <- (packet as constant.UDPPacketInAddr)) {
        ApplyAdditions(metadata, [WithInAddr(p.InAddr())])
    }
    ApplyAdditions(metadata, additions)

    return (packet, metadata)
}
