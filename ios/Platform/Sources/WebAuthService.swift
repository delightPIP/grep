import AuthDomain
import AuthenticationServices
import AuthInfrastructure
import Foundation
import os

/// `ASWebAuthenticationSession` + PKCE로 구현한 iOS `AuthService`(ACC-001).
/// Supabase Auth REST API(`/auth/v1/authorize`, `/auth/v1/token`)만 부른다(ADR-BCK-006).
@MainActor
public final class WebAuthService: AuthService {
    public struct Configuration: Equatable, Sendable {
        public let supabaseURL: URL
        public let publishableKey: String
        public let callbackScheme: String

        public init(supabaseURL: URL, publishableKey: String, callbackScheme: String = "grep") {
            self.supabaseURL = supabaseURL
            self.publishableKey = publishableKey
            self.callbackScheme = callbackScheme
        }

        /// Info.plist의 `SUPABASE_URL`·`SUPABASE_PUBLISHABLE_KEY`(Config/App.xcconfig → Secrets.xcconfig).
        /// 비밀값 없이 빌드해 비어 있으면 nil.
        public init?(infoDictionary info: [String: Any]) {
            guard let urlString = info["SUPABASE_URL"] as? String, !urlString.isEmpty,
                  let url = URL(string: urlString), url.scheme != nil,
                  let key = info["SUPABASE_PUBLISHABLE_KEY"] as? String, !key.isEmpty else { return nil }
            self.init(supabaseURL: url, publishableKey: key)
        }
    }

    private static let refreshLeeway: TimeInterval = 30
    private static let logger = Logger(subsystem: "com.unwrap.grep", category: "auth")
    private static let successStatuses = 200..<300
    /// 로그아웃 요청에서 이미 끝난 세션으로 보는 응답(supabase-js `signOut`과 같음).
    private static let endedSessionStatuses: Set<Int> = [401, 403, 404]

    let configuration: Configuration
    private let webSession: any AuthWebSessionRunner
    let sessionStore: any AuthSessionStore
    let urlSession: URLSession
    let now: @MainActor () -> Date
    private var inFlightSignIn: Task<SignInResult, Never>?
    /// 진행 중인 갱신. 갱신 요청은 한 번에 하나만 보내고 나머지는 그 결과를 기다린다.
    private var inFlightRefresh: Task<String?, Never>?
    /// 로그인·로그아웃마다 올린다. 그 전에 시작한 갱신의 응답은 버린다.
    var sessionGeneration = 0
    /// 갱신한 세션을 키체인에 쓰지 못했을 때 이번 실행 동안 들고 있는 세션.
    /// 버리면 회전된 옛 갱신 토큰으로 다시 갱신해 세션이 끊길 수 있다(U13-A-11).
    var unsavedSession: AuthSession?

    func currentSession() -> AuthSession? {
        unsavedSession ?? sessionStore.load()
    }

    func clearSession() {
        unsavedSession = nil
        sessionStore.clear()
    }

    /// 키체인에 쓴다. 못 쓰면 이번 실행 동안 들고 있고 false를 돌려준다.
    @discardableResult
    func persist(_ session: AuthSession) -> Bool {
        do {
            try sessionStore.save(session)
            unsavedSession = nil
            return true
        } catch {
            Self.logger.error("세션 저장 실패: \(error.status, privacy: .public)")
            unsavedSession = session
            return false
        }
    }

    public init(
        configuration: Configuration,
        webSession: any AuthWebSessionRunner = ASWebAuthSessionRunner(),
        sessionStore: any AuthSessionStore = KeychainSessionStore(),
        urlSession: URLSession = .shared,
        now: @escaping @MainActor () -> Date = Date.init
    ) {
        self.configuration = configuration
        self.webSession = webSession
        self.sessionStore = sessionStore
        self.urlSession = urlSession
        self.now = now
    }

    public func signIn(_ provider: AuthProvider) async throws(AuthServiceError) -> SignInResult {
        // ACC-001 규칙 9: 로그인 창이 열려 있으면 하나 더 띄우지 않고 진행 중인 결과를 기다린다.
        if let existing = inFlightSignIn {
            return await existing.value
        }

        let task = Task { @MainActor [weak self] () -> SignInResult in
            guard let self else { return .cancelled }
            defer { self.inFlightSignIn = nil }
            return await self.performSignIn(provider)
        }
        inFlightSignIn = task
        return await task.value
    }

    public func signOut() async throws(AuthServiceError) {
        sessionGeneration += 1
        clearSession()
    }

    public func clearExpiredSession() async throws(AuthServiceError) {
        sessionGeneration += 1
        clearSession()
    }

