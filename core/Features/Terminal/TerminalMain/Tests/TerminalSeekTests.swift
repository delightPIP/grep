import CommonDomain
import FeatureTerminalInterface
import FeatureTerminalTesting
import ItemDomain
import SearchDomain
import SearchTesting
import Testing

@testable import FeatureTerminal

/// #61: `찾기`(검색어·`#태그`), 0건 뒤 최근 3건, 찾기 결과 더 보기(commands 3절, ARC-002 규칙 5~8).
@MainActor
struct TerminalSeekTests {
    private let fixture = TerminalFixture()
    private var stubs: TerminalUseCaseStubs { fixture.stubs }
    private var listener: FakeTerminalListener { fixture.listener }
    private var state: TerminalViewState { fixture.state }

    /// 부모가 자료 수(34)를 넘긴 터미널 화면.
    private func attachLoaded() async {
        await fixture.attach()
    }

    private func send(_ action: TerminalViewAction) async {
        await fixture.send(action)
    }

    private static func item(_ number: Int, status: ItemStatus = .ready, summary: String? = "요약") -> ItemSummary {
        TerminalFixture.item(number, status: status, summary: summary)
    }

    private static func query(_ text: String, words: String, tags: [String] = []) -> SearchQuery {
        SearchQuery(text: text, words: words, tags: tags)
    }

    private static func searchCall(
        _ text: String, words: String, tags: [String] = [], cursor: String? = nil
    ) -> SearchItemsCall {
        SearchItemsCall(query: query(text, words: words, tags: tags), limit: 10, cursor: cursor, period: nil)
    }

    // MARK: 찾기 요청

    @Test(arguments: [
        ("찾기 tumbler", SearchQuery(text: "tumbler", words: "tumbler", tags: [])),
        ("seek pay widget", SearchQuery(text: "pay widget", words: "pay widget", tags: [])),
        ("찾기 결제", SearchQuery(text: "결제", words: "결제", tags: [])),
        ("찾기 #pay", SearchQuery(text: "#pay", words: "", tags: ["pay"])),
        ("찾기 #pay widget #ui", SearchQuery(text: "#pay widget #ui", words: "widget", tags: ["pay", "ui"])),
    ])
    func 터미널화면일때_찾기를치면_검색어와태그를나눠10건을요청하는지(typed: String, query: SearchQuery) async {
        // given
        await attachLoaded()

        // when
        await send(.submitted(text: typed))

        // then
        #expect(state.lines == [.prompt(text: typed)])
        #expect(state.input == "")
        #expect(stubs.searchItems.received == [SearchItemsCall(query: query, limit: 10, cursor: nil, period: nil)])
    }

    @Test(arguments: ["찾기", "seek", "찾기   "])
    func 터미널화면일때_찾기만치면_요청없이빠진인자줄을그리는지(typed: String) async {
        // given
        await attachLoaded()

        // when
        await send(.submitted(text: typed))

        // then
        #expect(state.lines == [.prompt(text: typed), .missingArgument(command: .seek)])
        #expect(stubs.requestCount == 0)
    }

    @Test(arguments: [("찾기 오늘", "최근 오늘"), ("찾기 지난주", "최근 지난주"), ("seek 3주전", "최근 3주전")])
    func 터미널화면일때_시점만붙여찾으면_요청없이검색어없음과최근안내를그리는지(typed: String, suggestion: String) async {
        // given: 시점만으로는 찾지 않는다. 그 기간 자료는 `최근 <시점>`이 보여 준다(commands 3절)
        await attachLoaded()

        // when
        await send(.submitted(text: typed))

        // then
        #expect(state.lines == [.prompt(text: typed), .missingArgument(command: .seek, suggestion: suggestion)])
        #expect(stubs.requestCount == 0)
    }

    @Test(arguments: ["찾기 #", "찾기 결제 #"])
    func 터미널화면일때_태그이름없이샵만치면_요청없이태그없음줄을그리는지(typed: String) async {
        // given
        await attachLoaded()

        // when
        await send(.submitted(text: typed))

        // then
        #expect(state.lines == [.prompt(text: typed), .missingTag])
        #expect(stubs.requestCount == 0)
    }

    // MARK: 찾기 결과

