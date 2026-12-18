#!/bin/bash
# G6 延迟腿：现有全部台架只测 wall/CPU，没有分位数。本腿补 P50/P95/P99。
# 拓扑同批 169 下载腿（origin http.server + HY2 服务端 + HY2 客户端），
# 但改为 200 次**串行**小对象 GET（16KB），逐次记 time_starttransfer / time_total。
# 用法：ARMS="base cand" BASE=<bin> CAND=<bin> TAG=cur ./g6_lat.sh
set -u
G=/home/zen/cjtmp/gate
W=$G/out/lat
D=/home/zen/cjtmp/hy2perf
CFG=/home/zen/cjtmp/perf167/cfg
BASE=${BASE:-/home/zen/MiaoMeng/artifacts/beta1/miaomeng-cli-linux-x86_64}
CAND=${CAND:-$BASE}
ARMS=${ARMS:-"base cand"}
NPULL=${NPULL:-200}
SZKB=${SZKB:-16}
TAG=${TAG:-cur}
: > "$G/out/lat.$TAG.out"
echo "档位 profile=$(cat /sys/firmware/acpi/platform_profile 2>/dev/null) epp=$(cat /sys/devices/system/cpu/cpufreq/policy0/energy_performance_preference 2>/dev/null) $(date +%T) NPULL=$NPULL SZKB=$SZKB" | tee -a "$G/out/lat.$TAG.out"
export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative:${LD_LIBRARY_PATH:-}
export TMPDIR=/home/zen/cjtmp
HZ=$(getconf CLK_TCK)
PIDS=()
cleanup(){ for p in "${PIDS[@]}"; do kill -9 "$p" 2>/dev/null; done; }
trap cleanup EXIT INT TERM
port_free(){ ! (exec 3<>"/dev/tcp/127.0.0.1/$1") 2>/dev/null; }
wait_port(){ for _ in $(seq 1 160); do (exec 3<>"/dev/tcp/127.0.0.1/$1") 2>/dev/null && { exec 3>&-; return 0; }; sleep 0.25; done; return 1; }
wait_hy2(){ for _ in $(seq 1 160); do grep -q "18901" "$1" 2>/dev/null && return 0; sleep 0.25; done; return 1; }
cpu(){ awk '{print $14+$15}' "/proc/$1/stat" 2>/dev/null; }
hwm(){ awk '/VmHWM/{print $2}' "/proc/$1/status" 2>/dev/null; }
minflt(){ awk '{print $10}' "/proc/$1/stat" 2>/dev/null; }

