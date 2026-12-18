#!/bin/bash
# Step 1 性能腿编排：G4 下载 / G5 上传 + UDP / G6 延迟分位。
# 口径：同一腿内 base(基线二进制) ↔ cand(当前构建) **交替先后手**，只认同轮配对差值（坑 454）；
#      两端（服务端 + 客户端）都用被测二进制，量的是全栈不退化。
# 纪律：坑 468/475 一律 zen 运行；端口预检；VmHWM 取峰值而非瞬时；超时哨兵必开。
# v2 新增（补计划 §G4/G5 明确要求的两项口径）：
#   ① sha256 内容校验：只看体积会把「体积对、内容错」的静默损坏判成 OK，而 #62 那类正是截断/错位；
#   ② GC 次数：LD_PRELOAD 探针 gcspy.so 读 CJ_MCC_GetGCCount，不改一行内核代码拿到本腿累计值。
# 用法：
#   gperf.sh collect <tag>      BASE=.. CAND=.. 跑 dl/up/udp/lat 四腿
#   gperf.sh baseline           BASE=CAND=出货件，连采 2 次 -> out/perf.baseline.json
#   gperf.sh check [cur]        BASE=基线件 CAND=当前构建，采完 perfcmp 判红
#   gperf.sh nc                 CAND 用 taskset 绑单核 -> perfcmp 必须 RED
set -u
# 自我排斥锁（坑 519）：pgrep 等待闸只盯别的腿，看不见"另一个 gperf 实例"⇒ 同一条点火命令重复
# 执行就是两条性能腿并发，两边读数同时作废。锁放 /tmp（全机唯一），与调用形式/台架目录无关。
LK=/tmp/cjgate.gperf.lock
exec 9>"$LK"
flock -n 9 || { echo "ABORT：已有 gperf 实例在跑（锁 $LK）⇒ 先确认再点火，别并发（坑 435）"; exit 1; }
G=/home/zen/cjtmp/gate
O=$G/out
W=$O/work
D=/home/zen/cjtmp/hy2perf
CFG=/home/zen/cjtmp/perf167/cfg
ORIGIN_BIN=${ORIGIN_BIN:-/home/zen/MiaoMeng/artifacts/beta1/miaomeng-cli-linux-x86_64}
BASE=${BASE:-$ORIGIN_BIN}
CAND=${CAND:-$ORIGIN_BIN}
SZ=${SZ:-32}
NS=${NS:-"1 4 8"}
UP_NS=${UP_NS:-"1 4"}          # 必须是标量：${UP_NS:-"1 4"} 在 for 里不会分词（坑 485）
ROUNDS=${ROUNDS:-2}
NPULL=${NPULL:-200}
UDP_N=${UDP_N:-4000}
UDP_STREAMS=${UDP_STREAMS:-4}
LEGS=${LEGS:-"dl up udp lat"}
GCSPY=${GCSPY:-$G/gcspy.so}
# GC 探针只在文件存在时挂；挂上就两侧同价（base/cand 都挂），否则 A/B 差值里混进探针本身。
GC_ON=0
[ -f "$GCSPY" ] && [ "${GCSPY_OFF:-0}" != 1 ] && GC_ON=1

