#!/usr/bin/env python3
"""入树链的「登记超集」自检：拷贝 main.cj 之后，旧文件里的每条全量面调用都必须还在。

为什么单独一个文件：这段逻辑原先嵌在 step2g.sh 的 `run "…<<'PY' … PY"` 里，嵌套 heredoc 的引号
被 shell 剥掉后 `\\w` 变成非法语法 —— 判据本身坏了就会把「检查通过」当成事实（坑 487/489 同族）。
"""
import re
import sys

call = lambda t: set(re.findall(r"^    (t\w+)\(\)$", t, re.M))          # 扁平全量列表（4 空格）
only = lambda t: set(re.findall(r'VERIFY_ONLY"\) == "(\d+\w?)"', t))     # 单跑分支


def main():
    if len(sys.argv) != 3:
        raise SystemExit("用法：superset.py <旧 main.cj> <新 main.cj>")
    old = open(sys.argv[1], encoding="utf-8").read()
    new = open(sys.argv[2], encoding="utf-8").read()
    co, cn = call(old), call(new)
    lo, ln = only(old), only(new)
    lost = sorted(co - cn) + sorted(lo - ln)
    if lost:
        print(f"FAIL 全量列表/单跑分支丢了登记 ⇒ {lost}")
        return 1
    print(f"  全量面 {len(co)} ⇒ {len(cn)} 条，VERIFY_ONLY 分支 {len(lo)} ⇒ {len(ln)} 条，无丢失")
    return 0


sys.exit(main())
