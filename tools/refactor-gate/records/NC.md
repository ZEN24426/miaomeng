# 门禁记录（由 import.sh 从 /home/zen/cjtmp/gate/out 摘要，判定行勿手改）

生成时间：2026-12-19 20:59:00

> 同一条腿若出现多份（如 step2d.171.log 与 step2d.171b.log），以 mtime 最新那份为结论；
> 旧的失败轮不删，是因为坑账要引用它的现场（坑 524/526/529）—— 读记录时别把失败轮当现值。

## nc170b.log　(mtime 2026-12-18 03:03:13)
      pass=16 fail=0  fail行=0
    == NC-A：Swap 恒返回 None ⇒ A 段必须红 ==
      pass=13 fail=3  fail行=3
    == NC-B：Swap 拆成 load+store（失去原子性）⇒ D2 必须抓到重复旧值 ==
      pass=15 fail=1  fail行=1
      pass=16 fail=0  fail行=0
    NC170: OK

## nc170.log　(mtime 2026-12-18 02:22:23)
      pass=15 fail=0  fail行=0
    == NC-A：Swap 恒返回 None ⇒ A 段必须红 ==
      pass=12 fail=3  fail行=3
    == NC-B：Swap 拆成 load+store（失去原子性）⇒ D2 必须抓到重复旧值 ==
      pass=14 fail=1  fail行=1
      pass=15 fail=0  fail行=0
    NC170: OK

## nc171.log　(mtime 2026-12-18 02:42:07)
      pass=20 fail=0  fail行=0
    == NC-A：短路条件取反（有订阅者反而丢）⇒ 投递类断言必须红 ==
      pass=15 fail=5  fail行=5
    == NC-B：SetLevel 恒写 INFO ⇒ A 段级别往返必须红 ==
      pass=11 fail=9  fail行=9
    == NC-C：Retain 空转（门永远不开）⇒ 投递类断言必须红 ==
      pass=17 fail=3  fail行=3
      pass=20 fail=0  fail行=0
    NC171: OK

## nc172.log　(mtime 2026-12-18 03:12:04)
      172D.reads=6000 (>=6000) updates=400 finals=4/4 torn=0 errs=0 pass=22 fail=0   fail行=0
    == NC-A：set 空操作（写侧永不生效）⇒ Initial/Update 可见性类断言必须红 ==
      172D.reads=1200000 (>=6000) updates=400 finals=0/4 torn=0 errs=0 pass=10 fail=12   fail行=12
    == NC-B：get 钉死首个节点（读侧不刷新）⇒ 同上，但抓的是读侧 ==
      172D.reads=1200000 (>=6000) updates=400 finals=0/4 torn=0 errs=0 pass=10 fail=12   fail行=12
    == NC-C：跳过 payload fallback 分支 ⇒ 172A.payload-* 必须红（只有 payload 腿能抓） ==
      172D.reads=6000 (>=6000) updates=400 finals=4/4 torn=0 errs=0 pass=20 fail=2   fail行=2
      172D.reads=6000 (>=6000) updates=400 finals=4/4 torn=0 errs=0 pass=22 fail=0   fail行=0
    NC172: OK

## nc173.build.log　(mtime 2026-12-18 11:57:42)

## nc173.log　(mtime 2026-12-18 11:57:42)
      pass=30 fail=0  fail行=0
    == NC-A：扫描区间错到小写段 ⇒ all-upper/boundary-* 必须红 ==
      pass=23 fail=7  fail行=7
    == NC-B：早返回吐空串 ⇒ pure-lower/digits-only/fold-* 必须红 ==
      pass=20 fail=10  fail行=10
    == NC-C：上界开区间 ⇒ boundary-Z / 173B.boundary-z 必须红 ==
      pass=27 fail=3  fail行=3
      pass=30 fail=0  fail行=0
    NC173: OK

## nc175.log　(mtime 2026-12-18 08:00:03)
      pass=24 fail=0   fail行=0
    == NC-A：读侧恒 None（=修复前形态）⇒ 所有 hit 类断言必须红 ==
      pass=16 fail=8   fail行=8
    == NC-B：未命中翻成放行 ⇒ 175A.miss-*/negative、175B.replaced-ip-gone 必须红 ==
      pass=20 fail=4   fail行=4
    == NC-C：删掉 isSrc 对称 SwapSrcDst ⇒ 175C.src-swapped-back-* 必须红 ==
      pass=21 fail=3   fail行=3
    == NC-D：noResolveIP 不屏蔽解析回调 ⇒ 175C.no-resolve-not-called 必须红 ==
      pass=23 fail=1   fail行=1
      pass=24 fail=0   fail行=0
    NC175: OK

## nc176.build.log　(mtime 2026-12-18 12:33:18)

## nc176.log　(mtime 2026-12-18 12:33:19)
      pass=14 fail=0  fail行=0
    == NC-A：删缓存退回每条 getenv ⇒ cache-ignores-force-1/-0/-remove 必须红 ==
      pass=13 fail=1  fail行=1
      还原已自证（3 件与备份逐字节一致）
    == NC-B：短路显式开关通道 ⇒ set-true-wins / set-true-beats-force-0 必须红 ==
      pass=11 fail=3  fail行=3
      还原已自证（3 件与备份逐字节一致）
    == NC-C：未决兜底 2=关 写成 1=开 ⇒ env-absent-default-off 必须红 ==
      pass=6 fail=8  fail行=8
      还原已自证（3 件与备份逐字节一致）
      pass=14 fail=0  fail行=0
    NC176: OK

## nc177.build.log　(mtime 2026-12-18 15:23:07)

## nc177.log　(mtime 2026-12-18 15:23:07)
      pass=228 fail=0  fail行=0
    == NC-A：补零循环恒假（不补零）⇒ 凡前导 0 的样本必须红 ==
      pass=9 fail=219  fail行=219
      还原已自证（3 件与备份逐字节一致）
    == NC-B：纳秒宽度 9 写成 6 ⇒ 纳秒段必须红 ==
      pass=111 fail=117  fail行=117
      还原已自证（3 件与备份逐字节一致）
    == NC-C：先写数字再补零（顺序反）⇒ 全红 ==
      pass=18 fail=210  fail行=210
      还原已自证（3 件与备份逐字节一致）
      pass=228 fail=0  fail行=0
    NC177: OK

## nc178.build.log　(mtime 2026-12-18 18:39:30)

## nc178c.log　(mtime 2026-12-18 18:27:13)
      pass=17 fail=0  fail行=0
    == NC-A：注释掉 ApplyConfig 里两处 closeStale 调用 ⇒ 旧的没被关，B 腿必须红 ==
              '        // NC-A: closeStale call removed\n'
              '        // NC-A: closeStale call removed')
      ⇒ 注入脚本自身失败，NC-A 从未执行 ⇒ 不得记绿（坑 484/489）
      FATAL 还原命令失败（身份或通道问题，坑 529）⇒ 树状态未知，别当已还原
    NC178 ABORT：臂间还原不自证，后续读数不可信
      FATAL 还原命令失败（身份或通道问题，坑 529）⇒ 树状态未知，别当已还原

## nc178d.log　(mtime 2026-12-18 18:39:30)
      pass=17 fail=0  fail行=0
    == NC-A：注释掉 ApplyConfig 里两处 closeStale 调用 ⇒ 旧的没被关，B 腿必须红 ==
      pass=13 fail=4  fail行=4
      还原已自证（4 件与备份逐字节一致）
    == NC-B：把身份判定写成同名就关 ⇒ 在用的也被杀，C 腿必须红 ==
      pass=15 fail=2  fail行=2
      还原已自证（4 件与备份逐字节一致）
    == NC-C：身份戳恒发 0（新旧同号）⇒ 该关的不关，B 腿必须红 ==
      pass=14 fail=3  fail行=3
      还原已自证（4 件与备份逐字节一致）
      pass=17 fail=0  fail行=0
    NC178: OK

## nc179a.log　(mtime 2026-12-18 18:56:45)
      pass=8 fail=0  fail行=0
    == NC-A：把 UnSubscribe 从 finally 挪回 try 之后（= 修前形态）⇒ 抛出路径跳过收尾，B/C 腿必须红 ==
      pass=5 fail=3  fail行=3
      还原已自证（5 件与备份逐字节一致）
    == NC-B：UnSubscribe 里摘掉 iterable.Release() ⇒ 摘了 listener 却不减计数，A 对照腿与 B/C 全红 ==
      pass=4 fail=4  fail行=4
      还原已自证（5 件与备份逐字节一致）
    == NC-C：Subscribe 里摘掉 iterable.Retain() ⇒ 计数根本不涨，A 对照腿必须红（钉对照组有牙） ==
      pass=2 fail=6  fail行=6
      还原已自证（5 件与备份逐字节一致）
      pass=8 fail=0  fail行=0
    NC179: OK

## nc179.build.log　(mtime 2026-12-18 18:56:45)

## nc180.build.log　(mtime 2026-12-18 23:45:01)

