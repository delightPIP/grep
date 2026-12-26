import CommonDomain
import ConnectionData
import ConnectionDomain
import ConnectionInfrastructure
import NetworkInfrastructure
import NetworkTesting
import Testing

/// AI 도구 연결 요청의 경로와 응답 해석(ACC-002).
@MainActor
struct ConnectionRequestTests {
    private let transport = FakeHTTPTransport()
    private let tokens = FakeAccessTokenProvider(token: "tok")
    private var api: RemoteAPI { RemoteAPI(httpTransport: transport, tokenProvider: tokens) }
    private var repository: ConnectionRepositoryImpl { ConnectionRepositoryImpl(remote: ConnectionRemoteDataSourceImpl(api: api)) }

    @Test func 연결이여럿일때_목록을받으면_마지막읽은시각까지돌려주는지() async {
        // given
        let repository = repository
        let json = #"{"mcpUrl":"https://grep.example/mcp","connections":["#
            + #"{"number":1,"client":"Claude","connectedAt":"2026-11-20T10:00:00+09:00","lastReadAt":null},"#
            + #"{"number":2,"client":"Cursor","connectedAt":"2026-11-21T10:00:00+09:00","lastReadAt":"2026-11-27T09:00:00+09:00"}]}"#

        // when
        let outcome = await transport.exchange(.json(json)) { await repository.list() }

        // then
        #expect(transport.requests.last?.path == "/connections")
        #expect(outcome == .success(ConnectionList(mcpUrl: "https://grep.example/mcp", connections: [
            ConnectionEntry(number: 1, client: "Claude", connectedAt: "2026-11-20T10:00:00+09:00", lastReadAt: nil),
            ConnectionEntry(
                number: 2, client: "Cursor", connectedAt: "2026-11-21T10:00:00+09:00",
                lastReadAt: "2026-11-27T09:00:00+09:00"
            ),
        ])))
    }

    @Test(arguments: [("ended", false), ("alreadyEnded", true)])
    func 연결이있을때_끊으면_이미끊겼는지를나눠돌려주는지(result: String, already: Bool) async {
        // given
        let repository = repository

        // when
        let outcome = await transport.exchange(.json(#"{"result":"\#(result)","client":"Cursor"}"#)) {
            await repository.end(number: 2)
        }

        // then
        #expect(outcome == .success(EndedConnection(client: "Cursor", already: already)))
        #expect(transport.requests.last?.method == .delete)
        #expect(transport.requests.last?.path == "/connections/2")
    }

    @Test func 로그인하지않았을때_연결을부르면_요청없이세션만료인지() async {
        // given
        let repository = repository
        tokens.token = nil

        // when
        let list = await repository.list()
        let ended = await repository.end(number: 1)
        let notices = await repository.takeNotices()
        let revoked = await repository.revokeAll()

        // then
        #expect(list == .sessionExpired)
        #expect(ended == .sessionExpired)
        #expect(notices.isEmpty)
        #expect(revoked == .sessionExpired)
        #expect(transport.requests.isEmpty)
    }

    /// ACC-002 규칙 4: 끊지 못한 것을 만료로 보이지 않는다. 사용자가 다시 칠 수 있게 실패로 알린다.
    @Test func 토큰을받지못했을때_모두끊으면_세션만료가아니라연결끊김실패인지() async {
        // given
        let repository = repository
        tokens.failure = .unavailable

        // when
        let outcome = await repository.revokeAll()

        // then
        #expect(outcome == .failed(.disconnected))
        #expect(transport.requests.isEmpty)
    }
}