export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative:${LD_LIBRARY_PATH:-}
export TMPDIR=/home/zen/cjtmp
HZ=$(getconf CLK_TCK)
PIDS=()
cleanup(){ for p in "${PIDS[@]}"; do kill -9 "$p" 2>/dev/null; done; }
trap cleanup EXIT INT TERM
port_free(){ ! (exec 3<>"/dev/tcp/127.0.0.1/$1") 2>/dev/null; }
# udp_free <port> —— 判「本地能不能占住这个 UDP 口」只能用 bind。
# 上一版写的是 `! (exec 3<>/dev/udp/127.0.0.1/$1)`：UDP 是面向报文的，bash 打开 /dev/udp
# 永远成功（rc=0）⇒ 取反后恒假 ⇒ **整条 udp 腿从没跑过**，每轮都打印 "FATAL udp 18961 被占"
# 而 ss 里根本没有进程占着它（坑 488）。
udp_free(){ python3 -c "
import socket,sys
s=socket.socket()
try: s.bind(('127.0.0.1',int(sys.argv[1])))
except OSError: sys.exit(1)
finally: s.close()
" "$1" 2>/dev/null; }
wait_port(){ for _ in $(seq 1 160); do (exec 3<>"/dev/tcp/127.0.0.1/$1") 2>/dev/null && { exec 3>&-; return 0; }; sleep 0.25; done; return 1; }
wait_hy2(){ for _ in $(seq 1 160); do grep -q "18901" "$1" 2>/dev/null && return 0; sleep 0.25; done; return 1; }
cpu(){ awk '{print $14+$15}' "/proc/$1/stat" 2>/dev/null; }
hwm(){ awk '/VmHWM/{print $2}' "/proc/$1/status" 2>/dev/null; }
minflt(){ awk '{print $10}' "/proc/$1/stat" 2>/dev/null; }

# spawn <log> <gc标签> <bin> [args...] —— 后台起被测进程，调用方取 $!。
# 两条修：
#  ① BIN 允许是 "taskset -c 0 /path/bin"（NC 腿就是这么写的），老写法 "$BIN" 整串当一个命令名
#     ⇒ command not found ⇒ NC 从未真正变红（坑 485 的引号家族）；这里故意分词。
#  ② 挂 gcspy 只在 <gc标签> 非空时，且 GCSPY_REQUIRE 只对本进程生效（子进程继承会被闸挡住）。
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

# gc_of <gc标签> —— 取本腿累计 GC 次数：优先 exit 行（正常/BLOCK 处理收尾），否则最后一行 tick。
# 拿不到打 '?'，绝不打 0：0 会被下游读成「这条腿一次 GC 都没发生」，那是假绿。
gc_of(){
  local f="$W/$1.gc" line v
  [ -s "$f" ] || { printf '?'; return; }
  line=$(grep ' exit ' "$f" | tail -1)
  [ -n "$line" ] || line=$(tail -1 "$f")
  v=${line##*count=}
  printf '%s' "${v%% *}"
}

# pre <tag> <N> <tcp端口...> —— 开工前两件事：N 必须是整数、TCP 端口必须真空闲。
# 不这么做的后果本批实测（坑 485）：N 传成 "1 4" => seq 空转 => pids 空 => 裸 wait
# 等自家后台核心 => 挂 54 分钟；18911 被上一腿孤儿 origin 占着 => 全程 404 而 curl 仍 rc=0，
# 报出 "聚合=3604MB/s" 的假数值。判据可以红，不能假。
pre(){
  local tag=$1 N=$2; shift 2
  case "$N" in ''|*[!0-9]*) echo "$tag FATAL N 非法：'$N'" | tee -a "$OUT"; return 1;; esac
  [ "$N" -ge 1 ] || { echo "$tag FATAL N=$N（<1 的腿什么都测不到）" | tee -a "$OUT"; return 1; }
  local pp
  for pp in "$@"; do
    port_free "$pp" || { echo "$tag FATAL 端口 $pp 被占（上一腿孤儿？pgrep -f 'http.server $pp'）" | tee -a "$OUT"; return 1; }
  done
  return 0
}

# waitpids <tag> <pids...> —— 空列表时绝不裸 wait（裸 wait = 等后台核心，就是那次 54 分钟）
waitpids(){
  local tag=$1; shift
  [ $# -ge 1 ] || { echo "$tag FATAL 一条流都没起来（判据空洞）" | tee -a "$OUT"; return 2; }
  wait "$@"
}

# alive <pid> —— 上一版漏定义了这个 helper，于是 `! alive` 恒真：每条 dl/up 腿都打印
# "FATAL origin 秒退"，把 12 条好腿全判死（判据可以红，不能假）。
alive(){ kill -0 "$1" 2>/dev/null; }

profile_line(){ echo "档位 profile=$(cat /sys/firmware/acpi/platform_profile 2>/dev/null) epp=$(cat /sys/devices/system/cpu/cpufreq/policy0/energy_performance_preference 2>/dev/null) $(date +%T)"; }

# up <tag> <bin> <N>  —— 下载腿（服务端+客户端同为 <bin>）
leg_dl(){
  local tag=$1 BIN=$2 N=$3
  pre "$tag" "$N" 18902 18903 18911 || return 1
  [ -s "$(readlink -f "$D/www/h$SZ.bin" 2>/dev/null)" ] || \
    { echo "$tag FATAL 源件 $D/www/h$SZ.bin 不存在/为空" | tee -a "$OUT"; return 1; }
  rm -rf "$W/$tag"; mkdir -p "$W/$tag/chorig"
  ln -sf "$D/www/h$SZ.bin" "$W/$tag/chorig/h$SZ.bin"
  python3 -m http.server 18911 --bind 127.0.0.1 --directory "$W/$tag/chorig" > "$W/${tag}_origin.log" 2>&1 & local ORG=$!; PIDS+=($ORG)
  spawn "$W/${tag}_s.log" "${tag}-srv" "$BIN" -d "$W/$tag/sh" -f "$CFG/s_brutal.yaml"; local SP=$!; PIDS+=($SP)
  sleep 1
  spawn "$W/${tag}_c.log" "${tag}-cli" "$BIN" -d "$W/$tag/ch" -f "$CFG/c_brutal.yaml"; local CP=$!; PIDS+=($CP)
  sleep 1
  alive "$ORG" || { echo "$tag FATAL origin 秒退：$(tail -1 "$W/${tag}_origin.log")" | tee -a "$OUT"; stopall $ORG $SP $CP; return 1; }
  wait_hy2 "$W/${tag}_s.log" && wait_port 18911 && wait_port 18902 || { echo "$tag FATAL 未就绪" | tee -a "$OUT"; stopall $ORG $SP $CP; return 1; }
  sleep 2
  local B=$(cpu "$CP") S0=$(cpu "$SP") T0=$(date +%s.%N) pids=() RC=0
  for i in $(seq 1 "$N"); do
    curl -sf --max-time 240 --socks5-hostname 127.0.0.1:18902 -o "$W/$tag/dl$i.bin" \
      "http://127.0.0.1:18911/h$SZ.bin" > "$W/$tag/curl$i.out" 2>&1 & pids+=($!)
  done
  waitpids "$tag" "${pids[@]}" || RC=$?
  local T1=$(date +%s.%N) A=$(cpu "$CP") S1=$(cpu "$SP")
  # sha256 在计时结束之后算：它要读满 N×32MB，塞进窗口里就是拿校验时间换吞吐（坑 454 同源）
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
  awk -v tag="$tag" -v n="$N" -v t0="$T0" -v t1="$T1" -v B="$B" -v A="$A" -v S0="$S0" -v S1="$S1" \
      -v hz="$HZ" -v sz="$SZ" -v ok="$OK" -v short="$SHORT" -v shabad="$SHABAD" -v rc="$RC" \
      -v got="$GOT" -v want="$WANT" -v cgc="$CGC" -v sgc="$SGC" \
      -v ch="$(hwm "$CP")" -v sh="$(hwm "$SP")" \
      'BEGIN{t=t1-t0; printf "%-18s N=%s %sMB rc=%s 完整性=%s(%d/%s) 长度不符=%d sha不符=%d 实收=%.1fMB 聚合=%.2fMB/s 客户端CPU=%.2fcore-s 服务端CPU=%.2fcore-s 客户端HWM=%sMB 服务端HWM=%sMB 客户端GC=%s 服务端GC=%s\n",
        tag,n,sz,rc,ok,n-short,n,short,shabad,got/1048576,got/1048576/t,(A-B)/hz,(S1-S0)/hz,int(ch/1024),int(sh/1024),cgc,sgc}' | tee -a "$OUT"
  stopall $ORG $SP $CP; rm -rf "$W/$tag"
}

# leg_up <tag> <bin> <N>  —— 上传腿（PUT 128MB 到能收 body 的 origin）
leg_up(){
  local tag=$1 BIN=$2 N=$3
  pre "$tag" "$N" 18902 18903 18911 || return 1
  UPSZ=${UPSZ:-128}
  case "$UPSZ" in ''|*[!0-9]*) echo "$tag FATAL UPSZ 非法：'$UPSZ'" | tee -a "$OUT"; return 1;; esac
  rm -rf "$W/$tag"; mkdir -p "$W/$tag/chorig"
  head -c $((UPSZ*1024*1024)) /dev/zero > "$W/$tag/chorig/upload.bin"
  python3 "$G/origin_put169.py" --port 18911 --dir "$W/$tag/chorig" > "$W/${tag}_origin.log" 2>&1 & local ORG=$!; PIDS+=($ORG)
  spawn "$W/${tag}_s.log" "${tag}-srv" "$BIN" -d "$W/$tag/sh" -f "$CFG/s_brutal.yaml"; local SP=$!; PIDS+=($SP)
  sleep 1
  spawn "$W/${tag}_c.log" "${tag}-cli" "$BIN" -d "$W/$tag/ch" -f "$CFG/c_brutal.yaml"; local CP=$!; PIDS+=($CP)
  sleep 1
  alive "$ORG" || { echo "$tag FATAL origin 秒退：$(tail -1 "$W/${tag}_origin.log")" | tee -a "$OUT"; stopall $ORG $SP $CP; return 1; }
  wait_hy2 "$W/${tag}_s.log" && wait_port 18911 && wait_port 18902 || { echo "$tag FATAL 未就绪" | tee -a "$OUT"; stopall $ORG $SP $CP; return 1; }
  sleep 2
  local B=$(cpu "$CP") S0=$(cpu "$SP") T0=$(date +%s.%N) pids=() RC=0
  for i in $(seq 1 "$N"); do
    curl -sf --max-time 240 -X PUT --upload-file "$W/$tag/chorig/upload.bin" \
      --socks5-hostname 127.0.0.1:18902 "http://127.0.0.1:18911/up$i.bin" > "$W/$tag/curl$i.out" 2>&1 & pids+=($!)
  done
  waitpids "$tag" "${pids[@]}" || RC=$?
  local T1=$(date +%s.%N) A=$(cpu "$CP") S1=$(cpu "$SP")
  # 上传腿的 sha 拿不到就别装：origin 只在 body 收完才改名 .recv，rc=28 截断时根本没有落盘件
  local SRC_SHA=$(sha256sum "$W/$tag/chorig/upload.bin" | cut -d' ' -f1)
  local WANT=$((UPSZ*1024*1024)) OK=OK SHORT=0 SHABAD=0 SHAHAVE=0 GOT=0 sz f
  for i in $(seq 1 "$N"); do
    # origin 落盘名带 .recv（见 origin_put169.py：不加后缀会在上传过程中覆盖源文件）
    sz=$(stat -c %s "$W/$tag/chorig/up$i.bin.recv" 2>/dev/null || echo 0); GOT=$((GOT+sz))
    [ "$sz" = "$WANT" ] || { OK=BAD; SHORT=$((SHORT+1)); }
    if [ -s "$W/$tag/chorig/up$i.bin.recv" ]; then
      SHAHAVE=$((SHAHAVE+1))
      f=$(sha256sum "$W/$tag/chorig/up$i.bin.recv" | cut -d' ' -f1)
      [ -n "$f" ] && [ "$f" = "$SRC_SHA" ] || { OK=BAD; SHABAD=$((SHABAD+1)); }
    fi
  done
  local CGC=$(gc_of "${tag}-cli") SGC=$(gc_of "${tag}-srv")
  awk -v tag="$tag" -v n="$N" -v t0="$T0" -v t1="$T1" -v B="$B" -v A="$A" -v S0="$S0" -v S1="$S1" \
      -v hz="$HZ" -v sz="$UPSZ" -v ok="$OK" -v short="$SHORT" -v shabad="$SHABAD" -v have="$SHAHAVE" \
      -v rc="$RC" -v got="$GOT" -v cgc="$CGC" -v sgc="$SGC" \
      -v ch="$(hwm "$CP")" -v sh="$(hwm "$SP")" \
      'BEGIN{t=t1-t0; printf "%-18s N=%s %sMB rc=%s 完整性=%s(%d/%s) 长度不符=%d sha不符=%d(校%d个) 实收=%.1fMB 聚合=%.2fMB/s 客户端CPU=%.2fcore-s 服务端CPU=%.2fcore-s 客户端HWM=%sMB 服务端HWM=%sMB 客户端GC=%s 服务端GC=%s\n",
        tag,n,sz,rc,ok,n-short,n,short,shabad,have,got/1048576,got/1048576/t,(A-B)/hz,(S1-S0)/hz,int(ch/1024),int(sh/1024),cgc,sgc}' | tee -a "$OUT"
  stopall $ORG $SP $CP; rm -rf "$W/$tag"
}

