package mihomo.rules.provider

// 对齐 mihomo rules/provider/{provider.go,mrs_reader.go,mrs_converter.go}。
// 差异：
// 1. zstd 未移植（std 无压缩库）：.mrs 的解压（RulesMrsParse）与压缩写出
//    （ConvertToMrs 的二进制分支）fail-fast 抛 UnsupportedException；
//    无压缩路径完整实现——DumpMrs 文本导出、FromMrs/WriteMrs（本体不涉及压缩）。
// 2. runtime.SetFinalizer 无对应：RuleSetProvider 显式 Close() 关闭 Fetcher。
// 3. MarshalJSON（RESTFUL API）暂不实现（api 层未移植）。

import std.collection.{ArrayList, HashMap}
import std.sync.AtomicReference
import std.time.DateTime

import mihomo.common.io
import mihomo.common.json
import mihomo.common.yaml
import mihomo.component.resource.Fetcher
import mihomo.constant
import mihomo.constant.provider as P
import mihomo.rules.common

// SetTunnel 注入全局 Tunnel（config 层启动时调用一次）。
private var tunnelRef: Option<P.Tunnel> = None

public func SetTunnel(t: P.Tunnel): Unit {
    tunnelRef = Some(t)
}

public func GetTunnel(): Option<P.Tunnel> {
    return tunnelRef
}

public let ErrNoPayloadMsg: String = "file must have a `payload` field"
public let ErrInvalidFormatMsg: String = "invalid format"

// MrsMagicBytes MRSv1 魔数。
public let MrsMagicBytes: Array<Byte> = [b'M', b'R', b'S', 0x01]

// === RuleSetProvider ===

// StrategyNode：策略的不可变快照。之所以多包一层，是因为 Cangjie 的原子引用类型
// 约束是 `T <: Object`，接口值不能直接作实参——实测 AtomicReference<RuleStrategy>、
// AtomicOptionReference<RuleStrategy>、AtomicReference<Any> 三种写法都被编译器拒掉
// （`'Interface-...' is not a subtype of 'Class-Object'`）。
class StrategyNode {
    let v: RuleStrategy

    init(v: RuleStrategy) {
        this.v = v
    }
}

// StrategyHolder：onUpdate 回调中可变策略的持有者（绕开闭包捕获 this 字段限制）。
// 重构 Step2-③（任务 #81）：原先是裸 `var v: RuleStrategy`——写侧在 fetcher 线程
// （init 的 payload 分支与 onUpdate 回调），读侧在数据面（Count/Match/Strategy），
// 跨线程却零同步：既可能读到半构造的策略对象，也可能被合法地把旧值缓存在寄存器里
// 永远看不到刷新。改成「不可变节点 + 原子指针」后，单次读必得到一个构造完整的节点，
// 且换指针本身是原子的（AtomicReference.load/store，实测 load 返回 T 而非 Option）。
class StrategyHolder {
    private let ref: AtomicReference<StrategyNode>

    init(v: RuleStrategy) {
        this.ref = AtomicReference<StrategyNode>(StrategyNode(v))
    }

    func get(): RuleStrategy {
        return ref.load().v
    }

    func set(v: RuleStrategy): Unit {
        ref.store(StrategyNode(v))
    }
}

// SelfHolder：onUpdate 闭包中延迟引用 provider 自身（init 内闭包不可捕获未完成构造的 this）。
class SelfHolder {
    var v: Option<RuleSetProvider> = None
}

public class RuleSetProvider <: P.RuleProvider {
    private let behaviorV: P.RuleBehavior
    private let formatV: P.RuleFormat
    private let holder: StrategyHolder
    private let fetcherV: Fetcher<RuleStrategy>

    public init(name: String, behavior: P.RuleBehavior, format: P.RuleFormat, interval: Duration,
        vehicle: P.Vehicle, payload: Array<String>, parse: common.ParseRuleFunc) {
        this.behaviorV = behavior
        this.formatV = format
        let holderLocal = StrategyHolder(NewStrategy(behavior, parse))
        if (payload.size > 0) { // using as fallback rules
            holderLocal.set(RulesParseInline(payload, holderLocal.get()))
        }
        this.holder = holderLocal
        let selfHolder = SelfHolder()
        this.fetcherV = Fetcher<RuleStrategy>(name, interval, vehicle, None,
            { buf: Array<Byte> =>
                RulesParse(buf, NewStrategy(behavior, parse), format)
            },
            { strategy: RuleStrategy =>
                holderLocal.set(strategy)
                if (let Some(t) <- GetTunnel()) {
                    if (let Some(p) <- selfHolder.v) {
                        t.RuleUpdateCallback().Emit(p)
                    }
                }
            })
        // 全部字段已初始化，此刻起 this 可被引用
        selfHolder.v = Some(this)
    }

