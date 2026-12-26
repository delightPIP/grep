#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif
import BundleDomain
import CommonDomain
import ItemDomain
import NetworkInfrastructure
import NetworkTesting
import SearchData
import SearchDomain
import Testing
import TimeInfrastructure

/// 보관함 요청의 경로와 응답 해석(ARC-007, ARC-003 규칙 18, ARC-012).
@MainActor
struct ArchiveRepositoryImplTests {
    private nonisolated static let itemJSON = #"{"number":7,"kind":"link","title":"자료 7","source":"example.com","status":"ready","#
        + #""tags":[],"savedAt":"2026-11-27T10:00:00+09:00"}"#
    private nonisolated static let item = ItemSummary(
        number: 7, kind: .link, title: "자료 7", source: "example.com", status: .ready, tags: [],
        savedAt: "2026-11-27T10:00:00+09:00"
    )

    private let transport = FakeHTTPTransport()
    private let tokens = FakeAccessTokenProvider(token: "tok")

    /// 2026-11-28(토) 13:00 한국 시간, 기기 시간대 Asia/Seoul.
    private func makeRepository() throws -> ArchiveRepositoryImpl {
        let seoul = try #require(TimeZone(identifier: "Asia/Seoul"))
        return ArchiveRepositoryImpl(
            httpTransport: transport, tokenProvider: tokens,
            deviceTime: DeviceTime(timeZone: seoul, now: { Date(timeIntervalSince1970: 1_795_838_400) })
        )
    }

    @Test(arguments: [
        (ArchiveFilter.all, nil, "/items?limit=20"),
        (.all, "c2", "/items?limit=20&cursor=c2"),
        (.auto(group: .format, value: "link"), nil, "/items?kind=link&limit=20"),
        (.auto(group: .date, value: "earlier"), nil, "/items?to=2026-10-31T15%3A00%3A00Z&limit=20"),
        (.bundle(name: "결제"), nil, "/bundles/%EA%B2%B0%EC%A0%9C?limit=20"),
        (.savedSearch(query: "#swift"), nil, "/items/search?tag=swift&limit=20"),
    ] as [(ArchiveFilter, String?, String)])
    func 거를것을골랐을때_한쪽을받으면_그조건의경로로묻는지(filter: ArchiveFilter, cursor: String?, path: String) async throws {
        // given
        let repository = try makeRepository()

        // when
        let outcome = await transport.exchange(
            .json(#"{"name":"결제","items":[\#(Self.itemJSON)],"total":1,"nextCursor":null}"#)
        ) { await repository.page(filter: filter, period: nil, cursor: cursor) }

        // then
        #expect(transport.requests == [HTTPRequest(method: .get, path: path, headers: ["Authorization": "Bearer tok"])])
        #expect(outcome == .success(ArchivePage(items: [Self.item], nextCursor: nil, total: 1)))
    }

    @Test func 자동묶음을받으면_날짜키를계약값으로바꾸고0건을빼는지() async throws {
        // given
        let repository = try makeRepository()
        let json = #"{"kinds":[{"key":"link","count":2}],"sources":[{"key":"direct","count":1}],"#
            + #""periods":[{"key":"today","count":1},{"key":"thisWeek","count":2},{"key":"thisMonth","count":3},"#
            + #"{"key":"earlier","count":0}],"tags":[{"key":"결제","count":2}]}"#

        // when
        let outcome = await transport.exchange(.json(json)) { await repository.autoGroups() }

        // then
        #expect(transport.requests.last?.path == "/groups?tz=Asia%2FSeoul")
        #expect(outcome == .success([
            AutoGroupEntry(group: .format, value: "link", count: 2),
            AutoGroupEntry(group: .source, value: "direct", count: 1),
            AutoGroupEntry(group: .date, value: "today", count: 1),
            AutoGroupEntry(group: .date, value: "week", count: 2),
            AutoGroupEntry(group: .date, value: "month", count: 3),
            AutoGroupEntry(group: .tag, value: "결제", count: 2),
        ]))
    }

    @Test func 묶음을받으면_0건도두는지() async throws {
        // given
        let repository = try makeRepository()

        // when
        let outcome = await transport.exchange(
            .json(#"{"bundles":[{"name":"결제","count":0,"updatedAt":"2026-11-27T10:00:00+09:00"}]}"#)
        ) { await repository.bundles() }

        // then
        #expect(transport.requests.last?.path == "/bundles")
        #expect(outcome == .success([BundleEntry(name: "결제", count: 0)]))
    }

    @Test func 찾아둔검색을받으면_0건을빼는지() async throws {
        // given
        let repository = try makeRepository()

        // when
        let outcome = await transport.exchange(
            .json(##"{"searches":[{"query":"#swift","count":3},{"query":"비어 있음","count":0}]}"##)
        ) { await repository.savedSearches() }

        // then
        #expect(transport.requests.last?.path == "/saved-searches")
        #expect(outcome == .success([SavedSearchEntry(query: "#swift", count: 3)]))
    }

    @Test func 로그인하지않았을때_보관함을받으면_요청없이세션만료인지() async throws {
        // given
        let repository = try makeRepository()
        tokens.token = nil

        // when
        let page = await repository.page(filter: .all, period: nil, cursor: nil)
        let groups = await repository.autoGroups()
        let bundles = await repository.bundles()
        let searches = await repository.savedSearches()

        // then
        #expect(page == .sessionExpired)
        #expect(groups == .sessionExpired)
        #expect(bundles == .sessionExpired)
        #expect(searches == .sessionExpired)
        #expect(transport.requests.isEmpty)
    }
}
