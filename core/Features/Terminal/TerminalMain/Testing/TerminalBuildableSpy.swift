import CommonDomain
import ConnectionDomain
import FeatureTerminalInterface
import PresentationCommonTesting
import RIBs

/// 부모가 터미널에 넘긴 값을 모은다.
@MainActor
public final class TerminalHandleSpy: TerminalHandle {
    /// 부모가 읽어 갈 입력줄 글.
    public var input = ""
    public private(set) var restoredInputs: [String] = []
    public private(set) var itemCounts: [Int] = []
    public private(set) var reachability: [Bool] = []
    public private(set) var notices: [[ConnectionNotice]] = []
    public private(set) var signOutEverywhereFailures: [CommandFailure] = []

    public init() {}

    public func restoreInput(_ text: String) { restoredInputs.append(text) }
    public func showItemCount(_ itemCount: Int) { itemCounts.append(itemCount) }
    public func observeReachability(_ isReachable: Bool) { reachability.append(isReachable) }
    public func showConnectionNotices(_ notices: [ConnectionNotice]) { self.notices.append(notices) }
    public func showSignOutEverywhereFailed(_ reason: CommandFailure) { signOutEverywhereFailures.append(reason) }
}

/// 빈 화면과 `TerminalHandleSpy`를 주는 `TerminalBuildable`. 부모 화면 테스트가 터미널 화면 대신 붙인다.
@MainActor
public final class TerminalBuildableSpy: TerminalBuildable {
    public let handle = TerminalHandleSpy()
    /// 만든 화면의 부모. 자식이 올리는 일은 이것으로 부른다.
    public private(set) weak var listener: (any TerminalListener)?

    public init() {}

    public func build(listener: any TerminalListener) -> TerminalBuild {
        self.listener = listener
        return TerminalBuild(
            router: StubRouter(interactor: Interactor(), viewController: FakeTerminalView()), handle: handle
        )
    }
}
