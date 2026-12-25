import BundleDomain
import CommonDomain
import FeatureArchiveInterface
import FeatureArchiveTesting
import ItemDomain
import PresentationCommonTesting
import RIBs
import SearchDomain
import SearchTesting
import Testing
import TimeTesting

@testable import FeatureArchive

/// 보관함을 UseCase 대역으로 붙여 두는 받침. 답할 때는 테스트가 정한다.
@MainActor
private final class ArchiveFixture: ArchiveDependency {
    let page = FetchArchivePageUseCaseStub()
    let groups = FetchAutoGroupsUseCaseStub()
    let bundles = FetchArchiveBundlesUseCaseStub()
    let savedSearches = FetchArchiveSavedSearchesUseCaseStub()
    let views = FakeArchiveViewFactory()
    let listener = FakeArchiveListener()
    private let parent = TestParentRouter()
    private var router: (any ViewableRouting)?
    private(set) var handle: (any ArchiveHandle)?

    var fetchArchivePageUseCase: any FetchArchivePageUseCase { page }
    var fetchAutoGroupsUseCase: any FetchAutoGroupsUseCase { groups }
    var fetchArchiveBundlesUseCase: any FetchArchiveBundlesUseCase { bundles }
    var fetchArchiveSavedSearchesUseCase: any FetchArchiveSavedSearchesUseCase { savedSearches }

    isolated deinit {
        if let router { parent.detach(router) }
    }

    var view: FakeArchiveView { views.views.last! }
    var state: ArchiveState? { view.state }
    /// 옆 목록(자동 묶음·묶음·찾아둔 검색)을 물은 횟수, 차례대로.
    var sideRequestCounts: [Int] { [groups.received.count, bundles.received.count, savedSearches.received.count] }

    func attach() async {
        let build = ArchiveBuilder(dependency: self, viewFactory: views).build(listener: listener)
        parent.attach(build.router)
        router = build.router
        handle = build.handle
        await runCurrent()
    }

    func send(_ action: ArchiveViewAction) async {
        view.onAction?(action)
        await runCurrent()
    }

    func respondPage(_ numbers: [Int], nextCursor: String? = nil) async {
        await respondPage(.success(ArchivePage(items: numbers.map(Self.item), nextCursor: nextCursor)))
    }

    func respondPage(_ outcome: FetchOutcome<ArchivePage>) async {
        page.respond(outcome)
        await runCurrent()
    }

    func respondGroups(_ entries: [AutoGroupEntry]) async {
        groups.respond(.success(entries))
        await runCurrent()
    }

    func respondBundles(_ entries: [BundleEntry]) async {
        bundles.respond(.success(entries))
        await runCurrent()
    }

    func respondSavedSearches(_ entries: [SavedSearchEntry]) async {
        savedSearches.respond(.success(entries))
        await runCurrent()
    }

    static func item(_ number: Int) -> ItemSummary {
        ItemSummary(
            number: number, kind: .link, title: "자료 \(number)", source: "example.com", status: .ready,
            listSummary: "요약", summarySource: .ai, tags: [], savedAt: "2026-11-27T10:00:00+09:00"
        )
    }
}

/// #168 보관함 탭 상태(ARC-007, ARC-003 규칙 18, ARC-012).
@MainActor
struct ArchiveTests {
    private typealias Fixture = ArchiveFixture

    private let fixture = Fixture()

    private static let firstPage = FetchArchivePageCall(filter: .all, period: nil, cursor: nil)
    private static let nextPage = FetchArchivePageCall(filter: .all, period: nil, cursor: "c2")
    private static let linksFilter = ArchiveFilter.auto(group: .format, value: "link")
    private static let groups = [AutoGroupEntry(group: .format, value: "link", count: 2)]
    private static let bundles = [BundleEntry(name: "결제", count: 0)]
    private static let searches = [SavedSearchEntry(query: "#swift", count: 3)]

    /// 보관함을 열고 네 응답을 차례로 준다.
    private func open(nextCursor: String? = nil) async {
        await fixture.send(.open)
        await fixture.respondPage([3, 2], nextCursor: nextCursor)
        await fixture.respondGroups(Self.groups)
        await fixture.respondBundles(Self.bundles)
        await fixture.respondSavedSearches(Self.searches)
    }

    // MARK: 열기

