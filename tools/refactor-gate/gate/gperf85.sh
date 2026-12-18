#!/bin/bash
# 任务 #85（坑 511 补腿）：给 #79 / #81 各建一条**真的会执行到被改代码**的性能腿。
#
# 为什么必须新造腿而不是复用 gperf 的四条：/home/zen/cjtmp/perf167/cfg/*.yaml 里
# `anytls` 与 `rule-provider` 各出现 0 次 ⇒ #79 的 Pointer.Load() 与 #81 的 StrategyHolder.get()
# 在 dl/up/udp/lat 四腿上一行都不跑。四腿那句「无退化」对这两项不构成证据（坑 511）。
#
# 两条腿的分工（诚实口径，别指望它们等价）：
#   ay —— anytls 吞吐腿。anytls.cj:660 的 paddingPtr.Load() 在 Session.writeLoop 里**逐包**执行，
#         1Gbps ≈ 10 万包/秒 ⇒ 每包省一对 lock/unlock 会被放大到可测。这条能量化 #79。
#   rs —— rule-provider 连接腿。StrategyHolder.get() 只在 RuleSet.Match 里被调，而规则匹配是
#         **每连接一次**（tunnel.cj:591）。每连接总成本 ~ms 级，原子 load 的差是几十 ns 量级
#         ⇒ 本腿定位是「覆盖 + 粗保护」（抓路径断裂、功能塌陷、数量级退化），
#         3% 级的精细结论要靠定向微基准，不在这里出（坑 510 同族：别拿低分辨力腿证小效应）。
#
# 两条腿都做成「路径没被执行 ⇒ 响」，而不是「路径没被执行 ⇒ 数字好看」：
#   ay：客户端唯一出口是 anytls，握手不通则 curl 必失败；
#   rs：MATCH 指向死端口(blackhole)，rule-set 没装载/没命中就落到它 ⇒ 请求必失败。
#   另有 `gperf85.sh nc` 三重自证（nc_rs ①②③ + nc_ay），点火采集前必须先过。
#
# 用法：
#   gperf85.sh nc                判据自证（不采数）：nc_rs ①②③ + nc_ay，任一不过 ⇒ 别采
#   gperf85.sh collect <tag>     BASE=件 CAND=件 跑 ROUNDS 轮 ay+rs，同轮交替先后手（坑 454）
#   gperf85.sh full [tag]        nc 通过后再 collect（入树链用的组合口径）
#   gperf85.sh baseline          BASE=CAND=出货件，两趟同件采集 -> out/perf85.noise.json（坑 510）
#   gperf85.sh judge <tag>       用 perf85.noise.json 判定（无该文件时 perfcmp 会退回固定红线并 WARN，
#                                那种「绿」没有同件背书，不许写进结论——坑 493）
# 前置：判定层要先注册新腿 —— python3 gate/patch_perfcmp85.py --apply && perfcmp.py --nc-th
# 纪律：坑 468/475 一律 zen 跑；坑 435 不与套跑/其它性能腿并发（开头等待）；空洞不许进判定。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
# 自我排斥锁：坑 435 的等待闸靠 pgrep 匹配别的腿，**匹配不到"另一个 gperf85 实例"**——
# 我刚刚就因为把同一条点火命令执行了两遍，让两条 85ab1 并发跑起来（两边读数同时作废）。
# 用 pgrep 自查不行（点火时的 `bash -c` 包装进程 cmdline 里也带着脚本名，会自匹配，坑 517），
# 所以走 flock：同一把锁只能被一个实例持有，与调用形式无关。
# 锁放 /tmp 而不是 $O：台架被 install 到第二个目录时 out/ 是各自独立的，而两条性能腿抢的是
# 同一批端口和同一台机器 ⇒ 锁必须全机唯一，否则"副本互斥"形同虚设。
LK=/tmp/cjgate.gperf85.lock
exec 9>"$LK"
flock -n 9 || { echo "ABORT：已有 gperf85 实例在跑（锁 $LK）⇒ 先确认再点火，别并发（坑 435）"; exit 1; }
W=$O/work85
C85=/home/zen/cjtmp/perf167/cfg85
D=/home/zen/cjtmp/hy2perf
ORIGIN_BIN=${ORIGIN_BIN:-/home/zen/MiaoMeng/artifacts/beta1/miaomeng-cli-linux-x86_64}
BASE=${BASE:-$ORIGIN_BIN}
CAND=${CAND:-$ORIGIN_BIN}
SZ=${SZ:-32}                      # ay 腿下载件体积(MB)
AY_NS=${AY_NS:-"1 4"}             # 必须是标量：${AY_NS:-"1 4"} 在 for 里不会分词（坑 485）
NPULL=${NPULL:-1200}              # rs 腿串行小对象请求数
SZKB=${SZKB:-16}
PAY_N=${PAY_N:-2000}
ROUNDS=${ROUNDS:-3}
LEGS=${LEGS:-"ay rs"}
TAGSEL=${TAGSEL:-cur}
OUT=$O/dlup85.out
GCSPY=${GCSPY:-$G/gcspy.so}
GC_ON=0
[ -f "$GCSPY" ] && [ "${GCSPY_OFF:-0}" != 1 ] && GC_ON=1

