import AuthTesting
import ClipboardTesting
import FeatureTerminalInterface
import FeatureTerminalTesting
import FileTesting
import GrepAppRoot
import HistoryTesting
import ItemDomain
import NetworkTesting
import Testing
import TimeTesting

/// 앱 트리 밖 플랫폼 코드(휴지통 화면, 맥 두더지, 공유 저장)에 주는 UseCase 조립(ADR-0029 결정 9).
@MainActor
final class HostUseCasesTests {
    private static let accessToken = "token-a"
    private static let meJSON = #"{"userId":"6f1c0a52-0000-4000-8000-000000000001","authProvider":"google","itemCount":34}"#
    private static let noNoticesJSON = #"{"ended":[]}"#
    private static let emptyTrashJSON = #"{"total":0,"items":[]}"#

    private let factory = FakeAppViewFactory()
    private let host = FakeHost()
    private let transport = FakeHTTPTransport()
    private let platform: PlatformServices
    private let app: GrepApp<FakeAppViewFactory>

    init() {
        platform = PlatformServices(
            authService: FakeAuthService(token: Self.accessToken),
            httpTransport: transport,
            clipboard: FakeClipboard(),
            files: FakeFilePort(),
            historyStore: FakeHistoryStore(),
            sleeper: FakeSleeper()
        )
        app = GrepApp(viewFactory: factory, platform: platform)
    }

    isolated deinit {
        app.stop()
    }

    private var terminal: FakeTerminalView { factory.loggedIn.views.last! }

    /// 세션이 남아 있는 앱을 띄우고 `/me`와 연결 알림 응답까지 받아, 기다리는 요청이 없는 터미널.
    private func startTerminal() async {
        app.start(host: host)
        await runCurrent()
        transport.respond(json: Self.meJSON)
        await runCurrent()
        transport.respond(json: Self.noNoticesJSON)
        await runCurrent()
    }

    /// 휴지통 한 쪽을 부르고 `reply`로 답한다.
    private func loadTrash(_ reply: FakeHTTPTransport.Reply) async -> TrashPageOutcome? {
        let fetchTrash = platform.makeFetchTrashUseCase()
        let outcome = await transport.exchange(reply) { await fetchTrash.execute(limit: 20, cursor: nil) }
        await runCurrent()
        return outcome
    }

    @Test func 터미널이떠있을때_휴지통요청이서버에닿지못하면_상태줄에연결끊김을두는지() async {
        // given
        await startTerminal()

        // when
        let outcome = await loadTrash(.failure(.unreachable))

        // then
        #expect(outcome == .failed(.disconnected))
        #expect(terminal.state?.isOffline == true)
    }

    @Test func 연결이끊겨있을때_휴지통요청이서버에닿으면_연결됨을찍고끊김칸을빼는지() async {
        // given
        await startTerminal()
        _ = await loadTrash(.failure(.unreachable))

        // when
        let outcome = await loadTrash(.json(Self.emptyTrashJSON))

        // then
        #expect(outcome == .page(total: 0, items: [], nextCursor: nil))
        #expect(terminal.state?.isOffline == false)
        #expect(terminal.state?.lines.last == .reconnected)
    }

    @Test func 터미널이떠있을때_두더지저장이서버에닿지못하면_상태줄에연결끊김을두는지() async {
        // given
        await startTerminal()
        let saveItems = platform.makeSaveItemsUseCase()

        // when
        await transport.exchange(.failure(.unreachable)) {
            await saveItems.execute([.save(.text("메모"))], each: { _, _ in true })
        }
        await runCurrent()

        // then
        #expect(terminal.state?.isOffline == true)
    }

    @Test func 휴지통에서되살리거나비울때_부르면_로그인한토큰으로요청하는지() async {
        // given
        let restoreItems = platform.makeRestoreItemsUseCase()
        let emptyTrash = platform.makeEmptyTrashUseCase()

        // when
        await transport.exchange(.failure(.unreachable)) { await restoreItems.execute(numbers: [3]) }
        await transport.exchange(.failure(.unreachable)) { await emptyTrash.execute() }

        // then
        #expect(transport.requests.map(\.headers["Authorization"]) == ["Bearer token-a", "Bearer token-a"])
    }

    // MARK: 공유 저장

    @Test func 앱트리를띄우지않았을때_공유저장세션으로저장하면_받은전송으로저장요청을보내는지() async throws {
        // given
        let shareTransport = FakeHTTPTransport()
        let session = ShareSaveAssembly.makeSession(accessToken: Self.accessToken, httpTransport: shareTransport)

        // when
        await shareTransport.exchange(.failure(.unreachable)) {
            await session.saveItem.execute(.link(url: "https://a.example"), idempotencyKey: "key-1")
        }

        // then
        #expect(shareTransport.requests.map(\.path) == ["/items"])
        #expect(transport.requests.isEmpty)
    }

    @Test func 공유저장세션을받은뒤_로그인계정이바뀌면_확인한계정의토큰으로만저장하는지() async throws {
        // given: 계정을 확인한 뒤 토큰을 다시 받으면 남의 계정에 저장할 수 있다(COM-006)
        let auth = FakeAuthService(token: fakeAccessToken(subject: "user-a"))
        let shareTransport = FakeHTTPTransport()
        let session = try #require(await ShareSaveAssembly.makeSession(authService: auth, httpTransport: shareTransport))
        auth.token = fakeAccessToken(subject: "user-b")

        // when
        await shareTransport.exchange(.failure(.unreachable)) {
            await session.createUpload.execute(fileName: "a.pdf", size: 10)
        }
        await shareTransport.exchange(.failure(.unreachable)) {
            await session.saveItem.execute(.text("메모"), idempotencyKey: "key-1")
        }

        // then
        let expected = "Bearer \(fakeAccessToken(subject: "user-a"))"
        #expect(session.subject == "user-a")
        #expect(shareTransport.requests.map(\.headers["Authorization"]) == [expected, expected])
    }

    @Test func 로그인하지않았을때_공유저장세션을받으면_nil인지() async {
        // given
        let auth = FakeAuthService(token: nil)

        // when
        let session = await ShareSaveAssembly.makeSession(authService: auth, httpTransport: transport)

        // then
        #expect(session == nil)
    }
}
