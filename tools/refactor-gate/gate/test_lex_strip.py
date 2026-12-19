#!/usr/bin/env python3
"""批 185 ⓪ 第二腿：剥离器自测（双向有牙）。

每条用例同时断言两件事（缺一即恒真，坑 622）：
  MUST_KEEP —— 真代码里的哨兵必须活下来（丢了 = 假绿，最危险）
  MUST_DROP —— 注释/串里的诱饵必须消失（留了 = 假红）
另加一条**反证臂**：故意把某个 MUST_KEEP 关掉，断言该用例确实会红。
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lex_strip import strip_cj  # noqa: E402

# (名, 源码, MUST_KEEP 列表, MUST_DROP 列表)
CASES = [
    ("line.trailing",
     'let a = 1 // 尾随注释 m.lock() Dial(\n',
     ['let a = 1'], ['m.lock()', 'Dial(']),
    ("block.inline",
     'let a = 1 /* 块内 m.lock() Dial( */ + 2\n',
     ['let a = 1', '+ 2'], ['m.lock()', 'Dial(']),
    ("block.multi_then_code",
     'let a = /* 起\n中段 m.lock() Dial(\n尾段 */ let realDial = 3\n',
     ['let realDial = 3'], ['m.lock()', 'Dial(']),
    ("block.nested",
     'let a = 1 /* 外 /* 内 x.lock() */ 仍注释 y.Dial( */ let keep = 2\n',
     ['let keep = 2'], ['x.lock()', 'y.Dial(']),
    ("url.trap_keep_code",                       # 朴素"见 // 截断"会吃掉 lockM()
     'let u = "https://x.test/a" + lockM()\n',
     ['lockM()'], ['https://x.test/a']),
    ("star_in_string.trap_keep_code",            # 朴素"见 /* 进块注释"会吞掉整段后续
     'let p = "/ui/*" + realDial(1)\n',
     ['realDial(1)'], ['/ui/']),
    ("triple.string",
     'let t = """\n第一行 a.lock()\n第二行 b.Dial(\n"""\nlet keepTri = c()\n',
     ['let keepTri = c()'], ['a.lock()', 'b.Dial(']),
    ("raw.string",
     'let s = #"raw a.lock() /* 与 \\ 反斜杠 "#\nlet keepRaw = d()\n',
     ['let keepRaw = d()'], ['a.lock()']),
    ("rune.slash",
     "let c = r'/'\nlet afterRune = e()\n",
     ['let afterRune = e()'], []),
    ("rune.escaped_quote",
     "let q = r'\\''\nlet nextLock = f()\n",
     ['let nextLock = f()'], []),
    ("interp.keep_code",
     'let s = "x${y.lock()}z"\n',
     ['y.lock()'], []),
    ("interp.with_string",
     'let s = "a${"//".size}b" + keepInterp()\n',
     ['keepInterp()'], []),
    ("doc.line",
     '    /// 文档注释 m.lock() Dial(\n    let a = 1\n',
     ['let a = 1'], ['m.lock()', 'Dial(']),
    ("doc.block",
     '    /** 块文档 m.lock() */\n    let a = 1\n',
     ['let a = 1'], ['m.lock()']),
    ("comment.only.line",
     '    // 整行注释 g.lock()\n',
     [], ['g.lock()']),
    ("escaped.quote.then.comment",
     'let s = "a\\"b" // h.lock()\nlet keepEsc = i()\n',
     ['let keepEsc = i()'], ['h.lock()']),
    ("trailing.backslash",
     'let s = "a\\\\" // j.lock()\nlet keepBs = k()\n',
     ['let keepBs = k()'], ['j.lock()']),
    ("line.with.triple.in.comment",
     '    // 行注释里含三引号 """ 不应开启多行串\nlet afterTri = l()\n',
     ['let afterTri = l()'], []),
    ("block.with.apostrophe",
     "let a = 1 /* 注释里有单引号 ' 与 r'z' */ let keepApos = m()\n",
     ['let keepApos = m()'], []),
]


def run(cases, break_first=False):
    bad = []
    for idx, (name, src, keep, drop) in enumerate(cases):
        code, _ = strip_cj(src)
        if break_first and idx == 0:
            keep = ["这个符号源码里根本没有_ZZZ"]
        for want in keep:
            if want not in code:
                bad.append(f"{name}: MUST_KEEP 丢失 {want!r}")
        for no in drop:
            if no in code:
                bad.append(f"{name}: MUST_DROP 残留 {no!r}")
        if len(code.splitlines()) != len(src.splitlines()):
            bad.append(f"{name}: 行号错位 {len(code.splitlines())} != {len(src.splitlines())}")
    return bad


def main():
    bad = run(CASES)
    print(f"用例 {len(CASES)} 条，断言失败 {len(bad)} 条")
    for b in bad:
        print("  FAIL " + b)
    if bad:
        return 1
    # 反证臂：把首条用例的期望改成一个不存在的符号，必须变红，
    # 否则说明"全绿"是恒真出来的（坑 489/622）。
    neg = run(CASES, break_first=True)
    if not neg:
        print("FAIL 反证臂没红 ⇒ 自测本身恒真，判据无效")
        return 1
    print(f"反证臂按预期变红（{len(neg)} 条），自测有牙")
    return 0


if __name__ == "__main__":
    sys.exit(main())
