// #23 归因微基准：把 shadow-tls v3 数据面"每字节多做的功"拆成可比单价。
// 三条腿都是单线程、同一进程内跑完，只测仓颉侧纯计算，不含 syscall。
//   A  v3 链式 HMAC-SHA1（逐记录 write + sumKeep + write(mac4)，照 transport/shadowtls/v3.cj:373/375 的形状）
//   B  裸 SHA1 一次性 write 到底、只在末尾 finish（隔离出 process() 的 80 轮 + 每块 Array<UInt32>(80) 分配）
//   C  切片赋值 dst[0..L]=src[0..L] 的搬运单价（给"整段临时拷贝"那几项定标尺）
package sha1bench

import std.time.DateTime
import mihomo.common.crypto.HMAC
import mihomo.common.sha1.SHA1

let GB: Int64 = 1073741824

func rate(bytes: Int64, ns: Int64): Float64 {
    return Float64(bytes) / Float64(ns) * 1000000000.0 / 1048576.0
}

func mkdata(n: Int64): Array<Byte> {
    let a = Array<Byte>(n, { i => UInt8((i * 31 + 7) & 0xff) })
    return a
}

func armA(data: Array<Byte>, total: Int64): Float64 {
    let key = "pass".toArray()
    let h = HMAC(SHA1(), key)
    let L = data.size
    var done = 0
    var sink = 0
    let t0 = DateTime.now().toUnixTimeStamp().toNanoseconds()
    while (done < total) {
        h.write(data)
        let mac = h.sumKeep()
        h.write(mac[0..4])
        sink += mac.size
        done += L
    }
    let ns = DateTime.now().toUnixTimeStamp().toNanoseconds() - t0
    if (sink < 0) {
        println("unreachable ${sink}")
    }
    return rate(done, ns)
}

func armB(data: Array<Byte>, total: Int64): Float64 {
    let d = SHA1()
    let L = data.size
    var done = 0
    let t0 = DateTime.now().toUnixTimeStamp().toNanoseconds()
    while (done < total) {
        d.write(data)
        done += L
    }
    let out = d.finish()
    let ns = DateTime.now().toUnixTimeStamp().toNanoseconds() - t0
    if (out.size == 0) {
        println("unreachable")
    }
    return rate(done, ns)
}

func armC(data: Array<Byte>, total: Int64): Float64 {
    let L = data.size
    let dst = Array<Byte>(L, repeat: 0)
    var done = 0
    var sink = 0
    let t0 = DateTime.now().toUnixTimeStamp().toNanoseconds()
    while (done < total) {
        dst[0..L] = data[0..L]
        sink += Int64(dst[0])
        done += L
    }
    let ns = DateTime.now().toUnixTimeStamp().toNanoseconds() - t0
    if (sink < 0) {
        println("unreachable ${sink}")
    }
    return rate(done, ns)
}

main() {
    let total = GB
    println("#23 单价微基准（单线程，纯计算，每臂 ${total / 1048576} MB）")
    for (l in [4096, 8192, 16384]) {
        let data = mkdata(l)
        let a = armA(data, total)
        let b = armB(data, total)
        let c = armC(data, total)
        println("L=${l}B  A 链式HMAC-SHA1=${Int64(a)} MB/s  B 裸SHA1=${Int64(b)} MB/s  C 切片搬运=${Int64(c)} MB/s")
    }
    // 复跑一遍看散布（同进程、同数据 ⇒ 差异只来自运行态）
    let data = mkdata(8192)
    println("复跑 L=8192：A=${Int64(armA(data, total))} B=${Int64(armB(data, total))} C=${Int64(armC(data, total))} MB/s")
}
