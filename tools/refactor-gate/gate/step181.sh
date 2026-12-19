#!/bin/bash
# 批 178 入树后的验证链：#123 最后一条接缝边（边 3：transport.smux → adapter.inbound）。
# 改法 3c：`addition/socket/packet/parseSocksAddr` 自 `adapter/inbound` 下沉 `transport/socks5`
# （与 smux 同属 mutsumi-proto），原位置只留"别名 + 单行转调壳"⇒ 25 个 import 者零改动。
#
# 命名按「面号 + 内容」（坑 530）：本批是批 178，面号取 181（181A），链日志叫 step181*.log。
# NC181 腿已由 nc181.sh 自己跑完，本腿只认它的 OK 读数、不重跑（重跑等于再拉一次注入态，坑 435 同族）。
# 顺序「便宜先、贵后」：等待门 → 树形态自证（含主证 grep）→ 起点件刻录 → 构建 → 冒烟×3 →
# 割复算自证（本批主证，且必须咬"方向合法"）→ 静态门禁 → 归档 → 全量三轮。
#
# 纪律：坑 435 不与 NC/套跑并发（开头等）；坑 468/475 构建与跑测一律 zen；坑 469 只认 cjpm build success 恰 1；
#      坑 489 割复算光看条数不够；坑 499 前置不齐不许记绿；坑 528 归档按实测数命名；
#      坑 537 冒烟 pass 读数须恰等绿路径判据数（8）；坑 541 逐件验 zen 可写；
#      坑 549 起点件与现值件必须同 map（这里取 HEAD=批 177 收盘态，割 1）；
#      坑 559 运行期结论须在仓内留可复跑探针件（stage/probe180）；
#      坑 562 **本批是真消边还是假消边，判据在源码 grep 与链接面，不在 mas_cut.json 的数字**：
#           别名只消 import 边不消符号依赖 ⇒ 必须逐件点名别名/转调壳，并给 `nm -C` 反差读数。
set -u
G=/home/zen/cjtmp/gate
O=$G/out
REPO=/home/zen/MiaoMeng/miaomeng
K=$REPO/src
S=/home/zen/MiaoMeng/verify/src
REC=$REPO/tools/refactor-gate/records
MAP=$REPO/tools/refactor-gate/gate/modules.map
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
WANT181=${WANT181:-8}             # 181A 绿路径判据数（A181-1..8，无兜底站点）
WANT_FULL=${WANT_FULL:-15509}     # 15501（批 177 收盘实测档，见 g0.15501.log）+ 181A 面 8
WANT_CUT=${WANT_CUT:-0}           # 四条接缝边（1/2/3/4）做完后，模块图最小割应为 0
run(){ runuser -u zen -- bash -c "$ENV; $1"; }

