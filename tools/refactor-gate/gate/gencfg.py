#!/usr/bin/env python3
"""生成 G8 洪流 / G7 风暴所需配置（全部只监听 127.0.0.1，纯本机台架）。

flood.yaml      : MATCH -> select 组 -> DIRECT，带 external-controller（合法基线）
legal_a/b.yaml  : 与 flood.yaml 等价但字段有差异（log-level / unified-delay / 注释）
bad_*.yaml      : 4 类非法载荷（未知代理类型 / 组引用环 / YAML 语法错 / 字段类型错）
storm.yaml      : 50 个 url-test/fallback 组 × 4 个指向黑洞端口的代理
"""
import os

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "cfg")
os.makedirs(OUT, exist_ok=True)

EC = "external-controller: 127.0.0.1:19090"
MIX = "mixed-port: 18902"
ALLOW = "allow-lan: false"
PROFILE = "profile:\n  store-selections: true"

FLOOD = f"""{MIX}
{ALLOW}
log-level: info
unified-delay: true
{EC}
{PROFILE}
proxies:
  - name: ss-1
    type: ss
    server: 127.0.0.1
    port: 18971
    cipher: aes-256-gcm
    password: gate
  - name: ss-2
    type: ss
    server: 127.0.0.1
    port: 18972
    cipher: aes-256-gcm
    password: gate
proxy-groups:
  - name: G1
    type: select
    proxies: [ss-1, DIRECT]
rules:
  - MATCH,G1
"""

LEGAL_A = FLOOD.replace("log-level: info", "log-level: debug")
LEGAL_B = FLOOD.replace("unified-delay: true", "unified-delay: false")
BAD_TYPE = FLOOD.replace("    type: ss\n    server: 127.0.0.1\n    port: 18971",
                         "    type: nc-not-a-real-protocol\n    server: 127.0.0.1\n    port: 18971")
BAD_CYCLE = FLOOD.replace("""  - name: G1
    type: select
    proxies: [ss-1, DIRECT]""",
                          """  - name: G1
    type: select
    proxies: [G2]
  - name: G2
    type: select
    proxies: [G1]""")
BAD_SYNTAX = FLOOD + "\n  - broken: [unclosed\n"
BAD_FIELD = FLOOD.replace("    port: 18971", "    port: not-a-number")

files = {"flood.yaml": FLOOD, "legal_a.yaml": LEGAL_A, "legal_b": LEGAL_B,
         "bad_type.yaml": BAD_TYPE, "bad_cycle.yaml": BAD_CYCLE,
         "bad_syntax.yaml": BAD_SYNTAX, "bad_field.yaml": BAD_FIELD}
for name, body in files.items():
    p = os.path.join(OUT, name if name.endswith(".yaml") else name + ".yaml")
    open(p, "w").write(body)

# G7 风暴：50 组 × 4 代理，全部指向 127.0.0.1:18981（由 accept-counter 占据）
groups = []
proxies = []
for g in range(50):
    typ = "url-test" if g % 2 == 0 else "fallback"
    names = [f"p{g}_{i}" for i in range(4)]
    for nm in names:
        proxies.append(f"  - name: {nm}\n    type: socks5\n    server: 127.0.0.1\n"
                       f"    port: 18981\n    udp: false")
    groups.append(f"  - name: grp{g}\n    type: {typ}\n    url: http://127.0.0.1:18911/\n"
                  f"    interval: 5\n    lazy: false\n    tolerance: 30\n"
                  f"    proxies: [{', '.join(names)}]")
rules = "\n".join(f"  - DST-PORT,{7000 + i},grp{i}" for i in range(50))
STORM = f"""{MIX}
{ALLOW}
log-level: info
{EC}
proxies:
{chr(10).join(proxies)}
proxy-groups:
{chr(10).join(groups)}
rules:
{rules}
  - MATCH,DIRECT
"""
open(os.path.join(OUT, "storm.yaml"), "w").write(STORM)

# G11/G10：http 入站（绝对 URI + CONNECT 都走 tunnel 选路），规则全 DIRECT
LOAD = f"""port: 18999
{MIX}
{ALLOW}
log-level: info
{EC}
{PROFILE}
rules:
  - MATCH,DIRECT
"""
open(os.path.join(OUT, "load.yaml"), "w").write(LOAD)
open(os.path.join(OUT, "log_info.yaml"), "w").write(LOAD)
open(os.path.join(OUT, "log_debug.yaml"), "w").write(LOAD.replace("log-level: info",
                                                                  "log-level: debug"))

# G12 对拍：两侧同一份配置，只差监听端口（键必须是上游 Go 也认的，否则比的是配置宽容度）
ORACLE = """mixed-port: {mix}
allow-lan: false
log-level: info
unified-delay: true
external-controller: 127.0.0.1:{ec}
proxies:
  - name: ss-1
    type: ss
    server: 127.0.0.1
    port: 18971
    cipher: aes-256-gcm
    password: gate
  - name: ss-2
    type: ss
    server: 127.0.0.1
    port: 18972
    cipher: aes-256-gcm
    password: gate
proxy-groups:
  - name: G1
    type: select
    proxies: [ss-1, ss-2, DIRECT]
  - name: G2
    type: select
    proxies: [G1, REJECT]
rules:
  - MATCH,G1
"""
open(os.path.join(OUT, "oracle_go.yaml"), "w").write(ORACLE.format(mix=18922, ec=19091))
open(os.path.join(OUT, "oracle_cj.yaml"), "w").write(ORACLE.format(mix=18902, ec=19090))
print("cfg ->", ", ".join(sorted(os.listdir(OUT))))
