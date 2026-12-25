import BundleDomain
import CommonDomain
import SearchDomain
import SearchTesting
import Testing

/// 보관함 UseCase(ARC-007, ARC-003 규칙 18, ARC-012).
@MainActor
struct ArchiveUseCaseTests {
    private let repository = FakeArchiveRepository()

    @Test func 거를것을골랐을때_한쪽을받으면_거르기와날짜와커서를넘기는지() async {
        // given
        repository.pageOutcome = .success(ArchivePage(items: [], nextCursor: "c2", total: 3))
        let sut = FetchArchivePageUseCaseImpl(repository: repository)

        // when
        let outcome = await sut.execute(filter: .bundle(name: "결제"), period: "이번주", cursor: "c1")

        // then
        #expect(outcome == .success(ArchivePage(items: [], nextCursor: "c2", total: 3)))
        #expect(repository.pageRequests.map(\.filter) == [.bundle(name: "결제")])
        #expect(repository.pageRequests.map(\.period) == ["이번주"])
        #expect(repository.pageRequests.map(\.cursor) == ["c1"])
    }

    @Test func 보관함옆칸을받으면_자동묶음과묶음과찾아둔검색을각각돌려주는지() async {
        // given
        let group = AutoGroupEntry(group: .format, value: "link", count: 2)
        let bundle = BundleEntry(name: "결제", count: 0)
        let search = SavedSearchEntry(query: "#swift", count: 3)
        repository.groupsOutcome = .success([group])
        repository.bundlesOutcome = .success([bundle])
        repository.savedSearchesOutcome = .success([search])

        // when
        let groups = await FetchAutoGroupsUseCaseImpl(repository: repository).execute()
        let bundles = await FetchArchiveBundlesUseCaseImpl(repository: repository).execute()
        let searches = await FetchArchiveSavedSearchesUseCaseImpl(repository: repository).execute()

        // then
        #expect(groups == .success([group]))
        #expect(bundles == .success([bundle]))
        #expect(searches == .success([search]))
    }
}
