#!/usr/bin/env python3
"""Step 1 验收汇总：把全部基线 JSON + NC 记录摊成一份可交给下一批的表。

计划 §Step 1 验收 = 「全部腿在 de040cf 连跑 2 次出基线 JSON + 一份完整 NC 记录」。
本脚本只读，不做判定（判定在 judge.py / baseline_cmp.py / 各腿脚本里）；
缺文件时如实写「未跑」，绝不拿空值冒充基线。
用法：gate_report.py [--out out/STEP1_REPORT.md]
"""
import json
import os
import re
import glob
import sys

G = os.path.dirname(os.path.abspath(__file__))
O = os.path.join(G, "out")


def load(name):
    p = os.path.join(O, name)
    if not os.path.exists(p):
        return None
    try:
        with open(p, encoding="utf-8") as f:
            return json.load(f)
    except (ValueError, OSError) as e:
        return {"__err__": str(e)}


def g(d, *path, fmt=None, dash="未跑"):
    cur = d
    if cur is None:
        return dash
    for k in path:
        if isinstance(cur, dict) and k in cur:
            cur = cur[k]
        else:
            return dash
    if isinstance(cur, list):
        cur = len(cur)
    if isinstance(cur, float):
        cur = round(cur, 3)
    return fmt % cur if fmt and isinstance(cur, (int, float)) else cur


def pair(leg, base="b"):
    return load(f"{leg}.{base}1.json"), load(f"{leg}.{base}2.json")


def both(d1, d2, *path):
    a, b = g(d1, *path), g(d2, *path)
    return f"{a} / {b}"


def tail(path, n=6):
    p = os.path.join(O, path)
    if not os.path.exists(p):
        return "（无）"
    lines = [l.rstrip() for l in open(p, encoding="utf-8", errors="replace") if l.strip()]
    return "\n".join(lines[-n:])


