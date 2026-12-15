package mihomo.transport.ssh

// OpenSSH 私钥（openssh-key-v1，未加密）解析 + Ed25519 签名（OpenSSL EVP）。
// 当前仅 ssh-ed25519；RSA/ECDSA 与带口令私钥未实现。

import std.collection.ArrayList

import mihomo.common.base64.StdEncoding

@C
foreign func EVP_MD_CTX_new(): CPointer<Unit>

@C
foreign func EVP_MD_CTX_free(ctx: CPointer<Unit>): Unit

@C
foreign func EVP_DigestSignInit(ctx: CPointer<Unit>, pctx: CPointer<CPointer<Unit>>,
    md: CPointer<Unit>, e: CPointer<Unit>, pkey: CPointer<Unit>): Int32

@C
foreign func EVP_DigestSign(ctx: CPointer<Unit>, sig: CPointer<UInt8>,
    siglen: CPointer<UIntNative>, tbs: CPointer<UInt8>, tbslen: UIntNative): Int32

// @C foreign 声明不能跨包复用，Ed25519 这里自带一份（X25519 那份在 common/crypto/x25519.cj）。
@C
foreign func EVP_PKEY_new_raw_private_key(typ: Int32, e: CPointer<Unit>, priv: CPointer<UInt8>,
    len: UIntNative): CPointer<Unit>

@C
foreign func EVP_PKEY_free(pkey: CPointer<Unit>): Unit

let evpPkeyEd25519: Int32 = 1087

class KeyCursor {
    let d: Array<Byte>
    var off: Int64 = 0

    init(d: Array<Byte>) {
        this.d = d
    }

    func u32(): Int64 {
        if (off + 4 > d.size) { return -1 }
        let v = (Int64(d[off]) << 24) | (Int64(d[off + 1]) << 16) |
            (Int64(d[off + 2]) << 8) | Int64(d[off + 3])
        off += 4
        return v
    }

    func bytes(n: Int64): Option<Array<Byte>> {
        if (n < 0 || off + n > d.size) { return None }
        let out = Array<Byte>(n, repeat: 0)
        for (i in 0..n) { out[i] = d[off + i] }
        off += n
        return Some(out)
    }

    func str(): Option<Array<Byte>> {
        return bytes(u32())
    }

    func skip(n: Int64): Bool {
        if (n < 0 || off + n > d.size) { return false }
        off += n
        return true
    }
}

public class Ed25519Key {
    public let pubBlob: Array<Byte>
    public let seed: Array<Byte>

    init(pubBlob: Array<Byte>, seed: Array<Byte>) {
        this.pubBlob = pubBlob
        this.seed = seed
    }
}

func pemBody(pem: String): Option<Array<Byte>> {
    let lines = pem.split("\n")
    var inside = false
    let out = ArrayList<Byte>()
    for (raw in lines) {
        let line = raw.trimAscii()
        if (line.startsWith("-----BEGIN OPENSSH PRIVATE KEY-----")) {
            inside = true
            continue
        }
        if (line.startsWith("-----END OPENSSH PRIVATE KEY-----")) {
            inside = false
            break
        }
        if (inside && line != "") {
            for (b in line.toArray()) { out.add(b) }
        }
    }
    if (out.size == 0) { return None }
    try {
        return Some(StdEncoding.decode(String.fromUtf8(out.toArray())))
    } catch (_: Exception) {
        return None
    }
}

