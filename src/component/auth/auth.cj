package mihomo.component.auth

// 对齐 mihomo component/auth/auth.go。
// 差异：Go 的 nilable 接口（Authenticator/AuthStore 可为 nil）在 Cangjie
// 侧由调用方以 Option<T> 表达（NewAuthenticator 空用户列表返回 None，
// AuthStore 的 Authenticator() 返回 Option<Authenticator>）。

import std.collection.{ArrayList, HashMap}

public interface Authenticator {
    func Verify(user: String, pass: String): Bool
    func Users(): Array<String>
}

// AuthenticatorT：接口方法名 Authenticator() 与同名类型在接口体内解析冲突
// （方法名遮蔽类型名），别名供接口签名引用（惯例同 constant.NatTableT）。
type AuthenticatorT = Authenticator

public interface AuthStore {
    func Authenticator(): Option<AuthenticatorT>
    func SetAuthenticator(authenticator: Option<AuthenticatorT>): Unit
}

public class AuthUser {
    public let User: String
    public let Pass: String

    public init(user!: String = "", pass!: String = "") {
        this.User = user
        this.Pass = pass
    }
}

class InMemoryAuthenticator <: Authenticator {
    private let storage: HashMap<String, String>
    private let usernames: Array<String>

    init(users: Array<AuthUser>) {
        this.storage = HashMap<String, String>()
        let names = ArrayList<String>()
        for (user in users) {
            this.storage.add(user.User, user.Pass)
            names.add(user.User)
        }
        this.usernames = names.toArray()
    }

    public func Verify(user: String, pass: String): Bool {
        match (this.storage.get(user)) {
            case Some(realPass) =>
                return realPass == pass
            case None =>
                return false
        }
    }

    public func Users(): Array<String> {
        return this.usernames
    }
}

// NewAuthenticator：users 为空时返回 None（对齐 Go 返回 nil）。
public func NewAuthenticator(users: Array<AuthUser>): Option<Authenticator> {
    if (users.size == 0) {
        return None
    }
    return Some(InMemoryAuthenticator(users))
}

class AlwaysValidImpl <: Authenticator {
    public func Verify(user: String, pass: String): Bool {
        return true
    }

    public func Users(): Array<String> {
        return Array<String>(0, repeat: "")
    }
}

public let AlwaysValid: Authenticator = AlwaysValidImpl()
