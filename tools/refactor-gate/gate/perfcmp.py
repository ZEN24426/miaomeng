#!/usr/bin/env python3
"""性能腿判定器：把 dl/up/lat/udp 的采样归并成 arm 级指标，并按红线阈值给红/绿。

主判据 = 同轮 A/B（base 二进制 vs cand 二进制）；辅判据 = 与 baseline.json 的绝对漂移。
红线（与规范 §1 一致，宁紧勿松）：
  吞吐/pps 下降 > 3%      → RED
  CPU(core-s) 上升 > 10%  → RED
  VmHWM 上升 > 15%        → RED
  P95/P99 上升 > 20%      → RED
  完整性/丢包变差          → RED
档位：RED(rc=1) 超判定阈值；AMBER(rc=2) 超固定红线但落在**同件噪声带**内 ⇒ 只能记"未确认"，
      必须加轮次复测，禁止当成"不退化"（坑 493）；GREEN(rc=0) 全在红线内。
用法：perfcmp.py --tag cur [--baseline out/perf.baseline.json] [--noise out/perf.noise.json] [--write]
      perfcmp.py --nc-th        # th_eff 判据自己的反向对照
"""
import argparse
import json
import os
import re
import statistics
import sys

G = "/home/zen/cjtmp/gate"
O = os.path.join(G, "out")

RE_LEG = re.compile(r"^(\S+)\s+N=(\d+).*rc=(\S+)\s+完整性=(\w+).*聚合=([\d.]+)MB/s\s+"
                    r"客户端CPU=([\d.]+)core-s\s+服务端CPU=([\d.]+)core-s\s+"
                    r"客户端HWM=(\d+)MB\s+服务端HWM=(\d+)MB")

# 键名必须与 KEYS_* 里实际用的指标名一致：本表原先只有 `cpu/hwm/p95` 这类短名，
# 而判定用的是 `cpu_cli/hwm_cli/p95_ms`，`gperf.sh baseline` 走 --write 时直接 KeyError
# 把 perf.b1/b2.json 打断、基线一个没落（坑 496）。旧短名保留给别的调用方。
TH = {"mbps": -3.0, "pps": -3.0, "rps": -3.0,
      "cli_cpu_s": 10.0, "srv_cpu_s": 10.0,
      "cpu_cli": 10.0, "cpu_srv": 10.0, "hwm_cli": 15.0, "hwm_srv": 15.0,
      "p50_ms": 20.0, "p95_ms": 20.0, "p99_ms": 20.0,
      "cli_hwm_mb": 15.0, "cli_cpu_cores": 10.0, "cli_minflt": 25.0,
      # 丢包是**绝对百分点**口径（不是相对%），和上面的相对阈值不能混用
      "loss_pct_pp": 1.0,
      "cpu": 10.0, "hwm": 15.0, "p95": 20.0, "p99": 20.0, "p50": 20.0, "mean": 20.0}

# GC / sha 列只入档，不进红线（计数语义本版 SDK 未写清，且 GC 次数天然随分配抖动）。
# '?' = 该臂探针没落读数，必须原样留成缺失而不是 0（0 会被读成「本腿无 GC」）。
RE_GC = re.compile(r"客户端GC=(?P<c>\?|\d+)\s+服务端GC=(?P<s>\?|\d+)")
RE_SHA = re.compile(r"长度不符=(?P<short>\d+)\s+sha不符=(?P<sha>\d+)")


def extra_cols(tag):
    """从 dlup.<tag>.out 里把 GC 次数 / 长度与 sha 校验计数并到 arm 级读数。"""
    p = os.path.join(O, f"dlup.{tag}.out")
    if not os.path.exists(p):
        return {}
    acc = {}
    for line in open(p, encoding="utf-8"):
        tok = line.split(None, 1)[0] if line.strip() else ""
        if not re.match(r"^(dl|up|ay|udp)-r\d+", tok):
            continue
        arm = "base" if tok.endswith("base") else ("cand" if tok.endswith("cand") else "other")
        leg = tok.split("-")[0]
        mn = re.match(r"^[a-z]+-r\d+n(\d+)-", tok)
        key = f"{leg}-n{mn.group(1)}-{arm}" if mn else tok
        row = {}
        g = RE_GC.search(line)
        if g:
            for k, v in (("gc_cli", g.group("c")), ("gc_srv", g.group("s"))):
                if v != "?":
                    row[k] = int(v)
        s = RE_SHA.search(line)
        if s:
            row["short_bad"] = int(s.group("short"))
            row["sha_bad"] = int(s.group("sha"))
        if row:
            acc.setdefault(key, []).append(row)
    out = {}
    for key, rows in acc.items():
        d = {"gc_arms": len(rows)}
        for k in ("gc_cli", "gc_srv", "short_bad", "sha_bad"):
            vals = [r[k] for r in rows if k in r]
            if vals:
                d[k] = round(statistics.median(vals), 3)
        out[key] = d
    return out


