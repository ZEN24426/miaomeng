#!/usr/bin/env python3
"""nc175.sh 的注入器（单独成文件，别嵌进 shell 的 heredoc 里）。

为什么单独一个文件：上一版把这段逻辑写成 `run "…<<'PY' … PY"` 的嵌套 heredoc，外层 shell 在双引号里
把 python 源码中的 `""` 当成"关闭再重开引号"吃掉了 ⇒ 锚点 `return (false, "")` 变成 `return (false, )`，
NC-B 于是从未执行，看起来像"注入没让面变红"其实是判据本身坏了（坑 487/489 同族）。

用法：inj175.py <A|B|C|D>
  A 读侧恒 None（复刻 #86 修复前 GetTunnel() 零调用点的形状） → provider.cj
  B 未命中分支翻成放行                                        → rule_set.cj
  C 删掉 isSrc 的对称 SwapSrcDst                              → rule_set.cj
  D noResolveIP 不再屏蔽解析回调                               → rule_set.cj
"""
import sys

PROV = '/home/zen/MiaoMeng/miaomeng/src/rules/provider/provider.cj'
RSET = '/home/zen/MiaoMeng/miaomeng/src/rules/provider/rule_set.cj'

LOOKUP = "    return providersRef.load().get(name)"
LOOKUP_HOT = "    return None"

MISSED = '''        if (providerOpt.isNone()) {
            return (false, "")
        }'''
MISSED_HOT = '''        if (providerOpt.isNone()) {
            return (true, adapterV)
        }'''

SWAPBACK = '''        let m = provider.Match(metadata, h)
        if (isSrc) {
            metadata.SwapSrcDst() // 对齐 Go defer SwapSrcDst
        }
'''
SWAPBACK_HOT = "        let m = provider.Match(metadata, h)\n"

NORESOLVE = '''        } else if (noResolveIP) {
            h = constant.RuleMatchHelper(None, helper.FindProcess, helper.CheckPassRule)
        }'''
NORESOLVE_HOT = '''        } else if (noResolveIP) {
            h = constant.RuleMatchHelper(helper.ResolveIP, helper.FindProcess, helper.CheckPassRule)
        }'''

CASES = {
    'A': (PROV, LOOKUP, LOOKUP_HOT),
    'B': (RSET, MISSED, MISSED_HOT),
    'C': (RSET, SWAPBACK, SWAPBACK_HOT),
    'D': (RSET, NORESOLVE, NORESOLVE_HOT),
}


def main():
    if len(sys.argv) != 2 or sys.argv[1] not in CASES:
        print('用法：inj175.py <A|B|C|D>', file=sys.stderr)
        return 2
    path, old, new = CASES[sys.argv[1]]
    s = open(path, encoding='utf-8').read()
    n = s.count(old)
    if n != 1:
        # 锚点丢了一定要出声：静默放行会让"注入未执行"被读成"注入不红 ⇒ 判据没牙"（坑 489）。
        print(f'FAIL 锚点出现 {n} 次（应为 1）于 {path}：{old.strip()[:60]!r}', file=sys.stderr)
        return 1
    open(path, 'w', encoding='utf-8').write(s.replace(old, new))
    print('injected', sys.argv[1])
    return 0


if __name__ == '__main__':
    sys.exit(main())
