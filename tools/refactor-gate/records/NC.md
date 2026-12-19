# 门禁记录（由 import.sh 从 /home/zen/cjtmp/gate/out 摘要，判定行勿手改）

生成时间：2026-12-20 06:09:15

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

## nc186.build-core.log　(mtime 2026-12-20 00:25:52)

## nc186.build-verify.log　(mtime 2026-12-20 00:27:14)

## nc186.driver.log　(mtime 2026-12-20 00:01:33)
      pass=39 fail=0  fail行=0 红集合=[]
      pass=39 fail=0  fail行=0 红集合=[]
      pass=39 fail=0  fail行=0 红集合=[]
      ⇒ 符合期望（PASS 红集合=[]，三趟一致）
    == NC-A) 删 Marshal 顶层的 IsAnyMap 分支 ⇒ 期望红 [realnest185.marshal.empty_top realnest185.marshal.order]（顶层 OrderedMap 落 scalarText） ==
      pass=35 fail=4  fail行=4 红集合=[realnest185.marshal.empty_top,realnest185.marshal.order,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar]
      pass=35 fail=4  fail行=4 红集合=[realnest185.marshal.empty_top,realnest185.marshal.order,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar]
      pass=35 fail=4  fail行=4 红集合=[realnest185.marshal.empty_top,realnest185.marshal.order,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar]
      FATAL 红集合不符：期望 [realnest185.marshal.empty_top,realnest185.marshal.order]，实得 [realnest185.marshal.empty_top,realnest185.marshal.order,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar]
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=c53749312a431a4e 与钉值相同）
    == NC-B) 删 appendMapValue 的 IsAnyMap 分支 ⇒ 期望 13 条红（嵌套形状 7 + provider.inline_* 3 + chain.* 3） ==
      pass=28 fail=11  fail行=12 红集合=[realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.nested_empty,realnest185.marshal.nested_order,realnest185.marshal.quote_has,realnest185.marshal.roundtrip,realnest185.marshal.three,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux]
      pass=28 fail=11  fail行=12 红集合=[realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.nested_empty,realnest185.marshal.nested_order,realnest185.marshal.quote_has,realnest185.marshal.roundtrip,realnest185.marshal.three,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux]
      pass=28 fail=11  fail行=12 红集合=[realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.nested_empty,realnest185.marshal.nested_order,realnest185.marshal.quote_has,realnest185.marshal.roundtrip,realnest185.marshal.three,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux]
      FATAL 红集合不符：期望 [realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.nested_empty,realnest185.marshal.nested_order,realnest185.marshal.quote_has,realnest185.marshal.roundtrip,realnest185.marshal.three,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux]，实得 [realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.nested_empty,realnest185.marshal.nested_order,realnest185.marshal.quote_has,realnest185.marshal.roundtrip,realnest185.marshal.three,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux]
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=c53749312a431a4e 与钉值相同）
    == NC-C) 只删 appendSeqEntry 的 IsAnyMap 分支 ⇒ 期望 4 条红（seq_onekey/seq_empty/seq_inline/three） ==
      pass=34 fail=5  fail行=5 红集合=[realnest185.marshal.roundtrip,realnest185.marshal.seq_empty,realnest185.marshal.seq_inline,realnest185.marshal.seq_onekey,realnest185.marshal.three]
      pass=34 fail=5  fail行=5 红集合=[realnest185.marshal.roundtrip,realnest185.marshal.seq_empty,realnest185.marshal.seq_inline,realnest185.marshal.seq_onekey,realnest185.marshal.three]
      pass=34 fail=5  fail行=5 红集合=[realnest185.marshal.roundtrip,realnest185.marshal.seq_empty,realnest185.marshal.seq_inline,realnest185.marshal.seq_onekey,realnest185.marshal.three]
      FATAL 红集合不符：期望 [realnest185.marshal.seq_empty,realnest185.marshal.seq_inline,realnest185.marshal.seq_onekey,realnest185.marshal.three]，实得 [realnest185.marshal.roundtrip,realnest185.marshal.seq_empty,realnest185.marshal.seq_inline,realnest185.marshal.seq_onekey,realnest185.marshal.three]
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=c53749312a431a4e 与钉值相同）
    == NC-D) AnyMap 腿改走字典序（丢插入序）⇒ 期望 4 条红（order/nested_order/seq_inline/three） ==
      ⇒ NC-D 构建失败（注入件建不起来 ≠ 判据红，不许记为反证成功）
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=c53749312a431a4e 与钉值相同）
    == NC-E) scalarText 末尾 throw 换成 to-string 兜底 ⇒ 期望 unsup_top/unsup_nested 红 ==
      pass=37 fail=2  fail行=2 红集合=[realnest185.marshal.unsup_nested,realnest185.marshal.unsup_top]
      pass=37 fail=2  fail行=2 红集合=[realnest185.marshal.unsup_nested,realnest185.marshal.unsup_top]
      pass=37 fail=2  fail行=2 红集合=[realnest185.marshal.unsup_nested,realnest185.marshal.unsup_top]
      ⇒ 符合期望（FAIL 红集合=[realnest185.marshal.unsup_nested,realnest185.marshal.unsup_top]，三趟一致）
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=c53749312a431a4e 与钉值相同）
      pass=39 fail=0  fail行=0 红集合=[]
      pass=39 fail=0  fail行=0 红集合=[]
      pass=39 fail=0  fail行=0 红集合=[]
      ⇒ 符合期望（PASS 红集合=[]，三趟一致）
    NC186: FAIL 见上方不符项（红集合不符/注入落空/还原失败都算）
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=c53749312a431a4e 与钉值相同）

## nc186.fail1.log　(mtime 2026-12-19 23:30:36)

## nc186.fail2.log　(mtime 2026-12-19 23:35:12)
      pass=39 fail=0  fail行=0 红集合=[]
      pass=39 fail=0  fail行=0 红集合=[]
      pass=39 fail=0  fail行=0 红集合=[]
    NC186 ABORT：185A 基线不绿，先修面/树再谈 NC
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=c53749312a431a4e 与钉值相同）

## nc186.log　(mtime 2026-12-20 00:27:14)
      pass=39 fail=0  fail行=0 红集合=[]
      pass=39 fail=0  fail行=0 红集合=[]
      pass=39 fail=0  fail行=0 红集合=[]
      ⇒ 符合期望（PASS 红集合=[]，三趟一致）
    == NC-A) 删 Marshal 顶层的 IsAnyMap 分支 ⇒ 期望 4 条红（order/empty_top + twin_scalar/twin_quote：孪生对照的 OrderedMap 侧就在顶层） ==
      pass=35 fail=4  fail行=4 红集合=[realnest185.marshal.empty_top,realnest185.marshal.order,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar]
      pass=35 fail=4  fail行=4 红集合=[realnest185.marshal.empty_top,realnest185.marshal.order,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar]
      pass=35 fail=4  fail行=4 红集合=[realnest185.marshal.empty_top,realnest185.marshal.order,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar]
      ⇒ 符合期望（FAIL 红集合=[realnest185.marshal.empty_top,realnest185.marshal.order,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar]，三趟一致）
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=c53749312a431a4e 与钉值相同）
    == NC-B) 删 appendMapValue 的 IsAnyMap 分支 ⇒ 期望 11 条红（嵌套形状 5：nested_order/nested_empty/three/quote_has/roundtrip + provider.inline_* 3 + chain.* 3） ==
      pass=28 fail=11  fail行=12 红集合=[realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.nested_empty,realnest185.marshal.nested_order,realnest185.marshal.quote_has,realnest185.marshal.roundtrip,realnest185.marshal.three,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux]
      pass=28 fail=11  fail行=12 红集合=[realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.nested_empty,realnest185.marshal.nested_order,realnest185.marshal.quote_has,realnest185.marshal.roundtrip,realnest185.marshal.three,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux]
      pass=28 fail=11  fail行=12 红集合=[realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.nested_empty,realnest185.marshal.nested_order,realnest185.marshal.quote_has,realnest185.marshal.roundtrip,realnest185.marshal.three,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux]
      ⇒ 符合期望（FAIL 红集合=[realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.nested_empty,realnest185.marshal.nested_order,realnest185.marshal.quote_has,realnest185.marshal.roundtrip,realnest185.marshal.three,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux]，三趟一致）
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=c53749312a431a4e 与钉值相同）
    == NC-C) 只删 appendSeqEntry 的 IsAnyMap 分支 ⇒ 期望 5 条红（seq_onekey/seq_empty/seq_inline/three + roundtrip，rootD 里有 ArrayList→OrderedMap 一条腿） ==
      pass=34 fail=5  fail行=5 红集合=[realnest185.marshal.roundtrip,realnest185.marshal.seq_empty,realnest185.marshal.seq_inline,realnest185.marshal.seq_onekey,realnest185.marshal.three]
      pass=34 fail=5  fail行=5 红集合=[realnest185.marshal.roundtrip,realnest185.marshal.seq_empty,realnest185.marshal.seq_inline,realnest185.marshal.seq_onekey,realnest185.marshal.three]
      pass=34 fail=5  fail行=5 红集合=[realnest185.marshal.roundtrip,realnest185.marshal.seq_empty,realnest185.marshal.seq_inline,realnest185.marshal.seq_onekey,realnest185.marshal.three]
      ⇒ 符合期望（FAIL 红集合=[realnest185.marshal.roundtrip,realnest185.marshal.seq_empty,realnest185.marshal.seq_inline,realnest185.marshal.seq_onekey,realnest185.marshal.three]，三趟一致）
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=c53749312a431a4e 与钉值相同）
    == NC-D) AnyMap 腿改走字典序（丢插入序）⇒ 期望 4 条红（order/nested_order/seq_inline/three） ==
      pass=35 fail=4  fail行=4 红集合=[realnest185.marshal.nested_order,realnest185.marshal.order,realnest185.marshal.seq_inline,realnest185.marshal.three]
      pass=35 fail=4  fail行=4 红集合=[realnest185.marshal.nested_order,realnest185.marshal.order,realnest185.marshal.seq_inline,realnest185.marshal.three]
      pass=35 fail=4  fail行=4 红集合=[realnest185.marshal.nested_order,realnest185.marshal.order,realnest185.marshal.seq_inline,realnest185.marshal.three]
      ⇒ 符合期望（FAIL 红集合=[realnest185.marshal.nested_order,realnest185.marshal.order,realnest185.marshal.seq_inline,realnest185.marshal.three]，三趟一致）
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=c53749312a431a4e 与钉值相同）
    == NC-E) scalarText 末尾 throw 换成 to-string 兜底 ⇒ 期望 unsup_top/unsup_nested 红 ==
      pass=37 fail=2  fail行=2 红集合=[realnest185.marshal.unsup_nested,realnest185.marshal.unsup_top]
      pass=37 fail=2  fail行=2 红集合=[realnest185.marshal.unsup_nested,realnest185.marshal.unsup_top]
      pass=37 fail=2  fail行=2 红集合=[realnest185.marshal.unsup_nested,realnest185.marshal.unsup_top]
      ⇒ 符合期望（FAIL 红集合=[realnest185.marshal.unsup_nested,realnest185.marshal.unsup_top]，三趟一致）
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=c53749312a431a4e 与钉值相同）
      pass=39 fail=0  fail行=0 红集合=[]
      pass=39 fail=0  fail行=0 红集合=[]
      pass=39 fail=0  fail行=0 红集合=[]
      ⇒ 符合期望（PASS 红集合=[]，三趟一致）
    NC186: OK 五臂红集合各自命中，基线与还原后均 pass=39/fail=0
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=c53749312a431a4e 与钉值相同）

## nc187.build-core.log　(mtime 2026-12-20 02:28:11)

## nc187.build-verify.log　(mtime 2026-12-20 02:29:28)

