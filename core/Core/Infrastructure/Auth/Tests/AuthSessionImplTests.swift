import AuthDomain
import AuthInfrastructure
import AuthTesting
import NetworkInfrastructure
import Testing
import TimeTesting

/// 플랫폼 로그인 모듈을 세션과 토큰 공급으로 잇는 규칙(ACC-001 규칙 6·7).
@MainActor
struct AuthSessionImplTests {
    private let service = FakeAuthService(token: fakeAccessToken(subject: "user-a"))
    private var sut: AuthSessionImpl { AuthSessionImpl(authService: service) }

    @Test func 로그인창이열렸을때_끝나면_그결과를돌려주는지() async {
        // given
        let sut = sut
        let signIn = Task { @MainActor in await sut.signIn(.github) }
        await runCurrent()

        // when
        service.respond(.failed(reason: .denied))
        let result = await signIn.value

        // then
        #expect(service.signInRequests == [.github])
        #expect(result == .failed(reason: .denied))
    }

    @Test func 로그인모듈을부르지못할때_로그인하면_연결끊김실패인지() async {
        // given
        service.signInError = .unreachable

        // when
        let result = await sut.signIn(.google)

        // then
        #expect(result == .failed(reason: .disconnected))
    }

    @Test func 토큰이있을때_세션과토큰을받으면_같은계정과토큰인지() async throws {
        // given
        let sut = sut

        // when
        let session = await sut.current()
        let token = try await sut.accessToken()

        // then
        #expect(session == SignedInSession(subject: "user-a"))
        #expect(token == fakeAccessToken(subject: "user-a"))
    }

    @Test func 토큰의계정을읽지못할때_세션을받으면_계정없는세션인지() async {
        // given
        service.token = "not-a-jwt"

        // when
        let session = await sut.current()

        // then
        #expect(session == SignedInSession(subject: nil))
    }

    @Test func 세션이없을때_세션과토큰을받으면_둘다없는지() async throws {
        // given
        service.token = nil
        let sut = sut

        // when
        let session = await sut.current()
        let token = try await sut.accessToken()

        // then
        #expect(session == nil)
        #expect(token == nil)
    }

    @Test func 토큰을받지못할때_받으면_세션은없고토큰은오류인지() async {
        // given: 세션이 끝난 것(nil)과 부르지 못한 것(오류)은 모든 기기 로그아웃에서 다르게 알린다
        service.accessTokenError = .unreachable
        let sut = sut

        // when
        let session = await sut.current()

        // then
        #expect(session == nil)
        await #expect(throws: AccessTokenError.unavailable) { try await sut.accessToken() }
    }

    @Test(arguments: [(nil, true, nil), (AuthServiceError.unreachable, false, "tok")] as [(AuthServiceError?, Bool, String?)])
    func 모든기기로그아웃할때_끝내거나못끝내면_끝냈는지를돌려주는지(
        failure: AuthServiceError?, isSignedOut: Bool, tokenAfter: String?
    ) async {
        // given
        service.token = "tok"
        service.signOutError = failure

        // when
        let result = await sut.signOutEverywhere()

        // then
        #expect(result == isSignedOut)
        #expect(service.token == tokenAfter)
    }

    @Test func 세션이있을때_로그아웃하거나만료를지우면_로그인모듈에각각알리는지() async {
        // given
        let sut = sut

        // when
        await sut.signOut()
        await sut.clearExpiredSession()

        // then
        #expect(service.signOutCount == 1)
        #expect(service.clearExpiredSessionCount == 1)
    }
}
