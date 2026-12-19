#!/usr/bin/env python3
"""NCPUMP185 注入件：把 #154 投递腿改坏三次，分别证明 `delivered` 有牙（D1/D2）与新的"挂位再投"**前提断言**有牙（D3）（坑 489）。

只动两件（各留一份逐字节备份，restore 后 sha 必须回到原值）：
  S = /home/zen/MiaoMeng/miaomeng/src/common/signal/signal.cj
  E = /home/zen/MiaoMeng/miaomeng/src/hub/entry/entry.cj

臂 D1（发而不投，S 内）：SelfSignal() 保留返回值但不调 kill()
  -> **实测已固化（probe 轮，out/ncpump185.arms.probe/D1.t*.txt，三趟同形）**：
     红集 = [sig152.lead.gate  sig152.pump.proc.delivered]，pass=71 fail=2。
     `sent` 仍绿、`delivered` 红 ⇒ 判据本身有牙（能分"发出去了"与"被取到了"，照 IGNMOVED-149.md §六 S4 的形状）；
     `lead.gate` 是同根附带红——lead 段也用 SelfSignal，所以它必然一起红（不是意外放行）。
     diag 读数是 `parked=1 spin=0`：位挂上了却没送到 ⇒ 新加的自旋前提**没有把真丢包粉饰成绿**，这正是本臂要的旁证。

臂 D2（永不进等待位，E 内）：Poll() 的 sigtimedwait 整段拿掉，保留 rejoin/onLeader/offLeader 记账
  -> **原预期"diag 首次出现 spin=40 parked=0"被实测证伪**：实测是 `spin=-1 parked=-1`（三趟皆然）。
     根因不在注入件，在**台架自己的循环**：驱动侧退出条件是 `(hits==h0 || procSent==0) && w<40`，
     Poll 不再阻塞 ⇒ 40 轮在一瞬间跑满、diag 在 spawn 落观测件之前就打印了（⇒ 坑 604）。
     所以 D2 测到的是"整个泵不取信号"这一层的红，**测不到自旋用满**；红集也因此不稳：
     t1/t2 红 9 条、t3 多一条 `pump.proc.sent`（同一竞态，落账赶得上就绿）。
     实测红集（probe 轮）：burst.sent / hit / hup.sent / polls / proc.delivered / reloads / slow.path /
     terminated / term.sent，外加偶发的 proc.sent ⇒ 固化口径改成**必含 + 白名单**，不写全等（写全等会把竞态当结论）。
     新判据入面后复跑（r2fix 轮 out/ncpump185.arms.r2fix/，三趟同形 pass=63 fail=11）：上面 9 条恒红，
     再加 proc.sent 与 proc.premise ——后两条是同一竞态的两面（观测没落地就既没 sent 也没 premise），
     故留在白名单不升进 must；premise 有牙由 D3 确定性证明。

臂 D3（谎报挂位，E 内）：WaiterThread() 恒回 0，**Poll 一字不动**
  -> **实测已固化（out/ncpump185.arms/D3.t1-3.txt，三趟同形 pass=73 fail=1）**：
     红集 = [sig152.pump.proc.premise]，diag 形状 `parked=0 spin=40`。
     `delivered` / `proc.sent` / `hit` 全绿 ⇒ 信号确实照旧被取走，红的只有前提断言本身
     ——这条臂单独证明"挂位再投"的前提**不是装饰**（坑 489）：产品侧谎报挂位时，回归面看得见。
     全仓只有 pump 段读 WaiterThread()（面件 :599/:606），产品代码不读它（entry.cj:281-284 原文），
     所以本臂不会牵到别处；D2 里 premise 也红，但那是坑 604 的竞态红（哨兵 -1），不能当主证。

用法：inj_pump185.py <D1|D2|D3|restore|status>
锚点命中数必须恰为 1，否则拒绝注入（现场与本文不一致时硬改会改错地方）。
"""
import os
import shutil
import subprocess
import sys

S = "/home/zen/MiaoMeng/miaomeng/src/common/signal/signal.cj"
E = "/home/zen/MiaoMeng/miaomeng/src/hub/entry/entry.cj"
BAK = "/home/zen/cjtmp/gate/out/src_pump185.bak"

S_ANCHOR = ("public func SelfSignal(sig: Int64): Bool {\n"
            "    let pid = unsafe { getpid() }\n"
            "    unsafe { kill(pid, Int32(sig)) } == 0\n")
S_BAD = ("public func SelfSignal(sig: Int64): Bool {\n"
         "    // NCPUMP D1：只记账不真发（kill 不调）⇒ sent 仍绿、delivered 必红\n"
         "    let _ = sig\n"
         "    true\n")