    public func Name(): String {
        return fetcherV.Name()
    }

    public func VehicleType(): P.VehicleType {
        return fetcherV.VehicleType()
    }

    public func Type(): P.ProviderType {
        return P.ProviderType.Rule
    }

    public func Behavior(): P.RuleBehavior {
        return behaviorV
    }

    public func Count(): Int64 {
        return holder.get().Count()
    }

    public func Match(metadata: constant.Metadata, helper: constant.RuleMatchHelper): Bool {
        return holder.get().Match(metadata, helper)
    }

    public func Strategy(): Any {
        return holder.get()
    }

    public func Format(): P.RuleFormat {
        return formatV
    }

    public func Initial(): Unit {
        fetcherV.Initial()
    }

    public func Update(): Unit {
        fetcherV.Update()
    }

    // MarshalJSON：RESTFUL API providerForApi（批 31 补齐）。
    public func MarshalJSON(): Array<Byte> {
        let m = HashMap<String, Any>()
        m.add("behavior", behaviorV.toString())
        m.add("format", formatV.toString())
        m.add("name", Name())
        m.add("ruleCount", Count())
        m.add("type", Type().toString())
        m.add("vehicleType", VehicleType().toString())
        m.add("updatedAt", fetcherV.UpdatedAt().toUnixTimeStamp().toMilliseconds())
        return json.Marshal(m).toArray()
    }

    public func Close(): Unit {
        fetcherV.Close()
    }
}

// === InlineProvider ===

public class InlineProvider <: P.RuleProvider {
    private let nameV: String
    private let behaviorV: P.RuleBehavior
    private let strategyV: RuleStrategy
    private let payloadV: Array<String>
    private var updateAtV: DateTime

    public init(name: String, behavior: P.RuleBehavior, payload: Array<String>, parse: common.ParseRuleFunc) {
        this.nameV = name
        this.behaviorV = behavior
        this.payloadV = payload
        this.updateAtV = DateTime.now()
        var s: RuleStrategy = NewStrategy(behavior, parse)
        s = RulesParseInline(payload, s)
        this.strategyV = s
    }

    public func Name(): String {
        return nameV
    }

    public func VehicleType(): P.VehicleType {
        return P.VehicleType.Inline
    }

    public func Type(): P.ProviderType {
        return P.ProviderType.Rule
    }

    public func Behavior(): P.RuleBehavior {
        return behaviorV
    }

    public func Count(): Int64 {
        return strategyV.Count()
    }

    public func Match(metadata: constant.Metadata, helper: constant.RuleMatchHelper): Bool {
        return strategyV.Match(metadata, helper)
    }

    public func Strategy(): Any {
        return strategyV
    }

    public func Initial(): Unit {
    }

    public func Update(): Unit {
        // make api update happy
        updateAtV = DateTime.now()
    }

    public func Payload(): Array<String> {
        return payloadV
    }

    public func UpdatedAt(): DateTime {
        return updateAtV
    }

    // MarshalJSON：RESTFUL API providerForApi（批 31 补齐；payload 含内联规则）。
    public func MarshalJSON(): Array<Byte> {
        let m = HashMap<String, Any>()
        m.add("behavior", behaviorV.toString())
        m.add("name", nameV)
        m.add("ruleCount", Count())
        m.add("type", Type().toString())
        m.add("vehicleType", VehicleType().toString())
        m.add("updatedAt", updateAtV.toUnixTimeStamp().toMilliseconds())
        m.add("payload", payloadV)
        return json.Marshal(m).toArray()
    }
}

// === 解析 ===

// RulesParse 对齐 Go rulesParse：Text/Yaml 逐行 Insert；Mrs 走 zstd fail-fast。
public func RulesParse(buf: Array<Byte>, strategy: RuleStrategy, format: P.RuleFormat): RuleStrategy {
    strategy.Reset()
    if (format == P.RuleFormat.MrsRule) {
        return RulesMrsParse(buf, strategy)
    }

    let text = String.fromUtf8(buf)
    var headBuf = StringBuilder() // YamlRule 的 payload 头累积
    var headStr = "" // 已确认的头（含换行）
    var s: Int64 = 0
    let lines = text.split("\n")
    while (s < lines.size) {
        let line = lines[s]
        s += 1
        var str = ""
        match (format) {
            case P.RuleFormat.TextRule =>
                str = line.trimAscii()
                if (str.size == 0) {
                    continue
                }
                if (str[0] == b'#') { // comment
                    continue
                }
                if (str.startsWith("//")) { // comment in Premium core
                    continue
                }
            case P.RuleFormat.YamlRule =>
                let trimLine = line.trimAscii()
                if (trimLine.size == 0) {
                    continue
                }
                if (trimLine[0] == b'#') { // comment
                    continue
                }
                if (headStr == "") {
                    // 寻找 payload 头
                    headBuf.append(line)
                    headBuf.append("\n")
                    let test = headBuf.toString() + "  - ''" // a test line
                    if (hasYamlPayloadHead(test)) {
                        headStr = headBuf.toString()
                    } else {
                        headBuf = StringBuilder()
                    }
                    continue
                }

                // 解析 payload 体
                str = extractYamlRule(headStr + line + "\n")
            case _ =>
                throw IllegalArgumentException(ErrInvalidFormatMsg)
        }

        if (str == "") {
            continue
        }

        strategy.Insert(str)
    }

    strategy.FinishInsert()
    return strategy
}

