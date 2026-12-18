"""批 174/175 工单 #117①：/logs 断连必须摘订阅（route.cj 的 getLogs）。

为什么只改 getLogs，不顺手改 traffic / memoryHandler（逐条核过）：
  · 泄漏的前提是"循环中间抛异常 ⇒ 跳过收尾"。/logs 的收尾是 `log.UnSubscribe(sub)`——
    全仓唯一调用点，跳过一次就永久多一个 listener。
  · traffic / memoryHandler 的收尾只有 `wsConn.getOrThrow().Close()`，而 wsConn 只在 WS 分支存在；
    WS 分支的写走 wsWriteServerText **返回 Option<Exception>** 不抛 ⇒ `if (err.isSome()) break`
    正常执行、收尾到达；非 WS 分支确实会抛，但那一支根本没有 wsConn。
    ⇒ 这两条腿没有可修的收尾泄漏，它们要的是 #110 的 ctx（半开时空转）。

改法：把 while 循环整体包进 try，收尾三连搬进 finally（循环体与收尾各自 +4 缩进，
用"函数体边界"定位而不是逐行匹配——逐行匹配会漏掉 `let err = if (...) { … }` 里的表达式体）。
本 SDK 支持 try/finally 且抛出路径确实执行（实测 /home/zen/cjtmp/fin179/a.cj：
caught boom → finally ran n=11）；**没有 defer**（undeclared identifier 'defer'）。

用法：fix117.py <check|apply|show|revert> <route.cj>
"""
import shutil
import sys

mode = sys.argv[1]
P = sys.argv[2]
s = open(P, encoding='utf-8').read()

MARK_HEAD = "    let sub = log.Subscribe()\n"
MARK_LOOP = "    while (true) {\n"
MARK_CLEAN = "    log.UnSubscribe(sub)\n"
NOTE = ("    // 收尾必须走 finally：非 WS 分支的 w.WriteString / w.Flush 在连接已断时 throw\n"
        "    // WriteError（httpserver.cj:260-269），异常从循环中间逸出就会跳过顺序写在后面的\n"
        "    // UnSubscribe——它是 observable.UnSubscribe 在全仓的唯一调用点，跳过一次就永久多一个\n"
        "    // listener：之后 process() 每条日志都在 mutex 内对它 Emit，而它的 items 再无人 Take\n"
        "    // ⇒ 只增不减。面板开过一次 /logs 并异常断开，#80 的 subs==0 零锁短路就永久失效。\n")


def bounds(t):
    a = t.index(MARK_HEAD)
    loop = t.index(MARK_LOOP, a)
    clean = t.index(MARK_CLEAN, loop)
    end = t.index("\n}\n", clean) + 3          # getLogs 的收尾右括号
    return a, loop, clean, end


def patched(t):
    a, loop, clean, end = bounds(t)
    lets = t[a:loop]                            # let sub / let levelValue 两行
    body = t[loop:clean]                        # 整个 while（含其闭合 '    }'）
    tail = t[clean:end]                         # UnSubscribe + wsConn.Close + 函数收尾 '}'
    assert body.endswith("    }\n"), repr(body[-20:])
    assert tail.startswith(MARK_CLEAN) and tail.endswith("}\n"), repr(tail[:40])
    inner = tail[:-2]                           # 摘掉函数自己的右括号，它不能被 +4 缩进
    ind = lambda blk: "".join(("    " + ln if ln.strip() else ln)
                              for ln in blk.splitlines(keepends=True))
    return (t[:a] + lets + NOTE + "    try {\n" + ind(body)
            + "    } finally {\n" + ind(inner) + "    }\n}\n"
            + t[end:])


if mode == 'revert':
    assert s.count("    } finally {\n") == 1, "当前树里没有本补丁的产物，别乱还原"
    bak = open(P + ".117bak", encoding='utf-8').read()
    assert bak.count("    } finally {\n") == 0 and bak.count(MARK_CLEAN) == 1, "备份件形态不对"
    open(P, 'w', encoding='utf-8').write(bak)
    print("reverted from %s.117bak" % P)
    sys.exit(0)

new = patched(s)

if mode == 'check':
    print("锚点: let sub=%d  UnSubscribe=%d  函数收尾可定位=%s" %
          (s.count(MARK_HEAD), s.count(MARK_CLEAN),
           'yes' if bounds(s)[2] > bounds(s)[1] else 'no'))
    print("patched 后 UnSubscribe 站点=%d（须仍为 1）；新增 finally 站点=%d" %
          (new.count(MARK_CLEAN), new.count("    } finally {\n")))
    sys.exit(0)

if mode == 'show':
    a = new.index(MARK_HEAD)
    print(new[a - 200: a + 2600])
    sys.exit(0)

assert s.count(MARK_HEAD) == 1, 'let sub 锚点 = %d (want 1)' % s.count(MARK_HEAD)
assert s.count(MARK_CLEAN) == 1, 'UnSubscribe 锚点 = %d (want 1)' % s.count(MARK_CLEAN)
assert new.count(MARK_CLEAN) == 1, 'patch 后 UnSubscribe 站点漂移'
assert new.count("    } finally {\n") == 1, 'patch 后 finally 站点异常'
# 花括号必须仍然配平：第一版就是把 finally 的闭合括号漏成了函数的，diff 肉眼看过去是"对的"，
# 但编译必挂 ⇒ 结构类补丁要机检配平，不能只读 diff（坑 536 同族：不编辑了就以为成了）。
for name, txt in (('原', s), ('补丁后', new)):
    assert txt.count('{') == txt.count('}'), '%s 花括号不配平 %d/%d' % (name, txt.count('{'), txt.count('}'))
# try { 与 } finally { 各带一个左括号，} finally 与收尾的 } 各带一个右括号 ⇒ 净增应为 2/2。
assert new.count('{') - s.count('{') == 2, '左括号增量异常：%d' % (new.count('{') - s.count('{'))
assert new.count('}') - s.count('}') == 2, '右括号增量异常：%d' % (new.count('}') - s.count('}'))
shutil.copy2(P, P + ".117bak")
open(P, 'w', encoding='utf-8').write(new)
print("applied：UnSubscribe 站点=1，finally 已入；备份 %s.117bak" % P)