E_ANCHOR = ("        match (this.set.Wait(timeoutNs: sliceNs)) {\n"
            "            case Some(sig) => this.take(sig, reload)\n"
            "            case None => ()   // 超时（EINTR 已在 Wait 内部续等掉了）\n"
            "        }\n")
E_BAD = ("        // NCPUMP D2：永不进 sigtimedwait ⇒ 等待位恒空（rejoin/onW/offW 记账保留）\n")

W_ANCHOR = ("    public func WaiterThread(): UInt64 {\n"
            "        this.set.ParkThread()\n")
W_BAD = ("    public func WaiterThread(): UInt64 {\n"
         "        // NCPUMP D3：谎报\"此刻没人在等待位\"，Poll 照常挂位\n"
         "        // ⇒ 自旋必然用满 40、parked=0，而 delivered 仍然绿（信号真被取走了）\n"
         "        // 这一臂单独测**前提断言**有没有牙（坑 489），不测投递本身\n"
         "        UInt64(0)\n")

ARMS = {"D1": (S, S_ANCHOR, S_BAD), "D2": (E, E_ANCHOR, E_BAD), "D3": (E, W_ANCHOR, W_BAD)}


def sha(p):
    return subprocess.run(["sha256sum", p], capture_output=True, text=True).stdout.split()[0]


def die(msg):
    print("NCPUMP185: FAIL " + msg)
    sys.exit(1)


def status():
    for p in (S, E):
        print("  %s %s" % (p.split("/src/")[-1], sha(p)[:12]))
    print("  bak=%s" % ("存在" if os.path.isdir(BAK) else "无"))


def arm(name):
    path, anchor, bad = ARMS[name]
    if not os.path.isdir(BAK):
        os.makedirs(BAK)
        for p in (S, E):
            shutil.copy2(p, os.path.join(BAK, os.path.basename(p)))
            if sha(p) != sha(os.path.join(BAK, os.path.basename(p))):
                die("备份与原件 sha 不等：%s" % p)
        print("  备份已建 sha(S)=%s sha(E)=%s" % (sha(S)[:12], sha(E)[:12]))
    else:
        # 已有备份说明现场可能已被上一臂改过：不许在脏现场上叠注入
        for p in (S, E):
            b = os.path.join(BAK, os.path.basename(p))
            if sha(p) != sha(b):
                die("现场与备份不一致（%s）⇒ 先 restore 再注入，别叠臂" % p)
    txt = open(path, encoding="utf-8").read()
    n = txt.count(anchor)
    if n != 1:
        die("锚点在 %s 命中 %d 次（应为 1）⇒ 现场与本文不一致，拒绝注入" % (path, n))
    open(path, "w", encoding="utf-8").write(txt.replace(anchor, bad))
    if bad not in open(path, encoding="utf-8").read():
        die("注入后未落盘（%s）" % path)
    print("  已注入 %s ⇒ %s 现 sha=%s" % (name, path.split("/src/")[-1], sha(path)[:12]))


def restore():
    if not os.path.isdir(BAK):
        print("  无备份目录，现场未动 ⇒ 直接通过")
        return
    for p in (S, E):
        b = os.path.join(BAK, os.path.basename(p))
        if not os.path.isfile(b):
            die("备份缺失：%s" % b)
        shutil.copy2(b, p)
        if sha(p) != sha(b):
            die("还原后 sha 仍不等：%s" % p)
    subprocess.run(["git", "-C", "/home/zen/MiaoMeng/miaomeng", "diff", "--quiet", "--",
                    "src/common/signal/signal.cj", "src/hub/entry/entry.cj"], check=False)
    r = subprocess.run(["git", "-C", "/home/zen/MiaoMeng/miaomeng", "status", "--porcelain", "--",
                        "src/common/signal/signal.cj", "src/hub/entry/entry.cj"],
                       capture_output=True, text=True)
    if r.stdout.strip():
        die("git 对 HEAD 仍有差异（还原未干净）：\n%s" % r.stdout)
    shutil.rmtree(BAK)
    print("  还原三层自证通过（sha 相等 + git 对 HEAD 零差异）sha(S)=%s sha(E)=%s"
          % (sha(S)[:12], sha(E)[:12]))


if len(sys.argv) != 2 or sys.argv[1] not in list(ARMS) + ["restore", "status"]:
    die("用法：inj_pump185.py <D1|D2|D3|restore|status>")
{"D1": lambda: arm("D1"), "D2": lambda: arm("D2"), "D3": lambda: arm("D3"),
 "restore": restore, "status": status}[sys.argv[1]]()
