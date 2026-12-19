"""181A 面（任务 #134 / #123 边 3：adapter.inbound 定义下沉 transport.socks5）的反向对照注入器。

注入点全在**仓内源码**而不是面件：本批的风险不是"判据写歪"，而是"壳写成看着对、其实换了语义"
—— Cangjie 不会替这种改动报编译错（别名/转调只消源码 import 边、不消符号边，见坑 562）。
三臂各改一处转调，模拟三种"重构手滑"的形态：

  A 壳吞掉 additions（转调传空数组）  ⇒ A181-3 红（A181-2 直连仍绿 ⇒ 差异恰好落在壳上）
  B 壳张冠李戴（WithDstAddr 转成 WithSrcAddr）⇒ A181-5 红（DstIP/DstPort 两位丢读数）
  C trimFQDN 的 while 改 if（只裁一个尾点）⇒ A181-6 红（A181-8 用单尾点输入，故不受连累）

为什么不设"拔掉别名定义"这一臂：`public type Addition = socks5.Addition` 一删，25 个 import 者
当场编译红，拿不到"判据红"的读数 ⇒ 那半条由 step181.sh 的 grep 断言 + 别名/转调壳清单点名守（坑 562）。

锚点计数非 1 即 assert 退出 ⇒ 绝不静默"注入成功"（坑 516/526）。
用法：inj181.py <A|B|C> <目标件路径>（A→adapter/inbound/socket.cj，B→adapter/inbound/addition.cj，C→transport/socks5/metadata.cj）
"""
import sys

arm = sys.argv[1]
TGT = sys.argv[2]


def patch(old, new):
    s = open(TGT, encoding='utf-8').read()
    assert s.count(old) == 1, 'anchor in %s = %d (want 1)' % (TGT, s.count(old))
    open(TGT, 'w', encoding='utf-8').write(s.replace(old, new))


if arm == 'A':
    patch("    return socks5.NewSocket(target, conn, source, additions)\n",
          "    return socks5.NewSocket(target, conn, source, [])  // NC-A: 壳吞掉 additions\n")
elif arm == 'B':
    patch("    return socks5.WithDstAddr(addr)\n",
          "    return socks5.WithSrcAddr(addr)  // NC-B: 壳张冠李戴（DstAddr 转成 SrcAddr）\n")
elif arm == 'C':
    patch("    while (h.endsWith(\".\")) {\n",
          "    if (h.endsWith(\".\")) {  // NC-C: 只裁一个尾点\n")
else:
    sys.exit('unknown arm: %s' % arm)

print('injected %s -> %s' % (arm, TGT))
