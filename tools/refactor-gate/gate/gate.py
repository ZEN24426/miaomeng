#!/usr/bin/env python3
"""Step 1 静态门禁分析器（G1 边界 / G2 形状 / G3 对外名）。

只读扫描 src，产出一份 fact JSON。判定与基线比对在 run_gate.sh。
包归属见同目录 modules.map（最长点分前缀匹配）。
"""
import json
import os
import re
import subprocess
import sys

GATE = os.path.dirname(os.path.abspath(__file__))
SRC_DEFAULT = "/home/zen/MiaoMeng/miaomeng"

# 包根前缀。为什么必须可参数化（工单 #112①）：下面 RE_IMPORT 的 startswith 与 RE_FQN 都吃这个前缀，
# Step 4 改名后若仍写死 "mihomo"，包边图与 FQN 反射站点会**静默归零**——G1/边/越界类字段是"归零即绿"，
# 门禁会假装一切正常（坑 466/489 同族）。用法：改名那一刀起，`--prefix mutsumi`（或 mortis）。
PREFIX = "mihomo"

CTL_SIDE = {"mortis-ctl", "mutsumi-schema"}

RE_PKG = re.compile(r"^\s*package\s+([A-Za-z_][\w.]*)\s*$")
RE_IMPORT = re.compile(r"^\s*import\s+((?:[\w_]+\.)*[\w_]+)(?:\{[^}]*\})?")
RE_LOCK = re.compile(r"\.lock\s*\(")
RE_MUTEX = re.compile(r"\b(?:Mutex|RwLock|SpinLock)\s*\(")
RE_FQN = re.compile(r'"(mihomo\.[\w.<>, ]+?)"')   # 由 main() 按 --prefix 重编译
RE_ENUM = re.compile(r"^\s*(?:public|private)?\s*enum\s+(\w+)\s*\{", re.M)
RE_MEMBER = re.compile(r"^\s*([A-Z][\w]*)\s*(?:\([^)]*\))?\s*(\||$)")


def load_map(path):
    pairs = []
    for line in open(path, encoding="utf-8"):
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        mod, pkg = line.split("\t")
        pairs.append((pkg, mod))
    pairs.sort(key=lambda p: -len(p[0]))
    return pairs


def walk_cj(root):
    src = os.path.join(root, "src")
    for dirpath, dirnames, filenames in os.walk(src):
        dirnames[:] = [d for d in dirnames if d != "target"]
        for fn in filenames:
            if fn.endswith(".cj"):
                yield os.path.join(dirpath, fn)


def read(path):
    with open(path, encoding="utf-8", errors="replace") as f:
        return f.read()


