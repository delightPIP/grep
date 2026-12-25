import AuthTesting
import ClipboardTesting
import FeatureArchiveInterface
import FeatureSettingsInterface
import FileTesting
import GrepAndroid
import GrepAppRoot
import HistoryTesting
import NetworkTesting
import Testing
import TimeTesting
@testable import GrepBridge

@MainActor
struct TabScreensTests {
    private func loggedInController(_ fixture: ChannelFixture) -> GrepAppController {
        let platform = PlatformServices(
            authService: FakeAuthService(token: fakeAccessToken(subject: "user-1")),
            httpTransport: FakeHTTPTransport(),
            clipboard: FakeClipboard(),
            files: FakeFilePort(),
            historyStore: FakeHistoryStore()
        )
        return GrepAppController(platform: platform, channelScreens: fixture.screens) { _ in }
    }

    private func screenId(of feature: String, in host: RecordingChannelHost) -> String? {
        host.messages.first { $0.contains("\"op\":\"mount\"") && $0.contains("\"feature\":\"\(feature)\"") }
            .flatMap { message in
                message.firstRange(of: /"screenId":"(\d+)"/).map { String(message[$0]).filter(\.isNumber) }
            }
    }

    @Test
    func 로그인한앱을시작했을때_채널을보면_보관함과설정이터미널자리에놓이는지() async {
        // given
        let fixture = ChannelFixture()
        let controller = loggedInController(fixture)

        // when
        controller.start()
        await runCurrent()

        // then
        let mounts = fixture.host.messages.filter { $0.contains("\"op\":\"mount\"") }
        #expect(mounts.contains { $0.contains("\"feature\":\"Archive\"") && $0.contains("\"slot\":\"archive\"") })
        #expect(mounts.contains { $0.contains("\"feature\":\"Settings\"") && $0.contains("\"slot\":\"settings\"") })
        controller.stop()
    }

    @Test
    func 보관함화면에열기를보내면_불러오는중상태를그리는지() async throws {
        // given
        let fixture = ChannelFixture()
        let controller = loggedInController(fixture)
        controller.start()
        await runCurrent()
        let archive = try #require(screenId(of: "Archive", in: fixture.host))

        // when
        try fixture.channel.receive(#"{"v":1,"op":"action","screenId":"\#(archive)","action":{"kind":"open"}}"#)

        // then
        #expect(fixture.host.messages.contains {
            $0.contains("\"op\":\"render\"") && $0.contains("\"screenId\":\"\(archive)\"") && $0.contains("\"status\":\"loading\"")
        })
        controller.stop()
    }
}
