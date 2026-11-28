import ArchiveDomain
import ArchiveSharedTesting
import FeatureArchiveInterface
import FeatureArchiveTesting
import GrepCore
import GrepCoreTesting
import RIBs
import Testing

@testable import FeatureArchive

/// 보관함 RIB을 가짜 Repository로 붙여 Interactor 규칙만 본다(전송·토큰은 Repository 몫).
@MainActor
final class ArchiveInteractorTests: ArchiveDependency {
    private let repository = FakeArchiveRepository()
    private let views = FakeArchiveViewFactory()
    private let listener = FakeArchiveListener()
    private let parent = TestParentRouter()
    private var router: (any ViewableRouting)?

    var archiveRepository: any ArchiveRepository { repository }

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
        views.views.last?.listener?.handle(action)
        await runCurrent()
    }

    @Test func 첫쪽을받지못했을때_열면_오류로두고옆목록은묻지않는지() async {
        // given
        repository.pageOutcome = .failed
        _ = await attach()

        // when
        await send(.open)

        // then
        #expect(state?.status == .error)
        #expect(repository.sideRequestCount == 0)
    }

    @Test func 자동묶음이실패했을때_열면_받은묶음과찾아둔검색은그리는지() async {
        // given
        repository.groupsOutcome = .failed
        repository.bundlesOutcome = .success([BundleEntry(name: "pay", count: 0)])
        repository.savedSearchesOutcome = .success([SavedSearchEntry(query: "#swift", count: 2)])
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
        repository.pageOutcome = .sessionExpired
        _ = await attach()

        // when
        await send(.open)

        // then
        #expect(listener.expiredCount == 1)
    }

    @Test func 거른뒤에_자료가바뀌었다고하면_그거르기로다시묻는지() async {
        // given
        let handle = await attach()
        await send(.select(.bundle(name: "pay")))

        // when
        handle.refreshIfOpened()
        await runCurrent()

        // then
        #expect(repository.pageRequests.map(\.filter) == [.bundle(name: "pay"), .bundle(name: "pay")])
    }
}
