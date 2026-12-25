import ConnectionDomain
import FeatureLoggedInAdapter
import FeatureLoggedInUI
import FeatureSettingsInterface
import Testing

/// 설정 탭 AI 도구 연결 목록·끊기(#214, ACC-002, 시안 26). 문구는 웹 `web/features/settings/settings.tsx`와 같다.
@MainActor
struct LoggedInSettingsConnectionsTests {
    @Test func 연결을받으면_매핑하면_도구이름과두자리한국날짜와읽음칸을그리는지() {
        // given
        let model = LoggedInTabsModel(onSignOut: {})

        // when
        model.showSettings(SettingsState(connections: [
            ConnectionEntry(number: 1, client: "Claude", connectedAt: "2026-11-25T16:30:00Z", lastReadAt: "2026-11-27T01:00:00Z"),
            ConnectionEntry(number: 2, client: "ChatGPT", connectedAt: "2026-11-28T03:00:00Z", lastReadAt: nil),
        ]))

        // then
        #expect(model.settingsPresentation.connections == [
            SettingsConnectionRow(number: 1, client: "Claude", detail: "연결 11/26  읽음 11/27"),
            SettingsConnectionRow(number: 2, client: "ChatGPT", detail: "연결 11/28"),
        ])
        #expect(model.settingsPresentation.hasLoadedConnections)
    }

    @Test func 설정을아직받지않았으면_연결0개를보이지않고받은뒤비었으면보이는지() {
        // given
        let model = LoggedInTabsModel(onSignOut: {})
        let beforeOpen = model.settingsPresentation.hasLoadedConnections

        // when
        model.showSettings(SettingsState(connections: []))

        // then
        #expect(!beforeOpen)
        #expect(model.settingsPresentation.hasLoadedConnections)
        #expect(model.settingsPresentation.connections.isEmpty)
    }

    @Test func 끊기와연결주소보기를누르면_터미널탭으로옮겨같은명령을보내는지() {
        // given
        var commands: [String] = []
        let model = LoggedInTabsModel(initialTab: .settings, onSignOut: {}, onRunCommand: { commands.append($0) })

        // when
        model.requestDisconnect(number: 2)
        let tabAfterDisconnect = model.selectedTab
        model.selectedTab = .settings
        model.showConnectionAddress()

        // then
        #expect(commands == ["연결 끊기 2", "연결"])
        #expect(tabAfterDisconnect == .terminal)
        #expect(model.selectedTab == .terminal)
    }

    @Test func 명령보내기가이어지지않았으면_연결목록버튼을막는지() {
        // given / when
        let model = LoggedInTabsModel(onSignOut: {})

        // then
        #expect(!model.settingsPresentation.canManageConnections)
    }
}
