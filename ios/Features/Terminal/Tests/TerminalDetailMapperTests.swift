import FeatureTerminalAdapter
import FeatureTerminalInterface
import FeatureTerminalUI
import ItemDomain
import Testing

/// `열기 <번호>` 자세히 보기와 `번호 하나만`(#209, ARC-011 규칙 6·7). 문구는 웹 `lines/detail.tsx`와 같다.
struct TerminalDetailMapperTests {
    private func detail(_ line: TerminalViewState.Line, picked: [Int] = []) -> TerminalItemDetailPresentation? {
        let state = TerminalViewState(lines: [line], selection: picked.map { ItemRef(number: $0, title: "자료 \($0)") })
        guard case .itemDetail(let presentation) = TerminalStateMapper.map(state).blocks.first?.lines.first else { return nil }
        return presentation
    }

    @Test func 링크자료를열었을때_매핑하면_제목과이름표줄과다음명령을웹차례로담는지() throws {
        // given
        let item = makeItem(number: 131, kind: .link, title: "결제위젯 연동 가이드", source: "tosspayments.com", summarySource: .ai)
        let line = TerminalViewState.Line.itemDetail(detail: ItemDetail(
            item: item, url: "https://docs.tosspayments.com/guide", handoffSummary: "웹·모바일 결제위젯 정리",
            allTags: ["결제", "sdk"], bundles: [], bodyLength: 3420, body: "본문", bodyFromImage: false,
            originalUrl: nil, previewUrl: nil
        ))

        // when
        let presentation = try #require(detail(line, picked: [131]))

        // then
        #expect(presentation.number == 131)
        #expect(presentation.title == "결제위젯 연동 가이드")
        #expect(presentation.isPicked)
        #expect(presentation.rows.map(\.label) == ["출처", "저장", "AI 요약", "태그 (AI 추정)", "묶음"])
        #expect(presentation.rows[0] == TerminalDetailRow(label: "출처", value: "tosspayments.com", linkUrl: "https://docs.tosspayments.com/guide"))
        #expect(presentation.rows[1] == TerminalDetailRow(label: "저장", value: "2026-11-26 14:03"))
        #expect(presentation.rows[3].chips == [
            TerminalChip(label: "#결제", command: "찾기 #결제"),
            TerminalChip(label: "#sdk", command: "찾기 #sdk"),
        ])
        #expect(presentation.rows[4] == TerminalDetailRow(label: "묶음", value: "없음"))
        #expect(presentation.actions == [
            TerminalChip(label: "고르기 131", command: "고르기 131"),
            TerminalChip(label: "묶음 <이름>", command: "묶음 "),
            TerminalChip(label: "고치기 131", command: "고치기 131"),
            TerminalChip(label: "버리기 131", command: "버리기 131"),
        ])
    }

    @Test func 본문이있을때_매핑하면_글자수머리를쓰고글자료만펼쳐두는지() throws {
        // given
        let link = makeItem(number: 1, kind: .link, title: "링크", source: "example.com")
        let text = makeItem(number: 2, kind: .text, title: "붙여 넣은 글", source: nil)

        // when
        let linkDetail = try #require(detail(.itemDetail(detail: makeDetail(link, bodyLength: 3420, body: "가"))))
        let textDetail = try #require(detail(.itemDetail(detail: makeDetail(text, bodyLength: nil, body: "가나다"))))

        // then
        #expect(linkDetail.bodyHead == "본문 3,420자")
        #expect(!linkDetail.bodyExpandedInitially)
        #expect(textDetail.bodyHead == "본문 3자")
        #expect(textDetail.bodyExpandedInitially)
        #expect(textDetail.rows.first == TerminalDetailRow(label: "출처", value: "직접 넣음 · 글"))
    }

    @Test func 이미지에서일부만읽었을때_매핑하면_본문머리에읽은곳과일부안내를붙이는지() throws {
        // given
        let image = makeItem(number: 5, kind: .file, title: "캡처.png", source: "png", partialNote: "앞 5쪽만")

        // when
        let presentation = try #require(detail(.itemDetail(detail: makeDetail(
            image, bodyLength: 214, body: "글자", bodyFromImage: true, originalUrl: "https://files.example/5", previewUrl: "https://files.example/5.png"
        ))))

        // then
        #expect(presentation.bodyHead == "본문 (이미지에서 읽음) 214자 (앞 5쪽만)")
        #expect(presentation.rows.first?.value == "직접 넣음 · 이미지")
        #expect(presentation.originalUrl == "https://files.example/5")
    }

    @Test func 본문을못가져왔을때_매핑하면_상태경고와본문없음이유를담는지() throws {
        // given
        let blocked = makeItem(number: 64, kind: .link, title: "스레드", source: "threads.net", status: .blocked, blockedReason: .loginRequired)
        let failed = makeItem(number: 65, kind: .file, title: "보고서.pdf", source: "pdf", status: .failed)

        // when
        let blockedDetail = try #require(detail(.itemDetail(detail: makeDetail(blocked, bodyLength: nil, body: nil))))
        let failedDetail = try #require(detail(.itemDetail(detail: makeDetail(failed, bodyLength: nil, body: nil))))

        // then
        #expect(blockedDetail.rows.contains(TerminalDetailRow(label: "상태", value: "! 본문 못 가져옴: 로그인 필요  제목·링크만 저장", isWarning: true)))
        #expect(blockedDetail.noBodyReason == "로그인 필요")
        #expect(blockedDetail.bodyHead == nil)
        #expect(failedDetail.rows.contains(TerminalDetailRow(label: "상태", value: "! 요약 못 만듦  제목·출처만 넘김", isWarning: true)))
        #expect(failedDetail.noBodyReason == "처리 실패")
        #expect(failedDetail.rows.first?.value == "직접 넣음 · PDF")
    }

    @Test func 처리중이고직접고친요약과묶음이있을때_매핑하면_흐린상태와고친요약이름표와묶음칩인지() throws {
        // given
        let item = makeItem(number: 9, kind: .link, title: "처리 중", source: "swift.org", status: .processing, summarySource: .user)

        // when
        let presentation = try #require(detail(.itemDetail(detail: ItemDetail(
            item: item, url: nil, handoffSummary: "직접 쓴 요약", allTags: [], bundles: ["결제", "디자인"],
            bodyLength: nil, body: nil, bodyFromImage: false, originalUrl: nil, previewUrl: nil
        ))))

        // then
        #expect(presentation.rows.contains(TerminalDetailRow(label: "상태", value: "· 요약 생성 중", isMuted: true)))
        #expect(presentation.rows.contains(TerminalDetailRow(label: "요약 (직접 고침)", value: "직접 쓴 요약")))
        #expect(presentation.rows.last == TerminalDetailRow(label: "묶음", value: "", chips: [
            TerminalChip(label: "결제", command: "묶음 결제"),
            TerminalChip(label: "디자인", command: "묶음 디자인"),
        ]))
        #expect(presentation.noBodyReason == nil)
    }

    @Test func 번호를둘이상쳤을때_매핑하면_명령이름을넣은예시로알리는지() {
        // given / when
        let lines = TerminalStateMapper.map(TerminalViewState(lines: [.oneNumberOnly(command: .peek)])).blocks.first?.lines

        // then
        #expect(lines == [.status(tone: .error, boldPrefix: nil, body: "번호 하나만  예: 열기 131")])
    }

    private func makeItem(
        number: Int,
        kind: ItemKind,
        title: String,
        source: String?,
        status: ItemStatus = .ready,
        blockedReason: BlockedReason? = nil,
        summarySource: SummarySource? = nil,
        partialNote: String? = nil
    ) -> ItemSummary {
        ItemSummary(
            number: number,
            kind: kind,
            title: title,
            source: source,
            status: status,
            blockedReason: blockedReason,
            summarySource: summarySource,
            partialNote: partialNote,
            tags: [],
            savedAt: "2026-11-26T05:03:00Z"
        )
    }

    private func makeDetail(
        _ item: ItemSummary,
        bodyLength: Int?,
        body: String?,
        bodyFromImage: Bool = false,
        originalUrl: String? = nil,
        previewUrl: String? = nil
    ) -> ItemDetail {
        ItemDetail(
            item: item, url: nil, handoffSummary: nil, allTags: [], bundles: [], bodyLength: bodyLength, body: body,
            bodyFromImage: bodyFromImage, originalUrl: originalUrl, previewUrl: previewUrl
        )
    }
}