    /// ACC-002 규칙 4·5: 서버의 모든 갱신 토큰을 끊은 뒤에 이 기기를 로그아웃한다(웹 `signOut({ scope: "global" })`과 같음).
    /// 끊지 못하면 이 기기 세션을 그대로 두고 실패를 올려, 다시 칠 수 있게 한다.
    /// 다른 기기는 접근 토큰이 만료될 때(최대 1시간) 로그아웃된다.
    public func signOutEverywhere() async throws(AuthServiceError) {
        guard let session = currentSession() else {
            sessionGeneration += 1
            clearSession()
            return
        }
        guard var components = URLComponents(
            url: configuration.supabaseURL.appending(path: "auth/v1/logout"),
            resolvingAgainstBaseURL: false
        ) else {
            throw .unreachable
        }
        components.queryItems = [URLQueryItem(name: "scope", value: "global")]
        guard let url = components.url else { throw .unreachable }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = URLSessionHTTPTransport.defaultTimeout
        request.setValue(configuration.publishableKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(session.accessToken)", forHTTPHeaderField: "Authorization")
        let reply = try? await urlSession.data(for: request)
        guard let status = (reply?.1 as? HTTPURLResponse)?.statusCode,
              Self.successStatuses.contains(status) || Self.endedSessionStatuses.contains(status) else {
            throw .unreachable
        }
        sessionGeneration += 1
        clearSession()
    }

    public func accessToken() async throws(AuthServiceError) -> String? {
        guard let session = currentSession() else { return nil }
        if session.expiresAt > now().addingTimeInterval(Self.refreshLeeway) {
            return session.accessToken
        }
        guard let refreshToken = session.refreshToken, !refreshToken.isEmpty else {
            clearSession()
            return nil
        }
        if let existing = inFlightRefresh {
            return await existing.value
        }
        let task = Task { @MainActor [weak self] () -> String? in
            guard let self else { return nil }
            defer { self.inFlightRefresh = nil }
            return await self.refreshAccessToken(refreshToken: refreshToken, fallbackToken: session.accessToken)
        }
        inFlightRefresh = task
        return await task.value
    }

    private func performSignIn(_ provider: AuthProvider) async -> SignInResult {
        let verifier = AuthPKCE.generateCodeVerifier()
        let challenge = AuthPKCE.codeChallenge(for: verifier)
        guard let authorizeURL = buildAuthorizeURL(provider: provider, challenge: challenge) else {
            return .failed(reason: .denied)
        }

        let callbackURL: URL
        do {
            callbackURL = try await webSession.authenticate(
                url: authorizeURL,
                callbackScheme: configuration.callbackScheme
            )
        } catch let authError as ASWebAuthenticationSessionError where authError.code == .canceledLogin {
            return .cancelled
        } catch let urlError as URLError {
            return .failed(reason: Self.failureReason(for: urlError))
        } catch {
            return .failed(reason: .denied)
        }

        let params = Self.parseCallbackParams(from: callbackURL)
        if params["error"] == "access_denied" {
            // ACC-001 비고: 동의 화면에서 취소·거부를 누르면 로그인 취소로 본다.
            return .cancelled
        }
        if params["error"] != nil {
            return .failed(reason: .denied)
        }
        guard let code = params["code"], !code.isEmpty else {
            return .failed(reason: .denied)
        }

        return await exchangeCodeForSession(code: code, verifier: verifier)
    }

    private func buildAuthorizeURL(provider: AuthProvider, challenge: String) -> URL? {
        guard var components = URLComponents(
            url: configuration.supabaseURL.appending(path: "auth/v1/authorize"),
            resolvingAgainstBaseURL: false
        ) else {
            return nil
        }
        var items = [
            URLQueryItem(name: "provider", value: provider.rawValue),
            URLQueryItem(name: "redirect_to", value: "\(configuration.callbackScheme)://auth-callback"),
            URLQueryItem(name: "code_challenge", value: challenge),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
        ]
        if provider == .google {
            items.append(URLQueryItem(name: "prompt", value: "select_account"))
        }
        components.queryItems = items
        return components.url
    }

    static func failureReason(for error: URLError) -> SignInFailureReason {
        switch error.code {
        case .timedOut:
            return .timedOut
        case .notConnectedToInternet, .networkConnectionLost, .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed:
            return .disconnected
        default:
            return .denied
        }
    }

    private static func parseCallbackParams(from url: URL) -> [String: String] {
        var result: [String: String] = [:]
        if let components = URLComponents(url: url, resolvingAgainstBaseURL: false) {
            for item in components.queryItems ?? [] {
                result[item.name] = item.value ?? ""
            }
            if let fragment = components.fragment, !fragment.isEmpty {
                var fragmentComponents = URLComponents()
                fragmentComponents.query = fragment
                for item in fragmentComponents.queryItems ?? [] {
                    result[item.name] = item.value ?? ""
                }
            }
        }
        return result
    }
}
