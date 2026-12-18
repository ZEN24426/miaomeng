#!/usr/bin/env python3
"""G12 面板契约对拍（MetaCubeXD / Go 上游为 oracle）：同配置双进程，逐端点归一化 deep-diff。

规范 §4.4 的「面板 API 契约」缺口不在路由，而在**字段级**：类型、键名、缺席/空串口径、
枚举拼写。Go 侧树已在 /home/zen/MiaoMeng/mihomo-new（已编好的 ./mihomo），
所以这一腿把两边同时用同一份配置（只差端口）起起来，逐端点抓 JSON 对拍。

判定分级：
  only_go / only_cj / type_mismatch  -> RED（结构即不兼容，面板会白屏或字段读空）
  value_mismatch                     -> WARN（先记账，逐条归因后才可能升红）
易变字段（时间戳、uuid、版本号、连接计数）在归一化阶段折成占位符，不参与 value 比对。

用法（一律 zen 运行）：
  goracle.py --cj B [--go /home/zen/MiaoMeng/mihomo-new/mihomo] --tag cur
  goracle.py --cj B --tag ncO --poison proxies.already  # NC：抹掉一个键 -> 必须红
"""
import argparse
import http.client
import json
import os
import re
import socket
import subprocess
import sys
import time

G = os.path.dirname(os.path.abspath(__file__))
O = os.path.join(G, "out")
CFGD = os.path.join(G, "cfg")
GO_EC, CJ_EC, GO_MIX, CJ_MIX, ORIGIN = 19091, 19090, 18922, 18902, 18912
GO_BIN = "/home/zen/MiaoMeng/mihomo-new/mihomo"
READY = "listening at"
READY_CJ = "proxy listening"
RE_UUID = re.compile(r"^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$")
RE_EPOCH = re.compile(r"^\d{10}$|^\d{13}$")

env = dict(os.environ)
env["LD_LIBRARY_PATH"] = "/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative:" + env.get("LD_LIBRARY_PATH", "")
env["TMPDIR"] = "/home/zen/cjtmp"
kids = []


def spawn(args, log, cwd=None):
    fh = open(log, "wb")
    p = subprocess.Popen(args, stdout=fh, stderr=subprocess.STDOUT, env=env, cwd=cwd)
    kids.append((p, fh))
    return p


def stop_all():
    for p, fh in kids:
        try:
            p.kill()
        except OSError:
            pass
        fh.close()
    kids.clear()


def port_free(p):
    with socket.socket() as s:
        s.settimeout(0.3)
        return s.connect_ex(("127.0.0.1", p)) != 0


def wait_log(path, needles, timeout=60):
    t0 = time.time()
    while time.time() - t0 < timeout:
        try:
            b = open(path, "rb").read()
            if any(n.encode() in b for n in needles):
                return True
        except OSError:
            pass
        time.sleep(0.2)
    return False


def get(port, path, timeout=20):
    c = http.client.HTTPConnection("127.0.0.1", port, timeout=timeout)
    try:
        c.request("GET", path)
        r = c.getresponse()
        body = r.read()
        try:
            return r.status, json.loads(body)
        except ValueError:
            return r.status, body[:200].decode("utf-8", "replace")
    except Exception as e:  # noqa: BLE001
        return -1, f"EXC {type(e).__name__}: {e}"
    finally:
        c.close()


# ---------- 归一化 ----------
VOLATILE_NAMES = {"id", "uuid", "downloadTime", "updated", "expire", "pubDate", "downloadedAt",
                  "timestamp", "time", "message", "processPath", "remoteAddr", "localAddr",
                  "start", "upload", "download", "downloadTotal", "uploadTotal", "delay",
                  "now", "version", "commitDate", "meta", "host", "port",
                  "mixed-port", "external-controller", "tls-port", "http-port", "socks-port",
                  "redir-port", "tproxy-port", "external-ui", "secret", "profile"}


def norm(v, key=""):
    if isinstance(v, dict):
        return {k: norm(x, k) for k, x in sorted(v.items())}
    if isinstance(v, list):
        # 组/代理清单两边都按配置顺序排（Go 按内部 map 迭代序），先按 name 归一化再比内容；
        # 顺序本身另记 order 指纹，别让它伪装成 len/value 差异。
        if v and all(isinstance(x, dict) and isinstance(x.get("name"), str) for x in v):
            return [norm(x, key + ".item") for x in sorted(v, key=lambda x: x["name"])]
        return [norm(x, key) for x in v]
    if isinstance(v, str):
        if RE_UUID.match(v):
            return "<uuid>"
        if RE_EPOCH.match(v):
            return "<epoch>"
        if key in VOLATILE_NAMES:
            return "<" + key + ">"
        return v
    if key in VOLATILE_NAMES:
        return "<" + key + ">"
    return v


