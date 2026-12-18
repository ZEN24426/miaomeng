package verify

import std.env
import std.sync.AtomicInt64

import mihomo.common.dnsmsg.*
import mihomo.hub.entry

// Stats 汇总通过/失败计数（check 框架；原子计数：服务端测试线程与主线程并发）。
class Stats {
    public static let pass = AtomicInt64(0)
    public static let fail = AtomicInt64(0)
}

// check 三参断言：got == want 计 pass，否则计 fail 并打印差异。
public func check(name: String, got: String, want: String): Unit {
    if (got == want) {
        Stats.pass.fetchAdd(1)
    } else {
        Stats.fail.fetchAdd(1)
        println("FAIL ${name}\n  got : ${got}\n  want: ${want}")
    }
}

public func check(name: String, got: Int64, want: Int64): Unit {
    if (got == want) {
        Stats.pass.fetchAdd(1)
    } else {
        Stats.fail.fetchAdd(1)
        println("FAIL ${name}\n  got : ${got}\n  want: ${want}")
    }
}

public func check(name: String, got: Bool, want: Bool): Unit {
    check(name, got.toString(), want.toString())
}

public func check(name: String, got: Array<UInt8>, want: Array<UInt8>): Unit {
    if (bytesEq(got, want)) {
        Stats.pass.fetchAdd(1)
    } else {
        Stats.fail.fetchAdd(1)
        println("FAIL ${name}\n  got : ${hexStr(got)}\n  want: ${hexStr(want)}")
    }
}

// checkThrows 断言 f 抛 DnsException（含 ErrBuf 等子类）。
public func checkThrows(name: String, f: () -> Unit): Unit {
    try {
        f()
        Stats.fail.fetchAdd(1)
        println("FAIL ${name}\n  got : no exception\n  want: DnsException")
    } catch (e: DnsException) {
        Stats.pass.fetchAdd(1)
    }
}

// bytes 把 Int64 字面量数组转成字节数组（测试向量书写辅助）。
public func bytes(v: Array<Int64>): Array<UInt8> {
    return Array<UInt8>(v.size, { i => UInt8(v[i]) })
}

func bytesEq(a: Array<UInt8>, b: Array<UInt8>): Bool {
    if (a.size != b.size) {
        return false
    }
    for (i in 0..a.size) {
        if (a[i] != b[i]) {
            return false
        }
    }
    return true
}

