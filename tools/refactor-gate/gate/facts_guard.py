#!/usr/bin/env python3
"""#170 结转（坑 631）：验牙件 / 对照件吃现成 facts 时，先证明"件和树是同一批"。

坑 631 的现场（实测，非推演）：`teeth163.py` / `teeth164.py` 把上一批的
`out/facts.188.ld3.json` 写死当输入。#170 消除 ssh.cj 的持锁拨号并重定基线
（`lockdial_total` 2 -> 1）之后，拿旧件跟新基线相减，凭空多出红行
`S_lockdial 新增持锁拨号 1 类：['src/adapter/outbound/ssh.cj:dialerV.DialContext(...)']`
——`equal(真树)` / `narrow` / `group_gone` / `ctl_internal` 四个期望绿的臂一起崩。
读数看起来像"哨兵误判"，实际是**臂账悄悄换了一棵树**：件是改前的树，基线是改后的。

所以本件只提供一件事：把"旧采集件"从一种静默失败变成一次响亮的 FATAL。
采集 2.3 秒、同树两次逐键相同（gate.py 无行号/时间戳类非确定输出），
所以没有理由不每次都核。

用法（臂组开头一行；**别导成 collect**——teeth164/165 自己有个 collect(tree, tag)，
同名会静默覆盖，参数序不同 ⇒ gate.py 收到根目录 = 台架目录，报"没扫到 .cj"）：
    from facts_guard import collect_facts, require_facts
    require_facts(FACTS0, collect_facts(GATE, TREE))
    require_facts(FACTS0, now)          # 不一致 ⇒ SystemExit 并给出现采命令
"""
import json
import os
import subprocess
import sys

# 这些键一动就意味着"件与树不同批"：树规模、锁账、IPC 账、持锁拨号账、控制面边图。
# 不列 head——工作树在批内是 dirty 的，head 只能证明提交点，证明不了文件内容。
GUARD_KEYS = ("files", "lock_total", "ipc_total", "lockdial_total", "lockdial_map",
              "ctl_side", "module_edges", "boundary_violations")


def collect_facts(gate_dir, root):
    """现采一份 facts（不落盘，返回 dict）。gate.py 非零退出 ⇒ FATAL，别拿半截读数比。"""
    p = os.path.join(gate_dir, "gate.py")
    r = subprocess.run([sys.executable, p, "--root", root], capture_output=True, text=True)
    if r.returncode != 0:
        raise SystemExit(f"FATAL gate.py 现采失败 rc={r.returncode}: {r.stderr[-600:]}")
    if not r.stdout.strip():
        raise SystemExit(f"FATAL gate.py 现采输出零字节（坑 536）")
    return json.loads(r.stdout)


def _brief(v):
    s = json.dumps(v, ensure_ascii=False, sort_keys=True) if not isinstance(v, (int, str, type(None))) else json.dumps(v)
    return s if len(s) <= 72 else s[:69] + "..."


def require_facts(facts_path, now, keys=GUARD_KEYS):
    """facts_path 与现采 now 逐键核对；不一致 ⇒ SystemExit（坑 631）。"""
    if not os.path.isfile(facts_path):
        raise SystemExit(f"FATAL 缺采集件 {facts_path}（坑 536）⇒ 先跑 gate.py 再谈臂账")
    with open(facts_path, encoding="utf-8") as f:
        got = json.load(f)
    bad = [(k, got.get(k, "<缺键>"), now.get(k)) for k in keys if got.get(k, "<缺键>") != now.get(k)]
    if bad:
        detail = "；".join(f"{k}: 件={_brief(a)} vs 现树={_brief(b)}" for k, a, b in bad)
        raise SystemExit(
            f"FATAL {os.path.basename(facts_path)} 比当前树旧（坑 631）：{detail}\n"
            f"      ⇒ 臂账拿旧件的数跟新基线相减，红集合里会出现**本批已消除的站点**，"
            f"看上去像哨兵误判。先重采再跑本件：\n"
            f"      runuser -u zen -- python3 <gate.py 路径> --root <树路径> > {facts_path}")
    # 成功也要出声：臂日志里没有这行 = 闸没跑（坑 489 的自证要看得见形状）
    print(f"[GUARD] {os.path.basename(facts_path)} 与现树同批（{len(keys)} 键全等，坑 631）")
    return got


if __name__ == "__main__":
    root = sys.argv[1] if len(sys.argv) > 1 else "/home/zen/MiaoMeng/miaomeng"
    fp = sys.argv[2]
    gate_dir = os.path.dirname(os.path.abspath(__file__))
    require_facts(fp, collect_facts(gate_dir, root))
