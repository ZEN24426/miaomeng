#!/bin/bash
# NCPUMP185（批 182 / #154 第 5 步）：两臂反向对照证明"投递腿 + 挂位再投前提"都有牙（坑 489）。
#
# 与 ncstrand184.sh 的三条同规矩、一条不同：
#  · 同：以 root 启动自带 runuser（坑 529）、开头等 NC/套跑/满载腿退出（坑 435/586）、
#        判定行与红集合自己 tee 落盘（坑 561/580）、还原做三层自证（sha + git 对 HEAD 零差异）；
#  · 不同：**期望红集初始是 TBD**。D1 会让全用 SelfSignal 的段一起红、D2 是"整个泵不取信号"级别，
#        附带红必然不止 delivered。首轮只出实测红集（probe），按实测把 EXPECT 固化后才算取证完成
#        ——照 ncstrand v1→v2 的既有做法，也免得我把没跑的/猜的形状当成已证（坑 592）。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
CLI=$O/g0-cli-pump185
ROUNDS=${ROUNDS:-3}
ARMS=${ARMS:-D1 D2 D3}
# 期望红集：probe 轮（out/ncpump185.arms.probe/，判定行 NCPUMP185: PROBE 21:41:51）实测固化。
# 口径**不是全等**而是"必含 + 白名单"：D2 的红集在 probe 里就不稳（t1/t2 红 9 条、t3 多一条 proc.sent），
# 根因是台架驱动循环的 40 轮上限瞬间跑满、diag 抢在 spawn 落账前打印（坑 604）。
# 写全等等于把一个竞态当成结论，红一次就误报"尺子断了"。
#   must  = probe 里**每一趟都红**的判据 + 本臂点名要证的判据
#   allow = probe 里只在一部分趟出现的项（逐条写原因，不许拿它兜底新出现的红）
#   shape = 本臂的 diag 形状（`spin=`/`parked=`），与红集分两条断言，别只数红条数
must_of(){ case $1 in
    D1) echo "sig152.lead.gate sig152.pump.proc.delivered";;
    D2) echo "sig152.pump.burst.sent sig152.pump.hit sig152.pump.hup.sent sig152.pump.polls sig152.pump.proc.delivered sig152.pump.reloads sig152.pump.slow.path sig152.pump.terminated sig152.pump.term.sent";;
    # D3 实测固化（out/ncpump185.arms/D3.t1-3.txt，三趟同形 pass=73 fail=1）：
    # 红**只有** premise 一条，delivered/sent/hit 全绿 ⇒ 这条判据不是投递判据的别名，是独立有牙的前提断言（坑 489）。
    D3) echo "sig152.pump.proc.premise";;
    *)  echo "TBD";; esac; }
allow_of(){ case $1 in
    # proc.sent / proc.premise：同一个竞态的两面（r2fix 轮 out/ncpump185.arms.r2fix/ 三趟皆红，
    # probe 轮 proc.sent 只 t3 红）⇒ 红不红取决于 spawn 有没有赶上 diag 打印，不取决于判据有没有牙。
    # 判据有牙由 **D3** 单独证（那里 premise 是确定性唯一红、delivered 全绿），别拿 D2 的竞态红当主证。
    D2) echo "sig152.pump.proc.sent sig152.pump.proc.premise";;
    *)  echo "";; esac; }
shape_of(){ case $1 in
    D1) echo "parked=1 spin=0";;      # 位挂上了却没送到 ⇒ 证 delivered 分得开"发了"与"取到"
    D2) echo "parked=-1 spin=-1";;    # 观测没落地（台架竞态，坑 604），本臂不测自旋用满
    D3) echo "parked=0 spin=40";;     # 自旋用满却没挂上位 ⇒ 这才是"前提不成立"的形状
    *)  echo "ANY";; esac; }
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

