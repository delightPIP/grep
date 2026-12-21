import GrepCore
import RIBs

/// 뷰 → 코어. 연결 끊기·로그아웃·휴지통은 터미널에 있던 명령을 그대로 쓴다.
public enum SettingsViewAction: Equatable, Sendable {
    /// 설정 탭을 열었다. 계정과 AI 도구 연결을 받는다.
    case open
    /// 설정 › 휴지통에서 자료를 되살렸다. 자료 건수가 바뀌었으니 다시 받는다(U12-B-06).
    case itemsRestored
}

/// 탭에 그릴 값. 처음 열기 전이면 [settings]가 nil이다.
public struct SettingsViewState: Equatable, Sendable {
    public var settings: SettingsState?

    public init(settings: SettingsState? = nil) {
        self.settings = settings
    }
}

/// 코어 ↔ 뷰 계약(라이브러리 ADR-0048). 뷰 → 코어는 `onAction`, 코어 → 뷰는 `render`. 플랫폼이 구현한다.
public typealias SettingsViewContract = StateViewContract<SettingsViewState, SettingsViewAction>

@MainActor
public protocol SettingsViewFactory: AnyObject {
    func makeSettingsView() -> any SettingsViewContract
}

/// 설정 화면을 아직 그리지 않는 플랫폼이 쓰는 빈 뷰. 받은 상태를 버린다.
@MainActor
public final class HeadlessSettingsView: StateViewContract {
    public var onAction: (@MainActor (SettingsViewAction) -> Void)?

    public init() {}

    public func render(_ state: SettingsViewState) {}
}
