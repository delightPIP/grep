import CommonTesting
import FeatureTerminalInterface
import FeatureTerminalTesting
import HandoffDomain
import ItemDomain
import PresentationCommonTesting
import RIBs
import SearchDomain
import TerminalDomain
import TimeTesting

@testable import FeatureTerminal

/// 터미널을 UseCase 대역으로 붙여 두는 테스트 받침. 답하는 시점은 테스트가 정한다.
@MainActor
final class TerminalFixture: TerminalDependency {
    static let subject = "user-a"

    let stubs: TerminalUseCaseStubs
    let views = FakeTerminalViewFactory()
    let listener = FakeTerminalListener()
    private let parent = TestParentRouter()
    private var router: (any ViewableRouting)?
    private(set) var handle: (any TerminalHandle)?

    var terminalUseCases: TerminalUseCases { stubs.useCases }

    init(history: TerminalHistoryRecord? = nil, shareFailures: [ShareFailureNotice] = []) {
        stubs = TerminalUseCaseStubs(history: history)
        stubs.takeShareFailures.outcome = shareFailures
    }

    isolated deinit {
        if let router { parent.detach(router) }
    }

    var view: FakeTerminalView { views.views.last! }
    var state: TerminalViewState { view.state! }

    /// 터미널 화면을 붙인다. `itemCount`가 있으면 부모가 자료 수를 넘긴 것으로 본다.
    func attach(itemCount: Int? = 34) async {
        let build = attachWithoutRunning()
        await runCurrent()
        if let itemCount {
            build.handle.showItemCount(itemCount)
            await runCurrent()
        }
    }

    /// 붙이기만 하고 띄운 Task는 돌리지 않는다. 기록을 되살리기 전의 입력을 만든다.
    @discardableResult
    func attachWithoutRunning() -> TerminalBuild {
        let build = TerminalBuilder(dependency: self, viewFactory: views).build(listener: listener)
        parent.attach(build.router)
        router = build.router
        handle = build.handle
        return build
    }

    /// 화면을 뗀다. 다시 `attach`하면 새 터미널이 붙는다(다시 열기).
    func detach() async {
        if let router { parent.detach(router) }
        router = nil
        handle = nil
        await runCurrent()
    }

    func send(_ action: TerminalViewAction) async {
        view.onAction?(action)
        await runCurrent()
    }

    func submit(_ text: String) async {
        await send(.submitted(text: text))
    }

    /// 서버가 답했다. 실제 전송처럼 도달 신호가 결과보다 먼저 온다.
    func respond<Input, Output, Stub: UseCaseStub<Input, Output>>(
        _ stub: KeyPath<TerminalUseCaseStubs, Stub>, _ outcome: Output
    ) async {
        stubs.reachability.signal(true)
        stubs[keyPath: stub].respond(outcome)
        await runCurrent()
    }

    /// 서버에 닿지 못했다. 실제 전송처럼 끊김 신호가 결과보다 먼저 온다.
    func disconnect<Input, Output, Stub: UseCaseStub<Input, Output>>(
        _ stub: KeyPath<TerminalUseCaseStubs, Stub>, _ outcome: Output
    ) async {
        stubs.reachability.signal(false)
        stubs[keyPath: stub].respond(outcome)
        await runCurrent()
    }

    /// `고르기 <번호…>`를 치고 서버가 모두 있다고 답하게 한다.
    func pick(_ numbers: [Int]) async {
        await submit("고르기 " + numbers.map(String.init).joined(separator: " "))
        await respond(\.fetchItemStatuses, .found(items: numbers.map { Self.item($0) }, missing: []))
    }

    static func item(
        _ number: Int, status: ItemStatus = .ready, summary: String? = "요약", tags: [String] = []
    ) -> ItemSummary {
        ItemSummary(
            number: number, kind: .link, title: "자료 \(number)", source: "example.com", status: status,
            listSummary: summary, summarySource: summary == nil ? nil : .ai, tags: tags,
            savedAt: "2026-11-27T10:00:00+09:00"
        )
    }

    /// `item(_:)`과 같은 자료를 가리킨다(링크, `example.com`).
    static func ref(_ number: Int) -> ItemRef {
        ItemRef(number: number, title: "자료 \(number)", kind: .link, source: "example.com")
    }

    static func recent(_ items: [ItemSummary], total: Int? = nil, nextCursor: String? = nil) -> ItemPageOutcome {
        .page(items: items, total: total, nextCursor: nextCursor)
    }

    static func found(
        _ items: [ItemSummary], total: Int, nextCursor: String? = nil, isSavedSearch: Bool? = nil,
        related: [ItemSummary] = []
    ) -> SearchPageOutcome {
        .page(items: items, total: total, nextCursor: nextCursor, isSavedSearch: isSavedSearch, related: related)
    }

    /// 넘길 글. 글자 수는 서버가 센 값이라 일부러 글의 길이와 다르게 둔다.
    static func handoff(_ numbers: [Int], missingSummaryCount: Int = 0) -> HandoffResult {
        HandoffResult(
            items: numbers.map(ref), charCount: 442, missingSummaryCount: missingSummaryCount,
            text: "<그렙_자료 건수=\"\(numbers.count)\">\n제목: 자료\n</그렙_자료>"
        )
    }

    /// 서버 답에는 자료의 번호와 제목만 있다. 종류와 출처는 화면이 고른 자료에서 채운다(ARC-003 규칙 14).
    static func composed(_ result: HandoffResult) -> HandoffOutcome {
        .composed(HandoffResult(
            items: result.items.map { ItemRef(number: $0.number, title: $0.title) }, bundle: result.bundle,
            removedCount: result.removedCount, charCount: result.charCount,
            missingSummaryCount: result.missingSummaryCount, text: result.text
        ))
    }
}
