import FeatureTerminalAdapter
import FeatureTerminalInterface
import FeatureTerminalUI
import ItemDomain
import Testing

/// 담기 줄 아래 처리 결과(ARC-005 규칙 10). `· 요약 생성 중` 자리에 끝난 결과를 둔다.
struct TerminalSavedResultMapperTests {
    private func item(
        kind: ItemKind = .link,
        status: ItemStatus,
        blockedReason: BlockedReason? = nil,
        listSummary: String? = nil,
        partialNote: String? = nil
    ) -> ItemSummary {
        ItemSummary(
            number: 5,
            kind: kind,
            title: "결제 가이드",
            source: "tosspayments",
            status: status,
            blockedReason: blockedReason,
            listSummary: listSummary,
            partialNote: partialNote,
            tags: [],
            savedAt: "2026-11-26T05:03:00Z"
        )
    }

    private func resultLines(_ item: ItemSummary) -> [TerminalOutputBlockLine] {
        let lines = TerminalStateMapper.map(TerminalViewState(lines: [.saved(item: item)])).blocks.first?.lines ?? []
        return Array(lines.dropFirst())
    }

    @Test func 저장한자료의처리가끝났을때_매핑하면_요약생성중자리에한줄요약을두는지() {
        // given
        let done = item(status: .ready, listSummary: "카드 결제 흐름 정리")

        // when
        let lines = resultLines(done)

        // then
        #expect(lines == [.plain(text: "카드 결제 흐름 정리", dim: true)])
    }

    @Test func 일부만읽은자료의처리가끝났을때_매핑하면_요약뒤에그사정을붙이는지() {
        // given
        let partial = item(status: .ready, listSummary: "카드 결제 흐름 정리", partialNote: "본문 일부만 가져옴")

        // when
        let lines = resultLines(partial)

        // then
        #expect(lines == [.plain(text: "카드 결제 흐름 정리 (본문 일부만 가져옴)", dim: true)])
    }

    @Test func 저장한링크의본문을못가져왔을때_매핑하면_이유와제목링크만저장을두는지() {
        // given
        let blocked = item(status: .blocked, blockedReason: .loginRequired)

        // when
        let lines = resultLines(blocked)

        // then
        #expect(lines == [.status(tone: .warn, boldPrefix: nil, body: "본문 못 가져옴: 로그인 필요  제목·링크만 저장")])
    }

    @Test func 저장한파일의본문을못가져왔을때_매핑하면_이유만두는지() {
        // given
        let blocked = item(kind: .file, status: .blocked, blockedReason: .encrypted)

        // when
        let lines = resultLines(blocked)

        // then
        #expect(lines == [.status(tone: .warn, boldPrefix: nil, body: "본문 못 가져옴: 암호 걸린 PDF")])
    }

    @Test func 저장한자료의처리가실패했을때_매핑하면_요약못만듦을두는지() {
        // given
        let failed = item(status: .failed)

        // when
        let lines = resultLines(failed)

        // then
        #expect(lines == [.status(tone: .warn, boldPrefix: nil, body: "요약 못 만듦  제목·출처만 넘김")])
    }

    @Test func 요약없이끝난자료일때_매핑하면_아래줄을두지않는지() {
        // given
        let done = item(status: .ready)

        // when
        let lines = resultLines(done)

        // then
        #expect(lines.isEmpty)
    }
}
