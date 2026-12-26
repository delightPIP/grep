import CommonDomain
import ConnectionDomain
import RIBs
@_exported import TerminalDomain

@MainActor
public protocol TerminalDependency: Dependency {
    var terminalUseCases: TerminalUseCases { get }
}

/// 터미널 → 부모(컨테이너). 세션을 끝내는 일은 부모가 한다.
@MainActor
public protocol TerminalListener: AnyObject {
    /// 사용자가 `로그아웃`을 쳤다.
    func didRequestSignOut()
    /// 사용자가 `로그아웃 모든기기` 확인을 끝냈다(ACC-002 규칙 4).
    func didRequestSignOutEverywhere()
    /// 서버가 세션 만료로 답했거나 접근 토큰을 받지 못했다. `input`은 그때 입력줄에 있던 줄이다(ACC-001 규칙 7).
    func didExpire(input: String)
    /// 자료가 바뀌었다(저장·버리기·되살리기·묶음 넣기). 보관함이 다시 받을지는 부모가 정한다.
    func didChangeItems()
    /// AI 도구 연결이 바뀌었다(`연결 끊기`).
    func didChangeConnections()
    /// 고르기 서버 확인이 실패했다(U16-A-11). 보관함 아래 실패 줄에 다시 시도할 명령을 넘긴다.
    func didFailPick(command: String)
    /// 고르기가 성공했거나 선택이 바뀌었다. 보관함의 고르기 실패 줄을 지운다.
    func didSucceedPick()
}

public extension TerminalListener {
    func didRequestSignOutEverywhere() {
        didRequestSignOut()
    }

    func didChangeItems() {}

    func didChangeConnections() {}

    func didFailPick(command: String) {}

    func didSucceedPick() {}
}

/// 부모(컨테이너) → 터미널. 계정에 딸린 값은 컨테이너가 받아 넘긴다.
@MainActor
public protocol TerminalHandle: AnyObject {
    /// 지금 입력줄에 있는 줄.
    var input: String { get }
    /// 만료 전에 치던 줄을 입력줄에 되살린다. 사용자가 그새 친 글이 있으면 덮어쓰지 않는다.
    func restoreInput(_ text: String)
    /// 상태줄 `자료 N`(서버 `GET /me`의 itemCount).
    func showItemCount(_ itemCount: Int)
    /// 컨테이너의 요청이 서버에 닿았는지. 터미널 자신의 요청과 같이 `연결 끊김` 표시에 쓴다(COM-010).
    func observeReachability(_ isReachable: Bool)
    /// 그렙을 열 때 받은, 모르는 사이 끊긴 AI 도구 연결(ACC-002 규칙 11). 한 번만 넘긴다.
    func showConnectionNotices(_ notices: [ConnectionNotice])
    /// 확인까지 끝낸 `로그아웃 모든기기`가 실패했다. `✗ 로그아웃 안 됨: <이유>`와 다시 칠 명령을 찍는다(ACC-002 규칙 4).
    func showSignOutEverywhereFailed(_ reason: CommandFailure)
}

/// 붙일 Router와, 붙인 뒤 값을 넘길 손잡이.
@MainActor
public struct TerminalBuild {
    public let router: any ViewableRouting
    public let handle: any TerminalHandle

    public init(router: any ViewableRouting, handle: any TerminalHandle) {
        self.router = router
        self.handle = handle
    }
}

@MainActor
public protocol TerminalBuildable: Buildable {
    func build(listener: any TerminalListener) -> TerminalBuild
}
