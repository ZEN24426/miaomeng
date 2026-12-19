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
# 坑 566：白名单只取 `git ls-files`（= 已跟踪件），于是**本批新写、还没 add 的件不在闸内**——
# 批 178 的整目录探针 stage/probe180/ 正是这种状态，rm -rf 会把它和它下面的 cjpm.toml 一起抹掉，
# 而 #133 那条"别名可行但会假消边"的可复跑证据就断了（坑 559 反过来要求它必须在仓）。
# ⇒ 未跟踪件一起纳入盘查（--others），新件没同步到台架时同样是缺件即停。
if ilist=$( { git -C "$HERE" ls-files gate stage; git -C "$HERE" ls-files --others --exclude-standard gate stage; } 2>/dev/null | sort -u); then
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

# 坑 566 的取清单时机：rm 之前按**磁盘现状**列 stage 下的一级目录（含未跟踪新目录），
# 供下面的整目录同步用——只看 git 索引会漏掉本批刚建的探针工程，rm 之后再问更是自我抹除。
sdirs_pre=$( [ -d "$HERE/stage" ] && find "$HERE/stage" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' 2>/dev/null | sort -u || true )

rm -rf "$HERE/gate" "$HERE/stage"
mkdir -p "$HERE/gate/cfg" "$HERE/stage"
shopt -s nullglob
cp -p "$BENCH"/gate/*.sh "$BENCH"/gate/*.py "$BENCH"/gate/*.c "$HERE/gate/"
cp -p "$BENCH"/gate/*.txt "$BENCH"/gate/*.map "$BENCH"/gate/*.tsv "$HERE/gate/" 2>/dev/null || true
cp -a "$BENCH"/gate/cfg/. "$HERE/gate/cfg/"
cp -p "$BENCH"/stage/*.cj "$HERE/stage/"
# 坑 566：stage 下自批 178 起还有**整目录**探针工程（probe180/：cjpm.toml + single/ + cross/），
# 上面那行 `*.cj` 只拷顶层 ⇒ 补这段同步，别让"证据件在仓里"变成只在坑账里的一句话。
# ⚠ 清单必须在 **rm -rf 之前**取（$sdirs_pre，见上面坑 530 段后面那两行）：早期这版是在 rm 之后
#   现问 `git ls-files --others`，而**未跟踪的新目录刚被 rm 抹掉**，查询必然返回空 ⇒ 整目录同步
#   形同没写（2026-12-19 批 178 回灌实测：仓侧 stage/probe180/ 第二次被静默删掉，只靠台架幸存）。
# ⚠ 遍历对象仍是**仓内现状**而不是 `$BENCH/stage/*/`：台架里躺着历次的一次性目录
#   （如批 171 的 stage/ord83.preview/，还是 root 属主），按台架遍历会把它们吸进仓并写成 root 件
#   （坑 530 的"白名单=仓内清单"口径 + 坑 541 属主纪律）。
sdirs=$sdirs_pre
[ -n "$sdirs" ] || echo "  NOTE 仓内清单里没有 stage 子目录 ⇒ 本轮不做子目录同步（缺证据时 snap 脚本会点名）"
for d in $sdirs; do
  if [ ! -d "$BENCH/stage/$d" ]; then echo "  SKIP stage/$d：台架里没有 ⇒ 它的件已在上面坑 530/566 盘查里被点名（只有 IMPORT_FORCE=1 才会走到这里，等于同意丢弃）"; continue; fi
  mkdir -p "$HERE/stage/$d"
  cp -a "$BENCH/stage/$d/". "$HERE/stage/$d/"
  echo "  SYNC stage/$d $(find "$HERE/stage/$d" -type f | wc -l) 件"
done
nsub=$(find "$HERE/stage" -mindepth 2 -type f 2>/dev/null | wc -l)
echo "  stage 子目录共 $nsub 件（整目录探针工程靠这段保住，坑 566；缺件由上面的坑 530/566 盘查兜）"
shopt -u nullglob

# ---- 坑 564 闸（批 178 自报后加）：生成物入库必须"表 == 现树"，靠重算自证、不靠自觉 ----
# 事故现场：Step 4 的改名唯一真相 rename-map.tsv 是生成物，批 177 提交带的那份少记**同批落树**的
# constant/auth.cj、limit.cj（改完代码没重算表）⇒ 表与树悄悄分家，而 Step 4 全靠这张数站点。
# 口径：拷完立刻用仓内生成器按现树重算，与拷来的那份逐行比；不一致就覆盖并点名差值。
# 两道坑要一起堵：① 生成器在 --root 指错时会写出"只有表头的空表"（比漂更坏），所以行数下界必须断言；
#                ② set -e + pipefail 下 `diff`/`grep` 无命中会静默带走整个脚本（本脚本第 130 行踩过），
#                   所以判定型管道一律 `|| true`，失败只在显式分支里 exit。
RM="$HERE/gate/rename-map.tsv"
if [ -f "$HERE/gate/gen_rename_map.py" ] && [ -f "$RM" ]; then
  OLD=$(mktemp); cp -p "$RM" "$OLD"; nold=$(grep -vc '^#' "$OLD")
  if rerr=$(python3 "$HERE/gate/gen_rename_map.py" 2>&1); then
    nnew=$(grep -vc '^#' "$RM")
    [ "$(id -u)" = 0 ] && chown --reference="$OLD" "$RM" 2>/dev/null || true   # 别把 zen 的件写成 root（坑 541）
    if [ "$nnew" -lt 100 ]; then
      cp -p "$OLD" "$RM"
      echo "FATAL（坑 564）：rename-map 重算只得 $nnew 行 ⇒ 多半是 --root/--verify 指错树；已还原 $nold 行原件"
      printf '%s\n' "$rerr" | sed 's/^/    /'
      rm -f "$OLD"; exit 1
    fi
    if cmp -s "$OLD" "$RM"; then
      echo "rename-map 自证：与现树逐行一致（$nnew 行）"
    else
      echo "RENAME-MAP 漂移（已按现树重算覆盖，提交前按这段 git diff 复核）："
      echo "    行数 $nold → $nnew，逐行差异 $(diff "$OLD" "$RM" | grep -c '^[<>]' || true) 条"
      diff "$OLD" "$RM" | head -12 | sed 's/^/    /' || true
    fi
  else
    echo "FATAL（坑 564）：rename-map 重算不过 ⇒ Step 4 前置断了（未归属 / 新名撞车 / verify import 落空）"
    printf '%s\n' "$rerr" | grep -E '^\[RED\]|^\[WARN\]|^->' | sed 's/^/    /' || true
    rm -f "$OLD"; exit 1
  fi
  rm -f "$OLD"
else
  echo "NOTE 台架缺 gen_rename_map.py 或 rename-map.tsv，跳过坑 564 的漂移盘查"
fi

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
# ⚠ **方向闸**（批 179 立）：本循环原本是"台架 → 仓内"无条件 cp，但 records/facts.full.json 从批 179 起
# 由 step<NNN>.sh **就地重采进 records**（批 179 的主证就在它里面：OptVal 覆盖 0→1、9 处站点逐字不变），
# 而台架 out/ 那份常是更早批次的采集（本批实测 out head=`e927c46` vs records head=`ddc8113`，差一批）
# ⇒ 无条件 cp 会把现值**反向覆盖成旧读数**，台账写 1、证据件写 0，后来人按证据件复核就把主证当假绿。
# 口径：**内容不同 + 仓内更新 ⇒ 保留仓内并点名**（按内容与 mtime 判，不信 stamp，坑 549/565 同族）。
# 同理不能再靠"人工记得别拷 facts.full.json"——那和坑 561 里逐批手写 NC 编号是同一个漏法。
nkeep=0
for j in baseline.json perf.noise.json perf85.noise.json facts.nc.json \
         facts.full.json facts.map1.json facts.map8.json mas_cut.json recut3.json bound.json g10ghost.118.json \
         facts.prev182.json facts.182.json facts.cut1base.json cut1base.mas_cut.json; do
  b="$BENCH/gate/out/$j"; r="$HERE/records/$j"
  [ -f "$b" ] || continue
  if [ -f "$r" ] && ! cmp -s "$b" "$r" && [ "$r" -nt "$b" ]; then
    echo "  KEEP records/$j（仓内 $(date -r "$r" '+%F %T') 新于台架 $(date -r "$b" '+%F %T') ⇒ 不用旧读数覆盖现值）"
    nkeep=$((nkeep + 1)); continue
  fi
  cp -p "$b" "$r" || { echo "ABORT records/$j 回灌不过（属主或磁盘，坑 541）⇒ 别再往下跑，先修可写"; exit 1; }
done
[ "$nkeep" = 0 ] || echo "  方向闸拦下 $nkeep 件反向覆盖（上面逐件点名；若某件确实该由台架刷新，先查是谁把仓内版改旧的）"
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
  # 批 178 起入树链改写成 step1[0-9][0-9]*.log 一条通配（坑 561 同族：白名单里逐批手写编号，
  # 每批都会漏一次；批号进四位数它也一样漏）。同时把 *.abort*.log / *.partial*.log 排除出 NC.md：
  # 那是失败轮**现场**（step181.abort1.log 记坑 565、step181.partial1.log 是被后台时限截停的半截链），
  # 坑账按绝对路径引用 out/ 里的原件即可，灌进结论层只会让人分不清哪份是本批结论（坑 526 同理）。
  # close1[0-9][0-9]*.log / artcheck*.log 是批 179 起补的通配：本批**没有工件腿**（一个 src 字节都不改），
  # "工件未变"就只剩 CLOSE182 那条 sha 自证读数。它不进结论层，后来人只能看到 BUILDINFO 里手写的两个
  # 十六进制串——那是抄来的数，不是跑出来的数（坑 561：判定行不落 md 等于没留证）。
  # facecheck*.log 是批 180 起补的（坑 581/582 的处置件）：快照自洽的判定行（FACECHECK: OK / FAIL +
  # 两侧计数）若只留在 out/，下次有人从快照复原 verify 工程时就没处可查"当时到底验过没有"。
  # 它与上面的 face175*.log 不同族：那是批 175 的 face 腿，通配前缀相似但内容无关，别合并。
  # 152a*.log + nc184.*.passes 是批 180 #148 补的：reloads 那条红的"红率/形态"证据链原件就在
  # out/ 下（定性 20 趟、负载 30 趟、加固后各 20/30 趟），不灌进结论层的话，台账里只剩一句
  # "改面加固过"，红率是 1/53 还是 0/50 无从核对（坑 561 同族）。
  # nc184.*.bad1 是坑 585 的当事原件：首版 NC184 的红集合提取件恒为 []，A 臂明明 pass=66 fail=1 却被判"没红"。
  # 留它进结论层是为了让"提取件要先自校"这条纪律有实例可查，而不是只剩脚本里一句注释。
  # nc[a-z]*[0-9][0-9][0-9].log 是批 181 补的：本批两条 NC 腿改名 ncsmux184 / ncstrand184（为避开批 180
  # 已占用的 nc184.* 命名），而旧通配 nc1*.log 只认"nc 后面紧跟数字"的名字 ⇒ 四臂+三臂的判定行整批隐身，
  # 而 records/NC.md 里看着"NC 腿都收进来了"（坑 583 同族：留了通道却没走，且这次是通道本身错位）。
  # 同理补 load1[0-9a-z]*.log（#149 的 60 趟满载臂）与 art1[0-9][0-9]*.log（工件腿判定行 + 两件新 sha 出处）。
  # *.log.keep 是批 182 补的（坑 528 的下游缺口）：归档轮按"绝不覆盖"改名成 .log.keep 之后，
  # 上面所有通配的尾巴都是 `.log` ⇒ 它们整批进不了 NC.md。而台账里恰恰拿这些 .keep 当原件引用
  # （PUMPDEL-154.md §七 引 out/load149b.r60d.log.keep 与 out/ncpump185.probe.log.keep）——
  # 后来人 clone 仓库按引用找不到读数，只能重跑一条 60 趟的满载腿。引用与固化处必须同轨。
  for f in "$BENCH"/gate/out/nc1*.log "$BENCH"/gate/out/nc[a-z]*[0-9][0-9][0-9].log \
           "$BENCH"/gate/out/nc184.*.passes "$BENCH"/gate/out/nc[a-z]*[0-9][0-9][0-9].*.passes \
           "$BENCH"/gate/out/load1[0-9a-z]*.log "$BENCH"/gate/out/art1[0-9][0-9]*.log \
           "$BENCH"/gate/out/nc184.*.bad1 \
           "$BENCH"/gate/out/152a*.log "$BENCH"/gate/out/nc85.out "$BENCH"/gate/out/g0*.log \
           "$BENCH"/gate/out/face175*.log "$BENCH"/gate/out/facecheck*.log \
           "$BENCH"/gate/out/step2d*.log \
           "$BENCH"/gate/out/step2e.17*.log "$BENCH"/gate/out/step1[0-9][0-9]*.log \
           "$BENCH"/gate/out/bench95.*.log \
           "$BENCH"/gate/out/g10.173ab.log "$BENCH"/gate/out/gperf.173ab.judge*.log \
           "$BENCH"/gate/out/gperf.173ab.fp.log "$BENCH"/gate/out/chain173g10.log \
           "$BENCH"/gate/out/chain173perf.log "$BENCH"/gate/out/g10ghost.118.log \
           "$BENCH"/gate/out/mas*.log "$BENCH"/gate/out/gperf.181ab.judge*.log \
           "$BENCH"/gate/out/gperf.181ab.fp.log "$BENCH"/gate/out/gperf.181ab.ncth.log \
           "$BENCH"/gate/out/chain181perf.log \
           "$BENCH"/gate/out/close1[0-9][0-9]*.log "$BENCH"/gate/out/artcheck*.log \
           "$BENCH"/gate/out/*.log.keep; do
    [ -f "$f" ] || continue
    # 重试轮不进仓：一条腿只留最终那份判定。批 171 的 nc173 连出三轮（注入器签名错 → 
    # 引号被吃 → 通过），三份都灌进 NC.md 会让后来人分不清哪份是结论，而失败轮的现场本就
    # 留在验证机 out/ 里、坑账也已引用绝对路径（坑 526）。
    case "$(basename "$f")" in *.run[0-9]*.log|*.ok.log|*-r[0-9]-base.log|*-r[0-9]-cand.log|g10.gh118-*.log|*.abort*.log|*.partial*.log) continue ;; esac
    echo
    echo "## $(basename "$f")　(mtime $(date -r "$f" '+%F %T'))"
    # NC 腿的窗口要按"四臂全量"算，不能沿用 20 行：一条 NC 腿的命中行 ≈ 4 臂 ×（小节 + 每趟 pass=/fail=
    # 读数 + 符合期望行）+ Z 臂 + 判定行，批 179 的 nc182 实测 22 条 ⇒ tail -20 会把 A 臂的头两行切掉，
    # 于是 NC.md 里"四臂都有牙"只剩三臂（坑 489 的反面：不是没跑，是跑了却没留全）。
    cap=20
    case "$(basename "$f")" in nc1[0-9][0-9]*.log|step1[0-9][0-9]*.log|close1[0-9][0-9]*.log) cap=60 ;; esac
    # 152a* 是批 180 #148 的定性/加固臂（每臂 20~30 趟），默认 20 行会把前半段的红/绿分布切掉，
    # 而"红率"正是那批读数的唯一结论 ⇒ 给 60；nc184.*.passes 是单臂三趟，10 行足够。
    # nc[a-z]* 系列与批 180 同形：四臂/三臂 × 每臂 3 趟读数 + 还原自证 + 判定行 ⇒ 20 行会切掉前半臂。
    case "$(basename "$f")" in 152a*.log|load1*.log) cap=60 ;; \
        nc184.*.passes|nc[a-z]*[0-9][0-9][0-9].*.passes) cap=10 ;; \
        nc[a-z]*[0-9][0-9][0-9].log|art1[0-9][0-9]*.log) cap=60 ;; esac
    # 归档轮的 .keep 与它对应的正式腿同形（满载 60 趟 / NC 三臂 / 入树链三轮）⇒ 20 行窗口必然切掉前半臂。
    case "$(basename "$f")" in *.log.keep) cap=60 ;; esac
    # NC-[A-D]→NC-[A-J]：批 180 的六臂是 E–J，沿用旧字符类会让「NC-J 成立」这种关键读数整批隐身
    # （snap183 只查 FQN-VECTORS-70.md 里有没有 NC-J，结论层没有就是台账与结论各讲一套）。
    # FACECHECK/SHA256SUMS rc=/自证 三条同理：坑 581/582 的处置件出的是 "FACECHECK: OK …"、
    # "SHA256SUMS rc=0，OK 10/10 行"、"还原已自证/零改自证/坐标系自证"，旧式一条都不认——
    # artcheck182.log 因此在 NC.md 里留下一个**空小节**（有标题无读数，比没有更误导）。
    # STEP…NEEDS-LOOK 与 SIG152-SHAPE 是批 180 #148 补的：step183 那次出的是 `STEP183: NEEDS-LOOK`，
    # 旧式只认 OK|FAIL ⇒ 收盘被拒这件事在结论层完全隐身，后来人只看到一轮红读数不知道为什么没收盘。
    grep -E 'NC[A-Z]*[0-9]+[A-Z]?: ?(OK|FAIL)|NC-[A-J]|ART[0-9]+[A-Z]?: ?(OK|FAIL)|LOAD[0-9]+[A-Z]?: ?(OK|FAIL|NEEDS-LOOK)|FACECHECK: ?(OK|FAIL)|SHA256SUMS rc=|自证|STEP[0-9]+[A-Z]?: ?(OK|FAIL|NEEDS-LOOK)|CLOSE[0-9]+[A-Z]?: ?(OK|FAIL)|ART[0-9]+[A-Z]? rc=|round[0-9]+ rc=|pass=[0-9]+ fail=|COLLECT85|GAP|ABORT|FATAL|SINK|none：|均值 |VERDICT|REGRESSED|INCONCLUSIVE|指纹|G10GHOST|TEETH|CLEAN|RESIDUAL|rc=[0-9]+ |模块间包边总数|最优层序|合计 [0-9]+ 条|基线（|单行归因|八行合并落地|切边共 [0-9]+ 条|承重 = [0-9]+ 条|SUMS OK|manifest ok|非注入态 ok|^chain ok|SIG152-SHAPE|自校通过|红集合=' "$f" \
      | tail -"$cap" | sed 's/^/    /' || true   # 无命中的 grep 在 pipefail 下会把整个脚本静默带走（本脚本自己踩过一次）
  done
} > "$HERE/records/NC.md"

# 顺序自证（坑 583）：批 179 给 close1*/artcheck* 补了通配，NC.md 里却 STILL 没有 CLOSE182: OK 那行——
# 原因不在通配，在**跑的顺序**：records/NC.md 的 mtime 是 13:19，而 out/close182.log 收尾于 13:35，
# import 抢在 close 腿之前跑完了。这类错特别隐蔽，因为"通配加了"看起来像"证据进仓了"，
# 而后来人只会在需要复核"批 179 工件未变"时才发现结论层是空的（坑 561 的反面：留了通道却没走）。
# 判据写成"out/ 里每条 close 判定行都必须在 NC.md 中出现"——它只报不改（重跑 import 是人的事），
# 且必须放在重定向块**外面**：块内 stdout 已接到 NC.md，自查会写进自己的对象里。
# 坑 598：自证循环读的文件必须与生成 NC.md 时**同一套排除规则**。首跑按坑 592 修好之后这条自证才跑到底，
# 而它把 out/close184.abort1.log（坑 592 的失败原件，NC.md 生成时按 `*.abort*` 故意排除）里的
# `CLOSE184: FAIL` 点名成"结论层缺一份 ⇒ import 跑在 close 之前"——结论层没错，是**自证与生成读的不是同一集合**。
# 判据报"缺证据"之前，先证它读的是同一批文件（坑 592 的对偶，坑 591 的第三站）。
skip_abort(){ case "$(basename "$1")" in *.abort*.log|*.partial*.log|*.run[0-9]*.log) return 0;; *) return 1;; esac; }
lownc=0
for f in "$BENCH"/gate/out/close1[0-9][0-9]*.log; do
  [ -f "$f" ] || continue
  skip_abort "$f" && continue
  v=$(grep -oE 'CLOSE[0-9]+[A-Z]?: (OK|FAIL)' "$f" | tail -1 || true)
  [ -n "$v" ] || continue                       # 批 177/178 的 close 腿没这个格式，不追究
  grep -q "$v" "$HERE/records/NC.md" || { echo "WARN(import) $v 在 out/$(basename "$f") 里却没进 records/NC.md ⇒ import 跑在 close 之前（坑 583），重跑 import.sh"; lownc=$((lownc + 1)); }
done
for f in "$BENCH"/gate/out/facecheck*.log; do
  [ -f "$f" ] || continue
  skip_abort "$f" && continue
  v=$(grep -oE 'FACECHECK: ?(OK|FAIL)' "$f" | tail -1 || true)
  [ -n "$v" ] || continue
  grep -q "$v" "$HERE/records/NC.md" || { echo "WARN(import) $v 在 out/$(basename "$f") 里却没进 records/NC.md ⇒ 结论层的快照自洽读数缺一份（坑 581/583）"; lownc=$((lownc + 1)); }
done
# 批 180 #148 起补的两条：NC 腿与 step 腿的判定行。为什么现在才补——本批第一次出现"结论层没有红率、
# 只有台账一句话"的场景（reloads 那条），而 STEP183: NEEDS-LOOK 这种**非 OK 非 FAIL** 的判定
# 旧式根本不认，收盘被拒这件事在 NC.md 里是隐形的。
for f in "$BENCH"/gate/out/nc1[0-9][0-9].log "$BENCH"/gate/out/nc[a-z]*[0-9][0-9][0-9].log; do
  [ -f "$f" ] || continue
  skip_abort "$f" && continue
  v=$(grep -oE 'NC[A-Z]*[0-9]+: (OK|FAIL)' "$f" | tail -1 || true)
  [ -n "$v" ] || continue
  grep -q "$v" "$HERE/records/NC.md" || { echo "WARN(import) $v 在 out/$(basename "$f") 里却没进 records/NC.md ⇒ 反向对照判定缺一份（坑 489/583；字母前缀名如 NCSMUX/NCSTRAND 靠上面的通配放宽才认得）"; lownc=$((lownc + 1)); }
done
for f in "$BENCH"/gate/out/step1[0-9][0-9].log; do
  [ -f "$f" ] || continue
  skip_abort "$f" && continue
  v=$(grep -oE 'STEP[0-9]+: (OK|FAIL|NEEDS-LOOK)' "$f" | tail -1 || true)
  [ -n "$v" ] || continue
  grep -q "$v" "$HERE/records/NC.md" || { echo "WARN(import) $v 在 out/$(basename "$f") 里却没进 records/NC.md ⇒ 入树链判定缺一份（坑 583）"; lownc=$((lownc + 1)); }
done
# 批 181 补的第四条：工件腿判定行（ART184: OK / ART184B: OK）。加它的原因是本批真的漏了一次——
# 通配 art1[0-9][0-9]*.log 收得到文件，抽取正则却是 `ART[0-9]+: `（不带字母后缀），
# 于是收尾腿 `ART184B: OK` 在结论层整条隐身，而 art184b.sh 的头注还写着"通配已补 ⇒ 命名不用改"：
# **通配管的是文件进不进得来，正则管的是行认不认得出**，两层都过才有证据（坑 597，坑 583 的同族）。
for f in "$BENCH"/gate/out/art1[0-9][0-9]*.log; do
  [ -f "$f" ] || continue
  skip_abort "$f" && continue
  v=$(grep -oE 'ART[0-9]+[A-Z]?: (OK|FAIL)' "$f" | tail -1 || true)
  [ -n "$v" ] || continue
  grep -q "$v" "$HERE/records/NC.md" || { echo "WARN(import) $v 在 out/$(basename "$f") 里却没进 records/NC.md ⇒ 工件腿判定缺一份（坑 597）"; lownc=$((lownc + 1)); }
done
[ "$lownc" = 0 ] && echo "NC.md 顺序自证：out/ 里的 close/facecheck/nc1xx/nc[a-z]xx/step1xx/art1xx 判定行全部落进结论层"

# 语法自检：能解释 ≠ 能跑，但解释都过不去就是抓到了半截文件（坑 487）
n=0
for f in "$HERE"/gate/*.sh; do bash -n "$f" || { echo "SYNTAX FAIL $f"; exit 1; }; n=$((n + 1)); done
for f in "$HERE"/gate/*.py; do python3 -m compileall -q "$f" >/dev/null || { echo "SYNTAX FAIL $f"; exit 1; }; done
rm -rf "$HERE/gate/__pycache__" "$HERE"/stage/__pycache__
echo "IMPORT ok：腿 $n 条、py $(ls -1 "$HERE"/gate/*.py | wc -l) 件、stage $(ls -1 "$HERE"/stage/*.cj | wc -l) 件、cfg $(ls -1 "$HERE"/gate/cfg | wc -l) 份、records $(ls -1 "$HERE"/records | wc -l) 件"
echo "体积：$(du -sh "$HERE" | cut -f1)　下一步 git diff 看一眼再提交"
