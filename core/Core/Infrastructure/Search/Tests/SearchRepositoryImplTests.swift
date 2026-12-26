import NetworkInfrastructure
import NetworkTesting
import SearchData
import SearchDomain
import SearchInfrastructure
import Testing
import TimeTesting

/// 목록·찾기·찾아두기 API 응답 → 결과(COM-008, ARC-002).
@MainActor
struct SearchRepositoryImplTests {
    private let transport = FakeHTTPTransport()
    private let tokens = FakeAccessTokenProvider(token: "tok")
    private var api: RemoteAPI { RemoteAPI(httpTransport: transport, tokenProvider: tokens) }

    @Test func 번호중일부가없을때_상태를다시받으면_없는번호를함께돌려주는지() async {
        // given
        let repository = SearchRepositoryImpl(remote: SearchRemoteDataSourceImpl(api: api))
        let result = LookupBox()

        // when
        let task = Task { result.outcome = await repository.statuses(of: [3, 4]) }
        await runCurrent()
        transport.respond(json: #"{"items":[],"missing":[3,4]}"#)
        await task.value

        // then
        #expect(result.outcome == .found(items: [], missing: [3, 4]))
    }

    @Test func 이미찾아둔검색어일때_찾아두면_이미있음으로돌려주는지() async {
        // given
        let repository = SavedSearchRepositoryImpl(remote: SavedSearchRemoteDataSourceImpl(api: api))
        let result = SavedBox()

        // when
        let task = Task { result.outcome = await repository.save(query: "스위프트") }
        await runCurrent()
        transport.respond(status: 200, json: #"{"query":"스위프트","count":3}"#)
        await task.value

        // then
        #expect(result.outcome == .success(SavedSearch(query: "스위프트", count: 3, already: true)))
    }
}

/// 결과가 `Sendable`이 아니라 `Task.value`로 꺼낼 수 없어 여기에 받아 둔다.
@MainActor
private final class LookupBox {
    var outcome: ItemLookupOutcome = .cancelled
}

@MainActor
private final class SavedBox {
    var outcome: SavedSearchOutcome<SavedSearch> = .cancelled
}
