import FeatureTerminalUI
import Testing

/// 보관함 자세히 보기 화면은 터미널의 마지막 `열기` 결과를 다시 그린다(#273, ARC-011 규칙 8·9).
struct TerminalLatestDetailTests {
    private func detail(_ number: Int, title: String) -> TerminalItemDetailPresentation {
        TerminalItemDetailPresentation(
            number: number, title: title, isPicked: false, rows: [], bodyHead: nil, body: nil,
            bodyExpandedInitially: false, noBodyReason: nil, originalUrl: nil, actions: []
        )
    }

    @Test func 같은번호를여러번열었을때_그번호를찾으면_마지막자세히보기를돌려주는지() {
        // given
        let presentation = TerminalPresentation(blocks: [
            TerminalOutputBlock(id: 0, lines: [.itemDetail(detail(7, title: "처리 중"))]),
            TerminalOutputBlock(id: 1, lines: [.itemDetail(detail(8, title: "다른 자료"))]),
            TerminalOutputBlock(id: 2, lines: [.itemDetail(detail(7, title: "처리 끝"))]),
        ])

        // when
        let found = presentation.latestItemDetail(number: 7)

        // then
        #expect(found?.title == "처리 끝")
    }

    @Test func 연적없는번호면_nil인지() {
        // given
        let presentation = TerminalPresentation(blocks: [
            TerminalOutputBlock(id: 0, lines: [.itemDetail(detail(8, title: "다른 자료"))]),
        ])

        // when / then
        #expect(presentation.latestItemDetail(number: 7) == nil)
    }
}
