#!/usr/bin/env python3
"""gen198face：把 vec198.json 编成 verify 面 `t_hostkey198.cj`（挂账 #205，批 195 / 面 198A）。

为什么要生成器而不是手写这张表：判据里绝大多数条是**外部签名的十六进制向量**
（条数由 `len(rows)` 现取，注释与打印都不得写死），
手抄一位就静默改变被测内容（且大概率抄成"reject 变 accept"以外的第三种错——解码后 blob
长度对不上，红因难查）。生成器保证面里的串与 vec198.json **逐字节同源**，并在文件头
把两侧 sha12 都钉上（尺名=出处，坑 655）。

产出口径（面形制沿用 t_sshsess197.cj）：`public func tHostKey198(): Unit` + 行首 `check(`。
"""
import hashlib
import json
import os
import subprocess
import sys

GATE = os.path.dirname(os.path.abspath(__file__))
SRC = sys.argv[1] if len(sys.argv) > 1 else os.path.join(GATE, "work198", "vec198.json")
DST = sys.argv[2] if len(sys.argv) > 2 else "/home/zen/MiaoMeng/verify/src/t_hostkey198.cj"
# 出处尺由 vec198.py 现取，不写死：写死的 sha 换尺时会静默留在面头，
# 于是"面 ↔ 尺"的归因链断在自己手里（坑 700 同族：基数/出处账必须与构造同源）。
VECRULER = hashlib.sha256(open(os.path.join(GATE, "vec198.py"), "rb").read()).hexdigest()[:12]

vec = json.load(open(SRC))
rows = vec["vectors"]
datas = sorted({r["data"] for r in rows})
didx = {d: i for i, d in enumerate(datas)}
grp = {}
for r in rows:
    grp[r["group"]] = grp.get(r["group"], 0) + 1
n_accept = sum(1 for r in rows if r["want"] == "accept")
n_reject = len(rows) - n_accept
names = [r["name"] for r in rows]
assert len(set(names)) == len(names), "向量名重复 ⇒ 表自洽判据会失去意义"
gsum = sum(grp.values())
assert gsum == len(rows), f"分组计数 {gsum} != 总条数 {len(rows)}"
TOTAL = len(rows) + 5            # 向量 len(rows) + 3 前提 + 2 表自洽
GROUPS = "/".join(str(grp[k]) for k in ("ed25519", "rsa", "ecdsa", "parse"))

vecsha = hashlib.sha256(open(SRC, "rb").read()).hexdigest()[:12]

L = []
w = L.append
w("package verify")
w("")
w("// t_hostkey198.cj —— 批 195（挂账 #205）SSH 出站 KEX_ECDH_REPLY 主机密钥**验签**的行为面。")
w("//")
w("// #205 的缺陷是 fail-open：旧实现把签名解析完就丢（transport.cj 旧 `let _sig = rc.str()`），")
w("// 于是 HostKey 配置只在\"服务端恰好返回同一张 host key\"时起作用，换密钥的 MITM 畅通无阻。")
w("// 本批补上 VerifyHostKey（ssh-ed25519 / ssh-rsa / rsa-sha2-256 / rsa-sha2-512 / ecdsa-*），")
w("// 并把调用点搬到 HostKey 比对**之前**且无条件执行（对齐 x/crypto/ssh 的 verifySignature）。")
w("//")
w("// 向量为什么必须是外部生成（本文件由 gate/gen198face.py 从 vec198.json 编出，勿手改）：")
w("//   我方只有签名侧 FFI（key.cj 的 Ed25519Sign）。若面里用 Ed25519Sign 造正例，验签实现")
w("//   若和签名实现犯同一个错，正例照样绿 ⇒ 恒真的\"自证\"。这里全部由 **openssl 4.1.1 签、")
w("//   我方验**，RSA/ECDSA 的 SPKI 也由 openssl 生成、我方只从 SSH blob 重建 ⇒ %d 条正例通过" % n_accept)
w("//   同时证伪\"DER 重建写错\"这一整类缺陷（坑 489：绿必须带牙）。")
w("//   出处尺（sha256-12）：vec198.py %s / vec198.json %s。" % (VECRULER, vecsha))
w("//")
w("// 判据形状（六组尺 = 前提 3 / 向量 %s / 表自洽 2，总 %d 条）：" % (GROUPS, TOTAL))
w("//   · %d 条向量 = %d 条 accept（外部签名）+ %d 条 reject（篡改签名/篡改 H/截断/尾部残料/"
  % (len(rows), n_accept, n_reject))