def parse_text(tag):
    """dl/up 的 .out 行 -> {arm_key: metric dict}"""
    acc = {}
    for leg in ("dl", "up", "ay"):
        p = os.path.join(O, f"{leg}.{tag}.out")
        if not os.path.exists(p):
            continue
        for line in open(p, encoding="utf-8"):
            m = RE_LEG.match(line.strip())
            if not m:
                continue
            name, n, rc, ok, mbps, cc, sc, ch, sh = m.groups()
            arm = "base" if name.endswith("base") else ("cand" if name.endswith("cand") else "other")
            key = f"{leg}-n{n}-{arm}"
            acc.setdefault(key, []).append({
                "mbps": float(mbps), "cpu_cli": float(cc), "cpu_srv": float(sc),
                "hwm_cli": int(ch), "hwm_srv": int(sh),
                "integrity": ok, "rc": rc, "tag": name})
    return {k: med(v) for k, v in acc.items()}


def med(rows):
    out = {"n": len(rows), "integrity": sorted({r["integrity"] for r in rows})}
    for k in ("mbps", "cpu_cli", "cpu_srv", "hwm_cli", "hwm_srv"):
        out[k] = round(statistics.median([r[k] for r in rows]), 3)
    out["worst_rc"] = sorted({str(r["rc"]) for r in rows})
    return out


def parse_jsonl(name, tag):
    p = os.path.join(O, f"{name}.{tag}.jsonl")
    acc = {}
    if not os.path.exists(p):
        return acc
    for line in open(p, encoding="utf-8"):
        line = line.strip()
        if not line:
            continue
        r = json.loads(line)
        arm = r["arm"].split("-", 1)[-1]
        acc.setdefault(arm, []).append(r)
    out = {}
    for arm, rows in acc.items():
        d = {"n": len(rows)}
        for k in ("p50_ms", "p95_ms", "p99_ms", "mean_ms", "mbps", "pps", "rps",
                  "loss_pct", "ok", "loss", "timeout", "mismatch", "wall_s",
                  "cli_hwm_mb", "srv_hwm_mb", "cli_cpu_cores", "srv_cpu_cores",
                  "cli_cpu_s", "srv_cpu_s", "cli_minflt", "fail"):
            if k in rows[0]:
                d[k] = round(statistics.median([r[k] for r in rows]), 3)
        out[arm] = d
    return out


def load_noise(path):
    """读噪声地板文件，返回整个 dict（含 th_eff / th_eff_pp / noisy）；文件不在 ⇒ None。
    th_eff["<臂根>.<指标>"] = max(红线, 1.5×同件相对摆幅%)，臂根 = base 键去掉 `-base`
    （如 dl-n1 / lat / udp-r1）。缺文件时判定退回固定红线，但必须把「噪声地板未采集」打在脸上，
    否则 ±3% 的绿是假绿（坑 493）。"""
    if not os.path.exists(path):
        return None
    return json.load(open(path, encoding="utf-8"))


def _viol(d, sign, t):
    return (sign < 0 and d < t) or (sign > 0 and d > t)


