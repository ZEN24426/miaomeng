package protolib.leaf

// 镜像 mihomo.constant.Metadata + adapter.inbound 里要下沉的三件。
public class Meta {
    public var name: String = ""
    public var port: UInt16 = 0
}

public type Addition = (Meta) -> Unit

public func ApplyAdditions(m: Meta, adds: Array<Addition>): Unit {
    for (a in adds) {
        a(m)
    }
}

public func WithName(n: String): Addition {
    return { m => m.name = n }
}

// 镜像 NewSocket：吃下层自己的类型 + 返回下层类型
public func NewSocket(host: String, port: UInt16, adds: Array<Addition>): Meta {
    let m = Meta()
    m.name = host
    m.port = port
    ApplyAdditions(m, [WithName("sys")])
    ApplyAdditions(m, adds)
    return m
}

// —— P4/P5/P7/P8 追加面 ——
public interface Speaker {
    public func speak(): String
}

public func SpeakThrough(s: Speaker): String {
    return s.speak()
}

public class Wrap<T> {
    private var v: T
    public init(v: T) { this.v = v }
    public func get(): T { return v }
}
