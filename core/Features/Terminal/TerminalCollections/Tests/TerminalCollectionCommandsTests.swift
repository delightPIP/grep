import BundleDomain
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

    @Test func 여러건버리기를확인했는데_서버에닿지못하면_다시에처음친명령을두는지() async {
        // given
        let commands = TerminalCollectionCommands(context: context)
        context.trash.moveOutcome = .failed(.disconnected)
        commands.dropItems("5 6", typed: "버리기 5 6")

        // when
        _ = commands.answer("버리기")
        await runCurrent()

        // then: COM-010 규칙 1 `→ 다시: <친 명령>`. `버리기`만 다시 치면 번호가 없다.
        #expect(context.viewState.lines.last == .commandFailed(command: .drop, reason: .disconnected, retry: "버리기 5 6"))
    }

    @Test func 휴지통비우기를확인했는데_서버에닿지못하면_다시에처음친명령을두는지() async {
        // given
        let commands = TerminalCollectionCommands(context: context)
        context.trash.pageOutcome = .page(total: 3, items: [], nextCursor: nil)
        context.trash.emptyOutcome = .failed(.timedOut)
        commands.handleBin("비우기", typed: "휴지통 비우기")
        await runCurrent()

        // when
        _ = commands.answer("비우기")
        await runCurrent()

        // then
        #expect(context.viewState.lines.last == .commandFailed(command: .bin, reason: .timedOut, retry: "휴지통 비우기"))
    }

    @Test func 묶음지우기를확인했는데_서버에닿지못하면_다시에처음친명령을두는지() async {
        // given
        let commands = TerminalCollectionCommands(context: context)
        context.bundles.pageOutcome = .success(BundlePage(name: "pay", total: 2, items: [], nextCursor: nil))
        context.bundles.deleteOutcome = .failed(.serverError)
        commands.handleBundle("pay 지우기", typed: "묶음 pay 지우기")
        await runCurrent()

        // when
        _ = commands.answer("지우기")
        await runCurrent()

        // then
        #expect(context.viewState.lines.last == .commandFailed(command: .pack, reason: .serverError, retry: "묶음 pay 지우기"))
    }

    @Test func 고른자료를묶음에넣는동안_새로고르면_응답때보낸자료만선택에서빼는지() async {
        // given: 1·2를 골라 `묶음 pay`를 보냈다
        let one = ItemRef(number: 1, title: "자료 1")
        let two = ItemRef(number: 2, title: "자료 2")
        let seven = ItemRef(number: 7, title: "자료 7")
        context.update(context.viewState.with(selection: [one, two]))
        let commands = TerminalCollectionCommands(context: context)
        context.bundles.addOutcome = .success(BundleAdded(name: "pay", count: 2, alreadyCount: 0))
        commands.handleBundle("pay", typed: "묶음 pay")

        // when: 응답 전에 7을 골랐다
        context.update(context.viewState.with(selection: [one, two, seven]))
        await runCurrent()

        // then: 묶음에 넣지 않은 7은 선택에 남는다(`버리기`와 같다)
        #expect(context.bundles.added.map(\.numbers) == [[1, 2]])
        #expect(context.viewState.selection == [seven])
    }
}
