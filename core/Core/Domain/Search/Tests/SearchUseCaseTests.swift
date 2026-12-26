import CommonDomain
import SearchDomain
import SearchTesting
import Testing

/// 최근·찾기·번호로 다시 받기·찾아두기 UseCase(ARC-002, ARC-005, ARC-012).
@MainActor
struct SearchUseCaseTests {
    private static let period = Period(label: "지난달", from: "2026-10-01T00:00:00+09:00", to: "2026-11-01T00:00:00+09:00")

    private let search = FakeSearchRepository()
    private let savedSearch = FakeSavedSearchRepository()

    @Test func 기간과커서를줄때_최근자료를받으면_그대로넘기는지() async {
        // given
        search.recentOutcome = .failed(.timedOut)
        let sut = FetchRecentItemsUseCaseImpl(repository: search)

        // when
        let outcome = await sut.execute(limit: 10, cursor: "c1", period: Self.period)

        // then
        #expect(outcome == .failed(.timedOut))
        #expect(search.recentRequests == [.init(limit: 10, cursor: "c1", period: Self.period)])
    }

    @Test func 조건을줄때_찾으면_그대로넘기는지() async {
        // given
        search.searchOutcome = .failed(.disconnected)
        let sut = SearchItemsUseCaseImpl(repository: search)
        let query = SearchQuery(text: "결제", words: "결제", tags: [])

        // when
        let outcome = await sut.execute(query, limit: 5, cursor: nil, period: Self.period)

        // then
        #expect(outcome == .failed(.disconnected))
        #expect(search.searchRequests == [.init(query: query, limit: 5, cursor: nil, period: Self.period)])
    }

    @Test func 번호를줄때_상태를받으면_없는번호를나눠돌려주는지() async {
        // given
        search.lookupOutcome = .found(items: [], missing: [9])
        let sut = FetchItemStatusesUseCaseImpl(repository: search)

        // when
        let outcome = await sut.execute(numbers: [9])

        // then
        #expect(outcome == .found(items: [], missing: [9]))
        #expect(search.lookedUpNumbers == [[9]])
    }

    @Test func 찾아둔검색이있을때_받고두고지우면_각각그검색어로하는지() async {
        // given
        let entry = SavedSearchEntry(query: "결제", count: 3)
        let saved = SavedSearch(query: "결제", count: 3, already: false)
        savedSearch.listOutcome = .success([entry])
        savedSearch.saveOutcome = .success(saved)
        savedSearch.deleteOutcome = .notFound

        // when
        let list = await FetchSavedSearchesUseCaseImpl(repository: savedSearch).execute()
        let save = await SaveSearchUseCaseImpl(repository: savedSearch).execute(query: "결제")
        let delete = await DeleteSavedSearchUseCaseImpl(repository: savedSearch).execute(query: "sdk")

        // then
        #expect(list == .success([entry]))
        #expect(save == .success(saved))
        #expect(delete == .notFound)
        #expect(savedSearch.savedQueries == ["결제"])
        #expect(savedSearch.deletedQueries == ["sdk"])
    }
}
