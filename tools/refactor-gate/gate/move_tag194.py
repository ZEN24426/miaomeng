#!/usr/bin/env python3
"""#71-B 处置件：把序列化注解 `Tag` 从 schema 包（mihomo.common.json）搬到契约层新包
（mihomo.common.tag）。这是**类型词汇归位**，不是改判 map——文件真的挪、import 真的改。

为什么是 Tag 先做（而不是 listener.config 的 16 条）：
  * edges71.py 实测：越界 93 行里 **45 行只为一个 5 行的注解类**（`import mihomo.common.json.Tag`），
    占越界行数的 48 %；Tag 零出边（它只依赖 std 的 @Annotation），搬到哪一层都不新增环。
  * 注解类的语义本就是"两侧共同词汇"：marshal.cj:297 与 structure.cj:196 各自 findAnnotation<Tag>()，
    数据面 56 件用它贴字段名 —— 把它算进 schema 才是当初的归类失误。

用法：
  move_tag194.py <repo_root> [--dry]      dry 只报将要改的件数/行数，不落盘
落点纪律（坑 656）：第一动作印出 <repo_root> 并断言它不是主仓（主仓必须由人工确认后才动）。
"""
import io
import os
import re
import sys

TAG_BLOCK = """@Annotation
public class Tag {
    public let value: String

    public const init(value: String) {
        this.value = value
    }
}

"""
NEW_PKG = "mihomo.common.tag"
NEW_DIR = "src/common/tag"
NEW_FILE = os.path.join(NEW_DIR, "tag.cj")
OLD_BARE = "import mihomo.common.json.Tag"
NEW_BARE = "import %s.Tag" % NEW_PKG
RE_BRACED = re.compile(r"^import mihomo\.common\.json\.\{([^}]*)\}\s*$")


