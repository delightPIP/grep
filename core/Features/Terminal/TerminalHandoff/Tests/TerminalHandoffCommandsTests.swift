import FeatureTerminalInterface
import FeatureTerminalTesting
import ItemDomain
import TerminalCommandKitTesting
import TerminalDomain
import Testing

@testable import TerminalHandoff

/// 고르기·넘기기 모듈만 붙여 본다(COM-008, MOB-002).
@MainActor
struct TerminalHandoffCommandsTests {
    private let stubs = TerminalUseCaseStubs()

    @Test func 고른자료가있을때_고르기비우기를치면_요청없이선택을비우는지() {
        // given
        let ref = ItemRef(number: 5, title: "자료 5", kind: .link, source: "example.com")
        let context = FakeTerminalContext(viewState: TerminalViewState(selection: [ref]))
        let commands = TerminalHandoffCommands(context: context, useCases: stubs.useCases.handoff)

        // when
        commands.pick(PickCommand.parse("비우기"), typed: "고르기 비우기")

        // then
        #expect(context.viewState.selection.isEmpty)
        #expect(context.viewState.lines.last == .pickCleared(count: 1))
        #expect(stubs.fetchItemStatuses.received.isEmpty)
    }

    @Test func 고른자료가없을때_넘기기를치면_요청없이빠진인자줄을찍는지() {
        // given
        let context = FakeTerminalContext()
        let commands = TerminalHandoffCommands(context: context, useCases: stubs.useCases.handoff)

        // when
        commands.handOffSelection(typed: "넘기기")

        // then
        #expect(context.viewState.lines == [.prompt(text: "넘기기"), .missingArgument(command: .handoff)])
        #expect(stubs.composeHandoff.received.isEmpty)
    }
}
