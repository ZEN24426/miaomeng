package verify

import std.fs

import mihomo.common.utils.WaitGroup
import mihomo.component.resource
import mihomo.constant
import mihomo.constant.provider as P
import mihomo.rules
import mihomo.rules.provider as RP

// 重构 Step 2-③（任务 #81）：`rules/provider/provider.cj` 的 `StrategyHolder.v` 从裸
// `var`（跨线程零同步）换成「不可变 StrategyNode + AtomicReference」。必须成立的两件事：
//   A 段 —— set/get 的语义与裸 var 逐条一致，含两个易被"顺手改坏"的分支：
//          payload 作为 fallback 在构造期就灌进 holder（:93）、Update 是**整块替换**
//          而不是与旧策略合并（:102 的回调）；
//   D 段 —— 写侧（fetcher 线程）与读侧（数据面）真并发时，读到的策略快照必须自洽，
//          且最后一次写入最终可见（裸 var 的两种坏法：读到半构造对象、旧值被钉死）。
//
// 撕裂为什么可判定（不是靠调度运气）：读侧先 `Strategy()` 拿到一个 RuleStrategy，
// 之后 Count()/Match 全部作用在**同一个对象**上。每个发布的规则集都满足不变式
//   「含哨兵 final172.example」⟺「条数 == 该版本的 size」，
// 于是「Count 说这是新版本、哨兵却不在」就是构造未完成的直接证据，与线程交错无关。
// 若改成在一条规则集里分两次 get()，Count 与 Match 可能跨更新，判据就成了噪声（坑 480）。
//
// 反向对照：见 gate/nc172.sh 三条注入（都必须变红，坑 489）——
//   NC-A set() 空操作 ⇒ 172A.count-after-construct / update-visible / final-visible 红；
//   NB-B get() 缓存首个节点（旧值钉死）⇒ D 段 final-visible 红；
//   NC-C set() 改成往旧策略里追加（不整块替换）⇒ 172A.replaced-not-merged 红。

// 第 i 版规则集：稳定项 + 版本独有项 + 哨兵，条数随版本变化，便于从 Count 反推版本。
func rulesOf172(round: Int64): String {
    return "a1.example\nr${round}.example\nfinal172.example\n"
}

func sizeOf172(): Int64 {
    return 3
}

class Reader172 {
    let p: RP.RuleSetProvider
    let helper: constant.RuleMatchHelper
    let goal: Int64
    let wg: WaitGroup
    var reads: Int64 = 0
    var torn: Int64 = 0
    var errs: Int64 = 0
    var sawFinal: Bool = false
    var stalled: Bool = false

    init(p: RP.RuleSetProvider, helper: constant.RuleMatchHelper, goal: Int64, wg: WaitGroup) {
        this.p = p
        this.helper = helper
        this.goal = goal
        this.wg = wg
    }

    // 快照一致性：Count 与哨兵必须来自同一对象且互相印证。
    func once172(): Bool {
        let cast = p.Strategy() as RP.RuleStrategy
        if (cast.isNone()) {
            errs += 1
            return false
        }
        let st = cast.getOrThrow()
        let n = st.Count()
        let meta = constant.Metadata()
        meta.Host = "final172.example"
        let hitSentinel = st.Match(meta, helper)
        let hitStable = st.Match(hostMeta172("a1.example"), helper)
        // 只有两种合法形状：尚未装载（0 条、无哨兵）或某个已发布版本（size 条、有哨兵有稳定项）。
        if (!(n == 0 && !hitSentinel) && !(n == sizeOf172() && hitSentinel && hitStable)) {
            torn += 1
        }
        if (n == sizeOf172() && hitSentinel) {
            sawFinal = true
        }
        return true
    }

    func hostMeta172(h: String): constant.Metadata {
        let m = constant.Metadata()
        m.Host = h
        return m
    }

    // 读满 goal 次且见到最终版本才收工；spins 上限是防呆闸——宁可记下 stalled 让断言变红，
    // 也不吊死整套跑（裸 var 的"旧值钉死"坏法正是靠这条抓，没有上限就会永远出不来）。
    func run(): Unit {
        var spins: Int64 = 0
        while ((reads < goal || !sawFinal) && spins < goal * 200) {
            try {
                if (once172()) {
                    reads += 1
                }
            } catch (e: Exception) {
                errs += 1
            }
            spins += 1
        }
        stalled = !sawFinal || reads < goal
        wg.Done()
    }
}

class Writer172 {
    let p: RP.RuleSetProvider
    let fv: resource.FileVehicle
    let rounds: Int64
    let wg: WaitGroup
    var updates: Int64 = 0
    var errs: Int64 = 0

    init(p: RP.RuleSetProvider, fv: resource.FileVehicle, rounds: Int64, wg: WaitGroup) {
        this.p = p
        this.fv = fv
        this.rounds = rounds
        this.wg = wg
    }

    // File 车辆不启 pullLoop（resource.cj 的 startPullLoop 对 VehicleType.File 直接 return），
    // 所以这里手动驱动 Update —— 它跑在本线程，正是生产里 fetcher ticker 线程的位置：
    // onUpdate（⇒ StrategyHolder.set）确实在**非读侧线程**上发生。
    func run(): Unit {
        for (i in 0..rounds) {
            try {
                fv.Write(rulesOf172(i).toArray())
                p.Update()
                updates += 1
            } catch (e: Exception) {
                errs += 1
            }
        }
        wg.Done()
    }
}

