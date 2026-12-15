package mihomo.adapter.outboundgroup

// 对照 mihomo adapter/outboundgroup/fallback.go。
// 差异：Go 内嵌 GroupBase → Cangjie 类继承；错误契约 throw；
// [-] FallbackOption 为空结构（Go 亦然）。

import std.collection.{ArrayList, HashMap}

import mihomo.common.callback
import mihomo.common.context
import mihomo.common.json
import mihomo.common.net
import mihomo.common.utils
import mihomo.constant
import mihomo.constant.provider as P

public class FallbackOption {
    public init() {
    }
}

public class Fallback <: GroupBase & ProxyGroup & SelectAble {
    private let disableUDPV: Bool
    private let testUrlV: String
    private var selectedV: String
    private let expectedStatusV: String

    init(option: GroupCommonOption, fallbackOption: FallbackOption, emptyFallback: constant.Proxy, providers: Array<P.ProxyProvider>) {
        super(groupBaseOptionFromCommon(option, constant.AdapterType.Fallback, emptyFallback, providers))
        this.disableUDPV = option.DisableUDP
        this.testUrlV = option.URL
        this.selectedV = ""
        this.expectedStatusV = option.ExpectedStatus
    }

    public func Now(): String {
        let proxy = findAliveProxy(false)
        return proxy.Name()
    }

    // DialContext implements C.ProxyAdapter
    public override func DialContext(ctx: context.Context, metadata: constant.Metadata): constant.Conn {
        let proxy = findAliveProxy(true)
        var c: constant.Conn
        try {
            c = proxy.DialContext(ctx, metadata)
        } catch (e: Exception) {
            onDialFailed(proxy.Type(), e, { => healthCheck() })
            throw e
        }
        c.AppendToChains(this)

        if (net.NeedHandshake(c)) {
            c = callback.NewFirstWriteCallBackConn(c, { err: Option<Exception> =>
                if (err.isNone()) {
                    onDialSuccess()
                } else {
                    onDialFailed(proxy.Type(), err.getOrThrow(), { => healthCheck() })
                }
            })
        }

        return c
    }

    // ListenPacketContext implements C.ProxyAdapter
    public override func ListenPacketContext(ctx: context.Context, metadata: constant.Metadata): constant.PacketConn {
        let proxy = findAliveProxy(true)
        let pc: constant.PacketConn
        try {
            pc = proxy.ListenPacketContext(ctx, metadata)
        } catch (e: Exception) {
            onDialFailed(proxy.Type(), e, { => healthCheck() })
            throw e
        }
        pc.AppendToChains(this)

        return pc
    }

    // SupportUDP implements C.ProxyAdapter
    public override func SupportUDP(): Bool {
        if (disableUDPV) {
            return false
        }

        let proxy = findAliveProxy(false)
        return proxy.SupportUDP()
    }

    // IsL3Protocol implements C.ProxyAdapter
    public override func IsL3Protocol(metadata: constant.Metadata): Bool {
        return findAliveProxy(false).IsL3Protocol(metadata)
    }

    // MarshalJSON implements C.ProxyAdapter
    public override func MarshalJSON(): Array<Byte> {
        let all = ArrayList<String>()
        for (proxy in GetProxies(false)) {
            all.add(proxy.Name())
        }
        let mapping = HashMap<String, Any>()
        mapping.add("type", Type().toString())
        mapping.add("now", Now())
        mapping.add("all", all)
        mapping.add("testUrl", testUrlV)
        mapping.add("expectedStatus", expectedStatusV)
        mapping.add("fixed", selectedV)
        mapping.add("hidden", Hidden())
        mapping.add("icon", Icon())
        mapping.add("emptyFallback", EmptyFallback().getOrThrow().Name())
        return json.Marshal(mapping).toArray()
    }

    // Unwrap implements C.ProxyAdapter
    public override func Unwrap(metadata: constant.Metadata, touch: Bool): Option<constant.Proxy> {
        return Some(findAliveProxy(touch))
    }

    func findAliveProxy(touch: Bool): constant.Proxy {
        let proxies = GetProxies(touch)
        for (proxy in proxies) {
            if (selectedV.size == 0) {
                if (proxy.AliveForTestUrl(testUrlV)) {
                    return proxy
                }
            } else {
                if (proxy.Name() == selectedV) {
                    if (proxy.AliveForTestUrl(testUrlV)) {
                        return proxy
                    } else {
                        selectedV = ""
                    }
                }
            }
        }

        return proxies[0]
    }

    // Set implements SelectAble
    public func Set(name: String): Option<Exception> {
        var p: Option<constant.Proxy> = None
        for (proxy in GetProxies(false)) {
            if (proxy.Name() == name) {
                p = Some(proxy)
                break
            }
        }

        if (p.isNone()) {
            return Some(Exception("proxy not exist"))
        }

        selectedV = name
        if (!p.getOrThrow().AliveForTestUrl(testUrlV)) {
            let (ctx, cancel) = context.WithTimeout(context.Background(), Duration.millisecond * 5000)
            let expectedStatus = utils.NewUInt16Ranges(expectedStatusV)
            let _ = p.getOrThrow().URLTest(ctx, testUrlV, expectedStatus)
            cancel()
        }

        return None
    }

    // ForceSet implements SelectAble
    public func ForceSet(name: String): Unit {
        selectedV = name
    }

    // Providers implements ProxyGroup
    public func Providers(): Array<P.ProxyProvider> {
        return providersV
    }

    // Proxies implements ProxyGroup
    public func Proxies(): Array<constant.Proxy> {
        return GetProxies(false)
    }
}

// NewFallback：构造 Fallback 分组（对照 Go）。
public func NewFallback(option: GroupCommonOption, fallbackOption: FallbackOption, emptyFallback: constant.Proxy, providers: Array<P.ProxyProvider>): Fallback {
    return Fallback(option, fallbackOption, emptyFallback, providers)
}
