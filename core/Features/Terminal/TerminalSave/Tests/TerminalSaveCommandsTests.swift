import GrepCore
import GrepCoreTesting
import ItemDomain
import TerminalCommandKitTesting
import TerminalDomain
import Testing

@testable import TerminalSave

/// 담기 모듈만 붙여 본다(ARC-005, commands 3절).
@MainActor
struct TerminalSaveCommandsTests {
    private static let itemJSON = #"{"number":5,"kind":"link","title":"자료 5","source":"example.com","status":"ready","blockedReason":null,"listSummary":"요약","summarySource":"ai","partialNote":null,"tags":[],"matchedIn":null,"savedAt":"2026-11-27T10:00:00+09:00"}"#

    private let context = FakeTerminalContext()

    @Test func 링크를붙여넣었을때_저장되면_입력차례를늘리고자료가바뀌었다고알리는지() async {
        // given
        let commands = TerminalSaveCommands(context: context)

        // when
        commands.paste("https://example.com")
        await runCurrent()
        context.transport.respond(status: 201, json: #"{"result":"saved","item":\#(Self.itemJSON)}"#)
        await runCurrent()

        // then
        #expect(context.inputSequence == 1)
        #expect(context.transport.requests.last?.path == "/items")
        #expect(context.viewState.lines.first == .prompt(text: "담기 https://example.com"))
        #expect(context.itemsChangedCount == 1)
    }

    @Test func 빈글을붙여넣었을때_붙여넣으면_아무것도하지않는지() async {
        // given
        let commands = TerminalSaveCommands(context: context)

        // when
        commands.paste("   ")
        await runCurrent()

        // then
        #expect(context.inputSequence == 0)
        #expect(context.transport.requests.isEmpty)
    }

    @Test func 샘플을저장할때_서버에닿지못하면_다시칠명령과실패줄을찍는지() async {
        // given
        let commands = TerminalSaveCommands(context: context)
        context.samples.saveOutcome = .failed(.disconnected)

        // when
        commands.saveSamples()
        await runCurrent()

        // then
        #expect(context.samples.saveCount == 1)
        #expect(context.viewState.lines.last == .commandFailed(command: .keep, reason: .disconnected, retry: "샘플"))
    }
}