[ "$(id -u)" = 0 ] || { echo "FATAL 本腿自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1; }
run "true" >/dev/null 2>&1 || { echo "FATAL runuser -u zen 通道不通（坑 529）"; exit 1; }
exec 9>/tmp/step181.lock
flock -n 9 || { echo "FATAL 已有另一条 step181 持锁 ⇒ 坑 435 不许并发"; exit 1; }

# 坑 563 口径：等待门先剔自身（`step[0-9]+` 现在罩得住本腿，靠"匹配式写得巧"避自己在编号进位那天会翻车），
# 并每 4 轮出声一次 —— "在等"和"卡住"必须能从日志里区分。
busy(){ pgrep -f "$1" | grep -vx "$$" | grep -q .; }
echo "== 0) 等待 NC / 套跑 / 性能腿退出（坑 435/563；busy() 已排除本腿自身）=="
nw=0
while busy 'run_gate\.sh g0$' || busy 'nc1[0-9][0-9]\.sh$' || busy 'step[0-9]+[a-z]*\.sh$'; do
  sleep 15; nw=$((nw + 1))
  [ $((nw % 4)) -eq 0 ] && echo "  仍在等 $((nw * 15))s：占用者 pid=$(pgrep -f 'run_gate\.sh g0$|nc1[0-9][0-9]\.sh$|step[0-9]+[a-z]*\.sh$' | grep -vx "$$" | tr '\n' ' ')"
done
echo "  前序已退出 $(date +%T)（等了 $((nw * 15))s）"

miss=""
# ---- 主证（坑 562）：smux 侧不得再有任何 adapter.inbound 引用 ----
left=$(grep -rn 'adapter\.inbound\|inbound\.' "$K/transport/smux/" 2>/dev/null | tr '\n' ' ')
[ -z "$left" ] || miss="$miss smux 仍引 adapter.inbound：$left"
# ---- 下沉四件在树、包名正确 ----
for f in addition socket packet metadata; do
  [ -f "$K/transport/socks5/$f.cj" ] || miss="$miss transport/socks5/$f.cj 未入树"
  grep -q '^package mihomo\.transport\.socks5$' "$K/transport/socks5/$f.cj" 2>/dev/null || miss="$miss socks5/$f.cj 包名不对"
done
grep -q 'public func parseSocksAddr(target: Addr)' "$K/transport/socks5/metadata.cj" 2>/dev/null \
  || miss="$miss parseSocksAddr 未下沉到本包形状（Addr 不该带包前缀）"
# ---- 原位置只留别名 + 转调壳（壳清单在 5) 里点名）----
grep -q 'public type Addition = socks5\.Addition' "$K/adapter/inbound/addition.cj" 2>/dev/null \
  || miss="$miss addition.cj 别名不在位（108 处限定名的唯一支点）"
grep -q 'return socks5\.NewSocket(' "$K/adapter/inbound/socket.cj" 2>/dev/null || miss="$miss socket.cj 转调壳缺失"
grep -q 'return socks5\.NewPacket(' "$K/adapter/inbound/packet.cj" 2>/dev/null || miss="$miss packet.cj 转调壳缺失"
[ "$(grep -c 'func parseSocksAddr\|func trimFQDN' "$K/adapter/inbound/util.cj")" = 0 ] \
  || miss="$miss util.cj 仍自带 parseSocksAddr/trimFQDN 定义（两处定义=两份现值）"
grep -q 'socks5\.parseSocksAddr(' "$K/adapter/inbound/http.cj" 2>/dev/null || miss="$miss http.cj 未改引下沉件"
# smux 与 socks5 必须同模块（最长点分前缀：两者都落 `mihomo.transport`），否则割降是尺子效应
grep -qP '^mutsumi-proto\tmihomo\.transport$' "$MAP" || miss="$miss modules.map 里 mihomo.transport 不归 mutsumi-proto ⇒ 方向不合法"
# ---- #133 探针件须在仓（坑 559：别名可行但会假消边这条结论的可复跑证据）----
[ -f "$REPO/tools/refactor-gate/stage/probe180/run.sh" ] || miss="$miss stage/probe180/run.sh 未入仓（坑 559）"
# ---- 面与登记 ----
[ -f "$S/t_alias181.cj" ] || miss="$miss t_alias181.cj 未入树"
[ "$(grep -c 'tAlias181()' "$S/main.cj")" = 2 ] || miss="$miss main.cj 181A 登记不成套（须 2：VERIFY_ONLY 分支 + 全量面表）"
# ---- NC181 必须已出 OK（不重跑，但也不许凭空记绿，坑 499）----
grep -q '^NC181: OK' "$O/nc181.log" 2>/dev/null || miss="$miss nc181.log 无 NC181: OK 读数"
# ---- 坑 541：割复算要写 records，重采件要覆盖 ⇒ 逐件验 zen 可写 ----
for f in "$REC/facts.full.json" "$REC/mas_cut.json" "$REC/recut3.json" "$REC/bound.json"; do
  run "test -w $f" || miss="$miss $f zen 侧不可写（坑 541）"
done
if [ -n "$miss" ]; then
  echo "STEP181 ABORT：前置未就绪 ⇒$miss"
  echo "  未执行任何判据，不得记绿（坑 499）"
  exit 1
fi
echo "  树形态（含主证 grep）与 NC 读数自证通过"

echo "== 1) 起点件自 HEAD 刻录（坑 549：割 1→0 的两端必须同 map、同尺子）=="
# HEAD 是批 177 收盘提交（ddc8113），其 records 里的 facts.full.json / mas_cut.json 就是"改前现场"：
# 割 1、map 与现在逐字相同。取 git 版本而非现场版本 ⇒ 本腿可复跑，不受上一次 NC 注入态污染。
# ⚠ 起点件的 stamp 一律不可信：facts 是**采集时刻**的快照，批 177 在 e927c46 上采、随 ddc8113 提交，
#   且采集发生在代码改完之后、commit 之前 ⇒ 文件里 head 比提交号落后一个提交、dirty 恒为 True。
#   首跑拿 stamp 断言（startswith ddc8113 / not dirty）连 ABORT 两次，见 out/step181.abort1.log。
#   起点可不可信只能按**内容**判：从 HEAD 抽出 src 另算一份图，与起点件逐包比归属、比边数。
git -C "$REPO" show HEAD:tools/refactor-gate/records/facts.full.json > "$O/facts.cut1base.json" \
  || { echo "STEP181 ABORT：取不到 HEAD 的 facts.full.json ⇒ 起点断了"; exit 1; }
git -C "$REPO" show HEAD:tools/refactor-gate/records/mas_cut.json > "$O/cut1base.mas_cut.json" \
  || { echo "STEP181 ABORT：取不到 HEAD 的 mas_cut.json ⇒ 起点断了"; exit 1; }
cp -p "$O/facts.cut1base.json" "$REC/facts.cut1base.json"
cp -p "$O/cut1base.mas_cut.json" "$REC/cut1base.mas_cut.json"
chown zen:zen "$REC/facts.cut1base.json" "$REC/cut1base.mas_cut.json"
TREE=$O/head181.tree
rm -rf "$TREE"; mkdir -p "$TREE"
git -C "$REPO" archive HEAD src | tar -x -C "$TREE" \
  || { echo "STEP181 ABORT：抽不出 HEAD 的 src ⇒ 没法验起点"; exit 1; }
python3 "$REPO/tools/refactor-gate/gate/gate.py" --root "$TREE" > "$O/facts.headtree.json" 2> "$O/facts.headtree.err" \
  || { echo "STEP181 ABORT：HEAD 树重算 facts 失败（$(tail -1 "$O/facts.headtree.err")）"; exit 1; }
python3 - "$REC/facts.cut1base.json" "$O/facts.headtree.json" "$REC/cut1base.mas_cut.json" <<'PY' || { echo "STEP181 ABORT：起点件读数不对"; exit 1; }
import json, sys
base = json.load(open(sys.argv[1])); head = json.load(open(sys.argv[2]))
c = json.load(open(sys.argv[3]))
cut = [(x["from"], x["to"]) for x in c["cut"]]
mb, mh = base["pkg_module"], head["pkg_module"]
diff = [p for p in set(mb) | set(mh) if mb.get(p) != mh.get(p)]
print("  起点件 stamp：head=%s dirty=%s files=%d pkgs=%d edges=%d 割=%d %s" % (
    base["head"], base["dirty"], base["files"], base["packages"], base["pkg_edges"], len(c["cut"]), cut))
print("  HEAD 树重算：files=%d pkgs=%d edges=%d 归属差异 %d 条" % (
    head["files"], head["packages"], head["pkg_edges"], len(diff)))
assert not diff, "起点件与 HEAD 树的包归属不同源 ⇒ 尺子不同，%s" % diff[:6]
assert base["pkg_edges"] == head["pkg_edges"], \
    "起点件包边 %d ≠ HEAD 树实测 %d ⇒ 起点件不是改前那棵树" % (base["pkg_edges"], head["pkg_edges"])
assert len(c["cut"]) == 1 and cut == [("mutsumi-proto", "mutsumi-inbound")], \
    "起点割应为 1 条且正是边 3（proto→inbound），实得 %s" % cut
print("  ⇒ 起点闭合：图与 HEAD 树逐包一致，割 1 条 = 本批要消的那条（stamp 落后一个提交属正常，见上注）")
PY
rm -rf "$TREE"

build(){   # build <工程目录> <日志名>
  local n
  n=$(run "cd $1 && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' > $O/$2; grep -c 'cjpm build success' $O/$2")
  [ "$n" = 1 ] || { echo "BUILD-FAIL（success 标记数=$n，须恰为 1，坑 469；全文 $O/$2）"
                    grep -E 'error|ERROR|Killed|No space' "$O/$2" | tail -6 | sed 's/^/    /'
                    return 1; }
  echo "  构建 OK（$1）"
}

smoke(){   # smoke <面号> <期望条数>
  local tag=$1 want=$2 out p f
  out=$(run "cd /home/zen/MiaoMeng/verify && VERIFY_ONLY=$tag timeout 900 ./target/release/bin/main" 2>&1)
  p=$(echo "$out" | grep -oP '^pass=\K[0-9]+' | tail -1)
  f=$(echo "$out" | grep -oP 'fail=\K[0-9]+' | tail -1)
  echo "  ${tag} pass=$p fail=$f"
  echo "$out" | grep '^FAIL' | head -20 | sed 's/^/    /'
  [ "$p" = "$want" ] && [ "$f" = 0 ] && echo "$out" | grep -q '^RESULT: PASS' \
    && { echo "  ⇒ 冒烟符合期望（$want 条）"; return 0; }
  echo "  ⇒ 不符（期望 pass=$want fail=0 且 RESULT: PASS，坑 537）"; return 1
}

echo "== 2) 构建（主工程 + verify；本批动的是 src 的包归属，两边都得过）=="
build "$REPO" step181-build-core.log || { echo "STEP181 ABORT 主工程构建不过"; exit 1; }
build /home/zen/MiaoMeng/verify step181-build-verify.log || { echo "STEP181 ABORT verify 构建不过"; exit 1; }

echo "== 3) 181A 冒烟 ×3 =="
for k in 1 2 3; do
  echo "  — 第 $k 趟"
  smoke 181A "$WANT181" || { echo "STEP181 ABORT 181A 第 $k 趟不达期望"; exit 1; }
done

echo "== 4) 别名 / 转调壳清单点名（坑 562 口径 ①：消掉的只是源码边，壳必须逐件见名）=="
grep -hoE 'socks5\.[A-Za-z]+' "$K"/adapter/inbound/*.cj | sort | uniq -c | sort -rn | sed 's/^/    /'
nalias=$(grep -c 'public type Addition = socks5.Addition' "$K/adapter/inbound/addition.cj")
nshell=$(grep -hc 'return socks5\.\|    socks5\.' "$K"/adapter/inbound/{addition,socket,packet}.cj | awk '{s+=$1} END{print s}')
echo "  别名 1 件、转调壳 $nshell 处（alias 断言=$nalias，须恰 1）"
[ "$nalias" = 1 ] || { echo "STEP181 ABORT：别名断言读数不对"; exit 1; }
# 符号面旁证（坑 562 口径 ③）：源码 0 条 import 边，链接面仍有 socks5 符号 ⇒ 两者反差就是"假消边"的指纹
nSym=$(nm -C /home/zen/MiaoMeng/verify/target/release/bin/main 2>/dev/null | grep -c 'mihomo\.transport\.socks5\.')
echo "  nm -C 旁证：面二进制里 mihomo.transport.socks5.* 符号 $nSym 处（源码边已为 0，符号依赖仍在）"
[ "${nSym:-0}" -gt 0 ] || echo "  WARN nm 读数为 0 ⇒ 旁证腿失效（多半是 nm 不可用或符号被裁），别把它当消边证据"

echo "== 5) 割复算自证（本批主证：最小割 $WANT_CUT 条 + 方向合法）=="
# 重采必须在 NC 还原之后；覆盖 facts.full.json 是设计如此（它就是现值件）
run "cd $REC && python3 ../gate/gate.py --root ../../.. > facts.full.json" \
  || { echo "  ⇒ facts 重采失败，割读数不可信（坑 499）"; exit 1; }
python3 -c "
import json;d=json.load(open('$REC/facts.full.json'))
print('  facts 现值 head=%s branch=%s dirty=%s files=%d pkgs=%d edges=%d'%(d['head'],d['branch'],d['dirty'],d['files'],d['packages'],d['pkg_edges']))"
# 坑 549：现值件必须与起点件同 map（包归属逐包一致），否则"1→0"分不清是代码效应还是尺子效应。
python3 - "$REC/facts.cut1base.json" "$REC/facts.full.json" <<'PY' || exit 1
import json,sys
a=json.load(open(sys.argv[1]));b=json.load(open(sys.argv[2]))
ma,mb=a['pkg_module'],b['pkg_module']
diff=[p for p in set(ma)|set(mb) if ma.get(p)!=mb.get(p)]
print('  同 map 校验：包 %d/%d，归属差异 %d 条；包级边 %d → %d（本批应恰消 1 条）'%(
    len(ma),len(mb),len(diff),a['pkg_edges'],b['pkg_edges']))
if diff: raise SystemExit('FATAL 起点件与现值件 map 不同源 ⇒ 割变化里混了尺子效应（坑 549）')
PY
run "cd $REC && python3 ../gate/mas.py" 2>&1 | tee "$O/mas178.log" | tail -6
run "cd $REC && python3 ../gate/recut3.py" 2>&1 | tee -a "$O/mas178.log" | tail -6
run "cd $REC && python3 ../gate/bound.py --against facts.cut1base.json" 2>&1 | tee -a "$O/mas178.log" | tail -8
cut_ok=$(python3 - "$REC/mas_cut.json" "$WANT_CUT" "$REC/cut1base.mas_cut.json" "$K/transport/smux/server.cj" <<'PY' || exit 1
import json,os,re,sys
d=json.load(open(sys.argv[1]));want=int(sys.argv[2])
cut=d['cut']
base=json.load(open(sys.argv[3]))
print('  最小割条数=%d（期望 %d；起点 %d 条，见 facts.cut1base.json 同 map 旧代码件）'%(
    len(cut),want,sum(c['n'] for c in base['cut'])))
for c in cut:
    print('    %s → %s  行数=%d  %s'%(c['from'],c['to'],c['n'],c['pairs']))
# 坑 489/562：条数之外还要咬住"起点那条边真的不在了"，且新落点的方向合法（同模块内 ⇒ 不产生新越界边）。
now_pairs=[list(p) for c in cut for p in c.get('pairs', [])]
gone=['mihomo.transport.smux','mihomo.adapter.inbound']
src=open(sys.argv[4],encoding='utf-8').read()
no_import=('mihomo.adapter.inbound' not in src) and (not re.search(r'\binbound\.',src))
ok = len(cut)==want and gone not in [list(p) for p in now_pairs] and no_import
print('  方向合法性：smux/server.cj 内 adapter.inbound 引用=%s（须 False）；起点边是否仍在模块图=%s'%
      (not no_import, gone in [list(p) for p in now_pairs]))
print('  ⇒ 割与期望%s（坑 562：条数降 + 引用清零 才算真消边）'%('相符' if ok else '不符'))
sys.exit(0 if ok else 1)
PY
)
cut_rc=$?
echo "$cut_ok"
[ "$cut_rc" = 0 ] || echo "  ⇒ 割复算不符：本批接缝未真正消边（不得记绿）"

echo "== 6) 静态门禁 facts + g1/g2/g3（口径：越界边只降不升，锁站点不得增加）=="
bash "$G/run_gate.sh" facts 181 2>&1 | tail -3
bash "$G/run_gate.sh" check g1,g2,g3 2>&1 | tail -14

echo "== 7) 归档上一批 g0 读数（按实测 pass 数命名，绝不覆盖，坑 528）=="
for f in g0.log g0_r1.log g0_r2.log g0_r3.log g0_build.log; do
  [ -f "$O/$f" ] || continue
  n=$(grep -oE 'pass=[0-9]+' "$O/$f" | tail -1 | cut -d= -f2)
  tgt="${O}/${f%.log}.${n:-nonum}.log"
  [ "$tgt" = "$O/$f" ] && continue
  if [ -e "$tgt" ]; then echo "  SKIP $f -> $(basename "$tgt")（归档已存在）"
  else cp -p "$O/$f" "$tgt"; echo "  归档 $f -> $(basename "$tgt")"; fi
done

echo "== 8) 全量三轮（期望 pass=$WANT_FULL/轮）=="
bash "$G/run_gate.sh" g0 2>&1 | tail -8
grep -E '^round' "$O/g0.log" | tail -3
bad=$(grep -cE "^round[0-9]+ rc=0 exc=0 pass=$WANT_FULL fail=0" "$O/g0.log")

chown zen:zen "$O/g0"*.log "$O/step181"*.log "$O/mas178.log" "$O/facts.181.json" \
  "$O/facts.cut1base.json" "$O/cut1base.mas_cut.json" 2>/dev/null
chown zen:zen "$REC/facts.full.json" "$REC/mas_cut.json" "$REC/recut3.json" "$REC/bound.json" \
  "$REC/facts.cut1base.json" "$REC/cut1base.mas_cut.json" 2>/dev/null
echo "STEP181: $([ "$bad" = 3 ] && [ "$cut_rc" = 0 ] && echo OK || echo NEEDS-LOOK)"
echo done
