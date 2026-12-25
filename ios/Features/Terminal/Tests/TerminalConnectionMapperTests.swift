import ConnectionDomain
import FeatureTerminalAdapter
import FeatureTerminalInterface
import FeatureTerminalUI
import Testing

/// AI 도구 연결 줄과 끊기 확인 시트(#208, ACC-002 규칙 7·10·11, MOB-002 규칙 4). 문구는 웹 `lines/connection.tsx`와 같다.
struct TerminalConnectionMapperTests {
    private let mcpUrl = "https://grep.example/mcp"

    private func lines(_ line: TerminalViewState.Line) -> [TerminalOutputBlockLine] {
        TerminalStateMapper.map(TerminalViewState(lines: [line])).blocks.first?.lines ?? []
    }

    @Test func 연결이없을때_목록을매핑하면_연결주소안내와0개를보이는지() {
        // given / when
        let result = lines(.connectionList(mcpUrl: mcpUrl, connections: []))

        // then
        #expect(result == [
            .status(tone: .info, boldPrefix: nil, body: "연결 주소  https://grep.example/mcp"),
            .plain(text: "  AI 도구의 연결(MCP) 설정에 이 주소를 넣고 그렙 계정으로 로그인. 연결한 도구는 검색·읽기만 가능", dim: true),
            .status(tone: .info, boldPrefix: nil, body: "연결 0개"),
        ])
    }

    @Test func 연결이있을때_목록을매핑하면_한국날짜로연결읽음칸과끊기칩을보이는지() {
        // given
        let connections = [
            ConnectionEntry(number: 1, client: "Claude", connectedAt: "2026-11-25T16:30:00Z", lastReadAt: "2026-11-27T01:00:00Z"),
            ConnectionEntry(number: 2, client: "ChatGPT", connectedAt: "2026-11-28T03:00:00Z", lastReadAt: nil),
        ]

        // when
        let result = lines(.connectionList(mcpUrl: mcpUrl, connections: connections))

        // then
        #expect(Array(result.dropFirst(2)) == [
            .plain(text: "2개 연결", dim: false),
            .plain(text: "1  Claude  연결 11/26  읽음 11/27", dim: false),
            .plain(text: "2  ChatGPT  연결 11/28", dim: false),
            .chipLine(prefix: "→ ", chips: [TerminalChip(label: "연결 끊기 <번호>", command: "연결 끊기 ")], suffix: "", tone: nil),
        ])
    }

    @Test func 끊었거나이미끊겼거나없는번호일때_매핑하면_웹과같은문구인지() {
        // given / when / then
        #expect(lines(.disconnected(client: "Claude", already: false)) == [.status(tone: .ok, boldPrefix: nil, body: "끊김  Claude")])
        #expect(lines(.disconnected(client: "Claude", already: true)) == [.status(tone: .warn, boldPrefix: nil, body: "이미 끊김  Claude")])
        #expect(lines(.connectionNotFound(number: 7)) == [.status(tone: .error, boldPrefix: nil, body: "없는 연결: 7")])
    }

    @Test(arguments: [(ConnectionEndReason.expired, "로그인 만료"), (.revoked, "다른 기기에서 끊음")])
    func 연결이끝났을때_매핑하면_이유와연결칩을보이는지(reason: ConnectionEndReason, label: String) {
        // given / when
        let result = lines(.connectionEnded(client: "Claude", reason: reason))

        // then
        #expect(result == [
            .status(tone: .warn, boldPrefix: nil, body: "연결 끊김: Claude (\(label))"),
            .chipLine(prefix: "→ ", chips: [TerminalChip(label: "연결", command: "연결")], suffix: "", tone: nil),
        ])
    }

    @Test func 끊기확인일때_매핑하면_확인줄과끊기시트를띄우는지() {
        // given
        let state = TerminalViewState(lines: [.prompt(text: "연결 끊기 1"), .disconnectConfirm(number: 1, client: "Claude")])

        // when
        let presentation = TerminalStateMapper.map(state)

        // then
        #expect(presentation.blocks.first?.lines.last
            == .status(tone: .warn, boldPrefix: "끊기?", body: " Claude (다시 연결하려면 처음부터)"))
        #expect(presentation.pendingConfirm == TerminalConfirmPrompt(question: "끊기? Claude (다시 연결하려면 처음부터)", answer: "끊기"))
    }
}