exec > >(tee "${LOG:-$O/ncpump185.log}") 2>&1
[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）"; exit 1; }
exec 9>/tmp/ncpump185.lock
flock -n 9 || { echo "FATAL 已有另一条 ncpump185 持锁 ⇒ 坑 435"; exit 1; }

MYPG=$(ps -o pgid= -p $$ | tr -d ' ')
busy(){ local p g; for p in $(pgrep -f "$1"); do g=$(ps -o pgid= -p "$p" 2>/dev/null | tr -d ' '); [ -z "$g" ] && continue; [ "$g" = "$MYPG" ] && continue; return 0; done; return 1; }
echo "== 0) 等 NC / 套跑 / 满载腿退出（坑 435/586）=="
nw=0
while busy 'run_gate\.sh g0$' || busy 'load1[0-9a-z]*\.sh' || busy 'nc[a-z]*[0-9]+\.sh$' \
   || busy 'step[0-9]+[a-z]*\.sh$' || busy 'close1[0-9]+\.sh$' || busy 'quiet1[0-9]+\.sh$'; do
  sleep 15; nw=$((nw + 1)); [ $((nw % 4)) -eq 0 ] && echo "  仍在等 $((nw * 15))s"
done
echo "  前序已退出 $(date +%T)（等了 $((nw * 15))s）"

# 建基线备份 + 记两件事先的 sha（注入前后要逐字节对回去）
python3 "$G/inj_pump185.py" status
SHA_S_BEFORE=$(python3 - <<'P'
import subprocess
print(subprocess.run(["sha256sum","/home/zen/MiaoMeng/miaomeng/src/common/signal/signal.cj"],capture_output=True,text=True).stdout.split()[0])
P
)
SHA_E_BEFORE=$(python3 - <<'P'
import subprocess
print(subprocess.run(["sha256sum","/home/zen/MiaoMeng/miaomeng/src/hub/entry/entry.cj"],capture_output=True,text=True).stdout.split()[0])
P
)

build(){ run "cd /home/zen/MiaoMeng/verify && cjpm build 2>&1 | tail -4"; }
redset(){ # $1=raw 文件 -> 该行号后的红集合（空格分隔，无则 NONE）
  local r; r=$(grep -oE '^FAIL [A-Za-z0-9._]+' "$1" | sed 's/^FAIL //' | sort -u | tr '\n' ' ')
  echo "${r:-NONE}"; }

RAW=${RAW:-$O/ncpump185.arms}; mkdir -p "$RAW" || exit 1
vbad=0   # 红集/形状判定：任一臂不达期望就置 1（与"还原后全绿"的 bad 分开记，两类失败原因不同）
for A in $ARMS; do
  echo "== 臂 $A) 注入 =="
  python3 "$G/inj_pump185.py" "$A" || { echo "FATAL 注入失败 ⇒ 立刻还原"; python3 "$G/inj_pump185.py" restore; exit 1; }
  build || { echo "FATAL $A 构建失败 ⇒ 立刻还原"; python3 "$G/inj_pump185.py" restore; exit 1; }
  [ -s /home/zen/MiaoMeng/verify/target/release/bin/main ] || { echo "FATAL 产物零字节（坑 536）"; python3 "$G/inj_pump185.py" restore; exit 1; }
  cp -f /home/zen/MiaoMeng/verify/target/release/bin/main "$CLI"; chown zen:zen "$CLI" 2>/dev/null
  echo "  $A cli=$(sha256sum "$CLI" | cut -c1-12) 起跑 $(date +%T)"
  for i in $(seq 1 "$ROUNDS"); do
    run "cd /home/zen/MiaoMeng/verify && VERIFY_ONLY=152A timeout 600 $CLI" > "$RAW/$A.t$i.txt" 2>&1
    [ -s "$RAW/$A.t$i.txt" ] || { echo "FATAL $A t$i 零字节输出（坑 536）"; python3 "$G/inj_pump185.py" restore; exit 1; }
    rs=$(redset "$RAW/$A.t$i.txt")
    sp=$(grep -oE 'spin=[0-9-]+' "$RAW/$A.t$i.txt" | head -1)
    pk=$(grep -oE 'parked=[0-9-]+' "$RAW/$A.t$i.txt" | head -1)
    echo "  $A t$i $(grep -oE '^pass=[0-9]+ fail=[0-9]+' "$RAW/$A.t$i.txt" | head -1) $sp $pk 红集合=[$rs] $(date +%T)"
  done
  must=$(must_of "$A"); allow=$(allow_of "$A"); want=$(shape_of "$A")
  if [ "$must" = TBD ]; then
    echo "  $A 期望未固化（TBD）⇒ 本轮只出实测红集，不作 OK 判定"
    tbd=1
  else
    for i in $(seq 1 "$ROUNDS"); do
      rs=$(redset "$RAW/$A.t$i.txt"); rs="${rs% }"
      for c in $must; do
        case " $rs " in *" $c "*) ;; *) echo "  $A t$i **缺必红判据** $c ⇒ 本臂没咬到（实测[$rs]）"; vbad=1;; esac
      done
      for c in $rs; do
        keep=0; for w in $must $allow; do [ "$c" = "$w" ] && keep=1; done
        [ "$keep" = 1 ] || { echo "  $A t$i 白名单外的新增红 $c ⇒ 尺子或现场变了，先归因（实测[$rs]）"; vbad=1; }
      done
      got=$(grep -oE 'parked=[0-9-]+ spin=[0-9-]+' "$RAW/$A.t$i.txt" | head -1)
      if [ "$want" != ANY ] && [ "$got" != "$want" ]; then
        echo "  $A t$i diag 形状与期望不符：实测[$got] 期望[$want]"; vbad=1
      else
        echo "  $A t$i 形状[$got] 红集[$rs] ⇒ 必含/白名单/形状三条过"
      fi
    done
  fi
  python3 "$G/inj_pump185.py" restore || { echo "FATAL 还原失败 ⇒ 现场必须人工核"; exit 1; }