## nc187.fail1.log　(mtime 2026-12-20 01:43:00)
      pass=40 fail=0  fail行=0 红集合=[]
      pass=40 fail=0  fail行=0 红集合=[]
      pass=40 fail=0  fail行=0 红集合=[]
      ⇒ 符合期望（PASS 红集合=[]，三趟一致）
    == NC-A) 删 Marshal 顶层的 IsAnyMap 分支 ⇒ 期望 6 条红（旧 4 条 + 批 184 新增的 order_multi/leaf_types 都在顶层） ==
      pass=34 fail=6  fail行=6 红集合=[realnest185.marshal.empty_top,realnest185.marshal.leaf_types,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar]
      pass=34 fail=6  fail行=6 红集合=[realnest185.marshal.empty_top,realnest185.marshal.leaf_types,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar]
      pass=34 fail=6  fail行=6 红集合=[realnest185.marshal.empty_top,realnest185.marshal.leaf_types,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar]
      ⇒ 符合期望（FAIL 红集合=[realnest185.marshal.empty_top,realnest185.marshal.leaf_types,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar]，三趟一致）
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=e3b0c44298fc1c14 与钉值相同）
    == NC-B) 删 appendMapValue 的 IsAnyMap 分支 ⇒ 期望 12 条红（嵌套形状 5 + provider.inline_* 3 + chain.* 3 + leaf_types） ==
      pass=25 fail=15  fail行=16 红集合=[realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.leaf_types,realnest185.marshal.nested_empty,realnest185.marshal.nested_order,realnest185.marshal.quote_has,realnest185.marshal.roundtrip,realnest185.marshal.three,realnest185.provider.file_count,realnest185.provider.file_noerr,realnest185.provider.file_smux,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux]
      pass=25 fail=15  fail行=16 红集合=[realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.leaf_types,realnest185.marshal.nested_empty,realnest185.marshal.nested_order,realnest185.marshal.quote_has,realnest185.marshal.roundtrip,realnest185.marshal.three,realnest185.provider.file_count,realnest185.provider.file_noerr,realnest185.provider.file_smux,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux]
      pass=25 fail=15  fail行=16 红集合=[realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.leaf_types,realnest185.marshal.nested_empty,realnest185.marshal.nested_order,realnest185.marshal.quote_has,realnest185.marshal.roundtrip,realnest185.marshal.three,realnest185.provider.file_count,realnest185.provider.file_noerr,realnest185.provider.file_smux,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux]
      FATAL 红集合不符：期望 [realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.leaf_types,realnest185.marshal.nested_empty,realnest185.marshal.nested_order,realnest185.marshal.quote_has,realnest185.marshal.roundtrip,realnest185.marshal.three,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux]，实得 [realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.leaf_types,realnest185.marshal.nested_empty,realnest185.marshal.nested_order,realnest185.marshal.quote_has,realnest185.marshal.roundtrip,realnest185.marshal.three,realnest185.provider.file_count,realnest185.provider.file_noerr,realnest185.provider.file_smux,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux]
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=e3b0c44298fc1c14 与钉值相同）
    == NC-C) 只删 appendSeqEntry 的 IsAnyMap 分支 ⇒ 期望 5 条红（seq_* 3 + three + roundtrip） ==
      pass=35 fail=5  fail行=5 红集合=[realnest185.marshal.roundtrip,realnest185.marshal.seq_empty,realnest185.marshal.seq_inline,realnest185.marshal.seq_onekey,realnest185.marshal.three]
      pass=35 fail=5  fail行=5 红集合=[realnest185.marshal.roundtrip,realnest185.marshal.seq_empty,realnest185.marshal.seq_inline,realnest185.marshal.seq_onekey,realnest185.marshal.three]
      pass=35 fail=5  fail行=5 红集合=[realnest185.marshal.roundtrip,realnest185.marshal.seq_empty,realnest185.marshal.seq_inline,realnest185.marshal.seq_onekey,realnest185.marshal.three]
      ⇒ 符合期望（FAIL 红集合=[realnest185.marshal.roundtrip,realnest185.marshal.seq_empty,realnest185.marshal.seq_inline,realnest185.marshal.seq_onekey,realnest185.marshal.three]，三趟一致）
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=e3b0c44298fc1c14 与钉值相同）
    == NC-D) AnyMap 腿改走字典序（丢插入序）⇒ 期望 6 条红（旧 4 条 + order_multi + leaf_types；twin_* 键升序故不红） ==
      pass=34 fail=6  fail行=6 红集合=[realnest185.marshal.leaf_types,realnest185.marshal.nested_order,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.seq_inline,realnest185.marshal.three]
      pass=34 fail=6  fail行=6 红集合=[realnest185.marshal.leaf_types,realnest185.marshal.nested_order,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.seq_inline,realnest185.marshal.three]
      pass=34 fail=6  fail行=6 红集合=[realnest185.marshal.leaf_types,realnest185.marshal.nested_order,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.seq_inline,realnest185.marshal.three]
      ⇒ 符合期望（FAIL 红集合=[realnest185.marshal.leaf_types,realnest185.marshal.nested_order,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.seq_inline,realnest185.marshal.three]，三趟一致）
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=e3b0c44298fc1c14 与钉值相同）
    == NC-E) scalarText 末尾 throw 换成占位文本 ⇒ 期望 unsup_top/unsup_nested 红 ==
      pass=38 fail=2  fail行=2 红集合=[realnest185.marshal.unsup_nested,realnest185.marshal.unsup_top]
      pass=38 fail=2  fail行=2 红集合=[realnest185.marshal.unsup_nested,realnest185.marshal.unsup_top]
      pass=38 fail=2  fail行=2 红集合=[realnest185.marshal.unsup_nested,realnest185.marshal.unsup_top]
      ⇒ 符合期望（FAIL 红集合=[realnest185.marshal.unsup_nested,realnest185.marshal.unsup_top]，三趟一致）
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=e3b0c44298fc1c14 与钉值相同）
    == NC-F) AnyMap 腿改走**逆插入序**（方向维，替代已证伪的 HashMap 桶序臂）⇒ 期望 8 条红（D 的 6 条 + twin_scalar/twin_quote） ==
      pass=32 fail=8  fail行=8 红集合=[realnest185.marshal.leaf_types,realnest185.marshal.nested_order,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.seq_inline,realnest185.marshal.three,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar]
      pass=32 fail=8  fail行=8 红集合=[realnest185.marshal.leaf_types,realnest185.marshal.nested_order,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.seq_inline,realnest185.marshal.three,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar]
      pass=32 fail=8  fail行=8 红集合=[realnest185.marshal.leaf_types,realnest185.marshal.nested_order,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.seq_inline,realnest185.marshal.three,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar]
      ⇒ 符合期望（FAIL 红集合=[realnest185.marshal.leaf_types,realnest185.marshal.nested_order,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.seq_inline,realnest185.marshal.three,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar]，三趟一致）
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=e3b0c44298fc1c14 与钉值相同）
    == NC-G) scalarText 的 Bool 渲染成 yes/no ⇒ 期望恰 2 条红（three + leaf_types）；provider.*/chain.* 不红，因 decodeBoolValue 认 YAML 1.1 词 ==
      pass=29 fail=11  fail行=12 红集合=[realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.leaf_types,realnest185.marshal.three,realnest185.provider.file_count,realnest185.provider.file_noerr,realnest185.provider.file_smux,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux]
      pass=29 fail=11  fail行=12 红集合=[realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.leaf_types,realnest185.marshal.three,realnest185.provider.file_count,realnest185.provider.file_noerr,realnest185.provider.file_smux,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux]
      pass=29 fail=11  fail行=12 红集合=[realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.leaf_types,realnest185.marshal.three,realnest185.provider.file_count,realnest185.provider.file_noerr,realnest185.provider.file_smux,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux]
      FATAL 红集合不符：期望 [realnest185.marshal.leaf_types,realnest185.marshal.three]，实得 [realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.leaf_types,realnest185.marshal.three,realnest185.provider.file_count,realnest185.provider.file_noerr,realnest185.provider.file_smux,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux]
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=e3b0c44298fc1c14 与钉值相同）
      pass=40 fail=0  fail行=0 红集合=[]
      pass=40 fail=0  fail行=0 红集合=[]
      pass=40 fail=0  fail行=0 红集合=[]
      ⇒ 符合期望（PASS 红集合=[]，三趟一致）
    NC187: FAIL 见上方不符项（红集合不符/注入落空/恒等臂/还原失败都算）
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=e3b0c44298fc1c14 与钉值相同）

