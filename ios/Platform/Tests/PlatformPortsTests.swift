import AuthenticationServices
import AuthInfrastructure
import ClipboardInfrastructure
import FileInfrastructure
import Foundation
import GrepPlatform
import HistoryInfrastructure
import Testing

@MainActor
private final class InMemorySessionStore: AuthSessionStore {
    var session: AuthSession?

    init(session: AuthSession? = nil) {
        self.session = session
    }

    func load() -> AuthSession? { session }
    func save(_ session: AuthSession) { self.session = session }
    func clear() { session = nil }
}

/// 키체인 쓰기가 늘 실패하는 저장소. 읽기는 처음 넣어 둔 세션만 돌려준다.
@MainActor
private final class FailingSessionStore: AuthSessionStore {
    var session: AuthSession?
    private(set) var saveAttempts = 0

    init(session: AuthSession? = nil) {
        self.session = session
    }

    func load() -> AuthSession? { session }
    func save(_ session: AuthSession) throws(AuthSessionStoreError) {
        saveAttempts += 1
        throw AuthSessionStoreError(status: errSecInteractionNotAllowed)
    }
    func clear() { session = nil }
}

@MainActor
private final class StubWebSessionRunner: AuthWebSessionRunner {
    var requestedURLs: [URL] = []
    var result: Result<URL, Error> = .failure(ASWebAuthenticationSessionError(.canceledLogin))

    func authenticate(url: URL, callbackScheme: String) async throws -> URL {
        requestedURLs.append(url)
        return try result.get()
    }
}

@MainActor
@Suite(.serialized)
struct PlatformPortsTests {
    // MARK: - PasteboardClipboardPort

    @Test func 클립보드쓰기가성공할때_복사하면_던지지않고글을전달하는지() async throws {
        // given
        var written: [String] = []
        let port = PasteboardClipboardPort { text in
            written.append(text)
            return true
        }

        // when
        try await port.copy("넘길 글")

        // then
        #expect(written == ["넘길 글"])
    }

    @Test func 클립보드가거부될때_복사하면_denied를던지는지() async {
        // given
        let port = PasteboardClipboardPort { _ in false }

        // when
        let error: ClipboardError?
        do throws(ClipboardError) {
            try await port.copy("넘길 글")
            error = nil
        } catch let thrown {
            error = thrown
        }

        // then
        #expect(error == .denied)
    }

    // MARK: - UserDefaultsHistoryStore

