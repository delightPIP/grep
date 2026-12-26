import CommonDomain
import FeatureTerminalInterface
import HandoffDomain
import ItemDomain
import Testing

@testable import FeatureTerminal

/// #64: `넘기기` → 넘길 글 받기 → 클립보드(commands 6절 넘기기, handoff-format 5절).
/// #65: 실패 이유 4종과 직접 복사 안내(COM-008 규칙 5~7).
@MainActor
struct TerminalHandoffTests {
    private typealias Fixture = TerminalFixture
    private let fixture = Fixture()

    // MARK: 넘기기(#64)

    @Test(arguments: ["넘기기", "handoff", " 넘기기  "])
    func 자료를골랐을때_넘기기를치면_고른순서로넘길글을요청하는지(typed: String) async {
        // given
        await fixture.attach()
        await fixture.pick([30, 25])

        // when
        await fixture.submit(typed)

        // then
        #expect(fixture.state.lines.last == .prompt(text: typed))
        #expect(fixture.state.input == "")
        #expect(fixture.stubs.composeHandoff.received == [[30, 25]])
        #expect(fixture.stubs.copyHandoffText.received.isEmpty)
    }

    @Test func 넘길글을기다릴때_글이오면_받은글그대로복사하고복사됨줄을찍고선택을푸는지() async {
        // given
        await fixture.attach()
        await fixture.pick([30, 25])
        await fixture.submit("넘기기")
        let result = Fixture.handoff([30, 25], missingSummaryCount: 1)

        // when
        await fixture.respond(\.composeHandoff, Fixture.composed(result))

        // then: 화면 글자 수는 클립보드에 넣은 글과 함께 온 서버 값이다(AC-13). 성공하면 선택을 푼다(COM-008 규칙 8).
        #expect(fixture.stubs.copyHandoffText.received == [result.text])
        #expect(fixture.state.lines.last == .handedOff(result: result))
        #expect(fixture.state.selection.isEmpty)
    }

    @Test(arguments: ["넘기기", "handoff"])
    func 고른자료가없을때_넘기기를치면_요청없이빠진인자줄을그리는지(typed: String) async {
        // given
        await fixture.attach()

        // when
        await fixture.submit(typed)

        // then
        #expect(fixture.state.lines == [.prompt(text: typed), .missingArgument(command: .handoff)])
        #expect(fixture.stubs.requestCount == 0)
        #expect(fixture.stubs.copyHandoffText.received.isEmpty)
    }

    @Test func 처리중자료를넘긴뒤일때_요약이와도_클립보드와복사됨줄을그대로두는지() async {
        // given
        await fixture.attach()
        await fixture.submit("최근")
        await fixture.respond(\.fetchRecentItems, Fixture.recent([Fixture.item(25, status: .processing, summary: nil)]))
        await fixture.pick([25])
        await fixture.submit("넘기기")
        let result = Fixture.handoff([25], missingSummaryCount: 1)
        await fixture.respond(\.composeHandoff, Fixture.composed(result))

        // when
        await fixture.stubs.pollTimer.advance(by: .seconds(2))
        await fixture.respond(\.fetchItemStatuses, .found(items: [Fixture.item(25)], missing: []))

        // then
        #expect(fixture.state.lines.first { $0 == .recentList(items: [Fixture.item(25)], hasMore: false) } != nil)
        #expect(fixture.stubs.copyHandoffText.received == [result.text])
        #expect(fixture.state.lines.last == .handedOff(result: result))
    }

    @Test func 넘길글을기다릴때_세션만료로답하면_친줄을되돌리고만료를알리는지() async {
        // given
        await fixture.attach()
        await fixture.pick([25])
        await fixture.submit("넘기기")

        // when
        await fixture.respond(\.composeHandoff, .sessionExpired)

        // then
        #expect(fixture.state.input == "넘기기")
        #expect(fixture.listener.expiredInputs == ["넘기기"])
        #expect(fixture.stubs.copyHandoffText.received.isEmpty)
    }

