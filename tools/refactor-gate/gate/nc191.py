#!/usr/bin/env python3
"""NC191：批 188（Step 3-② / tunnel.cj RuntimeSnapshot + 六处 publishSnapshot）的门禁侧反向对照——六臂。

本批只改 `src/tunnel/tunnel.cj` 一件：新增 `RuntimeSnapshot` + `CURRENT: AtomicReference<...>` +
`currentSnapshot()/publishSnapshot()/snapNowLocked()`，并把六处写侧改成
「锁内改 state → 锁内 snapNowLocked → 出锁 publishSnapshot」。热路径读侧一行没改 ⇒
基线账应保持：lock_total 不变、lockdial_total=0、ipc_total=0、files/packages/pkg_edges 不变。

沿用 nc190.py 的机制（`cp -al` 副本 + 写前 `os.remove` 断链 + `gate.py --root 副本` 现采 +
`judge.py` 判 + 注释诱饵用 strip_cj 剥离）。六臂分工（逐臂写清证的是哪种假绿）：

  A 恒等（树层）    现树端到端采一遍 facts ⇒ judge g1,g2,g3 GREEN；且 files/packages/pkg_edges/
                    lock_total/ipc_total/lockdial_total/lockdial_sites/单文件 .lock()/baseline 键数
                    全部 == records/baseline.json 现值。证「改完树账没漂」，后面几臂才有意义。
                    facts 一律从**真树**现采：cp -al 副本只用于「写前断链」自证（写回的副本必须与在库件
                    逐字节相同）。副本树根旁边没有 sibling `verify/`，gate.py:375 会把
                    fqn_vector_verify_coverage 落成 {"_error":…} ⇒ g3 只剩 WARN，拿副本判"端到端"
                    就是空尺记绿（坑 536）。
  B 射程臂（树层，本批特有）  批 188 往**锁内**新加了一段代码（snapNowLocked 就写在 configMux.lock()
                    与 unlock() 之间）。必须验：在这段新代码里注入一处「持锁跨网络拨号」（形状被
                    gate.py:311 的 RE_DIAL=`\\bDial[A-Za-z_]*\\s*\\(` 认出）⇒ S_lockdial 必须 0→1，
                    点名 src/tunnel/tunnel.cj 与该函数名（UpdateRules）；且注入不得新增任何锁
                    （lock_total 与单文件 .lock() 不许上升）。证的是「哨兵看不见本批新增的锁内块」这一
                    具体假绿：基线已归零 ⇒ 判据只要写成「有站点即红」就退化成恒绿（坑 638）。
  C 注释诱饵（树层） 把 B 注入的那段「lock→Dial→unlock」原码分别包进块注释 /* */ 与行注释 // ⇒ **不许红**，
                    并带四条假绿自证（raw 口径确有命中 / 词法剥离后 0 命中 / lex_removed_ranges 比干净树大 /
                    lockdial_map 与 clean 采集逐键相同）。证「看 raw 会被注释满足、剥离器失效」这类假绿（坑 628）。
  D 换锁绕过（树层） 把一处写侧（UpdateRules）的发布点搬到**另起一把新建 Mutex**（副本真改：tunnelState
                    加字段 + 在 configMux.lock()/unlock() 之间多一对新锁 lock()/unlock()）⇒ 三条同时现形：
                    lock_total 上升、tunnel.cj 单文件 .lock() 上升、judge 的 lock_total / 单文件锁判据判红。
                    证「发布点搬迁不许靠换锁/加锁绕过账」。**这一臂只验账，副本不编译**。
  E 越界边（图例）   给 tunnel.cj 顶部注入一条越界 import（**当前不在 boundary_violations 里的 ctl 侧边**，
                    由 facts 的 pkg_module/ctl_side/boundary 现推，不写死边名，坑 631）⇒ judge G1 必须红且
                    点名该新边；撤掉注入后必须回到 GREEN。证 G1 boundary 图对「新增越界边」有牙。
  F lines 归因（账层） 在副本上给 tunnel.cj 加 7 行（注释）⇒ gate.py 的 lines 读数必须恰好漂 +7，files 不许变；
                    且 judge g1 仍 GREEN。**机制归属**：judge.py:51 BASELINE_EXEMPT 只免 lex_stripped_files /
                    lex_removed_ranges，而 judge.py 的 LEG_KEYS.g1（:11-25）**不含 lines** ⇒ lines 的放行在
                    gate/close191.sh 的 ATTR={"lines"}（:205），本臂不能把 lines 的账记到 judge 头上。

三条纪律沿用 NC189/NC190：期望红集合先由我方从 judge.py/gate.py 现码独立推导再双向核对（坑 611）；
诱饵臂一律带假绿自证（坑 628）；注入只动 cp -al 副本、写前 os.remove 断链（坑 489/620）；
一切树相关常数从 records/baseline.json 现值派生、不写死（坑 631）——唯一允许写死的是函数名 UpdateRules。
"""
import json
import os
import re
import shutil
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lex_strip import strip_cj  # noqa: E402
import copycheck  # noqa: E402  副本完整性对撞（坑 693/#211）：尺只有 copycheck.py 一处（坑 640）

