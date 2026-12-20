#!/bin/bash
# 批 189 收盘腿（脚本号 = 批号 + 3 ⇒ 192）：链前置 → 改动集双尺（注释-only）→ NC/order191 读数复查（自洽臂账）→
#   固化串双向回查（记录件↔本批日志）→ 基线方向性（非 head 零漂）→ 三面 sha 不换 + 计数算式 + 旧口径三树 0 →
#   树指纹 24→28 条（漂离实测 + 改动集全覆盖）→ 全量/冒烟/反证读数 → 工件起点（现取 art191.log）→ 台架对拍 → 反引号哨兵。
#
# fork 自 /home/zen/MiaoMeng/miaomeng/tools/refactor-gate/gate/close191.sh（520 行；191 系一字不改）。
# 相对 close191 的变更点（逐条带出处）：
#   F1 六处臂账硬编码之收盘侧四处（工单 stage/ORDER191-FIX-189.md §5b）：
#      close191.sh:196 grep 'ORDER191: OK 六臂' → 退真静态前缀 'ORDER191: OK'；
#      close191.sh:199 6/6/0 → 自洽断言 ON==OP、OF==0、ON>0（整行锚定捕获组），再与驱动 ARMS 实测计数交叉；
#      close191.sh:217 叙述行「六臂」→ 随 $ON/$ont/$OLDN 插值；
#      close191.sh:238 固化对 "ORDER191: OK 六臂|order191.log" → "ORDER191: OK|order191.log"。
#      连带：close191.sh:229 的 "臂数 6 通过 6 失败 0|nc191.log order191.log" 出处必须摘掉 order191.log
#      ——order191.log 本轮实印是 9/9/0，照抄会拆成"文档侧命中、日志侧永红"（坑 645 写侧镜像）。
#   F2 固化串出处集合 SRCSET 换成批 189 的本批日志：step192.log/g0.log（重跑后）/close192.log 进集合；
#      teeth190a.log、step191.log 只保留"批 188 收盘态锚"类观测串的命中资格，且本件不再拿它们给
#      批 189 的主判定作证（坑 645）。批 188 旧锚 813d359817cf 的核验改走"冻结处直查"：
#      tree191.manifest 的 tunnel 行 + SNAP-191-174.md 必须仍含它（AGENTS：不要回填）。
#   F3 牙串账：旧 5 条改为从 records/order191.teeth.188.txt **现取条数** OLDN（不写死 5），
#      追加段 = ont-OLDN 必须 == 3（工单 §5c：只存在于块注释 / 只存在于行尾注释 / 早开早关），
#      新 sha12 必须换且 == c180609b2f4e（出处 AGENTS 批 189 条目，实测 2026-12-20）。
#   F4 面侧主张换向：批 188 是"加一面"，批 189 是"零加删"⇒ 本件验 185A/189A/190A 三 sha 一字不换
#      + 三张面的条数/分组尺 + t_ruleset175=24 与 t_mutex180 行首 9（算式 9/10/10 差值=1 条注释行，
#      COMMENTS-189.md:139-140 要求写清；工单"有一行含两次"的说法实测不成立——见 CHANGES-192.md R2）。
#   F5 lines 方向反转：批 188 允许 lines 携 numstat 归因漂（坑 637）；批 189 主张**等行替换**
#      ⇒ facts.lines 必须 == 基线 lines（现采即证），漂一行就是红。
#   F6 WANT_FULL / OLD_CORE / OLD_CLI / PREV_N 一律现取（坑 648①）：WANT_FULL 从 step192.log 判定行
#      整行锚定捕获；批 188 出货工件 sha 从 art191.log 判定区 sed 捕获 + 64hex 校验；起点盘条数 wc -l。
#   F7 树指纹（AGENTS 新条 + b189bak/close192-notes.md §3/§4）：漂离数由比对**实测计数**
#      （close191.sh:428 写死"两处漂离"，批 189 盘上只漂 tunnel.cj 一条，照抄当批永红）；
#      本批全部改动件必须登记进 tree192.manifest（24→28 方向），缺一条覆盖即 FATAL（假白名单同族）。
#      归档改为"已存在且 cmp 全等 ⇒ 幂等放行"——这是对 close191.sh:436 无条件 die 的**有意偏离**，
#      理由：重跑收盘腿时内容相同不产生信息损失；不同才覆盖（坑 528 的实质是不毁异）。
#   F8 root 守卫与 flock 先于 mkdir / :> $LOG（工单 §5c 末条 + 坑 529）：close191.sh:67 的
#      `mkdir -p "$O"; : > "$LOG"` 排在 id 检查之前，本件修正。
#   F9 判定行插值全部用实测变量（$ON $OLDN $ont $n8 $ND $PND…），叙述行不再出现"六臂/24 件"字样。
#
# 纪律：坑 435/563 不许并发；坑 468/529 root 启动、跑测经 runuser；坑 489 绿必须带牙；坑 499 前置不齐
#   不记绿；坑 528 归档不覆异；坑 536 零字节即 FATAL；坑 541 属主核验；坑 542 台架↔仓内逐字节；
#   坑 549/578 起点按内容比、条数钉死；坑 561/580 判定行同步 tee 落盘（本件不用 exec tee，见 close191 头注）；
#   坑 587 期望值只引已固化原件；坑 611 文档=执行件同源；坑 619/621 双引号串内禁反引号；
#   坑 631 采集件比树旧即 FATAL；坑 636 基线 50 键是设计；坑 645 固化串必须"记录件+本批日志"双侧命中；
#   坑 646/648 抽取整行锚定 + 单值断言 + 判定行单行断言。
set -u
export LC_ALL=C
G=${G:-/home/zen/cjtmp/gate}
O=$G/out
K=${K:-/home/zen/MiaoMeng/miaomeng}
V=/home/zen/MiaoMeng/verify
S=$V/src
GG=$K/tools/refactor-gate/gate
REC=$K/tools/refactor-gate/records
ART=/home/zen/MiaoMeng/artifacts/beta1
BAK=${BAK:-/home/zen/cjtmp/b189bak}
DEL=${DEL:-/home/zen/cjtmp/b189}   # 批 192 三件交付定稿目录（§8「待登记」腿拿它对标 bench 副本）
SRC174=src/tunnel/tunnel.cj
FACE185=$S/t_realnest185.cj
FACE189=$S/t_matchlock189.cj
FACE190=$S/t_snapshot190.cj
MAIN=$V/src/main.cj
PREV=$REC/tree191.manifest
MAN=$O/tree192.manifest
LOG=$O/close192.log
RECDOC=${RECDOC:-$REC/ORDTEETH-192-177.md}   # records 命名法 TOPIC-<脚本号>-<议题号>（SNAP-191-174 同款）；盘上暂无此件（TODO-M3）
# ---- 期望常量（出处逐条注）----
SHA185=${SHA185:-aff532c3dbb6}                # AGENTS（批 183 起）+ b189bak/close192-notes.md §1
SHA189=${SHA189:-59634405ec69}                # 同上（批 187 起）
SHA190=${SHA190:-756aa1daa8a8}                # 同上（批 188 起，本批起它进"不许漂"集合）
WANT185=${WANT185:-40}
WANT189=${WANT189:-26}
WANT190=${WANT190:-35}
WANT_RSCHK=${WANT_RSCHK:-24}                  # t_ruleset175 三口径同值（step191 系历史锚 + 现取）
WANT_MUCHK=${WANT_MUCHK:-9}                   # t_mutex180 行首口径（COMMENTS-189.md:112/139-140）
WANT_KEYS=${WANT_KEYS:-50}                    # judge.py:51 BASELINE_EXEMPT（坑 636）
WANT_LD=${WANT_LD:-0}
WANT_LOCK=${WANT_LOCK:-730}
WANT_TLOCK=${WANT_TLOCK:-25}
WANT_FILES=${WANT_FILES:-481}
WANT_NPUB=${WANT_NPUB:-6}                     # 行级发布点（AGENTS 批 188/189 条目：行级 6 / 字面 6 / 出现 8）
EXPECT_FULL=${EXPECT_FULL:-15659}             # AGENTS 批 189 条目"批 189 仍是 15659"；判定值仍由 §0 现取
TEETH_NEW_SHA=${TEETH_NEW_SHA:-c180609b2f4e}  # 追加 3 条后的牙串 sha12（AGENTS 批 189 条目；实测 out/order191.teeth.txt）
APPEND_N_EXP=${APPEND_N_EXP:-3}               # 工单 §5c：固化清单 +3
OLDANCHOR_TUNNEL=${OLDANCHOR_TUNNEL:-813d359817cf}   # 批 188 冻结锚（AGENTS：在 tree191.manifest/SNAP-191-174.md，不要回填）
run(){ runuser -u zen -- bash -c "$1"; }
sha12_of(){ [ -s "$1" ] && sha256sum "$1" | cut -c1-12 || echo MISSING; }
lines_of(){ wc -l < "$1" 2>/dev/null || echo -1; }
head_sha12(){ git -C "$K" show "HEAD:$1" 2>/dev/null | sha256sum | cut -c1-12; }
post_sha(){ awk -v F="$1" '$2==F{print $1}' "$BAK/post.sha12"; }
post_lines(){ awk -v F="$1" '$2==F{split($3,a,"行=");print a[2]}' "$BAK/post.sha12"; }
pre_sha(){ awk -v F="$1" '{n=split($2,p,"/"); if(p[n]==F) print $1}' "$BAK/pre.sha12"; }
drv_arms(){ awk '/^ARMS=\(/{f=1} f{print} f && /\)$/{f=0}' "$1" | grep -oE '"[A-Z][A-Za-z0-9_]*:' | wc -l; }

