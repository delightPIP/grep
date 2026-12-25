import BundleDomain
import ConnectionDomain
import FeatureTerminalInterface
import HandoffDomain
import ItemDomain
import PresentationCommon
import SearchDomain
import TerminalDomain
import Testing

/// 터미널 화면 계약 JSON(ADR-0018). 모양의 원본은 `web/support/view-state.ts`다.
struct TerminalViewJSONTests {
    private static let item = ItemSummary(
        number: 7, kind: .file, title: "보고서.pdf", source: nil, status: .blocked, blockedReason: .loginRequired,
        listSummary: "요약", summarySource: .user, partialNote: "앞부분만", tags: ["결제"], matchedIn: .imageText,
        savedAt: "2026-11-27T10:00:00+09:00"
    )
    private static let ref = ItemRef(number: 25, title: "자료 25", kind: .link, source: "example.com")
    private static let query = SearchQuery(text: "pay #ui", words: "pay", tags: ["ui"])
    private static let period = Period(label: "지난달", from: "2026-10-01T00:00:00+09:00", to: "2026-11-01T00:00:00+09:00")
    private static let detail = ItemDetail(
        item: item, url: nil, handoffSummary: "긴 요약", allTags: ["결제", "정산"], bundles: ["pay"], bodyLength: 120,
        body: "본문", bodyFromImage: true, originalUrl: "https://files/x", previewUrl: nil
    )
    private static let connection = ConnectionEntry(
        number: 1, client: "Claude", connectedAt: "2026-11-20T10:00:00+09:00", lastReadAt: nil
    )

    /// 줄 종류마다 하나 이상. 줄 종류를 더하면 여기에도 더한다.
    private static let everyLine: [TerminalViewState.Line] = [
        .prompt(text: "찾기 pay"), .unknownCommand(name: "찻기", suggestion: "찾기"), .unknownCommand(name: "x"),
        .missingArgument(command: .seek), .missingArgument(command: .pick, sub: .unpick),
        .missingArgument(command: .seek, suggestion: "최근 오늘"), .missingTag,
        .saved(item: item), .alreadySaved(item: item), .inTrash(number: 3),
        .saveFailed(reason: .disconnected, recovery: .inputKept), .saveFailed(reason: .timedOut, recovery: .retry(command: "담기 글")),
        .saveFailed(reason: .serverError, recovery: .file(name: "a.hwp")), .saveFailed(reason: .unsupportedFormat(fileExtension: "hwp"), recovery: .inputKept),
        .saveFailed(reason: .tooLarge(fileName: "b.pdf", bytes: 30_000_000), recovery: .file(name: "b.pdf")),
        .saveFailed(reason: .textTooLarge(bytes: 2_200_000, limitMegabytes: 2), recovery: .inputKept),
        .importTooLarge(bytes: 9_700_000, limitMegabytes: 8),
        .recentList(items: [item], hasMore: true), .recentList(items: [], hasMore: false, total: 4, period: period),
        .searchResult(query: query, total: 23, items: [item], hasMore: false, period: period, isSavedSearch: true),
        .searchResult(query: query, total: 1, items: [item], hasMore: true),
        .noResults(query: query, recent: [item], period: period, related: [item]),
        .picked(items: [ref]), .notFound(numbers: [98, 99]), .invalidNumber(input: "0"),
        .handedOff(result: HandoffResult(items: [ref], bundle: "pay", removedCount: 1, charCount: 442, missingSummaryCount: 1, text: "글")),
        .handoffFailed(reason: .clipboardDenied, preview: "넘길 글"), .handoffFailed(reason: .serverError, preview: nil),
        .commandFailed(command: .pick, reason: .timedOut, retry: "고르기 25"),
        .handoffConfirm(total: 8), .cancelled, .welcome, .guide, .reconnected,
        .dropConfirm(total: 2), .dropped(items: [ref]), .revived(items: [ref]),
        .binList(total: 1, items: [TrashEntry(item: item, trashedAt: "2026-11-27T10:00:00+09:00", daysLeft: 30)], hasMore: false),
        .binEmptyConfirm(total: 3), .binEmptied(count: 3), .revised(item: item), .tagsRemoved(item: item, tags: ["광고"]),
        .tagsNotFound(number: 5, tags: ["광고", "스팸"]),
        .samplesSaved(firstNumber: 1, lastNumber: 8, items: [item]), .unpicked(items: [ref], remaining: 1),
        .pickCleared(count: 2), .signOutEverywhereConfirm(connectionCount: nil), .signOutEverywhereConfirm(connectionCount: 2),
        .bundleList(bundles: [BundleEntry(name: "pay", count: 0)]), .bundleAdded(name: "pay", count: 2, alreadyCount: 1),
        .bundleView(name: "pay", total: 1, items: [item], hasMore: false), .bundleNotFound(name: "pay"),
        .bundleUnpicked(name: "pay", remaining: 0), .notInBundle(name: "pay", numbers: [3]),
        .bundleDeleteConfirm(name: "pay", itemCount: 2), .bundleDeleted(name: "pay"), .bundleNameInvalid(reason: .reserved),
        .folderHint, .itemDetail(detail: detail), .oneNumberOnly(command: .peek),
        .searchSaved(query: "#swift", total: 3, already: false), .savedSearchList(searches: [SavedSearchEntry(query: "#swift", count: 3)]),
        .savedSearchPeriod(period: "지난달", suggestion: "찾아두기 결제"), .savedSearchTooLong,
        .savedSearchDeleteConfirm(query: "a"), .savedSearchDeleted(query: "a"), .savedSearchNotFound(query: "a"),
        .connectionList(mcpUrl: "https://grep.example/mcp", connections: [connection]),
        .disconnectConfirm(number: 1, client: "Claude"), .disconnected(client: "Claude", already: true),
        .connectionNotFound(number: 9), .connectionEnded(client: "Claude", reason: .expired),
        .importPrompt, .importProgress(done: 3, total: 10),
        .importFinished(saved: 1, skipped: 2, failed: 1, overLimit: 0, failedUrls: ["https://x"]),
        .importSuggest(fileName: "bookmarks.html"),
    ] + CommandName.allCases.map { .about(command: $0) }

