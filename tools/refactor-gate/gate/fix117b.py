"""批 175 工单 #117① 的配套探针（observable.cj + log.cj）。

为什么探针要挂在 `Iterable.subs` 而不是 `Observable.listeners.size`：
  · `listeners` 是 ArrayList，读它要在 `mutex` 临界区里 ⇒ 会给 G1 的 `.lock()` 站点计数添一条，
    而 #117 恰恰是"锁站点不该增加"的那批工作。
  · `subs` 是 `AtomicInt64`（observable.cj:15），Subscribe 走 `iterable.Retain()`(:200)、
    UnSubscribe 走 `iterable.Release()`(:214) ⇒ 它与 listeners 一一对应；
    而且它**正是 #80 零锁短路 `Add` 里判的 `subs.load() == 0`** 那个数——面直接钉"短路能否恢复"，
    不是旁证。原子读，零新增锁。

机制与 #114 的 `Closed()` 同源：不给可观测点，回归面就退化成 sleep+翻日志，NC 永远变不了红。

用法：fix117b.py <check|apply|revert> <observable.cj> <log.cj>
"""
import shutil
import sys

mode = sys.argv[1]
OBS = sys.argv[2]
LOG = sys.argv[3]

PROBE_ITER = """    // 只读探针：当前"有人在听"的计数。原子读、不取 mon 锁 ⇒ 探针本身不会新增持锁站点。
    // 语义是"已订阅且未摘除"，不是"已收到事件"；与 Add 的零锁短路判的是同一个数。
    public func Retained(): Int64 {
        return subs.load()
    }

"""
PROBE_OBS = """    // SubscriberCount：live 订阅者数（经由 iterable 的原子计数，见 Iterable.Retained）。
    // 为 verify 面 t_logs179 而设——/logs 断连回收的判据必须是这个数回落，而不是"纤程变少"。
    public func SubscriberCount(): Int64 {
        return iterable.Retained()
    }

"""
PROBE_LOG = """// SubscriberCount：当前控制器日志订阅者数量（与 #80 零锁短路判的 subs 同一个数）。
// 探针为 t_logs179 面而设（机制同 #114 的 Closed()）：没有它，"断连必须摘订阅"就只能 sleep+翻日志，
// 反向对照 NC 永远红不了。
public func SubscriberCount(): Int64 {
    return logSource.SubscriberCount()
}

"""

# (文件, 锚点, 插入位置)
INS = [
    (OBS, "    public func Close(): Unit {\n        mon.lock()\n        closed = true\n", PROBE_ITER),
    (OBS, "    public func Subscribe(): Subscription<T> {", PROBE_OBS),
    (LOG, "public func Subscribe(): observable.Subscription<Event> {", PROBE_LOG),
]


def load(p):
    return open(p, encoding='utf-8').read()


if mode == 'revert':
    for p in (OBS, LOG):
        bak = load(p + ".117bbak")
        assert "Retained()" not in bak and "SubscriberCount" not in bak, "备份件形态不对: " + p
        open(p, 'w', encoding='utf-8').write(bak)
    print("reverted %s %s" % (OBS, LOG))
    sys.exit(0)

texts = {OBS: load(OBS), LOG: load(LOG)}
for p, anchor, ins in INS:
    n = texts[p].count(anchor)
    if mode == 'check':
        print("%-14s 锚点=%d 探针已在=%s" % (p.split('/')[-1], n, ("Retained()" in texts[p] or "SubscriberCount" in texts[p])))
        continue
    assert n == 1, 'anchor in %s = %d (want 1)' % (p, n)
    texts[p] = texts[p].replace(anchor, ins + anchor, 1)

if mode == 'check':
    sys.exit(0)

lock_before = load(OBS).count(".lock()") + load(LOG).count(".lock()")
for p in (OBS, LOG):
    shutil.copy2(p, p + ".117bbak")
    open(p, 'w', encoding='utf-8').write(texts[p])
lock_after = texts[OBS].count(".lock()") + texts[LOG].count(".lock()")
assert lock_before == lock_after, "G1 口径：探针不该新增 .lock() 站点 %d -> %d" % (lock_before, lock_after)
print("applied；.lock() 站点 %d -> %d（须相等）" % (lock_before, lock_after))
