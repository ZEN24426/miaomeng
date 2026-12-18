import sys

# 177A 面的反向对照注入器（独立成件，坑 516/526）：把 log.cj 里新写的零装箱 padTo 改坏，
# 三条臂各自对应面里的一类判据。锚点计数非 1 即 exit 3 ⇒ 绝不静默"注入成功"。
# 用法：inj177.py <A|B|C> <log.cj>
arm, p = sys.argv[1], sys.argv[2]
s = open(p, encoding='utf-8').read()

ZEROS = '''    var z = width - digits
    while (z > 0) {
        sb.append("0")
        z -= 1
    }
    sb.append(v)'''

if arm == 'A':      # 删掉补零（恒假）⇒ 凡有前导 0 的样本全红
    new = '''    var z = width - digits
    while (z > 0 && false) {
        sb.append("0")
        z -= 1
    }
    sb.append(v)'''
elif arm == 'B':    # 纳秒宽度 9 写成 6 ⇒ 纳秒段红
    new = None
else:               # C：先写数字再补零 ⇒ 长度对、内容错
    new = '''    sb.append(v)
    var z2 = width - digits
    while (z2 > 0) {
        sb.append("0")
        z2 -= 1
    }'''

if arm == 'B':
    old = 'padTo(sb, dt.nanosecond, 9)'
    rep = 'padTo(sb, dt.nanosecond, 6)'
else:
    old = ZEROS
    rep = new

assert s.count(old) == 1, 'anchor(%s)=%d' % (arm, s.count(old))
s = s.replace(old, rep)
open(p, 'w', encoding='utf-8').write(s)
print('inj177 %s ok' % arm)
