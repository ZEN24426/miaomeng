#!/usr/bin/env python3
"""静态腿的反向对照（NC）：注入已知违规，门禁必须变红；随后还原并逐字节校验 sha。

锚点按 strip 后整行匹配（要求恰好命中 1 次），mode = before | after | replace；
注入行自动继承锚点缩进。纪律沿用本仓台架：还原后 sha 必须与原始一致，否则 FATAL。
用法：nc_static.py apply <ncN> | restore <ncN|all> | status
"""
import hashlib
import os
import shutil
import sys

ROOT = os.environ.get("ROOT", "/home/zen/MiaoMeng/miaomeng")
STORE = "/home/zen/cjtmp/gate/out/nc"

# name: (相对路径, 锚点行, mode, [注入行])
NC = {
    # G1：新增一条 数据面 -> 控制面 的 import 边
    "nc1": ("src/tunnel/tunnel.cj", "import mihomo.component.loopback", "after",
            ["import mihomo.config"]),
    # G1：新增一次 .lock()（总数 + 单文件双红）
    "nc2": ("src/tunnel/connection.cj", "private let capacity: Int64", "after",
            ["private let nc2Mux = Mutex()", "",
             "public func nc2Probe(): Unit {", "    nc2Mux.lock()",
             "    nc2Mux.unLock()", "}"]),
    # G1：新增一处下标就地写（Array 赋值/切片共享存储 => 全局污染）
    "nc3": ("src/rules/common/domain.cj",
            "return (ToLower(metadata.RuleHost()) == domainV, adapterV)", "before",
            ["let nc3Hosts: Array<String> = [domainV]",
             'nc3Hosts[0] = "nc.example"']),
    # G2：工厂出现映射表外的 case
    "nc4": ("src/adapter/parser.cj", 'case "ssh" =>', "replace",
            ['case "ssh" | "nc-fake-proto" =>']),
    # G2：新增一个 toString 实现的 ==
    "nc5": ("src/constant/adapters.cj",
            "public let DefaultTCPTimeout: Duration = dialer.DefaultTCPTimeout", "before",
            ["class NC5Key {", '    var v: String = ""',
             "    public override func toString(): String {",
             "        return this.v", "    }",
             "    public operator func ==(other: NC5Key): Bool {",
             "        return toString() == other.toString()", "    }",
             "}", ""]),
    # G3：改动对外可见名
    "nc6": ("src/hub/route/route.cj", 'm.add("hello", "mihomo")', "replace",
            ['m.add("hello", "mutsumi")']),
    # G1/§3.3：新增一处带锁容器（xsync）调用点 —— lock_total 不变，只有调用点归因能抓到
    "nc8": ("src/tunnel/statistic/statistic.cj",
            "let connections = xsync.New<String, Tracker>()", "after",
            ["let nc8Map = xsync.New<String, Int64>()",
             "public func nc8Probe(): Bool {",
             "    return nc8Map.Range({ _: String, v: Int64 => v > 0 })", "}"]),
    # G3：新增一处 FQN 字符串反射（改名后静默失效）
    "nc7": ("src/tunnel/tunnel.cj", "let configMux = Mutex()", "after",
            ['let nc7FqnRef = "mihomo.common.json.RawJson"']),
}


def sha(p):
    return hashlib.sha256(open(p, "rb").read()).hexdigest()[:12]


def applied(name):
    return os.path.exists(os.path.join(STORE, name + ".orig"))


def apply(name):
    rel, anchor, mode, extra = NC[name]
    p = os.path.join(ROOT, rel)
    if applied(name):
        print(f"FATAL {name} 已注入（先 restore）")
        return 1
    lines = open(p, encoding="utf-8").read().splitlines(True)
    hits = [i for i, l in enumerate(lines) if l.strip() == anchor]
    if len(hits) != 1:
        print(f"FATAL {name} 锚点命中 {len(hits)} 次（要求恰好 1）：{anchor[:50]}")
        return 1
    i = hits[0]
    indent = lines[i][:len(lines[i]) - len(lines[i].lstrip())]
    block = [(indent + x + "\n") if x else "\n" for x in extra]
    os.makedirs(STORE, exist_ok=True)
    shutil.copy2(p, os.path.join(STORE, name + ".orig"))
    with open(os.path.join(STORE, name + ".sha"), "w") as f:
        f.write(sha(p) + " " + rel + "\n")
    if mode == "after":
        lines[i + 1:i + 1] = block
    elif mode == "before":
        lines[i:i] = block
    else:
        lines[i:i + 1] = block
    open(p, "w", encoding="utf-8").write("".join(lines))
    orig = open(os.path.join(STORE, name + ".sha")).read().split()[0]
    print(f"{name} applied -> {rel} 锚点[{anchor[:34]}] mode={mode} sha {orig} -> {sha(p)}")
    return 0


def restore(name):
    rel = NC[name][0]
    p = os.path.join(ROOT, rel)
    if not applied(name):
        print(f"{name} 未注入，跳过")
        return 0
    shutil.copy2(os.path.join(STORE, name + ".orig"), p)
    want = open(os.path.join(STORE, name + ".sha")).read().split()[0]
    got = sha(p)
    if got != want:
        print(f"FATAL {name} 还原后 sha 不符：期望 {want} 实为 {got}（{rel}）")
        return 1
    os.remove(os.path.join(STORE, name + ".orig"))
    os.remove(os.path.join(STORE, name + ".sha"))
    print(f"{name} restored {rel} sha {got} OK")
    return 0


def status():
    for n in NC:
        rel = NC[n][0]
        print(f"{n:4} {rel:36} applied={applied(n)} sha={sha(os.path.join(ROOT, rel))}")


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "status"
    arg = sys.argv[2] if len(sys.argv) > 2 else "all"
    if cmd == "apply":
        sys.exit(apply(arg))
    if cmd == "restore":
        rc = 0
        for n in (NC if arg == "all" else [arg]):
            rc |= restore(n)
        sys.exit(rc)
    status()
