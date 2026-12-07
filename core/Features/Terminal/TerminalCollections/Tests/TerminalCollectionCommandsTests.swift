import GrepCore
import GrepCoreTesting
import ItemDomain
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
        context.trash.moveOutcome = .moved([ItemRef(number: 5, title: "자료 5")])

        // when
        commands.dropItems("5", typed: "버리기 5")
        await runCurrent()

        // then
        #expect(context.trash.trashedNumbers == [[5]])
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
        #expect(context.trash.trashedNumbers.isEmpty)
        #expect(!commands.hasPendingAnswer)
    }

    @Test func 태그빼기로고칠때_없는번호면_빼려던태그만보내고없는번호줄을찍는지() async {
        // given
        let commands = TerminalCollectionCommands(context: context)
        context.items.reviseOutcome = .notFound

        // when
        commands.reviseItem("3 -#읽을거리", typed: "고치기 3 -#읽을거리")
        await runCurrent()

        // then
        #expect(context.items.revisions == [.init(number: 3, title: nil, summary: nil, removeTags: ["읽을거리"])])
        #expect(context.viewState.lines.last == .notFound(numbers: [3]))
    }
}
