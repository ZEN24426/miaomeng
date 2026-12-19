#!/bin/bash
# 批 183 #153 腿：用批 181/182 出货件复跑 CORE154H + PERF154H + PERF154F，并把 #23 归因成"每条连接常数 vs 每字节斜率"。
#
# 为什么要重新跑一遍：**批 154-H 的 -O0 读数（v3≈4.6MB/s）与 -O2 之后的读数（v3≈200–235MB/s）差 47×**，
# 而 -O2 后 plain-ss 本身在 329–779 MB/s 之间摆（features 两处读数）⇒ 拿单轮的 plain/v3 比值说"慢 1.8–2.5×"不成立，
# 必须同轮、同尺寸、多跑几次，把比值与它的散布一起记，才谈得上归因（坑 526：不许拿"补个面"绕开复测）。
#
# 三段：
#   A) 复跑既有腿：stls154h/core_e2e.sh（app 桥真 v3 客户端）+ perf154h.sh（v3 吞吐，注意它在 cjtmp 根不在 stls154h/）
#      + stlsperf/perf.sh（v2 吞吐）⇒ 三条判定行必须 fail=0。
#   B) 尺寸扫：同一拓扑下 4 / 32 / 128 MB 各 3 趟，求 plain 与 stls3 的 (bytes,t) 线性拟合
#      ⇒ **截距**是每条连接的固定代价（握手/HMAC 链），**斜率**是每字节代价（掩码异或 + 双 AEAD）。
#      #23 说"1.8–2.5×"若是斜率差 ⇒ 结构性、要动数据面；若主要是截距 ⇒ 短连接才明显，长流可忽略。
#   C) md5 逐字节一致（每个尺寸、每条腿）⇒ 证明提速不是靠少写/少读字节买来的。
#
# 纪律：坑 529 root 启动自带 runuser；坑 435/586 开头等 NC/套跑/满载腿，busy() 按进程组排自己人；
#      坑 468/475 一律 zen 跑；坑 536 零字节输出直接 FATAL；坑 528 旧腿日志只**快照**不覆盖；
#      坑 587 已知样本只引已固化原件 ⇒ 本腿新读数另存，不改写 154-F/H 的历史行；
#      工件 sha 先与 close185 的 pin 逐字对齐，否则测的不是出货件（白测）。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
B=/home/zen/cjtmp/perf183
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
CORE=/home/zen/MiaoMeng/artifacts/beta1/harbor-core-linux-x86_64
CLI=/home/zen/MiaoMeng/artifacts/beta1/miaomeng-cli-linux-x86_64
EXPECT_CORE=f59fac24861e85028a12393d3a61eef00c6e36b00f808510ca5cd01d50085ad8
EXPECT_CLI=515a7996f2185ac78299b37005b3a663414543d0b2e0b7560a7607782a4bc3a2
RUNS=${RUNS:-3}
SIZES=${SIZES:-4 32 128}          # MB；留空跳过尺寸扫（只跑 A 段）
WWWB=$B/www
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

