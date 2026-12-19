#!/usr/bin/env python3
"""#165 S_lockdial 哨兵验牙（十一臂，facts 层 + 树层端到端）。

三层判据各有对应的臂：
  facts 层  —— 证明 judge 的每条 S_lockdial 判据都有牙（新增/上升/收窄/缺键）；
  树层      —— 证明「先剥离再匹配」与「键用归一化站点串、不用行号」这两条口径本身有牙
              （坑 627：facts 层证不了采集口径；行号口径的假红只有树层能现形）。
树层的绿臂带假绿自证：诱饵必须 ① raw 口径确有命中 ② lex_removed_ranges 增大 ③ lockdial_total 不变。
"""
import glob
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
FACTS0 = os.environ.get("FACTS0", os.path.join(OUT, "facts.190.ld.json"))
FACTS_NOK = os.path.join(OUT, "facts.188.r3.json")   # 有 ipc_* 但无 lockdial_*（旧采集件）
BASE_OLD = os.path.join(OUT, "baseline.json.pre188")  # 未起账 lockdial_map 的旧基线
TARGET = "src/adapter/outbound/ssh.cj"                 # 数据面（mutsumi-outbound）
# 臂数与期望值一律从 facts / baseline 现值派生，**不写死树相关常数**（坑 631）：
# #170 把 ssh.cj 的持锁拨号消除后，写死的 `== 2 / == 3 / ('ssh.cj', 2, 3)` 会让 H/J/K 三臂
# 从"红/绿有据"退化成"数值对不上 ⇒ BAD"，而行号平移臂 I 更是直接空转（ssh.cj 已无站点可平移）。
# 批 187（#106）把最后一处 tunnel.cj 也消掉 ⇒ 树相关锚全部清零：I 臂改为**自种锚再平移**（arms_tree），
# B/D/G 三臂改为**锚从归档基线现取 + 自造带锚基线副本**（见 anchor()，坑 638）。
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


