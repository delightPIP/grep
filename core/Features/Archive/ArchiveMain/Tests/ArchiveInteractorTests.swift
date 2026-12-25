import BundleDomain
import FeatureArchiveInterface
import FeatureArchiveTesting
import PresentationCommonTesting
import RIBs
import SearchDomain
import SearchTesting
import Testing
import TimeTesting

@testable import FeatureArchive

/// 보관함 RIB을 바로 답하는 UseCase 대역으로 붙여 Interactor 규칙만 본다.
@MainActor
final class ArchiveInteractorTests: ArchiveDependency {
    private let page = FetchArchivePageUseCaseStub(outcome: .success(ArchivePage(items: [], nextCursor: nil)))
    private let groups = FetchAutoGroupsUseCaseStub(outcome: .success([]))
    private let bundles = FetchArchiveBundlesUseCaseStub(outcome: .success([]))
    private let savedSearches = FetchArchiveSavedSearchesUseCaseStub(outcome: .success([]))
    private let views = FakeArchiveViewFactory()
    private let listener = FakeArchiveListener()
    private let parent = TestParentRouter()
    private var router: (any ViewableRouting)?

    var fetchArchivePageUseCase: any FetchArchivePageUseCase { page }
    var fetchAutoGroupsUseCase: any FetchAutoGroupsUseCase { groups }
    var fetchArchiveBundlesUseCase: any FetchArchiveBundlesUseCase { bundles }
    var fetchArchiveSavedSearchesUseCase: any FetchArchiveSavedSearchesUseCase { savedSearches }

    isolated deinit {
        if let router { parent.detach(router) }
    }

    private var state: ArchiveState? { views.views.last?.state }

    private func attach() async -> any ArchiveHandle {
        let build = ArchiveBuilder(dependency: self, viewFactory: views).build(listener: listener)
        parent.attach(build.router)
        router = build.router
        await runCurrent()
        return build.handle
    }

    private func send(_ action: ArchiveViewAction) async {
        views.views.last?.onAction?(action)
        await runCurrent()
    }

    @Test func 첫쪽을받지못했을때_열면_오류로두고옆목록은묻지않는지() async {
        // given
        page.outcome = .failed
        _ = await attach()

        // when
        await send(.open)

        // then
        #expect(state?.status == .error)
        #expect(groups.received.isEmpty)
    }

    @Test func 자동묶음이실패했을때_열면_받은묶음과찾아둔검색은그리는지() async {
        // given
        groups.outcome = .failed
        bundles.outcome = .success([BundleEntry(name: "pay", count: 0)])
        savedSearches.outcome = .success([SavedSearchEntry(query: "#swift", count: 2)])
        _ = await attach()

        // when
        await send(.open)

        // then
        #expect(state?.groups == [])
        #expect(state?.bundles == [BundleEntry(name: "pay", count: 0)])
        #expect(state?.savedSearches == [SavedSearchEntry(query: "#swift", count: 2)])
    }

    @Test func 세션이만료됐을때_열면_부모에만료를알리는지() async {
        // given
        page.outcome = .sessionExpired
        _ = await attach()

        // when
        await send(.open)

        // then
        #expect(listener.expiredCount == 1)
    }

    @Test func 거른뒤에_자료가바뀌었다고하면_그거르기로다시묻는지() async {
        // given
        let handle = await attach()
        await send(.select(filter: .bundle(name: "pay")))

        // when
        handle.refreshIfOpened()
        await runCurrent()

        // then
        #expect(page.received.map(\.filter) == [.bundle(name: "pay"), .bundle(name: "pay")])
    }

    // MARK: 날짜와 함께 거르기(#278)

    @Test func 형식을고른뒤에_날짜를고르면_둘을함께걸어다시묻는지() async {
        // given
        _ = await attach()
        await send(.select(filter: .auto(group: .format, value: "image")))

        // when
        await send(.selectPeriod(label: "지난주"))

        // then
        #expect(state?.filter == .auto(group: .format, value: "image"))
        #expect(state?.period == "지난주")
        #expect(page.received.last?.filter == .auto(group: .format, value: "image"))
        #expect(page.received.last?.period == "지난주")
    }

    @Test func 날짜를건채로_형식을바꾸면_날짜는두고형식만바꾸는지() async {
        // given
        _ = await attach()
        await send(.selectPeriod(label: "이번달"))

        // when
        await send(.select(filter: .auto(group: .source, value: "youtube.com")))

        // then
        #expect(state?.period == "이번달")
        #expect(page.received.last?.period == "이번달")
    }

    @Test func 날짜를건채로_묶음을고르면_날짜를푸는지() async {
        // given: 묶음·저장한 찾기는 날짜와 함께 걸지 않는다
        _ = await attach()
        await send(.selectPeriod(label: "지난주"))

        // when
        await send(.select(filter: .bundle(name: "pay")))

        // then
        #expect(state?.period == nil)
        #expect(page.received.last?.period == nil)
    }

    @Test func 묶음을본채로_날짜를고르면_전체에날짜를거는지() async {
        // given
        _ = await attach()
        await send(.select(filter: .bundle(name: "pay")))

        // when
        await send(.selectPeriod(label: "어제"))

        // then
        #expect(state?.filter == .all)
        #expect(state?.period == "어제")
    }

    @Test func 날짜를건채로_날짜를다시고르면_날짜를푸는지() async {
        // given
        _ = await attach()
        await send(.selectPeriod(label: "지난주"))

        // when
        await send(.selectPeriod(label: nil))

        // then
        #expect(state?.period == nil)
        #expect(page.received.last?.period == nil)
    }

    @Test func 썸네일로드가실패했을때_thumbnailFailed를보내면_목록을한번만다시받는지() async {
        // given: U16-A-14
        _ = await attach()
        await send(.open)
        let before = page.received.count

        // when
        await send(.thumbnailFailed)
        await send(.thumbnailFailed)

        // then
        #expect(page.received.count == before + 1)
    }

    @Test func 고르기실패알림을받았을때_pickError를담고성공하면지우는지() async {
        // given: U16-A-11
        let handle = await attach()
        await send(.open)

        // when
        handle.showPickError("고르기 7")
        let withError = state?.pickError
        handle.clearPickError()

        // then
        #expect(withError == "고르기 7")
        #expect(state?.pickError == nil)
    }
}
