package mihomo.common.observable

import std.collection.ArrayList
import std.sync.{MultiConditionMonitor, ConditionID}

public class Iterable<T> {
    private let mon: MultiConditionMonitor = MultiConditionMonitor()
    private let cid: ConditionID
    private let items: ArrayList<T> = ArrayList<T>()
    private var closed: Bool = false

    public init() {
        mon.lock()
        cid = mon.newCondition()
        mon.unlock()
    }

    public func Add(item: T): Unit {
        mon.lock()
        if (closed) {
            mon.unlock()
            return
        }
        items.add(item)
        mon.notify(cid)
        mon.unlock()
    }

    public func Close(): Unit {
        mon.lock()
        closed = true
        mon.notifyAll(cid)
        mon.unlock()
    }

    public func Take(): Option<T> {
        mon.lock()
        while (items.size == 0 && !closed) {
            mon.wait(cid)
        }
        if (items.size == 0) {
            mon.unlock()
            return None
        }
        let it = items.remove(at: 0)
        mon.unlock()
        return Some(it)
    }

    public func Poll(): Option<T> {
        mon.lock()
        if (items.size == 0) {
            mon.unlock()
            return None
        }
        let it = items.remove(at: 0)
        mon.unlock()
        return Some(it)
    }
}

public class Subscriber<T> {
    private let mon: MultiConditionMonitor = MultiConditionMonitor()
    private let cid: ConditionID
    private let buffer: ArrayList<T> = ArrayList<T>()
    private var closed: Bool = false
    var retired: Bool = false

    init() {
        mon.lock()
        cid = mon.newCondition()
        mon.unlock()
    }

    func Emit(item: T): Unit {
        mon.lock()
        if (closed) {
            mon.unlock()
            return
        }
        buffer.add(item)
        mon.notify(cid)
        mon.unlock()
    }

    func Take(): Option<T> {
        mon.lock()
        while (buffer.size == 0 && !closed) {
            mon.wait(cid)
        }
        if (buffer.size == 0) {
            mon.unlock()
            return None
        }
        let it = buffer.remove(at: 0)
        mon.unlock()
        return Some(it)
    }

    func Poll(): Option<T> {
        mon.lock()
        if (buffer.size == 0) {
            mon.unlock()
            return None
        }
        let it = buffer.remove(at: 0)
        mon.unlock()
        return Some(it)
    }

    func Close(): Unit {
        mon.lock()
        closed = true
        mon.notifyAll(cid)
        mon.unlock()
    }
}

public class Subscription<T> {
    let subscriber: Subscriber<T>

    init(subscriber: Subscriber<T>) {
        this.subscriber = subscriber
    }

    public func Take(): Option<T> {
        return subscriber.Take()
    }

    public func Poll(): Option<T> {
        return subscriber.Poll()
    }
}

public class Observable<T> {
    private let iterable: Iterable<T>
    private let listeners: ArrayList<Subscriber<T>>
    private let mutex: MultiConditionMonitor = MultiConditionMonitor()
    private var done: Bool

    public init(iterable: Iterable<T>) {
        this.iterable = iterable
        listeners = ArrayList<Subscriber<T>>()
        done = false
        spawn {
            process()
        }
    }

    private func process(): Unit {
        while (true) {
            match (iterable.Take()) {
                case Some(item) =>
                    mutex.lock()
                    for (sub in listeners) {
                        sub.Emit(item)
                    }
                    mutex.unlock()
                case None =>
                    close()
                    return
            }
        }
    }

    private func close(): Unit {
        mutex.lock()
        done = true
        for (sub in listeners) {
            sub.Close()
        }
        mutex.unlock()
    }

    public func Subscribe(): Subscription<T> {
        mutex.lock()
        if (done) {
            mutex.unlock()
            throw Exception("observable is closed")
        }
        let subscriber = Subscriber<T>()
        listeners.add(subscriber)
        mutex.unlock()
        return Subscription<T>(subscriber)
    }

    public func UnSubscribe(sub: Subscription<T>): Unit {
        mutex.lock()
        let subber = sub.subscriber
        subber.retired = true
        listeners.removeIf { s =>
            s.retired
        }
        mutex.unlock()
        subber.Close()
    }
}