## nc187.log　(mtime 2026-12-20 02:29:28)
      pass=40 fail=0  fail行=0 红集合=[]
      pass=40 fail=0  fail行=0 红集合=[]
      pass=40 fail=0  fail行=0 红集合=[]
      ⇒ 符合期望（PASS 红集合=[]，三趟一致）
    == NC-A) 删 Marshal 顶层的 IsAnyMap 分支 ⇒ 期望 6 条红（旧 4 条 + 批 184 新增的 order_multi/leaf_types 都在顶层） ==
      pass=34 fail=6  fail行=6 红集合=[realnest185.marshal.empty_top,realnest185.marshal.leaf_types,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar]
      pass=34 fail=6  fail行=6 红集合=[realnest185.marshal.empty_top,realnest185.marshal.leaf_types,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar]
      pass=34 fail=6  fail行=6 红集合=[realnest185.marshal.empty_top,realnest185.marshal.leaf_types,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar]
      ⇒ 符合期望（FAIL 红集合=[realnest185.marshal.empty_top,realnest185.marshal.leaf_types,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar]，三趟一致）
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=e3b0c44298fc1c14 与钉值相同）
    == NC-B) 删 appendMapValue 的 IsAnyMap 分支 ⇒ 期望 15 条红（嵌套形状 5 + provider.inline_* 3 + provider.file_* 3 + chain.* 3 + leaf_types）。批 184 补牙给面件 yaml.cj:129-131 加了 smux 块，file 腿从此也吃嵌套 map ⇒ 旧期望 12 失效（坑 615：改了判据输入就要全臂重推，不是只加新条） ==
      pass=25 fail=15  fail行=16 红集合=[realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.leaf_types,realnest185.marshal.nested_empty,realnest185.marshal.nested_order,realnest185.marshal.quote_has,realnest185.marshal.roundtrip,realnest185.marshal.three,realnest185.provider.file_count,realnest185.provider.file_noerr,realnest185.provider.file_smux,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux]
      pass=25 fail=15  fail行=16 红集合=[realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.leaf_types,realnest185.marshal.nested_empty,realnest185.marshal.nested_order,realnest185.marshal.quote_has,realnest185.marshal.roundtrip,realnest185.marshal.three,realnest185.provider.file_count,realnest185.provider.file_noerr,realnest185.provider.file_smux,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux]
      pass=25 fail=15  fail行=16 红集合=[realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.leaf_types,realnest185.marshal.nested_empty,realnest185.marshal.nested_order,realnest185.marshal.quote_has,realnest185.marshal.roundtrip,realnest185.marshal.three,realnest185.provider.file_count,realnest185.provider.file_noerr,realnest185.provider.file_smux,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux]
      ⇒ 符合期望（FAIL 红集合=[realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.leaf_types,realnest185.marshal.nested_empty,realnest185.marshal.nested_order,realnest185.marshal.quote_has,realnest185.marshal.roundtrip,realnest185.marshal.three,realnest185.provider.file_count,realnest185.provider.file_noerr,realnest185.provider.file_smux,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux]，三趟一致）
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=e3b0c44298fc1c14 与钉值相同）
    == NC-C) 只删 appendSeqEntry 的 IsAnyMap 分支 ⇒ 期望 5 条红（seq_* 3 + three + roundtrip） ==
      pass=35 fail=5  fail行=5 红集合=[realnest185.marshal.roundtrip,realnest185.marshal.seq_empty,realnest185.marshal.seq_inline,realnest185.marshal.seq_onekey,realnest185.marshal.three]
      pass=35 fail=5  fail行=5 红集合=[realnest185.marshal.roundtrip,realnest185.marshal.seq_empty,realnest185.marshal.seq_inline,realnest185.marshal.seq_onekey,realnest185.marshal.three]
      pass=35 fail=5  fail行=5 红集合=[realnest185.marshal.roundtrip,realnest185.marshal.seq_empty,realnest185.marshal.seq_inline,realnest185.marshal.seq_onekey,realnest185.marshal.three]
      ⇒ 符合期望（FAIL 红集合=[realnest185.marshal.roundtrip,realnest185.marshal.seq_empty,realnest185.marshal.seq_inline,realnest185.marshal.seq_onekey,realnest185.marshal.three]，三趟一致）
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=e3b0c44298fc1c14 与钉值相同）
    == NC-D) AnyMap 腿改走字典序（丢插入序）⇒ 期望 6 条红（旧 4 条 + order_multi + leaf_types；twin_* 键升序故不红） ==
      pass=34 fail=6  fail行=6 红集合=[realnest185.marshal.leaf_types,realnest185.marshal.nested_order,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.seq_inline,realnest185.marshal.three]
      pass=34 fail=6  fail行=6 红集合=[realnest185.marshal.leaf_types,realnest185.marshal.nested_order,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.seq_inline,realnest185.marshal.three]
      pass=34 fail=6  fail行=6 红集合=[realnest185.marshal.leaf_types,realnest185.marshal.nested_order,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.seq_inline,realnest185.marshal.three]
      ⇒ 符合期望（FAIL 红集合=[realnest185.marshal.leaf_types,realnest185.marshal.nested_order,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.seq_inline,realnest185.marshal.three]，三趟一致）
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=e3b0c44298fc1c14 与钉值相同）
    == NC-E) scalarText 末尾 throw 换成占位文本 ⇒ 期望 unsup_top/unsup_nested 红 ==
      pass=38 fail=2  fail行=2 红集合=[realnest185.marshal.unsup_nested,realnest185.marshal.unsup_top]
      pass=38 fail=2  fail行=2 红集合=[realnest185.marshal.unsup_nested,realnest185.marshal.unsup_top]
      pass=38 fail=2  fail行=2 红集合=[realnest185.marshal.unsup_nested,realnest185.marshal.unsup_top]
      ⇒ 符合期望（FAIL 红集合=[realnest185.marshal.unsup_nested,realnest185.marshal.unsup_top]，三趟一致）
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=e3b0c44298fc1c14 与钉值相同）
    == NC-F) AnyMap 腿改走**逆插入序**（方向维，替代已证伪的 HashMap 桶序臂）⇒ 期望 8 条红（D 的 6 条 + twin_scalar/twin_quote） ==
      pass=32 fail=8  fail行=8 红集合=[realnest185.marshal.leaf_types,realnest185.marshal.nested_order,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.seq_inline,realnest185.marshal.three,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar]
      pass=32 fail=8  fail行=8 红集合=[realnest185.marshal.leaf_types,realnest185.marshal.nested_order,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.seq_inline,realnest185.marshal.three,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar]
      pass=32 fail=8  fail行=8 红集合=[realnest185.marshal.leaf_types,realnest185.marshal.nested_order,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.seq_inline,realnest185.marshal.three,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar]
      ⇒ 符合期望（FAIL 红集合=[realnest185.marshal.leaf_types,realnest185.marshal.nested_order,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.seq_inline,realnest185.marshal.three,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar]，三趟一致）
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=e3b0c44298fc1c14 与钉值相同）
    == NC-G) scalarText 的 Bool 渲染成 yes/no ⇒ 期望 11 条红（marshal.three/leaf_types + provider.file_* 3 + provider.inline_* 3 + chain.* 3）。原推『provider/chain 不红，因 decodeBoolValue 认 YAML 1.1 词』已证伪（坑 616）：那条词表分支被 structure.cj:552 的 option.GoYamlMode 门控，而子解码点（adapter/parser.cj:78 等）都是默认 false ⇒ 回解 yes 到 Bool 目标即抛。门控一改就得重推本臂 ==
      pass=29 fail=11  fail行=12 红集合=[realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.leaf_types,realnest185.marshal.three,realnest185.provider.file_count,realnest185.provider.file_noerr,realnest185.provider.file_smux,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux]
      pass=29 fail=11  fail行=12 红集合=[realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.leaf_types,realnest185.marshal.three,realnest185.provider.file_count,realnest185.provider.file_noerr,realnest185.provider.file_smux,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux]
      pass=29 fail=11  fail行=12 红集合=[realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.leaf_types,realnest185.marshal.three,realnest185.provider.file_count,realnest185.provider.file_noerr,realnest185.provider.file_smux,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux]
      ⇒ 符合期望（FAIL 红集合=[realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.leaf_types,realnest185.marshal.three,realnest185.provider.file_count,realnest185.provider.file_noerr,realnest185.provider.file_smux,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux]，三趟一致）
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=e3b0c44298fc1c14 与钉值相同）
      pass=40 fail=0  fail行=0 红集合=[]
      pass=40 fail=0  fail行=0 红集合=[]
      pass=40 fail=0  fail行=0 红集合=[]
      ⇒ 符合期望（PASS 红集合=[]，三趟一致）
    NC187: OK 七臂红集合各自命中，基线与还原后均 pass=40/fail=0
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=e3b0c44298fc1c14 与钉值相同）

## nc187.ok187.log　(mtime 2026-12-20 02:29:28)
      pass=40 fail=0  fail行=0 红集合=[]
      pass=40 fail=0  fail行=0 红集合=[]
      pass=40 fail=0  fail行=0 红集合=[]
      ⇒ 符合期望（PASS 红集合=[]，三趟一致）
    == NC-A) 删 Marshal 顶层的 IsAnyMap 分支 ⇒ 期望 6 条红（旧 4 条 + 批 184 新增的 order_multi/leaf_types 都在顶层） ==
      pass=34 fail=6  fail行=6 红集合=[realnest185.marshal.empty_top,realnest185.marshal.leaf_types,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar]
      pass=34 fail=6  fail行=6 红集合=[realnest185.marshal.empty_top,realnest185.marshal.leaf_types,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar]
      pass=34 fail=6  fail行=6 红集合=[realnest185.marshal.empty_top,realnest185.marshal.leaf_types,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar]
      ⇒ 符合期望（FAIL 红集合=[realnest185.marshal.empty_top,realnest185.marshal.leaf_types,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar]，三趟一致）
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=e3b0c44298fc1c14 与钉值相同）
    == NC-B) 删 appendMapValue 的 IsAnyMap 分支 ⇒ 期望 15 条红（嵌套形状 5 + provider.inline_* 3 + provider.file_* 3 + chain.* 3 + leaf_types）。批 184 补牙给面件 yaml.cj:129-131 加了 smux 块，file 腿从此也吃嵌套 map ⇒ 旧期望 12 失效（坑 615：改了判据输入就要全臂重推，不是只加新条） ==
      pass=25 fail=15  fail行=16 红集合=[realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.leaf_types,realnest185.marshal.nested_empty,realnest185.marshal.nested_order,realnest185.marshal.quote_has,realnest185.marshal.roundtrip,realnest185.marshal.three,realnest185.provider.file_count,realnest185.provider.file_noerr,realnest185.provider.file_smux,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux]
      pass=25 fail=15  fail行=16 红集合=[realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.leaf_types,realnest185.marshal.nested_empty,realnest185.marshal.nested_order,realnest185.marshal.quote_has,realnest185.marshal.roundtrip,realnest185.marshal.three,realnest185.provider.file_count,realnest185.provider.file_noerr,realnest185.provider.file_smux,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux]
      pass=25 fail=15  fail行=16 红集合=[realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.leaf_types,realnest185.marshal.nested_empty,realnest185.marshal.nested_order,realnest185.marshal.quote_has,realnest185.marshal.roundtrip,realnest185.marshal.three,realnest185.provider.file_count,realnest185.provider.file_noerr,realnest185.provider.file_smux,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux]
      ⇒ 符合期望（FAIL 红集合=[realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.leaf_types,realnest185.marshal.nested_empty,realnest185.marshal.nested_order,realnest185.marshal.quote_has,realnest185.marshal.roundtrip,realnest185.marshal.three,realnest185.provider.file_count,realnest185.provider.file_noerr,realnest185.provider.file_smux,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux]，三趟一致）
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=e3b0c44298fc1c14 与钉值相同）
    == NC-C) 只删 appendSeqEntry 的 IsAnyMap 分支 ⇒ 期望 5 条红（seq_* 3 + three + roundtrip） ==
      pass=35 fail=5  fail行=5 红集合=[realnest185.marshal.roundtrip,realnest185.marshal.seq_empty,realnest185.marshal.seq_inline,realnest185.marshal.seq_onekey,realnest185.marshal.three]
      pass=35 fail=5  fail行=5 红集合=[realnest185.marshal.roundtrip,realnest185.marshal.seq_empty,realnest185.marshal.seq_inline,realnest185.marshal.seq_onekey,realnest185.marshal.three]
      pass=35 fail=5  fail行=5 红集合=[realnest185.marshal.roundtrip,realnest185.marshal.seq_empty,realnest185.marshal.seq_inline,realnest185.marshal.seq_onekey,realnest185.marshal.three]
      ⇒ 符合期望（FAIL 红集合=[realnest185.marshal.roundtrip,realnest185.marshal.seq_empty,realnest185.marshal.seq_inline,realnest185.marshal.seq_onekey,realnest185.marshal.three]，三趟一致）
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=e3b0c44298fc1c14 与钉值相同）
    == NC-D) AnyMap 腿改走字典序（丢插入序）⇒ 期望 6 条红（旧 4 条 + order_multi + leaf_types；twin_* 键升序故不红） ==
      pass=34 fail=6  fail行=6 红集合=[realnest185.marshal.leaf_types,realnest185.marshal.nested_order,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.seq_inline,realnest185.marshal.three]
      pass=34 fail=6  fail行=6 红集合=[realnest185.marshal.leaf_types,realnest185.marshal.nested_order,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.seq_inline,realnest185.marshal.three]
      pass=34 fail=6  fail行=6 红集合=[realnest185.marshal.leaf_types,realnest185.marshal.nested_order,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.seq_inline,realnest185.marshal.three]
      ⇒ 符合期望（FAIL 红集合=[realnest185.marshal.leaf_types,realnest185.marshal.nested_order,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.seq_inline,realnest185.marshal.three]，三趟一致）
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=e3b0c44298fc1c14 与钉值相同）
    == NC-E) scalarText 末尾 throw 换成占位文本 ⇒ 期望 unsup_top/unsup_nested 红 ==
      pass=38 fail=2  fail行=2 红集合=[realnest185.marshal.unsup_nested,realnest185.marshal.unsup_top]
      pass=38 fail=2  fail行=2 红集合=[realnest185.marshal.unsup_nested,realnest185.marshal.unsup_top]
      pass=38 fail=2  fail行=2 红集合=[realnest185.marshal.unsup_nested,realnest185.marshal.unsup_top]
      ⇒ 符合期望（FAIL 红集合=[realnest185.marshal.unsup_nested,realnest185.marshal.unsup_top]，三趟一致）
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=e3b0c44298fc1c14 与钉值相同）
    == NC-F) AnyMap 腿改走**逆插入序**（方向维，替代已证伪的 HashMap 桶序臂）⇒ 期望 8 条红（D 的 6 条 + twin_scalar/twin_quote） ==
      pass=32 fail=8  fail行=8 红集合=[realnest185.marshal.leaf_types,realnest185.marshal.nested_order,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.seq_inline,realnest185.marshal.three,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar]
      pass=32 fail=8  fail行=8 红集合=[realnest185.marshal.leaf_types,realnest185.marshal.nested_order,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.seq_inline,realnest185.marshal.three,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar]
      pass=32 fail=8  fail行=8 红集合=[realnest185.marshal.leaf_types,realnest185.marshal.nested_order,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.seq_inline,realnest185.marshal.three,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar]
      ⇒ 符合期望（FAIL 红集合=[realnest185.marshal.leaf_types,realnest185.marshal.nested_order,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.seq_inline,realnest185.marshal.three,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar]，三趟一致）
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=e3b0c44298fc1c14 与钉值相同）
    == NC-G) scalarText 的 Bool 渲染成 yes/no ⇒ 期望 11 条红（marshal.three/leaf_types + provider.file_* 3 + provider.inline_* 3 + chain.* 3）。原推『provider/chain 不红，因 decodeBoolValue 认 YAML 1.1 词』已证伪（坑 616）：那条词表分支被 structure.cj:552 的 option.GoYamlMode 门控，而子解码点（adapter/parser.cj:78 等）都是默认 false ⇒ 回解 yes 到 Bool 目标即抛。门控一改就得重推本臂 ==
      pass=29 fail=11  fail行=12 红集合=[realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.leaf_types,realnest185.marshal.three,realnest185.provider.file_count,realnest185.provider.file_noerr,realnest185.provider.file_smux,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux]
      pass=29 fail=11  fail行=12 红集合=[realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.leaf_types,realnest185.marshal.three,realnest185.provider.file_count,realnest185.provider.file_noerr,realnest185.provider.file_smux,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux]
      pass=29 fail=11  fail行=12 红集合=[realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.leaf_types,realnest185.marshal.three,realnest185.provider.file_count,realnest185.provider.file_noerr,realnest185.provider.file_smux,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux]
      ⇒ 符合期望（FAIL 红集合=[realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.leaf_types,realnest185.marshal.three,realnest185.provider.file_count,realnest185.provider.file_noerr,realnest185.provider.file_smux,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux]，三趟一致）
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=e3b0c44298fc1c14 与钉值相同）
      pass=40 fail=0  fail行=0 红集合=[]
      pass=40 fail=0  fail行=0 红集合=[]
      pass=40 fail=0  fail行=0 红集合=[]
      ⇒ 符合期望（PASS 红集合=[]，三趟一致）
    NC187: OK 七臂红集合各自命中，基线与还原后均 pass=40/fail=0
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=e3b0c44298fc1c14 与钉值相同）