## nc180.log　(mtime 2026-12-18 23:45:01)
      pass=6 fail=0  fail行=0
    == NC-A) 构造换成不可重入自旋锁（模拟 SDK 改成非重入语义）⇒ M180-A 必须红 ==
      pass=0 fail=1  fail行=1
      还原已自证（2 件与备份逐字节一致）
    == NC-B) unlock 成空操作（模拟解锁不生效、非法 unlock 被静默吞掉）⇒ M180-D 与 M180-E 必须红 ==
      pass=4 fail=2  fail行=2
      还原已自证（2 件与备份逐字节一致）
    == NC-C) lock 与 unlock 都成空操作（模拟这把锁根本没有互斥）⇒ M180-B/C/E/F 必须红 ==
      pass=2 fail=4  fail行=4
      还原已自证（2 件与备份逐字节一致）
      pass=6 fail=0  fail行=0
    NC180: OK

## nc181.build-core.log　(mtime 2026-12-19 10:57:44)

## nc181.build-verify.log　(mtime 2026-12-19 10:59:01)

## nc181.log　(mtime 2026-12-19 10:59:02)
      pass=8 fail=0  fail行=0
    == NC-A) 壳转调把 additions 换成空数组（模拟重构漏传参数）⇒ 只 A181-3 应红 ==
      pass=7 fail=1  fail行=1
      还原已自证（3 件与备份逐字节一致）
    == NC-B) WithDstAddr 壳转调 WithSrcAddr（模拟张冠李戴）⇒ 只 A181-5 应红 ==
      pass=7 fail=1  fail行=1
      还原已自证（3 件与备份逐字节一致）
    == NC-C) trimFQDN 的 while 改 if（模拟边界条件退化成单次）⇒ 只 A181-6 应红 ==
      pass=7 fail=1  fail行=1
      还原已自证（3 件与备份逐字节一致）
      pass=8 fail=0  fail行=0
    NC181: OK

## nc182.build-core.log　(mtime 2026-12-19 13:00:00)

## nc182.build-verify.log　(mtime 2026-12-19 13:01:16)

## nc182.log　(mtime 2026-12-19 13:01:16)
      pass=17 fail=0  fail行=0 红集合=[]
      ⇒ 符合期望（PASS 红集合=[]）
    == NC-A) marshal.cj:495 的 OptVal FQN 前缀指到改名后的名字 ⇒ 期望红 [B1,B4] ==
      pass=15 fail=2  fail行=2 红集合=[B1,B4]
      ⇒ 符合期望（FAIL 红集合=[B1,B4]）
      pass=15 fail=2  fail行=2 红集合=[B1,B4]
      ⇒ 符合期望（FAIL 红集合=[B1,B4]）
      pass=15 fail=2  fail行=2 红集合=[B1,B4]
      ⇒ 符合期望（FAIL 红集合=[B1,B4]）
      ⇒ 3 趟红集合都等于期望 [B1,B4]：NC-A 有牙
      还原已自证（2 件与备份逐字节一致）
    == NC-B) marshal.cj:575 的 OptVal FQN 前缀同样改坏 ⇒ 期望红 [B3,B4]（isEmptyValue 认不出未设值） ==
      pass=15 fail=2  fail行=2 红集合=[B3,B4]
      ⇒ 符合期望（FAIL 红集合=[B3,B4]）
      pass=15 fail=2  fail行=2 红集合=[B3,B4]
      ⇒ 符合期望（FAIL 红集合=[B3,B4]）
      pass=15 fail=2  fail行=2 红集合=[B3,B4]
      ⇒ 符合期望（FAIL 红集合=[B3,B4]）
      ⇒ 3 趟红集合都等于期望 [B3,B4]：NC-B 有牙
      还原已自证（2 件与备份逐字节一致）
    == NC-C) structure.cj:365 **只改 FQN 半**、简单名半留着 ⇒ 期望红 [C1,C2]（红即证明兜底是死代码，坑 568） ==
      pass=15 fail=2  fail行=2 红集合=[C1,C2]
      ⇒ 符合期望（FAIL 红集合=[C1,C2]）
      pass=15 fail=2  fail行=2 红集合=[C1,C2]
      ⇒ 符合期望（FAIL 红集合=[C1,C2]）
      pass=15 fail=2  fail行=2 红集合=[C1,C2]
      ⇒ 符合期望（FAIL 红集合=[C1,C2]）
      ⇒ 3 趟红集合都等于期望 [C1,C2]：NC-C 有牙
      还原已自证（2 件与备份逐字节一致）
    == NC-D) structure.cj:377 的 OrderedMap FQN 半改坏 ⇒ 期望红 [C5] ==
      pass=16 fail=1  fail行=1 红集合=[C5]
      ⇒ 符合期望（FAIL 红集合=[C5]）
      pass=16 fail=1  fail行=1 红集合=[C5]
      ⇒ 符合期望（FAIL 红集合=[C5]）
      pass=16 fail=1  fail行=1 红集合=[C5]
      ⇒ 符合期望（FAIL 红集合=[C5]）
      ⇒ 3 趟红集合都等于期望 [C5]：NC-D 有牙
      还原已自证（2 件与备份逐字节一致）
      pass=17 fail=0  fail行=0 红集合=[]
      ⇒ 符合期望（PASS 红集合=[]）
    NC182: OK

## nc183.build-core.log　(mtime 2026-12-19 16:52:05)

## nc183.build-verify.log　(mtime 2026-12-19 16:53:20)

## nc183.log　(mtime 2026-12-19 16:53:20)
      pass=17 fail=0  fail行=0 红集合=[]
      ⇒ 符合期望（PASS 红集合=[]）
    == NC-E) marshal.cj:425 的 JsonNull FQN 改坏 ⇒ 期望红 [B2]（B2 的 j 不再裸写 null） ==
      pass=16 fail=1  fail行=1 红集合=[B2]
      ⇒ 符合期望（FAIL 红集合=[B2]）
      pass=16 fail=1  fail行=1 红集合=[B2]
      ⇒ 符合期望（FAIL 红集合=[B2]）
      pass=16 fail=1  fail行=1 红集合=[B2]
      ⇒ 符合期望（FAIL 红集合=[B2]）
      ⇒ 3 趟读数都等于期望（FAIL 红集合=[B2]）：NC-E 成立
      还原已自证（3 件与备份逐字节一致，且 git 侧对 HEAD 零差异）
    == NC-F) marshal.cj:429 的 RawJson FQN 改坏 ⇒ 期望红 [B2]（与 E 同判据：B2 把 j、r 写在一起） ==
      pass=16 fail=1  fail行=1 红集合=[B2]
      ⇒ 符合期望（FAIL 红集合=[B2]）
      pass=16 fail=1  fail行=1 红集合=[B2]
      ⇒ 符合期望（FAIL 红集合=[B2]）
      pass=16 fail=1  fail行=1 红集合=[B2]
      ⇒ 符合期望（FAIL 红集合=[B2]）
      ⇒ 3 趟读数都等于期望（FAIL 红集合=[B2]）：NC-F 成立
      还原已自证（3 件与备份逐字节一致，且 git 侧对 HEAD 零差异）
    == NC-G) marshal.cj:566 的 JsonNull FQN 改坏 ⇒ 期望红 [B5]（isEmptyValue 认不出 ⇒ omitempty 的 j 冒出） ==
      pass=16 fail=1  fail行=1 红集合=[B5]
      ⇒ 符合期望（FAIL 红集合=[B5]）
      pass=16 fail=1  fail行=1 红集合=[B5]
      ⇒ 符合期望（FAIL 红集合=[B5]）
      pass=16 fail=1  fail行=1 红集合=[B5]
      ⇒ 符合期望（FAIL 红集合=[B5]）
      ⇒ 3 趟读数都等于期望（FAIL 红集合=[B5]）：NC-G 成立
      还原已自证（3 件与备份逐字节一致，且 git 侧对 HEAD 零差异）
    == NC-H) rawconfig:590/:592 **只改两把 FQN 键** ⇒ 期望[]全绿（正证 structure:386 简单名兜底可达，双保险非冗余） ==
      pass=17 fail=0  fail行=0 红集合=[]
      ⇒ 符合期望（PASS 红集合=[]）
      pass=17 fail=0  fail行=0 红集合=[]
      ⇒ 符合期望（PASS 红集合=[]）
      pass=17 fail=0  fail行=0 红集合=[]
      ⇒ 符合期望（PASS 红集合=[]）
      ⇒ 3 趟读数都等于期望（PASS 红集合=[]）：NC-H 成立
      还原已自证（3 件与备份逐字节一致，且 git 侧对 HEAD 零差异）
    == NC-I) rawconfig:590+:591 把 Prefix 的两把键齐改坏 ⇒ 期望红 [C3]（:381 与 :386 同时落空） ==
      pass=16 fail=1  fail行=1 红集合=[C3]
      ⇒ 符合期望（FAIL 红集合=[C3]）
      pass=16 fail=1  fail行=1 红集合=[C3]
      ⇒ 符合期望（FAIL 红集合=[C3]）
      pass=16 fail=1  fail行=1 红集合=[C3]
      ⇒ 符合期望（FAIL 红集合=[C3]）
      ⇒ 3 趟读数都等于期望（FAIL 红集合=[C3]）：NC-I 成立
      还原已自证（3 件与备份逐字节一致，且 git 侧对 HEAD 零差异）
    == NC-J) structure.cj:386 的兜底查键改坏 ⇒ 期望红 [C4]（证明 C4 咬的是 :386 而非 :381） ==
      pass=16 fail=1  fail行=1 红集合=[C4]
      ⇒ 符合期望（FAIL 红集合=[C4]）
      pass=16 fail=1  fail行=1 红集合=[C4]
      ⇒ 符合期望（FAIL 红集合=[C4]）
      pass=16 fail=1  fail行=1 红集合=[C4]
      ⇒ 符合期望（FAIL 红集合=[C4]）
      ⇒ 3 趟读数都等于期望（FAIL 红集合=[C4]）：NC-J 成立
      还原已自证（3 件与备份逐字节一致，且 git 侧对 HEAD 零差异）
      pass=17 fail=0  fail行=0 红集合=[]
      ⇒ 符合期望（PASS 红集合=[]）
    NC183: OK

