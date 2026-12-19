"""182A 面（任务 #70：9 处 FQN 反射向量的覆盖面）的反向对照注入器（批 179）。

注入形态统一取「**字面量与树的包名不同源**」：把 FQN 前缀串改成 Step 4 改名后的目标名
（现树还没改名 ⇒ 运行期必然失配）。这等价于真实失败模式"Step 4 漏改/改错某处字面量"。
不取"删分支"那种形态：它在真树上根本不会出现，注入它只能证明判据存在，证明不了它咬的是**前缀串**。

四臂与期望红集合（详见 records/FQN-VECTORS-70.md 第四节）：

  A marshal.cj:495  OptVal 的 marshalTyped 支 ⇒ 红 B1、B4（B4 也经 :495，红集合按可达路径算）
  B marshal.cj:575  OptVal 的 isEmptyValue 支 ⇒ 红 B3、B4（同用 FqnBox182：未设的 S 不再省略 ⇒ B4 实得 {"b":true,"s":null}）
  C structure.cj:365 **只改 FQN 半**、简单名半留着 ⇒ 只红 C1、C2
      （若 `|| qn.startsWith("OptVal<")` 真能兜底，C1 应仍绿 ⇒ 本臂红就是"A1b 死代码"结论的正证）
  D structure.cj:377 OrderedMap 的 FQN 半 ⇒ 只红 C5

为什么 A/B 两臂的锚点必须带**第二行**：`if (qn.startsWith("mihomo.common.structure.OptVal<")) {`
这一行在 marshal.cj 里出现**两次**（:495 与 :575，两条支的判据字面量相同）。
只按单行锚点注入 ⇒ count==2 直接 assert 退出（这是好事，但本批要的是两臂分开），
所以用"该行 + 其后一行"的组合锚点定住唯一处。

目标名取自 `rename-map.tsv` 现表（⚠ 不是统一降成 `mutsumi.base.*`：
`mihomo.common.structure` → `mutsumi.schema.structure`，`mihomo.common.orderedmap` → `mutsumi.base.orderedmap`）。

锚点计数非 1 即 assert 退出 ⇒ 绝不静默"注入成功"（坑 516/526）。
用法：inj182.py <A|B|C|D> <目标件路径>（A/B→src/common/json/marshal.cj，C/D→src/common/structure/structure.cj）
"""
import sys

arm = sys.argv[1]
TGT = sys.argv[2]


def patch(old, new):
    s = open(TGT, encoding='utf-8').read()
    assert s.count(old) == 1, 'anchor in %s = %d (want 1)' % (TGT, s.count(old))
    open(TGT, 'w', encoding='utf-8').write(s.replace(old, new))


if arm == 'A':
    patch('    if (qn.startsWith("mihomo.common.structure.OptVal<")) {\n'
          '        let innerTi = jsonTypeInfoByName(trimJsonSpaces(jsonInnerOf(qn)))\n',
          '    if (qn.startsWith("mutsumi.schema.structure.OptVal<")) {  // NC-A: :495 前缀与树不同源\n'
          '        let innerTi = jsonTypeInfoByName(trimJsonSpaces(jsonInnerOf(qn)))\n')
elif arm == 'B':
    patch('    if (qn.startsWith("mihomo.common.structure.OptVal<")) {\n'
          '        let cti = ClassTypeInfo.of(v)\n'
          '        let isSetFn = cti.getInstanceFunction("isSet", Array<TypeInfo>())\n',
          '    if (qn.startsWith("mutsumi.schema.structure.OptVal<")) {  // NC-B: :575 前缀与树不同源\n'
          '        let cti = ClassTypeInfo.of(v)\n'
          '        let isSetFn = cti.getInstanceFunction("isSet", Array<TypeInfo>())\n')
elif arm == 'C':
    patch('        if (qn.startsWith("mihomo.common.structure.OptVal<") || qn.startsWith("OptVal<")) {\n',
          '        if (qn.startsWith("mutsumi.schema.structure.OptVal<") || qn.startsWith("OptVal<")) {  // NC-C: 只改 FQN 半，简单名半留着\n')
elif arm == 'D':
    patch('        if (qn.startsWith("mihomo.common.orderedmap.OrderedMap<") || qn.startsWith("OrderedMap<")) {\n',
          '        if (qn.startsWith("mutsumi.base.orderedmap.OrderedMap<") || qn.startsWith("OrderedMap<")) {  // NC-D: 只改 FQN 半\n')
else:
    sys.exit('unknown arm: %s' % arm)

print('injected %s -> %s' % (arm, TGT))
