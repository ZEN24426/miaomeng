package mihomo.component.quic

// 简化拥塞控制（Hysteria2 Brutal/BBR 的仓颉子集）：
// - Brutal：按配置下行带宽设置初始窗口（rate * 50ms），不做显式 pacing；
// - 自适应：慢启动 + 拥塞避免 + 丢包减半（类 BBR/CUBIC 的窗口行为）。
// 真正的 BBR 带宽/RTT 模型与 pacing 后续可替换本类实现。

public class Congestion {
    public var cwnd: Int64 = 10 * 1200
    public var ssthresh: Int64 = 64 * 1024
    public var minRttMs: Int64 = 100
    public var srttMs: Int64 = 100
    public var lossEvents: Int64 = 0
    public var maxCwnd: Int64 = 16 * 1024 * 1024
    public var brutal: Bool = false
    public var pacingRateBps: Int64 = 0

    public init() {
    }

    public func ConfigureBrutal(rateBps: Int64): Unit {
        if (rateBps <= 0) {
            return
        }
        brutal = true
        // 窗口 = 1.5 * 带宽 * 50ms，允许在 50ms RTT 下跑满配置带宽。
        cwnd = rateBps / 1000 * 75
        if (cwnd < 10 * 1200) {
            cwnd = 10 * 1200
        }
        if (cwnd > maxCwnd) {
            cwnd = maxCwnd
        }
        ssthresh = cwnd
        pacingRateBps = rateBps
    }

    public func DisableBrutal(): Unit {
        brutal = false
        pacingRateBps = 0
        ssthresh = cwnd
    }

    public func OnAck(ackedBytes: Int64, rttSampleMs: Int64): Unit {
        if (rttSampleMs > 0 && rttSampleMs < 60000) {
            if (srttMs <= 0) {
                srttMs = rttSampleMs
            } else {
                srttMs = (srttMs * 7 + rttSampleMs) / 8
            }
            if (rttSampleMs < minRttMs) {
                minRttMs = rttSampleMs
            }
        }
        if (brutal) {
            // Brutal 由应用给定速率，窗口只随 RTT 微调。
            let target = pacingRateBps / 1000 * (minRttMs + 20) * 3 / 2
            if (target > 10 * 1200 && target < maxCwnd) {
                cwnd = target
            }
            return
        }
        if (cwnd < ssthresh) {
            cwnd += ackedBytes
        } else {
            cwnd += 1200 * ackedBytes / cwnd
        }
        if (cwnd > maxCwnd) {
            cwnd = maxCwnd
        }
    }

    public func OnLoss(): Unit {
        lossEvents += 1
        if (!brutal) {
            ssthresh = cwnd * 7 / 10
            if (ssthresh < 2 * 1200) {
                ssthresh = 2 * 1200
            }
            cwnd = ssthresh
        } else {
            // Brutal 不因丢包收缩窗口（Hysteria2 语义），仅记录。
        }
    }

    public func CanSend(inflight: Int64, size: Int64): Bool {
        return inflight + size <= cwnd
    }
}