package verify

// 176A 面：重构 Step2-⑥（任务 #84）给 log.ColorsEnabled() 加「环境探测进程内缓存」后的行为对拍。
// 本面锁三件事，各自对应一条反向对照（见 gate/nc176.sh，三条都必须变红）：
//   NC-A 删掉缓存、退回每条日志一次 getenv ⇒ 176A.cache-ignores-* 三条红；
//   NC-B 短路掉 colorsRef 那条显式开关通道     ⇒ 176A.set-true-wins / set-true-beats-force-0 红；
//   NC-C 把未决时的兜底 2=关 写成 1=开        ⇒ 176A.env-absent-default-off 红。
// 口径：缓存是**有意的语义收窄**（对齐 logrus EnvironmentOverrideColors 在 formatter 装配期读一次），
// 所以「运行期改环境不被观测」不是缺陷而是本刀的定义，B 段把它钉住；而颜色/格式的绝对正确性
// 仍归批 159 的 oracle 逐字节对拍，不在这里重复声称（坑 482 空洞判据）。
// 前提：跑测环境必须 unset CLICOLOR_FORCE/CLICOLOR（批 159 起的老口径），A 段的绝对值断言才成立；
//      腿里以 `env -u` 定死起点，不靠调用方记得清。
import mihomo.log
import std.env.{getVariable, setVariable, removeVariable}

public func tLogEnv176() {
    // ---- A 段：起点 + 稳定性 ----
    removeVariable("CLICOLOR_FORCE")
    let base = log.ColorsEnabled()
    check("176A.env-absent-default-off", base, false)
    check("176A.second-call-stable", log.ColorsEnabled(), base)
    var same = true
    var i = Int64(0)
    while (i < 200) {
        if (log.ColorsEnabled() != base) {
            same = false
        }
        i += 1
    }
    check("176A.repeat-200-stable", same, true)

    // ---- B 段：缓存落定后，运行期改环境不得被观测 ----
    setVariable("CLICOLOR_FORCE", "1")
    check("176A.cache-ignores-force-1", log.ColorsEnabled(), false)
    setVariable("CLICOLOR_FORCE", "0")
    check("176A.cache-ignores-force-0", log.ColorsEnabled(), false)
    removeVariable("CLICOLOR_FORCE")
    check("176A.cache-ignores-remove", log.ColorsEnabled(), false)

    // ---- C 段：SetColors 优先级高于环境，且与缓存互不干扰 ----
    log.SetColors(true)
    check("176A.set-true-wins", log.ColorsEnabled(), true)
    setVariable("CLICOLOR_FORCE", "0")
    check("176A.set-true-beats-force-0", log.ColorsEnabled(), true)
    removeVariable("CLICOLOR_FORCE")
    log.SetColors(false)
    check("176A.set-false-back-to-cached-off", log.ColorsEnabled(), false)
    var k = Int64(0)
    var last = true
    while (k < 10) {
        log.SetColors(true)
        log.SetColors(false)
        last = log.ColorsEnabled()
        k += 1
    }
    check("176A.toggle-10-settles-off", last, false)

    // ---- D 段：这一刀不碰格式化本身 ----
    log.SetColors(false)
    check("176A.plain-when-off", log.FormatEventLine(log.Event(log.LogLevel.INFO, "abc")).startsWith(
        "time=\""), true)
    log.SetColors(true)
    let esc = "\u{1b}"
    check("176A.colored-when-on", log.FormatEventLine(log.Event(log.LogLevel.INFO, "abc")).contains(
        "${esc}[36mINFO${esc}[0m["), true)
    log.SetColors(false)
    check("176A.restore-plain-after-toggle", log.FormatEventLine(log.Event(log.LogLevel.INFO, "abc")).startsWith(
        "time=\""), true)
    // 收尾自证：把环境恢复成"未设"，免得本面的探针漏给后面的面（坑 458 的隔离口径）
    var stillSet = false
    if (let Some(_) <- getVariable("CLICOLOR_FORCE")) {
        stillSet = true
    }
    check("176A.env-restored-unset", stillSet, false)
}
