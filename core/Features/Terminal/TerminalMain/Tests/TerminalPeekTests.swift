import FeatureTerminalInterface
import ItemDomain
import Testing

@testable import FeatureTerminal

/// #131 열기(ARC-011).
@MainActor
struct TerminalPeekTests {
    private static let detail = ItemDetail(
        item: TerminalFixture.item(131), url: "https://example.com/a", handoffSummary: "넘길 요약",
        allTags: ["결제", "sdk"], bundles: ["pay"], bodyLength: 3420, body: "본문", bodyFromImage: false,
        originalUrl: nil, previewUrl: nil
    )

    @Test func 번호하나로열때_서버가자세히보기를주면_자세히보기줄을찍고선택을그대로두는지() async {
        // given
        let fixture = TerminalFixture()
        await fixture.attach()
        await fixture.pick([7])

        // when
        await fixture.submit("열기 131")
        await fixture.respond(\.fetchItemDetail, .detail(Self.detail))

        // then
        #expect(fixture.stubs.fetchItemDetail.received == [131])
        #expect(fixture.state.lines.last == .itemDetail(detail: Self.detail))
        #expect(fixture.state.selection == [TerminalFixture.ref(7)])
    }

    // MARK: 열어 둔 자세히 보기(ARC-011 규칙 9)

    private static func detail(_ item: ItemSummary, summary: String?) -> ItemDetail {
        ItemDetail(
            item: item, url: nil, handoffSummary: summary, allTags: [], bundles: [], bodyLength: nil, body: nil,
            bodyFromImage: false, originalUrl: nil, previewUrl: nil
        )
    }

    private static let waiting = TerminalFixture.item(131, status: .processing, summary: nil)
    private static let done = TerminalFixture.item(131, status: .ready, summary: "끝난 요약")

    @Test func 번호하나로열때_서버가자세히보기를주면_열어둔자세히보기에도같은값을두는지() async {
        // given
        let fixture = TerminalFixture()
        await fixture.attach()

        // when
        await fixture.submit("열기 131")
        await fixture.respond(\.fetchItemDetail, .detail(Self.detail))

        // then
        #expect(fixture.state.openedDetail == Self.detail)
    }

    @Test func 처리중인자료를열어뒀을때_2초가지나면_그자료의자세히보기를다시묻는지() async {
        // given
        let fixture = TerminalFixture()
        await fixture.attach()
        await fixture.submit("열기 131")
        await fixture.respond(\.fetchItemDetail, .detail(Self.detail(Self.waiting, summary: nil)))
        let requestCount = fixture.stubs.requestCount

        // when
        await fixture.stubs.pollTimer.advance(by: .seconds(2))

        // then
        #expect(fixture.stubs.requestCount == requestCount + 1)
        #expect(fixture.stubs.fetchItemDetail.received == [131, 131])
    }

    @Test func 처리중인자료를열어뒀을때_끝난자세히보기가오면_열어둔것만바꾸고출력줄은연때모습으로두는지() async {
        // given
        let fixture = TerminalFixture()
        await fixture.attach()
        await fixture.submit("열기 131")
        await fixture.respond(\.fetchItemDetail, .detail(Self.detail(Self.waiting, summary: nil)))
        await fixture.stubs.pollTimer.advance(by: .seconds(2))

        // when
        await fixture.respond(\.fetchItemDetail, .detail(Self.detail(Self.done, summary: "넘길 요약")))

        // then
        #expect(fixture.state.openedDetail == Self.detail(Self.done, summary: "넘길 요약"))
        #expect(fixture.state.lines.last == .itemDetail(detail: Self.detail(Self.waiting, summary: nil)))
    }

    @Test func 열어둔자료의처리가끝났을때_2초가또지나도_다시묻지않는지() async {
        // given
        let fixture = TerminalFixture()
        await fixture.attach()
        await fixture.submit("열기 131")
        await fixture.respond(\.fetchItemDetail, .detail(Self.detail(Self.waiting, summary: nil)))
        await fixture.stubs.pollTimer.advance(by: .seconds(2))
        await fixture.respond(\.fetchItemDetail, .detail(Self.detail(Self.done, summary: "넘길 요약")))
        let requestCount = fixture.stubs.requestCount

        // when
        await fixture.stubs.pollTimer.advance(by: .seconds(4))

        // then
        #expect(fixture.stubs.requestCount == requestCount)
    }

