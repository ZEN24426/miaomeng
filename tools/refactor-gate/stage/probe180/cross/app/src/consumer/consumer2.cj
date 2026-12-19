package app.consumer

// 仍然**只 import mid**，绝不 import leaf。
import protolib.mid

public func Run2(): Unit {
    // P5 穿过别名调用下层类的构造器 + 写字段
    let m = mid.Meta()
    m.name = "alias-new"
    // P4/P8 泛型实例别名：mid 侧没有暴露构造器，这里只验类型名可解析
    // P7 把 mid 定义的、实现 leaf 接口的类交给 leaf 的函数吃（经 mid 壳）
    let loc = mid.Local()
    println("P457 ${m.name} / ${mid.Speak(loc)}")
}
