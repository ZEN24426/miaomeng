package protolib.mid

import protolib.leaf

// P4 接口别名 / P5 类别名（要走构造器）/ P8 泛型实例别名
public type Speaker = leaf.Speaker
public type Meta = leaf.Meta
public type MetaWrap = leaf.Wrap<leaf.Meta>

// P7 反向：mid 自己的类 implements 来自 leaf 的接口（经 mid 别名）
public class Local <: Speaker {
    public func speak(): String {
        return "local-via-alias"
    }
}

// P7 的壳：mid 把 leaf 的函数转发出去，参数用 mid 的接口别名
public func Speak(x: Speaker): String {
    return leaf.SpeakThrough(x)
}