    @Test func 처리가끝난자료를열어뒀을때_2초가지나도_다시묻지않는지() async {
        // given
        let fixture = TerminalFixture()
        await fixture.attach()
        await fixture.submit("열기 131")
        await fixture.respond(\.fetchItemDetail, .detail(Self.detail))
        let requestCount = fixture.stubs.requestCount

        // when
        await fixture.stubs.pollTimer.advance(by: .seconds(4))

        // then
        #expect(fixture.stubs.requestCount == requestCount)
    }

    @Test func 처리중인자료를열어뒀을때_그자료가지워졌으면_열어둔자세히보기를비우고그만묻는지() async {
        // given
        let fixture = TerminalFixture()
        await fixture.attach()
        await fixture.submit("열기 131")
        await fixture.respond(\.fetchItemDetail, .detail(Self.detail(Self.waiting, summary: nil)))
        await fixture.stubs.pollTimer.advance(by: .seconds(2))

        // when
        await fixture.respond(\.fetchItemDetail, .notFound(numbers: [131]))
        let requestCount = fixture.stubs.requestCount
        await fixture.stubs.pollTimer.advance(by: .seconds(4))

        // then
        #expect(fixture.state.openedDetail == nil)
        #expect(fixture.stubs.requestCount == requestCount)
    }

    @Test func 본문이없을때_열면_본문과글자수를nil로넘기는지() async {
        // given
        let fixture = TerminalFixture()
        await fixture.attach()
        let detail = Self.detail(TerminalFixture.item(131), summary: nil)

        // when
        await fixture.submit("peek 131")
        await fixture.respond(\.fetchItemDetail, .detail(detail))

        // then
        #expect(detail.body == nil && detail.bodyLength == nil)
        #expect(fixture.state.lines.last == .itemDetail(detail: detail))
    }

    @Test(arguments: [
        ("열기", TerminalViewState.Line.missingArgument(command: .peek)),
        ("열기 131 140", .oneNumberOnly(command: .peek)),
        ("열기 abc", .invalidNumber(input: "abc")),
    ])
    func 번호가하나가아닐때_열면_요청없이실패줄을찍는지(typed: String, line: TerminalViewState.Line) async {
        // given
        let fixture = TerminalFixture()
        await fixture.attach()

        // when
        await fixture.submit(typed)

        // then
        #expect(fixture.stubs.requestCount == 0)
        #expect(fixture.state.lines.last == line)
    }

    @Test func 없는번호를열때_서버가없다고답하면_없는번호줄을찍는지() async {
        // given
        let fixture = TerminalFixture()
        await fixture.attach()

        // when
        await fixture.submit("열기 57")
        await fixture.respond(\.fetchItemDetail, .notFound(numbers: [57]))

        // then
        #expect(fixture.state.lines.last == .notFound(numbers: [57]))
    }

    @Test func 열때_서버에닿지못하면_열기실패줄과다시칠명령을찍는지() async {
        // given
        let fixture = TerminalFixture()
        await fixture.attach()

        // when
        await fixture.submit("열기 131")
        await fixture.disconnect(\.fetchItemDetail, .failed(.disconnected))

        // then
        #expect(fixture.state.lines.last == .commandFailed(command: .peek, reason: .disconnected, retry: "열기 131"))
    }

    @Test func 자세히보기줄이있을때_기록을남기고읽으면_같은줄로되살리는지() {
        // given
        let lines: [TerminalViewState.Line] = [.prompt(text: "열기 131"), .itemDetail(detail: Self.detail), .oneNumberOnly(command: .peek)]

        // when
        let restored = TerminalHistory.decode(
            TerminalHistory.encode(TerminalHistory.Snapshot(lines: lines, input: "", selection: []))
        )

        // then
        #expect(restored?.lines == lines)
    }
}