def cmp_pair(b, c, keys, eff=None, loss_band_pp=None):
    """返回 (reds, noises, misses)。
    - 超判定阈值 ⇒ RED；超固定红线但落在**同件噪声带**内 ⇒ NOISE（不红，但 verdict 降 AMBER：
      噪声带只挡住假红，不能拿来宣布"没退化"，坑 493）。
    - 该指标在某侧根本没有读数 ⇒ MISS 并点名，绝不静默跳过（坑 489/496：缺读数被读成通过）。"""
    bad, noise, miss = [], [], []
    # 坑 512：udp 腿的 pps = ok / wall_s，而 wall_s 里含每个超时的等待。丢包一旦从「串话错流」
    # （mismatch）迁到「超时」（timeout），wall 会被拉长数倍 ⇒ pps 报出 −90% 的假塌陷，可
    # p50/p95/p99 与基线一模一样。step2f 就是这样把两条绿判成了红。此时 pps 不可比：
    # 退出判定并点名，既不记红、也不许拿它记绿。
    if any(k == "pps" for k, _ in keys) and all(
            b.get(x) is not None and c.get(x) is not None for x in ("timeout", "mismatch", "loss")):
        tb = 100.0 * b["timeout"] / max(b["loss"], 1)
        tc = 100.0 * c["timeout"] / max(c["loss"], 1)
        wr = (max(b["wall_s"], c["wall_s"]) / min(b["wall_s"], c["wall_s"])
              if b.get("wall_s") and c.get("wall_s") else 0.0)
        if (min(tb, tc) < 5.0 <= 40.0 <= max(tb, tc)) or wr > 2.0:
            keys = [kv for kv in keys if kv[0] != "pps"]
            miss.append(f"pps 本轮不作判据：丢包构成翻转（timeout 占丢包 base={tb:.0f}% "
                        f"cand={tc:.0f}%）/ wall 比 {wr:.1f}× ⇒ 分母被超时等待污染，"
                        f"本腿只按 p50/p95/p99 与丢包 pp 判（坑 512）")
    for k, sign in keys:
        if k not in b or k not in c:
            miss.append(f"{k} 无读数(base 有={k in b} cand 有={k in c}) ⇒ 该指标本轮未参与判定")
            continue
        if not b[k]:
            miss.append(f"{k} base 侧读数为 {b[k]!r} ⇒ 无法算相对差，未参与判定")
            continue
        t0 = TH.get(k)
        if t0 is None:      # 没定义阈值 = 这条指标根本没判，绝不能被读成"判过了且通过"（坑 489/496）
            bad.append(f"{k} 无阈值定义 ⇒ 该指标未参与判定")
            continue
        d = 100.0 * (c[k] - b[k]) / b[k]
        lim = (eff or {}).get(k)
        # 带宽必须比红线松才有意义；反向收紧（比如只采到 1 趟）一律忽略，回落到红线
        t1 = (sign * abs(lim)) if lim is not None and abs(lim) > abs(t0) else t0
        msg = f"{k} {b[k]} -> {c[k]} ({d:+.1f}%)"
        if _viol(d, sign, t1):
            suffix = f", 判定阈值 {t1}%" + ("（=噪声带）" if t1 != t0 else "（=红线）")
            bad.append(f"{msg}{suffix}")
        elif _viol(d, sign, t0):
            noise.append(f"{msg} 超红线 {t0}% 但落在噪声带 ±{abs(t1)}% 内 ⇒ 需加轮次复测，不得记绿")
    if "integrity" in b and b["integrity"] != c.get("integrity"):
        bad.append(f"完整性 {b['integrity']} -> {c.get('integrity')}")
    if "loss_pct" in b or "loss_pct" in c:
        lb, lc = b.get("loss_pct"), c.get("loss_pct")
        if lb is None or lc is None:
            miss.append(f"loss_pct 缺一侧读数(base={lb} cand={lc}) ⇒ 丢包判据未参与判定")
        else:
            # 丢包用**绝对百分点**：base=0 时相对差无穷，且 0%→5% 必须是红（坑 489）
            dp = lc - lb
            t0 = TH["loss_pct_pp"]
            band = max(t0, loss_band_pp or 0.0)
            if dp > band:
                bad.append(f"UDP 丢包 {lb}% -> {lc}% (+{dp:.2f}pp, 判定阈值 +{band}pp"
                           f"{'（=噪声带）' if band > t0 else '（=红线）'})")
            elif dp > t0:
                noise.append(f"UDP 丢包 {lb}% -> {lc}% (+{dp:.2f}pp) 超红线 +{t0}pp "
                             f"但落在噪声带 ±{band}pp 内 ⇒ 需加轮次复测，不得记绿")
    return bad, noise, miss


