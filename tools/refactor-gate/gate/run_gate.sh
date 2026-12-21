#!/bin/bash
# Step 1 门禁编排（mutsumi 重构分支的验收底座）。
# 纪律：坑 435 全量套跑绝不并发；坑 468/475 构建与跑测一律以 zen 运行且必须 cd 到 verify；
#      坑 469 构建成功只认 `cjpm build success` 标记。
# 用法：
#   run_gate.sh facts [tag]          采集静态事实 -> out/facts.<tag>.json
#   run_gate.sh baseline             连采 2 次并校验自洽 -> out/baseline.json
#   run_gate.sh check [g1,g2,g3]     与基线比对，红 -> 退出码 1
#   run_gate.sh nc <ncN>             注入违规 -> 对应腿必须红 -> 还原 -> 必须再绿
#   run_gate.sh ncall                全部 NC 走一遍并记录 out/nc.log
#   run_gate.sh g0                   全量 verify 3 轮（fail=0 且 pass 数入库）
#   run_gate.sh g7 <tag>             G7 测速风暴（gstorm.py）：50 组 × 100 并发，量每请求拨号数
#   run_gate.sh g8 <tag>             G8 重载洪流 + G9 泄漏单调性（gctl.py）
#   run_gate.sh ncg7|ncg8            动态腿反向对照（判据必须变红）
#   run_gate.sh g10 <tag>            G10 无订阅者日志开销 + 空载 CPU（glog.py）
#   run_gate.sh g11 <tag>            G11 满载连接下面板 API 抖动（gload.py）
#   run_gate.sh g12 <tag>            G12 Go oracle 逐字段面板契约对拍（goracle.py）
#   run_gate.sh ncg10|ncg11|ncg12    对应 NC（判据必须变红且不空洞）
#   run_gate.sh sent [root]          S2–S5 构建链路哨兵（对实树跑 s4，只读）
#   run_gate.sh ncsent               哨兵反向对照（注入即红、干净即绿）
#   run_gate.sh relcmp [base] [cand] [improvekeys]  候选 vs 基线「只降不升」（§4.3）
#   run_gate.sh ncrel                relcmp 的反向对照（无需起台架，秒级）
#   性能腿 G4/G5/G6 另见 gperf.sh（collect|baseline|check|nc），静态腿 NC 见 nc_static.py
set -u
G=/home/zen/cjtmp/gate
O=$G/out
ROOT=${ROOT:-/home/zen/MiaoMeng/miaomeng}
BIN=${BIN:-/home/zen/MiaoMeng/artifacts/beta1/miaomeng-cli-linux-x86_64}
# 已经是 zen 就直接跑（坑 468/475 要求 zen 身份），否则经 runuser 切过去；
# 混着跑会把 out/ 写成 root 属主，后续 zen 步骤就会 Permission denied（G0 首次就是这么挂的）。
if [ "$(id -u)" = 1000 ]; then Z="bash -c"; else Z="runuser -u zen -- bash -c"; fi
ENV='source /home/zen/cangjie/cangjie/envsetup.sh >/dev/null 2>&1; export LD_LIBRARY_PATH=/home/zen/cangjie/cangjie/runtime/lib/linux_x86_64_cjnative; export TMPDIR=/home/zen/cjtmp'
mkdir -p "$O"

# 开工预检：仓库里只要还有 root 属主文件，nc_static.py 的 apply/restore 就会 PermissionError，
# 那一条 NC 从未变红、链上却记成 DONE（坑 484：G11 b2 那轮 6/7 就是这么被吞掉的）。
# 挂账 #211：这把"全仓 root 件计数"的尺此前在三处各抄一遍 find（本件、close192.sh:174、
#   step198.sh §0）⇒ 口径一漂就三处不同值。计数口径收回 owncount() 一处，子命令 owncount
#   让链件直接取数（只读、不建目录、不动 out/），owncheck() 保留原来的 FATAL+exit 语义给 nc/ncall。
owncount(){
  find "$ROOT" -xdev -user root -not -path '*/.git/*' -not -path '*/target/*' 2>/dev/null | wc -l
}
owncheck(){
  local n; n=$(owncount)
  [ "$n" = 0 ] || { echo "FATAL $ROOT 下有 $n 个 root 属主文件 ⇒ NC 会静默失败：先 chown zen:zen（勿动 .git）"; exit 1; }
}

