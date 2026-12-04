import FeatureSettingsInterface
import GrepAndroidSupport
import GrepCore
import RIBs

/// 설정 피처의 Android 화면을 만든다.
@MainActor
public final class SettingsAndroidViewFactory: SettingsViewFactory {
    nonisolated public static let kind = "settings"
    private let context: ScreenContext

    public init(context: ScreenContext) {
        self.context = context
    }

    public func makeSettingsView() -> any SettingsViewContract {
        SettingsAndroidScreen(context: context)
    }
}

/// 설정 탭 화면. 보관함처럼 화면 트리에 오르지 않고 Kotlin이 `ScreenRegistry.latest`로 찾아 붙는다.
@MainActor
public final class SettingsAndroidScreen: BridgedScreen<SettingsState?>, SettingsViewContract {
    public weak var listener: (any SettingsPresentableListener)?

    init(context: ScreenContext) {
        super.init(kind: SettingsAndroidViewFactory.kind, context: context, initialState: nil)
    }

    public func render(_ state: SettingsViewState) { setViewState(state.settings) }

    public func send(_ action: SettingsViewAction) { listener?.handle(action) }
}

/// `SettingsState`를 Kotlin 어댑터가 읽는 JSON으로 넘긴다(core 화면 계약 JSON, ADR-0018). 처음 열기 전이면 `null`.
public enum SettingsStateEncoder {
    public static func encode(_ state: SettingsState?) -> String {
        state?.viewJSON.text ?? "null"
    }
}
