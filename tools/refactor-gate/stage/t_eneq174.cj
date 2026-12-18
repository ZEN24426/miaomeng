// 由 gate/ord83.py --gen-face 生成（勿手改：成员表来自各枚举的 toString 臂，
// 手写第二份表正是本任务要防的「两份 match 日后不同步」）。
// #83 回归面：ordinal 整数比较必须与旧的 toString 比较逐对等价，且 ordinal 两两互不相同。
package verify

import mihomo.component.process
import mihomo.constant
import mihomo.constant.provider
import mihomo.constant.sniffer
import mihomo.log
import mihomo.tunnel

public func tEnumEq174() {
    let gprocessFindProcessMode = [process.FindProcessMode.FindProcessAlways, process.FindProcessMode.FindProcessOff, process.FindProcessMode.FindProcessStrict]
    check("174.process.FindProcessMode.arity", gprocessFindProcessMode.size, 3L)
    for (i, a) in gprocessFindProcessMode.enumerate() {
        for (j, b) in gprocessFindProcessMode.enumerate() {
            check("174.process.FindProcessMode.eq-${i}-${j}", a == b, a.toString() == b.toString())
            if i != j {
                check("174.process.FindProcessMode.ne-${i}-${j}", a.ordinal() == b.ordinal(), false)
            }
        }
    }
    let gconstantAdapterType = [constant.AdapterType.Direct, constant.AdapterType.Reject, constant.AdapterType.RejectDrop, constant.AdapterType.Compatible, constant.AdapterType.Pass, constant.AdapterType.PassRule, constant.AdapterType.Rematch, constant.AdapterType.Dns, constant.AdapterType.Relay, constant.AdapterType.Selector, constant.AdapterType.Fallback, constant.AdapterType.URLTest, constant.AdapterType.LoadBalance, constant.AdapterType.Shadowsocks, constant.AdapterType.ShadowsocksR, constant.AdapterType.Snell, constant.AdapterType.Socks5, constant.AdapterType.Http, constant.AdapterType.Vmess, constant.AdapterType.Vless, constant.AdapterType.Trojan, constant.AdapterType.Hysteria, constant.AdapterType.Hysteria2, constant.AdapterType.WireGuard, constant.AdapterType.Tuic, constant.AdapterType.Ssh, constant.AdapterType.Mieru, constant.AdapterType.AnyTLS, constant.AdapterType.Sudoku, constant.AdapterType.Masque, constant.AdapterType.TrustTunnel, constant.AdapterType.ShadowQuic, constant.AdapterType.OpenVPN, constant.AdapterType.Tailscale, constant.AdapterType.ZeroTier, constant.AdapterType.EasyTier, constant.AdapterType.GostRelay]
    check("174.constant.AdapterType.arity", gconstantAdapterType.size, 37L)
    for (i, a) in gconstantAdapterType.enumerate() {
        for (j, b) in gconstantAdapterType.enumerate() {
            check("174.constant.AdapterType.eq-${i}-${j}", a == b, a.toString() == b.toString())
            if i != j {
                check("174.constant.AdapterType.ne-${i}-${j}", a.ordinal() == b.ordinal(), false)
            }
        }
    }
    let gconstantDNSMode = [constant.DNSMode.DNSNormal, constant.DNSMode.DNSFakeIP, constant.DNSMode.DNSMapping, constant.DNSMode.DNSHosts]
    check("174.constant.DNSMode.arity", gconstantDNSMode.size, 4L)
    for (i, a) in gconstantDNSMode.enumerate() {
        for (j, b) in gconstantDNSMode.enumerate() {
            check("174.constant.DNSMode.eq-${i}-${j}", a == b, a.toString() == b.toString())
            if i != j {
                check("174.constant.DNSMode.ne-${i}-${j}", a.ordinal() == b.ordinal(), false)
            }
        }
    }
    let gconstantDNSPrefer = [constant.DNSPrefer.DualStack, constant.DNSPrefer.IPv4Only, constant.DNSPrefer.IPv6Only, constant.DNSPrefer.IPv4Prefer, constant.DNSPrefer.IPv6Prefer]
    check("174.constant.DNSPrefer.arity", gconstantDNSPrefer.size, 5L)
    for (i, a) in gconstantDNSPrefer.enumerate() {
        for (j, b) in gconstantDNSPrefer.enumerate() {
            check("174.constant.DNSPrefer.eq-${i}-${j}", a == b, a.toString() == b.toString())
            if i != j {
                check("174.constant.DNSPrefer.ne-${i}-${j}", a.ordinal() == b.ordinal(), false)
            }
        }
    }
    let gconstantFilterMode = [constant.FilterMode.FilterBlackList, constant.FilterMode.FilterWhiteList, constant.FilterMode.FilterRule]
    check("174.constant.FilterMode.arity", gconstantFilterMode.size, 3L)
    for (i, a) in gconstantFilterMode.enumerate() {
        for (j, b) in gconstantFilterMode.enumerate() {
            check("174.constant.FilterMode.eq-${i}-${j}", a == b, a.toString() == b.toString())
            if i != j {
                check("174.constant.FilterMode.ne-${i}-${j}", a.ordinal() == b.ordinal(), false)
            }
        }
    }
    let gconstantAddrType = [constant.AddrType.AtypIPv4, constant.AddrType.AtypDomainName, constant.AddrType.AtypIPv6]
    check("174.constant.AddrType.arity", gconstantAddrType.size, 3L)
    for (i, a) in gconstantAddrType.enumerate() {
        for (j, b) in gconstantAddrType.enumerate() {
            check("174.constant.AddrType.eq-${i}-${j}", a == b, a.toString() == b.toString())
            if i != j {
                check("174.constant.AddrType.ne-${i}-${j}", a.ordinal() == b.ordinal(), false)
            }
        }
    }
    let gconstantNetWork = [constant.NetWork.TCP, constant.NetWork.UDP, constant.NetWork.ALLNet, constant.NetWork.InvalidNet]
    check("174.constant.NetWork.arity", gconstantNetWork.size, 4L)
    for (i, a) in gconstantNetWork.enumerate() {
        for (j, b) in gconstantNetWork.enumerate() {
            check("174.constant.NetWork.eq-${i}-${j}", a == b, a.toString() == b.toString())
            if i != j {
                check("174.constant.NetWork.ne-${i}-${j}", a.ordinal() == b.ordinal(), false)
            }
        }
    }
    let gconstantType = [constant.Type.HTTP, constant.Type.HTTPS, constant.Type.SOCKS4, constant.Type.SOCKS5, constant.Type.SHADOWSOCKS, constant.Type.SNELL, constant.Type.VMESS, constant.Type.VLESS, constant.Type.REDIR, constant.Type.TPROXY, constant.Type.TROJAN, constant.Type.TUNNEL, constant.Type.TUN, constant.Type.TUIC, constant.Type.HYSTERIA2, constant.Type.ANYTLS, constant.Type.MIERU, constant.Type.SUDOKU, constant.Type.TRUSTTUNNEL, constant.Type.SHADOWQUIC, constant.Type.INNER]
    check("174.constant.Type.arity", gconstantType.size, 21L)
    for (i, a) in gconstantType.enumerate() {
        for (j, b) in gconstantType.enumerate() {
            check("174.constant.Type.eq-${i}-${j}", a == b, a.toString() == b.toString())
            if i != j {
                check("174.constant.Type.ne-${i}-${j}", a.ordinal() == b.ordinal(), false)
            }
        }
    }
    let gproviderVehicleType = [provider.VehicleType.File, provider.VehicleType.HTTP, provider.VehicleType.Compatible, provider.VehicleType.Inline]
    check("174.provider.VehicleType.arity", gproviderVehicleType.size, 4L)
    for (i, a) in gproviderVehicleType.enumerate() {
        for (j, b) in gproviderVehicleType.enumerate() {
            check("174.provider.VehicleType.eq-${i}-${j}", a == b, a.toString() == b.toString())
            if i != j {
                check("174.provider.VehicleType.ne-${i}-${j}", a.ordinal() == b.ordinal(), false)
            }
        }
    }
    let gproviderProviderType = [provider.ProviderType.Proxy, provider.ProviderType.Rule]
    check("174.provider.ProviderType.arity", gproviderProviderType.size, 2L)
    for (i, a) in gproviderProviderType.enumerate() {
        for (j, b) in gproviderProviderType.enumerate() {
            check("174.provider.ProviderType.eq-${i}-${j}", a == b, a.toString() == b.toString())
            if i != j {
                check("174.provider.ProviderType.ne-${i}-${j}", a.ordinal() == b.ordinal(), false)
            }
        }
    }
    let gproviderRuleBehavior = [provider.RuleBehavior.Domain, provider.RuleBehavior.IPCIDR, provider.RuleBehavior.Classical]
    check("174.provider.RuleBehavior.arity", gproviderRuleBehavior.size, 3L)
    for (i, a) in gproviderRuleBehavior.enumerate() {
        for (j, b) in gproviderRuleBehavior.enumerate() {
            check("174.provider.RuleBehavior.eq-${i}-${j}", a == b, a.toString() == b.toString())
            if i != j {
                check("174.provider.RuleBehavior.ne-${i}-${j}", a.ordinal() == b.ordinal(), false)
            }
        }
    }
    let gproviderRuleFormat = [provider.RuleFormat.YamlRule, provider.RuleFormat.TextRule, provider.RuleFormat.MrsRule]
    check("174.provider.RuleFormat.arity", gproviderRuleFormat.size, 3L)
    for (i, a) in gproviderRuleFormat.enumerate() {
        for (j, b) in gproviderRuleFormat.enumerate() {
            check("174.provider.RuleFormat.eq-${i}-${j}", a == b, a.toString() == b.toString())
            if i != j {
                check("174.provider.RuleFormat.ne-${i}-${j}", a.ordinal() == b.ordinal(), false)
            }
        }
    }
    let gconstantRuleType = [constant.RuleType.Domain, constant.RuleType.DomainSuffix, constant.RuleType.DomainKeyword, constant.RuleType.DomainRegex, constant.RuleType.DomainWildcard, constant.RuleType.GEOSITE, constant.RuleType.GEOIP, constant.RuleType.SrcGEOIP, constant.RuleType.IPASN, constant.RuleType.SrcIPASN, constant.RuleType.IPCIDR, constant.RuleType.SrcIPCIDR, constant.RuleType.IPSuffix, constant.RuleType.SrcIPSuffix, constant.RuleType.SrcPort, constant.RuleType.DstPort, constant.RuleType.InPort, constant.RuleType.DSCP, constant.RuleType.InUser, constant.RuleType.InName, constant.RuleType.InType, constant.RuleType.ProcessName, constant.RuleType.ProcessPath, constant.RuleType.ProcessNameRegex, constant.RuleType.ProcessPathRegex, constant.RuleType.ProcessNameWildcard, constant.RuleType.ProcessPathWildcard, constant.RuleType.RematchName, constant.RuleType.MATCH, constant.RuleType.RuleSet, constant.RuleType.Network, constant.RuleType.Uid, constant.RuleType.SubRules, constant.RuleType.AND, constant.RuleType.OR, constant.RuleType.NOT]
    check("174.constant.RuleType.arity", gconstantRuleType.size, 36L)
    for (i, a) in gconstantRuleType.enumerate() {
        for (j, b) in gconstantRuleType.enumerate() {
            check("174.constant.RuleType.eq-${i}-${j}", a == b, a.toString() == b.toString())
            if i != j {
                check("174.constant.RuleType.ne-${i}-${j}", a.ordinal() == b.ordinal(), false)
            }
        }
    }
    let gsnifferType = [sniffer.Type.TLS, sniffer.Type.HTTP, sniffer.Type.QUIC]
    check("174.sniffer.Type.arity", gsnifferType.size, 3L)
    for (i, a) in gsnifferType.enumerate() {
        for (j, b) in gsnifferType.enumerate() {
            check("174.sniffer.Type.eq-${i}-${j}", a == b, a.toString() == b.toString())
            if i != j {
                check("174.sniffer.Type.ne-${i}-${j}", a.ordinal() == b.ordinal(), false)
                check("174.sniffer.Type.hash-${i}-${j}", a.hashCode() == b.hashCode(), false)
            }
        }
    }
    let gconstantTUNStack = [constant.TUNStack.TunGvisor, constant.TUNStack.TunSystem, constant.TUNStack.TunMixed, constant.TUNStack.TunMips]
    check("174.constant.TUNStack.arity", gconstantTUNStack.size, 4L)
    for (i, a) in gconstantTUNStack.enumerate() {
        for (j, b) in gconstantTUNStack.enumerate() {
            check("174.constant.TUNStack.eq-${i}-${j}", a == b, a.toString() == b.toString())
            if i != j {
                check("174.constant.TUNStack.ne-${i}-${j}", a.ordinal() == b.ordinal(), false)
            }
        }
    }
    let gconstantTunnelMode = [constant.TunnelMode.Global, constant.TunnelMode.Rule, constant.TunnelMode.Direct]
    check("174.constant.TunnelMode.arity", gconstantTunnelMode.size, 3L)
    for (i, a) in gconstantTunnelMode.enumerate() {
        for (j, b) in gconstantTunnelMode.enumerate() {
            check("174.constant.TunnelMode.eq-${i}-${j}", a == b, a.toString() == b.toString())
            if i != j {
                check("174.constant.TunnelMode.ne-${i}-${j}", a.ordinal() == b.ordinal(), false)
            }
        }
    }
    let glogLogLevel = [log.LogLevel.DEBUG, log.LogLevel.INFO, log.LogLevel.WARNING, log.LogLevel.ERROR, log.LogLevel.SILENT]
    check("174.log.LogLevel.arity", glogLogLevel.size, 5L)
    for (i, a) in glogLogLevel.enumerate() {
        for (j, b) in glogLogLevel.enumerate() {
            check("174.log.LogLevel.eq-${i}-${j}", a == b, a.toString() == b.toString())
            if i != j {
                check("174.log.LogLevel.ne-${i}-${j}", a.ordinal() == b.ordinal(), false)
            }
        }
    }
    let gtunnelTunnelStatus = [tunnel.TunnelStatus.Suspend, tunnel.TunnelStatus.Inner, tunnel.TunnelStatus.Running]
    check("174.tunnel.TunnelStatus.arity", gtunnelTunnelStatus.size, 3L)
    for (i, a) in gtunnelTunnelStatus.enumerate() {
        for (j, b) in gtunnelTunnelStatus.enumerate() {
            check("174.tunnel.TunnelStatus.eq-${i}-${j}", a == b, a.toString() == b.toString())
            if i != j {
                check("174.tunnel.TunnelStatus.ne-${i}-${j}", a.ordinal() == b.ordinal(), false)
            }
        }
    }
}
