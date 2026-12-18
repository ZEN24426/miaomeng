#!/usr/bin/env python3
"""给 glog.py 加 ghost 臂（任务 #118：证 #117① 修复让 #80 零锁短路重新可用）。

为什么必须新增一条臂，而不是复用 none/ws：
  none  = 从头到尾没有订阅者 ⇒ #80 短路生效（下限）
  ws    = 订阅者活着且不消费 ⇒ 每条日志都走持锁 + 序列化 + 发帧（上限）
  ghost = 订阅者来过并已硬断开 ⇒ 这正是修前/修后**唯一有区别**的状态。
修前 /logs 断连不摘订阅，ghost 会永久退化成 ws；修后 ghost 必须回到 none。
只有 ghost 这条臂能读出差别，而 #118 的命题就是"差别消失了"。

时序（本补丁的全部难点，写错就测到假象）：服务端**不会**因为对端 FIN/RST 就知道连接死了，
它只在"下一次向该连接写"时拿到 WriteError。所以 ghost 臂必须
  握手 101 → SO_LINGER(1,0) 硬关闭（发 RST，绕开四次挥手，模拟面板直接掉线）
  → 打一小段探针流量把推送叫醒（让 WriteError 真的发生、finally 真的走到）
  → 静置若干秒（等 UnSubscribe/Release 落地）
  → 之后才开始计量。
少了探针，测到的是"服务端尚不知情的窗口"，修前修后读数一样 ⇒ 假绿。

用法：fix118.py apply | check | revert   （默认对 $G/glog.py 操作，.118bak 备份）
锚点计数非 1 即 assert 退出；改完必须 py_compile 过，否则不落盘。
"""
import os
import py_compile
import shutil
import sys

G = os.path.dirname(os.path.abspath(__file__))
# 台架件与仓库件同一份字节；这里默认改台架运行件（/home/zen/cjtmp/gate/glog.py）
TGT = os.environ.get("GLOG", "/home/zen/cjtmp/gate/glog.py")
BAK = TGT + ".118bak"

OLD_ARMS = '''    ws = None
    if sub == "ws":
        ws, hs = open_ws_logs()
        if not hs:
            print(f"[{level}/{sub}] WARN WS 握手未 101，这一臂口径不成立")
    lines0 = sum(1 for _ in open(logf, "rb"))
'''
NEW_ARMS = '''    ws = None
    if sub in ("ws", "ghost"):
        ws, hs = open_ws_logs()
        if not hs:
            print(f"[{level}/{sub}] WARN WS 握手未 101，这一臂口径不成立")
    if sub == "ghost" and ws is not None:
        # 硬关闭：SO_LINGER(1,0) ⇒ 发 RST 而非 FIN，贴近面板掉线；随后必须把写失败"叫醒"，
        # 因为服务端只有在下一次向该连接写的时候才知道对端已死（见模块 docstring）。
        ws.setsockopt(socket.SOL_SOCKET, socket.SO_LINGER, struct.pack("ii", 1, 0))
        ws.close()
        ws = None
        burst(args.ghost_probe, args.workers)
        time.sleep(args.ghost_settle)
    lines0 = sum(1 for _ in open(logf, "rb"))
'''
OLD_REC = '''        "level": level, "sub": sub, "k": args.k, "done": done, "wall_s": wall,
'''
NEW_REC = '''        "level": level, "sub": sub, "k": args.k, "done": done, "wall_s": wall,
        "ghost_probe": args.ghost_probe if sub == "ghost" else 0,
        "ghost_settle": args.ghost_settle if sub == "ghost" else 0.0,
'''
OLD_ARG = '''    a.add_argument("--arms", default="none,ws")
'''
NEW_ARG = '''    a.add_argument("--arms", default="none,ws")
    # 默认值刻意不动：173ab 那条腿的口径已按 none,ws 实弹验证过，改默认等于把旧腿改成没测过的样子。
    a.add_argument("--ghost-probe", type=int, default=300,
                   help="ghost 臂：硬断开后用来叫醒服务端的探针请求数（必须 > 0，否则 WriteError 不发生）")
    a.add_argument("--ghost-settle", type=float, default=4.0,
                   help="ghost 臂：探针之后的静置秒数（等 UnSubscribe/Release 落地再计量）")
    a.add_argument("--levels", default="info,debug",
                   help="#118 只跑 debug（短路成本与级别无关，砍一半时长）；默认仍保持 info,debug")
'''
OLD_IMP = "import socket\n"
NEW_IMP = "import socket\nimport struct\n"
OLD_VERDICT = '    verdict = "RED" if reds else "GREEN"\n'
# ghost 的判据放在 glog.py 里而不是只放驱动里：这条腿以后还要复用，判据得跟着工具走（坑 466 同族——
# 判据只活在某个驱动里，换个人调工具就会拿到"看着绿其实没判"的读数）。
NEW_VERDICT = '''    if ("debug", "ghost") in by and ("debug", "none") in by:
        g, i = by[("debug", "ghost")], by[("debug", "none")]
        gg = g["rss_after_mb"] - g["rss_idle_mb"]
        ii = i["rss_after_mb"] - i["rss_idle_mb"]
        if i["burst_cores"] > 0 and i["log_lines"] > 0 and g["log_lines"] > 0:
            g["ghost_us_ratio_vs_none"] = round(
                (g["burst_cores"] / g["log_lines"]) /
                max(1e-9, i["burst_cores"] / i["log_lines"]), 3)
        if gg > 2 * max(1, ii) + 20:
            reds.append(f"ghost/debug 断连后 RSS 仍涨 {gg}MB（无订阅 {ii}MB）"
                        f"⇒ 订阅没摘，事件队列无界堆积（#117① 回归）")
''' + OLD_VERDICT
OLD_LEVELS = '''    for level in ("info", "debug"):
        for sub in args.arms.split(","):
'''
NEW_LEVELS = '''    for level in [x.strip() for x in args.levels.split(",") if x.strip()]:
        for sub in args.arms.split(","):
'''


