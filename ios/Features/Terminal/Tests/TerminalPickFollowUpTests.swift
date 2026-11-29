@testable import FeatureTerminalUI
import Testing

/// 줄 메뉴 `이것만 넘기기`: `고르기 N`이 선택에 들어온 뒤에 `넘기기`를 보낸다(MOB-002 규칙 7). Android `PickFollowUp`과 같다.
struct TerminalPickFollowUpTests {
    private let followUp = TerminalPickFollowUp(number: 131, command: "넘기기")

    private func ref(_ number: Int) -> TerminalItemRef {
        TerminalItemRef(number: number, title: "자료 \(number)", tag: "글 \(number)")
    }

    @Test func 고른번호가선택에들어왔을때_다음을물으면_이어보낼명령을돌려주는지() {
        // given / when
        let next = followUp.next(selection: [ref(131)], blocks: [])

        // then
        #expect(next == .send("넘기기"))
    }

    @Test func 고르기블록에아직결과가없을때_다음을물으면_기다리는지() {
        // given
        let blocks = [TerminalOutputBlock(id: 1, lines: [.prompt(command: "고르기 131", failed: false)])]

        // when
        let next = followUp.next(selection: [], blocks: blocks)

        // then
        #expect(next == .wait)
    }

    @Test func 고르기가끝났는데선택에없을때_다음을물으면_버리는지() {
        // given
        let blocks = [TerminalOutputBlock(id: 1, lines: [
            .prompt(command: "고르기 131", failed: true),
            .status(tone: .error, boldPrefix: nil, body: "없는 번호: 131"),
        ])]

        // when
        let next = followUp.next(selection: [], blocks: blocks)

        // then
        #expect(next == .drop)
    }
}
