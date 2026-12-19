#!/usr/bin/env python3
# NC-186 注入件（批 183 / 面 realnest185）：把 yaml.cj 的 OrderedMap 支持逐段改坏，验 185A 会不会红。
#
# 用法：inj186.py <A|B|C|D|E> <yaml.cj 路径>
# 五臂各拔一段"修进去的形状"，红集合互不覆盖（口径见 nc186.sh 的 arm_set 注释与 records/REALNEST-185.md §五；
# 下面的条数是**逐条读 39 判据推导**出来的，坑 611：首跑曾按印象写成 2/13/4，实测 4/11/5 后回头才发现推错在哪）：
#   A 删 Marshal 顶层分支   → marshal.order / empty_top / twin_scalar / twin_quote，共 4 条
#     （twin_* 断的是"顶层 OrderedMap 与顶层 HashMap 输出逐字相同"，所以顶层腿一掉它们必红）
#   B 删 appendMapValue 分支 → 嵌套形状 5（nested_order/nested_empty/three/quote_has/roundtrip）
#     + provider.inline_* 3 + chain.* 3，共 11 条；twin_* 不在此列（它们的 OrderedMap 在顶层，不经嵌套腿）
#   C 删 appendSeqEntry 分支 → seq_onekey / seq_empty / seq_inline / three / roundtrip，共 5 条
#     （roundtrip 用 rootD，里面有 ArrayList→OrderedMap 一条腿，所以 B 和 C 都会让它红）
#   D 让 AnyMap 腿走字典序   → order / nested_order / seq_inline / three，共 4 条（纯推导值，首跑注入件建不起来未实测）
#     twin_* 与 quote_has 的键是按升序灌的 ⇒ 插入序==字典序 ⇒ 它们抓不到 D，别指望它们替 D 作证
#   E scalarText 兜底不抛    → 只红 marshal.unsup_top / unsup_nested（证明没把不支持类型一起吞掉）
#
# 纪律：锚点缺失一律 exit 2（不许静默注不上却回 0，那是坑 489 的假绿）；注入后必须带 NC-186-<臂> 标记，
#      供 nc186.sh 的 landed() 与还原自证使用。
import sys

MARK = "// NC-186-%s"


def block_end(lines, i):
    depth = 0
    j = i
    while j < len(lines):
        depth += lines[j].count("{") - lines[j].count("}")
        if depth == 0:
            return j
        if depth < 0:
            raise SystemExit("FATAL 锚点花括号不平衡（注入件看不懂这段形状，须人工核对）")
        j += 1
    raise SystemExit("FATAL 锚点之后没有闭合花括号")


def find_branch(lines, first, whole):
    hits = []
    for i, l in enumerate(lines):
        if not l.startswith(first):
            continue
        if whole is not None and l.rstrip() != whole:
            continue
        hits.append(i)
    if len(hits) != 1:
        raise SystemExit("FATAL 锚点命中数=%d（须恰 1）：%r" % (len(hits), first))
    return hits[0]


def drop(src, first, whole, arm):
    lines = src.split("\n")
    i = find_branch(lines, first, whole)
    j = block_end(lines, i)
    indent = lines[i][:len(lines[i]) - len(lines[i].lstrip())]
    return "\n".join(lines[:i] + [indent + MARK % arm + ": 删除该分支"] + lines[j + 1:])


def main():
    if len(sys.argv) != 3 or sys.argv[1] not in "ABCDE":
        raise SystemExit("用法：inj186.py <A|B|C|D|E> <yaml.cj>")
    arm, path = sys.argv[1], sys.argv[2]
    src = open(path, encoding="utf-8").read()
    if MARK % arm in src:
        raise SystemExit("FATAL 该臂已注入过（%s 在文件里）⇒ 先还原再来" % (MARK % arm))

    if arm == "A":
        out = drop(src, "    if (IsAnyMap(v)) { //",
                   "    if (IsAnyMap(v)) { // 保序映射（OrderedMap）：按插入序，见 marshalAnyMap", "A")
    elif arm == "B":
        out = drop(src, "    if (IsAnyMap(v)) {", "    if (IsAnyMap(v)) {", "B")
    elif arm == "C":
        out = drop(src, "    if (IsAnyMap(e)) {", "    if (IsAnyMap(e)) {", "C")
    elif arm == "D":
        n = src.count("    for ((k, v) in AnyMapPairs(m)) {")
        if n != 2:
            raise SystemExit("FATAL AnyMapPairs 迭代锚点数=%d（须恰 2：marshalAnyMap 与 marshalAnyMapInline）" % n)
        out = src.replace("    for ((k, v) in AnyMapPairs(m)) {",
                          "    for ((k, v) in nc186Sorted(m)) { " + MARK % arm)
        out += """

// NC-186-D 注入件：把 AnyMap 腿的键改成字典序（即"照抄 HashMap 腿的 sortKeys"这一错误修法）。
// 排序用仓内既有形状（yaml.cj 的 sortKeys 就是手写插入排序），不引新 API，免得臂挂在建上而非判据红。
// 键比较一律走解构绑定 (jk, _) / (xk, xv)，**不写 out[j].0**：Cangjie 解析器在
// `while (j >= 0 && out[j].0 > x.0)` 这种位置上把元组点号读成浮点续读，报
// `unclosed delimiter: '('`（NC-186 首跑的 D 臂就是这样 BUILD-FAIL 的，实踩 yaml.cj:2101:32）。
private func nc186Sorted(m: Any): Array<(String, Any)> {
    let out = AnyMapPairs(m)
    let n = out.size
    var i: Int64 = 1
    while (i < n) {
        let (xk, xv) = out[i]
        var j: Int64 = i - 1
        var go = true
        while (j >= 0 && go) {
            let (jk, _) = out[j]
            if (jk > xk) {
                out[j + 1] = out[j]
                j -= 1
            } else {
                go = false
            }
        }
        out[j + 1] = (xk, xv)
        i += 1
    }
    return out
}
"""
    else:
        old = '    throw IllegalArgumentException("yaml marshal: unsupported type")'
        if src.count(old) != 1:
            raise SystemExit("FATAL scalarText 末尾的 throw 锚点数≠ 1")
        out = src.replace(old, "    " + MARK % arm + ": 兜底不抛，回占位文本\n    return \"<opaque>\"")

    if MARK % arm not in out:
        raise SystemExit("FATAL 注入后标记丢失")
    open(path, "w", encoding="utf-8").write(out)
    print("injected arm %s -> %s" % (arm, path))


main()
