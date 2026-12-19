#!/usr/bin/env python3
"""NC-smux184 注入件：把批 181（#36/#147）修好的两处 `IsAnyMap` 判定各改坏一次，四臂。

动两件（与 nc183 的"三件备份"同理，漏一件会在还原环节留下注入态）：
  P = src/adapter/parser.cj            （smux 包装分支）
  Q = src/adapter/provider/parser.cj   （override-expr 前置拦截）

臂 A（主缺口回退）：P 的 `utils.IsAnyMap(...)` 改回旧的硬 cast
  -> 真 YAML 的 OrderedMap 又变 None => 静默不包装 => 红 [chain.smux, enabled.smux, enabled.udp]
臂 B（第二缺口回退）：Q 的 `utils.IsAnyMap(...)` 改回 `is HashMap<String, Any>`
  -> override-expr 拦截从不触发 => 红 [provider.expr_msg, provider.expr_throws]
臂 C（证"测的是包装接线，不是字段解析"）：P 的 `if (sopt.Enabled)` 强置恒假
  -> 红集合同 A；若 A 红而 C 不红，说明面只在读 enabled 字段、没验 NewSingMux 真被接上
臂 D（证 IsAnyMap 早退有牙）：P 去掉 IsAnyMap 判定，任何形态都送进 Decode
  -> 期望 `smux: "yes"` 标量臂报错 => 红 [scalar.noerr, scalar.smux]
  （若 D 全绿，说明 toHashMap 对非 map 静默给空表，则该早退在本面上无判据可守 —— 要照实记账，别记绿）

用法：inj_smux184.py <A|B|C|D|restore>   （restore 从 out/src_smux184.bak/ 逐字节还原两件）
"""
import os
import shutil
import sys

P = "/home/zen/MiaoMeng/miaomeng/src/adapter/parser.cj"
Q = "/home/zen/MiaoMeng/miaomeng/src/adapter/provider/parser.cj"
BAK = "/home/zen/cjtmp/gate/out/src_smux184.bak"

# ---- 锚点（命中数必须恰为 1，否则拒绝注入：现场与本文不一致时硬改会改错地方）----
P_GUARD = "    if (smuxRaw.isSome() && utils.IsAnyMap(smuxRaw.getOrThrow())) {\n"
P_HARD = ("    if (smuxRaw.isSome() && (smuxRaw.getOrThrow() as HashMap<String, Any>).isSome()) {\n"
          "        // NC184A: 回退成旧硬 cast（OrderedMap 恒 None）\n")
P_ENABLED = "        if (sopt.Enabled) {\n"
P_ENABLED_BAD = "        if (false && sopt.Enabled) { // NC184C: 包装接线断开\n"
P_UNGUARDED = ("    if (smuxRaw.isSome()) {\n"
               "        // NC184D: IsAnyMap 早退被摘掉，任意形态直进 Decode\n")
Q_GUARD = "    if (ovRaw.isSome() && utils.IsAnyMap(ovRaw.getOrThrow())\n"
Q_HARD = ("    if (ovRaw.isSome() && ovRaw.getOrThrow() is HashMap<String, Any>\n"
          "        && (ovRaw.getOrThrow() as HashMap<String, Any>).getOrThrow().contains(\"override-expr\")) {\n"
          "        // NC184B: 回退成旧 is HashMap（OrderedMap 恒 false）\n")
# Q 原体的第二行（用于臂 B 的两行整块替换）
Q_PAIR = ("    if (ovRaw.isSome() && utils.IsAnyMap(ovRaw.getOrThrow())\n"
          "        && utils.AnyMapContains(ovRaw.getOrThrow(), \"override-expr\")) {\n")


def die(msg):
    print(f"FATAL(inj_smux184) {msg}")
    sys.exit(1)


def sub1(text, anchor, repl, label):
    n = text.count(anchor)
    if n != 1:
        die(f"{label} 锚点命中 {n} 次（期望恰 1）⇒ 现场与本文不一致，别硬改")
    return text.replace(anchor, repl)


def main():
    if len(sys.argv) != 2 or sys.argv[1] not in ("A", "B", "C", "D", "restore"):
        die("用法：inj_smux184.py <A|B|C|D|restore>")
    mode = sys.argv[1]
    if mode == "restore":
        for f in (P, Q):
            src = os.path.join(BAK, os.path.basename(os.path.dirname(f)) + "_" + os.path.basename(f))
            if not os.path.isfile(src):
                die(f"备份缺失 {src} ⇒ 不许 restore（否则等于把注入态留在树上）")
            shutil.copyfile(src, f)
        print("inj_smux184: restored")
        return
    tp = open(P, encoding="utf-8").read()
    tq = open(Q, encoding="utf-8").read()
    if "NC184" in tp or "NC184" in tq:
        die("目标件里已有 NC184 标记 ⇒ 上一臂没还原，拒绝叠加注入")
    if mode == "A":
        tp = sub1(tp, P_GUARD, P_HARD, "A/P 判定")
    elif mode == "C":
        tp = sub1(tp, P_ENABLED, P_ENABLED_BAD, "C/P Enabled")
    elif mode == "D":
        tp = sub1(tp, P_GUARD, P_UNGUARDED, "D/P 判定")
    else:
        tq = sub1(tq, Q_PAIR, Q_HARD, "B/Q 判定")
    open(P, "w", encoding="utf-8").write(tp)
    open(Q, "w", encoding="utf-8").write(tq)
    print(f"inj_smux184: arm {mode} injected")


main()
