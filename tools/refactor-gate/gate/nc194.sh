#!/bin/bash
# NC194 —— 批 191 主线 #71-B（序列化注解 Tag 归位）的**尺子有牙腿**。
# 本批不动 src/verify（越界处置要业主裁决，见 stage/BOUND-194.md §5），所以本腿交付的不是"改了什么"，
# 而是**六条可复核判定**——工单里每一个数字都必须由这里现取，且每条绿都自带反证：
#
#   A_cross    三把尺同源：副本树 facts 现采的 G1/R2 == scen71.py 的 S1 行 == mv71.py 的 Tag 行。
#              三件互不相干的实现（cjpm 可见的真树图 / 虚拟改判建模 / 现扫引入者）同值，才允许把
#              "Tag 归位 = 越界 -2 条 / -45 行、R2 +2 对 / +3 边"写进工单判定行。
#   A_mapteeth 那一行 map 只决定 **R2 红落在哪个模块**：无行 ⇒ mutsumi-base、有行 ⇒ mutsumi-contract，
#              两侧红量守恒（±2 对/±3 边）；而 G1 越界四读恒等 ⇒ map 不是 G1 的减账开关。
#              另证 unmapped 这把尺被 modules.map 的两层兜底（:68 `mihomo.common` + 末尾 `mihomo`）
#              遮成恒绿：撤两层才现形（本批现取 33 件）⇒ 「新包归属须显式登记」不能靠 unmapped==0 守（新认坑 663）。
#   A_resid    处置件不幂等 ⇒ 在**已搬过**的树上重跑必须 FATAL（红因『已存在』），且拒绝重跑
#              不得留副作用（副本树 sha 链指纹前后逐字相同，坑 528）。
#   A_blank    零件锚 ⇒ 把 OLD_BARE 换成不存在的限定名后对主仓 --dry，必须 FATAL『现扫零件引』
#              （否则包名一换，该尺扫 0 件仍记绿，坑 638/653）。
#   A_probe    行为对拍：三版探针工程**从零重建**，base(旧包) ≡ cand(新包) 三腿逐字节相同，
#              decoy(异包同名注解) 必须不同 ⇒ 对拍不是恒真。首版探针类字段漏写 public 时
#              base≡cand≡`{}` 就是一条零信息假对拍，靠这条臂当场抓住（坑 489）。
#   A_move     越界尺对"搬家"必须有感：主仓 edges71 记 Tag[…] 站点、副本 edges71 的越界行数必须
#              不同于主仓；两树读数若相同 ⇒ edges71 没跟上包名变化（假绿，坑 653 同族）。
#
# 落点纪律（坑 656）：产物全由 $G 派生 ⇒ 沙箱跑必须同行前缀赋值 G=/tmp/…，本件开跑先印并断言 $O。
# 本件**只读主仓**：对主仓只跑 gate.py / edges71.py / move_tag194.py --dry，绝不下笔。
#   正式：bash tools/refactor-gate/gate/nc194.sh
#   沙箱：G=/tmp/nc194 NC194_EXPECT=/tmp bash tools/refactor-gate/gate/nc194.sh
set -u
G=${G:-/home/zen/cjtmp/gate}
GT=${GT:-/home/zen/MiaoMeng/miaomeng/tools/refactor-gate/gate}
REPO=${REPO:-/home/zen/MiaoMeng/miaomeng}
COPY=${COPY:-/home/zen/cjtmp/tagmove194/miaomeng}
PROBE=${PROBE:-/home/zen/cjtmp/stage/tagprobe194}
RD=${RD:-/home/zen/cjtmp/work194b}
O=$G/out
W=$G/work194n
LOG=$O/nc194.log
EXPECT=${NC194_EXPECT:-/home/zen/cjtmp}
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
run(){ runuser -u zen -- bash -c "$ENV; $1"; }
TAGROW='^mutsumi-contract	mihomo.common.tag$'

