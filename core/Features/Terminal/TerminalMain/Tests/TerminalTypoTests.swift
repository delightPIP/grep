import FeatureTerminal
import FeatureTerminalInterface
import SearchTesting
import Testing

@MainActor
struct TerminalTypoTests {
    @Test func 한글명령오타를쳤을때_제안을붙이고빈엔터를치면_제안된명령을실행하는지() async {
        // given
        let fixture = TerminalFixture()
        await fixture.attach()

        // when
        await fixture.submit("찻기 결제")
        let suggestedLine = fixture.state.lines.last
        await fixture.submit("")
        await fixture.respond(\.searchItems, TerminalFixture.found([], total: 0))
        await fixture.respond(\.fetchRecentItems, TerminalFixture.recent([]))

        // then
        #expect(suggestedLine == .unknownCommand(name: "찻기", suggestion: "찾기 결제"))
        #expect(fixture.stubs.searchItems.received.map(\.query.text) == ["결제"])
    }

    @Test func 오타제안이떠있을때_글을붙여넣고빈엔터를치면_오래된제안을실행하지않는지() async {
        // given: commands.md 입력 받아 주기. 다른 입력이 오면 제안은 사라진다
        let fixture = TerminalFixture()
        await fixture.attach()
        await fixture.submit("로그아우")
        let suggested = fixture.state.lines.last == .unknownCommand(name: "로그아우", suggestion: "로그아웃")
        await fixture.send(.pasted(text: "https://example.com/a"))
        await fixture.respond(\.saveItem, .saved(TerminalFixture.item(35)))
        let requestsBeforeEnter = fixture.stubs.requestCount
        let linesBeforeEnter = fixture.state.lines

        // when
        await fixture.submit("")

        // then
        #expect(suggested)
        #expect(fixture.stubs.requestCount == requestsBeforeEnter)
        #expect(fixture.state.lines == linesBeforeEnter)
        #expect(fixture.listener.signOutRequestCount == 0)
    }

    @Test func 오타제안이떠있을때_글자를쳤다가지우고빈엔터를치면_제안을실행하지않는지() async {
        // given: commands.md 입력 받아 주기. 다른 글자를 치면 제안은 사라진다
        let fixture = TerminalFixture()
        await fixture.attach()
        await fixture.submit("찻기 결제")
        await fixture.send(.inputChanged(text: "ㅊ"))
        await fixture.send(.inputChanged(text: ""))
        let linesBeforeEnter = fixture.state.lines

        // when
        await fixture.submit("")

        // then
        #expect(fixture.stubs.requestCount == 0)
        #expect(fixture.state.lines == linesBeforeEnter)
    }

    @Test func 영문명령오타를쳤을때_가까운영문명령을제안하는지() async {
        // given
        let fixture = TerminalFixture()
        await fixture.attach()

        // when
        await fixture.submit("seak pay")

        // then
        #expect(fixture.state.lines.last == .unknownCommand(name: "seak", suggestion: "seek pay"))
    }

    @Test(arguments: [
        ("빼기 6", "빼기", "고르기 빼기 6"),
        ("비우기", "비우기", "고르기 비우기"),
        ("remove 6 7", "remove", "pick remove 6 7"),
        ("clear", "clear", "pick clear"),
    ])
    func 빼기6을치면_고르기빼기6을제안하는지(typed: String, word: String, suggestion: String) async {
        // given
        let fixture = TerminalFixture()
        await fixture.attach()

        // when
        await fixture.submit(typed)

        // then
        #expect(fixture.state.lines.last == .unknownCommand(name: word, suggestion: suggestion))
    }

    @Test func 오타제안이떠있을때_다른명령을치면_제안이사라지고빈엔터에실행되지않는지() async {
        // given
        let fixture = TerminalFixture()
        await fixture.attach()
        await fixture.submit("찻기 결제")

        // when
        await fixture.submit("도움말")
        await fixture.submit("")

        // then
        #expect(fixture.stubs.requestCount == 0)
        #expect(fixture.state.lines.last == .guide)
    }
}
