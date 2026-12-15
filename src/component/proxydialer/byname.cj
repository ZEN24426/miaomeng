package mihomo.component.proxydialer

// 对照 mihomo component/proxydialer/byname.go。
// byNameProxyDialer：按代理名在 Tunnel.Proxies() 中延迟解析代理。
// Cangjie 与 Go 差异：Go 用接口断言 tunnel.(Tunnel) 支持鸭子式扩展，
// 此处直接要求传入 proxydialer.Tunnel（constant.Tunnel + Proxies()）。

import std.collection.HashMap

import mihomo.common.context
import mihomo.common.net
import mihomo.common.netip
import mihomo.constant

// Tunnel：在 constant.Tunnel 之上暴露代理表。
public interface Tunnel <: constant.Tunnel {
    func Proxies(): HashMap<String, constant.Proxy>
}

class byNameProxyDialer <: constant.Dialer {
    private let proxyName: String
    private let tunnel: Tunnel

    init(proxyName: String, tunnel: Tunnel) {
        this.proxyName = proxyName
        this.tunnel = tunnel
    }

    public func DialContext(ctx: context.Context, network: String, address: String): net.Conn {
        let proxy = this.lookup()
        return New(proxy, true).DialContext(ctx, network, address)
    }

    public func ListenPacket(ctx: context.Context, network: String, address: String, rAddrPort: netip.AddrPort): net.PacketConn {
        let proxy = this.lookup()
        return New(proxy, true).ListenPacket(ctx, network, address, rAddrPort)
    }

    private func lookup(): constant.Proxy {
        match (this.tunnel.Proxies().get(this.proxyName)) {
            case Some(p) =>
                return p
            case None =>
                throw IllegalArgumentException("proxyName[${this.proxyName}] not found")
        }
    }
}

public func NewByName(proxyName: String, tunnel: Tunnel): constant.Dialer {
    return byNameProxyDialer(proxyName, tunnel)
}
