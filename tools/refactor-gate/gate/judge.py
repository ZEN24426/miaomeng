#!/usr/bin/env python3
"""门禁判定器：把 facts JSON 与 baseline JSON 对比，逐腿给 PASS/FAIL/WARN。

legs: g1 | g2 | g3 | all
退出码：0 全绿（WARN 允许），1 有 FAIL，2 用法/文件错。
"""
import json
import os
import sys

LEG_KEYS = {
    "g1": ["boundary_violations", "lock_total", "lock_files_data", "hot_locks",
           "array_index_writes_data", "schema_import_sites_from_data",
           "unmapped_packages", "mutex_total",
           # §3.3：带锁容器的调用点（比 lock_total 更贴近"热路径还有没有锁"）
           "xsync_call_sites", "xsync_calls_map", "xsync_call_total",
           "xsync_call_by_file", "xsync_lib",
           # R2 棘轮（红线②）：控制面反向深入数据面的边权
           "module_edges", "ctl_side",
           # R3 零基线（红线③）：数据面内部跨进程 IPC，采集须先过 strip_cj
           "ipc_total", "ipc_sites", "ipc_by_file", "ipc_pattern",
           "lex_stripped_files", "lex_removed_ranges",
           # #165 棘轮（守挂账 #106）：数据面"持锁跨网络拨号"站点
           "lockdial_sites", "lockdial_total", "lockdial_map", "lockdial_by_file",
           "lockdial_pattern"],
    "g2": ["adapter_type_members", "adapter_type_implemented", "adapter_type_unimplemented",
           "outbound_case_strings", "outbound_case_unknown", "eq_ops", "eq_ops_tostring",
           "factory_cases"],
    "g3": ["visible_names", "fqn_reflection_sites", "fqn_vector_verify_coverage"],
}

# S1 哨兵：Step 4 改名前必须补齐覆盖的 FQN 向量（当前缺口先记 WARN，改名子批转 FAIL）
S1_REQUIRED = ["JsonNull", "RawJson", "OptVal", "OrderedMap", "netip.Prefix"]
S1_STEP4_GAP = set()

# R2（红线②）：`mortis-ctl` 反向伸进数据面的包边只许减不许增。它和 boundary_violations 方向互补——
# 后者管"数据面不许 import 控制面"，这条管"控制面别把触手伸得更深/换个门继续伸"（票 19 采纳）。
CTL_MODULE = "mortis-ctl"

# ---- #169：把 LEG_KEYS 从"注释式清单"接成存在性断言 ----
# 接之前 LEG_KEYS 没有任何读者：新哨兵登记了键、采集器漏产（或拿旧 facts 件跑新判据），
# 后果分两种且都坏——`facts["x"]` 直接 KeyError 崩在腿中途（这条腿等于没判，却已经打了
# 半截绿字），或走 `.get(...)` 静默放过（"凭空少一条判据"，与 #162 修的 allowlist 缺失同形）。
# 两侧口径不同是有意的：
#   · **facts 侧缺键 ⇒ 该腿直接判红并跳过其余判据**（采不到就是门禁失效，不许拿"没数"当"没违规"）；
#   · **baseline 侧缺键 ⇒ 只出 NOTE**（零基线起账是有意机制：`ipc_total` 第一次比对时基线本就没
#     这列，判红会逼人先改基线而不是先改代码；R3 / S_lockdial 各自还有更严的分支管自己的账）。
LEG_NAME = {"g1": "G1-boundary", "g2": "G2-shape", "g3": "G3-contract"}

# 采集面自证键：只进 facts（judge 拿它跟 facts 内部的 files 比），不进基线，故豁免 baseline 侧出账。
BASELINE_EXEMPT = {"g1": {"lex_stripped_files", "lex_removed_ranges"}}

# 三条哨兵早就有"缺键即红"的话术，teeth163/164/165 的注入臂按这些子串核对 ⇒ 逐字保留，
# 换成通用话术会让那些臂从"红且可解释"退化成"红但说不清"（甚至被判 BAD）。
MISSING_MSG = {
    "ctl_side": "R2 无法判定：facts 缺 ctl_side（旧采集件）⇒ 用新 gate.py 重采 facts",
    "ipc_total": "R3 无法判定：facts 缺 ipc_total（旧采集件）⇒ 用带 lex_strip 的 gate.py 重采",
    "lockdial_map": "S_lockdial 无法判定：facts 缺 lockdial_map（旧采集件）⇒ 用带 strip_cj 的 gate.py 重采",
}