public func tStrategy172() {
    let helper = constant.RuleMatchHelper(None, None, None)
    let path = "/tmp/deveco/verify_strategy172.txt"

    // ---- A 段：语义与裸 var 逐条对齐 ----
    fvWrite172(path, rulesOf172(0))
    let fvA = resource.FileVehicle(path)
    let pA = RP.RuleSetProvider("rs172a", P.RuleBehavior.Domain, P.RuleFormat.TextRule,
        Duration.second * 3600, fvA, Array<String>(0, repeat: ""), rules.ParseRule)
    // 构造期 holder 是空策略（NewStrategy），payload 为空则不动它
    check("172A.empty-before-initial", pA.Count(), 0)
    check("172A.sentinel-absent-before-initial",
        matchSnapshot172(pA, helper, "final172.example"), false)
    pA.Initial()
    check("172A.count-after-initial", pA.Count(), sizeOf172())
    check("172A.sentinel-after-initial", matchSnapshot172(pA, helper, "final172.example"), true)
    check("172A.stable-after-initial", matchSnapshot172(pA, helper, "a1.example"), true)
    check("172A.version0-only", matchSnapshot172(pA, helper, "r0.example"), true)
    check("172A.strategy-cast", (pA.Strategy() as RP.RuleStrategy).isSome(), true)

    // 整块替换，不是合并：r0 的独有条目在写入第 1 版后必须消失。
    fvWrite172(path, rulesOf172(1))
    pA.Update()
    check("172A.update-visible-count", pA.Count(), sizeOf172())
    check("172A.replaced-not-merged", matchSnapshot172(pA, helper, "r0.example"), false)
    check("172A.new-version-visible", matchSnapshot172(pA, helper, "r1.example"), true)
    check("172A.stable-survives", matchSnapshot172(pA, helper, "a1.example"), true)
    pA.Close()

    // payload 分支（provider.cj:93）：构造期就把内联 payload 灌进 holder，Initial 前即可见。
    fvWrite172(path, rulesOf172(2))
    let fvB = resource.FileVehicle(path)
    let pB = RP.RuleSetProvider("rs172b", P.RuleBehavior.Domain, P.RuleFormat.TextRule,
        Duration.second * 3600, fvB, ["pay172.example"], rules.ParseRule)
    check("172A.payload-count", pB.Count(), 1)
    check("172A.payload-visible", matchSnapshot172(pB, helper, "pay172.example"), true)
    pB.Initial()
    check("172A.payload-overridden-by-file", matchSnapshot172(pB, helper, "pay172.example"), false)
    check("172A.file-count-after-initial", pB.Count(), sizeOf172())
    pB.Close()

    // ---- D 段：1 写 4 读真并发 ----
    fvWrite172(path, rulesOf172(0))
    let fvC = resource.FileVehicle(path)
    let pC = RP.RuleSetProvider("rs172c", P.RuleBehavior.Domain, P.RuleFormat.TextRule,
        Duration.second * 3600, fvC, Array<String>(0, repeat: ""), rules.ParseRule)
    pC.Initial()
    let nread: Int64 = 4
    let goal: Int64 = 1500
    let wr: Int64 = 400
    let wg = WaitGroup()
    wg.Add(nread + 1)
    let writer = Writer172(pC, fvC, wr, wg)
    let readers = [
        Reader172(pC, helper, goal, wg), Reader172(pC, helper, goal, wg),
        Reader172(pC, helper, goal, wg), Reader172(pC, helper, goal, wg)
    ]
    spawn {
        writer.run()
    }
    for (r in readers) {
        spawn {
            r.run()
        }
    }
    wg.Wait()

    var readsAll: Int64 = 0
    var tornAll: Int64 = 0
    var errsAll: Int64 = 0
    var stalledAll: Int64 = 0
    var finalsAll: Int64 = 0
    for (r in readers) {
        readsAll += r.reads
        tornAll += r.torn
        errsAll += r.errs
        finalsAll += if (r.sawFinal) { 1 } else { 0 }
        if (r.stalled) {
            stalledAll += 1
        }
    }
    println("172D.reads=${readsAll} (>=${goal * nread}) updates=${writer.updates} " +
        "finals=${finalsAll}/${nread} torn=${tornAll} errs=${errsAll + writer.errs}")
    // 空洞守卫（坑 482）：读不到东西的话，"没崩""没撕裂"全是白给的。
    check("172D.readers-actually-read", readsAll >= goal * nread, true)
    check("172D.no-write-errors", writer.errs, 0)
    check("172D.no-read-errors", errsAll, 0)
    check("172D.no-torn-snapshot", tornAll, 0)
    // 最后一次写入必须最终可见：每个读侧线程都得亲眼看全过最终版本。
    check("172D.final-visible-to-all-readers", stalledAll, 0)
    check("172D.last-write-wins", matchSnapshot172(pC, helper, "final172.example"), true)
    check("172D.final-count", pC.Count(), sizeOf172())
    pC.Close()

    fs.removeIfExists(path, recursive: true)
}

// 读侧快照匹配：先取一次 Strategy()，再在这**同一个对象**上匹配，
// 这样"命中与否"与"条数"描述的是同一版本，判据与线程交错无关。
func matchSnapshot172(p: RP.RuleSetProvider, helper: constant.RuleMatchHelper, host: String): Bool {
    let cast = p.Strategy() as RP.RuleStrategy
    if (cast.isNone()) {
        return false
    }
    let m = constant.Metadata()
    m.Host = host
    return cast.getOrThrow().Match(m, helper)
}

func fvWrite172(path: String, content: String): Unit {
    resource.FileVehicle(path).Write(content.toArray())
}
