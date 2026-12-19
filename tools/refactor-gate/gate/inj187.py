#!/usr/bin/env python3
# NC-187 注入件（批 184 / 面 realnest185 / 挂账 #155 结转）：把 yaml.cj 的 OrderedMap 支持逐段改坏，验 185A（40 条）会不会红。
#
# 用法：inj187.py <A|B|C|D|E|F|G> <yaml.cj 路径>      （F 即 F′：键逆序，见下）
#
# 七臂分工（前四臂 A/B/C/E 与 D 的锚点和 inj186.py 逐字相同，只是标记换成 NC-187；F/G 是本批新增）：
#   A 删 Marshal 顶层 IsAnyMap 分支      ①
#   B 删 appendMapValue 的 IsAnyMap 分支  ②
#   C 删 appendSeqEntry 的 IsAnyMap 分支  ③
#   D AnyMap 腿改走字典序（丢插入序）      ④
#   E scalarText 兜底不抛                ⑤
#   F AnyMap 腿改走**逆插入序**           ④ —— 本批新臂。为什么不是"灌 HashMap 走桶序"：
#     微探针 `stage/bucketprobe187`（读数 cjtmp/gate/out/bucketprobe.a.log）实测 Cangjie 1.0.6
#     `std.collection.HashMap` 的迭代序**恒等于插入序**（K 腿 9/9 bucket==inserted、R 腿 9/9 反插即整体反序、
#     三趟独立进程逐字一致）⇒ 原设计的 F 臂输出与还原态同形，是**恒等变异**（坑 614），一把没装刀片的锉刀。
#     逆插入序才是"改了方向、必然留下痕迹"的同维变异，且仍只动 ④ 这一维（不碰结构与标量渲染）。
#   G scalarText 的 `Bool` 渲染成 yes/no      ⑥ —— 本批新臂，`marshal.leaf_types` 的靶。
#     **只做 Bool 这一维，不做"Int64 加引号"**：曾设计过同时给 Int64 包引号，但 payload 与 leaf 共用
#     `scalarText`，引号一上 `port` 就成 String、provider 构造整条崩 ⇒ 红集合溢出到 provider.*/chain.*
#     且要预判 parser 的报错形态（推断，坑 611 不容）⇒ 砍掉。而 `Bool`→yes 这一维可以纯静态钉死：
#     `structure.cj:542-557` 的 `decodeBoolValue` 经 `BoolWordOf` 认 YAML 1.1 词（y/yes/on/n/no/off），
#     所以重 marshal→再解析后 `SingMuxOption.Enabled` 仍是 true ⇒ provider.*/chain.* **不红**；
#     只有把 `true` 写进期望串的判据（`marshal.three`）与 leaf_types（文本腿逐字不等 + 类型腿
#     `as Bool` 拿到的是 String）红 ⇒ 期望 2 条，是断言不是预测。
#
# 纪律（照 inj186.py，一条不删）：锚点缺失一律 exit 2（静默注不上却回 0 = 坑 489 的假绿）；
#      注入后必须带 NC-187-<臂> 标记，供 nc187.sh 的 landed() 与还原自证使用；
#      元组访问一律解构绑定 (jk, _) / (xk, xv)，**不写 out[j].0**——Cangjie 解析器在
#      `while (j >= 0 && out[j].0 > x.0)` 处把元组点号读成浮点续读，报 `unclosed delimiter: '('`（NC-186 实踩）。
import sys

ARMS = "ABCDEFG"
MARK = "// NC-187-%s"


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


def count_anchor(src, needle, want, arm):
    n = src.count(needle)
    if n != want:
        raise SystemExit("FATAL %s 臂锚点 %r 命中 %d 次（须恰 %d）" % (arm, needle[:40], n, want))
    return n


def find_branch(lines, first, whole):
    hits = [i for i, l in enumerate(lines) if l.startswith(first) and (whole is None or l.rstrip() == whole)]
    if len(hits) != 1:
        raise SystemExit("FATAL 锚点命中数=%d（须恰 1）：%r" % (len(hits), first))
    return hits[0]