def missing_msg(leg, key):
    return MISSING_MSG.get(key, f"{LEG_NAME[leg]} 存在性断言失败：facts 缺键 {key}"
                              f"（已登记在 LEG_KEYS.{leg}）⇒ 这条判据在空转，用当前 gate.py 重采")


def leg_key_gap(facts, base, leg):
    """返回 (facts 缺的键, baseline 缺的键)，保持 LEG_KEYS 里的登记顺序（红行可复排）。"""
    keys = LEG_KEYS[leg]
    return ([k for k in keys if k not in facts],
            [k for k in keys if k not in base and k not in BASELINE_EXEMPT.get(leg, set())])


def ctl_reach_delta(facts_me, base_me, ctl_side):
    """返回 (fails, notes)：pkg_edges 上升 或 出现新包对 = 红；收窄只出 NOTE（不自动改基线）。"""
    fails, notes = [], []
    ctl_side = set(ctl_side)
    for key, rec in sorted(facts_me.items()):
        a, _sep, b = key.partition("->")
        if a != CTL_MODULE or b in ctl_side:
            continue
        brec = base_me.get(key) or {}
        cur_pairs, base_pairs = set(rec.get("pairs", [])), set(brec.get("pairs", []))
        new_pairs = sorted(cur_pairs - base_pairs)
        gone_pairs = sorted(base_pairs - cur_pairs)
        cur_n, base_n = rec.get("pkg_edges", 0), brec.get("pkg_edges", 0)
        if new_pairs:
            fails.append(f"R2 ctl 越权新增包对 {len(new_pairs)}（{key} {base_n}->{cur_n} 边）："
                         f"{new_pairs[:6]}")
        if cur_n > base_n:
            fails.append(f"R2 ctl 边权上升 {key}：{base_n} -> {cur_n}（红线②只许减）")
        if gone_pairs or cur_n < base_n:
            notes.append(f"R2 {key} 收窄：边 {base_n}->{cur_n}，消除包对 {len(gone_pairs)} "
                         f"{gone_pairs[:4]} ⇒ 须重定基线，否则这条棘轮会一直报旧账")
    for key, brec in sorted(base_me.items()):
        a, _sep, b = key.partition("->")
        if a != CTL_MODULE or b in ctl_side or key in facts_me:
            continue
        notes.append(f"R2 {key} 整组消除（{brec.get('pkg_edges')} 边 / "
                     f"{len(brec.get('pairs', []))} 对）⇒ 须重定基线")
    return fails, notes


def load(p):
    with open(p, encoding="utf-8") as f:
        return json.load(f)


def name_value(site):
    """visible_names 的站点串形如 file:line:code —— 只比对包名/字面量所在行内容。"""
    if not site:
        return None
    parts = site.split(":", 2)
    return (parts[0], parts[2].strip() if len(parts) > 2 else "")


def lock_allowlist_path():
    return os.path.join(os.path.dirname(os.path.abspath(__file__)), "lock_allowlist.txt")


def load_lock_allowlist():
    """豁免清单缺失即抛错：静默当空集会让"凭空更红"无处可查。"""
    p = lock_allowlist_path()
    if not os.path.isfile(p):
        raise FileNotFoundError(f"lock_allowlist 缺失：{p}")
    allow = set()
    with open(p, encoding="utf-8") as f:
        for line in f:
            line = line.split("#")[0].strip()
            if line:
                allow.add(line)
    return p, allow


