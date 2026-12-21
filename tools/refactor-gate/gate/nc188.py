#!/usr/bin/env python3
"""NC188：批 185 三条哨兵（R2 边权棘轮 / R3 S_ipc / S_lockdial）的三臂反向对照。

坑 489/622 口径：门禁"绿"必须带牙，而**牙的判据形态本身**要反证。每条哨兵三臂：
  恒等臂  —— 真树端到端 ⇒ 必须绿，且该哨兵零红行；
  注入臂  —— 真加一条 ctl→数据面 import / 真加一处 IPC 原语 / 真把 Dial 挪进持锁区间 ⇒ 必须红；
  诱饵臂  —— **同样字面量只写进注释或串** ⇒ 不许红（坑 622 的正解，也是 #161 词法探针的实弹验收）。

三条纪律：
  1. 期望红集合**先由我方从 judge.py 独立推导**（见 EXPECT，逐条标了出处行号），再与实跑双向核对：
     期望的必须出现、实跑多出来的必须能被解释（坑 611：实跑只当旁证不当依据）；
  2. 诱饵臂一律带**假绿自证**（限定注入区段比 raw / 剥离两种口径 + `lex_removed_ranges` 增大 +
     相关键与 clean 逐键相同）——否则"诱饵没写进去"和"剥离真生效"长得一模一样（坑 628）；
  3. 注入只动台架 `cp -al` 副本，写前 `os.remove` 断链，**绝不碰在库 src/**（坑 489/620），
     收尾用 `git status --porcelain src` 自证零改动；副本还要与真树**逐件对撞**（坑 693：
     root 用编辑器改过产品树 ⇒ `protected_hardlinks=1` 下 zen 硬链不动那一件，`cp` 会以
     **rc=1 + stderr "Operation not permitted"** 报错（批 194 实测），而本件的 run() 把返回值
     丢了 ⇒ 副本静默少件（真树 482 / 副本 481，少的正是 transport.cj 的 25 个 `.lock()` 与
     12 条下标写站点），于是三条诱饵臂的 `removed` 反常下降、注入臂的期望串没落点，
     四条臂集体错判却全程无人报错。nc189/190/191 检 rc，本件是四件里唯一漏检的）。

用法：`python3 nc188.py [out 目录] [baseline 件] [work 目录]`——从仓库副本实弹跑就把 work 指到
台架盘（`cp -al` 要与 src 同盘，`/tmp` 是 tmpfs 会失败）。
"""
import json
import os
import pwd
import re
import shutil
import subprocess
import sys

GATE = os.path.dirname(os.path.abspath(__file__))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(GATE, "out")
BASE = sys.argv[2] if len(sys.argv) > 2 else os.path.join(OUT, "baseline.json")
TREE = "/home/zen/MiaoMeng/miaomeng"
WORK = sys.argv[3] if len(sys.argv) > 3 else os.path.join(GATE, "work188")
# 从仓库副本实弹跑时把 WORK 指到 cjtmp（`cp -al` 要与树同盘，/tmp 是 tmpfs 会失败）

sys.path.insert(0, GATE)
from gate import RE_IMPORT            # noqa: E402  尺子直接取采集器的，别在对照件里另抄一份
from lex_strip import strip_cj        # noqa: E402

T_R2 = "src/hub/route/ui.cj"         # 控制面件（mihomo.hub.route → mortis-ctl）
T_R3 = "src/tunnel/tunnel.cj"        # 数据面（mutsumi-core）
T_LD = "src/adapter/outbound/ssh.cj" # 数据面（mutsumi-outbound）
KEY = "mortis-ctl->mutsumi-core"
NEWPAIR = "mihomo.hub.route->mihomo.rules"

