#!/usr/bin/env python3
"""#165 S_lockdial 哨兵验牙（十一臂，facts 层 + 树层端到端）。

三层判据各有对应的臂：
  facts 层  —— 证明 judge 的每条 S_lockdial 判据都有牙（新增/上升/收窄/缺键）；
  树层      —— 证明「先剥离再匹配」与「键用归一化站点串、不用行号」这两条口径本身有牙
              （坑 627：facts 层证不了采集口径；行号口径的假红只有树层能现形）。
树层的绿臂带假绿自证：诱饵必须 ① raw 口径确有命中 ② lex_removed_ranges 增大 ③ lockdial_total 不变。
"""
import json
import os
import re
import shutil
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lex_strip import strip_cj  # noqa: E402
from facts_guard import collect_facts, require_facts  # noqa: E402  坑 631

GATE = os.path.dirname(os.path.abspath(__file__))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(GATE, "out")
BASE = sys.argv[2] if len(sys.argv) > 2 else os.path.join(OUT, "baseline.json")
TREE = "/home/zen/MiaoMeng/miaomeng"
WORK = os.path.join(GATE, "work165")
FACTS0 = os.environ.get("FACTS0", os.path.join(OUT, "facts.189.ld.json"))
FACTS_NOK = os.path.join(OUT, "facts.188.r3.json")   # 有 ipc_* 但无 lockdial_*（旧采集件）
BASE_OLD = os.path.join(OUT, "baseline.json.pre188")  # 未起账 lockdial_map 的旧基线
TARGET = "src/adapter/outbound/ssh.cj"                 # 数据面（mutsumi-outbound）
# 臂数与期望值一律从 facts / baseline 现值派生，**不写死树相关常数**（坑 631）：
# #170 把 ssh.cj 的持锁拨号消除后，写死的 `== 2 / == 3 / ('ssh.cj', 2, 3)` 会让 H/J/K 三臂
# 从"红/绿有据"退化成"数值对不上 ⇒ BAD"，而行号平移臂 I 更是直接空转（ssh.cj 已无站点可平移）。
N0 = None          # 基线站点类数（arms_facts 里赋值）
SHIFT_FILE = None  # 真正带站点的文件（arms_tree 里赋值）
# 诱饵：`.lock(` 与 `Dial(` 只出现在注释 / raw 串 / 多行串 / 异常消息串里，且**锁行在拨号行之前**
# —— 否则 raw 口径自己都构不成假命中，诱饵臂就成了空转（J 臂第一版的假绿就是这么来的）。
DECOYS = [
    "// 旧实现第一步：mux.lock()\n",
    "// 旧实现第二步：dialer.DialContext(ctx, \"tcp\", addr) —— 已改掉，别照抄\n",
    "/* 嵌套块注释 /* 内含 sessMux.lock() 与 sshDialer.Dial(target) */ 整段仍是注释 */\n",
    'let _tip = #"mux.lock() 之后 proxy.Dial(ctx, addr) 写在 raw 串里不算命中"#\n',
    'let _msg = """m.lock() 之后 DialContext(ctx, addr) 是红线①反例，勿照抄"""\n',
    'throw Exception("never call Dial after a mux.lock()")\n',
]
REALCODE = '    ncDialer.Dial(routeCtx, "tcp", targetAddrV)\n'
REALLOCK = "    ncGuard.lock()\n"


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
            ("BAD" if p.returncode not in (0, 1) else "GREEN")), fails, notes


def write(tag, obj):
    os.makedirs(WORK, exist_ok=True)
    p = os.path.join(WORK, f"facts.{tag}.json")
    with open(p, "w", encoding="utf-8") as f:
        json.dump(obj, f, ensure_ascii=False)
    return p


def make_tree(tag, path=None):
    """只硬链接 src/（不碰 .git）；返回待改文件路径，改由调用方断开链接后写入。"""
    tr = os.path.join(WORK, tag)
    if os.path.exists(tr):
        shutil.rmtree(tr)
    os.makedirs(tr)
    subprocess.run(["cp", "-al", os.path.join(TREE, "src"), os.path.join(tr, "src")], check=True)
    tgt = os.path.join(tr, path or TARGET)
    with open(tgt, encoding="utf-8") as f:
        orig = f.read()
    os.remove(tgt)                      # 断开硬链接，保护真树
    return tr, tgt, orig


def rewrite(tgt, orig, prefix="", suffix=""):
    with open(tgt, "w", encoding="utf-8") as f:
        f.write(prefix + orig + suffix)


