#!/usr/bin/env python3
"""#164 R3 S_ipc 哨兵验牙（十臂，含端到端注入树）。

臂分两类：
  facts 层（改 JSON）：证明 judge 的每条 R3 判据都有牙；
  **树层（端到端）**：往真树的硬链接副本里注入诱饵/真码，跑 gate.py 再跑 judge.py
    —— 只有树层能证明"先剥离再匹配"这条口径本身有效，facts 层证不了（坑 627）。
树层还带**假绿自证**：诱饵臂若变绿，必须同时满足
  ① raw 口径在这段注入文本上确有命中（否则诱饵根本没写进去）；
  ② lex_removed_ranges 比未注入时更大（否则说明剥离没扫到这些文件）。
"""
import json
import os
import re
import shutil
import subprocess
import sys

GATE = os.path.dirname(os.path.abspath(__file__))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(GATE, "out")
TREE = "/home/zen/MiaoMeng/miaomeng"
WORK = os.path.join(GATE, "work164")
BASE = os.path.join(OUT, "baseline.json")
BASE_OLD = os.path.join(OUT, "baseline.json.pre188")   # 未起账 ipc_total 的旧基线
FACTS0 = os.environ.get("FACTS0", os.path.join(OUT, "facts.189.ld.json"))  # 当前尺子的采集件（含 ipc_* 与 lockdial_*）；坑 631：不许写死上一批的件，进门有自证闸
FACTS_NOK = os.path.join(OUT, "facts.188.pre.json")   # 旧采集件：缺 ipc_total / lex_*
TARGET = "src/tunnel/tunnel.cj"                        # 数据面（mutsumi-core），R3 scope 内
sys.path.insert(0, GATE)
from facts_guard import collect_facts, require_facts  # noqa: E402  坑 631：采集件比树旧 ⇒ 进门即 FATAL
DECOYS = [
    "// 占位：未来 FFI socketpair(2) 与 execve 走这条路\n",
    "/* 嵌套块注释 /* 内含 spawnProcess */ 整段仍是注释 */\n",
    'let _tip = #"flock 与 popen 写在 raw 串里不算命中"#\n',
    'let _msg = """mkfifo 也在多行串里，不该进基线"""\n',
    'throw Exception("do not use fork or shmat here")\n',
]
REALCODE = "foreign func socketpair(domain: Int32, kind: Int32, protocol: Int32, fd: CPointer<Int32>): Int32\n"


def jload(p):
    with open(p, encoding="utf-8") as f:
        return json.load(f)


def run(cmd):
    return subprocess.run(cmd, capture_output=True, text=True)


def judge(facts_path, extra=(), baseline=None):
    p = run([sys.executable, os.path.join(GATE, "judge.py"), "--facts", facts_path,
             "--baseline", baseline or BASE, "--legs", "g1"] + list(extra))
    fails = [l.strip()[2:] for l in p.stdout.splitlines() if l.strip().startswith("- ")]
    notes = [l.strip()[2:] for l in p.stdout.splitlines() if l.strip().startswith(". ")]
    return ("RED" if "VERDICT: RED" in p.stdout else ("BAD" if p.returncode not in (0, 1) else "GREEN")), \
        fails, notes, p


def write_facts(tag, obj):
    os.makedirs(WORK, exist_ok=True)
    p = os.path.join(WORK, f"facts.{tag}.json")
    with open(p, "w", encoding="utf-8") as f:
        json.dump(obj, f, ensure_ascii=False)
    return p


def make_tree(tag, inject):
    """只硬链接 src/（不碰 .git，避免 git status 往真仓写）；改文件前先断开链接。"""
    tr = os.path.join(WORK, tag)
    if os.path.exists(tr):
        shutil.rmtree(tr)
    os.makedirs(tr)
    subprocess.run(["cp", "-al", os.path.join(TREE, "src"), os.path.join(tr, "src")], check=True)
    tgt = os.path.join(tr, TARGET)
    with open(tgt, encoding="utf-8") as f:
        orig = f.read()
    os.remove(tgt)                      # 断开硬链接，保护真树
    with open(tgt, "w", encoding="utf-8") as f:
        f.write(orig + inject)
    return tr


def collect(tree, tag):
    p = os.path.join(WORK, f"facts.tree.{tag}.json")
    r = run([sys.executable, os.path.join(GATE, "gate.py"), "--root", tree])
    if r.returncode != 0:
        raise SystemExit(f"FATAL gate.py({tag}) rc={r.returncode}: {r.stderr[-600:]}")
    with open(p, "w", encoding="utf-8") as f:
        f.write(r.stdout)
    return p


def check(name, got_red, want_red, cond, detail):
    ok = (got_red == want_red) and cond
    print(f"[{'OK ' if ok else 'BAD'}] {name}: 实际{'红' if got_red else '绿'} "
          f"期望{'红' if want_red else '绿'}{'  ' if ok else '  ✗条件不满足'}  {detail}")
    return ok


