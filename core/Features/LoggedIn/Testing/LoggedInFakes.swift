import FeatureLoggedInInterface
import PresentationCommonTesting
import RIBs

@MainActor
public final class FakeLoggedInListener: LoggedInListener {
    public private(set) var signOutCount = 0
    public private(set) var signOutEverywhereCount = 0
    /// 만료를 알릴 때 함께 온 되살릴 줄. 없으면 nil.
    public private(set) var expiredPending: [PendingInput?] = []
    /// 만료 알림의 치던 줄 글자만. 되살릴 줄이 없으면 "".
    public var expiredInputs: [String] { expiredPending.map { $0?.text ?? "" } }

    public init() {}

    public func didSignOut() { signOutCount += 1 }

    public func didSignOutEverywhere() { signOutEverywhereCount += 1 }

    public func didExpire(pendingInput: PendingInput?) { expiredPending.append(pendingInput) }
}

private final class EmptyView: ViewControllable {}

/// 빈 화면을 주는 `LoggedInBuildable`. 부모 테스트가 로그인한 화면 대신 붙인다.
@MainActor
public final class LoggedInBuildableSpy: LoggedInBuildable {
    /// 화면을 만들 때 받은 되살릴 줄, 차례대로.
    public private(set) var pendingInputs: [PendingInput?] = []
    /// 마지막으로 만든 화면의 부모. 자식이 올리는 일은 이것으로 부른다.
    public private(set) weak var listener: (any LoggedInListener)?

    public init() {}

    public func build(listener: any LoggedInListener, pendingInput: PendingInput?) -> any ViewableRouting {
        self.listener = listener
        pendingInputs.append(pendingInput)
        return StubRouter(interactor: Interactor(), viewController: EmptyView())
    }
}
