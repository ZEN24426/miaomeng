#!/usr/bin/env bash
# 把验证机上的门禁台架拉平进仓库（单向：bench -> repo）。
#
# 为什么这里不做路径参数化：脚本体里的绝对路径是**已跑通证据的一部分**（本轮所有 NC/性能结论
# 都由这些字节产生）。改一处引号形态就可能把一条腿改成从没验证过的样子，而单引号字符串里的
# ${VAR} 压根不展开（坑 487/499 同族）⇒ 重写放到 install.sh，在目标机落地时做一次纯文本替换。
#
# 用法：MM_BENCH=/home/zen/cjtmp bash import.sh     # 从台架目录同步
# 拉完必须自己看一遍 git diff 再提交（本脚本不碰 git，也不替你 commit）。
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BENCH="${MM_BENCH:-$HOME/cjtmp}"
[ -d "$BENCH/gate" ] && [ -d "$BENCH/stage" ] || { echo "ABORT：$BENCH 下没有 gate/ 与 stage/（设 MM_BENCH）"; exit 1; }
case "$HERE" in "$BENCH"*) echo "ABORT：台架目录套着仓库目录，会把 out/ 吸进 git"; exit 1;; esac

# 入库清单（只收文本工装）：
#   gate/*.sh  腿；  gate/*.py  驱动与判定；  gate/*.c  GC 探针源码（.so 现场重编，不收二进制）
#   gate/*.txt/.map/.tsv  G1 白名单、模块映射、改名表；  gate/cfg/  各腿的输入配置
# 排除：out/（411MB 产物）、*.so/*.bin/*.cjo、__pycache__、*.bak、*.cerr、*.err、一次性探针 json
# 坑 530 闸（批 172 自报后加）：下面这行 rm -rf 是"整目录弃了重拷"，所以两种事故都会静默发生——
# ① 仓里已入库、台架里没有的件被删掉；② 台架里有同名但内容不同的件被换掉（批 172 的 step2e.sh
# 就是这样覆盖了批 170 入库的性能腿）。⇒ rm 之前按 git 跟踪清单盘一次：**缺件即停**（除非显式
# IMPORT_FORCE=1），**改件出声**并列出名字，让"提交前 git diff"这道人工闸知道该看哪几个文件。
IMPORT_EXCLUDE='\.bak$|\.so$|\.cjo$|\.log$|__pycache__'
import_missing=""
import_changed=""
if ilist=$(git -C "$HERE" ls-files gate stage 2>/dev/null); then
  for r in $ilist; do
    printf '%s' "$r" | grep -qE "$IMPORT_EXCLUDE" && continue
    b="$BENCH/$r"
    if [ ! -e "$b" ]; then
      import_missing="$import_missing $r"
    elif [ -f "$HERE/$r" ] && ! cmp -s "$HERE/$r" "$b"; then
      import_changed="$import_changed $r"
    fi
  done
  if [ -n "$import_missing" ] && [ "${IMPORT_FORCE:-0}" != 1 ]; then
    echo "ABORT（坑 530）：台架里没有以下**已入库**件，rm -rf 会把它们抹掉：$import_missing"
    echo "  确实要弃掉：先 cp -p 原件留档，再 IMPORT_FORCE=1 重跑（并在坑账里说明为什么弃）。"
    exit 1
  fi
  if [ -n "$import_changed" ]; then
    echo "OVERWRITE 覆盖 $(printf '%s\n' $import_changed | wc -l) 个已入库件（提交前逐个 git diff 看清为什么改）："
    printf '  %s\n' $import_changed
  fi
else
  echo "NOTE 非 git 环境，跳过坑 530 的覆盖盘查"
fi

