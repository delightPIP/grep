import FeatureSettingsInterface
import RIBs
import RIBsChannel

/// 설정 피처의 Android 화면을 만든다. 상태와 액션은 앱 채널로 오간다(라이브러리 ADR-0037).
/// 채널 화면의 코덱(bridge-gen 생성물)은 브리지 층(`GrepBridge`)에 있어 `makeChannelScreen`으로 받는다.
@MainActor
public final class SettingsAndroidViewFactory: SettingsViewFactory {
    public typealias ChannelScreenMaker = @MainActor () -> ChannelScreen<SettingsViewState, SettingsViewAction>

    private let makeChannelScreen: ChannelScreenMaker
    private let didMake: @MainActor (SettingsAndroidScreen) -> Void

    /// [didMake]는 화면을 만든 직후 불린다. 조립 쪽이 화면을 부모 자리에 둘 때 쓴다.
    public init(makeChannelScreen: @escaping ChannelScreenMaker, didMake: @escaping @MainActor (SettingsAndroidScreen) -> Void = { _ in }) {
        self.makeChannelScreen = makeChannelScreen
        self.didMake = didMake
    }

    public func makeSettingsView() -> any SettingsViewContract {
        let screen = SettingsAndroidScreen(channelScreen: makeChannelScreen())
        didMake(screen)
        return screen
    }
}

/// 설정 탭 화면. 조립 쪽이 터미널 화면의 `settings` 자리에 둔다.
@MainActor
public final class SettingsAndroidScreen: ChannelViewControllable<SettingsViewState, SettingsViewAction>, SettingsViewContract {
    public weak var listener: (any SettingsPresentableListener)? {
        didSet { setActive(listener != nil) }
    }

    override public func handle(_ action: SettingsViewAction) { listener?.handle(action) }
}