// RulesParseInline 对齐 Go rulesParseInline。
public func RulesParseInline(rs: Array<String>, strategy: RuleStrategy): RuleStrategy {
    strategy.Reset()
    for (r in rs) {
        if (r != "") {
            strategy.Insert(r)
        }
    }
    strategy.FinishInsert()
    return strategy
}

// RulesMrsParse 对齐 Go rulesMrsParse；zstd 未移植 fail-fast。
public func RulesMrsParse(buf: Array<Byte>, strategy: RuleStrategy): RuleStrategy {
    if (strategy is MrsRuleStrategy) {
        throw UnsupportedException("mrs rule-set is zstd-compressed: std 无 zstd 解压库（压缩组件未移植）")
    }
    throw IllegalArgumentException(ErrInvalidFormatMsg)
}

// ConvertToMrs 对齐 Go ConvertToMrs：
//   - format == MrsRule：DumpMrs 导出 TextRule 文本行（无压缩，完整支持）；
//   - 其余 format：需 zstd 编码器，fail-fast。
public func ConvertToMrs(buf: Array<Byte>, behavior: P.RuleBehavior, format: P.RuleFormat, w: io.Writer): Unit {
    var strategy: RuleStrategy = NewStrategy(behavior, throwParse)
    strategy = RulesParse(buf, strategy, format)
    if (strategy.Count() == 0) {
        throw IllegalArgumentException("empty rule")
    }
    if (strategy is MrsRuleStrategy) {
        let s = (strategy as MrsRuleStrategy).getOrThrow()
        if (format == P.RuleFormat.MrsRule) { // export to TextRule
            s.DumpMrs({ key =>
                let bytes = (key + "\n").toArray()
                let (_, err) = w.Write(bytes, 0, bytes.size)
                if (err.isSome()) {
                    return false
                }
                return true
            })
            return
        }
        throw UnsupportedException("zstd compression not supported yet: std 无压缩库（压缩组件未移植）")
    }
    throw IllegalArgumentException(ErrInvalidFormatMsg)
}

// throwParse：ConvertToMrs 不解析 classical 规则（其非 MrsRuleStrategy，不会触达解析）。
func throwParse(tp: String, payload: String, target: String, params: Array<String>,
    subRules: HashMap<String, Array<constant.Rule>>): constant.Rule {
    throw IllegalArgumentException("parse function not provided")
}

// hasYamlPayloadHead：测试文本可解析且含非空 rules/payload 列表。
func hasYamlPayloadHead(test: String): Bool {
    try {
        let v = yaml.Unmarshal(test)
        if (v is HashMap<String, Any>) {
            let m = (v as HashMap<String, Any>).getOrThrow()
            if (nonEmptyList(m.get("rules")) || nonEmptyList(m.get("payload"))) {
                return true
            }
        }
        return false
    } catch (e: Exception) {
        return false
    }
}

func nonEmptyList(v: Option<Any>): Bool {
    if (let Some(x) <- v) {
        if (x is ArrayList<Any>) {
            return (x as ArrayList<Any>).getOrThrow().size > 0
        }
    }
    return false
}

// extractYamlRule：提取 rules[0]/payload[0]（payload 优先），无则返回 ""。
func extractYamlRule(text: String): String {
    try {
        let v = yaml.Unmarshal(text)
        if (!(v is HashMap<String, Any>)) {
            return ""
        }
        let m = (v as HashMap<String, Any>).getOrThrow()
        var str = ""
        if (let Some(rules) <- m.get("rules")) {
            if (rules is ArrayList<Any>) {
                let a = (rules as ArrayList<Any>).getOrThrow()
                if (a.size > 0) {
                    let e0 = (a.get(0)).getOrThrow()
                    if (e0 is String) {
                        str = (e0 as String).getOrThrow()
                    }
                }
            }
        }
        if (let Some(payload) <- m.get("payload")) {
            if (payload is ArrayList<Any>) {
                let a = (payload as ArrayList<Any>).getOrThrow()
                if (a.size > 0) {
                    let e0 = (a.get(0)).getOrThrow()
                    if (e0 is String) {
                        str = (e0 as String).getOrThrow()
                    }
                }
            }
        }
        return str
    } catch (e: Exception) {
        return ""
    }
}
