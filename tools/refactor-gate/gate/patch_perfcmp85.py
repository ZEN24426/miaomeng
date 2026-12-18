#!/usr/bin/env python3
"""把 #85 的两条新腿（ay=anytls 吞吐、rs=rule-provider 连接）注册进 perfcmp.py 的判定层。

为什么用打补丁脚本而不是手改：perfcmp.py 此刻正被 step2f 的收尾调用（坑 487 不编辑在跑的 .sh/.py），
所以改动必须先落成「锚点断言 + 幂等」的可重放动作，等腿跑完再 apply；apply 后立刻 `perfcmp.py --nc-th`
自证判据没被改坏。

真正的坑在这里：perfcmp 的配对循环写死了 `^(dl|up|lat|udp)-`，新腿名会**整条被跳过**——
不报错、不判红，只是安静地不出结论（坑 511 的判定层版本）。所以每条注册都必须在本脚本里可核对。

用法：
  patch_perfcmp85.py --check     # 只报当前状态（默认）
  patch_perfcmp85.py --apply     # 写盘（写前备份到 out/perfcmp.py.bak85）
"""
import io
import os
import shutil
import sys

TGT = "/home/zen/cjtmp/gate/perfcmp.py"
BAK = "/home/zen/cjtmp/gate/out/perfcmp.py.bak85"

# (说明, 旧锚点, 新内容)
EDITS = [
    ("parse_text 收 ay 的文本行",
     '    for leg in ("dl", "up"):\n',
     '    for leg in ("dl", "up", "ay"):\n'),
    ("extra_cols 给 ay 臂并 GC/sha 列",
     '        if not re.match(r"^(dl|up|udp)-r\\d+", tok):',
     '        if not re.match(r"^(dl|up|ay|udp)-r\\d+", tok):'),
    ("parse_jsonl 认 rs 的新指标",
     '        for k in ("p50_ms", "p95_ms", "p99_ms", "mean_ms", "mbps", "pps",\n'
     '                  "loss_pct", "cli_hwm_mb", "srv_hwm_mb", "cli_cpu_cores", "srv_cpu_cores",\n'
     '                  "cli_minflt", "fail"):',
     '        for k in ("p50_ms", "p95_ms", "p99_ms", "mean_ms", "mbps", "pps", "rps",\n'
     '                  "loss_pct", "cli_hwm_mb", "srv_hwm_mb", "cli_cpu_cores", "srv_cpu_cores",\n'
     '                  "cli_cpu_s", "srv_cpu_s", "cli_minflt", "fail"):'),
    ("TH 补 rps/核秒 的红线（缺键会在 --write 时 KeyError，坑 496）",
     'TH = {"mbps": -3.0, "pps": -3.0,\n',
     'TH = {"mbps": -3.0, "pps": -3.0, "rps": -3.0,\n      "cli_cpu_s": 10.0, "srv_cpu_s": 10.0,\n'),
    ("main 读 rs 的 jsonl",
     '    for leg in ("lat", "udp"):\n',
     '    for leg in ("lat", "udp", "rs"):\n'),
    ("配对循环认新腿名（不认就是静默跳过）",
     '        m = re.match(r"^(dl|up|lat|udp)-.*base$", key)',
     '        m = re.match(r"^(dl|up|lat|udp|ay|rs)-.*base$", key)'),
    ("定义 KEYS_AY / KEYS_RS",
     '    KEYS_UDP = [("pps", -1), ("p95_ms", 1), ("p99_ms", 1)]\n',
     '    KEYS_UDP = [("pps", -1), ("p95_ms", 1), ("p99_ms", 1)]\n'
     '    # #85：ay 与 dl/up 同指标集（吞吐+CPU+HWM）；rs 是连接腿，主指标是 rps/p50/p99\n'
     '    KEYS_AY = KEYS_DL\n'
     '    KEYS_RS = [("rps", -1), ("p50_ms", 1), ("p99_ms", 1), ("cli_cpu_s", 1), ("cli_hwm_mb", 1)]\n'),
    ("按键集分派新腿",
     '        ks = KEYS_DL if leg in ("dl", "up") else (KEYS_LAT if leg == "lat" else KEYS_UDP)',
     '        ks = (KEYS_DL if leg in ("dl", "up", "ay") else\n'
     '              KEYS_RS if leg == "rs" else\n'
     '              (KEYS_LAT if leg == "lat" else KEYS_UDP))'),
]


def main():
    argv = sys.argv[1:]
    if argv not in ([], ["--check"], ["--apply"]):
        raise SystemExit(__doc__)
    apply = argv == ["--apply"]
    s = io.open(TGT, encoding="utf-8").read()
    done = todo = 0
    for desc, old, new in EDITS:
        no, nn = s.count(old), s.count(new)
        if nn and not no:
            print(f"  已生效  {desc}")
            done += 1
        elif no == 1:
            print(f"  {'写入' if apply else '待改'}    {desc}")
            if apply:
                s = s.replace(old, new, 1)
            todo += 1
        else:
            raise SystemExit(f"拒绝：锚点命中 {no} 次（应为 1）⇒ {desc}\n"
                             f"      perfcmp.py 已与本补丁的假设不符，先去核对现场，别硬改。")
    if not apply:
        print(f"检查完：已生效 {done}，待改 {todo}（未写盘）")
        return 0
    if not os.path.exists(BAK):
        shutil.copy2(TGT, BAK)
        os.chmod(BAK, 0o644)
    io.open(TGT, "w", encoding="utf-8").write(s)
    compile(s, TGT, "exec")          # 写完立刻自证语法，坏了当场就知道（而不是等下一轮腿）
    print(f"已写盘（备份 {BAK}）⇒ 请接着跑：python3 {TGT} --nc-th")
    return 0


sys.exit(main())