    // MARK: 넘기기 실패(#65)

    @Test(arguments: [CommandFailure.disconnected, .timedOut, .serverError])
    func 넘길글을기다릴때_글을받지못하면_실패줄을찍고선택을남기는지(reason: CommandFailure) async {
        // given
        await fixture.attach()
        await fixture.pick([30, 25])
        await fixture.submit("넘기기")

        // when
        await fixture.respond(\.composeHandoff, .failed(reason))

        // then
        #expect(fixture.state.lines.suffix(2) == [.prompt(text: "넘기기"), .handoffFailed(reason: reason, preview: nil)])
        #expect(fixture.state.selection == [Fixture.ref(30), Fixture.ref(25)])
        #expect(fixture.state.input == "")
        #expect(fixture.stubs.copyHandoffText.received.isEmpty)
    }

    @Test func 클립보드가막혀있을때_넘길글이오면_거부줄에글전체를실어직접복사하게하는지() async {
        // given
        await fixture.attach()
        await fixture.pick([30, 25])
        fixture.stubs.copyHandoffText.outcome = false
        await fixture.submit("넘기기")
        let result = Fixture.handoff([30, 25])

        // when
        await fixture.respond(\.composeHandoff, Fixture.composed(result))

        // then
        #expect(fixture.state.lines.last == .handoffFailed(reason: .clipboardDenied, preview: result.text))
        #expect(fixture.state.selection == [Fixture.ref(30), Fixture.ref(25)])
    }

    @Test func 넘기기가실패한뒤일때_넘기기를다시치면_같은선택으로다시요청해복사하는지() async {
        // given
        await fixture.attach()
        await fixture.pick([30, 25])
        await fixture.submit("넘기기")
        await fixture.disconnect(\.composeHandoff, .failed(.disconnected))
        let result = Fixture.handoff([30, 25])

        // when
        await fixture.submit("넘기기")
        await fixture.respond(\.composeHandoff, Fixture.composed(result))

        // then
        #expect(fixture.stubs.composeHandoff.received == [[30, 25], [30, 25]])
        #expect(fixture.stubs.copyHandoffText.received == [result.text])
        #expect(fixture.state.lines.last == .handedOff(result: result))
        #expect(fixture.state.selection.isEmpty)
    }

    @Test func 고른자료가그새지워졌을때_넘기기를치면_없는번호줄을찍고복사하지않고선택을남기는지() async {
        // given
        await fixture.attach()
        await fixture.pick([30, 25])
        await fixture.submit("넘기기")

        // when
        await fixture.respond(\.composeHandoff, .notFound(numbers: [25]))

        // then
        #expect(fixture.state.lines.last == .notFound(numbers: [25]))
        #expect(fixture.stubs.copyHandoffText.received.isEmpty)
        #expect(fixture.state.selection == [Fixture.ref(30), Fixture.ref(25)])
    }

    @Test func 파일자료를골라넘길때_글이오면_넘긴자료에고를때받은종류와출처를담는지() async {
        // given
        await fixture.attach()
        let file = ItemSummary(
            number: 25, kind: .file, title: "명세.pdf", source: "pdf", status: .ready, tags: [],
            savedAt: "2026-11-27T10:00:00+09:00"
        )
        await fixture.submit("고르기 25")
        await fixture.respond(\.fetchItemStatuses, .found(items: [file], missing: []))
        await fixture.submit("넘기기")
        let picked = ItemRef(number: 25, title: "명세.pdf", kind: .file, source: "pdf")
        let result = HandoffResult(items: [picked], charCount: 10, missingSummaryCount: 0, text: "글")

        // when
        await fixture.respond(\.composeHandoff, Fixture.composed(result))

        // then
        #expect(fixture.state.lines.last == .handedOff(result: result))
    }
}