    @Test func 찾기를기다릴때_결과가오면_전체건수와함께결과줄을찍는지() async {
        // given
        let items = [Self.item(34), Self.item(33)]
        await attachLoaded()
        await send(.submitted(text: "찾기 #pay widget"))

        // when
        await fixture.respond(\.searchItems, TerminalFixture.found(items, total: 23, nextCursor: "33"))

        // then
        #expect(state.lines == [
            .prompt(text: "찾기 #pay widget"),
            .searchResult(query: Self.query("#pay widget", words: "widget", tags: ["pay"]), total: 23, items: items, hasMore: true),
        ])
    }

    @Test func 찾기를기다릴때_0건이오면_최근3건을요청하는지() async {
        // given
        await attachLoaded()
        await send(.submitted(text: "찾기 tumbler"))

        // when
        await fixture.respond(\.searchItems, TerminalFixture.found([], total: 0))

        // then
        #expect(state.lines == [.prompt(text: "찾기 tumbler")])
        #expect(stubs.fetchRecentItems.received == [FetchRecentItemsCall(limit: 3, cursor: nil, period: nil)])
    }

    @Test func 찾기가0건이라최근을기다릴때_최근자료가오면_0건줄과최근자료를찍는지() async {
        // given
        let recent = [Self.item(34), Self.item(33), Self.item(32)]
        await attachLoaded()
        await send(.submitted(text: "찾기 tumbler"))
        await fixture.respond(\.searchItems, TerminalFixture.found([], total: 0))

        // when
        await fixture.respond(\.fetchRecentItems, TerminalFixture.recent(recent, nextCursor: "32"))

        // then
        #expect(state.lines == [
            .prompt(text: "찾기 tumbler"),
            .noResults(query: Self.query("tumbler", words: "tumbler"), recent: recent),
        ])
    }

    @Test func 찾기가0건이라최근을기다릴때_최근을받지못하면_최근자료없이0건줄을찍는지() async {
        // given
        await attachLoaded()
        await send(.submitted(text: "찾기 tumbler"))
        await fixture.respond(\.searchItems, TerminalFixture.found([], total: 0))

        // when
        await fixture.respond(\.fetchRecentItems, .failed(.timedOut))

        // then
        #expect(state.lines == [
            .prompt(text: "찾기 tumbler"),
            .noResults(query: Self.query("tumbler", words: "tumbler"), recent: []),
        ])
    }

    @Test(arguments: [CommandFailure.disconnected, .timedOut, .serverError])
    func 찾기를기다릴때_받지못하면_명령실패와다시칠명령을찍는지(reason: CommandFailure) async {
        // given
        await attachLoaded()
        await send(.submitted(text: "찾기 tumbler"))

        // when
        await fixture.respond(\.searchItems, .failed(reason))

        // then
        #expect(state.lines == [.prompt(text: "찾기 tumbler"), .commandFailed(command: .seek, reason: reason, retry: "찾기 tumbler")])
    }

    @Test func 찾기를기다릴때_세션이만료됐다고오면_친줄을들려만료를알리는지() async {
        // given
        await attachLoaded()
        await send(.submitted(text: "찾기 tumbler"))

        // when
        await fixture.respond(\.searchItems, .sessionExpired)

        // then
        #expect(listener.expiredInputs == ["찾기 tumbler"])
    }

    // MARK: 찾기 결과 더 보기

    @Test func 더보기있는찾기결과일때_더보기를누르면_같은조건과받아둔커서로다음쪽을요청하는지() async {
        // given
        await attachLoaded()
        await send(.submitted(text: "찾기 #pay widget"))
        await fixture.respond(\.searchItems, TerminalFixture.found([Self.item(34), Self.item(33)], total: 3, nextCursor: "33"))

        // when
        await send(.moreRequested)

        // then
        #expect(stubs.searchItems.received.last == Self.searchCall("#pay widget", words: "widget", tags: ["pay"], cursor: "33"))
    }

    @Test func 찾기다음쪽을기다릴때_마지막쪽이오면_같은결과줄에이어붙이고더보기를빼는지() async {
        // given
        let first = [Self.item(34), Self.item(33)]
        let query = Self.query("tumbler", words: "tumbler")
        await attachLoaded()
        await send(.submitted(text: "찾기 tumbler"))
        await fixture.respond(\.searchItems, TerminalFixture.found(first, total: 3, nextCursor: "33"))
        await send(.moreRequested)

        // when
        await fixture.respond(\.searchItems, TerminalFixture.found([Self.item(32)], total: 3))

        // then
        #expect(state.lines == [
            .prompt(text: "찾기 tumbler"),
            .searchResult(query: query, total: 3, items: first + [Self.item(32)], hasMore: false),
        ])
    }

    @Test func 찾기다음쪽을기다릴때_서버에닿지못하면_결과는두고찾기실패를찍는지() async {
        // given
        let first = [Self.item(34), Self.item(33)]
        let query = Self.query("tumbler", words: "tumbler")
        await attachLoaded()
        await send(.submitted(text: "찾기 tumbler"))
        await fixture.respond(\.searchItems, TerminalFixture.found(first, total: 3, nextCursor: "33"))
        await send(.moreRequested)

        // when
        await fixture.respond(\.searchItems, .failed(.timedOut))

        // then
        #expect(state.lines == [
            .prompt(text: "찾기 tumbler"),
            .searchResult(query: query, total: 3, items: first, hasMore: true),
            .commandFailed(command: .seek, reason: .timedOut, retry: "찾기 tumbler"),
        ])
    }

    @Test func 더보기있는최근목록이있을때_찾기결과가오면_앞목록의더보기를빼고찾기결과에만두는지() async {
        // given
        let recent = [Self.item(34), Self.item(33)]
        await attachLoaded()
        await send(.submitted(text: "최근 2"))
        await fixture.respond(\.fetchRecentItems, TerminalFixture.recent(recent, nextCursor: "33"))
        await send(.submitted(text: "찾기 tumbler"))

        // when
        await fixture.respond(\.searchItems, TerminalFixture.found([Self.item(34)], total: 2, nextCursor: "34"))
        await send(.moreRequested)

        // then
        #expect(state.lines == [
            .prompt(text: "최근 2"),
            .recentList(items: recent, hasMore: false),
            .prompt(text: "찾기 tumbler"),
            .searchResult(query: Self.query("tumbler", words: "tumbler"), total: 2, items: [Self.item(34)], hasMore: true),
        ])
        #expect(stubs.searchItems.received.last == Self.searchCall("tumbler", words: "tumbler", cursor: "34"))
    }

    @Test func 더보기있는찾기결과가있을때_최근목록이오면_찾기결과의더보기를빼는지() async {
        // given
        let found = [Self.item(34)]
        await attachLoaded()
        await send(.submitted(text: "찾기 tumbler"))
        await fixture.respond(\.searchItems, TerminalFixture.found(found, total: 2, nextCursor: "34"))
        await send(.submitted(text: "최근"))

        // when
        await fixture.respond(\.fetchRecentItems, TerminalFixture.recent([Self.item(34)]))

        // then
        #expect(state.lines == [
            .prompt(text: "찾기 tumbler"),
            .searchResult(query: Self.query("tumbler", words: "tumbler"), total: 2, items: found, hasMore: false),
            .prompt(text: "최근"),
            .recentList(items: [Self.item(34)], hasMore: false),
        ])
    }

    // MARK: 찾기 결과의 처리 중 자료(ARC-005 규칙 10)

    @Test func 찾기결과에처리중자료가있을때_처리가끝나면_결과줄의자료를그자리에서바꾸는지() async {
        // given
        let waiting = Self.item(34, status: .processing, summary: nil)
        let done = Self.item(34, status: .ready, summary: "끝난 요약")
        let query = Self.query("tumbler", words: "tumbler")
        await attachLoaded()
        await send(.submitted(text: "찾기 tumbler"))
        await fixture.respond(\.searchItems, TerminalFixture.found([waiting], total: 1))
        await stubs.pollTimer.advance(by: .seconds(2))

        // when
        await fixture.respond(\.fetchItemStatuses, .found(items: [done], missing: []))

        // then
        #expect(stubs.fetchItemStatuses.received == [[34]])
        #expect(state.lines == [.prompt(text: "찾기 tumbler"), .searchResult(query: query, total: 1, items: [done], hasMore: false)])
        #expect(state.processingCount == 0)
    }
}