## nc187.oom1.log　(mtime 2026-12-20 02:02:57)
      pass=40 fail=0  fail行=0 红集合=[]
      pass=40 fail=0  fail行=0 红集合=[]
      pass=40 fail=0  fail行=0 红集合=[]
      ⇒ 符合期望（PASS 红集合=[]，三趟一致）
    == NC-A) 删 Marshal 顶层的 IsAnyMap 分支 ⇒ 期望 6 条红（旧 4 条 + 批 184 新增的 order_multi/leaf_types 都在顶层） ==
      pass=34 fail=6  fail行=6 红集合=[realnest185.marshal.empty_top,realnest185.marshal.leaf_types,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar]
      pass=34 fail=6  fail行=6 红集合=[realnest185.marshal.empty_top,realnest185.marshal.leaf_types,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar]
      pass=34 fail=6  fail行=6 红集合=[realnest185.marshal.empty_top,realnest185.marshal.leaf_types,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar]
      ⇒ 符合期望（FAIL 红集合=[realnest185.marshal.empty_top,realnest185.marshal.leaf_types,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar]，三趟一致）
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=e3b0c44298fc1c14 与钉值相同）
    == NC-B) 删 appendMapValue 的 IsAnyMap 分支 ⇒ 期望 15 条红（嵌套形状 5 + provider.inline_* 3 + provider.file_* 3 + chain.* 3 + leaf_types）。批 184 补牙给面件  加了  块，file 腿从此也吃嵌套 map ⇒ 旧期望 12 失效（坑 615：改了判据输入就要全臂重推，不是只加新条） ==
      pass=25 fail=15  fail行=16 红集合=[realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.leaf_types,realnest185.marshal.nested_empty,realnest185.marshal.nested_order,realnest185.marshal.quote_has,realnest185.marshal.roundtrip,realnest185.marshal.three,realnest185.provider.file_count,realnest185.provider.file_noerr,realnest185.provider.file_smux,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux]
      pass=25 fail=15  fail行=16 红集合=[realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.leaf_types,realnest185.marshal.nested_empty,realnest185.marshal.nested_order,realnest185.marshal.quote_has,realnest185.marshal.roundtrip,realnest185.marshal.three,realnest185.provider.file_count,realnest185.provider.file_noerr,realnest185.provider.file_smux,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux]
      pass=25 fail=15  fail行=16 红集合=[realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.leaf_types,realnest185.marshal.nested_empty,realnest185.marshal.nested_order,realnest185.marshal.quote_has,realnest185.marshal.roundtrip,realnest185.marshal.three,realnest185.provider.file_count,realnest185.provider.file_noerr,realnest185.provider.file_smux,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux]
      ⇒ 符合期望（FAIL 红集合=[realnest185.chain.count,realnest185.chain.parse,realnest185.chain.smux,realnest185.marshal.leaf_types,realnest185.marshal.nested_empty,realnest185.marshal.nested_order,realnest185.marshal.quote_has,realnest185.marshal.roundtrip,realnest185.marshal.three,realnest185.provider.file_count,realnest185.provider.file_noerr,realnest185.provider.file_smux,realnest185.provider.inline_count,realnest185.provider.inline_noerr,realnest185.provider.inline_smux]，三趟一致）
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=e3b0c44298fc1c14 与钉值相同）
    == NC-C) 只删 appendSeqEntry 的 IsAnyMap 分支 ⇒ 期望 5 条红（seq_* 3 + three + roundtrip） ==
      pass=35 fail=5  fail行=5 红集合=[realnest185.marshal.roundtrip,realnest185.marshal.seq_empty,realnest185.marshal.seq_inline,realnest185.marshal.seq_onekey,realnest185.marshal.three]
      pass=35 fail=5  fail行=5 红集合=[realnest185.marshal.roundtrip,realnest185.marshal.seq_empty,realnest185.marshal.seq_inline,realnest185.marshal.seq_onekey,realnest185.marshal.three]
      pass=35 fail=5  fail行=5 红集合=[realnest185.marshal.roundtrip,realnest185.marshal.seq_empty,realnest185.marshal.seq_inline,realnest185.marshal.seq_onekey,realnest185.marshal.three]
      ⇒ 符合期望（FAIL 红集合=[realnest185.marshal.roundtrip,realnest185.marshal.seq_empty,realnest185.marshal.seq_inline,realnest185.marshal.seq_onekey,realnest185.marshal.three]，三趟一致）
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=e3b0c44298fc1c14 与钉值相同）
    == NC-D) AnyMap 腿改走字典序（丢插入序）⇒ 期望 6 条红（旧 4 条 + order_multi + leaf_types；twin_* 键升序故不红） ==
      pass=34 fail=6  fail行=6 红集合=[realnest185.marshal.leaf_types,realnest185.marshal.nested_order,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.seq_inline,realnest185.marshal.three]
      pass=34 fail=6  fail行=6 红集合=[realnest185.marshal.leaf_types,realnest185.marshal.nested_order,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.seq_inline,realnest185.marshal.three]
      pass=34 fail=6  fail行=6 红集合=[realnest185.marshal.leaf_types,realnest185.marshal.nested_order,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.seq_inline,realnest185.marshal.three]
      ⇒ 符合期望（FAIL 红集合=[realnest185.marshal.leaf_types,realnest185.marshal.nested_order,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.seq_inline,realnest185.marshal.three]，三趟一致）
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=e3b0c44298fc1c14 与钉值相同）
    == NC-E) scalarText 末尾 throw 换成占位文本 ⇒ 期望 unsup_top/unsup_nested 红 ==
      pass=38 fail=2  fail行=2 红集合=[realnest185.marshal.unsup_nested,realnest185.marshal.unsup_top]
      pass=38 fail=2  fail行=2 红集合=[realnest185.marshal.unsup_nested,realnest185.marshal.unsup_top]
      pass=38 fail=2  fail行=2 红集合=[realnest185.marshal.unsup_nested,realnest185.marshal.unsup_top]
      ⇒ 符合期望（FAIL 红集合=[realnest185.marshal.unsup_nested,realnest185.marshal.unsup_top]，三趟一致）
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=e3b0c44298fc1c14 与钉值相同）
    == NC-F) AnyMap 腿改走**逆插入序**（方向维，替代已证伪的 HashMap 桶序臂）⇒ 期望 8 条红（D 的 6 条 + twin_scalar/twin_quote） ==
      pass=32 fail=8  fail行=8 红集合=[realnest185.marshal.leaf_types,realnest185.marshal.nested_order,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.seq_inline,realnest185.marshal.three,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar]
      pass=32 fail=8  fail行=8 红集合=[realnest185.marshal.leaf_types,realnest185.marshal.nested_order,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.seq_inline,realnest185.marshal.three,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar]
      pass=32 fail=8  fail行=8 红集合=[realnest185.marshal.leaf_types,realnest185.marshal.nested_order,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.seq_inline,realnest185.marshal.three,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar]
      ⇒ 符合期望（FAIL 红集合=[realnest185.marshal.leaf_types,realnest185.marshal.nested_order,realnest185.marshal.order,realnest185.marshal.order_multi,realnest185.marshal.seq_inline,realnest185.marshal.three,realnest185.marshal.twin_quote,realnest185.marshal.twin_scalar]，三趟一致）
      还原已自证（与备份逐字节一致，且 git 侧差异哈希=e3b0c44298fc1c14 与钉值相同）

## nc188.log　(mtime 2026-12-20 05:40:46)
    NC188: OK 三哨兵×三臂 10/10 全过，红集合与独立推导双向核对通过，真树 src 改动集 == 放行清单

## nc188.post169.log　(mtime 2026-12-20 04:13:28)
    NC188: OK 三哨兵×三臂 10/10 全过，红集合与独立推导双向核对通过，真树 src 零改动

## nc189.log　(mtime 2026-12-20 04:55:09)
    NC189: OK 六臂 6/6 全过（回退即红 / 诱饵不红 / 加锁回搬点名 / 基线账两向），真树改动集 == ALLOW_DIRTY

## nc190.log　(mtime 2026-12-20 05:40:27)
    NC190: OK 六臂 6/6 全过（回退即红 / 诱饵不红 / 换锁照样红 / 基线账两向 1->0），真树改动集 == 放行清单

## ncpump185.log　(mtime 2026-12-19 21:59:31)
      D1 t1 pass=72 fail=2 spin=0 parked=1 红集合=[sig152.lead.gate sig152.pump.proc.delivered ] 21:54:43
      D1 t2 pass=72 fail=2 spin=0 parked=1 红集合=[sig152.lead.gate sig152.pump.proc.delivered ] 21:54:50
      D1 t3 pass=72 fail=2 spin=0 parked=1 红集合=[sig152.lead.gate sig152.pump.proc.delivered ] 21:54:58
      还原三层自证通过（sha 相等 + git 对 HEAD 零差异）sha(S)=1651e9ab778b sha(E)=0969685c50b3
      D2 t1 pass=63 fail=11 spin=-1 parked=-1 红集合=[sig152.pump.burst.sent sig152.pump.hit sig152.pump.hup.sent sig152.pump.polls sig152.pump.proc.delivered sig152.pump.proc.premise sig152.pump.proc.sent sig152.pump.reloads sig152.pump.slow.path sig152.pump.terminated sig152.pump.term.sent ] 21:56:20
      D2 t2 pass=63 fail=11 spin=-1 parked=-1 红集合=[sig152.pump.burst.sent sig152.pump.hit sig152.pump.hup.sent sig152.pump.polls sig152.pump.proc.delivered sig152.pump.proc.premise sig152.pump.proc.sent sig152.pump.reloads sig152.pump.slow.path sig152.pump.terminated sig152.pump.term.sent ] 21:56:25
      D2 t3 pass=63 fail=11 spin=-1 parked=-1 红集合=[sig152.pump.burst.sent sig152.pump.hit sig152.pump.hup.sent sig152.pump.polls sig152.pump.proc.delivered sig152.pump.proc.premise sig152.pump.proc.sent sig152.pump.reloads sig152.pump.slow.path sig152.pump.terminated sig152.pump.term.sent ] 21:56:30
      还原三层自证通过（sha 相等 + git 对 HEAD 零差异）sha(S)=1651e9ab778b sha(E)=0969685c50b3
      D3 t1 pass=73 fail=1 spin=40 parked=0 红集合=[sig152.pump.proc.premise ] 21:57:54
      D3 t2 pass=73 fail=1 spin=40 parked=0 红集合=[sig152.pump.proc.premise ] 21:57:57
      D3 t3 pass=73 fail=1 spin=40 parked=0 红集合=[sig152.pump.proc.premise ] 21:58:00
      还原三层自证通过（sha 相等 + git 对 HEAD 零差异）sha(S)=1651e9ab778b sha(E)=0969685c50b3
      Z1 t1 pass=74 fail=0 FAILn=0 红集合=[NONE] 21:59:25
      Z1 t2 pass=74 fail=0 FAILn=0 红集合=[NONE] 21:59:28
      Z1 t3 pass=74 fail=0 FAILn=0 红集合=[NONE] 21:59:30
    NCPUMP185: OK 本轮所跑臂（D1 D2 D3）各过「必含 ⊆ 实测 ⊆ 必含∪白名单」与「diag 形状」两条断言，还原已自证 21:59:31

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

