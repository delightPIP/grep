import FeatureArchiveInterface
import FeatureArchiveWeb
import FeatureLoggedOutInterface
import FeatureLoggedOutWeb
import FeatureSettingsInterface
import FeatureSettingsWeb
import FeatureTerminalInterface
import FeatureTerminalWeb
import GrepAppRoot
import GrepWebSupport
import RIBsChannel

extension HostRootScreen: RootViewControllable {}

/// 전체 앱의 뷰 팩토리. 피처별 웹 화면을 앱 채널 화면으로 만든다(라이브러리 ADR-0037).
/// 보관함·설정 탭은 가장 최근에 만든 터미널 화면의 자리(`TerminalSlot`)에 둔다.
/// `LoggedInBuilder`가 터미널을 먼저 만들고 탭을 만든다.
@MainActor
final class WebViewFactory: GrepAppViewFactory {
    private let loggedOut: LoggedOutWebViewFactory
    private let terminal: TerminalWebViewFactory
    private let archive: ArchiveWebViewFactory
    private let settings: SettingsWebViewFactory

    init(channel: Channel) {
        weak var currentTerminal: TerminalWebScreen?
        func placeInTerminal(_ slot: TerminalSlot) -> @MainActor (any ChannelPlacedScreen) -> Void {
            { screen in
                guard let terminal = currentTerminal else {
                    preconditionFailure("tab \(slot) was made before the terminal screen")
                }
                screen.place(in: terminal.channelScreenId, slot: slot.rawValue)
            }
        }
        loggedOut = LoggedOutWebViewFactory { channel.makeScreen(LoggedOutChannelFeature.self) }
        terminal = TerminalWebViewFactory(
            makeChannelScreen: { channel.makeScreen(TerminalChannelFeature.self) },
            didMake: { currentTerminal = $0 }
        )
        archive = ArchiveWebViewFactory(
            makeChannelScreen: { channel.makeScreen(ArchiveChannelFeature.self) },
            didMake: placeInTerminal(.archive)
        )
        settings = SettingsWebViewFactory(
            makeChannelScreen: { channel.makeScreen(SettingsChannelFeature.self) },
            didMake: placeInTerminal(.settings)
        )
    }

    func makeRootView() -> HostRootScreen { HostRootScreen() }
    func makeLoggedOutView() -> any LoggedOutViewContract { loggedOut.makeLoggedOutView() }
    func makeTerminalView() -> any TerminalViewContract { terminal.makeTerminalView() }
    func makeArchiveView() -> any ArchiveViewContract { archive.makeArchiveView() }
    func makeSettingsView() -> any SettingsViewContract { settings.makeSettingsView() }
}

/// 공유 코어의 `GrepApp`을 시작한다. JS가 `startGrepApp`으로 부른다. 화면은 JS가 채널 스토어로 `#app`에 그린다.
@MainActor
enum GrepWebApp {
    private static var app: GrepApp<WebViewFactory>?

    static func start(viewFactory: WebViewFactory, platform: PlatformServices) {
        precondition(app == nil, "startGrepApp called twice")
        let app = GrepApp(viewFactory: viewFactory, platform: platform)
        app.start(host: HostRootViewHost())
        self.app = app
    }
}