# ---- 守卫先于副作用（F8）----
[ "$(id -u)" = 0 ] || { echo "CLOSE192: FAIL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
exec 9>/tmp/close192.lock
flock -n 9 || { echo "CLOSE192: FAIL 已有另一条 close192 持锁 ⇒ 坑 435 不许并发"; exit 1; }
mkdir -p "$O"; : > "$LOG"
say(){ printf '%s\n' "$*" | tee -a "$LOG"; }
die(){ say "CLOSE192: FAIL $*"; exit 1; }
DONE=0
trap 'rc=$?; [ "$DONE" = 1 ] || printf "CLOSE192: FAIL (异常退出 rc=$rc @%s，判定行由 trap 兜底，坑 561/580)\n" "$(date +%T)" | tee -a "$LOG"' EXIT

# ---- 0) 链前置（坑 499）+ WANT_FULL 现取（F6）----
say "== 0) 链前置 =="
RID=$(cat "$O/step192.rid" 2>/dev/null)
[ -n "$RID" ] || die "读不到 $O/step192.rid ⇒ 无法判定 step192 是否本轮跑过（先跑 step192.sh）"
wt=0
until grep -q "^STEP192: .*$RID" "$O/step192.log" 2>/dev/null; do
  sleep 20; wt=$((wt + 20))
  [ "$wt" -lt 21600 ] || die "等 step192 判定行超 6h（rid=$RID）⇒ 它多半被硬杀/没起，不收盘"
done
grep -q "^STEP192: OK rid=$RID" "$O/step192.log" \
  || die "step192 本轮未绿：$(grep -a "^STEP192: .*$RID" "$O/step192.log")"
# 判定行整行锚定抽两数：合格轮数 + pass 期望（坑 648：不许用 grep -oE '[0-9]+' 二次抽）
WFPAIR=$(sed -nE 's/^STEP192: OK rid=[^ ]+  \(全量合格轮 ([0-9]+)\/3，pass 期望 ([0-9]+)=.*$/\1 \2/p' "$O/step192.log" | tail -1)
read -r BR WFPAIR_FULL <<<"$WFPAIR"
case "${BR:-x}${WFPAIR_FULL:-x}" in ''|*[!0-9]*) die "从 step192 判定行抽不出（轮数, pass 期望）=[$WFPAIR] ⇒ 判定行形状变了（坑 646）";; esac
[ "$BR" = 3 ] || die "step192 判定行自报合格轮 $BR ≠ 3 ⇒ 入树腿自己就没绿"
WANT_FULL=$WFPAIR_FULL
[ "$WANT_FULL" = "$EXPECT_FULL" ] || die "现取 pass 期望 $WANT_FULL ≠ 期望常量 $EXPECT_FULL（AGENTS 批 189）⇒ 基数或净增变了，先对账"
grep -q "pass 期望 $WANT_FULL=" "$O/step192.log" \
  || die "step192.log 判定行里没有「pass 期望 $WANT_FULL=」⇒ 收盘基数与入树腿不同源"
