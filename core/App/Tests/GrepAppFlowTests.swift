import AuthTesting
import ClipboardTesting
import CommonDomain
import FeatureArchiveTesting
import FeatureLoggedOutInterface
import FeatureLoggedOutTesting
import FeatureSettingsTesting
import FeatureTerminalInterface
import FeatureTerminalTesting
import FileTesting
import GrepAppRoot
import HistoryTesting
import NetworkInfrastructure
import NetworkTesting
import Testing
import TimeTesting

/// 화면 → UseCase → Repository → 전송까지 이은 조립 확인. 화면 테스트는 UseCase 대역만 쓰므로,
/// 한 화면의 일이 다른 화면의 요청으로 이어지는 흐름과 토큰·관찰 전송 연결은 여기서 본다.
@Suite(.timeLimit(.minutes(1)))
@MainActor
final class GrepAppFlowTests {
    private static let token = fakeAccessToken(subject: "user-a")
    private static let noConnectionsJSON = #"{"mcpUrl":"https://grep.example/mcp","connections":[]}"#
    private static let connectionsJSON = #"{"mcpUrl":"https://grep.example/mcp","connections":[{"number":1,"client":"Claude","connectedAt":"2026-11-20T10:00:00+09:00","lastReadAt":null}]}"#
    private static let itemJSON = #"{"number":35,"kind":"link","title":"자료 35","source":"example.com","#
        + #""status":"ready","blockedReason":null,"listSummary":"요약","summarySource":"ai","#
        + #""partialNote":null,"tags":[],"matchedIn":null,"savedAt":"2026-11-27T10:00:00+09:00"}"#
    private static let savedJSON = #"{"result":"saved","item":\#(itemJSON)}"#

    private let factory = FakeAppViewFactory()
    private let auth = FakeAuthService(token: GrepAppFlowTests.token)
    private let transport = FakeHTTPTransport()
    private let sleeper = FakeSleeper()
    private let app: GrepApp<FakeAppViewFactory>
    private let host = FakeHost()

    init() {
        app = GrepApp(
            viewFactory: factory,
            platform: PlatformServices(
                authService: auth, httpTransport: transport, clipboard: FakeClipboard(), files: FakeFilePort(),
                historyStore: FakeHistoryStore(), sleeper: sleeper
            )
        )
    }

    isolated deinit {
        app.stop()
    }

    private var terminal: FakeTerminalView { factory.loggedIn.views.last! }
    private var archive: FakeArchiveView { factory.archive.views.last! }
    private var settings: FakeSettingsView { factory.settings.views.last! }

    private static func meJSON(itemCount: Int = 34) -> String {
        #"{"userId":"6f1c0a52-0000-4000-8000-000000000001","authProvider":"google","itemCount":\#(itemCount)}"#
    }

    private func start() async {
        app.start(host: host)
        await runCurrent()
    }

