#!/bin/bash
# 批 187 入树链（脚本号 = 批号 + 3 ⇒ 190）：#106 `tunnel.cj:matchRules` 持锁跨网络拨号处置的收盘腿。
#
# **形状与批 186 同族但多一面**：产品树动一件（src/tunnel/tunnel.cj，+59/−32）+ verify **加**一面
#   （t_matchlock189.cj，26 条）+ main.cj 登记两处 + 台架改三件（teeth163/164/165 现采件滚到
#   facts.190.ld.json、teeth165 的 I 臂改自种锚）+ 加五件（nc190.py/sh、step190、close190、art190、teeth189a）。
#   尺子别照抄批 186（坑 588）：本批①是"src 改动集恰为 tunnel.cj"、面侧则要求**新面在树且旧面零改**，
#   而 186 那条"verify 面零改动"的尺在这里必须换成"面改动集恰为新面 + main.cj 登记"。
#
# 主证七条：
#   ① src 改动集恰为 tunnel.cj；新面 t_matchlock189.cj 在树且挂进 main.cj 两处；旧面（185A）零改动；
#      注入痕（__nc190_/NC190 诱饵）在产品树命中 0。
#   ② 台架 ↔ 仓内逐字节一致（坑 542）**19 件**（批 186 的 14 件 + 本批新五件）。
#   ③ 面锚点：185A 仍 40 条且分组 17/2/7/11/3；189A 恰 26 条且五条关键判据逐字在盘（前提/反证/两主证/环检测）。
#   ④ 哨兵链闭合且恒等式随件核：teeth163 7 / teeth164 10 / teeth165 11（I 臂已改自种锚，见该件头注）、
#      test_lex_strip 反证臂变红、NC188 OK 且新于本轮基线、NC190 OK。
#   ⑤ **面有牙反证在盘**（本批新尺，#176 那类"面没跟上"的账在这里变成判定）：out/teeth189a.log
#      改前形状三轮都红、红的恰是两条主证 + 其派生两条（共 4 条）、反证臂与前提臂不许跟着变红、
#      跑完还原后的 sha 自证与两工程重建 success=1。
#   ⑥ 基线自洽：50 键、**lockdial_total=0 且站点/映射皆空**（#106 清零）、lock_total=730、
#      tunnel.cj 的 .lock()=25 一字不动、与 pre190 尺相比**只许** head + lockdial_* 动（本批无并账）。
#   ⑦ 全量三轮 pass=$WANT_FULL fail=0，基数 15598 出自批 184/185/186 实测（估数前先 grep full*.log）。
#
# 纪律：坑 435/563 开头等 NC/套跑/改形状的反证腿（busy 按进程组排自己人，坑 586）；坑 468/529 root 启动、
#      构建与跑测一律 zen 经 runuser；坑 469 只认 cjpm build success 恰 1；坑 499 前置不齐不许空跑记绿；
#      坑 528 归档不覆盖；坑 536 零字节读数 FATAL；坑 541 zen 可写/可硬链（root 改过产品树要 chown）；
#      坑 561/580 判定行 tee 落盘；坑 631 吃现成 facts 的件必须先证明"件与树同批"。
set -u
export LC_ALL=C
G=${G:-/home/zen/cjtmp/gate}
O=$G/out
REPO=${REPO:-/home/zen/MiaoMeng/miaomeng}
S=/home/zen/MiaoMeng/verify/src
REC=$REPO/tools/refactor-gate/records
GG=$REPO/tools/refactor-gate/gate
FACE185=$S/t_realnest185.cj
FACE189=$S/t_matchlock189.cj
MAIN=$S/main.cj
SRC106=src/tunnel/tunnel.cj
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
WANT185=${WANT185:-40}             # 旧面本批不许动 ⇒ 17 marshal + 2 rawconfig + 7 premis + 11 provider + 3 chain
WANT189=${WANT189:-26}             # 新面 189A：1 前提 + 4 反证 + 5 主证甲 + 5 主证乙 + 4 语义 + 4 失败路径 + 3 兜底
WANT_KEYS=${WANT_KEYS:-50}         # 键集与批 185/186 同（重定基线只改值，不加键）
WANT_LD=${WANT_LD:-0}              # #106 处置后残站清零
WANT_LOCK=${WANT_LOCK:-730}        # 处置靠"把拨号搬出锁"而非加锁，全树锁数必须一字不动
WANT_TLOCK=${WANT_TLOCK:-25}       # tunnel.cj 自身的 .lock() 数（改前改后同值，证"没靠加锁绕过"）
FULL_BASE=${FULL_BASE:-15598}      # 批 184 起三轮实测值（批 185/186 同值）
PLUS=${PLUS:-26}                   # 新面 26 条
WANT_FULL=${WANT_FULL:-$((FULL_BASE + PLUS))}
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