w("//     算法与类型不符/曲线 identifier 自相矛盾/未支持类型/结构畸形）；")
w("//   · bindH.* 单列一类：把 H 末位翻一位后**%d 条正例必须全体转拒**——原表只对 ed25519/rsa"
  % n_accept)
w("//     有 tamper_data，若实现第三实参传错（不传 H 而传别物）正例仍绿，这一类就是钉住它的；")
w("//   · 三条前提各自独立：unhex 自证（解码器错了整表都在验错字节）、空入参必须拒（不依赖")
w("//     向量表的最小落点，防函数被替换成恒 None）、accept/reject 由表实测计数；")
w("//   · 两条表自洽：行数与**去重后行数**都必须是 %d（复制粘贴重复行会让\"缺一种攻击\"遮成绿）。"
  % len(rows))
w("")
w("import mihomo.transport.ssh.VerifyHostKey")
w("")
w("// 自带一份 hex 解码：verify 包里 t_reality150e.cj 的 unhex 是同包私有件，")
w("// 跨文件借用等于把本面的成立性挂在别的面身上（改名即静默失效），故独立一份并自证。")
w("func hkUnhex(s: String): Array<Byte> {")
w("    let b = s.toArray()")
w("    let out = Array<Byte>(b.size / 2, repeat: UInt8(0))")
w("    var i = 0")
w("    while (i < b.size) {")
w("        out[i / 2] = UInt8((hkNib(b[i]) << 4) | hkNib(b[i + 1]))")
w("        i = i + 2")
w("    }")
w("    return out")
w("}")
w("")
w("func hkNib(c: Byte): Int64 {")
w("    let v = Int64(c)")
w("    if (v >= 48 && v <= 57) { return v - 48 }")
w("    if (v >= 97 && v <= 102) { return v - 87 }")
w("    return v - 55")
w("}")
w("")
w("class HkVec {")
w("    let name: String")
w("    let group: String")
w("    let host: String")
w("    let sig: String")
w("    let di: Int64")
w("    let wantAccept: Bool")
w("")
w("    init(name: String, group: String, host: String, sig: String, di: Int64, wantAccept: Bool) {")
w("        this.name = name")
w("        this.group = group")
w("        this.host = host")
w("        this.sig = sig")
w("        this.di = di")
w("        this.wantAccept = wantAccept")
w("    }")
w("}")
w("")
w("// 握手散列 H 的取值集合（同一份 H 被多条向量共用 ⇒ 去重存，避免 %d 行各抄一遍）。" % len(rows))
w("let HK_DATAS = [")
for i, d in enumerate(datas):
    w('    "%s"' % d + ("," if i < len(datas) - 1 else ""))
w("]")
w("")
w("let HK_ROWS = [")
for i, r in enumerate(rows):
    tail = "," if i < len(rows) - 1 else ""
    w('    HkVec("%s", "%s", "%s", "%s", %d, %s)%s'
      % (r["name"], r["group"], r["host"], r["sig"], didx[r["data"]],
         "true" if r["want"] == "accept" else "false", tail))