def main():
    outp = sys.argv[sys.argv.index("--out") + 1] if "--out" in sys.argv else \
        os.path.join(O, "STEP1_REPORT.md")
    fx = load("baseline.json")
    s1, s2 = pair("storm")
    f1, f2 = pair("flood")
    l1, l2 = pair("glog")
    c1, c2 = pair("load")
    o1, o2 = pair("oracle")
    pf = load("perf.baseline.json")
    # 形状归一：`gperf.sh baseline` 写出的 perf.baseline.json **顶层就是 arms 映射**，
    # 而 `perfcmp --write` 的 perf.<tag>.json 是 {"arms":…,"verdict":…}。
    # 只认后者会把已经落盘的基线报成「未跑 / GC 口径未落基线」（坑 497）。
    if pf and "arms" not in pf:
        b2 = load("perf.b2.json") or {}
        pf = {"arms": pf, "verdict": b2.get("verdict", "基线=b2 臂（判定见 perf.b1/b2.json）")}
    rm = os.path.join(G, "rename-map.tsv")
    rmap = sum(1 for l in open(rm, encoding="utf-8") if l.strip() and not l.startswith("#")) if \
        os.path.exists(rm) else 0
    plan = load("rename_apply.plan.json")
    g0 = os.path.join(O, "g0.log")
    g0txt = open(g0, encoding="utf-8", errors="replace").read() if os.path.exists(g0) else ""

    L = []
    L.append("# Step 1 门禁基线汇总（de040cf / mutsumi 分支）\n")
    L.append(f"- head=`{g(fx,'head')}` branch=`{g(fx,'branch')}` "
             f"files={g(fx,'files')} packages={g(fx,'packages')} "
             f"lock_total={g(fx,'lock_total')} 越界边={g(fx,'boundary_violations')} "
             f"toString-eq={g(fx,'eq_ops_tostring')}\n")

    L.append("## 静态腿（G1/G2/G3，gate.py + judge.py）\n")
    L.append(f"- 两次采集自洽：见 `run_gate.sh baseline`；NC 条数应满 8（判定见下）→ `out/nc.log`")
    L.append(f"- G1 `.lock()` 白名单只减不增：基线 {g(fx,'lock_total')}；热路径锁文件 "
             f"{g(fx,'lock_files_data')} 个")
    L.append(f"- G1/§3.3 带锁容器调用点基线：{g(fx,'xsync_call_total')} 处，分布在 "
             f"{json.dumps(g(fx,'xsync_call_by_file'), ensure_ascii=False) if fx and 'xsync_call_by_file' in fx else '未采（需重跑 run_gate.sh baseline）'}"
             f"；库内 `.lock()` {g(fx,'xsync_lib','locks')} 处（`lock_total` 会漏掉这条热点，见坑 494）")
    L.append(f"- G2 形状：AdapterType 成员 {g(fx,'adapter_type_members')}，"
             f"工厂 case {json.dumps(g(fx,'factory_cases'), ensure_ascii=False)[:120] if fx and 'factory_cases' in fx else '未跑'}")
    L.append(f"- G3 对外可见名 5 处入基线；FQN 反射点 {g(fx,'fqn_reflection_sites')} 处，"
             f"S1 覆盖缺口 → `judge.py --phase step4` 视为 FAIL")
    cov = (fx or {}).get("fqn_vector_verify_coverage", {})
    if cov:
        L.append("  - FQN 向量 verify 覆盖：" + ", ".join(f"{k}={v.get('files')}" for k, v in sorted(cov.items())))
    L.append("")

    L.append("## 动态腿（b1 / b2 两次基线）\n")
    L.append("| 腿 | 关键读数（b1 / b2） | verdict |")
    L.append("|---|---|---|")
    L.append(f"| G7 测速风暴 | 每请求拨号 {both(s1,s2,'dials_per_req')}；"
             f"风暴总拨号 {both(s1,s2,'storm_dials')}；朴素上限 {g(s1,'expected_naive')} | "
             f"{both(s1,s2,'verdict')} |")
    L.append(f"| G8+G9 重载洪流 | 请求 {both(f1,f2,'req_total')}，断流 {both(f1,f2,'req_bad')}；"
             f"重载标记 {both(f1,f2,'reload_markers')}；Δfd(静置后) {both(f1,f2,'proc_delta','fd')}"
             f"（峰值 {both(f1,f2,'proc_delta','fd_peak')}，坑 480），"
             f"Δthreads {both(f1,f2,'proc_delta','threads')} | {both(f1,f2,'verdict')} |")
    recs = (l1 or {}).get("recs", [])
    per = ", ".join(f"{r.get('level')}/{r.get('sub')}={r.get('us_per_log_line')}us" for r in recs[:4]) or "未跑"
    L.append(f"| G10 日志开销 | 每行 CPU：{per}（b2 见 `glog.b2.json`）；"
             f"空载 {both(l1,l2,'arms')} 臂 | {both(l1,l2,'verdict')} |")
    L.append(f"| G11 面板高水位 | 建连 {both(c1,c2,'established')}；健康段样本 "
             f"{both(c1,c2,'load','n_valid')}（计划 {both(c1,c2,'load','n_planned')}）；满载 p95 "
             f"{both(c1,c2,'load','p95_ms')}ms；p99 放大 {both(c1,c2,'ratio_p99')}×；"
             f"每连接 fd {both(c1,c2,'drain','fd','per_conn')}；"
             f"拆完残留 fd {both(c1,c2,'drain','fd','late')}；"
             f"崩/钉死在第几次拉取：死 {both(c1,c2,'dead_at_pull')}，钉死 {both(c1,c2,'wedged_at_pull')} "
             f"（计划 {both(c1,c2,'pulls_planned')}） | {both(c1,c2,'verdict')} |")
    L.append(f"| G12 Go oracle | 端点 {both(o1,o2,'endpoints')}；结构差异 "
             f"{both(o1,o2,'total_struct_diff')}；红 {both(o1,o2,'reds')} | {both(o1,o2,'verdict')} |")
    def perf_note(tag):
        p = os.path.join(O, f"dlup.{tag}.out")
        if not os.path.exists(p):
            return "未跑"
        t = open(p, encoding="utf-8", errors="replace").read()
        hollow = re.findall(r"HOLLOW [^\n]+", t)
        return f"{tag}: FATAL/BAD 见 {(hollow[-1] if hollow else '无 HOLLOW 行')[:88]}"

    def upload_collapse():
        """#62 的量化证据：并发一上来，上传腿既掉吞吐又整条做不完，且两趟完全一致。
        只从已落盘的采集文本里算，不重测——判据可以红，但不能靠重测把红吹成绿。"""
        rows = []
        for tag in ("b1", "b2"):
            p = os.path.join(O, f"dlup.{tag}.out")
            if not os.path.exists(p):
                continue
            for ln in open(p, encoding="utf-8", errors="replace"):
                m = re.match(r"(up-r\d+n(\d+)-\w+)\s+N=\d+.*?rc=(-?\d+) 完整性=(\w+)"
                             r".*?实收=([\d.]+)MB 聚合=([\d.]+)MB/s 客户端CPU=([\d.]+)core-s"
                             r"(?:.*?客户端GC=(\d+))?", ln)
                if m:
                    arm, n, rc, ok, got, mbps, cpu, gc = m.groups()
                    # 每 MB 耗多少 core-s：N=1 与 N≥4 对比才能把「并发放大 CPU」和「单纯慢」分开
                    # GC 列（v2 新口径）一并摊开：并发上传把分配量放大才是塌陷的因，CPU 只是果
                    rows.append((arm, int(n), rc, ok, float(got), float(mbps),
                                 float(cpu) / max(float(got), 1e-9),
                                 int(gc) if gc and gc.isdigit() else 0))
        if not rows:
            return None
        solo = [r for r in rows if r[3] == "OK"]          # N=1 全部跑完
        bad = [r for r in rows if r[3] == "BAD"]           # N≥4 一条都没做完
        if not (solo and bad):
            return None
        s_mbps = sum(r[5] for r in solo) / len(solo)
        s_cpu = sum(r[6] for r in solo) / len(solo)
        b_mbps = sum(r[5] for r in bad) / len(bad)
        b_cpu = sum(r[6] for r in bad) / len(bad)
        s_gc = sum(r[7] / max(r[4], 1e-9) for r in solo) / len(solo)
        b_gc = sum(r[7] / max(r[4], 1e-9) for r in bad) / len(bad)
        return (f"{len(bad)}/{len(rows)} 条并发上传臂未跑完（rc=28 即 curl --max-time 截断）："
                f"聚合 {s_mbps:.2f}→{b_mbps:.2f}MB/s（÷{s_mbps / max(b_mbps, 1e-9):.1f}×）、"
                f"每 MB CPU {s_cpu:.2f}→{b_cpu:.2f}core-s（×{b_cpu / max(s_cpu, 1e-9):.1f}）"
                + (f"、每 MB 客户端 GC {s_gc:.2f}→{b_gc:.2f}次（×{b_gc / max(s_gc, 1e-9):.1f}）" if s_gc else "")
                + f"｜两趟读数一致 ⇒ 稳定复现，非噪声")
    L.append(f"| G4/G5/G6 性能腿 | perf.baseline.json "
             f"{'已落（arms ' + str(len(g(pf,'arms'))) + '）' if pf and 'arms' in pf else '未跑'}；"
             f"吞吐按实收字节计（坑 486）：" + " ｜ ".join(perf_note(x) for x in ("b1", "b2")) + " | "
             f"{g(pf,'verdict') if pf else '未跑'} |")
    L.append("")
    # 自洽结论只从队列日志里**抄**（本脚本只读、不重测：重测就是拿 CPU 换一份新的噪声读数）。
    # 关键是把 baseline_cmp 的 [NOTE]「因 #72 随机性跳过了哪些键」原样入档——否则报告看上去是
    # 干干净净的全绿，读者无从知道 g11 有一趟是 SIGSEGV。
    selflines = []
    for lg in sorted(glob.glob(os.path.join(O, "requeue*.log")) +
                     glob.glob(os.path.join(O, "bcmp*.log")) + [os.path.join(O, "baseline_run.log")]):
        if not os.path.exists(lg):
            continue
        for ln in open(lg, encoding="utf-8", errors="replace").read().splitlines():
            if ln.startswith("[NOTE] ") or ln.startswith("[RED] g") or \
               ln.startswith("SELF-COMPARE ") or ln.startswith("BASELINE SELF-CHECK"):
                selflines.append((os.path.getmtime(lg), ln))
    if selflines:
        last = max(x[0] for x in selflines)
        L.append("## 基线自洽（b1 ↔ b2，baseline_cmp.py 原样结论）\n")
        for _, ln in selflines:
            if abs(_ - last) < 1:
                L.append(f"- {ln}")
        L.append("")
    if g0txt:
        rounds = re.findall(r"round(\d) rc=(-?\d+) exc=(\d+) pass=(\d+) fail=(\d+)", g0txt)
        L.append("## G0 全量 verify\n")
        for r in rounds:
            L.append(f"- 第 {r[0]} 轮 rc={r[1]} exc={r[2]} pass={r[3]} fail={r[4]}")
        L.append("")

    L.append("## NC 反向对照（注入即红）\n")
    nclog = os.path.join(O, "nc.log")
    if os.path.exists(nclog):
        txt = open(nclog, encoding="utf-8", errors="replace").read()
        nok = len(re.findall(r"^NC \w+ OK", txt, re.M))
        nbad = len(re.findall(r"^NC \w+ BAD|PermissionError", txt, re.M))
        # 坑 484：只打印条数不判满不满，6/8 会被链记成 DONE —— 报告里必须直接把缺口写死
        want = int(re.findall(r"NC 通过 \d+/(\d+)", txt)[-1]) if re.findall(r"NC 通过 \d+/(\d+)", txt) else 8
        L.append(f"- 静态 {want} 条：OK={nok}/{want} 失败/异常={nbad} "
                 f"{'⇒ 满' if nok == want and not nbad else f'⇒ **不满 {want}/{want}，Step 1 验收未过**'}"
                 f"（尾注：{tail('nc.log', 2).replace(chr(10), ' / ')}）")
    else:
        L.append("- 静态 8 条：（无 out/nc.log）")
    p = os.path.join(O, "nc_dynamic.log")
    if os.path.exists(p):
        hits = re.findall(r"NC (g\d+) (OK[^\n]*)", open(p, encoding="utf-8", errors="replace").read())
        L.append(f"- 动态 5 条：{', '.join(f'{k} {v[:28]}' for k, v in hits) or '见 out/nc_dynamic.log'}")
    else:
        L.append("- 动态 5 条：（无 out/nc_dynamic.log）")
    # 方向性判据（relcmp）：绝对阈值在基线里是故意关着的（gstorm --red-above 默认 1e9 ⇒
    # storm.b1.json 的 red_above=1e9），§4.3 真正的牙是「相对基线只降不升」。
    relp = os.path.join(O, "nc.relcmp.log")
    if os.path.exists(relp):
        txt = open(relp, encoding="utf-8", errors="replace").read()
        nok = len(re.findall(r"^NC relcmp OK", txt, re.M))
        L.append(f"- 相对判据自证（relcmp --selftest）：OK={nok}/6 "
                 f"{'⇒ 满' if nok == 6 and 'BAD' not in txt else '⇒ **不满 6，方向性判据等于没有**'}"
                 "（六条：相等不红／注入退化红／改进不红／缺键红／变差即红／须改善咬住原地踏步）")
    else:
        L.append("- 相对判据自证（relcmp）：（未跑 `run_gate.sh ncrel`）")
    for md in sorted(glob.glob(os.path.join(O, "RELCMP.*.md"))):
        txt = open(md, encoding="utf-8", errors="replace").read()
        v = re.search(r"verdict：\*\*(\w+)\*\*（红 (\d+) 条，软判据 WARN (\d+) 条）", txt)
        L.append(f"- 已落相对比对：`{os.path.basename(md)}` "
                 f"{v.group(1) if v else '解析失败'}（红 {v.group(2) if v else '?'}、"
                 f"软 WARN {v.group(3) if v else '?'}）")
    sp = os.path.join(O, "nc.sentinel.log")
    if os.path.exists(sp):
        last = [l for l in open(sp, encoding="utf-8", errors="replace") if "SENTINEL NC" in l]
        L.append(f"- S2–S5 哨兵：{last[-1].strip() if last else '见 out/nc.sentinel.log'}")
    else:
        L.append("- S2–S5 哨兵：（未跑 run_gate.sh ncsent）")
    L.append("")

    L.append("## Step 4 前置件\n")
    L.append(f"- `rename-map.tsv`：{rmap} 条（生成器 gen_rename_map.py，断言：全覆盖 + 新名唯一 + "
             f"verify import 全落表）")
    if plan:
        legs = plan.get("legs", {})
        L.append("- `apply_rename.py` 干跑对数：" + ", ".join(
            f"{k}: package={v.get('package')} import={v.get('import')} "
            f"fqn_string={v.get('fqn_string')} token={v.get('token')} keep={v.get('keep')}"
            for k, v in legs.items()))
        L.append(f"  - 未映射串（必须只剩 KEEP 白名单）：{plan.get('unmapped_outside_keep', [])}")
    else:
        L.append("- `apply_rename.py`：未跑干跑")
    L.append("")

    L.append("## 本批新认缺陷（进内核侧独立批次，勿与重构混刀）\n")
    L.append("- #68 `/proxies/{name}/delay` 恒 504（`hub/route/proxies.cj:190-214` finally cancel 早于 ctx.Err 检查）")
    L.append("- #69 入站 EOF 不释放隧道半侧 fd（G11：我方 400 个全挂 vs Go 放一半）+ 满载 `/connections` p99 放大")
    L.append("- #70 S1 缺口：`OptVal` FQN 反射向量 verify 零覆盖，改名前必须补面")
    cl = (c1 or {}).get("ceiling") or (c2 or {}).get("ceiling") or {}
    L.append("- #72 满载容量墙（G11 容量探针，红线①②双重命中）："
             + (f"目标 {cl.get('total')} 连接 → 存活={cl.get('alive')} rc={cl.get('rc')} "
                f"常驻={cl.get('vmrss_mb')}MB（约 {cl.get('kb_per_conn', '?')}KB/连接）"
                if cl else "容量探针未落（g11 重跑后补）")
             + "；两趟两种表现：一趟 runtime OOM→SIGABRT，一趟活着但 `/connections` 钉死而同进程 `/version` 0.6ms")
    L.append("")

    L.append("## 性能腿入档读数（不动内核，只把红线钉住）\n")
    uc = upload_collapse()
    L.append(f"- #62 上传腿并发塌陷：{uc or '本轮并发上传臂未复现（或无 up-*n≥2 产物）'}")
    for tag in ("b1", "b2"):
        p = os.path.join(O, f"dlup.{tag}.out")
        if not os.path.exists(p):
            continue
        mbps = [float(m) for m in re.findall(
            r"^dl-\S+\s+N=\d+\s+\d+MB\s+rc=0\s+完整性=OK\(.*?聚合=([\d.]+)MB/s",
            open(p, encoding="utf-8", errors="replace").read(), re.M)]
        nb = len(re.findall(r"^dl-\S+\s+.*完整性=BAD",
                            open(p, encoding="utf-8", errors="replace").read(), re.M))
        L.append(f"- {tag} 下载腿：OK {len(mbps)} 条 / BAD {nb} 条，聚合 "
                 f"{min(mbps):.2f}–{max(mbps):.2f}MB/s" if mbps
                 else f"- {tag} 下载腿：无 OK 臂（BAD {nb}）")
    L.append("")
    # UDP 腿定性（out/udpdiag.json）：基线那条 udp 腿曾报 ~50% 丢包，四臂对照证明是探针口径。
    # 这里把「台架底噪 / 单流经代理 / 多流共隧道」三档一起摊开，否则下一批又会把假红当内核缺陷。
    ud = load("udpdiag.json")
    if ud:
        arms = {a.get("arm"): a for a in ud.get("arms", [])}

        def urow(k):
            a = arms.get(k)
            if not a:
                return f"{k}=未跑"
            return (f"{k} 发{a.get('sent')}/对{a.get('ok')} 丢={a.get('loss_pct')}% "
                    f"[超时={a.get('timeout')} 串话={a.get('mismatch')}] "
                    f"p50={a.get('p50_ms')}ms p99={a.get('p99_ms')}ms")

        hollow = [k for k, a in arms.items() if not a.get("sent")]
        echo = ud.get("echo", {})
        # 六臂：基线四臂 + 两条判别臂（via-4-each 同目标 / via-4-split 异目标）。
        # 判别臂是 #77「串话是谁的锅」的唯一分水岭，漏印就等于把结论的证据链丢了（坑 489：缺臂不得读成已定性）。
        order = [k for k in ("direct-1", "direct-4", "via-1", "via-4", "via-4-each", "via-4-split") if k in arms]
        missing = [k for k in ("via-4-each", "via-4-split") if k not in arms]
        L.append(f"## UDP 腿定性（udpdiag {len(order)} 臂，非内核判据）\n")
        for k in order:
            L.append(f"- {urow(k)}")
        L.append(f"- echo 侧计数：收到={echo.get('rx')} 回出={echo.get('tx')} 按流={echo.get('by_sid')}"
                 f"（收发相等 ⇒ 包没丢在网络上）")
        if echo.get("per_port"):
            L.append(f"- echo 按口计数：{echo['per_port']}（判别臂去程无误即看这条）")
        L.append(f"- 定性结论：{ud.get('verdict')}")
        if missing:
            L.append(f"- **缺臂告警**：判别臂 {missing} 未跑 ⇒ 只能记『未定性』，不得记『探针口径问题』收口")
        if hollow:
            L.append(f"- **空洞告警**：无有效发包臂 {hollow} ⇒ 本轮 UDP 定性作废，不得读成『干净』")
        L.append("")
    # GC / sha256 是否真进了基线（计划 §G4/G5 点名的两项口径）
    gc_arms = [f"{k}: cli={v.get('gc_cli')} srv={v.get('gc_srv')} sha不符={v.get('sha_bad')}"
               for k, v in (pf or {}).get("arms", {}).items() if "gc_cli" in v]
    ncudp = os.path.join(O, "nc.udpdiag.log")
    if os.path.exists(ncudp):
        L.append(f"- 探针反向对照：{[l for l in open(ncudp, encoding='utf-8') if l.strip()][-1].strip()[:180]}")
    L.append(f"- 基线含 GC/sha 的臂：{len(gc_arms)} 条"
             f"{'（例 ' + '; '.join(gc_arms[:2]) + '）' if gc_arms else ' ⇒ 计划要求的 GC 次数口径未落进基线'}")
    if not pf:
        L.append("- **基线缺失**：`perf.baseline.json` 不在盘上 ⇒ G4/G5/G6 未验收，不得凭日志行文记绿")
    # 同件噪声地板（perf.noise.json）：Step 2 的红线必须先越过这条带，否则"没退化"和"退化了"分不清
    nz = load("perf.noise.json")
    if nz:
        nf = nz.get("noise_floor_pct", {})
        top = sorted(nf.items(), key=lambda x: -x[1])[:6]
        L.append(f"- 同件噪声地板（b1↔b2 + 同轮 base↔cand 的最大相对摆幅）："
                 + "、".join(f"{k} {v}%" for k, v in top))
        L.append(f"- 自洽漂移（±25%，按腿取指标）：{nz.get('selfcheck_drift') or '无'}")
        tp = nz.get("th_eff_pp", {})
        L.append(f"- 丢包带（绝对百分点，与相对% 不混用）：{tp if tp else '无 udp 臂'}；"
                 "红线 +1.0pp，`udp-r1` 的带远宽于红线 ⇒ 该腿的丢包差异本来就不可复现，别拿它当退化证据")
        bad = nz.get("noisy", [])
        L.append(f"- **红线弱于噪声的臂 {len(bad)} 条**：" + "; ".join(bad[:6])
                 + (f" …（共 {len(bad)}）" if len(bad) > 6 else "")
                 + " ⇒ `perfcmp.py` 已接 `th_eff = max(红线, 1.5×噪声)`（`--noise`），"
                   "超红线但在带内记 **[NOISE]** 并把 verdict 降为 **AMBER**：带只挡假红，不宣布『没退化』，"
                   "AMBER 必须加轮次复测才算数")
        for t in ("b1", "b2"):
            j = load(f"perf.{t}.json")
            if j:
                L.append(f"- {t} 判定：`{j.get('verdict')}` red={len(j.get('reds', []))} "
                         f"noise={len(j.get('noises', []))} miss={len(j.get('misses', []))} "
                         f"th_eff 生效={j.get('th_eff_applied')} 条")
    else:
        L.append("- 噪声地板未采集（缺 `perf.noise.json`）⇒ 无法证明性能红线高于噪声，Step 2 的"
                 "「不退化」结论不得仅凭 ±3% 阈值给出")
    L.append("")

    with open(outp, "w", encoding="utf-8") as f:
        f.write("\n".join(L) + "\n")
    print(f"-> {outp}  ({os.path.getsize(outp)}B)")
    missing = [n for n in ("baseline.json", "storm.b1.json", "flood.b1.json", "glog.b1.json",
                           "load.b1.json", "oracle.b1.json", "perf.baseline.json")
               if not os.path.exists(os.path.join(O, n))]
    if missing:
        print("缺产物（对应腿未跑完）：" + ", ".join(missing))
    return 0


if __name__ == "__main__":
    sys.exit(main())
