package protolib.mid

// 镜像"下沉后仍留在 adapter.inbound 的那一腿"：只留别名 + 转调壳。
import protolib.leaf

// ① 类型别名再导出（批 177 在 constant/auth.cj 用过，本探针验函数类型是否同样成立）
public type Addition = leaf.Addition

// ② 函数转调壳（Cangjie 无函数别名，只能写壳；验 Array<mid.Addition> 能否直接喂给 leaf）
public func NewSocket(host: String, port: UInt16, adds: Array<Addition>): leaf.Meta {
    return leaf.NewSocket(host, port, adds)
}

// ③ 返回下层类型值的数组，能否声明成别名数组（Array 元素类型的不变性）
public func Built(): Array<Addition> {
    return [leaf.WithName("mid")]
}
