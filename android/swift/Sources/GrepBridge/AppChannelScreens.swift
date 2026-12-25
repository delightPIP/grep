import GrepAndroid
import RIBsChannel

/// 앱 채널 위의 피처 화면을 bridge-gen 코덱(`<Feature>ChannelFeature`)으로 만든다(라이브러리 ADR-0037).
@MainActor
package enum AppChannelScreens {
    package static func make(_ channel: Channel) -> AndroidChannelScreens {
        AndroidChannelScreens(
            loggedOut: { channel.makeScreen(LoggedOutChannelFeature.self) },
            terminal: { channel.makeScreen(TerminalChannelFeature.self) },
            archive: { channel.makeScreen(ArchiveChannelFeature.self) },
            settings: { channel.makeScreen(SettingsChannelFeature.self) }
        )
    }
}
