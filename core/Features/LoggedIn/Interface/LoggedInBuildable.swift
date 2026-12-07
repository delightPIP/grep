import AccountDomain
import ConnectionDomain
import GrepCore
import RIBs

@MainActor
public protocol LoggedInDependency: Dependency {
    var authService: any AuthService { get }
    var accountRepository: any AccountRepository { get }
    var connectionRepository: any ConnectionRepository { get }
    /// 두 Repository의 요청이 서버에 닿았는지. 터미널의 `연결 끊김` 표시에 넣는다(COM-010 규칙 3).
    var reachability: any ReachabilitySource { get }
}

/// 만료 때 입력줄에 치던 줄과, 그 줄을 친 계정(접근 토큰의 `sub`).
/// 같은 계정으로 다시 로그인했을 때만 되살린다(ACC-001 규칙 7, COM-009 규칙 3·4).
public struct PendingInput: Equatable, Sendable {
    public let text: String
    public let subject: String

    public init(text: String, subject: String) {
        self.text = text
        self.subject = subject
    }
}

/// 자식 → 부모. 라우팅은 부모가 정한다.
@MainActor
public protocol LoggedInListener: AnyObject {
    /// 사용자가 `로그아웃`을 쳐서 이 기기의 세션을 끝냈다.
    func didSignOut()
    /// 사용자가 `로그아웃 모든기기`로 모든 세션을 끝냈다(ACC-002 규칙 4).
    func didSignOutEverywhere()
    /// 로그인이 만료됐다. 되살릴 줄이 없거나 계정을 알 수 없으면 nil.
    func didExpire(pendingInput: PendingInput?)
}

public extension LoggedInListener {
    func didSignOutEverywhere() {
        didSignOut()
    }
}

@MainActor
public protocol LoggedInBuildable: Buildable {
    /// `pendingInput`은 만료 전에 치던 줄이다. 로그인한 계정이 같을 때만 입력줄에 되살린다.
    func build(listener: any LoggedInListener, pendingInput: PendingInput?) -> any ViewableRouting
}
