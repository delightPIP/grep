import BundleDomain
import BundleTesting
import CommonData
import CommonDomain
import SearchDomain
import SearchTesting
import Testing

@testable import SearchData

/// 찾기·찾아두기·보관함 DataSource → 도메인 결과(ARC-002, ARC-005, ARC-007, ARC-012).
@MainActor
struct SearchRepositoryImplTests {
    private static let item = ItemSummaryDTO(number: 5, kind: .link, title: "자료 5", status: .ready, savedAt: "2026-11-27T10:00:00+09:00")

    private let search = FakeSearchRemoteDataSource()
    private let savedSearch = FakeSavedSearchRemoteDataSource()
    private let archive = FakeArchiveRemoteDataSource()
    private let bundles = FakeBundleRepository()

    private var archiveRepository: ArchiveRepositoryImpl {
        ArchiveRepositoryImpl(
            remote: archive, search: search, savedSearch: savedSearch, bundleRepository: bundles, calendar: FakeDeviceCalendar()
        )
    }

    @Test func 가까운자료가오지않을때_찾으면_빈목록으로채우는지() async {
        // given
        search.searches.answer = { _ in
            .success(SearchPageDTO(items: [Self.item], total: 1, nextCursor: nil, isSavedSearch: nil, related: nil))
        }
        let query = SearchQuery(text: "결제", words: "결제", tags: [])

        // when
        let outcome = await SearchRepositoryImpl(remote: search).search(query, limit: 10, cursor: nil, period: nil)

        // then
        #expect(outcome == .page(items: [Self.item.toDomain()], total: 1, nextCursor: nil, isSavedSearch: nil, related: []))
    }

    @Test(arguments: [
        (RemoteDataSourceError.rejected(.unauthorized, ErrorDTO()), ItemLookupOutcome.unauthorized),
        (.sessionExpired, .sessionExpired),
        (.timedOut, .failed(.timedOut)),
    ])
    func 처리중자료를다시받을때_거절되면_만료와만료아닌401을나누는지(error: RemoteDataSourceError, expected: ItemLookupOutcome) async {
        // given
        search.lookups.answer = { _ in .failure(error) }

        // when
        let outcome = await SearchRepositoryImpl(remote: search).statuses(of: [5])

        // then
        #expect(outcome == expected)
    }

    @Test(arguments: [
        (RemoteDataSourceError.rejected(.notFound, ErrorDTO()), SavedSearchOutcome<Bool>.notFound),
        (.rejected(.badRequest, ErrorDTO()), .rejected),
        (.rejected(.other, ErrorDTO()), .failed(.serverError)),
    ])
    func 찾아둔검색을지울때_거절되면_없음과규칙위반을나누는지(error: RemoteDataSourceError, expected: SavedSearchOutcome<Bool>) async {
        // given
        savedSearch.deletes.answer = { _ in .failure(error) }

        // when
        let outcome = await SavedSearchRepositoryImpl(remote: savedSearch).delete(query: "결제")

        // then
        #expect(outcome == expected)
    }

    @Test(arguments: [(true, false), (false, true)])
    func 검색을찾아둘때_저장하면_새로만들지않은것을이미있음으로돌려주는지(isNew: Bool, already: Bool) async {
        // given
        savedSearch.saves.answer = { _ in .success(CreatedDTO(body: SavedSearchDTO(query: "결제", count: 3), isNew: isNew)) }

        // when
        let outcome = await SavedSearchRepositoryImpl(remote: savedSearch).save(query: "결제")

        // then
        #expect(outcome == .success(SavedSearch(query: "결제", count: 3, already: already)))
    }

    @Test(arguments: [
        (BundleOutcome<BundlePage>.success(BundlePage(name: "결제", total: 3, items: [], nextCursor: "c2")),
         FetchOutcome<ArchivePage>.success(ArchivePage(items: [], nextCursor: "c2", total: 3))),
        (.rejected(.bundleNotFound), .failed),
        (.failed(.disconnected), .failed),
        (.sessionExpired, .sessionExpired),
        (.cancelled, .cancelled),
    ])
    func 보관함에서묶음을골랐을때_한쪽을받으면_묶음영역의결과를옮기는지(
        outcome: BundleOutcome<BundlePage>, expected: FetchOutcome<ArchivePage>
    ) async {
        // given
        bundles.pageOutcome = outcome

        // when
        let page = await archiveRepository.page(filter: .bundle(name: "결제"), period: nil, cursor: nil)

        // then
        #expect(page == expected)
    }

    @Test func 모르는조건일때_보관함한쪽을받으면_묻지않고실패인지() async {
        // given
        let repository = archiveRepository

        // when
        let page = await repository.page(filter: .auto(group: .format, value: "video"), period: nil, cursor: nil)

        // then
        #expect(page == .failed)
        #expect(archive.pages.received.isEmpty)
    }

    @Test func 빈묶음과모르는날짜키가섞였을때_자동묶음을받으면_빼고돌려주는지() async {
        // given
        archive.groups.answer = { _ in
            .success(AutoGroupsDTO(
                kinds: [.init(key: "link", count: 2), .init(key: "file", count: 0)], sources: [],
                periods: [.init(key: "thisWeek", count: 1), .init(key: "lastYear", count: 4)], tags: []
            ))
        }

        // when
        let groups = await archiveRepository.autoGroups()

        // then
        #expect(groups == .success([
            AutoGroupEntry(group: .format, value: "link", count: 2), AutoGroupEntry(group: .date, value: "week", count: 1),
        ]))
        #expect(archive.groups.received == ["Asia/Seoul"])
    }
}