def main():
    if len(sys.argv) < 2:
        sys.exit("FATAL：要传 repo_root")
    root = os.path.abspath(sys.argv[1])
    dry = "--dry" in sys.argv[2:]
    print("[MOVE-TAG] 落点 repo_root=%s（dry=%s）" % (root, dry))
    if root == "/home/zen/MiaoMeng/miaomeng" and not dry:
        if os.environ.get("MOVE_TAG194_INTREE") != "1":
            sys.exit("FATAL：落点是主仓 ⇒ 必须显式 MOVE_TAG194_INTREE=1 才允许改（坑 528/656）")
        print("[MOVE-TAG] 注意：**这是主仓改动**（MOVE_TAG194_INTREE=1 已确认）")
    jp = os.path.join(root, "src/common/json/json.cj")
    mp = os.path.join(root, "src/common/json/marshal.cj")
    sp = os.path.join(root, "src/common/structure/structure.cj")
    for p in (jp, mp, sp):
        if not os.path.isfile(p):
            sys.exit("FATAL：缺锚件 %s ⇒ root 传错" % p)
    if os.path.exists(os.path.join(root, NEW_FILE)):
        sys.exit("FATAL：%s 已存在 ⇒ 本件不幂等，拒绝重跑（先手工确认落点状态）" % NEW_FILE)

    jtext = io.open(jp, encoding="utf-8").read()
    if jtext.count(TAG_BLOCK) != 1:
        sys.exit("FATAL：json.cj 里 Tag 定义块命中 %d 次（必须恰 1）⇒ 形状漂了，锚作废"
                 % jtext.count(TAG_BLOCK))

    bare_files, braced_files = [], []
    for dp, _dn, fns in os.walk(os.path.join(root, "src")):
        for fn in sorted(fns):
            if not fn.endswith(".cj"):
                continue
            p = os.path.join(dp, fn)
            t = io.open(p, encoding="utf-8").read()
            n_bare = t.count(OLD_BARE)
            n_br = sum(1 for l in t.splitlines()
                       if RE_BRACED.match(l)
                       and re.search(r"(^|,)Tag(,|$)", RE_BRACED.match(l).group(1).replace(" ", "")))
            if n_bare:
                bare_files.append((p, n_bare))
            if n_br:
                braced_files.append((p, n_br))
    if not bare_files:
        sys.exit("FATAL：现扫零件引 mihomo.common.json.Tag ⇒ 尺子没落点（坑 638）")
    # 两把尺交叉（坑 653：探针自己写错会**静默报 0**，首版的大括号正则就是这样漏掉 structure.cj 的）
    loose = set()
    for dp, _dn, fns in os.walk(os.path.join(root, "src")):
        for fn in fns:
            if not fn.endswith(".cj"):
                continue
            for l in io.open(os.path.join(dp, fn), encoding="utf-8"):
                if l.startswith("import mihomo.common.json") and re.search(r"\bTag\b", l):
                    loose.add(os.path.join(dp, fn))
                    break
    strict = {p for p, _n in bare_files} | {p for p, _n in braced_files}
    if loose != strict:
        sys.exit("FATAL：两把尺不一致 宽松 %d 件 / 严格 %d 件，差集 %s ⇒ 严格尺漏形（坑 653）"
                 % (len(loose), len(strict), sorted(os.path.relpath(x, root) for x in loose ^ strict)[:4]))
    print("[MOVE-TAG] 裸引 Tag 的件 %d（行数 %d）；大括号并入 Tag 的件 %d（%s）"
          % (len(bare_files), sum(n for _p, n in bare_files), len(braced_files),
             ", ".join(os.path.relpath(p, root) for p, _n in braced_files)))
    if dry:
        return

    # 1) 新包文件
    os.makedirs(os.path.join(root, NEW_DIR), exist_ok=True)
    io.open(os.path.join(root, NEW_FILE), "w", encoding="utf-8").write(
        "package %s\n\n%s" % (NEW_PKG, TAG_BLOCK.rstrip("\n") + "\n"))

    # 2) json.cj：摘掉定义（它自己不引用 Tag）
    io.open(jp, "w", encoding="utf-8").write(jtext.replace(TAG_BLOCK, "", 1))

    # 3) marshal.cj：同包可见 ⇒ 变成显式 import
    mtext = io.open(mp, encoding="utf-8").read()
    if "findAnnotation<Tag>" not in mtext:
        sys.exit("FATAL：marshal.cj 里没有 findAnnotation<Tag> ⇒ 本件的前提（跨包读取点）不成立")
    if "\n%s\n" % NEW_BARE in mtext:
        sys.exit("FATAL：marshal.cj 已有新 import（不该）")
    ml = mtext.splitlines(True)
    pi = next(i for i, l in enumerate(ml) if l.startswith("package "))
    ni = next((i for i in range(pi + 1, len(ml)) if ml[i].startswith("import ")), pi + 1)
    ml.insert(ni, NEW_BARE + "\n")
    io.open(mp, "w", encoding="utf-8").write("".join(ml))

    # 4) 大括号并入式 import：从 braces 里摘掉 Tag，另起一行显式 import
    for p, _n in braced_files:
        t = io.open(p, encoding="utf-8").read()
        ls = t.splitlines(True)
        for i, l in enumerate(ls):
            m = RE_BRACED.match(l.rstrip("\n"))
            if not m:
                continue
            names = [x.strip() for x in m.group(1).split(",") if x.strip()]
            if "Tag" not in names:
                continue
            left = [x for x in names if x != "Tag"]
            ls[i] = ("import mihomo.common.json.{%s}\n" % ", ".join(left)) if left else None
            if ls[i] is None:
                ls[i] = ""
            ls.insert(i + (1 if left else 0), NEW_BARE + "\n")
            break
        io.open(p, "w", encoding="utf-8").write("".join(ls))

    # 5) 裸引改写
    for p, _n in bare_files:
        t = io.open(p, encoding="utf-8").read()
        io.open(p, "w", encoding="utf-8").write(t.replace(OLD_BARE, NEW_BARE))

    # 6) 收尾自证：主仓 src 里不得再有任何 mihomo.common.json.Tag 的引用
    left = []
    for dp, _dn, fns in os.walk(os.path.join(root, "src")):
        for fn in fns:
            if not fn.endswith(".cj"):
                continue
            p = os.path.join(dp, fn)
            t = io.open(p, encoding="utf-8").read()
            if "mihomo.common.json.Tag" in t or re.search(
                    r"^import mihomo\.common\.json\.\{[^}]*\bTag\b[^}]*\}$", t, re.M):
                left.append(os.path.relpath(p, root))
    if left:
        sys.exit("FATAL：改后仍剩 %d 件引旧包 Tag（%s）" % (len(left), left[:4]))
    if io.open(jp, encoding="utf-8").read().count("class Tag"):
        sys.exit("FATAL：json.cj 里还留着 class Tag ⇒ 两处定义，编译必炸")
    print("[MOVE-TAG] 完成：新建 %s；改 %d 件（裸引 %d + 大括号 %d + marshal 1）；旧包引用残留 0"
          % (NEW_FILE, len(bare_files) + len(braced_files) + 1, len(bare_files), len(braced_files)))


if __name__ == "__main__":
    main()
