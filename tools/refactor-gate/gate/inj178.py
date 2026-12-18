import sys

# 178A 面（批 174：reload 关旧 provider）的反向对照注入器。独立成件（坑 516/526），
# 锚点计数非 1 即 assert 失败退出 ⇒ 绝不静默"注入成功"。
# 三条臂各打在这一刀的三个不同承重处，缺一臂就有一条判据其实没牙：
#   A 调用点没接上（关旧逻辑根本没跑）  ⇒ 期望 B 腿红
#   B 身份判定写死成"同名就关"（会杀在用对象）⇒ 期望 C 腿红
#   C 身份戳失效（恒发 0，新旧同号）      ⇒ 期望 B 腿红
# 用法：inj178.py <A|B|C> <executor.cj> <interface.cj>
arm = sys.argv[1]
EX = sys.argv[2]
IF = sys.argv[3]


def patch(p, old, new):
    s = open(p, encoding='utf-8').read()
    assert s.count(old) == 1, 'anchor in %s = %d (want 1)' % (p, s.count(old))
    open(p, 'w', encoding='utf-8').write(s.replace(old, new))


if arm == 'A':
    patch(EX,
          '        closeStale(staleProviders, cfg.Providers)\n'
          '        closeStale(staleRuleProviders, cfg.RuleProviders)',
          '        // NC-A: closeStale call removed\n'
          '        // NC-A: closeStale call removed')
elif arm == 'B':
    patch(EX, 'if (oldPv.Serial() != newPv.Serial()) {', 'if (true) {')
elif arm == 'C':
    patch(IF, 'return providerSerial.fetchAdd(1)', 'return UInt64(0)')
else:
    sys.exit('unknown arm: %s' % arm)

print('injected %s' % arm)
