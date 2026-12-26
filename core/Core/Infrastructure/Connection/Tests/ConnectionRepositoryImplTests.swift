import ConnectionData
import ConnectionDomain
import ConnectionInfrastructure
import NetworkInfrastructure
import NetworkTesting
import Testing
import TimeTesting

/// 연결 API 응답 → 연결 조회·끊기 결과(ACC-002).
@MainActor
struct ConnectionRepositoryImplTests {
    private let transport = FakeHTTPTransport()
    private let tokens = FakeAccessTokenProvider(token: "tok")
    private var api: RemoteAPI { RemoteAPI(httpTransport: transport, tokenProvider: tokens) }
    private var repository: ConnectionRepositoryImpl { ConnectionRepositoryImpl(remote: ConnectionRemoteDataSourceImpl(api: api)) }

    @Test func 연결목록응답이200일때_목록을받으면_주소와연결을돌려주는지() async {
        // given
        let json = #"{"mcpUrl":"https://g/mcp","connections":[{"number":1,"client":"Claude","connectedAt":"2026-11-20T10:00:00+09:00","lastReadAt":null}]}"#
        let result = ListBox()
        let repository = repository

        // when
        let task = Task { result.outcome = await repository.list() }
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
        let task = Task { result.outcome = await repository.end(number: 9) }
        await runCurrent()
        transport.respond(status: 404, json: #"{"code":"not_found"}"#)
        await task.value

        // then
        #expect(result.outcome == .notFound)
        #expect(transport.requests.first?.path == "/connections/9")
    }

    // MARK: 끊김 알림(ACC-002 규칙 11, ADR-0030)

    /// 알림을 받기 시작하고 요청이 나갈 때까지 기다린다.
    private func startTakingNotices(into result: NoticesBox) async -> Task<Void, Never> {
        let repository = repository
        let task = Task { result.notices = await repository.takeNotices() }
        await runCurrent()
        return task
    }

    private func noticesRequest(seen: String) -> HTTPRequest {
        HTTPRequest(
            method: .post,
            path: "/connections/notices",
            headers: ["Authorization": "Bearer tok", "Content-Type": "application/json"],
            body: #"{"seen":\#(seen)}"#
        )
    }

    @Test func 끊긴연결이있을때_알림을받으면_확인응답을기다리지않고돌려주며읽은번호를알리는지() async {
        // given
        let result = NoticesBox()
        let task = await startTakingNotices(into: result)

        // when
        transport.respond(json: #"{"ended":[{"number":2,"client":"Claude","reason":"expired"},{"number":5,"client":"Cursor","reason":"revoked"}]}"#)
        await task.value
        await runCurrent()

        // then
        #expect(result.notices == [
            ConnectionNotice(client: "Claude", reason: .expired),
            ConnectionNotice(client: "Cursor", reason: .revoked),
        ])
        #expect(transport.requests == [noticesRequest(seen: "[]"), noticesRequest(seen: "[2,5]")])
    }

    @Test func 응답을읽을수없을때_알림을받으면_읽었다고알리지않아다음에다시받는지() async {
        // given
        let result = NoticesBox()
        let task = await startTakingNotices(into: result)

        // when
        transport.respond(json: #"{"ended":[{"number":2,"cli"#)
        await task.value
        await runCurrent()

        // then
        #expect(result.notices.isEmpty)
        #expect(transport.requests == [noticesRequest(seen: "[]")])
    }

    @Test func 알림을기다리던화면이떨어졌을때_응답이오면_읽었다고알리지않는지() async {
        // given
        let result = NoticesBox()
        let task = await startTakingNotices(into: result)

        // when
        transport.respond(json: #"{"ended":[{"number":2,"client":"Claude","reason":"expired"}]}"#)
        task.cancel()
        await task.value
        await runCurrent()

        // then
        #expect(result.notices.isEmpty)
        #expect(transport.requests == [noticesRequest(seen: "[]")])
    }

    @Test func 끊긴연결이없을때_알림을받으면_확인을보내지않는지() async {
        // given
        let result = NoticesBox()
        let task = await startTakingNotices(into: result)

        // when
        transport.respond(json: #"{"ended":[]}"#)
        await task.value
        await runCurrent()

        // then
        #expect(result.notices.isEmpty)
        #expect(transport.requests == [noticesRequest(seen: "[]")])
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

@MainActor
private final class NoticesBox {
    var notices: [ConnectionNotice] = []
}
