#!/usr/bin/env python3
"""NC184 注入件：把 SignalPump 的"busy 期内合并成一次补装"语义改坏，两条臂。

为什么只动 src/hub/entry/entry.cj 一处：批 180 的 152-A 面加固把突发三发改成
逐发确认取走（inject），于是 reloads 的读数不再是时序运气 ⇒ 合并语义一旦改坏，
sig152.pump.reloads 必须**确定性地**红（旧写法下这条红会被"窗口错位"噪声淹没，
测出来也不可信）。

臂 A（删补装循环）：busy 期间到的请求一个都不补装
  while (this.reloadReq.swap(0) != 0) { reload() }   ->   /* NC184A: drain removed */
  预期 reloads=1（只有首发）⇒ 红集合恰为 [sig152.pump.reloads]
臂 B（不做合并）：每次请求都自起一个重载任务
  if (this.reloadBusy.swap(1) == 0)                 ->   if (this.reloadBusy.swap(1) >= 0)
  预期 reloads=1+3=4（三发各起一次）⇒ 红集合恰为 [sig152.pump.reloads]

用法：inj184.py <A|B|restore>   （restore 从 out/src184.bak 逐字节还原）
"""
import shutil
import sys

ENTRY = "/home/zen/MiaoMeng/miaomeng/src/hub/entry/entry.cj"
BAK = "/home/zen/cjtmp/gate/out/src184.bak"

DRAIN = "                while (this.reloadReq.swap(0) != 0) {\n                    reload()\n                }\n"
GUARD = "        if (this.reloadBusy.swap(1) == 0) {"


def die(msg):
    print(f"FATAL(inj184) {msg}")
    sys.exit(1)


def main():
    if len(sys.argv) != 2 or sys.argv[1] not in ("A", "B", "restore"):
        die("用法：inj184.py <A|B|restore>")
    mode = sys.argv[1]
    if mode == "restore":
        shutil.copyfile(BAK, ENTRY)
        print("inj184: restored")
        return
    text = open(ENTRY, encoding="utf-8").read()
    if "NC184" in text:
        die("目标件里已有 NC184 标记 ⇒ 上一臂没还原，拒绝叠加注入")
    if mode == "A":
        if text.count(DRAIN) != 1:
            die(f"补装循环锚点命中 {text.count(DRAIN)} 次（期望恰 1）⇒ 现场与本文不一致，别硬改")
        text = text.replace(DRAIN, "                /* NC184A: drain removed */\n")
    else:
        if text.count(GUARD) != 1:
            die(f"合并闸门锚点命中 {text.count(GUARD)} 次（期望恰 1）⇒ 现场与本文不一致，别硬改")
        text = text.replace(GUARD, "        if (this.reloadBusy.swap(1) >= 0) { // NC184B: no coalescing")
    open(ENTRY, "w", encoding="utf-8").write(text)
    print(f"inj184: arm {mode} injected")


main()