# leg_udp <tag> <bin>
leg_udp(){
  local tag=$1 BIN=$2
  pre "$tag" "$UDP_N" 18902 18903 || return 1
  rm -rf "$W/$tag"; mkdir -p "$W/$tag/ch" "$W/$tag/sh"
  if ! udp_free 18961; then
    # 上一腿被 kill 时 echo 端会留成孤儿（cmdline 不含 out/，队列的 clean 抓不到）；
    # 只清自家台架脚本，绝不碰在线服务。方括号是防 pkill -f 自匹配（坑 477）。
    pkill -9 -f 'udpprobe[.]py echo --port 1896' 2>/dev/null
    for _ in $(seq 1 10); do udp_free 18961 && break; sleep 0.5; done
  fi
  udp_free 18961 || { echo "$tag FATAL udp 18961 被占" | tee -a "$OUT"; return 1; }
  python3 "$G/udpprobe.py" echo --port 18961 > "$W/${tag}_echo.log" 2>&1 & local EC=$!; PIDS+=($EC)
  spawn "$W/${tag}_s.log" "${tag}-srv" "$BIN" -d "$W/$tag/sh" -f "$CFG/s_brutal.yaml"; local SP=$!; PIDS+=($SP)
  sleep 1
  spawn "$W/${tag}_c.log" "${tag}-cli" "$BIN" -d "$W/$tag/ch" -f "$CFG/c_brutal.yaml"; local CP=$!; PIDS+=($CP)
  wait_hy2 "$W/${tag}_s.log" && wait_port 18902 || { echo "$tag FATAL 未就绪" | tee -a "$OUT"; stopall $EC $SP $CP; return 1; }
  sleep 2
  local B=$(cpu "$CP") S0=$(cpu "$SP")
  python3 "$G/udpprobe.py" probe --socks 127.0.0.1:18902 --target 127.0.0.1:18961 \
    --n "$UDP_N" --streams "$UDP_STREAMS" --tag "$tag" --out "$O/udp.$TAGSEL.jsonl" \
    > "$W/${tag}_udp.out" 2>&1
  local rc=$?
  local A=$(cpu "$CP") S1=$(cpu "$SP")
  local CGC=$(gc_of "${tag}-cli") SGC=$(gc_of "${tag}-srv")
  python3 - "$tag" "$O/udp.$TAGSEL.jsonl" "$B" "$A" "$S0" "$S1" "$HZ" "$(hwm "$CP")" "$(hwm "$SP")" "$CGC" "$SGC" >> "$OUT" <<'PY'
import json, sys
tag, out, b, a, s0, s1, hz, ch, sh, cgc, sgc = sys.argv[1:12]
rec = [json.loads(l) for l in open(out) if l.strip()]
r = next((x for x in reversed(rec) if x["arm"] == tag), None)
if r is None:
    print(f"{tag:<18} UDP 无采样（ASSOCIATE 失败？）"); sys.exit(0)
hz = int(hz)
print(f'{tag:<18} UDP pkts={r["packets"]} 丢包={r["loss_pct"]}% pps={r["pps"]} '
      f'p50={r["p50_ms"]}ms p95={r["p95_ms"]}ms p99={r["p99_ms"]}ms '
      f'客户端CPU={(int(a)-int(b))/hz:.2f}core-s 服务端CPU={(int(s1)-int(s0))/hz:.2f}core-s '
      f'客户端HWM={int(ch or 0)//1024}MB 服务端HWM={int(sh or 0)//1024}MB '
      f'客户端GC={cgc} 服务端GC={sgc}')
PY
  [ $rc -ne 0 ] && echo "$tag UDP probe 退出码 $rc（丢包非零）" | tee -a "$OUT"
  stopall $EC $SP $CP; rm -rf "$W/$tag"
}

