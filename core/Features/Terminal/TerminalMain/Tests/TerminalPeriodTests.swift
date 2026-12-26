import FeatureTerminalInterface
import SearchDomain
import SearchTesting
import Testing
@testable import FeatureTerminal

@MainActor
struct TerminalPeriodTests {
    @Test(arguments: ["최근 지난주", "찾기 결제 지난주", "찾기 결제 지난주 | 넘기기"])
    func 시점을붙인명령일때_엔터로치면_기기날짜로읽은구간을보내는지(command: String) async {
        // given: 오늘은 2026-11-28(토), 한국 시간
        let fixture = TerminalFixture()
        await fixture.attach(itemCount: 10)

        // when
        await fixture.submit(command)

        // then
        let sent = fixture.stubs.fetchRecentItems.received.compactMap(\.period) + fixture.stubs.searchItems.received.compactMap(\.period)
        #expect(sent == [Period(label: "지난주", from: "2026-11-16T00:00:00+09:00", to: "2026-11-23T00:00:00+09:00")])
    }

    @Test func 최근시점으로조회할때_서버가total을주면_recentList에total과period를채우는지() async {
        // given
        let fixture = TerminalFixture()
        await fixture.attach(itemCount: 30)
        let item = TerminalFixture.item(1)

        // when
        await fixture.submit("최근 지난달")
        await fixture.respond(\.fetchRecentItems, TerminalFixture.recent([item], total: 23, nextCursor: "c2"))

        // then
        #expect(fixture.stubs.fetchRecentItems.received.last?.period?.label == "지난달")
        guard case .recentList(let items, let hasMore, let total, let period) = fixture.state.lines.last else {
            Issue.record("Expected recentList")
            return
        }
        #expect(items == [item])
        #expect(hasMore)
        #expect(total == 23)
        #expect(period?.label == "지난달")
    }

    @Test func 시점찾기가0건일때_noResults에period를채우는지() async {
        // given
        let fixture = TerminalFixture()
        await fixture.attach(itemCount: 10)

        // when
        await fixture.submit("찾기 결제 지난달")
        await fixture.respond(\.searchItems, TerminalFixture.found([], total: 0))
        await fixture.respond(\.fetchRecentItems, TerminalFixture.recent([]))

        // then
        guard case .noResults(let query, _, let period, _) = fixture.state.lines.last else {
            Issue.record("Expected noResults")
            return
        }
        #expect(query.words == "결제")
        #expect(period?.label == "지난달")
    }
}
