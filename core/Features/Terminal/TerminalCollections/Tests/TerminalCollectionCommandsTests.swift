import GrepCore
import GrepCoreTesting
import TerminalCommandKitTesting
import TerminalDomain
import Testing

@testable import TerminalCollections

/// 묶음·휴지통·고치기 모듈만 붙여 본다(ARC-008, COM-007).
@MainActor
struct TerminalCollectionCommandsTests {
    private let context = FakeTerminalContext()

    @Test func 한건을버릴때_옮겨지면_자료가바뀌었다고알리는지() async {
        // given
        let commands = TerminalCollectionCommands(context: context)

        // when
        commands.dropItems("5", typed: "버리기 5")
        await runCurrent()
        context.transport.respond(json: #"{"items":[{"number":5,"title":"자료 5"}]}"#)
        await runCurrent()

        // then
        #expect(context.transport.requests.last?.path == "/items/trash")
        #expect(context.itemsChangedCount == 1)
        #expect(context.viewState.lines.contains(.dropped(items: [ItemRef(number: 5, title: "자료 5")])))
    }

    @Test func 여러건을버릴때_묻고_다른글로답하면_보내지않는지() async {
        // given
        let commands = TerminalCollectionCommands(context: context)
        commands.dropItems("5 6", typed: "버리기 5 6")

        // when
        let answered = commands.answer("최근")
        commands.cancelPendingAnswer()
        await runCurrent()

        // then
        #expect(!answered)
        #expect(context.viewState.lines.last == .dropConfirm(total: 2))
        #expect(context.transport.requests.isEmpty)
        #expect(!commands.hasPendingAnswer)
    }
}