def drop(src, first, whole, arm):
    lines = src.split("\n")
    i = find_branch(lines, first, whole)
    j = block_end(lines, i)
    indent = lines[i][:len(lines[i]) - len(lines[i].lstrip())]
    return "\n".join(lines[:i] + [indent + MARK % arm + ": 删除该分支"] + lines[j + 1:])


SORT_HELPER = """

// NC-187-D 注入件：把 AnyMap 腿的键改成字典序（即"照抄 HashMap 腿的 sortKeys"这一错误修法）。
// 手写插入排序，形状照仓内 yaml.cj 的 sortKeys，不引新 API，免得臂挂在建不上而不是判据红。
private func nc187Sorted(m: Any): Array<(String, Any)> {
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

REV_HELPER = """

// NC-187-F 注入件：把 AnyMap 腿的键改成**逆插入序**（同维变异：仍是插入序信息，只是方向翻转）。
// 为什么不用 HashMap 当变异源：bucketprobe187 实测 HashMap 迭代序==插入序 ⇒ 那是恒等臂（坑 614）。
private func nc187Reversed(m: Any): ArrayList<(String, Any)> {
    let pairs = AnyMapPairs(m)
    let out = ArrayList<(String, Any)>()
    var i: Int64 = pairs.size - 1
    while (i >= 0) {
        out.add(pairs[i])
        i -= 1
    }
    return out
}
"""


def main():
    if len(sys.argv) != 3 or sys.argv[1] not in ARMS:
        raise SystemExit("用法：inj187.py <%s> <yaml.cj>" % ARMS)
    arm, path = sys.argv[1], sys.argv[2]
    src = open(path, encoding="utf-8").read()
    if MARK % arm in src:
        raise SystemExit("FATAL 该臂已注入过（%s 在文件里）⇒ 先还原再来" % (MARK % arm))
    for other in ARMS:
        if other != arm and (MARK % other) in src:
            raise SystemExit("FATAL 文件里已有 NC-187-%s 标记 ⇒ 上一臂没还原干净，先查工作树" % other)
    # D 与 F 共用 ④ 锚点：先断言锚点数，避免"注到一半"的哑臂
    ANY_IT = "    for ((k, v) in AnyMapPairs(m)) {"

    if arm == "A":
        out = drop(src, "    if (IsAnyMap(v)) { //",
                   "    if (IsAnyMap(v)) { // 保序映射（OrderedMap）：按插入序，见 marshalAnyMap", "A")
    elif arm == "B":
        out = drop(src, "    if (IsAnyMap(v)) {", "    if (IsAnyMap(v)) {", "B")
    elif arm == "C":
        out = drop(src, "    if (IsAnyMap(e)) {", "    if (IsAnyMap(e)) {", "C")
    elif arm == "D":
        count_anchor(src, ANY_IT, 2, "D")
        out = src.replace(ANY_IT, "    for ((k, v) in nc187Sorted(m)) { " + MARK % arm) + SORT_HELPER
    elif arm == "F":
        count_anchor(src, ANY_IT, 2, "F")
        out = src.replace(ANY_IT, "    for ((k, v) in nc187Reversed(m)) { " + MARK % arm) + REV_HELPER
    elif arm == "E":
        old = '    throw IllegalArgumentException("yaml marshal: unsupported type")'
        count_anchor(src, old, 1, "E")
        out = src.replace(old, "    " + MARK % arm + ": 兜底不抛，回占位文本\n    return \"<opaque>\"")
    else:  # G —— 只动 Bool 渲染（单维，理由见文件头）
        b_true = '            return "true"'
        b_false = '        return "false"'
        count_anchor(src, b_true, 1, "G")
        count_anchor(src, b_false, 1, "G")
        out = (src.replace(b_true, '            return "yes" ' + MARK % arm)
                  .replace(b_false, '        return "no" ' + MARK % arm))

    if MARK % arm not in out:
        raise SystemExit("FATAL 注入后标记丢失")
    open(path, "w", encoding="utf-8").write(out)
    print("injected arm %s -> %s" % (arm, path))


main()
