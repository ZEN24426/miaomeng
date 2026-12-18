#!/usr/bin/env python3
"""#83 前置静态校验：18 处 `toString() == other.toString()` 的枚举，能否安全换成 ordinal 比较。

为什么必须先跑它：ordinal 与 toString-eq **只在 toString 单射时等价**。若两个 case 返回同一字符串，
老代码判定它们相等，改成 ordinal 就变不等 —— 这是静默的语义变更，编过、跑过、面全绿也照漏（坑 503 同族）。
只读，不改树。判读：`非单射=0` 才允许统一改写；否则逐个列出来单独处置。
"""
import collections
import io
import re
import sys

ROOT = "/home/zen/MiaoMeng/miaomeng"
FILES = """src/component/process/find_process_mode.cj src/constant/adapters.cj src/constant/dns.cj
src/constant/metadata.cj src/constant/provider/interface.cj src/constant/rule.cj
src/constant/sniffer/sniffer.cj src/constant/tun.cj src/constant/tunnel.cj
src/log/level.cj src/tunnel/status.cj""".split()

RE_TO = re.compile(r'case\s+\w+\.(\w+)(?:\([^)]*\))?\s*=>\s*\n\s*return\s+"([^"]*)"')

n_eq = n_bad = n_nostr = 0
for f in FILES:
    s = io.open(f"{ROOT}/{f}", encoding="utf-8").read()
    for m in re.finditer(r"public enum (\w+)([^{]*)\{", s):
        name = m.group(1)
        i, depth = m.end(), 1
        while depth and i < len(s):
            if s[i] == "{":
                depth += 1
            elif s[i] == "}":
                depth -= 1
            i += 1
        body = s[m.end():i]
        if "operator func ==" not in body:
            continue
        n_eq += 1
        ts = re.search(r"func toString\(\): String \{(.*?)\n    \}", body, re.S)
        pairs = RE_TO.findall(ts.group(1)) if ts else []
        if len(pairs) < 2:
            n_nostr += 1
            print(f"  {name:18s} {f.split('/')[-1]:22s} 提不到 toString 映射({len(pairs)} 条) ⇒ 无法判等价，需人工看")
            continue
        dup = [k for k, c in collections.Counter(v for _, v in pairs).items() if c > 1]
        payload = bool(re.search(r"\|\s*\w+\(", body.split("func")[0]))
        flag = "非单射" if dup else "单射"
        if dup:
            n_bad += 1
        print(f"  {name:18s} {'载荷' if payload else '简单'} 成员={len(pairs):2d} "
              f"{flag}{(' 重复=' + str(dup)) if dup else ''} hashCode={'func hashCode()' in body} 约束='{m.group(2).strip()}'")
print(f"扫描 toString-eq 站点={n_eq} 非单射={n_bad} 提不到映射={n_nostr}")
if n_bad or n_nostr:
    print("⇒ ordinal 降级对这些站点不等价，必须逐个改写或保留（不得统一替换）")
    sys.exit(1)
print("⇒ 全部单射：ordinal 与 toString-eq 语义等价，可统一降级")