# 端口分段（与 gperf 的 1890x/18911、tls20 的 185xx 全错开）
AY_PORTS="18931 18933 18934 18935"
RS_PORTS="18941 18942 18943 18944"

[ "$(id -un)" = zen ] || { echo "FATAL 必须以 zen 运行（坑 468/484：root 跑会把 out/ 属主刷成 root）"; exit 1; }
for b in "$BASE" "$CAND"; do
  [ -x "$b" ] || { echo "FATAL 二进制不可执行：$b"; exit 1; }
done
export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative:${LD_LIBRARY_PATH:-}
export TMPDIR=/home/zen/cjtmp
HZ=$(getconf CLK_TCK)
PIDS=()
cleanup(){ for p in "${PIDS[@]}"; do kill -9 "$p" 2>/dev/null; done; }
trap cleanup EXIT INT TERM
stopall(){ for p in "$@"; do kill -9 "$p" 2>/dev/null; wait "$p" 2>/dev/null; done; PIDS=(); sleep 2; }
port_free(){ ! (exec 3<>"/dev/tcp/127.0.0.1/$1") 2>/dev/null; }
wait_port(){ for _ in $(seq 1 160); do (exec 3<>"/dev/tcp/127.0.0.1/$1") 2>/dev/null && { exec 3>&-; return 0; }; sleep 0.25; done; return 1; }
cpu(){ awk '{print $14+$15}' "/proc/$1/stat" 2>/dev/null; }
hwm(){ awk '/VmHWM/{print $2}' "/proc/$1/status" 2>/dev/null; }
minflt(){ awk '{print $10}' "/proc/$1/stat" 2>/dev/null; }
alive(){ kill -0 "$1" 2>/dev/null; }
profile_line(){ echo "档位 profile=$(cat /sys/firmware/acpi/platform_profile 2>/dev/null) epp=$(cat /sys/devices/system/cpu/cpufreq/policy0/energy_performance_preference 2>/dev/null) $(date +%T)"; }

# 就绪判据一律走 TCP 端口，不走日志字符串：测量臂把 log-level 压到 warning 之后
# "proxy listening at" 根本不会打印（早先用 info 行的写法会让每条腿白等 40 秒再假死）。
# 服务端的 mixed 监听是在全部入站起完之后才开的，所以它能通就说明 anytls/hy2 入站也已就位。
wait_srv(){ wait_port "$1" || { echo "${2:-} FATAL 服务端 $1 未就绪（配置载入失败？看对应 _s.log）" | tee -a "$OUT"; return 1; }; }

spawn(){
  local log=$1 lab=$2 bin=$3; shift 3
  local -a cmd=($bin)
  if [ "$GC_ON" = 1 ] && [ -n "$lab" ]; then
    LD_PRELOAD="$GCSPY" GCSPY_REQUIRE=1 GCSPY_LABEL="$lab" GCSPY_OUT="$W/${lab}.gc" \
    GCSPY_MS="${GCSPY_MS:-500}" "${cmd[@]}" "$@" > "$log" 2>&1 &
  else
    "${cmd[@]}" "$@" > "$log" 2>&1 &
  fi
}

