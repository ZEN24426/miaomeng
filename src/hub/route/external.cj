package mihomo.hub.route

// 对齐 mihomo hub/route/external.go（21 行）。
// 覆盖：外部路由注册（Register/addExternalRouters）。

import std.collection.ArrayList

type ExternalRouter = (Router) -> Unit

var externalRouters = ArrayList<ExternalRouter>()

public func Register(route: ExternalRouter): Unit {
    externalRouters.add(route)
}

func addExternalRouters(r: Router): Unit {
    if (externalRouters.size == 0) {
        return
    }
    for (caller in externalRouters) {
        caller(r)
    }
}