def judge(facts, base, legs, phase="step1"):
    results = []
    allow_path, lock_allow = load_lock_allowlist()

    if "g1" in legs:
        fails, notes = [], []
        if facts["unmapped_packages"]:
            fails.append(f"存在未归属包：{facts['unmapped_packages']}")
        new_v = sorted(set(facts["boundary_violations"]) - set(base["boundary_violations"]))
        gone_v = sorted(set(base["boundary_violations"]) - set(facts["boundary_violations"]))
        if new_v:
            fails.append(f"新增数据面->控制面跨层边 {len(new_v)} 条：{new_v[:6]}")
        if gone_v:
            notes.append(f"已消除跨层边 {len(gone_v)} 条")
        if facts["lock_total"] > base["lock_total"]:
            fails.append(f".lock() 总数上升 {base['lock_total']} -> {facts['lock_total']}")
        else:
            notes.append(f".lock() {base['lock_total']} -> {facts['lock_total']}")
        bfiles = dict(base["lock_files_data"])
        grew = [(f, bfiles.get(f, 0), n) for f, n in facts["lock_files_data"]
                if f not in lock_allow and n > bfiles.get(f, 0)]
        if grew:
            fails.append(f"单文件 .lock() 上升（白名单外）：{grew[:6]}")
        for h, n in facts["hot_locks"].items():
            b = base["hot_locks"].get(h, 0)
            if n > b:
                fails.append(f"热点文件 {h} .lock() {b} -> {n}")
        # §3.3 零锁遥测的真实指标：调用点，而不是库里的 .lock() 数量
        bm = base.get("xsync_calls_map")
        if bm is not None:                       # 旧基线没这列时不判（否则第一次比就是假红）
            cm = facts.get("xsync_calls_map", {})
            nx = sorted([f"{k}+{cm[k]-bm.get(k,0)}" for k in cm if cm[k] > bm.get(k, 0)])
            rx = sorted([f"{k}-{bm[k]-cm.get(k,0)}" for k in bm if bm[k] > cm.get(k, 0)])
            if nx:
                fails.append(f"数据面新增带锁容器(xsync)调用点 {len(nx)} 类：{nx[:6]}")
            if rx:
                notes.append(f"已消除带锁容器调用点 {len(rx)} 类：{rx[:6]}")
            if facts["xsync_call_total"] > base.get("xsync_call_total", 10**9):
                fails.append(f"带锁容器调用点上升 {base.get('xsync_call_total')} -> "
                             f"{facts['xsync_call_total']}")
            lb, lc = base.get("xsync_lib", {}), facts.get("xsync_lib", {})
            if lb.get("locks", 0) > lc.get("locks", 0):
                # 库内锁变少有两种可能：真换成无锁结构（好事）或绕过/删库（假达标）
                if facts["xsync_call_total"] >= base.get("xsync_call_total", 0):
                    fails.append(f"xsync 库内 .lock() {lb['locks']} -> {lc['locks']} 但调用点未减"
                                 f"（{facts['xsync_call_total']}）⇒ 疑似删库/绕过而非清热点")
                else:
                    notes.append(f"xsync 库内 .lock() {lb['locks']} -> {lc['locks']}（调用点同步下降，认可）")
            if phase != "step1" and any("statistic.cj" in k and k.endswith(".Range")
                                        for k in facts.get("xsync_calls_map", {})):
                fails.append(f"§3.3 未落地（{phase}）：statistic 的 MakeSnapshot 仍走 connections.Range "
                             f"逐分片持锁复制（map.cj:170 每次锁 16 片 + O(N) 建表）")
            elif phase != "step1" and facts["xsync_call_total"] >= base.get("xsync_call_total", 0):
                notes.append(f"[NOTE] §3.3 调用点未下降（{base.get('xsync_call_total')} -> "
                             f"{facts['xsync_call_total']}），Step 4 前须给出无锁快照")
        if facts["array_index_writes_data"] > base["array_index_writes_data"]:
            fails.append(f"数据面下标就地写上升 {base['array_index_writes_data']} -> "
                         f"{facts['array_index_writes_data']}（Array 共享存储，须走快照）")
        if facts["schema_import_sites_from_data"] > base["schema_import_sites_from_data"]:
            fails.append(f"数据面 import json/structure/yaml 上升 "
                         f"{base['schema_import_sites_from_data']} -> "
                         f"{facts['schema_import_sites_from_data']}")
        # R2（红线②）：控制面反向边权棘轮。"缺 ctl_side 的旧 facts 件不许静默跳过"这条已由
        # precheck 的存在性断言兜住（#169，话术在 MISSING_MSG 里逐字保留），这里只算真有数的账。
        r2f, r2n = ctl_reach_delta(facts["module_edges"], base.get("module_edges", {}),
                                   facts["ctl_side"])
        fails.extend(r2f)
        notes.extend(r2n)
        # R3（红线③：数据面内部禁跨进程 IPC）零基线哨兵。采集一律在 strip_cj 之后（#161），
        # 所以这里除了"新增即红"还要盯**剥离器本身有没有生效**——它失效时 ipc_total 会掉回
        # raw 口径（真树 16 行假红）或伪 0（诱饵被当代码但计数恰好没涨），两种都不许当绿。
        bn = base.get("ipc_total")
        if bn is None:
            notes.append("R3 基线未含 ipc_total ⇒ 按零基线起账（下次重定基线把实测值写进 baseline）")
            bn = 0
        if facts["ipc_total"] > bn:
            new = sorted(set(facts["ipc_sites"]) - set(base.get("ipc_sites", [])))
            fails.append(f"R3 数据面新增跨进程 IPC 原语 {facts['ipc_total'] - bn} 处"
                         f"（{bn} -> {facts['ipc_total']}）：{new[:6]}")
        elif facts["ipc_total"] < bn:
            notes.append(f"R3 数据面 IPC {bn} -> {facts['ipc_total']} ⇒ 须重定基线")
        if facts["lex_stripped_files"] != facts["files"]:
            fails.append(f"R3 采集面异常：stripped_files={facts['lex_stripped_files']} "
                         f"!= files={facts['files']} ⇒ 剥离未覆盖全部 .cj")
        if not facts["lex_removed_ranges"]:
            fails.append("R3 采集面异常：lex_removed_ranges=0 ⇒ strip_cj 疑退化成恒等"
                         "（真树实测 481 件 / 21006 段注释串被剥离，见 records/IPC188-164.md §二）")
        # S_lockdial（#165，守挂账 #106）：数据面"持锁跨网络拨号"站点棘轮。
        # 键用**归一化站点串**（file + 空白折叠后的代码），不是行号——行号会随上文插入平移，
        # 拿行号做集合差就是把"没新增持锁拨号"判成新增（xsync_calls_map 同款坑，nc8 首证假红 5 处）。
        # facts 侧缺键由 precheck 兜（#169）；**baseline 侧缺键仍在下面判红**——那不是"旧采集件"，
        # 而是"有人动了哨兵却没重定基线"，拿 None 当零基线放过就等于把这条哨兵清零。
        bm = base.get("lockdial_map")
        if bm is None:
            fails.append("S_lockdial 无法判定：baseline 未起账 lockdial_map"
                         "⇒ 显式重定基线（把现树站点写进 baseline），不许拿 None 当零基线放过")
        else:
            fm = facts["lockdial_map"]
            new = sorted(set(fm) - set(bm))
            gone = sorted(set(bm) - set(fm))
            # grew 只管"基线里已有的站点次数变多"：全新站点由 new 那条报，
            # 否则 NC188 注入臂实测会出现"同站点次数上升：[基线里根本没有的站点]+1"这种自相矛盾话术。
            grew = sorted([f"{k}+{fm[k]-bm[k]}" for k in fm if k in bm and fm[k] > bm[k]])
            if new:
                fails.append(f"S_lockdial 新增持锁拨号 {len(new)} 类（红线①/挂账 #106）：{new[:4]}")
            if grew:
                fails.append(f"S_lockdial 同站点次数上升：{grew[:4]}")
            if gone or facts["lockdial_total"] < base.get("lockdial_total", 10 ** 9):
                notes.append(f"S_lockdial 收窄 {base.get('lockdial_total')} -> "
                             f"{facts['lockdial_total']}，消除 {len(gone)} 类 {gone[:3]} "
                             f"⇒ 须重定基线")
            else:
                bt = base.get("lockdial_total")
                # 「基线同值」只在真同值时说：B/C 臂实测 total 2->3 或类数上升却走到这一支，
                # 旧话术会在红 verdict 里附一句安抚，读报告的人容易只看见后半句。
                same = facts["lockdial_total"] == bt and len(fm) == len(bm)
                notes.append(f"S_lockdial 站点 {facts['lockdial_total']} 处"
                             f"{'（基线同值）' if same else f'（基线 {bt} 处 / {len(bm)} 类 ⇒ 上升见上）'}："
                             f"{facts.get('lockdial_by_file', {})}")
        results.append(("G1-boundary", "FAIL" if fails else "PASS", fails,
                        notes + [f"lock_allowlist={allow_path} 豁免 {len(lock_allow)} 条"]))

    if "g2" in legs:
        fails, notes = [], []
        if facts["adapter_type_members"] != base["adapter_type_members"]:
            fails.append(f"AdapterType 成员数变动 {base['adapter_type_members']} -> "
                         f"{facts['adapter_type_members']}（须同步 verify 协议列表与装配断言）")
        if set(facts["adapter_type_implemented"]) != set(base["adapter_type_implemented"]):
            d = sorted(set(facts["adapter_type_implemented"]) ^
                       set(base["adapter_type_implemented"]))
            fails.append(f"出站工厂覆盖的 AdapterType 集合变动：{d}")
        if facts["outbound_case_unknown"]:
            fails.append(f"出站工厂出现映射表外的 case：{facts['outbound_case_unknown']}")
        if set(facts["outbound_case_strings"]) != set(base["outbound_case_strings"]):
            d = sorted(set(facts["outbound_case_strings"]) ^ set(base["outbound_case_strings"]))
            fails.append(f"出站工厂 case 字面量变动：{d}（须补协议测试与 registry 清单）")
        if facts["eq_ops_tostring"] > base["eq_ops_tostring"]:
            fails.append(f"toString 实现的 == 上升 {base['eq_ops_tostring']} -> "
                         f"{facts['eq_ops_tostring']}（热路径字符串比较，改 ordinal）")
        else:
            notes.append(f"toString-eq {base['eq_ops_tostring']} -> {facts['eq_ops_tostring']}")
        for f, v in facts["factory_cases"].items():
            b = base["factory_cases"].get(f)
            if b and v["string_cases"] != b["string_cases"]:
                fails.append(f"工厂 {f} 的 case 数 {b['string_cases']} -> {v['string_cases']}")
        results.append(("G2-shape", "FAIL" if fails else "PASS", fails, notes))

    if "g3" in legs:
        fails, warns, notes = [], [], []
        for k, site in facts["visible_names"].items():
            bs = base["visible_names"].get(k)
            if name_value(site) != name_value(bs):
                fails.append(f"对外可见名 {k} 变动：{bs} => {site}")
        if len(facts["fqn_reflection_sites"]) != len(base["fqn_reflection_sites"]):
            d = sorted(set(facts["fqn_reflection_sites"]) ^ set(base["fqn_reflection_sites"]))
            fails.append(f"FQN 字符串反射站点数 {len(base['fqn_reflection_sites'])} -> "
                         f"{len(facts['fqn_reflection_sites'])}，需同步 rename-map：{d[:5]}")
        cov = facts.get("fqn_vector_verify_coverage", {})
        gaps = [k for k in S1_REQUIRED if not cov.get(k, {}).get("files")]
        if gaps:
            tag = "FAIL" if phase == "step4" else "WARN"
            msg = f"S1 缺口：FQN 向量在 verify 无覆盖 {gaps}"
            (fails if tag == "FAIL" else warns).append(msg)
        status = "FAIL" if fails else ("WARN" if warns else "PASS")
        results.append(("G3-contract", status, fails + warns, notes))

    return results


