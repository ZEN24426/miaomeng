package mihomo.constant

import std.collection.ArrayList
import std.env
import std.fs

import mihomo.common.utils
import mihomo.constant.features

public let Name: String = "mihomo"

public var GeositeName: String = "GeoSite.dat"
public var GeoipName: String = "GeoIP.dat"
public var ASNName: String = "ASN.mmdb"
public var BundleMRSName: String = "BundleMRS.7z"

type ErrNotSafePathT = ErrNotSafePath

private func makeErrNotSafePath(path: String, safePaths: Array<String>): ErrNotSafePathT {
    return ErrNotSafePath(path, safePaths)
}

public class ErrNotSafePath <: Exception {
    public let Path: String
    public let SafePaths: Array<String>

    public init(path: String, safePaths: Array<String>) {
        super("path is not subpath of home directory or SAFE_PATHS: ${path} \n allowed paths: [${String.join(safePaths, delimiter: " ")}]")
        this.Path = path
        this.SafePaths = safePaths
    }
}

private func parseBoolOrDefault(s: String): Bool {
    if (s == "1" || s == "t" || s == "T" || s == "true" || s == "TRUE" || s == "True") {
        return true
    }
    return false
}

private func trimTrailingSlash(s: String): String {
    let a = s.toArray()
    var end = a.size
    while (end > 1 && a[end - 1] == 47) {
        end -= 1
    }
    if (end == a.size) {
        return s
    }
    return String.fromUtf8(a[0..end])
}

private func trimLeadingSlash(s: String): String {
    let a = s.toArray()
    var start: Int64 = 0
    while (start < a.size && a[start] == 47) {
        start += 1
    }
    if (start == 0) {
        return s
    }
    if (start >= a.size) {
        return ""
    }
    return String.fromUtf8(a[start..a.size])
}

private func pathJoin(base: String, elem: String): String {
    let b = trimTrailingSlash(base)
    let e = trimLeadingSlash(elem)
    if (b.size == 0) {
        return e
    }
    if (e.size == 0) {
        return b
    }
    return "${b}/${e}"
}

private func isAbsolutePath(p: String): Bool {
    let a = p.toArray()
    if (a.size == 0) {
        return false
    }
    return a[0] == 47
}

// 语义对齐 Go filepath.Clean（词法分析）：返回 (规范化段列表, 是否绝对路径)
private func lexClean(path: String): (Array<String>, Bool) {
    let abs = isAbsolutePath(path)
    let stack = ArrayList<String>()
    for (seg in path.split("/")) {
        if (seg.size == 0 || seg == ".") {
            continue
        }
        if (seg == "..") {
            if (stack.size > 0 && stack[stack.size - 1] != "..") {
                stack.remove((stack.size - 1)..stack.size)
            } else if (!abs) {
                stack.add("..")
            }
            // 绝对路径根之上的 ".." 直接丢弃（对齐 Go filepath.Clean("/..") == "/"）
            continue
        }
        stack.add(seg)
    }
    return (stack.toArray(), abs)
}

// 语义对齐 Go filepath.Rel：无法确定相对关系时返回 None
private func lexRel(base: String, target: String): Option<String> {
    let (bSegs, bAbs) = lexClean(base)
    let (tSegs, tAbs) = lexClean(target)
    if (bAbs != tAbs) {
        return None
    }
    let n = if (bSegs.size < tSegs.size) { bSegs.size } else { tSegs.size }
    var i: Int64 = 0
    while (i < n && bSegs[i] == tSegs[i]) {
        i += 1
    }
    let parts = ArrayList<String>()
    for (_ in i..bSegs.size) {
        parts.add("..")
    }
    for (j in i..tSegs.size) {
        parts.add(tSegs[j])
    }
    if (parts.size == 0) {
        return Some(".")
    }
    return Some(String.join(parts.toArray(), delimiter: "/"))
}

// 语义对齐 Go filepath.IsLocal：拒绝绝对路径与含 ".." 的相对路径
private func isLocalRelPath(rel: String): Bool {
    if (rel.size == 0 || isAbsolutePath(rel)) {
        return false
    }
    for (seg in rel.split("/")) {
        if (seg == "..") {
            return false
        }
    }
    return true
}

private func initPath(): PathHelper {
    var homeDir = ""
    try {
        homeDir = env.getHomeDirectory().toString()
    } catch (e: Exception) {
        homeDir = env.getWorkingDirectory().toString()
    }
    var allowUnsafePath = false
    match (env.getVariable("SKIP_SAFE_PATH_CHECK")) {
        case Some(v) =>
            allowUnsafePath = parseBoolOrDefault(v)
        case None =>
            ()
    }
    homeDir = pathJoin(pathJoin(homeDir, ".config"), Name)
    if (!fs.exists(homeDir)) {
        match (env.getVariable("XDG_CONFIG_HOME")) {
            case Some(configHome) =>
                homeDir = pathJoin(configHome, Name)
            case None =>
                ()
        }
    }
    let safePaths = ArrayList<String>()
    match (env.getVariable("SAFE_PATHS")) {
        case Some(v) =>
            let parts = v.split(":")
            for (p in parts) {
                let t = p.trimAscii()
                if (t.size > 0) {
                    safePaths.add(t)
                }
            }
        case None =>
            ()
    }
    return PathHelper(homeDir, "config.yaml", allowUnsafePath, safePaths.toArray())
}

