import CommonDomain
import ItemDomain
import NetworkInfrastructure
import NetworkTesting
import SearchData
import SearchDomain
import SearchInfrastructure
import Testing

/// 최근·찾기·번호 확인·찾아두기 요청의 경로와 응답 해석(COM-008, ARC-001, ARC-002, ARC-012).
@MainActor
struct SearchRequestTests {
    private nonisolated static let period = Period(label: "지난달", from: "2026-10-01T00:00:00+09:00", to: "2026-11-01T00:00:00+09:00")
    private nonisolated static let periodQuery = "from=2026-10-01T00%3A00%3A00%2B09%3A00&to=2026-11-01T00%3A00%3A00%2B09%3A00"
    private nonisolated static let item = ItemSummary(
        number: 140, kind: .link, title: "자료 140", source: "example.com", status: .ready,
        listSummary: "요약", summarySource: .ai, tags: ["ui"], savedAt: "2026-11-27T10:00:00+09:00"
    )
    private nonisolated static let itemJSON = #"{"number":140,"kind":"link","title":"자료 140","source":"example.com","status":"ready","#
        + #""blockedReason":null,"listSummary":"요약","summarySource":"ai","partialNote":null,"tags":["ui"],"matchedIn":null,"#
        + #""savedAt":"2026-11-27T10:00:00+09:00"}"#

    private let transport = FakeHTTPTransport()
    private let tokens = FakeAccessTokenProvider(token: "tok")
    private var api: RemoteAPI { RemoteAPI(httpTransport: transport, tokenProvider: tokens) }
    private var search: SearchRepositoryImpl { SearchRepositoryImpl(remote: SearchRemoteDataSourceImpl(api: api)) }
    private var saved: SavedSearchRepositoryImpl { SavedSearchRepositoryImpl(remote: SavedSearchRemoteDataSourceImpl(api: api)) }

    // MARK: 최근