w("]")
w("")
w("func hkGroupSize(g: String): Int64 {")
w("    var n: Int64 = 0")
w("    for (v in HK_ROWS) {")
w("        if (v.group == g) { n += 1 }")
w("    }")
w("    return n")
w("}")
w("")
w("func hkAcceptSize(): Int64 {")
w("    var n: Int64 = 0")
w("    for (v in HK_ROWS) {")
w("        if (v.wantAccept) { n += 1 }")
w("    }")
w("    return n")
w("}")
w("")
w("func hkDistinctNames(): Int64 {")
w("    var n: Int64 = 0")
w("    for (i in 0..HK_ROWS.size) {")
w("        var dup = false")
w("        for (j in 0..i) {")
w("            if (HK_ROWS[j].name == HK_ROWS[i].name) { dup = true }")
w("        }")
w("        if (!dup) { n += 1 }")
w("    }")
w("    return n")
w("}")
w("")
w("public func tHostKey198(): Unit {")
w("    // ===== 组一：前提（3 条）=====")
w("    // 解码器自证：已知串逐字节对拍（含 0x80 以上，钉住 UInt8 回绕而非符号扩展）。")
w("    let probe = hkUnhex(\"00ff8a7f\")")
w("    check(\"hk198/unhex.roundtrip\",")
w("        probe.size == 4 && probe[0] == UInt8(0) && probe[1] == UInt8(0xff) &&")
w("        probe[2] == UInt8(0x8a) && probe[3] == UInt8(0x7f), true)")
w("    // 空入参必须拒：不依赖向量表的最小落点——若 VerifyHostKey 被替换成恒返回 None")
w("    // （例如误删主体只留 `return None`），整表 %d 条会一起红，但这一条保证**至少一条**红。" % len(rows))
w("    let empty = Array<Byte>(0, repeat: UInt8(0))")
w("    check(\"hk198/empty.reject\",")
w("        VerifyHostKey(empty, empty, empty).isSome() &&")
w("        VerifyHostKey(empty, hkUnhex(HK_ROWS[0].sig), hkUnhex(HK_DATAS[HK_ROWS[0].di])).isSome() &&")
w("        VerifyHostKey(hkUnhex(HK_ROWS[0].host), empty, hkUnhex(HK_DATAS[HK_ROWS[0].di])).isSome(),")
w("        true)")
w("    // accept 侧不得为空：%d 条正例是\"外部签名我方认得\"的全部凭据，掉到 0 就是整面恒真。" % n_accept)
w("    // 第三条子句钉\"每行都归了组\"（分组和 == 行数），防新增向量漏标 group 而被四组尺静默漏掉。")
w("    check(\"hk198/table.want_mix\",")
w("        hkAcceptSize() == %d && HK_ROWS.size - hkAcceptSize() == %d &&" % (n_accept, n_reject))
w("        hkGroupSize(\"ed25519\") + hkGroupSize(\"rsa\") + hkGroupSize(\"ecdsa\") +")
w("        hkGroupSize(\"parse\") == HK_ROWS.size, true)")
w("")
w("    // ===== 组二～五：%d 条向量（按 HK_ROWS 的 group 分四段，尺=%s）=====" % (len(rows), GROUPS))
w("    for (v in HK_ROWS) {")
w("        let errOpt = VerifyHostKey(hkUnhex(v.host), hkUnhex(v.sig), hkUnhex(HK_DATAS[v.di]))")
w("        check(\"hk198/${v.name}\", v.wantAccept == errOpt.isNone(), true)")
w("    }")
w("")
w("    // ===== 组六：表自洽（2 条）=====")
w("    check(\"hk198/table.size\", HK_ROWS.size == %d, true)" % len(rows))
w("    check(\"hk198/table.names_unique\", hkDistinctNames() == HK_ROWS.size, true)")
w("}")
w("")

body = "\n".join(L) + "\n"
with open(DST, "w", encoding="utf-8") as f:
    f.write(body)
# 属主必须回到 zen：verify 树由 zen 身份 cjpm 构建，root 属主件会让 cp -al 副本静默少件（坑 693）。
subprocess.run(["chown", "zen:zen", DST], check=False)
print("面 → %s  %d 行 / %d 字节" % (DST, body.count("\n"), len(body)))
print("判据 %d 条 = 向量 %d + 前提 3 + 表自洽 2；六组尺 3/%s/2" % (TOTAL, len(rows), GROUPS))
print("check( 出现 %d 处 / 行首 check( %d 处" % (body.count("check("),
      sum(1 for l in body.splitlines() if l.startswith("check("))))
