import FeatureTerminalAdapter
import FeatureTerminalInterface
import FeatureTerminalUI
import GrepCore
import Testing

/// 북마크 가져오기 줄(#210, commands 6절 가져오기, COM-004). 문구는 웹 `lines/import.tsx`·`output-line.tsx`와 같다.
struct TerminalImportMapperTests {
    private let importMax = TerminalLimits.current.importMax

    private func lines(_ line: TerminalViewState.Line) -> [TerminalOutputBlockLine] {
        TerminalStateMapper.map(TerminalViewState(lines: [line])).blocks.first?.lines ?? []
    }

    @Test func 가져오기를쳤을때_매핑하면_한번상한을core값으로넣은안내인지() {
        // given / when
        let result = lines(.importPrompt)

        // then
        #expect(result == [
            .status(tone: .info, boldPrefix: nil, body: "북마크 파일을 끌어다 놓기 (브라우저에서 내보낸 HTML, 한 번에 \(importMax)건)"),
        ])
    }

    @Test func 가져오는중일때_매핑하면_진행건수와계속된다는안내인지() {
        // given / when
        let result = lines(.importProgress(done: 40, total: 120))

        // then
        #expect(result == [
            .status(tone: .info, boldPrefix: nil, body: "가져오는 중  40 / 120건"),
            .plain(text: "  다른 명령을 쳐도 계속됨", dim: true),
        ])
    }

    @Test func 다가져왔을때_실패와상한초과가있으면_실패링크줄과나눠서다시칩을보이는지() {
        // given / when
        let result = lines(.importFinished(saved: 180, skipped: 15, failed: 2, overLimit: 30, failedUrls: ["https://a.example", "https://b.example"]))

        // then
        #expect(result == [
            .status(tone: .ok, boldPrefix: nil, body: "저장 180건 · 건너뜀 15건 (이미 저장됨) · 실패 2건"),
            .plain(text: "  실패: https://a.example", dim: true),
            .plain(text: "  실패: https://b.example", dim: true),
            .chipLine(
                prefix: "\(importMax)건 넘어 안 가져옴 30건  → 나눠서 다시: ",
                chips: [TerminalChip(label: "가져오기", command: "가져오기")],
                suffix: "",
                tone: .warn
            ),
        ])
    }

    @Test func 다가져왔을때_실패와상한초과가없으면_결과한줄만보이는지() {
        // given / when
        let result = lines(.importFinished(saved: 12, skipped: 0, failed: 0, overLimit: 0, failedUrls: []))

        // then
        #expect(result == [.status(tone: .ok, boldPrefix: nil, body: "저장 12건 · 건너뜀 0건 (이미 저장됨) · 실패 0건")])
    }

    @Test func 북마크파일을끌어다놓았을때_매핑하면_가져오기를제안만하는지() {
        // given / when
        let result = lines(.importSuggest(fileName: "bookmarks.html"))

        // then
        #expect(result == [
            .chipLine(prefix: "→ 북마크 파일이면: ", chips: [TerminalChip(label: "가져오기", command: "가져오기")], suffix: "", tone: nil),
        ])
    }
}