## nc184.build-core.log　(mtime 2026-12-19 17:36:26)

## nc184.build-verify.log　(mtime 2026-12-19 17:37:42)

## nc184.log　(mtime 2026-12-19 17:37:48)
      自校通过：红样本 [sig152.pump.reloads]（该行 pass=15525 fail=1）/ 绿样本 []（20 趟全绿）17:27:39
      [Z0] t1 pass=67 fail=0 rc=0 红集合=[]
      [Z0] t2 pass=67 fail=0 rc=0 红集合=[]
      [Z0] t3 pass=67 fail=0 rc=0 红集合=[]
      [A] t1 pass=66 fail=1 rc=0 红集合=[sig152.pump.reloads]
      [A] t2 pass=66 fail=1 rc=0 红集合=[sig152.pump.reloads]
      [A] t3 pass=66 fail=1 rc=0 红集合=[sig152.pump.reloads]
      A 红集合=[sig152.pump.reloads]（期望 [sig152.pump.reloads]）
      还原已自证（与备份逐字节一致，且 git 侧对 HEAD 零差异）
      [B] t1 pass=66 fail=1 rc=0 红集合=[sig152.pump.reloads]
      [B] t2 pass=66 fail=1 rc=0 红集合=[sig152.pump.reloads]
      [B] t3 pass=66 fail=1 rc=0 红集合=[sig152.pump.reloads]
      B 红集合=[sig152.pump.reloads]（期望 [sig152.pump.reloads]）
      还原已自证（与备份逐字节一致，且 git 侧对 HEAD 零差异）
      [Z] t1 pass=67 fail=0 rc=0 红集合=[]
      [Z] t2 pass=67 fail=0 rc=0 红集合=[]
      [Z] t3 pass=67 fail=0 rc=0 红集合=[]
    NC184: OK 两臂各恰红 1 项（sig152.pump.reloads），还原已自证 17:37:48

## ncsmux184.log　(mtime 2026-12-19 19:34:05)
      [Z0] t1 pass=24 fail=0 rc=0 红集合=[]
      [Z0] t2 pass=24 fail=0 rc=0 红集合=[]
      [Z0] t3 pass=24 fail=0 rc=0 红集合=[]
      干净基线自证通过（24/24，三趟全绿）
      自校通过：绿样本 [] / 红夹具 [smux184.selftest.gotcha]（19:22:01）
      [A] t1 pass=19 fail=5 rc=0 红集合=[smux184.badproto.err,smux184.brutal.err,smux184.chain.smux,smux184.enabled.smux,smux184.enabled.udp]
      [A] t2 pass=19 fail=5 rc=0 红集合=[smux184.badproto.err,smux184.brutal.err,smux184.chain.smux,smux184.enabled.smux,smux184.enabled.udp]
      [A] t3 pass=19 fail=5 rc=0 红集合=[smux184.badproto.err,smux184.brutal.err,smux184.chain.smux,smux184.enabled.smux,smux184.enabled.udp]
      A 红集合=[smux184.badproto.err,smux184.brutal.err,smux184.chain.smux,smux184.enabled.smux,smux184.enabled.udp]（期望 [smux184.badproto.err,smux184.brutal.err,smux184.chain.smux,smux184.enabled.smux,smux184.enabled.udp]）
      还原已自证（逐字节 cmp + 无 NC184 标记 + 锚点在位）；git 侧因批内未提交不作零差异要求
      [B] t1 pass=22 fail=2 rc=0 红集合=[smux184.provider.expr_msg,smux184.provider.expr_throws]
      [B] t2 pass=22 fail=2 rc=0 红集合=[smux184.provider.expr_msg,smux184.provider.expr_throws]
      [B] t3 pass=22 fail=2 rc=0 红集合=[smux184.provider.expr_msg,smux184.provider.expr_throws]
      B 红集合=[smux184.provider.expr_msg,smux184.provider.expr_throws]（期望 [smux184.provider.expr_msg,smux184.provider.expr_throws]）
      还原已自证（逐字节 cmp + 无 NC184 标记 + 锚点在位）；git 侧因批内未提交不作零差异要求
      [C] t1 pass=19 fail=5 rc=0 红集合=[smux184.badproto.err,smux184.brutal.err,smux184.chain.smux,smux184.enabled.smux,smux184.enabled.udp]
      [C] t2 pass=19 fail=5 rc=0 红集合=[smux184.badproto.err,smux184.brutal.err,smux184.chain.smux,smux184.enabled.smux,smux184.enabled.udp]
      [C] t3 pass=19 fail=5 rc=0 红集合=[smux184.badproto.err,smux184.brutal.err,smux184.chain.smux,smux184.enabled.smux,smux184.enabled.udp]
      C 红集合=[smux184.badproto.err,smux184.brutal.err,smux184.chain.smux,smux184.enabled.smux,smux184.enabled.udp]（期望 [smux184.badproto.err,smux184.brutal.err,smux184.chain.smux,smux184.enabled.smux,smux184.enabled.udp]）
      还原已自证（逐字节 cmp + 无 NC184 标记 + 锚点在位）；git 侧因批内未提交不作零差异要求
      [D] t1 pass=22 fail=2 rc=0 红集合=[smux184.scalar.noerr,smux184.scalar.smux]
      [D] t2 pass=22 fail=2 rc=0 红集合=[smux184.scalar.noerr,smux184.scalar.smux]
      [D] t3 pass=22 fail=2 rc=0 红集合=[smux184.scalar.noerr,smux184.scalar.smux]
      D 红集合=[smux184.scalar.noerr,smux184.scalar.smux]（期望 [smux184.scalar.noerr,smux184.scalar.smux]）
      还原已自证（逐字节 cmp + 无 NC184 标记 + 锚点在位）；git 侧因批内未提交不作零差异要求
      [Z1] t1 pass=24 fail=0 rc=0 红集合=[]
      [Z1] t2 pass=24 fail=0 rc=0 红集合=[]
      [Z1] t3 pass=24 fail=0 rc=0 红集合=[]
    NCSMUX184: OK 四臂红集合各与期望相等（A/B/C/D），还原已自证 19:34:05

## ncstrand184.log　(mtime 2026-12-19 20:53:54)
      [Z0] t1 pass=73 fail=0 rc=0 红集合=[]
      [Z0] t2 pass=73 fail=0 rc=0 红集合=[]
      [Z0] t3 pass=73 fail=0 rc=0 红集合=[]
      干净基线自证通过（73 条，三趟全绿，WANT 已按实测固化）
      自校通过：绿样本 [] / 红夹具 [sig152.selftest.gotcha]（20:48:51）
      [S4] t1 pass=72 fail=1 rc=0 红集合=[sig152.strand.unblock]
      [S4] t2 pass=72 fail=1 rc=0 红集合=[sig152.strand.unblock]
      [S4] t3 pass=72 fail=1 rc=0 红集合=[sig152.strand.unblock]
      S4 红集合=[sig152.strand.unblock]（期望 [sig152.strand.unblock]）
      还原已自证（逐字节 cmp + 四锚点在位 + git 对 HEAD 仍零差异）
      [Z1] t1 pass=73 fail=0 rc=0 红集合=[]
      [Z1] t2 pass=73 fail=0 rc=0 红集合=[]
      [Z1] t3 pass=73 fail=0 rc=0 红集合=[]
    NCSTRAND184: OK 本轮所跑臂（S4）红集合各与期望相等，还原已自证 20:53:54

## nc184.A.passes　(mtime 2026-12-19 17:32:53)
      [A] t1 pass=66 fail=1 rc=0 红集合=[sig152.pump.reloads]
      [A] t2 pass=66 fail=1 rc=0 红集合=[sig152.pump.reloads]
      [A] t3 pass=66 fail=1 rc=0 红集合=[sig152.pump.reloads]

