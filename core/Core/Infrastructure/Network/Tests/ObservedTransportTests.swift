import NetworkInfrastructure
import NetworkTesting
import Testing
import TimeTesting

/// 연결 끊김 표시(COM-010)가 보는 신호 하나를 확인한다.
@MainActor
struct ObservedTransportTests {
    private let base = FakeHTTPTransport()
    private let transport: ObservedTransport

    init() {
        transport = ObservedTransport(base: base)
    }

    @Test(arguments: [200, 404, 503])
    func 서버가답했을때_요청을보내면_상태코드와상관없이닿은것으로알리는지(status: Int) async throws {
        // given
        var observed: [Bool] = []
        transport.onReachabilityObserved = { observed.append($0) }

        // when
        let sending = Task { try await transport.send(HTTPRequest(method: .get, path: "/me")) }
        await runCurrent()
        base.respond(status: status, json: "{}")
        let response = try await sending.value

        // then
        #expect(response.status == status)
        #expect(observed == [true])
    }

    @Test(arguments: [(HTTPTransportError.unreachable, [false]), (.timedOut, []), (.cancelled, [])])
    func 답을받지못했을때_요청을보내면_연결끊김만닿지못한것으로알리는지(
        error: HTTPTransportError, expected: [Bool]
    ) async {
        // given
        var observed: [Bool] = []
        transport.onReachabilityObserved = { observed.append($0) }

        // when
        let sending = Task { try await transport.send(HTTPRequest(method: .get, path: "/me")) }
        await runCurrent()
        base.respond(.failure(error))
        let result = await sending.result

        // then
        #expect(throws: error) { try result.get() }
        #expect(observed == expected)
    }

    @Test func 연결이끊겼을때_연결을확인하면_health로묻고결과를알리는지() async {
        // given
        var observed: [Bool] = []
        transport.onReachabilityObserved = { observed.append($0) }
        let source: any ReachabilitySource = transport

        // when
        let checking = Task { await source.checkReachability() }
        await runCurrent()
        base.respond(status: 200, json: "{}")
        await checking.value

        // then
        #expect(base.requests == [HTTPRequest(method: .get, path: "/health")])
        #expect(observed == [true])
    }
}
