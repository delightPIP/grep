import FeatureTerminalAdapter
import FeatureTerminalInterface
import FeatureTerminalUI
import ItemDomain
import Testing

/// 보관함에서 연 자세히 보기는 `열기`가 실패로 끝나면 기다리는 표시 대신 그 실패 줄을 보인다(U12-A-02).
/// 문구는 터미널의 실패 줄과 같고, 웹 `openFailure`·Android `openFailureLines`와 같은 동작이다.
struct TerminalOpenFailureTests {
    private static func content(_ lines: [TerminalViewState.Line], number: Int) -> TerminalItemDetailContent {
        TerminalStateMapper.map(TerminalViewState(lines: lines)).itemDetailContent(number: number)
    }

    private static func detail(_ number: Int) -> ItemDetail {
        ItemDetail(
            item: ItemSummary(
                number: number, kind: .link, title: "자료 \(number)", source: "a.com", status: .ready,
                tags: [], savedAt: "2026-11-27T01:00:00Z"
            ),
            url: nil, handoffSummary: nil, allTags: [], bundles: [], bodyLength: nil, body: nil,
            bodyFromImage: false, originalUrl: nil, previewUrl: nil
        )
    }

    private static func notFound(_ number: Int) -> TerminalItemDetailContent {
        .failed([.status(tone: .error, boldPrefix: nil, body: "없는 번호: \(number)")])
    }

    @Test func 열기가없는번호로끝났을때_그번호를보면_없는번호줄을보이는지() {
        // given
        let lines: [TerminalViewState.Line] = [.prompt(text: "열기 999"), .notFound(numbers: [999])]

        // when
        let content = Self.content(lines, number: 999)

        // then
        #expect(content == Self.notFound(999))
    }

    @Test func 열기가연결끊김으로끝났을때_그번호를보면_실패줄과다시줄을보이는지() {
        // given
        let lines: [TerminalViewState.Line] = [
            .prompt(text: "열기 7"), .commandFailed(command: .peek, reason: .disconnected, retry: "열기 7"),
        ]

        // when
        let content = Self.content(lines, number: 7)

        // then
        #expect(content == .failed([
            .status(tone: .error, boldPrefix: nil, body: "열기 안 됨: 연결 끊김"),
            .commandHint(prefix: "→ 다시: ", command: "열기 7", suffix: ""),
        ]))
    }

    @Test func 열기에아직답이없을때_그번호를보면_기다리는중인지() {
        // given
        let lines: [TerminalViewState.Line] = [.prompt(text: "열기 7")]

        // when
        let content = Self.content(lines, number: 7)

        // then
        #expect(content == .loading)
    }

    @Test func 실패한뒤같은번호를다시열었을때_답이오기전에보면_기다리는중인지() {
        // given
        let lines: [TerminalViewState.Line] = [
            .prompt(text: "열기 7"), .commandFailed(command: .peek, reason: .timedOut, retry: "열기 7"),
            .prompt(text: "열기 7"),
        ]

        // when
        let content = Self.content(lines, number: 7)

        // then
        #expect(content == .loading)
    }

    @Test func 두자료를이어열어답이뒤섞였을때_번호마다보면_제번호의결과만보이는지() {
        // given: 명령은 동시에 돌아 앞 명령의 답이 뒤 명령의 블록에 붙을 수 있다
        let lines: [TerminalViewState.Line] = [
            .prompt(text: "열기 7"), .prompt(text: "열기 8"),
            .notFound(numbers: [7]),
        ]

        // when
        let first = Self.content(lines, number: 7)
        let second = Self.content(lines, number: 8)

        // then
        #expect(first == Self.notFound(7))
        #expect(second == .loading)
    }

    @Test func 실패한뒤다시열어성공했을때_그번호를보면_자세히보기를보이는지() {
        // given
        let lines: [TerminalViewState.Line] = [
            .prompt(text: "열기 7"), .commandFailed(command: .peek, reason: .serverError, retry: "열기 7"),
            .prompt(text: "열기 7"), .itemDetail(detail: Self.detail(7)),
        ]

        // when
        let content = Self.content(lines, number: 7)

        // then
        guard case .detail(let shown) = content else {
            Issue.record("자세히 보기가 아님: \(content)")
            return
        }
        #expect(shown.number == 7)
    }

    @Test func 연적없는번호가고르기에서없는번호로나왔을때_그번호를보면_열기실패로보지않는지() {
        // given
        let lines: [TerminalViewState.Line] = [.prompt(text: "고르기 7"), .notFound(numbers: [7])]

        // when
        let content = Self.content(lines, number: 7)

        // then
        #expect(content == .loading)
    }
}