stopall(){ for p in "$@"; do kill -9 "$p" 2>/dev/null; done; wait 2>/dev/null; PIDS=(); sleep 2; }

collect(){
  TAGSEL=$1
  mkdir -p "$W"
  OUT=$O/dlup.$TAGSEL.out
  : > "$OUT"; : > "$O/udp.$TAGSEL.jsonl"; rm -f "$O/lat.$TAGSEL.jsonl"
  profile_line | tee -a "$OUT"
  echo "GC 探针=$([ $GC_ON = 1 ] && echo "on($GCSPY)" || echo off) 周期=${GCSPY_MS:-500}ms" | tee -a "$OUT"
  for r in $(seq 1 "$ROUNDS"); do
    for leg in $LEGS; do
      case $leg in
        dl) for n in $NS; do
              if [ $((r % 2)) = 1 ]; then leg_dl "dl-r${r}n${n}-base" "$BASE" "$n"; leg_dl "dl-r${r}n${n}-cand" "$CAND" "$n"
              else leg_dl "dl-r${r}n${n}-cand" "$CAND" "$n"; leg_dl "dl-r${r}n${n}-base" "$BASE" "$n"; fi
            done;;
        up) UPSZ=${UPSZ:-128}
            for n in $UP_NS; do
              if [ $((r % 2)) = 1 ]; then leg_up "up-r${r}n${n}-base" "$BASE" "$n"; leg_up "up-r${r}n${n}-cand" "$CAND" "$n"
              else leg_up "up-r${r}n${n}-cand" "$CAND" "$n"; leg_up "up-r${r}n${n}-base" "$BASE" "$n"; fi
            done;;
        udp) if [ $((r % 2)) = 1 ]; then leg_udp "udp-r${r}-base" "$BASE"; leg_udp "udp-r${r}-cand" "$CAND"
             else leg_udp "udp-r${r}-cand" "$CAND"; leg_udp "udp-r${r}-base" "$BASE"; fi;;
        lat) BASE="$BASE" CAND="$CAND" NPULL="$NPULL" TAG="$TAGSEL" bash "$G/g6_lat.sh" >> "$OUT" 2>&1;;
      esac
    done
  done
  echo "COLLECT $TAGSEL done $(date +%T)" | tee -a "$OUT"
  # 判据空洞自查：FATAL = 门禁自己坏了 => 这轮采集作废（否则 perfcmp 只是"少几根 arm"，
  # .done.gperf 照样被 touch，空基线骗过 Step 1 验收 —— 坑 482/484 同类）。
  # 完整性 BAD 不一样：那是被测件真断流（#62 那类内核缺陷），必须入档让 perfcmp 判红，不能当没测到。
  local nfatal nbad narms nsha ngcq
  nfatal=$(grep -c 'FATAL' "$OUT" 2>/dev/null); nbad=$(grep -c '完整性=BAD' "$OUT" 2>/dev/null)
  nsha=$(grep -cE 'sha不符=[1-9]' "$OUT" 2>/dev/null)
  narms=$(grep -cE '^(dl|up)-r[0-9]+n[0-9]+-(base|cand)[[:space:]]' "$OUT" 2>/dev/null)
  # GC 探针自证：全 '?' = 一个都没挂上（shim 或环境变量断了）；全 0 = 要么真没 GC、要么计数器不可信，
  # 两种都必须写在脸上，否则下游把 0 读成结论。
  ngcq=$(grep -c '客户端GC=?' "$OUT" 2>/dev/null)
  local ngc=$(grep -coE '客户端GC=[0-9]+' "$OUT" 2>/dev/null)
  local allzero=0
  [ "${ngc:-0}" -gt 0 ] && [ "$(grep -oE '客户端GC=[0-9]+ 服务端GC=[0-9]+' "$OUT" | grep -cE 'GC=[1-9]')" = 0 ] && allzero=1
  # need 只按本轮真跑的腿算：短腿自证（LEGS=dl）拿全量 need 会被判成空洞（坑 482 反向误伤）
  local nper=0
  case " $LEGS " in *" dl "*) nper=$((nper + $(echo $NS | wc -w)));; esac
  case " $LEGS " in *" up "*) nper=$((nper + $(echo $UP_NS | wc -w)));; esac
  local need=$((ROUNDS * nper * 2))
  # 只在真空洞时喊 HOLLOW：通过时也打 HOLLOW 等于训练读者忽略它（坑 495②）。
  local hlabel=OK
  { [ "${nfatal:-0}" != 0 ] || [ "${narms:-0}" -lt "$need" ]; } && hlabel=BAD
  echo "HOLLOW-$hlabel $TAGSEL：FATAL=$nfatal 计数腿=$narms/需 $need（完整性 BAD=$nbad sha不符=$nsha 属被测件问题，入档判红不作废）" | tee -a "$OUT"
  if [ "$GC_ON" = 1 ] && [ "${ngcq:-0}" = 0 ] && [ "${ngc:-0}" -gt 0 ]; then
    echo "GCLINE $TAGSEL：采样臂=$ngc" | tee -a "$OUT"
    [ "$allzero" = 1 ] && echo "GC 自证存疑 $TAGSEL：所有臂 count=0，未过正向对照前不得读成『本腿无 GC』" | tee -a "$OUT"
  elif [ "$GC_ON" = 1 ]; then
    echo "GC 自证 BAD $TAGSEL：探针已挂但无臂落读数（'?'=$ngcq 有效=$ngc）⇒ GC 列不进本轮结论" | tee -a "$OUT"
  else
    echo "GC 自证 未挂 $TAGSEL：GCSPY 关闭 ⇒ 本轮无 GC 列" | tee -a "$OUT"
  fi
  [ "${nfatal:-0}" = 0 ] && [ "${narms:-0}" -ge "$need" ]
}

