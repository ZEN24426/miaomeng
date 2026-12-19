#!/usr/bin/env python3
"""批 185 ⓪ 词法剥离器（#161 交付件）：把 .cj 源码转成「只剩代码」的等行号文本。

用途：R2/R3 静态哨兵（#163/#164/#165）要扫 `.lock()` / `Dial(` / IPC 符号，
而现树里 **行注释有 712 行是"代码 + 尾随注释"**、**字符串里有 81 行含 `//`**、
**块注释有 19 行**——任何按行正则的采集器都会把这些算成真命中（假红），
或反过来"见 `//` 就截断"从而吃掉 URL 串后面的真代码（假绿，更危险）。

本模块按第一腿（gen_probe161.py）实测的 Cangjie 词法实现状态机：
  行注释 `//` … 换行 | 块注释 `/* */` **可嵌套** | 普通串 `"`（`\\` 转义，不跨行）
  多行串 `\"\"\"` | raw 串 `#"..."#`（**无反斜杠转义**，`##"..."##` 不存在）
  字符字面量 `r'x'`（`r'\\''` 合法）| 插值 `${...}` 内部按代码递归保留
"""
import os
import sys

CODE = 0
LINE = 1
BLOCK = 2
STR = 3
TRIPLE = 4
RAW = 5
RUNE = 6


def strip_cj(src):
    """返回 (只含代码的等行号文本, 被剥掉的区间列表)。"""
    out = []
    removed = []
    n = len(src)
    i = 0
    state = CODE
    block_depth = 0
    start = None
    while i < n:
        if state == CODE:
            c2 = src[i:i + 2]
            if c2 == "//":
                start = i
                state = LINE
                out.append("  ")
                i += 2
            elif c2 == "/*":
                start = i
                state = BLOCK
                block_depth = 1
                out.append("  ")
                i += 2
            elif src[i:i + 3] == '"""':
                start = i
                state = TRIPLE
                out.append("   ")
                i += 3
            elif src[i:i + 2] == '#"':
                start = i
                state = RAW
                out.append("  ")
                i += 2
            elif src[i:i + 2] == "r'" and i + 2 < n:
                start = i
                state = RUNE
                out.append("  ")
                i += 2
            elif src[i] == '"':
                start = i
                state = STR
                out.append('"')
                i += 1
            elif src[i] == "\n":
                out.append("\n")
                i += 1
            else:
                out.append(src[i])
                i += 1
        elif state == LINE:
            ch = src[i]
            if ch == "\n":
                state = CODE
                removed.append(("line", start, i))
                out.append("\n")
            else:
                out.append(" " if ch != "\t" else "\t")
            i += 1
        elif state == BLOCK:
            c2 = src[i:i + 2]
            if c2 == "/*":
                block_depth += 1
                out.append("  ")
                i += 2
            elif c2 == "*/":
                block_depth -= 1
                out.append("  ")
                i += 2
                if block_depth == 0:
                    state = CODE
                    removed.append(("block", start, i))
            else:
                out.append(src[i] if src[i] == "\n" else (" " if src[i] != "\t" else "\t"))
                i += 1
        elif state == STR:
            ch = src[i]
            if ch == "\\":
                out.append(" ")                 # \" \\ \n \{ … 一律吃掉两字符
                i += 2
                continue
            if src[i:i + 2] == "${":
                out.append("${")
                i += 2
                inner, i = _strip_interp(src, i)
                out.append(inner)
                if i < n and src[i] == "}":
                    out.append("}")
                    i += 1
                continue
            if ch == '"':
                out.append('"')
                state = CODE
                removed.append(("str", start, i + 1))
                i += 1
            elif ch == "\n":                    # 不跨行：交回 CODE 让下行重开
                state = CODE
                removed.append(("str_unterminated", start, i))
                out.append("\n")
                i += 1
            else:
                out.append(" ")
                i += 1
        elif state == TRIPLE:
            if src[i:i + 3] == '"""':
                out.append('"""')
                state = CODE
                removed.append(("triple", start, i + 3))
                i += 3
            elif src[i:i + 2] == "${":
                out.append("${")
                i += 2
                inner, i = _strip_interp(src, i)
                out.append(inner)
                if i < n and src[i] == "}":
                    out.append("}")
                    i += 1
            else:
                out.append(src[i] if src[i] == "\n" else (" " if src[i] != "\t" else "\t"))
                i += 1
        elif state == RAW:
            if src[i:i + 2] == '"#':
                out.append("  ")
                state = CODE
                removed.append(("raw", start, i + 2))
                i += 2
            else:
                out.append(src[i] if src[i] == "\n" else (" " if src[i] != "\t" else "\t"))
                i += 1
        elif state == RUNE:
            if src[i] == "\\":
                out.append("  ")
                i += 2
            elif src[i] == "'":
                out.append("'")
                state = CODE
                removed.append(("rune", start, i + 1))
                i += 1
            else:
                out.append(" ")
                i += 1
    if start is not None and state != CODE:
        removed.append((("state_" + str(state)), start, n))
    return "".join(out), removed


def _strip_interp(src, i):
    """插值 ${...} 内部按代码处理：递归复用主循环到配对的 }。"""
    n = len(src)
    depth = 1
    buf = []
    while i < n and depth > 0:
        ch = src[i]
        if ch == "{":
            depth += 1
        elif ch == "}":
            depth -= 1
            if depth == 0:
                break
        buf.append(ch)
        i += 1
    text, _ = strip_cj("".join(buf))
    return text, i