## nc184.B.passes　(mtime 2026-12-19 17:35:21)
      [B] t1 pass=66 fail=1 rc=0 红集合=[sig152.pump.reloads]
      [B] t2 pass=66 fail=1 rc=0 红集合=[sig152.pump.reloads]
      [B] t3 pass=66 fail=1 rc=0 红集合=[sig152.pump.reloads]

## nc184.Z0.passes　(mtime 2026-12-19 17:30:13)
      [Z0] t1 pass=67 fail=0 rc=0 红集合=[]
      [Z0] t2 pass=67 fail=0 rc=0 红集合=[]
      [Z0] t3 pass=67 fail=0 rc=0 红集合=[]

## nc184.Z.passes　(mtime 2026-12-19 17:37:48)
      [Z] t1 pass=67 fail=0 rc=0 红集合=[]
      [Z] t2 pass=67 fail=0 rc=0 红集合=[]
      [Z] t3 pass=67 fail=0 rc=0 红集合=[]

## ncstrand184.S1.passes　(mtime 2026-12-19 20:01:03)
      [S1] t1 pass=72 fail=1 rc=0 红集合=[sig152.strand.count]
      [S1] t2 pass=72 fail=1 rc=0 红集合=[sig152.strand.count]
      [S1] t3 pass=72 fail=1 rc=0 红集合=[sig152.strand.count]

## ncstrand184.S2.passes　(mtime 2026-12-19 20:03:35)
      [S2] t1 pass=72 fail=1 rc=0 红集合=[sig152.strand.heal]
      [S2] t2 pass=72 fail=1 rc=0 红集合=[sig152.strand.heal]
      [S2] t3 pass=72 fail=1 rc=0 红集合=[sig152.strand.heal]

## ncstrand184.S3.passes　(mtime 2026-12-19 20:06:06)
      [S3] t1 pass=71 fail=2 rc=0 红集合=[sig152.strand.count,sig152.strand.heal]
      [S3] t2 pass=71 fail=2 rc=0 红集合=[sig152.strand.count,sig152.strand.heal]
      [S3] t3 pass=71 fail=2 rc=0 红集合=[sig152.strand.count,sig152.strand.heal]

## ncstrand184.S4.passes　(mtime 2026-12-19 20:51:24)
      [S4] t1 pass=72 fail=1 rc=0 红集合=[sig152.strand.unblock]
      [S4] t2 pass=72 fail=1 rc=0 红集合=[sig152.strand.unblock]
      [S4] t3 pass=72 fail=1 rc=0 红集合=[sig152.strand.unblock]

## ncstrand184.Z0.passes　(mtime 2026-12-19 20:48:50)
      [Z0] t1 pass=73 fail=0 rc=0 红集合=[]
      [Z0] t2 pass=73 fail=0 rc=0 红集合=[]
      [Z0] t3 pass=73 fail=0 rc=0 红集合=[]

## ncstrand184.Z1.passes　(mtime 2026-12-19 20:53:54)
      [Z1] t1 pass=73 fail=0 rc=0 红集合=[]
      [Z1] t2 pass=73 fail=0 rc=0 红集合=[]
      [Z1] t3 pass=73 fail=0 rc=0 红集合=[]

## load149b.log　(mtime 2026-12-19 19:52:14)
      r1 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1] 19:51:05 load=8.31
      r2 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1] 19:51:07 load=8.31
      r3 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1] 19:51:10 load=11.25
      r4 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1] 19:51:13 load=13.79
      r5 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1] 19:51:16 load=13.79
      r6 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1] 19:51:19 load=16.21
      r7 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1] 19:51:21 load=16.21
      r8 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1] 19:51:24 load=18.28
      r9 pass=73 fail=0 FAILn=0 moved=true premis=1 ign[strands=1 s0=0] strand[s0=0 now=1] 19:51:27 load=18.28
      r10 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1] 19:51:30 load=20.34
      r11 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1] 19:51:33 load=20.34
      r12 pass=72 fail=1 FAILn=1 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1] 19:51:36 load=22.39
      r13 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1] 19:51:38 load=24.12
      r14 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1] 19:51:41 load=24.12
      r15 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1] 19:51:44 load=25.79
      r16 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1] 19:51:47 load=25.79
      r17 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1] 19:51:50 load=27.33
      r18 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1] 19:51:52 load=27.33
      r19 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1] 19:51:54 load=25.30
      r20 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1] 19:51:57 load=25.30
      r21 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1] 19:51:59 load=23.36
      r22 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1] 19:52:02 load=23.36
      r23 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1] 19:52:04 load=21.65
      r24 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1] 19:52:07 load=21.65
      r25 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1] 19:52:09 load=19.99
      r26 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1] 19:52:12 load=19.99
      r27 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1] 19:52:14 load=18.47

## art172.log　(mtime 2026-12-18 12:47:16)
    SUMS OK 10 行

## art173.log　(mtime 2026-12-18 15:36:28)
    log.cj 指纹 6418fca2efa8（与 stage 件一致）
    SUMS OK 10 行

## art179.log　(mtime 2026-12-18 20:00:07)
    指纹 ok：9 件与 tree179.manifest 逐字节一致
    CLI 非注入态 ok（sha 与 brk118 不同）
    SUMS OK 10 行

## art180.log　(mtime 2026-12-19 00:17:33)
    指纹 ok：23 件与 tree180.manifest 逐字节一致
    CLI 非注入态 ok（sha 与 brk118 不同）
    SUMS OK 10 行

## art181.log　(mtime 2026-12-19 11:26:35)
    指纹 ok：12 件与 tree181.manifest 逐字节一致
    CLI 非注入态 ok（sha 与 brk118 不同）
    SUMS OK 10 行

## art184b.log　(mtime 2026-12-19 20:45:52)
      逐条自证：10 条记录与备份**逐字同序**相等（只差空行）
    ART184B: OK SHA256SUMS 由 28 行压到 10 行（记录 10 条逐字未动、校验全过）20:45:52

## art184-cli.log　(mtime 2026-12-19 20:43:37)

## art184-core.log　(mtime 2026-12-19 20:42:32)

## art184-harbor.log　(mtime 2026-12-19 20:44:43)

## art184.log　(mtime 2026-12-19 20:44:43)
      指纹 ok：17 件与 tree184.manifest 逐字节一致
      SUMS OK 10 行（改前 28 行）
    ART184: OK 20:44:43

## nc184.A.passes.bad1　(mtime 2026-12-19 17:25:19)
      [A] t1 pass=66 fail=1 rc=0 红集合=[]
      [A] t2 pass=66 fail=1 rc=0 红集合=[]
      [A] t3 pass=66 fail=1 rc=0 红集合=[]

## nc184.log.bad1　(mtime 2026-12-19 17:26:40)
      [Z0] t1 pass=67 fail=0 rc=0 红集合=[]
      [Z0] t2 pass=67 fail=0 rc=0 红集合=[]
      [Z0] t3 pass=67 fail=0 rc=0 红集合=[]
      [A] t1 pass=66 fail=1 rc=0 红集合=[]
      [A] t2 pass=66 fail=1 rc=0 红集合=[]
      [A] t3 pass=66 fail=1 rc=0 红集合=[]
      A 红集合=[]（期望 [sig152.pump.reloads]）
      还原已自证（与备份逐字节一致，且 git 侧对 HEAD 零差异）

## nc184.Z0.passes.bad1　(mtime 2026-12-19 17:22:36)
      [Z0] t1 pass=67 fail=0 rc=0 红集合=[]
      [Z0] t2 pass=67 fail=0 rc=0 红集合=[]
      [Z0] t3 pass=67 fail=0 rc=0 红集合=[]

## 152a.flake.log　(mtime 2026-12-19 17:07:07)
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0

## 152a.load149.log　(mtime 2026-12-19 18:39:11)
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0

## 152a.load181.log　(mtime 2026-12-19 18:31:31)
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0

## 152a.load184.log　(mtime 2026-12-19 17:18:37)
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=66 fail=1
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0

## 152a.load.log　(mtime 2026-12-19 17:13:00)
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=66 fail=0
    pass=65 fail=1

## 152a.quiet184.log　(mtime 2026-12-19 17:17:17)
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0

## 152a.shape.log　(mtime 2026-12-19 17:24:03)
    SIG152-SHAPE: OK 加固前 reloads 偏离 1/53 → 加固后 0/50（burst 前提恒成立），基线 15527

## 152a.smoke181.log　(mtime 2026-12-19 18:29:11)
    pass=67 fail=0
    pass=67 fail=0
    pass=67 fail=0

## nc85.out　(mtime 2026-12-18 08:26:21)
    aync-broken        N=1 32MB rc=52 完整性=BAD(0/1) 长度不符=1 sha不符=1 聚合=0.00MB/s 客户端CPU=0.04core-s 服务端CPU=0.02core-s 客户端HWM=32MB 服务端HWM=31MB 客户端GC=0 服务端GC=0
    NC85: OK

## g0.15198.log　(mtime 2026-12-18 08:43:46)
    round1 rc=0 exc=0 pass=15198 fail=0 08:38:13
    round2 rc=0 exc=0 pass=15198 fail=0 08:41:00
    round3 rc=0 exc=0 pass=15198 fail=0 08:43:46

