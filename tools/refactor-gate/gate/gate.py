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

# 剥离器与采集器同目录、同版本入库（#161 产物）。缺失必须响亮地死：
# 退回"整行原文正则"就是把注释/串里的诱饵算成命中（真树 16 行，#161 §四）。
sys.path.insert(0, GATE)
from lex_strip import strip_cj  # noqa: E402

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
    # 下界断言要**早于**任何按 root 拼出来的单件读取（G2 的 src/constant/adapters.cj 在 :156）。
    # 否则 root 传错时崩在 read() 的 traceback 里，看不到"路径/分支不对"这句话（#164 首跑实测）。
    if not files:
        sys.exit(f"FATAL {root} 下没扫到任何 .cj ⇒ 路径/分支不对，不许出 facts")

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

    # **词法口径统一（#165 J 臂现形）**：所有"行级正则判据"一律吃 strip_cj 之后的文本。
    # 此前 lock_total / xsync_* / idx_writes 吃的是原文，注释与串里的 `.lock(` 会被算成命中 ⇒
    # 谁在注释里写一句"这里以前是 mux.lock() 里 Dial"，门禁就红（teeth165 J 臂实测 +4）。
    # 真树上 raw 与 code 口径逐键同值（#161 §四：lock 730/730/730），故本次换口径**不产生基线漂移**；
    # `RE_FQN` 例外——它数的正是字符串字面量里的 FQN（剥掉串就没得数），继续吃原文。
    code = {}
    removed_ranges = 0
    for rel, _pkg, _lines, text in files:
        c, rm = strip_cj(text)
        code[rel] = c
        removed_ranges += len(rm)

    edges = {}      # (from,to) -> count
    lock_total = 0
    lock_by_module = {}
    lock_by_file = {}
    mutex_total = 0
    fqn_sites = []
    schema_from_data = []
    for rel, pkg, lines, text in files:
        mod = module_of(pkg)
        for line in code[rel].splitlines():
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
        n = len(RE_LOCK.findall(code[rel]))
        if n:
            lock_total += n
            lock_by_module[mod] = lock_by_module.get(mod, 0) + n
            lock_by_file[rel] = n
        mutex_total += len(RE_MUTEX.findall(code[rel]))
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
        raw = text.splitlines()          # 命中判定吃剥离后文本，展示片段吃原文（串/注释剥掉就没法看了）
        for i, line in enumerate(code[rel].splitlines(), 1):
            if RE_IDXW.search(line):
                idx_writes.append(f"{rel}:{i}:{raw[i - 1].strip()[:90]}")

    # R3（红线③：数据面内部禁跨进程 IPC）+ #165 的采集口径：`code[rel]` 在上面已剥好，这里直接取用
    # （#161 实测 raw 行级口径在今天的真树上就会红 16 行，全部活在注释/串里；而"见 // 截断"的
    # 朴素修法反过来会吃掉真代码 `route.cj:402` 的 `Get("/ui/*", …)`）。
    # 判据符号集：只取"起进程 / 共享内存 / 管道 / fork"这类真跨进程原语。
    # 两条**明确排除**（#161 §四 口径定案，坑 626 同名串台）：
    #   `\bProcess\(` —— 真代码 12 条命中全是 sniffer/规则处理的同名方法，与"起进程"无关；
    #   裸 `socket(` —— listener/redir/udp.cj 那 3 条是 TProxy 建 socket，现树合法且必要。
    # 模式串随 facts 一起交出（坑 623：凡计数须附提取式，换人重跑不必翻源码）。
    RE_IPC = re.compile(r"\b(socketpair|mkfifo|shmget|shmat|flock|pipe2|popen|execve|fork|"
                        r"spawnProcess|syscall\.\w*Exec)\b")
    ipc_sites = []
    ipc_by_file = {}
    for rel, pkg, _lines, text in files:
        if module_of(pkg) in CTL_SIDE:      # 红线③只管数据面内部
            continue
        raw = text.splitlines()             # 同上：判定吃剥离后文本，展示吃原文
        for i, line in enumerate(code[rel].splitlines(), 1):
            for m in RE_IPC.finditer(line):
                ipc_sites.append(f"{rel}:{i}:{raw[i - 1].strip()[:90]}")
                ipc_by_file[rel] = ipc_by_file.get(rel, 0) + 1

    # #165 R2 侧的 `S_lockdial`：持锁跨网络拨号（守挂账 #106：tunnel.cj 的 matchRules 持锁 DialContext）。
    # 口径三条，都是被 #161 与 nc8 咬过之后定的：
    #   ① 只在**剥离后文本**上算（注释里写的 `// 占位：未来 FFI socket(2)` 不算形）；
    #   ② 状态机是"函数作用域内 lock→Dial→unlock"的**近似**，不是别名分析；换函数即复位
    #      （`defer unlock` 那种隐式释放按"整个函数后半段都持锁"处理，宁紧勿松）；
    #   ③ 判据用**归一化站点串**（file + 空白折叠后的代码片段），不用行号——任何上文插入都会平移行号，
    #      拿行号做集合差会把"没新增持锁拨号"判成新增（`xsync_calls_map` 同款坑，nc8 首次自证假红 5 处）。
    RE_FUNC = re.compile(r"^\s*(?:public|private|internal|protected|static|final|\s)*"
                         r"(?:operator\s+)?func\s+[\w.<>]+\s*\(")
    RE_DIAL = re.compile(r"\bDial[A-Za-z_]*\s*\(|\B\.Dial\s*\(")
    RE_UNLOCK = re.compile(r"\.unlock\s*\(")
    ld_sites = []       # 带行号，给人看
    ld_map = {}         # 归一化键 + 计数，判据走这个
    ld_files = {}
    for rel, pkg, _lines, text in files:
        if module_of(pkg) in CTL_SIDE:
            continue                       # 控制面允许同步等外部（红线①②管的是数据面热路径）
        raw = text.splitlines()            # 展示片段吃原文，判定键吃剥离后文本
        held, hold_at = False, 0
        for i, line in enumerate(code[rel].splitlines(), 1):
            if RE_FUNC.match(line):
                held, hold_at = False, 0   # 跨函数不复用持锁状态
            if held and RE_DIAL.search(line):
                snip = line.strip()[:90]
                ld_sites.append(f"{rel}:{hold_at}->{i}:{raw[i - 1].strip()[:90]}")
                tok = f"{rel}:{re.sub(r'\s+', '', snip)}"
                ld_map[tok] = ld_map.get(tok, 0) + 1
                ld_files[rel] = ld_files.get(rel, 0) + 1
            if RE_LOCK.search(line):
                held, hold_at = True, i
            elif RE_UNLOCK.search(line):
                held, hold_at = False, 0

    # 关键热点文件单独计数（Step 2/3 的"只减不增"白名单粒度到文件）
    hot = ["src/tunnel/tunnel.cj", "src/tunnel/connection.cj",
           "src/tunnel/statistic/statistic.cj"]
    hot_locks = {}
    for h in hot:
        hot_locks[h] = len(RE_LOCK.findall(code[h])) if h in code else 0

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
        vars_ = set(RE_XVAR.findall(code[rel]))
        if not vars_:
            continue
        for i, line in enumerate(code[rel].splitlines(), 1):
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
    xl = code.get(xlib, "")
    lib = {"file": xlib,
           "locks": len(RE_LOCK.findall(xl)) if xl else -1,
           "range_shards": len(re.findall(r"for \(i in 0\.\.16\)", xl)) if xl else -1}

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
    # 宁可在这里响亮地死掉，也不让 0 进 facts。（"没扫到任何 .cj" 那条已前移到 :91，早于 G2 的单件读取）
    if len(known) == 0 or len(edges) == 0:
        sys.exit(f"FATAL packages={len(known)} pkg_edges={len(edges)}（源文件 {len(files)} 个）"
                 f"：前缀 {PREFIX!r} 下采不到包边 ⇒ 多半是改名没带 --prefix（#112①）")
    # 同族的下界断言：剥离器若没生效（导入到旧副本 / 状态机退化成恒等），R3 与 #165 就会拿
    # raw 口径出 facts —— 那正是 #161 量出来的 16 行假红源。宁可死掉，不让 0 或伪 0 进 facts。
    if len(code) != len(files) or removed_ranges == 0:
        sys.exit(f"FATAL 剥离产出异常：stripped={len(code)}/{len(files)} removed_ranges="
                 f"{removed_ranges} ⇒ strip_cj 未生效，不许出 facts")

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
        # R2 棘轮（红线②）要用"哪些模块算控制面侧"这个集合做方向判定。写死在 judge.py 里会变成
        # 两处口径各自漂移 ⇒ 由采集层随 facts 一起交出去（#163）。
        "ctl_side": sorted(CTL_SIDE),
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
        # R3（红线③）零基线哨兵：**只在剥离后文本上算**，scope = 数据面（剔除 ctl_side）。
        "ipc_sites": sorted(ipc_sites),
        "ipc_total": len(ipc_sites),
        "ipc_by_file": dict(sorted(ipc_by_file.items(), key=lambda kv: (-kv[1], kv[0]))),
        "ipc_pattern": RE_IPC.pattern,
        "lex_stripped_files": len(code),
        "lex_removed_ranges": removed_ranges,
        # #165：持锁跨网络拨号（归一化站点为判据，行号只进 sites 供人读）
        "lockdial_sites": ld_sites,
        "lockdial_total": len(ld_sites),
        "lockdial_map": dict(sorted(ld_map.items())),
        "lockdial_by_file": dict(sorted(ld_files.items(), key=lambda kv: (-kv[1], kv[0]))),
        "lockdial_pattern": [RE_LOCK.pattern, RE_DIAL.pattern, RE_UNLOCK.pattern],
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