GATE = os.path.dirname(os.path.abspath(__file__))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(GATE, "out")
BASE = sys.argv[2] if len(sys.argv) > 2 else os.path.join(OUT, "baseline.json")
WORK = sys.argv[3] if len(sys.argv) > 3 else os.path.join(GATE, "work191")
TREE = os.environ.get("TREE", "/home/zen/MiaoMeng/miaomeng")
TARGET = "src/tunnel/tunnel.cj"
FUNC = "UpdateRules"          # 票面建议的写侧函数（允许写死函数名，禁止写死行号/树常数）
NPUB = 6                      # 本批设计不变量：六处「出锁发布」；与 step191 ①/close191 §1 同口径


def jload(p):
    with open(p, encoding="utf-8") as f:
        return json.load(f)


def run(cmd):
    return subprocess.run(cmd, capture_output=True, text=True)


def judge(facts_path, baseline=BASE, legs="g1"):
    p = run([sys.executable, os.path.join(GATE, "judge.py"), "--facts", facts_path,
             "--baseline", baseline, "--legs", legs])
    fails = [l.strip()[2:] for l in p.stdout.splitlines() if l.strip().startswith("- ")]
    notes = [l.strip()[2:] for l in p.stdout.splitlines() if l.strip().startswith(". ")]
    # 三态判据必须由 VERDICT 行本身给出：上一版（沿 nc190 的形状）把"returncode 非 0/1"之外的
    # 一切非 RED 都算 GREEN，于是 judge.py 抛异常（rc=1）、或压根没打到 VERDICT 行，都会读成绿 ⇒ 假绿。
    return ("RED" if "VERDICT: RED" in p.stdout else
            ("GREEN" if "VERDICT: GREEN" in p.stdout else "BAD")), fails, notes, p.stdout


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
    """行级状态机，顺序与 gate.py:321-333 一致（先判「持锁中拨号」，再更新持锁位）。"""
    held, hits = False, 0
    for line in lines:
        if held and rx_dial.search(line):
            hits += 1
        if rx_lock.search(line):
            held = True
        elif rx_unlock.search(line):
            held = False
    return hits


def file_lock(facts, rel, dflt=0):
    for k, n in facts.get("lock_files_data", []):
        if k == rel:
            return n
    return dflt


def find_func_lock_unlock(lines, funcname):
    """返回 (lock_i, unlock_i)：funcname 函数体内第一对 configMux.lock()/unlock() 的行下标。"""
    fi = next((i for i, l in enumerate(lines) if f"func {funcname}(" in l), None)
    if fi is None:
        raise SystemExit(f"FATAL 找不到函数 {funcname} ⇒ B/D 两臂没有落点")
    lock_i = next((i for i in range(fi, len(lines)) if "configMux.lock()" in lines[i]), None)
    if lock_i is None:
        raise SystemExit(f"FATAL {funcname} 内找不到 configMux.lock() ⇒ B/D 落点缺失")
    unlock_i = next((i for i in range(lock_i + 1, len(lines)) if "configMux.unlock()" in lines[i]), None)
    if unlock_i is None:
        raise SystemExit(f"FATAL {funcname} 内找不到 configMux.unlock() ⇒ B/D 落点缺失")
    return lock_i, unlock_i


def pick_violation_edge(cfacts, cur_imports):
    """从 facts 的 pkg_module/ctl_side/boundary 现推一条「数据面 tunnel -> ctl 侧」的空缺边。
    优先 module=='mortis-ctl'（避免撞 schema_import_from_data 那条判据，让 E 臂只红 boundary 一条）。"""
    pm = cfacts["pkg_module"]
    ctl = set(cfacts["ctl_side"])
    bv = set(cfacts["boundary_violations"])
    if pm.get("mihomo.tunnel") in ctl:
        raise SystemExit("FATAL tunnel 本身被判为 ctl 侧 ⇒ E 臂方向反了")
    cands = [p for p in pm if pm[p] in ctl and p != "mihomo.tunnel"
             and f"mihomo.tunnel -> {p}" not in bv]
    # 优先 mortis-ctl（非 schema），避免 schema_import_sites_from_data +1 引入第二条红
    cands.sort(key=lambda p: (pm[p] != "mortis-ctl", p))
    for p in cands:
        if any(i == p for i in cur_imports):
            continue
        return p, f"mihomo.tunnel -> {p}"
    raise SystemExit("FATAL 找不到可注入的越界边（tunnel 已 import 全部 ctl 侧包或都已在账）⇒ E 臂空转")


