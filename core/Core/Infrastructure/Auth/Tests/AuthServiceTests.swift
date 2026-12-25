import AuthDomain
import AuthInfrastructure
import Testing

@MainActor
struct AuthServiceTests {
    @Test func 모든기기로그아웃을구현하지않았을때_모든기기를로그아웃하면_이기기세션을끝내는지() async throws {
        // given
        let service = MinimalAuthService()

        // when
        try await service.signOutEverywhere()

        // then
        #expect(service.signOutCount == 1)
    }

    @Test func 셸이응답을만들지못했을때_전송오류로바꾸면_닿지못한것으로보는지() {
        // given
        let message = "boom"

        // when
        let error = AuthServiceError.transport(message)

        // then
        #expect(error == .unreachable)
    }
}

/// 꼭 구현해야 하는 것만 구현한 플랫폼.
@MainActor
private final class MinimalAuthService: AuthService {
    private(set) var signOutCount = 0

    func signIn(_ provider: AuthProvider) async throws(AuthServiceError) -> SignInResult { .cancelled }
    func signOut() async throws(AuthServiceError) { signOutCount += 1 }
    func clearExpiredSession() async throws(AuthServiceError) {}
    func accessToken() async throws(AuthServiceError) -> String? { nil }
}
