import FeatureLoggedOutInterface
import GrepCoreTesting
import RIBs

@MainActor
public final class FakeLoggedOutView: StateViewContract {
    public var onAction: (@MainActor (LoggedOutViewAction) -> Void)?
    /// 그려진 상태를 순서대로 모은다.
    public private(set) var states: [LoggedOutViewState] = []
    public var state: LoggedOutViewState? { states.last }
    private var renderWaiters: [CheckedContinuation<Void, Never>] = []

    public init() {}

    public func render(_ state: LoggedOutViewState) {
        states.append(state)
        let waiters = renderWaiters
        renderWaiters = []
        waiters.forEach { $0.resume() }
    }

    /// 그린 횟수가 `count`에 이를 때까지 기다린다.
    /// 가짜 응답으로 깨운 Task는 Linux에서 다른 스레드를 거쳐 메인 액터로 돌아와,
    /// 양보 횟수로는 반영 시점을 보장하지 못한다.
    public func waitForRenders(_ count: Int) async {
        while states.count < count {
            await withCheckedContinuation { renderWaiters.append($0) }
        }
    }
}

@MainActor
public final class FakeLoggedOutViewFactory: LoggedOutViewFactory {
    public private(set) var views: [FakeLoggedOutView] = []

    public init() {}

    public func makeLoggedOutView() -> any LoggedOutViewContract {
        let view = FakeLoggedOutView()
        views.append(view)
        return view
    }
}

@MainActor
public final class FakeLoggedOutListener: LoggedOutListener {
    public private(set) var signInCount = 0

    public init() {}

    public func didSignIn() { signInCount += 1 }
}