    @Test func 기록을저장했을때_다시읽으면_같은계정과본문을돌려주는지() async throws {
        // given
        let suiteName = "com.unwrap.grep.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = UserDefaultsHistoryStore(defaults: defaults, key: "history")
        let record = HistoryRecord(subject: "user-1", payload: #"{"lines":[]}"#)

        // when
        try await store.save(record)
        let loaded = try await store.load()

        // then
        #expect(loaded == record)
    }

    @Test func 기록이있을때_지우기를호출하면_nil을돌려주는지() async throws {
        // given
        let suiteName = "com.unwrap.grep.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = UserDefaultsHistoryStore(defaults: defaults, key: "history")
        try await store.save(HistoryRecord(subject: "user-1", payload: "{}"))

        // when
        try await store.clear()

        // then
        #expect(try await store.load() == nil)
    }

    // MARK: - URLSessionFilePort

    @Test func 파일이등록되어있을때_서명주소로올리면_PUT으로바이트를전송하는지() async throws {
        // given
        StubURLProtocol.reset(reply: .response(status: 200, body: Data()))
        let port = URLSessionFilePort(session: StubURLProtocol.makeSession())
        let payload = Data("hello-pdf".utf8)
        let fileID = port.stage(payload, id: "file-1")

        // when
        try await port.upload(fileID, to: "https://storage.test/signed/1")

        // then
        #expect(StubURLProtocol.requests.first?.httpMethod == "PUT")
        #expect(StubURLProtocol.requests.first?.url?.absoluteString == "https://storage.test/signed/1")
        #expect(StubURLProtocol.bodies.first == payload)
    }

    @Test func 파일을놓았을때_업로드를시도하면_missingFile오류를던지는지() async {
        // given
        StubURLProtocol.reset()
        let port = URLSessionFilePort(session: StubURLProtocol.makeSession())
        let fileID = port.stage(Data([1, 2, 3]), id: "file-2")
        try? await port.release(fileID)

        // when
        let error: FileUploadError?
        do throws(FileUploadError) {
            try await port.upload(fileID, to: "https://storage.test/signed/2")
            error = nil
        } catch let uploadError {
            error = uploadError
        }

        // then
        #expect(error == .missingFile)
    }

    @Test func 저장소가2xx가아닌응답을줄때_업로드하면_rejected오류를던지는지() async {
        // given
        StubURLProtocol.reset(reply: .response(status: 403, body: Data()))
        let port = URLSessionFilePort(session: StubURLProtocol.makeSession())
        let fileID = port.stage(Data([1, 2, 3]), id: "file-3")

        // when
        let error: FileUploadError?
        do throws(FileUploadError) {
            try await port.upload(fileID, to: "https://storage.test/signed/3")
            error = nil
        } catch let uploadError {
            error = uploadError
        }

        // then
        #expect(error == .rejected)
    }

    // MARK: - WebAuthService

    @Test func 사용자가로그인창을닫았을때_signIn을호출하면_cancelled를돌려주는지() async throws {
        // given
        StubURLProtocol.reset()
        let webSession = StubWebSessionRunner()
        webSession.result = .failure(ASWebAuthenticationSessionError(.canceledLogin))
        let service = WebAuthService(
            configuration: .init(supabaseURL: URL(string: "https://auth.test")!, publishableKey: "pub-key"),
            webSession: webSession,
            sessionStore: InMemorySessionStore(),
            urlSession: StubURLProtocol.makeSession()
        )

        // when
        let result = try await service.signIn(.google)

        // then
        #expect(result == .cancelled)
        let authorizeURL = webSession.requestedURLs.first?.absoluteString ?? ""
        #expect(authorizeURL.contains("provider=google"))
        #expect(authorizeURL.contains("prompt=select_account"))
        #expect(authorizeURL.contains("code_challenge_method=S256"))
    }

    @Test func 동의화면에서거부했을때_콜백이돌아오면_cancelled를돌려주는지() async throws {
        // given
        StubURLProtocol.reset()
        let webSession = StubWebSessionRunner()
        webSession.result = .success(URL(string: "grep://auth-callback?error=access_denied")!)
        let service = WebAuthService(
            configuration: .init(supabaseURL: URL(string: "https://auth.test")!, publishableKey: "pub-key"),
            webSession: webSession,
            sessionStore: InMemorySessionStore(),
            urlSession: StubURLProtocol.makeSession()
        )

        // when
        let result = try await service.signIn(.github)

        // then
        #expect(result == .cancelled)
    }

    @Test func 인가코드가돌아왔을때_토큰교환에성공하면_세션을저장하고success를돌려주는지() async throws {
        // given
        StubURLProtocol.reset(
            reply: .response(
                status: 200,
                body: Data(#"{"access_token":"acc-123","refresh_token":"ref-456","expires_in":3600}"#.utf8)
            )
        )
        let webSession = StubWebSessionRunner()
        webSession.result = .success(URL(string: "grep://auth-callback?code=pkce-code")!)
        let store = InMemorySessionStore()
        let service = WebAuthService(
            configuration: .init(supabaseURL: URL(string: "https://auth.test")!, publishableKey: "pub-key"),
            webSession: webSession,
            sessionStore: store,
            urlSession: StubURLProtocol.makeSession()
        )

        // when
        let result = try await service.signIn(.google)
        let token = try await service.accessToken()

        // then
        #expect(result == .success)
        #expect(token == "acc-123")
        #expect(store.session?.refreshToken == "ref-456")
    }

    @Test func 키체인에쓸수없을때_토큰교환에성공하면_로그인을실패로돌리는지() async throws {
        // given
        StubURLProtocol.reset(
            reply: .response(
                status: 200,
                body: Data(#"{"access_token":"acc-123","refresh_token":"ref-456","expires_in":3600}"#.utf8)
            )
        )
        let webSession = StubWebSessionRunner()
        webSession.result = .success(URL(string: "grep://auth-callback?code=pkce-code")!)
        let store = FailingSessionStore()
        let service = WebAuthService(
            configuration: .init(supabaseURL: URL(string: "https://auth.test")!, publishableKey: "pub-key"),
            webSession: webSession,
            sessionStore: store,
            urlSession: StubURLProtocol.makeSession()
        )

        // when
        let result = try await service.signIn(.google)
        let token = try await service.accessToken()

        // then
        #expect(result == .failed(reason: .denied))
        #expect(token == nil)
    }

    @Test func 키체인에쓸수없을때_갱신에성공하면_이번실행동안새세션을쓰는지() async throws {
        // given
        StubURLProtocol.reset(
            reply: .response(
                status: 200,
                body: Data(#"{"access_token":"new-token","refresh_token":"new-refresh","expires_in":3600}"#.utf8)
            )
        )
        let now = Date(timeIntervalSince1970: 2000)
        let store = FailingSessionStore(
            session: AuthSession(accessToken: "old-token", refreshToken: "old-refresh", expiresAt: Date(timeIntervalSince1970: 1000))
        )
        let service = WebAuthService(
            configuration: .init(supabaseURL: URL(string: "https://auth.test")!, publishableKey: "pub-key"),
            webSession: StubWebSessionRunner(),
            sessionStore: store,
            urlSession: StubURLProtocol.makeSession(),
            now: { now }
        )

        // when
        let first = try await service.accessToken()
        let second = try await service.accessToken()

        // then
        #expect(first == "new-token")
        #expect(second == "new-token")
        #expect(store.saveAttempts == 1)
    }

    @Test func 접근토큰이만료됐을때_갱신토큰이거부되면_세션을지우고nil을돌려주는지() async throws {
        // given
        StubURLProtocol.reset(reply: .response(status: 400, body: Data()))
        let now = Date(timeIntervalSince1970: 2000)
        let store = InMemorySessionStore(
            session: AuthSession(
                accessToken: "old-token",
                refreshToken: "expired-refresh",
                expiresAt: Date(timeIntervalSince1970: 1000)
            )
        )
        let service = WebAuthService(
            configuration: .init(supabaseURL: URL(string: "https://auth.test")!, publishableKey: "pub-key"),
            webSession: StubWebSessionRunner(),
            sessionStore: store,
            urlSession: StubURLProtocol.makeSession(),
            now: { now }
        )

        // when
        let token = try await service.accessToken()

        // then
        #expect(token == nil)
        #expect(store.session == nil)
    }

    @Test func 접근토큰이만료됐을때_갱신서버가요청제한으로답하면_세션을남기고마지막토큰을돌려주는지() async throws {
        // given
        StubURLProtocol.reset(reply: .response(status: 429, body: Data()))
        let now = Date(timeIntervalSince1970: 2000)
        let store = InMemorySessionStore(
            session: AuthSession(
                accessToken: "old-token",
                refreshToken: "old-refresh",
                expiresAt: Date(timeIntervalSince1970: 1000)
            )
        )
        let service = WebAuthService(
            configuration: .init(supabaseURL: URL(string: "https://auth.test")!, publishableKey: "pub-key"),
            webSession: StubWebSessionRunner(),
            sessionStore: store,
            urlSession: StubURLProtocol.makeSession(),
            now: { now }
        )

        // when
        let token = try await service.accessToken()

        // then
        #expect(token == "old-token")
        #expect(store.session?.refreshToken == "old-refresh")
    }

    @Test func 접근토큰이만료됐을때_갱신응답을읽지못하면_세션을남기는지() async throws {
        // given: 공용 와이파이 로그인 페이지처럼 200인데 토큰이 아닌 응답
        StubURLProtocol.reset(reply: .response(status: 200, body: Data("<html>login</html>".utf8)))
        let now = Date(timeIntervalSince1970: 2000)
        let store = InMemorySessionStore(
            session: AuthSession(
                accessToken: "old-token",
                refreshToken: "old-refresh",
                expiresAt: Date(timeIntervalSince1970: 1000)
            )
        )
        let service = WebAuthService(
            configuration: .init(supabaseURL: URL(string: "https://auth.test")!, publishableKey: "pub-key"),
            webSession: StubWebSessionRunner(),
            sessionStore: store,
            urlSession: StubURLProtocol.makeSession(),
            now: { now }
        )

        // when
        let token = try await service.accessToken()

        // then
        #expect(token == "old-token")
        #expect(store.session?.refreshToken == "old-refresh")
    }

    @Test func 갱신이진행중일때_로그아웃하면_갱신응답이와도세션을되살리지않는지() async throws {
        // given
        StubURLProtocol.reset(reply: .held)
        let store = InMemorySessionStore(session: Self.expiredSession)
        let service = Self.refreshingService(store: store)
        let refreshing = Task { try? await service.accessToken() }
        try await Self.waitForRequests(1)

        // when
        try await service.signOut()
        StubURLProtocol.release(status: 200, body: Self.refreshedTokenBody)
        let token = await refreshing.value

        // then
        #expect(token == nil)
        #expect(store.session == nil)
    }

    @Test func 갱신이진행중일때_토큰을또요청하면_갱신요청은한번만나가는지() async throws {
        // given
        StubURLProtocol.reset(reply: .held)
        let store = InMemorySessionStore(session: Self.expiredSession)
        let service = Self.refreshingService(store: store)
        let first = Task { try? await service.accessToken() }
        try await Self.waitForRequests(1)

        // when
        let second = Task { try? await service.accessToken() }
        try await Task.sleep(for: .milliseconds(50))
        StubURLProtocol.release(status: 200, body: Self.refreshedTokenBody)
        let tokens = [await first.value, await second.value]

        // then
        #expect(tokens == ["new-token", "new-token"])
        #expect(StubURLProtocol.requests.count == 1)
    }

    private static let expiredSession = AuthSession(
        accessToken: "old-token",
        refreshToken: "old-refresh",
        expiresAt: Date(timeIntervalSince1970: 1000)
    )

    private static let refreshedTokenBody = Data(
        #"{"access_token":"new-token","refresh_token":"new-refresh","expires_in":3600}"#.utf8
    )

    @MainActor
    private static func refreshingService(store: InMemorySessionStore) -> WebAuthService {
        let now = Date(timeIntervalSince1970: 2000)
        return WebAuthService(
            configuration: .init(supabaseURL: URL(string: "https://auth.test")!, publishableKey: "pub-key"),
            webSession: StubWebSessionRunner(),
            sessionStore: store,
            urlSession: StubURLProtocol.makeSession(),
            now: { now }
        )
    }

    /// 요청이 [count]건 나갈 때까지 기다린다(최대 2초).
    private static func waitForRequests(_ count: Int) async throws {
        for _ in 0..<400 where StubURLProtocol.requests.count < count {
            try await Task.sleep(for: .milliseconds(5))
        }
    }

    @Test func 모든기기로그아웃을확인했을때_signOutEverywhere를호출하면_global로그아웃을보내고세션을지우는지() async throws {
        // given
        StubURLProtocol.reset(reply: .response(status: 204, body: Data()))
        let store = InMemorySessionStore(
            session: AuthSession(accessToken: "acc-123", refreshToken: "ref-456", expiresAt: .distantFuture)
        )
        let service = WebAuthService(
            configuration: .init(supabaseURL: URL(string: "https://auth.test")!, publishableKey: "pub-key"),
            webSession: StubWebSessionRunner(),
            sessionStore: store,
            urlSession: StubURLProtocol.makeSession()
        )

        // when
        try await service.signOutEverywhere()

        // then
        let sent = try #require(StubURLProtocol.requests.first)
        #expect(sent.url?.absoluteString == "https://auth.test/auth/v1/logout?scope=global")
        #expect(sent.httpMethod == "POST")
        #expect(sent.value(forHTTPHeaderField: "Authorization") == "Bearer acc-123")
        #expect(sent.value(forHTTPHeaderField: "apikey") == "pub-key")
        #expect(store.session == nil)
    }

    @Test(arguments: [StubURLProtocol.Reply.failure(.notConnectedToInternet), .response(status: 500, body: Data())])
    func 서버가끊지못했을때_signOutEverywhere를호출하면_실패를올리고이기기세션을남기는지(reply: StubURLProtocol.Reply) async {
        // given: 끊지 못하면 멈추고 이 기기의 세션은 그대로 둔다(ACC-002 규칙 4)
        StubURLProtocol.reset(reply: reply)
        let store = InMemorySessionStore(
            session: AuthSession(accessToken: "acc-123", refreshToken: "ref-456", expiresAt: .distantFuture)
        )
        let service = WebAuthService(
            configuration: .init(supabaseURL: URL(string: "https://auth.test")!, publishableKey: "pub-key"),
            webSession: StubWebSessionRunner(),
            sessionStore: store,
            urlSession: StubURLProtocol.makeSession()
        )

        // when
        var thrown: AuthServiceError?
        do {
            try await service.signOutEverywhere()
        } catch {
            thrown = error
        }

        // then
        #expect(thrown == .unreachable)
        #expect(store.session?.accessToken == "acc-123")
    }

    @Test func 접근토큰이이미거절될때_signOutEverywhere를호출하면_끝난것으로보고세션을지우는지() async throws {
        // given: supabase-js와 같이 401·403·404는 이미 끝난 세션으로 본다
        StubURLProtocol.reset(reply: .response(status: 401, body: Data()))
        let store = InMemorySessionStore(
            session: AuthSession(accessToken: "acc-123", refreshToken: "ref-456", expiresAt: .distantFuture)
        )
        let service = WebAuthService(
            configuration: .init(supabaseURL: URL(string: "https://auth.test")!, publishableKey: "pub-key"),
            webSession: StubWebSessionRunner(),
            sessionStore: store,
            urlSession: StubURLProtocol.makeSession()
        )

        // when
        try await service.signOutEverywhere()

        // then
        #expect(store.session == nil)
    }
}