    /// `/me`와 연결 알림까지 받아 기다리는 요청이 없는 터미널.
    private func startLoaded() async {
        await start()
        await respond(Self.meJSON())
        await respond(#"{"ended":[]}"#)
    }

    private func respond(status: Int = 200, _ json: String) async {
        transport.respond(status: status, json: json)
        await runCurrent()
    }

    private func fail(_ error: HTTPTransportError) async {
        transport.respond(.failure(error))
        await runCurrent()
    }

    private func submit(_ text: String) async {
        terminal.onAction?(.submitted(text: text))
        await runCurrent()
    }

    /// 보관함을 열고 네 응답(첫 쪽·자동 묶음·묶음·찾아둔 검색)을 준다.
    private func openArchive() async {
        archive.onAction?(.open)
        await runCurrent()
        await respond(#"{"items":[],"nextCursor":null}"#)
        await respond(#"{"kinds":[],"sources":[],"periods":[],"tags":[]}"#)
        await respond(#"{"bundles":[]}"#)
        await respond(#"{"searches":[]}"#)
    }

    /// `로그아웃 모든기기`를 치고 확인까지 끝낸다. 연결 끊기 요청이 답을 기다린다.
    private func confirmSignOutEverywhere() async {
        await submit("로그아웃 모든기기")
        await respond(Self.noConnectionsJSON)
        await submit("로그아웃")
    }

    private static func signOutFailed(_ reason: CommandFailure) -> TerminalViewState.Line {
        .commandFailed(command: .signOut, reason: reason, retry: "로그아웃 모든기기")
    }

    // MARK: 토큰과 도달 신호

    @Test func 세션이남아있을때_앱을시작하면_토큰을붙여me를한번요청하는지() async {
        // given
        let expected = HTTPRequest(method: .get, path: "/me", headers: ["Authorization": "Bearer \(Self.token)"])

        // when
        await start()

        // then
        #expect(transport.requests == [expected])
    }

    @Test(arguments: [(HTTPTransportError.unreachable, true), (.timedOut, false)])
    func me를기다릴때_응답을받지못하면_닿지못했을때만연결끊김을두는지(error: HTTPTransportError, isOffline: Bool) async {
        // given: COM-010 규칙 3
        await start()

        // when
        await fail(error)

        // then
        #expect(terminal.state == TerminalViewState(isOffline: isOffline))
    }

    @Test func 연결이끊겼을때_5초가지나면_토큰없이health를묻는지() async {
        // given
        await startLoaded()
        await submit("최근")
        await fail(.unreachable)

        // when
        await sleeper.advance(by: .seconds(5))

        // then
        #expect(transport.requests.last == HTTPRequest(method: .get, path: "/health"))
    }

    @Test func 자료를넘겼을때_이벤트보고가서버에닿지못하면_연결끊김을두지않는지() async {
        // given: 이벤트 보고는 관찰하지 않는 전송으로 보낸다
        await startLoaded()
        await submit("고르기 35")
        await respond(#"{"items":[\#(Self.itemJSON)],"missing":[]}"#)
        await submit("넘기기")
        await respond(#"{"text":"글","charCount":1,"missingSummaryCount":0,"items":[{"number":35,"title":"자료 35"}]}"#)

        // when
        await fail(.unreachable)

        // then
        #expect(transport.requests.last?.path == "/events")
        #expect(terminal.state?.isOffline == false)
    }

    // MARK: AI 도구 연결(ACC-002)

    @Test func 자료수를받았을때_끊긴연결알림이있으면_터미널에연결끊김줄을찍는지() async {
        // given
        await start()
        await respond(Self.meJSON())

        // when
        await respond(#"{"ended":[{"client":"Claude","reason":"expired"}]}"#)

        // then
        #expect(transport.requests.last?.method == .post)
        #expect(transport.requests.last?.path == "/connections/notices")
        #expect(terminal.state?.lines.last == .connectionEnded(client: "Claude", reason: .expired))
    }

    @Test func 로그아웃모든기기를확인했을때_연결을모두끊으면_그뒤에세션을끝내고로그인화면으로가는지() async {
        // given
        await startLoaded()
        await confirmSignOutEverywhere()
        let signOutsBeforeRevoke = auth.signOutCount

        // when
        await respond(#"{"count":0}"#)

        // then
        #expect(transport.requests.last?.path == "/connections/revoke-all")
        #expect(signOutsBeforeRevoke == 0)
        #expect(auth.signOutCount == 1)
        #expect(factory.loggedOut.views.last?.state == LoggedOutViewState(notice: .signedOutEverywhere))
    }

    @Test(arguments: [
        (Result<HTTPResponse, HTTPTransportError>.failure(.unreachable), CommandFailure.disconnected),
        (.success(HTTPResponse(status: 500, body: Array(#"{"code":"internal"}"#.utf8))), .serverError),
    ])
    func 로그아웃모든기기를확인했을때_연결을끊지못하면_로그아웃하지않고실패를찍는지(
        response: Result<HTTPResponse, HTTPTransportError>, reason: CommandFailure
    ) async {
        // given: 하나라도 끊지 못하면 멈추고 이 기기의 세션은 그대로 둔다(ACC-002 규칙 4)
        await startLoaded()
        await confirmSignOutEverywhere()

        // when
        transport.respond(response)
        await runCurrent()

        // then
        #expect(auth.signOutCount == 0)
        #expect(factory.root.screen === terminal)
        #expect(terminal.state?.lines.last == Self.signOutFailed(reason))
    }

    @Test func 연결을모두끊었을때_전역로그아웃이실패하면_로그인화면으로가지않고실패를찍는지() async {
        // given
        await startLoaded()
        auth.signOutError = .unreachable
        await confirmSignOutEverywhere()

        // when
        await respond(#"{"count":0}"#)

        // then
        #expect(factory.root.screen === terminal)
        #expect(terminal.state?.lines.last == Self.signOutFailed(.disconnected))
    }

    // MARK: 화면 사이

    @Test func 보관함을연적이있을때_터미널에서저장하면_보관함첫쪽을다시받는지() async {
        // given
        await startLoaded()
        await openArchive()
        await submit("담기 https://example.com")

        // when
        await respond(status: 201, Self.savedJSON)

        // then
        #expect(transport.requests.last?.path == "/items?limit=20")
    }

    @Test func 보관함을연적이없을때_터미널에서저장하면_보관함을받지않는지() async {
        // given
        await startLoaded()
        await submit("담기 https://example.com")

        // when
        await respond(status: 201, Self.savedJSON)

        // then
        #expect(transport.requests.allSatisfy { !$0.path.hasPrefix("/items?") && !$0.path.hasPrefix("/groups") })
        #expect(archive.state == nil)
    }

    @Test func 설정을연적이있을때_터미널에서연결을끊으면_연결을다시받는지() async {
        // given
        await startLoaded()
        settings.onAction?(.open)
        await runCurrent()
        await respond(Self.meJSON())
        await respond(Self.connectionsJSON)
        await submit("연결 끊기 1")
        await respond(Self.connectionsJSON)
        await submit("끊기")

        // when
        await respond(#"{"result":"ended","client":"Claude"}"#)
        await respond(Self.noConnectionsJSON)

        // then
        #expect(transport.requests.last?.path == "/connections")
        #expect(settings.state?.connections == [])
    }

    @Test func 설정을연적이없을때_휴지통에서되살렸다고알리면_터미널자료수를다시받는지() async {
        // given: U12-B-06
        await startLoaded()
        let requestsBefore = transport.requests.count

        // when
        settings.onAction?(.itemsRestored)
        await runCurrent()
        await respond(Self.meJSON(itemCount: 35))

        // then
        #expect(transport.requests.count == requestsBefore + 1)
        #expect(transport.requests.last?.path == "/me")
        #expect(terminal.state?.itemCount == 35)
    }

    @Test func 입력줄에글을치던중일때_보관함이세션만료를받으면_만료알림과함께로그인화면으로가는지() async {
        // given
        await startLoaded()
        terminal.onAction?(.inputChanged(text: "찾기 결제"))
        archive.onAction?(.open)
        await runCurrent()

        // when
        await respond(status: 401, #"{"code":"session_expired"}"#)

        // then
        #expect(factory.loggedOut.views.last?.state == LoggedOutViewState(notice: .expired))
        #expect(auth.clearExpiredSessionCount == 1)
    }
}
