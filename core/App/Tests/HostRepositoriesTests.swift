import AuthTesting
import ClipboardTesting
import FeatureTerminalInterface
import FeatureTerminalTesting
import FileTesting
import GrepAppRoot
import HistoryTesting
import ItemDomain
import NetworkInfrastructure
import NetworkTesting
import Testing
import TimeTesting

/// 앱 트리 밖 플랫폼 코드(휴지통 화면, 맥 두더지, 공유 저장)에 주는 Repository 조립(ADR-0029 결정 9).
@MainActor
final class HostRepositoriesTests {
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

    /// 휴지통 한 쪽을 부르고 `response`로 답한다.
    private func loadTrash(_ response: Result<HTTPResponse, HTTPTransportError>) async -> TrashPageOutcome {
        let repository = platform.makeTrashRepository()
        let received = PageBox()
        let task = Task { received.outcome = await repository.list(limit: 20, cursor: nil, accessToken: Self.accessToken) }
        await runCurrent()
        transport.respond(response)
        await task.value
        await runCurrent()
        return received.outcome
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
        let outcome = await loadTrash(.success(HTTPResponse(status: 200, body: Array(Self.emptyTrashJSON.utf8))))

        // then
        #expect(outcome == .page(total: 0, items: [], nextCursor: nil))
        #expect(terminal.state?.isOffline == false)
        #expect(terminal.state?.lines.last == .reconnected)
    }

    @Test func 터미널이떠있을때_두더지저장이서버에닿지못하면_상태줄에연결끊김을두는지() async {
        // given
        await startTerminal()
        let repository = platform.makeSaveRepository()

        // when
        let task = Task { _ = await repository.save(.text("메모"), idempotencyKey: "key-1", accessToken: Self.accessToken) }
        await runCurrent()
        transport.respond(.failure(.unreachable))
        await task.value
        await runCurrent()

        // then
        #expect(terminal.state?.isOffline == true)
    }

    @Test func 앱트리를띄우지않았을때_공유저장조립으로저장하면_받은전송으로저장요청을보내는지() async {
        // given
        let shareTransport = FakeHTTPTransport()
        let repository = ShareSaveAssembly.makeSaveRepository(httpTransport: shareTransport)

        // when
        let task = Task { _ = await repository.save(.link(url: "https://a.example"), idempotencyKey: "key-1", accessToken: Self.accessToken) }
        await runCurrent()
        shareTransport.respond(.failure(.unreachable))
        await task.value

        // then
        #expect(shareTransport.requests.map(\.path) == ["/items"])
        #expect(transport.requests.isEmpty)
    }
}

/// 결과가 `Sendable`이 아니라 `Task.value`로 꺼낼 수 없어 여기에 받아 둔다.
@MainActor
private final class PageBox {
    var outcome: TrashPageOutcome = .cancelled
}
