#!/usr/bin/env python3
"""候选 vs 基线的「只降不升」比较器（Step 2/3/4 门禁用的相对判据）。

为什么必须单独有这一层：绝对阈值判据在基线里是**故意关着的**。
gstorm.py 的 `--red-above` 默认 1e9（只有 NC 才压到 0），所以 `storm.b1.json` 里
`dials_per_req=16.0` 那条腿两趟都是 GREEN；基线的作用是按规范 §4.3 记下这个数，
Step 3/4 的重构**只能让它变小，不能变大**。这个方向性没有代码兜着的话，
"把 singleflight 拆没了、每请求拨号从 16 涨到 40" 一样报 GREEN —— 假绿。

与 baseline_cmp.py 的分工：那一个比 b1↔b2 自洽（同口径两次，看腿在不在飘），
本脚本比 base↔cand（两个不同的件，看有没有退化），所以判据是**方向性**的而非对称的。
性能腿 G4/G5/G6 的吞吐/CPU 退化由 perfcmp.py 的 ±25% 红线负责，本脚本不重复计。

缺失即红：键在任一侧取不到 ⇒ 判据 RED（不是跳过）。这是坑 489/491 那一族——
"没测到"被下游读成"没问题"，比测到坏值更危险。
用法：relcmp.py [--base b1] [--cand c1] [--legs g7,g8,g10,g11,g12,g1] [--slack 0] [--report out/RELCMP.md]
      relcmp.py --selftest     # 反向对照：注入退化必须红，改进/相等必须不红
"""
import argparse
import json
import os
import sys

G = os.path.dirname(os.path.abspath(__file__))
O = os.path.join(G, "out")

# dir: up=越大越坏（不得超过基线）；down=越小越坏；bool=基线为真时候选不得变假
# tol: 相对容差（噪声）；slack: 绝对容差（离散计数的小摆动，坑 481 的 ±1 口径）
SPEC = {
    "g7": {"file": "storm.{tag}.json", "keys": [
        ("dials_per_req", "up", 0.0, 0.0),      # §4.3 主口径：只降不升
        ("storm_dials", "up", 0.0, 0.0),
        ("req_hung", "up", 0.0, 0.0),
        ("tail_dials", "up", 0.25, 2.0)]},      # 收敛尾，噪声量级
    "g8": {"file": "flood.{tag}.json", "keys": [
        ("req_bad", "up", 0.25, 1.0),           # 偶发断流，允许 ±1（坑 481）
        ("proc_delta.fd", "up", 0.0, 2.0),      # 泄漏看静置后残留（坑 480）
        ("proc_delta.threads", "up", 0.0, 2.0),
        ("reload_markers", "up", 0.0, 0.0)]},
    "g10": {"file": "glog.{tag}.json", "keys": [
        ("recs[*].us_per_log_line", "up", 0.5, 0.0),
        # 分臂判：无订阅者臂是 Step2-②（Add 短路）的靶子，有订阅者臂不该被它动到。
        # 只留「四臂最坏值」这一条的话，②的增益会被 ws 臂的噪声盖住、而②若把 ws 臂
        # 弄差也一样被最坏值掩盖 —— 那是坑 493 的镜像形态（键选错了，判据就没方向）。
        ("recs[sub=none].us_per_log_line", "up", 0.5, 0.0),
        ("recs[sub=ws].us_per_log_line", "up", 0.5, 0.0)]},
    "g11": {"file": "load.{tag}.json", "keys": [
        ("load.p95_ms", "up", 0.5, 0.0),
        ("load.p99_ms", "up", 0.5, 0.0),
        ("ratio_p99", "up", 0.5, 0.0),
        ("drain.fd.per_conn", "up", 0.0, 0.0),  # #69 量化证据：每连接 fd 只降不升
        ("ceiling.alive", "bool", None, None)]},
    "g12": {"file": "oracle.{tag}.json", "keys": [
        ("total_struct_diff", "up", 0.0, 0.0),
        ("reds[*]", "up", 0.0, 0.0)]},
    # G1 的 .lock() 计数 / 越界边：重构的正面指标，与别的键一样"变大即退化"；
    # Step 2 验收还要求它**严格变小**，那是另一条口径，走 --require-improve（见 IMPROVE）。
    # 文件名必须是 facts.{tag}.json：原先写成 "{tag}.json"，而 out/ 下没有 b1.json/cand.json，
    # 这条腿从来没被真正判过（默认 --legs 又不含 g1，于是连"产物缺失"都没报出来）。
    "g1": {"file": "facts.{tag}.json", "keys": [
        ("lock_total", "up", 0.0, 0.0),
        # facts 里是边列表（34 条字符串），不带 [*] 会被 lookup 判成"不是数值"而假红
        ("boundary_violations[*]", "up", 0.0, 0.0)]},
}
# 软判据：只入档 WARN，不进 verdict。ceiling.alive 在**同一个二进制**的两趟基线里就翻脸
# （b1 活着 True、b2 runtime OOM→SIGABRT False，#72 的"同一堵墙两种死法"），
# 拿它当红线等于让基线自己红——这正是坑 480/481 那条"判据贴着噪声"的形态。
SOFT = {"g11.ceiling.alive"}
# --require-improve 的默认目标：Step 2「G1 的 .lock() 计数严格下降」——只"不升"不够，必须真降。
# lock_total 是静态计数（确定性、整数），零容差严格比较对它才成立。
IMPROVE = ["g1.lock_total"]