def collect(tree, tag):
    p = os.path.join(WORK, f"facts.tree.{tag}.json")
    r = run([sys.executable, os.path.join(GATE, "gate.py"), "--root", tree])
    if r.returncode != 0:
        raise SystemExit(f"FATAL gate.py({tag}) rc={r.returncode}: {r.stderr[-600:]}")
    with open(p, "w", encoding="utf-8") as f:
        f.write(r.stdout)
    return p


def lockdial_hits(lines, rx_lock, rx_dial, rx_unlock):
    """行级状态机，**顺序与 gate.py 一致**（先判"持锁中拨号"，再更新持锁位）。
    用于注入区段：raw 口径与剥离口径各算一遍，差值就是诱饵造成的假命中。"""
    held, hits = False, 0
    for line in lines:
        if held and rx_dial.search(line):
            hits += 1
        if rx_lock.search(line):
            held = True
        elif rx_unlock.search(line):
            held = False
    return hits


def check(name, got_red, want_red, cond, detail):
    ok = (got_red == want_red) and cond
    print(f"[{'OK ' if ok else 'BAD'}] {name}: 实际{'红' if got_red else '绿'} "
          f"期望{'红' if want_red else '绿'}{'  ' if ok else '  ✗条件不满足'}  {detail}")
    return ok


# ---------- facts 层 ----------
def arms_facts():
    global N0
    f0 = jload(FACTS0)
    b0 = jload(BASE)
    N0 = b0["lockdial_total"]
    res = []

    v, fails, notes = judge(write("equal", f0))
    res.append(check("A 等值（真树）", v == "RED", False,
                     any(f"S_lockdial 站点 {f0['lockdial_total']} 处" in n for n in notes) and
                     not any("S_lockdial" in x for x in fails),
                     f"绿 + 站点 NOTE（基线 {N0} 类）"))

    up = json.loads(json.dumps(f0))
    tok = next((k for k in sorted(f0["lockdial_map"]) if k in b0["lockdial_map"]), None)
    if tok is None:
        raise SystemExit("FATAL facts 与基线无公共站点 ⇒ B/D 臂没有落点，先核对基线是否重定过")
    rel, snip = tok.split(":", 1)
    site = f"{rel}:9999->10001:{snip}"
    up["lockdial_total"] += 1
    up["lockdial_map"][tok] = up["lockdial_map"][tok] + 1
    up["lockdial_sites"].append(site)
    v, fails, _ = judge(write("grew", up))
    res.append(check("B 同站点次数上升", v == "RED", True,
                     any("S_lockdial 同站点次数上升" in x for x in fails), ""))

    nn = json.loads(json.dumps(f0))
    newtok = "src/proxy/proxy.cj:newConn=Dialer.Dial(ctx,\"\",addr)"
    nn["lockdial_total"] += 1
    nn["lockdial_map"][newtok] = 1
    nn["lockdial_sites"].append("src/proxy/proxy.cj:10->12:Dialer.Dial(ctx, \"tcp\", addr)")
    v, fails, _ = judge(write("newsites", nn))
    res.append(check("C 新增持锁拨号站点", v == "RED", True,
                     any("S_lockdial 新增持锁拨号 1 类" in x for x in fails), ""))

    dn = json.loads(json.dumps(f0))
    dn["lockdial_map"].pop(tok)
    dn["lockdial_total"] = N0 - 1
    dn["lockdial_sites"] = [s for s in dn["lockdial_sites"] if not s.startswith(rel + ":")]
    v, fails, notes = judge(write("narrow", dn))
    res.append(check("D 收窄（挂账 #106 已修）", v == "RED", False,
                     any(f"S_lockdial 收窄 {N0} -> {N0 - 1}" in n and "须重定基线" in n
                         for n in notes) and
                     not any("S_lockdial" in x for x in fails), "绿 + NOTE 要求重定基线"))

    v, fails, _ = judge(FACTS_NOK)
    res.append(check("E facts 缺 lockdial_map", v == "RED", True,
                     any("S_lockdial 无法判定：facts 缺" in x for x in fails), ""))

    if os.path.isfile(BASE_OLD):
        v, fails, _ = judge(FACTS0, BASE_OLD)
        res.append(check("F baseline 未起账", v == "RED", True,
                         any("S_lockdial 无法判定：baseline 未起账" in x for x in fails),
                         "不许拿 None 当零基线放过"))

    mv = json.loads(json.dumps(b0))
    mv["lockdial_map"] = {"src/other/file.cj:x.Dial(ctx,\"\",a)": 1}
    mv["lockdial_total"] = N0
    v, fails, _ = judge(FACTS0, write("base_wrongfile", mv))
    res.append(check("G 基线键不含文件名 ⇒ 跨文件误配", v == "RED", True,
                     any("S_lockdial 新增持锁拨号" in x for x in fails),
                     "键含 rel，别的文件同形代码不算已有"))
    return res


