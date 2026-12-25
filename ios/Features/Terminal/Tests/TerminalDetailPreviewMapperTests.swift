import FeatureTerminalAdapter
import FeatureTerminalInterface
import FeatureTerminalUI
import ItemDomain
import Testing

/// 자세히 보기 원본 미리보기(ARC-011 규칙 9, QA 3차 iOS-8): 이미지는 그림, PDF는 첫 쪽, 링크·글은 없음.
struct TerminalDetailPreviewMapperTests {
    private func preview(kind: ItemKind, source: String?, originalUrl: String?, previewUrl: String?) -> TerminalOriginalPreview? {
        let item = ItemSummary(
            number: 3, kind: kind, title: "자료", source: source, status: .ready, blockedReason: nil,
            summarySource: .ai, partialNote: nil, tags: [], savedAt: "2026-11-26T05:03:00Z"
        )
        let detail = ItemDetail(
            item: item, url: nil, handoffSummary: nil, allTags: [], bundles: [], bodyLength: nil, body: nil,
            bodyFromImage: false, originalUrl: originalUrl, previewUrl: previewUrl
        )
        let state = TerminalViewState(lines: [.itemDetail(detail: detail)])
        guard case .itemDetail(let presentation) = TerminalStateMapper.map(state).blocks.first?.lines.first else { return nil }
        return presentation.preview
    }

    @Test func 이미지파일일때_매핑하면_미리보기주소로그림을그리는지() {
        // given / when
        let result = preview(kind: .file, source: "png", originalUrl: "https://files.example/3", previewUrl: "https://files.example/3.png")

        // then
        #expect(result == .image(url: "https://files.example/3.png"))
    }

    @Test func PDF파일일때_매핑하면_원본주소로첫쪽을그리는지() {
        // given / when
        let result = preview(kind: .file, source: "pdf", originalUrl: "https://files.example/3.pdf", previewUrl: nil)

        // then
        #expect(result == .pdfFirstPage(url: "https://files.example/3.pdf"))
    }

    @Test func 링크자료일때_매핑하면_미리보기가없는지() {
        // given / when
        let result = preview(kind: .link, source: "example.com", originalUrl: nil, previewUrl: nil)

        // then
        #expect(result == nil)
    }
}
