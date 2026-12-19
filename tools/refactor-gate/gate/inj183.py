"""182A 面（任务 #70）批 180 的补臂注入器：E/F/G 动 marshal.cj，H/I 动 rawconfig.cj，J 动 structure.cj。

与 inj182.py（批 179，A/B/C/D 四臂）同一套纪律：
  * 注入形态统一取「**字面量与树的包名不同源**」，等价于 Step 4 改名那天漏改/改错某处字面量；
  * 锚点计数非 1 即 assert 退出 ⇒ 绝不静默"注入成功"（坑 516/526）；
  * 每臂留下唯一的 `// NC-<臂>` 注释，供 nc183.sh 的 landed() 自证"注上了"。

⚠ 本件的期望红集合**推翻了 records/FQN-VECTORS-70.md §六 里预记的 H/I 形态**，依据是把查表次序读了一遍：
  `structure.cj:381` 先用 `qn`（全限定名）查 `textDecoderRegistry`，**miss 才**在 `:386` 用 `target.name`（简单名）再查。
  于是：
    H 臂（只把 rawconfig:590/:592 两个 FQN 键改坏）⇒ C3 走 `:381` miss → `:386` 命中 :591 仍在的 "Prefix" 键 ⇒ **仍绿**；
      这不是判据没牙，而是"双保险真的生效"的正证（§六 预记 H 红 C3 是把兜底当成了死代码——
      死的是 marshal/structure 里 `startsWith("OptVal<")` 那种**前缀半**（坑 568），注册表的简单名兜底是活的，
      C4 本身就跑在 it 上）。
    I 臂（把 :591/:593 两个简单名键改坏）⇒ C3 走 `:381` FQN 命中 ⇒ 绿；C4 用的是面自己注册的 "Tick182"，
      与 rawconfig 无关 ⇒ 也绿 ⇒ 红集合为空，与 H 同形，白占一臂。
  所以本件把 I 改成「**同改 Prefix 的两把键**」（:590 + :591）：`:381` 与 `:386` 同时落空 ⇒ 期望红 [C3]。
  再补 J 臂（把 `:386` 的兜底查键改坏）⇒ 期望红 [C4]：否则 C4 的绿说不清是走 `:386` 还是走 `:381`
  （面的本地类 qn 是 `verify.Tick182`，见 t_fqn182.cj 的 A5 读数 ⇒ 只可能走 `:386`，但这条要靠拔断来钉）。

六臂与期望（详见 nc183.sh 的 arm_set / arm_mode）：
  E marshal.cj:425  marshalTyped 的 JsonNull 支 ⇒ 红 [B2]（B2 把 j、r 写在同一条判据里）
  F marshal.cj:429  marshalTyped 的 RawJson 支   ⇒ 红 [B2]（与 E 同判据不同支，区分靠注入的是哪一臂）
  G marshal.cj:566  isEmptyValue 的 JsonNull 支  ⇒ 红 [B5]（FqnNull182 的 j 不再判空 ⇒ 键冒出）
  H rawconfig:590+592 只改两把 FQN 键            ⇒ 期望**全绿**（正证 `:386` 简单名兜底可达，双保险非冗余）
  I rawconfig:590+591 Prefix 的两把键齐改坏      ⇒ 红 [C3]（`UnmarshalInto` 落到 "type … not support" 抛错，面已包 try）
  J structure.cj:386 兜底查键改坏                ⇒ 红 [C4]（证明 C4 咬的是 `:386` 这条路）

用法：inj183.py <E|F|G|H|I|J> <目标件路径>（E/F/G→marshal.cj，H/I→rawconfig.cj，J→structure.cj）
"""
import sys

arm = sys.argv[1]
TGT = sys.argv[2]


def patch(old, new):
    s = open(TGT, encoding='utf-8').read()
    assert s.count(old) == 1, 'anchor in %s = %d (want 1)' % (TGT, s.count(old))
    open(TGT, 'w', encoding='utf-8').write(s.replace(old, new))


# marshal.cj 里 `if (qn == "mihomo.common.json.JsonNull") {` 出现两次（:425 marshalTyped、:566 isEmptyValue）
# ⇒ 单行锚点 count==2 会 assert 退出；与 inj182 的 A/B 同理，用"该行 + 后一行"定住唯一处。
JSONNULL = '    if (qn == "mihomo.common.json.JsonNull") {\n'

if arm == 'E':
    patch(JSONNULL + '        sb.append("null")\n',
          '    if (qn == "mutsumi.schema.json.JsonNull") {  // NC-E: :425 FQN 与树不同源\n'
          '        sb.append("null")\n')
elif arm == 'F':
    patch('    if (qn == "mihomo.common.json.RawJson") {\n'
          '        sb.append((v as RawJson).getOrThrow().raw)\n',
          '    if (qn == "mutsumi.schema.json.RawJson") {  // NC-F: :429 FQN 与树不同源\n'
          '        sb.append((v as RawJson).getOrThrow().raw)\n')
elif arm == 'G':
    patch(JSONNULL + '        return true\n',
          '    if (qn == "mutsumi.schema.json.JsonNull") {  // NC-G: :566 FQN 与树不同源\n'
          '        return true\n')
elif arm == 'H':
    patch('    structure.RegisterTextDecoder("mihomo.common.netip.Prefix", '
          '{ s: String => netip.MustParsePrefix(s) })\n',
          '    structure.RegisterTextDecoder("mutsumi.base.netip.Prefix", '
          '{ s: String => netip.MustParsePrefix(s) })  // NC-H: 只改 FQN 键\n')
    patch('    structure.RegisterTextDecoder("mihomo.common.netip.Addr", '
          '{ s: String => netip.MustParseAddr(s) })\n',
          '    structure.RegisterTextDecoder("mutsumi.base.netip.Addr", '
          '{ s: String => netip.MustParseAddr(s) })  // NC-H: 只改 FQN 键\n')
elif arm == 'I':
    patch('    structure.RegisterTextDecoder("mihomo.common.netip.Prefix", '
          '{ s: String => netip.MustParsePrefix(s) })\n',
          '    structure.RegisterTextDecoder("mutsumi.base.netip.Prefix", '
          '{ s: String => netip.MustParsePrefix(s) })  // NC-I: 两把键齐改坏\n')
    patch('    structure.RegisterTextDecoder("Prefix", '
          '{ s: String => netip.MustParsePrefix(s) })\n',
          '    structure.RegisterTextDecoder("netip.Prefix", '
          '{ s: String => netip.MustParsePrefix(s) })  // NC-I: 两把键齐改坏\n')
elif arm == 'J':
    patch('        if (textDecoderRegistry.contains(target.name)) {\n',
          '        if (textDecoderRegistry.contains("${target.name}Broken")) {  // NC-J: 兜底查键改坏\n')
else:
    sys.exit('unknown arm: %s' % arm)

print('injected %s -> %s' % (arm, TGT))