rm -rf "$HERE/gate" "$HERE/stage"
mkdir -p "$HERE/gate/cfg" "$HERE/stage"
shopt -s nullglob
cp -p "$BENCH"/gate/*.sh "$BENCH"/gate/*.py "$BENCH"/gate/*.c "$HERE/gate/"
cp -p "$BENCH"/gate/*.txt "$BENCH"/gate/*.map "$BENCH"/gate/*.tsv "$HERE/gate/" 2>/dev/null || true
cp -a "$BENCH"/gate/cfg/. "$HERE/gate/cfg/"
cp -p "$BENCH"/stage/*.cj "$HERE/stage/"
shopt -u nullglob

# 记录层：仓库的 .gitignore 挡掉了 *.log，所以 NC 的结论必须摘要成 .md，
# 否则"第一批交付物"只有脚本没有反向对照证据 ⇒ 门禁等于可以自称绿过（坑 466/489 同族）。
mkdir -p "$HERE/records"
for j in baseline.json perf.noise.json perf85.noise.json facts.nc.json; do
  [ -f "$BENCH/gate/out/$j" ] && cp -p "$BENCH/gate/out/$j" "$HERE/records/$j" || true
done
{
  echo "# 门禁记录（由 import.sh 从 $BENCH/gate/out 摘要，判定行勿手改）"
  echo
  echo "生成时间：$(date '+%F %T')"
  echo
  echo '> 同一条腿若出现多份（如 step2d.171.log 与 step2d.171b.log），以 mtime 最新那份为结论；'
  echo '> 旧的失败轮不删，是因为坑账要引用它的现场（坑 524/526/529）—— 读记录时别把失败轮当现值。'
  # step2e.17*.log 是批 172 的入树链日志（脚本已改名 step2f.sh，日志按坑 528 不改写，见坑 530）：
  # 没有它，NC.md 里就只有 nc176 的三臂反向对照，缺"全量三轮 pass=15242 fail=0 + STEP2E: OK"这半条链。
  # step177*.log 是批 173 的入树链（含「全量三轮 pass=15470 + STEP177: OK」这半条链），
  # bench95.*.log 是任务 #95 的每行单价归因腿（eqcheck/同轮读数/SINK 防死代码消除）——两者都必须进记录层，
  # 否则后来人只看到脚本、看不到"这条判据曾经真的有牙"（坑 466/489 同族）。
  # 批 173 的性能栏同理：主证 g10.173ab.log（逐臂均值/噪声带/裁决）、旁证 gperf.173ab.judge*.log、
  # 两条链的驱动日志，以及 gperf.173ab.fp.log（collect 起跑期的两侧指纹——驱动顶部那两行打在工件替换之前，
  # 同值≠A/B 用了同一件，没有这份补记就会出现"自己骗自己"的读法）。逐轮原始件 -rN-{base,cand} 不进仓，
  # 它们是同一条腿的中间量，进仓只会让人分不清结论（与上面 nc173 三轮同理）。
  for f in "$BENCH"/gate/out/nc1*.log "$BENCH"/gate/out/nc85.out "$BENCH"/gate/out/g0*.log \
           "$BENCH"/gate/out/face175*.log "$BENCH"/gate/out/step2d*.log \
           "$BENCH"/gate/out/step2e.17*.log "$BENCH"/gate/out/step177*.log \
           "$BENCH"/gate/out/bench95.*.log \
           "$BENCH"/gate/out/g10.173ab.log "$BENCH"/gate/out/gperf.173ab.judge*.log \
           "$BENCH"/gate/out/gperf.173ab.fp.log "$BENCH"/gate/out/chain173g10.log \
           "$BENCH"/gate/out/chain173perf.log; do
    [ -f "$f" ] || continue
    # 重试轮不进仓：一条腿只留最终那份判定。批 171 的 nc173 连出三轮（注入器签名错 → 
    # 引号被吃 → 通过），三份都灌进 NC.md 会让后来人分不清哪份是结论，而失败轮的现场本就
    # 留在验证机 out/ 里、坑账也已引用绝对路径（坑 526）。
    case "$(basename "$f")" in *.run[0-9]*.log|*.ok.log|*-r[0-9]-base.log|*-r[0-9]-cand.log) continue ;; esac
    echo
    echo "## $(basename "$f")　(mtime $(date -r "$f" '+%F %T'))"
    grep -E 'NC[0-9]+[A-Z]?: ?(OK|FAIL)|NC-[A-D]|STEP[0-9][A-Z]?: ?(OK|FAIL)|round[0-9]+ rc=|pass=[0-9]+ fail=|COLLECT85|GAP|ABORT|FATAL|SINK|none：|均值 |VERDICT|REGRESSED|INCONCLUSIVE|指纹|rc=[0-9]+ ' "$f" \
      | tail -20 | sed 's/^/    /' || true   # 无命中的 grep 在 pipefail 下会把整个脚本静默带走（本脚本自己踩过一次）
  done
} > "$HERE/records/NC.md"

# 语法自检：能解释 ≠ 能跑，但解释都过不去就是抓到了半截文件（坑 487）
n=0
for f in "$HERE"/gate/*.sh; do bash -n "$f" || { echo "SYNTAX FAIL $f"; exit 1; }; n=$((n + 1)); done
for f in "$HERE"/gate/*.py; do python3 -m compileall -q "$f" >/dev/null || { echo "SYNTAX FAIL $f"; exit 1; }; done
rm -rf "$HERE/gate/__pycache__" "$HERE"/stage/__pycache__
echo "IMPORT ok：腿 $n 条、py $(ls -1 "$HERE"/gate/*.py | wc -l) 件、stage $(ls -1 "$HERE"/stage/*.cj | wc -l) 件、cfg $(ls -1 "$HERE"/gate/cfg | wc -l) 份、records $(ls -1 "$HERE"/records | wc -l) 件"
echo "体积：$(du -sh "$HERE" | cut -f1)　下一步 git diff 看一眼再提交"