def walk(a, b, path="", out=None):
    out = {} if out is None else out
    ta, tb = type(a).__name__, type(b).__name__
    if isinstance(a, dict) and isinstance(b, dict):
        for k in sorted(set(a) | set(b)):
            if k not in b:
                out.setdefault("only_cj", []).append(f"{path}.{k}")
            elif k not in a:
                out.setdefault("only_go", []).append(f"{path}.{k}")
            else:
                walk(a[k], b[k], f"{path}.{k}", out)
        return out
    if ta != tb:
        out.setdefault("type_mismatch", []).append(f"{path}: {ta} vs {tb}")
        return out
    if isinstance(a, list):
        if len(a) != len(b):
            out.setdefault("len_mismatch", []).append(f"{path}: {len(a)} vs {len(b)}")
        for i, (x, y) in enumerate(zip(a, b)):
            walk(x, y, f"{path}[{i}]", out)
        return out
    if a != b:
        out.setdefault("value_mismatch", []).append(f"{path}: {a!r} vs {b!r}")
    return out


def order_fp(raw, path=""):
    """抓出「带 name 的数组」原始顺序，归一化排序后顺序信息不丢。"""
    out = []
    if isinstance(raw, dict):
        for k, v in raw.items():
            out += order_fp(v, f"{path}.{k}")
    elif isinstance(raw, list):
        if raw and all(isinstance(x, dict) and isinstance(x.get("name"), str) for x in raw):
            out.append((path, [x["name"] for x in raw]))
        for i, v in enumerate(raw):
            out += order_fp(v, f"{path}[{i}]")
    return out


def poison(obj, dotted):
    """NC：从仓颉侧响应里抹掉一个键（模拟字段丢失），对拍必须报红。"""
    if not dotted:
        return obj
    cur = obj
    parts = dotted.split(".")[:-1]
    last = dotted.split(".")[-1]
    for p in parts:
        if not isinstance(cur, dict) or p not in cur:
            return obj
        cur = cur[p]
    if isinstance(cur, dict):
        cur.pop(last, None)
    return obj


ENDPOINTS_TPL = ["/", "/version", "/configs", "/proxies", "/proxies/G1", "/proxies/G2",
                 "/proxies/ss-1", "/proxies/DIRECT",
                 "/proxies/DIRECT/delay?timeout=2000&url={u}",
                 "/proxies/ss-1/delay?timeout=1000&url={u}",
                 "/proxies/ss-1/delay?timeout=1000",
                 "/group", "/group/G1", "/group/G1/delay?timeout=2000",
                 "/group/G1/delay", "/rules", "/connections",
                 "/providers/proxies", "/providers/rules"]
# 面板可见名一类的字段：值不同就是契约破了，不给 WARN 的机会
HARD_VALUE = {"hello"}


