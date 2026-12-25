import FeatureArchiveInterface
import FeatureLoggedInAdapter
import FeatureLoggedInUI
import ItemDomain
import Testing

/// 보관함 첫 화면·들어간 화면·이미지 격자(ARC-007 규칙 13, 시안 10). 동작은 웹 `web/features/archive/`와 같다.
@MainActor
struct LoggedInArchiveLayoutTests {
    private let groups = [
        AutoGroupEntry(group: .format, value: "image", count: 13),
        AutoGroupEntry(group: .format, value: "link", count: 7),
    ]

    @Test func 아무조건도없을때_매핑하면_첫화면이고날짜칩과머리건수가없는지() {
        // given
        let model = LoggedInTabsModel(onSignOut: {})

        // when
        model.showArchive(ArchiveState(groups: groups))

        // then
        #expect(model.archivePresentation.isHome)
        #expect(model.archivePresentation.periodChips.isEmpty)
        #expect(model.archivePresentation.headCount == nil)
        #expect(!model.archivePresentation.isImageGrid)
    }

    @Test func 형식이미지를골랐을때_매핑하면_들어간화면에묶음건수와이미지격자인지() {
        // given
        let model = LoggedInTabsModel(onSignOut: {})

        // when
        model.showArchive(ArchiveState(groups: groups, filter: .auto(group: .format, value: "image")))

        // then
        #expect(!model.archivePresentation.isHome)
        #expect(model.archivePresentation.headCount == 13)
        #expect(model.archivePresentation.isImageGrid)
    }

    @Test func 목록에미리보기주소가있으면_매핑하면_행에그주소를담는지() {
        // given
        let model = LoggedInTabsModel(onSignOut: {})
        let image = ItemSummary(
            number: 41, kind: .file, title: "image.png", source: "png", status: .ready, tags: [],
            savedAt: "2026-11-29T01:00:00Z", previewUrl: "https://storage.test/items/41.png?expires=600"
        )

        // when
        model.showArchive(ArchiveState(groups: groups, filter: .auto(group: .format, value: "image"), items: [image]))

        // then
        #expect(model.archivePresentation.items.map(\.previewUrl) == ["https://storage.test/items/41.png?expires=600"])
    }

    @Test func 날짜가겹쳐걸렸을때_매핑하면_건수를모르니머리건수를빼는지() {
        // given
        let model = LoggedInTabsModel(onSignOut: {})

        // when
        model.showArchive(ArchiveState(groups: groups, filter: .auto(group: .format, value: "image"), period: "이번주"))

        // then
        #expect(model.archivePresentation.headCount == nil)
    }

    @Test func 날짜와조건이걸려있을때_보관함으로돌아가면_날짜를먼저풀고전체로바꾸는지() {
        // given
        var sent: [ArchiveViewAction] = []
        let model = LoggedInTabsModel(onArchiveAction: { sent.append($0) }, onSignOut: {})
        model.showArchive(ArchiveState(filter: .auto(group: .format, value: "image"), period: "이번주"))

        // when
        model.goArchiveHome()

        // then
        #expect(sent == [.selectPeriod(label: nil), .select(filter: .all)])
    }

    @Test func 찾기칸에낱말을넣으면_앞뒤빈칸을떼고저장한찾기와같은거르기를거는지() {
        // given
        var sent: [ArchiveViewAction] = []
        let model = LoggedInTabsModel(onArchiveAction: { sent.append($0) }, onSignOut: {})

        // when
        model.searchArchive("  #겨울 ")
        model.searchArchive("   ")

        // then
        #expect(sent == [.select(filter: .savedSearch(query: "#겨울"))])
    }

    @Test func 휴지통을누르면_터미널탭으로옮겨휴지통명령을보내는지() {
        // given
        var commands: [String] = []
        let model = LoggedInTabsModel(initialTab: .archive, onSignOut: {}, onRunCommand: { commands.append($0) })

        // when
        model.openTrashInTerminal()

        // then
        #expect(commands == ["휴지통"])
        #expect(model.selectedTab == .terminal)
    }
}
