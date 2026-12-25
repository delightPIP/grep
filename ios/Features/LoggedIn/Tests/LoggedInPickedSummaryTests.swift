import FeatureArchiveInterface
import FeatureLoggedInAdapter
import FeatureLoggedInUI
import ItemDomain
import Testing

/// 보관함 선택 바의 `<종류 낱말> <번호>` 줄은 지금 목록에 없는 자료도 쓴다(U12-B-05, ARC-003 규칙 14, 웹 `pickWords`와 같음).
@MainActor
struct LoggedInPickedSummaryTests {
    private let picked = [
        ItemRef(number: 3, title: "기사", kind: .link, source: "example.com"),
        ItemRef(number: 25, title: "보고서.pdf", kind: .file, source: "pdf"),
        ItemRef(number: 12, title: "카피 초안", kind: .text),
    ]
    private let listed = ItemSummary(
        number: 25, kind: .file, title: "보고서.pdf", source: "pdf", status: .ready, tags: [], savedAt: "2026-11-26T05:03:00Z"
    )

    @Test func 고른자료일부가목록에없을때_터미널선택을받으면_고른차례대로모두쓰는지() {
        // given
        let model = LoggedInTabsModel(initialTab: .archive, onSignOut: {})
        model.showArchive(ArchiveState(items: [listed]))

        // when
        model.updateTerminalContext(itemCount: 40, pickedItems: picked)

        // then
        #expect(model.archivePresentation.pickedSummary == "example.com 3 · PDF 25 · 글 12")
        #expect(model.archivePresentation.pickedCount == 3)
        #expect(model.archivePresentation.items.map(\.isPicked) == [true])
    }

    @Test func 고른자료가있을때_고른자료가없는조건으로거르면_고른것줄이그대로인지() {
        // given
        let model = LoggedInTabsModel(initialTab: .archive, onSignOut: {})
        model.showArchive(ArchiveState(items: [listed]))
        model.updateTerminalContext(itemCount: 40, pickedItems: picked)

        // when
        model.showArchive(ArchiveState(filter: .bundle(name: "겨울"), items: []))

        // then
        #expect(model.archivePresentation.pickedSummary == "example.com 3 · PDF 25 · 글 12")
    }

    @Test func 고른자료가있을때_선택이비면_고른수가영인지() {
        // given
        let model = LoggedInTabsModel(initialTab: .archive, onSignOut: {})
        model.updateTerminalContext(itemCount: 40, pickedItems: picked)

        // when
        model.updateTerminalContext(itemCount: 40, pickedItems: [])

        // then
        #expect(model.archivePresentation.pickedCount == 0)
        #expect(!model.isPickingInArchive)
    }
}