def bands_for(root, leg, ks, eff_all, pp_all):
    """按臂根取噪声带；取不到就退回**同腿池化带**，绝不静默退化成红线硬判（坑 506）。

    盘上的 th_eff / th_eff_pp 是按基线那几轮的臂名建的（`udp-r1`、`udp-r2`）。本轮 ROUNDS 比基线大时
    `udp-r3` 查不到带，旧实现只发一句 WARN 就按红线硬判 —— 于是把「同一只出货件自己就能摆 16pp」的
    丢包腿上一记 +3.77pp 报成了 RED。回退取同腿各臂的**最大值**（宁可放宽，不拿缺失当严格）。"""
    eff = {mm: eff_all[f"{root}.{mm}"] for mm, _ in ks if f"{root}.{mm}" in eff_all}
    lb = pp_all.get(root)
    if eff or lb is not None:
        return eff or None, lb, None
    pe, plb = {}, None
    # 臂根有两种写法：dl/up/udp 是「腿名-轮次」（udp-r1），lat 就是腿名本身（键 lat.p95_ms）。
    # 只按 `腿名-` 前缀匹配会把后者整条腿漏掉，回退带形同没建（坑 506 的第二个面）。
    def same_leg(name):
        return name == leg or name.startswith(leg + "-")
    for k, v in eff_all.items():
        head, dot, mm = k.rpartition(".")
        if dot and mm and same_leg(head):
            pe[mm] = max(pe.get(mm, 0.0), v)
    for k, v in pp_all.items():
        if same_leg(k):
            plb = v if plb is None else max(plb, v)
    fb = {mm: pe[mm] for mm, _ in ks if mm in pe}
    if not fb and plb is None:
        return None, None, None
    return (fb or None), plb, ("腿级池化带 "
                              + ",".join(f"{m}={v:g}" for m, v in sorted(fb.items()))
                              + (f" loss_pp={plb:g}" if plb is not None else ""))


