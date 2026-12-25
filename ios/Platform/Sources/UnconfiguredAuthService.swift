import AuthDomain
import AuthInfrastructure
import Foundation

/// Supabase 설정이 없을 때 사용하는 미설정 인증 서비스.
@MainActor
public final class UnconfiguredAuthService: AuthService {
    public init() {}

    public func signIn(_ provider: AuthProvider) async throws(AuthServiceError) -> SignInResult { .failed(reason: .denied) }
    public func signOut() async throws(AuthServiceError) {}
    public func clearExpiredSession() async throws(AuthServiceError) {}
    public func accessToken() async throws(AuthServiceError) -> String? { nil }
}
