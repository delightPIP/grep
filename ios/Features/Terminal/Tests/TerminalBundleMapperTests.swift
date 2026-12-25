import BundleDomain
import FeatureTerminalAdapter
import FeatureTerminalInterface
import FeatureTerminalUI
import ItemDomain
import Testing

/// 묶음 줄과 묶음 지우기 확인 시트(#206, ARC-003, ARC-007 규칙 11, MOB-002 규칙 4). 문구는 웹 `lines/bundle.tsx`와 같다.
struct TerminalBundleMapperTests {
    private func lines(_ line: TerminalViewState.Line) -> [TerminalOutputBlockLine] {
        TerminalStateMapper.map(TerminalViewState(lines: [line])).blocks.first?.lines ?? []
    }

    @Test func 묶음이없을때_목록을매핑하면_0개와할일두줄을보이는지() {
        // given / when
        let result = lines(.bundleList(bundles: []))

        // then
        #expect(result == [
            .status(tone: .info, boldPrefix: nil, body: "묶음 0개"),
            .chipLine(prefix: "→ ", chips: [TerminalChip(label: "고르기 <번호>", command: "고르기 ")], suffix: "", tone: nil),
            .chipLine(prefix: "→ ", chips: [TerminalChip(label: "묶음 <이름>", command: "묶음 ")], suffix: "", tone: nil),
        ])
    }

    @Test func 묶음이있을때_목록을매핑하면_개수머리와이름칩과건수를보이는지() {
        // given / when
        let result = lines(.bundleList(bundles: [BundleEntry(name: "결제", count: 3), BundleEntry(name: "디자인", count: 12)]))

        // then
        #expect(result == [
            .plain(text: "2개 묶음", dim: false),
            .chipLine(prefix: "", chips: [TerminalChip(label: "결제", command: "묶음 결제")], suffix: "  3건", tone: nil),
            .chipLine(prefix: "", chips: [TerminalChip(label: "디자인", command: "묶음 디자인")], suffix: "  12건", tone: nil),
        ])
    }

    @Test func 넣었을때_이미있던자료가있으면_건수와이미있음과다음명령을보이는지() {
        // given / when
        let withAlready = lines(.bundleAdded(name: "결제", count: 5, alreadyCount: 2))
        let fresh = lines(.bundleAdded(name: "결제", count: 3, alreadyCount: 0))

        // then
        #expect(withAlready == [
            .status(tone: .ok, boldPrefix: nil, body: "묶음 결제: 5건 (이미 있음 2건)"),
            .chipLine(prefix: "→ 다음부터: ", chips: [TerminalChip(label: "넘기기 결제", command: "넘기기 결제")], suffix: "", tone: nil),
        ])
        #expect(fresh.first == .status(tone: .ok, boldPrefix: nil, body: "묶음 결제: 3건"))
    }

    @Test func 묶음안자료를볼때_다음쪽이남으면_머리에보인건수를쓰고고른자료를표시하는지() {
        // given
        let items = [makeItem(number: 31), makeItem(number: 12)]
        let state = TerminalViewState(
            lines: [.bundleView(name: "결제", total: 5, items: items, hasMore: true)],
            selection: [ItemRef(number: 12, title: "자료 12")]
        )

        // when
        let line = TerminalStateMapper.map(state).blocks.first?.lines.first

        // then
        guard case .list(let header, let rows, let hasMore) = line else {
            Issue.record("묶음 안 자료는 목록 줄이어야 한다: \(String(describing: line))")
            return
        }
        #expect(header == "묶음 결제  5건 중 2건")
        #expect(rows.map(\.number) == [31, 12])
        #expect(rows.map(\.isPicked) == [false, true])
        #expect(hasMore)
    }

    @Test func 없는묶음일때_매핑하면_오류와묶음목록칩을보이는지() {
        // given / when
        let result = lines(.bundleNotFound(name: "없음"))

        // then
        #expect(result == [
            .chipLine(prefix: "없는 묶음: 없음  → ", chips: [TerminalChip(label: "묶음", command: "묶음")], suffix: "", tone: .error),
        ])
    }

    @Test func 빼기와묶음에없는번호와지우기와이름오류일때_매핑하면_웹과같은문구인지() {
        // given / when / then
        #expect(lines(.bundleUnpicked(name: "결제", remaining: 4)) == [.status(tone: .ok, boldPrefix: nil, body: "뺌  묶음 결제: 4건 남음")])
        #expect(lines(.notInBundle(name: "결제", numbers: [7, 9])) == [.status(tone: .error, boldPrefix: nil, body: "묶음에 없음: 7, 9")])
        #expect(lines(.bundleDeleted(name: "결제")) == [.status(tone: .ok, boldPrefix: nil, body: "삭제됨  묶음 결제")])
        #expect(lines(.bundleNameInvalid(reason: .format)) == [
            .status(tone: .error, boldPrefix: nil, body: "묶음 이름: 띄어쓰기 없이 1~20자 (한글·영문·숫자·-·_)"),
        ])
        #expect(lines(.bundleNameInvalid(reason: .reserved)) == [
            .status(tone: .error, boldPrefix: nil, body: "묶음 이름: 숫자만 · #시작 · 빼기 · 지우기 불가"),
        ])
    }

    @Test func 폴더를만들려할때_매핑하면_묶음이폴더역할이라는안내와두칩을보이는지() {
        // given / when
        let result = lines(.folderHint)

        // then
        #expect(result == [
            .chipLine(
                prefix: "폴더 없음: 묶음이 폴더 역할  → ",
                chips: [TerminalChip(label: "고르기 <번호>", command: "고르기 "), TerminalChip(label: "묶음 <이름>", command: "묶음 ")],
                separator: " · ",
                suffix: "",
                tone: .info
            ),
        ])
    }

    @Test func 묶음지우기확인일때_매핑하면_확인줄과지우기시트를띄우는지() {
        // given
        let state = TerminalViewState(lines: [
            .prompt(text: "묶음 지우기 결제"),
            .bundleDeleteConfirm(name: "결제", itemCount: 3),
        ])

        // when
        let presentation = TerminalStateMapper.map(state)

        // then
        #expect(presentation.blocks.first?.lines.last
            == .status(tone: .warn, boldPrefix: "지우기?", body: " 묶음 결제 (자료 3건은 남음)"))
        #expect(presentation.pendingConfirm == TerminalConfirmPrompt(
            question: "지우기? 묶음 결제 (자료 3건은 남음)",
            answer: "지우기"
        ))
    }

    @Test func 묶음지우기에답했을때_매핑하면_시트를닫는지() {
        // given
        let state = TerminalViewState(lines: [
            .bundleDeleteConfirm(name: "결제", itemCount: 3),
            .prompt(text: "지우기"),
            .bundleDeleted(name: "결제"),
        ])

        // when
        let presentation = TerminalStateMapper.map(state)

        // then
        #expect(presentation.pendingConfirm == nil)
    }

    private func makeItem(number: Int) -> ItemSummary {
        ItemSummary(
            number: number,
            kind: .link,
            title: "자료 \(number)",
            source: "example.com",
            status: .ready,
            tags: [],
            savedAt: "2026-11-26T05:03:00Z"
        )
    }
}
