import AuthDomain
import NetworkInfrastructure

/// 플랫폼 로그인 모듈(`AuthService`)로 세션과 토큰 공급을 함께 구현한다.
/// 접근 토큰은 여기와 Repository 사이에서만 오간다. 화면은 `SignedInSession`만 받는다(ADR-0029).
@MainActor
public final class AuthSessionImpl: AuthSession, AccessTokenProvider {
    private let authService: any AuthService

    public init(authService: any AuthService) {
        self.authService = authService
    }

    public func signIn(_ provider: AuthProvider) async -> SignInResult {
        (try? await authService.signIn(provider)) ?? .failed(reason: .disconnected)
    }

    public func signOut() async {
        try? await authService.signOut()
    }

    public func signOutEverywhere() async -> Bool {
        do {
            try await authService.signOutEverywhere()
            return true
        } catch {
            return false
        }
    }

    public func clearExpiredSession() async {
        try? await authService.clearExpiredSession()
    }

    public func current() async -> SignedInSession? {
        guard let token = try? await authService.accessToken() else { return nil }
        return SignedInSession(subject: AccessTokenSubject.read(from: token))
    }

    public func accessToken() async throws(AccessTokenError) -> String? {
        do {
            return try await authService.accessToken()
        } catch {
            throw .unavailable
        }
    }
}
