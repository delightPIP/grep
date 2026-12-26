import FeatureTerminalTesting
import ItemDomain
import ItemTesting

/// Example 앱이 꽂는 UseCase 대역. 시나리오가 직접 입력하는 번호(131·118·64)만 자료가 있는 것처럼 답한다.
extension TerminalUseCaseStubs {
    static func example() -> TerminalUseCaseStubs {
        let stubs = TerminalUseCaseStubs()
        stubs.answerAsEmptyAccount()
        // 첫 화면의 샘플 저장(시안 15 Sample ①)
        stubs.saveSamples.outcome = .saved(firstNumber: 1, lastNumber: 8, created: true)
        stubs.fetchRecentItems.outcome = .page(items: sampleItems, total: sampleItems.count, nextCursor: nil)
        // 버리기·고르기·고치기 실제 입력
        stubs.fetchItemStatuses.answers = { numbers in
            let found = numbers.compactMap { number in items.first { $0.number == number } }
            return .found(items: found, missing: numbers.filter { number in !found.contains { $0.number == number } })
        }
        stubs.trashItems.answers = { .moved($0.map(ref)) }
        stubs.restoreItems.answers = { .moved($0.map(ref)) }
        stubs.reviseItem.answers = { call in
            guard let item = items.first(where: { $0.number == call.number }) else { return .notFound }
            return .revised(revised(item, by: call))
        }
        return stubs
    }

    private static let items = [
        item(131, "결제위젯 연동 가이드", source: "tosspayments", summary: "웹·모바일 결제위젯 SDK 설치와 승인 흐름 정리", tags: ["결제", "sdk", "가이드"]),
        item(118, "결제 실패 화면 모음.png", source: nil),
        item(64, "결제 UX 스레드 모음", source: nil),
    ]

    /// 마케터 캠페인 이야기 7건과 사용법 1건(제목은 시안용 예시).
    private static let sampleItems: [ItemSummary] = [
        ("그렙 사용법: 담기 → 찾기 → 넘기기", "그렙"),
        ("카페 텀블러 할인, 올겨울 캠페인 늘었다", "가상 기사"),
        ("파란컵 텀블러 캠페인 캡처.png", "이미지"),
        ("겨울 음료 트렌드 보고서.pdf", "PDF"),
        ("경쟁사 굿즈 이벤트 정리", "메모"),
        ("인스타 캠페인 반응 모음", "가상 기사"),
        ("텀블러 지참 할인 매장 목록", "가상 기사"),
        ("캠페인 카피 초안", "글"),
    ].enumerated().map { index, row in item(8 - index, row.0, source: row.1) }

    private static func item(
        _ number: Int, _ title: String, source: String?, summary: String? = nil,
        summarySource: SummarySource? = .ai, tags: [String] = []
    ) -> ItemSummary {
        ItemSummary(
            number: number, kind: .link, title: title, source: source, status: .ready, listSummary: summary,
            summarySource: summary == nil ? nil : summarySource, tags: tags, savedAt: "2026-11-26T05:03:00Z"
        )
    }

    private static func ref(_ number: Int) -> ItemRef {
        ItemRef(number: number, title: items.first { $0.number == number }?.title ?? "자료 \(number)")
    }

    /// 받은 값대로 고친 자료. 요약을 고치면 `summarySource`가 `user`가 된다(ARC-004 규칙 1).
    private static func revised(_ base: ItemSummary, by call: ReviseItemCall) -> ItemSummary {
        item(
            base.number, call.title ?? base.title, source: base.source, summary: call.summary ?? base.listSummary,
            summarySource: call.summary == nil ? base.summarySource : .user,
            tags: base.tags.filter { !(call.removeTags ?? []).contains($0) }
        )
    }
}
