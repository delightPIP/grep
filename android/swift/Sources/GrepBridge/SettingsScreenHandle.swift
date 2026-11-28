import FeatureSettingsAndroid
import FeatureSettingsInterface

/// Kotlin 어댑터가 구현한다(`:feature:loggedin:adapter`).
public protocol SettingsViewBridge {
    /// `SettingsStateEncoder`가 만든 UTF-8 JSON을 받는다. 처음 열기 전이면 `null`.
    func render(stateJson: String)
}

/// Kotlin 설정 탭이 쥔다. 설정 화면은 화면 트리에 없어 지금 살아 있는 것 중 가장 늦게 만든 화면에 붙는다.
public final class SettingsScreenHandle: Sendable {
    public init() {}

    public func attach(view: any SettingsViewBridge) {
        nonisolated(unsafe) let view = view
        MainActor.assumeIsolated {
            screen?.attach { state in
                view.render(stateJson: SettingsStateEncoder.encode(state))
            }
        }
    }

    public func detach() {
        MainActor.assumeIsolated { screen?.detach() }
    }

    public func open() {
        MainActor.assumeIsolated { screen?.send(.open) }
    }

    @MainActor private var screen: SettingsAndroidScreen? {
        controller?.latestScreen(as: SettingsAndroidScreen.self)
    }
}
