import FeatureArchiveInterface
import FeatureLoggedInAdapter
import FeatureLoggedInUI
import Foundation
import GrepCore
import Testing

/// 보관함 날짜 겹쳐 걸기(ARC-007 규칙 12, #278). 낱말·동작은 웹 `web/features/archive/archive-sections.tsx`와 같다.
@MainActor
struct LoggedInArchivePeriodTests {
    /// 2026-11-15 12:00 KST. 달 경계에서 멀리 둬 시간대에 흔들리지 않게 한다.
    private let now = Date(timeIntervalSince1970: 1_794_711_600)

    private func model(sent: @escaping (ArchiveViewAction) -> Void = { _ in }) -> LoggedInTabsModel {
        LoggedInTabsModel(onArchiveAction: { sent($0) }, onSignOut: {}, now: { now })
    }

    @Test func 형식조건을보고있을때_매핑하면_터미널시점낱말칩줄을보이는지() {
        // given
        let model = model()

        // when
        model.showArchive(ArchiveState(filter: .auto(group: .format, value: "image")))

        // then
        #expect(model.archivePresentation.periodChips.map(\.label) == ["오늘", "어제", "이번주", "지난주", "이번달", "지난달", "9월", "8월"])
        #expect(model.archivePresentation.periodChips.allSatisfy { !$0.isCurrent })
    }

    @Test func 날짜가걸렸을때_매핑하면_머리에날짜를붙이고그칩을걸린것으로보이는지() {
        // given
        let model = model()

        // when
        model.showArchive(ArchiveState(filter: .auto(group: .format, value: "image"), period: "이번주"))

        // then
        #expect(model.archivePresentation.filterTitle == "형식 · 이미지 · 이번주")
        #expect(model.archivePresentation.periodChips.filter(\.isCurrent).map(\.label) == ["이번주"])
    }

    @Test func 전체에날짜가걸렸을때_매핑하면_머리가날짜낱말만인지() {
        // given
        let model = model()

        // when
        model.showArchive(ArchiveState(filter: .all, period: "지난달"))

        // then
        #expect(model.archivePresentation.filterTitle == "지난달")
    }

    @Test(arguments: [
        ArchiveFilter.bundle(name: "겨울캠페인"),
        .savedSearch(query: "텀블러"),
        .auto(group: .date, value: "week"),
    ])
    func 묶음저장한찾기날짜묶음을볼때_매핑하면_날짜칩줄을두지않는지(filter: ArchiveFilter) {
        // given
        let model = model()

        // when
        model.showArchive(ArchiveState(filter: filter))

        // then
        #expect(model.archivePresentation.periodChips.isEmpty)
    }

    @Test func 날짜칩을누르면_걸고걸린칩을다시누르면_푸는지() {
        // given
        var sent: [ArchiveViewAction] = []
        let model = model { sent.append($0) }
        model.showArchive(ArchiveState(filter: .auto(group: .format, value: "image")))

        // when
        model.selectArchivePeriod("이번주")
        model.showArchive(ArchiveState(filter: .auto(group: .format, value: "image"), period: "이번주"))
        model.selectArchivePeriod("이번주")

        // then
        #expect(sent == [.selectPeriod(label: "이번주"), .selectPeriod(label: nil)])
    }
}
