package mihomo.constant.provider

import std.collection.HashMap

import mihomo.common.context
import mihomo.common.utils
import mihomo.constant

type VehicleTypeT = VehicleType

public enum VehicleType {
    File | HTTP | Compatible | Inline

    public func toString(): String {
        match (this) {
            case VehicleType.File =>
                return "File"
            case VehicleType.HTTP =>
                return "HTTP"
            case VehicleType.Compatible =>
                return "Compatible"
            case VehicleType.Inline =>
                return "Inline"
        }
    }

    public operator func ==(other: VehicleType): Bool {
        return toString() == other.toString()
    }

    public operator func !=(other: VehicleType): Bool {
        return toString() != other.toString()
    }
}

public interface Vehicle {
    func Read(ctx: context.Context, oldHash: utils.HashType): (Array<Byte>, utils.HashType)
    func Write(buf: Array<Byte>): Unit
    func Path(): String
    func Url(): String
    func Proxy(): String
    func Type(): VehicleType
}

public enum ProviderType {
    Proxy | Rule

    public func toString(): String {
        match (this) {
            case ProviderType.Proxy =>
                return "Proxy"
            case ProviderType.Rule =>
                return "Rule"
        }
    }

    public operator func ==(other: ProviderType): Bool {
        return toString() == other.toString()
    }

    public operator func !=(other: ProviderType): Bool {
        return toString() != other.toString()
    }
}

public interface Provider {
    func Name(): String
    func VehicleType(): VehicleTypeT
    func Type(): ProviderType
    func Initial(): Unit
    func Update(): Unit
}

public interface ProxyProvider <: Provider {
    func Proxies(): Array<constant.Proxy>
    func Count(): Int64
    func Touch(): Unit
    func HealthCheck(): Unit
    func Version(): UInt32
    func RegisterHealthCheckTask(url: String, expectedStatus: utils.IntRanges<UInt16>, filter: String, interval: UInt64): Unit
    func HealthCheckURL(): String
}

public interface RuleProvider <: Provider {
    func Behavior(): RuleBehavior
    func Count(): Int64
    func Match(metadata: constant.Metadata, helper: constant.RuleMatchHelper): Bool
    func Strategy(): Any
}

public enum RuleBehavior {
    Domain | IPCIDR | Classical

    public func toString(): String {
        match (this) {
            case RuleBehavior.Domain =>
                return "Domain"
            case RuleBehavior.IPCIDR =>
                return "IPCIDR"
            case RuleBehavior.Classical =>
                return "Classical"
        }
    }

    public operator func ==(other: RuleBehavior): Bool {
        return toString() == other.toString()
    }

    public operator func !=(other: RuleBehavior): Bool {
        return toString() != other.toString()
    }

    public func Byte(): UInt8 {
        match (this) {
            case RuleBehavior.Domain =>
                return 0
            case RuleBehavior.IPCIDR =>
                return 1
            case RuleBehavior.Classical =>
                return 2
        }
    }
}

public func ParseBehavior(s: String): RuleBehavior {
    match (s) {
        case "domain" =>
            return RuleBehavior.Domain
        case "ipcidr" =>
            return RuleBehavior.IPCIDR
        case "classical" =>
            return RuleBehavior.Classical
        case _ =>
            throw IllegalArgumentException("unsupported behavior type: ${s}")
    }
}

public enum RuleFormat {
    YamlRule | TextRule | MrsRule

    public func toString(): String {
        match (this) {
            case RuleFormat.YamlRule =>
                return "YamlRule"
            case RuleFormat.TextRule =>
                return "TextRule"
            case RuleFormat.MrsRule =>
                return "MrsRule"
        }
    }

    public operator func ==(other: RuleFormat): Bool {
        return toString() == other.toString()
    }

    public operator func !=(other: RuleFormat): Bool {
        return toString() != other.toString()
    }
}

public func ParseRuleFormat(s: String): RuleFormat {
    match (s) {
        case "" =>
            return RuleFormat.YamlRule
        case "yaml" =>
            return RuleFormat.YamlRule
        case "text" =>
            return RuleFormat.TextRule
        case "mrs" =>
            return RuleFormat.MrsRule
        case _ =>
            throw IllegalArgumentException("unsupported format type: ${s}")
    }
}

public interface Tunnel {
    func Providers(): HashMap<String, ProxyProvider>
    func RuleProviders(): HashMap<String, RuleProvider>
    func RuleUpdateCallback(): utils.Callback<RuleProvider>
}
