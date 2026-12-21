#!/usr/bin/env python3
"""NC189：#170（ssh.cj 持锁跨网络拨号处置）的反向对照——六臂。

挂账原文要求"改后必须同步两件事"（NC188 的 LD 注入臂期望、baseline 的 lockdial_*）。
本件把这两件事变成**可执行的判定**，因为只改代码不核尺子会得到两种坏结果：
改好了却判红（尺子还留旧账）或改坏了仍判绿（基线被顺手放宽）。六臂分工：

  A 恒等（树层）    真树端到端 ⇒ 绿，且 lockdial_total == 基线 == 残站恰为 tunnel.cj（挂账 #106 还开着）
  B 回退（树层）    拿 **HEAD 里改前的 ssh.cj** 覆盖硬链副本 ⇒ 必须红，且点名 ssh.cj 的 dialerV.DialContext
                    （用真旧件而非手抄形状：证的是"这次改动一旦被人退回去，哨兵一定响"）
  C 注释诱饵（树层）同一段改前代码**原样包进块注释** ⇒ 不许红，带三条假绿自证
                    （raw 确有命中 / 剥离后 0 条 / lex_removed_ranges 增大 / lockdial_map 与 clean 逐键相同）
  D 加锁回搬（树层）把 Close() 搬回 sessMux 锁内（本批明确不做的形状）⇒ 锁账两行必须红
                    （守的是"处置只能收窄、不许靠加锁绕过"，也证明本批"锁数不变"这条主张有牙）
  E 基线账·正       新基线 × 改前采集件 ⇒ 红（旧账里那条 ssh.cj 站点不许被新基线吞掉）
  F 基线账·反       旧基线 × 现树采集件 ⇒ 绿 + NOTE「S_lockdial 收窄 2 -> 1 …  ⇒ 须重定基线」
                    （改对了不该判红，但必须出声提醒基线要跟着走）

三条纪律沿用 NC188：期望红集合先由我方从 judge.py 独立推导再双向核对（坑 611）；
诱饵臂一律带假绿自证（坑 628）；注入只动 cp -al 副本、写前 os.remove 断链（坑 489/620）。
所有期望值一律从 facts / baseline **现值派生**，不写死树相关常数（坑 631）。
"""
import json
import os
import re
import shutil
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from facts_guard import collect_facts, require_facts  # noqa: E402
from lex_strip import strip_cj  # noqa: E402
import copycheck  # noqa: E402  副本完整性对撞（坑 693/#211）：尺只有 copycheck.py 一处（坑 640）

GATE = os.path.dirname(os.path.abspath(__file__))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(GATE, "out")
BASE = sys.argv[2] if len(sys.argv) > 2 else os.path.join(OUT, "baseline.json")
WORK = sys.argv[3] if len(sys.argv) > 3 else os.path.join(GATE, "work189")
TREE = os.environ.get("TREE", "/home/zen/MiaoMeng/miaomeng")
TARGET = "src/adapter/outbound/ssh.cj"
FACTS_NEW = os.environ.get("FACTS_NEW", os.path.join(OUT, "facts.189.ld.json"))
FACTS_OLD = os.environ.get("FACTS_OLD", os.path.join(OUT, "facts.188.ld3.json"))
BASE_OLD = os.environ.get("BASE_OLD", os.path.join(OUT, "baseline.json.pre189"))


def jload(p):
    with open(p, encoding="utf-8") as f:
        return json.load(f)


def run(cmd):
    return subprocess.run(cmd, capture_output=True, text=True)


def judge(facts_path, baseline=BASE):
    p = run([sys.executable, os.path.join(GATE, "judge.py"), "--facts", facts_path,
             "--baseline", baseline, "--legs", "g1"])
    fails = [l.strip()[2:] for l in p.stdout.splitlines() if l.strip().startswith("- ")]
    notes = [l.strip()[2:] for l in p.stdout.splitlines() if l.strip().startswith(". ")]
    return ("RED" if "VERDICT: RED" in p.stdout else
            ("BAD" if p.returncode not in (0, 1) else "GREEN")), fails, notes, p.stdout


def check(name, got_ok, cond, detail):
    ok = got_ok and cond
    print(f"[{'OK ' if ok else 'BAD'}] {name}: {'满足' if ok else '不满足'}  {detail}")
    return ok


def new_tree(tag):
    """cp -al 只拷 src/，返回 (树根, 目标文件, 原文)。写前先断链，绝不碰在库 src/。"""
    tr = os.path.join(WORK, tag)
    if os.path.exists(tr):
        shutil.rmtree(tr)
    os.makedirs(tr)
    r = run(["cp", "-al", os.path.join(TREE, "src"), os.path.join(tr, "src")])
    if r.returncode != 0:
        raise SystemExit(f"FATAL cp -al 失败（坑 541：zen 能不能读、是否跨盘、属主是不是 root）："
                         f"{r.stderr[-400:]}")
    # 第二把尺（坑 693/#211）：rc 只覆盖"整体失败"，root 属主 + protected_hardlinks=1 会让**单件**
    #   静默链不上 ⇒ 副本与真树不同树、整腿臂账作废（批 194 实测真树 482 / 副本 481）。尺在 copycheck.py。
    copycheck.check(os.path.join(TREE, "src"), os.path.join(tr, "src"))
    tgt = os.path.join(tr, TARGET)
    with open(tgt, encoding="utf-8") as f:
        orig = f.read()
    os.remove(tgt)
    return tr, tgt, orig