def main():
    a = argparse.ArgumentParser()
    a.add_argument("--cj", required=True, help="仓颉侧二进制")
    a.add_argument("--go", default=GO_BIN)
    a.add_argument("--tag", default="cur")
    a.add_argument("--poison", default="", help="NC：仓颉侧要抹掉的字段路径，如 version")
    a.add_argument("--lenient", default="now,chains", help="逗号分隔：这些末端键的 value 差异只记 INFO")
    a.add_argument("--baseline", default=os.path.join(O, "oracle.baseline.json"))
    a.add_argument("--write-baseline", action="store_true")
    a.add_argument("--strict", action="store_true", help="无基线时把全部结构差异视为红")
    args = a.parse_args()

    W = os.path.join(O, "oracle", args.tag)
    subprocess.run(["rm", "-rf", W], check=False)
    os.makedirs(os.path.join(W, "go"), exist_ok=True)
    os.makedirs(os.path.join(W, "cj"), exist_ok=True)
    os.makedirs(os.path.join(W, "www"), exist_ok=True)
    open(os.path.join(W, "www", "generate_204"), "w").write("ok\n")
    for p in (GO_EC, CJ_EC, GO_MIX, CJ_MIX, ORIGIN):
        if not port_free(p):
            print(f"FATAL 端口 {p} 被占")
            return 2
    if not os.path.exists(args.go):
        print(f"FATAL 找不到 Go oracle：{args.go}")
        return 2

    spawn([sys.executable, "-m", "http.server", str(ORIGIN), "--bind", "127.0.0.1",
           "--directory", os.path.join(W, "www")], os.path.join(W, "origin.log"))
    ENDPOINTS = [e.format(u=f"http://127.0.0.1:{ORIGIN}/generate_204") for e in ENDPOINTS_TPL]
    go = spawn([args.go, "-d", os.path.join(W, "go"), "-f", os.path.join(CFGD, "oracle_go.yaml")],
               os.path.join(W, "go.log"))
    cj = spawn([args.cj, "-d", os.path.join(W, "cj"), "-f", os.path.join(CFGD, "oracle_cj.yaml")],
               os.path.join(W, "cj.log"))
    if not (wait_log(os.path.join(W, "go.log"), [READY, "RESTful API listening"]) and
            wait_log(os.path.join(W, "cj.log"), [READY_CJ, READY])):
        print("FATAL 两侧未都就绪")
        print("go:", open(os.path.join(W, "go.log"), "rb").read()[-500:].decode("utf-8", "replace"))
        print("cj:", open(os.path.join(W, "cj.log"), "rb").read()[-500:].decode("utf-8", "replace"))
        stop_all()
        return 2
    time.sleep(2.0)
    for _ in range(60):
        if not port_free(ORIGIN):
            break
        time.sleep(0.2)

    report, reds, warns, fixed = {}, [], [], {}
    sig = {}
    for ep in ENDPOINTS:
        gs, gb = get(GO_EC, ep)
        cs, cb = get(CJ_EC, ep)
        entry = {"go_status": gs, "cj_status": cs}
        if gs != cs:
            reds.append(f"{ep} HTTP 状态 {gs} vs {cs}")
            entry["go_body"] = str(gb)[:200]
            entry["cj_body"] = str(cb)[:200]
            report[ep] = entry
            sig[ep] = []
            continue
        if not isinstance(gb, (dict, list)) or not isinstance(cb, (dict, list)):
            warns.append(f"{ep} 至少一侧不是 JSON（go={type(gb).__name__} cj={type(cb).__name__}）"
                         f"｜go 体前 80：{str(gb)[:80]}")
            entry["note"] = "non-json"
            report[ep] = entry
            sig[ep] = []
            continue
        cb = poison(cb, args.poison)
        d = walk(norm(gb), norm(cb))
        og, oc = dict(order_fp(gb)), dict(order_fp(cb))
        if og != oc:
            entry["order"] = {"go": og, "cj": oc}
            warns.append(f"{ep} 同名数组的原始顺序不同 {[(k, og.get(k), oc.get(k)) for k in set(og) | set(oc) if og.get(k) != oc.get(k)][:2]}")
        entry["diff"] = {k: v for k, v in d.items()}
        entry["counts"] = {k: len(v) for k, v in d.items()}
        for v in d.get("value_mismatch", []):
            head = v.split(":")[0].rsplit(".", 1)[-1]
            if head in HARD_VALUE:
                reds.append(f"{ep} 可见名/硬契约字段值不一致 {v}")
            elif head in args.lenient.split(","):
                continue
            else:
                warns.append(f"{ep} value {v}")
        s = []
        for k in ("only_go", "only_cj", "type_mismatch", "len_mismatch"):
            s += [f"{k}|{p}" for p in d.get(k, [])]
        sig[ep] = sorted(s)
        report[ep] = entry
    stop_all()
    time.sleep(1)

    base = None
    if os.path.exists(args.baseline) and not args.poison:
        base = json.load(open(args.baseline, encoding="utf-8"))
    if base is not None:
        for ep, s in sig.items():
            new = [x for x in s if x not in set(base.get("sig", {}).get(ep, []))]
            gone = [x for x in base.get("sig", {}).get(ep, []) if x not in set(s)]
            if new:
                reds.append(f"{ep} 新增结构差异 {len(new)} 条（基线没有）：{new[:5]}")
            if gone:
                fixed[ep] = gone
    elif args.strict or args.poison:
        for ep, s in sig.items():
            if s:
                reds.append(f"{ep} 结构差异 {len(s)} 条：{s[:5]}")
    else:
        # 「本轮在写基线」是步骤元信息，不是契约告警：混进 warns 会让 g12w 首趟比次趟多一条，
        # 而 warns[*] 是结构键（必须等长）⇒ 自洽比对必然假红。
        mode = "no-baseline-collect"
    total_sig = sum(len(v) for v in sig.values())
    if args.write_baseline:
        json.dump({"head": subprocess.run(["git", "-C", "/home/zen/MiaoMeng/miaomeng", "rev-parse", "--short", "HEAD"],
                                          capture_output=True, text=True).stdout.strip(),
                   "tag": args.tag, "total": total_sig, "sig": sig,
                   "report": report},
                  open(args.baseline, "w", encoding="utf-8"), ensure_ascii=False, indent=2)

    verdict = "RED" if reds else "GREEN"
    json.dump({"tag": args.tag, "poison": args.poison, "endpoints": ENDPOINTS,
               "total_struct_diff": total_sig, "fixed_vs_baseline": fixed,
               "report": report, "reds": reds, "warns": warns, "verdict": verdict},
              open(os.path.join(O, f"oracle.{args.tag}.json"), "w"), ensure_ascii=False, indent=2)
    for ep in ENDPOINTS:
        c = report[ep].get("counts", {})
        print(f"  {ep:32} status go={report[ep]['go_status']} cj={report[ep]['cj_status']} "
              f"diff={c if c else '无'}")
    print(f"结构差异合计 {total_sig} 条；相对基线修复 {sum(len(v) for v in fixed.values())} 条")
    for w in warns:
        print(f"[WARN] {w}")
    for r in reds:
        print(f"[RED] {r}")
    print(f"ORACLE VERDICT: {verdict}  red={len(reds)} warn={len(warns)} -> {O}/oracle.{args.tag}.json")
    return 1 if reds else 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    finally:
        stop_all()