def improve_map(improve):
    """`leg.key` ⇒ 最小效应量 0（严格比较，只配确定性计数）；`leg.key@8` ⇒ 必须变好 ≥8%。
    量测键（时间/吞吐）自带 3~7% 轮间噪声，0% 容差等于把噪声当信号 ⇒ 必须显式声明效应量，
    这一条是 §八十二 用 g10.us_per_log_line 判 #80 时踩出来的（坑 504）。"""
    m = {}
    for e in improve:
        key, sep, pct = e.rpartition("@")
        if sep and pct:
            m[key] = float(pct)
        else:
            m[e] = 0.0
    return m


def lookup(doc, path):
    """返回 (数值列表, 说明)。支持 `a.b.c`、`a[*]`（取列表长度）、`a[*].b`（逐元素取值后取最坏）、
    `a[k=v].b`（先按字段筛元素再取最坏）。
    取不到 ⇒ ([], 原因) —— 由调用方判红，绝不静默跳过（坑 489）。"""
    segs = path.split(".")
    cur = [doc]
    for i, seg in enumerate(segs):
        last = i == len(segs) - 1
        nxt = []
        if seg.endswith("[*]"):
            name = seg[:-3]
            for node in cur:
                tgt = node
                if name:
                    if not isinstance(node, dict) or name not in node:
                        return [], f"缺键 {path}（路径断在 {name}）"
                    tgt = node[name]
                if not isinstance(tgt, (list, tuple, dict)):
                    return [], f"{path} 指向的不是列表（{type(tgt).__name__}）"
                items = list(tgt) if isinstance(tgt, (list, tuple)) else list(tgt.values())
                nxt.append(float(len(items)) if last else items)
            if not last:
                flat = []
                for x in nxt:
                    flat.extend(x)
                nxt = flat
            cur = nxt
            continue
        if seg.endswith("]") and "[" in seg:      # a[k=v]：按字段筛列表元素
            head, _, inner = seg[:-1].partition("[")
            fk, _, fv = inner.partition("=")
            for node in cur:
                tgt = node
                if head:
                    if not isinstance(node, dict) or head not in node:
                        return [], f"缺键 {path}（路径断在 {head}）"
                    tgt = node[head]
                if not isinstance(tgt, (list, tuple)):
                    return [], f"{path} 指向的不是列表（{type(tgt).__name__}）"
                picked = [x for x in tgt if isinstance(x, dict) and str(x.get(fk, "")) == fv]
                if not picked:
                    return [], f"{path}：列表 {head} 里没有 {fk}={fv} 的元素"
                nxt.append(float(len(picked)) if last else picked)
            if not last:
                flat = []
                for x in nxt:
                    flat.extend(x)
                nxt = flat
            cur = nxt
            continue
        for node in cur:
            if not isinstance(node, dict) or seg not in node:
                return [], f"缺键 {path}（路径断在 {seg}）"
            nxt.append(node[seg])
        cur = nxt
    out = []
    for v in cur:
        if isinstance(v, bool):
            out.append(1.0 if v else 0.0)
        elif isinstance(v, (int, float)):
            out.append(float(v))
        else:
            return [], f"{path} 不是数值（{type(v).__name__}）"
    if not out:
        return [], f"{path} 为空列表"
    return out, ""


def judge(bv, cv, direction, tol, slack):
    """返回红文案或 None。bv/cv 已取最坏值。"""
    if direction == "bool":
        return None if not (bv == 1.0 and cv == 0.0) else "基线为真、候选为假"
    if direction == "up":
        limit = bv * (1.0 + tol) + slack
        return None if cv <= limit else f"候选 {cv:g} > 基线 {bv:g} 允许上限 {limit:g}"
    limit = bv * (1.0 - tol) - slack
    return None if cv >= limit else f"候选 {cv:g} < 基线 {bv:g} 允许下限 {limit:g}"