## load149b.log　(mtime 2026-12-19 21:34:43)
      r2 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=1] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 spin=0 pended=0 pendNow=0] 21:32:00 load=7.22
      r3 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:32:02 load=7.22
      r4 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=1] lead[caught=true tries=2] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:32:05 load=9.84
      r5 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:32:08 load=9.84
      r6 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:32:11 load=12.50
      r7 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 spin=0 pended=0 pendNow=0] 21:32:14 load=12.50
      r8 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 spin=0 pended=0 pendNow=0] 21:32:17 load=14.78
      r9 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:32:19 load=16.88
      r10 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 spin=0 pended=0 pendNow=0] 21:32:22 load=16.88
      r11 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:32:25 load=18.81
      r12 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 spin=0 pended=0 pendNow=0] 21:32:28 load=18.81
      r13 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=1] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:32:30 load=20.75
      r14 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:32:33 load=20.75
      r15 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 spin=0 pended=0 pendNow=0] 21:32:36 load=22.29
      r16 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 spin=0 pended=0 pendNow=0] 21:32:39 load=22.29
      r17 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 spin=0 pended=0 pendNow=0] 21:32:41 load=23.79
      r18 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:32:44 load=25.33
      r19 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:32:47 load=25.33
      r20 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:32:50 load=26.66
      r21 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=4] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:32:53 load=26.66
      r22 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=1] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:32:55 load=27.73
      r23 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[thread h0=5 sent=1 wait=2 hits=6 parked=1 spin=14 pended=0 pendNow=0] 21:32:59 load=27.73
      r24 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:33:02 load=28.96
      r25 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=1] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:33:04 load=29.92
      r26 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 spin=0 pended=0 pendNow=0] 21:33:07 load=29.92
      r27 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:33:10 load=31.37
      r28 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:33:12 load=31.37
      r29 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 spin=0 pended=0 pendNow=0] 21:33:15 load=32.22
      r30 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 spin=0 pended=0 pendNow=0] 21:33:18 load=32.22
      r31 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 spin=0 pended=0 pendNow=0] 21:33:21 load=33.08
      r32 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=1] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:33:23 load=33.08
      r33 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:33:26 load=33.96
      r34 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:33:29 load=33.96
      r35 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:33:32 load=34.60
      r36 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:33:34 load=35.43
      r37 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:33:37 load=35.43
      r38 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 spin=0 pended=0 pendNow=0] 21:33:40 load=35.88
      r39 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:33:42 load=35.88
      r40 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=2] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:33:45 load=36.53
      r41 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=1] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 spin=0 pended=0 pendNow=0] 21:33:48 load=36.53
      r42 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:33:51 load=37.05
      r43 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:33:53 load=37.05
      r44 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=5] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:33:57 load=37.29
      r45 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 spin=0 pended=0 pendNow=0] 21:33:59 load=37.58
      r46 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=3] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:34:02 load=37.58
      r47 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:34:05 load=38.10
      r48 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:34:08 load=38.10
      r49 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:34:11 load=38.25
      r50 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:34:13 load=38.25
      r51 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:34:16 load=38.55
      r52 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=1] lead[caught=true tries=1] pump[thread h0=5 sent=1 wait=2 hits=6 parked=1 spin=17 pended=0 pendNow=0] 21:34:19 load=38.67
      r53 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=1] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 spin=0 pended=0 pendNow=0] 21:34:22 load=38.67
      r54 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=1] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 spin=0 pended=0 pendNow=0] 21:34:25 load=38.85
      r55 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:34:28 load=38.85
      r56 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=2] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:34:31 load=39.03
      r57 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 spin=0 pended=0 pendNow=0] 21:34:33 load=39.03
      r58 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:34:36 load=39.18
      r59 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 spin=0 pended=0 pendNow=0] 21:34:39 load=39.18
      r60 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:34:42 load=39.33
    LOAD149B: OK 满载 60 趟**全绿**（红趟=0；premis 恒 1、strand.* 恒绿、自旋没用满 ⇒ 挂位前提每次真的成立）；moved 观测分桶已落 /home/zen/cjtmp/gate/out/load149b.rounds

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

## art186-cli.log　(mtime 2026-12-20 00:45:30)

## art186-core.log　(mtime 2026-12-20 00:44:19)

## art186-harbor.log　(mtime 2026-12-20 00:46:36)

## art186.log　(mtime 2026-12-20 00:46:36)
      指纹 ok：20 件与 tree186.manifest 逐字节一致
      SUMS OK 10 行（改前 10 行）
    ART186: OK 00:46:36

## art189-cli.log　(mtime 2026-12-20 04:58:49)

## art189-core.log　(mtime 2026-12-20 04:57:42)

## art189-harbor.log　(mtime 2026-12-20 04:59:55)

## art189.log　(mtime 2026-12-20 04:59:56)
      指纹 ok：21 件与 tree189.manifest 逐字节一致
      SUMS OK 10 行（改前 10 行）
    ART189: OK 04:59:56

## art190-cli.log　(mtime 2026-12-20 06:02:14)

## art190-core.log　(mtime 2026-12-20 06:01:08)

## art190-harbor.log　(mtime 2026-12-20 06:03:26)

## art190.log　(mtime 2026-12-20 06:03:26)
      指纹 ok：23 件与 tree190.manifest 逐字节一致
      SUMS OK 10 行（改前 10 行）
    ART190: OK 06:03:26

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

## g0.15557.log　(mtime 2026-12-19 20:34:36)
    round1 rc=0 exc=0 pass=15557 fail=0 20:29:03
    round2 rc=0 exc=0 pass=15557 fail=0 20:31:50
    round3 rc=0 exc=0 pass=15557 fail=0 20:34:36

## g0.15558.log　(mtime 2026-12-19 22:10:46)
    round1 rc=0 exc=0 pass=15558 fail=0 22:05:15
    round2 rc=0 exc=0 pass=15558 fail=0 22:08:00
    round3 rc=0 exc=0 pass=15558 fail=0 22:10:46

## g0.15597.log　(mtime 2026-12-20 00:40:04)
    round1 rc=0 exc=0 pass=15597 fail=0 00:34:31
    round2 rc=0 exc=0 pass=15597 fail=0 00:37:17
    round3 rc=0 exc=0 pass=15597 fail=0 00:40:04

## g0.15598.log　(mtime 2026-12-20 02:44:50)
    round1 rc=0 exc=0 pass=15598 fail=0 02:39:16
    round2 rc=0 exc=0 pass=15598 fail=0 02:42:04
    round3 rc=0 exc=0 pass=15598 fail=0 02:44:50

## g0_86.log　(mtime 2026-12-18 08:43:46)
    round1 rc=0 exc=0 pass=15198 fail=0 08:38:13
    round1 rc=0 exc=0 pass=15198 fail=0 08:38:13
    round2 rc=0 exc=0 pass=15198 fail=0 08:41:00
    round2 rc=0 exc=0 pass=15198 fail=0 08:41:00
    round3 rc=0 exc=0 pass=15198 fail=0 08:43:46

## g0_build.15198.log　(mtime 2026-12-18 08:35:28)

## g0_build.log　(mtime 2026-12-20 05:51:21)

## g0_build.nonum.log　(mtime 2026-12-18 09:36:04)

## g0_console.log　(mtime 2026-12-17 19:48:47)

## g0_launch.log　(mtime 2026-12-18 02:15:48)
    round1 rc=0 exc=0 pass=15116 fail=0 02:10:23
    round1 rc=0 exc=0 pass=15116 fail=0 02:10:23
    round2 rc=0 exc=0 pass=15116 fail=0 02:13:06
    round2 rc=0 exc=0 pass=15116 fail=0 02:13:06
    round3 rc=0 exc=0 pass=15116 fail=0 02:15:48

## g0.log　(mtime 2026-12-20 05:59:43)
    round1 rc=0 exc=0 pass=15624 fail=0 05:54:08
    round2 rc=0 exc=0 pass=15624 fail=0 05:56:56
    round3 rc=0 exc=0 pass=15624 fail=0 05:59:43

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

## g0_r1.15557.log　(mtime 2026-12-19 20:29:03)
    pass=15557 fail=0

## g0_r1.15558.log　(mtime 2026-12-19 22:05:15)
    pass=15558 fail=0

## g0_r1.15597.log　(mtime 2026-12-20 00:34:31)
    pass=15597 fail=0

## g0_r1.15598.log　(mtime 2026-12-20 02:39:16)
    pass=15598 fail=0

## g0_r1.log　(mtime 2026-12-20 05:54:08)
    pass=15624 fail=0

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

## g0_r2.15557.log　(mtime 2026-12-19 20:31:50)
    pass=15557 fail=0

## g0_r2.15558.log　(mtime 2026-12-19 22:08:00)
    pass=15558 fail=0

## g0_r2.15597.log　(mtime 2026-12-20 00:37:17)
    pass=15597 fail=0

## g0_r2.15598.log　(mtime 2026-12-20 02:42:04)
    pass=15598 fail=0

## g0_r2.log　(mtime 2026-12-20 05:56:56)
    pass=15624 fail=0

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

## g0_r3.15557.log　(mtime 2026-12-19 20:34:36)
    pass=15557 fail=0

## g0_r3.15558.log　(mtime 2026-12-19 22:10:46)
    pass=15558 fail=0

## g0_r3.15597.log　(mtime 2026-12-20 00:40:04)
    pass=15597 fail=0

## g0_r3.15598.log　(mtime 2026-12-20 02:44:50)
    pass=15598 fail=0

## g0_r3.log　(mtime 2026-12-20 05:59:43)
    pass=15624 fail=0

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

## step185-build-verify.log　(mtime 2026-12-19 22:01:03)

## step185.log　(mtime 2026-12-19 22:10:46)
      152A pass=74 fail=0  sig152.pump.proc h0=5 se
      152A pass=74 fail=0  sig152.pump.proc h0=5 se
      152A pass=74 fail=0  sig152.pump.proc h0=5 se
    VERDICT: GREEN  legs=3 red=0  head=2a64c85 branch=mutsumi dirty=True
    round1 rc=0 exc=0 pass=15558 fail=0 22:05:15
    round1 rc=0 exc=0 pass=15558 fail=0 22:05:15
    round2 rc=0 exc=0 pass=15558 fail=0 22:08:00
    round2 rc=0 exc=0 pass=15558 fail=0 22:08:00
    round3 rc=0 exc=0 pass=15558 fail=0 22:10:46
    round1 rc=0 exc=0 pass=15558 fail=0 22:05:15
    round2 rc=0 exc=0 pass=15558 fail=0 22:08:00
    round3 rc=0 exc=0 pass=15558 fail=0 22:10:46
    STEP185: OK  (全量合格轮 3/3，pass 期望 15558，本批零新面，+1 是前提断言)

## step186-build-core.log　(mtime 2026-12-20 00:29:06)

## step186-build-verify.log　(mtime 2026-12-20 00:30:24)

