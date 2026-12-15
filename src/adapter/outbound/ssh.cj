package mihomo.adapter.outbound

// 对照 mihomo adapter/outbound/ssh.go：共享一条 SSH 连接，按需打开 direct-tcpip 通道。
// 当前认证：password（private-key 待补）；kex curve25519-sha256；cipher aes-gcm。

import std.collection.ArrayList
import std.convert.*
import std.fs
import std.sync.Mutex

import mihomo.common.base64.StdEncoding
import mihomo.common.context
import mihomo.common.json.Tag
import mihomo.common.net
import mihomo.component.dialer
import mihomo.constant
import mihomo.transport.ssh as ssht

public class SshOption {
    @Tag[",squash"]
    public var Basic: BasicOption = BasicOption()
    @Tag["name"]
    public var Name: String = ""
    @Tag["server"]
    public var Server: String = ""
    @Tag["port"]
    public var Port: Int64 = 0
    @Tag["username"]
    public var UserName: String = ""
    @Tag["password,omitempty"]
    public var Password: String = ""
    @Tag["private-key,omitempty"]
    public var PrivateKey: String = ""
    @Tag["private-key-passphrase,omitempty"]
    public var PrivateKeyPassphrase: String = ""
    @Tag["host-key,omitempty"]
    public var HostKey: ArrayList<String> = ArrayList<String>()
    @Tag["host-key-algorithms,omitempty"]
    public var HostKeyAlgorithms: ArrayList<String> = ArrayList<String>()

    public init() {
    }
}

public class Ssh <: Base {
    private let option: SshOption
    private let dialerV: constant.Dialer
    private let sessMux: Mutex = Mutex()
    private var session: Option<ssht.SshClient> = None
    var key: Option<ssht.Ed25519Key> = None
    var hostKeys: Array<Array<Byte>> = Array<Array<Byte>>(0, repeat: Array<Byte>(0, repeat: 0))
    var algList: Array<String> = Array<String>(0, repeat: "")

    init(baseOpt: BaseOption, option: SshOption, dOpts: Array<dialer.DialOption>) {
        super(baseOpt)
        this.option = option
        this.dialerV = option.Basic.NewDialer(dOpts)
    }

    private func ensureSession(ctx: context.Context): (Option<ssht.SshClient>, Option<Exception>) {
        sessMux.lock()
        try {
            if (let Some(s) <- session) {
                if (!s.IsClosed()) {
                    return (Some(s), None)
                }
                session = None
            }
            let c: net.Conn = try {
                dialerV.DialContext(ctx, "tcp", addrV)
            } catch (e: Exception) {
                return (None, Some(Exception("${addrV} connect error: ${e.message}")))
            }
            var keyPub: Option<Array<Byte>> = None<Array<Byte>>
            var keySeed: Option<Array<Byte>> = None<Array<Byte>>
            if (let Some(k) <- key) {
                keyPub = Some(k.pubBlob)
                keySeed = Some(k.seed)
            }
            let (sOpt, e) = ssht.SshClient.Connect(c, option.UserName, option.Password,
                keyPubBlob: keyPub, keySeed: keySeed, hostKeys: this.hostKeys,
                hostKeyAlgs: this.algList)
            if (e.isSome()) {
                return (None, e)
            }
            session = sOpt
            return (sOpt, None)
        } finally {
            sessMux.unlock()
        }
    }

    private func dropSession(): Unit {
        sessMux.lock()
        try {
            match (session) {
                case Some(s) => s.Close()
                case None => ()
            }
            session = None
        } finally {
            sessMux.unlock()
        }
    }

    private func dialOnce(ctx: context.Context, target: String): (Option<net.Conn>, Option<Exception>) {
        let (sOpt, se) = ensureSession(ctx)
        if (se.isSome()) { return (None, se) }
        let s = sOpt.getOrThrow()
        let hp = try {
            net.SplitHostPort(target)
        } catch (e: Exception) {
            return (None, Some(Exception("ssh: invalid target ${target}")))
        }
        let portOpt = Int64.tryParse(hp.Port)
        if (portOpt.isNone()) {
            return (None, Some(Exception("ssh: invalid target port ${target}")))
        }
        let (chOpt, ce) = s.OpenDirectTcpip(hp.Host, portOpt.getOrThrow())
        if (ce.isSome()) {
            return (None, ce)
        }
        let ch = chOpt.getOrThrow()
        return (Some(ch), None<Exception>)
    }

