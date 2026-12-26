import ConnectionDomain
import ConnectionTesting
import Testing

/// AI 도구 연결 UseCase(ACC-002).
@MainActor
struct ConnectionUseCaseTests {
    private let repository = FakeConnectionRepository(
        listOutcome: .success(ConnectionList(mcpUrl: "https://grep.example/mcp", connections: [])),
        endOutcome: .success(EndedConnection(client: "Claude", already: false)),
        notices: [ConnectionNotice(client: "Cursor", reason: .revoked)]
    )

    @Test func 연결이있을때_받고끊고알림을가져가면_저장소의답을돌려주는지() async {
        // given
        let repository = repository

        // when
        let list = await FetchConnectionsUseCaseImpl(repository: repository).execute()
        let ended = await EndConnectionUseCaseImpl(repository: repository).execute(number: 2)
        let notices = await TakeConnectionNoticesUseCaseImpl(repository: repository).execute()

        // then
        #expect(list == .success(ConnectionList(mcpUrl: "https://grep.example/mcp", connections: [])))
        #expect(ended == .success(EndedConnection(client: "Claude", already: false)))
        #expect(repository.endedNumbers == [2])
        #expect(notices == [ConnectionNotice(client: "Cursor", reason: .revoked)])
    }
}
