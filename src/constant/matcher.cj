package mihomo.constant

import mihomo.common.netip

public interface DomainMatcher {
    func MatchDomain(domain: String): Bool
}

public interface IpMatcher {
    func MatchIp(ip: netip.Addr): Bool
}