def read():
    return open(TGT, encoding="utf-8").read()


def apply():
    s = read()
    if "ghost" in s:
        print("SKIP ghost 臂已在场（重复 apply 会把锚点吃掉）")
        return 0
    for a in (OLD_ARMS, OLD_REC, OLD_ARG, OLD_IMP, OLD_VERDICT, OLD_LEVELS):
        assert s.count(a) == 1, "锚点计数=%d（want 1）：%r" % (s.count(a), a[:40])
    s = s.replace(OLD_IMP, NEW_IMP).replace(OLD_ARMS, NEW_ARMS)
    s = s.replace(OLD_REC, NEW_REC).replace(OLD_ARG, NEW_ARG)
    s = s.replace(OLD_LEVELS, NEW_LEVELS).replace(OLD_VERDICT, NEW_VERDICT)
    compile(s, TGT, "exec")          # 先验语法再落盘：坏文件不进台架
    if not os.path.exists(BAK):
        shutil.copy2(TGT, BAK)
    open(TGT, "w", encoding="utf-8").write(s)
    py_compile.compile(TGT, doraise=True)
    print("APPLIED glog.py += ghost 臂（probe/settle/levels 三个参数 + ghost RSS 判据，默认 arms 不变）")
    return 0


def check():
    s = read()
    need = ['if sub in ("ws", "ghost")', "SO_LINGER", "args.ghost_probe",
            "args.ghost_settle", "args.levels", "ghost_us_ratio_vs_none", "import struct"]
    miss = [n for n in need if n not in s]
    if miss:
        print("MISSING " + ", ".join(miss) + " ⇒ ghost 臂补丁不完整（多半只落了一半）")
        return 1
    if 'if sub == "ws":' in s:
        print('WARN 仍留有旧的 sub == "ws" 单臂判据（ghost 会建不了订阅）')
    print("CHECK ghost 臂改动全部在场（握手分派 / 硬关闭探针 / 参数字段 / 三个新参数 / RSS 判据）")
    return 0


if __name__ == "__main__":
    mode = sys.argv[1] if len(sys.argv) > 1 else "apply"
    if mode == "revert":
        if not os.path.exists(BAK):
            sys.exit("no backup: " + BAK)
        shutil.copy2(BAK, TGT)
        print("REVERTED")
    elif mode in ("apply", "check"):
        sys.exit(globals()[mode]())
    else:
        sys.exit("unknown mode: " + mode)