# ---------- 树层（端到端） ----------
def arms_tree():
    res = []
    bf = jload(collect(TREE, "clean"))
    bt = jload(BASE)["lockdial_total"]
    v, fails, notes = judge(os.path.join(WORK, "facts.tree.clean.json"))
    res.append(check("H 真树端到端", v == "RED", False,
                     bf["lockdial_total"] == bt and not any("S_lockdial" in x for x in fails),
                     f"lockdial_total={bf['lockdial_total']} 与基线 {bt} 同值"))
    if not bf["lockdial_sites"]:
        raise SystemExit("FATAL 真树已无持锁拨号站点 ⇒ I 臂（行号平移）没有落点，"
                         "必须留一处挂账站点当锚（#170 后剩 tunnel.cj＝挂账 #106）")

    # 行号平移：在**带站点的那个文件**头插 24 行，站点行号全体 +24，但归一化键不变 ⇒ 必须仍是绿
    shift = bf["lockdial_sites"][0].split(":")[0]
    tr, tgt, orig = make_tree("shift", shift)
    rewrite(tgt, orig, prefix="// __nc188_shift__ 行号平移探针\n" * 24)
    p = collect(tr, "shift")
    sf = jload(p)
    v, fails, _ = judge(p)
    res.append(check("I 行号平移（键不用行号）", v == "RED", False,
                     sf["lockdial_map"] == bf["lockdial_map"] and
                     sf["lockdial_sites"] != bf["lockdial_sites"] and
                     not any("S_lockdial" in x for x in fails),
                     f"平移 {shift} 后 map 逐键相同而 sites 变了：{sf['lockdial_sites'][0][:52]}"))

    decoy = "func __nc188_decoy() {\n" + "".join("    " + d for d in DECOYS) + "}\n"
    tr, tgt, orig = make_tree("decoy")
    rewrite(tgt, orig, suffix=decoy)
    p = collect(tr, "decoy")
    df = jload(p)
    v, fails, _ = judge(p)
    rx_lock, rx_dial, rx_unlock = (re.compile(x) for x in df["lockdial_pattern"])
    # **只在注入区段上**比 raw / 剥离两种口径：拿整份文件比的话，真码本身的命中会把 raw 抬起来，
    # "诱饵确实写进去了"这件事就没被证明（J 臂第一版就是这个假绿，实测 raw=2 与 code=2 同值）。
    region = decoy.splitlines(keepends=True)
    raw = lockdial_hits(region, rx_lock, rx_dial, rx_unlock)
    code_hits = lockdial_hits(strip_cj("".join(region))[0].splitlines(), rx_lock, rx_dial, rx_unlock)
    res.append(check("J 注释/串诱饵臂", v == "RED", False,
                     df["lockdial_total"] == bf["lockdial_total"] and raw > 0 and code_hits == 0 and
                     df["lex_removed_ranges"] > bf["lex_removed_ranges"],
                     f"注入区段 raw 口径 {raw} 条 / 同段剥离后 {code_hits} 条 / "
                     f"全树 code 口径 {df['lockdial_total']} 条 / "
                     f"removed {bf['lex_removed_ranges']}->{df['lex_removed_ranges']}"))

    tr, tgt, orig = make_tree("real")
    rewrite(tgt, orig, suffix="func __nc188_real(m: Mutex) {\n" + REALLOCK + REALCODE +
            "    m.unlock()\n}\n")
    p = collect(tr, "real")
    rf = jload(p)
    v, fails, _ = judge(p)
    res.append(check("K 真码注入（持锁 Dial）", v == "RED", True,
                     rf["lockdial_total"] == bf["lockdial_total"] + 1 and
                     any("S_lockdial 新增持锁拨号 1 类" in x for x in fails),
                     f"lockdial_total={bf['lockdial_total']}->{rf['lockdial_total']}，新站点 "
                     f"{[s for s in rf['lockdial_sites'] if '__nc188' in s or 'ncDialer' in s][:1]}"))
    return res


if __name__ == "__main__":
    require_facts(FACTS0, collect_facts(GATE, TREE))
    res = arms_facts() + arms_tree()
    print(f"\n臂数 {len(res)} 通过 {sum(res)} 失败 {len(res) - sum(res)}")
    print(f"台架/产物留在 {WORK}（硬链接副本不占额外空间，删除只断链接不动真树）")
    sys.exit(0 if all(res) else 1)
