import FeatureTerminalAdapter
import FeatureTerminalInterface
import FeatureTerminalUI
import ItemDomain
import SearchDomain
import Testing

/// 찾기 0건 뒤 뜻이 가까운 자료(#212, #128, ADR-BCK-016). 문구는 웹 `lines/search.tsx`의 `NoResultsList`와 같다.
struct TerminalRelatedResultsMapperTests {
    private let query = SearchQuery(text: "환불 규정", words: "환불 규정", tags: [])

    @Test func 뜻이가까운자료가있을때_매핑하면_최근저장대신그자료를머리줄과보이는지() {
        // given
        let related = [makeItem(number: 88), makeItem(number: 41)]
        let state = TerminalViewState(lines: [.noResults(query: query, recent: [makeItem(number: 131)], related: related)])

        // when
        let lines = TerminalStateMapper.map(state).blocks.first?.lines ?? []

        // then
        #expect(lines.count == 3)
        #expect(lines[0] == .status(tone: .info, boldPrefix: nil, body: #"0건: "환불 규정""#))
        #expect(lines[1] == .status(tone: .info, boldPrefix: nil, body: "뜻이 가까운 자료 2건 (낱말은 다름)"))
        guard case .list(let header, let rows, let hasMore) = lines[2] else {
            Issue.record("뜻이 가까운 자료는 목록 줄이어야 한다")
            return
        }
        #expect(header == nil)
        #expect(rows.map(\.number) == [88, 41])
        #expect(!hasMore)
    }

    @Test func 시점이붙은0건에뜻이가까운자료가있을때_매핑하면_기간없이줄을위에두는지() {
        // given
        let period = Period(label: "지난달", from: "2026-09-30T15:00:00Z", to: "2026-10-31T15:00:00Z")
        let state = TerminalViewState(lines: [.noResults(query: query, recent: [], period: period, related: [makeItem(number: 88)])])

        // when
        let lines = TerminalStateMapper.map(state).blocks.first?.lines ?? []

        // then
        #expect(lines.count == 4)
        #expect(lines[1] == .commandHint(prefix: "→ 기간 없이: ", command: "찾기 환불 규정", suffix: ""))
        #expect(lines[2] == .status(tone: .info, boldPrefix: nil, body: "뜻이 가까운 자료 1건 (낱말은 다름)"))
    }

    private func makeItem(number: Int) -> ItemSummary {
        ItemSummary(number: number, kind: .link, title: "자료 \(number)", source: "example.com", status: .ready, tags: [], savedAt: "2026-11-26T05:03:00Z")
    }
}