## step186.log　(mtime 2026-12-20 00:40:04)
      前置点名通过（修复在位 + 双尺自证 + 面 39 条 + NC186 已 OK + 对照件可取）
      185A pass=39 fail=0 红集=0条  realnest185.diag elem_om=true elem_hm_
      185A pass=39 fail=0 红集=0条  realnest185.diag elem_om=true elem_hm_
      185A pass=39 fail=0 红集=0条  realnest185.diag elem_om=true elem_hm_
    VERDICT: GREEN  legs=3 red=0  head=5925c14 branch=mutsumi dirty=True
    round1 rc=0 exc=0 pass=15597 fail=0 00:34:31
    round1 rc=0 exc=0 pass=15597 fail=0 00:34:31
    round2 rc=0 exc=0 pass=15597 fail=0 00:37:17
    round2 rc=0 exc=0 pass=15597 fail=0 00:37:17
    round3 rc=0 exc=0 pass=15597 fail=0 00:40:04
    round1 rc=0 exc=0 pass=15597 fail=0 00:34:31
    round2 rc=0 exc=0 pass=15597 fail=0 00:37:17
    round3 rc=0 exc=0 pass=15597 fail=0 00:40:04
    STEP186: OK rid=r20261220002800-2799187  (全量合格轮 3/3，pass 期望 15597=基线 15558 + 新面 39)

## step187-build-core.log　(mtime 2026-12-20 02:33:47)

## step187-build-verify.log　(mtime 2026-12-20 02:35:06)

## step187.log　(mtime 2026-12-20 02:44:51)
      185A pass=40 fail=0 合计=40（须 40）红集=0条
      185A pass=40 fail=0 合计=40（须 40）红集=0条
      185A pass=40 fail=0 合计=40（须 40）红集=0条
    VERDICT: GREEN  legs=3 red=0  head=936af9b branch=mutsumi dirty=True
    round1 rc=0 exc=0 pass=15598 fail=0 02:39:16
    round1 rc=0 exc=0 pass=15598 fail=0 02:39:16
    round2 rc=0 exc=0 pass=15598 fail=0 02:42:04
    round2 rc=0 exc=0 pass=15598 fail=0 02:42:04
    round3 rc=0 exc=0 pass=15598 fail=0 02:44:50
    round1 rc=0 exc=0 pass=15598 fail=0 02:39:16
    round2 rc=0 exc=0 pass=15598 fail=0 02:42:04
    round3 rc=0 exc=0 pass=15598 fail=0 02:44:50
    STEP187: OK rid=r20261220023241-3468977  (全量合格轮 3/3，pass 期望 15598=基线 15597 + 净增 1)

## step188-build-core.log　(mtime 2026-12-20 03:49:17)

## step188-build-verify.log　(mtime 2026-12-20 03:50:35)

## step188.log　(mtime 2026-12-20 04:00:21)
    VERDICT: GREEN  legs=3 red=0  head=9ddf81e branch=mutsumi dirty=True
    VERDICT: GREEN  legs=3 red=0  head=9ddf81e branch=mutsumi dirty=True
    round1 rc=0 exc=0 pass=15598 fail=0 03:54:48
    round1 rc=0 exc=0 pass=15598 fail=0 03:54:48
    round2 rc=0 exc=0 pass=15598 fail=0 03:57:34
    round2 rc=0 exc=0 pass=15598 fail=0 03:57:34
    round3 rc=0 exc=0 pass=15598 fail=0 04:00:21
    round1 rc=0 exc=0 pass=15598 fail=0 03:54:48
    round2 rc=0 exc=0 pass=15598 fail=0 03:57:34
    round3 rc=0 exc=0 pass=15598 fail=0 04:00:21
    STEP188: OK rid=r20261220034755-3539832  (全量合格轮 3/3，pass 期望 15598=基数 15598 + 净增 0)

## step189-build-core.log　(mtime 2026-12-20 04:42:50)

## step189-build-verify.log　(mtime 2026-12-20 04:44:08)

## step189.log　(mtime 2026-12-20 04:53:55)
    VERDICT: GREEN  legs=3 red=0  head=cf122cf branch=mutsumi dirty=True
    VERDICT: GREEN  legs=3 red=0  head=cf122cf branch=mutsumi dirty=True
    round1 rc=0 exc=0 pass=15598 fail=0 04:48:22
    round1 rc=0 exc=0 pass=15598 fail=0 04:48:22
    round2 rc=0 exc=0 pass=15598 fail=0 04:51:08
    round2 rc=0 exc=0 pass=15598 fail=0 04:51:08
    round3 rc=0 exc=0 pass=15598 fail=0 04:53:55
    round1 rc=0 exc=0 pass=15598 fail=0 04:48:22
    round2 rc=0 exc=0 pass=15598 fail=0 04:51:08
    round3 rc=0 exc=0 pass=15598 fail=0 04:53:55
    STEP189: OK rid=r20261220044120-3635393  (全量合格轮 3/3，pass 期望 15598=基数 15598 + 净增 0)

## step189.run.log　(mtime 2026-12-20 04:53:55)
    VERDICT: GREEN  legs=3 red=0  head=cf122cf branch=mutsumi dirty=True
    VERDICT: GREEN  legs=3 red=0  head=cf122cf branch=mutsumi dirty=True
    round1 rc=0 exc=0 pass=15598 fail=0 04:48:22
    round1 rc=0 exc=0 pass=15598 fail=0 04:48:22
    round2 rc=0 exc=0 pass=15598 fail=0 04:51:08
    round2 rc=0 exc=0 pass=15598 fail=0 04:51:08
    round3 rc=0 exc=0 pass=15598 fail=0 04:53:55
    round1 rc=0 exc=0 pass=15598 fail=0 04:48:22
    round2 rc=0 exc=0 pass=15598 fail=0 04:51:08
    round3 rc=0 exc=0 pass=15598 fail=0 04:53:55
    STEP189: OK rid=r20261220044120-3635393  (全量合格轮 3/3，pass 期望 15598=基数 15598 + 净增 0)

## step190-build-core.log　(mtime 2026-12-20 05:48:29)

## step190-build-verify.log　(mtime 2026-12-20 05:49:48)

## step190.log　(mtime 2026-12-20 05:59:43)
      反证三轮红 4 条（两主证 + 两派生）、前提/反证臂未变红、还原重建各 1 次且 sha 自证一致
      smoke1 pass=26 fail=0 RESULT: PASS
      smoke2 pass=26 fail=0 RESULT: PASS
      smoke3 pass=26 fail=0 RESULT: PASS
    VERDICT: GREEN  legs=3 red=0  head=34c055b branch=mutsumi dirty=True
    VERDICT: GREEN  legs=3 red=0  head=34c055b branch=mutsumi dirty=True
    round1 rc=0 exc=0 pass=15624 fail=0 05:54:08
    round1 rc=0 exc=0 pass=15624 fail=0 05:54:08
    round2 rc=0 exc=0 pass=15624 fail=0 05:56:56
    round2 rc=0 exc=0 pass=15624 fail=0 05:56:56
    round3 rc=0 exc=0 pass=15624 fail=0 05:59:43
    round1 rc=0 exc=0 pass=15624 fail=0 05:54:08
    round2 rc=0 exc=0 pass=15624 fail=0 05:56:56
    round3 rc=0 exc=0 pass=15624 fail=0 05:59:43
    STEP190: OK rid=r20261220054654-3829743  (全量合格轮 3/3，pass 期望 15624=基数 15598 + 净增 26)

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

## mas185.log　(mtime 2026-12-19 22:01:12)

## mas186.log　(mtime 2026-12-20 00:30:25)

## mas187.log　(mtime 2026-12-20 02:35:07)

## mas188.log　(mtime 2026-12-20 03:50:38)

## mas189.log　(mtime 2026-12-20 04:44:11)

## mas190.log　(mtime 2026-12-20 05:49:53)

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

## close185.log　(mtime 2026-12-19 22:10:58)
    chain ok 22:10:57（step185 已绿且进程退出、NCPUMP185 已 OK）
      SHA256SUMS rc=0，OK 10/10 行
    CLOSE185: OK 注入态双尺自证 + 面锚点原位 + 16 条沿用零改 + manifest 18 条 + 工件沿用相符 22:10:58

## close186.log　(mtime 2026-12-20 00:41:38)
    chain ok 00:41:38（step186 已绿且进程退出、NC186 已 OK）
      双尺自证通过（备份逐字节一致 + git 侧差异哈希相符）
      round1 rc=0 exc=0 pass=15597 fail=0 00:34:31
      round2 rc=0 exc=0 pass=15597 fail=0 00:37:17
      round3 rc=0 exc=0 pass=15597 fail=0 00:40:04
      全量三轮 pass=15597 fail=0 在盘（基线 15558 + 新面 39）
      SHA256SUMS rc=0，OK 10/10 行
    CLOSE186: OK 双尺自证 + 面锚点原位（含两处头注订正）+ 17 条沿用零改 + manifest 20 条 + 全量三轮 15597 + 工件起点仍是批181/182 出货值 00:41:38

## close187.log　(mtime 2026-12-20 02:45:13)
    chain ok 02:45:12（step187 已绿且进程退出、NC187 已 OK）
      BASE 腿 pass=40 fail=0 ×3，红集合空（坐标系与残留都对）
      A 臂 pass=34 fail=6 红 6 条逐字命中 arm_set，pass+fail=40 自洽
      B 臂 pass=25 fail=15 红 15 条逐字命中 arm_set，pass+fail=40 自洽
      C 臂 pass=35 fail=5 红 5 条逐字命中 arm_set，pass+fail=40 自洽
      D 臂 pass=34 fail=6 红 6 条逐字命中 arm_set，pass+fail=40 自洽
      E 臂 pass=38 fail=2 红 2 条逐字命中 arm_set，pass+fail=40 自洽
      F 臂 pass=32 fail=8 红 8 条逐字命中 arm_set，pass+fail=40 自洽
      G 臂 pass=29 fail=11 红 11 条逐字命中 arm_set，pass+fail=40 自洽
      Z 腿 pass=40 fail=0 ×3，红集合空（坐标系与残留都对）
      round1 rc=0 exc=0 pass=15598 fail=0 02:39:16
      round2 rc=0 exc=0 pass=15598 fail=0 02:42:04
      round3 rc=0 exc=0 pass=15598 fail=0 02:44:50
      全量三轮 pass=15598 fail=0 在盘（基线 15597 出处批 183 的 g0 读数 + 本批净 +1）
      SHA256SUMS rc=0，OK 10/10 行
    CLOSE187: OK 零改动三尺 + NC187 七臂逐字复查(每趟 pass+fail=40，与记录件 §十 的 ARMSET 记账一致) + 面锚点 17/2/7/11/3 + 19 条沿用零改 + manifest 20 条（面 sha 已换）+ 全量三轮 15598 + 工件沿用相符 02:45:13

## close188.log　(mtime 2026-12-20 04:00:53)
      链前置：STEP188: OK rid=r20261220034755-3539832 + NC188: OK 在盘 + 基数同源(15598)
      三条诱饵臂的假绿自证齐（raw 命中>0 + 剥离后 0 + removed 增大）
      baseline 格式自证：末尾换行在位（round-trip 口径未破）
      round1 rc=0 exc=0 pass=15598 fail=0 03:54:48
      round2 rc=0 exc=0 pass=15598 fail=0 03:57:34
      round3 rc=0 exc=0 pass=15598 fail=0 04:00:21
      全量三轮 pass=15598 fail=0 在盘且读数唯一（基数出处批 184 的 g0 三轮，本批 PLUS=0）
      静态判定 legs=all GREEN 在盘（VERDICT: GREEN  legs=3 red=0  head=9ddf81e branch=mutsumi dirty=True）
    CLOSE188: OK 双零改动 + 改动集不外溢 + NC188 十臂逐字回 EXPECT(记录件同源) + 基线纯追加 40→50 + 面 40 条 sha 不换 + 20 条树指纹整体同 sha + 全量三轮 15598 唯一 + 工件沿用实算相符 + 11 件一致 + 无反引号 04:00:53

