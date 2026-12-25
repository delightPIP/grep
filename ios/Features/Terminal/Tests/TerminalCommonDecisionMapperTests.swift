import FeatureTerminalAdapter
import FeatureTerminalInterface
import FeatureTerminalUI
import ItemDomain
import Testing

/// 전체 리뷰 #333 공통 결정의 iOS 터미널 반영(U14-B-03b·07, U4-B-04·11, U8-A-09). 문구는 웹·Android와 같다.
struct TerminalCommonDecisionMapperTests {
    private static func lines(_ line: TerminalViewState.Line) -> [TerminalOutputBlockLine] {
        TerminalStateMapper.map(TerminalViewState(lines: [line])).blocks.first?.lines ?? []
    }

    @Test func 도움말을쳤을때_매핑하면_예시와설명찾기칩줄을덧붙이는지() {
        // given / when: U14-B-03b
        let result = Self.lines(.guide)

        // then
        #expect(result.last == .chipLine(
            prefix: "→ 예: ",
            chips: [
                TerminalChip(label: "찾기 결제 | 넘기기", command: "찾기 결제 | 넘기기"),
                TerminalChip(label: "설명 찾기", command: "설명 찾기"),
            ],
            separator: " · 자세히: ",
            suffix: "",
            tone: nil
        ))
    }

    @Test func 본문못가져온자료가목록에있을때_매핑하면_꼬리표명령이고치기번호인지() throws {
        // given: U14-B-07, MOB-002 규칙 2
        let blocked = ItemSummary(number: 33, kind: .link, title: "스레드", source: "threads.net", status: .blocked, tags: [], savedAt: "2026-11-27T01:00:00Z")
        let ready = ItemSummary(number: 34, kind: .link, title: "기사", source: "a.com", status: .ready, tags: [], savedAt: "2026-11-27T01:00:00Z")

        // when
        let line = Self.lines(.recentList(items: [blocked, ready], hasMore: false)).first
        guard case .list(_, let rows, _) = line else {
            Issue.record("목록 줄이 아님")
            return
        }

        // then
        #expect(rows.map(\.summaryCommand) == ["고치기 33", nil])
    }

    @Test func 샘플을넣지못했을때_매핑하면_샘플칩줄인지() {
        // given / when: U4-B-04·U10-B-05
        let result = Self.lines(.samplesFailed)

        // then
        #expect(result == [.samplesFailed])
    }

    @Test func 연결에번호를여럿쳤을때_매핑하면_연결끊기예시를보이는지() {
        // given / when: U4-B-11
        let result = Self.lines(.oneNumberOnly(command: .plug))

        // then
        #expect(result == [.status(tone: .error, boldPrefix: nil, body: "번호 하나만  예: 연결 끊기 131")])
    }

    @Test func 크기가상한을살짝넘었을때_매핑하면_MB를올림해서보이는지() {
        // given: U8-A-09. 8MB + 1바이트가 `8MB`로 보이면 `8MB 넘음`과 모순된다.
        let bytes = 8 * 1_048_576 + 1

        // when
        let result = Self.lines(.importTooLarge(bytes: bytes, limitMegabytes: 8))

        // then
        guard case .chipLine(let prefix, _, _, _, _) = result.first else {
            Issue.record("칩 줄이 아님")
            return
        }
        #expect(prefix == "가져오기 안 됨: 8MB 넘음 (8.1MB)  → 나눠서 다시: ")
    }
}
