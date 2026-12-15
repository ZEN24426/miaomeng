package mihomo.common.atomic

import std.sync.{AtomicBool, AtomicInt32, AtomicInt64, AtomicUInt32, AtomicUInt64, Mutex}

public func NewBool(val: Bool): AtomicBool {
    return AtomicBool(val)
}

public func NewInt32(val: Int32): AtomicInt32 {
    return AtomicInt32(val)
}

public func NewInt64(val: Int64): AtomicInt64 {
    return AtomicInt64(val)
}

public func NewUint32(val: UInt32): AtomicUInt32 {
    return AtomicUInt32(val)
}

public func NewUint64(val: UInt64): AtomicUInt64 {
    return AtomicUInt64(val)
}

public func NewUintptr(val: UInt64): AtomicUInt64 {
    return AtomicUInt64(val)
}

public class Pointer<T> {
    private let m: Mutex
    private var value: Option<T>

    public init() {
        m = Mutex()
        value = Option<T>.None
    }

    public init(v: T) {
        m = Mutex()
        value = Some(v)
    }

    public func Load(): Option<T> {
        m.lock()
        let cur = value
        m.unlock()
        return cur
    }

    public func Store(v: T): Unit {
        m.lock()
        value = Some(v)
        m.unlock()
    }

    public func StoreNone(): Unit {
        m.lock()
        value = Option<T>.None
        m.unlock()
    }

    public func Swap(new: T): Option<T> {
        m.lock()
        let old = value
        value = Some(new)
        m.unlock()
        return old
    }
}

public func NewPointer<T>(v: T): Pointer<T> {
    return Pointer<T>(v)
}
