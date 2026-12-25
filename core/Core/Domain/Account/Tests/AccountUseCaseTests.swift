import AccountDomain
import AccountTesting
import AuthDomain
import AuthTesting
import CommonDomain
import ConnectionDomain
import ConnectionTesting
import Testing

/// 계정·설정 UseCase(ACC-001, ACC-002).
@MainActor
struct AccountUseCaseTests {
    private let connections = FakeConnectionRepository()
    private let session = FakeAuthSession(current: SignedInSession(subject: "user-a"))
    private var signOutEverywhere: SignOutEverywhereUseCaseImpl {
        SignOutEverywhereUseCaseImpl(connections: connections, session: session)
    }

    @Test(arguments: [ConnectionOutcome<Int>.success(2), .notFound])
    func 연결을모두끊었을때_모든기기로그아웃하면_세션까지끝내는지(revoked: ConnectionOutcome<Int>) async {
        // given
        connections.revokeAllOutcome = revoked
        let sut = signOutEverywhere

        // when
        let outcome = await sut.execute()

        // then
        #expect(outcome == .success)
        #expect(session.signOutEverywhereCount == 1)
    }

    @Test(arguments: [
        (ConnectionOutcome<Int>.failed(.timedOut), SignOutEverywhereOutcome.failed(.timedOut)),
        (.sessionExpired, .sessionExpired), (.cancelled, .cancelled),
    ])
    func 연결을끊지못했을때_모든기기로그아웃하면_세션을남기고이유를돌려주는지(
        revoked: ConnectionOutcome<Int>, expected: SignOutEverywhereOutcome
    ) async {
        // given: 끊지 못한 AI 도구가 남은 채 로그아웃하면 사용자는 다 끊긴 줄 안다(ACC-002 규칙 4)
        connections.revokeAllOutcome = revoked
        let sut = signOutEverywhere

        // when
        let outcome = await sut.execute()

        // then
        #expect(outcome == expected)
        #expect(session.signOutEverywhereCount == 0)
    }

    @Test func 세션을끝내지못할때_모든기기로그아웃하면_연결끊김으로실패하는지() async {
        // given
        session.canSignOutEverywhere = false
        let sut = signOutEverywhere

        // when
        let outcome = await sut.execute()

        // then
        #expect(outcome == .failed(.disconnected))
    }

    @Test func 연결을끊는사이취소됐을때_모든기기로그아웃하면_세션을끝내지않는지() async {
        // given: 화면을 뗀 뒤에는 이어 하지 않는다
        connections.onRevokeAll = { withUnsafeCurrentTask { $0?.cancel() } }
        let sut = signOutEverywhere

        // when
        let outcome = await Task { @MainActor in await sut.execute() }.value

        // then
        #expect(outcome == .cancelled)
        #expect(session.signOutEverywhereCount == 0)
    }

    @Test func 로그인했을때_자료수와설정을받으면_저장소의답을돌려주는지() async {
        // given
        let settings = FakeSettingsRepository()
        let account = SettingsAccount(authProvider: .github, itemCount: 34)
        let entry = ConnectionEntry(number: 1, client: "Claude", connectedAt: "2026-11-20T10:00:00+09:00", lastReadAt: nil)
        settings.accountOutcome = .success(account)
        settings.connectionsOutcome = .success([entry])

        // when
        let count = await FetchItemCountUseCaseImpl(repository: FakeAccountRepository(itemCountOutcome: .success(34))).execute()
        let fetched = await FetchSettingsAccountUseCaseImpl(repository: settings).execute()
        let connections = await FetchSettingsConnectionsUseCaseImpl(repository: settings).execute()

        // then
        #expect(count == .success(34))
        #expect(fetched == .success(account))
        #expect(connections == .success([entry]))
    }
}