# gc_of <标签> —— 拿不到打 '?'，绝不打 0：0 会被读成「本腿一次 GC 都没发生」（假绿）。
gc_of(){
  local f="$W/$1.gc" line v
  [ -s "$f" ] || { printf '?'; return; }
  line=$(grep ' exit ' "$f" | tail -1)
  [ -n "$line" ] || line=$(tail -1 "$f")
  v=${line##*count=}
  printf '%s' "${v%% *}"
}

pre(){
  local tag=$1 N=$2; shift 2
  case "$N" in ''|*[!0-9]*) echo "$tag FATAL N 非法：'$N'" | tee -a "$OUT"; return 1;; esac
  [ "$N" -ge 1 ] || { echo "$tag FATAL N=$N（<1 的腿什么都测不到）" | tee -a "$OUT"; return 1; }
  local pp
  for pp in "$@"; do
    port_free "$pp" || { echo "$tag FATAL 端口 $pp 被占（上一腿孤儿？）" | tee -a "$OUT"; return 1; }
  done
  return 0
}

waitpids(){
  local tag=$1; shift
  [ $# -ge 1 ] || { echo "$tag FATAL 一条流都没起来（判据空洞）" | tee -a "$OUT"; return 2; }
  wait "$@"
}

# quiet <src> <dst> —— 测量臂降日志：每连接一条 info 会把 #81 那点差值埋进日志格式化里。
quiet(){ sed 's/^log-level: info/log-level: warning/' "$1" > "$2"; }

# === ay：anytls 下载腿（两端同二进制，逐包 Pointer.Load 在路径上）===
leg_ay(){
  local tag=$1 BIN=$2 N=$3 CCFG=${4:-$C85/c_anytls.yaml}
  pre "$tag" "$N" $AY_PORTS || return 1
  [ -s "$(readlink -f "$D/www/h$SZ.bin" 2>/dev/null)" ] || \
    { echo "$tag FATAL 源件 $D/www/h$SZ.bin 不存在/为空" | tee -a "$OUT"; return 1; }
  rm -rf "$W/$tag"; mkdir -p "$W/$tag/chorig" "$W/$tag/sh" "$W/$tag/ch" "$W/$tag/ch/rules"
  ln -sf "$D/www/h$SZ.bin" "$W/$tag/chorig/h$SZ.bin"
  quiet "$C85/s_anytls.yaml" "$W/$tag/s_cfg.yaml"
  quiet "$CCFG" "$W/$tag/c_cfg.yaml"
  python3 -m http.server 18931 --bind 127.0.0.1 --directory "$W/$tag/chorig" > "$W/${tag}_origin.log" 2>&1 & local ORG=$!; PIDS+=($ORG)
  spawn "$W/${tag}_s.log" "${tag}-srv" "$BIN" -d "$W/$tag/sh" -f "$W/$tag/s_cfg.yaml"; local SP=$!; PIDS+=($SP)
  wait_srv 18935 "$tag" || { stopall $ORG $SP; return 1; }
  spawn "$W/${tag}_c.log" "${tag}-cli" "$BIN" -d "$W/$tag/ch" -f "$W/$tag/c_cfg.yaml"; local CP=$!; PIDS+=($CP)
  wait_port 18934 || { echo "$tag FATAL 客户端 mixed 18934 未就绪：$(tail -3 "$W/${tag}_c.log")" | tee -a "$OUT"; stopall $ORG $SP $CP; return 1; }
  sleep 2
  local B=$(cpu "$CP") S0=$(cpu "$SP") T0=$(date +%s.%N) pids=() RC=0
  for i in $(seq 1 "$N"); do
    curl -sf --max-time 240 --socks5-hostname 127.0.0.1:18934 -o "$W/$tag/dl$i.bin" \
      "http://127.0.0.1:18931/h$SZ.bin" > "$W/$tag/curl$i.out" 2>&1 & pids+=($!)
  done
  waitpids "$tag" "${pids[@]}" || RC=$?
  local T1=$(date +%s.%N) A=$(cpu "$CP") S1=$(cpu "$SP")
  # sha256 在计时窗口之外算：它要读满 N×32MB，塞进窗口就是拿校验时间换吞吐（坑 454 同源）
  local SRC_SHA=$(sha256sum "$D/www/h$SZ.bin" | cut -d' ' -f1)
  local WANT=$(stat -L -c %s "$D/www/h$SZ.bin") OK=OK SHORT=0 SHABAD=0 GOT=0 sz f
  for i in $(seq 1 "$N"); do
    sz=$(stat -c %s "$W/$tag/dl$i.bin" 2>/dev/null || echo 0); GOT=$((GOT+sz))
    [ "$sz" = "$WANT" ] || { OK=BAD; SHORT=$((SHORT+1)); }
    if [ -n "$SRC_SHA" ]; then
      f=$(sha256sum "$W/$tag/dl$i.bin" 2>/dev/null | cut -d' ' -f1)
      [ -n "$f" ] && [ "$f" = "$SRC_SHA" ] || { OK=BAD; SHABAD=$((SHABAD+1)); }
    fi
  done
  [ -n "$WANT" ] || { echo "$tag FATAL WANT 取不到（源件被换？）" | tee -a "$OUT"; stopall $ORG $SP $CP; return 1; }
  local CGC=$(gc_of "${tag}-cli") SGC=$(gc_of "${tag}-srv")
  # 行格式与 leg_dl 逐字段对齐 ⇒ perfcmp 的 RE_LEG 直接复用，ay 只是换了腿名（判定层补丁见 patch_perfcmp85.py）
  awk -v tag="$tag" -v n="$N" -v t0="$T0" -v t1="$T1" -v B="$B" -v A="$A" -v S0="$S0" -v S1="$S1" \
      -v hz="$HZ" -v sz="$SZ" -v ok="$OK" -v short="$SHORT" -v shabad="$SHABAD" -v rc="$RC" \
      -v got="$GOT" -v cgc="$CGC" -v sgc="$SGC" -v ch="$(hwm "$CP")" -v sh="$(hwm "$SP")" \
      'BEGIN{t=t1-t0; printf "%-18s N=%s %sMB rc=%s 完整性=%s(%d/%s) 长度不符=%d sha不符=%d 聚合=%.2fMB/s 客户端CPU=%.2fcore-s 服务端CPU=%.2fcore-s 客户端HWM=%sMB 服务端HWM=%sMB 客户端GC=%s 服务端GC=%s\n",
        tag,n,sz,rc,ok,n-short,n,short,shabad,got/1048576/t,(A-B)/hz,(S1-S0)/hz,int(ch/1024),int(sh/1024),cgc,sgc}' | tee -a "$OUT"
  stopall $ORG $SP $CP; rm -rf "$W/$tag"
}

