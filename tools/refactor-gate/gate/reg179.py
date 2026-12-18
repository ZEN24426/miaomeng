"""179A 面登记件（照 reg177 的成套口径）：把 tLogs179 同时挂进
  ① VERIFY_ONLY=179A 单面分支（nc179.sh 的 face() 走这条）
  ② 全量顺序调用表（否则全量套跑测不到这一刀，坑 499）
用法：reg179.py <check|apply|revert> <main.cj>   备份后缀 .179bak
"""
import shutil
import sys

mode = sys.argv[1]
P = sys.argv[2]
s = open(P, encoding='utf-8').read()

BLOCK = '''    // VERIFY_ONLY=179A：批 175（任务 #117①）/logs 断连必须摘订阅的端到端面。
    if (env.getVariable("VERIFY_ONLY") == "179A") {
        tLogs179()
        let pL9 = Stats.pass.load()
        let fL9 = Stats.fail.load()
        println("pass=${pL9} fail=${fL9}")
        if (fL9 > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
'''

A1 = '    // VERIFY_ONLY=178A：批 174（任务 #109/#114）reload 关旧 provider 的端到端面。\n'
# 全量表里的 4 空格缩进行；单面分支里是 8 空格缩进，'\n    t' 不会误匹配它。
A2 = '\n    tProvClose178()\n'


def patched(t):
    assert t.count(A1) == 1, 'anchor1=%d (want 1)' % t.count(A1)
    assert t.count(A2) == 1, 'anchor2=%d (want 1)' % t.count(A2)
    assert 'pL9' not in t, 'pass 计数变量名与既有面撞车'
    assert 'VERIFY_ONLY") == "179A' not in t, '179A 分支已在树里，别登记两次'
    t = t.replace(A1, BLOCK + A1)
    t = t.replace(A2, A2 + '    tLogs179()\n')
    assert t.count('tLogs179()') == 2, '登记站点=%d (want 2：分支 + 全量)' % t.count('tLogs179()')
    assert t.count('{') == t.count('}'), '花括号不配平'
    return t


if mode == 'revert':
    bak = open(P + ".179bak", encoding='utf-8').read()
    assert 'tLogs179' not in bak, "备份件形态不对"
    open(P, 'w', encoding='utf-8').write(bak)
    print("reverted from %s.179bak" % P)
    sys.exit(0)

new = patched(s)
if mode == 'check':
    print("anchor1=%d anchor2=%d 全量表调用点=%d" % (s.count(A1), s.count(A2), s.count('\n    tProvClose178()\n')))
    print("登记后 tLogs179 站点=%d（须 2）" % new.count('tLogs179()'))
    sys.exit(0)

shutil.copy2(P, P + ".179bak")
open(P, 'w', encoding='utf-8').write(new)
print("applied：179A 分支 + 全量调用各 1 处；备份 %s.179bak" % P)
