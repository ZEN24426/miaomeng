#!/usr/bin/env python3
"""#83 的 main.cj 登记器：把 174 面同时挂进「全量列表」和「VERIFY_ONLY=174A 单跑分支」。

为什么用脚本而不是手改：两处漏一处就是「面从没被执行却记了绿」（坑 489/499）；
脚本每处都断言锚点命中次数，改不动就 raise，绝不静默少登记。
输出 /home/zen/cjtmp/stage/main83.cj（不直接改仓库），入树由 step2g.sh 统一做。
"""
import io
import re
import sys

SRC = "/home/zen/MiaoMeng/verify/src/main.cj"
DST = "/home/zen/cjtmp/stage/main83.cj"
ONLY = '''    // VERIFY_ONLY=174A：重构 Step2-⑤ 枚举相等改 ordinal 的回归面（逐对：ordinal 比较 ≡ 旧的 toString 比较）。
    if (env.getVariable("VERIFY_ONLY") == "174A") {
        tEnumEq174()
        let pA10 = Stats.pass.load()
        let fA10 = Stats.fail.load()
        println("pass=${pA10} fail=${fA10}")
        if (fA10 > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
'''


def main():
    s = io.open(SRC, encoding="utf-8").read()
    if "tEnumEq174()" in s:
        print("已登记过 ⇒ 直接沿用现状")
        io.open(DST, "w", encoding="utf-8").write(s)
        return 0
    # 1) 单跑分支：插在 172A 分支之前（同一处「特殊 VERIFY_ONLY」聚集地，顺序与批次号一致）
    anchor = '    // VERIFY_ONLY=172A'
    if s.count(anchor) != 1:
        raise SystemExit(f"拒绝：172A 锚点命中 {s.count(anchor)} 次（应为 1）⇒ 单跑分支无处可插")
    s = s.replace(anchor, ONLY + anchor, 1)
    # 2) 全量列表：紧跟 tStrategy172() 的那一行调用。缩进 4 空格是扁平列表、8 空格是 172A 分支内部，
    #    不加这条区分就会命中 2 次（坑 489：登记进分支里 ⇒ 全量跑不到这条面）。
    m = list(re.finditer(r"^    tStrategy172\(\)$", s, re.M))
    if len(m) != 1:
        raise SystemExit(f"拒绝：tStrategy172() 全量调用点命中 {len(m)} 次（应为 1）⇒ 全量列表锚点不明")
    at = m[0].end()
    s = s[:at] + "\n    tEnumEq174()" + s[at:]
    if s.count("tEnumEq174()") != 2:
        raise SystemExit("拒绝：登记后 tEnumEq174() 出现次数 != 2（分支 + 全量各一次）")
    io.open(DST, "w", encoding="utf-8").write(s)
    print(f"写出 {DST}（分支 1 + 全量 1）")
    return 0


sys.exit(main())