# 判定层收尾：perfcmp 落 JSON → 自洽漂移 → 同件噪声地板 → 写基线。
# 单独成步是为了「改了判定不必重跑 40 分钟台架」（坑 496：perfcmp 一个 KeyError 就把基线打断，
# 而旧代码还无条件 echo "-> perf.baseline.json"，产物不存在也报成功）。
perf_post(){
  python3 - <<'PY'
import json,os,subprocess,sys
O="/home/zen/cjtmp/gate/out"
for t in ("b1","b2"):
    subprocess.run([sys.executable,"/home/zen/cjtmp/gate/perfcmp.py","--tag",t,"--write"],check=False)
def arms(t):
    p=os.path.join(O,f"perf.{t}.json")
    if not os.path.exists(p): print(f"PERF POST BAD：缺 {p}（判定层没跑成，本轮不得记基线）"); sys.exit(1)
    return json.load(open(p,encoding="utf-8"))["arms"]
a,b=arms("b1"),arms("b2")
# 按腿取指标：udp 臂的 mbps 是 0.0x 的派生量（相对差毫无意义），lat 臂没有 pps——
# 拿一张全指标表统一算噪声会造出一堆"判据失效臂"假告警，这里与 perfcmp 的 KEYS_* 对齐。
LEGMET={"dl":("mbps","cpu_cli","cpu_srv","hwm_cli","hwm_srv"),
        "up":("mbps","cpu_cli","cpu_srv","hwm_cli","hwm_srv"),
        "lat":("p50_ms","p95_ms","p99_ms","cli_hwm_mb","cli_cpu_cores","cli_minflt"),
        "udp":("pps","p50_ms","p95_ms","p99_ms")}
def legof(k):
    p=k.split("-")[0]
    return p if p in LEGMET else "udp"
def mets(k): return LEGMET[legof(k)]
def rel(x,y):
    return 100.0*(y-x)/x if (isinstance(x,(int,float)) and isinstance(y,(int,float)) and x) else None
drift=[];noise={}
for k in sorted(set(a)&set(b)):
    for m in mets(k):
        d=rel(a[k].get(m),b[k].get(m))
        if d is None: continue
        noise.setdefault(k,[]).append(abs(d))
        if abs(d)>25 and m in ("mbps","p50_ms","p99_ms","pps"):
            drift.append(f"{k}.{m} {a[k][m]}->{b[k][m]} ({d:+.0f}%)")
print("PERF 自洽(±25%):", drift if drift else "OK")
# 同件 A/B 摆幅（perfcmp 的 [RED] 就是它）也并进噪声：从 b1/b2 的 base/cand 键对直接算
for k in sorted(a):
    if not k.endswith("-base"): continue
    c=k[:-5]+"-cand"
    if c not in a or c not in b: continue
    for m in mets(k):
        for tag in (a,b):
            d=rel(tag[k].get(m),tag[c].get(m))
            if d is not None: noise.setdefault(k[:-5],[]).append(abs(d))
nf={k:round(max(v),1) for k,v in noise.items() if v}
# 丢包是**绝对百分点**口径，不能和上面的相对% 共用一张表（0% 时相对差除零，且 0→5% 必须红）：
# 单独算 th_eff_pp，perfcmp 拿它当 loss 的噪声带。
losspp={}
def pp(x,y):
    return abs(y-x) if all(isinstance(v,(int,float)) for v in (x,y)) else None
for k in sorted(a):
    if not k.endswith("-base") or legof(k)!="udp": continue
    root=k[:-5]; c=root+"-cand"
    if c in a:
        for tag in (a,b):
            v=pp(tag[k].get("loss_pct"), tag[c].get("loss_pct"))
            if v is not None: losspp.setdefault(root,[]).append(v)
    v=pp(a[k].get("loss_pct"), b[k].get("loss_pct"))
    if v is not None: losspp.setdefault(root,[]).append(v)
TH={"mbps":3.0,"pps":3.0,"p50_ms":20.0,"p95_ms":20.0,"p99_ms":20.0,
    "cpu_cli":10.0,"cpu_srv":10.0,"hwm_cli":15.0,"hwm_srv":15.0,
    "cli_hwm_mb":15.0,"cli_cpu_cores":10.0,"cli_minflt":25.0}
LOSS_PP_RED=1.0
noisy=[];eff={}
for k,v in sorted(nf.items()):
    for m in mets(k):
        if m not in TH: continue
        t=TH[m]
        eff[f"{k}.{m}"]=round(max(t,1.5*v),1)
        if 1.5*v>3*t: noisy.append(f"{k}.{m}(噪声{v:g}% vs 红线±{t:g}%)")
th_pp={k:round(max(LOSS_PP_RED,1.5*max(v)),2) for k,v in sorted(losspp.items()) if v}
for k,v in sorted(th_pp.items()):
    if v>3*LOSS_PP_RED: noisy.append(f"{k}.loss_pct(噪声{v:g}pp vs 红线±{LOSS_PP_RED:g}pp)")
json.dump(b,open(os.path.join(O,"perf.baseline.json"),"w"),ensure_ascii=False,indent=2)
json.dump({"noise_floor_pct":nf,"th_eff":eff,"th_eff_pp":th_pp,"selfcheck_drift":drift,"noisy":[x for x in noisy if x.startswith(("dl-","up-","udp-","lat-"))],
           "note":"同一二进制两趟(b1↔b2)与同轮 base↔cand 的最大相对摆幅；n 极小，只用于界定噪声带，不得当精度宣称。th_eff_pp 是丢包的绝对百分点带。"},
          open(os.path.join(O,"perf.noise.json"),"w"),ensure_ascii=False,indent=2)
print("PERF 噪声地板Top:", sorted(nf.items(),key=lambda x:-x[1])[:5])
print("PERF 丢包带(pp):", th_pp if th_pp else "无 udp 臂")
print("PERF 判据失效臂:", (noisy[:6] if noisy else "无"))
PY
}

