#!/usr/bin/env python3
"""门禁判定器：把 facts JSON 与 baseline JSON 对比，逐腿给 PASS/FAIL/WARN。

legs: g1 | g2 | g3 | all
退出码：0 全绿（WARN 允许），1 有 FAIL，2 用法/文件错。
"""
import json
import sys

LEG_KEYS = {
    "g1": ["boundary_violations", "lock_total", "lock_files_data", "hot_locks",
           "array_index_writes_data", "schema_import_sites_from_data",
           "unmapped_packages", "mutex_total",
           # §3.3：带锁容器的调用点（比 lock_total 更贴近"热路径还有没有锁"）
           "xsync_call_sites", "xsync_calls_map", "xsync_call_total",
           "xsync_call_by_file", "xsync_lib"],
    "g2": ["adapter_type_members", "adapter_type_implemented", "adapter_type_unimplemented",
           "outbound_case_strings", "outbound_case_unknown", "eq_ops", "eq_ops_tostring",
           "factory_cases"],
    "g3": ["visible_names", "fqn_reflection_sites", "fqn_vector_verify_coverage"],
}

# S1 哨兵：Step 4 改名前必须补齐覆盖的 FQN 向量（当前缺口先记 WARN，改名子批转 FAIL）
S1_REQUIRED = ["JsonNull", "RawJson", "OptVal", "OrderedMap", "netip.Prefix"]
S1_STEP4_GAP = set()


def load(p):
    with open(p, encoding="utf-8") as f:
        return json.load(f)


def name_value(site):
    """visible_names 的站点串形如 file:line:code —— 只比对包名/字面量所在行内容。"""
    if not site:
        return None
    parts = site.split(":", 2)
    return (parts[0], parts[2].strip() if len(parts) > 2 else "")


def judge(facts, base, legs, phase="step1"):
    results = []
    lock_allow = set()
    try:
        for line in open("/home/zen/cjtmp/gate/lock_allowlist.txt", encoding="utf-8"):
            line = line.split("#")[0].strip()
            if line:
                lock_allow.add(line)
    except OSError:
        pass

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
        results.append(("G1-boundary", "FAIL" if fails else "PASS", fails, notes))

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


def main():
    a = sys.argv
    facts = load(a[a.index("--facts") + 1])
    base = load(a[a.index("--baseline") + 1])
    legs = a[a.index("--legs") + 1].split(",") if "--legs" in a else ["g1", "g2", "g3"]
    if "all" in legs:
        legs = ["g1", "g2", "g3"]
    phase = a[a.index("--phase") + 1] if "--phase" in a else "step1"
    res = judge(facts, base, legs, phase)
    red = 0
    for name, status, fails, notes in res:
        print(f"[{status}] {name}")
        for x in fails:
            print(f"    - {x}")
        for x in notes:
            print(f"    . {x}")
        if status == "FAIL":
            red += 1
    print(f"VERDICT: {'RED' if red else 'GREEN'}  legs={len(res)} red={red}  "
          f"head={facts['head']} branch={facts['branch']} dirty={facts['dirty']}")
    return 1 if red else 0


if __name__ == "__main__":
    sys.exit(main())