    @Test(arguments: everyLine)
    func 줄이있을때_JSON으로바꿨다되돌리면_같은줄인지(line: TerminalViewState.Line) {
        // given, when
        let restored = TerminalViewState.Line(viewJSON: line.viewJSON)

        // then
        #expect(restored == line)
    }

    @Test func 터미널상태가있을때_JSON글로바꿨다되돌리면_같은상태인지() {
        // given
        let state = TerminalViewState(
            itemCount: 34, lines: Self.everyLine, input: "치던 글", selection: [Self.ref], processingCount: 1,
            isOffline: true, revising: Revising(number: 7, title: "제목", summary: "요약"), mole: Mole(action: .seek, seq: 3)
        )

        // when
        let restored = ViewJSON(text: state.viewJSON.text).flatMap(TerminalViewState.init(viewJSON:))

        // then
        #expect(restored == state)
    }

    @Test func 막힌자료일때_JSON으로바꾸면_이유를case이름으로쓰는지() {
        // given, when
        let json = Self.item.viewJSON

        // then: 화면 계약은 API 값(login_required)이 아니라 case 이름이다(view-state.ts BlockedReason).
        #expect(json["blockedReason"] == .string("loginRequired"))
        #expect(json["source"] == .null)
        #expect(json["matchedIn"] == .string("imageText"))
    }

    @Test func 없는명령줄일때_JSON으로바꾸면_웹계약의키로쓰는지() {
        // given, when
        let text = TerminalViewState.Line.unknownCommand(name: "찻기", suggestion: nil).viewJSON.text

        // then
        #expect(text == #"{"kind":"unknownCommand","name":"찻기","suggestion":null}"#)
    }

    @Test(arguments: [#"{"kind":"nope"}"#, #"{"kind":"saved"}"#, #"{"text":"x"}"#])
    func 모르는줄일때_JSON에서읽으면_nil인지(text: String) {
        // given, when
        let line = ViewJSON(text: text).flatMap(TerminalViewState.Line.init(viewJSON:))

        // then
        #expect(line == nil)
    }
}