public let Path: PathHelper = initPath()

public class PathHelper {
    private var homeDir: String
    private var configFile: String
    private let allowUnsafePath: Bool
    private let safePaths: Array<String>

    init(homeDir: String, configFile: String, allowUnsafePath: Bool, safePaths: Array<String>) {
        this.homeDir = homeDir
        this.configFile = configFile
        this.allowUnsafePath = allowUnsafePath
        this.safePaths = safePaths
    }

    public func SetHomeDir(root: String): Unit {
        homeDir = root
    }

    public func SetConfig(file: String): Unit {
        configFile = file
    }

    public func HomeDir(): String {
        return homeDir
    }

    public func Config(): String {
        return configFile
    }

    public func Resolve(path: String): String {
        if (!isAbsolutePath(path)) {
            return pathJoin(homeDir, path)
        }
        return path
    }

    public func IsSafePath(path: String): Bool {
        if (allowUnsafePath || features.CMFA) {
            return true
        }
        let resolved = Resolve(path)
        for (safePath in SafePaths()) {
            match (lexRel(safePath, resolved)) {
                case Some(rel) =>
                    if (isLocalRelPath(rel)) {
                        return true
                    }
                case None =>
                    ()
            }
        }
        return false
    }

    public func SafePaths(): Array<String> {
        let result = ArrayList<String>()
        result.add(homeDir)
        for (s in safePaths) {
            result.add(s)
        }
        return result.toArray()
    }

    public func ErrNotSafePath(path: String): ErrNotSafePathT {
        return makeErrNotSafePath(path, SafePaths())
    }

    public func GetPathByHash(prefix: String, name: String): String {
        let hash = utils.MakeHash(name.toArray())
        let filename = hash.toString()
        return pathJoin(pathJoin(homeDir, prefix), filename)
    }

    public func MMDB(): String {
        try {
            let files = fs.Directory.readFrom(homeDir)
            for (fi in files) {
                if (fi.isDirectory()) {
                    continue
                }
                let name = fi.name
                if (utils.EqualsFold(name, "Country.mmdb") || utils.EqualsFold(name, "geoip.db") || utils.EqualsFold(name, "geoip.metadb")) {
                    GeoipName = name
                    return pathJoin(homeDir, name)
                }
            }
            return pathJoin(homeDir, "geoip.metadb")
        } catch (e: Exception) {
            return ""
        }
    }

    public func ASN(): String {
        try {
            let files = fs.Directory.readFrom(homeDir)
            for (fi in files) {
                if (fi.isDirectory()) {
                    continue
                }
                let name = fi.name
                if (utils.EqualsFold(name, "ASN.mmdb")) {
                    ASNName = name
                    return pathJoin(homeDir, name)
                }
            }
            return pathJoin(homeDir, ASNName)
        } catch (e: Exception) {
            return ""
        }
    }

    public func BundleMRS(): String {
        try {
            let files = fs.Directory.readFrom(homeDir)
            for (fi in files) {
                if (fi.isDirectory()) {
                    continue
                }
                let name = fi.name
                if (utils.EqualsFold(name, "BundleMRS.7z")) {
                    BundleMRSName = name
                    return pathJoin(homeDir, name)
                }
            }
            return pathJoin(homeDir, BundleMRSName)
        } catch (e: Exception) {
            return ""
        }
    }

    public func OldCache(): String {
        return pathJoin(homeDir, ".cache")
    }

    public func Cache(): String {
        return pathJoin(homeDir, "cache.db")
    }

    public func GeoIP(): String {
        try {
            let files = fs.Directory.readFrom(homeDir)
            for (fi in files) {
                if (fi.isDirectory()) {
                    continue
                }
                let name = fi.name
                if (utils.EqualsFold(name, "GeoIP.dat")) {
                    GeoipName = name
                    return pathJoin(homeDir, name)
                }
            }
            return pathJoin(homeDir, "GeoIP.dat")
        } catch (e: Exception) {
            return ""
        }
    }

    public func GeoSite(): String {
        try {
            let files = fs.Directory.readFrom(homeDir)
            for (fi in files) {
                if (fi.isDirectory()) {
                    continue
                }
                let name = fi.name
                if (utils.EqualsFold(name, "GeoSite.dat")) {
                    GeositeName = name
                    return pathJoin(homeDir, name)
                }
            }
            return pathJoin(homeDir, "GeoSite.dat")
        } catch (e: Exception) {
            return ""
        }
    }

    public func GetAssetLocation(file: String): String {
        return pathJoin(homeDir, file)
    }

    public func GetExecutableFullPath(): String {
        return "mihomo"
    }
}