# ---- 守卫先于任何副作用（坑 179/529/656）：此刻 $LOG 还不存在，FATAL 只能裸 echo ----
[ "$(id -u)" = 0 ] || { echo "FATAL [NC194] 必须以 root 启动（内部 runuser 到 zen 调 cjpm），uid=$(id -u)"; exit 1; }
case "$O" in
  "$EXPECT"/*) : ;;
  *) echo "FATAL [NC194] 落点越界（坑 656）O=$O 不在前缀 $EXPECT 内"; exit 1 ;;
esac
for a in gate.py bound.py edges71.py scen71.py mv71.py move_tag194.py modules.map; do
  [ -f "$GT/$a" ] || { echo "FATAL [NC194] 缺尺子件 $GT/$a"; exit 1; }
done
for a in "$REPO/src" "$COPY/src" "$PROBE/base" "$RD/facts.194.json" "$RD/scen71.json" "$RD/mv71.json" "$RD/edges71.json"; do
  [ -e "$a" ] || { echo "FATAL [NC194] 缺地基 $a"; exit 1; }
done
[ -d "$(dirname "$COPY")/verify/src" ] || { echo "FATAL [NC194] 副本旁缺 verify/src（gate.py 的 S1 覆盖键要读它）"; exit 1; }
grep -q '^mutsumi-contract	mihomo.common.callback$' "$GT/modules.map" \
  || { echo "FATAL [NC194] modules.map 的 contract 组锚不见 ⇒ 插入点找不到（制表符口径）"; exit 1; }
if grep -qE "$TAGROW" "$GT/modules.map"; then
  echo "NC194: SKIP 仓内 modules.map 已含 mihomo.common.tag（Tag 已入树）⇒ 本腿的『改前/改后』对照作废，须按 BOUND-194 §6 换成入树版锚"
  exit 0
fi
exec 9>/tmp/nc194.lock
flock -n 9 || { echo "FATAL [NC194] 已有另一条 nc194 持锁 ⇒ 坑 435"; exit 1; }
mkdir -p "$O" "$W"
chown zen:zen "$W"
: > "$LOG"
rm -rf "${W:?}"/*
say(){ printf '[NC194] %s\n' "$*" | tee -a "$LOG"; }
die(){ say "FATAL $*"; exit 1; }
say "落点 O=$O W=$W 主仓=$REPO 副本=$COPY 尺=$GT"

mkmap(){   # $1=目录 $2=with|without：造两份带/不带新包归属行的 gate 目录（仓内件一字不动）
  local d=$1 mode=$2
  mkdir -p "$d" && cp -a "$GT/." "$d/" || die "拷 gate 目录失败 $d"
  [ "$mode" = with ] || return 0
  python3 - "$d/modules.map" <<'P'
import io,sys
p=sys.argv[1]; ls=io.open(p,encoding='utf-8').read().splitlines(True)
idx=[i for i,l in enumerate(ls) if l.split('\t')[0]=='mutsumi-contract']
if not idx: sys.exit("无 contract 行")
out=ls[:]; out.insert(idx[-1]+1,'mutsumi-contract\tmihomo.common.tag\n')
io.open(p,'w',encoding='utf-8').write(''.join(out))
P
  [ $? = 0 ] || die "插 map 行失败"
  [ "$(grep -cE "$TAGROW" "$d/modules.map")" = 1 ] || die "map 插入没落上（命中数≠1）"
}

# ---------------- A_cross：副本现采 == scen71 S1 == mv71 Tag ----------------
A_cross(){
  mkmap "$W/gm.tag" with
  mkmap "$W/gm.no" without
  ( cd "$W/gm.tag" && python3 gate.py --root "$COPY" > "$W/facts.copy.json" 2>"$W/facts.copy.err" ) \
    || die "副本采 facts 失败：$(tail -c 200 "$W/facts.copy.err" | tr '\n' ' ')"
  NF=$(grep -cE '^' "$W/facts.copy.json")
  [ "$NF" -gt 50 ] || die "副本 facts 件只有 $NF 行 ⇒ 采集没出东西"
  python3 - "$W/facts.copy.json" "$RD/facts.194.json" "$RD/scen71.json" "$RD/mv71.json" > "$W/A_cross.out" 2>&1 <<'P'
import json,sys
fc,fb,sc,mv=[json.load(open(p)) for p in sys.argv[1:5]]
viol_c=len(fc['boundary_violations']); lines_c=fc['schema_import_sites_from_data']
rc=fc['module_edges']['mortis-ctl->mutsumi-contract']
rb=fb['module_edges']['mortis-ctl->mutsumi-contract']
pairs_c, wt_c = len(rc['pairs']), rc['pkg_edges']
dp, dw = pairs_c-len(rb['pairs']), wt_c-rb['pkg_edges']
s1=next(s for s in sc['scen'] if s['name'].startswith('S1 '))
tag=next(s for s in mv['syms'] if s['written']=='mihomo.common.json.Tag')
if not (viol_c < len(fb['boundary_violations']) and lines_c < fb['schema_import_sites_from_data']):
    sys.exit("FATAL：副本越界未降（%d 条/%d 行 vs 现账 %d 条/%d 行）⇒ 处置没生效"
             % (viol_c, lines_c, len(fb['boundary_violations']), fb['schema_import_sites_from_data']))
if (viol_c, lines_c) != (s1['viol'], s1['viol_lines']):
    sys.exit("FATAL：越界 副本现采 %d 条/%d 行 ≠ scen71 S1 %d 条/%d 行" % (viol_c,lines_c,s1['viol'],s1['viol_lines']))
if (dp, dw) != (s1['ctl_new_pairs'], s1['ctl_weight_delta']):
    sys.exit("FATAL：R2 副本 (+%d对/%+d边) ≠ scen71 S1 (+%d对/%+d边)" % (dp,dw,s1['ctl_new_pairs'],s1['ctl_weight_delta']))
if (tag['r2_new_pairs'], tag['r2_weight']) != (s1['ctl_new_pairs'], s1['ctl_weight_delta']):
    sys.exit("FATAL：mv71 的 Tag 行 (+%d对/+%d边) ≠ scen71 S1 (+%d/+%d)"
             % (tag['r2_new_pairs'], tag['r2_weight'], s1['ctl_new_pairs'], s1['ctl_weight_delta']))
gap = fb['schema_import_sites_from_data'] - lines_c
if gap != tag['viol_lines']:
    sys.exit("FATAL：越界行降幅 %d ≠ mv71 的 Tag 单位越界行 %d ⇒ 归因对不上（坑 648①）" % (gap, tag['viol_lines']))
if tag['edges_gone'] != len(fb['boundary_violations']) - viol_c:
    sys.exit("FATAL：mv71 说 Tag 能消 %d 条边，实测消 %d 条" % (tag['edges_gone'], len(fb['boundary_violations'])-viol_c))
print("越界 %d→%d 条 / %d→%d 行（降幅恰等于 Tag 单位的 %d 行）；R2 contract 包对 %d→%d(+%d)、边权 %d→%d(%+d)；三把尺同值"
      % (len(fb['boundary_violations']), viol_c, fb['schema_import_sites_from_data'], lines_c, tag['viol_lines'],
         len(rb['pairs']), pairs_c, dp, rb['pkg_edges'], wt_c, dw))
P
  [ $? = 0 ] || die "A_cross：$(tail -c 260 "$W/A_cross.out" | tr '\n' ' ')"
  say "A_cross ⇒ $(tr '\n' ' ' < "$W/A_cross.out")"
}

# ---------------- A_mapteeth：那一行 map 只决定红落在哪个模块（G1 对它不敏感） ----------------
# 本臂的**形状**是首版跑出来的意外给的：原设计「map 少一行 ⇒ unmapped_packages 必须恰 1」当场红，
# 根因不是尺子写错，而是 modules.map 里有**两层兜底**——:68 `mutsumi-base	mihomo.common` 与
# 末尾 `mutsumi-core	mihomo`。于是任何 mihomo.* 新包**永远不会报未归属**：忘了写 map 行不会红，
# 只会被静默算进 mutsumi-base，兜底行一撤还会掉进 mutsumi-core（数据面核心，红线② 更该守的地方）。
# ⇒ 这条账从「有没有牙」改钉三件实测（新认坑 663）：
#   ① 有/无 tag 行 ⇒ tag 归属 base ↔ contract，且 R2 红落点**守恒**（base −2对/−3边 == contract +2对/+3边）；
#   ② 四读（含两种删兜底变体）的 G1 越界恒 28 条/48 行 ⇒ map 归属行不是 G1 的减账开关（工单 §8 据此写）；
#   ③ unmapped 这把尺本身有牙、只是被兜底行遮：删 :68 仍 unmapped=[]（落 core），
#      连终极兜底一起删才炸出 ≥20 件集体未归属 ⇒ 「新包归属必须显式登记」这条**不能**靠 unmapped==0 守。
A_mapteeth(){
  local M=$GT/modules.map
  ( cd "$W/gm.no" && python3 gate.py --root "$COPY" > "$W/facts.nomap.json" 2>"$W/facts.nomap.err" ) \
    || die "不带 tag 行的 map 采 facts 失败：$(tail -c 200 "$W/facts.nomap.err" | tr '\n' ' ')"
  local v
  for v in catch2 catch3; do
    rm -rf "$W/gm.$v"; mkdir -p "$W/gm.$v"; cp -a "$GT/." "$W/gm.$v/" || die "拷 gate 目录失败 $v"
  done
  grep -vP '^mutsumi-base\tmihomo\.common$' "$M" > "$W/gm.catch2/modules.map" \
    || die "删 :68 兜底行失败"
  grep -vP '^(mutsumi-base\tmihomo\.common|mutsumi-core\tmihomo)$' "$M" > "$W/gm.catch3/modules.map" \
    || die "删终极兜底行失败"
  [ "$(grep -cP '^mutsumi-base\tmihomo\.common$' "$W/gm.catch2/modules.map")" = 0 ] || die ":68 没删掉（catch2）"
  [ "$(grep -cP '^mutsumi-core\tmihomo$' "$W/gm.catch3/modules.map")" = 0 ] || die "终极兜底没删掉（catch3）"
  for v in catch2 catch3; do
    ( cd "$W/gm.$v" && python3 gate.py --root "$COPY" > "$W/facts.$v.json" 2>"$W/facts.$v.err" ) \
      || die "$v 采 facts 失败：$(tail -c 200 "$W/facts.$v.err" | tr '\n' ' ')"
  done
  python3 - "$W/facts.nomap.json" "$W/facts.copy.json" "$W/facts.catch2.json" "$W/facts.catch3.json" > "$W/A_mapteeth.out" 2>&1 <<'P'
import json,sys
nm,cp,c2,c3=[json.load(open(p)) for p in sys.argv[1:5]]
def own(f): return dict(f['pkg_module']).get('mihomo.common.tag')
def ctl(f,m):
    r=f['module_edges'].get('mortis-ctl->%s'%m,{})
    return len(r.get('pairs',[])), r.get('pkg_edges',0)
def tagpairs(f,m):
    return sorted(p for p in f['module_edges'].get('mortis-ctl->%s'%m,{}).get('pairs',[]) if 'common.tag' in p)
WANT=['mihomo.config->mihomo.common.tag','mihomo.hub.route->mihomo.common.tag']
if own(nm)!='mutsumi-base':
    sys.exit("FATAL：无 tag 行时归属=%s，期望 mutsumi-base ⇒ :68 兜底行的行为与本臂前提不符（先核实 map 再谈判据）" % own(nm))
if own(cp)!='mutsumi-contract':
    sys.exit("FATAL：有 tag 行时归属=%s ⇒ map 行没生效（插入点或制表符口径漂了）" % own(cp))
b0,w0=ctl(nm,'mutsumi-base'); b1,w1=ctl(cp,'mutsumi-base')
c0,x0=ctl(nm,'mutsumi-contract'); c1,x1=ctl(cp,'mutsumi-contract')
if (b0-b1,w0-w1)!=(c1-c0,x1-x0) or (c1-c0,x1-x0)!=(2,3):
    sys.exit("FATAL：红落点转移不守恒 base(%d→%d对/%d→%d边) vs contract(%d→%d对/%d→%d边) ⇒ 同一份依赖被多算或漏算"
             % (b0,b1,w0,w1,c0,c1,x0,x1))
if tagpairs(nm,'mutsumi-base')!=WANT or tagpairs(cp,'mutsumi-contract')!=WANT or tagpairs(cp,'mutsumi-base'):
    sys.exit("FATAL：含 tag 的 ctl 包对不是那两条（base侧 %s / contract侧 %s）⇒ 归因换了别处"
             % (tagpairs(nm,'mutsumi-base'), tagpairs(cp,'mutsumi-contract')))
gv=[(len(f['boundary_violations']), f['schema_import_sites_from_data']) for f in (nm,cp,c2,c3)]
if len(set(gv))!=1:
    sys.exit("FATAL：四读越界不等 %s ⇒ G1 对 map 归属行敏感，工单 §8 的 baseline 口径要重写" % (gv,))
if own(c2)!='mutsumi-core' or c2['unmapped_packages']:
    sys.exit("FATAL：删 :68 后归属=%s unmapped=%s ⇒ 终极兜底 `mutsumi-core mihomo` 不在位，坑 663 的账要改口径"
             % (own(c2), c2['unmapped_packages']))
u3=c3['unmapped_packages']
if 'mihomo.common.tag' not in u3:
    sys.exit("FATAL：撤两层兜底后 tag 仍不报未归属（unmapped 前 3=%s）⇒ unmapped 这把尺真没牙（坑 489）" % (u3[:3],))
if len(u3)<20:
    sys.exit("FATAL：撤终极兜底只炸出 %d 件未归属（期望 ≥20）⇒ 遮罩范围与实测不符，别把这条当小账" % len(u3))
print("OK 无行⇒base(%d对/%d边)、有行⇒contract(%d对/%d边)：红落点守恒 ±%d对/±%d边、含 tag 的包对两读均是那两条；"
      "四读越界恒 %d 条/%d 行 ⇒ map 行只换 R2 落点不动 G1；删 :68 仍 unmapped=[]（落 %s），"
      "连终极兜底一起删才炸出 %d 件未归属 ⇒ unmapped 被兜底行遮死（坑 663）"
      % (b0,w0,c1,x1,c1-c0,x1-x0,gv[0][0],gv[0][1],own(c2),len(u3)))
P
  [ $? = 0 ] || die "A_mapteeth：$(tail -c 320 "$W/A_mapteeth.out" | tr '\n' ' ')"
  say "A_mapteeth ⇒ $(tr '\n' ' ' < "$W/A_mapteeth.out")"
}

# ---------------- A_resid：处置件不幂等且拒绝重跑零副作用 ----------------
A_resid(){
  local pre post rc
  pre=$(find "$COPY/src" -name '*.cj' -print0 | sort -z | xargs -0 sha256sum | sha256sum | cut -c1-12)
  python3 "$GT/move_tag194.py" "$COPY" > "$W/resid.out" 2>&1
  rc=$?
  post=$(find "$COPY/src" -name '*.cj' -print0 | sort -z | xargs -0 sha256sum | sha256sum | cut -c1-12)
  [ "$rc" != 0 ] || die "在已搬过的副本上重跑竟 rc=0 ⇒ 处置件会二次下笔（坑 528）"
  grep -q '已存在' "$W/resid.out" || die "重跑 rc=$rc 但红因不是『新包已存在』：$(tr '\n' ' ' < "$W/resid.out" | cut -c1-200)"
  [ "$pre" = "$post" ] || die "拒绝重跑仍留副作用：副本树指纹 $pre → $post（尺=逐件 sha256 串起来再 sha256 取前 12）"
  say "A_resid ⇒ 重跑 FATAL（rc=$rc，红因『已存在』），副本树指纹前后逐字相同 = $pre"
}

# ---------------- A_blank：零件锚必须响亮死掉 ----------------
A_blank(){
  sed 's|import mihomo\.common\.json\.Tag|import mihomo.common.nosuch194.Tag|' \
      "$GT/move_tag194.py" > "$W/move_blank.py" || die "打补丁失败"
  cmp -s "$W/move_blank.py" "$GT/move_tag194.py" && die "补丁没落点（两文件全等，坑 638）"
  python3 "$W/move_blank.py" "$REPO" --dry > "$W/blank.out" 2>&1
  local rc=$?
  [ "$rc" != 0 ] || die "把锚换成不存在的限定名后仍 rc=0 ⇒ 该尺对『扫不到落点』没牙（坑 638）"
  grep -q '零件引' "$W/blank.out" || die "rc=$rc 但红因不是『现扫零件引』：$(tr '\n' ' ' < "$W/blank.out" | cut -c1-200)"
  grep -q '落点 repo_root=' "$W/blank.out" || die "干跑第一动作没印落点（坑 656 新规矩）"
  say "A_blank ⇒ 锚失效时响亮 FATAL（rc=$rc，红因『零件引』），且首动作印了落点"
}

# ---------------- A_probe：三版探针从零重建 + 面板对拍 ----------------
A_probe(){
  local d
  for d in base cand decoy; do
    mkdir -p "$W/probe/$d"
    cp -p "$PROBE/$d/cjpm.toml" "$W/probe/$d/" || die "拷 $d 的 cjpm.toml 失败"
    cp -a "$PROBE/$d/src" "$W/probe/$d/" || die "拷 $d 的 src 失败"
  done
  chown -R zen:zen "$W/probe"
  for d in base cand decoy; do
    # runuser 不改工作目录但 cjpm 认 cwd ⇒ cd 必须进 runuser 的那串里（外层 cd 对子 shell 不保证）
    run "cd $W/probe/$d && cjpm build > $W/probe/$d/build.log 2>&1" \
      || die "$d 从零重建失败：$(tail -c 240 "$W/probe/$d/build.log" | tr '\n' ' ')"
    grep -qi 'success' "$W/probe/$d/build.log" || die "$d 的 build.log 里没有 success 串"
    [ -x "$W/probe/$d/target/release/bin/main" ] || die "$d 的产物二进制不在（路径口径漂了）"
  done
  for d in base cand decoy; do
    run "$W/probe/$d/target/release/bin/main > $W/probe/$d.out 2>&1" || die "$d 运行失败"
  done
  local l1
  l1=$(wc -l < "$W/probe/base.out")
  [ "$l1" = 3 ] || die "base 输出 $l1 行（期望三腿各一行 ⇒ 探针腿数漂了，对拍不作数）"
  cmp -s "$W/probe/base.out" "$W/probe/cand.out" || die "base 与 cand 输出不等 ⇒ Tag 归位改了行为（这才是本批要抓的红）"
  cmp -s "$W/probe/base.out" "$W/probe/decoy.out" && die "decoy（异包同名注解）与 base 逐字相同 ⇒ 对拍恒真、零信息（坑 489）"
  grep -q '^M1={} *$' "$W/probe/base.out" && die "base 的 M1 是空对象 ⇒ 探针字段没暴露（首版假对拍的形状）"
  say "A_probe ⇒ 三版从零重建全 success；base≡cand 逐字节（$l1 腿）；decoy 不同且 M1 非空 ⇒ 尺有牙"
}

# ---------------- A_move：越界尺对搬家必须有感 ----------------
A_move(){
  ( cd "$W/gm.tag" && python3 bound.py "$W/facts.copy.json" > "$W/bound.copy.log" 2>&1 ) \
    || die "副本 bound.py 失败：$(tail -c 200 "$W/bound.copy.log" | tr '\n' ' ')"
  ( cd "$GT" && python3 edges71.py "$W/facts.copy.json" "$W/gm.tag/bound.json" \
        --root "$COPY" --json "$W/edges71.copy.json" > "$W/edges71.copy.log" 2>&1 ) \
    || die "副本 edges71 自校失败（现扫 import 行 ≠ bound 或某边零站点）：$(tail -c 240 "$W/edges71.copy.log" | tr '\n' ' ')"
  grep -q '已写' "$W/edges71.copy.log" || die "副本 edges71 没走到出盘那步"
  python3 - "$RD/edges71.json" "$W/edges71.copy.json" > "$W/A_move.out" 2>&1 <<'P'
import json,sys
a,b=[json.load(open(p)) for p in sys.argv[1:3]]
t_site=sum(v for k,v in a['sym_by_target'].items() if k.endswith('|Tag[…]'))
if t_site==0: sys.exit("FATAL：主仓 edges71 里没有 Tag[…] 站点键 ⇒ 取证尺的形漂了（坑 653）")
if a['import_lines']!=93: sys.exit("FATAL：主仓 edges71 的 import 行合计 %d ≠ 93 ⇒ 归档盘与现账不同源（坑 652）" % a['import_lines'])
if b['import_lines']==a['import_lines']:
    sys.exit("FATAL：副本越界行数与主仓相同（%d）⇒ edges71 对 Tag 搬家没反应" % b['import_lines'])
if b['viol_total']>=a['viol_total']:
    sys.exit("FATAL：副本越界条数 %d 未降（主仓 %d）" % (b['viol_total'], a['viol_total']))
left=[k for k in b['sym_by_target'] if k.startswith('mihomo.common.json|') and 'Tag' in k]
if left: sys.exit("FATAL：副本越界表里仍有旧包 Tag 站点 %s ⇒ 搬运没在盘上留下痕迹" % left[:2])
print("OK 主仓 %d 条/%d 行（Tag 站点 %d 处）→ 副本 %d 条/%d 行（Tag 已离表）；两把尺现扫自校均通过"
      % (a['viol_total'], a['import_lines'], t_site, b['viol_total'], b['import_lines']))
P
  [ $? = 0 ] || die "A_move：$(tail -c 260 "$W/A_move.out" | tr '\n' ' ')"
  say "A_move ⇒ $(tr '\n' ' ' < "$W/A_move.out")"
}

ARMS="A_cross A_mapteeth A_resid A_blank A_probe A_move"
WANT_ARMS=6
N=0
DONE=""
for a in $ARMS; do
  N=$((N + 1))
  "$a" || die "臂 $a 失败（红因见上一条；本腿要求六臂全绿，每条绿都必须带反证）"
  DONE="$DONE $a"
done
[ "$N" = "$WANT_ARMS" ] || die "臂数实测 $N ≠ 臂表声明 $WANT_ARMS ⇒ 臂表与判据漂移"

# ---- 判定行：先冻结常量串，再打印前反抽自证（坑 662）----
NUMS=$(python3 - "$W/facts.copy.json" "$RD/facts.194.json" <<'P'
import json,sys
fc,fb=[json.load(open(p)) for p in sys.argv[1:3]]
rc=fc['module_edges']['mortis-ctl->mutsumi-contract']; rb=fb['module_edges']['mortis-ctl->mutsumi-contract']
print(len(fb['boundary_violations']), len(fc['boundary_violations']),
      fb['schema_import_sites_from_data'], fc['schema_import_sites_from_data'],
      len(rc['pairs'])-len(rb['pairs']), rc['pkg_edges']-rb['pkg_edges'], sep=' ')
P
) || die "判定行的数现取失败"
set -- $NUMS
[ "$#" = 6 ] || die "判定行现取不是 6 个值：$NUMS"
V0=$1; V1=$2; L0=$3; L1=$4; DP=$5; DW=$6
JLINE="NC194: OK 臂数 $N（$DONE）｜三把尺同值：越界 $V0→$V1 条 / $L0→$L1 行、R2 contract +$DP 对/+$DW 边｜探针 base≡cand 且 decoy 不同"
M=$(printf '%s\n' "$JLINE" | sed -n 's/^NC194: OK 臂数 \([0-9]*\)（.*｜三把尺同值：越界 \([0-9]*\)→\([0-9]*\) 条 \/ \([0-9]*\)→\([0-9]*\) 行、R2 contract +\([0-9]*\) 对\/+\([0-9]*\) 边｜探针 base≡cand 且 decoy 不同$/\1 \2 \3 \4 \5 \6 \7/p')
[ -n "$M" ] || die "判定行整行锚定失败（形状漂 ⇒ 下游 grep 会静默失配，坑 648②）：$JLINE"
set -- $M
[ "$1" = "$N" ] && [ "$2" = "$V0" ] && [ "$3" = "$V1" ] && [ "$4" = "$L0" ] && [ "$5" = "$L1" ] \
  && [ "$6" = "$DP" ] && [ "$7" = "$DW" ] || die "判定行反抽值与现取值不等：抽 $M / 现 $NUMS（坑 662）"
[ "$V1" -lt "$V0" ] || die "判定行自己说越界没降（$V0→$V1）却记 OK ⇒ 假话（坑 662）"
[ $((V0 - V1)) = 2 ] || die "本批 Tag 归位应消 2 条越界边，现取 $V0-$V1=$((V0 - V1)) ⇒ 与工单口径不符，须改工单不改锚"
say "$JLINE"
# 落盘验的锚**必须带 say 的前缀**：本件的 say() 会给每行加 "[NC194] "，所以判定行在盘上是
# 「[NC194] NC194: OK …」——首版按 ^NC194: OK 锚定时，六臂全绿却死在这最后一闸（批 190 的
# teeth193 同款，坑 653/646：先核对实印再钉串，别照工单原文写锚）。
grep -q '^\[NC194\] NC194: OK ' "$LOG" || die "判定行没落盘（坑 179③）LOG=$LOG 实印首行=$(head -1 "$LOG")"
exit 0