# === rs：rule-provider 连接腿（每连接一次 StrategyHolder.get）===
leg_rs(){
  local tag=$1 BIN=$2 MODE=${3:-hit}
  pre "$tag" "$NPULL" $RS_PORTS || return 1
  rm -rf "$W/$tag"; mkdir -p "$W/$tag/chorig" "$W/$tag/sh" "$W/$tag/ch" "$W/$tag/ch/rules"
  head -c $((SZKB*1024)) /dev/urandom > "$W/$tag/chorig/small.bin"
  python3 "$G/payload85.py" "$W/$tag/ch/rules/perf_ipcidr.txt" "$MODE" "$PAY_N" > "$W/${tag}_payload.log" 2>&1 \
    || { echo "$tag FATAL payload 生成失败" | tee -a "$OUT"; return 1; }
  quiet "$C85/s_rules.yaml" "$W/$tag/s_cfg.yaml"
  quiet "$C85/c_rules.yaml" "$W/$tag/c_cfg.yaml"
  python3 -m http.server 18944 --bind 127.0.0.1 --directory "$W/$tag/chorig" > "$W/${tag}_origin.log" 2>&1 & local ORG=$!; PIDS+=($ORG)
  spawn "$W/${tag}_s.log" "${tag}-srv" "$BIN" -d "$W/$tag/sh" -f "$W/$tag/s_cfg.yaml"; local SP=$!; PIDS+=($SP)
  wait_srv 18943 "$tag" || { stopall $ORG $SP; return 1; }
  spawn "$W/${tag}_c.log" "${tag}-cli" "$BIN" -d "$W/$tag/ch" -f "$W/$tag/c_cfg.yaml"; local CP=$!; PIDS+=($CP)
  wait_port 18942 || { echo "$tag FATAL 客户端 mixed 18942 未就绪：$(tail -3 "$W/${tag}_c.log")" | tee -a "$OUT"; stopall $ORG $SP $CP; return 1; }
  # 预热 10 次：首包含连接池冷启动与 provider 首次装载，混进分位就是拿建立成本冒充匹配成本
  for _ in $(seq 1 10); do
    curl -s --max-time 30 --socks5 127.0.0.1:18942 -o /dev/null "http://127.0.0.1:18944/small.bin"
  done
  local B=$(cpu "$CP") S0=$(cpu "$SP") F0=$(minflt "$CP") SF0=$(minflt "$SP") T0=$(date +%s.%N) FAIL=0 OK=0
  : > "$W/$tag/samples.txt"
  for _ in $(seq 1 "$NPULL"); do
    local r
    r=$(curl -s --max-time 30 --socks5 127.0.0.1:18942 -o /dev/null -w '%{time_total}' \
        "http://127.0.0.1:18944/small.bin" 2>/dev/null) || FAIL=$((FAIL + 1))
    case "$r" in ''|*[!0-9.]*) FAIL=$((FAIL + 1));; *) OK=$((OK + 1)); echo "$r" >> "$W/$tag/samples.txt";; esac
  done
  local T1=$(date +%s.%N) A=$(cpu "$CP") S1=$(cpu "$SP") F1=$(minflt "$CP") SF1=$(minflt "$SP")
  python3 - "$tag" "$W/$tag/samples.txt" "$FAIL" "$OK" "$NPULL" "$SZKB" "$T0" "$T1" \
           "$B" "$A" "$S0" "$S1" "$HZ" "$(hwm "$CP")" "$(hwm "$SP")" "$F0" "$F1" "$SF0" "$SF1" \
           "$(gc_of "${tag}-cli")" "$(gc_of "${tag}-srv")" "$OUT" "$O/rs.$TAGSEL.jsonl" <<'PY'
