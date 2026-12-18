import sys

# 177A 面登记件：把 tLogTs177 同时挂进「VERIFY_ONLY=177A 单面分支」和「全量顺序调用表」。
# 两处必须成套 —— 只登记分支不入全量，全量套跑就测不到这一刀（坑 499）。
# 用法：reg177.py <main.cj>（就地改，改完由 superset.py 校验没丢任何既有面）
p = sys.argv[1]
s = open(p, encoding='utf-8').read()

block = '''    // VERIFY_ONLY=177A：重构 Step2 追加（任务 #95 定案）padTo 零装箱的逐字节等价面。
    if (env.getVariable("VERIFY_ONLY") == "177A") {
        tLogTs177()
        let pC7 = Stats.pass.load()
        let fC7 = Stats.fail.load()
        println("pass=${pC7} fail=${fC7}")
        if (fC7 > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
'''

a1 = '    // VERIFY_ONLY=176A：重构 Step2-⑥（任务 #84）ColorsEnabled'
a2 = '    tLower173()\n    tLogEnv176()\n'
assert s.count(a1) == 1, 'anchor1=%d' % s.count(a1)
assert s.count(a2) == 1, 'anchor2=%d' % s.count(a2)
s = s.replace(a1, block + a1)
s = s.replace(a2, a2 + '    tLogTs177()\n')
open(p, 'w', encoding='utf-8').write(s)
print('reg177 ok: 177A 分支 + 全量调用各 1 处')
