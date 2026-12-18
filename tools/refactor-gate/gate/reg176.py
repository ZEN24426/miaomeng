import sys

# 176A 面登记件：把 tLogEnv176 同时挂进「VERIFY_ONLY=176A 单面分支」和「全量顺序调用表」。
# 两处必须成套 —— 只登记分支不入全量，全量套跑就测不到这一刀（坑 499 的"前置没做齐"）。
# 用法：reg176.py <main.cj>（就地改，改完由 superset.py 校验没丢任何既有面）
p = sys.argv[1]
s = open(p, encoding='utf-8').read()

block = '''    // VERIFY_ONLY=176A：重构 Step2-⑥（任务 #84）ColorsEnabled 环境探测缓存的行为面。
    if (env.getVariable("VERIFY_ONLY") == "176A") {
        tLogEnv176()
        let pC6 = Stats.pass.load()
        let fC6 = Stats.fail.load()
        println("pass=${pC6} fail=${fC6}")
        if (fC6 > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
'''

a1 = '    // VERIFY_ONLY=175A：批 175 RULE-SET'
a2 = '    tRuleset175()\n    tLower173()\n'
assert s.count(a1) == 1, 'anchor1=%d' % s.count(a1)
assert s.count(a2) == 1, 'anchor2=%d' % s.count(a2)
s = s.replace(a1, block + a1)
s = s.replace(a2, a2 + '    tLogEnv176()\n')
open(p, 'w', encoding='utf-8').write(s)
print('reg176 ok: 176A 分支 + 全量调用各 1 处')
