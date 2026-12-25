import BundleDomain
import FeatureArchiveInterface
import FeatureLoggedInAdapter
import FeatureLoggedInUI
import Testing

/// 보관함 탭 구역(#213, ARC-007, ARC-003 규칙 18, ARC-012). 차례·낱말은 웹 `web/features/archive/archive.tsx`와 같다.
@MainActor
struct LoggedInArchiveSectionsTests {
    private func state(filter: ArchiveFilter = .all) -> ArchiveState {
        ArchiveState(
            groups: [
                AutoGroupEntry(group: .tag, value: "결제", count: 12),
                AutoGroupEntry(group: .date, value: "week", count: 5),
                AutoGroupEntry(group: .source, value: "direct", count: 27),
                AutoGroupEntry(group: .format, value: "image", count: 9),
                AutoGroupEntry(group: .format, value: "link", count: 7),
            ],
            bundles: [BundleEntry(name: "겨울캠페인", count: 2), BundleEntry(name: "빈묶음", count: 0)],
            savedSearches: [SavedSearchEntry(query: "텀블러 캠페인", count: 4)],
            filter: filter
        )
    }

    @Test func core가구역값을주면_매핑하면_전체묶음저장한찾기형식출처날짜태그차례인지() {
        // given
        let model = LoggedInTabsModel(onSignOut: {})

        // when
        model.showArchive(state())

        // then
        let sections = model.archivePresentation.sections
        #expect(sections.map(\.title) == [nil, "묶음", "저장한 찾기", "형식", "출처", "날짜", "태그 (AI 추정)"])
        #expect(sections[0].entries.map(\.label) == ["전체"])
        #expect(sections[1].entries.map(\.label) == ["겨울캠페인", "빈묶음"])
        #expect(sections[1].entries.map(\.count) == [2, 0])
        // 구역 안 차례는 서버가 준 그대로다(웹과 같음).
        #expect(sections[3].entries.map(\.label) == ["이미지", "링크"])
        #expect(sections[4].entries.map(\.label) == ["직접 넣음"])
        #expect(sections[5].entries.map(\.label) == ["이번 주"])
        #expect(sections[6].entries.map(\.label) == ["#결제"])
    }

    @Test func 저장한찾기가없을때_매핑하면_그구역을빼는지() {
        // given
        let model = LoggedInTabsModel(onSignOut: {})

        // when
        model.showArchive(ArchiveState(bundles: [BundleEntry(name: "겨울캠페인", count: 2)]))

        // then
        #expect(model.archivePresentation.sections.map(\.title) == [nil, "묶음"])
    }

    @Test func 지금거른조건이있을때_매핑하면_그칸을표시하고목록머리를그조건으로쓰는지() {
        // given
        let model = LoggedInTabsModel(onSignOut: {})

        // when
        model.showArchive(state(filter: .auto(group: .format, value: "image")))

        // then
        let current = model.archivePresentation.sections.flatMap(\.entries).filter(\.isCurrent).map(\.label)
        #expect(current == ["이미지"])
        #expect(model.archivePresentation.filterTitle == "형식 · 이미지")
    }

    @Test(arguments: [
        (ArchiveFilter.all, "전체"),
        (.bundle(name: "겨울캠페인"), "묶음 겨울캠페인"),
        (.savedSearch(query: "텀블러 캠페인"), "찾기 텀블러 캠페인"),
        (.auto(group: .tag, value: "결제"), "태그 (AI 추정) · #결제"),
    ])
    func 거른조건마다_매핑하면_웹과같은목록머리인지(filter: ArchiveFilter, title: String) {
        // given
        let model = LoggedInTabsModel(onSignOut: {})

        // when
        model.showArchive(state(filter: filter))

        // then
        #expect(model.archivePresentation.filterTitle == title)
    }

    @Test func 구역칸을누르면_core에그조건으로거르기를보내는지() throws {
        // given
        var sent: [ArchiveViewAction] = []
        let model = LoggedInTabsModel(onArchiveAction: { sent.append($0) }, onSignOut: {})
        model.showArchive(state())
        let entries = model.archivePresentation.sections.flatMap(\.entries)
        let bundle = try #require(entries.first { $0.label == "겨울캠페인" })
        let saved = try #require(entries.first { $0.label == "텀블러 캠페인" })
        let tag = try #require(entries.first { $0.label == "#결제" })
        let all = try #require(entries.first { $0.label == "전체" })

        // when
        model.selectArchiveSection(bundle.id)
        model.selectArchiveSection(saved.id)
        model.selectArchiveSection(tag.id)
        model.selectArchiveSection(all.id)
        model.selectArchiveSection("없는 칸")

        // then
        #expect(sent == [
            .select(filter: .bundle(name: "겨울캠페인")),
            .select(filter: .savedSearch(query: "텀블러 캠페인")),
            .select(filter: .auto(group: .tag, value: "결제")),
            .select(filter: .all),
        ])
    }
}
