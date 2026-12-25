import FeatureTerminalAdapter
import FeatureTerminalInterface
import FeatureTerminalUI
import HandoffDomain
import ItemDomain
import Testing

/// 빠진 인자 문구(commands 6절, ARC-001·ARC-011·ARC-012 사용자 문구)와 넘기기의 빠진 자료 수(ARC-003 규칙 10).
struct TerminalMissingArgumentMapperTests {
    @Test(arguments: [
        (CommandName.peek, "번호 없음  예: 열기 131"),
        (CommandName.gather, "검색어 없음  예: 찾아두기 텀블러 캠페인"),
        (CommandName.drop, "번호 없음  예: 버리기 131"),
        (CommandName.revive, "번호 없음  예: 되살리기 131"),
        (CommandName.revise, "번호 없음  예: 고치기 131"),
        (CommandName.pack, "번호 없음  예: 묶음 <이름> 빼기 131"),
        (CommandName.handoff, "선택한 자료 없음  예: 고르기 131"),
        (CommandName.plug, "번호 없음  예: 연결 끊기 1"),
        (CommandName.about, "명령 없음  예: 설명 찾기"),
    ])
    func 인자를빠뜨린명령일때_매핑하면_명령별오류줄을만드는지(command: CommandName, expected: String) {
        // given
        let state = TerminalViewState(lines: [.missingArgument(command: command)])

        // when
        let presentation = TerminalStateMapper.map(state)

        // then
        #expect(presentation.blocks.first?.lines == [.status(tone: .error, boldPrefix: nil, body: expected)])
    }

    @Test func 고르기빼기를번호없이쳤을때_매핑하면_빼기예시를보이는지() {
        // given
        let state = TerminalViewState(lines: [.missingArgument(command: .pick, sub: .unpick)])

        // when
        let presentation = TerminalStateMapper.map(state)

        // then
        #expect(presentation.blocks.first?.lines == [.status(tone: .error, boldPrefix: nil, body: "번호 없음  예: 고르기 빼기 131")])
    }

    @Test func 넘길때지운자료가있었을때_매핑하면_빠진자료수를싣는지() {
        // given
        let result = HandoffResult(
            items: [ItemRef(number: 131, title: "결제 가이드")],
            bundle: "결제조사",
            removedCount: 2,
            charCount: 1240,
            missingSummaryCount: 0,
            text: "본문 미리보기"
        )
        let state = TerminalViewState(lines: [.handedOff(result: result)])

        // when
        let presentation = TerminalStateMapper.map(state)

        // then
        #expect(presentation.blocks.first?.lines == [
            .handedOff(TerminalHandoffPresentation(
                items: [TerminalItemRef(number: 131, title: "결제 가이드")],
                charCountText: "1,240자",
                missingSummaryCount: 0,
                text: "본문 미리보기",
                removedCount: 2
            )),
        ])
    }
}
