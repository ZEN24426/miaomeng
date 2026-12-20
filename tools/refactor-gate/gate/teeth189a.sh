#!/bin/bash
# 批 187 面有牙反证：189A 面在"改前形状（matchRules 全程持锁跨拨号）"下必须红，
# 且红的恰是两条主证（拨号窗口内探针 / 拨号窗口内重载），反证臂（扫描窗口内拿不到）不许变。
# 跑完必须把 tunnel.cj 还原并重建，否则产品树留在改前态。
# 批 193 换锚（坑 675）：原第 27 行用 `git show HEAD:src/tunnel/tunnel.cj` 当"改前形状"，而 HEAD 早已
#   吃进 #106（批 187 搬锁外）与 #174（批 188 立快照）⇒ 取到的其实是**改后**件 ⇒ 注入静默没落点，
#   189A 只会恒绿（坑 638 的原始形）。现改吃冻结快照 $O/tunnel.cj.pre190，并把"形状必须在"与
#   "现树形状必须不在"两条钉成断言——缺任何一条 FATAL，不再靠人记 commit 序。
set -u
die(){ echo "FATAL $*"; exit 1; }
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
O=/home/zen/cjtmp/gate/out
MM=/home/zen/MiaoMeng/miaomeng
VF=/home/zen/MiaoMeng/verify
T=$MM/src/tunnel/tunnel.cj
WANT_PRE_SHA=${WANT_PRE_SHA:-0dea3664012a}; WANT_PRE_LINES=${WANT_PRE_LINES:-1119}
mkdir -p "$O"
# post190 是批 187 那轮留下的"改前树"副本：**既不覆盖，也不再当还原目标**——拿它还原会把
#   批 188 的 #174 快照改动一起抹掉（坑 528 的正面对偶：旧对照件可读，不可写回产品树）。
POST=$O/tunnel.cj.post193
[ ! -e "$POST" ] || die "$POST 已存在（坑 528 不覆盖本轮对照件）⇒ 换轮次号再来"
cp -p "$T" "$POST"; chown zen:zen "$POST"

restore() {
  cp -p "$POST" "$T"
  chown zen:zen "$T"
  runuser -u zen -- bash -c "$ENV; cd $VF && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success'" \
    | xargs -I{} echo "[RESTORE] verify 重建 success 行数={}（须为 1）"
  runuser -u zen -- bash -c "$ENV; cd $MM && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success'" \
    | xargs -I{} echo "[RESTORE] 主工程重建 success 行数={}（须为 1）"
  rs=$(sha256sum < "$T" | cut -c1-12); rn=$(wc -l < "$T")
  [ "$rs" = "$(sha256sum < "$POST" | cut -c1-12)" ] || die "[RESTORE] 还原后 sha12=$rs ≠ 本轮对照件 ⇒ 还原没落回去（坑 646）"
  [ "$rs" = "$EXPECT_TSHA" ] || die "[RESTORE] 还原后 sha12=$rs ≠ 批 189 锚 $EXPECT_TSHA ⇒ 产品树没回到本批起点（坑 528/649）"
  [ "$rn" = "$EXPECT_TLINES" ] || die "[RESTORE] 还原后行数=$rn ≠ 锚 $EXPECT_TLINES"
  echo "[RESTORE] sha12=$rs 行数=$rn 与锚同值（尺=sha256-12 + wc -l，对照件 $POST）"
}
trap restore EXIT

# ---- 改前形状来源＝冻结快照，配三条断言（快照在册 / 快照形状在 / 现树形状不在）----
EXPECT_TSHA=${EXPECT_TSHA:-581983240380}; EXPECT_TLINES=${EXPECT_TLINES:-1337}
PRE190=${PRE190:-$O/tunnel.cj.pre190}
[ -s "$PRE190" ] || die "缺冻结快照 $PRE190 或零字节（坑 536）⇒ 改前形状没来源，本腿不许改用现树凑"
ps=$(sha256sum < "$PRE190" | cut -c1-12); pn=$(wc -l < "$PRE190")
[ "$ps" = "$WANT_PRE_SHA" ] || die "快照 sha12=$ps ≠ 锚 $WANT_PRE_SHA ⇒ 快照被换过（坑 528），本腿不配跑"
[ "$pn" = "$WANT_PRE_LINES" ] || die "快照行数=$pn ≠ 锚 $WANT_PRE_LINES（尺=wc -l）"
cat > /tmp/fnshape193.py <<'EOF'
import sys,re
def body(path):
    L=open(path,encoding='utf-8',errors='replace').read().split('\n')
    st=None; d=0
    for i,l in enumerate(L):
        if st is None:
            if re.search(r'\bfunc\b[^\n]*\bmatchRules\b',l): st=i
        if st is not None:
            d+=l.count('{')-l.count('}')
            if i>st and d<=0: return L[st:i+1], st+1
    return [], 0
b,st=body(sys.argv[1])
lk=[i+st for i,l in enumerate(b) if 'configMux.lock()' in l]
dl=[i+st for i,l in enumerate(b) if 'DialContext(' in l]
print("Y" if lk and dl and min(lk)<min(dl) else "N")
EOF
[ -s "$POST" ] || die "本轮对照件 $POST 不在盘或零字节（坑 536）⇒ 现树形状尺没有被测侧，宁可 FATAL 不许默认 N"
# 形状尺：matchRules 体内（大括号配平取体）先见 configMux.lock() 再见 DialContext( ⇒ 锁内拨号 Y
SH_PRE=$(python3 /tmp/fnshape193.py "$PRE190") || die "形状尺在快照上跑失败（坑 653）"
SH_NOW=$(python3 /tmp/fnshape193.py "$POST") || die "形状尺在现树件上跑失败（坑 653）"
[ "$SH_PRE" = Y ] || die "冻结快照的 matchRules 不含锁内拨号（实测 [$SH_PRE]）⇒ 它不是改前件，注入会静默没落点（坑 638）"
[ "$SH_NOW" = N ] || die "现树 matchRules 仍含锁内拨号（实测 [$SH_NOW]）⇒ #106 不在树上，反证对象消失（先查树再查尺）"
echo "[SRC] 改前形状来自 $PRE190（sha12=$ps 行数=$pn 锁内拨号=$SH_PRE）｜现树 $POST（锁内拨号=$SH_NOW，锚 $EXPECT_TSHA/$EXPECT_TLINES）"
cp -p "$PRE190" "$T"
chown zen:zen "$T"echo "== 改前形状：锁数/站点账 =="
python3 /home/zen/cjtmp/gate/gate.py --root "$MM" > /tmp/pre190.json 2>/dev/null
python3 -c "
import json;d=json.load(open('/tmp/pre190.json'))
print('lockdial_total',d['lockdial_total'],'sites',d['lockdial_sites'],'lock_total',d['lock_total'])
"
echo "== 改前形状重建 verify 并跑 189A 三轮 =="
for r in 1 2 3; do
  runuser -u zen -- bash -c "$ENV; cd $VF && cjpm build 2>&1 | sed -e 's/\x1b\[[0-9;]*m//g' | grep -c 'cjpm build success'" > /tmp/b$r.n
  bn=$(cat /tmp/b$r.n)
  out=$(runuser -u zen -- bash -c "$ENV; cd $VF && VERIFY_ONLY=189A timeout 300 ./target/release/bin/main 2>&1")
  echo "round$r build_success=$bn $(echo "$out" | grep -E '^pass=' | tail -1) $(echo "$out" | grep -E '^RESULT' | tail -1)"
  echo "$out" | grep -E '^FAIL' | sed 's/^/  红: /'
done