# ---------- facts 层 ----------
def arms_facts():
    f0 = jload(FACTS0)
    res = []

    fp = write_facts("equal", f0)
    v, fails, notes, _ = judge(fp)
    res.append(check("A equal(真树)", v == "RED", False,
                     not any("R3" in x for x in fails) and f0["ipc_total"] == 0,
                     f"绿 + ipc_total={f0['ipc_total']}（基线已起账，不再出零基线 NOTE）"))
    if os.path.isfile(BASE_OLD):
        # 只摘掉 ipc_* 两键（保留 lockdial_*），否则 A2 会被 S_lockdial 的"基线未起账"拖红——
        # 那条是 #165 的账，不该混进 R3 的零基线臂。
        nb = jload(BASE)
        for k in ("ipc_total", "ipc_sites"):
            nb.pop(k, None)
        a2b = os.path.join(WORK, "baseline.no_ipc.json")
        os.makedirs(WORK, exist_ok=True)
        with open(a2b, "w", encoding="utf-8") as fh:
            json.dump(nb, fh, ensure_ascii=False)
        v, fails, notes, _ = judge(fp, baseline=a2b)
        res.append(check("A2 基线未起账 ipc_total", v == "RED", False,
                         any("基线未含 ipc_total" in n for n in notes) and
                         not any("R3" in x for x in fails), "绿 + 零基线 NOTE（语义是起账不是不判）"))

    up = json.loads(json.dumps(f0))
    up["ipc_total"] = 2
    up["ipc_sites"] = [f"{TARGET}:900:socketpair(2) 起进程", f"{TARGET}:901:popen(cmd, \"r\")"]
    v, fails, notes, _ = judge(write_facts("up", up))
    res.append(check("B 新增 IPC 站点", v == "RED", True,
                     any("R3 数据面新增跨进程 IPC" in x for x in fails), ""))

    dn = json.loads(json.dumps(f0))
    dn["ipc_total"] = 3
    dn["ipc_sites"] = ["x:1:fork"]
    base_with = json.loads(json.dumps(jload(BASE)))
    base_with["ipc_total"] = 5
    base_with["ipc_sites"] = ["x:1:fork", "x:2:popen", "x:3:pipe2", "x:4:shmget", "x:5:execve"]
    bwp = os.path.join(WORK, "baseline.ipc5.json")
    with open(bwp, "w", encoding="utf-8") as fh:
        json.dump(base_with, fh, ensure_ascii=False)
    p = os.path.join(WORK, "facts.dn.json")
    with open(p, "w", encoding="utf-8") as fh:
        json.dump(dn, fh, ensure_ascii=False)
    v = subprocess.run([sys.executable, os.path.join(GATE, "judge.py"), "--facts", p,
                        "--baseline", bwp, "--legs", "g1"], capture_output=True, text=True).stdout
    res.append(check("C IPC 减少", "RED" in v, False,
                     "须重定基线" in v, "NOTE 要求重定基线"))

    v, fails, notes, _ = judge(FACTS_NOK)
    res.append(check("D facts 缺 ipc_total", v == "RED", True,
                     any("R3 无法判定" in x for x in fails), ""))

    z = json.loads(json.dumps(f0)); z["lex_removed_ranges"] = 0
    v, fails, notes, _ = judge(write_facts("zerorng", z))
    res.append(check("E 剥离器疑恒等", v == "RED", True,
                     any("lex_removed_ranges=0" in x for x in fails), ""))

    m = json.loads(json.dumps(f0)); m["lex_stripped_files"] = m["files"] - 40
    v, fails, notes, _ = judge(write_facts("partstrip", m))
    res.append(check("F 剥离未覆盖全部件", v == "RED", True,
                     any("stripped_files=" in x for x in fails), ""))
    return res


# ---------- 树层（端到端） ----------
def arms_tree():
    res = []
    base_f = collect(TREE, "clean")
    bf = jload(base_f)
    v, fails, notes, _ = judge(base_f)
    res.append(check("G 真树端到端", v == "RED", False,
                     bf["ipc_total"] == 0 and bf["lex_removed_ranges"] > 0,
                     f"ipc_total=0 removed={bf['lex_removed_ranges']}"))

    decoy_src = "".join("    " + d if d.startswith(("let ", "throw ")) else d for d in DECOYS)
    tr = make_tree("decoy", "func __nc188_decoy() {\n" + decoy_src + "}\n")
    f = collect(tr, "decoy")
    df = jload(f)
    v, fails, notes, _ = judge(f)
    raw = 0
    rx = re.compile(df["ipc_pattern"])
    for line in open(os.path.join(tr, TARGET), encoding="utf-8"):
        raw += len(rx.findall(line))
    res.append(check("H 注释/串诱饵臂", v == "RED", False,
                     df["ipc_total"] == 0 and raw > 0 and
                     df["lex_removed_ranges"] > bf["lex_removed_ranges"],
                     f"raw 口径命中 {raw} 条 / code 口径 {df['ipc_total']} 条 / "
                     f"removed {bf['lex_removed_ranges']}->{df['lex_removed_ranges']}"))

    tr = make_tree("real", "func __nc188_real() {\n    " + REALCODE + decoy_src + "}\n")
    f = collect(tr, "real")
    rf = jload(f)
    v, fails, notes, _ = judge(f)
    res.append(check("I 真码 + 诱饵同注", v == "RED", True,
                     rf["ipc_total"] == 1 and raw > 0 and any("R3 数据面新增" in x for x in fails),
                     f"ipc_total={rf['ipc_total']}（诱饵没算进来、真码算进来了）"))
    return res, rf["ipc_sites"]


if __name__ == "__main__":
    require_facts(FACTS0, collect_facts(GATE, TREE))
    r1 = arms_facts()
    r2, sites = arms_tree()
    res = r1 + r2
    print(f"\n臂数 {len(res)} 通过 {sum(res)} 失败 {len(res) - sum(res)}")
    print("注入树 I 的现形站点：" + json.dumps(sites, ensure_ascii=False))
    print(f"台架/产物留在 {WORK}（硬链接副本不占额外空间，删除只断链接不动真树）")
    sys.exit(0 if all(res) else 1)