    @Test(arguments: [
        (nil, nil, "/items?limit=10"),
        ("c 2", nil, "/items?limit=10&cursor=c%202"),
        (nil, SearchRequestTests.period, "/items?limit=10&" + SearchRequestTests.periodQuery),
    ] as [(String?, Period?, String)])
    func 최근을받을때_커서나시점을주면_경로에넣는지(cursor: String?, period: Period?, path: String) async {
        // given
        let search = search

        // when
        let outcome = await transport.exchange(.json(#"{"items":[\#(Self.itemJSON)],"total":23,"nextCursor":"c2"}"#)) {
            await search.recent(limit: 10, cursor: cursor, period: period)
        }

        // then
        #expect(transport.requests == [HTTPRequest(method: .get, path: path, headers: ["Authorization": "Bearer tok"])])
        #expect(outcome == .page(items: [Self.item], total: 23, nextCursor: "c2"))
    }

    // MARK: 찾기

    @Test(arguments: [
        (SearchQuery(text: "pay #ui", words: "pay", tags: ["ui"]), nil, nil, "/items/search?q=pay&tag=ui&limit=10"),
        (SearchQuery(text: "#ui", words: "", tags: ["ui"]), nil, nil, "/items/search?tag=ui&limit=10"),
        (
            SearchQuery(text: "텀블러 캠페인", words: "텀블러 캠페인", tags: []), nil, nil,
            "/items/search?q=%ED%85%80%EB%B8%94%EB%9F%AC%20%EC%BA%A0%ED%8E%98%EC%9D%B8&limit=10"
        ),
        (
            SearchQuery(text: "pay", words: "pay", tags: []), "next", SearchRequestTests.period,
            "/items/search?q=pay&limit=10&cursor=next&" + SearchRequestTests.periodQuery
        ),
    ] as [(SearchQuery, String?, Period?, String)])
    func 찾을때_검색어와태그와시점을주면_경로에넣는지(query: SearchQuery, cursor: String?, period: Period?, path: String) async {
        // given
        let search = search

        // when
        _ = await transport.exchange(.json(#"{"items":[],"total":0,"nextCursor":null}"#)) {
            await search.search(query, limit: 10, cursor: cursor, period: period)
        }

        // then
        #expect(transport.requests == [HTTPRequest(method: .get, path: path, headers: ["Authorization": "Bearer tok"])])
    }

    @Test(arguments: [
        (#""isSavedSearch":true"#, true, []),
        (#""isSavedSearch":false"#, false, []),
        (#""related":[\#(SearchRequestTests.itemJSON)]"#, nil, [SearchRequestTests.item]),
    ] as [(String, Bool?, [ItemSummary])])
    func 찾기응답에_찾아둔여부나뜻이가까운자료가오면_그대로돌려주는지(field: String, isSaved: Bool?, related: [ItemSummary]) async {
        // given
        let search = search
        let query = SearchQuery(text: "보온병", words: "보온병", tags: [])

        // when
        let outcome = await transport.exchange(.json(#"{"items":[],"total":0,"nextCursor":null,\#(field)}"#)) {
            await search.search(query, limit: 10, cursor: nil, period: nil)
        }

        // then
        #expect(outcome == .page(items: [], total: 0, nextCursor: nil, isSavedSearch: isSaved, related: related))
    }

    @Test(arguments: [
        (FakeHTTPTransport.Reply.json(#"{"code":"session_expired"}"#, status: 401), SearchPageOutcome.sessionExpired),
        (.json(#"{"code":"invalid_token"}"#, status: 401), .failed(.serverError)),
        (.json(#"{"code":"internal"}"#, status: 500), .failed(.serverError)),
        (.json("{}"), .failed(.serverError)),
        (.failure(.unreachable), .failed(.disconnected)),
        (.failure(.timedOut), .failed(.timedOut)),
        (.failure(.cancelled), .cancelled),
    ])
    func 찾기가실패할때_부르면_이유를나눠돌려주는지(reply: FakeHTTPTransport.Reply, expected: SearchPageOutcome) async {
        // given
        let search = search

        // when
        let outcome = await transport.exchange(reply) {
            await search.search(SearchQuery(text: "pay", words: "pay", tags: []), limit: 10, cursor: nil, period: nil)
        }

        // then
        #expect(outcome == expected)
    }

    // MARK: 번호 확인

    @Test func 번호가여럿일때_확인하면_친순서로경로에넣는지() async {
        // given
        let search = search

        // when
        let outcome = await transport.exchange(.json(#"{"items":[\#(Self.itemJSON)],"missing":[25]}"#)) {
            await search.statuses(of: [140, 25])
        }

        // then
        #expect(transport.requests.last?.path == "/items/status?numbers=140,25")
        #expect(outcome == .found(items: [Self.item], missing: [25]))
    }

    /// 만료가 아닌 401은 다시 물어도 같은 답이라 폴링을 멈추게 따로 알린다(ARC-005 규칙 10).
    @Test(arguments: [("session_expired", ItemLookupOutcome.sessionExpired), ("invalid_token", .unauthorized)])
    func 번호확인이401일때_부르면_만료와인증거절을나누는지(code: String, expected: ItemLookupOutcome) async {
        // given
        let search = search

        // when
        let outcome = await transport.exchange(.json(#"{"code":"\#(code)"}"#, status: 401)) { await search.statuses(of: [1]) }

        // then
        #expect(outcome == expected)
    }

    // MARK: 찾아두기

    @Test func 새검색어일때_찾아두면_검색어를본문으로보내고새로찾아둠으로돌려주는지() async {
        // given
        let saved = saved

        // when
        let outcome = await transport.exchange(.json(#"{"query":"\"지난달\"","count":1}"#, status: 201)) {
            await saved.save(query: #""지난달""#)
        }

        // then
        #expect(transport.requests.last?.method == .put)
        #expect(transport.requests.last?.path == "/saved-searches")
        #expect(transport.requests.last?.body == #"{"query":"\"지난달\""}"#)
        #expect(outcome == .success(SavedSearch(query: #""지난달""#, count: 1, already: false)))
    }

    @Test func 찾아둔검색이있을때_목록을받으면_검색어와건수를돌려주는지() async {
        // given
        let saved = saved

        // when
        let outcome = await transport.exchange(.json(#"{"searches":[{"query":"텀블러","count":4},{"query":"겨울","count":0}]}"#)) {
            await saved.list()
        }

        // then
        #expect(transport.requests.last?.method == .get)
        #expect(transport.requests.last?.path == "/saved-searches")
        #expect(outcome == .success([SavedSearchEntry(query: "텀블러", count: 4), SavedSearchEntry(query: "겨울", count: 0)]))
    }

    @Test(arguments: [(204, "", SavedSearchOutcome<Bool>.success(true)), (404, #"{"code":"not_found"}"#, .notFound)])
    func 찾아둔검색을지울때_서버가답하면_지움과없음을나누는지(status: Int, json: String, expected: SavedSearchOutcome<Bool>) async {
        // given
        let saved = saved

        // when
        let outcome = await transport.exchange(.json(json, status: status)) { await saved.delete(query: "텀블러 캠페인") }

        // then
        #expect(transport.requests.last?.method == .delete)
        #expect(transport.requests.last?.path == "/saved-searches?query=%ED%85%80%EB%B8%94%EB%9F%AC%20%EC%BA%A0%ED%8E%98%EC%9D%B8")
        #expect(outcome == expected)
    }

    @Test func 로그인하지않았을때_찾거나찾아두면_요청없이세션만료인지() async {
        // given
        let (search, saved) = (search, saved)
        tokens.token = nil

        // when
        let recent = await search.recent(limit: 10, cursor: nil, period: nil)
        let found = await search.search(SearchQuery(text: "a", words: "a", tags: []), limit: 10, cursor: nil, period: nil)
        let statuses = await search.statuses(of: [1])
        let list = await saved.list()
        let added = await saved.save(query: "a")
        let deleted = await saved.delete(query: "a")

        // then
        #expect(recent == .sessionExpired)
        #expect(found == .sessionExpired)
        #expect(statuses == .sessionExpired)
        #expect(list == .sessionExpired)
        #expect(added == .sessionExpired)
        #expect(deleted == .sessionExpired)
        #expect(transport.requests.isEmpty)
    }
}