## close189.log　(mtime 2026-12-20 04:56:28)
      链前置：STEP189: OK rid=r20261220044120-3635393 + NC188/NC189 双 OK 在盘 + 基数同源(15598)
      baseline 写法自证：round-trip 逐字节相同（重定基线没换口径）
      全量三轮 pass=15598 fail=0 唯一 + legs=all GREEN 在盘（PLUS=0：处置没加面）
    CLOSE189: OK 改动集恰为 src/adapter/outbound/ssh.cj（锁数 2 不变 / 站点离 ssh.cj / 注入痕 0）+ NC189 六臂逐字在盘且与记录件同源 + 基线越界 0 且钉死键零动（pkg_edges 只降不升）+ 面 40 条 sha 不换 + 树指纹 20 条全同并新登 ssh.cj 共 21 条 + 全量三轮 15598 唯一 + 工件起点未漂 + 14 件一致 + 无反引号 04:56:28

## close190.log　(mtime 2026-12-20 05:59:56)
      链前置：STEP190: OK rid=r20261220054654-3829743 + NC188/NC190 双 OK 在盘且 NC188 新于基线 + 基数同源(15624)
      baseline 写法自证：round-trip 逐字节相同（重定基线没换口径）
    == 5) 树指纹（起点 21 条 + 新登 2 件）==
      全量三轮 pass=15624 fail=0 唯一 + 189A 冒烟三轮 pass=26 全绿 + legs=all GREEN 在盘
    CLOSE190: OK 改动集恰为 src/tunnel/tunnel.cj（锁数 25 不变 / 站点账 0 且空 / 注入痕 0 / sha 与还原基准同值）+ NC190 六臂逐字在盘且与记录件同源 + 基线越界 0 且 20 钉死键零动（方向 1->0）+ 185A 40 条 sha 不换 + 189A 26 条八组 + 树指纹 20 条同值仅 main.cj 归因漂离并新登 2 件共 23 条 + 全量三轮 15624 唯一 + 冒烟三轮 26 + 工件起点未漂 + 19 件一致 + 无反引号 05:59:56

## artcheck182.log　(mtime 2026-12-19 13:35:49)

## artcheck183.log　(mtime 2026-12-19 17:50:57)
      SHA256SUMS rc=0，OK 10/10 行
      工件自证：harbor-core/cli sha256 与批 178 逐字相同（本批无工件腿，出货态未动）

## artcheck184b.log　(mtime 2026-12-19 20:45:52)

## artcheck184.log　(mtime 2026-12-19 20:56:12)

## artcheck185.log　(mtime 2026-12-19 22:10:58)
      SHA256SUMS rc=0，OK 10/10 行

## artcheck186.log　(mtime 2026-12-20 00:46:36)

## artcheck186.pre.log　(mtime 2026-12-20 00:41:38)
      SHA256SUMS rc=0，OK 10/10 行

## artcheck187.log　(mtime 2026-12-20 02:45:13)
      SHA256SUMS rc=0，OK 10/10 行

## artcheck189.log　(mtime 2026-12-20 04:59:56)

## artcheck190.log　(mtime 2026-12-20 06:03:26)

## close184.v1.log.keep　(mtime 2026-12-19 20:35:17)
    chain ok 20:35:17（step184 已绿且进程退出、NC 腿已 OK）
    CLOSE184: OK 注入态三层自证 + 锚点原位 + 沿用件零改 + manifest 已登记 20:35:17

## load149b.r60a.log.keep　(mtime 2026-12-19 21:06:34)
      r2 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:03:45 load=6.58
      r3 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:03:48 load=6.58
      r4 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:03:51 load=9.50
      r5 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:03:54 load=9.50
      r6 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:03:56 load=12.02
      r7 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:03:59 load=14.50
      r8 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:04:02 load=14.50
      r9 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:04:05 load=16.87
      r10 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:04:07 load=16.87
      r11 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:04:10 load=18.72
      r12 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=1] 21:04:13 load=18.72
      r13 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:04:16 load=20.66
      r14 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:04:18 load=20.66
      r15 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:04:21 load=22.45
      r16 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=1] 21:04:24 load=24.02
      r17 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:04:27 load=24.02
      r18 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:04:29 load=25.70
      r19 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:04:32 load=25.70
      r20 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:04:35 load=26.84
      r21 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:04:38 load=26.84
      r22 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:04:41 load=28.06
      r23 pass=72 fail=1 FAILn=1 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=1] 21:04:52 load=29.89
      r24 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:04:55 load=30.78
      r25 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:04:57 load=30.78
      r26 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:05:00 load=31.68
      r27 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:05:03 load=31.68
      r28 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:05:06 load=32.43
      r29 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:05:09 load=32.43
      r30 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:05:12 load=33.20
      r31 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:05:14 load=33.82
      r32 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:05:17 load=33.82
      r33 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:05:20 load=34.32
      r34 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:05:23 load=34.32
      r35 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:05:25 load=34.77
      r36 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:05:28 load=34.77
      r37 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:05:31 load=35.27
      r38 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:05:33 load=35.27
      r39 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:05:36 load=35.81
      r40 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:05:39 load=35.81
      r41 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:05:41 load=36.39
      r42 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:05:44 load=36.84
      r43 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:05:47 load=36.84
      r44 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:05:50 load=37.17
      r45 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:05:53 load=37.17
      r46 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:05:56 load=37.56
      r47 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:05:59 load=37.56
      r48 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:06:01 load=37.83
      r49 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:06:04 load=37.83
      r50 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:06:07 load=38.25
      r51 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:06:09 load=38.47
      r52 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:06:12 load=38.47
      r53 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:06:15 load=38.83
      r54 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:06:17 load=38.83
      r55 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:06:21 load=38.92
      r56 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=1] 21:06:23 load=38.92
      r57 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:06:26 load=39.49
      r58 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=1] 21:06:29 load=39.49
      r59 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] 21:06:31 load=39.61
      r60 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=1] 21:06:34 load=39.88
    LOAD149B: OK 满载 60 趟，新腿零抖动（premis 恒 1、strand.* 恒绿）；moved 观测分桶已落 /home/zen/cjtmp/gate/out/load149b.rounds

## load149b.r60b.log.keep　(mtime 2026-12-19 21:11:36)
      r2 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:08:55 load=10.29
      r3 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:08:58 load=10.29
      r4 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:09:00 load=13.31
      r5 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:09:03 load=13.31
      r6 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=1] proc[h0=5 sent=1 wait=1 hits=6] 21:09:06 load=15.69
      r7 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:09:09 load=15.69
      r8 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:09:12 load=17.80
      r9 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:09:14 load=19.73
      r10 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=1] proc[h0=5 sent=1 wait=1 hits=6] 21:09:17 load=19.73
      r11 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:09:20 load=21.36
      r12 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:09:23 load=21.36
      r13 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:09:26 load=23.01
      r14 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:09:29 load=23.01
      r15 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:09:31 load=24.53
      r16 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:09:34 load=26.09
      r17 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:09:37 load=26.09
      r18 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:09:40 load=27.37
      r19 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:09:42 load=27.37
      r20 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:09:45 load=28.54
      r21 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:09:48 load=28.54
      r22 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:09:51 load=29.54
      r23 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:09:53 load=29.54
      r24 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:09:56 load=30.53
      r25 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:09:59 load=30.53
      r26 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:10:01 load=31.85
      r27 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:10:04 load=32.75
      r28 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:10:07 load=32.75
      r29 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:10:10 load=33.57
      r30 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:10:12 load=33.57
      r31 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:10:15 load=34.16
      r32 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=1] proc[h0=5 sent=1 wait=1 hits=6] 21:10:18 load=34.16
      r33 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:10:20 load=34.79
      r34 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:10:23 load=34.79
      r35 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:10:26 load=35.45
      r36 pass=72 fail=1 FAILn=1 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:10:29 load=35.97
      r37 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:10:32 load=35.97
      r38 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:10:35 load=36.54
      r39 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=1] proc[h0=5 sent=1 wait=1 hits=6] 21:10:38 load=36.54
      r40 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=1] proc[h0=5 sent=1 wait=1 hits=6] 21:10:40 load=36.97
      r41 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:10:43 load=36.97
      r42 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:10:46 load=37.54
      r43 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:10:49 load=37.54
      r44 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:10:52 load=37.81
      r45 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:10:54 load=38.63
      r46 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:10:57 load=38.63
      r47 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:11:00 load=38.90
      r48 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=1] proc[h0=5 sent=1 wait=1 hits=6] 21:11:03 load=38.90
      r49 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:11:06 load=39.23
      r50 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:11:08 load=39.23
      r51 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:11:11 load=39.53
      r52 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:11:14 load=39.81
      r53 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:11:17 load=39.81
      r54 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:11:19 load=40.39
      r55 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:11:22 load=40.39
      r56 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:11:25 load=40.59
      r57 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:11:28 load=40.59
      r58 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:11:31 load=40.87
      r59 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:11:33 load=40.87
      r60 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] proc[h0=5 sent=1 wait=1 hits=6] 21:11:36 load=41.12
    LOAD149B: NEEDS-LOOK 红趟=1 红集合=[sig152.lead.gate ] strand红=0 premis≠1=0 ⇒ 见 /home/zen/cjtmp/gate/out/load149b.rounds（红集合里没有 strand.* 也要单独挂账，别拿「新腿没红」当整场干净）

## load149b.r60c.log.keep　(mtime 2026-12-19 21:25:30)
      r2 pass=72 fail=1 FAILn=1 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=40 hits=5 parked=0 pended=0 pendNow=0] 21:22:47 load=10.94
      r3 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 pended=1 pendNow=0] 21:22:50 load=13.43
      r4 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 pended=1 pendNow=0] 21:22:52 load=13.43
      r5 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=1] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 pended=1 pendNow=0] 21:22:55 load=15.56
      r6 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 pended=1 pendNow=0] 21:22:58 load=15.56
      r7 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=3] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 pended=1 pendNow=0] 21:23:01 load=17.67
      r8 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=3] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 pended=1 pendNow=0] 21:23:04 load=17.67
      r9 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 pended=1 pendNow=0] 21:23:07 load=19.62
      r10 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 pended=1 pendNow=0] 21:23:09 load=21.33
      r11 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 pended=1 pendNow=0] 21:23:12 load=21.33
      r12 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 pended=1 pendNow=0] 21:23:15 load=22.91
      r13 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 pended=0 pendNow=0] 21:23:18 load=22.91
      r14 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 pended=1 pendNow=0] 21:23:21 load=24.44
      r15 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=2] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 pended=1 pendNow=0] 21:23:24 load=24.44
      r16 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 pended=1 pendNow=0] 21:23:26 load=25.69
      r17 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 pended=1 pendNow=0] 21:23:29 load=26.99
      r18 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 pended=0 pendNow=0] 21:23:32 load=26.99
      r19 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 pended=0 pendNow=0] 21:23:35 load=28.19
      r20 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 pended=1 pendNow=0] 21:23:37 load=28.19
      r21 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 pended=1 pendNow=0] 21:23:40 load=29.30
      r22 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 pended=0 pendNow=0] 21:23:43 load=29.30
      r23 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=2] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 pended=0 pendNow=0] 21:23:46 load=30.32
      r24 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 pended=0 pendNow=0] 21:23:49 load=30.32
      r25 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=1] lead[caught=true tries=3] pump[thread h0=5 sent=1 wait=2 hits=6 parked=1 pended=0 pendNow=0] 21:23:52 load=31.25
      r26 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 pended=1 pendNow=0] 21:23:55 load=32.03
      r27 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 pended=1 pendNow=0] 21:23:57 load=32.03
      r28 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 pended=0 pendNow=0] 21:24:00 load=32.75
      r29 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 pended=0 pendNow=0] 21:24:03 load=32.75
      r30 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=2] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 pended=1 pendNow=0] 21:24:06 load=33.33
      r31 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 pended=1 pendNow=0] 21:24:09 load=33.33
      r32 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=2] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 pended=1 pendNow=0] 21:24:11 load=33.87
      r33 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 pended=1 pendNow=0] 21:24:14 load=34.52
      r34 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 pended=1 pendNow=0] 21:24:17 load=34.52
      r35 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=1] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 pended=0 pendNow=0] 21:24:20 load=35.28
      r36 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 pended=0 pendNow=0] 21:24:23 load=35.28
      r37 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=1] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 pended=1 pendNow=0] 21:24:25 load=35.82
      r38 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 pended=1 pendNow=0] 21:24:28 load=35.82
      r39 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=2] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 pended=0 pendNow=0] 21:24:31 load=36.23
      r40 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 pended=1 pendNow=0] 21:24:34 load=36.23
      r41 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=1] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 pended=0 pendNow=0] 21:24:37 load=36.69
      r42 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 pended=1 pendNow=0] 21:24:40 load=37.04
      r43 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 pended=1 pendNow=0] 21:24:42 load=37.04
      r44 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=1] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 pended=0 pendNow=0] 21:24:45 load=37.44
      r45 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 pended=1 pendNow=0] 21:24:48 load=37.44
      r46 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 pended=1 pendNow=0] 21:24:51 load=37.72
      r47 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 pended=1 pendNow=0] 21:24:53 load=37.72
      r48 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 pended=1 pendNow=0] 21:24:56 load=37.98
      r49 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 pended=1 pendNow=0] 21:24:59 load=37.98
      r50 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 pended=0 pendNow=0] 21:25:02 load=38.39
      r51 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 pended=1 pendNow=0] 21:25:04 load=38.84
      r52 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 pended=1 pendNow=0] 21:25:07 load=38.84
      r53 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[thread h0=5 sent=1 wait=2 hits=6 parked=0 pended=0 pendNow=0] 21:25:10 load=39.01
      r54 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 pended=1 pendNow=0] 21:25:13 load=39.01
      r55 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=1] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 pended=1 pendNow=0] 21:25:16 load=39.17
      r56 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=2] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 pended=1 pendNow=0] 21:25:19 load=39.17
      r57 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 pended=0 pendNow=0] 21:25:21 load=39.56
      r58 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 pended=1 pendNow=0] 21:25:24 load=39.99
      r59 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 pended=0 pendNow=0] 21:25:27 load=39.99
      r60 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 pended=1 pendNow=0] 21:25:30 load=40.31
    LOAD149B: NEEDS-LOOK 红趟=1 红集合=[sig152.pump.proc.delivered ] strand红=0 premis≠1=0 ⇒ 见 /home/zen/cjtmp/gate/out/load149b.rounds（红集合里没有 strand.* 也要单独挂账，别拿「新腿没红」当整场干净）

