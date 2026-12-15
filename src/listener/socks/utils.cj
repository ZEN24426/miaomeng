package mihomo.listener.socks

// 对齐 mihomo listener/socks/utils.go（defaultConfig）。

import mihomo.listener.auth as authStore
import mihomo.listener.config as LC

func defaultConfig(addr: String): LC.AuthServer {
    let config = LC.AuthServer()
    config.Enable = true
    config.Listen = addr
    config.AuthStore = Some(authStore.Default)
    return config
}
