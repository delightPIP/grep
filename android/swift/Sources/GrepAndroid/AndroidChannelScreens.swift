import FeatureArchiveAndroid
import FeatureLoggedOutAndroid
import FeatureSettingsAndroid
import FeatureTerminalAndroid

/// 피처별 앱 채널 화면(라이브러리 ADR-0037)을 만드는 함수 묶음. 코덱(bridge-gen 생성물)을 가진 브리지 층이 채운다.
@MainActor
public struct AndroidChannelScreens {
    public let loggedOut: LoggedOutAndroidViewFactory.ChannelScreenMaker
    public let terminal: TerminalAndroidViewFactory.ChannelScreenMaker
    public let archive: ArchiveAndroidViewFactory.ChannelScreenMaker
    public let settings: SettingsAndroidViewFactory.ChannelScreenMaker

    public init(
        loggedOut: @escaping LoggedOutAndroidViewFactory.ChannelScreenMaker,
        terminal: @escaping TerminalAndroidViewFactory.ChannelScreenMaker,
        archive: @escaping ArchiveAndroidViewFactory.ChannelScreenMaker,
        settings: @escaping SettingsAndroidViewFactory.ChannelScreenMaker
    ) {
        self.loggedOut = loggedOut
        self.terminal = terminal
        self.archive = archive
        self.settings = settings
    }
}
