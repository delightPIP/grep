import AuthInfrastructure
import AuthTesting
import BundleDomain
import BundleTesting
import ClipboardInfrastructure
import ClipboardTesting
import ConnectionDomain
import ConnectionTesting
import FeatureTerminalInterface
import FileInfrastructure
import FileTesting
import HandoffDomain
import HandoffTesting
import ItemDomain
import ItemTesting
import SearchDomain
import SearchTesting
import TerminalCommandKit
import TimeInfrastructure
import TimeTesting

/// 명령 모듈을 터미널 RIB 없이 붙여 보는 `TerminalContext`. 받은 호출을 모은다.
@MainActor
public final class FakeTerminalContext: TerminalContext {
    public private(set) var viewState: TerminalViewState
    public private(set) var inputSequence = 0
    public let auth = FakeAuthService(token: fakeAccessToken(subject: "user-a"))
    public let connections = FakeConnectionRepository()
    public let trash = FakeTrashRepository()
    public let handoffs = FakeHandoffRepository()
    public let saves = FakeSaveRepository()
    public let samples = FakeSampleRepository()
    public let imports = FakeImportRepository()
    public let items = FakeItemRepository()
    public let savedSearches = FakeSavedSearchRepository()
    public let search = FakeSearchRepository()
    public let bundles = FakeBundleRepository()
    public let fakeClipboard = FakeClipboard()
    public let fakeFiles = FakeFilePort()
    public let fakeSleeper = FakeSleeper()

    public private(set) var expiredCount = 0
    public private(set) var itemsChangedCount = 0
    public private(set) var connectionsChangedCount = 0
    public private(set) var signOutEverywhereCount = 0
    /// `showList`로 찍은 목록(줄, 다음 쪽 커서, 출처).
    public private(set) var shownLists: [(line: TerminalViewState.Line, nextCursor: String?, source: TerminalListSource)] = []

    public var authService: any AuthService { auth }
    public var connectionRepository: any ConnectionRepository { connections }
    public var trashRepository: any TrashRepository { trash }
    public var handoffRepository: any HandoffRepository { handoffs }
    public var saveRepository: any SaveRepository { saves }
    public var sampleRepository: any SampleRepository { samples }
    public var importRepository: any ImportRepository { imports }
    public var itemRepository: any ItemRepository { items }
    public var savedSearchRepository: any SavedSearchRepository { savedSearches }
    public var searchRepository: any SearchRepository { search }
    public var bundleRepository: any BundleRepository { bundles }
    public var clipboard: any ClipboardPort { fakeClipboard }
    public var files: any FilePort { fakeFiles }
    public var sleeper: any Sleeper { fakeSleeper }

    public init(viewState: TerminalViewState = TerminalViewState()) {
        self.viewState = viewState
    }

    public func update(_ next: TerminalViewState) { viewState = next }

    public func run(typed: String, _ request: @escaping @MainActor (_ accessToken: String) async -> Void) {
        update(viewState.appending(lines: [.prompt(text: typed)]).with(input: ""))
        Task { @MainActor in
            guard let token = try? await self.auth.accessToken() else {
                self.expire(restoring: typed)
                return
            }
            await request(token)
        }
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

    public func showNoResults(
        for query: SearchQuery, period: Period?, related: [ItemSummary], typed: String, accessToken: String
    ) async {
        showList(.noResults(query: query, recent: [], period: period, related: related), nextCursor: nil,
                 source: .search(query, period: period), typed: typed)
    }

    public func searchThenHandOff(
        _ query: SearchQuery, period: Period?, typed: String, sequence: Int, accessToken: String
    ) async {}

    public func beginUserInput() { inputSequence += 1 }

    public func requestSignOutEverywhere() { signOutEverywhereCount += 1 }

    /// 다음 입력이 들어온 것처럼 입력 차례를 늘린다.
    public func advanceInput() { inputSequence += 1 }
}
