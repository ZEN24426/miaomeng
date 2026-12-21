#!/usr/bin/env python3
"""vec198：为面 198A（挂账 #205 SSH 主机密钥验签）生成**跨实现**测试向量。

为什么要外部向量而不是"自己签自己验"：
  我方只有签名侧 FFI（key.cj 的 Ed25519Sign）。若面里用 Ed25519Sign 造正例，
  验签实现若和签名实现犯同一个错（例如把 md 传错、把 BIT STRING 的 unused-bits
  头漏掉），正例照样绿 ⇒ 恒真的"自证"。这里改用 **openssl 4.1.1 签、我方验**，
  RSA/ECDSA 的 SubjectPublicKeyInfo 也由 openssl 生成、我方只从 SSH blob 重建，
  正例通过即同时证伪"DER 重建写错"这一整类缺陷（坑 489：绿必须带牙）。

产出口径：每条向量给 hex(hostKeyBlob) / hex(sigBlob) / hex(data) / 期望（accept|reject）。
签名 blob 按 RFC 4253 §6.4 / RFC 8308：string(sigAlg) + string(rawSig)。
"""
import base64
import json
import os
import subprocess
import sys
import tempfile

WORK = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "work198")
DATA = b"batch198-#205-hostkey-vector-0123456789-abcdefghijklmnopqrstuvwxyz0123456789AB"
ED25519, RSA, P256, P384, P521 = "ed25519", "rsa", "p256", "p384", "p521"
CURVE = {P256: ("nistp256", "P-256"), P384: ("nistp384", "P-384"), P521: ("nistp521", "P-521")}


def sh(args, **kw):
    r = subprocess.run(args, capture_output=True, text=True, **kw)
    if r.returncode != 0:
        raise SystemExit(f"FATAL {' '.join(args)}: rc={r.returncode} {r.stderr[-400:]}")
    return r.stdout


# ---------- 最小 DER 读（只为从 openssl 的 SPKI 里取公钥分量，不做校验） ----------
def tlv(b, i):
    tag = b[i]
    i += 1
    l = b[i]
    i += 1
    if l & 0x80:
        n = l & 0x7F
        l = int.from_bytes(b[i:i + n], "big")
        i += n
    return tag, b[i:i + l], i + l


def unwrap_seq(body):
    out, i = [], 0
    while i < len(body):
        tag, val, i = tlv(body, i)
        out.append((tag, val))
    return out


def spki_parts(der):
    """SPKI → (alg_oid_bytes, params_bytes, bitstring_contents)"""
    tag, body, _ = tlv(der, 0)
    assert tag == 0x30, "SPKI 顶层不是 SEQUENCE"
    seq = unwrap_seq(body)
    algo = unwrap_seq(seq[0][1])
    return algo[0][1], (algo[1][1] if len(algo) > 1 else b""), seq[1][1]


# ---------- SSH 线格式 ----------
def sstr(b):
    return len(b).to_bytes(4, "big") + b