def compare(legs, base_tag, cand_tag, slack_mult, docs=None, improve=()):
    """docs: 自测用注入 {(leg,tag): dict}；正常走磁盘。"""
    reds, rows, warns = [], [], []
    judged = set()      # 真正走到「两侧都取到数」的 leg.key
    imp = improve_map(improve)
    for leg in legs:
        cfg = SPEC[leg]
        for path, direction, tol, slack in cfg["keys"]:
            b = (docs or {}).get((leg, base_tag)) or load(cfg["file"].format(tag=base_tag))
            c = (docs or {}).get((leg, cand_tag)) or load(cfg["file"].format(tag=cand_tag))
            if b is None:
                reds.append(f"{leg} {path}：基线产物缺失（{cfg['file'].format(tag=base_tag)}）⇒ 判据无法执行，不得记绿")
                continue
            if c is None:
                reds.append(f"{leg} {path}：候选产物缺失（{cfg['file'].format(tag=cand_tag)}）⇒ 判据无法执行，不得记绿")
                continue
            bs, why = lookup(b, path)
            if not bs:
                reds.append(f"{leg} {path}：{why}（基线侧）")
                continue
            cs, why = lookup(c, path)
            if not cs:
                reds.append(f"{leg} {path}：{why}（候选侧）")
                continue
            slack = slack * slack_mult if direction != "bool" else 0.0
            msg = judge(max(bs), max(cs), direction, tol, slack)
            name = f"{leg}.{path}"
            bv, cv = max(bs), max(cs)
            gain = None if bv == 0.0 else \
                ((bv - cv) / bv * 100.0 if direction == "up" else (cv - bv) / bv * 100.0)
            if name in imp and not msg:
                pct = imp[name]
                if bv == 0.0:
                    msg = (f"要求变好但基线为 0 ⇒ 相对幅度无定义（{bv:g}->{cv:g}），"
                           f"该改用绝对判据")
                elif pct <= 0.0 and any(abs(v) % 1.0 > 1e-9 for v in (bv, cv)):
                    msg = (f"要求「严格变好」却声明 0% 容差，而这是带噪声的量测值"
                           f"（{bv:g}->{cv:g}）⇒ 判据设计错误：先声明最小效应量 @pct，"
                           f"或把它降级成「不退化」口径（坑 504）")
                elif gain <= 0.0 or gain < pct:
                    msg = (f"要求变好 ≥{pct:g}%，实际 {gain:+.1f}%"
                           f"（基线 {bv:g} -> 候选 {cv:g}）⇒ 效应量未证真")
            rows.append(f"{leg}.{path} {bv:g}->{cv:g} {direction}"
                        + (f"（须改善≥{imp[name]:g}%，实测 "
                           + ("基线 0 无相对幅度" if gain is None else f"{gain:+.1f}%")
                           + "）" if name in imp else ""))
            judged.add(name)
            if msg:
                line = f"{leg} {path} 退化：{msg}"
                (warns if f"{leg}.{path}" in SOFT else reds).append(line)
    # 「要求严格变好」的键如果压根没轮到判（腿没选进来 / 产物缺失 / 路径断掉），
    # 沉默等于把它当通过 —— 正是坑 489/496 那一族，必须点名变红。
    for k in sorted(set(imp) - judged):
        reds.append(f"{k}：要求严格变好，但这条判据本轮未被执行"
                    f"（腿不在 --legs / 产物缺失 / 键路径不通）⇒ 判据未生效，不得记绿")
    return reds, rows, warns


def load(name):
    p = os.path.join(O, name)
    if not os.path.exists(p):
        return None
    try:
        with open(p, encoding="utf-8") as f:
            return json.load(f)
    except (ValueError, OSError):
        return {}  # 存在但读不动 → 交给 lookup 报「缺键」，别当没产物


