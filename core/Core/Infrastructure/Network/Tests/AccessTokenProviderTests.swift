import NetworkInfrastructure
import NetworkTesting
import Testing

/// 요청 앞에서 접근 토큰을 받는 규칙(ACC-001 규칙 6·7).
@MainActor
struct AccessTokenProviderTests {
    private enum Outcome: Equatable {
        case sent(token: String)
        case expired
        case cancelled
    }

    private let tokens = FakeAccessTokenProvider(token: "tok")

    private func send() async -> Outcome {
        await tokens.withToken(expired: Outcome.expired, cancelled: .cancelled) { .sent(token: $0) }
    }

    @Test func 토큰이있을때_요청하면_그토큰으로요청하는지() async {
        // given
        tokens.token = "tok-2"

        // when
        let outcome = await send()

        // then
        #expect(outcome == .sent(token: "tok-2"))
    }

    @Test func 세션이없을때_요청하면_요청없이만료를돌려주는지() async {
        // given
        tokens.token = nil

        // when
        let outcome = await send()

        // then
        #expect(outcome == .expired)
    }

    @Test func 토큰을받지못할때_요청하면_요청없이만료를돌려주는지() async {
        // given
        tokens.failure = .unavailable

        // when
        let outcome = await send()

        // then
        #expect(outcome == .expired)
    }

    @Test(arguments: ["tok", nil])
    func 토큰을받는사이작업이취소됐을때_요청하면_요청도만료도아닌취소를돌려주는지(token: String?) async {
        // given: 화면을 뗀 뒤 늦게 온 토큰 답으로 만료를 알리면 안 된다
        tokens.token = token
        tokens.onRequest = { withUnsafeCurrentTask { $0?.cancel() } }

        // when
        let outcome = await Task { @MainActor in await send() }.value

        // then
        #expect(outcome == .cancelled)
    }
}