# 需要两次采集完全一致的键（自洽性；含时间无关的全部判定输入）
CKEYS='["head","branch","files","lines","packages","unmapped_packages","pkg_edges","boundary_violations","lock_total","lock_by_module","lock_files_data","hot_locks","mutex_total","array_index_writes_data","schema_import_sites_from_data","schema_imports_from_data","fqn_reflection_sites","fqn_vector_verify_coverage","adapter_type_members","adapter_type_list","adapter_type_implemented","adapter_type_unimplemented","outbound_case_strings","outbound_case_unknown","eq_ops","eq_ops_tostring","factory_cases","visible_names","module_edges","xsync_call_sites","xsync_calls_map","xsync_call_total","xsync_call_by_file","xsync_lib"]'

facts(){ # $1=tag
  python3 "$G/gate.py" --root "$ROOT" > "$O/facts.$1.json" 2>"$O/facts.$1.err" || { echo "FACTS-FAIL"; cat "$O/facts.$1.err"; return 1; }
  [ -s "$O/facts.$1.err" ] && { echo "FACTS-STDERR"; cat "$O/facts.$1.err"; return 1; }
  python3 -c "import json;d=json.load(open('$O/facts.$1.json'));print('facts[$1] head=%s branch=%s files=%d pkgs=%d locks=%d viol=%d'%(d['head'],d['branch'],d['files'],d['packages'],d['lock_total'],len(d['boundary_violations'])))"
}

selfsame(){ # $1 $2 = tags
  python3 - "$O/facts.$1.json" "$O/facts.$2.json" "$CKEYS" <<'PY'
import json,sys
a,b,keys=json.load(open(sys.argv[1])),json.load(open(sys.argv[2])),json.loads(sys.argv[3])
diff=[k for k in keys if a.get(k)!=b.get(k)]
print("SELF-CHECK diff keys:", diff if diff else "none")
sys.exit(1 if diff else 0)
PY
}

case "${1:-check}" in
owncount) echo "OWNCOUNT $(owncount)";;
facts) facts "${2:-cur}";;
baseline)
  facts b1 || exit 1
  facts b2 || exit 1
  selfsame b1 b2 || { echo "FATAL 两次采集不自洽，禁止入基线"; exit 1; }
  # ⚠ 这条 `cp` 出来的形状**不是**可入库的基线（坑 636）：facts 带 judge.py:51 BASELINE_EXEMPT 的
  #   lex_stripped_files / lex_removed_ranges（设计上是 facts 侧自证，不进基线），且键序是采集顺序；
  #   而 records/baseline.json 的口径是「沿用上一批的 50 键键序、逐键就地取现树值、indent=2+末尾换行」
  #   （批 186 台账 SSHLD-189-170.md §五 写法段）。整刷后必须再按旧基线键序重排并剥 exempt 键，
  #   否则 step/close 腿的「键序未换 + 变动键白名单」两把尺会把合法批次判成 ABORT。
  cp "$O/facts.b2.json" "$O/baseline.json"
  echo "baseline -> $O/baseline.json ($(date +%T))"
  "$G/run_gate.sh" check g1,g2,g3 || exit 1
  ;;
check)
  facts cur || exit 1
  python3 "$G/judge.py" --facts "$O/facts.cur.json" --baseline "$O/baseline.json" \
    --legs "${2:-g1,g2,g3}" --phase "${PHASE:-step1}" | tee "$O/check.${2:-all}.log"
  # 坑 553：管道尾是 tee，judge 的退出码以前会被吞 ⇒ `check` 恒返回 0，
  # 于是 `run_gate.sh check … || exit 1`（baseline 里就这一行）在 RED 上照样落基线。
  # 现在既传退出码、又要求标记行，二者缺一即红（坑 521 口径：只认脚本标记）。
  rc=${PIPESTATUS[0]}
  grep -q "^VERDICT: GREEN" "$O/check.${2:-all}.log" || rc=1
  exit $rc
  ;;
