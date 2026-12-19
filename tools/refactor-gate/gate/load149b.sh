#!/bin/bash
# #149 定性腿（批 181）：带**新面**（sig152Stranded 在树 + ign 侧 s0 同刻观测）的二进制，压满机器跑 152A ×60 趟。
#
# 为什么还要这条腿（判据已经删了，不是为它翻案）：
#  ① 空头判据删掉后，"解释 1（迁移≠搁浅）"这个定性只有旧读数撑着（两次红现场 strands=0）。
#     §五 那张分桶表要拿**同刻 s0** 的样本才算得出来 ⇒ 本腿是把 IGNMOVED-149.md §五 的表填上，别只留一句"倾向这个"。
#  ② 新腿 sig152.strand.* 是 152A 的常驻判据、进了全量套跑。它**吃时序**（spawn + sig152Spin(400)），
#     所以本腿顺便量它在满载下的抖动：premis≠1 / heals 用完 3 次仍未 MaskedHere 的趟数必须为 0，
#     否则这条腿会把全量基线带成偶发红（那才是真事故，坑 489 的反面——有牙但咬空）。
#
# 与 load184.sh 的差别（别照抄）：
#  · 二进制取本腿**自己拷的那一份**并记 sha（load184 用 out/g0-cli184，那是批 180 的旧件，没有 sig152Stranded）；
#  · 跑测经 runuser 以 zen 执行（坑 468/475；load184 是交互会话里手跑的，没这层）；
#  · 开头等 NC / 套跑 / 入树链退出（坑 435），busy() 按进程组认自己人（坑 586）；
#  · 每趟读数落盘可事后分桶，判定行自己 tee 落盘（坑 561/580）。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
ROUNDS=${ROUNDS:-60}
CLI=$O/g0-cli149b
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