RID="r$(date +%Y%m%d%H%M%S)-$$"
mkdir -p "$O"
echo "$RID" > "$O/step190.rid"
DONE=0
trap 'rc=$?; [ "$DONE" = 1 ] || echo "STEP190: NEEDS-LOOK rid=$RID (异常退出 rc=$rc @$(date +%T)，判定行由 trap 兜底，坑 561/580)"' EXIT
exec > >(tee "$O/step190.log") 2>&1
[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
run "true" >/dev/null 2>&1 || { echo "FATAL runuser -u zen 通道不通（坑 529）"; exit 1; }
exec 9>/tmp/step190.lock
flock -n 9 || { echo "FATAL 已有另一条 step190 持锁 ⇒ 坑 435 不许并发"; exit 1; }
[ "$WANT_FULL" = "$((FULL_BASE + PLUS))" ] \
  || { echo "FATAL WANT_FULL=$WANT_FULL ≠ FULL_BASE($FULL_BASE)+PLUS($PLUS) ⇒ 别只覆盖结果数；要改口径就同时改基线与净增"; exit 1; }

MYPG=$(ps -o pgid= -p $$ | tr -d ' ')
busy(){ local p g; for p in $(pgrep -f "$1"); do g=$(ps -o pgid= -p "$p" 2>/dev/null | tr -d ' '); [ -z "$g" ] && continue; [ "$g" = "$MYPG" ] && continue; return 0; done; return 1; }
echo "== 0) 等 NC / 套跑 / 满载取证 / 改形状反证腿退出（坑 435/563）=="
nw=0
while busy 'run_gate\.sh g0$' || busy 'nc[a-z]*[0-9]+\.sh$' || busy 'step[0-9]+[a-z]*\.sh$' \
   || busy 'close1[0-9]+\.sh$' || busy 'teeth[0-9]+[a-z]*\.sh$' \
   || busy 'chain1[0-9][0-9]perf\.sh$' || busy 'load1[0-9a-z]*\.sh$' || busy 'quiet1[0-9]+\.sh$'; do
  sleep 15; nw=$((nw + 1))
  [ $((nw % 4)) -eq 0 ] && echo "  仍在等 $((nw * 15))s：占用者 $(pgrep -af 'run_gate\.sh g0$|nc[a-z]*[0-9]+\.sh$|step1[0-9]+.*\.sh$|teeth.*\.sh$|load1.*\.sh$|quiet1.*\.sh$' | grep -v "$MYPG" | head -3 | tr '\n' ' ')"
done
echo "  前序已退出 $(date +%T)（等了 $((nw * 15))s）"

miss=""
# ---- ① 改动集恰为 tunnel.cj + 新面在树 + 注入痕 ----
git -C "$REPO" rev-parse --verify HEAD >/dev/null 2>&1 \
  || { echo "FATAL $REPO 里 git 读不到 HEAD ⇒ 改动集尺是空转的（坑 588），不许继续"; exit 1; }
chS=$(git -C "$REPO" diff --name-only HEAD -- src | tr '\n' ' ')
if [ -z "${chS// }" ]; then
  # 本批已提交后再复跑：diff 自然为空 ⇒ 改核"HEAD 里的形状确实是处置后的"，否则这条尺就成了"提交即失守"。
  if git -C "$REPO" show "HEAD:$SRC106" 2>/dev/null | grep -q 'MatchStep.MetaUpdate'; then
    echo "  src 改动集=[] ⇒ 本批已提交，改核 HEAD 形状（含 MatchStep.MetaUpdate 拨号在锁外）：OK"
  else
    miss="$miss src 改动集为空且 HEAD 的 $SRC106 里没有处置形状 ⇒ ①这条尺空转"
  fi
else
  [ "$chS" = "$SRC106 " ] \
    || miss="$miss src 改动集=[$chS] ≠ [$SRC106] ⇒ 本批只许动这一件（别的改动请另开批）"
  echo "  src 改动集=[$chS]（须恰为 $SRC106）"
fi
# zen 必须读得到、硬链得动：root 用编辑器改过产品树会把属主换成 root ⇒ cp -al 全线 Operation not permitted
ownS=$(stat -c '%U:%G' "$REPO/$SRC106")
[ "$ownS" = "zen:zen" ] || miss="$miss $SRC106 属主=$ownS ≠ zen:zen（坑 541：root 改过产品树，台架 cp -al 副本会崩）"
echo "  $SRC106 属主=$ownS"
chV=$(git -C "$REPO" diff --name-only HEAD -- tools | tr '\n' ' ')
echo "  tools 改动集=[$chV]"
# verify 非 git 仓 ⇒ 面侧不能用 diff，只能"新面在 + 两处登记 + 旧面零改"三点钉（见 ③）
[ -s "$FACE189" ] || miss="$miss 缺新面件 $FACE189（坑 536）⇒ PLUS=$PLUS 没有出处"
grep -q '^    tMatchLock189()$' "$MAIN" 2>/dev/null \
  || miss="$miss main.cj 全量面表未挂 tMatchLock189 ⇒ 新面不进全量套跑，PLUS 是假的"
grep -qF 'VERIFY_ONLY") == "189A"' "$MAIN" 2>/dev/null \
  || miss="$miss main.cj 无 VERIFY_ONLY=189A 分支 ⇒ 单面冒烟没有入口（close 腿要靠它复跑）"
nMark=$(grep -rl '__nc190_\|NC190 诱饵\|NC-190-' "$REPO/src" 2>/dev/null | wc -l)
echo "  注入痕命中文件数=$nMark（须 0；对照件只准动 cp -al 副本，坑 489/620）"
[ "$nMark" = 0 ] || miss="$miss 产品树里有注入痕残留 ⇒ 上一臂没还原干净"
# 反证腿（teeth189a）会把 tunnel.cj 临时换成 HEAD 形状再还原：若它仍在跑，本腿采到的是改前态
head -1 "$REPO/$SRC106" >/dev/null 2>&1
grep -q 'MatchStep.MetaUpdate' "$REPO/$SRC106" \
  || miss="$miss 现树 $SRC106 里没有 MatchStep.MetaUpdate ⇒ 处置不在树里（或反证腿正把树退回改前形状，坑 435）"
# ---- ② 台架 ↔ 仓内逐字节一致（坑 542）----
n19=0
for f in gate.py judge.py lex_strip.py test_lex_strip.py teeth163.py teeth164.py teeth165.py \
         facts_guard.py nc188.py nc188.sh nc189.py nc189.sh step189.sh close189.sh \
         teeth189a.sh nc190.py nc190.sh step190.sh close190.sh; do
  [ -s "$G/$f" ] || { miss="$miss 缺台架件 $f（坑 536）"; continue; }
  cmp -s "$G/$f" "$GG/$f" || miss="$miss $f 台架与仓内不一致（坑 542）"
  n19=$((n19 + 1))
done
echo "  台架↔仓内 $n19/19 件 cmp 完毕"
# ---- ③ 面锚点（旧面不许漂 + 新面恰 26 且关键判据点名）----
nChk=$(grep -c 'check("realnest185\.' "$FACE185" 2>/dev/null)
echo "  185A 判据数=$nChk(须$WANT185)"
[ "$nChk" = "$WANT185" ] || miss="$miss 旧面判据数=$nChk ≠ $WANT185（本批只加新面，不该动 185A）"
for grp in "marshal:17" "rawconfig:2" "premis:7" "provider:11" "chain:3"; do
  g=${grp%%:*}; want=${grp##*:}; got=$(grep -c "check(\"realnest185\.$g\." "$FACE185")
  [ "$got" = "$want" ] || miss="$miss 组 $g 条数 $got ≠ $want（总数对上但分组漂 ⇒ 有一条被改组或漏登记）"
done
n189=$(grep -c 'check("189 ' "$FACE189" 2>/dev/null)
echo "  189A 判据数=$n189(须$WANT189)"
[ "$n189" = "$WANT189" ] || miss="$miss 新面判据数=$n189 ≠ $WANT189（恒等式 pass+fail==$WANT189 才成立）"
# 五条点名串：缺任何一条，"面有牙"这句话就没有承载物（前提/反证/两主证/环检测）
for probe in "189 probe free when idle" "189 probe blocked while scan holds lock" \
             "189 probe free during rematch dial" "189 reload lands during dial window" \
             "189 rematch cycle dials once"; do
  grep -qF "$probe" "$FACE189" || miss="$miss 新面缺点名判据「$probe」"
done
# ---- ④ 哨兵链（恒等式随件核，坑 537/批 184 教训）----
[ -s "$O/facts.190.ld.json" ] || miss="$miss 缺现采件 $O/facts.190.ld.json ⇒ teeth163/164/165 与 NC188/190 没有同批读数（坑 631）"
run "cd $G && python3 facts_guard.py $REPO $O/facts.190.ld.json" 2>&1 | tail -2 \
  || miss="$miss facts.190.ld.json 与现树不同批（坑 631）⇒ 先重采再跑本腿"
sentinel(){   # sentinel <件名> <期望臂数>
  local nm=$1 want=$2 out line N P F
  out=$(run "cd $G && python3 $nm.py $O 2>&1")
  line=$(grep -oE '臂数 [0-9]+ 通过 [0-9]+ 失败 [0-9]+' <<<"$out" | tail -1)
  N=$(awk '{print $2}' <<<"$line"); P=$(awk '{print $4}' <<<"$line"); F=$(awk '{print $6}' <<<"$line")
  echo "  $nm: [$line] BAD行=$(grep -c '^\[BAD\]' <<<"$out") GUARD=$(grep -c '^\[GUARD\]' <<<"$out")"
  [ -n "$line" ] || { echo "    !! $nm 没打印臂数汇总 ⇒ 判定行缺失，不算绿"; return 1; }
  grep -q '^\[GUARD\]' <<<"$out" || { echo "    !! $nm 没跑采集件同批闸（坑 631）⇒ 臂账可能是旧树的"; return 1; }
  [ "$N" = "$want" ] && [ "$F" = 0 ] && [ "$P" = "$N" ] || { echo "    !! $nm 期望 $want 臂全过，实得 $line"; return 1; }
  return 0; }
sentinel teeth163 7 || miss="$miss teeth163 未闭合"
sentinel teeth164 10 || miss="$miss teeth164 未闭合"
sentinel teeth165 11 || miss="$miss teeth165 未闭合（I 臂已改自种锚，若报 FATAL 说明种锚空转）"
lx=$(run "cd $G && python3 test_lex_strip.py 2>&1")
echo "  lex_strip 自测: $(grep -E '用例|反证' <<<"$lx" | tr '\n' ' ')"
grep -qE '断言失败 0 条' <<<"$lx" || miss="$miss lex_strip 自测不是 0 失败"
grep -qE '反证臂按预期变红' <<<"$lx" || miss="$miss lex_strip 反证臂没变红 ⇒ 自测没牙"
# NC188 / NC190 必须先 OK（坑 499）：本腿不重跑 NC，只认已落盘的读数
for lg in nc188 nc190; do
  [ -s "$O/$lg.log" ] || { miss="$miss 缺 $O/$lg.log（坑 536）"; continue; }
  grep -q "^$(tr a-z A-Z <<<"$lg"): OK" "$O/$lg.log" || miss="$miss $lg.log 无 $(tr a-z A-Z <<<"$lg"): OK ⇒ 反向对照没闭合，本腿不算（坑 499）"
done
# 尺子滚动自证：NC188 读的是**本轮**基线，若日志比 baseline.json 旧，说明哨兵链还在判上一批的账
[ "$O/nc188.log" -nt "$O/baseline.json" ] \
  || miss="$miss nc188.log 不比 baseline.json 新 ⇒ 重定基线后没重跑 NC188（读的是旧尺的绿）"
# ---- ⑤ 面有牙反证（teeth189a）----
TL=$O/teeth189a.log
echo "== ⑤ 面有牙反证读数（$TL）=="
[ -s "$TL" ] || miss="$miss 缺 $TL 或零字节（坑 536）⇒ 面没做过改前形状反证，#176 同族"
if [ -s "$TL" ]; then
  grep -qF 'lockdial_total 1 sites' "$TL" \
    || miss="$miss teeth189a.log 里没有「改前形状 lockdial_total 1」⇒ 反证跑的不是改前件，臂是空转（坑 489）"
  gr=$(grep -cE '^round[0-9]+ build_success=1 pass=22 fail=4 RESULT: FAIL' "$TL")
  [ "$gr" = 3 ] || miss="$miss 改前形状合格红轮=$gr（须 3 轮 build_success=1 pass=$((WANT189 - 4)) fail=4）"
  # 红集合必须恰是"两条主证 + 其派生两条"，且前提/反证臂不许跟着红（否则是恒红尺，不是有牙尺）
  reds=$(grep -E '^  红: FAIL ' "$TL" | sed 's/^  红: FAIL //' | sort -u)
  want_reds="189 probe free during rematch dial
189 reload lands during dial window
189 rescan sees reloaded proxy
189 rescan sees reloaded rule"
  [ "$reds" = "$want_reds" ] || miss="$miss 改前红集合不符（须恰为两主证 + 两派生）：$(tr '\n' '|' <<<"$reds")"
  for must in "189 probe free when idle" "189 probe blocked while scan holds lock"; do
    grep -qF "$must" <<<"$reds" && miss="$miss 反证/前提臂「$must」在改前形状下也红 ⇒ 尺子恒红，判据没有区分力"
  done
  nrest=$(grep -cF '[RESTORE] verify 重建 success 行数=1（须为 1）' "$TL")
  nrest2=$(grep -cF '[RESTORE] 主工程重建 success 行数=1（须为 1）' "$TL")
  [ "$nrest" = 1 ] && [ "$nrest2" = 1 ] \
    || miss="$miss 反证腿还原重建未各出现 1 次（verify=$nrest 主工程=$nrest2）⇒ 产品树可能仍留在改前态"
  sha1=$(grep -oE '^\[RESTORE\] sha [0-9a-f]{12}' "$TL" | awk '{print $3}')
  sha2=$(grep -oE '== [0-9a-f]{12}$' "$TL" | awk '{print $2}')
  [ -n "$sha1" ] && [ "$sha1" = "$sha2" ] \
    || miss="$miss 还原后 sha 自证不符（[$sha1] vs [$sha2]）⇒ tunnel.cj 没回到处置后形状"
  echo "  反证三轮红 4 条（两主证 + 两派生）、前提/反证臂未变红、还原重建各 1 次且 sha 自证一致"
fi
# ---- ⑥ 基线自洽 ----
[ -s "$O/baseline.json.pre190" ] || miss="$miss 缺重定前的基线 $O/baseline.json.pre190 ⇒ 变动键没有对照物（坑 536）"
python3 - "$O/baseline.json" "$WANT_KEYS" "$WANT_LD" "$WANT_LOCK" "$WANT_TLOCK" "$REPO" "$O/baseline.json.pre190" "$O/facts.190.ld.json" <<'PY' || miss="$miss 基线键账不符"
import json, subprocess, sys
b = json.load(open(sys.argv[1], encoding="utf-8"))
want, want_ld, want_lock, want_tlock = (int(x) for x in sys.argv[2:6])
repo, prev_p, facts_p = sys.argv[6], sys.argv[7], sys.argv[8]
need = ["ctl_side", "ipc_total", "ipc_sites", "ipc_by_file", "ipc_pattern",
        "lockdial_sites", "lockdial_total", "lockdial_map", "lockdial_by_file", "lockdial_pattern"]
lack = [k for k in need if k not in b]
print(f"  baseline 键数={len(b)}(须{want}) 新键缺失={lack} ipc_total={b.get('ipc_total')} "
      f"lockdial_total={b.get('lockdial_total')} lockdial_sites={b.get('lockdial_sites')} "
      f"lock_total={b.get('lock_total')}")
assert len(b) == want, f"键数 {len(b)} ≠ {want} ⇒ 重定基线只许改值，不许加/删哨兵键"
assert not lack, f"缺新键 {lack}"
assert b["ipc_total"] == 0, "R3 基线值与 #164 记录不符"
assert b["lockdial_total"] == want_ld, f"lockdial_total={b['lockdial_total']} ≠ {want_ld} ⇒ #106 的账没落进基线"
assert b["lockdial_sites"] == [] and b["lockdial_map"] in ({}, []), \
    f"清零不彻底：sites={b['lockdial_sites']} map={b['lockdial_map']}"
assert b["lock_total"] == want_lock, f"lock_total={b['lock_total']} ≠ {want_lock} ⇒ #106 说'不靠加锁绕过'，这条必须一字不动"
f = json.load(open(facts_p, encoding="utf-8"))
lk = dict(f["lock_files_data"]).get("src/tunnel/tunnel.cj")
print(f"  现采：tunnel.cj 的 .lock()={lk}(须{want_tlock}) lockdial_total={f['lockdial_total']} "
      f"lex_removed_ranges={f['lex_removed_ranges']} lines={f['lines']}")
assert lk == want_tlock, f"tunnel.cj 的 .lock()={lk} ≠ {want_tlock} ⇒ 处置改了锁配对，本批主张（只搬位置不加锁）不成立"
assert f["lockdial_total"] == want_ld, "现采与基线的站点账不同值 ⇒ 基线采自另一棵树（坑 631）"
head = subprocess.run(["git", "-C", repo, "rev-parse", "--short=7", "HEAD"],
                      capture_output=True, text=True).stdout.strip()
assert str(b["head"]).startswith(head) or head.startswith(str(b["head"])[:7]), \
    f"基线 head={b['head']} 不是当前 HEAD {head} ⇒ 尺子采自另一棵树（坑 631）"
# 尺子对照两把（承批 186 口径）：键集/键序 → HEAD:records/baseline.json；变动键 → out/baseline.json.pre190。
old = json.loads(subprocess.run(["git", "-C", repo, "show",
                                 "HEAD:tools/refactor-gate/records/baseline.json"],
                                capture_output=True, text=True).stdout)
assert list(old) == list(b), "基线键序/键集变了（本批口径是只改值）"
prev = json.load(open(prev_p, encoding="utf-8"))
core = {"head", "lockdial_sites", "lockdial_total", "lockdial_map", "lockdial_by_file"}
# lines 是本批唯一的"非哨兵"漂移：动了 src 就必然动全树行数。**不写进白名单**（那等于放宽尺子），
# 而是要求净增与 git numstat 逐字节对上——对不上就是改了没点名的件（与 §2 同一把尺，坑 635 同族）。
ATTR = {"lines"}
ns = subprocess.run(["git", "-C", repo, "diff", "--numstat", "HEAD", "--", "src"],
                    capture_output=True, text=True).stdout.strip()
if not ns:
    ns = subprocess.run(["git", "-C", repo, "show", "--numstat", "--format=", "HEAD", "--", "src"],
                        capture_output=True, text=True).stdout.strip()
rows = [(int(x[0]), int(x[1]), x[2]) for x in (l.split("\t") for l in ns.splitlines() if l)]
assert rows, "取不到 src 的 numstat ⇒ lines 的漂移没有出处（坑 587）"
net = sum(a - d for a, d, _ in rows)
ch = [k for k in b if prev.get(k) != b[k]]
stray = sorted(set(ch) - core - ATTR)
print(f"  与 pre190 尺（head {str(prev.get('head'))[:9]}）相比变动 {len(ch)} 键："
      f"本批账 {sorted(set(ch) & core)} / 行数账 {sorted(set(ch) & ATTR)} / 越界 {stray}")
assert not stray, (f"本批除 lockdial_* / head / lines 以外不许有任何键漂移（pre190 就是上一批刚回灌的尺，"
                   f"没有并账可解释）：{stray}")
for k in sorted(set(ch) & ATTR):
    assert b[k] - prev[k] == net, \
        f"{k} 漂了 {b[k] - prev[k]} 而 numstat 净增 {net} ⇒ 改了没点名的件：{[(f'+{a}/-{d}', f) for a, d, f in rows]}"
    print(f"  {k} 归因：{prev[k]} -> {b[k]}（{net:+d}）== numstat "
          f"{[(f'+{a}/-{d}', f) for a, d, f in rows]}")
# 整尺必须是现采的读数：任何一键与 facts 不同值，就是"手填基线"而不是"重采基线"。
hand = [k for k in b if k in f and b[k] != f[k]]
assert not hand, f"基线有 {len(hand)} 键与现采 facts 不同值 ⇒ 是手改不是重采：{hand}"
for k in ("lock_total", "files", "packages", "pkg_edges", "ipc_total", "ctl_side",
          "boundary_violations"):
    assert prev.get(k) == b.get(k), f"钉死键 {k} 出现漂移（{prev.get(k)} -> {b.get(k)}）"
assert prev["lockdial_total"] == 1 and b["lockdial_total"] == 0, \
    f"重定基线方向不对：{prev['lockdial_total']} -> {b['lockdial_total']}（须 1 -> 0）"
assert prev["lockdial_pattern"] == b["lockdial_pattern"], "哨兵正则口径被换了（本批没这个授权）"
print("  ⇒ 键序未换（50 键，lex_* 按 judge.py:51 BASELINE_EXEMPT 不入基线）、基线整尺 == 现采 facts、"
      "本批只动 head + lockdial_* 与已归因的 lines、清零彻底、锁账/件数/边集/IPC 账一字未动、"
      "pattern 未换、head 与当前 HEAD 同点")
PY
# ---- 前置齐了才许继续 ----
if [ -n "$miss" ]; then
  echo "STEP190 ABORT：前置未就绪 ⇒$miss"
  echo "  未执行全量套跑，不得记绿（坑 499）"
  exit 1
fi
echo "  前置点名通过（改动集恰为 $SRC106 + 新面 26 且旧面 40 分组未漂 + 19 件一致 + 哨兵链 7/10/11 闭合 + 反证 3 轮红 4 且非恒红 + NC188/NC190 OK + 基线 $WANT_KEYS 键自洽 1->0）"
run "test -w $O" || { echo "STEP190 ABORT：$O zen 侧不可写（坑 541）"; exit 1; }

build(){ local n; n=$(run "cd $1 && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' > $O/$2; grep -c 'cjpm build success' $O/$2")
  [ "$n" = 1 ] || { echo "BUILD-FAIL（success 标记数=$n，须恰为 1，坑 469；全文 $O/$2）"
                    grep -E 'error|ERROR|Killed|No space' "$O/$2" | tail -6 | sed 's/^/    /'; return 1; }
  echo "  构建 OK（$1）"; }

echo "== 1) 重建主工程 + verify（本批真改了 src，构建不过就没有下面的账）=="
build "$REPO" step190-build-core.log || { echo "STEP190 ABORT 主工程构建不过"; exit 1; }
build /home/zen/MiaoMeng/verify step190-build-verify.log || { echo "STEP190 ABORT verify 构建不过"; exit 1; }

echo "== 1b) 单面冒烟三轮（VERIFY_ONLY=189A，恒等式 pass+fail==$WANT189）=="
for r in 1 2 3; do
  out=$(run "cd /home/zen/MiaoMeng/verify && VERIFY_ONLY=189A timeout 300 ./target/release/bin/main 2>&1")
  pl=$(grep -E '^pass=' <<<"$out" | tail -1)
  rs=$(grep -E '^RESULT' <<<"$out" | tail -1)
  echo "  smoke$r $pl $rs"
  case "$pl $rs" in
    *"pass=$WANT189 fail=0"*"PASS"*) : ;;
    *) miss="$miss 新面冒烟第 $r 轮不是 pass=$WANT189 fail=0（实得 [$pl] [$rs]）" ;;
  esac
