#!/usr/bin/env python3
"""NC-strand184 注入件 v2：把 SignalSet 的"掩码搁浅自愈"四处各改坏一次，四臂对 #149 的确定性搁浅腿取证。

只动一件：S = src/common/signal/signal.cj（四臂共用一个备份，restore 逐字节回原）

v1 首跑（out/ncstrand184.log，批 181）实测把**判据自己**判死了：S2 三趟全绿、S3 只红 count。
根因不在产品，在面——`strand.heal` / `strand.unblock` 读的是**主线程**的掩码，而掩码是在 spawn
线程上被摘、被 Wait() 就地重装的（signal.cj:406-422 三段裸 FFI 不让位）。主线程从头到尾没丢过那位
=> 两条判据恒真、没牙（坑 489 同一族，本批新认坑 589）。所以 v2 与面的修订配套：
  · heal 改成数 Wait 次数（heals==1 才算"一次就贴回来了"）；
  · unblock 改成"同线程 Unblock 之后 MaskedHere 必须为假"（Unblock 只返值不摘位 = 全仓零覆盖，v1 也漏了）。

臂 S1（只摘记账，Wait 内）：if (healed) 里不再 strands += 1
  -> 自愈照样发生 => 红 [sig152.strand.count]（v1 已实测坐实）
臂 S2（只摘重装，Wait 内）：探测到缺位后直接 healed = true，不调 pthread_sigmask
  -> 记账照涨、位仍缺 => 循环跑满 3 次 => 红 [sig152.strand.heal]
臂 S3（摘掉整个探测，Wait 内）：if (this.masking) 强置恒假
  -> 既不重装也不记账、循环跑满 => 红 [sig152.strand.count, sig152.strand.heal]
臂 S4（摘掉 Unblock 的实效，Unblock 内）：applyMask(SIG_UNBLOCK) 不调，直接 ok = true
  -> v2 实测只红 [sig152.strand.unblock]（三趟稳定）。原先还指望它红 premis 与 count，理由写的是
     "临时集合的 Unblock 摘不掉位 ⇒ 前提没成立" —— 这条因果被这个臂自己证伪了：Unblock 的实效整个摘掉后
     premis 仍恒 1、自愈照发生 ⇒ 掩码缺位不是那次 Unblock 摘出来的，而是运行时线程池的线程在本腿
     Block() 之前就创建、压根没继承到这位（POSIX 继承只看创建时刻），再叠 sig152Spin(400) 占住主 worker
     逼任务外派 ⇒ 搁浅是线程语义给的确定前提。=> 本批新认坑 590，期望按实测固化。
  S4 把掩码留在"贴着"的方向（不是摘掉），信号只会在队列里堆着不会被投递 => 不会把 verify 打死
  （:114 那条"pending 位 + Unblock 后按默认动作打死进程"的坑是反方向，本臂不触发）。

四臂红集合互不相同，故 EXPECT 按臂给。锚点命中数必须恰为 1，否则拒绝注入（现场与本文不一致时硬改会改错地方）。

用法：inj_strand184.py <S1|S2|S3|S4|restore>
"""
import os
import shutil
import sys

S = "/home/zen/MiaoMeng/miaomeng/src/common/signal/signal.cj"
BAK = "/home/zen/cjtmp/gate/out/src_strand184.bak"

A_ANCHOR = "        if (healed) {\n            this.strands = this.strands + 1\n"
A_BAD = "        if (healed) {\n            // NCSTRAND S1: 自愈发生了但不记账\n"
B_ANCHOR = ('                    healed = unsafe { pthread_sigmask(SIG_BLOCK, h.pointer, '
            'CPointer<UInt64>()) } == 0\n')
B_BAD = ("                    // NCSTRAND S2: 只记账不重装（掩码留在缺位态）\n"
         "                    healed = true\n")
C_ANCHOR = "            if (this.masking) {\n"
C_BAD = "            if (false && this.masking) { // NCSTRAND S3: 前提探测整体摘掉\n"
D_ANCHOR = "        let ok = applyMask(SIG_UNBLOCK)\n"
D_BAD = "        let ok = true // NCSTRAND S4: Unblock 只改记账，不摘当前线程的真实掩码位\n"

ARMS = {
    "S1": (A_ANCHOR, A_BAD, "S1/记账"),
    "S2": (B_ANCHOR, B_BAD, "S2/重装"),
    "S3": (C_ANCHOR, C_BAD, "S3/探测"),
    "S4": (D_ANCHOR, D_BAD, "S4/摘位实效"),
}


def die(msg):
    print(f"FATAL(inj_strand184) {msg}")
    sys.exit(1)


def sub1(text, anchor, repl, label):
    n = text.count(anchor)
    if n != 1:
        die(f"{label} 锚点命中 {n} 次（期望恰 1）⇒ 现场与本文不一致，别硬改")
    return text.replace(anchor, repl)


def main():
    if len(sys.argv) != 2 or sys.argv[1] not in list(ARMS) + ["restore"]:
        die("用法：inj_strand184.py <S1|S2|S3|S4|restore>")
    mode = sys.argv[1]
    if mode == "restore":
        src = os.path.join(BAK, "signal.cj")
        if not os.path.isfile(src):
            die(f"备份缺失 {src} ⇒ 不许 restore（否则等于把注入态留在树上）")
        shutil.copyfile(src, S)
        print("inj_strand184: restored")
        return
    text = open(S, encoding="utf-8").read()
    if "NCSTRAND" in text:
        die("目标件里已有 NCSTRAND 标记 ⇒ 上一臂没还原，拒绝叠加注入")
    anchor, bad, label = ARMS[mode]
    open(S, "w", encoding="utf-8").write(sub1(text, anchor, bad, label))
    print(f"inj_strand184: arm {mode} injected")


main()