func hexStr(b: Array<UInt8>): String {
    let hexChars = ["0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "a", "b", "c", "d", "e", "f"]
    var s = ""
    for (e in b) {
        s += hexChars[Int64(e >> 4)]
        s += hexChars[Int64(e & 0xF)]
    }
    return s
}

main() {
    // 与 mihomo-cli 同形：第一条语句就把 [SIGHUP,SIGINT,SIGTERM] 屏蔽在线程组组长上。
    // 批 152-A 的 D 段（SignalPump 走真实的进程级投递）依赖这一点：组长未屏蔽时内核会在
    // 入队前就把信号丢弃（见 t_signal152.cj 的 B 段与 signal.cj 头部第 5 条）。
    // 副作用：本进程对 `kill -TERM` 只挂起不响应，跑它的脚本要用 timeout -s KILL 兜底。
    entry.ArmSignals()
    // VERIFY_ONLY=162P：批 162-A JSON Marshal 微基准（计时面，不做全量）。
    if (env.getVariable("VERIFY_ONLY") == "162P") {
        tMarshalPerf162()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=163G：批 163-#14 GEOSITE 加载路径的分段 RSS/耗时归因（度量面，不做全量）。
    if (env.getVariable("VERIFY_ONLY") == "163G") {
        tGeoMem163()
        let pG = Stats.pass.load()
        let fG = Stats.fail.load()
        println("pass=${pG} fail=${fG}")
        println("RESULT: PASS")
        return
    }
    // VERIFY_ONLY=163V：批 163-#14 多位 varint 条目长度的 memconservative 回归面。
    if (env.getVariable("VERIFY_ONLY") == "163V") {
        tGeoVarint163()
        let pV = Stats.pass.load()
        let fV = Stats.fail.load()
        println("pass=${pV} fail=${fV}")
        if (fV > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=164Q：批 164 QUIC 服务端入队侧背压 + packStreams 游标消费。
    if (env.getVariable("VERIFY_ONLY") == "164Q") {
        tQuicBp164()
        let pQ = Stats.pass.load()
        let fQ = Stats.fail.load()
        println("pass=${pQ} fail=${fQ}")
        if (fQ > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=166T：隧道面的重复压力跑（批 166 撞过一次 writeback 竞态后加的回归台）。
    // 只看「有没有异常中断」：tTunnel 依赖包级全局（registry / 状态机）不可重入，第 2 次起
    // `registry nat new`、`status initial suspend` 必然各 FAIL 一条——那是复用副作用，不是内核缺陷。
    if (env.getVariable("VERIFY_ONLY") == "166T") {
        let nT = 60
        var iT: Int64 = 0
        while (iT < nT) {
            tTunnel()
            iT += 1
        }
        let pT = Stats.pass.load()
        let fT = Stats.fail.load()
        println("times=${nT} pass=${pT} fail=${fT}")
        if (fT > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=173A：重构 Step2-④ ToLower/ToUpper 零分配早返回的等价性对拍（非性能凭据）。
    if (env.getVariable("VERIFY_ONLY") == "173A") {
        tLower173()
        let pB1 = Stats.pass.load()
        let fB1 = Stats.fail.load()
        println("pass=${pB1} fail=${fB1}")
        if (fB1 > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=177A：重构 Step2 追加（任务 #95 定案）padTo 零装箱的逐字节等价面。
    if (env.getVariable("VERIFY_ONLY") == "177A") {
        tLogTs177()
        let pC7 = Stats.pass.load()
        let fC7 = Stats.fail.load()
        println("pass=${pC7} fail=${fC7}")
        if (fC7 > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=176A：重构 Step2-⑥（任务 #84）ColorsEnabled 环境探测缓存的行为面。
    if (env.getVariable("VERIFY_ONLY") == "176A") {
        tLogEnv176()
        let pC6 = Stats.pass.load()
        let fC6 = Stats.fail.load()
        println("pass=${pC6} fail=${fC6}")
        if (fC6 > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=175A：批 175 RULE-SET 决策路径接线（providers 无锁快照）的语义面。
    if (env.getVariable("VERIFY_ONLY") == "175A") {
        tRuleset175()
        let pA10 = Stats.pass.load()
        let fA10 = Stats.fail.load()
        println("pass=${pA10} fail=${fA10}")
        if (fA10 > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=172A：重构 Step2-③ StrategyHolder 去锁到 AtomicReference<StrategyNode> 的语义 + 并发面。
    if (env.getVariable("VERIFY_ONLY") == "172A") {
        tStrategy172()
        let pA9 = Stats.pass.load()
        let fA9 = Stats.fail.load()
        println("pass=${pA9} fail=${fA9}")
        if (fA9 > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=171A：重构 Step2-② 日志面（level 原子化 + 无订阅者 Add 短路）的语义与并发面。
    if (env.getVariable("VERIFY_ONLY") == "171A") {
        tLog171()
        let pA8 = Stats.pass.load()
        let fA8 = Stats.fail.load()
        println("pass=${pA8} fail=${fA8}")
        if (fA8 > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=170A：重构 Step2-① Pointer<T> 去锁换底到 AtomicOptionReference 的语义 + 并发面。
    if (env.getVariable("VERIFY_ONLY") == "170A") {
        tAtomic170()
        let pA7 = Stats.pass.load()
        let fA7 = Stats.fail.load()
        println("pass=${pA7} fail=${fA7}")
        if (fA7 > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=169F：批 169 额度抽干时 FIN 仍须送达（服务端零长帧不受流控门）。
    if (env.getVariable("VERIFY_ONLY") == "169F") {
        tQuicFin169()
        let pQ9 = Stats.pass.load()
        let fQ9 = Stats.fail.load()
        println("pass=${pQ9} fail=${fQ9}")
        if (fQ9 > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=168P：批 168 QuicClient 收包/处理分锁的语义与排队时延面。
    if (env.getVariable("VERIFY_ONLY") == "168P") {
        tQuicPoll168()
        tQuicFair168()
        let pQ8 = Stats.pass.load()
        let fQ8 = Stats.fail.load()
        println("pass=${pQ8} fail=${fQ8}")
        if (fQ8 > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=167C：批 167 QUIC 拥塞控制的 RTT / 时间阈值 / 初始窗口口径面。
    if (env.getVariable("VERIFY_ONLY") == "167C") {
        tQuiccc167()
        let pC = Stats.pass.load()
        let fC = Stats.fail.load()
        println("pass=${pC} fail=${fC}")
        if (fC > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=166P：批 166 GET /proxies 渲染链（JsonMapping 免 parse）对拍面。
    if (env.getVariable("VERIFY_ONLY") == "166P") {
        tProxies166()
        let pP = Stats.pass.load()
        let fP = Stats.fail.load()
        println("pass=${pP} fail=${fP}")
        if (fP > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=165D：批 165 structure.Decoder 解码快路语义等价面。
    if (env.getVariable("VERIFY_ONLY") == "165D") {
        tStruct165()
        let pD = Stats.pass.load()
        let fD = Stats.fail.load()
        println("pass=${pD} fail=${fD}")
        if (fD > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=163R：批 163 路由树缓存键抗碰撞（L3 medium 修复面）。
    if (env.getVariable("VERIFY_ONLY") == "163R") {
        tRouteCache163()
        let pR = Stats.pass.load()
        let fR = Stats.fail.load()
        println("pass=${pR} fail=${fR}")
        if (fR > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=162E：仅跑批 162-E（HTTP 入站明文转发连接复用）向量。
    if (env.getVariable("VERIFY_ONLY") == "162E") {
        tHttpInboundClose162()
        let pE = Stats.pass.load()
        let fE = Stats.fail.load()
        println("pass=${pE} fail=${fE}")
        if (fE > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=149：仅跑批 149 向量，便于快速迭代（不影响全量运行）。
    if (env.getVariable("VERIFY_ONLY") == "149") {
        tTunPolicy149()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=150：仅跑批 150（REALITY/uTLS）向量。
    if (env.getVariable("VERIFY_ONLY") == "150") {
        tReality150()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=150B：仅跑批 150-B（TLS 1.3 key schedule + 记录层）向量。
    if (env.getVariable("VERIFY_ONLY") == "150B") {
        tReality150B()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=150C：仅跑批 150-C（uTLS 指纹表）向量。
    if (env.getVariable("VERIFY_ONLY") == "150C") {
        tReality150C()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=150D1：仅跑批 150-D1（最小 DER/X.509 读取器）向量。
    if (env.getVariable("VERIFY_ONLY") == "150D1") {
        tReality150D1()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=150D：仅跑批 150-D2（REALITY 客户端走私/核验）向量。
    if (env.getVariable("VERIFY_ONLY") == "150D") {
        tReality150D()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=150E1：仅跑批 150-E1（REALITY 服务端证书模板 / DER 写侧）向量。
    if (env.getVariable("VERIFY_ONLY") == "150E1") {
        tReality150E1()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=150E2：仅跑批 150-E2（TLS 1.3 服务端状态机）向量。
    if (env.getVariable("VERIFY_ONLY") == "150E2") {
        tReality150E2()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=150E3：仅跑批 150-E3（REALITY 服务端装配层）向量。
    if (env.getVariable("VERIFY_ONLY") == "150E3") {
        tReality150E3()
        tReality150E4()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=152A：仅跑批 152-A（信号处理 / common.signal + hub/entry.SignalPump）向量。
    if (env.getVariable("VERIFY_ONLY") == "152A") {
        tSignal152()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=153A：仅跑批 153-A（TLS 握手截止 / component.tls.HandshakeTimeoutMs + DoT 接线）。
    // 这条是计时敏感用例，单独留开关便于连跑压抖动。
    if (env.getVariable("VERIFY_ONLY") == "153A") {
        tDnsHsTimeout153()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=153B：仅跑批 153-B（资源下载 httpGet 的 TLS 握手截止）。
    if (env.getVariable("VERIFY_ONLY") == "153B") {
        tHttpClientGet()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=153C：仅跑批 153-C（URLTest 健康检查的 TLS 握手截止）。
    if (env.getVariable("VERIFY_ONLY") == "153C") {
        tAdapterURLTest()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=153D：仅跑批 153 附带修复（route /logs WebSocket 帧读取去抖）。
    if (env.getVariable("VERIFY_ONLY") == "153D") {
        tRoute()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=151B：仅跑批 151-B（Snell userkey：请求头 ClientID 字节形态 + NewSnell 矩阵 + v6 回环）。
    if (env.getVariable("VERIFY_ONLY") == "151B") {
        tSnell151B()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=151BE：仅跑批 151-B 的 Go 真库互通（上游 tip snell v6 + userkey）。
    if (env.getVariable("VERIFY_ONLY") == "151BE") {
        tSnell151B()
        tSnell151BE2e()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=151C：仅跑批 151-C（gost WebSocket 出站：WS + smux mux + ?ed= 早期数据）。
    if (env.getVariable("VERIFY_ONLY") == "151C") {
        tGost151C()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=151CE：仅跑批 151-C 的 Go 真库互通（gobwas/ws + metacubex/smux）。
    if (env.getVariable("VERIFY_ONLY") == "151CE") {
        tGost151C()
        tGost151CE2e()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=154K：批 154-I-3 —— NextProtos 等价物（alpnExtBody/withAlpn）离线
    // 字节对拍，不需要外部进程。
    if (env.getVariable("VERIFY_ONLY") == "154K") {
        tAlpn154K()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=154L：批 154-K —— 空/"none"/未知 client-fingerprint 走 **Go 原生
    // crypto/tls 的 CH 形状**（金标准 goch_v3native.bin，掩码外逐字节），离线自洽。
    if (env.getVariable("VERIFY_ONLY") == "154L") {
        tNative154L()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=154IW：批 154-I 接线段——真 Go 1.27 TLS 服务端协商 X25519MLKEM768
    // （MLKEM154IW_PEER=127.0.0.1:PORT），由 run_mlkem154iw_e2e.sh 编排；无该环境变量则跳过。
    if (env.getVariable("VERIFY_ONLY") == "154IW") {
        tMlkem154IW()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=154I：仅跑批 154-I —— 纯仓颉 SHA3/SHAKE256 + ML-KEM-768（FIPS 203）
    // 字节级对拍（向量由 /home/zen/cjtmp/mlkem154i/gen_test.py 从 Go oracle 生成）。
    if (env.getVariable("VERIFY_ONLY") == "154I") {
        tMlkem154I()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=154H：仅跑批 154-H —— shadow-tls **v3 客户端**（sessionID 注入 /
    // streamWrapper / verifiedConn 交接）回归；STLS154H_PEER_V3 存在时额外打
    // 上游真 v3 服务端（run_stls154h_e2e.sh 编排）。
    if (env.getVariable("VERIFY_ONLY") == "154H") {
        tShadowTLS154H()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=154G：仅跑批 154-G —— shadow-tls **v3 服务端**（ClientHello HMAC
    // 认人 / 逐记录 HMAC 链 / wildcard-sni）回归，字节面钉 Go oracle
    // （/home/zen/cjtmp/vec154g）；STLS154G_SERVE=1 时改起 v3 入站等 Go 真客户端
    // （stlspeer-bin -version 3）打进来，由 run_stls154g_e2e.sh 编排。
    if (env.getVariable("VERIFY_ONLY") == "154G") {
        // serve 模式：直接进 v3 入站等 Go 客户端，不跑前置套件（runner 只等 READY）
        if (env.getVariable("STLS154G_SERVE") == "") {
            tShadowTLS()
            tShadowTLS154F()
        }
        tShadowTLS154G()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=154F：仅跑批 154-F —— shadow-tls 入站接线层（listener/shadowtls）
    // 中继模型回归；STLS154F_SERVE=1 时额外等 Go 真客户端打进来（run_stls154f_e2e.sh）。
    if (env.getVariable("VERIFY_ONLY") == "154F") {
        tShadowTLS()
        tShadowTLS154F()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=154C：仅跑批 154-C —— shadow-tls 版本校验离线面（必跑）+
    // STLS154C_PEER_* 存在时对 Go 真服务端的互通面（由 run_stls154c_e2e.sh 注入）。
    if (env.getVariable("VERIFY_ONLY") == "154C") {
        tShadowTLS()
        tShadowTLS154C()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=154BE：仅跑批 154-B 的 Go 真库互通（出站整链打 gobwas/ws + metacubex/smux）。
    if (env.getVariable("VERIFY_ONLY") == "154BE") {
        tGost151C()
        tGost154B()
        tGost151CE2e()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=154A：仅跑批 154-A（WS upgrade 校验/0-RTT/拒绝响应 + HY2 分片器复位 + random 池）。
    if (env.getVariable("VERIFY_ONLY") == "154A") {
        tWs154A()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=154B：仅跑批 154-B（gost-relay over WebSocket：ws/ws-opts 键 + 延迟剥 CONNECT 响应）。
    if (env.getVariable("VERIFY_ONLY") == "154B") {
        tGost151C()
        tGost154B()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=154D：仅跑批 154-D（vmess/vless/trojan 共用 WS 客户端传输，握手字节对 Go 1.27 oracle）。
    if (env.getVariable("VERIFY_ONLY") == "154D") {
        tWs154D()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=155：批 155（#84）YAML null 值对拍面。
    if (env.getVariable("VERIFY_ONLY") == "155") {
        tNull155()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=156C：批 156-C 入站 certificate/private-key 必填对拍面。
    if (env.getVariable("VERIFY_ONLY") == "156C") {
        tCert156C()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=158A：批 158 parse 期 geodata 全局临时应用/回滚面。
    // VERIFY_ONLY=159C：仅跑批 159-C（constant/path 目录枚举序对齐 os.ReadDir）。
    if (env.getVariable("VERIFY_ONLY") == "159C") {
        tGeo159C()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=161：批 161 收侧 ByteQueue + HY2 读路径（拼接/交界/EOF）面。
    if (env.getVariable("VERIFY_ONLY") == "161") {
        tHy2Queue161()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=160B：仅跑批 160-B（CheckRawConfigYaml 上游报错文案预检 118 面）。
    if (env.getVariable("VERIFY_ONLY") == "160B") {
        tType160()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=160A：批 160-A yaml 位置树（YPos：行号/tag/原文/重复键/别名）面。
    if (env.getVariable("VERIFY_ONLY") == "160A") {
        tPos160()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=159B：仅跑批 159-B（枚举解码期预校验 + 着色日志行）。
    if (env.getVariable("VERIFY_ONLY") == "159B") {
        tConfig()
        tEnum159()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    if (env.getVariable("VERIFY_ONLY") == "158A") {
        tGeo158A()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=153E：仅跑批 153-E（provider 初始化失败挂死 loadProvider/applyMux）。
    if (env.getVariable("VERIFY_ONLY") == "153E") {
        tHubProviderWedge153()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=152E/152F/152G：只跑 SignalPump（152E）、投递成功率测量（152F），
    // 或"先逼任务离组再测成功率"（152G），用来把"前面几段留下的状态"和"信号通路本身"分开。
    let only = env.getVariable("VERIFY_ONLY")
    if (only == "152E" || only == "152F" || only == "152G" || only == "152H") {
        if (only == "152E") {
            tSignal152E()
        } else if (only == "152F") {
            tSignal152F()
        } else if (only == "152G") {
            tSignal152G()
        } else {
            tSignal152H()
        }
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=150E6：仅跑批 150-E6（REALITY 访客回落限速 / component.ratelimit）向量。
    if (env.getVariable("VERIFY_ONLY") == "150E6") {
        tRatelimit150E6()
        tReality150E3()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=150E4：仅跑批 150-E4（REALITY 入站接线）向量。
    if (env.getVariable("VERIFY_ONLY") == "150E4") {
        tReality150E4()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=150E：批 150 的 Go 互通（需外部 REALITY 服务端，见 run_reality_e2e.sh）。
    if (env.getVariable("VERIFY_ONLY") == "150E") {
        tRealityE2E()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    // VERIFY_ONLY=150F：批 150 全家族（REALITY 客户端/服务端/D1/F 矩阵一起）。
    if (env.getVariable("VERIFY_ONLY") == "150F") {
        tReality150()
        tReality150B()
        tReality150C()
        tReality150D1()
        tReality150D()
        tReality150F()
        tReality150E1()
        tReality150E2()
        tReality150E3()
        tRatelimit150E6()
        let pOnly = Stats.pass.load()
        let fOnly = Stats.fail.load()
        println("pass=${pOnly} fail=${fOnly}")
        if (fOnly > 0) {
            println("RESULT: FAIL")
        } else {
            println("RESULT: PASS")
        }
        return
    }
    tLabels()
    tMsg()
    tEdns()
    tSvcb()
    tRr()
    tResolver()
    tFakeip()
    tEchparser()
    tDns()
    tRules()
    tMmdb()
    tGeodata()
    tGeoVarint163()
    tConfig()
    tNull155()
    tCert156C()
    tGeo158A()
    tEnum159()
    tGeo159C()
    tPos160()
    tType160()
    tHpack()
    tSniffer()
    tSnifferQUIC()
    tStatistic()
    tTunnel()
    tListener()
    tAdapter()
    tProvider()
    tOutboundgroup()
    tDeps()
    tHub()
    tOutboundProto()
    tCrypto()
    tShake()
    tVmess()
    tSs()
    tSS2022()
    tSS2022UDP()
    tObfs()
    tAnyTLS()
    tWebSocket()
    tShadowTLS()
    tShadowTLS154C()
    tShadowTLS154F()
    tShadowTLS154G()
    tShadowTLS154H()
    tMlkem154I()
    tAlpn154K()
    tMlkem154IW()
    tNative154L()
    tUnix()
    tVless()
    tTrojan()
    tTLS()
    tRoute()
    tRouteCache163()
    tHttp()
    tHttpKeepAlive()
    tHttpInboundClose162()
    tUI()
    tHTTP2()
    tH2Stream()
    tH2Server()
    tH2Session()
    tGun()
    tSmux()
    tTun()
    tTunIcmp()
    tTuicProto()
    tQuic()
    tQuicServer()
    tQuicBp164()
    tStruct165()
    tProxies166()
    tQuiccc167()
    tQuicPoll168()
    tQuicFair168()
    tQuicFin169()
    tAtomic170()
    tLog171()
    tStrategy172()
    tRuleset175()
    tLower173()
    tLogEnv176()
    tLogTs177()
    tHysteria2()
    tHy2Server()
    tHy2Bulk()
    tHy2Queue161()
    tBps()
    tGost()
    tSsh()
    tSsr()
    tDoh3()
    tEntry()
    tSnell()
    tSnellV6()
    tUpstream148()
    tTunPolicy149()
    tReality150()
    tReality150C()
    tReality150B()
    tReality150D1()
    tReality150D()
    tReality150F()
    tReality150E1()
    tReality150E2()
    tReality150E3()
    tReality150E4()
    tRatelimit150E6()
    tSignal152()
    tRealityE2E()
    tSnell151B()
    tSnell151BE2e()
    tGost151C()
    tGost151CE2e()
    tGost154B()
    tWs154A()
    tWs154D()
    // 等待分离的测试服务端线程收尾，避免少计
    sleep(Duration.millisecond * 300)
    let passTotal = Stats.pass.load()
    let failTotal = Stats.fail.load()
    println("pass=${passTotal} fail=${failTotal}")
    if (failTotal > 0) {
        println("RESULT: FAIL")
    } else {
        println("RESULT: PASS")
    }
}