    public func DialContext(ctx: context.Context, metadata: constant.Metadata): constant.Conn {
        let target = metadata.RemoteAddress()
        let (c1, e1) = dialOnce(ctx, target)
        if (e1.isNone()) {
            return NewConn(c1.getOrThrow(), this)
        }
        // 连接可能已被服务端关闭：丢弃后重试一次。
        dropSession()
        let (c2, e2) = dialOnce(ctx, target)
        if (e2.isSome()) {
            throw Exception("${addrV} ssh dial ${target} error: ${e2.getOrThrow().message}")
        }
        return NewConn(c2.getOrThrow(), this)
    }

    public func ProxyInfo(): constant.ProxyInfo {
        let info = super.ProxyInfo()
        info.DialerProxy = option.Basic.DialerProxy
        return info
    }

    public func Close(): Unit {
        dropSession()
    }
}

public func NewSsh(option: SshOption): (Ssh, Option<Exception>) {
    if (option.Server == "" || option.Port <= 0 || option.Port > 0xffff) {
        let bad = BaseOption()
        bad.Name = option.Name
        return (Ssh(bad, option, Array<dialer.DialOption>(0, repeat: dialer.WithRoutingMark(0))),
            Some(Exception("ssh ${option.Name} requires a valid server and port")))
    }
    var keyOpt: Option<ssht.Ed25519Key> = None
    if (option.PrivateKey != "") {
        var pem = option.PrivateKey
        if (!pem.contains("PRIVATE KEY")) {
            let path = constant.Path.Resolve(pem)
            pem = try {
                String.fromUtf8(fs.File.readFrom(path))
            } catch (e: Exception) {
                return (Ssh(BaseOption(), option, Array<dialer.DialOption>(0, repeat: dialer.WithRoutingMark(0))),
                    Some(Exception("ssh: read private key ${path} failed: ${e.message}")))
            }
        }
        let (kOpt, kerr) = ssht.ParseOpenSSHEd25519(pem)
        if (kerr.isSome()) {
            let bad = BaseOption()
            bad.Name = option.Name
            return (Ssh(bad, option, Array<dialer.DialOption>(0, repeat: dialer.WithRoutingMark(0))), kerr)
        }
        keyOpt = kOpt
    }
    if (keyOpt.isNone() && option.Password == "") {
        let bad = BaseOption()
        bad.Name = option.Name
        return (Ssh(bad, option, Array<dialer.DialOption>(0, repeat: dialer.WithRoutingMark(0))),
            Some(Exception("ssh: password or private-key is required")))
    }
    let opt = BaseOption()
    opt.Name = option.Name
    opt.Addr = net.JoinHostPort(option.Server, option.Port.toString())
    opt.Type = constant.AdapterType.Ssh
    opt.ProviderName = option.Basic.ProviderName
    opt.UDP = false
    opt.TFO = option.Basic.TFO
    opt.MPTCP = option.Basic.MPTCP
    opt.Interface = option.Basic.Interface
    opt.RoutingMark = option.Basic.RoutingMark
    opt.Prefer = constant.ParseDNSPrefer(option.Basic.IPVersion)
    let dOpts = Base(opt).DialOptions()
    let client = Ssh(opt, option, dOpts)
    client.key = keyOpt
    let hkeys = ArrayList<Array<Byte>>()
    for (line in option.HostKey) {
        let parts = line.split(" ")
        var b64 = ""
        for (p in parts) {
            if (p.startsWith("AAAA") || p.startsWith("AAAAB")) {
                b64 = p
                break
            }
        }
        if (b64 == "") {
            return (client, Some(Exception("ssh: invalid host-key entry")))
        }
        try {
            hkeys.add(StdEncoding.decode(b64))
        } catch (e: Exception) {
            return (client, Some(Exception("ssh: invalid host-key base64")))
        }
    }
    client.hostKeys = hkeys.toArray()
    client.algList = option.HostKeyAlgorithms.toArray()
    return (client, None)
}