# ---- 期望红集合（出处：judge.py g1 段）-------------------------------------
# inj-R2：只加一条 import ⇒ 无锁变化、无 IPC、无拨号。
#   judge.py:55 `R2 ctl 越权新增包对 N（key a->b 边）`（基线 43 边 + 新对）
#   judge.py:57 `R2 ctl 边权上升 key：a -> b（红线②只许减）`
# inj-R3：`foreign func socketpair(...)` 一行，judge.py:~180 `R3 数据面新增跨进程 IPC 原语 1 处（0 -> 1）`
# inj-LD：`ncGuard.lock()` + `ncDialer.Dial(...)` ⇒ 三处同时现形（这是**故意的**，见 §记录）：
#   judge.py:114 `.lock() 总数上升 730 -> 731`；judge.py:120 `单文件 .lock() 上升（白名单外）`；
#   judge.py:213 `S_lockdial 新增持锁拨号 1 类（红线①/挂账 #106）`
EXPECT = {
    "inj-R2": [r"^R2 ctl 越权新增包对 1（%s 43->44 边）：\['%s'\]" % (re.escape(KEY), re.escape(NEWPAIR)),
               r"^R2 ctl 边权上升 %s：43 -> 44" % re.escape(KEY)],
    "inj-R3": [r"^R3 数据面新增跨进程 IPC 原语 1 处（0 -> 1）"],
    "inj-LD": [r"^\.lock\(\) 总数上升 730 -> 731$",
               r"^单文件 \.lock\(\) 上升（白名单外）：\[\('src/adapter/outbound/ssh\.cj', 2, 3\)\]$",
               r"^S_lockdial 新增持锁拨号 1 类（红线①/挂账 #106）"],
}
# 注入臂**不该**碰到的判据（出现即为污染，双向核对的第二只眼睛）
FORBID = {
    "inj-R2": [r"^R3 ", r"^S_lockdial 新增", r"^\.lock\(\) 总数上升"],
    "inj-R3": [r"^R2 ", r"^S_lockdial 新增", r"^\.lock\(\) 总数上升", r"^数据面下标就地写上升"],
    "inj-LD": [r"^R2 ", r"^R3 "],
}

DECOY_R2 = ("\n/* __nc188_decoy_r2__ 反向对照诱饵：下面这行整行仍是注释\n"
            "import mihomo.rules\n*/\n")
DECOY_R3 = ("func __nc188_decoy_r3() {\n"
            "    // 占位：未来 FFI socketpair(2) 与 execve 走这条路\n"
            "    /* 嵌套块注释 /* 内含 spawnProcess */ 整段仍是注释 */\n"
            '    let _tip = #"flock 与 popen 写在 raw 串里不算命中"#\n'
            '    let _msg = """mkfifo 也在多行串里，不该进基线"""\n'
            '    throw Exception("do not use fork or shmat here")\n}\n')
REAL_R3 = ("func __nc188_real_r3() {\n"
           "    foreign func socketpair(domain: Int32, kind: Int32, protocol: Int32, "
           "fd: CPointer<Int32>): Int32\n}\n")
# 诱饵必须"锁行在前、拨号行在后"——同行写法 raw 口径自己也构不成假命中（坑 628）
DECOY_LD = ("func __nc188_decoy_ld() {\n"
            "    // 旧实现第一步：mux.lock()\n"
            '    // 旧实现第二步：dialer.DialContext(ctx, "tcp", addr) —— 已改掉，别照抄\n'
            "    /* 嵌套块注释 /* 内含 sessMux.lock() 与 sshDialer.Dial(target) */ 整段仍是注释 */\n"
            '    let _tip = #"mux.lock() 之后 proxy.Dial(ctx, addr) 写在 raw 串里不算命中"#\n'
            '    let _msg = """m.lock() 之后 DialContext(ctx, addr) 是红线①反例，勿照抄"""\n'
            '    throw Exception("never call Dial after a mux.lock()")\n}\n')
REAL_LD = ("func __nc188_real_ld(m: Mutex) {\n    ncGuard.lock()\n"
           '    ncDialer.Dial(routeCtx, "tcp", targetAddrV)\n    m.unlock()\n}\n')
INJ_R2 = "\nimport mihomo.rules\n"


def run(cmd):
    return subprocess.run(cmd, capture_output=True, text=True)


def jload(p):
    with open(p, encoding="utf-8") as f:
        return json.load(f)


def judge(facts_path):
    p = run([sys.executable, os.path.join(GATE, "judge.py"), "--facts", facts_path,
             "--baseline", BASE, "--legs", "g1"])
    fails = [l.strip()[2:] for l in p.stdout.splitlines() if l.strip().startswith("- ")]
    notes = [l.strip()[2:] for l in p.stdout.splitlines() if l.strip().startswith(". ")]
    return ("RED" if "VERDICT: RED" in p.stdout else
            ("BAD" if p.returncode not in (0, 1) else "GREEN")), fails, notes


def _files(root):
    """副本/真树的相对路径集合（尺名=nfiles，坑 655）。"""
    return {os.path.relpath(os.path.join(d, f), root)
            for d, _, fs in os.walk(root) for f in fs}


