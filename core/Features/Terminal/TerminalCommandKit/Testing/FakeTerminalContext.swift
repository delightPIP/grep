import FeatureTerminalInterface
import ItemDomain
import SearchDomain
import TerminalCommandKit

/// 명령 모듈을 터미널 RIB 없이 붙여 보는 `TerminalContext`. 받은 호출을 모은다.
@MainActor
public final class FakeTerminalContext: TerminalContext {
    public private(set) var viewState: TerminalViewState
    public private(set) var inputSequence = 0

    public private(set) var expiredCount = 0
    public private(set) var itemsChangedCount = 0
    public private(set) var connectionsChangedCount = 0
    public private(set) var signOutEverywhereCount = 0
    /// `showList`로 찍은 목록(줄, 다음 쪽 커서, 출처).
    public private(set) var shownLists: [(line: TerminalViewState.Line, nextCursor: String?, source: TerminalListSource)] = []

    public init(viewState: TerminalViewState = TerminalViewState()) {
        self.viewState = viewState
    }

    public func update(_ next: TerminalViewState) { viewState = next }

    public func run(typed: String, _ request: @escaping @MainActor () async -> Void) {
        update(viewState.appending(lines: [.prompt(text: typed)]).with(input: ""))
        launch(request)
    }

    public func launch(_ operation: @escaping @MainActor () async -> Void) {
        Task { @MainActor in await operation() }
    }

    public func restoreInput(_ text: String) {
        guard viewState.input.isEmpty else { return }
        update(viewState.with(input: text))
    }

    public func expire() { expiredCount += 1 }

    public func expire(restoring typed: String) {
        restoreInput(typed)
        expire()
    }

    public func notifyItemsChanged() { itemsChangedCount += 1 }
    public func notifyConnectionsChanged() { connectionsChangedCount += 1 }

    public func showList(_ line: TerminalViewState.Line, nextCursor: String?, source: TerminalListSource, typed: String) {
        shownLists.append((line, nextCursor, source))
        update(viewState.appending(lines: [line]))
    }

    public func showNoResults(for query: SearchQuery, period: Period?, related: [ItemSummary], typed: String) async {
        showList(.noResults(query: query, recent: [], period: period, related: related), nextCursor: nil,
                 source: .search(query, period: period), typed: typed)
    }

    public func searchThenHandOff(_ query: SearchQuery, period: Period?, typed: String, sequence: Int) async {}

    public func beginUserInput() { inputSequence += 1 }

    public func requestSignOutEverywhere() { signOutEverywhereCount += 1 }

    /// 다음 입력이 들어온 것처럼 입력 차례를 늘린다.
    public func advanceInput() { inputSequence += 1 }
}
