#!/bin/bash
# 批 181 工件腿的收尾段：把 SHA256SUMS 的 18 条空行压掉（批 180 §六 结转点名要求），并自证"只有空行变了"。
#
# 为什么不顺手放在 art184.sh 里：那件的 SHA256SUMS 判据是「diff 只应有 4 行变化」（两件旧行+新行）。
# 若在同一步既换两行又删 18 条空行，那条断言要么改成 22（改完就不再是"只换两件"的意思），
# 要么被 WARN 掉——两种都把"清单被整体重排"这个更该报警的形状混进正常读数里。分开跑，各自有牙。
#
# 空行为什么值得单独收一次：`sha256sum -c` 会跳空行、close*.sh 的记录数按 `^[0-9a-f]{64}  ` 计 ⇒ 判据没被污染，
# 但任何 `wc -l`／`nl`／逐行 diff 的读数都会虚高（批 178 生成时带进来的，见 HANDOVER §九十三 末条）。
#
# 命名 art184b 而非 sums184：判定行要落进 records/NC.md。批 181 首跑给 import.sh 补了 `art1[0-9][0-9]*.log`
# 通配，本腿据此"不改名"——**这个推论只对了半截**：通配管文件进不进得来，抽取正则管行认不认得出，
# 而当时的正则写作 `ART[0-9]+: ?(OK|FAIL)`，`ART184B` 冒号前多一个字母 ⇒ 本腿的判定行在 NC.md 里整条隐身
# （坑 597，已把正则补成 `ART[0-9]+[A-Z]?:` 并给自证段加 art1xx 循环）。
#
# 纪律：坑 499 前置不齐不许记绿；坑 528 备份不覆盖（已存在即 FATAL，人工确认后再删）；
#      坑 536 每个读数验非空；坑 529 root 启动；坑 561/580 判定行自己 tee 落盘；坑 591 选择器要断言命中。
set -u
O=/home/zen/cjtmp/gate/out
ART=/home/zen/MiaoMeng/artifacts/beta1
S=$ART/SHA256SUMS
BAK=$O/SHA256SUMS.blank184
WANT_REC=${WANT_REC:-10}

exec > >(tee "$O/art184b.log") 2>&1
[ "$(id -u)" = 0 ] || { echo "FATAL 本腿须 root 启动（写 zen 所属的仓内件，坑 529）uid=$(id -u)"; exit 1; }
exec 8>/tmp/art184b.lock
flock -n 8 || { echo "FATAL 已有另一条 art184b 持锁（坑 435）"; exit 1; }

echo "== 0) 前置：工件腿已绿、没有别的腿在动树 =="
grep -q '^ART184: OK' "$O/art184.log" 2>/dev/null \
  || { echo "ART184B: STOP art184.log 里没有 ART184: OK ⇒ 清单里的 sha 还不是本批的（坑 499）"; exit 1; }
pgrep -f 'close1[0-9][0-9]\.sh$|step1[0-9][0-9]\.sh$|nc[a-z]*[0-9]+\.sh$' >/dev/null \
  && { echo "ART184B: STOP 有入树/收盘/NC 腿在跑，别和它抢工件清单"; exit 1; }
[ -e "$BAK" ] && { echo "ART184B: STOP 备份已存在（$BAK）⇒ 本腿已跑过或现场未确认，先人工看再决定删除（坑 528）"; exit 1; }

# 1) 改前读数：**只数真记录**，空行不算（这是本腿的起点，也是坑 591 的正面处置）
before_rec=$(grep -cE '^[0-9a-f]{64}  [^[:space:]]+$' "$S")
before_line=$(wc -l < "$S")
blank=$(grep -cE '^[[:space:]]*$' "$S")
echo "  改前：$before_line 行 = $before_rec 条真记录 + $blank 条空行/空白行"
[ "$before_rec" = "$WANT_REC" ] \
  || { echo "ART184B: FAIL 真记录数=$before_rec ≠ $WANT_REC ⇒ 清单形状与预期不符，先别压（压空行不是修清单）"; exit 1; }
[ "$before_rec" = $(( before_line - blank )) ] \
  || { echo "ART184B: FAIL $before_line − $blank ≠ $before_rec ⇒ 行分类有漏（既有非记录又非空白的行）"; exit 1; }

cp -p "$S" "$BAK" || { echo "ART184B: FAIL 备份失败"; exit 1; }
[ -s "$BAK" ] || { echo "ART184B: FAIL 备份零字节（坑 536）"; exit 1; }

# 2) 压缩 + 逐条相等自证（"只删空行"必须比"文件变小"强）
grep -vE '^[[:space:]]*$' "$BAK" > "$S.new" || { echo "ART184B: FAIL 压缩失败"; exit 1; }
mv "$S.new" "$S"
after_rec=$(grep -cE '^[0-9a-f]{64}  [^[:space:]]+$' "$S")
after_line=$(wc -l < "$S")
[ "$after_line" = "$after_rec" ] || { echo "ART184B: FAIL 压完仍有 $(( after_line - after_rec )) 条非记录行"; exit 1; }
[ "$after_rec" = "$WANT_REC" ] || { echo "ART184B: FAIL 压完记录数=$after_rec ≠ $WANT_REC ⇒ 删多了"; exit 1; }
if ! diff -u <(grep -vE '^[[:space:]]*$' "$BAK") "$S" > "$O/art184b.diff" 2>&1; then
  echo "ART184B: FAIL 压完的清单与「备份去掉空行」不等（见 $O/art184b.diff）⇒ 不只是空行动了"
  sed -n '1,10p' "$O/art184b.diff" | sed 's/^/    /'; exit 1
fi
echo "  逐条自证：$after_rec 条记录与备份**逐字同序**相等（只差空行）"

# 3) 校验：整份清单必须 still 全过
(cd "$ART" && sha256sum -c SHA256SUMS > "$O/artcheck184b.log" 2>&1) \
  || { echo "ART184B: FAIL 压完校验不过（见 $O/artcheck184b.log）"; exit 1; }
nok=$(grep -cE ': OK$' "$O/artcheck184b.log")
[ "$nok" = "$WANT_REC" ] || { echo "ART184B: FAIL OK 行数=$nok ≠ $WANT_REC ⇒ 有件没被校验到（提取口径或清单又漂了）"; exit 1; }
echo "  sha256sum -c 全过（$nok/$WANT_REC），$after_line 行"

chown zen:zen "$S" "$BAK" "$O/artcheck184b.log" 2>/dev/null
echo "ART184B: OK SHA256SUMS 由 $before_line 行压到 $after_line 行（记录 $after_rec 条逐字未动、校验全过）$(date +%T)"
sed 's/^/  /' "$S"
echo done