import json, statistics as st, sys, time
(tag, sf, fail, ok, n, szkb, t0, t1, b, a, s0, s1, hz, chwm, shwm,
 f0, f1, sf0, sf1, cgc, sgc, out, jsonl) = sys.argv[1:24]
n, fail, ok, szkb, hz = int(n), int(fail), int(ok), int(szkb), int(hz)
tt = [float(x) for x in open(sf) if x.strip()]
wall = time.time() - float(t0)          # 用真实墙钟（含 curl 进程自身开销），不用样本和
if ok == 0 or fail > n // 20 or len(tt) != ok:
    # 空洞 / 大面积失败 / 样本与计数对不上 ⇒ 判据自己坏了，这臂不许出数（坑 489/499）
    bad = f"{tag:<18} RS FATAL 样本不可信：ok={ok} fail={fail} 样本数={len(tt)} ⇒ 整臂作废"
    print(bad)
    open(out, "a").write(bad + "\n")
    sys.exit(3)
def pct(xs, p):
    xs = sorted(xs)
    return xs[min(len(xs) - 1, max(0, int(round(p / 100.0 * (len(xs) - 1)))))]
rec = {"arm": tag, "samples": len(tt), "fail": fail, "size_kb": szkb,
       "rps": round(len(tt) / wall, 2),
       "p50_ms": round(pct(tt, 50) * 1000, 3), "p95_ms": round(pct(tt, 95) * 1000, 3),
       "p99_ms": round(pct(tt, 99) * 1000, 3), "mean_ms": round(st.mean(tt) * 1000, 3),
       "cli_cpu_s": round((int(a) - int(b)) / hz, 3), "srv_cpu_s": round((int(s1) - int(s0)) / hz, 3),
       "cli_hwm_mb": int(int(chwm or 0) / 1024), "srv_hwm_mb": int(int(shwm or 0) / 1024),
       "cli_minflt": int(f1) - int(f0), "srv_minflt": int(sf1) - int(sf0),
       "gc_cli": cgc, "gc_srv": sgc, "wall_s": round(wall, 3)}
