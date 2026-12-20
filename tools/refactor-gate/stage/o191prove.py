#!/usr/bin/env python3
"""F1/F2/F3 三个洞的实弹证明：拿真 tunnel.cj 造三个退化形状，
分别用旧尺（order191.py）与新尺（verify_pair191.py 的配平口径）量，看谁漏。"""
import os
import subprocess
import sys
import tempfile

SRC = "/home/zen/MiaoMeng/miaomeng/src/tunnel/tunnel.cj"
G = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "gate")
W = os.path.join(tempfile.mkdtemp(prefix="o191pair."), "work")
orig = open(SRC, errors="replace").read()
old = """    configMux.lock()
    state.mode = m
    let snap = snapNowLocked(state)
    configMux.unlock()
    publishSnapshot(snap)
"""
assert orig.count(old) == 1, "SetMode 锚不唯一"
muts = {
    # F1：真 unlock 删掉，换成块注释伪装（编译通过、行为=持锁发布）
    "f1-block": """    configMux.lock()
    state.mode = m
    let snap = snapNowLocked(state)
    /* configMux.unlock() */
    publishSnapshot(snap)
""",
    # F2：真 unlock 挪进 publish 行的行尾注释（同样等于持锁发布）
    "f2-trailing": """    configMux.lock()
    state.mode = m
    let snap = snapNowLocked(state)
    publishSnapshot(snap) // configMux.unlock()
""",
    # F3：早开早关 ⇒ snap 实际在锁外拍（撕裂读），另起一对锁凑"历史上 lock 过"
    "f3-outside": """    configMux.lock()
    state.mode = m
    configMux.unlock()
    let snap = snapNowLocked(state)
    configMux.lock()
    configMux.unlock()
    publishSnapshot(snap)
""",
}
os.makedirs(W, exist_ok=True)
rows = []
for tag, new in muts.items():
    p = os.path.join(W, f"tunnel.{tag}.cj")
    with open(p, "w", encoding="utf-8") as f:
        f.write(orig.replace(old, new))
    o = subprocess.run([sys.executable, os.path.join(G, "order191.py"), p], capture_output=True, text=True)
    n = subprocess.run([sys.executable, os.path.join(os.path.dirname(os.path.abspath(__file__)), "o191pair.py"), p], capture_output=True, text=True)
    rows.append((tag, o.returncode, n.returncode,
                 [l for l in o.stdout.splitlines() if l.startswith("[BAD]")],
                 [l for l in n.stdout.splitlines() if l.startswith("[BAD]")]))
    print(f"== {tag}: 旧尺 rc={o.returncode}（0=绿） 新尺 rc={n.returncode}")
    for l in rows[-1][3]:
        print("   旧尺: " + l[:120])
    for l in rows[-1][4]:
        print("   新尺: " + l[:120])
漏 = [t for t, orc, _, _, _ in rows if orc == 0]
print("\n结论：旧尺漏掉的退化形状 =", 漏 if 漏 else "无（洞不存在）",
      "；新尺对三形全红 =", all(r[2] != 0 for r in rows))