exec > >(tee "$O/load149b.log") 2>&1
[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）"; exit 1; }
exec 9>/tmp/load149b.lock
flock -n 9 || { echo "FATAL 已有另一条 load149b 持锁 ⇒ 坑 435"; exit 1; }

MYPG=$(ps -o pgid= -p $$ | tr -d ' ')
busy(){ local p g; for p in $(pgrep -f "$1"); do g=$(ps -o pgid= -p "$p" 2>/dev/null | tr -d ' '); [ -z "$g" ] && continue; [ "$g" = "$MYPG" ] && continue; return 0; done; return 1; }
echo "== 0) 等 NC / 套跑 / 入树链 / 其它满载腿退出（坑 435/586）=="
nw=0
while busy 'run_gate\.sh g0$' || busy 'nc[a-z]*[0-9]+\.sh$' || busy 'step[0-9]+[a-z]*\.sh$' \
   || busy 'close1[0-9]+\.sh$' || busy 'load1[0-9a-z]*\.sh$' || busy 'quiet1[0-9]+\.sh$'; do
  sleep 15; nw=$((nw + 1)); [ $((nw % 4)) -eq 0 ] && echo "  仍在等 $((nw * 15))s"
done
echo "  前序已退出 $(date +%T)（等了 $((nw * 15))s）"

# 1) 取一份**当下**的 152A 二进制并钉 sha（面在树里改了，旧 g0-cli* 不算数）
[ -s /home/zen/MiaoMeng/verify/target/release/bin/main ] \
  || { echo "FATAL verify 产物缺失/零字节（坑 536）⇒ 先 build"; exit 1; }
grep -q 'func sig152Stranded' /home/zen/MiaoMeng/verify/src/t_signal152.cj \
  || { echo "FATAL 面未入树 ⇒ 本腿量不到 strand.*"; exit 1; }
cp -f /home/zen/MiaoMeng/verify/target/release/bin/main "$CLI"
chown zen:zen "$CLI" 2>/dev/null
echo "  cli=$(sha256sum "$CLI" | cut -c1-12) $(stat -c%s "$CLI")B cores=$(nproc)"

# 2) 压满机器（timeout 兜底，脚本被杀也不会留下野进程；trap 再兜一层）
HOGS=()
cleanup(){ for p in "${HOGS[@]:-}"; do kill "$p" 2>/dev/null; done; }
trap cleanup EXIT INT TERM
for i in $(seq 1 40); do
  ( exec 1>/dev/null 2>/dev/null; timeout -s KILL $(( ROUNDS * 20 + 600 )) bash -c 'while :; do :; done' ) &
  HOGS+=("$!")
done
sleep 3
echo "== 满载起手 load=$(cat /proc/loadavg)"

# 3) 逐趟跑，原始输出整段留盘（分桶要回看 diag，别只 grep 摘要）
RAW=$O/load149b.rounds
mkdir -p "$RAW" || exit 1
red=0; moved=0; prembad=0; healbad=0; spinmax=0; ran=0; REDF=$RAW/../load149b.rednames
: > "$REDF" || exit 1
for i in $(seq 1 "$ROUNDS"); do
  f=$RAW/r$i.txt
  run "cd /home/zen/MiaoMeng/verify && VERIFY_ONLY=152A timeout 600 $CLI" > "$f" 2>&1
  [ -s "$f" ] || { echo "  r$i FATAL 零字节输出（坑 536）"; exit 1; }
  s=$(grep -oE '^pass=[0-9]+ fail=[0-9]+' "$f" | head -1)
  fl=$(grep -c '^FAIL' "$f")
  # 红趟的**名字**必须单独收（坑 600：判定行只数 strand.*，同场别的判据红会被"零抖动"盖住）
  [ "$fl" -gt 0 ] && { red=$((red + 1)); grep -oE '^FAIL [A-Za-z0-9._]+' "$f" | sed 's/^FAIL //' >> "$REDF"; }
  mv=$(sed -n 's/.*sig152\.ign\.diag.* moved=\([a-z]*\).*/\1/p' "$f" | head -1)
  [ "$mv" = true ] && moved=$((moved + 1))
  pm=$(sed -n 's/.*sig152\.strand\.diag.* premis=\([-0-9]*\).*/\1/p' "$f" | head -1)
  [ -n "$pm" ] && [ "$pm" != 1 ] && prembad=$((prembad + 1))
  # spin 用满上限（=40）意味着"自旋到 200ms 仍没等到挂位"⇒ #154 处置件的前提没成立，必须记账
  sp=$(sed -n 's/.*sig152\.pump\.\(proc\|thread\) .* spin=\([0-9-]*\) .*/\2/p' "$f" | head -1)
  [ "$sp" = 40 ] && spinmax=$((spinmax + 1))
  grep -q '^FAIL sig152\.strand\.' "$f" && healbad=$((healbad + 1))
  ran=$((ran + 1))
  echo "  r$i $s FAILn=$fl moved=$mv premis=$pm ign[$(grep -oE 'strands=[0-9]+ s0=[0-9]+' "$f" | head -1)] strand[$(sed -n 's/.*strand\.diag \(s0=[0-9]* now=[0-9]* premis=[-0-9]* hadBit=[-0-9]*\).*/\1/p' "$f" | head -1)] lead[$(sed -n 's/.*sig152\.lead\.diag .*caught=\([a-z]*\) signo=\([0-9]*\) tries=\([0-9]*\).*/caught=\1 tries=\3/p' "$f" | head -1)] pump[$(sed -n 's/.*sig152\.pump\.\(proc\|thread\) \(h0=[0-9]* sent=[0-9]* wait=[0-9]* hits=[0-9]*\) parked=\([0-9-]*\) spin=\([0-9-]*\) pended=\([0-9-]*\) pendNow=\([0-9-]*\).*/\1 \2 parked=\3 spin=\4 pended=\5 pendNow=\6/p' "$f" | head -1)] $(date +%T) load=$(cut -d' ' -f1 /proc/loadavg)"
  [ "$fl" -gt 0 ] && grep '^FAIL' "$f" | head -4 | sed 's/^/      /'
done
cleanup; HOGS=()

# 4) 分桶：§五 那张表（moved × 同刻 s0 × :631 时刻 strands）——moved 已不是判据，这里只出观测
echo "== 4) moved 分桶（填 IGNMOVED-149.md §五）=="
for i in $(seq 1 "$ROUNDS"); do
  awk '/sig152\.ign\.diag/{
         for(k=1;k<=NF;k++){ if($k ~ /^moved=/) m=substr($k,7);
                             if($k ~ /^s0=/)    s=substr($k,4);
                             if($k ~ /^strands=/) t=substr($k,9) }
         print m, s, t }' "$O/load149b.rounds/r$i.txt" | head -1
