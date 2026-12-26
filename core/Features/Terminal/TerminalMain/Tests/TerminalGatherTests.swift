import FeatureTerminalInterface
import ItemDomain
import SearchDomain
import SearchTesting
import Testing

@testable import FeatureTerminal

/// #134 찾아두기(ARC-012).
@MainActor
struct TerminalGatherTests {
    @Test func 검색어를찾아둘때_새로저장되면_찾아둠줄과결과목록을찍는지() async {
        // given
        let fixture = TerminalFixture()
        await fixture.attach()
        let item = TerminalFixture.item(140)

        // when
        await fixture.submit("찾아두기  텀블러   캠페인 ")
        await fixture.respond(\.saveSearch, .success(SavedSearch(query: "텀블러 캠페인", count: 1, already: false)))
        await fixture.respond(\.searchItems, TerminalFixture.found([item], total: 1, isSavedSearch: true))

        // then
        #expect(fixture.stubs.saveSearch.received == ["텀블러 캠페인"])
        #expect(fixture.stubs.searchItems.received == [SearchItemsCall(
            query: SearchQuery(text: "텀블러 캠페인", words: "텀블러 캠페인", tags: []), limit: 10, cursor: nil, period: nil
        )])
        #expect(Array(fixture.state.lines.suffix(2)) == [
            .searchSaved(query: "텀블러 캠페인", total: 1, already: false),
            .searchResult(
                query: SearchQuery(text: "텀블러 캠페인", words: "텀블러 캠페인", tags: []),
                total: 1, items: [item], hasMore: false, isSavedSearch: true
            ),
        ])
    }

    @Test func 이미찾아둔검색어일때_찾아두면_이미있음으로찍는지() async {
        // given
        let fixture = TerminalFixture()
        await fixture.attach()

        // when
        await fixture.submit("찾아두기 #캠페인")
        await fixture.respond(\.saveSearch, .success(SavedSearch(query: "#캠페인", count: 0, already: true)))
        await fixture.respond(\.searchItems, TerminalFixture.found([], total: 0, isSavedSearch: true))

        // then
        #expect(fixture.state.lines.last == .searchSaved(query: "#캠페인", total: 0, already: true))
    }

    @Test func 마지막낱말이시점일때_찾아두면_요청없이시점거부와제안을찍는지() async {
        // given
        let fixture = TerminalFixture()
        await fixture.attach()

        // when
        await fixture.submit("찾아두기 텀블러 지난주")

        // then
        #expect(fixture.stubs.requestCount == 0)
        #expect(fixture.state.lines.last == .savedSearchPeriod(period: "지난주", suggestion: "찾아두기 텀블러"))
    }

    @Test func 시점을따옴표로감쌌을때_찾아두면_저장을요청하는지() async {
        // given
        let fixture = TerminalFixture()
        await fixture.attach()

        // when
        await fixture.submit(#"찾아두기 "지난달""#)

        // then
        #expect(fixture.stubs.saveSearch.received == [#""지난달""#])
    }

    @Test func 검색어가40자를넘을때_찾아두면_요청없이너무긺줄을찍는지() async {
        // given
        let fixture = TerminalFixture()
        await fixture.attach()

        // when
        await fixture.submit("찾아두기 " + String(repeating: "가", count: 41))

        // then
        #expect(fixture.stubs.requestCount == 0)
        #expect(fixture.state.lines.last == .savedSearchTooLong)
    }

    @Test func 찾아두기만쳤을때_서버가목록을주면_찾아둔목록줄을찍는지() async {
        // given
        let fixture = TerminalFixture()
        await fixture.attach()

        // when
        await fixture.submit("gather")
        await fixture.respond(\.fetchSavedSearches, .success([
            SavedSearchEntry(query: "텀블러", count: 4), SavedSearchEntry(query: "겨울", count: 0),
        ]))

        // then
        #expect(fixture.stubs.fetchSavedSearches.received.count == 1)
        #expect(fixture.state.lines.last == .savedSearchList(searches: [
            SavedSearchEntry(query: "텀블러", count: 4), SavedSearchEntry(query: "겨울", count: 0),
        ]))
    }

    @Test func 찾아둔것을지울때_지우기를다시치면_지우는지() async {
        // given
        let fixture = TerminalFixture()
        await fixture.attach()

        // when
        await fixture.submit("찾아두기 텀블러 캠페인 지우기")
        let asked = fixture.state.lines.last == .savedSearchDeleteConfirm(query: "텀블러 캠페인")
        let requestsBeforeConfirm = fixture.stubs.requestCount
        await fixture.submit("지우기")
        await fixture.respond(\.deleteSavedSearch, .success(true))

        // then
        #expect(asked)
        #expect(requestsBeforeConfirm == 0)
        #expect(fixture.stubs.deleteSavedSearch.received == ["텀블러 캠페인"])
        #expect(fixture.state.lines.last == .savedSearchDeleted(query: "텀블러 캠페인"))
    }

    @Test func 없는찾아둔것을지울때_서버가없다고답하면_찾아둔것없음줄을찍는지() async {
        // given
        let fixture = TerminalFixture()
        await fixture.attach()
        await fixture.submit("찾아두기 텀블러 지우기")

        // when
        await fixture.submit("지우기")
        await fixture.respond(\.deleteSavedSearch, .notFound)

        // then
        #expect(fixture.state.lines.last == .savedSearchNotFound(query: "텀블러"))
    }

    @Test func 이어쓰기일때_찾아두고결과가5건이하면_바로넘기는지() async {
        // given
        let fixture = TerminalFixture()
        await fixture.attach()

        // when
        await fixture.submit("찾아두기 텀블러 | 넘기기")
        await fixture.respond(\.saveSearch, .success(SavedSearch(query: "텀블러", count: 1, already: false)))
        await fixture.respond(\.searchItems, TerminalFixture.found([TerminalFixture.item(140)], total: 1, isSavedSearch: true))
        await fixture.respond(\.composeHandoff, TerminalFixture.composed(TerminalFixture.handoff([140])))

        // then
        #expect(fixture.stubs.composeHandoff.received == [[140]])
        #expect(fixture.stubs.copyHandoffText.received == [TerminalFixture.handoff([140]).text])
        #expect(fixture.state.lines.contains(.searchSaved(query: "텀블러", total: 1, already: false)))
    }

    @Test func 찾기결과에찾아둔여부가오면_결과줄에그대로넘기는지() async {
        // given
        let fixture = TerminalFixture()
        await fixture.attach()
        let item = TerminalFixture.item(140)

        // when
        await fixture.submit("찾기 텀블러")
        await fixture.respond(\.searchItems, TerminalFixture.found([item], total: 1, isSavedSearch: false))

        // then
        #expect(fixture.state.lines.last == .searchResult(
            query: SearchQuery(text: "텀블러", words: "텀블러", tags: []),
            total: 1, items: [item], hasMore: false, isSavedSearch: false
        ))
    }

    @Test func 찾아두기줄이있을때_기록을남기고읽으면_같은줄로되살리는지() {
        // given
        let lines: [TerminalViewState.Line] = [
            .searchSaved(query: "텀블러", total: 4, already: true),
            .searchResult(
                query: SearchQuery(text: "텀블러", words: "텀블러", tags: []),
                total: 1, items: [TerminalFixture.item(140)], hasMore: false, isSavedSearch: true
            ),
            .savedSearchList(searches: [SavedSearchEntry(query: "텀블러", count: 4)]),
            .savedSearchPeriod(period: "지난주", suggestion: "찾아두기 텀블러"),
            .savedSearchTooLong,
            .savedSearchDeleteConfirm(query: "텀블러"),
            .savedSearchDeleted(query: "텀블러"),
            .savedSearchNotFound(query: "텀블러"),
        ]

        // when
        let restored = TerminalHistory.decode(
            TerminalHistory.encode(TerminalHistory.Snapshot(lines: lines, input: "", selection: []))
        )

        // then
        #expect(restored?.lines == lines)
    }
}