## g0.15228.log　(mtime 2026-12-18 09:44:21)
    round1 rc=0 exc=0 pass=15228 fail=0 09:38:50
    round2 rc=0 exc=0 pass=15228 fail=0 09:41:35
    round3 rc=0 exc=0 pass=15228 fail=0 09:44:21

## g0.15242.log　(mtime 2026-12-18 12:42:50)
    round1 rc=0 exc=0 pass=15242 fail=0 12:37:19
    round2 rc=0 exc=0 pass=15242 fail=0 12:40:04
    round3 rc=0 exc=0 pass=15242 fail=0 12:42:50

## g0.15470.log　(mtime 2026-12-18 15:32:40)
    round1 rc=0 exc=0 pass=15470 fail=0 15:27:08
    round2 rc=0 exc=0 pass=15470 fail=0 15:29:54
    round3 rc=0 exc=0 pass=15470 fail=0 15:32:40

## g0.15495.log　(mtime 2026-12-18 19:09:27)
    round1 rc=0 exc=0 pass=15495 fail=0 19:03:51
    round2 rc=0 exc=0 pass=15495 fail=0 19:06:36
    round3 rc=0 exc=0 pass=15495 fail=0 19:09:27

## g0.15501.log　(mtime 2026-12-19 00:01:36)
    round1 rc=0 exc=0 pass=15501 fail=0 23:56:03
    round2 rc=0 exc=0 pass=15501 fail=0 23:58:50
    round3 rc=0 exc=0 pass=15501 fail=0 00:01:36

## g0.15509.log　(mtime 2026-12-19 11:10:06)
    round1 rc=0 exc=0 pass=15509 fail=0 11:07:20
    round2 rc=0 exc=0 pass=15509 fail=0 11:10:06

## g0.15526.log　(mtime 2026-12-19 13:19:13)
    round1 rc=0 exc=0 pass=15526 fail=0 13:13:33
    round2 rc=0 exc=0 pass=15526 fail=0 13:16:19
    round3 rc=0 exc=0 pass=15526 fail=0 13:19:13

## g0.15527.log　(mtime 2026-12-19 17:50:38)
    round1 rc=0 exc=0 pass=15527 fail=0 17:45:05
    round2 rc=0 exc=0 pass=15527 fail=0 17:47:52
    round3 rc=0 exc=0 pass=15527 fail=0 17:50:38

## g0_86.log　(mtime 2026-12-18 08:43:46)
    round1 rc=0 exc=0 pass=15198 fail=0 08:38:13
    round1 rc=0 exc=0 pass=15198 fail=0 08:38:13
    round2 rc=0 exc=0 pass=15198 fail=0 08:41:00
    round2 rc=0 exc=0 pass=15198 fail=0 08:41:00
    round3 rc=0 exc=0 pass=15198 fail=0 08:43:46

## g0_build.15198.log　(mtime 2026-12-18 08:35:28)

## g0_build.log　(mtime 2026-12-19 20:26:17)

## g0_build.nonum.log　(mtime 2026-12-18 09:36:04)

## g0_console.log　(mtime 2026-12-17 19:48:47)

## g0_launch.log　(mtime 2026-12-18 02:15:48)
    round1 rc=0 exc=0 pass=15116 fail=0 02:10:23
    round1 rc=0 exc=0 pass=15116 fail=0 02:10:23
    round2 rc=0 exc=0 pass=15116 fail=0 02:13:06
    round2 rc=0 exc=0 pass=15116 fail=0 02:13:06
    round3 rc=0 exc=0 pass=15116 fail=0 02:15:48

## g0.log　(mtime 2026-12-19 20:34:36)
    round1 rc=0 exc=0 pass=15557 fail=0 20:29:03
    round2 rc=0 exc=0 pass=15557 fail=0 20:31:50
    round3 rc=0 exc=0 pass=15557 fail=0 20:34:36

## g0.needlook183.log　(mtime 2026-12-19 17:05:56)
    round1 rc=0 exc=0 pass=15525 fail=1 17:00:25
    round2 rc=0 exc=0 pass=15526 fail=0 17:03:11
    round3 rc=0 exc=0 pass=15526 fail=0 17:05:56

## g0_r1.15198.log　(mtime 2026-12-18 08:38:13)
    pass=15198 fail=0

## g0_r1.15228.log　(mtime 2026-12-18 09:38:50)
    pass=15228 fail=0

## g0_r1.15242.log　(mtime 2026-12-18 12:37:19)
    pass=15242 fail=0

## g0_r1.15470.log　(mtime 2026-12-18 15:27:08)
    pass=15470 fail=0

## g0_r1.15495.log　(mtime 2026-12-18 19:03:51)
    pass=15495 fail=0

## g0_r1.15501.log　(mtime 2026-12-18 23:56:03)
    pass=15501 fail=0

## g0_r1.15509.log　(mtime 2026-12-19 11:07:20)
    pass=15509 fail=0

## g0_r1.15525.log　(mtime 2026-12-19 17:00:25)
    pass=15525 fail=1

## g0_r1.15526.log　(mtime 2026-12-19 13:13:33)
    pass=15526 fail=0

## g0_r1.15527.log　(mtime 2026-12-19 17:45:05)
    pass=15527 fail=0

## g0_r1.log　(mtime 2026-12-19 20:29:03)
    pass=15557 fail=0

## g0_r1.needlook183.log　(mtime 2026-12-19 17:00:25)
    pass=15525 fail=1

## g0_r2.15198.log　(mtime 2026-12-18 08:40:59)
    pass=15198 fail=0

## g0_r2.15228.log　(mtime 2026-12-18 09:41:35)
    pass=15228 fail=0

## g0_r2.15242.log　(mtime 2026-12-18 12:40:04)
    pass=15242 fail=0

## g0_r2.15470.log　(mtime 2026-12-18 15:29:54)
    pass=15470 fail=0

## g0_r2.15495.log　(mtime 2026-12-18 19:06:36)
    pass=15495 fail=0

## g0_r2.15501.log　(mtime 2026-12-18 23:58:50)
    pass=15501 fail=0

## g0_r2.15509.log　(mtime 2026-12-19 11:10:06)
    pass=15509 fail=0

## g0_r2.15526.log　(mtime 2026-12-19 13:16:19)
    pass=15526 fail=0

## g0_r2.15527.log　(mtime 2026-12-19 17:47:52)
    pass=15527 fail=0

## g0_r2.log　(mtime 2026-12-19 20:31:50)
    pass=15557 fail=0

## g0_r2.needlook183.log　(mtime 2026-12-19 17:03:11)
    pass=15526 fail=0

## g0_r3.15198.log　(mtime 2026-12-18 08:43:46)
    pass=15198 fail=0

## g0_r3.15228.log　(mtime 2026-12-18 09:44:21)
    pass=15228 fail=0

## g0_r3.15242.log　(mtime 2026-12-18 12:42:50)
    pass=15242 fail=0

## g0_r3.15470.log　(mtime 2026-12-18 15:32:40)
    pass=15470 fail=0

## g0_r3.15495.log　(mtime 2026-12-18 19:09:27)
    pass=15495 fail=0

## g0_r3.15501.log　(mtime 2026-12-19 00:01:36)
    pass=15501 fail=0

## g0_r3.15509.log　(mtime 2026-12-19 11:23:15)
    pass=15509 fail=0

## g0_r3.15526.log　(mtime 2026-12-19 13:19:13)
    pass=15526 fail=0

## g0_r3.15527.log　(mtime 2026-12-19 17:50:38)
    pass=15527 fail=0

## g0_r3.log　(mtime 2026-12-19 20:34:36)
    pass=15557 fail=0

## g0_r3.needlook183.log　(mtime 2026-12-19 17:05:56)
    pass=15526 fail=0

## g0_r3.nonum.log　(mtime 2026-12-19 11:10:42)

## face175.x3.log　(mtime 2026-12-18 08:00:28)
    pass=24 fail=0 RESULT: PASS 
    pass=24 fail=0 RESULT: PASS 
    pass=24 fail=0 RESULT: PASS 

## facecheck183.live.log　(mtime 2026-12-19 17:50:57)
    FACECHECK: OK 登记表与面件双向对得上（135/530 全中）

## facecheck184.live.log　(mtime 2026-12-19 20:47:57)
    FACECHECK: OK 登记表与面件双向对得上（136/531 全中）

## step2d.171b.log　(mtime 2026-12-18 12:07:11)
      173A pass=30 fail=0
      173A pass=30 fail=0
      173A pass=30 fail=0
      pass=30 fail=0  fail行=0
    == NC-A：扫描区间错到小写段 ⇒ all-upper/boundary-* 必须红 ==
      pass=23 fail=7  fail行=7
    == NC-B：早返回吐空串 ⇒ pure-lower/digits-only/fold-* 必须红 ==
      pass=20 fail=10  fail行=10
    == NC-C：上界开区间 ⇒ boundary-Z / 173B.boundary-z 必须红 ==
      pass=27 fail=3  fail行=3
      pass=30 fail=0  fail行=0
    NC173: OK
    round1 rc=0 exc=0 pass=15228 fail=0 12:01:42
    round1 rc=0 exc=0 pass=15228 fail=0 12:01:42
    round2 rc=0 exc=0 pass=15228 fail=0 12:04:27
    round2 rc=0 exc=0 pass=15228 fail=0 12:04:27
    round3 rc=0 exc=0 pass=15228 fail=0 12:07:11
    STEP2D: OK