nc)
  N="${2:?需要 ncN}"; LEG="${3:-}"
  owncheck
  [ -f "$O/baseline.json" ] || { echo "FATAL 先跑 baseline"; exit 1; }
  python3 "$G/nc_static.py" restore "$N" >/dev/null 2>&1
  python3 "$G/nc_static.py" apply "$N" || exit 1
  facts nc || { python3 "$G/nc_static.py" restore "$N"; exit 1; }
  python3 "$G/judge.py" --facts "$O/facts.nc.json" --baseline "$O/baseline.json" \
    --legs "${LEG:-g1,g2,g3}" > "$O/nc.$N.red.log" 2>&1
  rc1=$?
  python3 "$G/nc_static.py" restore "$N" || { echo "FATAL $N 还原失败"; exit 1; }
  facts after || { echo "FATAL 还原后采集失败"; exit 1; }
  python3 "$G/judge.py" --facts "$O/facts.after.json" --baseline "$O/baseline.json" \
    --legs "${LEG:-g1,g2,g3}" > "$O/nc.$N.green.log" 2>&1
  rc2=$?
  if [ $rc1 -eq 0 ] || [ $rc2 -ne 0 ]; then
    echo "NC $N BAD: injected_rc=$rc1(需1) restored_rc=$rc2(需0)"; sed -n '1,12p' "$O/nc.$N.red.log"; exit 1
  fi
  echo "NC $N OK：注入即红($(grep -c '^    - ' "$O/nc.$N.red.log") 条) 还原即绿 | $(grep -m1 '^    - ' "$O/nc.$N.red.log" | sed 's/^    - //' | cut -c1-70)"
  ;;
ncall)
  owncheck
  : > "$O/nc.log"
  for pair in "nc1 g1" "nc2 g1" "nc3 g1" "nc8 g1" "nc4 g2" "nc5 g2" "nc6 g3" "nc7 g3"; do
    set -- $pair
    "$G/run_gate.sh" nc "$1" "$2" 2>&1 | tee -a "$O/nc.log"
  done
  nok=$(grep -c '^NC .* OK' "$O/nc.log")
  echo "NC 通过 $nok/8（详见 $O/nc.log）"
  # 硬断言：条数不满 8 就是「有一条根本没跑成」，绝不能像旧版那样只打印不判（坑 484）
  [ "$nok" = 8 ] || { echo "FATAL NC 不满 8/8，缺的是静默失败而非变红：$(grep -o '^nc[0-9]' "$O/nc.log" | sort -u | tr '\n' ' ')"; exit 1; }
  res=$(git -C "$ROOT" status --porcelain)
  [ -n "$res" ] && { echo "FATAL 工作树残留（NC 未干净还原）:"; echo "$res" | head -3; exit 1; }
  echo "工作树干净：$(git -C "$ROOT" rev-parse --short HEAD)"
  ;;
g7)
  [ "${2:-}" = "" ] && { echo "FATAL 用法 run_gate.sh g7 <tag>"; exit 2; }
  $Z "$ENV; cd $G && python3 $G/gstorm.py --bin $BIN --tag $2" 2>&1 | tee "$O/g7.$2.log"
  ;;
g8)
  [ "${2:-}" = "" ] && { echo "FATAL 用法 run_gate.sh g8 <tag>"; exit 2; }
  $Z "$ENV; cd $G && python3 $G/gctl.py --bin $BIN --tag $2" 2>&1 | tee "$O/g8.$2.log"
  ;;
ncg7) # 反向对照：雪崩阈值压到 0，本腿必须红
  $Z "$ENV; cd $G && python3 $G/gstorm.py --bin $BIN --tag ncS --red-above 0" 2>&1 | tee "$O/nc.g7.log"
  grep -q "STORM VERDICT: RED" "$O/nc.g7.log" && echo "NC g7 OK：阈值收紧即红" || { echo "NC g7 BAD：未变红"; exit 1; }
  ;;
