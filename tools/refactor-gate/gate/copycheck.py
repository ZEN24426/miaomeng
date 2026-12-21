"""cp -al 副本的完整性对撞（坑 693 / 挂账 #211）。

`cp -al` 的返回码只覆盖"整体失败"。批 194 实测：root 用编辑器改过产品树 ⇒ `protected_hardlinks=1`
下 zen 侧硬链**单件**被拒（rc=1 + stderr "Operation not permitted"，而旧版把返回值丢了）⇒ 副本
静默少一件（真树 482 / 副本 481，少的正是 transport.cj 的 25 个 `.lock()` 与 12 条下标写站点）。
后果不是"某条臂红"，而是**整腿的臂账作废**：诱饵臂的 removed 反常下降、注入臂的期望串没落点，
四条臂集体错判却全程零红痕。

四件 NC 对照（nc188/nc189/nc190/nc191）此前各抄一遍这套判断（nc188 有、其余三件只检 rc）
⇒ 本件把尺收到一处（坑 640：词法/口径唯一），调用方只负责把自己的 `cp -al` 跑完再交两边根目录。
"""
import os
import pwd


def files(root):
    """root 之下的相对路径集合（尺名=nfiles，坑 655）。含符号链接与硬链，不含目录本身。"""
    return {os.path.relpath(os.path.join(d, f), root)
            for d, _, fs in os.walk(root) for f in fs}


def check(src_root, copy_root):
    """对撞真树 src 与副本 src；集合不等即 FATAL。返回件数（调用方可拿去印带尺名的判定串）。"""
    a, b = files(src_root), files(copy_root)
    if not a:
        raise SystemExit(f"FATAL 真树侧 {src_root} 现取 0 件 ⇒ 这把尺空转，没资格给副本记绿（坑 646）")
    if a != b:
        miss = sorted(a - b)
        extra = sorted(b - a)
        own = " ".join("%s(%s)" % (m, pwd.getpwuid(
            os.stat(os.path.join(src_root, m)).st_uid).pw_name) for m in miss[:5])
        raise SystemExit(
            f"FATAL cp -al 副本与真树不同树（坑 693）真树 {len(a)} 件 / 副本 {len(b)} 件 "
            f"⇒ 缺 {len(miss)} 件 [{own or '属主未取到'}] 多 {len(extra)} 件 "
            f"[{' '.join(extra[:5])}]：属主非 zen 时 protected_hardlinks 拦硬链 ⇒ 臂账作废，"
            f"先 chown zen:zen 再跑（勿动 .git）")
    return len(a)