def nc_th(eff_path):
    """th_eff 判据自身的反向对照（每条新判据都要带 NC，计划 Step 1 验收）。
    用固定的合成带宽，不用盘上的真实值——真实值多大都会随轮次漂，NC 要钉死可复现；
    顺带确认真实 perf.noise.json 至少能解析出 th_eff（解析不了 = Step 2 会静默退回红线）。"""
    real = load_noise(eff_path)
    if real is None:
        print(f"[NC-TH] WARN 盘上无 {eff_path}，只验判定逻辑")
    elif not real.get("th_eff"):
        print(f"[NC-TH] FAIL {eff_path} 存在但 th_eff 为空 ⇒ 判定层没真正吃到噪声带")
        return 1
    e = {"mbps": 20.0, "p99_ms": 30.0}
    ks = [("mbps", -1), ("p99_ms", 1)]
    out, ok = [], True
    cases = [
        ("带内吞吐摆幅必须记 NOISE 而非 RED",
         {"mbps": 100.0, "p99_ms": 10.0}, {"mbps": 91.0, "p99_ms": 10.2}, True),
        ("超带吞吐塌陷必须记 RED",
         {"mbps": 100.0, "p99_ms": 10.0}, {"mbps": 70.0, "p99_ms": 10.0}, False),
        ("超带延迟恶化必须记 RED",
         {"mbps": 100.0, "p99_ms": 10.0}, {"mbps": 100.0, "p99_ms": 25.0}, False),
    ]
    for name, b, c, expect_noise in cases:
        reds, noises, _m = cmp_pair(b, c, ks, eff=e)
        if expect_noise:
            good = bool(noises) and not reds
        else:
            good = bool(reds)
        ok &= good
        out.append(f"{'OK  ' if good else 'FAIL'} nc-th {name} red={len(reds)} noise={len(noises)}")
    r0, _n0, _m0 = cmp_pair({"mbps": 100.0, "p99_ms": 10.0}, {"mbps": 96.0, "p99_ms": 10.0},
                            ks, eff=None)
    ok &= bool(r0)
    out.append(f"{'OK  ' if r0 else 'FAIL'} nc-th 无噪声地板时 -4% 吞吐必须吃红线（得 {r0}）")
    # 阈值表里没有的指标：必须喊"未参与判定"，不能被当成通过（坑 496）
    r2, _n2, _m2 = cmp_pair({"rss_kb": 100.0}, {"rss_kb": 999.0}, [("rss_kb", 1)], eff=None)
    g1 = any("无阈值定义" in x for x in r2)
    ok &= g1
    out.append(f"{'OK  ' if g1 else 'FAIL'} nc-th 未定义阈值的指标必须披露为未参与判定（坑 496）")
    # 缺一侧读数：必须记 MISS，不得静默跳过（坑 489）
    _r3, _n3, m3 = cmp_pair({"mbps": 100.0}, {"p99_ms": 10.0}, ks, eff=None)
    g2 = any("mbps" in x for x in m3)
    ok &= g2
    out.append(f"{'OK  ' if g2 else 'FAIL'} nc-th 缺读数必须点名 MISS（得 {m3}）")
    # 丢包：0% → 5% 是绝对量判据，相对口径在这里会除零/漏判
    r4, _n4, _m4 = cmp_pair({"loss_pct": 0.0}, {"loss_pct": 5.0}, [], loss_band_pp=None)
    g3 = any("UDP 丢包" in x for x in r4)
    ok &= g3
    out.append(f"{'OK  ' if g3 else 'FAIL'} nc-th 丢包 0%→5% 必须红（得 {r4}）")
    r5, n5, _m5 = cmp_pair({"loss_pct": 50.0}, {"loss_pct": 51.6}, [], loss_band_pp=2.0)
    g4 = bool(n5) and not r5
    ok &= g4
    out.append(f"{'OK  ' if g4 else 'FAIL'} nc-th 丢包 +1.6pp 超红线 +1pp 但落在带 ±2pp 内记 NOISE 不记 RED "
               f"(red={len(r5)} noise={len(n5)})")
    r6, n6, _m6 = cmp_pair({"loss_pct": 50.0}, {"loss_pct": 53.0}, [], loss_band_pp=2.0)
    g5 = bool(r6) and not n6
    ok &= g5
    out.append(f"{'OK  ' if g5 else 'FAIL'} nc-th 丢包 +3.0pp 超噪声带必须红 (red={len(r6)} noise={len(n6)})")
    # ---- 坑 506：噪声带按臂名索引，ROUNDS 超过基线轮数时新臂（udp-r3）查不到带 ----
    # 用 step2e 真实踩到的那两条读数做反向对照：缺带时若退回红线，它们必须是红；
    # 走同腿池化带后必须降级成 NOISE，且 WARN 里点名"回退"——静默放宽同样不合格。
    EFF = {"udp-r1.pps": 38.0, "udp-r2.pps": 9.7, "dl-n1.mbps": 4.1}
    PP = {"udp-r1": 16.46, "udp-r2": 3.26}
    KS = [("pps", -1), ("p95_ms", 1), ("p99_ms", 1)]
    e3, l3, n3_ = bands_for("udp-r3", "udp", KS, EFF, PP)
    g6 = (l3 == 16.46 and e3 == {"pps": 38.0} and n3_ and "腿级池化带" in n3_)
    ok &= g6
    out.append(f"{'OK  ' if g6 else 'FAIL'} nc-th 缺带臂必须回退同腿池化带（取各臂最大："
               f"eff={e3} loss_pp={l3} note={n3_!r}）")
    r7, n7, _m7 = cmp_pair({"pps": 15.6, "loss_pct": 42.5}, {"pps": 13.2, "loss_pct": 46.275},
                           KS, eff=e3, loss_band_pp=l3)
    g7 = not r7 and len(n7) == 2
    ok &= g7
    out.append(f"{'OK  ' if g7 else 'FAIL'} nc-th 用回退带后 pps -15.4% 与丢包 +3.77pp 记 NOISE 不记 RED "
               f"(red={len(r7)} noise={len(n7)})")
    r8, _n8, _m8 = cmp_pair({"pps": 15.6, "loss_pct": 42.5}, {"pps": 13.2, "loss_pct": 46.275}, KS)
    g8 = len(r8) == 2
    ok &= g8
    out.append(f"{'OK  ' if g8 else 'FAIL'} nc-th 同一读数在无带（=红线）下必须是红，"
               f"否则上面那条绿是假的 (red={len(r8)})")
    e4, l4, n4_ = bands_for("udp-r3", "udp", KS, {"dl-n1.mbps": 4.1}, {})
    g9 = (e4, l4, n4_) == (None, None, None)
    ok &= g9
    out.append(f"{'OK  ' if g9 else 'FAIL'} nc-th 同腿也没建过带时不许凭空造带（得 {e4}/{l4}/{n4_!r}，"
               f"由调用方保留『只能按红线判』那句 WARN）")
    # lat 的臂根就是腿名（键 `lat.p95_ms`，不是 `lat-r1.p95_ms`）——只按 `腿名-` 前缀匹配会整条腿漏掉
    e5, _l5, n5_ = bands_for("lat-r9", "lat", [("p95_ms", 1), ("p99_ms", 1)], {"lat.p95_ms": 22.0}, {})
    g10 = e5 == {"p95_ms": 22.0} and bool(n5_)
    ok &= g10
    out.append(f"{'OK  ' if g10 else 'FAIL'} nc-th 臂根==腿名（lat.p95_ms）也必须被回退带认到（得 {e5}）")
    # ---- 坑 512：构成翻转（mismatch→timeout）把 pps 的分母 wall_s 撑大 ⇒ −90% 假塌陷 ----
    # 用 step2f 实测的两条读数做正反对照：翻转轮次的 pps 必须退出判定（红里不许出现 pps，
    # miss 里必须点名坑 512）；同构成轮次的 pps 若真掉一半又必须照旧判红，否则守卫是写反的。
    B5 = {"pps": 11.0, "loss_pct": 52.45, "loss": 2098, "timeout": 48, "mismatch": 2050,
          "wall_s": 173.4, "p95_ms": 36.606, "p99_ms": 38.013}
    C5 = {"pps": 1.1, "loss_pct": 63.7, "loss": 2548, "timeout": 2484, "mismatch": 64,
          "wall_s": 1316.5, "p95_ms": 36.697, "p99_ms": 43.895}
    r9, _n9, m9 = cmp_pair(dict(B5), dict(C5), KS)
    g11 = (not any("pps " in x for x in r9)) and any("坑 512" in x for x in m9)
    ok &= g11
    out.append(f"{'OK  ' if g11 else 'FAIL'} nc-th 构成翻转时 pps 必须退出判定而不是判红"
               f"（reds={len(r9)} miss={len(m9)}）")
    C5b = dict(C5, pps=5.5, timeout=50, mismatch=2498, wall_s=180.0)
    r10, _n10, m10 = cmp_pair(dict(B5), C5b, KS)
    g12 = any("pps " in x for x in r10) and not any("坑 512" in x for x in m10)
    ok &= g12
    out.append(f"{'OK  ' if g12 else 'FAIL'} nc-th 同构成且 wall 正常时 pps −50% 仍须判红，"
               f"否则守卫写反了（reds={len(r10)} miss={len(m10)}）")
    for line in out:
        print(f"[NC-TH] {line}")
    print(f"NC-TH: {'OK' if ok else 'FAIL'}")
    return 0 if ok else 1


