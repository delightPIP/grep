import FeatureTerminalInterface
import HandoffDomain
import ItemDomain
import PresentationCommon
import SearchDomain
import TerminalDomain
import Testing
import TimeTesting

@testable import FeatureTerminal

/// #68: 터미널 기록을 이 기기에 남기고 되살린다(COM-009).
@MainActor
struct TerminalHistoryTests {
    private typealias Fixture = TerminalFixture
    private typealias Snapshot = TerminalHistory.Snapshot

    private static func record(_ snapshot: Snapshot, subject: String = Fixture.subject) -> TerminalHistoryRecord {
        TerminalHistoryRecord(subject: subject, payload: TerminalHistory.encode(snapshot))
    }

    private static let saved = Snapshot(
        lines: [.prompt(text: "고르기 25 30"), .picked(items: [Fixture.ref(25), Fixture.ref(30)])],
        input: "넘기",
        selection: [Fixture.ref(25), Fixture.ref(30)]
    )

    private func snapshot(of fixture: Fixture) -> Snapshot? {
        fixture.stubs.historyStorage.record.flatMap { TerminalHistory.decode($0.payload) }
    }

    // MARK: 남기기(규칙 1)

    @Test func 터미널화면일때_명령을치고글을치면_출력과치던글과선택을계정과함께남기는지() async {
        // given
        let fixture = Fixture()
        await fixture.attach()
        await fixture.pick([25])

        // when
        await fixture.send(.inputChanged(text: "넘기"))

        // then
        #expect(fixture.stubs.historyStorage.record?.subject == Fixture.subject)
        #expect(snapshot(of: fixture) == Snapshot(
            lines: [.prompt(text: "고르기 25"), .picked(items: [Fixture.ref(25)])], input: "넘기", selection: [Fixture.ref(25)]
        ))
    }

    @Test func 로그인한계정을모를때_글을쳐도_기록을남기지않는지() async {
        // given
        let fixture = Fixture()
        fixture.stubs.fetchSession.outcome = .some(nil)
        await fixture.attach(itemCount: nil)

        // when
        await fixture.send(.inputChanged(text: "찾"))

        // then
        #expect(fixture.stubs.historyStorage.record == nil)
    }

    @Test func 줄이상한보다많을때_기록을남기면_최근줄만명령줄부터남기는지() {
        // given
        let blocks = (1...TerminalHistory.maxLines).flatMap { number -> [TerminalViewState.Line] in
            [.prompt(text: "찾기 \(number)"), .cancelled, .reconnected]
        }

        // when
        let kept = TerminalHistory.decode(TerminalHistory.encode(Snapshot(lines: blocks, input: "", selection: [])))?.lines

        // then
        #expect(kept?.count == TerminalHistory.maxLines - 2)
        #expect(kept?.first == .prompt(text: "찾기 135"))
        #expect(kept?.last == .reconnected)
    }

    @Test func 모든줄종류가있을때_기록으로바꿨다되돌리면_같은줄이되는지() {
        // given
        let query = SearchQuery(text: "pay #ui", words: "pay", tags: ["ui"])
        let item = ItemSummary(
            number: 7, kind: .file, title: "보고서.pdf", source: nil, status: .blocked, blockedReason: .noText,
            listSummary: "요약", summarySource: .user, partialNote: "앞부분만", tags: ["결제"], matchedIn: .imageText,
            savedAt: "2026-11-27T10:00:00+09:00"
        )
        let lines: [TerminalViewState.Line] = [
            .prompt(text: "찾기 pay"), .unknownCommand(name: "찻기"), .missingArgument(command: .seek), .missingTag,
            .saved(item: item), .alreadySaved(item: Fixture.item(25)), .inTrash(number: 3),
            .saveFailed(reason: .disconnected, recovery: .inputKept), .saveFailed(reason: .timedOut, recovery: .retry(command: "담기 글")),
            .saveFailed(reason: .serverError, recovery: .file(name: "a.hwp")),
            .saveFailed(reason: .unsupportedFormat(fileExtension: "hwp"), recovery: .file(name: "a.hwp")),
            .saveFailed(reason: .tooLarge(fileName: "b.pdf", bytes: 30_000_000), recovery: .file(name: "b.pdf")),
            .recentList(items: [item, Fixture.item(25, status: .processing, summary: nil)], hasMore: true),
            .searchResult(query: query, total: 23, items: [item], hasMore: false),
            .noResults(query: query, recent: [item]),
            .picked(items: [Fixture.ref(25)]), .notFound(numbers: [98, 99]), .invalidNumber(input: "0"),
            .handedOff(result: Fixture.handoff([25, 30], missingSummaryCount: 1)),
            .handoffFailed(reason: .clipboardDenied, preview: "넘길 글"), .handoffFailed(reason: .serverError, preview: nil),
            .commandFailed(command: .pick, reason: .timedOut, retry: "고르기 25"),
            .commandFailed(command: .recent, reason: .disconnected, retry: "최근"),
            .handoffConfirm(total: 8), .cancelled, .welcome, .guide, .reconnected,
            .importSuggest(fileName: "bookmarks.html"),
        ] + CommandName.allCases.map { .about(command: $0) }
        let snapshot = Snapshot(lines: lines, input: "치던 글", selection: [Fixture.ref(25), Fixture.ref(30)])

        // when
        let restored = TerminalHistory.decode(TerminalHistory.encode(snapshot))

        // then
        #expect(restored == snapshot)
    }

    // MARK: 되살리기(규칙 1·4·5)

    @Test func 같은계정의기록이있을때_터미널을열면_출력과치던글과선택을되살리는지() async {
        // given
        let fixture = Fixture(history: Self.record(Self.saved))

        // when
        await fixture.attach(itemCount: 0)

        // then
        #expect(fixture.state.lines == Self.saved.lines)
        #expect(fixture.state.input == "넘기")
        #expect(fixture.state.selection == Self.saved.selection)
    }

    @Test func 명령을친뒤일때_터미널을닫았다다시열면_그대로보이는지() async {
        // given
        let fixture = Fixture()
        await fixture.attach()
        await fixture.submit("도움말")
        await fixture.send(.inputChanged(text: "찾기 결"))
        await fixture.detach()

        // when
        await fixture.attach()

        // then
        #expect(fixture.state.lines == [.prompt(text: "도움말"), .guide])
        #expect(fixture.state.input == "찾기 결")
    }

    @Test func 기록이없을때_터미널을열면_0건은첫화면을1건이상은빈화면을보이는지() async {
        // given
        let empty = Fixture()
        let filled = Fixture()

        // when
        await empty.attach(itemCount: 0)
        await filled.attach(itemCount: 3)

        // then
        #expect(empty.state.lines == [.welcome])
        #expect(filled.state.lines.isEmpty)
    }

    @Test func 읽을수없는기록이있을때_터미널을열면_빈화면으로시작하는지() async {
        // given
        let fixture = Fixture(history: TerminalHistoryRecord(subject: Fixture.subject, payload: "{broken"))

        // when
        await fixture.attach()

        // then
        #expect(fixture.state.lines.isEmpty)
        #expect(fixture.state.input == "")
    }

    @Test func 확인을기다리다끊긴기록이있을때_터미널을열면_취소된것으로보는지() async {
        // given
        let waiting = Snapshot(lines: [.prompt(text: "찾기 pay | 넘기기"), .handoffConfirm(total: 8)], input: "", selection: [])
        let fixture = Fixture(history: Self.record(waiting))
        await fixture.attach()

        // when
        await fixture.submit("전부")

        // then
        #expect(fixture.state.lines == waiting.lines + [.cancelled, .prompt(text: "전부"), .unknownCommand(name: "전부")])
        #expect(fixture.stubs.copyHandoffText.received.isEmpty)
    }

    @Test func 확인뒤에다른줄이찍힌기록이있을때_터미널을열면_그래도취소된것으로보는지() async {
        // given
        let waiting = Snapshot(
            lines: [.prompt(text: "찾기 pay | 넘기기"), .handoffConfirm(total: 8), .reconnected], input: "", selection: []
        )
        let fixture = Fixture(history: Self.record(waiting))

        // when
        await fixture.attach()

        // then
        #expect(fixture.state.lines == waiting.lines + [.cancelled])
    }

    @Test(arguments: [
        TerminalViewState.Line.dropConfirm(total: 3),
        .binEmptyConfirm(total: 12),
        .signOutEverywhereConfirm(connectionCount: 2),
        .bundleDeleteConfirm(name: "pay", itemCount: 3),
        .savedSearchDeleteConfirm(query: "텀블러"),
        .disconnectConfirm(number: 1, client: "Claude"),
    ])
    func 넘기기가아닌확인을기다리다끊긴기록이있을때_터미널을열면_취소된것으로보는지(confirm: TerminalViewState.Line) async {
        // given: COM-009 규칙 4, COM-007 규칙 7. 기다리던 확인은 종류와 상관없이 취소된 것이다
        let waiting = Snapshot(lines: [.prompt(text: "친 명령"), confirm], input: "", selection: [])
        let fixture = Fixture(history: Self.record(waiting))

        // when
        await fixture.attach()

        // then
        #expect(fixture.state.lines == waiting.lines + [.cancelled])
    }

    @Test func 확인에답한기록이있을때_터미널을열면_취소줄을덧붙이지않는지() async {
        // given
        let answered = Snapshot(
            lines: [.prompt(text: "버리기 5"), .dropConfirm(total: 1), .prompt(text: "버리기"), .dropped(items: [])],
            input: "", selection: []
        )
        let fixture = Fixture(history: Self.record(answered))

        // when
        await fixture.attach()

        // then
        #expect(fixture.state.lines == answered.lines)
    }

    @Test func 더보기가남은목록의기록이있을때_터미널을열면_이어받을수없는더보기를빼는지() async {
        // given
        let query = SearchQuery(text: "pay", words: "pay", tags: [])
        let listed = Snapshot(
            lines: [
                .prompt(text: "찾기 pay"), .searchResult(query: query, total: 23, items: [Fixture.item(1)], hasMore: true),
                .prompt(text: "최근"), .recentList(items: [Fixture.item(2)], hasMore: true),
            ],
            input: "", selection: []
        )
        let fixture = Fixture(history: Self.record(listed))

        // when
        await fixture.attach()
        await fixture.send(.moreRequested)

        // then
        #expect(fixture.state.lines == [
            .prompt(text: "찾기 pay"), .searchResult(query: query, total: 23, items: [Fixture.item(1)], hasMore: false),
            .prompt(text: "최근"), .recentList(items: [Fixture.item(2)], hasMore: false),
        ])
        #expect(fixture.stubs.requestCount == 0)
    }

    // MARK: 선택 맞추기(규칙 6)

    @Test func 선택이든기록이있을때_터미널을열면_선택한번호가아직있는지확인하는지() async {
        // given
        let fixture = Fixture(history: Self.record(Self.saved))

        // when
        await fixture.attach()

        // then
        #expect(fixture.stubs.fetchItemStatuses.received == [[25, 30]])
    }

    @Test func 되살린선택을확인할때_지워진자료가있으면_선택에서만빼고출력은그대로두는지() async {
        // given
        let fixture = Fixture(history: Self.record(Self.saved))
        await fixture.attach()

        // when
        await fixture.respond(\.fetchItemStatuses, .found(items: [Fixture.item(25)], missing: [30]))

        // then
        #expect(fixture.state.selection == [Fixture.ref(25)])
        #expect(fixture.state.lines == Self.saved.lines)
        #expect(snapshot(of: fixture)?.selection == [Fixture.ref(25)])
    }

    @Test func 되살린선택을확인할때_서버에닿지못하면_선택을그대로두는지() async {
        // given
        let fixture = Fixture(history: Self.record(Self.saved))
        await fixture.attach()

        // when
        await fixture.disconnect(\.fetchItemStatuses, .failed(.disconnected))

        // then
        #expect(fixture.state.selection == Self.saved.selection)
        #expect(fixture.state.lines == Self.saved.lines)
    }

    // MARK: 지우기(규칙 2·3)와 만료(규칙 4)

    @Test func 다른계정의기록이있을때_터미널을열면_되살리지않고지우는지() async {
        // given
        let fixture = Fixture(history: Self.record(Self.saved, subject: "user-b"))

        // when
        await fixture.attach(itemCount: nil)

        // then
        #expect(fixture.state.lines.isEmpty)
        #expect(fixture.state.selection.isEmpty)
        #expect(fixture.stubs.historyStorage.record == nil)
        #expect(fixture.stubs.requestCount == 0)
    }

    @Test func 기록이남아있을때_로그아웃을치면_기록을지우고부모에게알리는지() async {
        // given
        let fixture = Fixture()
        await fixture.attach()
        await fixture.submit("도움말")

        // when
        await fixture.submit("로그아웃")

        // then
        #expect(fixture.stubs.historyStorage.record == nil)
        #expect(fixture.listener.signOutRequestCount == 1)
    }

    @Test func 로그아웃을친뒤일때_글을더쳐도_기록을다시남기지않는지() async {
        // given
        let fixture = Fixture()
        await fixture.attach()
        await fixture.submit("로그아웃")

        // when
        await fixture.send(.inputChanged(text: "찾"))

        // then
        #expect(fixture.stubs.historyStorage.record == nil)
    }

    @Test func 기록을되살리기전일때_로그아웃을치면_늦게끝난되살리기가기록을다시남기지않는지() async {
        // given
        let fixture = Fixture(history: Self.record(Self.saved))
        fixture.attachWithoutRunning()

        // when
        await fixture.submit("로그아웃")
        await fixture.send(.inputChanged(text: "찾"))

        // then
        #expect(fixture.stubs.historyStorage.record == nil)
        #expect(fixture.state.lines.isEmpty)
    }

    @Test func 기록이남아있을때_세션이만료되면_기록을지우지않는지() async {
        // given
        let fixture = Fixture()
        await fixture.attach()
        await fixture.submit("최근")

        // when
        await fixture.respond(\.fetchRecentItems, .sessionExpired)

        // then
        #expect(fixture.listener.expiredInputs == ["최근"])
        #expect(snapshot(of: fixture) == Snapshot(lines: [.prompt(text: "최근")], input: "최근", selection: []))
    }

    // MARK: #179 선택 칩 종류

    @Test func 파일자료를고른기록일때_남기고읽으면_종류와출처가그대로인지() {
        // given
        let file = ItemRef(number: 25, title: "명세.pdf", kind: .file, source: "pdf")
        let snapshot = Snapshot(lines: [.picked(items: [file])], input: "", selection: [file])

        // when
        let decoded = TerminalHistory.decode(TerminalHistory.encode(snapshot))

        // then
        #expect(decoded == snapshot)
    }

    @Test func 종류가없는예전기록일때_읽으면_선택을글로되살리는지() {
        // given
        let payload = #"{"version":1,"input":"","selection":[{"number":12,"title":"메모"}],"lines":"[]"}"#

        // when
        let decoded = TerminalHistory.decode(payload)

        // then
        #expect(decoded?.selection == [ItemRef(number: 12, title: "메모", kind: .text, source: nil)])
    }

    // MARK: 버전 1 기록(#68~#179)

    /// 버전 1의 줄 하나를 되살린다.
    private func restored(_ line: String) -> [TerminalViewState.Line]? {
        let payload = ViewJSON.object([
            "version": .int(1), "input": .string(""), "selection": .array([]), "lines": .string("[\(line)]"),
        ])
        return TerminalHistory.decode(payload.text)?.lines
    }

    @Test func 막힌자료가든버전1기록일때_읽으면_API값의이유를되살리는지() {
        // given: 버전 1은 이유를 `login_required`로, 없는 칸은 빼고 남겼다
        let item = #"{"number":7,"kind":"link","title":"막힌 자료","status":"blocked","blockedReason":"login_required","#
            + #""tags":[],"savedAt":"2026-11-27T10:00:00+09:00"}"#

        // when
        let list = restored(#"{"kind":"recentList","items":[\#(item)],"hasMore":false}"#)
        let bin = restored(#"{"kind":"binList","total":1,"hasMore":false,"trashEntries":[{"item":\#(item),"trashedAt":"t","daysLeft":3}]}"#)

        // then
        let blocked = ItemSummary(
            number: 7, kind: .link, title: "막힌 자료", source: nil, status: .blocked, blockedReason: .loginRequired,
            tags: [], savedAt: "2026-11-27T10:00:00+09:00"
        )
        #expect(list == [.recentList(items: [blocked], hasMore: false, total: nil, period: nil)])
        #expect(bin == [.binList(total: 1, items: [TrashEntry(item: blocked, trashedAt: "t", daysLeft: 3)], hasMore: false)])
    }

    @Test(arguments: [
        (
            #"{"kind":"saveFailed","saveFailure":{"kind":"tooLarge","fileName":"a.mp4","bytes":30},"recovery":{"kind":"file","text":"a.mp4"}}"#,
            TerminalViewState.Line.saveFailed(reason: .tooLarge(fileName: "a.mp4", bytes: 30), recovery: .file(name: "a.mp4"))
        ),
        (
            #"{"kind":"unpicked","refs":[{"number":3,"title":"자료 3"}],"count":2}"#,
            .unpicked(items: [ItemRef(number: 3, title: "자료 3")], remaining: 2)
        ),
        (
            #"{"kind":"handedOff","handoff":{"items":[{"number":3,"title":"자료 3"}],"charCount":9,"missingSummaryCount":0,"text":"글"}}"#,
            .handedOff(result: HandoffResult(items: [ItemRef(number: 3, title: "자료 3")], charCount: 9, missingSummaryCount: 0, text: "글"))
        ),
        (
            #"{"kind":"noResults","query":{"text":"결제","words":"결제","tags":[]},"items":[]}"#,
            .noResults(query: SearchQuery(text: "결제", words: "결제", tags: []), recent: [], period: nil, related: [])
        ),
        (
            #"{"kind":"importFinished","importCounts":{"saved":4,"skipped":2,"failed":1,"overLimit":0},"urls":["https:\/\/a.test"]}"#,
            .importFinished(saved: 4, skipped: 2, failed: 1, overLimit: 0, failedUrls: ["https://a.test"])
        ),
    ])
    func 버전1기록의줄일때_읽으면_지금의줄로되살리는지(json: String, expected: TerminalViewState.Line) {
        // given, when
        let lines = restored(json)

        // then
        #expect(lines == [expected])
    }

    @Test func 버전1기록에모르는줄이섞였을때_읽으면_그줄만버리는지() {
        // given
        let json = #"{"kind":"없는 줄"},{"kind":"welcome"},{"kind":"saved"}"#

        // when
        let lines = restored(json)

        // then
        #expect(lines == [.welcome])
    }

    // MARK: 되살리는 동안 끼어든 것(#333 U3-A-02·03·04)

    @Test func 기록을읽는동안_고치기창을열면_되살린뒤에도고치기창이남는지() async {
        // given: 선택 없는 기록. 읽기를 멈춰 둔다
        let fixture = Fixture(history: Self.record(Snapshot(lines: [.prompt(text: "최근")], input: "", selection: [])))
        fixture.stubs.historyStorage.holdsLoad = true
        await fixture.attach(itemCount: 5)
        await fixture.submit("고치기 5")
        await fixture.respond(\.fetchItemStatuses, .found(items: [Fixture.item(5)], missing: []))
        let opened = fixture.state.revising

        // when
        fixture.stubs.historyStorage.releaseLoad()
        await runCurrent()

        // then
        #expect(opened != nil)
        #expect(fixture.state.revising == opened)
        #expect(fixture.state.lines.first == .prompt(text: "최근"))
    }

    @Test func 기록을읽는동안_목록이찍히면_되살린뒤더보기가그목록에붙는지() async {
        // given
        let saved = Snapshot(lines: [.prompt(text: "고르기 9"), .notFound(numbers: [9])], input: "", selection: [])
        let fixture = Fixture(history: Self.record(saved))
        fixture.stubs.historyStorage.holdsLoad = true
        await fixture.attach()
        await fixture.submit("찾기 결제")
        await fixture.respond(\.searchItems, Fixture.found([Fixture.item(34)], total: 2, nextCursor: "34"))
        fixture.stubs.historyStorage.releaseLoad()
        await runCurrent()

        // when
        await fixture.send(.moreRequested)
        await fixture.respond(\.searchItems, Fixture.found([Fixture.item(33)], total: 2))

        // then: 되살린 줄 2개 뒤의 목록 줄에 이어 붙는다
        guard case .searchResult(_, _, let items, _, _, _)? = fixture.state.lines.last else {
            Issue.record("마지막 줄이 찾기 결과가 아니다: \(String(describing: fixture.state.lines.last))")
            return
        }
        #expect(items.map(\.number) == [34, 33])
    }

    @Test func 기록을읽는동안_화면을떼면_공유실패알림을꺼내지않는지() async {
        // given
        let notice = ShareFailureNotice(name: "a.zip", reason: .unsupportedFormat(fileExtension: "zip"))
        let fixture = Fixture(history: Self.record(Self.saved), shareFailures: [notice])
        fixture.stubs.historyStorage.holdsLoad = true
        await fixture.attach()

        // when
        await fixture.detach()
        fixture.stubs.historyStorage.releaseLoad()
        await runCurrent()

        // then: 꺼낸 알림은 다시 나오지 않으므로 다음에 열 때 보이도록 남긴다
        #expect(fixture.stubs.takeShareFailures.received.isEmpty)
    }
}
