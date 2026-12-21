import FeatureTerminalAdapter
import FeatureTerminalInterface
import FeatureTerminalUI
import GrepCore
import Testing

/// 매퍼는 상한을 core가 상태에 실어 보낸 `state.limits`에서 읽는다(U11-A-07).
struct TerminalLimitsMapperTests {
    private static let custom = TerminalLimits(handoffInstant: 3, handoffFirstPage: 7, importMax: 50, uploadMaxMegabytes: 9)

    @Test func 상태의상한이기본값과다를때_넘기기확인을매핑하면_상태의상한을쓰는지() {
        // given
        let state = TerminalViewState(lines: [.handoffConfirm(total: 12)], limits: Self.custom)

        // when
        let line = TerminalStateMapper.map(state).blocks.first?.lines.first

        // then
        #expect(line == .handoffConfirm(total: 12, instantLimit: 3, choices: [
            TerminalChoiceItem(command: "앞7", label: "앞 7건만"),
            TerminalChoiceItem(command: "전부", label: "12건 전부"),
            TerminalChoiceItem(command: "취소", label: "그 외 입력", input: ""),
        ]))
    }

    @Test func 상태의상한이기본값과다를때_너무큰파일저장실패를매핑하면_상태의MB상한을쓰는지() {
        // given
        let state = TerminalViewState(
            lines: [.saveFailed(reason: .tooLarge(fileName: "a.pdf", bytes: 10_000_000), recovery: .inputKept)],
            limits: Self.custom
        )

        // when
        let line = TerminalStateMapper.map(state).blocks.first?.lines.first

        // then
        guard case .status(_, _, let body) = line else {
            Issue.record("상태 줄이 아님: \(String(describing: line))")
            return
        }
        #expect(body.contains("9MB 넘음"))
    }
}