def make_tree(tag, rel, inject):
    """只硬链接 src/（不碰 .git）；写前断链 ⇒ 真树零改动。"""
    tr = os.path.join(WORK, tag)
    if os.path.exists(tr):
        shutil.rmtree(tr)
    os.makedirs(tr)
    r = run(["cp", "-al", os.path.join(TREE, "src"), os.path.join(tr, "src")])
    if r.returncode != 0:
        raise SystemExit(f"FATAL cp -al 失败（坑 541：zen 能不能读、是否跨盘、属主是不是 root）："
                         f"{r.stderr[-400:]}")
    # 第二把尺：cp -al 的 rc 只覆盖"整体失败"，批 194 实测 root 属主 + protected_hardlinks=1
    #   会让**单件**静默链不上（真树 482 / 副本 481，少的正是 transport.cj 的 25 个 .lock()）
    #   ⇒ 三条诱饵臂的 removed 反直觉下降、注入臂的期望串没落点，全腿被污染却无人报错（坑 693）。
    src_files = _files(os.path.join(TREE, "src"))
    dst_files = _files(os.path.join(tr, "src"))
    if src_files != dst_files:
        miss = sorted(src_files - dst_files)
        own = " ".join("%s(%s)" % (m, pwd.getpwuid(
            os.stat(os.path.join(TREE, "src", m)).st_uid).pw_name) for m in miss[:5])
        raise SystemExit(f"FATAL cp -al 静默少件（坑 693）真树 {len(src_files)} 件 / 副本 "
                         f"{len(dst_files)} 件 ⇒ 缺 {len(miss)} 件 [{own}]："
                         f"属主非 zen 时 protected_hardlinks 拦硬链，副本与 clean 不同树 ⇒ 臂账作废")
    tgt = os.path.join(tr, rel)
    with open(tgt, encoding="utf-8") as f:
        orig = f.read()
    os.remove(tgt)
    with open(tgt, "w", encoding="utf-8") as f:
        f.write(orig + inject)
    return tr


def collect(src_root, tag, rel=None, inject=None):
    tr = make_tree(tag, rel, inject) if rel else src_root
    p = os.path.join(WORK, f"facts.{tag}.json")
    r = run([sys.executable, os.path.join(GATE, "gate.py"), "--root", tr])
    if r.returncode != 0:
        raise SystemExit(f"FATAL gate.py({tag}) rc={r.returncode}: {r.stderr[-600:]}")
    with open(p, "w", encoding="utf-8") as f:
        f.write(r.stdout)
    return p


def lockdial_hits(lines, rx_lock, rx_dial, rx_unlock):
    """行级状态机，判定顺序与 gate.py:321-333 一致（含换函数复位）。"""
    held, hits = False, 0
    for line in lines:
        if RE_FFUNC.match(line):
            held = False
        if held and rx_dial.search(line):
            hits += 1
        if rx_lock.search(line):
            held = True
        elif rx_unlock.search(line):
            held = False
    return hits


RE_FFUNC = re.compile(r"^\s*(?:public|private|internal|protected|static|final|\s)*"
                      r"(?:operator\s+)?func\s+[\w.<>]+\s*\(")


def check(name, ok, detail):
    print(f"[{'OK ' if ok else 'BAD'}] {name}: {detail}")
    return ok


# ---------- 三臂 ----------
def triple(sent, tag_inj, inj, tag_dec, dec, target, red_probe, green_probe, region_raw, region_code):
    """一条哨兵的三臂。red_probe(f) → (合格 bool, 说明)；green_probe 同理。"""
    res = []
    # 恒等臂
    v, fails, notes = judge(CLEAN)
    mine = [x for x in fails if x.startswith(sent)]
    res.append(check(f"{sent} 恒等", v == "GREEN" and not mine,
                     f"{v} 该哨兵红行 {len(mine)} 条（真树端到端，判定 --legs g1）"))
    # 注入臂
    f = collect(None, tag_inj, target, inj)
    ff = jload(f)
    v, fails, notes = judge(f)
    good, why = red_probe(ff)
    exp = [p for p in EXPECT[tag_inj] if not any(re.search(p, x) for x in fails)]
    unexp = [x for x in fails if not any(re.search(p, x) for p in EXPECT[tag_inj] + FORBID_OK)]
    forb = [x for x in fails for pat in FORBID[tag_inj] if re.search(pat, x)]
    res.append(check(f"{sent} 注入", v == "RED" and good and not exp and not unexp and not forb,
                     f"{v} 期望 {len(EXPECT[tag_inj])} 条全现形={not exp} 未列红 {len(unexp)} 条 "
                     f"越界判据 {len(forb)} 条；{why}"))
    for x in fails:
        print(f"        · {x}")
    if exp or unexp or forb:
        print(f"        !! 缺 {exp}  未列 {unexp}  禁区 {forb}")
    # 诱饵臂
    f = collect(None, tag_dec, target, dec)
    df = jload(f)
    v, fails, notes = judge(f)
    good, why = green_probe(df)
    raw = region_raw(dec)
    stripped_hits = region_code(dec, df)
    res.append(check(f"{sent} 诱饵", v == "GREEN" and good and raw > 0 and stripped_hits == 0 and
                     df["lex_removed_ranges"] > jload(CLEAN)["lex_removed_ranges"],
                     f"{v} 注入区段 raw 口径 {raw} 条 / 剥离后 {stripped_hits} 条 / "
                     f"removed {jload(CLEAN)['lex_removed_ranges']}->{df['lex_removed_ranges']}；{why}"))
    for x in fails:
        print(f"        !! 诱饵却变红：{x}")
    return res