exec > >(tee "${LOG:-$O/perf183.log}") 2>&1
[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）"; exit 1; }
exec 9>/tmp/perf183.lock
flock -n 9 || { echo "FATAL 已有另一条 perf183 持锁 ⇒ 坑 435"; exit 1; }
mkdir -p "$B" "$WWWB" "$O/perf183" || exit 1
chown zen:zen "$B" "$WWWB" "$O/perf183" 2>/dev/null   # 造样本与落日志都要 zen 可写（坑 541）

MYPG=$(ps -o pgid= -p $$ | tr -d ' ')
busy(){ local p g; for p in $(pgrep -f "$1"); do g=$(ps -o pgid= -p "$p" 2>/dev/null | tr -d ' '); [ -z "$g" ] && continue; [ "$g" = "$MYPG" ] && continue; return 0; done; return 1; }
echo "== 0) 等 NC / 套跑 / 满载 / 其它性能腿退出（坑 435/586）=="
nw=0
while busy 'run_gate\.sh g0$' || busy 'load1[0-9a-z]*\.sh$' || busy 'nc[a-z]*[0-9]+\.sh$' \
   || busy 'step[0-9]+[a-z]*\.sh$' || busy 'close1[0-9]+\.sh$' || busy 'quiet1[0-9]+\.sh$' \
   || busy 'perf1[0-9a-z]*\.sh$' || busy 'gperf' ; do
  sleep 15; nw=$((nw + 1)); [ $((nw % 4)) -eq 0 ] && echo "  仍在等 $((nw * 15))s"
done
echo "  前序已退出 $(date +%T)（等了 $((nw * 15))s）"

echo "== 1) 工件指纹必须等于 close185 的 pin（否则测的不是出货件）=="
got_core=$(sha256sum "$CORE" | cut -d' ' -f1)
got_cli=$(sha256sum "$CLI" | cut -d' ' -f1)
echo "  core=$got_core"
echo "  cli =$got_cli"
[ "$got_core" = "$EXPECT_CORE" ] || { echo "FATAL harbor-core sha 与 pin 不符 ⇒ 先归因（本批口径是工件零动）"; exit 1; }
[ "$got_cli" = "$EXPECT_CLI" ] || { echo "FATAL miaomeng-cli sha 与 pin 不符 ⇒ 先归因"; exit 1; }
echo "  ⇒ 两件逐字等于批 181/182 出货件"

echo "== 1b) 腿件与样本必须在场（上一轮就是因为这两条踩空的）=="
for s in /home/zen/cjtmp/stls154h/core_e2e.sh /home/zen/cjtmp/perf154h.sh /home/zen/cjtmp/stlsperf/perf.sh; do
  [ -f "$s" ] || { echo "FATAL 腿件不存在：$s（路径记错就等于没跑，别拿空文件当红）"; exit 1; }
done
for s in /home/zen/cjtmp/interop/stlspeer-bin /home/zen/MiaoMeng/e2e-test/wwwroot/huge.bin \
         /home/zen/MihomoHarbor/app/tools/linux-host/harbor-host.py; do
  [ -s "$s" ] || { echo "FATAL 依赖件缺失：$s"; exit 1; }
done
# core_e2e.sh 取的是 wwwroot/t100000.bin；这个样本在批 154-J 重生成时被清掉了 ⇒ 就地补一份。
# 注意：**新种子 ⇒ md5 与历史读数不可比**（features 已记过同类情况），本腿只证"逐字节一致"，不比历史值。
WWW0=/home/zen/MiaoMeng/e2e-test/wwwroot
if [ ! -s "$WWW0/t100000.bin" ]; then
  run "head -c 100000 /dev/urandom > $WWW0/t100000.bin"
  echo "  已补样本 t100000.bin（新种子）md5=$(md5sum "$WWW0/t100000.bin" | cut -d' ' -f1)"
else
  echo "  样本在位 t100000.bin md5=$(md5sum "$WWW0/t100000.bin" | cut -d' ' -f1)"
fi
[ "$(stat -c %s "$WWW0/t100000.bin")" = 100000 ] || { echo "FATAL t100000.bin 尺寸不是 100000（样本垫错，读数不可信）"; exit 1; }

echo "== 2) 快照旧腿日志（坑 528：只 cp，绝不覆盖、绝不删）=="
for d in /home/zen/cjtmp/stls154h/perf /home/zen/cjtmp/stlsperf; do
  tag=$(basename "$d")
  for f in a.log b.log; do
    [ -s "$d/$f" ] || continue
    tgt="$O/perf183/${tag}.${f}.keep"
    if [ -e "$tgt" ]; then echo "  SKIP $(basename "$tgt")（快照已存在）"
    else cp -p "$d/$f" "$tgt"; echo "  快照 $d/$f -> $(basename "$tgt")"; fi
  done
done

bad=0
echo "== 3-A) 复跑三条既有腿 =="
echo "  — CORE154H（app 桥真 v3 客户端）起跑 $(date +%T)"
run "bash /home/zen/cjtmp/stls154h/core_e2e.sh" > "$O/perf183/core154h.txt" 2>&1
[ -s "$O/perf183/core154h.txt" ] || { echo "FATAL core_e2e 零字节输出（坑 536）"; exit 1; }
grep -E '^CORE154H fail=' "$O/perf183/core154h.txt" | tail -1
grep -c 'MISS' "$O/perf183/core154h.txt" | sed 's/^/  MISS 行数=/'
grep -q '^CORE154H fail=0$' "$O/perf183/core154h.txt" || { echo "  ⇒ CORE154H 未过"; bad=1; }
echo "  — PERF154H（v3 吞吐）起跑 $(date +%T)"
run "bash /home/zen/cjtmp/perf154h.sh" > "$O/perf183/perf154h.txt" 2>&1
[ -s "$O/perf183/perf154h.txt" ] || { echo "FATAL perf154h 零字节输出（坑 536）"; exit 1; }
grep -E '^(PERF154H fail=|== |run[0-9]+:|B 侧)' "$O/perf183/perf154h.txt"
grep -q '^PERF154H fail=0$' "$O/perf183/perf154h.txt" || { echo "  ⇒ PERF154H 未过"; bad=1; }
echo "  — PERF154F（v2 吞吐）起跑 $(date +%T)"
run "bash /home/zen/cjtmp/stlsperf/perf.sh" > "$O/perf183/perf154f.txt" 2>&1
[ -s "$O/perf183/perf154f.txt" ] || { echo "FATAL stlsperf/perf.sh 零字节输出（坑 536）"; exit 1; }
grep -E '^(PERF154F fail=|== |run[0-9]+:|B 侧)' "$O/perf183/perf154f.txt"
grep -q '^PERF154F fail=0$' "$O/perf183/perf154f.txt" || { echo "  ⇒ PERF154F 未过"; bad=1; }

echo "== 4-B) 尺寸扫：把 #23 拆成截距（每连接）与斜率（每字节）=="
if [ -z "$SIZES" ]; then
  echo "  SIZES 为空 ⇒ 跳过"
else
  for mb in $SIZES; do
    f="s${mb}.bin"
    [ -s "$WWWB/$f" ] || { echo "  造 $f（${mb}MB，urandom 固定内容）"; run "head -c $((mb * 1048576)) /dev/urandom > $WWWB/$f"; }
    sz=$(stat -c %s "$WWWB/$f" 2>/dev/null)
    [ "${sz:-0}" = "$((mb * 1048576))" ] || { echo "  FATAL $f 大小 $sz 与期望不符（坑 536 同源：垫出来的读数不可信）"; bad=1; }
  done
  for mb in $SIZES; do
    f="s${mb}.bin"
    # 一腿一趟太贵：perf154h.sh 本来就把 plain-ss 与 stls3-ss 放在**同一次进程生命周期**里跑，
    # 这样两条读数共享同一时刻的机器状态（比"分两次跑再比"干净）⇒ 每个尺寸只跑一次，两个 section 都从这里取。
    out="$O/perf183/sweep.${mb}M.txt"
    run "WWW=$WWWB FILE=$f RUNS=$RUNS bash /home/zen/cjtmp/perf154h.sh" > "$out" 2>&1
    [ -s "$out" ] || { echo "  FATAL ${mb}M 轮零字节输出（坑 536）"; bad=1; continue; }
    grep -q '^PERF154H fail=0$' "$out" || { echo "  ⇒ ${mb}M 轮 fail!=0"; bad=1; }
    for leg in stls3-ss plain-ss; do
      echo "  ${mb}M $leg: $(sed -n "/^== $leg ($f) ==/,/^== \|^PERF154H /p" "$out" | grep -oE 'run[0-9]+: [0-9]+B in [0-9.]+s = [0-9.]+B/s' | tr '\n' ' ')"
    done
    echo "  ${mb}M md5: $(grep -oE '(stls3-ss|plain-ss) 32MB md5 与源站一致（[0-9a-f]+）' "$out" | tr '\n' ' ')"
    echo "  ${mb}M B 侧: $(grep -oE 'verify success=[0-9]+ authenticated=[0-9]+ mismatch=[0-9]+ error=[0-9]+' "$out" | head -1)"
  done
  python3 - "$O/perf183" <<'PY' || bad=1
import re, sys, os, glob, statistics as st
d = sys.argv[1]
data = []          # (leg, mb, bytes, secs)
for p in sorted(glob.glob(os.path.join(d, "sweep.*.txt"))):
    mb = int(re.search(r"sweep\.(\d+)M\.", p).group(1))
    txt = open(p, encoding="utf-8", errors="replace").read()
    cur = None
    for line in txt.splitlines():
        m = re.match(r"^== (\S+) \(s\d+\.bin\) ==$", line)
        if m:
            cur = m.group(1); continue
        m = re.match(r"^run\d+: (\d+)B in ([0-9.]+)s", line)
        if m and cur:
            data.append((cur, mb, int(m.group(1)), float(m.group(2))))
if not data:
    print("  FAIL 尺寸扫没解析出任何 run 行 ⇒ 拟合无从谈起，别把空表当结论（坑 499）")
    sys.exit(1)
sizes = sorted({r[1] for r in data})
med = {}
for leg in ("stls3-ss", "plain-ss"):
    for mb in sizes:
        v = [b / t / 1048576.0 for l, m, b, t in data if l == leg and m == mb]
        if v: med[(leg, mb)] = st.median(v)
print("  腿          尺寸   趟数   中位吞吐 MB/s   相对 plain-ss")
for leg in ("plain-ss", "stls3-ss"):
    for mb in sizes:
        if (leg, mb) not in med: continue
        n = len([1 for l, m, b, t in data if l == leg and m == mb])
        r = ("%.2f×" % (med[("stls3-ss", mb)] / med[("plain-ss", mb)])) if leg == "stls3-ss" and ("plain-ss", mb) in med else "-"
        print("  %-12s %4dMB %5d   %10.1f      %s" % (leg, mb, n, med[(leg, mb)], r))
fit = {}
for leg in ("plain-ss", "stls3-ss"):
    pts = [(t, b) for l, m, b, t in data if l == leg]
    n = len(pts)
    if n < 3: continue
    sx = sum(p[0] for p in pts); sy = sum(p[1] for p in pts)
    sxx = sum(p[0] * p[0] for p in pts); sxy = sum(p[0] * p[1] for p in pts)
    den = n * sxx - sx * sx
    if den == 0: continue
    rate = (n * sxy - sx * sy) / den          # bytes/s（斜率）
    c = (sy - rate * sx) / n                  # bytes（截距 ⇒ 等效每连接固定代价）
    fit[leg] = (rate, c)
    print("  拟合 %-10s 斜率=%.1f MB/s  截距=%+.2f MB（=%.1f ms @自身斜率，即每条连接的固定代价）"
          % (leg, rate / 1048576.0, c / 1048576.0, (c / rate * 1000.0) if rate else 0.0))
if "plain-ss" in fit and "stls3-ss" in fit:
    sr = fit["plain-ss"][0] / fit["stls3-ss"][0]
    print("  ⇒ 每字节代价比 plain/stls3 = %.2f×；截距差 = %.2f MB 等效"
          % (sr, (fit["stls3-ss"][1] - fit["plain-ss"][1]) / 1048576.0))
    print("     读法：各尺寸比值接近 ⇒ 差距是**斜率性**（结构性，要动数据面才消得掉）；"
          "小尺寸明显更差而大尺寸收敛 ⇒ 差距主要是**每连接常数**（握手/HMAC 链），长流可忽略。")
PY
fi

echo "== 5) 判定 =="
[ "$bad" = 0 ] || { echo "PERF183: FAIL 有腿未过（见上方逐条点名），不得记绿（坑 499）"; exit 1; }
echo "PERF183: OK 三条既有腿 fail=0 + 尺寸扫读数已落 $O/perf183（工件 sha 与批 182 pin 逐字相同）$(date +%T)"
echo done
