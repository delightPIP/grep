import GrepCore
import GrepCoreTesting
import TerminalCommandKit
import TerminalCommandKitTesting
import TerminalDomain
import Testing

@testable import TerminalBrowse

/// 최근·찾기 모듈만 붙여 본다(commands 6절).
@MainActor
struct TerminalBrowseCommandsTests {
    private static let itemJSON = #"{"number":5,"kind":"link","title":"자료 5","source":"example.com","status":"ready","blockedReason":null,"listSummary":"요약","summarySource":"ai","partialNote":null,"tags":[],"matchedIn":null,"savedAt":"2026-11-27T10:00:00+09:00"}"#

    private let context = FakeTerminalContext()

    @Test func 최근을쳤을때_다음쪽이있으면_목록과다음쪽커서를넘기는지() async {
        // given
        let commands = TerminalBrowseCommands(context: context)

        // when
        commands.showRecent(limit: 5, period: nil, typed: "최근 5")
        await runCurrent()
        context.transport.respond(json: #"{"items":[\#(Self.itemJSON)],"nextCursor":"c2"}"#)
        await runCurrent()

        // then
        #expect(context.transport.requests.last?.path == "/items?limit=5")
        #expect(context.shownLists.count == 1)
        #expect(context.shownLists.first?.nextCursor == "c2")
        #expect(context.shownLists.first?.source == .recent(limit: 5, period: nil))
    }

    @Test func 검색어없이찾기를쳤을때_찾으면_요청없이빠진인자줄을찍는지() {
        // given
        let commands = TerminalBrowseCommands(context: context)

        // when
        commands.seek(.missingArgument, typed: "찾기")

        // then
        #expect(context.viewState.lines == [.prompt(text: "찾기"), .missingArgument(command: .seek)])
        #expect(context.transport.requests.isEmpty)
    }
}
