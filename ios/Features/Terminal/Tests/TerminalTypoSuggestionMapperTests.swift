import FeatureTerminalAdapter
import FeatureTerminalInterface
import FeatureTerminalUI
import GrepCore
import Testing

/// 없는 명령과 오타 제안(#211, commands.md 오타 제안 #118). 문구는 웹 `lines/guide.tsx`의 `UnknownCommandLines`와 같다.
struct TerminalTypoSuggestionMapperTests {
    @Test func 오타제안이있을때_매핑하면_없는명령과고친입력칩을보이는지() {
        // given
        let state = TerminalViewState(lines: [.prompt(text: "찻기 결제"), .unknownCommand(name: "찻기", suggestion: "찾기 결제")])

        // when
        let lines = TerminalStateMapper.map(state).blocks.first?.lines

        // then
        #expect(lines == [
            .prompt(command: "찻기 결제", failed: true),
            .status(tone: .error, boldPrefix: "없는 명령:", body: " 찻기"),
            .chipLine(prefix: "→ ", chips: [TerminalChip(label: "찾기 결제", command: "찾기 결제")], suffix: "?", tone: nil),
        ])
    }

    @Test func 오타제안이없을때_매핑하면_명령목록도움말칩을보이는지() {
        // given
        let state = TerminalViewState(lines: [.unknownCommand(name: "뭐야", suggestion: nil)])

        // when
        let lines = TerminalStateMapper.map(state).blocks.first?.lines

        // then
        #expect(lines == [
            .status(tone: .error, boldPrefix: "없는 명령:", body: " 뭐야"),
            .chipLine(prefix: "→ 명령 목록: ", chips: [TerminalChip(label: "도움말", command: "도움말")], suffix: "", tone: nil),
        ])
    }
}
