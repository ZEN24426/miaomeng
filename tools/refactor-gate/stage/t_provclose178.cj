package verify

// 批 174 面（任务 #109 取证 → #114 落地）：reload 必须关掉被替换 / 被删除的旧 provider。
//
// 修的是什么：本仓 `Provider` 接口原先没有 Close，具体类上的 Close（adapter 4 处、rules 1 处）
// 全仓零调用者 ⇒ 每次 PUT /configs 都把上一轮的 proxy-provider / rule-provider 连同其后台纤程
// （HealthCheck.process 的 200ms 轮询、Fetcher.pullLoop 的拉取循环）整体遗弃，永久驻留。
//
// 为什么判据是 `Closed()` 而不是"纤程数下降"：Close 只取消 ctx，`while (!ctx.Done())` 让循环在
// 下一轮自行退出；给"已退出"设时间门会漂，所以钉"取消位已置位"这件确定性的事（口径见
// HealthCheck.closed / Fetcher.Closed 注释）。
//
// 为什么必须走 ApplyConfig 而不是直接调 closeStale：反向对照 NC-A 就是注掉 ApplyConfig 里那两行
// closeStale 调用，只有端到端才会让它变红（坑 489/499：不许记没有牙的绿）。
//
// 四段腿（每段都对应一条独立的失效方式）：
//   A 首次应用   ⇒ provider 注册、未关（对照组，钉住"Closed 不是恒真"）；
//   B 同名换对象 ⇒ 旧的已关、新的未关（泄漏修复本体；同时钉 Serial 取号有效——若 NextProviderSerial
//                  恒发同一个号，这里就关不掉旧的，本段变红）；
//   C 同一 cfg 再应用一遍 ⇒ 新的**绝不能**被关（这正是 hub.cj:109 Reload 会对已存储 cfg 二次 ApplyConfig
//                  的路径；NC-B 把 Serial 比较改成无条件关，本段变红）；
//   D 配置里删掉该 provider ⇒ 旧的已关（删除腿，与改名腿同一条代码路径的另一支）。
//
// provider 载荷文件故意指向不存在的 `./c178-*.yaml`：file 车辆读不到 ⇒ Initial throw 被 loadProvider
// 吞掉（批 153-E 定的行为），provider 照样注册且 ctx 照样活着。于是本面**不需要写任何文件**，
// 也不碰网络，与 testdata 目录解耦。
import mihomo.config
import mihomo.constant
import mihomo.hub.executor

private func yaml178(ppPath: String, rpPath: String, withProviders: Bool): String {
    let head = "proxies:\n" +
        "  - name: \"c178-direct\"\n" +
        "    type: direct\n"
    var mid = ""
    if (withProviders) {
        mid = "proxy-providers:\n" +
            "  c178-p:\n" +
            "    type: file\n" +
            "    path: \"${ppPath}\"\n" +
            "    format: yaml\n" +
            "rule-providers:\n" +
            "  c178-r:\n" +
            "    type: file\n" +
            "    path: \"${rpPath}\"\n" +
            "    format: text\n" +
            "    behavior: domain\n"
    }
    let tail = "proxy-groups:\n" +
        "  - name: \"c178-g\"\n" +
        "    type: select\n" +
        "    proxies:\n" +
        "      - \"c178-direct\"\n" +
        "rules:\n" +
        "  - MATCH,c178-g\n"
    return head + mid + tail
}

// apply178：解析 + 应用（解析失败直接让面对应段变红，不静默跳过）。
private func apply178(tag: String, y: String): Option<config.Config> {
    let (cfgOpt, pErr) = executor.ParseWithBytes(hy(y))
    check("c178 ${tag} parse err none", pErr.isNone(), true)
    if (let Some(cfg) <- cfgOpt) {
        executor.ApplyConfig(cfg, true)
        return Some(cfg)
    }
    check("c178 ${tag} cfg some", false, true)
    return None
}

func tProvClose178(): Unit {
    constant.Path.SetHomeDir(TESTDATA_DIR)

    // A：首次应用。file 车辆读不到不影响 provider 注册，此处只取"未关"这个对照基线。
    let cfgA = apply178("A", yaml178("./c178-a.yaml", "./c178-a.txt", true))
    if (let Some(ca) <- cfgA) {
        let pvOpt = ca.Providers.get("c178-p")
        let rpOpt = ca.RuleProviders.get("c178-r")
        check("c178 A proxy provider registered", pvOpt.isSome(), true)
        check("c178 A rule provider registered", rpOpt.isSome(), true)
        if (let Some(pv) <- pvOpt) {
            check("c178 A proxy not closed", pv.Closed(), false)
        }
        if (let Some(rp) <- rpOpt) {
            check("c178 A rule not closed", rp.Closed(), false)
        }
    } else {
        check("c178 A applied", false, true)
    }

    // B：同名换对象（换了载荷文件路径 ⇒ config.Parse 造的是新对象）。旧的必须被关，新的必须还活着。
    let cfgB = apply178("B", yaml178("./c178-b.yaml", "./c178-b.txt", true))
    if (let Some(ca) <- cfgA) {
        if (let Some(cb) <- cfgB) {
            let oldPvOpt = ca.Providers.get("c178-p")
            let newPvOpt = cb.Providers.get("c178-p")
            let oldRpOpt = ca.RuleProviders.get("c178-r")
            let newRpOpt = cb.RuleProviders.get("c178-r")
            if (let Some(oldPv) <- oldPvOpt) {
                if (let Some(newPv) <- newPvOpt) {
                    check("c178 B serial differs", oldPv.Serial() != newPv.Serial(), true)
                    check("c178 B old proxy closed", oldPv.Closed(), true)
                    check("c178 B new proxy alive", newPv.Closed(), false)
                    if (let Some(oldRp) <- oldRpOpt) {
                        if (let Some(newRp) <- newRpOpt) {
                            check("c178 B old rule closed", oldRp.Closed(), true)
                            check("c178 B new rule alive", newRp.Closed(), false)

                            // C：把**同一个 cfg 对象**再应用一遍（= hub.Reload 对已存储 cfg 二次 ApplyConfig 的形状）。
                            // 这一腿是身份戳存在的理由：没有 Serial 比较就会关掉在用的 provider，面板从此静默降级。
                            executor.ApplyConfig(cb, true)
                            check("c178 C in-use proxy NOT closed", newPv.Closed(), false)
                            check("c178 C in-use rule NOT closed", newRp.Closed(), false)

                            // D：新配置里没有这两个 provider ⇒ 走"删除"分支，旧的同样要关。
                            let cfgD = apply178("D", yaml178("", "", false))
                            if (let Some(cd) <- cfgD) {
                                // 注意别断言 "Providers 为空"：config.Parse 会自己塞内置
                                // compatible provider（日志里的 `default` 等，实测 cfgD 有 2 个键），
                                // 本腿要钉的是"我们那个名字已不在表里"。
                                check("c178 D name absent from map", cd.Providers.get("c178-p").isSome(), false)
                                check("c178 D removed proxy closed", newPv.Closed(), true)
                                check("c178 D removed rule closed", newRp.Closed(), true)
                            } else {
                                check("c178 D cfg some", false, true)
                            }
                        } else {
                            check("c178 B new rule registered", false, true)
                        }
                    } else {
                        check("c178 B old rule registered", false, true)
                    }
                } else {
                    check("c178 B new proxy registered", false, true)
                }
            } else {
                check("c178 B old proxy registered", false, true)
            }
        } else {
            check("c178 B cfg some", false, true)
        }
    }
}