print(f"{tag:<18} RS n={rec['samples']} fail={fail} rps={rec['rps']} p50={rec['p50_ms']}ms "
      f"p99={rec['p99_ms']}ms 客户端CPU={rec['cli_cpu_s']}core-s 服务端CPU={rec['srv_cpu_s']}core-s "
      f"客户端HWM={rec['cli_hwm_mb']}MB 客户端GC={cgc}")
open(out, "a").write(f"{tag:<18} RS n={rec['samples']} fail={fail} rps={rec['rps']}\n")
open(jsonl, "a").write(json.dumps(rec, ensure_ascii=False) + "\n")
PY
  local rc=$?
  stopall $ORG $SP $CP; rm -rf "$W/$tag"
  return $rc
}

# === nc：判据自证（三条不对齐 ⇒ 不许采数）===
# 注意这里**故意不降日志**：`match RuleSet(...)` 是 tunnel.cj:1105 的 Infoln，
# 它是「#81 的读路径真被走到」的直接书面证据，比「请求成功了」强得多。
nc_rs(){
  local T=$W/rsnc r=0 CP=0
  rm -rf "$T"; mkdir -p "$T/ch/rules" "$T/sh" "$T/chorig"
  head -c $((SZKB*1024)) /dev/urandom > "$T/chorig/small.bin"
  quiet "$C85/s_rules.yaml" "$T/s_cfg.yaml"                  # 服务端降日志，但入站仍会打印监听行
  cp -p "$C85/c_rules.yaml" "$T/c_cfg.yaml"                   # 客户端保持 info（要抓 match 行）
  python3 -m http.server 18944 --bind 127.0.0.1 --directory "$T/chorig" > "$T/origin.log" 2>&1 & local ORG=$!; PIDS+=($ORG)
  spawn "$T/s.log" "" "$BASE" -d "$T/sh" -f "$T/s_cfg.yaml"; local SP=$!; PIDS+=($SP)
  wait_srv 18943 nc_rs || { stopall $ORG $SP; return 1; }
  one(){  # one <hit|miss|none> —— 换 payload、重起客户端、发 1 个请求；返回 0=请求成功
    # 标签与模式同值（原写法要求传两个参数，调用处只传了一个 ⇒ set -u 下直接 unbound 退出）
    local lab=$1 mode=${2:-$1}
    if [ "$mode" = none ]; then rm -rf "$T/ch/rules"; else
      python3 "$G/payload85.py" "$T/ch/rules/perf_ipcidr.txt" "$mode" "$PAY_N" >/dev/null || return 2; fi
    spawn "$T/c_$lab.log" "" "$BASE" -d "$T/ch" -f "$T/c_cfg.yaml"; CP=$!; PIDS+=($CP)
    wait_port 18942 || echo "    [$lab] 客户端未起监听（可能载入即抛，见 c_$lab.log）"
    local ok=1
    curl -sf --max-time 30 --socks5 127.0.0.1:18942 -o /dev/null "http://127.0.0.1:18944/small.bin" || ok=0
    echo "    [$lab] 请求成功=$ok matchRuleSet行=$(grep -c 'match RuleSet' "$T/c_$lab.log" 2>/dev/null)"
    kill -9 "$CP" 2>/dev/null; wait "$CP" 2>/dev/null; PIDS=($ORG $SP); sleep 1
    [ "$ok" = 1 ]
  }
  echo "== nc_rs ① payload=hit：必须成功，且客户端日志必须有 match RuleSet 行 =="
  if one hit; then echo "  ① 如期通（provider 参与了决策）"; else echo "  ⇒ ① 不过：请求没成或 provider 没参与决策 ⇒ 本腿无牙"; r=1; fi
  echo "== nc_rs ② payload=miss（不含 127/8）：必须失败 ⇒ 落 MATCH→blackhole =="
  if one miss; then echo "  ⇒ ② 不过：不命中也能通 ⇒ RULE-SET 没在决策，本腿无牙"; r=1; else echo "  ② 如期失败"; fi
  echo "== nc_rs ③ payload 文件缺失：必须失败（起不来或请求被拒都算，不许静默放行）=="
  if one none; then echo "  ⇒ ③ 不过：payload 丢了还照样通 ⇒ 装载路径没依赖它"; r=1; else echo "  ③ 如期失败"; fi
  stopall $ORG $SP $CP
  if [ "$r" = 0 ]; then rm -rf "$T"; else echo "  诊断保留：$T（c_*.log/s.log/origin.log 不清，先定位断在哪一段）"; fi
  [ "$r" = 0 ] && echo "nc_rs OK：rule-provider 的决策路径由本腿背书" || echo "nc_rs FAIL"
  return $r
}