public func ParseOpenSSHEd25519(pem: String): (Option<Ed25519Key>, Option<Exception>) {
    let bodyOpt = pemBody(pem)
    if (bodyOpt.isNone()) {
        return (None, Some(Exception("ssh: invalid OPENSSH PRIVATE KEY PEM")))
    }
    let body = bodyOpt.getOrThrow()
    let magic = "openssh-key-v1\0".toArray()
    if (body.size < magic.size) {
        return (None, Some(Exception("ssh: private key too short")))
    }
    for (i in 0..magic.size) {
        if (body[i] != magic[i]) {
            return (None, Some(Exception("ssh: invalid private key magic")))
        }
    }
    let c = KeyCursor(body)
    c.off = magic.size
    let cipherOpt = c.str()
    let kdfOpt = c.str()
    let _ = c.str()
    if (cipherOpt.isNone() || kdfOpt.isNone()) {
        return (None, Some(Exception("ssh: bad private key header")))
    }
    let cipher = String.fromUtf8(cipherOpt.getOrThrow())
    if (cipher != "none") {
        return (None, Some(Exception("ssh: encrypted private keys are not supported")))
    }
    let nkeys = c.u32()
    if (nkeys <= 0) {
        return (None, Some(Exception("ssh: empty private key")))
    }
    let _pub = c.str()
    let privOpt = c.str()
    if (privOpt.isNone()) {
        return (None, Some(Exception("ssh: missing private key blob")))
    }
    let pc = KeyCursor(privOpt.getOrThrow())
    let c1 = pc.u32()
    let c2 = pc.u32()
    if (c1 != c2) {
        return (None, Some(Exception("ssh: private key checkint mismatch")))
    }
    let typeOpt = pc.str()
    let pubOpt = pc.str()
    let priv64Opt = pc.str()
    if (typeOpt.isNone() || pubOpt.isNone() || priv64Opt.isNone()) {
        return (None, Some(Exception("ssh: truncated private key")))
    }
    let keyType = String.fromUtf8(typeOpt.getOrThrow())
    if (keyType != "ssh-ed25519") {
        return (None, Some(Exception("ssh: only ssh-ed25519 keys are supported, got ${keyType}")))
    }
    let pubRaw = pubOpt.getOrThrow()
    let priv64 = priv64Opt.getOrThrow()
    if (pubRaw.size != 32 || priv64.size != 64) {
        return (None, Some(Exception("ssh: invalid ed25519 key sizes")))
    }
    let seed = Array<Byte>(32, repeat: 0)
    for (i in 0..32) { seed[i] = priv64[i] }
    let blob = ArrayList<Byte>()
    for (b in sshString("ssh-ed25519")) { blob.add(b) }
    for (b in sshString(pubRaw)) { blob.add(b) }
    return (Some(Ed25519Key(blob.toArray(), seed)), None)
}

public func Ed25519Sign(seed: Array<Byte>, data: Array<Byte>): Option<Array<Byte>> {
    if (seed.size != 32) { return None }
    let hs = unsafe { acquireArrayRawData(seed) }
    let pkey = unsafe { EVP_PKEY_new_raw_private_key(evpPkeyEd25519, CPointer<Unit>(),
        hs.pointer, 32) }
    unsafe { releaseArrayRawData(hs) }
    if (pkey.isNull()) { return None }
    let ctx = unsafe { EVP_MD_CTX_new() }
    if (ctx.isNull()) {
        unsafe { EVP_PKEY_free(pkey) }
        return None
    }
    var ok = unsafe { EVP_DigestSignInit(ctx, CPointer<CPointer<Unit>>(), CPointer<Unit>(),
        CPointer<Unit>(), pkey) } == 1
    let sig = Array<UInt8>(64, repeat: 0)
    let slen = Array<UIntNative>(1, { _ => UIntNative(64) })
    let hsig = unsafe { acquireArrayRawData(sig) }
    let hslen = unsafe { acquireArrayRawData(slen) }
    let hdata = unsafe { acquireArrayRawData(data) }
    if (ok) {
        ok = unsafe { EVP_DigestSign(ctx, hsig.pointer, hslen.pointer, hdata.pointer,
            UIntNative(data.size)) } == 1
    }
    unsafe {
        releaseArrayRawData(hdata)
        releaseArrayRawData(hslen)
        releaseArrayRawData(hsig)
        EVP_MD_CTX_free(ctx)
        EVP_PKEY_free(pkey)
    }
    if (!ok) { return None }
    let n = Int64(slen[0])
    let out = Array<Byte>(n, repeat: 0)
    for (i in 0..n) { out[i] = sig[i] }
    return Some(out)
}