for pair in "nc188:NC188" "nc190:NC190" "nc191:NC191"; do
  lg=${pair%%:*}; tag=${pair##*:}
  [ -s "$O/$lg.log" ] || die "缺 $O/$lg.log 或零字节（坑 536）"
  grep -q "^$tag: OK" "$O/$lg.log" || die "$lg.log 无 $tag: OK 判定行"
  [ "$O/$lg.log" -nt "$O/baseline.json" ] || die "$lg.log 不比 baseline.json 新 ⇒ 读的是旧基线的绿"
done
say "  链前置：STEP192: OK rid=$RID + NC188/190/191 三 OK 且新于基线 + WANT_FULL 现取=$WANT_FULL（与 AGENTS 常量交叉，非写死）"

# ---- 1) 改动集双尺（批 189：三 src + 两 verify 面注释 + 台架件；锚表 pre/post 现取）----
say "== 1) 改动集与注释-only 形状 =="
git -C "$K" rev-parse --verify HEAD >/dev/null 2>&1 || die "$K 里 git 读不到 HEAD ⇒ 改动集尺是空转的（坑 588）"
TUN_PRE=$(pre_sha tunnel.cj); TUN_POST=$(post_sha tunnel.cj)
[ -n "$TUN_PRE" ] && [ -n "$TUN_POST" ] && [ "$TUN_PRE" != "$TUN_POST" ] \
  || die "锚表 tunnel.cj 的 pre/post 取值异常（[$TUN_PRE]/[$TUN_POST]）⇒ 方向①没有对照侧（坑 536）"
chS=$(git -C "$K" diff --name-only HEAD -- src | sort | tr '\n' ' ')
if [ "$chS" = "src/hub/executor/executor.cj src/rules/provider/provider.cj src/tunnel/tunnel.cj " ]; then
  say "  src 改动集恰为批 189 三件（未提交态）"
elif [ -z "${chS// }" ]; then
  git -C "$K" show "HEAD:$SRC174" | grep -q 'publishSnapshot(snap)' \
    || die "src 改动集为空且 HEAD 的 $SRC174 没有发布形状 ⇒ 本批根本没入树"
  say "  src 改动集=[] ⇒ 批 189 已提交，改核 HEAD 形状（锚表比对自动切换 HEAD-vs-工作区）"
else
  die "src 改动集=[$chS] ≠ 批 189 三件清单 ⇒ 有没点名的件被改动或本批件没落盘"
fi
out=$(git -C "$K" status --porcelain | awk '{print $2}' \
      | grep -v '^tools/refactor-gate/' | grep -v '^src/hub/executor/executor.cj$' \
      | grep -v '^src/rules/provider/provider.cj$' | grep -v "^$SRC174$" | grep -v '^$' | head -5 | tr '\n' ' ')
[ -z "$out" ] || die "改动集外溢到 tools/refactor-gate + 批 189 三件之外：[$out]"
nMark=$(grep -rl '__nc191_\|NC191 诱饵\|NC-191-\|__order191_\|TEETH190A 注入' "$K/src" "$S" 2>/dev/null | wc -l)
[ "$nMark" = 0 ] || die "产品树/面树残留注入痕文件 $nMark 个 ⇒ 对照臂写穿了副本（坑 489/620）"
# 六件锚表逐件：现件==post、对照源==pre、行数==post 行数
ANCH=( "executor.cj|$K/src/hub/executor/executor.cj|src/hub/executor/executor.cj"
       "provider.cj|$K/src/rules/provider/provider.cj|src/rules/provider/provider.cj"
       "tunnel.cj|$K/$SRC174|$SRC174"
       "t_ruleset175.cj|$S/t_ruleset175.cj|"
       "t_mutex180.cj|$S/t_mutex180.cj|"
       "teeth190a.sh|$GG/teeth190a.sh|tools/refactor-gate/gate/teeth190a.sh" )
nanch=0
for ent in "${ANCH[@]}"; do
  IFS='|' read -r nm path rel <<<"$ent"
  psha=$(pre_sha "$nm"); qsha=$(post_sha "$nm"); qln=$(post_lines "$nm")
  cur=$(sha12_of "$path")
  { [ -n "$psha" ] && [ -n "$qsha" ]; } || { die "锚表缺 $nm 行（$BAK）"; }
  [ "$cur" = "$qsha" ] || die "$nm 现件 sha=$cur ≠ post 锚 $qsha ⇒ 收盘态与改后指纹表不同批（坑 631）"
  [ "$cur" != "$psha" ] || die "$nm 现件 sha 仍是批 188 值（$psha）⇒ 内容 sha 没换（方向①）"
  [ "$(lines_of "$path")" = "$qln" ] || die "$nm 行数 $(lines_of "$path") ≠ post 锚 $qln ⇒ 形状账漂了（方向②）"
  # 坑 541 的属主红线只钉产品树（src/…）；gate 工具链实测 root:root（合法：门禁由 root 侧维护），
  # 若把 gate 路径也断言 zen-owned，本腿会恒红（teeth190a.sh 实测 owner=root）。红形：src 下任何改动件属主≠zen。
  case "$rel" in
    src/*)
      [ "$(stat -c %U "$K/$rel" 2>/dev/null)" = zen ] \
        || die "$rel 属主非 zen（$(stat -c %U:%G "$K/$rel")）⇒ root 改过产品树，cp -al 腿会假过（坑 541）"
      ;;
  esac
  nanch=$((nanch + 1))
done
say "  锚表 $nanch 件（实测计数）：现件==post、post!=pre、行数逐件==锚表 ⇒ 方向①（sha 必换）与方向②（行数零动）同时成立"
# 注释-only 复验（收盘态再做一遍，防 step192 之后树又被动；lex 口径同 step192 §①b，坑 640）
python3 - "$G" "$K" "$S" "$BAK" "$SRC174" <<'PY' | tee -a "$LOG"
import subprocess, sys
gp, k, s, bak, src = sys.argv[1:6]
sys.path.insert(0, gp)
from lex_strip import strip_cj
def eq(c, p):
    return [l.rstrip() for l in strip_cj(c)[0].splitlines()] == [l.rstrip() for l in strip_cj(p)[0].splitlines()]
targets = [("executor.cj", k + "/src/hub/executor/executor.cj", "src/hub/executor/executor.cj"),
           ("provider.cj", k + "/src/rules/provider/provider.cj", "src/rules/provider/provider.cj"),
           ("tunnel.cj", k + "/" + src, src),
           ("t_ruleset175.cj", s + "/t_ruleset175.cj", None),
           ("t_mutex180.cj", s + "/t_mutex180.cj", None)]
bad = 0
for nm, path, rel in targets:
    cur = open(path, errors="replace").read()
    pre = (subprocess.run(["git", "-C", k, "show", "HEAD:" + rel], capture_output=True, text=True).stdout
           if rel and subprocess.run(["git", "-C", k, "diff", "HEAD", "--", rel],
                                     capture_output=True, text=True).stdout.strip()
           else None)
    if pre is None:
        # 已提交态或 verify 件：优先 BAK 副本，其次回溯 blob==pre 锚的提交
        import os, hashlib
        psha = None
        for ln in open(bak + "/pre.sha12", encoding="utf-8"):
            f = ln.split()
            if f and f[1].endswith(nm):
                psha = f[0]
        bk = os.path.join(bak, nm)
        if os.path.exists(bk) and hashlib.sha256(open(bk, "rb").read()).hexdigest()[:12] == psha:
            pre = open(bk, errors="replace").read()
        elif rel:
            for c in subprocess.run(["git", "-C", k, "log", "--format=%H", "-n", "30", "--", rel],
                                    capture_output=True, text=True).stdout.split():
                blob = subprocess.run(["git", "-C", k, "show", c + ":" + rel],
                                      capture_output=True, text=True).stdout
                if hashlib.sha256(blob.encode("utf-8", "replace")).hexdigest()[:12] == psha:
                    pre = blob
                    break
    if pre is None:
        print(f"  [BAD] {nm} 取不到改前对照物（BAK/HEAD/log 三路皆断）"); bad += 1; continue
    print("  [%s] %s strip(现件) %s strip(改前件)" % ("OK " if eq(cur, pre) else "BAD", nm, "==" if eq(cur, pre) else "!="))
    bad += 0 if eq(cur, pre) else 1
sys.exit(1 if bad else 0)
PY
[ "${PIPESTATUS[0]}" = 0 ] || die "注释-only 等式在收盘态不再成立 ⇒ step192 之后代码树被动过（坑 631）"
[ -s "$O/facts.192.ld.json" ] || die "缺 step192 的现采件 $O/facts.192.ld.json（坑 536）"
run "cd $G && python3 facts_guard.py $K $O/facts.192.ld.json" >/dev/null 2>&1 \
  || die "facts.192.ld.json 与现树不同批（坑 631）⇒ 收盘前的账不是这棵树"
run "cd $G && python3 gate.py --root $K > $O/facts.close192.json" || die "gate.py 收盘重采失败"
[ -s "$O/facts.close192.json" ] || die "收盘采集件零字节（坑 536）"
python3 - "$O/facts.close192.json" "$O/baseline.json" "$SRC174" "$WANT_TLOCK" "$WANT_LOCK" "$WANT_LD" "$WANT_FILES" 2>&1 <<'PY' | tee -a "$LOG"
import json, sys
f = json.load(open(sys.argv[1], encoding="utf-8"))
b = json.load(open(sys.argv[2], encoding="utf-8"))
src, want_tlock, want_lock, want_ld, want_files = (int(x) if x.isdigit() else x for x in sys.argv[3:8])
lk = dict(f["lock_files_data"]).get(src)
print(f"  收盘现采：{src} 的 .lock()={lk}（须 {want_tlock}） lock_total={f['lock_total']}（须 {want_lock}） files={f['files']}（须 {want_files}） lines={f['lines']}（基线 {b['lines']}）")
print(f"           lockdial_total={f['lockdial_total']} 站点={f['lockdial_sites']} 基线={b['lockdial_total']}")
assert lk == want_tlock, f"{src} 的锁数 {lk} ≠ {want_tlock} ⇒ 本批只改注释，锁账却动了"
assert f["lock_total"] == want_lock == b["lock_total"], "全树锁账与基线/期望不符 ⇒ 形状账漂了（方向②）"
assert f["lockdial_total"] == want_ld == b["lockdial_total"] == 0, f"站点账 {f['lockdial_total']}/{b['lockdial_total']} ≠ 0（S_lockdial 基线 0，新增即红）"
assert f["lockdial_sites"] == [] and f["lockdial_map"] in ({}, []), f"站点账不为空：{f['lockdial_sites']}"
assert f["files"] == want_files == b["files"], "件数账漂了"
assert f["lines"] == b["lines"], f"lines 现采 {f['lines']} ≠ 基线 {b['lines']} ⇒ 等行替换主张破了（F5）"
PY
[ "${PIPESTATUS[0]}" = 0 ] || die "收盘态锁账/站点账/件数账/lines 不符"
say "  改动集恰为批 189 清单 + 注入痕 0 + 属主核验 + 注释-only 等式五件复验 + 锁账/站点账/件数账/lines 四账零动"

# ---- 2) NC 腿读数复查（自洽臂账，无写死数字）----
say "== 2) NC 读数复查（臂账一律自洽断言：通过=臂数、失败=0、臂数==OK 行数实测）=="
for lg in nc191 nc190 nc188; do
  NL=$O/$lg.log
  [ -s "$NL" ] || die "缺 $NL（坑 536）⇒ 反向对照没在盘，绿不带牙（坑 489）"
  line=$(grep -aE "^臂数 [0-9]+ 通过 [0-9]+ 失败 [0-9]+" "$NL" | tail -1)
  read -r N P Fz <<<"$(sed -E 's/^臂数 ([0-9]+) 通过 ([0-9]+) 失败 ([0-9]+).*/\1 \2 \3/' <<<"$line")"
  case "${N:-x}${P:-x}${Fz:-x}" in ''|*[!0-9]*) die "$lg.log 臂账抽取失败 [$line]（坑 646）";; esac
  nOK=$(grep -acE '^\[OK ' "$NL"); nBAD=$(grep -acE '^\[BAD' "$NL")
  { [ "$N" -gt 0 ] && [ "$P" = "$N" ] && [ "$Fz" = 0 ] && [ "$nOK" = "$N" ] && [ "$nBAD" = 0 ]; } \
    || die "$lg.log 臂账 [$line] 与行数实测不自洽（OK行=$nOK BAD行=$nBAD，须 OK=臂数、BAD=0）"
  grep -qaF "恒等式 pass+fail==$N: True" "$NL" || die "$lg.log 缺恒等式实印（臂数 $N 的账没自证）"
  grep -qaF "GUARD" "$NL" || die "$lg.log 没跑采集件同批闸（坑 611/631）⇒ 臂账可能读的是旧树"
  echo "  $lg 臂账 [$line] 自洽（OK $nOK / BAD $nBAD 现计）" | tee -a "$LOG"
