import NetworkInfrastructure
import TimeTesting

public extension FakeHTTPTransport {
    /// 서버가 줄 응답 하나.
    struct Reply: Sendable {
        let result: Result<HTTPResponse, HTTPTransportError>

        public static func json(_ json: String, status: Int = 200) -> Reply {
            Reply(result: .success(HTTPResponse(status: status, body: Array(json.utf8))))
        }

        public static func failure(_ error: HTTPTransportError) -> Reply {
            Reply(result: .failure(error))
        }
    }

    /// [call]을 시작하고 요청이 나갈 때마다 [replies]를 차례로 준 뒤 결과를 돌려준다.
    /// Repository 결과가 `Sendable`이 아니라 `Task.value`로 꺼낼 수 없어 상자에 받아 둔다.
    @discardableResult
    func exchange<Outcome>(_ replies: Reply..., with call: @escaping @MainActor () async -> Outcome) async -> Outcome? {
        let box = ExchangeBox<Outcome>()
        let task = Task { @MainActor in box.outcome = await call() }
        for reply in replies {
            await runCurrent()
            respond(reply.result)
        }
        await task.value
        return box.outcome
    }
}

@MainActor
private final class ExchangeBox<Outcome> {
    var outcome: Outcome?
}