def drift(base, cur):
    """同 arm 相对基线绝对漂移（>5% 记 WARN，用于发现机器本身状态变了）。"""
    warn = []
    for arm, m in cur.items():
        b = base.get(arm)
        if not b:
            continue
        for k, v in m.items():
            if isinstance(v, (int, float)) and isinstance(b.get(k), (int, float)) and b[k]:
                d = 100.0 * (v - b[k]) / b[k]
                if abs(d) > 25 and k in ("mbps", "p99_ms", "cli_hwm_mb"):
                    warn.append(f"{arm}.{k} 相对基线 {d:+.0f}%")
    return warn


def main():
    a = argparse.ArgumentParser()
    a.add_argument("--tag", default="cur")
    a.add_argument("--baseline", default=os.path.join(O, "perf.baseline.json"))
    a.add_argument("--write", action="store_true")
    a.add_argument("--inflate", type=float, default=0.0,
                   help="NC 自检：把 base 侧吞吐人为抬高 X%%，判定必须变红")
    a.add_argument("--noise", default=os.path.join(O, "perf.noise.json"),
                   help="噪声地板（perf.noise.json）；有 th_eff 时按 max(红线,1.5×噪声) 判，带内差异记 AMBER")
    a.add_argument("--nc-th", action="store_true", help="只跑 th_eff 判据的反向对照")
    args = a.parse_args()

    if args.nc_th:
        return nc_th(args.noise)

    facts = {}
    facts.update(parse_text(args.tag))
    for leg in ("lat", "udp", "rs"):
        for arm, m in parse_jsonl(leg, args.tag).items():
            facts[f"{leg}-{arm}"] = m
    for key, v in extra_cols(args.tag).items():
        if key in facts:
            facts[key].update(v)
    if not facts:
        print(f"FAIL: tag={args.tag} 无任何性能采样")
        return 1

    if args.inflate:
        for k, v in list(facts.items()):
            if k.endswith("-base"):
                for m in ("mbps", "pps"):
                    if m in v:
                        v[m] = round(v[m] * (1 + args.inflate / 100.0), 3)

    reds, noises, misses, warns = [], [], [], []
    KEYS_DL = [("mbps", -1), ("cpu_cli", 1), ("cpu_srv", 1), ("hwm_cli", 1), ("hwm_srv", 1)]
    KEYS_LAT = [("p50_ms", 1), ("p95_ms", 1), ("p99_ms", 1), ("cli_hwm_mb", 1),
                ("cli_cpu_cores", 1), ("cli_minflt", 1)]
    KEYS_UDP = [("pps", -1), ("p95_ms", 1), ("p99_ms", 1)]
    # #85：ay 与 dl/up 同指标集（吞吐+CPU+HWM）；rs 是连接腿，主指标是 rps/p50/p99
    KEYS_AY = KEYS_DL
    KEYS_RS = [("rps", -1), ("p50_ms", 1), ("p99_ms", 1), ("cli_cpu_s", 1), ("cli_hwm_mb", 1)]
    nz = load_noise(args.noise)
    eff_all = (nz or {}).get("th_eff", {})
    pp_all = (nz or {}).get("th_eff_pp", {})
    if nz is None:
        warns.append(f"无噪声地板（{args.noise}）⇒ 本轮按固定红线判；±3% 的绿未经同件标定背书（坑 493）")
    widened = 0
    fallback = 0
    for key in sorted(facts):
        m = re.match(r"^(dl|up|lat|udp|ay|rs)-.*base$", key)
        if not m:
            continue
        cand = key.replace("-base", "-cand")
        if cand not in facts:
            warns.append(f"{key}: 缺 cand 配对，跳过 A/B（基线只记绝对值）")
            continue
        leg = key.split("-")[0]
        ks = (KEYS_DL if leg in ("dl", "up", "ay") else
              KEYS_RS if leg == "rs" else
              (KEYS_LAT if leg == "lat" else KEYS_UDP))
        root = key[:-len("-base")]
        eff, lb, fb_note = (None, None, None)
        if eff_all:
            eff, lb, fb_note = bands_for(root, leg, ks, eff_all, pp_all)
            if fb_note:
                fallback += 1
                warns.append(f"{root}: 基线没建这条臂的带（带按臂名索引，ROUNDS 比基线多就断覆盖）"
                             f"⇒ 回退{fb_note}；不得退回红线硬判（坑 506）")
            elif not eff and lb is None:
                warns.append(f"{root}: 噪声地板里没有这条臂，且同腿也没有带 ⇒ 只能按红线判")
            widened += len(eff or {})
        bad, noi, mis = cmp_pair(facts[key], facts[cand], ks, eff=eff, loss_band_pp=lb)
        for b in bad:
            reds.append(f"{leg} A/B {key} vs {cand}: {b}")
        for n in noi:
            noises.append(f"{leg} A/B {key} vs {cand}: {n}")
        for x in mis:
            misses.append(f"{leg} {key} vs {cand}: {x}")

    if os.path.exists(args.baseline):
        base = json.load(open(args.baseline, encoding="utf-8"))
        warns += drift(base, facts)
    else:
        warns.append(f"无 baseline（{args.baseline}），本轮仅采集")

    for key, m in sorted(facts.items()):
        print(f"  {key:24} {json.dumps(m, ensure_ascii=False)}")
    for w in warns:
        print(f"[WARN] {w}")
    for x in misses:
        print(f"[MISS] {x}")
    for n in noises:
        print(f"[NOISE] {n}")
    for r in reds:
        print(f"[RED] {r}")
    # AMBER = 没超噪声带，但确有差异落在红线之外：只能记『未确认』，不能记『不退化』（坑 493）
    verdict = "RED" if reds else ("AMBER" if noises else "GREEN")
    print(f"PERF VERDICT: {verdict}  arms={len(facts)} red={len(reds)} noise={len(noises)} "
          f"miss={len(misses)} warn={len(warns)} th_eff 生效={widened} 条 "
          f"回退带臂={fallback}（带按臂名索引缺覆盖时用，坑 506）")
    if args.write:
        with open(os.path.join(O, f"perf.{args.tag}.json"), "w", encoding="utf-8") as f:
            json.dump({"verdict": verdict, "arms": facts, "reds": reds, "noises": noises,
                       "misses": misses, "warns": warns, "th_eff_applied": widened,
                       "band_fallback_arms": fallback,
                       "noise_source": args.noise if nz else None},
                      f, ensure_ascii=False, indent=2)
    return 1 if reds else (2 if noises else 0)


if __name__ == "__main__":
    sys.exit(main())
