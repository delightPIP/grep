import FeatureTerminalAdapter
import FeatureTerminalInterface
import FeatureTerminalUI
import SearchDomain
import Testing

/// 찾아두기 줄과 찾아둔 검색 지우기 확인 시트(#207, ARC-012, MOB-002 규칙 4). 문구는 웹 `lines/search.tsx`·`output-line.tsx`와 같다.
struct TerminalGatherMapperTests {
    private func lines(_ line: TerminalViewState.Line) -> [TerminalOutputBlockLine] {
        TerminalStateMapper.map(TerminalViewState(lines: [line])).blocks.first?.lines ?? []
    }

    @Test func 새로찾아뒀을때_결과가있으면_건수와보관함안내를보이는지() {
        // given / when
        let result = lines(.searchSaved(query: "결제", total: 4, already: false))

        // then
        #expect(result == [
            .status(tone: .ok, boldPrefix: nil, body: "찾아둠: 결제  4건"),
            .status(tone: .info, boldPrefix: nil, body: "보관함 저장한 찾기에 있음"),
        ])
    }

    @Test func 새로찾아뒀을때_결과가0건이면_저장되면모인다고안내하는지() {
        // given / when
        let result = lines(.searchSaved(query: "환불", total: 0, already: false))

        // then
        #expect(result == [
            .status(tone: .ok, boldPrefix: nil, body: "찾아둠: 환불  0건"),
            .status(tone: .info, boldPrefix: nil, body: "맞는 자료가 저장되면 모임"),
        ])
    }

    @Test func 이미찾아둔검색어일때_매핑하면_이미찾아둠경고만보이는지() {
        // given / when
        let result = lines(.searchSaved(query: "결제", total: 4, already: true))

        // then
        #expect(result == [.status(tone: .warn, boldPrefix: nil, body: "이미 찾아둠: 결제")])
    }

    @Test func 찾아둔것이없을때_목록을매핑하면_없음과찾아두기칩을보이는지() {
        // given / when
        let result = lines(.savedSearchList(searches: []))

        // then
        #expect(result == [
            .status(tone: .info, boldPrefix: nil, body: "찾아둔 것 없음"),
            .chipLine(prefix: "→ ", chips: [TerminalChip(label: "찾아두기 <검색어>", command: "찾아두기 ")], suffix: "", tone: nil),
        ])
    }

    @Test func 찾아둔것이있을때_목록을매핑하면_개수머리와검색어칩과건수를보이는지() {
        // given / when
        let result = lines(.savedSearchList(searches: [SavedSearchEntry(query: "결제 #위젯", count: 7), SavedSearchEntry(query: "환불", count: 0)]))

        // then
        #expect(result == [
            .plain(text: "2개 찾아둠", dim: false),
            .chipLine(prefix: "", chips: [TerminalChip(label: "결제 #위젯", command: "찾아두기 결제 #위젯")], suffix: "  7건", tone: nil),
            .chipLine(prefix: "", chips: [TerminalChip(label: "환불", command: "찾아두기 환불")], suffix: "  0건", tone: nil),
        ])
    }

    @Test func 시점을붙여찾아두려할때_매핑하면_오류와시점뺀명령칩을보이는지() {
        // given / when
        let result = lines(.savedSearchPeriod(period: "지난달", suggestion: "찾아두기 결제"))

        // then
        #expect(result == [
            .status(tone: .error, boldPrefix: nil, body: "시점은 찾아두지 않음: 지난달"),
            .chipLine(prefix: "→ ", chips: [TerminalChip(label: "찾아두기 결제", command: "찾아두기 결제")], suffix: "", tone: nil),
        ])
    }

    @Test func 너무길거나지웠거나없을때_매핑하면_웹과같은문구인지() {
        // given / when / then
        #expect(lines(.savedSearchTooLong) == [.status(tone: .error, boldPrefix: nil, body: "검색어 40자 초과")])
        #expect(lines(.savedSearchDeleted(query: "결제")) == [.status(tone: .ok, boldPrefix: nil, body: "지움  찾아둔 결제")])
        #expect(lines(.savedSearchNotFound(query: "결제")) == [.status(tone: .error, boldPrefix: nil, body: "찾아둔 것 없음: 결제")])
    }

    @Test func 찾아둔검색지우기확인일때_매핑하면_확인줄과지우기시트를띄우는지() {
        // given
        let state = TerminalViewState(lines: [
            .prompt(text: "찾아두기 지우기 결제"),
            .savedSearchDeleteConfirm(query: "결제"),
        ])

        // when
        let presentation = TerminalStateMapper.map(state)

        // then
        #expect(presentation.blocks.first?.lines.last
            == .status(tone: .warn, boldPrefix: "지우기?", body: " 찾아둔 결제 (자료는 남음)"))
        #expect(presentation.pendingConfirm == TerminalConfirmPrompt(
            question: "지우기? 찾아둔 결제 (자료는 남음)",
            answer: "지우기"
        ))
    }

    // MARK: - 찾기 결과 끝 `→ 찾아두기 <검색어>`(ARC-012 규칙 9, U10-B-02)

    private func searchLines(isSavedSearch: Bool?, extra: [TerminalViewState.Line] = []) -> [TerminalOutputBlockLine] {
        let search = TerminalViewState.Line.searchResult(
            query: SearchQuery(text: "결제", words: "결제", tags: []),
            total: 0,
            items: [],
            hasMore: false,
            isSavedSearch: isSavedSearch
        )
        return TerminalStateMapper.map(TerminalViewState(lines: [.prompt(text: "찾기 결제")] + extra + [search]))
            .blocks.first?.lines ?? []
    }

    private static let gatherChip = TerminalOutputBlockLine.chipLine(
        prefix: "→ ",
        chips: [TerminalChip(label: "찾아두기 결제", command: "찾아두기 결제")],
        suffix: "",
        tone: nil
    )

    @Test func 찾아두지않은검색어일때_찾기결과를매핑하면_끝에찾아두기칩을두는지() {
        // given / when
        let result = searchLines(isSavedSearch: false)

        // then
        #expect(result.last == Self.gatherChip)
    }

    @Test func 찾아둔지모를때_찾기결과를매핑하면_끝에찾아두기칩을두는지() {
        // given / when
        let result = searchLines(isSavedSearch: nil)

        // then
        #expect(result.last == Self.gatherChip)
    }

    @Test func 이미찾아둔검색어일때_찾기결과를매핑하면_찾아두기칩을두지않는지() {
        // given / when
        let result = searchLines(isSavedSearch: true)

        // then
        #expect(!result.contains(Self.gatherChip))
    }

    @Test func 같은블록에찾아두기결과가있을때_찾기결과를매핑하면_찾아두기칩을두지않는지() {
        // given / when
        let result = searchLines(isSavedSearch: nil, extra: [.searchSaved(query: "결제", total: 0, already: false)])

        // then
        #expect(!result.contains(Self.gatherChip))
    }
}