done | sort | uniq -c | sort -rn | awk '{printf "  桶[moved,s0,strands]=(%s %s %s) 趟数=%s\n",$2,$3,$4,$1}'
echo "== 5) 新腿满载表现 =="
sd=""
for i in $(seq 1 "$ROUNDS"); do
  sd="$sd
$(awk '/sig152\.strand\.diag/{print}' "$O/load149b.rounds/r$i.txt" | head -1)"
done
ns=$(printf '%s\n' "$sd" | grep -c 'strand\.diag')
[ "$ns" = "$ROUNDS" ] || echo "  WARN strand.diag 只取到 $ns/$ROUNDS 趟 ⇒ 分母别按 $ROUNDS 算（坑 536/591）"
printf '%s\n' "$sd" | grep -oE 'premis=[-0-9]+|hadBit=[-0-9]+|heals=[0-9]+|caught=[0-9]+|masked=[a-z]+' | sort | uniq -c | sed 's/^/  /'
# 6) 挂账 #154 的取数面：投递腿有**两种模式**（diag 行随 procMode 变成 pump.proc / pump.thread，
#    见 t_signal152.cj:579-582，而判据名恒为 sig152.pump.proc.*）。只 grep pump.proc 会静默少样本
#    （本轮实测 60 趟里有 3 趟是 thread 模式 ⇒ 样本 57），所以这里两种都收并按模式分桶。
echo "== 6) sig152.pump 投递腿（#154 红率取样，proc/thread 两态分开）=="
for i in $(seq 1 "$ROUNDS"); do
  sed -n 's/.*sig152\.pump\.\(proc\|thread\) \(h0=[0-9]* sent=[0-9]* wait=[0-9]* hits=[0-9]*\).*/\1 \2/p' \
    "$O/load149b.rounds/r$i.txt" | head -1
done | awk '{mode=$1; split($2,a,"="); split($4,c,"="); split($5,d,"=");
             n[mode]++; if(c[2]==40) full[mode]++; if(d[2]==a[2]) stall[mode]++ }
           END{for(m in n) printf "  模式=%s 样本=%s wait 用满(=40)=%s hits 未涨(=h0)=%s\n",m,n[m],full[m]+0,stall[m]+0;
               if(n["proc"]+n["thread"] != TOT) printf "  WARN 投递腿样本只有 %s/%s 趟（有趟没打出 diag 行）⇒ 别按 60 算红率\n",n["proc"]+n["thread"],TOT}' TOT="$ROUNDS"
# 6b) #154 §四 第 2 步的四元组分桶：(parked, pended, pendNow, 是否 stalled)。
#     分开两条解释的钥匙就在这个表里：
#       parked=0 且 stall ⇒ 发早了（解释 1，台架前提过强）
#       parked=1、pended/pendNow 带位 且 stall ⇒ 入队却没派发（解释 2，产品侧，入树修）
#       parked=1 且 pendNow=0 且 stall ⇒ 已被某条线程按 SIG_IGN 吃掉（仍是解释 1 的形）
#     取字段一律用 sub() 去掉键名，不再用 substr($k,N)：r60c 那轮 pendNow 写成 substr(...,10)
#     而键名只有 8 个字符，整列被截成**空串**，渲染出来像 "pendNow=ok"（后面那列才是 stall），
#     我据此把空列当 0 抄进了工单 ⇒ 坑 603。空值现在显式打成 NA 并 WARN。
echo "== 6b) 投递腿 [parked,pended,spin,pendNow,stall] 分桶 =="
for i in $(seq 1 "$ROUNDS"); do
  awk '/sig152\.pump\.(proc|thread) /{
         for(k=1;k<=NF;k++){ a=$k
             if (a ~ /^parked=/)  { sub(/^parked=/,"",a);  p=a }
             if (a ~ /^pended=/)  { sub(/^pended=/,"",a);  e=a }
             if (a ~ /^spin=/)    { sub(/^spin=/,"",a);    s=a }
             if (a ~ /^pendNow=/) { sub(/^pendNow=/,"",a); w=a }
             if (a ~ /^h0=/)      { sub(/^h0=/,"",a);     hs=a }
             if (a ~ /^hits=/)    { sub(/^hits=/,"",a);   ht=a } }
         print (p==""?"NA":p), (e==""?"NA":e), (s==""?"NA":s), (w==""?"NA":w), (ht==hs ? "stall" : "ok")
       }' "$O/load149b.rounds/r$i.txt" | head -1
