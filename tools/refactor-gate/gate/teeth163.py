#!/usr/bin/env python3
"""#163 R2 边权棘轮验牙（七臂）。

每臂只改 module_edges / ctl_side，别的键一律不动 ⇒ 若变红只能来自 R2。
判据：期望红必须红且红话术对题；期望绿必须绿且（收窄类）须出「须重定基线」NOTE。
任一臂"该红不红"即棘轮无牙 = 本批不合格。

用法：`python3 teeth163.py [facts/baseline 所在目录]`（默认取脚本同级的 out/；
      从仓内副本跑就传台架的 out，避免把绝对路径写死 —— 同 #162 的教训）。
"""
import json
import os
import subprocess
import sys
import tempfile

GATE = os.path.dirname(os.path.abspath(__file__))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(GATE, "out")
WORK = tempfile.mkdtemp(prefix="teeth163.")
# 钉住"用哪份 facts"：基线一旦起账 lockdial_*，缺该键的旧采集件会把期望绿的臂全体拖红
# （教训见 records/IPC188-164.md §四-1）。
# 但**钉死文件名是同一个坑的另一种形态**（坑 631）：#170 改树并重定基线后，
# `facts.188.ld3.json` 里还留着 ssh.cj 那条已消除的站点，本件的 equal / narrow /
# group_gone / ctl_internal 四臂会一起假红。故口径改成"默认件 + 环境变量可换 +
# 进门先跟现树核一遍"，核不过就 FATAL，而不是让它悄悄换树。
FACTS = os.environ.get("FACTS", os.path.join(OUT, "facts.189.ld.json"))
BASE = os.path.join(OUT, "baseline.json")
KEY = "mortis-ctl->mutsumi-core"
TREE = os.environ.get("TREE", "/home/zen/MiaoMeng/miaomeng")
sys.path.insert(0, GATE)
from facts_guard import collect_facts, require_facts  # noqa: E402  坑 631：采集件比树旧 ⇒ 进门即 FATAL


def run(facts, tag):
    fp = os.path.join(WORK, f"facts.{tag}.json")
    with open(fp, "w", encoding="utf-8") as f:
        json.dump(facts, f, ensure_ascii=False)
    p = subprocess.run([sys.executable, os.path.join(GATE, "judge.py"),
                        "--facts", fp, "--baseline", BASE, "--legs", "g1"],
                       capture_output=True, text=True)
    hits = [l.strip()[2:] for l in p.stdout.splitlines() if l.strip().startswith("- ")]
    notes = [l.strip()[2:] for l in p.stdout.splitlines() if l.strip().startswith(". ")]
    return p.returncode, ("RED" if "VERDICT: RED" in p.stdout else "GREEN"), hits, notes, p.stdout


def arm(name, mutate, want_red, want_sub, want_note=None):
    """want_note：期望出现该 NOTE 且**判决仍是绿**（收窄/整组消除只出账、不改基线）。"""
    facts = json.load(open(FACTS, encoding="utf-8"))
    mutate(facts)
    rc, verdict, fails, notes, raw = run(facts, name)
    r2 = [x for x in fails + notes if "R2" in x]
    ok = (verdict == "RED") == want_red
    if want_red:
        hit = any(want_sub in x for x in fails)
    elif want_note:
        hit = any(want_note in x for x in notes)
    else:
        hit = not r2
    extra = "" if hit or want_red else "（绿但缺『须重定基线』NOTE）"
    print(f"[{'OK ' if ok and hit else 'BAD'}] {name}: {verdict} rc={rc} "
          f"期望{'红' if want_red else '绿'} R2行={len(r2)}{extra}")
    for x in r2:
        print(f"        · {x}")
    if not hit and want_red:
        print(f"        !! 期望话术未出现：{want_sub!r}；实际 fails={fails[:3]}")
    if not ok:
        print("        !! 判决与期望相反\n" + "\n".join(raw.splitlines()[:12]))
    return ok and hit


def bump(facts):                       # 臂②：同包对，边权 +1
    facts["module_edges"][KEY]["pkg_edges"] += 1


def swap_pair(facts):                  # 臂③：边权不变，换一个新包对（"换个门继续伸"）
    rec = facts["module_edges"][KEY]
    victim = [p for p in rec["pairs"] if p.endswith("->mihomo.common.lru")] or [rec["pairs"][0]]
    rec["pairs"] = [p for p in rec["pairs"] if p != victim[0]] + ["mortis-ctl.x->mihomo.NEWDOOR"]


def narrow(facts):                     # 臂④：收窄一个包对
    rec = facts["module_edges"][KEY]
    rec["pairs"] = rec["pairs"][:-1]
    rec["pkg_edges"] -= 1


def drop_group(facts):                 # 臂⑤：整组消除
    del facts["module_edges"]["mortis-ctl->mutsumi-geo"]


def no_ctlside(facts):                 # 臂⑥：旧采集件缺 ctl_side ⇒ 不许静默跳过
    del facts["ctl_side"]


def bump_ctl2ctl(facts):               # 臂⑦：控制面内部的边放宽 ⇒ 不许假红
    facts["module_edges"]["mortis-ctl->mutsumi-schema"]["pkg_edges"] += 3


if __name__ == "__main__":
    require_facts(FACTS, collect_facts(GATE, TREE))
    res = [
        arm("equal", lambda f: None, False, ""),
        arm("edge_up", bump, True, "R2 ctl 边权上升"),
        arm("pair_swap", swap_pair, True, "R2 ctl 越权新增包对"),
        arm("narrow", narrow, False, "", "须重定基线"),
        arm("group_gone", drop_group, False, "", "须重定基线"),
        arm("ctl_internal", bump_ctl2ctl, False, "", None),
        arm("no_ctl_side", no_ctlside, True, "R2 无法判定"),
    ]
    print(f"臂数 {len(res)} 通过 {sum(res)} 失败 {len(res) - sum(res)}")
    import shutil
    shutil.rmtree(WORK, ignore_errors=True)
    sys.exit(0 if all(res) else 1)
