import GrepCore
import GrepCoreTesting
import ItemData
import ItemDomain
import Testing

/// 저장 API 요청 → 저장 결과(ARC-005, COM-001).
@MainActor
struct SaveRepositoryImplTests {
    private let transport = FakeHTTPTransport()

    @Test func 같은링크가있을때_저장하면_이미있다고돌려주고멱등성키를소문자로보내는지() async {
        // given
        let repository = SaveRepositoryImpl(httpTransport: transport)
        let result = SaveBox()

        // when
        let task = Task {
            result.outcome = await repository.save(
                .link(url: "https://example.com"), idempotencyKey: "ABC-1", accessToken: "tok"
            )
        }
        await runCurrent()
        transport.respond(json: #"""
        {"result":"duplicate","item":{"number":5,"kind":"link","title":"자료 5","source":"example.com","status":"ready","tags":[],"savedAt":"2026-11-27T10:00:00+09:00"}}
        """#)
        await task.value

        // then
        guard case .duplicate(let item) = result.outcome else {
            Issue.record("이미 있음이 아님: \(result.outcome)")
            return
        }
        #expect(item.number == 5)
        #expect(transport.requests.first?.path == "/items")
        #expect(transport.requests.first?.headers["Idempotency-Key"] == "abc-1")
    }
}

/// 결과가 `Sendable`이 아니라 `Task.value`로 꺼낼 수 없어 여기에 받아 둔다.
@MainActor
private final class SaveBox {
    var outcome: SaveOutcome = .cancelled
}