done
[ -z "$miss" ] || { echo "STEP190 ABORT：单面冒烟不过 ⇒$miss"; exit 1; }

echo "== 2) 静态图不退化（改了 src ⇒ 只许 lockdial_* / lex_removed_ranges / lines 动）=="
git -C "$REPO" show HEAD:tools/refactor-gate/records/facts.full.json > "$O/facts.189base.json" 2>/dev/null \
  || { echo "STEP190 ABORT 取不到 HEAD 的 facts.full.json ⇒ 图不退化的对照断了（坑 536）"; exit 1; }
[ -s "$O/facts.189base.json" ] || { echo "STEP190 ABORT facts.189base.json 零字节"; exit 1; }
run "cd $REC && python3 ../gate/gate.py --root ../../.. > facts.full.json" \
  || { echo "STEP190 ABORT facts 重采失败 ⇒ 图读数不可信（坑 499）"; exit 1; }
[ -s "$REC/facts.full.json" ] || { echo "STEP190 ABORT 重采的 facts.full.json 零字节（坑 536）"; exit 1; }
python3 - "$O/facts.189base.json" "$REC/facts.full.json" "$REPO" <<'PY' || { echo "STEP190 ABORT：静态图出现未登记漂移"; exit 1; }
import json, subprocess, sys
a, b = json.load(open(sys.argv[1], encoding="utf-8")), json.load(open(sys.argv[2], encoding="utf-8"))
print("  收盘件：files=%d pkgs=%d edges=%d lock=%d ld=%d ｜ 本批现值：files=%d pkgs=%d edges=%d lock=%d ld=%d" % (
    a['files'], a['packages'], a['pkg_edges'], a['lock_total'], a['lockdial_total'],
    b['files'], b['packages'], b['pkg_edges'], b['lock_total'], b['lockdial_total']))
