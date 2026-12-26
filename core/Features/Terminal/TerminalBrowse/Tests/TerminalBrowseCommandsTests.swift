import FeatureTerminalTesting
import ItemDomain
import SearchDomain
import TerminalCommandKit
import TerminalCommandKitTesting
import Testing
import TimeTesting

@testable import TerminalBrowse

/// 최근·찾기 모듈만 붙여 본다(commands 6절).
@MainActor
struct TerminalBrowseCommandsTests {
    private static let item = ItemSummary(
        number: 5, kind: .link, title: "자료 5", source: "example.com", status: .ready,
        listSummary: "요약", summarySource: .ai, tags: [], savedAt: "2026-11-27T10:00:00+09:00"
    )

    private let context = FakeTerminalContext()
    private let stubs = TerminalUseCaseStubs()

    @Test func 최근을쳤을때_다음쪽이있으면_목록과다음쪽커서를넘기는지() async {
        // given
        let commands = TerminalBrowseCommands(context: context, useCases: stubs.useCases.browse)
        stubs.fetchRecentItems.outcome = .page(items: [Self.item], total: nil, nextCursor: "c2")

        // when
        commands.showRecent(limit: 5, period: nil, typed: "최근 5")
        await runCurrent()

        // then
        #expect(context.shownLists.count == 1)
        #expect(context.shownLists.first?.nextCursor == "c2")
        #expect(context.shownLists.first?.source == .recent(limit: 5, period: nil))
    }

    @Test func 검색어없이찾기를쳤을때_찾으면_요청없이빠진인자줄을찍는지() {
        // given
        let commands = TerminalBrowseCommands(context: context, useCases: stubs.useCases.browse)

        // when
        commands.seek(.missingArgument, typed: "찾기")

        // then
        #expect(context.viewState.lines == [.prompt(text: "찾기"), .missingArgument(command: .seek)])
        #expect(stubs.searchItems.received.isEmpty)
    }

    @Test func 열기를쳤을때_없는번호면_없는번호줄을찍는지() async {
        // given
        let commands = TerminalBrowseCommands(context: context, useCases: stubs.useCases.browse)
        stubs.fetchItemDetail.outcome = .notFound(numbers: [7])

        // when
        commands.peek("7", typed: "열기 7")
        await runCurrent()

        // then
        #expect(stubs.fetchItemDetail.received == [7])
        #expect(context.viewState.lines.last == .notFound(numbers: [7]))
    }

    @Test func 찾아둔것지우기를확인했는데_서버에닿지못하면_다시에처음친명령을두는지() async {
        // given
        let commands = TerminalBrowseCommands(context: context, useCases: stubs.useCases.browse)
        stubs.deleteSavedSearch.outcome = .failed(.disconnected)
        commands.handleGather("텀블러 지우기", typed: "찾아두기 텀블러 지우기")

        // when
        _ = commands.answer("지우기")
        await runCurrent()

        // then
        #expect(context.viewState.lines.last == .commandFailed(command: .gather, reason: .disconnected, retry: "찾아두기 텀블러 지우기"))
    }
}
