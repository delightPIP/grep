import ItemData
import ItemDomain
import ItemInfrastructure
import NetworkInfrastructure
import NetworkTesting
import Testing
import TimeTesting

/// 자세히 보기·고치기 API 응답 → 자료 결과(ARC-011, ARC-002·004).
@MainActor
struct ItemRepositoryImplTests {
    private let transport = FakeHTTPTransport()
    private let tokens = FakeAccessTokenProvider(token: "tok")
    private var api: RemoteAPI { RemoteAPI(httpTransport: transport, tokenProvider: tokens) }

    @Test func 자세히보기응답이404일때_보면_친번호를없는번호로돌려주는지() async {
        // given
        let repository = ItemRepositoryImpl(remote: ItemRemoteDataSourceImpl(api: api))
        let result = DetailBox()

        // when
        let task = Task { result.outcome = await repository.detail(number: 7) }
        await runCurrent()
        transport.respond(status: 404, json: "{}")
        await task.value

        // then
        #expect(result.outcome == .notFound(numbers: [7]))
        #expect(transport.requests.first?.path == "/items/7")
    }

    @Test func 고치기응답이404일때_고치면_없다고돌려주는지() async {
        // given
        let repository = ItemRepositoryImpl(remote: ItemRemoteDataSourceImpl(api: api))
        let result = ReviseBox()

        // when
        let task = Task {
            result.outcome = await repository.revise(
                number: 3, title: nil, summary: nil, removeTags: ["읽을거리"]
            )
        }
        await runCurrent()
        transport.respond(status: 404, json: "{}")
        await task.value

        // then
        #expect(result.outcome == .notFound)
        #expect(transport.requests.first?.method == .patch)
        #expect(transport.requests.first?.path == "/items/3")
    }
}

/// 결과가 `Sendable`이 아니라 `Task.value`로 꺼낼 수 없어 여기에 받아 둔다.
@MainActor
private final class DetailBox {
    var outcome: ItemDetailOutcome = .cancelled
}

@MainActor
private final class ReviseBox {
    var outcome: ItemReviseOutcome = .cancelled
}