# 结构面（件数/包数/边集/归属/锁账）必须零漂移：#106 只把拨号搬出锁，不该动图
for k in ('files', 'packages', 'pkg_edges', 'lock_total'):
    assert a[k] == b[k], "%s 变了（%s→%s）：本批只搬锁内外，不该动结构" % (k, a[k], b[k])
ma, mb = a['pkg_module'], b['pkg_module']
diff = [p for p in set(ma) | set(mb) if ma.get(p) != mb.get(p)]
print("  包归属差异 %d 条%s" % (len(diff), (" 例:%s" % diff[:4]) if diff else ""))
assert not diff, "包归属不该有任何漂移"
ea = set(map(tuple, a['pkg_edge_list'])); eb = set(map(tuple, b['pkg_edge_list']))
print("  边差 少%d 多%d" % (len(ea - eb), len(eb - ea)))
assert ea == eb, "import 边集变了（本批不该改 import 方向）"
allow = {'head', 'lockdial_sites', 'lockdial_total', 'lockdial_map', 'lockdial_by_file',
         'lex_removed_ranges', 'lines'}
ch = {k: (a.get(k), b.get(k)) for k in set(a) | set(b) if a.get(k) != b.get(k)}
print("  变动键 %s" % sorted(ch))
assert set(ch) <= allow, "超出允许面的键：%s" % sorted(set(ch) - allow)
# 方向判据直接读 a/b，不读 ch：值没变时 ch 里根本没这个键，拿 KeyError 当"没生效"的信号是崩而不是判。
assert b['lockdial_total'] < a['lockdial_total'], \
    "lockdial_total %s→%s 没降 ⇒ 处置没生效，本批不该记绿" % (a['lockdial_total'], b['lockdial_total'])
