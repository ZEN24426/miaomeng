package verify

// 173A 面：重构 Step2-④ 给 ToLower/ToUpper 加「零分配早返回」后的**等价性对拍**。
// 口径：早返回是纯优化，两条路径都必须产出同一结果，所以本面只声称「语义没变」，
// 不声称「早返回真的走了」——后者认性能腿（G6/G4）与微基准，不认语义断言（坑 482 空洞判据）。
// 反向对照（见 gate/nc173.sh，三条都必须变红）：
//   NC-A 扫描区间挪成 91..122 ⇒ 含大写串走早返回原样吐出；
//   NC-B 早返回改吐空串       ⇒ 纯小写/纯数字腿全红；
//   NC-C 上界 <= 改成 <       ⇒ 恰为 'Z'/'z' 的输入漏降（off-by-one 守卫 173A.boundary-*）。
import mihomo.common.utils.ToLower
import mihomo.common.utils.ToUpper
import mihomo.common.utils.EqualsFold

public func tLower173() {
    // ---- A 段：ToLower ----
    check("173A.empty", ToLower(""), "")
    check("173A.pure-lower", ToLower("example.com"), "example.com")
    check("173A.all-upper", ToLower("EXAMPLE.COM"), "example.com")
    check("173A.mixed", ToLower("Example.Com"), "example.com")
    check("173A.digits-only", ToLower("123.45.67.89"), "123.45.67.89")
    check("173A.punct-only", ToLower("-_*[].:"), "-_*[].:")
    check("173A.multibyte-with-upper", ToLower("中文DOMAIN.测试"), "中文domain.测试")
    check("173A.multibyte-only", ToLower("日本語です"), "日本語です")
    // 这两条守的是早返回扫描的**长度口径**：若 `s.size` 是 rune 数而 `s[i]` 取的是字节，
    // 那么多字节字符后面的大写就落在扫描窗口之外 ⇒ 原串被直接吐出（静默漏降）。
    // 上面两条多字节用例的大写都紧跟在串首，恰好落在窗口内，抓不到这种偏差（坑 489）。
    check("173A.upper-after-2byte", ToLower("aébC"), "aébc")
    check("173A.upper-far-after-3byte", ToLower("ééééC"), "ééééc")
    // 边界字母：区间写窄一格（< 而非 <=）就会漏掉这一条
    check("173A.boundary-A", ToLower("A"), "a")
    check("173A.boundary-Z", ToLower("Z"), "z")
    check("173A.boundary-before-A", ToLower("@ZZ@"), "@zz@")
    check("173A.boundary-after-Z", ToLower("[[A"), "[[a")
    // '`'(96) 紧邻下界：区间写成 64..90 也不会改变结果，所以这条只守「不误伤标点」。
    check("173A.backtick-untouched", ToLower("`a`"), "`a`")
    check("173A.idempotent", ToLower(ToLower("Example.COM")), "example.com")

    // ---- B 段：ToUpper ----
    check("173B.empty", ToUpper(""), "")
    check("173B.all-lower", ToUpper("example.com"), "EXAMPLE.COM")
    check("173B.mixed", ToUpper("Example.Com"), "EXAMPLE.COM")
    check("173B.multibyte-with-lower", ToUpper("中文domain.测试"), "中文DOMAIN.测试")
    check("173B.lower-far-after-3byte", ToUpper("ééÉb"), "ééÉB")
    check("173B.boundary-a", ToUpper("a"), "A")
    check("173B.boundary-z", ToUpper("z"), "Z")
    check("173B.brace-untouched", ToUpper("{{Z"), "{{Z")

    // ---- C 段：EqualsFold（两次 ToLower 的组合腿）----
    check("173C.fold-diffcase", EqualsFold("Example.COM", "example.com"), true)
    check("173C.fold-diffcontent", EqualsFold("a.example", "b.example"), false)
    check("173C.fold-length-differ", EqualsFold("example", "exampl"), false)
    check("173C.fold-empty-vs-a", EqualsFold("", "A"), false)
    check("173C.fold-multibyte", EqualsFold("中文A", "中文a"), true)
    check("173C.fold-self", EqualsFold("MiXeD.Case", "MiXeD.Case"), true)
}
