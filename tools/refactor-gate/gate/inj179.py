"""179A 面（任务 #117①：/logs 断连必须摘订阅）的反向对照注入器。独立成件（坑 516/526），
锚点计数非 1 即 assert 退出 ⇒ 绝不静默"注入成功"。

三臂各打在一个不同的承重处，缺一臂就说明那半条判据其实是空的：
  A 收尾没走 finally（还原成修前形态）      ⇒ B/C 腿红（泄漏本体）
  B UnSubscribe 不 Release 计数              ⇒ A 对照腿 + B/C 全红（钉"探针测的确实是它声称的量"）
  C Subscribe 不 Retain 计数                 ⇒ A 对照腿红（钉"对照组有牙，不是恒零"）

用法：inj179.py <A|B|C> <route.cj> <observable.cj>
"""
import sys

arm = sys.argv[1]
ROUTE = sys.argv[2]
OBS = sys.argv[3]


def patch(p, old, new):
    s = open(p, encoding='utf-8').read()
    assert s.count(old) == 1, 'anchor in %s = %d (want 1)' % (p, s.count(old))
    open(p, 'w', encoding='utf-8').write(s.replace(old, new))


if arm == 'A':
    # 只拆 finally 里的这一行；wsConn 的收尾留在原地，免得把"连接没关"混进同一条臂。
    patch(ROUTE,
          "    } finally {\n        log.UnSubscribe(sub)\n",
          "    } finally {\n        // NC-A: 收尾移出 finally（还原修前语义：循环中间抛出就跳过它）\n")
    # 顺序补一句到 try/finally 之后：修前的代码就是"写在后面"，抛异常时走不到。
    patch(ROUTE,
          "            wsConn.getOrThrow().Close()\n        }\n    }\n}\n",
          "            wsConn.getOrThrow().Close()\n        }\n    }\n    log.UnSubscribe(sub)\n}\n")
elif arm == 'B':
    patch(OBS, "            iterable.Release()\n", "            // NC-B: Release 摘除\n")
elif arm == 'C':
    patch(OBS, "        iterable.Retain()\n", "        // NC-C: Retain 摘除\n")
else:
    sys.exit('unknown arm: %s' % arm)

print('injected %s' % arm)
