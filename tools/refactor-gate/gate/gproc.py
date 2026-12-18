#!/usr/bin/env python3
"""G9 采样器：读 /proc/<pid> 的 fd / Threads / VmHWM / VmRSS / 上下文切换。

用法：gproc.py <pid> [role]  -> 单行 JSON
采法对齐 hy2perf/cpuprof.sh:32（fd 数 = ls /proc/PID/fd，线程数 = /proc/PID/status Threads）。
"""
import json
import os
import sys
import time


def sample(pid):
    p = f"/proc/{pid}"
    out = {"pid": int(pid)}
    try:
        out["fd"] = len(os.listdir(f"{p}/fd"))
    except OSError:
        out["fd"] = -1
    st = {}
    try:
        for line in open(f"{p}/status", encoding="utf-8"):
            k, _, v = line.partition(":")
            st[k] = v.strip()
    except OSError:
        return out
    out["threads"] = int(st.get("Threads", "-1"))
    out["vmhwm_kb"] = int(st.get("VmHWM", "-1").split()[0]) if st.get("VmHWM", "-1").split()[0].isdigit() else -1
    out["vmrss_kb"] = int(st.get("VmRSS", "-1").split()[0]) if st.get("VmRSS", "-1").split()[0].isdigit() else -1
    for k in ("voluntary_ctxt_switches", "nonvoluntary_ctxt_switches"):
        out[k] = int(st.get(k, "-1"))
    try:
        cpu = open(f"{p}/stat").read().split()
        out["utime_stime"] = int(cpu[13]) + int(cpu[14])
    except (OSError, IndexError):
        out["utime_stime"] = -1
    return out


if __name__ == "__main__":
    rec = sample(sys.argv[1])
    if len(sys.argv) > 2:
        rec["role"] = sys.argv[2]
    rec["wall"] = round(time.time(), 3)
    print(json.dumps(rec, ensure_ascii=False))