def mpint(u):
    body = u.to_bytes(max(1, (u.bit_length() + 7) // 8), "big")
    if body[0] & 0x80:
        body = b"\x00" + body
    return sstr(body)


def host_blob(kind, pub):
    if kind == ED25519:
        return sstr(b"ssh-ed25519") + sstr(pub["raw"])
    if kind == RSA:
        return sstr(b"ssh-rsa") + mpint(pub["e"]) + mpint(pub["n"])
    return sstr(("ecdsa-sha2-" + CURVE[kind][0]).encode()) + sstr(CURVE[kind][0].encode()) + sstr(pub["point"])


def sig_blob(alg, raw):
    return sstr(alg.encode()) + sstr(raw)


def gen_key(kind):
    pem = os.path.join(WORK, f"k_{kind}.pem")
    # 复用已有私钥：否则每次重跑向量十六进制全变，上一批实测的"出处尺 sha"与红集合都对不上，
    # 归因链断在工具里（批 195 扫测后要做最小 diff，靠这条）。
    if not os.path.isfile(pem):
        if kind == ED25519:
            sh(["openssl", "genpkey", "-algorithm", "ed25519", "-out", pem])
        elif kind == RSA:
            sh(["openssl", "genpkey", "-algorithm", "RSA", "-pkeyopt", "rsa_keygen_bits:2048", "-out", pem])
        else:
            sh(["openssl", "genpkey", "-algorithm", "EC", "-pkeyopt", f"ec_paramgen_curve:{CURVE[kind][1]}", "-out", pem])
    der = subprocess.run(["openssl", "pkey", "-in", pem, "-pubout", "-outform", "DER"],
                         capture_output=True, check=True).stdout
    _, params, bits = spki_parts(der)
    assert bits[0] == 0x00, "BIT STRING 应有 unused-bits=0 头"
    body = bits[1:]
    pub = {}
    if kind == ED25519:
        pub["raw"] = body
    elif kind == RSA:
        inner = unwrap_seq(tlv(body, 0)[1])
        pub["n"] = int.from_bytes(inner[0][1].lstrip(b"\x00"), "big")
        pub["e"] = int.from_bytes(inner[1][1].lstrip(b"\x00"), "big")
    else:
        pub["point"] = body
    return pem, pub


def sign(pem, msg, md=None, rawin=False):
    """rawin=True 走 pkeyutl（Ed25519 无摘要）；否则 dgst -<md>（RSA/ECDSA，PKCS#1 v1.5 / DER）。"""
    f = os.path.join(WORK, "msg.bin")
    with open(f, "wb") as fh:
        fh.write(msg)
    if rawin:
        args = ["openssl", "pkeyutl", "-sign", "-inkey", pem, "-rawin", "-in", f]
    else:
        args = ["openssl", "dgst", f"-{md}", "-sign", pem, f]
    return subprocess.run(args, capture_output=True, check=True).stdout


def flip(b, i):
    out = bytearray(b)
    out[i] ^= 0x01
    return bytes(out)


def main():
    os.makedirs(WORK, exist_ok=True)
    out = {"data": DATA.hex(), "vectors": []}

    def add(name, blob, sigb, data, want, note="", grp=None):
        g = grp or ("ed25519" if name.startswith("ed25519") else
                    "rsa" if name.startswith(("ssh-rsa", "rsa-sha2", "rsa.")) else
                    "ecdsa" if name.startswith(("ecdsa-", "ecdsa.")) else
                    "parse")
        out["vectors"].append({"name": name, "group": g, "host": blob.hex(),
                               "sig": sigb.hex(), "data": data.hex(),
                               "want": want, "note": note})

    # ---- ed25519 ----
    pem, pub = gen_key(ED25519)
    blob = host_blob(ED25519, pub)
    raw = sign(pem, DATA, rawin=True)
    # 留存一份"类型与签名算法彼此相容、除被测缺陷外无第二条拒绝理由"的基线入参，
    # 给后面的 sigblob.* / blob.* 行复用（扫测实测：这些行原先挂 ecdsa-p521 的 host blob，
    # 于是删掉签名侧的闸也照样被"类型不匹配"遮成拒 ⇒ 假覆盖，新认坑 701）。
    ED_BLOB, ED_RAW = blob, raw
    add("ed25519.ok", blob, sig_blob("ssh-ed25519", raw), DATA, "accept", "openssl 4.1.1 签、我方验")
    add("ed25519.tamper_data", blob, sig_blob("ssh-ed25519", raw), flip(DATA, 7), "reject")
    add("ed25519.tamper_sig", blob, sig_blob("ssh-ed25519", flip(raw, len(raw) - 1)), DATA, "reject")
    add("ed25519.cut_sig", blob, sig_blob("ssh-ed25519", raw[:-1]), DATA, "reject")
    add("ed25519.wrong_alg", blob, sig_blob("rsa-sha2-256", raw), DATA, "reject", "类型与签名算法不一致")
    add("ed25519.cut_pub", sstr(b"ssh-ed25519") + sstr(pub["raw"][:31]),
        sig_blob("ssh-ed25519", raw), DATA, "reject", "公钥串长 31 ⇒ 钉 pub.size != 32 闸")
    add("ed25519.extra_pub", sstr(b"ssh-ed25519") + sstr(pub["raw"] + b"\x00"),
        sig_blob("ssh-ed25519", raw), DATA, "reject", "公钥串长 33 ⇒ 仍钉 pub.size != 32 闸（非 off 闸）")
    # 残料在**串外**：hc.str() 读到 32 字节、size 检查过关，只剩 hc.off != hostKey.size 能拦。
    # 为什么单列一条（坑 701）：extra_pub 的 blob 里 off==size，删掉 off 闸它仍被 size 闸拦住 ⇒
    # ed25519 分支的 off 闸原先无任何向量钉（C2_hktrail 扫测实测：删三处 off 闸只红 rsa/ecdsa 两条）。
    add("ed25519.trailing", blob + b"\x00", sig_blob("ssh-ed25519", raw), DATA, "reject",
        "blob 尾部有串外残料（钉 ed25519 分支的 off!=size 闸）")

    # ---- rsa（三种 sigAlg，PKCS#1 v1.5，对齐 RFC 8308）----
    pem, pub = gen_key(RSA)
    blob = host_blob(RSA, pub)
    for alg, md in (("ssh-rsa", "sha1"), ("rsa-sha2-256", "sha256"), ("rsa-sha2-512", "sha512")):
        raw = sign(pem, DATA, md=md)
        add(f"{alg}.ok", blob, sig_blob(alg, raw), DATA, "accept")
        add(f"{alg}.tamper_data", blob, sig_blob(alg, raw), flip(DATA, 40), "reject")
    r256 = sign(pem, DATA, md="sha256")
    r512 = sign(pem, DATA, md="sha512")
    add("rsa.cross_md", blob, sig_blob("rsa-sha2-256", r512), DATA, "reject", "声明 256 实为 512 摘要")
    add("rsa.zero_e", sstr(b"ssh-rsa") + mpint(0) + mpint(pub["n"]), sig_blob("rsa-sha2-256", r256),
        DATA, "reject", "公钥指数非法")
    add("rsa.cut_n", sstr(b"ssh-rsa") + mpint(pub["e"]) + mpint(pub["n"] >> 8),
        sig_blob("rsa-sha2-256", r256), DATA, "reject", "模数被截")
    add("rsa.trailing", blob + b"\x00", sig_blob("rsa-sha2-256", r256), DATA, "reject",
        "blob 尾部有残料（钉 off!=size 闸的落点）")

    # ---- ecdsa（三曲线，本批 KEXINIT 默认不提议，仅当配置显式给出 HostKeyAlgorithms 才可达）----
    ek = {}
    for kind in (P256, P384, P521):
        pem, pub = gen_key(kind)
        ek[kind] = (pem, pub)
        blob = host_blob(kind, pub)
        md = {P256: "sha256", P384: "sha384", P521: "sha512"}[kind]
        raw = sign(pem, DATA, md=md)
        alg = "ecdsa-sha2-" + CURVE[kind][0]
        add(f"{alg}.ok", blob, sig_blob(alg, raw), DATA, "accept")
        add(f"{alg}.tamper_sig", blob, sig_blob(alg, flip(raw, 3)), DATA, "reject")
    # 点长与声明曲线不符（type/identifier 都声称 p256，点却是 p384 的 97 字节）
    pem384, pub384 = ek[P384]
    add("ecdsa.point_len", sstr(b"ecdsa-sha2-nistp256") + sstr(b"nistp256") + sstr(pub384["point"]),
        sig_blob("ecdsa-sha2-nistp256", sign(pem384, DATA, md="sha256")), DATA, "reject",
        "type 说 p256、identifier 说 p256、点是 p384")
    # identifier 与 type 自相矛盾（点是合法 p256，签名也是 p256 曲线签的）
    pem256, pub256 = ek[P256]
    add("ecdsa.id_mismatch", sstr(b"ecdsa-sha2-nistp256") + sstr(b"nistp384") + sstr(pub256["point"]),
        sig_blob("ecdsa-sha2-nistp256", sign(pem256, DATA, md="sha256")), DATA, "reject",
        "type 说 p256、identifier 说 p384（有意严于 oracle）")
    r256e = sign(pem256, DATA, md="sha256")
    add("ecdsa.trailing", host_blob(P256, pub256) + b"\x00",
        sig_blob("ecdsa-sha2-nistp256", r256e), DATA, "reject",
        "blob 尾部有残料（钉 off!=size 闸的落点）")

    # ---- 签名 ↔ 握手散列的绑定：每条 accept 向量把 H 末位翻一位，必须全体拒绝 ----
    # 为什么单列一类（不是把 tamper_data 重复一遍）：原表的 tamper_data 只覆盖 ed25519 与
    # rsa，ecdsa 只有 tamper_sig ⇒ 若实现把 VerifyHostKey 的第三实参传错（例如误传 hostKey、
    # 或签名里自带的东西），七条正例照样绿而"绑定"这条主张无人管（坑 489：绿必须带牙）。
    binds = [(v["group"], v["name"], bytes.fromhex(v["host"]), bytes.fromhex(v["sig"]))
             for v in out["vectors"] if v["want"] == "accept"]
    for grp, nm, hb, sb in binds:
        add(f"bindH.{nm}", hb, sb, flip(DATA, len(DATA) - 1), "reject",
            "H 末位翻一位 ⇒ 必须拒（钉签名与握手散列绑定，而非只验签名自洽）", grp)

    # ---- 未支持 / 结构畸形：必须报错，不得静默放过（fail-open 即 #205 原缺陷）----
    # 这一组全部挂 ED_BLOB/ED_RAW（类型与算法相容的合法入参），目的是让**唯一**的拒绝理由
    # 落在被测那道闸上；否则"后备门"会把被删的闸遮成绿（坑 701，C1_sigtrail 扫测实测零红）。
    add("dss.unsupported", sstr(b"ssh-dss") + sstr(b"\x00" * 20), sig_blob("ssh-dss", b"\x00" * 40),
        DATA, "reject", "我方 KEXINIT 从不提议 ssh-dss ⇒ 明确拒绝")
    add("blob.empty", b"", sig_blob("ssh-ed25519", ED_RAW), DATA, "reject",
        "host blob 空 ⇒ 钉 malformed host key blob 闸")
    add("blob.trunc_alg", b"\x00\x00\x00\x20ssh-ed25519", sig_blob("ssh-ed25519", ED_RAW), DATA, "reject",
        "host blob 的 type 串被截 ⇒ 同上（长度前缀与实长不符）")
    add("sigblob.empty", ED_BLOB, b"", DATA, "reject", "签名串空 ⇒ 钉 malformed signature blob 闸")
    add("sigblob.trunc", ED_BLOB, b"\x00\x00\x00\x0cssh-ed2551", DATA, "reject", "签名串截断 ⇒ 同上")
    add("sigblob.extra_str", ED_BLOB, sstr(b"ssh-ed25519") + sstr(ED_RAW) + sstr(b"junk"), DATA, "reject",
        "签名串尾部有残料")

    with open(os.path.join(WORK, "vec198.json"), "w") as fh:
        json.dump(out, fh, indent=1)
    grp = {}
    for v in out["vectors"]:
        grp.setdefault(v["group"], []).append(v["want"])
    print(f"向量 {len(out['vectors'])} 条 → {os.path.join(WORK, 'vec198.json')}")
    print("  分组尺(条数/accept): " + " ".join(
        f"{k}={len(v)}/{v.count('accept')}" for k, v in sorted(grp.items())))
    print(f"  合计 accept={sum(1 for v in out['vectors'] if v['want'] == 'accept')}")
    for v in out["vectors"]:
        print(f"  {v['want']:<7} {v['group']:<8} {v['name']}")


if __name__ == "__main__":
    main()
