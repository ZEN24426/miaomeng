"""180A 面（任务 #107 定案：std.sync.Mutex 可重入 + 递归计数 + 属主校验）的反向对照注入器。
被测对象是 SDK 的 std.sync.Mutex，没法在它身上动刀 ⇒ 三臂都打在面自己的转发壳上
（StdMutex180 / newMutex180），每臂模拟一种"锁语义变了"的形态：

  A 换不可重入自旋锁（SpinMutex180）    ⇒ M180-A 红（持有者卡二次 lock，8s 门到点）
  B 解锁不生效且无属主校验（静默吞掉）  ⇒ M180-D + M180-E 红（两层没解开、非法 unlock 不抛）
  C 完全无互斥（lock/unlock 都成空操作）⇒ M180-B + -C + -E + -F 红（tryLock 恒真、unlock 不抛）

锚点计数非 1 即 assert 退出 ⇒ 绝不静默"注入成功"（坑 516/526）。
用法：inj180.py <A|B|C> <t_mutex180.cj>
"""
import sys

arm = sys.argv[1]
FACE = sys.argv[2]


def patch(old, new):
    s = open(FACE, encoding='utf-8').read()
    assert s.count(old) == 1, 'anchor in %s = %d (want 1)' % (FACE, s.count(old))
    open(FACE, 'w', encoding='utf-8').write(s.replace(old, new))


if arm == 'A':
    patch("    return StdMutex180()\n",
          "    return SpinMutex180()  // NC-A: 换成不可重入自旋锁\n")
elif arm == 'B':
    patch("    public func unlock(): Unit {\n        m.unlock()\n    }\n",
          "    public func unlock(): Unit {\n        // NC-B: 解锁不生效（模拟非法 unlock 被静默吞掉）\n    }\n")
elif arm == 'C':
    patch("    public func lock(): Unit {\n        m.lock()\n    }\n",
          "    public func lock(): Unit {\n        // NC-C: 不上锁（模拟无互斥）\n    }\n")
    patch("    public func unlock(): Unit {\n        m.unlock()\n    }\n",
          "    public func unlock(): Unit {\n        // NC-C: 不解锁\n    }\n")
else:
    sys.exit('unknown arm: %s' % arm)

print('injected %s' % arm)
