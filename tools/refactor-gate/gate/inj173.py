#!/usr/bin/env python3
# nc173 的注入器，独立成文件（坑 516 / 坑 526 的处置：源码不再穿过 shell 的双引号串）。
# 三臂各打在一个**可观测**失误上（早返回本身走哪条路径不可观测，所以那些注入预期就不红）：
#   A 扫描区间挪到小写段 ⇒ 大写再也不触发改写
#   B 早返回吐空串     ⇒ 命中快路径的输入被清空
#   C 上界闭区间写开区间 ⇒ 恰为 'Z'/'z' 的输入漏掉
# 用法：inj173.py <A|B|C> <strings.cj 绝对路径>
# 纪律：锚点计数 != 1 一律非零退出不许静默；marker 自证"落地的就是想要的字面量"。
import sys

Q = chr(34) * 2   # 空串字面量的引号，从这里拼而不是写进 shell

CASES = {
    'A': ('if (!hasAsciiIn(s, 65, 90)) {',
          'if (!hasAsciiIn(s, 91, 122)) {',
          'hasAsciiIn(s, 91, 122)'),
    'B': ('    if (!hasAsciiIn(s, 65, 90)) {\n        return s\n    }',
          '    if (!hasAsciiIn(s, 65, 90)) {\n        return ' + Q + '\n    }',
          'return ' + Q),
    'C': ('if (v >= lo && v <= hi) {',
          'if (v >= lo && v < hi) {',
          'v >= lo && v < hi'),
}


def main():
    if len(sys.argv) != 3 or sys.argv[1] not in CASES:
        print('用法：inj173.py <A|B|C> <文件>')
        return 2
    mode, path = sys.argv[1], sys.argv[2]
    old, new, marker = CASES[mode]
    try:
        src = open(path, encoding='utf-8').read()
    except OSError as exc:
        print('读不到目标文件：%s' % exc)
        return 2
    n = src.count(old)
    if n != 1:
        print('锚点出现 %d 次（须恰为 1）：%s' % (n, old.strip()[:60]))
        return 1
    patched = src.replace(old, new)
    if marker not in patched:
        print('替换结果里没有期望字面量 %s ⇒ 注入没落地' % marker)
        return 1
    open(path, 'w', encoding='utf-8').write(patched)
    print('injected %s' % mode)
    return 0


sys.exit(main())