done

echo "== 还原后自校：重建 + $ROUNDS 轮 152A 必须全绿 =="
build || { echo "FATAL 还原后构建失败"; exit 1; }
cp -f /home/zen/MiaoMeng/verify/target/release/bin/main "$CLI"; chown zen:zen "$CLI" 2>/dev/null
bad=0
for i in $(seq 1 "$ROUNDS"); do
  run "cd /home/zen/MiaoMeng/verify && VERIFY_ONLY=152A timeout 600 $CLI" > "$RAW/Z1.t$i.txt" 2>&1
  fl=$(grep -c '^FAIL' "$RAW/Z1.t$i.txt")
  echo "  Z1 t$i $(grep -oE '^pass=[0-9]+ fail=[0-9]+' "$RAW/Z1.t$i.txt" | head -1) FAILn=$fl 红集合=[$(redset "$RAW/Z1.t$i.txt")] $(date +%T)"
  [ "$fl" = 0 ] || bad=1
done
SHA_S_AFTER=$(sha256sum /home/zen/MiaoMeng/miaomeng/src/common/signal/signal.cj | cut -d' ' -f1)
SHA_E_AFTER=$(sha256sum /home/zen/MiaoMeng/miaomeng/src/hub/entry/entry.cj | cut -d' ' -f1)
[ "$SHA_S_AFTER" = "$SHA_S_BEFORE" ] && [ "$SHA_E_AFTER" = "$SHA_E_BEFORE" ] \
  || { echo "NCPUMP185: FAIL 两件 sha 未回到注入前（S=$SHA_S_AFTER E=$SHA_E_AFTER）"; exit 1; }
git -C /home/zen/MiaoMeng/miaomeng status --porcelain -- src/common/signal/signal.cj src/hub/entry/entry.cj | grep . \
  && { echo "NCPUMP185: FAIL git 对 HEAD 仍有差异 ⇒ 还原不干净"; exit 1; }
tbd=0; for A in $ARMS; do [ "$(must_of "$A")" = TBD ] && tbd=1; done
[ "$bad" = 0 ] || { echo "NCPUMP185: FAIL 还原后 152A 未全绿 ⇒ 现场被改脏了"; exit 1; }
[ "$vbad" = 0 ] || { echo "NCPUMP185: FAIL 有臂的必含红集/形状与期望不符 ⇒ 处置件或判据没牙（见上方逐趟点名）"; exit 1; }
if [ "$tbd" = 1 ]; then
  echo "NCPUMP185: PROBE 本轮所跑臂（$ARMS）实测红集已落 $RAW，sha 与 git 两层自证通过，但有臂的期望仍是 TBD ⇒ 按实测固化后再取 OK（坑 592）"
else
  echo "NCPUMP185: OK 本轮所跑臂（$ARMS）各过「必含 ⊆ 实测 ⊆ 必含∪白名单」与「diag 形状」两条断言，还原已自证 $(date +%T)"
fi
echo done