CLEAN = None
BF = None
CF = None
SENT = {}


def main():
    global CLEAN, BF, CF, SENT
    os.makedirs(WORK, exist_ok=True)
    CLEAN = collect(TREE, "clean")
    CF = jload(CLEAN)
    BF = jload(BASE)
    res = []

    def r2_red(f):
        rec = f["module_edges"][KEY]
        return (rec["pkg_edges"] == BF["module_edges"][KEY]["pkg_edges"] + 1 and
                NEWPAIR in rec["pairs"], f"pkg_edges {BF['module_edges'][KEY]['pkg_edges']}->"
                f"{rec['pkg_edges']}，新对 {NEWPAIR} 现形={NEWPAIR in rec['pairs']}")

    def r2_green(f):
        return (f["module_edges"] == CF["module_edges"], "module_edges 与 clean 逐键相同")

    def r3_red(f):
        return (f["ipc_total"] == 1, f"ipc_total={f['ipc_total']} sites={f['ipc_sites'][:1]}")

    def r3_green(f):
        return (f["ipc_total"] == CF["ipc_total"] and f["ipc_sites"] == CF["ipc_sites"],
                "ipc_total/sites 与 clean 同值")

    def ld_red(f):
        return (f["lockdial_total"] == CF["lockdial_total"] + 1 and
                any("ncDialer" in s for s in f["lockdial_sites"]),
                f"lockdial_total={f['lockdial_total']} 新站点 "
                f"{[s for s in f['lockdial_sites'] if 'ncDialer' in s][:1]}")

    def ld_green(f):
        return (f["lockdial_map"] == CF["lockdial_map"] and
                f["lockdial_total"] == CF["lockdial_total"], "lockdial_map 与 clean 逐键相同")

    rx_ipc = re.compile(CF["ipc_pattern"])
    rx_lock, rx_dial, rx_unlock = (re.compile(x) for x in CF["lockdial_pattern"])
    res += triple("R2", "inj-R2", INJ_R2, "dec-R2", DECOY_R2, T_R2, r2_red, r2_green,
                  lambda d: len([1 for l in d.splitlines() if RE_IMPORT.match(l)]),
                  lambda d, f: len([1 for l in strip_cj(d)[0].splitlines() if RE_IMPORT.match(l)]))
    res += triple("R3", "inj-R3", REAL_R3, "dec-R3", DECOY_R3, T_R3, r3_red, r3_green,
                  lambda d: len(rx_ipc.findall(d)),
                  lambda d, f: len(rx_ipc.findall(strip_cj(d)[0])))
    res += triple("S_lockdial", "inj-LD", REAL_LD, "dec-LD", DECOY_LD, T_LD, ld_red, ld_green,
                  lambda d: lockdial_hits(d.splitlines(), rx_lock, rx_dial, rx_unlock),
                  lambda d, f: lockdial_hits(strip_cj(d)[0].splitlines(), rx_lock, rx_dial, rx_unlock))

    # 真树零改动自证。批内正在改的产品件本来就是 dirty 的（#170 改 ssh.cj），
    # 所以放行走 **ALLOW_DIRTY 路径整段相等**，不用子串匹配 —— 子串会把同名/前缀路径一起放过。
    allow = {x.strip() for x in os.environ.get("ALLOW_DIRTY", "").split(",") if x.strip()}
    dirty = [l[3:].strip() for l in
             run(["git", "-C", TREE, "status", "--porcelain", "src"]).stdout.splitlines() if l.strip()]
    extra = [f for f in dirty if f not in allow]
    res.append(check("真树零改动（坑 489/620）", extra == [],
                     f'porcelain {len(dirty)} 行 / ALLOW_DIRTY 放行 {sorted(allow)} / 剩余 {extra[:3]}'))
    n = len(res)
    print(f"\n臂数 {n} 通过 {sum(res)} 失败 {n - sum(res)}  ⇒ 恒等式 pass+fail=={n}: "
          f"{sum(res) + (n - sum(res)) == n}")
    print(f"台架/产物留在 {WORK}（硬链接副本不占额外空间，删除只断链接不动真树）")
    return 0 if all(res) else 1


# 允许出现的"与哨兵无关"的红行前缀（本批不该有；留空即严格要求零多余红）
FORBID_OK = []

if __name__ == "__main__":
    sys.exit(main())
