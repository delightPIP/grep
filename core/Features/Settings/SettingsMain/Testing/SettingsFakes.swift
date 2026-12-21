import FeatureSettingsInterface
import RIBs

@MainActor
public final class FakeSettingsView: StateViewContract {
    public var onAction: (@MainActor (SettingsViewAction) -> Void)?
    /// 그려진 상태를 순서대로 모은다.
    public private(set) var states: [SettingsState?] = []
    public var state: SettingsState? { states.last ?? nil }

    public init() {}

    public func render(_ state: SettingsViewState) { states.append(state.settings) }
}

@MainActor
public final class FakeSettingsViewFactory: SettingsViewFactory {
    public private(set) var views: [FakeSettingsView] = []

    public init() {}

    public func makeSettingsView() -> any SettingsViewContract {
        let view = FakeSettingsView()
        views.append(view)
        return view
    }
}

@MainActor
public final class FakeSettingsListener: SettingsListener {
    public private(set) var expiredCount = 0
    public private(set) var restoredCount = 0

    public init() {}

    public func settingsDidExpire() { expiredCount += 1 }
    public func settingsDidRestoreItems() { restoredCount += 1 }
}