def show(res):
    for name, status, fails, notes in res:
        print(f"[{status}] {name}")
        for x in fails:
            print(f"    - {x}")
        for x in notes:
            print(f"    . {x}")
    return sum(1 for _n, s, _f, _x in res if s == "FAIL")


def precheck(facts, base, legs):
    """进入 judge() 前的存在性断言（#169）：返回 (blocked, warns)。
    blocked = [(腿, facts 侧缺的键)] ⇒ 该腿整条判红；warns = baseline 侧欠账，只出账。"""
    blocked, warns = [], []
    for lg in legs:
        mf, mb = leg_key_gap(facts, base, lg)
        if mf:
            blocked.append((lg, mf))
        if mb:
            warns.append(f"{LEG_NAME[lg]} baseline 未起账键 {mb} ⇒ 按零基线起账，重定基线时补上（#169）")
    return blocked, warns


def verdict(facts, red, legs):
    print(f"VERDICT: {'RED' if red else 'GREEN'}  legs={len(legs)} red={red}  "
          f"head={facts.get('head')} branch={facts.get('branch')} dirty={facts.get('dirty')}")
    return 1 if red else 0


def main():
    a = sys.argv
    facts = load(a[a.index("--facts") + 1])
    base = load(a[a.index("--baseline") + 1])
    legs = a[a.index("--legs") + 1].split(",") if "--legs" in a else ["g1", "g2", "g3"]
    if "all" in legs:
        legs = ["g1", "g2", "g3"]
    bad = [lg for lg in legs if lg not in LEG_KEYS]
    if bad:
        print(f"FATAL 未知腿 {bad}：LEG_KEYS 只登记了 {sorted(LEG_KEYS)}"
              "⇒ 拼错的腿会一条判据都不跑，绝不能算绿（#169）", file=sys.stderr)
        return 2
    phase = a[a.index("--phase") + 1] if "--phase" in a else "step1"
    try:
        blocked, warns = precheck(facts, base, legs)
        for w in warns:
            print(f"WARN {w}", file=sys.stderr)
        if blocked:
            # 坏腿不进判据：拿"没采到"当"没违规"就是假绿，拿 KeyError 崩在半截又是"这条腿没判"。
            red = 0
            for lg, keys in blocked:
                print(f"[FAIL] {LEG_NAME[lg]}")
                for k in keys:
                    print(f"    - {missing_msg(lg, k)}")
                print("    . 存在性断言先红 ⇒ 本腿其余判据未评估（用当前 gate.py 重采 facts，#169）")
                red += 1
            rest = [lg for lg in legs if lg not in [b[0] for b in blocked]]
            if rest:
                red += show(judge(facts, base, rest, phase))
            return verdict(facts, red, legs)
        red = show(judge(facts, base, legs, phase))
    except FileNotFoundError as e:
        print(f"FATAL {e}", file=sys.stderr)
        return 2
    return verdict(facts, red, legs)


if __name__ == "__main__":
    sys.exit(main())
