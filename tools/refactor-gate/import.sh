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
# facts.full.json：Step3 模块重切的包级 import 全图（现件 142 包 / 793 边，Kahn 全取出 ⇒ 无环；
# 包数与边数随树变，读数以件内的 head / packages / pkg_edges 字段为准，别拿注释里的历史数）。
# 与 out/pkg_edges.full.json 同 md5，是同一份的旧名，入仓只留 facts.* 这一份以免两份"证据"互相冒充）。
# mas_cut.json / recut3.json：最小割与逐边可删性（最终 map 下 636 条跨模块包边只需切 11 条 + 最优层序，
# 11 条里承重 0 条）—— 这是任务 #113/#119 的凭据，没有它后来人只能看到"11 条"这个数、看不到是怎么切出来的。
# 为什么不再收 recut.json（批 172 前那版）：它出自 recut2.py，而退火代价的符号写反，
# 给出的 142 搬移 / residual 10 不是最优解（坑 546）；工单已把它从证据件降级为待重写，
# 原件仍留在验证机 out/ 里供坑账引用。
# facts.map1.json：改判 modules.map **之前**那份同树采集件（head 43a5612）。它是 mas_abl.py 的第 1
# 参数与 bound.py 的 --against 输入——没有它，"20→11"和"34→30"就只是两个孤立的现值，无法证明
# 变化是纯 map 效应而非代码改动（两份的包点对与逐边行数必须一致，坑 549）。
# bound.json：#71 的越界边逐条归因（数据面 → mortis-ctl|mutsumi-schema）。归属改判把它从 34 条
# 改成 30 条，其中 2 条是"尺子变了"型新增（adapter 挪出 ctl 后，它自己 import schema 就成越界）——
# 这直接决定 baseline.json 什么时候能重定，见 STEP3-cut-edges.md 第五节。
# facts.map8.json：**8 行改判版 map**（#119 那版全部 8 行落地）下的采集件，比现 map 多 5 条归属差异
# （geodata 三件套 + dns + listener.config）⇒ 它是"如果当初裁 B/C"的历史上限腿，**不能当割 4→1 的起点**：
# 拿它做同 map 校验会直接 FATAL（批 177 的 step180 第一版就选错过它，被校验挡下）。
# 现值起点是 facts.cut4base.json + cut4base.mas_cut.json：同一份现 modules.map、但代码取 git HEAD 的旧 src
# （475 件 / 793 边 / 割 4）采的——与重采的 facts.full.json 归属差异 0、只差 import 改动，
# 这才是"割 4→1 纯由接缝带来"的同源对照（坑 549）。
for j in baseline.json perf.noise.json perf85.noise.json facts.nc.json \
         facts.full.json facts.map1.json facts.map8.json mas_cut.json recut3.json bound.json g10ghost.118.json; do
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
  # 批 175 的性能栏（任务 #118）：驱动日志 g10ghost.118.log 里才有裁决（CLEAN / TEETH-OK / 恢复的百分点）。
  # 它刻意只留驱动件：逐轮原始件 g10.gh118-<side>-rN.log 是同一条腿的中间量（与上面 -rN-base/cand 同理），
  # 进仓只会让人分不清哪份是结论。没有驱动日志，#80 零锁短路"恢复了"就只是一句没有读数的话（坑 466/489）。
  # step179*.log 是批 174+175 合并入树链（178A 关旧 provider + 179A /logs 摘订阅）：
  # 含「两条面各冒烟 ×3 + 全量三轮 pass=15495 fail=0 + STEP179: OK」这半条链，缺它就只剩脚本没有读数。
  # Step 3 的割复算同理：mas.log 是"最终 map 下的最优层序 + 最小割"，mas_abl.log 是"8 行改判各消几条、
  # 合并消几条"。没有这两份，STEP3-cut-edges.md 里的 20→11 与逐行归因就只是抄来的数（坑 544/545）。
  # mas*.log 是通配（含 mas.refresh.log 与后续批次的 mas<NNN>.log）：每批复算都换新名，别覆盖上一批的
  # 读数——覆盖之后"4→1"就只剩当前值、没有起点（坑 528）。step180*.log 是批 177 的入树链
  # （#123 边 1/2/4 + #107 哨兵面：含「全量三轮 pass=… + NC180: OK + STEP180: OK」这半条链）。
  for f in "$BENCH"/gate/out/nc1*.log "$BENCH"/gate/out/nc85.out "$BENCH"/gate/out/g0*.log \
           "$BENCH"/gate/out/face175*.log "$BENCH"/gate/out/step2d*.log \
           "$BENCH"/gate/out/step2e.17*.log "$BENCH"/gate/out/step177*.log \
           "$BENCH"/gate/out/step179*.log \
           "$BENCH"/gate/out/bench95.*.log \
           "$BENCH"/gate/out/g10.173ab.log "$BENCH"/gate/out/gperf.173ab.judge*.log \
           "$BENCH"/gate/out/gperf.173ab.fp.log "$BENCH"/gate/out/chain173g10.log \
           "$BENCH"/gate/out/chain173perf.log "$BENCH"/gate/out/g10ghost.118.log \
           "$BENCH"/gate/out/mas*.log "$BENCH"/gate/out/step180*.log; do
    [ -f "$f" ] || continue
    # 重试轮不进仓：一条腿只留最终那份判定。批 171 的 nc173 连出三轮（注入器签名错 → 
    # 引号被吃 → 通过），三份都灌进 NC.md 会让后来人分不清哪份是结论，而失败轮的现场本就
    # 留在验证机 out/ 里、坑账也已引用绝对路径（坑 526）。
    case "$(basename "$f")" in *.run[0-9]*.log|*.ok.log|*-r[0-9]-base.log|*-r[0-9]-cand.log|g10.gh118-*.log) continue ;; esac
    echo
    echo "## $(basename "$f")　(mtime $(date -r "$f" '+%F %T'))"
    grep -E 'NC[0-9]+[A-Z]?: ?(OK|FAIL)|NC-[A-D]|STEP[0-9]+[A-Z]?: ?(OK|FAIL)|round[0-9]+ rc=|pass=[0-9]+ fail=|COLLECT85|GAP|ABORT|FATAL|SINK|none：|均值 |VERDICT|REGRESSED|INCONCLUSIVE|指纹|G10GHOST|TEETH|CLEAN|RESIDUAL|rc=[0-9]+ |模块间包边总数|最优层序|合计 [0-9]+ 条|基线（|单行归因|八行合并落地|切边共 [0-9]+ 条|承重 = [0-9]+ 条' "$f" \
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
