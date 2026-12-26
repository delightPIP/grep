import ConnectionDomain
import FeatureTerminalTesting
import TerminalCommandKitTesting
import Testing
import TimeTesting

@testable import TerminalConnections

/// 연결 모듈만 붙여 확인 대기(COM-007, ACC-002)를 본다.
@MainActor
struct TerminalConnectionCommandsTests {
    private let context = FakeTerminalContext()
    private let stubs = TerminalUseCaseStubs()
    private var commands: TerminalConnectionCommands { TerminalConnectionCommands(context: context, useCases: stubs.useCases.connections) }

    @Test func 로그아웃모든기기를물었을때_로그아웃으로답하면_전역로그아웃을요청하는지() async {
        // given
        let commands = commands
        commands.askSignOutEverywhere(typed: "로그아웃 모든기기")

        // when
        let answered = commands.answer("로그아웃")

        // then
        #expect(answered)
        #expect(context.signOutEverywhereCount == 1)
        #expect(!commands.hasPendingAnswer)
    }

    @Test func 로그아웃모든기기를물었을때_다른글로답하면_답으로받지않고대기를남기는지() {
        // given
        let commands = commands
        commands.askSignOutEverywhere(typed: "로그아웃 모든기기")

        // when
        let answered = commands.answer("최근")

        // then
        #expect(!answered)
        #expect(commands.hasPendingAnswer)
        #expect(context.signOutEverywhereCount == 0)
    }

    @Test func 연결끊기를물었을때_끊기로답해끊기면_연결이바뀌었다고알리는지() async {
        // given
        let commands = commands
        let claude = ConnectionEntry(number: 1, client: "Claude", connectedAt: "2026-11-20T10:00:00+09:00", lastReadAt: nil)
        stubs.fetchConnections.outcome = .success(ConnectionList(mcpUrl: "https://g/mcp", connections: [claude]))
        stubs.endConnection.outcome = .success(EndedConnection(client: "Claude", already: false))
        commands.handleConnections("끊기 1", typed: "연결 끊기 1")
        await runCurrent()

        // when
        let answered = commands.answer("끊기")
        await runCurrent()

        // then
        #expect(answered)
        #expect(stubs.endConnection.received == [1])
        #expect(context.connectionsChangedCount == 1)
    }

    @Test func 연결끊기를확인했는데_서버에닿지못하면_다시에처음친명령을두는지() async {
        // given
        let commands = commands
        let claude = ConnectionEntry(number: 1, client: "Claude", connectedAt: "2026-11-20T10:00:00+09:00", lastReadAt: nil)
        stubs.fetchConnections.outcome = .success(ConnectionList(mcpUrl: "https://g/mcp", connections: [claude]))
        stubs.endConnection.outcome = .failed(.disconnected)
        commands.handleConnections("끊기 1", typed: "연결 끊기 1")
        await runCurrent()

        // when
        _ = commands.answer("끊기")
        await runCurrent()

        // then
        #expect(context.viewState.lines.last == .commandFailed(command: .plug, reason: .disconnected, retry: "연결 끊기 1"))
    }
}
