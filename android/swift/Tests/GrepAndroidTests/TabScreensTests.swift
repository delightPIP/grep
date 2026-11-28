import FeatureArchiveAndroid
import FeatureArchiveInterface
import FeatureSettingsAndroid
import FeatureSettingsInterface
import GrepAndroid
import GrepAppRoot
import GrepCore
import GrepCoreTesting
import Testing

@MainActor
struct TabScreensTests {
    private func loggedInController() -> GrepAppController {
        let platform = PlatformServices(
            authService: FakeAuthService(token: fakeAccessToken(subject: "user-1")),
            httpTransport: FakeHTTPTransport(),
            clipboard: FakeClipboard(),
            files: FakeFilePort(),
            historyStore: FakeHistoryStore()
        )
        return GrepAppController(platform: platform) { _ in }
    }

    @Test
    func 로그인한앱을시작했을때_탭화면을찾으면_보관함과설정화면이있고트리에는오르지않는지() async {
        // given
        let controller = loggedInController()

        // when
        controller.start()
        await runCurrent()

        // then
        #expect(controller.latestScreen(as: ArchiveAndroidScreen.self) != nil)
        #expect(controller.latestScreen(as: SettingsAndroidScreen.self) != nil)
        #expect(!controller.encodedTree.contains("\"kind\":\"archive\""))
        controller.stop()
    }

    @Test
    func 보관함화면에붙은뒤_열기를보내면_불러오는중상태JSON을받는지() async throws {
        // given
        let controller = loggedInController()
        controller.start()
        await runCurrent()
        let screen = try #require(controller.latestScreen(as: ArchiveAndroidScreen.self))
        var rendered: [String] = []
        screen.attach { rendered.append(ArchiveStateEncoder.encode($0)) }

        // when
        screen.send(.open)

        // then
        #expect(rendered.first == "null")
        #expect(rendered.contains { $0.contains("\"status\":\"loading\"") })
        controller.stop()
    }

    @Test
    func 설정화면에붙은뒤_열기를보내면_처음상태null을먼저받는지() async throws {
        // given
        let controller = loggedInController()
        controller.start()
        await runCurrent()
        let screen = try #require(controller.latestScreen(as: SettingsAndroidScreen.self))
        var rendered: [String] = []

        // when
        screen.attach { rendered.append(SettingsStateEncoder.encode($0)) }

        // then
        #expect(rendered == ["null"])
        controller.stop()
    }

    @Test
    func 브리지거르기값일때_ArchiveFilter로바꾸면_계약에있는것만받는지() {
        // given & when & then
        #expect(ArchiveFilter(bridgeKind: "all", group: nil, value: nil) == .all)
        #expect(ArchiveFilter(bridgeKind: "auto", group: "date", value: "week") == .auto(group: .date, value: "week"))
        #expect(ArchiveFilter(bridgeKind: "bundle", group: nil, value: "발표") == .bundle(name: "발표"))
        #expect(ArchiveFilter(bridgeKind: "savedSearch", group: nil, value: "결제") == .savedSearch(query: "결제"))
        #expect(ArchiveFilter(bridgeKind: "auto", group: "nope", value: "x") == nil)
        #expect(ArchiveFilter(bridgeKind: "bundle", group: nil, value: nil) == nil)
    }
}
