import AuthDomain
import Foundation

// Supabase `/auth/v1/token` 교환: PKCE 코드 → 세션, 갱신 토큰 → 새 접근 토큰.
extension WebAuthService {
    private struct TokenResponse: Decodable {
        let accessToken: String
        let refreshToken: String?
        let expiresIn: Double?

        enum CodingKeys: String, CodingKey {
            case accessToken = "access_token"
            case refreshToken = "refresh_token"
            case expiresIn = "expires_in"
        }
    }

    func exchangeCodeForSession(code: String, verifier: String) async -> SignInResult {
        guard var components = URLComponents(
            url: configuration.supabaseURL.appending(path: "auth/v1/token"),
            resolvingAgainstBaseURL: false
        ) else {
            return .failed(reason: .denied)
        }
        components.queryItems = [URLQueryItem(name: "grant_type", value: "pkce")]
        guard let url = components.url else { return .failed(reason: .denied) }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = URLSessionHTTPTransport.defaultTimeout
        request.setValue(configuration.publishableKey, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body = ["auth_code": code, "code_verifier": verifier]
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)

        do {
            let (data, response) = try await urlSession.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                return .failed(reason: .denied)
            }
            let decoded = try JSONDecoder().decode(TokenResponse.self, from: data)
            let expiresIn = decoded.expiresIn ?? 3600
            let session = AuthSession(
                accessToken: decoded.accessToken,
                refreshToken: decoded.refreshToken,
                expiresAt: now().addingTimeInterval(expiresIn)
            )
            sessionGeneration += 1
            // 키체인에 못 쓰면 로그인을 실패로 돌린다. 성공으로 보이고 다음 실행에 세션이 없으면 안 된다(U13-A-11).
            guard persist(session) else {
                unsavedSession = nil
                return .failed(reason: .denied)
            }
            return .success
        } catch let urlError as URLError {
            return .failed(reason: Self.failureReason(for: urlError))
        } catch {
            return .failed(reason: .denied)
        }
    }

    private static let retryableStatuses: Set<Int> = [408, 429]

    func refreshAccessToken(refreshToken: String, fallbackToken: String) async -> String? {
        guard var components = URLComponents(
            url: configuration.supabaseURL.appending(path: "auth/v1/token"),
            resolvingAgainstBaseURL: false
        ) else {
            return nil
        }
        components.queryItems = [URLQueryItem(name: "grant_type", value: "refresh_token")]
        guard let url = components.url else { return nil }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = URLSessionHTTPTransport.defaultTimeout
        request.setValue(configuration.publishableKey, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: ["refresh_token": refreshToken])

        let generation = sessionGeneration
        let result = try? await urlSession.data(for: request)
        // 갱신하는 사이 로그아웃했거나 다시 로그인했다. 늦게 온 응답으로 세션을 바꾸지 않는다.
        guard generation == sessionGeneration else { return currentSession()?.accessToken }
        // 연결 끊김·시간 초과는 일시적이다. 오프라인으로 처리하도록 마지막 토큰을 유지한다.
        guard let (data, response) = result, let http = response as? HTTPURLResponse else { return fallbackToken }

        if (200..<300).contains(http.statusCode) {
            guard let decoded = try? JSONDecoder().decode(TokenResponse.self, from: data) else {
                // 200인데 토큰이 아닌 응답(공용 와이파이 로그인 페이지 등)은 거절이 아니다. 세션을 남긴다.
                return fallbackToken
            }
            let expiresIn = decoded.expiresIn ?? 3600
            let updated = AuthSession(
                accessToken: decoded.accessToken,
                refreshToken: decoded.refreshToken ?? refreshToken,
                expiresAt: now().addingTimeInterval(expiresIn)
            )
            persist(updated)
            return updated.accessToken
        }
        if (400..<500).contains(http.statusCode), !Self.retryableStatuses.contains(http.statusCode) {
            // 갱신 토큰이 만료·거부됐다. 로그인 만료로 본다(ACC-001 규칙 6).
            clearSession()
            return nil
        }
        // 5xx와 요청 제한(429)·시간 초과(408)는 일시적이다. 세션을 남기고 다음 요청 때 다시 갱신한다.
        return fallbackToken
    }
}
