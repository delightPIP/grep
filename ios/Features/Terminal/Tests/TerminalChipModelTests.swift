import FeatureTerminalUI
import Testing

/// 칩 줄의 명령 칩: 인자가 다 찬 명령은 바로 실행, 빈칸으로 끝나는 명령은 입력줄에 찍기만(MOB-002 규칙 2).
struct TerminalChipModelTests {
    @Test func 인자가다찬명령일때_칩을만들면_바로실행하는지() {
        // given
        let chip = TerminalChip(label: "넘기기", command: "넘기기")

        // when
        let submitsImmediately = chip.submitsImmediately

        // then
        #expect(submitsImmediately)
    }

    @Test func 빈칸으로끝나는명령일때_칩을만들면_입력줄에찍기만하는지() {
        // given
        let chip = TerminalChip(label: "묶음 _", command: "묶음 ")

        // when
        let submitsImmediately = chip.submitsImmediately

        // then
        #expect(!submitsImmediately)
    }

    @Test func 칩줄을만들때_구분자를주지않으면_또는으로잇는지() {
        // given
        let chips = [TerminalChip(label: "최근", command: "최근")]

        // when
        let line = TerminalOutputBlockLine.chipLine(prefix: "→ ", chips: chips, suffix: "", tone: nil)

        // then
        #expect(line == .chipLine(prefix: "→ ", chips: chips, separator: " 또는 ", suffix: "", tone: nil))
    }
}
