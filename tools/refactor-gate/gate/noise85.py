#!/usr/bin/env python3
"""为 #85 的两条新腿建**同件噪声带**（坑 510 的正面处置：先量分辨力，再谈红线）。

背景：up-n1 那次翻车不是效应小，而是拿一条分辨力只有 ±16% 的腿去证 3% 红线。新腿点火前
必须先把各自的带建出来，否则 perfcmp 只能按固定红线硬判，得出的「不退化」没有背书（坑 493）。

口径与 gperf.sh 的 perf_post 完全一致（同一套 max(红线, 1.5×最大摆幅) 公式），只是腿换成 ay/rs，
产物也单独放 out/perf85.noise.json —— 不去覆盖 perf.noise.json，避免两条链的带互相污染。
判定时用：python3 perfcmp.py --tag <tag> --noise out/perf85.noise.json

用法：noise85.py            # 需要 out/perf.85b1.json + out/perf.85b2.json（同件两趟）
"""
import json
import os
import sys

O = "/home/zen/cjtmp/gate/out"
DST = os.path.join(O, "perf85.noise.json")
LEGS = ("ay", "rs")
LEGMET = {"ay": ("mbps", "cpu_cli", "cpu_srv", "hwm_cli", "hwm_srv"),
          "rs": ("rps", "p50_ms", "p95_ms", "p99_ms", "cli_cpu_s", "cli_hwm_mb")}
TH = {"mbps": 3.0, "rps": 3.0,
      "cpu_cli": 10.0, "cpu_srv": 10.0, "hwm_cli": 15.0, "hwm_srv": 15.0,
      "cli_hwm_mb": 15.0, "cli_cpu_s": 10.0,
      "p50_ms": 20.0, "p95_ms": 20.0, "p99_ms": 20.0}


def leg_of(k):
    p = k.split("-")[0]
    return p if p in LEGS else ""


def mets(k):
    return LEGMET[leg_of(k)]


def rel(x, y):
    if isinstance(x, (int, float)) and isinstance(y, (int, float)) and x:
        return 100.0 * (y - x) / x
    return None


def arms(tag):
    p = os.path.join(O, f"perf.{tag}.json")
    if not os.path.exists(p):
        raise SystemExit(f"拒绝：缺 {p} ⇒ 先跑 gperf85.sh baseline（且 perfcmp 需已 --apply 注册新腿）")
    return json.load(open(p, encoding="utf-8"))["arms"]


def main():
    a, b = arms("85b1"), arms("85b2")
    have = [k for k in sorted(set(a) & set(b)) if leg_of(k)]
    if not have:
        raise SystemExit("拒绝：两趟里没有任何 ay/rs 臂 ⇒ 采集是空的，带宽不能凭空造（坑 499）")
    for t in LEGS:
        if not any(leg_of(k) == t for k in have):
            raise SystemExit(f"拒绝：缺 {t} 腿的臂 ⇒ 这条腿的带没建成，不许只写一半")

    noise, drift = {}, []
    for k in have:                                   # 同臂根：b1 ↔ b2
        for m in mets(k):
            d = rel(a[k].get(m), b[k].get(m))
            if d is None:
                continue
            noise.setdefault(k, []).append(abs(d))
            if abs(d) > 25 and m in ("mbps", "rps", "p50_ms", "p99_ms"):
                drift.append(f"{k}.{m} {a[k][m]}->{b[k][m]} ({d:+.0f}%)")
    for k in sorted(a):                              # 同轮 base ↔ cand（同件时也是噪声）
        if not k.endswith("-base") or not leg_of(k):
            continue
        c = k[:-5] + "-cand"
        if c not in a or c not in b:
            continue
        for m in mets(k):
            for tag in (a, b):
                d = rel(tag[k].get(m), tag[c].get(m))
                if d is not None:
                    noise.setdefault(k[:-5], []).append(abs(d))

    nf = {k: round(max(v), 1) for k, v in noise.items() if v}
    eff, noisy = {}, []
    for k, v in sorted(nf.items()):
        for m in mets(k):
            if m not in TH:
                continue
            eff[f"{k}.{m}"] = round(max(TH[m], 1.5 * v), 1)
            if 1.5 * v > 3 * TH[m]:
                noisy.append(f"{k}.{m}(噪声{v:g}% vs 红线±{TH[m]:g}%)")
    if not eff:
        raise SystemExit("拒绝：th_eff 一条都没算出来 ⇒ 指标名与 LEGMET 不符，别写空带文件")

    json.dump({"noise_floor_pct": nf, "th_eff": eff, "th_eff_pp": {},
               "selfcheck_drift": drift, "noisy": noisy,
               "note": "#85 新腿（ay anytls 吞吐 / rs rule-provider 连接）的同件带；"
                       "由 out/perf.85b1.json↔85b2.json 算出。带是「这条腿最多能分辨多少」，"
                       "不是精度宣称：带比红线宽到 3× 以上的腿，给不了 3% 结论（坑 510）。"},
              open(DST, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print(f"写出 {DST}")
    print("PERF85 自洽(±25%):", drift if drift else "OK")
    print("PERF85 噪声Top:", sorted(nf.items(), key=lambda x: -x[1])[:6])
    print("PERF85 分辨力不足臂:", (noisy[:6] if noisy else "无"))
    for t in LEGS:
        row = {k.split(".")[-1]: v for k, v in eff.items() if k.split("-")[0] == t}
        print(f"  {t} 带: {row if row else '无'}")
    return 0


sys.exit(main())