# perfcmp 需要 dl/up 的行在 dl.<tag>.out / up.<tag>.out；做一次拆分归位
split_legs(){
  # grep 无匹配返回 1，而 case 分支的退出码取自最后一条命令 ⇒ 短腿轮次（LEGS=dl / LEGS=udp）
  # 明明采集健康却被记成 `DONE smoke rc=1`（坑 495）。这里必须吃掉 grep 的 rc。
  local t=$1
  grep -E '^dl-' "$O/dlup.$t.out" > "$O/dl.$t.out" || true
  grep -E '^up-' "$O/dlup.$t.out" > "$O/up.$t.out" || true
  return 0
}

case "${1:-}" in
collect) collect "${2:?需要 tag}"; split_legs "${2:?}";;
baseline)
  collect b1 || { echo "PERF BASELINE ABORT：b1 采集空洞，不写基线"; split_legs b1; exit 1; }
  split_legs b1
  collect b2 || { echo "PERF BASELINE ABORT：b2 采集空洞，不写基线"; split_legs b2; exit 1; }
  split_legs b2
  perf_post || { echo "PERF BASELINE ABORT：判定层未跑成，不写基线"; exit 1; }
  echo "perf baseline -> $O/perf.baseline.json + $O/perf.noise.json"
  ;;
