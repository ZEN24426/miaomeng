// #84 的单价归因件（任务 #84 原文是"未归因"，所以先量再改）。
// 被量的东西：log.ColorsEnabled() 在 colorsRef=false 时会走
//   if (let Some(v) <- getVariable("CLICOLOR_FORCE")) { return v != "0" }
// 而 printLog 已经把级别门放在前面 ⇒ 每**输出一条**日志就有一次 getenv + Option<String> 装箱。
// 这一刀值不值得切，取决于它到底多少 ns，以及命不命中都分不分配 —— 三条腿分开测：
//   hit    环境变量存在（批 159-B 起的真实形态：宿主 CLI 会留 CLICOLOR_FORCE=""）
//   miss   环境变量不存在（守护进程常态，getenv 未命中）
//   cached 改法：原子量缓存已决结果（stage/log84.cj 的 tri-state），命中缓存后零 getenv
// 用法：bench84.bin [hit|miss|cached]；不带参数则三臂同轮交替跑（坑 454：只有同轮配对差值可信）。
// 分配对照另用外层 shell 的 RUSAGE_CHILDREN.maxrss/d_minflt 逐臂单跑取差（本机没有 /usr/bin/time）。
import std.env.{getVariable, setVariable}
import std.sync.AtomicUInt32
import std.time.*

let N: Int64 = 1000000
let REPS: Int64 = 7

// 与 log.cj 里同名量等价的缓存：0=未决 1=开 2=关
let cacheRef: AtomicUInt32 = AtomicUInt32(0)

func benchHit(): Int64 {
    var hits: Int64 = 0
    var i: Int64 = 0
    while (i < N) {
        if (let Some(v) <- getVariable("CJ_BENCH84")) {
            if (v != "0") {
                hits += 1
            }
        }
        i += 1
    }
    return hits
}

func benchMiss(): Int64 {
    var hits: Int64 = 0
    var i: Int64 = 0
    while (i < N) {
        if (let Some(v) <- getVariable("CJ_BENCH84_ABSENT")) {
            if (v != "0") {
                hits += 1
            }
        }
        i += 1
    }
    return hits
}

func cachedEnabled(): Bool {
    let v = cacheRef.load()
    if (v != 0) {
        return v == 1
    }
    var n: UInt32 = 2
    if (let Some(s) <- getVariable("CJ_BENCH84")) {
        if (s != "0") {
            n = 1
        }
    }
    cacheRef.store(n)
    return n == 1
}

func benchCached(): Int64 {
    var hits: Int64 = 0
    var i: Int64 = 0
    while (i < N) {
        if (cachedEnabled()) {
            hits += 1
        }
        i += 1
    }
    return hits
}

func nsNow(): Int64 {
    return DateTime.now().toUnixTimeStamp().toNanoseconds()
}

main(args: Array<String>) {
    setVariable("CJ_BENCH84", "1")
    var only = ""
    if (args.size > 0) {
        only = args[0]
    }
    var sink: Int64 = 0
    if (only != "") {
        // 单臂模式：外层脚本逐臂起进程，配 maxrss/页错误读堆行为
        let t0 = nsNow()
        if (only == "hit") {
            sink = sink + benchHit()
        } else if (only == "miss") {
            sink = sink + benchMiss()
        } else {
            sink = sink + benchCached()
        }
        let ns = nsNow() - t0
        let armNs = ns / N
        println("single ${only} nsop=${armNs}")
        println("SINK=${sink}")
        return
    }
    for (r in 1..REPS + 1) {
        // 轮转先后手，避免固定顺序的漂移全压在同一臂上
        let order = r % 3
        var nsHit: Int64 = 0
        var nsMiss: Int64 = 0
        var nsCached: Int64 = 0
        if (order == 0) {
            let a = nsNow()
            sink = sink + benchHit()
            nsHit = nsNow() - a
            let b = nsNow()
            sink = sink + benchMiss()
            nsMiss = nsNow() - b
            let c = nsNow()
            sink = sink + benchCached()
            nsCached = nsNow() - c
        } else if (order == 1) {
            let c = nsNow()
            sink = sink + benchCached()
            nsCached = nsNow() - c
            let a = nsNow()
            sink = sink + benchHit()
            nsHit = nsNow() - a
            let b = nsNow()
            sink = sink + benchMiss()
            nsMiss = nsNow() - b
        } else {
            let b = nsNow()
            sink = sink + benchMiss()
            nsMiss = nsNow() - b
            let c = nsNow()
            sink = sink + benchCached()
            nsCached = nsNow() - c
            let a = nsNow()
            sink = sink + benchHit()
            nsHit = nsNow() - a
        }
        let h = nsHit / N
        let m = nsMiss / N
        let c = nsCached / N
        println("r${r} hit_nsop=${h} miss_nsop=${m} cached_nsop=${c}")
    }
    println("SINK=${sink}")
}