nc_ay(){
  local T=$W/aync
  rm -rf "$T"; mkdir -p "$T"
  echo "== nc_ay：客户端指向不存在的 anytls 端口(18999)，腿必须变红 =="
  sed 's/^    port: 18933/    port: 18999/' "$C85/c_anytls.yaml" > "$T/c_broken.yaml"
  grep -q 'port: 18999' "$T/c_broken.yaml" || { echo "  nc_ay FATAL 注入锚点没命中（配置被改过？）"; return 1; }
  leg_ay "aync-broken" "$BASE" 1 "$T/c_broken.yaml"
  if grep -q 'aync-broken.*完整性=BAD' "$OUT"; then
    echo "  ⇒ 变红，本腿确实在量 anytls 通路"
  else
    echo "  ⇒ 注入坏端口仍 OK ⇒ 流量没走 anytls，这条腿的结论不作数"; return 1
  fi
  stopall; rm -rf "$T"; return 0
}

nc(){
  mkdir -p "$W"
  : > "$O/nc85.out"
  OUT=$O/nc85.out
  local r=0 r1=0 r2=0
  nc_rs || r1=1
  nc_ay || r2=1
  echo "== nc 汇总：nc_rs=$([ $r1 = 0 ] && echo OK || echo FAIL) nc_ay=$([ $r2 = 0 ] && echo OK || echo FAIL) ==" | tee -a "$O/nc85.out"
  [ "$r1" = 0 ] && [ "$r2" = 0 ] || r=1
  echo "NC85: $([ "$r" = 0 ] && echo OK || echo FAIL)" | tee -a "$O/nc85.out"
  return $r
}