## load149b.r60d.log.keep　(mtime 2026-12-19 21:34:43)
      r2 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=1] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 spin=0 pended=0 pendNow=0] 21:32:00 load=7.22
      r3 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:32:02 load=7.22
      r4 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=1] lead[caught=true tries=2] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:32:05 load=9.84
      r5 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:32:08 load=9.84
      r6 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:32:11 load=12.50
      r7 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 spin=0 pended=0 pendNow=0] 21:32:14 load=12.50
      r8 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 spin=0 pended=0 pendNow=0] 21:32:17 load=14.78
      r9 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:32:19 load=16.88
      r10 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 spin=0 pended=0 pendNow=0] 21:32:22 load=16.88
      r11 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:32:25 load=18.81
      r12 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 spin=0 pended=0 pendNow=0] 21:32:28 load=18.81
      r13 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=1] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:32:30 load=20.75
      r14 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:32:33 load=20.75
      r15 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 spin=0 pended=0 pendNow=0] 21:32:36 load=22.29
      r16 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 spin=0 pended=0 pendNow=0] 21:32:39 load=22.29
      r17 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 spin=0 pended=0 pendNow=0] 21:32:41 load=23.79
      r18 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:32:44 load=25.33
      r19 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:32:47 load=25.33
      r20 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:32:50 load=26.66
      r21 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=4] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:32:53 load=26.66
      r22 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=1] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:32:55 load=27.73
      r23 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[thread h0=5 sent=1 wait=2 hits=6 parked=1 spin=14 pended=0 pendNow=0] 21:32:59 load=27.73
      r24 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:33:02 load=28.96
      r25 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=1] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:33:04 load=29.92
      r26 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 spin=0 pended=0 pendNow=0] 21:33:07 load=29.92
      r27 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:33:10 load=31.37
      r28 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:33:12 load=31.37
      r29 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 spin=0 pended=0 pendNow=0] 21:33:15 load=32.22
      r30 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 spin=0 pended=0 pendNow=0] 21:33:18 load=32.22
      r31 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 spin=0 pended=0 pendNow=0] 21:33:21 load=33.08
      r32 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=1] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:33:23 load=33.08
      r33 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:33:26 load=33.96
      r34 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:33:29 load=33.96
      r35 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:33:32 load=34.60
      r36 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:33:34 load=35.43
      r37 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:33:37 load=35.43
      r38 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 spin=0 pended=0 pendNow=0] 21:33:40 load=35.88
      r39 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:33:42 load=35.88
      r40 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=2] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:33:45 load=36.53
      r41 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=1] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 spin=0 pended=0 pendNow=0] 21:33:48 load=36.53
      r42 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:33:51 load=37.05
      r43 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:33:53 load=37.05
      r44 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=5] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:33:57 load=37.29
      r45 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 spin=0 pended=0 pendNow=0] 21:33:59 load=37.58
      r46 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=3] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:34:02 load=37.58
      r47 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:34:05 load=38.10
      r48 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:34:08 load=38.10
      r49 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:34:11 load=38.25
      r50 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:34:13 load=38.25
      r51 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:34:16 load=38.55
      r52 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=1] lead[caught=true tries=1] pump[thread h0=5 sent=1 wait=2 hits=6 parked=1 spin=17 pended=0 pendNow=0] 21:34:19 load=38.67
      r53 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=1] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 spin=0 pended=0 pendNow=0] 21:34:22 load=38.67
      r54 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=1] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 spin=0 pended=0 pendNow=0] 21:34:25 load=38.85
      r55 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:34:28 load=38.85
      r56 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=2] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:34:31 load=39.03
      r57 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 spin=0 pended=0 pendNow=0] 21:34:33 load=39.03
      r58 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:34:36 load=39.18
      r59 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=2 hits=6 parked=1 spin=0 pended=0 pendNow=0] 21:34:39 load=39.18
      r60 pass=73 fail=0 FAILn=0 moved=false premis=1 ign[strands=0 s0=0] strand[s0=0 now=1 premis=1 hadBit=0] lead[caught=true tries=1] pump[proc h0=5 sent=1 wait=1 hits=6 parked=1 spin=0 pended=1 pendNow=0] 21:34:42 load=39.33
    LOAD149B: OK 满载 60 趟**全绿**（红趟=0；premis 恒 1、strand.* 恒绿、自旋没用满 ⇒ 挂位前提每次真的成立）；moved 观测分桶已落 /home/zen/cjtmp/gate/out/load149b.rounds

## load149b.v1.log.keep　(mtime 2026-12-19 19:52:14)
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

## ncpump185.ok.log.keep　(mtime 2026-12-19 22:00:10)
      D1 t1 pass=72 fail=2 spin=0 parked=1 红集合=[sig152.lead.gate sig152.pump.proc.delivered ] 21:54:43
      D1 t2 pass=72 fail=2 spin=0 parked=1 红集合=[sig152.lead.gate sig152.pump.proc.delivered ] 21:54:50
      D1 t3 pass=72 fail=2 spin=0 parked=1 红集合=[sig152.lead.gate sig152.pump.proc.delivered ] 21:54:58
      还原三层自证通过（sha 相等 + git 对 HEAD 零差异）sha(S)=1651e9ab778b sha(E)=0969685c50b3
      D2 t1 pass=63 fail=11 spin=-1 parked=-1 红集合=[sig152.pump.burst.sent sig152.pump.hit sig152.pump.hup.sent sig152.pump.polls sig152.pump.proc.delivered sig152.pump.proc.premise sig152.pump.proc.sent sig152.pump.reloads sig152.pump.slow.path sig152.pump.terminated sig152.pump.term.sent ] 21:56:20
      D2 t2 pass=63 fail=11 spin=-1 parked=-1 红集合=[sig152.pump.burst.sent sig152.pump.hit sig152.pump.hup.sent sig152.pump.polls sig152.pump.proc.delivered sig152.pump.proc.premise sig152.pump.proc.sent sig152.pump.reloads sig152.pump.slow.path sig152.pump.terminated sig152.pump.term.sent ] 21:56:25
      D2 t3 pass=63 fail=11 spin=-1 parked=-1 红集合=[sig152.pump.burst.sent sig152.pump.hit sig152.pump.hup.sent sig152.pump.polls sig152.pump.proc.delivered sig152.pump.proc.premise sig152.pump.proc.sent sig152.pump.reloads sig152.pump.slow.path sig152.pump.terminated sig152.pump.term.sent ] 21:56:30
      还原三层自证通过（sha 相等 + git 对 HEAD 零差异）sha(S)=1651e9ab778b sha(E)=0969685c50b3
      D3 t1 pass=73 fail=1 spin=40 parked=0 红集合=[sig152.pump.proc.premise ] 21:57:54
      D3 t2 pass=73 fail=1 spin=40 parked=0 红集合=[sig152.pump.proc.premise ] 21:57:57
      D3 t3 pass=73 fail=1 spin=40 parked=0 红集合=[sig152.pump.proc.premise ] 21:58:00
      还原三层自证通过（sha 相等 + git 对 HEAD 零差异）sha(S)=1651e9ab778b sha(E)=0969685c50b3
      Z1 t1 pass=74 fail=0 FAILn=0 红集合=[NONE] 21:59:25
      Z1 t2 pass=74 fail=0 FAILn=0 红集合=[NONE] 21:59:28
      Z1 t3 pass=74 fail=0 FAILn=0 红集合=[NONE] 21:59:30
    NCPUMP185: OK 本轮所跑臂（D1 D2 D3）各过「必含 ⊆ 实测 ⊆ 必含∪白名单」与「diag 形状」两条断言，还原已自证 21:59:31

## ncpump185.probe.log.keep　(mtime 2026-12-19 21:41:51)
      D1 t1 pass=71 fail=2 spin=0 parked=1 红集合=[sig152.lead.gate sig152.pump.proc.delivered ] 21:38:31
      D1 t2 pass=71 fail=2 spin=0 parked=1 红集合=[sig152.lead.gate sig152.pump.proc.delivered ] 21:38:39
      D1 t3 pass=71 fail=2 spin=0 parked=1 红集合=[sig152.lead.gate sig152.pump.proc.delivered ] 21:38:46
      还原三层自证通过（sha 相等 + git 对 HEAD 零差异）sha(S)=1651e9ab778b sha(E)=0969685c50b3
      D2 t1 pass=64 fail=9 spin=-1 parked=-1 红集合=[sig152.pump.burst.sent sig152.pump.hit sig152.pump.hup.sent sig152.pump.polls sig152.pump.proc.delivered sig152.pump.reloads sig152.pump.slow.path sig152.pump.terminated sig152.pump.term.sent ] 21:40:08
      D2 t2 pass=64 fail=9 spin=-1 parked=-1 红集合=[sig152.pump.burst.sent sig152.pump.hit sig152.pump.hup.sent sig152.pump.polls sig152.pump.proc.delivered sig152.pump.reloads sig152.pump.slow.path sig152.pump.terminated sig152.pump.term.sent ] 21:40:12
      D2 t3 pass=63 fail=10 spin=-1 parked=-1 红集合=[sig152.pump.burst.sent sig152.pump.hit sig152.pump.hup.sent sig152.pump.polls sig152.pump.proc.delivered sig152.pump.proc.sent sig152.pump.reloads sig152.pump.slow.path sig152.pump.terminated sig152.pump.term.sent ] 21:40:17
      还原三层自证通过（sha 相等 + git 对 HEAD 零差异）sha(S)=1651e9ab778b sha(E)=0969685c50b3
      Z1 t1 pass=73 fail=0 FAILn=0 红集合=[NONE] 21:41:46
      Z1 t2 pass=73 fail=0 FAILn=0 红集合=[NONE] 21:41:49
      Z1 t3 pass=73 fail=0 FAILn=0 红集合=[NONE] 21:41:51
    NCPUMP185: PROBE 本轮所跑臂（D1 D2）实测红集已落 /home/zen/cjtmp/gate/out/ncpump185.arms，sha 与 git 两层自证通过，但 EXPECT 仍是 TBD ⇒ 按实测固化后再取 OK（坑 592）
