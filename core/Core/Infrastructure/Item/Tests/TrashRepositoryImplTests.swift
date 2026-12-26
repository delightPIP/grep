import ItemData
import ItemDomain
import ItemInfrastructure
import NetworkInfrastructure
import NetworkTesting
import Testing
import TimeTesting

/// 휴지통 API 응답 → 휴지통 결과(ARC-008).
@MainActor
struct TrashRepositoryImplTests {
    private let transport = FakeHTTPTransport()
    private let tokens = FakeAccessTokenProvider(token: "tok")
    private var api: RemoteAPI { RemoteAPI(httpTransport: transport, tokenProvider: tokens) }

    @Test func 버리기응답이200일때_버리면_옮긴자료를돌려주는지() async {
        // given
        let repository = TrashRepositoryImpl(remote: TrashRemoteDataSourceImpl(api: api))
        let result = MoveBox()

        // when
        let task = Task { result.outcome = await repository.trash(numbers: [5]) }
        await runCurrent()
        transport.respond(json: #"{"items":[{"number":5,"title":"자료 5"}]}"#)
        await task.value

        // then
        #expect(result.outcome == .moved([ItemRef(number: 5, title: "자료 5")]))
        #expect(transport.requests.first?.path == "/items/trash")
    }

    @Test func 없는번호가있을때_되살리면_없는번호를돌려주는지() async {
        // given
        let repository = TrashRepositoryImpl(remote: TrashRemoteDataSourceImpl(api: api))
        let result = MoveBox()

        // when
        let task = Task { result.outcome = await repository.restore(numbers: [9]) }
        await runCurrent()
        transport.respond(status: 404, json: #"{"numbers":[9]}"#)
        await task.value

        // then
        #expect(result.outcome == .notFound(numbers: [9]))
        #expect(transport.requests.first?.path == "/items/restore")
    }
}

/// 결과가 `Sendable`이 아니라 `Task.value`로 꺼낼 수 없어 여기에 받아 둔다.
@MainActor
private final class MoveBox {
    var outcome: TrashMoveOutcome = .cancelled
}
