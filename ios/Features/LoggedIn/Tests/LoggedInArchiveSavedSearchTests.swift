import FeatureArchiveInterface
import FeatureLoggedInAdapter
import FeatureLoggedInUI
import GrepCore
import Testing

/// 보관함 머리줄의 `이 찾기 저장`·`저장한 찾기`·`지우기`(U5-B-02, ARC-012 규칙 10·11).
@MainActor
struct LoggedInArchiveSavedSearchTests {
    private static let query = "텀블러 캠페인"

    /// 보낸 거르기를 core처럼 바로 상태로 돌려주는 보관함.
    @MainActor
    private final class Feed {
        var saved: [SavedSearchEntry]
        weak var model: LoggedInTabsModel?

        init(saved: [SavedSearchEntry]) { self.saved = saved }

        func handle(_ action: ArchiveViewAction) {
            guard case .select(let filter) = action else { return }
            model?.showArchive(ArchiveState(savedSearches: saved, filter: filter))
        }
    }

    private func makeModel(
        saved: [SavedSearchEntry], onRunCommand: @escaping @MainActor (String) -> Void = { _ in }
    ) -> (LoggedInTabsModel, Feed) {
        let feed = Feed(saved: saved)
        let model = LoggedInTabsModel(
            initialTab: .archive, onArchiveAction: { feed.handle($0) }, onSignOut: {}, onRunCommand: onRunCommand
        )
        feed.model = model
        model.showArchive(ArchiveState(savedSearches: saved))
        return (model, feed)
    }

    @Test func 저장하지않은검색어일때_찾기칸으로찾으면_이찾기저장을두는지() {
        // given: 낱말 차례가 다르면 다른 검색어다(규칙 2)
        let (model, _) = makeModel(saved: [SavedSearchEntry(query: "캠페인 텀블러", count: 4)])

        // when
        model.searchArchive(Self.query)

        // then
        #expect(model.archivePresentation.savedSearchControl == .save)
    }

    @Test(arguments: [4, 0])
    func 이미저장한검색어일때_공백만다르게찾기칸으로찾으면_저장한찾기라고만쓰는지(count: Int) {
        // given: 0건이라 구역에 없는 것도 저장된 것이다
        let (model, _) = makeModel(saved: [SavedSearchEntry(query: Self.query, count: count)])

        // when
        model.searchArchive(" 텀블러   캠페인 ")

        // then
        #expect(model.archivePresentation.savedSearchControl == .saved)
    }

    @Test func 저장한찾기가있을때_구역에서그것을열면_지우기를두는지() {
        // given
        let (model, _) = makeModel(saved: [SavedSearchEntry(query: Self.query, count: 4)])

        // when
        model.selectArchiveSection("savedSearch:\(Self.query)")

        // then
        #expect(model.archivePresentation.savedSearchControl == .delete)
    }

    @Test func 찾기칸으로찾은적이있을때_구역에서같은저장한찾기를열면_지우기를두는지() {
        // given
        let (model, _) = makeModel(saved: [SavedSearchEntry(query: Self.query, count: 4)])
        model.searchArchive(Self.query)
        model.goArchiveHome()

        // when
        model.selectArchiveSection("savedSearch:\(Self.query)")

        // then
        #expect(model.archivePresentation.savedSearchControl == .delete)
    }

    @Test func 저장한찾기를연채일때_그찾기가지워지면_이찾기저장으로바뀌는지() {
        // given
        let (model, _) = makeModel(saved: [SavedSearchEntry(query: Self.query, count: 4)])
        model.selectArchiveSection("savedSearch:\(Self.query)")

        // when
        model.showArchive(ArchiveState(savedSearches: [], filter: .savedSearch(query: Self.query)))

        // then
        #expect(model.archivePresentation.savedSearchControl == .save)
    }

    @Test(arguments: [ArchiveFilter.all, .bundle(name: "겨울"), .auto(group: .format, value: "image")])
    func 찾기가아닌조건일때_매핑하면_버튼자리를두지않는지(filter: ArchiveFilter) {
        // given
        let model = LoggedInTabsModel(onSignOut: {})

        // when
        model.showArchive(ArchiveState(savedSearches: [SavedSearchEntry(query: Self.query, count: 4)], filter: filter))

        // then
        #expect(model.archivePresentation.savedSearchControl == nil)
    }

    @Test func 찾기결과를볼때_이찾기저장을누르면_터미널탭으로옮겨찾아두기를보내는지() {
        // given
        var commands: [String] = []
        let (model, _) = makeModel(saved: [], onRunCommand: { commands.append($0) })
        model.searchArchive(Self.query)

        // when
        model.saveShownSearch()

        // then
        #expect(commands == ["찾아두기 텀블러 캠페인"])
        #expect(model.selectedTab == .terminal)
    }

    @Test func 저장한찾기를열었을때_지우기를누르면_터미널탭으로옮겨지우기를보내는지() {
        // given: 확인(규칙 7)은 터미널이 받는다
        var commands: [String] = []
        let (model, _) = makeModel(
            saved: [SavedSearchEntry(query: Self.query, count: 4)], onRunCommand: { commands.append($0) }
        )
        model.selectArchiveSection("savedSearch:\(Self.query)")

        // when
        model.deleteShownSearch()

        // then
        #expect(commands == ["찾아두기 텀블러 캠페인 지우기"])
        #expect(model.selectedTab == .terminal)
    }

    @Test func 찾기결과를보지않을때_저장과지우기를부르면_아무것도보내지않는지() {
        // given
        var commands: [String] = []
        let (model, _) = makeModel(saved: [], onRunCommand: { commands.append($0) })

        // when
        model.saveShownSearch()
        model.deleteShownSearch()

        // then
        #expect(commands.isEmpty)
        #expect(model.selectedTab == .archive)
    }
}
