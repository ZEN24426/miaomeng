// 降级方案：ordinal 比较（零分配），语义与 toString-eq 等价（每个 case 的字符串本来就互不相同）。
import std.collection.*
enum P6 <: Equatable<P6> & Hashable {
    TLS | HTTP | QUIC
    func ordinal(): Int64 {
        match (this) {
            case P6.TLS => 0
            case P6.HTTP => 1
            case P6.QUIC => 2
        }
    }
    public operator func ==(other: P6): Bool {
        return ordinal() == other.ordinal()
    }
    public operator func !=(other: P6): Bool {
        return ordinal() != other.ordinal()
    }
    public func hashCode(): Int64 {
        return ordinal()
    }
}
main() {
    let m = HashMap<P6, Int64>()
    m[P6.TLS] = 1
    println(P6.TLS == P6.TLS)
    println(P6.TLS == P6.HTTP)
    println(P6.TLS != P6.QUIC)
    println(m.contains(P6.TLS))
}
