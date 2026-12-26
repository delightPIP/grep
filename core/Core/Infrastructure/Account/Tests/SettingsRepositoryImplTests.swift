import AccountData
import AccountDomain
import AccountInfrastructure
import CommonDomain
import ConnectionData
import ConnectionDomain
import ConnectionInfrastructure
import NetworkInfrastructure
import NetworkTesting
import Testing

/// 설정 탭의 계정 칸과 AI 도구 연결(#168, ACC-002).
@MainActor
struct SettingsRepositoryImplTests {
    private let transport = FakeHTTPTransport()
    private let tokens = FakeAccessTokenProvider(token: "tok")
    private var api: RemoteAPI { RemoteAPI(httpTransport: transport, tokenProvider: tokens) }
    private var repository: SettingsRepositoryImpl {
        SettingsRepositoryImpl(
            remote: AccountRemoteDataSourceImpl(api: api),
            connectionRepository: ConnectionRepositoryImpl(remote: ConnectionRemoteDataSourceImpl(api: api))
        )
    }

    @Test func 로그인했을때_계정칸을받으면_로그인방식과자료수를돌려주는지() async {
        // given
        let repository = repository

        // when
        let outcome = await transport.exchange(.json(#"{"userId":"u","authProvider":"github","itemCount":34}"#)) {
            await repository.account()
        }

        // then
        #expect(transport.requests.map(\.path) == ["/me"])
        #expect(transport.requests.first?.headers["Authorization"] == "Bearer tok")
        #expect(outcome == .success(SettingsAccount(authProvider: .github, itemCount: 34)))
    }

    @Test func 연결이있을때_연결을받으면_연결목록만돌려주는지() async {
        // given
        let repository = repository
        let json = #"{"mcpUrl":"https://grep.example/mcp","connections":["#
            + #"{"number":1,"client":"Claude","connectedAt":"2026-11-20T10:00:00+09:00","lastReadAt":null}]}"#

        // when
        let outcome = await transport.exchange(.json(json)) { await repository.connections() }

        // then
        #expect(transport.requests.map(\.path) == ["/connections"])
        #expect(outcome == .success([
            ConnectionEntry(number: 1, client: "Claude", connectedAt: "2026-11-20T10:00:00+09:00", lastReadAt: nil),
        ]))
    }

    @Test(arguments: [
        (FakeHTTPTransport.Reply.json(#"{"code":"session_expired"}"#, status: 401), FetchOutcome<SettingsAccount>.sessionExpired),
        (.failure(.unreachable), .failed),
    ])
    func 계정칸을받지못할때_부르면_만료와실패를나누는지(
        reply: FakeHTTPTransport.Reply, expected: FetchOutcome<SettingsAccount>
    ) async {
        // given
        let repository = repository

        // when
        let outcome = await transport.exchange(reply) { await repository.account() }

        // then
        #expect(outcome == expected)
    }

    @Test func 로그인하지않았을때_설정을받으면_요청없이세션만료인지() async {
        // given
        let repository = repository
        let count = AccountRepositoryImpl(remote: AccountRemoteDataSourceImpl(api: api))
        tokens.token = nil

        // when
        let account = await repository.account()
        let connections = await repository.connections()
        let itemCount = await count.loadItemCount()

        // then
        #expect(account == .sessionExpired)
        #expect(connections == .sessionExpired)
        #expect(itemCount == .sessionExpired)
        #expect(transport.requests.isEmpty)
    }
}
