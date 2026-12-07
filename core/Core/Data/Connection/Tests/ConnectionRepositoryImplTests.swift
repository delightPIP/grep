import ConnectionData
import ConnectionDomain
import GrepCore
import GrepCoreTesting
import Testing

/// 연결 API 응답 → 연결 조회·끊기 결과(ACC-002).
@MainActor
struct ConnectionRepositoryImplTests {
    private let transport = FakeHTTPTransport()
    private var repository: ConnectionRepositoryImpl { ConnectionRepositoryImpl(httpTransport: transport) }

    @Test func 연결목록응답이200일때_목록을받으면_주소와연결을돌려주는지() async {
        // given
        let json = #"{"mcpUrl":"https://g/mcp","connections":[{"number":1,"client":"Claude","connectedAt":"2026-11-20T10:00:00+09:00","lastReadAt":null}]}"#
        let result = ListBox()
        let repository = repository

        // when
        let task = Task { result.outcome = await repository.list(accessToken: "tok") }
        await runCurrent()
        transport.respond(json: json)
        await task.value

        // then
        let claude = ConnectionEntry(number: 1, client: "Claude", connectedAt: "2026-11-20T10:00:00+09:00", lastReadAt: nil)
        #expect(result.outcome == .success(ConnectionList(mcpUrl: "https://g/mcp", connections: [claude])))
    }

    @Test func 끊을연결이없을때_연결을끊으면_없음을돌려주는지() async {
        // given
        let result = EndBox()
        let repository = repository

        // when
        let task = Task { result.outcome = await repository.end(number: 9, accessToken: "tok") }
        await runCurrent()
        transport.respond(status: 404, json: #"{"code":"not_found"}"#)
        await task.value

        // then
        #expect(result.outcome == .notFound)
        #expect(transport.requests.first?.path == "/connections/9")
    }
}

/// 조회 결과는 `Sendable`이 아니라 `Task.value`로 꺼낼 수 없어 여기에 받아 둔다.
@MainActor
private final class ListBox {
    var outcome: ConnectionOutcome<ConnectionList> = .cancelled
}

@MainActor
private final class EndBox {
    var outcome: ConnectionOutcome<EndedConnection> = .cancelled
}