# arm <tag> <bin>
arm(){
  local tag=$1 BIN=$2
  for pp in 18901 18902 18911; do port_free "$pp" || { echo "$tag FATAL 端口 $pp 被占" | tee -a "$G/out/lat.$TAG.out"; return 1; }; done
  rm -rf "$W/$tag"; mkdir -p "$W/$tag/chorig"
  head -c $((SZKB*1024)) /dev/urandom > "$W/$tag/chorig/small.bin"
  python3 -m http.server 18911 --bind 127.0.0.1 --directory "$W/$tag/chorig" > "$W/${tag}_origin.log" 2>&1 & local ORG=$!; PIDS+=($ORG)
  "$BIN" -d "$W/$tag/sh" -f "$CFG/s_brutal.yaml" > "$W/${tag}_s.log" 2>&1 & local SP=$!; PIDS+=($SP)
  sleep 1
  "$BIN" -d "$W/$tag/ch" -f "$CFG/c_brutal.yaml" > "$W/${tag}_c.log" 2>&1 & local CP=$!; PIDS+=($CP)
  wait_hy2 "$W/${tag}_s.log" || { echo "$tag FATAL 服务端未起" | tee -a "$G/out/lat.$TAG.out"; for p in $ORG $SP $CP; do kill -9 $p 2>/dev/null; done; return 1; }
  wait_port 18911 && wait_port 18902 || { echo "$tag FATAL origin/client 未就绪" | tee -a "$G/out/lat.$TAG.out"; for p in $ORG $SP $CP; do kill -9 $p 2>/dev/null; done; return 1; }
  # 预热 10 次（首包含拥塞控制慢启动与连接建立，不算进分位）
  for _ in $(seq 1 10); do curl -s --max-time 30 --socks5-hostname 127.0.0.1:18902 -o /dev/null "http://127.0.0.1:18911/small.bin"; done
  local B=$(cpu "$CP") SB0=$(cpu "$SP") F0=$(minflt "$CP") SF0=$(minflt "$SP")
  : > "$W/$tag/samples.txt"
  local FAIL=0
  for _ in $(seq 1 "$NPULL"); do
    local r
    r=$(curl -s --max-time 30 --socks5-hostname 127.0.0.1:18902 -o /dev/null \
        -w '%{time_starttransfer} %{time_total}' "http://127.0.0.1:18911/small.bin" 2>/dev/null) || FAIL=$((FAIL+1))
    echo "$r" >> "$W/$tag/samples.txt"
  done
  local A=$(cpu "$CP") SA1=$(cpu "$SP") F1=$(minflt "$CP") SF1=$(minflt "$SP")
  python3 - "$tag" "$W/$tag/samples.txt" "$FAIL" "$NPULL" "$SZKB" \
           "$B" "$A" "$SB0" "$SA1" "$HZ" "$(hwm "$CP")" "$(hwm "$SP")" "$F1" "$F0" "$SF1" "$SF0" \
           "$G/out/lat.$TAG.jsonl" >> "$G/out/lat.$TAG.out" <<'PY'
import json, sys, statistics as st
tag, sf, fail, n, szkb, b, a, sb0, sa1, hz, chwm, shwm, f1, f0, sf1, sf0, out = sys.argv[1:18]
n = int(n); fail = int(fail)
tt = [float(l.split()[1]) for l in open(sf) if len(l.split()) == 2]
tf = [float(l.split()[0]) for l in open(sf) if len(l.split()) == 2]
hz = int(hz)
def pct(xs, p):
    if not xs: return 0.0
    xs = sorted(xs)
    k = min(len(xs) - 1, max(0, int(round(p / 100.0 * (len(xs) - 1)))))
    return xs[k]
rec = {"arm": tag, "samples": len(tt), "fail": fail, "size_kb": int(szkb),
       "p50_ms": round(pct(tt, 50) * 1000, 2), "p95_ms": round(pct(tt, 95) * 1000, 2),
       "p99_ms": round(pct(tt, 99) * 1000, 2), "max_ms": round(max(tt or [0]) * 1000, 2),
       "mean_ms": round((sum(tt) / len(tt)) * 1000, 2) if tt else 0.0,
       "p50_ttfb_ms": round(pct(tf, 50) * 1000, 2),
       "cli_cpu_cores": round((int(a) - int(b)) / hz / (sum(tt) or 1), 3),
       "srv_cpu_cores": round((int(sa1) - int(sb0)) / hz / (sum(tt) or 1), 3),
       "cli_hwm_mb": round(int(chwm or 0) / 1024), "srv_hwm_mb": round(int(shwm or 0) / 1024),
       "cli_minflt": int(f1) - int(f0), "srv_minflt": int(sf1) - int(sf0)}
print(json.dumps(rec, ensure_ascii=False))
open(out, "a").write(json.dumps(rec, ensure_ascii=False) + "\n")
PY
  for p in $ORG $SP $CP; do kill -9 $p 2>/dev/null; done
  PIDS=(); wait 2>/dev/null; sleep 2
  rm -rf "$W/$tag"
}

i=0
for arm_name in $ARMS; do
  i=$((i+1))
  case $arm_name in
    base) b="$BASE";; cand) b="$CAND";; *) b="$arm_name";;
  esac
  # 交替先后手由 gperf.sh 的轮次负责；本腿是延迟分布，单轮内自洽
  arm "a$i-$arm_name" "$b" || echo "ARM $arm_name FAILED" | tee -a "$G/out/lat.$TAG.out"
done
echo "LAT done $(date +%T)" | tee -a "$G/out/lat.$TAG.out"