    @Test func 보관함을붙였을때_열기전이면_빈상태를그리는지() async {
        // given, when
        await fixture.attach()

        // then
        #expect(fixture.view.states == [nil])
        #expect(fixture.page.received.isEmpty)
    }

    @Test func 보관함을열때_아직받기전이면_불러오는중이고첫쪽부터묻는지() async {
        // given
        await fixture.attach()

        // when
        await fixture.send(.open)

        // then
        #expect(fixture.state == ArchiveState(status: .loading))
        #expect(fixture.page.received == [Self.firstPage])
        #expect(fixture.sideRequestCounts == [0, 0, 0])
    }

    @Test func 보관함을열때_차례로받으면_자료와자동묶음과묶음과찾아둔검색을채우는지() async {
        // given
        await fixture.attach()

        // when
        await open(nextCursor: "c2")

        // then
        #expect(fixture.page.received == [Self.firstPage])
        #expect(fixture.sideRequestCounts == [1, 1, 1])
        #expect(fixture.state == ArchiveState(
            groups: Self.groups,
            bundles: Self.bundles,
            savedSearches: Self.searches,
            filter: .all,
            items: [Fixture.item(3), Fixture.item(2)],
            hasMore: true,
            status: .idle
        ))
    }

    @Test func 보관함을열때_첫쪽을받지못하면_오류로두는지() async {
        // given
        await fixture.attach()
        await fixture.send(.open)

        // when
        await fixture.respondPage(.failed)

        // then
        #expect(fixture.state?.status == .error)
        #expect(fixture.state?.items == [])
    }

    @Test func 보관함을열때_세션만료로답하면_만료를알리는지() async {
        // given
        await fixture.attach()
        await fixture.send(.open)

        // when
        await fixture.respondPage(.sessionExpired)

        // then
        #expect(fixture.listener.expiredCount == 1)
        #expect(fixture.sideRequestCounts == [0, 0, 0])
    }

    // MARK: 거르기

    @Test(arguments: [
        ArchiveFilter.auto(group: .format, value: "link"), .auto(group: .date, value: "earlier"),
        .bundle(name: "결제"), .savedSearch(query: "#swift"),
    ])
    func 보관함이열려있을때_거를것을고르면_그조건으로첫쪽을받는지(filter: ArchiveFilter) async {
        // given
        await fixture.attach()
        await open()

        // when
        await fixture.send(.select(filter: filter))

        // then
        #expect(fixture.page.received.last == FetchArchivePageCall(filter: filter, period: nil, cursor: nil))
        #expect(fixture.state?.filter == filter)
        #expect(fixture.state?.status == .loading)
        #expect(fixture.state?.items == [])
    }

    @Test func 묶음을골랐을때_묶음쪽이오면_그자료로바꾸는지() async {
        // given
        await fixture.attach()
        await open()
        await fixture.send(.select(filter: .bundle(name: "결제")))

        // when
        await fixture.respondPage(.success(ArchivePage(items: [Fixture.item(7)], nextCursor: nil, total: 1)))

        // then
        #expect(fixture.state?.items == [Fixture.item(7)])
        #expect(fixture.state?.hasMore == false)
        #expect(fixture.state?.status == .idle)
        #expect(fixture.state?.total == 1)
        #expect(fixture.state?.bundles == Self.bundles)
    }

    // MARK: 더 보기

    @Test func 다음쪽이있을때_더보기를누르면_커서로받아뒤에붙이는지() async {
        // given
        await fixture.attach()
        await open(nextCursor: "c2")

        // when
        await fixture.send(.more)
        await fixture.respondPage([1])

        // then
        #expect(fixture.page.received.last == Self.nextPage)
        #expect(fixture.state?.items == [Fixture.item(3), Fixture.item(2), Fixture.item(1)])
        #expect(fixture.state?.hasMore == false)
    }

    @Test func 더보기가실패했을때_다시누르면_보던목록을두고같은커서로다시묻는지() async {
        // given
        await fixture.attach()
        await open(nextCursor: "c2")
        await fixture.send(.more)
        await fixture.respondPage(.failed)
        let failed = fixture.state

        // when
        await fixture.send(.more)

        // then
        #expect(failed?.status == .error)
        #expect(failed?.items == [Fixture.item(3), Fixture.item(2)])
        #expect(failed?.hasMore == true)
        #expect(fixture.page.received.suffix(2) == [Self.nextPage, Self.nextPage])
    }

    @Test func 다음쪽이없을때_더보기를누르면_묻지않는지() async {
        // given
        await fixture.attach()
        await open()
        let count = fixture.page.received.count

        // when
        await fixture.send(.more)

        // then
        #expect(fixture.page.received.count == count)
    }

    // MARK: 다시 받기(컨테이너가 부른다)

    @Test func 보관함이열려있을때_자료가바뀌었다고하면_보던조건으로다시받는지() async {
        // given
        await fixture.attach()
        await open()
        await fixture.send(.select(filter: Self.linksFilter))
        await fixture.respondPage([3])

        // when
        fixture.handle?.refreshIfOpened()
        await runCurrent()

        // then
        #expect(fixture.page.received.suffix(2) == [
            FetchArchivePageCall(filter: Self.linksFilter, period: nil, cursor: nil),
            FetchArchivePageCall(filter: Self.linksFilter, period: nil, cursor: nil),
        ])
    }

    // MARK: 다시 받는 중에 끼어들기(#489)

    private static let refreshedGroups = [AutoGroupEntry(group: .format, value: "link", count: 9)]
    private static let refreshedBundles = [BundleEntry(name: "결제", count: 5)]

    @Test func 첫쪽을다시받는중일때_다른거르기를고르면_옆목록은새로받은값으로바꾸는지() async {
        // given
        await fixture.attach()
        await open()
        fixture.handle?.refreshIfOpened()
        await runCurrent()

        // when
        await fixture.send(.select(filter: Self.linksFilter))
        await fixture.respondPage([9])
        await fixture.respondPage([3])
        await fixture.respondGroups(Self.refreshedGroups)
        await fixture.respondBundles(Self.refreshedBundles)
        await fixture.respondSavedSearches(Self.searches)

        // then: 목록은 고른 거르기의 것이고, 늦게 온 첫 쪽(9번)은 버린다
        #expect(fixture.state?.filter == Self.linksFilter)
        #expect(fixture.state?.items == [Fixture.item(3)])
        #expect(fixture.state?.groups == Self.refreshedGroups)
        #expect(fixture.state?.bundles == Self.refreshedBundles)
    }

    @Test func 옆목록을받는중일때_더보기를누르면_옆목록도다음쪽도그리는지() async {
        // given
        await fixture.attach()
        await fixture.send(.open)
        await fixture.respondPage([3, 2], nextCursor: "c2")

        // when
        await fixture.send(.more)
        await fixture.respondGroups(Self.refreshedGroups)
        await fixture.respondPage([1])
        await fixture.respondBundles(Self.refreshedBundles)
        await fixture.respondSavedSearches(Self.searches)

        // then
        #expect(fixture.state?.items == [Fixture.item(3), Fixture.item(2), Fixture.item(1)])
        #expect(fixture.state?.groups == Self.refreshedGroups)
        #expect(fixture.state?.bundles == Self.refreshedBundles)
        #expect(fixture.state?.savedSearches == Self.searches)
    }

    @Test func 첫쪽을다시받는중에다른거르기를골랐을때_다시받던첫쪽이실패하면_옆목록은묻지않는지() async {
        // given
        await fixture.attach()
        await open()
        fixture.handle?.refreshIfOpened()
        await runCurrent()
        await fixture.send(.select(filter: Self.linksFilter))
        let counts = fixture.sideRequestCounts

        // when
        await fixture.respondPage(.failed)

        // then
        #expect(fixture.sideRequestCounts == counts)
        #expect(fixture.state?.status == .loading)
    }

    @Test func 옆목록을받는중에다시받기를했을때_앞서물은옆목록이늦게오면_버리고이어묻지않는지() async {
        // given
        await fixture.attach()
        await fixture.send(.open)
        await fixture.respondPage([3, 2])
        fixture.handle?.refreshIfOpened()
        await runCurrent()
        let counts = fixture.sideRequestCounts

        // when
        await fixture.respondGroups(Self.refreshedGroups)

        // then
        #expect(fixture.state?.groups == [])
        #expect(fixture.sideRequestCounts == counts)
    }

    @Test func 보관함을연적이없을때_자료가바뀌었다고하면_받지않는지() async {
        // given
        await fixture.attach()

        // when
        fixture.handle?.refreshIfOpened()
        await runCurrent()

        // then
        #expect(fixture.page.received.isEmpty)
        #expect(fixture.sideRequestCounts == [0, 0, 0])
        #expect(fixture.state == nil)
    }
}