## step2d.171.log　(mtime 2026-12-18 09:44:21)
      173A pass=30 fail=0
      173A pass=30 fail=0
      173A pass=30 fail=0
      pass=30 fail=0  fail行=0
    == NC-A：扫描区间错到小写段 ⇒ all-upper/boundary-* 必须红 ==
    == NC-B：早返回吐空串 ⇒ pure-lower/digits-only/fold-* 必须红 ==
    == NC-C：上界开区间 ⇒ boundary-Z / 173B.boundary-z 必须红 ==
      pass=30 fail=0  fail行=0
    NC173: FAIL
    round1 rc=0 exc=0 pass=15228 fail=0 09:38:50
    round1 rc=0 exc=0 pass=15228 fail=0 09:38:50
    round2 rc=0 exc=0 pass=15228 fail=0 09:41:35
    round2 rc=0 exc=0 pass=15228 fail=0 09:41:35
    round3 rc=0 exc=0 pass=15228 fail=0 09:44:21
    STEP2D: NEEDS-LOOK

## step2d-build.log　(mtime 2026-12-18 11:48:39)

## step2e.172.log　(mtime 2026-12-18 12:42:50)
      176A pass=14 fail=0
      176A pass=14 fail=0
      176A pass=14 fail=0
      pass=14 fail=0  fail行=0
    == NC-A：删缓存退回每条 getenv ⇒ cache-ignores-force-1/-0/-remove 必须红 ==
      pass=13 fail=1  fail行=1
    == NC-B：短路显式开关通道 ⇒ set-true-wins / set-true-beats-force-0 必须红 ==
      pass=11 fail=3  fail行=3
    == NC-C：未决兜底 2=关 写成 1=开 ⇒ env-absent-default-off 必须红 ==
      pass=6 fail=8  fail行=8
      pass=14 fail=0  fail行=0
    NC176: OK
    round1 rc=0 exc=0 pass=15242 fail=0 12:37:19
    round1 rc=0 exc=0 pass=15242 fail=0 12:37:19
    round2 rc=0 exc=0 pass=15242 fail=0 12:40:04
    round2 rc=0 exc=0 pass=15242 fail=0 12:40:04
    round3 rc=0 exc=0 pass=15242 fail=0 12:42:50
    STEP2E: OK

## step177-build.log　(mtime 2026-12-18 15:14:09)

## step177.log　(mtime 2026-12-18 15:32:40)
    == 1) 树形态自证（改法在树里、登记成套、没丢既有面）==
      177A pass=228 fail=0
      177A pass=228 fail=0
      177A pass=228 fail=0
      pass=228 fail=0  fail行=0
    == NC-A：补零循环恒假（不补零）⇒ 凡前导 0 的样本必须红 ==
      pass=9 fail=219  fail行=219
    == NC-B：纳秒宽度 9 写成 6 ⇒ 纳秒段必须红 ==
      pass=111 fail=117  fail行=117
    == NC-C：先写数字再补零（顺序反）⇒ 全红 ==
      pass=18 fail=210  fail行=210
      pass=228 fail=0  fail行=0
    NC177: OK
    VERDICT: GREEN  legs=3 red=0  head=43a5612 branch=mutsumi dirty=True
    round1 rc=0 exc=0 pass=15470 fail=0 15:27:08
    round1 rc=0 exc=0 pass=15470 fail=0 15:27:08
    round2 rc=0 exc=0 pass=15470 fail=0 15:29:54
    round2 rc=0 exc=0 pass=15470 fail=0 15:29:54
    round3 rc=0 exc=0 pass=15470 fail=0 15:32:40
    round1 rc=0 exc=0 pass=15470 fail=0 15:27:08
    round2 rc=0 exc=0 pass=15470 fail=0 15:29:54
    round3 rc=0 exc=0 pass=15470 fail=0 15:32:40
    STEP177: OK

## step179-build.log　(mtime 2026-12-18 18:59:46)

## step179.log　(mtime 2026-12-18 19:09:27)
      树形态与 NC 读数自证通过
      178A pass=17 fail=0
      179A pass=8 fail=0
      178A pass=17 fail=0
      179A pass=8 fail=0
      178A pass=17 fail=0
      179A pass=8 fail=0
    VERDICT: GREEN  legs=3 red=0  head=acbf6dd branch=mutsumi dirty=True
    round1 rc=0 exc=0 pass=15495 fail=0 19:03:51
    round1 rc=0 exc=0 pass=15495 fail=0 19:03:51
    round2 rc=0 exc=0 pass=15495 fail=0 19:06:36
    round2 rc=0 exc=0 pass=15495 fail=0 19:06:36
    round3 rc=0 exc=0 pass=15495 fail=0 19:09:27
    round1 rc=0 exc=0 pass=15495 fail=0 19:03:51
    round2 rc=0 exc=0 pass=15495 fail=0 19:06:36
    round3 rc=0 exc=0 pass=15495 fail=0 19:09:27
    STEP179: OK

## step180.badassert.log　(mtime 2026-12-19 00:01:36)
      树形态与 NC 读数自证通过
      180A pass=6 fail=0
      180A pass=6 fail=0
      180A pass=6 fail=0
    == 3) 割复算自证（本批主证：最小割 1 条、且只剩 smux）==
    切边共 1 条，涉及 import 语句 1 行；承重（包级仍在环上）= 0 条；删了不降割的 = 0 条
    VERDICT: GREEN  legs=3 red=0  head=e927c46 branch=mutsumi dirty=True
    round1 rc=0 exc=0 pass=15501 fail=0 23:56:03
    round1 rc=0 exc=0 pass=15501 fail=0 23:56:03
    round2 rc=0 exc=0 pass=15501 fail=0 23:58:50
    round2 rc=0 exc=0 pass=15501 fail=0 23:58:50
    round3 rc=0 exc=0 pass=15501 fail=0 00:01:36
    round1 rc=0 exc=0 pass=15501 fail=0 23:56:03
    round2 rc=0 exc=0 pass=15501 fail=0 23:58:50
    round3 rc=0 exc=0 pass=15501 fail=0 00:01:36
    STEP180: NEEDS-LOOK

## step180-build-core.log　(mtime 2026-12-19 00:03:09)

## step180-build-verify.log　(mtime 2026-12-19 00:04:27)

## step180.log　(mtime 2026-12-19 00:14:04)
      树形态与 NC 读数自证通过
      180A pass=6 fail=0
      180A pass=6 fail=0
      180A pass=6 fail=0
    == 3) 割复算自证（本批主证：最小割 1 条、且只剩 smux）==
    切边共 1 条，涉及 import 语句 1 行；承重（包级仍在环上）= 0 条；删了不降割的 = 0 条
    VERDICT: GREEN  legs=3 red=0  head=e927c46 branch=mutsumi dirty=True
    round1 rc=0 exc=0 pass=15501 fail=0 00:08:32
    round1 rc=0 exc=0 pass=15501 fail=0 00:08:32
    round2 rc=0 exc=0 pass=15501 fail=0 00:11:18
    round2 rc=0 exc=0 pass=15501 fail=0 00:11:18
    round3 rc=0 exc=0 pass=15501 fail=0 00:14:04
    round1 rc=0 exc=0 pass=15501 fail=0 00:08:32
    round2 rc=0 exc=0 pass=15501 fail=0 00:11:18
    round3 rc=0 exc=0 pass=15501 fail=0 00:14:04
    STEP180: OK

## step180.map8miss.log　(mtime 2026-12-18 23:47:56)
      树形态与 NC 读数自证通过
      180A pass=6 fail=0
      180A pass=6 fail=0
      180A pass=6 fail=0
    == 3) 割复算自证（本批主证：最小割 1 条、且只剩 smux）==
    FATAL map 与 facts.map8.json 不同源 ⇒ 割条数变化里混了 map 效应（坑 549）

## step181-build-core.log　(mtime 2026-12-19 11:12:19)

## step181-build-verify.log　(mtime 2026-12-19 11:13:40)

