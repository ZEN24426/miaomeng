package app.consumer

// 镜像 transport.smux/server.cj：**只 import mid，绝不 import leaf**。
import protolib.mid

public func Run(): Unit {
    // ① 形参位置用别名（对应 smux 的 additions: Array<inbound.Addition>）
    let adds: Array<mid.Addition> = [{ m => m.name = "from-consumer" }, { m => m.port = 8080 }]
    // ② 调 mid 的壳，拿回 leaf.Meta 却不 import leaf —— 直接用推断值取字段
    let m = mid.NewSocket("h", 1, adds)
    println("P1 ${m.name}/${m.port}")
    // ③ mid 造好的别名数组传给 mid 的壳
    mid.NewSocket("k", 2, mid.Built())
    println("P1c ok")
}
