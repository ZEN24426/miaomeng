# 5 行版（#122 选项 B）现场读数原样裁档 —— 由 `gate/mas.py` + `gate/recut3.py` 在 trial map 上产出

复跑口径见 `STEP3-cut-edges.md` §六：把 5 行改判套进 `records/facts.full.json` 的 `pkg_module`，
在同一个目录里依次跑 mas.py、recut3.py（两件都读 CWD 的 `facts.full.json` / `mas_cut.json`）。
本件存在的理由：§六 原来把现场写成 `/home/zen/cjtmp/gate/out/trial2/`，那是临时目录（本批收盘已清理），
**指向临时目录的留档等于没留档**（坑 555）。

## mas.py
```
模块间包边总数 = 635；可保留（顺向）= 633；⇒ 必须切断/换向的最少边数 = 2（0.3%）
最优层序： mutsumi-base < mutsumi-contract < mutsumi-log < mutsumi-geo < mutsumi-resolve < mutsumi-schema < mutsumi-core < mutsumi-proto < mutsumi-inbound < mutsumi-outbound < mortis-ctl

按此层序需要切断的模块对（边数降序）：
   mutsumi-proto    → mutsumi-inbound   1 条
   mutsumi-contract → mutsumi-core      1 条
合计 2 条

被牵连最多的源包（这些就是要拆分/上移的对象）：
   transport.smux                           1
   constant                                 1
被牵连最多的被引包：
   adapter.inbound                          1
   component.dialer                         1

MAS 已写 mas_cut.json（order + 2 组切边）
```

## recut3.py
```
基线：跨模块包边 635，最小割 2；包级图 无环(DAG) ⇒ 承重列恒为否，它是 #108 的推论（Kahn 取出 142/142 包）

#    切边                             源模块           →目标模块              行数 删后割        边际       承重？
1    transport.smux→adapter.inbound mutsumi-proto →mutsumi-inbound     1 1          -1       否
2    constant→component.dialer      mutsumi-contract→mutsumi-core       1 1          -1       否

切边共 2 条，涉及 import 语句 2 行；承重（包级仍在环上）= 0 条；删了不降割的 = 0 条
口径：本件只回答「图论上删得掉吗、删一条值几条」，不回答「改造要花多少工」。
      全仓无死 import（#113 已核），所以这 2 行每行都对应真实的用法站点搬迁。
      承重 = 0 且包级图无环 ⇒ 这是 #108 的推论（不是新发现）；真正有用的是「每条单独删都把割从 2 降到 1」= 11 条互不冗余，少做一条割就降不到底，所以可以按工单第二节逐条顺序做、每条独立验收。
recut3.json 已写
```