assert b['lockdial_total'] == 0, "本批主张是清零，残站 %s 没清完" % b['lockdial_sites']
assert b['lex_removed_ranges'] >= a['lex_removed_ranges'], \
    "注释段数 %s→%s 下降 ⇒ 剥离面缩水，须单独立账" % (a['lex_removed_ranges'], b['lex_removed_ranges'])
# lines 白放行不等于放过：净增必须与 git numstat 逐行对上（对不上说明改了没点名的件）
ns = subprocess.run(["git", "-C", sys.argv[3], "diff", "--numstat", "HEAD", "--", "src"],
                    capture_output=True, text=True).stdout.split("\n")
rows = [(int(l.split("\t")[0]), int(l.split("\t")[1]), l.split("\t")[2]) for l in ns if l.strip()]
net = sum(p - m for p, m, _ in rows)
print("  numstat：%s ｜ 净增 %+d vs facts.lines 净增 %+d" %
      ([f"{f}:+{p}/-{m}" for p, m, f in rows], net, b['lines'] - a['lines']))
assert len(rows) == 1 and rows[0][2] == 'src/tunnel/tunnel.cj' and net == b['lines'] - a['lines'], \
    "src 改动集或行数净增与 facts 对不上 ⇒ 有没点名的件被动过"
print("  ⇒ 图不退化，且 lockdial_total %s→%s、lex_removed_ranges %s→%s、lines %+d 都在账上" % (
    a['lockdial_total'], b['lockdial_total'], a['lex_removed_ranges'], b['lex_removed_ranges'],
    b['lines'] - a['lines']))