## step181.log　(mtime 2026-12-19 11:23:15)
      树形态（含主证 grep）与 NC 读数自证通过
      181A pass=8 fail=0
      181A pass=8 fail=0
      181A pass=8 fail=0
    == 5) 割复算自证（本批主证：最小割 0 条 + 方向合法）==
    合计 0 条
    切边共 0 条，涉及 import 语句 0 行；承重（包级仍在环上）= 0 条；删了不降割的 = 0 条
    VERDICT: GREEN  legs=3 red=0  head=ddc8113 branch=mutsumi dirty=True
    round1 rc=0 exc=0 pass=15509 fail=0 11:17:43
    round1 rc=0 exc=0 pass=15509 fail=0 11:17:43
    round2 rc=0 exc=0 pass=15509 fail=0 11:20:30
    round2 rc=0 exc=0 pass=15509 fail=0 11:20:30
    round3 rc=0 exc=0 pass=15509 fail=0 11:23:15
    round1 rc=0 exc=0 pass=15509 fail=0 11:17:43
    round2 rc=0 exc=0 pass=15509 fail=0 11:20:30
    round3 rc=0 exc=0 pass=15509 fail=0 11:23:15
    STEP181: OK

## step182-build-core.log　(mtime 2026-12-19 13:08:12)

## step182-build-verify.log　(mtime 2026-12-19 13:09:28)

## step182.log　(mtime 2026-12-19 13:19:13)
      前置自证通过（面/两条反直觉结论锚/面内 FQN 字面量≥7/9 处原位锚/NC 读数/可写）
      182A pass=17 fail=0
      182A pass=17 fail=0
      182A pass=17 fail=0
      不退化自证：files=481 pkgs=142 edges=789 归属差异=0 越界=30 条（与 HEAD 收盘件逐项相等）
    VERDICT: GREEN  legs=3 red=0  head=0db9513 branch=mutsumi dirty=True
    round1 rc=0 exc=0 pass=15526 fail=0 13:13:33
    round1 rc=0 exc=0 pass=15526 fail=0 13:13:33
    round2 rc=0 exc=0 pass=15526 fail=0 13:16:19
    round2 rc=0 exc=0 pass=15526 fail=0 13:16:19
    round3 rc=0 exc=0 pass=15526 fail=0 13:19:13
    round1 rc=0 exc=0 pass=15526 fail=0 13:13:33
    round2 rc=0 exc=0 pass=15526 fail=0 13:16:19
    round3 rc=0 exc=0 pass=15526 fail=0 13:19:13
    STEP182: OK

## step183-build-core.log　(mtime 2026-12-19 17:39:41)

## step183-build-verify.log　(mtime 2026-12-19 17:40:59)

## step183.log　(mtime 2026-12-19 17:50:38)
      前置自证通过（六臂读数/还原三链/面与登记/快照自洽/台架一致/记录件/可写）
    == 1) 构建（本批不改 src；NC183 已把三件还原并自证 ⇒ 这里重建等于把树态再钉一遍）==
      182A pass=17 fail=0
      182A pass=17 fail=0
      182A pass=17 fail=0
      不退化自证：files=481 pkgs=142 edges=789 归属差异=0 越界=30 条（与 HEAD 收盘件逐项相等）
      ⇒ 坐标系自证：六类覆盖逐字相等，9 处站点逐字不变
    VERDICT: GREEN  legs=3 red=0  head=ff92add branch=mutsumi dirty=True
    round1 rc=0 exc=0 pass=15527 fail=0 17:45:05
    round1 rc=0 exc=0 pass=15527 fail=0 17:45:05
    round2 rc=0 exc=0 pass=15527 fail=0 17:47:52
    round2 rc=0 exc=0 pass=15527 fail=0 17:47:52
    round3 rc=0 exc=0 pass=15527 fail=0 17:50:38
    round1 rc=0 exc=0 pass=15527 fail=0 17:45:05
    round2 rc=0 exc=0 pass=15527 fail=0 17:47:52
    round3 rc=0 exc=0 pass=15527 fail=0 17:50:38
    STEP183: OK

## step183.needlook183.log　(mtime 2026-12-19 17:05:56)
      前置自证通过（六臂读数/还原三链/面与登记/快照自洽/台架一致/记录件/可写）
    == 1) 构建（本批不改 src；NC183 已把三件还原并自证 ⇒ 这里重建等于把树态再钉一遍）==
      182A pass=17 fail=0
      182A pass=17 fail=0
      182A pass=17 fail=0
      不退化自证：files=481 pkgs=142 edges=789 归属差异=0 越界=30 条（与 HEAD 收盘件逐项相等）
      ⇒ 坐标系自证：六类覆盖逐字相等，9 处站点逐字不变
    VERDICT: GREEN  legs=3 red=0  head=ff92add branch=mutsumi dirty=True
    round1 rc=0 exc=0 pass=15525 fail=1 17:00:25
    round2 rc=0 exc=0 pass=15526 fail=0 17:03:11
    round2 rc=0 exc=0 pass=15526 fail=0 17:03:11
    round3 rc=0 exc=0 pass=15526 fail=0 17:05:56
    round1 rc=0 exc=0 pass=15525 fail=1 17:00:25
    round2 rc=0 exc=0 pass=15526 fail=0 17:03:11
    round3 rc=0 exc=0 pass=15526 fail=0 17:05:56
    STEP183: NEEDS-LOOK

## step184-build-core.log　(mtime 2026-12-19 20:23:28)

## step184-build-verify.log　(mtime 2026-12-19 20:24:46)

## step184.log　(mtime 2026-12-19 20:34:36)
      184A pass=24 fail=0
      184A pass=24 fail=0
      184A pass=24 fail=0
      152A pass=73 fail=0
      152A pass=73 fail=0
      152A pass=73 fail=0
    VERDICT: GREEN  legs=3 red=0  head=004efe8 branch=mutsumi dirty=True
    round1 rc=0 exc=0 pass=15557 fail=0 20:29:03
    round1 rc=0 exc=0 pass=15557 fail=0 20:29:03
    round2 rc=0 exc=0 pass=15557 fail=0 20:31:50
    round2 rc=0 exc=0 pass=15557 fail=0 20:31:50
    round3 rc=0 exc=0 pass=15557 fail=0 20:34:36
    round1 rc=0 exc=0 pass=15557 fail=0 20:29:03
    round2 rc=0 exc=0 pass=15557 fail=0 20:31:50
    round3 rc=0 exc=0 pass=15557 fail=0 20:34:36
    STEP184: OK  (全量合格轮 3/3，pass 期望 15557)

## bench95.172.log　(mtime 2026-12-18 15:02:41)
    eqcheck mismatches=0 SINK=
    SINK=1530000000
    eqcheck mismatches=0 SINK=
    SINK=1694400000

## g10.173ab.log　(mtime 2026-12-18 16:26:46)
    info/none：WARN 分母（log_lines）两侧/轮间不一致 [9972, 9991, 9999, 10000] vs [10000] ⇒ 比值不可比
    info/none：base [994.1, 1093.1, 1044.9, 1125.0, 1037.0]  cand [1117.0, 1123.0, 1121.0, 1007.0, 1059.0]
      配对差(%,正=更快) [-12.36, -2.74, -7.28, 10.49, -2.12]  均值 -2.80%  噪声带 ±12.36%  ⇒ INCONCLUSIVE
    debug/none：WARN 分母（log_lines）两侧/轮间不一致 [11000] vs [10961, 10992, 11000] ⇒ 比值不可比
    debug/none：base [1020.9, 979.1, 976.4, 913.6, 954.5]  cand [992.7, 1026.2, 1017.3, 882.2, 1016.4]
      配对差(%,正=更快) [2.76, -4.81, -4.19, 3.44, -6.49]  均值 -1.86%  噪声带 ±14.86%  ⇒ INCONCLUSIVE
    G10AB 汇总：红/作废臂=0（REGRESSED 或配对不足都算）
    G10AB rc=0 16:26:46

## gperf.173ab.judge.log　(mtime 2026-12-18 17:35:39)
    PERF VERDICT: GREEN  arms=16 red=0 noise=0 miss=2 warn=2 th_eff 生效=37 条 回退带臂=0（带按臂名索引缺覆盖时用，坑 506）

## gperf.173ab.fp.log　(mtime 2026-12-18 17:06:07)
    gperf 173ab 两侧指纹（collect 进行期实测，12-18 17:05:11）
    注：chain173perf.log 顶部那两行同值指纹是 15:35:28 打的（当时 art173.sh 还没把 beta1 换成新件，15:36:28 才落），
        而 BASE/CAND 是按路径在 16:26:51 collect 起跑时才展开 ⇒ 腿本身有效，只是那两行不能当指纹证据。
    驱动 chain173perf.sh 点火时刻 = 15:35:28（pid 3069804，取自 /proc；这两行指纹打在等待式之前，故早于工件替换）

## chain173g10.log　(mtime 2026-12-18 16:26:46)
    G10 两侧指纹 base=92811891cceafccb cand=1b6947e580b94d3b
    g10ab rc=0 16:26:46
    info/none：WARN 分母（log_lines）两侧/轮间不一致 [9972, 9991, 9999, 10000] vs [10000] ⇒ 比值不可比
      配对差(%,正=更快) [-12.36, -2.74, -7.28, 10.49, -2.12]  均值 -2.80%  噪声带 ±12.36%  ⇒ INCONCLUSIVE
    debug/none：WARN 分母（log_lines）两侧/轮间不一致 [11000] vs [10961, 10992, 11000] ⇒ 比值不可比
      配对差(%,正=更快) [2.76, -4.81, -4.19, 3.44, -6.49]  均值 -1.86%  噪声带 ±14.86%  ⇒ INCONCLUSIVE
    G10AB 汇总：红/作废臂=0（REGRESSED 或配对不足都算）