def main():
    b0 = jload(BASE)
    cur = open(os.path.join(TREE, TARGET), encoding="utf-8").read()
    # 现树须含本批处置（RuntimeSnapshot/snapNowLocked/publishSnapshot），否则要么没入树、要么有反证腿
    # 正把树临时退回改前形状（那期间采到的账是别人的对照态 ⇒ 全臂假绿）。
    for tok in ("class RuntimeSnapshot", "snapNowLocked", "publishSnapshot"):
        if tok not in cur:
            raise SystemExit(f"FATAL 现树 {TARGET} 缺 `{tok}` ⇒ 处置不在树里，或有反证腿正把树临时退回"
                             f"改前形状（坑 435：等它跑完再跑本件）")
    # 光看 token 在不在挡不住反证腿：teeth190a 的 del_publish 是把某一行改写成
    # `// TEETH190A     publishSnapshot(snap)`——字面 `publishSnapshot(snap)` 还在（六处 ⇒ 仍 6 次），
    # 只是那一行前面多了 `//` ⇒ 必须按"行级裸调用"数，实得 5 就说明有反证腿在飞（坑 435/563）。
    npub = len(re.findall(r"(?m)^\s*publishSnapshot\(snap\)\s*$", cur))
    if npub != NPUB:
        raise SystemExit(f"FATAL 现树行级 publishSnapshot(snap) 命中 {npub} ≠ {NPUB}（本批设计不变量，"
                         f"与 step191 ①/close191 §1 的 nPub 同口径）⇒ 六处发布点没入全，"
                         f"或反证腿正把某一处注掉；现在跑六臂采到的是对照态账")
    LK = file_lock(b0, TARGET)                      # tunnel.cj 基线 .lock() 数（本批应 25）
    if LK == 0:
        raise SystemExit(f"FATAL baseline lock_files_data 里没有 {TARGET} 的锁数 ⇒ A/D 臂没有基线（坑 631）")
    res = []

    # ---- A 恒等（真树端到端）----
    tr, tgt, orig = new_tree("clean")
    with open(tgt, "w", encoding="utf-8") as f:
        f.write(orig)
    if open(tgt, "rb").read() != open(os.path.join(TREE, TARGET), "rb").read():
        raise SystemExit("FATAL clean 副本与在库件不是逐字节相同 ⇒ 读窗口里树被改（反证腿在飞），"
                         "或 os.remove 没断链、写穿了在库 src/（坑 541/620）")
    # A 必须判**真树**而不是 cp -al 副本：gate.py:375 按 `dirname(root)/verify/src` 找回归面，
    # 副本树根旁边没有 verify/ ⇒ fqn_vector_verify_coverage 落成 {"_error": …} ⇒ g3 只剩 WARN，
    # "端到端"就退化成拿没落点的尺子记绿（坑 536）。副本只用来做上面的断链自证。
    p = collect(TREE, "clean")
    cf = jload(p)
    v, fails, notes, raw = judge(p, legs="g1,g2,g3")
    okA = (
        check("A 恒等（真树端到端，g1/g2/g3）", v == "GREEN",
              cf["files"] == b0["files"] and cf["packages"] == b0["packages"] and
              cf["pkg_edges"] == b0["pkg_edges"] and cf["lock_total"] == b0["lock_total"] and
              cf["ipc_total"] == b0["ipc_total"] and
              cf["lockdial_total"] == b0["lockdial_total"] and cf["lockdial_sites"] == [] and
              file_lock(cf, TARGET) == LK and len(b0) == 50 and not any(
                  "S_lockdial" in x or "新增数据面->控制面" in x for x in fails),
              f"files={cf['files']}/{b0['files']} pkgs={cf['packages']}/{b0['packages']} "
              f"edges={cf['pkg_edges']}/{b0['pkg_edges']} lock={cf['lock_total']}/{b0['lock_total']} "
              f"ipc={cf['ipc_total']} lockdial={cf['lockdial_total']} tunnel.lock={file_lock(cf,TARGET)}/{LK} "
              f"baseline键={len(b0)}"))
    res.append(okA)

    # ---- B 射程臂：锁内新代码里注入一处持锁跨网络拨号 ----
    lines = orig.splitlines()
    lock_i, _u = find_func_lock_unlock(lines, FUNC)
    indent = re.match(r"\s*", lines[lock_i]).group()
    # 变量名里带函数名 ⇒ gate.py 归一化 key（取 dial 行片段）里能点到该函数；行本身被 RE_DIAL 认出。
    dial_line = indent + f"let __nc191_Dial_{FUNC} = nc191Probe.DialContext(ctx, md)"
    lb = list(lines)
    lb.insert(lock_i + 1, dial_line)
    tr, tgt, _o = new_tree("range")
    with open(tgt, "w", encoding="utf-8") as f:
        f.write("\n".join(lb) + "\n")
    p = collect(tr, "range")
    rf = jload(p)
    v, fails, notes, raw = judge(p)
    ld = [x for x in fails if "S_lockdial" in x]
    other = [x for x in fails if "S_lockdial" not in x]
    named = bool(ld) and "tunnel.cj" in ld[0] and "DialContext" in ld[0] and FUNC in ld[0]
    res.append(check("B 射程臂（锁内注入持锁拨号，本批特有）", v == "RED",
                     rf["lockdial_total"] == b0["lockdial_total"] + 1 and len(ld) == 1 and
                     "新增持锁拨号 1 类" in ld[0] and named and not other and
                     rf["lock_total"] == b0["lock_total"] and file_lock(rf, TARGET) == LK,
                     f"lockdial {b0['lockdial_total']}->{rf['lockdial_total']}，红1条点名 "
                     f"{ld[0][:90] if ld else '（无 S_lockdial 红行）'}；注入未加锁 "
                     f"lock_total={rf['lock_total']}/{b0['lock_total']} tunnel.lock={file_lock(rf,TARGET)}/{LK} "
                     f"无多余红={not other}{'' if not other else ' 多余=' + str(other[:2])}"))

    # ---- C 注释诱饵：把 B 那段「lock→Dial→unlock」原码包进块注释与行注释 ----
    region = [
        indent + "configMux.lock()",
        indent + "let snap = snapNowLocked(state)",
        indent + "let _decoy = nc191Probe.DialContext(ctx, md)",
        indent + "configMux.unlock()",
    ]
    safe = [l.replace("*/", "* /") for l in region]
    block = ("/* NC191 诱饵：批 188 锁内新增的 snapNowLocked 段，原样留在块注释里\n" +
             "".join(l + "\n" for l in safe) + "*/\n")
    lines_cmt = "".join("// NC191 诱饵（行注释） " + l + "\n" for l in safe)
    decoy = "\n" + block + lines_cmt
    tr, tgt, _o = new_tree("decoy")
    with open(tgt, "w", encoding="utf-8") as f:
        f.write(orig + decoy)
    p = collect(tr, "decoy")
    df = jload(p)
    v, fails, notes, raw = judge(p)
    rx_lock, rx_dial, rx_unlock = (re.compile(x) for x in df["lockdial_pattern"])
    reg = decoy.splitlines(keepends=True)
    raw_hits = lockdial_hits(reg, rx_lock, rx_dial, rx_unlock)
    stripped = lockdial_hits(strip_cj(decoy)[0].splitlines(), rx_lock, rx_dial, rx_unlock)
    res.append(check("C 注释诱饵（旧形状只写进注释）", v == "GREEN",
                     df["lockdial_total"] == cf["lockdial_total"] and raw_hits >= 2 and stripped == 0 and
                     df["lex_removed_ranges"] > cf["lex_removed_ranges"] and
                     df["lockdial_map"] == cf["lockdial_map"],
                     f"注入区段 raw 口径 {raw_hits} 条（块+行两种包裹各 ≥1）/ 剥离后 {stripped} 条 / "
                     f"全树 {df['lockdial_total']} 条 / removed {cf['lex_removed_ranges']}->"
                     f"{df['lex_removed_ranges']} / map 与 clean 逐键相同="
                     f"{df['lockdial_map'] == cf['lockdial_map']}"))

    # ---- D 换锁绕过：发布点搬到另起一把新 Mutex（多一对 lock/unlock）----
    ld2 = list(lines)
    # tunnelState 里加字段（ticket §2 D：注意 tunnelState 里加字段）
    ci = next((i for i, l in enumerate(ld2) if "class tunnelState" in l), None)
    if ci is None:
        raise SystemExit("FATAL 找不到 class tunnelState ⇒ D 臂加字段没有落点")
    cind = re.match(r"\s*", ld2[ci]).group()
    ld2.insert(ci + 1, cind + "var __nc191_Mux: Mutex = Mutex()")
    # 重新定位 UpdateRules 的 lock/unlock（插字段后下移 1 行）
    lock_i2, unlock_i2 = find_func_lock_unlock(ld2, FUNC)
    ind2 = re.match(r"\s*", ld2[lock_i2]).group()
    ld2.insert(unlock_i2, ind2 + "__nc191_Mux.unlock()")     # 先插高下标
    ld2.insert(lock_i2 + 1, ind2 + "__nc191_Mux.lock()")     # 再插低下标（插在 configMux.lock() 之后）
    tr, tgt, _o = new_tree("swaplock")
    with open(tgt, "w", encoding="utf-8") as f:
        f.write("\n".join(ld2) + "\n")
    p = collect(tr, "swaplock")
    uf = jload(p)
    v, fails, notes, raw = judge(p)
    got_total = [x for x in fails if re.search(r"\.lock\(\) 总数上升 %d -> %d"
                                               % (b0["lock_total"], b0["lock_total"] + 1), x)]
    got_file = [x for x in fails if "单文件 .lock() 上升（白名单外）" in x and
                f"'{TARGET}', {LK}, {LK + 1}" in x]
    res.append(check("D 换锁绕过（发布点搬到新 Mutex）", v == "RED",
                     uf["lock_total"] == b0["lock_total"] + 1 and
                     file_lock(uf, TARGET) == LK + 1 and len(got_total) == 1 and len(got_file) == 1,
                     f"lock_total={b0['lock_total']}->{uf['lock_total']} tunnel.lock={LK}->"
                     f"{file_lock(uf,TARGET)} 三账同现形：{' | '.join(got_total + got_file)}"))

    # ---- E 越界边（图例）：注入一条 ctl 侧 import ⇒ G1 红点名新边；撤注入回绿 ----
    cur_imports = re.findall(r"^\s*import\s+((?:[\w_]+\.)*[\w_]+)", cur, re.M)
    vpkg, vedge = pick_violation_edge(cf, cur_imports)
    el = list(lines)
    pi = next(i for i, l in enumerate(el) if re.match(r"^\s*package\s+", l))
    el.insert(pi + 1, f"import {vpkg}  // __nc191_edge")
    tr, tgt, _o = new_tree("edge")
    with open(tgt, "w", encoding="utf-8") as f:
        f.write("\n".join(el) + "\n")
    p = collect(tr, "edge")
    ef = jload(p)
    v, fails, notes, raw = judge(p)
    vclean, _fc, _nc, _rc = judge(os.path.join(WORK, "facts.clean.json"))
    res.append(check("E 越界边（注入 ctl import，G1 点名新边）", v == "RED" and vclean == "GREEN",
                     any("新增数据面->控制面跨层边" in x for x in fails) and
                     any(vedge in x for x in fails) and vclean == "GREEN",
                     f"注入 import {vpkg} ⇒ G1 红点名 [{vedge}]；撤注入(clean) verdict={vclean}；"
                     f"红行={[x for x in fails if '跨层边' in x][:1]}"))

    # ---- F lines 归因（账层）：副本 +7 行 ⇒ gate.py lines 漂 +7、files 不变，judge 仍 GREEN ----
    fl = list(lines)
    fl.extend(["// nc191 lines probe %d" % k for k in range(7)])
    tr, tgt, _o = new_tree("lines")
    with open(tgt, "w", encoding="utf-8") as f:
        f.write("\n".join(fl) + "\n")
    p = collect(tr, "lines")
    lf = jload(p)
    v, fails, notes, raw = judge(p)
    res.append(check("F lines 归因（副本 +7 行）", True,
                     lf["lines"] == b0["lines"] + 7 and lf["files"] == b0["files"] and v == "GREEN",
                     f"lines {b0['lines']}->{lf['lines']}（Δ={lf['lines'] - b0['lines']}，应 +7）、"
                     f"files {lf['files']}/{b0['files']}、judge g1 verdict={v}"
                     f"（lines 不在 LEG_KEYS.g1 ⇒ 本臂靠 gate.py 读数，放行在 close191.sh ATTR={{'lines'}}）"))

    n = len(res)
    print(f"\n臂数 {n} 通过 {sum(res)} 失败 {n - sum(res)}  ⇒ 恒等式 pass+fail=={n}: "
          f"{sum(res) + (n - sum(res)) == n}")
    print(f"台架/产物留在 {WORK}（硬链接副本不占额外空间，删除只断链接不动真树）")
    return 0 if all(res) else 1


if __name__ == "__main__":
    sys.exit(main())