done
TE91=$O/nc191.teeth.txt
[ -s "$TE91" ] || die "缺牙串清单 $TE91 ⇒ NC191 判据不在盘就不算闭合（坑 611）"
N191=$(grep -aE '^臂数 [0-9]+ 通过 [0-9]+ 失败 [0-9]+' "$O/nc191.log" | tail -1 | sed -E 's/^臂数 ([0-9]+) .*/\1/')
case "${N191:-x}" in ''|*[!0-9]*) die "nc191 臂数抽取失败 [$N191]（坑 646）";; esac
nt91=$(grep -c . "$TE91")
[ "$nt91" -ge "$N191" ] || die "nc191 牙串 $nt91 条 < 臂数 $N191 ⇒ 有臂没留观测串"
bad2=0
while IFS= read -r probe; do
  [ -n "$probe" ] || continue
  grep -qaF "$probe" "$O/nc191.log" || { say "  FATAL nc191.log 缺关键串「$probe」"; bad2=1; }
done < "$TE91"
[ "$bad2" = 0 ] || die "NC191 牙串未在盘上逐字命中 ⇒ 实际输出与验收记录不符"
say "  NC 三腿臂账全自洽（$nt91 条 nc191 牙串逐字命中）"

# ---- 2b) 顺序哨兵（九臂版消费端；F1 四处硬编码在此清掉）----
OL=$O/order191.log
say "== 2b) 顺序哨兵（$OL）=="
[ -s "$OL" ] || die "缺 $OL 或零字节（坑 536）⇒「锁内拍快照、出锁后发布」退回纯文字主张"
# 修复点 1（close191.sh:196）：只 grep 真静态前缀，不带臂数词
grep -qaF 'ORDER191: OK' "$OL" || die "order191.log 无 OK 判定行 ⇒ 顺序臂未闭合（坑 489）"
oline=$(grep -aE '^臂数 [0-9]+ 通过 [0-9]+ 失败 [0-9]+$' "$OL" | tail -1)
read -r ON OP OF <<<"$(sed -nE 's/^臂数 ([0-9]+) 通过 ([0-9]+) 失败 ([0-9]+)$/\1 \2 \3/p' <<<"$oline")"
# 修复点 2（close191.sh:199）：自洽断言 + 驱动实测交叉（用执行侧台架件；§8 之后还会证两路同字节）
case "${ON:-x}${OP:-x}${OF:-x}" in ''|*[!0-9]*) die "ORDER191 臂账抽取失败 [$oline] ⇒ 汇总行形状变了（坑 646）";; esac
[ "$ON" -gt 0 ] && [ "$OP" = "$ON" ] && [ "$OF" = 0 ] || die "ORDER191 臂账 [$oline] 不自洽（须 通过=臂数、失败=0）"
NDRV=$(drv_arms "$G/order191.sh")
[ "$NDRV" -gt 0 ] || die "从 $G/order191.sh 数不出 ARMS 臂数（驱动形状变了，抽取式失效，坑 646）"
[ "$ON" = "$NDRV" ] || die "ORDER191 臂账 $ON ≠ 台架驱动实测 $NDRV ⇒ 尺子改过没重跑（坑 499）"
if grep -qaF '[SELFTEST]' "$OL"; then die "order191.log 是**自检轮**（跳过互斥等待、跑在副本树上）⇒ 不得作为收盘证据（AGENTS 批 189 条目），请实跑一次"; fi
grep -qaF '[GUARD] 现树 tunnel.cj sha12=' "$OL" || die "order191.log 没跑本轮性/形状闸（坑 611/631）"
gsh=$(sed -nE 's/^\[GUARD\] 现树 tunnel.cj sha12=([0-9a-f]{12}).*/\1/p' "$OL" | tail -1)
[ ${#gsh} = 12 ] || die "order191.log 提不出 GUARD sha12 [$gsh]（坑 646）"
csh=$(sha256sum "$K/$SRC174" | cut -c1-12)
[ "$gsh" = "$csh" ] || die "order191 锚的 sha（$gsh）≠ 收盘现树 sha（$csh）⇒ 哨兵跑完后 src 又被动过，本批反证读数作废"
[ "$OL" -nt "$G/order191.sh" ] || die "order191.log 不比 order191.sh 新 ⇒ 驱动改过没重跑（坑 499）"
[ "$OL" -nt "$G/order191.py" ] || die "order191.log 不比 order191.py 新 ⇒ 尺子改过没重跑（坑 499）"
[ "$OL" -nt "$G/order191.legacy188.py" ] || die "order191.log 不比冻结旧尺新 ⇒ 假绿自证腿可能没跑在重灌后（坑 499）"
# 假绿自证腿的锚自洽（工单 §5c：旧尺/新尺同值 ⇒ 那条腿恒红；此处双向都要有牙）
LEG=$(sha12_of "$G/order191.legacy188.py"); NEW=$(sha12_of "$G/order191.py")
[ "$LEG" = "$(head_sha12 tools/refactor-gate/gate/order191.py)" ] \
  || die "台架冻结旧尺（$LEG）≠ HEAD 的 order191.py ⇒ 冻结件被回填过（AGENTS：旧锚不要回填）"
[ "$LEG" != "$NEW" ] || die "冻结旧尺与新尺同值（$NEW）⇒ 假绿自证腿静默恒红（坑 638）"
# 修复点 3（F3）：牙串账全现取
TE=$O/order191.teeth.txt
TEHIST=$REC/order191.teeth.188.txt
[ -s "$TE" ] || die "缺顺序牙串清单 $TE（票 24 F6：清单在盘、由执行件机器抽取）"
[ -s "$TEHIST" ] || die "缺批 188 固化锚 $TEHIST ⇒「旧串逐字不许改」没有对照侧（坑 536）"
OLDN=$(grep -c . "$TEHIST")            # 现取（不写死 5；当前实测 5）
ont=$(grep -c . "$TE")
APPEND_N=$((ont - OLDN))
[ "$APPEND_N" = "$APPEND_N_EXP" ] || die "牙串 $ont 条 − 冻结锚 $OLDN 条 = $APPEND_N ≠ $APPEND_N_EXP（工单 §5c 三点名串）"
head -n "$OLDN" "$TE" > "$O/order191.teeth.head.tmp"
cmp -s "$O/order191.teeth.head.tmp" "$TEHIST" \
  || die "前 $OLDN 条与 $TEHIST 不逐字一致 ⇒ 旧牙串文案被改（硬约束：既有串不许动）"
for m in "只存在于块注释" "只存在于行尾注释" "早开早关"; do
  tail -n "$APPEND_N" "$TE" | grep -qxF "$m" || die "追加段缺点名串「$m」（工单 §5c）"
done
TE_SHA12=$(sha12_of "$TE")
[ "$TE_SHA12" != "$(sha12_of "$TEHIST")" ] || die "追加后 teeth sha 未换 ⇒ 追加没生效"
[ "$TE_SHA12" = "$TEETH_NEW_SHA" ] || die "牙串 sha12=$TE_SHA12 ≠ 批 189 锚 $TEETH_NEW_SHA（AGENTS 批 189 条目）⇒ 台账与盘不同源"
obad=0
while IFS= read -r probe; do
  [ -n "$probe" ] || continue
  grep -qaF "$probe" "$O"/order191.*.out 2>/dev/null || { say "  FATAL 各臂读数缺串「$probe」"; obad=1; }
done < "$TE"
[ "$obad" = 0 ] || die "顺序牙串未在盘上逐字命中 ⇒ 该臂实际输出与验收记录不符"
# 修复点 4（close191.sh:217）：叙述行随实测插值
say "  ORDER191 ${ON} 臂全过（臂账自洽且==台架驱动实测 ${NDRV}）、GUARD sha 与收盘现树一致、旧尺冻结自证（blob==HEAD）、牙串 ${ont} 条（冻结锚现取 ${OLDN} + 追加 ${APPEND_N}）sha12=$TE_SHA12 逐字命中"

# ---- 2c) 记录件 ↔ 本批日志双侧回查（修复点 5/6：close191.sh:229/238）----
SRCSET="nc191.log nc190.log nc188.log order191.log teeth190a.log step191.log step192.log g0.log close192.log"
REQ=(
  "$oline|order191.log"
  "ORDER191: OK|order191.log"
  "搬回锁内|order191.log"
  "臂数 6 通过 6 失败 0|nc191.log nc190.log"
  "lockdial 0->1|nc191.log"
  "lockdial_total=0->1|nc190.log"
  "lock=730/730|nc191.log"
  "tunnel.lock=25/25|nc191.log"
  "须重定基线|nc190.log"
  "round3 rc=0 exc=0 pass=$WANT_FULL fail=0|g0.log step192.log"
  "$TUN_POST|order191.log step192.log"
  "$TE_SHA12|order191.log close192.log"
  "$SHA190|step192.log close192.log"
)
if [ ! -s "$RECDOC" ]; then
  say "FATAL 缺批 189 记录件 $RECDOC（坑 536）⇒ 文档没写就先别收盘。命名法 TOPIC-<脚本号>-<议题号>，"
  say "      本件必须逐字引用以下串（出处 = 本批日志）："
  for pair in "${REQ[@]}"; do say "        「${pair%%|*}」（${pair##*|}）"; done
  for k in 1 2 3; do
    rl=$(grep -E "^round$k rc=0 exc=0 pass=$WANT_FULL fail=0 [0-9]{2}:[0-9]{2}:[0-9]{2}$" "$O/g0.log" | tail -1)
    [ -n "$rl" ] && say "        「$rl」（g0.log 实印整行，含时间戳）"
  done
  say "      且不得留 TBD-192 占位。若另起文件名，用 RECDOC=<路径> 环境变量指给本腿。"
  die "记录件缺失 ⇒ 前置不齐不记绿（坑 499）"
fi
nf=0
for pair in "${REQ[@]}"; do
  probe=${pair%%|*}; srcs=${pair##*|}; nf=$((nf + 1))
  for g in $srcs; do
    case " $SRCSET " in *" $g "*) ;; *) die "固化串「$probe」的出处 $g 不在本批白名单 SRCSET 里 ⇒ 拿跨批件作证（坑 645）";; esac
  done
  grep -qF "$probe" "$RECDOC" || die "记录件缺固化串「$probe」⇒ 文档与执行件分叉（坑 611）"
  hit=0
  for g in $srcs; do
    for f in $O/$g; do
      [ -f "$f" ] && grep -qaF "$probe" "$f" && { hit=1; break 2; }
    done
  done
  [ "$hit" = 1 ] || die "固化串「$probe」记录件里有、本批日志 [$srcs] 里没有 ⇒ 文档写的是记忆值（坑 641/645）"
done
# 全量三轮实印（含时间戳，无法预写）必须被记录件逐字引用（坑 645 观测面）
for k in 1 2 3; do
  rl=$(grep -E "^round$k rc=0 exc=0 pass=$WANT_FULL fail=0 [0-9]{2}:[0-9]{2}:[0-9]{2}$" "$O/g0.log" | tail -1)
  [ -n "$rl" ] || die "g0.log 取不到 round$k 实印整行（pass=$WANT_FULL 且带时间戳）（坑 646）"
  grep -qF "$rl" "$RECDOC" || die "记录件未逐字引用 g0.log 实印行「$rl」⇒ §全量还是预期值不是观测（坑 645）"
done
ntbd=$(grep -cF 'TBD-192' "$RECDOC")
[ "$ntbd" = 0 ] || die "记录件仍留 TBD-192 占位 $ntbd 处 ⇒ 现采读数没填完就收盘（坑 489）"
# 批 188 旧锚冻结处直查（F2：不进固化对，避免拿跨批日志凑绿）
grep -q "^$OLDANCHOR_TUNNEL" "$PREV" \
  || die "tree191.manifest 里 tunnel.cj 行不再是旧锚 $OLDANCHOR_TUNNEL ⇒ 冻结锚被回填（AGENTS 明令禁止）"
grep -qF "$OLDANCHOR_TUNNEL" "$REC/SNAP-191-174.md" \
  || die "SNAP-191-174.md 丢了旧锚 $OLDANCHOR_TUNNEL ⇒ 批 188 收盘记录被改写，归因链断了"
say "  记录件与 $nf 条固化串双向回查通过（记录件有 + 本批日志逐字命中）；三轮实印含时间戳同源；旧锚 $OLDANCHOR_TUNNEL 冻结在 tree191+SNAP 两处未被回填；TBD-192 占位 0"

# ---- 3) 基线方向性（批 189：head 之外的键一律零漂，含 lines；F5）----
say "== 3) 基线方向性 =="
[ -s "$O/baseline.json.pre191" ] || die "缺 $O/baseline.json.pre191（坑 536）⇒ 批 188 重定的出处断了"
python3 - "$O/baseline.json" "$REC/baseline.json" "$O/facts.close192.json" "$K" "$WANT_KEYS" "$OLDANCHOR_TUNNEL" 2>&1 <<'PY' | tee -a "$LOG"
import json, subprocess, sys
b, rec_b, fa = (json.load(open(p, encoding="utf-8")) for p in sys.argv[1:4])
repo, want, oldanch = sys.argv[4], int(sys.argv[5]), sys.argv[6]
assert len(b) == want, f"键数 {len(b)} ≠ {want} ⇒ 基线 50 键是设计（坑 636），加/删哨兵键须先立批号"
assert list(b) == list(rec_b), "键序与入库件不同 ⇒ 按上一批键序重排再入库（坑 636）"
hand = [k for k in b if k in fa and k != "head" and b[k] != fa[k]]
assert not hand, f"基线有 {len(hand)} 个非 head 键与收盘现采不同值 ⇒ 是手改不是重采：{hand}"
head = subprocess.run(["git", "-C", repo, "rev-parse", "--short=7", "HEAD"], capture_output=True, text=True).stdout.strip()
anc = subprocess.run(["git", "-C", repo, "merge-base", "--is-ancestor", str(b["head"]), "HEAD"], capture_output=True).returncode
assert anc == 0 or str(b["head"]) == head, f"基线 head={b['head']} 不是 HEAD {head} 的祖先 ⇒ 尺子采自另一棵树（坑 631）"
exempt = {"head"}
core = {"lock_total", "lock_files_data", "lock_by_module", "lock_top_files", "mutex_total",
        "hot_locks", "ipc_total", "ipc_sites", "ipc_by_file", "ipc_pattern",
        "ctl_side", "boundary_violations", "xsync_call_total", "eq_ops", "packages",
        "files", "pkg_edges", "pkg_edge_list", "module_edges",
        "lockdial_total", "lockdial_sites", "lockdial_map", "lockdial_by_file", "lockdial_pattern"}
missing = [k for k in core if k not in b]
assert not missing, f"钉死清单里的键不在基线里（尺子没这条账，判据空转）：{missing}"
# 与批 188 重采后的 pre191 比：本批没重定基线时，除 head（批 188 重定所致）外键值必须已并入现尺
old = json.load(open(sys.argv[1].replace("baseline.json", "baseline.json.pre191"), encoding="utf-8"))
b188 = [k for k in b if k in core and old[k] != b[k]]
print(f"  基线 50 键：head={b['head']}（HEAD={head}，祖先校验过）；本批越界键 {sorted(set(k for k in b if k in fa and b[k] != fa[k]) - exempt)} / {len(core)} 个钉死键与现采同值")
print(f"  批 188 重定留下的 pre191 差异键（仅存档说明，判据在上一行）：{sorted(b188)}")
print("  ⇒ 核对 0 键越界 / %d 个钉死键零动 / lines 等值 / head 只作回显不并账（是否随批重定 = CHANGES-192 TODO-M1）" % len(core))
PY
[ "${PIPESTATUS[0]}" = 0 ] || die "基线方向性不符"
# 判定行数字现取（close191.sh:321-323 同款整行锚定，坑 648）
PND=$(grep -oE '核对 0 键越界 / [0-9]+ 个钉死键' "$LOG" | tail -1 | sed -E 's/^核对 0 键越界 \/ ([0-9]+) 个钉死键$/\1/')
[ -n "$PND" ] || die "从 §3 实印提不出钉死键条数 ⇒ 判定行数字会是手抄（坑 646）"
[ "$(printf '%s\n' "$PND" | wc -l)" = 1 ] || die "钉死键条数抽成多行 [$PND]（坑 648）"
tail -c 1 "$O/baseline.json" | od -c | head -1 | grep -q '\\n' || die "baseline.json 末尾无换行 ⇒ 写法变了（坑 636）"
python3 - "$O/baseline.json" <<'PY' | tee -a "$LOG"
import json, sys
raw = open(sys.argv[1], encoding="utf-8").read()
d = json.loads(raw)
assert raw == json.dumps(d, indent=2, ensure_ascii=True) + "\n", "写法不是 indent=2+ensure_ascii=True+末尾换行（坑 636）"
print("  baseline 写法自证：round-trip 逐字节相同")
PY
[ "${PIPESTATUS[0]}" = 0 ] || die "基线写法自证不过"
cmp -s "$REC/baseline.json" "$O/baseline.json" \
  || die "records/baseline.json 与 $O/baseline.json 不逐字节相同 ⇒ 台架基线没入库（下批拿旧尺量新树，坑 636）"
say "  基线入库自证：records == out 逐字节（$WANT_KEYS 键）"

# ---- 4) 面锚点（三张旧面零动 + 计数算式 + 旧口径三树 0 + 发布点账）----
say "== 4) 面锚点与形状账 =="
for pair in "$FACE185:$WANT185:$SHA185" "$FACE189:$WANT189:$SHA189" "$FACE190:$WANT190:$SHA190"; do
  fp=${pair%%:*}; rest=${pair#*:}; want=${rest%%:*}; sh=${rest##*:}
  s=$(sha12_of "$fp")
  [ "$s" = "$sh" ] || die "旧面 $(basename "$fp") sha=$s ≠ $sh（条数账 $want 在下面分组核）⇒ 本批主张「未动面一字不换」破了"
done
got=$(grep -c 'check("realnest185\.' "$FACE185"); [ "$got" = "$WANT185" ] || die "185A 判据数 $got ≠ $WANT185"
got=$(grep -c 'check("189 ' "$FACE189"); [ "$got" = "$WANT189" ] || die "189A 判据数 $got ≠ $WANT189"
got=$(grep -c 'check("190 ' "$FACE190"); [ "$got" = "$WANT190" ] || die "190A 判据数 $got ≠ $WANT190"
sum=0
for grp in "marshal:17" "rawconfig:2" "premis:7" "provider:11" "chain:3"; do
  g=${grp%%:*}; want=${grp##*:}; got=$(grep -c "check(\"realnest185\.$g\." "$FACE185")
  [ "$got" = "$want" ] || die "185A 组 $g 条数 $got ≠ $want"; sum=$((sum + got))
done
[ "$sum" = "$WANT185" ] || die "185A 分组求和 $sum ≠ $WANT185"
sum=0
for grp in "probe:3" "inside:3" "rematch:4" "reload:3" "rescan:2" "metadata:4" "fail:4" "miss:3"; do
  g=${grp%%:*}; want=${grp##*:}; got=$(grep -c "check(\"189 $g" "$FACE189")
  [ "$got" = "$want" ] || die "189A 组 $g 条数 $got ≠ $want"; sum=$((sum + got))
done
[ "$sum" = "$WANT189" ] || die "189A 分组求和 $sum ≠ $WANT189"
sum=0
for grp in 'empty snapshot:3' \
           'proxies parity|providers parity|listeners parity|rules parity|rule-providers parity|subrules parity:12' \
           'mode parity|dispatcher parity|sniffing parity:4' \
           'publish returns|stale snapshot|fresh snapshot|rules copy|locked getter:5' \
           'snapshot read|lock probe|snapshot parity|window arm:7' 'match :4'; do
  g=${grp%:*}; want=${grp##*:}; got=$(grep -cE "check\(\"190 ($g)[^\"]*\"" "$FACE190")
  [ "$got" = "$want" ] || die "190A 组 [$g] 条数 $got ≠ $want"; sum=$((sum + got))
done
[ "$sum" = "$WANT190" ] || die "190A 六组合计 $sum ≠ $WANT190"
for probe in "190 proxies parity lookup" "190 listeners parity count" "190 rules parity payload" \
             "190 mode parity back to rule" "190 dispatcher parity" "190 sniffing parity" \
             "190 snapshot read free while scan holds lock" "190 lock probe blocked while scan holds lock" \
             "190 providers parity lookup" "190 listeners parity lookup" "190 rule-providers parity lookup" \
             "190 match leaves snapshot generation intact" \
             "190 lock probe alive when idle" "190 lock probe thread started inside window"; do
  grep -qF "$probe" "$FACE190" || die "190A 缺点名判据「$probe」⇒ teeth190a 对应臂没落点"
done
# verify 两件计数算式（F4；三口径 + 差值=注释行，算式在盘上逐口径现取）
rs_lh=$(grep -cE '^[[:space:]]*check\(' "$S/t_ruleset175.cj"); rs_oc=$(grep -o 'check(' "$S/t_ruleset175.cj" | wc -l)
{ [ "$rs_lh" = "$WANT_RSCHK" ] && [ "$rs_oc" = "$WANT_RSCHK" ]; } \
  || die "t_ruleset175 算式 行首$rs_lh/出现$rs_oc ≠ $WANT_RSCHK/$WANT_RSCHK（该件三口径同值）"
mu_lh=$(grep -cE '^[[:space:]]*check\(' "$S/t_mutex180.cj"); mu_oc=$(grep -o 'check(' "$S/t_mutex180.cj" | wc -l)
mu_cm=$(grep -E '^[[:space:]]*//' "$S/t_mutex180.cj" | grep -o 'check(' | wc -l)
mu_ln=$(grep -nE '^[[:space:]]*//' "$S/t_mutex180.cj" | grep 'check(' | cut -d: -f1 | paste -sd/ -)
{ [ "$mu_lh" = "$WANT_MUCHK" ] && [ "$mu_oc" = "$((WANT_MUCHK + 1))" ] && [ "$mu_cm" = $((mu_oc - mu_lh)) ]; } \
  || die "t_mutex180 算式不闭合：行首$mu_lh(须$WANT_MUCHK) 出现$mu_oc(须$((WANT_MUCHK + 1))) 注释行内$mu_cm ≠ 差值$((mu_oc - mu_lh))"
# 发布点账（AGENTS 批 189 条目：行级 6 / 字面 6 / 出现 8，出现含定义与注释各一）
pub_lh=$(grep -cE '^[[:space:]]*publishSnapshot\(snap\)' "$K/$SRC174")
pub_oc=$(grep -o 'publishSnapshot' "$K/$SRC174" | wc -l)
{ [ "$pub_lh" = "$WANT_NPUB" ] && [ "$pub_oc" = "$((WANT_NPUB + 2))" ]; } \
  || die "发布点账漂了：行级 $pub_lh(须$WANT_NPUB) / publishSnapshot 出现 $pub_oc(须$((WANT_NPUB + 2))：定义+注释各一)"
# 旧口径残留（方向④）：三处代码树 0；文档留痕只回显不进判定（b189bak/close192-notes.md §2 明令）
res3=0
for tree in "$K/src" "$S" "$GG"; do
  c=$(grep -rc '坑待立\|Cangjie Mutex 不可重入\|NEVER_FACE' "$tree" 2>/dev/null | awk -F: '{s+=$2} END{print s+0}')
  [ "$c" = 0 ] || { say "  !! $tree 旧口径残留 $c 处"; res3=$((res3 + c)); }
done
[ "$res3" = 0 ] || die "旧口径残留在三处代码树 ≠ 0（$res3）⇒ #177 勘误没扫干净"
docsp=$(grep -rn '坑待立\|Cangjie Mutex 不可重入\|NEVER_FACE' "$K/tools/refactor-gate/records" "$K/tools/refactor-gate/stage" /home/zen/MiaoMeng/tracking 2>/dev/null | wc -l)
say "  三面 sha 一字不换 + 条数/分组尺全中（40=17/2/7/11/3、26=八组、35=六组）+ 14 条点名在盘"
say "  计数算式固化：ruleset175 行首$rs_lh==出现$rs_oc==$WANT_RSCHK；mutex180 行首$mu_lh、出现$mu_oc、差值全落在注释行（行号 $mu_ln）；tunnel 发布点 行级$pub_lh/出现$pub_oc"
say "  旧口径残留：三处代码树 0（判定项）；文档留痕现取 $docsp 处（只回显，计数随工单增删漂移，不进判定行）"

# ---- 5) 树指纹：起点盘漂离实测 + 本批改动件全覆盖登记（F7）----
say "== 5) 树指纹（起点 $PREV 现取条数）=="
[ -s "$PREV" ] || die "缺起点清单 $PREV（坑 536）"
PREV_N=$(wc -l < "$PREV")
[ "$PREV_N" -gt 0 ] || die "起点清单 0 条（坑 536）"
python3 - "$PREV" "$MAN" "$K" "$BAK" "$TUN_PRE" "$WANT_FILES" <<'PY' | tee -a "$LOG"
import hashlib, os, subprocess, sys
prev_p, man_p, repo, bak, tun_pre, want_files = sys.argv[1:7]
def sha(p):
    return hashlib.sha256(open(p, "rb").read()).hexdigest()
prev = {}
for ln in open(prev_p, encoding="utf-8"):
    h, f = ln.split()
    prev[f] = h
# 改动集现取（AGENTS 新条）：git 三件 + verify 两件注释（bak/post.sha12 的 verify 件名即清单）
chS = subprocess.run(["git", "-C", repo, "diff", "--name-only", "HEAD", "--", "src"],
                     capture_output=True, text=True).stdout.split()
chg = [repo + "/" + p for p in chS]
import os
for nm in ("t_ruleset175.cj", "t_mutex180.cj"):
    chg.append(os.path.join(repo, "..", "verify", "src", nm))
chg = sorted(os.path.realpath(p) for p in chg)
drift = sorted(f for f, h in prev.items() if sha(f) != h)
print(f"  起点 {len(prev)} 条（现取），漂离 {len(drift)} 条：{[d.split('/')[-1] for d in drift]}")
print(f"DRIFT-N={len(drift)}")   # 机器行：判定行从这里整行锚定抽取（坑 648）
ondisk = [f for f in chg if f in prev]
assert set(drift) == set(ondisk), f"漂离集 {drift} ≠ 改动集∩起点盘 {ondisk} ⇒ 有没点名的件漂了或改动件没落盘（F7）"
tun = repo + "/" + "src/tunnel/tunnel.cj"
assert tun in prev, "起点盘里没有 tunnel.cj ⇒ 批 188 没登记本件，归因链断了"
# 归因用锚表（pre.sha12 的 tunnel.cj 行）现取，不写死
lines = [l.split() for l in open(bak + "/pre.sha12", encoding="utf-8") if "tunnel.cj" in l]
assert lines and prev[tun].startswith(lines[0][0]), \
    f"起点盘 tunnel.cj 的 sha({prev[tun][:12]}) ≠ 改前锚 {lines[0][0] if lines else '取不到'} ⇒ 本批起点不是批 188 收盘那一版"
assert sha(tun) != prev[tun], "现件与起点同 sha ⇒ 批 189 的注释勘误没落到盘上"
added = [f for f in chg if f not in prev]
print(f"  未登记改动件 {len(added)} 条（本批补登记）：{[a.split('/')[-1] for a in added]}")
# 4 = executor/provider/t_ruleset175/t_mutex180（期望常量，出处 b189bak/close192-notes.md §4 + AGENTS 新条）
assert len(added) == 4, f"待登记件 {len(added)} ≠ 4（executor/provider/t_ruleset175/t_mutex180）⇒ 改动集清单变了，先对工单"
rows = sorted([(sha(p), p) for p in prev] + [(sha(p), p) for p in added], key=lambda r: r[1])
# 排序口径与 records/tree191.manifest 同形：按「路径」升序（现核 24 条即此序），不是按 sha；
# 断言同时兼作「无重复路径」闸（重复 ⇒ 相邻两条相等 ⇒ 严格升序破）。
bad = [f"{rows[i][1]}|{rows[i + 1][1]}" for i in range(len(rows) - 1) if not rows[i][1] < rows[i + 1][1]]
assert not bad, (f"新盘路径非严格升序（重复或排序键取错）：{bad[:3]} "
                 f"（prev={len(prev)} added={len(added)} rows={len(rows)}）")
with open(man_p, "w", encoding="utf-8") as f:
    for h, p in rows:
        f.write(f"{h}  {p}\n")
# 新盘必须覆盖全部改动件（假白名单牙）
newset = {p for _, p in rows}
for p in chg:
    assert p in newset, f"{p} 不在新盘 ⇒ 「起点未漂」对它是恒真断言"
main_p = None
for p in newset:
    if p.endswith("/verify/src/main.cj"):
        main_p = p
assert main_p and sha(main_p) == prev[main_p], "main.cj 批 189 不该动（面登记表）"
print(f"  ⇒ 新盘 {len(rows)} 条（{len(prev)} 沿用 + {len(added)} 登记），main.cj 与登记同值，改动件全覆盖")
PY
[ "${PIPESTATUS[0]}" = 0 ] || die "树指纹不符（漂离不可归因或改动集没被新盘覆盖）"
NEW_N=$(wc -l < "$MAN")
ADDN=$((NEW_N - PREV_N))
ND=$(sed -nE 's/^DRIFT-N=([0-9]+)$/\1/p' "$LOG" | tail -1)
case "${ND:-x}" in ''|*[!0-9]*) die "从 §5 实印提不出漂离数（DRIFT-N 机器行缺失）⇒ 判定行不许手抄（坑 646/648）";; esac
[ "$(grep -cE '^DRIFT-N=[0-9]+$' "$LOG")" = 1 ] || die "DRIFT-N 机器行出现多于一条 ⇒ 本腿日志被复跑污染，先确认 $LOG 是本轮的"
[ "$(awk '{print $2}' "$MAN" | sort | uniq -d | wc -l)" = 0 ] || die "manifest 有重复路径"
if [ -e "$REC/tree192.manifest" ]; then
  cmp -s "$MAN" "$REC/tree192.manifest" \
    || die "$REC/tree192.manifest 已存在且内容不同 ⇒ 两次收盘读数冲突，先把旧的改名归档再重跑（坑 528）"
  say "  归档幂等回放：$REC/tree192.manifest 与现采逐字节相同（F7 对 close191 无条件 die 的有意偏离）"
else
  cp -p "$MAN" "$REC/tree192.manifest" || die "清单归档失败"
  cmp -s "$MAN" "$REC/tree192.manifest" || die "归档件与 $MAN 不同（cp 半程失败）"
  ADDN=$((NEW_N - PREV_N))
  say "  新盘 $NEW_N 条已归档 records/tree192.manifest（起点 $PREV_N 条现取 + 补登 $ADDN 件）"
fi

# ---- 6) 全量 + 冒烟 + 反证读数自洽 ----
say "== 6) 全量/冒烟/反证读数 =="
[ -s "$O/g0.log" ] || die "缺 $O/g0.log 或零字节（坑 536）"
[ "$O/g0.log" -nt "$O/g0.log.pre192" ] || die "g0.log 不比 g0.log.pre192（批 188 留痕）新 ⇒ 判的是上一批遗留读数（坑 499）"
ng=$(grep -cE "^round[0-9]+ rc=0 exc=0 pass=$WANT_FULL fail=0" "$O/g0.log")
[ "$ng" = 3 ] || die "g0.log 合格轮=$ng（须 3 轮 pass=$WANT_FULL fail=0）"
np=$(grep -oE "^round[0-9]+ rc=0 exc=0 pass=[0-9]+ fail=0" "$O/g0.log" | awk '{split($4,a,"=");print a[2]}' | sort -u | wc -l)
[ "$np" = 1 ] || die "三轮 pass 读数不唯一（$np 种）⇒ 跑测期间树被动过（坑 648 的读侧）"
ns=$(grep -cE "^  smoke[0-9]+ pass=$WANT190 fail=0 RESULT: PASS" "$O/step192.log")
[ "$ns" = 3 ] || die "step192.log 单面冒烟合格轮=$ns（须 3 轮 pass=$WANT190 fail=0）"
[ -s "$O/step192.legsall.txt" ] || die "缺 step192.legsall.txt（坑 536）"
grep -q 'VERDICT: GREEN' "$O/step192.legsall.txt" || die "legs=all 不是 GREEN：$(tail -2 "$O/step192.legsall.txt")"
TL=$O/teeth190a.log
[ -s "$TL" ] || die "缺 $TL（坑 536）"
narm=$(grep -cE '^A[1-9][0-9]*: OK（有牙且红集合受控）' "$TL")
nred=$(ls "$O"/teeth190a.A*.red 2>/dev/null | wc -l)
nokf=$(ls "$O"/teeth190a.A*.ok 2>/dev/null | wc -l)
{ [ "$narm" -gt 0 ] && [ "$narm" = "$nred" ] && [ "$nred" = "$nokf" ]; } \
  || die "teeth190a 账目不齐：日志 OK 行=$narm、红集合文件=$nred、合格标记=$nokf（三口径现取须互等）"
read -r sT sF < <(sed -n 's/^TEETH190A: 起点 sha tunnel=\([0-9a-f]\{12\}\) face190=\([0-9a-f]\{12\}\)$/\1 \2/p' "$TL" | head -1)
[ -n "$sT" ] && [ -n "$sF" ] || die "teeth190a 起点行形状不对（坑 536/646）"
[ "$sT" = "$TUN_PRE" ] || die "反证起点 sha（$sT）≠ 批 189 改前锚（$TUN_PRE）⇒ 八臂证的不是批 188 收盘那棵树，归因链断"
[ "$sF" = "$(sha12_of "$FACE190")" ] || die "反证起点面 sha（$sF）≠ 现盘 190A ⇒ 面侧注入残留进收盘态"
grep -qE '^\[RESTORE\] sha tunnel=' "$TL" || die "缺还原行 ⇒ 反证没还原自证"
say "  全量三轮 pass=$WANT_FULL fail=0 唯一 + 冒烟三轮 pass=$WANT190 + legs=all GREEN + 反证 $narm 臂三口径互等且起点==改前锚"

# ---- 7) 工件起点自证（重建归 art192；F6 现取 art191.log）----
say "== 7) 工件起点 =="
[ -s "$ART/SHA256SUMS" ] || die "缺 $ART/SHA256SUMS（坑 536）"
[ -s "$O/art191.log" ] || die "缺 $O/art191.log ⇒ 批 188 出货 sha 没有原件可引（坑 587），本腿不凭记忆写死"
OLD_CORE=$(sed -nE 's/^  harbor-core-linux-x86_64 sha256 ([0-9a-f]{64})$/\1/p' "$O/art191.log" | tail -1)
OLD_CLI=$(sed -nE 's/^  miaomeng-cli-linux-x86_64 sha256 ([0-9a-f]{64})$/\1/p' "$O/art191.log" | tail -1)
for pair in "OLD_CORE:$OLD_CORE" "OLD_CLI:$OLD_CLI"; do
  v=${pair#*:}
  [ ${#v} = 64 ] || die "从 art191.log 抽不出 ${pair%%:*}（64hex 校验失败 [$v]）⇒ 抽取式与实印不同源（坑 646）"
done
[ "$(grep -cE '^  (harbor-core|miaomeng-cli)-linux-x86_64 sha256 [0-9a-f]{64}$' "$O/art191.log")" = 2 ] \
  || die "art191.log 的 sha 行不是恰两条 ⇒ 判定区被改过或日志截半（坑 648）"
for pair in "harbor-core-linux-x86_64:$OLD_CORE" "miaomeng-cli-linux-x86_64:$OLD_CLI"; do
  f=${pair%%:*}; want=${pair##*:}
  got=$(awk -v F="$f" '$2==F{print $1}' "$ART/SHA256SUMS")
  real=$(sha256sum "$ART/$f" | cut -d' ' -f1)
  [ "$got" = "$want" ] || die "$f 在 SHA256SUMS 里是 ${got:0:12}… ≠ 批 188 出货 ${want:0:12}…（工件起点被人动过，对照侧不可信）"
  [ "$real" = "$got" ] || die "$f 盘上实算与 SUMS 记录不符"
  say "  工件起点仍是批 188 值：$f ${got:0:16}…（本批只改注释 ⇒ 漂/不漂两向由 art192 §4 实测记录，见 CHANGES-192 TODO-M2 与坑 649 顺序耦合）"
done

# ---- 8) 台架 ↔ 仓内逐字节一致（件数实测 + 与 step192 清单同源自证）----
say "== 8) 台架 ↔ 仓内对拍 =="
SELF=${BASH_SOURCE[0]}
SIB=$(dirname "$SELF")/step192.sh
[ -s "$SIB" ] || die "取不到与 $SELF 同目录的 step192.sh ⇒ CMP 清单同源性没法对拍（本腿拒绝继续）"
# 下面 CMP-BEGIN/END 之间的块与 step192.sh 的同名块必须逐字节一致（本腿 §8 机器对拍，改动只许两文件同一笔）。
# CMP-BEGIN
CMP=( gate.py judge.py lex_strip.py test_lex_strip.py facts_guard.py teeth163.py teeth164.py teeth165.py
      nc188.py nc188.sh nc189.py nc189.sh step189.sh close189.sh teeth189a.sh
      nc190.py nc190.sh step190.sh close190.sh teeth190a.sh
      nc191.py nc191.sh step191.sh close191.sh order191.py order191.sh order191.legacy188.py
      step192.sh close192.sh art192.sh )
# CMP-END
python3 - "$SELF" "$SIB" <<'PY' || die "step192/close192 的 CMP 清单块不同源（坑 542 的镜像：改一侧忘改另一侧）"
import re, sys
def block(p):
    t = open(p, encoding="utf-8").read()
    m = re.search(r"# CMP-BEGIN.*?# CMP-END", t, re.S)
    assert m, f"{p} 没有 CMP 标记块 ⇒ 同源性断言空转"
    return m.group(0)
a, b = block(sys.argv[1]), block(sys.argv[2])
assert a == b, "两件的 CMP 块不一致（含顺序/换行都算）⇒ 对拍清单分叉"
print("  CMP 块与 step192 逐字节同源（两文件同一笔才许改）")
PY
[ "${PIPESTATUS[0]}" = 0 ] || die "CMP 块同源不过"
NLIST=${#CMP[@]}
dup=$(printf '%s\n' "${CMP[@]}" | sort | uniq -d | tr '\n' ' ')
[ -z "${dup// }" ] || die "CMP 清单有重复件 [$dup]（step191 就登重过 teeth190a.sh）"
fail8=0; n8=0
for f in "${CMP[@]}"; do
  newp=0
  case "$f" in step192.sh|close192.sh|art192.sh) newp=1;; esac
  [ -s "$G/$f" ] || { say "  FATAL 缺台架件 $G/$f（坑 536）"; fail8=1; continue; }
  if [ "$newp" = 1 ]; then
    # 批 189 新产物「待登记」：仓内侧在收盘 commit 才出现，本腿改对拍「台架 == 交付定稿 $DEL」；
    # 仓内侧若已登记则升级三方一致。红形：bench 跑的和定稿不同（静默改动）。
    [ -s "$DEL/$f" ] || { say "  FATAL 缺交付定稿 $DEL/$f（DEL 环境变量可覆盖）"; fail8=1; continue; }
    cmp -s "$G/$f" "$DEL/$f" || { say "  FATAL $f 台架副本 ≠ 交付定稿 ⇒ 跑的不是定稿"; fail8=1; }
    if [ -s "$GG/$f" ]; then
      cmp -s "$G/$f" "$GG/$f" || { say "  FATAL $f 已登记入仓但与台架不一致（坑 542）"; fail8=1; }
    fi
  else
    [ -s "$GG/$f" ] || { say "  FATAL 缺仓内件 $GG/$f（坑 536）"; fail8=1; continue; }
    cmp -s "$G/$f" "$GG/$f" || { say "  FATAL $f 台架与仓内不一致（坑 542）"; fail8=1; }
  fi
  n8=$((n8 + 1))
done
[ "$fail8" = 0 ] || die "台架↔仓内对拍不过"
[ "$n8" = "$NLIST" ] || die "对拍计数 $n8 ≠ 清单实测长度 $NLIST"
say "  台架↔仓内 $n8 件 cmp 全一致（长度实测，勿写死，坑 648①）"

# ---- 9) 链件文本自证（坑 619/621；清单随批 189 更新）----
say "== 9) 链件反引号哨兵 =="
BT=$(printf '\140')
bad9=
for p in teeth190a.sh nc191.sh order191.sh step192.sh close192.sh art192.sh; do
  [ -f "$G/$p" ] || continue
  hits=$(grep -nP "\"[^\"]*$BT" "$G/$p" | grep -vE '^[0-9]+:[[:space:]]*#' | head -3)
  [ -z "$hits" ] || bad9="$bad9
$(printf '  %s 第 %s 行：双引号串内有反引号' "$p" "$(printf '%s' "$hits" | cut -d: -f1 | paste -sd/ -)" | cut -c1-120)"
done
[ -z "$bad9" ] || die "链件双引号串内出现反引号（坑 619/621）：$bad9"
say "  坑 619 哨兵：链件双引号串内零反引号"

chown zen:zen "$MAN" "$O/facts.close192.json" "$O/step192.log" "$O/order191.teeth.head.tmp" 2>/dev/null
DONE=1
JLINE="CLOSE192: OK 改动集恰为批 189 六件（sha 全换 / 行数零动 / 注释-only 五件 strip 等式复验 / 锁账 $WANT_LOCK 与站点账 $WANT_LD 与件数 $WANT_FILES 与 lines 四账零动）+ NC 三腿臂账自洽 + ORDER191 ${ON} 臂自洽且==驱动实测 ${NDRV}、牙串 ${ont} 条（冻结现取 ${OLDN} + 追加 ${APPEND_N}）sha12=$TE_SHA12 + 记录件 $nf 条固化串双侧命中 + 三轮实印同源 + 基线越界 0 且 $PND 钉死键零动（head 只回显）+ 185A/189A/190A 三 sha 一字不换 + mutex180 算式 行首$mu_lh/出现$mu_oc/差值落注释行 + ruleset175 三口径 $rs_oc + 发布点 行级$pub_lh/出现$pub_oc + 树指纹 $PREV_N 条起点漂离实测 $ND 条、改动件全覆盖（新盘 $NEW_N 条 = +$ADDN 登记）+ 全量三轮 $WANT_FULL 唯一 + 冒烟 $WANT190 + 反证 $narm 臂三口径互等 + 工件起点批 188 值未漂 + $n8 件对拍一致 + 无反引号 $(date +%T)"
# 判定行必须恰一行（坑 648）
[ "$(printf '%s' "$JLINE" | wc -l)" = 0 ] || die "判定行含换行 ⇒ 抽取没整行锚定（坑 648），此行不得作收盘锚"
say "$JLINE"
say done
exit 0