def selftest():
    """反向对照必须注入判据本身（坑 489）：造三份同腿文档，退化红、改进绿、相等绿、缺键红。"""
    base = {"dials_per_req": 16.0, "storm_dials": 1600, "req_hung": 0, "tail_dials": 3,
            "req_bad": 1, "proc_delta": {"fd": 1, "threads": 2}, "reload_markers": 5,
            "recs": [{"us_per_log_line": 4.0, "sub": "none"}, {"us_per_log_line": 4.0, "sub": "ws"}],
            "load": {"p95_ms": 10.0, "p99_ms": 20.0}, "ratio_p99": 2.0,
            "drain": {"fd": {"per_conn": 2.0}}, "ceiling": {"alive": True},
            "total_struct_diff": 7, "reds": ["a"], "lock_total": 100,
            # 形状要和盘上的 facts.*.json 一致：boundary_violations 是边字符串列表，
            # 写成标量的自测 fixture 会替判据把「取不到」这件事遮掉（坑 497）
            "boundary_violations": ["mihomo.a -> mihomo.b"] * 34}
    better = json.loads(json.dumps(base))
    better.update({"dials_per_req": 8.0, "storm_dials": 800})
    better["lock_total"] = 70
    worse = json.loads(json.dumps(base))
    worse.update({"dials_per_req": 40.0, "storm_dials": 4000})
    worse["lock_total"] = 120
    worse["ceiling"]["alive"] = False
    worse["recs"] = [{"us_per_log_line": 40.0, "sub": "none"},
                     {"us_per_log_line": 40.0, "sub": "ws"}]
    worse["drain"]["fd"]["per_conn"] = 3.0
    broke = json.loads(json.dumps(base))
    del broke["proc_delta"]["fd"]
    legs = list(SPEC)

    def run(side):
        docs = {}
        for lg in legs:
            docs[(lg, "B")] = base
            docs[(lg, "S")] = side
        return compare(legs, "B", "S", 0.0, docs)

    cases = [
        ("相等必须不红", run(base), False),
        ("注入退化必须红", run(worse), True),
        ("改进必须不红", run(better), False),
        ("缺键必须红（不得静默跳过）", run(broke), True),
    ]
    ok = True
    for name, (reds, _, _w), expect in cases:
        got = bool(reds)
        flag = "OK" if got == expect else "BAD"
        if got != expect:
            ok = False
        print(f"NC relcmp {flag}：{name}（红={got}，期望={expect}）"
              + (f"；首条={reds[0][:96]}" if reds else ""))
    # 两条自证：① 变差即红（方向写反就抓不到）② --require-improve 真能咬住"原地踏步"
    dirs = cases[1][1][0]
    up_red = any("dials_per_req" in r for r in dirs) and any("lock_total" in r for r in dirs)\
        and not any("ceiling.alive" in r for r in dirs)      # 软判据不得进 reds（否则基线自己红）
    same = compare(list(SPEC), "B", "S", 0.0,
                   {(lg, "B"): base for lg in SPEC} | {(lg, "S"): better for lg in SPEC},
                   improve=tuple(IMPROVE))
    nochange = any("lock_total" in r for r in same[0])       # better 里 lock 70<100 ⇒ 不该红
    stuck = compare(list(SPEC), "B", "S", 0.0,
                    {(lg, "B"): base for lg in SPEC} | {(lg, "S"): base for lg in SPEC},
                    improve=tuple(IMPROVE))
    stuck_red = any("lock_total" in r for r in stuck[0])     # 相等 ⇒ 须改善即红
    # ③ 要求改善的腿没被选进比较（默认 --legs 不含 g1）：判据根本没跑，必须红
    offleg = compare(["g7"], "B", "S", 0.0,
                     {(lg, "B"): base for lg in SPEC} | {(lg, "S"): better for lg in SPEC},
                     improve=tuple(IMPROVE))
    offleg_red = any("未被执行" in r for r in offleg[0])
    # ④ 分臂过滤键必须只咬被筛中的那一臂：只把 ws 臂弄差 ⇒ ws 红、none 不得红。
    #    筛错（比如忽略谓词）会让这条判据失去方向，正是坑 493 的形态。
    ws_only = json.loads(json.dumps(base))
    ws_only["recs"] = [{"us_per_log_line": 4.0, "sub": "none"},
                       {"us_per_log_line": 400.0, "sub": "ws"}]
    filt = compare(["g10"], "B", "S", 0.0,
                   {(lg, "B"): base for lg in SPEC} | {(lg, "S"): ws_only for lg in SPEC})
    filt_ok = any("sub=ws" in r for r in filt[0]) and not any("sub=none" in r for r in filt[0])
    # ⑤ 噪声键上的「须改善」口径有牙吗：0% 容差必须报「判据设计错误」而不是假装量到了；
    #    声明 @8 后，3% 的改善要判红（效应量未证真）、12% 的改善才放行。
    #    这条自证是 §八十二 的教训：当时的实现只会「相等即红」，噪声级的小涨小跌都当结论。
    KEY = "g10.recs[sub=none].us_per_log_line"
    slight = json.loads(json.dumps(base))
    slight["recs"] = [{"us_per_log_line": 3.88, "sub": "none"}, {"us_per_log_line": 4.0, "sub": "ws"}]
    clear = json.loads(json.dumps(base))
    clear["recs"] = [{"us_per_log_line": 3.5, "sub": "none"}, {"us_per_log_line": 4.0, "sub": "ws"}]
    inj = lambda cand: {(lg, "B"): base for lg in SPEC} | {(lg, "S"): cand for lg in SPEC}
    z = compare(["g10"], "B", "S", 0.0, inj(slight), improve=(KEY,))
    zero_design_red = any("判据设计错误" in r for r in z[0])
    s = compare(["g10"], "B", "S", 0.0, inj(slight), improve=(f"{KEY}@8",))
    floor_red = any("效应量未证真" in r for r in s[0])
    c = compare(["g10"], "B", "S", 0.0, inj(clear), improve=(f"{KEY}@8",))
    floor_pass = not any("sub=none" in r for r in c[0])
    print(f"NC relcmp {'OK' if up_red else 'BAD'}：变差即红（dials+lock 都咬到={up_red}）")
    print(f"NC relcmp {'OK' if (not nochange and stuck_red and offleg_red and filt_ok) else 'BAD'}："
          f"须改善口径有牙（相等红={stuck_red}，真降不红={not nochange}，腿没判也红={offleg_red}，"
          f"分臂筛对={filt_ok}）")
    print(f"NC relcmp {'OK' if (zero_design_red and floor_red and floor_pass) else 'BAD'}："
          f"须改善口径不吃噪声（0% 容差报设计错误={zero_design_red}，3%<门槛判未证真={floor_red}，"
          f"12%≥门槛放行={floor_pass}）")
    return 0 if (ok and up_red and not nochange and stuck_red and offleg_red and filt_ok
                 and zero_design_red and floor_red and floor_pass) else 1


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--base", default="b1")
    ap.add_argument("--cand", default="c1")
    ap.add_argument("--legs", default="g7,g8,g10,g11,g12")
    ap.add_argument("--slack", type=float, default=1.0, help="离散键的绝对容差倍数（0=严格）")
    ap.add_argument("--require-improve", default="",
                    help=f"逗号分隔的 leg.key[@最小效应量]，除「不升」外还必须变好过该幅度"
                         f"（默认空；Step 2 用 {','.join(IMPROVE)}）。带噪声的量测键必须写 @pct，"
                         f"写 0 容差会被判成判据设计错误（坑 504）")
    ap.add_argument("--selftest", action="store_true")
    ap.add_argument("--report", default=os.path.join(O, "RELCMP.md"))
    args = ap.parse_args()
    if args.selftest:
        return selftest()
    legs = [x for x in args.legs.split(",") if x in SPEC]
    unknown = [x for x in args.legs.split(",") if x and x not in SPEC]
    if unknown:
        print(f"FATAL 未知腿 {unknown}（可用 {list(SPEC)}）")
        return 2
    want = [x.strip() for x in (args.require_improve or "").split(",") if x.strip()]
    # --require-improve 点名的腿必须真的进比较：默认 --legs 不含 g1，
    # 只传键不传腿会「谁都没判」却输出不红（假绿）。补进腿，再由 compare 兜底报未执行。
    for k in want:
        lg = k.split(".", 1)[0]
        if lg in SPEC and lg not in legs:
            legs.append(lg)
            print(f"[INFO] --require-improve 点名 {k} ⇒ 腿 {lg} 自动纳入比较")
    reds, rows, warns = compare(legs, args.base, args.cand, args.slack, improve=tuple(want))
    for r in rows:
        print("  " + r)
    verdict = "RED" if reds else "GREEN"
    for r in reds:
        print(f"[RED] {r}")
    for w in warns:
        print(f"[WARN] {w}")
    with open(args.report, "w", encoding="utf-8") as f:
        f.write(f"# 相对基线退化比较（base=`{args.base}` → cand=`{args.cand}`）\n\n")
        f.write(f"- 判据：规范 §4.3「Step 3/4 只降不升」+ Step 2「G1 `.lock()` 计数严格下降」\n")
        f.write(f"- verdict：**{verdict}**（红 {len(reds)} 条，软判据 WARN {len(warns)} 条）\n")
        f.write(f"- 软判据（只入档不判红，{sorted(SOFT)}）：" + ("; ".join(warns) or "无") + "\n")
        f.write("- 读数：" + "; ".join(rows) + "\n")
        for r in reds:
            f.write(f"- RED {r}\n")
    print(f"RELCMP {args.base}->{args.cand}: {verdict}  red={len(reds)} -> {args.report}")
    return 1 if reds else 0


if __name__ == "__main__":
    sys.exit(main())