## chain173perf.log　(mtime 2026-12-18 17:35:39)
    collect rc=0 17:35:39（124=到达总时限，按 partial 判读，不冒充完整）
    PERF VERDICT: GREEN  arms=16 red=0 noise=0 miss=2 warn=2 th_eff 生效=37 条 回退带臂=0（带按臂名索引缺覆盖时用，坑 506）

## g10ghost.118.log　(mtime 2026-12-18 19:48:10)
    == 3) 还原三件并逐字节自证（后面几十分钟都在干净树上跑）==
      三件还原自证通过（与备份逐字节一致、零 NC 残留）
        rc=0 LOG VERDICT: GREEN  red=0 warn=0 -> /home/zen/cjtmp/gate/out/glog.gh118-fix118-r1.json
        rc=0 LOG VERDICT: GREEN  red=0 warn=0 -> /home/zen/cjtmp/gate/out/glog.gh118-fix118-r2.json
        rc=0 LOG VERDICT: GREEN  red=0 warn=0 -> /home/zen/cjtmp/gate/out/glog.gh118-fix118-r3.json
        rc=0 LOG VERDICT: GREEN  red=0 warn=0 -> /home/zen/cjtmp/gate/out/glog.gh118-brk118-r1.json
        rc=0 LOG VERDICT: GREEN  red=0 warn=0 -> /home/zen/cjtmp/gate/out/glog.gh118-brk118-r2.json
        rc=0 LOG VERDICT: GREEN  red=0 warn=0 -> /home/zen/cjtmp/gate/out/glog.gh118-brk118-r3.json
    fix118：none/ghost/ws 均值 = 859.6 / 890.9 / 971.7 us/行   噪声带 ±2.82%
    brk118：none/ghost/ws 均值 = 955.6 / 1013.6 / 1146.5 us/行   噪声带 ±16.33%
      ⇒ NO-TEETH：修前态 ghost 与 none 无差 ⇒ ghost 臂根本没测到东西，整腿作废
    G10GHOST 结论：本刀恢复的日志单价开销 = +2.44 个百分点（ghost 残差 修前 +6.08% → 修后 +3.64%）
    G10GHOST rc=2
    G10GHOST done rc=2 19:48:10　⇒ commit/写文档前再确认一次树无 NC 残留（坑 543）

## mas177.log　(mtime 2026-12-19 00:04:28)
    模块间包边总数 = 632；可保留（顺向）= 631；⇒ 必须切断/换向的最少边数 = 1（0.2%）
    最优层序： mutsumi-base < mutsumi-contract < mutsumi-log < mutsumi-geo < mutsumi-resolve < mutsumi-schema < mutsumi-core < mutsumi-proto < mutsumi-inbound < mutsumi-outbound < mortis-ctl
    合计 1 条
    切边共 1 条，涉及 import 语句 1 行；承重（包级仍在环上）= 0 条；删了不降割的 = 0 条

## mas178.log　(mtime 2026-12-19 11:13:41)
    模块间包边总数 = 631；可保留（顺向）= 631；⇒ 必须切断/换向的最少边数 = 0（0.0%）
    最优层序： mutsumi-base < mutsumi-contract < mutsumi-log < mutsumi-geo < mutsumi-resolve < mutsumi-schema < mutsumi-core < mutsumi-proto < mutsumi-inbound < mutsumi-outbound < mortis-ctl
    合计 0 条
    切边共 0 条，涉及 import 语句 0 行；承重（包级仍在环上）= 0 条；删了不降割的 = 0 条

## mas184.log　(mtime 2026-12-19 20:24:54)

## mas_abl.log　(mtime 2026-12-18 19:27:44)
    基线（8 行改判之前）：跨模块包边 631，最小割 20
    单行归因（各自独立，从同一基线出发）：
    八行合并落地（基线边集）：跨模块边 636（+5），最小割 11（-9）
    ⇒ 单行归因相加 ≠ 合并数：一条边可被两行同时消掉，挪包还会新增跨模块边，账以合并数为准。

## mas.log　(mtime 2026-12-18 19:27:38)
    模块间包边总数 = 636；可保留（顺向）= 625；⇒ 必须切断/换向的最少边数 = 11（1.7%）
    最优层序： mutsumi-base < mutsumi-contract < mutsumi-log < mutsumi-geo < mutsumi-schema < mutsumi-core < mutsumi-resolve < mutsumi-proto < mutsumi-outbound < mortis-ctl < mutsumi-inbound
    合计 11 条

## mas.refresh.log　(mtime 2026-12-18 20:09:57)
    模块间包边总数 = 636；可保留（顺向）= 625；⇒ 必须切断/换向的最少边数 = 11（1.7%）
    最优层序： mutsumi-base < mutsumi-contract < mutsumi-log < mutsumi-geo < mutsumi-schema < mutsumi-core < mutsumi-resolve < mutsumi-proto < mutsumi-outbound < mortis-ctl < mutsumi-inbound
    合计 11 条

## gperf.181ab.judge.log　(mtime 2026-12-19 12:03:59)
    PERF VERDICT: GREEN  arms=16 red=0 noise=0 miss=0 warn=2 th_eff 生效=37 条 回退带臂=0（带按臂名索引缺覆盖时用，坑 506）

## gperf.181ab.fp.log　(mtime 2026-12-19 11:27:31)

## gperf.181ab.ncth.log　(mtime 2026-12-19 12:03:59)

## chain181perf.log　(mtime 2026-12-19 12:03:59)
    collect rc=0 12:03:58（124=到达总时限，按 partial 判读，不冒充完整）
      HOLLOW-OK 181ab：FATAL=0 计数腿=20/需 20（完整性 BAD=4 sha不符=4 属被测件问题，入档判红不作废）
    PERF VERDICT: GREEN  arms=16 red=0 noise=0 miss=0 warn=2 th_eff 生效=37 条 回退带臂=0（带按臂名索引缺覆盖时用，坑 506）
    PERF VERDICT: RED  arms=16 red=5 noise=1 miss=0 warn=5 th_eff 生效=37 条 回退带臂=0（带按臂名索引缺覆盖时用，坑 506）

## close180.log　(mtime 2026-12-19 00:17:33)
    chain ok 00:14:07（step180 进程已退出，锁已释放）
    manifest ok：23 件
    ART180 rc=0 00:17:33
    SUMS OK 10 行

## close181.log　(mtime 2026-12-19 11:26:35)
    chain ok 11:23:18（step181 进程已退出，锁已释放）
    manifest ok：12 件
    ART181 rc=0 11:26:35
    CLI 非注入态 ok（sha 与 brk118 不同）
    SUMS OK 10 行

## close182.log　(mtime 2026-12-19 13:35:30)
    chain ok 13:35:29（step182 进程已退出、NC182 已绿）
      src 未变自证：10 件与 tree181.manifest 逐条同 sha（面件 2 件另行入册，本批新增 t_fqn182.cj）
      SHA256SUMS rc=0，OK 10/10 行
      工件自证：harbor-core/cli sha256 与批 178 逐字相同（本批无工件腿，出货态未动）
    CLOSE182: OK 注入态还原 + 9 处字面量原位 + src 10 件同 sha + 工件 sha 不变 13:35:30

## close183.log　(mtime 2026-12-19 17:50:57)
    chain ok 17:50:55（step183 进程已退出、NC183 已绿）
      面改动自证：/home/zen/MiaoMeng/verify/src/t_signal152.cj sha=99f92f84443095a0854050ce03d65ff4bfc8601f894191cee28ba1ef3565cfb1 与 #148 登记一致；tree183.manifest = 12 条零改 + 1 条加固 = 13
      FACECHECK: OK 登记表与面件双向对得上（135/530 全中）
      SHA256SUMS rc=0，OK 10/10 行
      工件自证：harbor-core/cli sha256 与批 178 逐字相同（本批无工件腿，出货态未动）
    CLOSE183: OK 注入态还原(含注入痕 0) + 锚点原位 + 12 件同 sha 且加固面 sha 合登记 + 快照自洽 + 工件 sha 不变 17:50:57

## close184.log　(mtime 2026-12-19 20:56:12)
    chain ok 20:56:12（step184 已绿且进程退出、NC 腿已 OK）
    CLOSE184: OK 注入态三层自证 + 锚点原位 + 沿用件零改 + manifest 已登记 20:56:12

## artcheck182.log　(mtime 2026-12-19 13:35:49)

## artcheck183.log　(mtime 2026-12-19 17:50:57)
      SHA256SUMS rc=0，OK 10/10 行
      工件自证：harbor-core/cli sha256 与批 178 逐字相同（本批无工件腿，出货态未动）

## artcheck184b.log　(mtime 2026-12-19 20:45:52)

## artcheck184.log　(mtime 2026-12-19 20:56:12)
