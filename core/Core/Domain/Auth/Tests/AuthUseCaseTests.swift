import AuthDomain
import AuthTesting
import Testing

/// 로그인·로그아웃·세션 UseCase(ACC-001).
@MainActor
struct AuthUseCaseTests {
    private let session = FakeAuthSession(current: SignedInSession(subject: "user-a"))

    @Test func 로그인방식을고를때_로그인하면_그방식으로하고결과를돌려주는지() async {
        // given
        session.signInResult = .failed(reason: .denied)
        let sut = SignInUseCaseImpl(session: session)

        // when
        let result = await sut.execute(.github)

        // then
        #expect(result == .failed(reason: .denied))
        #expect(session.signInProviders == [.github])
    }

    @Test func 로그인했을때_세션을받으면_계정을돌려주는지() async {
        // given
        let sut = FetchSessionUseCaseImpl(session: session)

        // when
        let current = await sut.execute()

        // then
        #expect(current == SignedInSession(subject: "user-a"))
    }

    @Test func 세션이있을때_로그아웃하거나만료를지우면_각각세션에알리는지() async {
        // given
        let session = session

        // when
        await SignOutUseCaseImpl(session: session).execute()
        await ClearExpiredSessionUseCaseImpl(session: session).execute()

        // then
        #expect(session.signOutCount == 1)
        #expect(session.clearExpiredSessionCount == 1)
    }
}
