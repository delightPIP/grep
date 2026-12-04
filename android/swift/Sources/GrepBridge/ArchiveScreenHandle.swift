import FeatureArchiveAndroid
import FeatureArchiveInterface

/// Kotlin 어댑터가 구현한다(`:feature:loggedin:adapter`).
public protocol ArchiveViewBridge {
    /// `ArchiveStateEncoder`가 만든 UTF-8 JSON을 받는다. 처음 열기 전이면 `null`.
    func render(stateJson: String)
}

/// Kotlin 보관함 탭이 쥔다. 보관함 화면은 화면 트리에 없어 지금 살아 있는 것 중 가장 늦게 만든 화면에 붙는다.
public final class ArchiveScreenHandle: Sendable {
    public init() {}

    public func attach(view: any ArchiveViewBridge) {
        nonisolated(unsafe) let view = view
        MainActor.assumeIsolated {
            screen?.attach { state in
                view.render(stateJson: ArchiveStateEncoder.encode(state))
            }
        }
    }

    public func detach() {
        MainActor.assumeIsolated { screen?.detach() }
    }

    public func open() {
        MainActor.assumeIsolated { screen?.send(.open) }
    }

    public func more() {
        MainActor.assumeIsolated { screen?.send(.more) }
    }

    /// 계약에 없는 거르기는 버린다.
    public func select(kind: String, group: String?, value: String?) {
        guard let filter = ArchiveFilter(bridgeKind: kind, group: group, value: value) else { return }
        MainActor.assumeIsolated { screen?.send(.select(filter: filter)) }
    }

    /// 날짜를 건다(터미널 시점 낱말, ARC-007 규칙 12). nil이면 날짜만 푼다.
    public func selectPeriod(label: String?) {
        MainActor.assumeIsolated { screen?.send(.selectPeriod(label: label)) }
    }

    @MainActor private var screen: ArchiveAndroidScreen? {
        controller?.latestScreen(as: ArchiveAndroidScreen.self)
    }
}
