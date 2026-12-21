#!/usr/bin/env python3
"""NC190：#106（tunnel.cj matchRules 持锁跨网络拨号处置）的反向对照——六臂。

批 186 把残站从 2 收到 1（ssh.cj），本批把这最后 1 处消掉 ⇒ 基线 lockdial_total 1 -> 0。
"清零"比"收窄"更容易藏假绿：站点账一旦为空，判据只要写成"有站点即红"就退化成恒绿，
而行号平移 / 换锁照样红 / 注释诱饵这三件事在空账上统统无人验。六臂分工：

  A 恒等（树层）    真树端到端 ⇒ 绿，且 lockdial_total == 基线 == 0、sites 为空
                    （先证"现树确实没有持锁拨号"，后面几臂才有意义）
  B 回退（树层）    拿**改前件**（优先快照件 $O/tunnel.cj.pre190，其次 HEAD 里与现树不同形者）覆盖硬链副本 ⇒ 必须红，点名 tunnel.cj 的
                    rematchProxy.DialContext，且**只**红这一条（证的是退回去一定响、且不会顺带多报）
  C 注释诱饵（树层）把改前那段"lock 在前、Dial 在后"的原码分别包进块注释与行注释 ⇒ 不许红，
                    带四条假绿自证（raw 确有命中 / 剥离后 0 条 / lex_removed_ranges 增大 /
                    lockdial_map 与 clean 逐键相同）
  D 换锁照样红（树层）另起一把锁把 Dial 夹在 lock/unlock 中间（"我没用 configMux"这种绕过）⇒
                    三条同时现形：lockdial 新增 1 类 + lock_total 上升 + 单文件 .lock() 上升
                    （守的是"处置只能靠搬出锁，不许靠记账换锁/加锁绕过"）
  E 基线账·正       新基线（0）× 改前采集件（1）⇒ 红（旧账里那条 tunnel.cj 站点不许被新基线吞掉）
  F 基线账·反       旧基线（1）× 现树采集件（0）⇒ 绿 + NOTE「S_lockdial 收窄 1 -> 0 … ⇒ 须重定基线」

三条纪律沿用 NC189：期望红集合先由我方从 judge.py 独立推导再双向核对（坑 611）；诱饵臂一律带
假绿自证（坑 628）；注入只动 cp -al 副本、写前 os.remove 断链（坑 489/620）。
所有期望值一律从 facts / baseline **现值派生**，不写死树相关常数（坑 631）——本批之后树上
已无任何站点，任何写死的站点名/行号都会让臂空转。
"""
import hashlib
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
WORK = sys.argv[3] if len(sys.argv) > 3 else os.path.join(GATE, "work190")
TREE = os.environ.get("TREE", "/home/zen/MiaoMeng/miaomeng")
TARGET = "src/tunnel/tunnel.cj"
FACTS_NEW = os.environ.get("FACTS_NEW", os.path.join(OUT, "facts.191.ld.json"))
FACTS_OLD = os.environ.get("FACTS_OLD", os.path.join(OUT, "facts.189.ld.json"))
BASE_OLD = os.environ.get("BASE_OLD", os.path.join(OUT, "baseline.json.pre190"))
SNAP_PRE = os.environ.get("TUNNEL_OLD", os.path.join(OUT, "tunnel.cj.pre190"))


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
    LT = b0["lockdial_total"]                    # 基线站点类数（本批重定后现值 0）
    cur_path = os.path.join(TREE, TARGET)
    cur = open(cur_path, encoding="utf-8").read()
    # 前提尺换锚（批 192 实测 ⇒ 坑 675）。旧尺写作"现树与 HEAD 逐字节相同 ⇒ FATAL"，其语义前提是
    #   **处置尚未提交**：#106 已在批 187 入树、批 189 又动过一行注释 ⇒ HEAD 现即改后件，旧尺在任何
    #   "提交后复跑"里必红（批 192 的 rebase195 §5 就是被它拦下的，红因在尺不在树）。
    #   本件 :172 早已把改前件固化成快照件，目的就是"提交后复跑"——同一口径当时只落到注入侧，没落到前提侧。
    #   新尺钉**冻结的改后锚**（sha12 + 行数，可 env 覆盖）：处置没入树 ⇒ 不等；反证腿把树临时退回改前态
    #   ⇒ 也不等。比"与 HEAD 不同形"更强（后者只排除同形，不排除第三种形状），且不随提交与否失效。
    head = run(["git", "-C", TREE, "show", f"HEAD:{TARGET}"])
    want_sha = os.environ.get("EXPECT_TL_SHA", "581983240380")
    want_ln = int(os.environ.get("EXPECT_TL_LINES", "1337"))
    got_sha = hashlib.sha256(cur.encode("utf-8")).hexdigest()[:12]
    got_ln = len(cur.splitlines())
    if got_sha != want_sha or got_ln != want_ln:
        raise SystemExit(f"FATAL 现树 {TARGET} sha12={got_sha} 行数={got_ln} ≠ 冻结改后锚 {want_sha}/{want_ln}"
                         "（尺名=sha256 前 12 + splitlines 计数；换形状后须显式覆盖 EXPECT_TL_SHA/EXPECT_TL_LINES，"
                         "不许放宽判据凑绿）⇒ 处置不在树里，或有反证腿正把树临时退回改前形状（坑 435/675）")
    print(f"[GUARD] 现树 {TARGET} sha12={got_sha} 行数={got_ln} == 改后锚（尺=sha256-12+行计数，坑 675 由"
          f"\"与 HEAD 不同形\"换锚；HEAD 侧现形={hashlib.sha256(head.stdout.encode('utf-8')).hexdigest()[:12] if head.returncode == 0 else '取不到'}）")
    # lock_files_data 是 [[rel, n], …] 清单，按整路径取，别拿 endswith 撞同名件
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
                     cf["lockdial_total"] == LT and cf["lockdial_sites"] == [] and
                     LT == 0 and not any("S_lockdial" in x for x in fails),
                     f"lockdial_total={cf['lockdial_total']} 与基线 {LT} 同值且站点为空 ⇒ #106 残账清零"
                     f"（若这里 LT≠0 说明基线还没跟着重定）"))

    # ---- B 回退：拿改前的 tunnel.cj 整件覆盖副本 ----
    # 锚口径（坑 644，批 188 复跑本腿时翻出来的）：原先按"HEAD 与本树不同形 ⇒ HEAD 就是改前件"选锚，
    #   这在处置**尚未提交**时成立；一旦该处置提交进 HEAD（批 187 已入 ea6132c），HEAD:tunnel.cj 就成了
    #   改后件 ⇒ B 臂覆盖后 lockdial_total 0->0（无站点可红）、C 臂取段里的 dial 已不在锁窗内（raw 0 条），
    #   两臂同时红而报出来像"哨兵没牙"。⇒ 候选必须用**同一把锁窗状态机**量过：含真站点才算改前件；
    #   全都不含即 FATAL（坑 638 同规：不许合成假锚记绿，也不许空转着报绿）。
    rl, rd, ru = (re.compile(x) for x in bf["lockdial_pattern"])
    cands = []
    if head.returncode == 0 and head.stdout != cur:
        cands.append((head.stdout, "HEAD 的改前件"))
    if os.path.isfile(SNAP_PRE):
        snap = open(SNAP_PRE, encoding="utf-8").read()
        if snap != cur:
            cands.append((snap, f"快照件 {os.path.basename(SNAP_PRE)}"))
    picked = [(s, n) for (s, n) in cands if lockdial_hits(s.splitlines(keepends=True), rl, rd, ru) >= 1]
    if not picked:
        raise SystemExit("FATAL 候选改前件 [%s] 里按锁窗状态机量不到站点 ⇒ B/C 两臂没有锚可用（不许拿无站点件空转凑绿）"
                         "先确认处置是否真入树、快照是不是改前件（坑 638/644）"
                         % (", ".join(n for _, n in cands) or "无候选：HEAD 与本树同形且缺快照件"))
    old_src, src_note = picked[0]
    if len(picked) > 1:
        print(f"  锚候选 {len(cands)} 件，取首个含站点者 {src_note}（弃用项："
              f"{', '.join(n for s, n in cands if n != src_note)}）")
    if old_src == cur or "configMux.lock()" not in old_src or "rematchProxy.DialContext" not in old_src:
        raise SystemExit(f"FATAL {src_note} 与现树同形或不含'lock 在前 Dial 在后'的形状 ⇒ "
                         f"B 臂（回退即红）是空转，先确认处置是否真入树、快照是否真是改前件")
    if not os.path.isfile(SNAP_PRE):
        with open(SNAP_PRE, "w", encoding="utf-8") as f:   # 顺手固化，供提交后复跑（坑 528：已存在不覆盖）
            f.write(old_src)
    tr, tgt, orig = new_tree("revert")
    with open(tgt, "w", encoding="utf-8") as f:
        f.write(old_src)
    p = collect(tr, "revert")
    rf = jload(p)
    v, fails, notes, raw = judge(p)
    ld = [x for x in fails if "S_lockdial" in x]
    other = [x for x in fails if "S_lockdial" not in x]
    named = bool(ld) and "tunnel.cj" in ld[0] and "DialContext" in ld[0]
    res.append(check(f"B 回退（{src_note} 整件覆盖）", v == "RED",
                     rf["lockdial_total"] == LT + 1 and len(ld) == 1 and
                     "新增持锁拨号 1 类" in ld[0] and named and not other,
                     f"lockdial_total={LT}->{rf['lockdial_total']}，红 1 条点名 "
                     f"{(ld[0][:78] + '…') if ld else '（无 S_lockdial 红行）'}，"
                     f"无多余红行={not other}{'' if not other else ' 多余=' + str(other[:2])}"))

    # ---- C 注释诱饵：改前那段"lock→Dial"原码包进注释 ----
    # 两种包裹形状各来一份（块注释验嵌套/边界，行注释验逐行前缀）；取段而不是整件，
    # 是为了让 raw 口径的命中可数——拿整份文件比，真码自己的命中会把 raw 抬起来（J 臂旧假绿同族）。
    ol = old_src.splitlines(keepends=False)
    try:
        i = next(n for n, l in enumerate(ol) if "configMux.lock()" in l)
        j = next(n for n, l in enumerate(ol) if "rematchProxy.DialContext" in l)
    except StopIteration:
        raise SystemExit(f"FATAL {src_note} 里找不到 lock / rematchProxy.DialContext 锚 ⇒ C 臂没有区段可注（坑 638）")
    if j <= i:
        raise SystemExit(f"FATAL {src_note} 里 lock(行{i+1}) 不在 DialContext(行{j+1}) 之前 ⇒ "
                         f"这不是'持锁拨号'的改前形状，锚取错了（坑 644）")
    region = ol[i:j + 1]
    safe = [l.replace("*/", "* /") for l in region]
    block = "/* NC190 诱饵：#106 处置掉的旧 matchRules 形状，原样留在块注释里\n" + \
            "".join(l + "\n" for l in safe) + "*/\n"
    lines_cmt = "".join("// NC190 诱饵（行注释） " + l + "\n" for l in safe)
    decoy = "\n" + block + lines_cmt
    tr, tgt, orig = new_tree("decoy")
    with open(tgt, "w", encoding="utf-8") as f:
        f.write(orig + decoy)
    p = collect(tr, "decoy")
    df = jload(p)
    v, fails, notes, raw = judge(p)
    rx_lock, rx_dial, rx_unlock = (re.compile(x) for x in df["lockdial_pattern"])
    reg = decoy.splitlines(keepends=True)
    raw_hits = lockdial_hits(reg, rx_lock, rx_dial, rx_unlock)
    stripped = lockdial_hits(strip_cj(decoy)[0].splitlines(), rx_lock, rx_dial, rx_unlock)
    res.append(check("C 注释诱饵（旧形状只写进注释）", v != "RED",
                     df["lockdial_total"] == cf["lockdial_total"] and raw_hits >= 2 and stripped == 0 and
                     df["lex_removed_ranges"] > cf["lex_removed_ranges"] and
                     df["lockdial_map"] == cf["lockdial_map"],
                     f"注入区段 raw 口径 {raw_hits} 条（块+行两种包裹各 ≥1） / 剥离后 {stripped} 条 / "
                     f"全树 {df['lockdial_total']} 条 / removed {cf['lex_removed_ranges']}->{df['lex_removed_ranges']}"))

    # ---- D 换锁照样红：另起一把锁把 Dial 夹进 lock/unlock ----
    inject = ("\nfunc __nc190_dial_under_other_lock(m: Mutex, prx: constant.Proxy, "
              "ctx: context.Context, md: constant.Metadata) {\n"
              "    m.lock()\n"
              "    let _c = prx.DialContext(ctx, md)\n"
              "    m.unlock()\n}\n")
    tr, tgt, orig = new_tree("swaplock")
    with open(tgt, "w", encoding="utf-8") as f:
        f.write(orig + inject)
    p = collect(tr, "swaplock")
    uf = jload(p)
    v, fails, notes, raw = judge(p)
    ld = [x for x in fails if "S_lockdial" in x]
    want_total = rf"^\.\w+\(\) 总数上升 {bf['lock_total']} -> {bf['lock_total'] + 1}$"
    want_file = rf"单文件 \.\w+\(\) 上升（白名单外）：\[\('{re.escape(LK)}', {CL}, {CL + 1}\)\]"
    got_total = [x for x in fails if re.match(want_total, x)]
    got_file = [x for x in fails if re.search(want_file, x)]
    res.append(check("D 换锁照样红（别的锁包住 Dial）", v == "RED",
                     uf["lockdial_total"] == LT + 1 and len(ld) == 1 and
                     uf["lock_total"] == bf["lock_total"] + 1 and
                     len(got_total) == 1 and len(got_file) == 1,
                     f"lockdial_total={LT}->{uf['lockdial_total']} / "
                     f"lock_total={bf['lock_total']}->{uf['lock_total']}，三账同现形："
                     # 不截断：收盘腿要把「单文件 .lock() 上升（白名单外）：[('…', CL, CL+1)]」整条
                     # 串固化进台账复核，[:36] 会把点名截成「[('src/tunnel/t」⇒ 探针必然落空（坑 635）。
                     f"{' | '.join(ld + got_total + got_file)}"))

    # ---- E 基线账·正：新基线（0）× 改前采集件（1）⇒ 红 ----
    if not os.path.isfile(FACTS_OLD):
        raise SystemExit(f"FATAL 缺改前采集件 {FACTS_OLD} ⇒ E 臂（旧账不被新基线吞掉）没有对照物")
    of = jload(FACTS_OLD)
    if of["lockdial_total"] < 1 or not any("tunnel.cj" in s for s in of["lockdial_sites"]):
        raise SystemExit(f"FATAL {os.path.basename(FACTS_OLD)} 里没有 tunnel.cj 的持锁拨号站点"
                         f"（total={of['lockdial_total']}）⇒ 它不是改前件，E 臂会空转")
    v, fails, notes, raw = judge(FACTS_OLD)
    ld = [x for x in fails if "S_lockdial" in x]
    res.append(check("E 新基线 × 改前件", v == "RED",
                     len(ld) == 1 and "新增持锁拨号" in ld[0] and "tunnel.cj" in ld[0],
                     f"改前账 total={of['lockdial_total']} × 基线 {LT} ⇒ 红 {len(ld)} 条："
                     f"{ld[0][:74] if ld else fails[:1]}"))

    # ---- F 基线账·反：旧基线（1）× 现树（0）⇒ 绿 + 收窄 NOTE ----
    if not os.path.isfile(BASE_OLD):
        raise SystemExit(f"FATAL 缺旧基线 {BASE_OLD} ⇒ F 臂（改对了不该判红）没有对照物")
    ob = jload(BASE_OLD)["lockdial_total"]
    v, fails, notes, raw = judge(FACTS_NEW, BASE_OLD)
    # NOTE 原文进日志（不是转述）：close190 §2 的固化串要在 nc190.log 里逐字找得到（坑 611 记账面）。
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
