import FeatureTerminalAdapter
import FeatureTerminalInterface
import FeatureTerminalUI
import ItemDomain
import Testing

/// 공유로 끝내 저장하지 못한 알림 줄(#269, MOB-003 규칙 6·사용자 문구 `✗ 공유로 저장 못 함 N건`).
struct TerminalShareFailureMapperTests {
    private func lines(_ line: TerminalViewState.Line) -> [TerminalOutputBlockLine] {
        TerminalStateMapper.map(TerminalViewState(lines: [line])).blocks.first?.lines ?? []
    }

    @Test func 공유실패가있을때_매핑하면_건수와항목별이름이유를보이는지() {
        // given / when
        let result = lines(.shareFailed(items: [
            ShareFailureNotice(name: "a.zip", reason: .unsupportedFormat(fileExtension: "zip")),
            ShareFailureNotice(name: "https://example.com/a", reason: .serverError),
        ]))

        // then
        #expect(result == [
            .status(tone: .error, boldPrefix: nil, body: "공유로 저장 못 함 2건"),
            .plain(text: "a.zip · 받지 않는 형식 (.zip)", dim: true),
            .plain(text: "https://example.com/a · 서버 오류", dim: true),
        ])
    }
}