def anchor(f0, b0):
    """B/D/G 三臂要的"基线里已有的站点"（坑 638）。

    锚原先取 `基线 ∩ 现树` 的交集 ⇒ 一批把违规清零之后交集就空了，臂不是变红而是**静默没有落点**
    （上一批靠 tunnel.cj 那处残余站点撑着，批 187 把它修掉等于把尺子的对照物一起拆了）。
    所以交集为空时从**归档基线**里现取最后一条真站点串（仍是实测值，不手写），
    再由调用方造一份"带锚的基线副本"当对照物：这三臂要验的是 judge 对这三类漂移有没有牙，
    不是"这一批的树上恰好留着站点"。归档也没有站点就是台架失效 ⇒ FATAL，不许当绿。
    返回 (token, planted, sites)。"""
    tok = next((k for k in sorted(f0["lockdial_map"]) if k in b0["lockdial_map"]), None)
    if tok:
        return tok, False, []
    arch = sorted(glob.glob(os.path.join(OUT, "baseline.json.pre*")), key=os.path.getmtime, reverse=True)
    for p in arch:
        try:
            d = jload(p)
        except (OSError, ValueError):
            continue
        m = d.get("lockdial_map") or {}
        if m:
            k = max(sorted(m), key=lambda x: m[x])
            rel = k.split(":", 1)[0]
            sites = [s for s in (d.get("lockdial_sites") or []) if s.startswith(rel + ":")]
            return k, True, sites[:1]
    raise SystemExit(f"FATAL 无处可取 lockdial 锚 ⇒ B/D/G 三臂没有落点（基线已清零且归档 {arch} 里也没有站点）"
                     "：先补锚的来源，不许就此记绿")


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

    tok, planted, a_sites = anchor(f0, b0)
    rel, snip = tok.split(":", 1)
    # 交集为空时现造一份"带锚的基线副本"（其余账沿用现基线），B/D/G 三臂都判它；
    # 交集非空时仍用真基线，臂义与上一批逐字一致。
    ab = json.loads(json.dumps(b0))
    ab["lockdial_map"] = {tok: max(1, b0["lockdial_map"].get(tok, 0))}
    ab["lockdial_total"] = sum(ab["lockdial_map"].values())
    ab["lockdial_sites"] = a_sites or [f"{rel}:10->12:{snip}"]
    abp = write("base_anchor", ab) if planted else BASE
    bt = jload(abp)["lockdial_total"]

    up = json.loads(json.dumps(f0))
    up["lockdial_map"][tok] = up["lockdial_map"].get(tok, ab["lockdial_map"][tok]) + 1
    up["lockdial_total"] = sum(up["lockdial_map"].values())
    up["lockdial_sites"].append(f"{rel}:9999->10001:{snip}")
    v, fails, _ = judge(write("grew", up), abp)
    res.append(check("B 同站点次数上升", v == "RED", True,
                     any("S_lockdial 同站点次数上升" in x for x in fails),
                     f"锚{'自种（取归档基线）' if planted else '实测'}："
                     f"{ab['lockdial_map'][tok]}->{up['lockdial_map'][tok]} 同串、"
                     f"total {bt}->{up['lockdial_total']}"))

    nn = json.loads(json.dumps(f0))
    newtok = "src/proxy/proxy.cj:newConn=Dialer.Dial(ctx,\"\",addr)"
    nn["lockdial_total"] += 1
    nn["lockdial_map"][newtok] = 1
    nn["lockdial_sites"].append("src/proxy/proxy.cj:10->12:Dialer.Dial(ctx, \"tcp\", addr)")
    v, fails, _ = judge(write("newsites", nn))
    res.append(check("C 新增持锁拨号站点", v == "RED", True,
                     any("S_lockdial 新增持锁拨号 1 类" in x for x in fails), ""))

    dn = json.loads(json.dumps(f0))
    dn["lockdial_map"].pop(tok, None)
    dn["lockdial_sites"] = [s for s in dn["lockdial_sites"] if not s.startswith(rel + ":")]
    dn["lockdial_total"] = sum(dn["lockdial_map"].values())
    v, fails, notes = judge(write("narrow", dn), abp)
    res.append(check("D 收窄（挂账 #106 已修）", v == "RED", False,
                     any(f"S_lockdial 收窄 {bt} -> {dn['lockdial_total']}" in n and "须重定基线" in n
                         for n in notes) and
                     not any("S_lockdial" in x for x in fails),
                     f"绿 + NOTE 要求重定基线（{bt} -> {dn['lockdial_total']}）"))

    v, fails, _ = judge(FACTS_NOK)
    res.append(check("E facts 缺 lockdial_map", v == "RED", True,
                     any("S_lockdial 无法判定：facts 缺" in x for x in fails), ""))

    if os.path.isfile(BASE_OLD):
        v, fails, _ = judge(FACTS0, BASE_OLD)
        res.append(check("F baseline 未起账", v == "RED", True,
                         any("S_lockdial 无法判定：baseline 未起账" in x for x in fails),
                         "不许拿 None 当零基线放过"))

    gf = json.loads(json.dumps(f0))
    gf["lockdial_map"][tok] = max(1, gf["lockdial_map"].get(tok, 0))
    gf["lockdial_total"] = sum(gf["lockdial_map"].values())
    if tok not in f0["lockdial_map"]:
        gf["lockdial_sites"] = list(gf["lockdial_sites"]) + list(ab["lockdial_sites"])
    mv = json.loads(json.dumps(ab))
    mv["lockdial_map"] = {f"src/other/file.cj:{snip}": ab["lockdial_map"][tok]}
    mv["lockdial_total"] = sum(mv["lockdial_map"].values())
    v, fails, _ = judge(write("wrongfile_facts", gf), write("base_wrongfile", mv))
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
    # 行号平移：在**带站点的那个文件**头插 24 行，站点行号全体 +24，但归一化键不变 ⇒ 哨兵判据不得变样。
    # 批 187 把 #106 消掉后真树站点清零（坑 625 同族：锚从树上取值，树一改臂就空转），
    # 所以没现成站点时自己种一处再平移；此时"平移前后必须同样红、且红集合逐条相同"才是有牙的判据
    # （只要求"不报红"的话，种锚这一步就没被验到）。
    if bf["lockdial_sites"]:
        shift = bf["lockdial_sites"][0].split(":")[0]
        plant = ""
        a_map, a_sites, a_fails, want = (bf["lockdial_map"], bf["lockdial_sites"],
                                         [x for x in fails if "S_lockdial" in x], False)
    else:
        shift = TARGET
        plant = ("func __nc190_plant(m: Mutex) {\n" + REALLOCK + REALCODE +
                 "    m.unlock()\n}\n")
        ptr, ptgt, porig = make_tree("plant", shift)
        rewrite(ptgt, porig, suffix=plant)
        ap = collect(ptr, "plant")
        av, a_fails_all, _ = judge(ap)
        a_fails = [x for x in a_fails_all if "S_lockdial" in x]   # 与非种锚分支同口径（只看哨兵红集合）
        af = jload(ap)
        a_map, a_sites, want = af["lockdial_map"], af["lockdial_sites"], (av == "RED")
        if av != "RED" or af["lockdial_total"] != bf["lockdial_total"] + 1:
            raise SystemExit(f"FATAL 种锚空转：注入持锁拨号后 verdict={av}、"
                             f"lockdial_total={bf['lockdial_total']}->{af['lockdial_total']} "
                             "⇒ 平移臂没有落点，先修哨兵再谈对照")

    tr, tgt, orig = make_tree("shift", shift)
    rewrite(tgt, orig, prefix="// __nc188_shift__ 行号平移探针\n" * 24, suffix=plant)
    p = collect(tr, "shift")
    sf = jload(p)
    v, fails, _ = judge(p)
    s_fails = [x for x in fails if "S_lockdial" in x]
    res.append(check("I 行号平移（键不用行号）", v == "RED", want,
                     sf["lockdial_map"] == a_map and
                     sf["lockdial_sites"] != a_sites and s_fails == a_fails,
                     f"{'种锚后' if plant else '真站点'}平移 {shift}："
                     f"map 逐键相同而 sites 变了 {sf['lockdial_sites'][0][:52]} / "
                     f"S_lockdial 红集合平移前后 {len(a_fails)}->{len(s_fails)} 条"))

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