def collect(tree, tag):
    p = os.path.join(WORK, f"facts.{tag}.json")
    r = run([sys.executable, os.path.join(GATE, "gate.py"), "--root", tree])
    if r.returncode != 0:
        raise SystemExit(f"FATAL gate.py({tag}) rc={r.returncode}: {r.stderr[-600:]}")
    with open(p, "w", encoding="utf-8") as f:
        f.write(r.stdout)
    return p


def lockdial_hits(lines, rx_lock, rx_dial, rx_unlock):
    """行级状态机，顺序与 gate.py 一致（先判"持锁中拨号"，再更新持锁位）。"""
    held, hits = False, 0
    for line in lines:
        if held and rx_dial.search(line):
            hits += 1
        if rx_lock.search(line):
            held = True
        elif rx_unlock.search(line):
            held = False
    return hits


def main():
    require_facts(FACTS_NEW, collect_facts(GATE, TREE))
    bf = jload(FACTS_NEW)
    b0 = jload(BASE)
    LT = b0["lockdial_total"]                       # 基线站点类数（现值 1）
    # lock_files_data 是 [[rel, n], …] 清单（不是字典），按整路径取，别拿 endswith 撞同名件
    hits = [(k, n) for k, n in bf["lock_files_data"] if k == TARGET]
    if not hits:
        raise SystemExit(f"FATAL facts 的 lock_files_data 里没有 {TARGET} ⇒ D 臂没有落点（坑 631）")
    LK, CL = hits[0]
    res = []

    # ---- A 恒等（真树端到端）----
    tr, tgt, orig = new_tree("clean")
    with open(tgt, "w", encoding="utf-8") as f:
        f.write(orig)
    p = collect(tr, "clean")
    cf = jload(p)
    v, fails, notes, raw = judge(p)
    res.append(check("A 恒等（真树端到端）", v != "RED",
                     cf["lockdial_total"] == LT and not any("S_lockdial" in x for x in fails),
                     f"lockdial_total={cf['lockdial_total']} 与基线 {LT} 同值，残站 "
                     f"{[s.split(':')[0] for s in cf['lockdial_sites']]}（挂账 #106 仍在）"))

    # ---- B 回退：拿改前的 ssh.cj 整件覆盖副本 ----
    # 依据优先取 HEAD（本批未提交时 HEAD 就是改前件），提交后 HEAD 变成改后件 ⇒ 自动退回快照件。
    # 两条都拿不到、或拿到的和现树逐字节相同 ⇒ 直接 FATAL，不许 B 臂空转着报绿（坑 489）。
    cur = open(os.path.join(TREE, TARGET), encoding="utf-8").read()
    head = run(["git", "-C", TREE, "show", f"HEAD:{TARGET}"])
    SNAP = os.environ.get("SSH_OLD", os.path.join(OUT, "ssh.cj.pre189"))
    if head.returncode == 0 and head.stdout != cur:
        old_src, src_note = head.stdout, "HEAD 的改前件"
    elif os.path.isfile(SNAP):
        old_src, src_note = open(SNAP, encoding="utf-8").read(), f"快照件 {os.path.basename(SNAP)}"
    else:
        raise SystemExit(f"FATAL HEAD 已含本批改动且缺快照件 {SNAP} ⇒ B/C 两臂没有改前形状可用")
    if old_src == cur or "sessMux.lock()" not in old_src or "DialContext" not in old_src:
        raise SystemExit(f"FATAL {src_note} 与现树同形或不含持锁拨号 ⇒ B 臂（回退即红）是空转，"
                         f"先确认处置是否真入树、快照是否真是改前件")
    tr, tgt, orig = new_tree("revert")
    with open(tgt, "w", encoding="utf-8") as f:
        f.write(old_src)
    p = collect(tr, "revert")
    rf = jload(p)
    v, fails, notes, raw = judge(p)
    ld = [x for x in fails if "S_lockdial" in x]
    other = [x for x in fails if "S_lockdial" not in x]
    res.append(check(f"B 回退（{src_note} 整件覆盖）", v == "RED",
                     rf["lockdial_total"] == LT + 1 and len(ld) == 1 and
                     "新增持锁拨号 1 类" in ld[0] and "ssh.cj" in ld[0] and not other,
                     f"lockdial_total={LT}->{rf['lockdial_total']}，红 1 条点名 "
                     f"{(ld[0][:74] + '…') if ld else '（无 S_lockdial 红行）'}，"
                     f"无多余红行={not other}{'' if not other else ' 多余=' + str(other[:2])}"))

    # ---- C 注释诱饵：同一段改前代码原样包进块注释 ----
    old_lines = old_src.splitlines()
    decoy = ("\n/* NC189 诱饵：下面原样贴着 #170 处置掉的旧 ensureSession 形状，"
             "只作对照留在注释里\n" +
             "".join(l + "\n" for l in old_lines[59:80]) + "*/\n")
    tr, tgt, orig = new_tree("decoy")
    with open(tgt, "w", encoding="utf-8") as f:
        f.write(orig + decoy)
    p = collect(tr, "decoy")
    df = jload(p)
    v, fails, notes, raw = judge(p)
    rx_lock, rx_dial, rx_unlock = (re.compile(x) for x in df["lockdial_pattern"])
    region = decoy.splitlines(keepends=True)
    raw_hits = lockdial_hits(region, rx_lock, rx_dial, rx_unlock)
    stripped = lockdial_hits(strip_cj(decoy)[0].splitlines(), rx_lock, rx_dial, rx_unlock)
    res.append(check("C 注释诱饵（旧形状只写进注释）", v != "RED",
                     df["lockdial_total"] == cf["lockdial_total"] and raw_hits > 0 and stripped == 0 and
                     df["lex_removed_ranges"] > cf["lex_removed_ranges"] and
                     df["lockdial_map"] == cf["lockdial_map"],
                     f"注入区段 raw 口径 {raw_hits} 条 / 剥离后 {stripped} 条 / 全树 {df['lockdial_total']} 条 / "
                     f"removed {cf['lex_removed_ranges']}->{df['lex_removed_ranges']}"))

    # ---- D 加锁回搬：把 Close() 搬回 sessMux 锁内 ----
    inject = ("\nfunc __nc189_close_in_lock(g: Mutex, lc: ssht.SshClient) {\n"
              "    g.lock()\n    lc.Close()\n    g.unlock()\n}\n")
    tr, tgt, orig = new_tree("lockup")
    with open(tgt, "w", encoding="utf-8") as f:
        f.write(orig + inject)
    p = collect(tr, "lockup")
    uf = jload(p)
    v, fails, notes, raw = judge(p)
    want_total = rf"^\.\w+\(\) 总数上升 {bf['lock_total']} -> {bf['lock_total'] + 1}$"
    want_file = rf"单文件 \.\w+\(\) 上升（白名单外）：\[\('{re.escape(LK)}', {CL}, {CL + 1}\)\]"
    got_total = [x for x in fails if re.match(want_total, x)]
    got_file = [x for x in fails if re.search(want_file, x)]
    res.append(check("D 加锁回搬（Close 进锁）", v == "RED",
                     uf["lock_total"] == bf["lock_total"] + 1 and len(got_total) == 1 and len(got_file) == 1,
                     f"lock_total={bf['lock_total']}->{uf['lock_total']}，锁账两行现形："
                     f"{[x[:34] for x in got_total + got_file]}"))

    # ---- E 基线账·正：新基线 × 改前采集件 ⇒ 红 ----
    v, fails, notes, raw = judge(FACTS_OLD)
    ld = [x for x in fails if "S_lockdial" in x]
    res.append(check("E 新基线 × 改前件", v == "RED",
                     len(ld) == 1 and "新增持锁拨号" in ld[0] and "ssh.cj" in ld[0],
                     f"红 1 条：{ld[0][:74] if ld else fails[:1]}"))

    # ---- F 基线账·反：旧基线 × 现树 ⇒ 绿 + 收窄 NOTE ----
    if not os.path.isfile(BASE_OLD):
        raise SystemExit(f"FATAL 缺旧基线 {BASE_OLD} ⇒ F 臂（改对了不该判红）没有对照物")
    v, fails, notes, raw = judge(FACTS_NEW, BASE_OLD)
    ob = jload(BASE_OLD)["lockdial_total"]
    # NOTE 原文进日志（不是只写"要求重定基线"这句转述）：close189 §2 的固化串要在 nc189.log 里逐字找得到，
    # 否则"臂过了"与"证据在盘"是两件事（坑 611 的记账面）。
    ntext = next((n for n in notes if f"S_lockdial 收窄 {ob} -> {LT}" in n), "（NOTE 未现形）")
    res.append(check("F 旧基线 × 现树", v != "RED",
                     any(f"S_lockdial 收窄 {ob} -> {LT}" in n and "须重定基线" in n for n in notes) and
                     not any("S_lockdial" in x for x in fails),
                     f"绿 + NOTE 逐字：{ntext}"))

    n = len(res)
    print(f"\n臂数 {n} 通过 {sum(res)} 失败 {n - sum(res)}  ⇒ 恒等式 pass+fail=={n}: "
          f"{sum(res) + (n - sum(res)) == n}")
    print(f"台架/产物留在 {WORK}（硬链接副本不占额外空间，删除只断链接不动真树）")
    return 0 if all(res) else 1


if __name__ == "__main__":
    sys.exit(main())
