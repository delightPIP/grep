import AccountDomain
import AccountTesting
import CommonData
import CommonDomain
import ConnectionDomain
import ConnectionTesting
import Testing

@testable import AccountData

/// 계정 DataSource와 연결 Repository → 자료 수·설정 칸(ACC-001, ACC-002, #168).
@MainActor
struct SettingsRepositoryImplTests {
    private let remote = FakeAccountRemoteDataSource()
    private let connections = FakeConnectionRepository()
    private var repository: SettingsRepositoryImpl { SettingsRepositoryImpl(remote: remote, connectionRepository: connections) }

    @Test(arguments: [
        ("github", .success(SettingsAccount(authProvider: .github, itemCount: 34))), ("apple", .failed), (nil, .failed),
    ] as [(String?, FetchOutcome<SettingsAccount>)])
    func 로그인방식이올때_계정칸을받으면_아는방식만돌려주는지(provider: String?, expected: FetchOutcome<SettingsAccount>) async {
        // given
        remote.mes.answer = { _ in .success(MeDTO(itemCount: 34, authProvider: provider)) }

        // when
        let account = await repository.account()
        let itemCount = await AccountRepositoryImpl(remote: remote).loadItemCount()

        // then: 자료 수는 로그인 방식을 몰라도 쓴다
        #expect(account == expected)
        #expect(itemCount == .success(34))
    }

    @Test(arguments: [
        (ConnectionOutcome<ConnectionList>.success(ConnectionList(mcpUrl: "https://g/mcp", connections: [])), FetchOutcome<[ConnectionEntry]>.success([])),
        (.notFound, .failed),
        (.failed(.timedOut), .failed),
        (.sessionExpired, .sessionExpired),
        (.cancelled, .cancelled),
    ])
    func 연결결과가올때_설정의연결을받으면_실패이유를합치는지(
        outcome: ConnectionOutcome<ConnectionList>, expected: FetchOutcome<[ConnectionEntry]>
    ) async {
        // given
        connections.listOutcome = outcome

        // when
        let received = await repository.connections()

        // then
        #expect(received == expected)
    }
}