relcmp) # 候选 vs 基线的方向性判据：绝对阈值在基线里是故意关着的（gstorm --red-above 默认 1e9），
        # §4.3 真正要的是"每请求拨号只降不升"；第 3 参数给 leg.key 即要求严格变好（Step 2 用 g1.lock_total）
  python3 "$G/relcmp.py" --base "${2:-b1}" --cand "${3:-c1}" \
    ${4:+--require-improve "$4"} --report "$O/RELCMP.${3:-c1}.md" 2>&1 | tee "$O/relcmp.${3:-c1}.log"
  [ "${PIPESTATUS[0]}" = 0 ] || { echo "RELCMP BAD：见 $O/relcmp.${3:-c1}.log"; exit 1; }
  ;;
ncrel) # 反向对照：退化必须红、相等/改进必须不红、缺键必须红、"须改善"口径必须咬住原地踏步
  python3 "$G/relcmp.py" --selftest 2>&1 | tee "$O/nc.relcmp.log"
  n=$(grep -c '^NC relcmp OK' "$O/nc.relcmp.log")
  [ "$n" = 6 ] && ! grep -q '^NC relcmp BAD' "$O/nc.relcmp.log" \
    && echo "NC relcmp OK：$n/6 自证通过" || { echo "NC relcmp BAD：仅 $n/6（坑 484：不满数就是没跑成）"; exit 1; }
  ;;
ncg8) # 反向对照两条：判据路径（非法载荷当合法）+ 泄漏判据（fd 预算压成 -1），都必须红
  $Z "$ENV; cd $G && python3 $G/gctl.py --bin $BIN --tag ncL --expect-legal" 2>&1 | tee "$O/nc.g8.legal.log"
  grep -q "FLOOD VERDICT: RED" "$O/nc.g8.legal.log" && echo "NC g8-合法性判据 OK：即红" || { echo "NC g8-合法性判据 BAD"; exit 1; }
  $Z "$ENV; cd $G && python3 $G/gctl.py --bin $BIN --tag ncF --fd-budget -1" 2>&1 | tee "$O/nc.g8.fd.log"
  grep -q "FLOOD VERDICT: RED" "$O/nc.g8.fd.log" && echo "NC g8-泄漏判据 OK：即红" || { echo "NC g8-泄漏判据 BAD"; exit 1; }
  ;;
g10) # 无订阅者日志开销 + 空载 CPU（四臂 info/debug × none/ws）
  [ "${2:-}" = "" ] && { echo "FATAL 用法 run_gate.sh g10 <tag>"; exit 2; }
  $Z "$ENV; cd $G && python3 $G/glog.py --bin $BIN --tag $2 --idle ${IDLE:-25} --k ${K:-2000}" 2>&1 | tee "$O/g10.$2.log"
  ;;
g11) # 满载 N 连接下 GET /connections 抖动（两段式：conns=抖动窗口，ceiling=容量探针）
  [ "${2:-}" = "" ] && { echo "FATAL 用法 run_gate.sh g11 <tag>"; exit 2; }
  $Z "$ENV; cd $G && python3 $G/gload.py --bin $BIN --tag $2 --conns ${CONNS:-2000} --ceiling ${CEILING:-5000} --pulls ${PULLS:-60}" 2>&1 | tee "$O/g11.$2.log"
  ;;
ncg10) # 反向对照：日志行数下限压到不可能值 -> 必须红（证明本腿真在数日志）
  $Z "$ENV; cd $G && python3 $G/glog.py --bin $BIN --tag ncI --idle 5 --k 300 --arms none --lines-min 100000" 2>&1 | tee "$O/nc.g10.log"
  grep -q "LOG VERDICT: RED" "$O/nc.g10.log" && echo "NC g10 OK：下限即红" || { echo "NC g10 BAD：未变红"; exit 1; } ;;