PY
run "cd $REC && python3 ../gate/mas.py" 2>&1 | tail -4 | tee "$O/mas190.log"
run "cd $REC && python3 ../gate/bound.py --against facts.189base.json" 2>&1 | tee -a "$O/mas190.log" | tail -8

echo "== 3) 静态门禁 facts + g1/g2/g3 + legs all =="
bash "$G/run_gate.sh" facts 190 2>&1 | tail -3; rcF=${PIPESTATUS[0]}
bash "$G/run_gate.sh" check g1,g2,g3 2>&1 | tail -14; rcG=${PIPESTATUS[0]}
echo "  门禁退出码：facts=$rcF check(g1,g2,g3)=$rcG（两者须 0）"
[ "$rcF" = 0 ] || { echo "STEP190 ABORT：facts 采集失败（退出码 $rcF），不得带着旧 facts 跑判定"; exit 1; }
[ "$rcG" = 0 ] || { echo "STEP190 ABORT：g1/g2/g3 相对 baseline 变红（退出码 $rcG）⇒ 先看红项再谈入树"; exit 1; }
# 坑 631：run_gate 现采的 facts.190.json 与哨兵链用的 facts.190.ld.json 必须逐键相同，
#          否则说明"哨兵链读的树"和"入树腿判的树"不是同一批。
run "cd $G && python3 facts_guard.py $REPO $O/facts.190.ld.json" 2>&1 | tail -2
cmp -s "$O/facts.190.json" "$O/facts.190.ld.json" \
  || { echo "STEP190 ABORT：run_gate 现采与哨兵链用的采集件不同（坑 631）"; exit 1; }
