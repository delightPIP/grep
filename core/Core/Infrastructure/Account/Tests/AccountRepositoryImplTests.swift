import AccountData
import AccountInfrastructure
import CommonDomain
import NetworkInfrastructure
import NetworkTesting
import Testing
import TimeTesting

/// `GET /me` 응답 → 자료 수 조회 결과(ACC-001).
@MainActor
struct AccountRepositoryImplTests {
    private let transport = FakeHTTPTransport()
    private let tokens = FakeAccessTokenProvider(token: "tok")
    private var api: RemoteAPI { RemoteAPI(httpTransport: transport, tokenProvider: tokens) }

    private func load(respond: (FakeHTTPTransport) -> Void) async -> FetchOutcome<Int> {
        let repository = AccountRepositoryImpl(remote: AccountRemoteDataSourceImpl(api: api))
        let result = OutcomeBox()
        let task = Task { result.outcome = await repository.loadItemCount() }
        await runCurrent()
        respond(transport)
        await task.value
        return result.outcome
    }

    @Test func me응답이200일때_자료수를읽으면_자료수를돌려주는지() async {
        // given
        let json = #"{"userId":"u","authProvider":"google","itemCount":34}"#

        // when
        let outcome = await load { $0.respond(json: json) }

        // then
        #expect(outcome == .success(34))
        #expect(transport.requests.first?.path == "/me")
    }

    @Test func me응답이401세션만료일때_자료수를읽으면_세션만료를돌려주는지() async {
        // given
        let json = #"{"code":"session_expired"}"#

        // when
        let outcome = await load { $0.respond(status: 401, json: json) }

        // then
        #expect(outcome == .sessionExpired)
    }

    @Test(arguments: [(401, #"{"code":"unauthorized"}"#), (200, #"{"itemCount":"many"}"#)])
    func me응답이만료가아닌401이거나계약과다를때_자료수를읽으면_만료가아니라실패인지(status: Int, json: String) async {
        // given
        let expected = FetchOutcome<Int>.failed

        // when
        let outcome = await load { $0.respond(status: status, json: json) }

        // then
        #expect(outcome == expected)
    }

    @Test func 서버에닿지못했을때_자료수를읽으면_실패를돌려주는지() async {
        // given
        let error = HTTPTransportError.unreachable

        // when
        let outcome = await load { $0.respond(.failure(error)) }

        // then
        #expect(outcome == .failed)
    }
}

/// 테스트 안에서 조회 결과를 받아 두는 곳. `FetchOutcome`이 `Sendable`이 아니라 `Task.value`로 꺼낼 수 없다.
@MainActor
private final class OutcomeBox {
    var outcome: FetchOutcome<Int> = .cancelled
}