done | sort | uniq -c | awk '{printf "  [parked=%s pended=%s spin=%s pendNow=%s %s] 趟数=%s\n",$2,$3,$4,$5,$6,$1;
                            if($2=="NA"||$3=="NA"||$4=="NA"||$5=="NA") bad=1 }
                            END{ if(bad) print "  WARN 有字段取成 NA ⇒ 提取式与 diag 行不同名，本表不可用（坑 603）" }'
# 6c) lead 段（sig152.lead.gate）的逐发观测：parkedSends 预期恒 0（本段构造上是"先发后挂位"），
#     pendedAfter>0 才指向"入队未派发"。tries=5 且 caught=false 的那趟就是 r60b 的红形状。
echo "== 6c) lead 段 [caught,tries,parkedSends,pendedAfter] 分桶 =="
for i in $(seq 1 "$ROUNDS"); do
  sed -n 's/.*sig152\.lead\.diag .*caught=\([a-z]*\) signo=[0-9]* tries=\([0-9]*\) parkedSends=\([0-9]*\) pendedAfter=\([0-9]*\).*/\1 \2 \3 \4/p' \
    "$O/load149b.rounds/r$i.txt" | head -1
done | sort | uniq -c | awk '{printf "  [caught=%s tries=%s parkedSends=%s pendedAfter=%s] 趟数=%s\n",$2,$3,$4,$5,$1;
                             s+=$1 } END{ if(s != TOT) printf "  WARN lead.diag 只取到 %s/%s 趟 ⇒ 分母别按 %s 算（坑 536/591）\n",s,TOT,TOT }' TOT="$ROUNDS"
# 6d) #154 处置件（自旋等挂位）自己的读数量：spin=0 表示进循环前位上已有人（多数场合），
#     spin 用满 40 表示"自旋到 200ms 仍没等到挂位"⇒ 这条腿退回旧行为，必须单独记账而不是混进红率。
echo "== 6d) pump 段自旋圈数分布（spin 用满=40 的趟数要单独看）=="
for i in $(seq 1 "$ROUNDS"); do
  sed -n 's/.*sig152\.pump\.\(proc\|thread\) .* spin=\([0-9-]*\) .*/\2/p' \
    "$O/load149b.rounds/r$i.txt" | head -1
done | sort -n | uniq -c | awk '{printf "  spin=%s 趟数=%s\n",$2,$1}
                                END{print "  （spin=40 即自旋用满；-1 = 该趟没取到 diag 行）"}'
echo "  跑满 $ran/$ROUNDS 趟，红趟=$red，其中 strand.* 红=$healbad，premis≠1 趟=$prembad，moved=true 趟=$moved，spin 用满趟=$spinmax"
redset=$(sort -u "$REDF" 2>/dev/null | tr '\n' ' ')
[ "$red" -gt 0 ] && [ -z "$redset" ] && { echo "LOAD149B: FAIL 红趟=$red 却取不到红集合 ⇒ 提取口径失效（坑 591）"; exit 1; }
[ "$healbad" = 0 ] && [ "$prembad" = 0 ] && [ "$ran" = "$ROUNDS" ] && [ "$red" = 0 ] && [ "$spinmax" = 0 ] \
  && echo "LOAD149B: OK 满载 $ROUNDS 趟**全绿**（红趟=0；premis 恒 1、strand.* 恒绿、自旋没用满 ⇒ 挂位前提每次真的成立）；moved 观测分桶已落 $RAW" \
  || echo "LOAD149B: NEEDS-LOOK 红趟=$red 红集合=[$redset] strand红=$healbad premis≠1=$prembad spin用满=$spinmax ⇒ 见 $RAW（红集合里没有 strand.* 也要单独挂账，别拿「新腿没红」当整场干净；spin 用满说明自旋没等到挂位，处置件在这趟退回旧行为）"
echo done
