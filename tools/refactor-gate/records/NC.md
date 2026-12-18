# 门禁记录（由 import.sh 从 /home/zen/cjtmp/gate/out 摘要，判定行勿手改）

生成时间：2026-12-18 14:18:57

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
    == NC-B：短路显式开关通道 ⇒ set-true-wins / set-true-beats-force-0 必须红 ==
      pass=11 fail=3  fail行=3
    == NC-C：未决兜底 2=关 写成 1=开 ⇒ env-absent-default-off 必须红 ==
      pass=6 fail=8  fail行=8
      pass=14 fail=0  fail行=0
    NC176: OK

## nc85.out　(mtime 2026-12-18 08:26:21)
    NC85: OK

## g0.15198.log　(mtime 2026-12-18 08:43:46)
    round1 rc=0 exc=0 pass=15198 fail=0 08:38:13
    round2 rc=0 exc=0 pass=15198 fail=0 08:41:00
    round3 rc=0 exc=0 pass=15198 fail=0 08:43:46

## g0.15228.log　(mtime 2026-12-18 09:44:21)
    round1 rc=0 exc=0 pass=15228 fail=0 09:38:50
    round2 rc=0 exc=0 pass=15228 fail=0 09:41:35
    round3 rc=0 exc=0 pass=15228 fail=0 09:44:21

## g0_86.log　(mtime 2026-12-18 08:43:46)
    round1 rc=0 exc=0 pass=15198 fail=0 08:38:13
    round1 rc=0 exc=0 pass=15198 fail=0 08:38:13
    round2 rc=0 exc=0 pass=15198 fail=0 08:41:00
    round2 rc=0 exc=0 pass=15198 fail=0 08:41:00
    round3 rc=0 exc=0 pass=15198 fail=0 08:43:46

## g0_build.15198.log　(mtime 2026-12-18 08:35:28)

## g0_build.log　(mtime 2026-12-18 12:34:33)

## g0_build.nonum.log　(mtime 2026-12-18 09:36:04)

## g0_console.log　(mtime 2026-12-17 19:48:47)

## g0_launch.log　(mtime 2026-12-18 02:15:48)
    round1 rc=0 exc=0 pass=15116 fail=0 02:10:23
    round1 rc=0 exc=0 pass=15116 fail=0 02:10:23
    round2 rc=0 exc=0 pass=15116 fail=0 02:13:06
    round2 rc=0 exc=0 pass=15116 fail=0 02:13:06
    round3 rc=0 exc=0 pass=15116 fail=0 02:15:48

## g0.log　(mtime 2026-12-18 12:42:50)
    round1 rc=0 exc=0 pass=15242 fail=0 12:37:19
    round2 rc=0 exc=0 pass=15242 fail=0 12:40:04
    round3 rc=0 exc=0 pass=15242 fail=0 12:42:50

## g0_r1.15198.log　(mtime 2026-12-18 08:38:13)
    pass=15198 fail=0

## g0_r1.15228.log　(mtime 2026-12-18 09:38:50)
    pass=15228 fail=0

## g0_r1.log　(mtime 2026-12-18 12:37:19)
    pass=15242 fail=0

## g0_r2.15198.log　(mtime 2026-12-18 08:40:59)
    pass=15198 fail=0

## g0_r2.15228.log　(mtime 2026-12-18 09:41:35)
    pass=15228 fail=0

## g0_r2.log　(mtime 2026-12-18 12:40:04)
    pass=15242 fail=0

## g0_r3.15198.log　(mtime 2026-12-18 08:43:46)
    pass=15198 fail=0

## g0_r3.15228.log　(mtime 2026-12-18 09:44:21)
    pass=15228 fail=0

## g0_r3.log　(mtime 2026-12-18 12:42:50)
    pass=15242 fail=0

## face175.x3.log　(mtime 2026-12-18 08:00:28)
    pass=24 fail=0 RESULT: PASS 
    pass=24 fail=0 RESULT: PASS 
    pass=24 fail=0 RESULT: PASS 

## step2d.171b.log　(mtime 2026-12-18 12:07:11)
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

## step2d-build.log　(mtime 2026-12-18 11:48:39)

## step2e.172.log　(mtime 2026-12-18 12:42:50)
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
