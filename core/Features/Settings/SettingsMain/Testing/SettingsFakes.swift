import FeatureSettingsInterface
import PresentationCommonTesting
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

/// 부모가 설정에 넘긴 일을 센다.
@MainActor
public final class SettingsHandleSpy: SettingsHandle {
    public private(set) var refreshConnectionsCount = 0

    public init() {}

    public func refreshConnectionsIfOpened() { refreshConnectionsCount += 1 }
}

/// 빈 화면과 `SettingsHandleSpy`를 주는 `SettingsBuildable`. 부모 화면 테스트가 설정 화면 대신 붙인다.
@MainActor
public final class SettingsBuildableSpy: SettingsBuildable {
    public let handle = SettingsHandleSpy()
    /// 만든 화면의 부모. 자식이 올리는 일은 이것으로 부른다.
    public private(set) weak var listener: (any SettingsListener)?

    public init() {}

    public func build(listener: any SettingsListener) -> SettingsBuild {
        self.listener = listener
        return SettingsBuild(
            router: StubRouter(interactor: Interactor(), viewController: FakeSettingsView()), handle: handle
        )
    }
}
