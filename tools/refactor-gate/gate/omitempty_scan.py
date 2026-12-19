"""#141 的站点清单（只读扫描，不改任何件）：把"omitempty 打在 isEmptyValue 白名单之外的类型上"逐条列出来。

尺子取自 `src/common/json/marshal.cj:529-581` 的 `isEmptyValue`：它是**白名单**，
落不到任何一条 `if` 就 `return false` ⇒ 该字段的键**永远照写**，`omitempty` 是装饰而非判据（坑 570）。
白名单（按 qn 逐字比较）：
    String / Bool / Int64 Int32 Int16 Int8 / UInt64 UInt32 UInt16 UInt8 / Float64 Float32
    mihomo.common.json.JsonNull
    前缀 std.collection.ArrayList< / std.collection.HashSet< / std.collection.HashMap<
    前缀 mihomo.common.structure.OptVal<
⇒ 不在表上的常见形状：`Array<T>`、`Option<T>`、`TreeMap`/`ArrayMap`/`HashSet` 之外的集合、枚举、任何生产类。

写法上的两个坑，别把统计做歪：
  ① tag 在**上一行**（`@Tag["x,omitempty"]` 后跟 `public var X: T = ...`）⇒ 必须按"tag 行 + 首个字段行"配对，
     按整文件 grep 计数会把 struct 级 tag 与注释里的字面量一起算进去；
  ② 类型名取自字段声明，不是 tag ⇒ 同一 tag 行里既有 `omitempty` 又有 `string` 之类的组合要照收。

输出：/home/zen/cjtmp/gate/out/omitempty141.tsv（file<TAB>line<TAB>field<TAB>type<TAB>verdict）
     verdict = NEVER_EFFECTIVE（白名单外）/ EFFECTIVE（白名单内）
"""
import os
import re

ROOT = "/home/zen/MiaoMeng/miaomeng/src"
OUT = "/home/zen/cjtmp/gate/out/omitempty141.tsv"
BARE = {
    "String", "Bool", "Int64", "Int32", "Int16", "Int8",
    "UInt64", "UInt32", "UInt16", "UInt8", "Float64", "Float32",
    "mihomo.common.json.JsonNull",
}
PREFIX = (
    "std.collection.ArrayList<", "std.collection.HashSet<", "std.collection.HashMap<",
    "mihomo.common.structure.OptVal<",
)
TAG = re.compile(r'@Tag\["([^"]*omitempty[^"]*)"\]')
FIELD = re.compile(r'^\s*(?:public\s+|private\s+|protected\s+)?(?:var|let)\s+(\w+)\s*:\s*([A-Za-z_][\w.]*)\s*(<)?')

# 声明处写的是**简单名**（`ArrayList<Int64>`），而 isEmptyValue 比的是**全限定名**
# （`std.collection.ArrayList<`）⇒ 直接拿简单名去比前缀会整批误判成"永不生效"。
# 首跑就踩了这条：99 里有 59 处是 ArrayList(30)/OptVal(16)/HashMap(13) ⇒ 先补这层映射再算。
SIMPLE = {
    "ArrayList": "std.collection.ArrayList<",
    "HashSet": "std.collection.HashSet<",
    "HashMap": "std.collection.HashMap<",
    "OptVal": "mihomo.common.structure.OptVal<",
    "JsonNull": "mihomo.common.json.JsonNull",
}
# 白名单里没有的泛型/类型形状（`Option`、`Array`、`ArrayMap`、`TreeSet`、任何生产类）⇒ 永不判空。
rows = []
for dirpath, _, names in os.walk(ROOT):
    for n in sorted(names):
        if not n.endswith('.cj'):
            continue
        p = os.path.join(dirpath, n)
        lines = open(p, encoding='utf-8', errors='replace').read().split('\n')
        for i, line in enumerate(lines):
            m = TAG.search(line)
            if not m:
                continue
            f = t = None
            for j in range(i + 1, min(i + 6, len(lines))):
                fm = FIELD.match(lines[j])
                if fm:
                    f, t, gt = fm.group(1), fm.group(2), fm.group(3)
                    break
            if f is None:
                rows.append((os.path.relpath(p, ROOT), i + 1, '?', '?', 'UNPAIRED'))
                continue
            bare_qn = SIMPLE.get(t, t) + ('<' if gt else '')
            eff = t in BARE or bare_qn in BARE or bare_qn.startswith(PREFIX)
            rows.append((os.path.relpath(p, ROOT), i + 1, f, t,
                         'EFFECTIVE' if eff else 'NEVER_EFFECTIVE'))

with open(OUT, 'w', encoding='utf-8') as fh:
    for r in rows:
        fh.write('\t'.join(str(x) for x in r) + '\n')

tot = len(rows)
never = [r for r in rows if r[4] == 'NEVER_EFFECTIVE']
unp = [r for r in rows if r[4] == 'UNPAIRED']
print('omitempty 站点总数=%d，白名单内=%d，白名单外(永不生效)=%d，未配对=%d'
      % (tot, tot - len(never) - len(unp), len(never), len(unp)))
print('表已落 %s' % OUT)
by = {}
for r in never:
    by[r[3]] = by.get(r[3], 0) + 1
for t, c in sorted(by.items(), key=lambda kv: (-kv[1], kv[0]))[:18]:
    print('  %-38s %d' % (t, c))
