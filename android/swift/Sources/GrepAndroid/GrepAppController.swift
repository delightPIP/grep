import FeatureArchiveAndroid
import FeatureArchiveInterface
import FeatureLoggedOutAndroid
import FeatureLoggedOutInterface
import FeatureSettingsAndroid
import FeatureSettingsInterface
import FeatureTerminalAndroid
import FeatureTerminalInterface
import GrepAndroidSupport
import GrepAppRoot
import GrepCore
import RIBs
import RIBsAndroid
import RIBsChannel

extension HostRootScreen: RootViewControllable {}

/// 피처별 Android 뷰 팩토리를 모아 `GrepAppViewFactory`를 채운다. 피처 화면 모듈을 모두 아는 곳은 여기뿐이다.
/// 보관함·설정 탭은 가장 최근에 만든 터미널 화면의 자리(`TerminalSlot`)에 둔다(웹 `WebViewFactory`와 같다).
/// `LoggedInBuilder`가 터미널을 먼저 만들고 탭을 만든다.
@MainActor
final class AndroidAppViewFactory: GrepAppViewFactory {
    private let renderer: AndroidRenderer
    private let loggedOut: LoggedOutAndroidViewFactory
    private let terminal: TerminalAndroidViewFactory
    private let archive: ArchiveAndroidViewFactory
    private let settings: SettingsAndroidViewFactory

    init(renderer: AndroidRenderer, channelScreens: AndroidChannelScreens) {
        self.renderer = renderer
        weak var currentTerminal: TerminalAndroidScreen?
        func placeInTerminal(_ slot: TerminalSlot) -> @MainActor (any ChannelPlacedScreen) -> Void {
            { screen in
                guard let terminal = currentTerminal else {
                    preconditionFailure("tab \(slot) was made before the terminal screen")
                }
                screen.place(in: terminal.channelScreenId, slot: slot.rawValue)
            }
        }
        loggedOut = LoggedOutAndroidViewFactory(makeChannelScreen: channelScreens.loggedOut)
        terminal = TerminalAndroidViewFactory(makeChannelScreen: channelScreens.terminal, didMake: { currentTerminal = $0 })
        archive = ArchiveAndroidViewFactory(makeChannelScreen: channelScreens.archive, didMake: placeInTerminal(.archive))
        settings = SettingsAndroidViewFactory(makeChannelScreen: channelScreens.settings, didMake: placeInTerminal(.settings))
    }

    func makeRootView() -> HostRootScreen { HostRootScreen(renderer: renderer) }
    func makeLoggedOutView() -> any LoggedOutViewContract { loggedOut.makeLoggedOutView() }
    func makeTerminalView() -> any TerminalViewContract { terminal.makeTerminalView() }
    func makeArchiveView() -> any ArchiveViewContract { archive.makeArchiveView() }
    func makeSettingsView() -> any SettingsViewContract { settings.makeSettingsView() }
}

/// 전체 앱. `GrepAppRoot`의 `GrepApp`을 Android 렌더러와 앱 채널에 붙인다.
@MainActor
public final class GrepAppController: RibController {
    private let stack: RenderStack
    private let app: GrepApp<AndroidAppViewFactory>

    /// 피처 화면은 앱 채널(라이브러리 ADR-0037)로 그린다. 채널 화면은 코덱을 가진 브리지 층이 `channelScreens`로 만든다.
    public init(platform: PlatformServices, channelScreens: AndroidChannelScreens, sink: @escaping (String) -> Void) {
        stack = RenderStack(sink: sink)
        app = GrepApp(
            viewFactory: AndroidAppViewFactory(renderer: stack.renderer, channelScreens: channelScreens),
            platform: platform
        )
    }

    public func start() {
        app.start(host: stack.host)
    }

    public func stop() { app.stop() }
    public var encodedTree: String { stack.renderer.encodedTree }
}