# === 采集 ===
collect(){
  TAGSEL=$1
  mkdir -p "$W"
  OUT=$O/dlup.$TAGSEL.out
  : > "$OUT"; : > "$O/rs.$TAGSEL.jsonl"
  profile_line | tee -a "$OUT"
  echo "# #85 补腿：ay=anytls 吞吐(能量化 #79)；rs=rule-provider 连接(#81 覆盖，精细结论不在此腿)" | tee -a "$OUT"
  echo "GC 探针=$([ $GC_ON = 1 ] && echo "on($GCSPY)" || echo off) BASE=$BASE CAND=$CAND ROUNDS=$ROUNDS AY_NS='$AY_NS' NPULL=$NPULL" | tee -a "$OUT"
  for r in $(seq 1 "$ROUNDS"); do
    for leg in $LEGS; do
      case $leg in
        ay) for n in $AY_NS; do
              if [ $((r % 2)) = 1 ]; then leg_ay "ay-r${r}n${n}-base" "$BASE" "$n"; leg_ay "ay-r${r}n${n}-cand" "$CAND" "$n"
              else leg_ay "ay-r${r}n${n}-cand" "$CAND" "$n"; leg_ay "ay-r${r}n${n}-base" "$BASE" "$n"; fi
            done;;
        rs) if [ $((r % 2)) = 1 ]; then leg_rs "rs-r${r}-base" "$BASE"; leg_rs "rs-r${r}-cand" "$CAND"
            else leg_rs "rs-r${r}-cand" "$CAND"; leg_rs "rs-r${r}-base" "$BASE"; fi;;
        *) echo "未知腿 '$leg'（本脚本只有 ay / rs）" | tee -a "$OUT"; return 1;;
      esac
    done
  done
  # 臂数完整性自查：带着空洞进判定 = 少几根 arm 的假绿（坑 482/495 同族）
  local narm=$(grep -cE '^ay-r[0-9]+n[0-9]+-(base|cand)' "$OUT")
  local nrs=$(grep -c '"arm": *"rs-r' "$O/rs.$TAGSEL.jsonl" 2>/dev/null)
  local need=$((ROUNDS * $(echo $AY_NS | wc -w) * 2))
  grep -E '^ay-' "$OUT" > "$O/ay.$TAGSEL.out" || true
  [ "$narm" = "$need" ] || { echo "GAP ay 臂数 $narm != 期望 $need ⇒ 本轮作废"; return 1; }
  [ "${nrs:-0}" = "$((ROUNDS * 2))" ] || { echo "GAP rs 臂数 ${nrs:-0} != 期望 $((ROUNDS * 2)) ⇒ 本轮作废"; return 1; }
  echo "COLLECT85 done $(date +%T)（ay 臂 $narm/$need，rs 臂 $nrs）" | tee -a "$OUT"
}

# 坑 435：不与套跑/别的性能腿并发。注意 'bash gperf\.sh' 不会误配自家 'bash gperf85.sh'。
gate(){
  echo "== 等待前序套跑/性能腿/入树链退出（坑 435）=="
  while pgrep -f 'run_gate\.sh g0$' >/dev/null || pgrep -f '(nc1[0-9][0-9]|ref85|bench81|bench83)\.sh$' >/dev/null \
     || pgrep -f 'step2[a-g]\.sh$' >/dev/null || pgrep -f 'gperf\.sh' >/dev/null \
     || pgrep -f 'gate/(gperf|glog|gload|gctl|gstorm)[.]' >/dev/null; do sleep 15; done
  echo "前序已退出 $(date +%T)"
}

case "${1:-}" in
nc) gate; nc;;
collect) gate; collect "${2:?需要 tag}";;
full) gate; nc || { echo "ABORT：判据自证没过，不采数"; exit 1; }; collect "${2:?需要 tag}";;
baseline)
  # 同件两趟建带（坑 510：先知道这条腿能分辨多少，再谈 3% 红线）。
  # 必须在 perfcmp 注册新腿之后跑，否则 --write 出来的 JSON 里根本没有 ay/rs 臂。
  gate
  [ "$BASE" = "$CAND" ] || { echo "FATAL 建带要同件：BASE=CAND=\$ORIGIN_BIN（现在是 '$BASE' vs '$CAND'）"; exit 1; }
  grep -q 'KEYS_RS' "$G/perfcmp.py" || { echo "FATAL perfcmp.py 还没注册 ay/rs（先 python3 $G/patch_perfcmp85.py --apply）"; exit 1; }
  collect 85b1 || { echo "BASELINE ABORT：85b1 采集有空洞，不建带"; exit 1; }
  collect 85b2 || { echo "BASELINE ABORT：85b2 采集有空洞，不建带"; exit 1; }
  python3 "$G/perfcmp.py" --tag 85b1 --write
  python3 "$G/perfcmp.py" --tag 85b2 --write
  python3 "$G/noise85.py" || exit 1
  echo "perf85 baseline -> $O/perf85.noise.json（判定：perfcmp.py --tag <t> --noise $O/perf85.noise.json）"
  ;;
judge)
  t=${2:?需要 tag}
  python3 "$G/perfcmp.py" --tag "$t" --noise "$O/perf85.noise.json"
  ;;
*) sed -n '2,31p' "$0"; exit 2;;
esac