ncg11) # 反向对照：p99 红线压成 -1 -> 必须红，且采样非空（非空洞变红）
  # --ceiling-off：NC 只验「红线有没有牙」，容量探针会把 200 灌到 5000 => 红是崩出来的，不是判据咬到的
  $Z "$ENV; cd $G && python3 $G/gload.py --bin $BIN --tag ncP --conns 200 --pulls 10 --ceiling-off --empty-seconds 4 --p99-red -1" 2>&1 | tee "$O/nc.g11.log"
  grep -q "LOAD VERDICT: RED" "$O/nc.g11.log" || { echo "NC g11 BAD：未变红"; exit 1; }
  python3 - "$O" <<'PY' || exit 1
import json, sys
d = json.load(open(sys.argv[1] + "/load.ncP.json"))
assert d["established"] > 0 and d["pulls"] > 0 and d["load"]["p99_ms"] > 0, d
print("NC g11 OK：红线即红，且 established=%s pulls=%s p99=%sms 非空洞" % (d["established"], d["pulls"], d["load"]["p99_ms"]))
PY
  ;;
g12) # Go oracle 逐字段面板契约对拍
  [ "${2:-}" = "" ] && { echo "FATAL 用法 run_gate.sh g12 <tag>"; exit 2; }
  $Z "$ENV; cd $G && python3 $G/goracle.py --cj $BIN --tag $2" 2>&1 | tee "$O/g12.$2.log"
  ;;
g12w) # 第一趟：对拍 + 把结构差异清单写成基线
  [ "${2:-}" = "" ] && { echo "FATAL 用法 run_gate.sh g12w <tag>"; exit 2; }
  $Z "$ENV; cd $G && python3 $G/goracle.py --cj $BIN --tag $2 --write-baseline" 2>&1 | tee "$O/g12.$2.log"
  ;;
ncg12) # 反向对照：抹掉仓颉侧一个键 -> 必须红（证明对拍有牙）
  $Z "$ENV; cd $G && python3 $G/goracle.py --cj $BIN --tag ncO --poison hello" 2>&1 | tee "$O/nc.g12.log"
  grep -q "ORACLE VERDICT: RED" "$O/nc.g12.log" && echo "NC g12 OK：抹键即红" || { echo "NC g12 BAD：未变红"; exit 1; } ;;
sent) # S2–S5 构建链路哨兵：对一棵树跑一遍（只读校验；s2 需要 src/dst）
  bash "$G/sentinels.sh" s4 "${2:-$ROOT}"
  ;;
ncsent) # 反向对照：每条哨兵注入违规必须红、干净态必须绿
  bash "$G/sentinels.sh" nc 2>&1 | tee "$O/nc.sentinel.log"
  grep -q "SENTINEL NC: OK" "$O/nc.sentinel.log" || { echo "NC sentinel BAD"; exit 1; }
  ;;
g0)
  pgrep -f 'verify/target/release/bin/main' >/dev/null && { echo "FATAL 已有套跑在跑（坑 435）"; exit 1; }
  $Z "$ENV; cd /home/zen/MiaoMeng/verify && cjpm build > $O/g0_build.log 2>&1" || { echo "G0 BUILD-FAIL"; exit 1; }
  grep -q "cjpm build success" <(sed -e 's/\x1b\[[0-9;]*m//g' "$O/g0_build.log") || { echo "G0 NO-SUCCESS-MARKER"; exit 1; }
  cp /home/zen/MiaoMeng/verify/target/release/bin/main "$O/g0-cli"
  : > "$O/g0.log"
  for r in 1 2 3; do
    $Z "$ENV; cd /home/zen/MiaoMeng/verify && timeout 3000 $O/g0-cli > $O/g0_r$r.log 2>&1"
    echo "round$r rc=$? exc=$(grep -c 'EXCEPTION' $O/g0_r$r.log) $(grep -E '^pass=' $O/g0_r$r.log | tr -d '\n') $(date +%T)" >> "$O/g0.log"
    grep -E '^FAIL' "$O/g0_r$r.log" | head -5 >> "$O/g0.log"
    tail -2 "$O/g0.log"
  done
  ;;
*) sed -n "2,24p" "$0"; exit 2;;
esac