baselinepost) # 只重算判定层（perfcmp 改了阈值/键名后用，不必重跑 40 分钟台架）
  [ -f "$O/dlup.b1.out" ] || { echo "FATAL 无 b1/b2 原始采集，不能凭空出基线"; exit 1; }
  perf_post || { echo "PERF POST BAD：基线未写"; exit 1; }
  echo "perf baseline(post) -> $O/perf.baseline.json + $O/perf.noise.json"
  ;;
check)
  t=${2:-cur}
  collect "$t"; split_legs "$t"
  python3 "$G/perfcmp.py" --tag "$t" --write
  ;;
nc)
  BASE="$BASE" CAND="taskset -c 0 $CAND" LEGS="${NCL:-dl udp}" collect nc1; split_legs nc1
  python3 "$G/perfcmp.py" --tag nc1 | grep -E '^\[RED\]|VERDICT'
  rc=$?
  [ $rc -ne 0 ] && echo "NC(dl/udp 单核) BAD：未变红" || echo "NC(dl/udp 单核) OK：绑核即红"
  # 第二条 NC：只自检判定逻辑（把 base 侧吞吐抬高 30%，必须红）
  python3 "$G/perfcmp.py" --tag nc1 --inflate 30 | grep -E '^\[RED\]|VERDICT'
  # 第三条 NC：th_eff 噪声带判据本身（带内不红／超带红／无地板时红线照咬／缺读数点名／丢包 0→5% 红）
  python3 "$G/perfcmp.py" --nc-th; echo "nc-th rc=$?"
  ;;
*) sed -n '2,16p' "$0"; exit 2;;
esac