def main():
    global PREFIX, RE_FQN
    root = sys.argv[sys.argv.index("--root") + 1] if "--root" in sys.argv else SRC_DEFAULT
    if "--prefix" in sys.argv:
        PREFIX = sys.argv[sys.argv.index("--prefix") + 1]
        RE_FQN = re.compile('"(' + re.escape(PREFIX) + r'\.[\w.<>, ]+?)"')
    mp = load_map(os.path.join(GATE, "modules.map"))
    pkgs = {}          # pkg -> [files]
    files = []
    total_lines = 0
    for path in sorted(walk_cj(root)):
        text = read(path)
        lines = text.count("\n")
        total_lines += lines
        rel = os.path.relpath(path, root)
        pkg = None
        for line in text.splitlines():
            m = RE_PKG.match(line)
            if m:
                pkg = m.group(1)
                break
        if pkg is None:
            pkg = "(no-package)"
        pkgs.setdefault(pkg, []).append(rel)
        files.append((rel, pkg, lines, text))

    known = set(pkgs)

    def module_of(pkg):
        for prefix, mod in mp:
            if pkg == prefix or pkg.startswith(prefix + "."):
                return mod
        return "UNMAPPED"

    def resolve_import(target):
        """把 import 的限定名回溯到已知包（最长前缀）。"""
        parts = target.split(".")
        for n in range(len(parts), 0, -1):
            cand = ".".join(parts[:n])
            if cand in known:
                return cand
        return None

    edges = {}      # (from,to) -> count
    lock_total = 0
    lock_by_module = {}
    lock_by_file = {}
    mutex_total = 0
    fqn_sites = []
    schema_from_data = []
    for rel, pkg, lines, text in files:
        mod = module_of(pkg)
        for line in text.splitlines():
            m = RE_IMPORT.match(line)
            if m:
                t = m.group(1)
                if t == PREFIX or t.startswith(PREFIX + "."):
                    dep = resolve_import(t)
                    if dep and dep != pkg:
                        edges[(pkg, dep)] = edges.get((pkg, dep), 0) + 1
                        dmod = module_of(dep)
                        if mod not in CTL_SIDE and dmod == "mutsumi-schema":
                            schema_from_data.append([mod, dep, rel])
        n = len(RE_LOCK.findall(text))
        if n:
            lock_total += n
            lock_by_module[mod] = lock_by_module.get(mod, 0) + n
            lock_by_file[rel] = n
        mutex_total += len(RE_MUTEX.findall(text))
        for i, line in enumerate(text.splitlines(), 1):
            for m in RE_FQN.finditer(line):
                if "#" not in m.group(1)[:1]:
                    fqn_sites.append(f"{rel}:{i}:{m.group(1)}")

    # 跨模块边 + 违规（数据面 -> 控制面/schema）
    mod_edges = {}
    violations = []
    for (a, b), c in sorted(edges.items()):
        ma, mb = module_of(a), module_of(b)
        if ma == mb:
            continue
        key = (ma, mb)
        rec = mod_edges.setdefault(key, {"pkg_edges": 0, "pairs": []})
        rec["pkg_edges"] += c
        rec["pairs"].append(f"{a}->{b}")
        if ma not in CTL_SIDE and mb in CTL_SIDE:
            violations.append(f"{a} -> {b}")

    # G2 形状
    adapters_cj = os.path.join(root, "src/constant/adapters.cj")
    atext = read(adapters_cj)
    members = []
    m = RE_ENUM.search(atext)
    if m and m.group(1) == "AdapterType":
        body = []
        depth = 1
        for ch in atext[m.end():]:
            if ch == "{":
                depth += 1
            elif ch == "}":
                depth -= 1
                if depth == 0:
                    break
            body.append(ch)
        body = "".join(body)
        head = body.split("\n    public", 1)[0]
        for tok in head.replace("|", "\n").splitlines():
            tok = tok.strip().rstrip(",")
            if not tok or tok.startswith("//"):
                continue
            name = re.split(r"[(\s]", tok)[0]
            if re.fullmatch(r"[A-Z]\w*", name):
                members.append(name)

    eq_ops = []
    eq_tostring = 0
    for rel, pkg, lines, text in files:
        ls = text.splitlines()
        for i, line in enumerate(ls):
            if "operator func ==" in line:
                eq_ops.append(f"{rel}:{i+1}")
                if any("toString()" in ls[j] for j in range(i + 1, min(i + 4, len(ls)))):
                    eq_tostring += 1

    # 工厂 switch 的 case 数（Step 4 registry 化的基线）
    factories = {
        "adapter/parser.cj": "出站协议工厂",
        "adapter/outboundgroup/parser.cj": "策略组工厂",
        "listener/inbound/parse.cj": "入站工厂",
        "rules/parser.cj": "规则工厂",
    }
    factory_cases = {}
    for f, desc in factories.items():
        p = os.path.join(root, "src", f)
        if os.path.exists(p):
            t = read(p)
            factory_cases[f] = {
                "desc": desc,
                "case_lines": len(re.findall(r"^\s*case\s+", t, re.M)),
                "string_cases": len(re.findall(r'case\s+"', t)),
            }

    # AdapterType 成员 ↔ 出站工厂 case 的映射（Step 4 registry 化的对账基线）
    CASE2AT = {
        "direct": "Direct", "dns": "Dns", "reject": "Reject", "rematch": "Rematch",
        "socks5": "Socks5", "vmess": "Vmess", "ss": "Shadowsocks", "vless": "Vless",
        "http": "Http", "trojan": "Trojan", "trusttunnel": "TrustTunnel",
        "anytls": "AnyTLS", "snell": "Snell", "tuic": "Tuic",
        "hysteria2": "Hysteria2", "hy2": "Hysteria2",
        "shadowsocksr": "ShadowsocksR", "ssr": "ShadowsocksR",
        "ssh": "Ssh", "gost-relay": "GostRelay", "gostrelay": "GostRelay",
    }
    case_strings = []
    unknown_cases = []
    p = os.path.join(root, "src/adapter/parser.cj")
    if os.path.exists(p):
        for line in read(p).splitlines():
            if re.match(r"^\s*case\s+\"", line):
                for s in re.findall(r'"([\w-]+)"', line):
                    case_strings.append(s)
                    if s not in CASE2AT:
                        unknown_cases.append(s)
    implemented = sorted({CASE2AT[s] for s in case_strings if s in CASE2AT})
    unimplemented = sorted(set(members) - set(implemented))

    # G3 对外可见名（改名必须保持不变）
    def grep_first(rel, pat):
        p = os.path.join(root, "src", rel)
        if not os.path.exists(p):
            return None
        for i, line in enumerate(read(p).splitlines(), 1):
            if re.search(pat, line):
                return f"{rel}:{i}:{line.strip()}"
        return None

    names = {
        "hello": grep_first("hub/route/route.cj", r'add\("hello"'),
        "path_name": grep_first("constant/path.cj", r'\bName\s*[:=]\s*String\("mihomo"\)|let Name'),
        "version_name": grep_first("constant/version.cj", r"MihomoName"),
        "banner": grep_first("hub/entry/entry.cj", r'println\("Mihomo Meta'),
        "tt_appname": grep_first("transport/trusttunnel/trusttunnel.cj", r"ttAppName"),
    }

    head = subprocess.run(["git", "-C", root, "rev-parse", "--short", "HEAD"],
                          capture_output=True, text=True).stdout.strip()
    branch = subprocess.run(["git", "-C", root, "rev-parse", "--abbrev-ref", "HEAD"],
                            capture_output=True, text=True).stdout.strip()
    dirty = bool(subprocess.run(["git", "-C", root, "status", "--porcelain"],
                                capture_output=True, text=True).stdout.strip())

    # G1 前置：Array<T> 就地写审计（赋值/切片共享元素存储，不拷贝 ⇒ 就地写即全局污染）
    RE_IDXW = re.compile(
        r"^\s*(?!//)[\w.\[\]()]+\[[^\[\]]+\]\s*=(?!=|>|\+|\-|\*|/|%)")
    idx_writes = []
    for rel, pkg, lines, text in files:
        if module_of(pkg) in CTL_SIDE:
            continue
        for i, line in enumerate(text.splitlines(), 1):
            if RE_IDXW.search(line):
                idx_writes.append(f"{rel}:{i}:{line.strip()[:90]}")

    # 关键热点文件单独计数（Step 2/3 的"只减不增"白名单粒度到文件）
    hot = ["src/tunnel/tunnel.cj", "src/tunnel/connection.cj",
           "src/tunnel/statistic/statistic.cj"]
    hot_locks = {}
    for h in hot:
        p = os.path.join(root, h)
        hot_locks[h] = len(RE_LOCK.findall(read(p))) if os.path.exists(p) else 0

    # §3.3 的验收对象不是「哪个文件写了 .lock()」，而是「数据面还在不在调带锁容器的阻塞接口」。
    # statistic.cj:125 MakeSnapshot 的持锁 Range，锁数记在 common/xsync/map.cj 头上
    # （hot_locks["src/tunnel/statistic/statistic.cj"] = 0），所以只比 lock_total 会出两种假象：
    #   假绿——调用点全清了，库里的 .lock() 一行没动，总数不变；
    #   假优化——反过来把库里的锁删了（或换掉实现），总数降了但热路径还在 O(N) Range。
    # 这里按**调用点**归因，并单独盯库内锁数与 Range 的持锁语义。
    RE_XVAR = re.compile(r"\b(\w+)\s*=\s*xsync\.New\s*<")
    RE_XCALL = re.compile(r"\b(\w+)\.(Range|Size|Clear|Store|Load|LoadOrStore|LoadAndStore|"
                          r"LoadOrStoreFn|LoadOrCompute|Compute|LoadAndDelete|Delete|ToPlainMap)\s*\(")
    xsites = []      # 带行号，只给人看
    xcnt = {}        # 不带行号 + 计数，判据走这个：任何上文插入都会平移行号，
                     # 拿行号做集合差会把"没新增调用点"判成新增（nc8 首次自证就是假红 5 处）
    for rel, pkg, _fl, text in files:
        vars_ = set(RE_XVAR.findall(text))
        if not vars_:
            continue
        for i, line in enumerate(text.splitlines(), 1):
            for m in RE_XCALL.finditer(line):
                if m.group(1) in vars_:
                    xsites.append(f"{rel}:{i}:{m.group(1)}.{m.group(2)}")
                    tok = f"{rel}:{m.group(1)}.{m.group(2)}"
                    xcnt[tok] = xcnt.get(tok, 0) + 1
    xfiles = {}
    for s_ in xsites:
        f_ = s_.split(":")[0]
        xfiles[f_] = xfiles.get(f_, 0) + 1
    xlib = "src/common/xsync/map.cj"
    lib = {"file": xlib,
           "locks": len(RE_LOCK.findall(read(os.path.join(root, xlib)))) if os.path.exists(os.path.join(root, xlib)) else -1,
           "range_shards": len(re.findall(r"for \(i in 0\.\.16\)", read(os.path.join(root, xlib)))) if os.path.exists(os.path.join(root, xlib)) else -1}

    # S1 哨兵：9 处 FQN 反射向量在 verify 里是否有覆盖（改名后静默退化只能靠这些面兜住）
    verify_src = os.path.join(os.path.dirname(os.path.abspath(root)), "verify", "src")
    vectors = {"JsonNull": r"\bJsonNull\b", "RawJson": r"\bRawJson\b",
               "OptVal": r"\bOptVal\b", "OrderedMap": r"\bOrderedMap\b",
               "netip.Prefix": r"\bPrefix\b", "netip.Addr": r"\bAddr\b"}
    fqn_cov = {}
    if os.path.isdir(verify_src):
        vtexts = [(f, read(os.path.join(verify_src, f)))
                  for f in os.listdir(verify_src) if f.endswith(".cj")]
        for k, pat in vectors.items():
            hits = sorted({f for f, t in vtexts if re.search(pat, t)})
            fqn_cov[k] = {"files": len(hits), "sample": hits[:6]}
    else:
        fqn_cov = {"_error": f"verify src not found: {verify_src}"}

    # 下界断言（工单 #112①）：改名后若忘了传 --prefix，包数/包边会**归零**，而 judge 里
    # 「pkg_edges 不得增加」「boundary_violations 必须为空」这类判据一遇到 0 就自动通过 ⇒ 假绿。
    # 宁可在这里响亮地死掉，也不让 0 进 facts。
    if not files:
        sys.exit(f"FATAL {root} 下没扫到任何 .cj ⇒ 路径/分支不对，不许出 facts")
    if len(known) == 0 or len(edges) == 0:
        sys.exit(f"FATAL packages={len(known)} pkg_edges={len(edges)}（源文件 {len(files)} 个）"
                 f"：前缀 {PREFIX!r} 下采不到包边 ⇒ 多半是改名没带 --prefix（#112①）")

    out = {
        "head": head, "branch": branch, "dirty": dirty,
        "files": len(files), "lines": total_lines, "packages": len(known),
        "unmapped_packages": sorted(p for p in known if module_of(p) == "UNMAPPED"),
        "pkg_edges": len(edges),
        # Step 3 割求解器（mas.py / mas_abl.py / recut3.py）的唯一输入。此前这两键靠一次性 heredoc
        # 补进 facts.full.json，换个人按工单重跑会直接 KeyError ⇒ 归位到采集层（坑 544）。
        "pkg_edge_list": [[a, b, c] for (a, b), c in sorted(edges.items())],
        "pkg_module": {p: module_of(p) for p in sorted(known)},
        "module_edges": {f"{a}->{b}": v for (a, b), v in sorted(mod_edges.items())},
        "boundary_violations": sorted(violations),
        "lock_total": lock_total,
        "lock_by_module": dict(sorted(lock_by_module.items(), key=lambda kv: -kv[1])),
        "lock_top_files": sorted(lock_by_file.items(), key=lambda kv: -kv[1])[:15],
        "mutex_total": mutex_total,
        "lock_files_data": sorted(
            [(f, n) for f, n in lock_by_file.items() if n], key=lambda kv: -kv[1]),
        "hot_locks": hot_locks,
        "xsync_call_sites": sorted(xsites),
        "xsync_calls_map": dict(sorted(xcnt.items())),
        "xsync_call_total": len(xsites),
        "xsync_call_by_file": dict(sorted(xfiles.items(), key=lambda kv: (-kv[1], kv[0]))),
        "xsync_lib": lib,
        "array_index_writes_data": len(idx_writes),
        "array_index_writes_sites": idx_writes,
        "schema_imports_from_data": sorted({f"{m}->{d}" for m, d, _ in schema_from_data}),
        "schema_import_sites_from_data": len(schema_from_data),
        "schema_files_from_data": sorted({r for _, _, r in schema_from_data}),
        "fqn_reflection_sites": sorted(set(fqn_sites)),
        "fqn_vector_verify_coverage": fqn_cov,
        "adapter_type_members": len(members),
        "adapter_type_list": members,
        "adapter_type_implemented": implemented,
        "adapter_type_unimplemented": unimplemented,
        "outbound_case_strings": sorted(set(case_strings)),
        "outbound_case_unknown": sorted(set(unknown_cases)),
        "eq_ops": len(eq_ops),
        "eq_ops_tostring": eq_tostring,
        "factory_cases": factory_cases,
        "visible_names": names,
    }
    print(json.dumps(out, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
