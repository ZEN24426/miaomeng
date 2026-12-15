package mihomo.hub.route

// 对齐 mihomo hub/route/proxies.go（160 行）。
// 覆盖：GET /proxies、GET/PUT/DELETE /proxies/{name}、GET /proxies/{name}/delay。
// 差异：
//   1. chi 中间件 parseProxyName/findProxyByName 内联进各 handler
//      （Request 无 context 传递链，路径参数直接经 URLParam 获取）；
//   2. proxies 列表以 RawJson 包装 MarshalJSON 输出（Proxy Marshal 返回
//      Array<Byte>，与 marshal 反射协议不匹配）。

import std.collection.HashMap
import std.convert.*/* tryParse 扩展 */

import mihomo.adapter.outboundgroup
import mihomo.common.context
import mihomo.common.json
import mihomo.common.utils
import mihomo.component.profile.cachefile
import mihomo.constant
import mihomo.tunnel

// SwitchProxiesCallback：切换代理回调（上游 tray 菜单刷新）。
public var SwitchProxiesCallback: Option<(String, String) -> Unit> = None

func proxyRouter(): Router {
    let r = Router()
    r.Get("/", getProxies)

    r.Get("/{name}", getProxy)
    r.Get("/{name}/delay", getProxyDelay)
    r.Put("/{name}", updateProxy)
    r.Delete("/{name}", unfixedProxy)
    return r
}

// findProxy：按路径 name 查代理；未找到渲染 404 返回 None。
func findProxy(r: Request, w: ResponseWriter): Option<constant.Proxy> {
    let name = getEscapeParam(r, "name")
    let proxies = tunnel.Proxies()
    let proxy = proxies.get(name)
    if (proxy.isNone()) {
        w.WriteHeader(404)
        renderJSON(w, r, ErrNotFound)
        return None
    }
    return Some(proxy.getOrThrow())
}

func getProxies(w: ResponseWriter, r: Request): Unit {
    let proxies = tunnel.Proxies()
    let m = HashMap<String, json.RawJson>()
    for (name in proxies.keys()) {
        let p = proxies.get(name).getOrThrow()
        m.add(name, json.RawJson(String.fromUtf8(p.MarshalJSON())))
    }
    let out = HashMap<String, Any>()
    out.add("proxies", m)
    renderJSON(w, r, out)
}

func getProxy(w: ResponseWriter, r: Request): Unit {
    let proxyOpt = findProxy(r, w)
    if (proxyOpt.isNone()) {
        return
    }
    renderProxyJSON(proxyOpt.getOrThrow(), w, r)
}

// renderProxyJSON：渲染单个代理（provider 嵌套路由复用）。
func renderProxyJSON(proxy: constant.Proxy, w: ResponseWriter, r: Request): Unit {
    renderJSON(w, r, json.RawJson(String.fromUtf8(proxy.MarshalJSON())))
}

func updateProxy(w: ResponseWriter, r: Request): Unit {
    let proxyOpt = findProxy(r, w)
    if (proxyOpt.isNone()) {
        return
    }
    let proxy = proxyOpt.getOrThrow()

    let treeOpt = decodeJSONBody(r)
    let tree = match (treeOpt) {
        case Some(v) =>
            match (v as HashMap<String, Any>) {
                case Some(m) => m
                case None =>
                    w.WriteHeader(400)
                    renderJSON(w, r, ErrBadRequest)
                    return
            }
        case None =>
            // 空 body / 非法 JSON：对齐上游 DecodeJSON 失败语义（400）
            w.WriteHeader(400)
            renderJSON(w, r, ErrBadRequest)
            return
    }
    let name = if (treeGet(tree, "name").isSome()) {
        treeString(treeGet(tree, "name").getOrThrow())
    } else {
        ""
    }

    let adapter = proxy.Adapter()
    if (!(adapter is outboundgroup.SelectAble)) {
        w.WriteHeader(400)
        renderJSON(w, r, newError("Must be a Selector"))
        return
    }
    let selector = (adapter as outboundgroup.SelectAble).getOrThrow()

    let err = selector.Set(name)
    if (err.isSome()) {
        w.WriteHeader(400)
        renderJSON(w, r, newError("Selector update error: ${err.getOrThrow().message}"))
        return
    }

    cachefile.Cache().SetSelected(proxy.Name(), name)
    if (SwitchProxiesCallback.isSome()) {
        let cb = SwitchProxiesCallback.getOrThrow()
        // refresh tray menu（上游 go SwitchProxiesCallback）
        spawn {
            cb(proxy.Name(), name)
        }
    }
    renderNoContent(w, r)
}

func getProxyDelay(w: ResponseWriter, r: Request): Unit {
    let proxyOpt = findProxy(r, w)
    if (proxyOpt.isNone()) {
        return
    }
    renderProxyDelay(proxyOpt.getOrThrow(), w, r)
}

// renderProxyDelay：执行延迟测试并渲染（provider 嵌套路由复用）。
func renderProxyDelay(proxy: constant.Proxy, w: ResponseWriter, r: Request): Unit {
    let query = r.Query()
    let url = query.Get("url")
    let timeoutMs = match (Int64.tryParse(query.Get("timeout"))) {
        case Some(v) =>
            v
        case None =>
            w.WriteHeader(400)
            renderJSON(w, r, ErrBadRequest)
            return
    }

    let expectedStatus = try {
        utils.NewUInt16Ranges(query.Get("expected"))
    } catch (e: Exception) {
        w.WriteHeader(400)
        renderJSON(w, r, ErrBadRequest)
        return
    }

    let (ctx, cancel) = context.WithTimeout(context.Background(), Duration.millisecond * timeoutMs)
    var delay: UInt16 = 0
    var testErr: Option<Exception> = None
    try {
        delay = proxy.URLTest(ctx, url, expectedStatus)
    } catch (e: Exception) {
        testErr = Some(e)
    } finally {
        cancel()
    }
    if (ctx.Err().isSome()) {
        w.WriteHeader(504)
        renderJSON(w, r, ErrRequestTimeout)
        return
    }

    if (testErr.isSome() || delay == 0) {
        w.WriteHeader(503)
        if (testErr.isSome() && delay != 0) {
            renderJSON(w, r, newError(testErr.getOrThrow().message))
        } else {
            renderJSON(w, r, newError("An error occurred in the delay test"))
        }
        return
    }

    let m = HashMap<String, Any>()
    m.add("delay", delay)
    renderJSON(w, r, m)
}

func unfixedProxy(w: ResponseWriter, r: Request): Unit {
    let proxyOpt = findProxy(r, w)
    if (proxyOpt.isNone()) {
        return
    }
    let proxy = proxyOpt.getOrThrow()
    let adapter = proxy.Adapter()
    if (adapter is outboundgroup.SelectAble && proxy.Type() != constant.AdapterType.Selector) {
        let selectAble = (adapter as outboundgroup.SelectAble).getOrThrow()
        selectAble.ForceSet("")
        cachefile.Cache().SetSelected(proxy.Name(), "")
        renderNoContent(w, r)
        return
    }
    w.WriteHeader(400)
    renderJSON(w, r, ErrBadRequest)
}
