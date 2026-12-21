@testable import FeatureTerminalUI
import Testing

/// 목록 행 누르기(MOB-002 예외 표)와 출력이 붙을 때 맨 아래로 내리는 기준(U10-A-01).
struct TerminalRowTapTests {
    private func row(number: Int, isPicked: Bool) -> TerminalItemRow {
        TerminalItemRow(
            number: number,
            title: "자료 \(number)",
            meta: "example.com · 2026-11-26 14:03",
            summary: nil,
            summaryIsWarning: false,
            matchLabel: nil,
            tags: [],
            isPicked: isPicked
        )
    }

    @Test func 고르지않은행일때_누르면_고르기를보내는지() {
        // when / then
        #expect(row(number: 131, isPicked: false).tapCommand == "고르기 131")
    }

    @Test func 이미고른행일때_누르면_고르기빼기를보내는지() {
        // when / then
        #expect(row(number: 131, isPicked: true).tapCommand == "고르기 빼기 131")
    }

    @Test func 블록하나가있을때_그블록에줄이붙으면_출력줄수가늘어나는지() {
        // given
        let before = TerminalPresentation(blocks: [
            TerminalOutputBlock(id: 1, lines: [.prompt(command: "찾기 회의", failed: false)]),
        ])

        // when
        let after = TerminalPresentation(blocks: [
            TerminalOutputBlock(id: 1, lines: [.prompt(command: "찾기 회의", failed: false), .prompt(command: "찾기 회의", failed: false)]),
        ])

        // then
        #expect(before.outputLineCount == 1)
        #expect(after.outputLineCount == 2)
    }
}