echo "  采集件两路同批：facts.190.json == facts.190.ld.json"
run "cd $G && python3 judge.py --facts $G/out/facts.190.json --baseline $O/baseline.json --legs all" 2>&1 \
  | tail -2 | tee "$O/step190.legsall.txt"
grep -q 'VERDICT: GREEN' "$O/step190.legsall.txt" || { echo "STEP190 ABORT legs=all 不是 GREEN"; exit 1; }

echo "== 4) 归档上一批 g0 读数（按实测 pass 数命名，绝不覆盖，坑 528）=="
for f in g0.log g0_r1.log g0_r2.log g0_r3.log g0_build.log; do
  [ -f "$O/$f" ] || continue
  n=$(grep -oE 'pass=[0-9]+' "$O/$f" | tail -1 | cut -d= -f2)
  tgt="${O}/${f%.log}.${n:-nonum}.log"
  [ "$tgt" = "$O/$f" ] && continue
  if [ -e "$tgt" ]; then echo "  SKIP $f -> $(basename "$tgt")（归档已存在）"
  else cp -p "$O/$f" "$tgt"; echo "  归档 $f -> $(basename "$tgt")"; fi
done

echo "== 5) 全量三轮（期望 pass=$WANT_FULL/轮 = 基数 $FULL_BASE + 净增 $PLUS）=="
# 防串味（承 step187/188/189 §5）：§4 是 **cp** 归档，旧 g0.log 仍在原位 ⇒ 判定前 mv 摘走，并核 run_gate 退出码。
[ -f "$O/g0.log" ] && mv -f "$O/g0.log" "$O/g0.log.pre190"
bash "$G/run_gate.sh" g0 2>&1 | tail -8; rc0=${PIPESTATUS[0]}
[ "$rc0" = 0 ] || { echo "STEP190 ABORT：run_gate.sh g0 退出码 $rc0 ⇒ 不许拿旧读数判绿"; exit 1; }
[ -s "$O/g0.log" ] || { echo "STEP190 ABORT：g0 退出码 0 但 $O/g0.log 缺失/零字节（坑 536）"; exit 1; }
grep -E '^round' "$O/g0.log" | tail -3
bad=$(grep -cE "^round[0-9]+ rc=0 exc=0 pass=$WANT_FULL fail=0" "$O/g0.log")

chown zen:zen "$O/g0"*.log "$O/step190"*.log "$O/mas190.log" "$O/facts.189base.json" \
  "$O/facts.190"*.json "$O/teeth189a.log" "$O/tunnel.cj.post190" 2>/dev/null
chown zen:zen "$REC/facts.full.json" "$REC/mas_cut.json" "$REC/bound.json" 2>/dev/null
echo "STEP190: $([ "$bad" = 3 ] && echo OK || echo NEEDS-LOOK) rid=$RID  (全量合格轮 $bad/3，pass 期望 $WANT_FULL=基数 $FULL_BASE + 净增 $PLUS)"
DONE=1
echo done
