package mihomo.adapter.inbound

// 对齐 mihomo adapter/inbound/util.go。
// 差异：parseHTTPAddr 上游收 *http.Request（net/http 依赖），MiaoMeng 无
// http 栈 [-]，改为收 host/port 两个文本参数（调用侧 listener/http 自行从
// 请求行/URL 提取）；其余语义（FQDN 尾点裁剪、默认端口 80、SetRemoteAddress）一致。

import mihomo.common.net
import mihomo.common.netip
import mihomo.constant
import mihomo.transport.socks5

func trimFQDN(host: String): String {
    var h = host
    while (h.endsWith(".")) {
        let arr = h.toArray()
        h = String.fromUtf8(arr[0..arr.size - 1])
    }
    return h
}

public func parseSocksAddr(target: socks5.Addr): constant.Metadata {
    let metadata = constant.Metadata()
    let t = target.B

    match (t[0]) {
        case atyp =>
            if (atyp == socks5.AtypDomainName) {
                // Convert before arithmetic so long domain lengths cannot overflow a byte.
                let domainEnd = 2 + Int64(t[1])
                // trim for FQDN
                metadata.Host = trimFQDN(String.fromUtf8(t[2..domainEnd]))
                metadata.DstPort = UInt16((Int64(t[domainEnd]) << 8) | Int64(t[domainEnd + 1]))
            } else if (atyp == socks5.AtypIPv4) {
                metadata.DstIP = netip.AddrFrom4(t[1..1 + 4])
                metadata.DstPort = UInt16((Int64(t[5]) << 8) | Int64(t[6]))
            } else if (atyp == socks5.AtypIPv6) {
                metadata.DstIP = netip.AddrFrom16(t[1..1 + 16])
                metadata.DstPort = UInt16((Int64(t[17]) << 8) | Int64(t[18]))
            }
    }
    metadata.DstIP = metadata.DstIP.Unmap()

    return metadata
}

// parseHTTPAddr：host/port → Metadata（上游收 http.Request 的适配版）。
public func parseHTTPAddr(host: String, port: String): constant.Metadata {
    var portV = port
    if (portV == "") {
        portV = "80"
    }

    // trim FQDN (#737)
    let metadata = constant.Metadata()
    metadata.SetRemoteAddress(net.JoinHostPort(trimFQDN(host), portV))
    return metadata
}

func prefixesContains(prefixes: Array<netip.Prefix>, addr: netip.Addr): Bool {
    if (prefixes.size == 0) {
        return false
    }
    if (!addr.IsValid()) {
        return false
    }
    let a = addr.Unmap() // Prefix.Contains 对带 zone 的 IPv6 返回 false，此处统一剥离
    for (prefix in prefixes) {
        if (prefix.Contains(a)) {
            return true
        }
    }
    return false
}
