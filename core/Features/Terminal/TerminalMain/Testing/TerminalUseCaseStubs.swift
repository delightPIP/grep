import AuthTesting
import BundleTesting
import ConnectionDomain
import ConnectionTesting
import FeatureTerminalInterface
import HandoffTesting
import ItemDomain
import ItemTesting
import SearchDomain
import SearchTesting
import TerminalDomain
import TerminalTesting

/// 터미널이 쓰는 UseCase 대역 전부. 화면 테스트, 명령 모듈 테스트, Example이 쓴다.
/// 기록·기다리기·도달 신호·시점 읽기는 판단이 UseCase에 있어 실제 구현에 가짜 저장소·타이머·신호·달력을 꽂는다.
@MainActor
public final class TerminalUseCaseStubs {
    // 담기
    public let saveItem = SaveItemUseCaseStub()
    public let saveKeys = FakeSaveKeySource()
    public let saveDroppedFiles = SaveDroppedFilesUseCaseStub()
    public let releaseDroppedFiles = ReleaseDroppedFilesUseCaseSpy()
    public let startImport = StartImportUseCaseStub()
    public let fetchImportStatus = FetchImportStatusUseCaseStub()
    public let saveSamples = SaveSamplesUseCaseStub()
    // 최근·찾기·열기·찾아두기
    public let fetchRecentItems = FetchRecentItemsUseCaseStub()
    public let searchItems = SearchItemsUseCaseStub()
    public let fetchItemStatuses = FetchItemStatusesUseCaseStub()
    public let fetchItemDetail = FetchItemDetailUseCaseStub()
    public let fetchSavedSearches = FetchSavedSearchesUseCaseStub()
    public let saveSearch = SaveSearchUseCaseStub()
    public let deleteSavedSearch = DeleteSavedSearchUseCaseStub()
    /// 오늘은 2026-11-28(토), 한국 시간이다.
    public let parsePeriod = ParsePeriodUseCaseImpl(calendar: FakeDeviceCalendar())
    // 넘기기
    public let composeHandoff = ComposeHandoffUseCaseStub()
    public let composeBundleHandoff = ComposeBundleHandoffUseCaseStub()
    public let copyHandoffText = CopyHandoffTextUseCaseStub()
    public let reportHandoffCopied = ReportHandoffCopiedUseCaseStub()
    // 휴지통·묶음·고치기
    public let trashItems = TrashItemsUseCaseStub()
    public let restoreItems = RestoreItemsUseCaseStub()
    public let fetchTrash = FetchTrashUseCaseStub()
    public let emptyTrash = EmptyTrashUseCaseStub()
    public let fetchBundles = FetchBundlesUseCaseStub()
    public let fetchBundlePage = FetchBundlePageUseCaseStub()
    public let deleteBundle = DeleteBundleUseCaseStub()
    public let addItemsToBundle = AddItemsToBundleUseCaseStub()
    public let removeItemsFromBundle = RemoveItemsFromBundleUseCaseStub()
    public let reviseItem = ReviseItemUseCaseStub()
    // AI 도구 연결
    public let fetchConnections = FetchConnectionsUseCaseStub()
    public let endConnection = EndConnectionUseCaseStub()
    // 터미널이 스스로 하는 일
    public let fetchSession = FetchSessionUseCaseStub()
    public let takeShareFailures = TakeShareFailuresUseCaseStub()
    public let historyStorage: FakeTerminalHistoryStorage
    public let pollTimer = FakePollTimer()
    public let reachability = FakeServerReachability()

    public init(history: TerminalHistoryRecord? = nil) {
        historyStorage = FakeTerminalHistoryStorage(record: history)
    }

    public var useCases: TerminalUseCases {
        TerminalUseCases(
            save: TerminalSaveUseCases(
                saveItem: saveItem, issueSaveKey: IssueSaveKeyUseCaseImpl(keys: saveKeys),
                saveDroppedFiles: saveDroppedFiles, releaseDroppedFiles: releaseDroppedFiles, startImport: startImport,
                fetchImportStatus: fetchImportStatus, saveSamples: saveSamples, fetchRecentItems: fetchRecentItems,
                waitForPoll: waitForPoll
            ),
            browse: TerminalBrowseUseCases(
                fetchRecentItems: fetchRecentItems, searchItems: searchItems, fetchItemDetail: fetchItemDetail,
                fetchSavedSearches: fetchSavedSearches, saveSearch: saveSearch, deleteSavedSearch: deleteSavedSearch,
                parsePeriod: parsePeriod
            ),
            handoff: TerminalHandoffUseCases(
                fetchItemStatuses: fetchItemStatuses, searchItems: searchItems, composeHandoff: composeHandoff,
                composeBundleHandoff: composeBundleHandoff, copyHandoffText: copyHandoffText,
                reportHandoffCopied: reportHandoffCopied, parsePeriod: parsePeriod
            ),
            collections: TerminalCollectionUseCases(
                trashItems: trashItems, restoreItems: restoreItems, fetchTrash: fetchTrash, emptyTrash: emptyTrash,
                fetchBundles: fetchBundles, fetchBundlePage: fetchBundlePage, deleteBundle: deleteBundle,
                addItemsToBundle: addItemsToBundle, removeItemsFromBundle: removeItemsFromBundle,
                fetchItemStatuses: fetchItemStatuses, reviseItem: reviseItem
            ),
            connections: TerminalConnectionUseCases(fetchConnections: fetchConnections, endConnection: endConnection),
            screen: TerminalScreenUseCases(
                fetchSession: fetchSession,
                loadHistory: LoadTerminalHistoryUseCaseImpl(storage: historyStorage),
                saveHistory: SaveTerminalHistoryUseCaseImpl(storage: historyStorage),
                clearHistory: ClearTerminalHistoryUseCaseImpl(storage: historyStorage),
                takeShareFailures: takeShareFailures, fetchItemStatuses: fetchItemStatuses, waitForPoll: waitForPoll,
                observeReachability: ObserveReachabilityUseCaseImpl(reachability: reachability),
                checkReachability: CheckReachabilityUseCaseImpl(reachability: reachability)
            )
        )
    }

    /// 자료가 하나도 없는 계정처럼 모든 요청에 바로 답하게 한다. 저장하는 요청은 연결 끊김으로 실패한다. Example이 쓴다.
    public func answerAsEmptyAccount() {
        saveItem.outcome = .failed(.disconnected)
        saveDroppedFiles.each.outcome = .failed(.disconnected)
        startImport.outcome = .failed(.disconnected)
        fetchImportStatus.outcome = .notFound
        saveSamples.outcome = .failed(.disconnected)

        fetchRecentItems.outcome = .page(items: [], total: 0, nextCursor: nil)
        searchItems.outcome = .page(items: [], total: 0, nextCursor: nil, isSavedSearch: nil, related: [])
        fetchItemStatuses.answers = { .found(items: [], missing: $0) }
        fetchItemDetail.answers = { .notFound(numbers: [$0]) }
        fetchSavedSearches.outcome = .success([])
        saveSearch.outcome = .failed(.disconnected)
        deleteSavedSearch.outcome = .notFound

        composeHandoff.answers = { .notFound(numbers: $0) }
        composeBundleHandoff.outcome = .bundleNotFound

        trashItems.answers = { .notFound(numbers: $0) }
        restoreItems.answers = { .notFound(numbers: $0) }
        fetchTrash.outcome = .page(total: 0, items: [], nextCursor: nil)
        emptyTrash.outcome = .emptied(count: 0)
        fetchBundles.outcome = .success([])
        fetchBundlePage.outcome = .rejected(.bundleNotFound)
        deleteBundle.outcome = .rejected(.bundleNotFound)
        addItemsToBundle.answers = { .rejected(.notFound(numbers: $0.numbers)) }
        removeItemsFromBundle.outcome = .rejected(.bundleNotFound)
        reviseItem.outcome = .notFound

        fetchConnections.outcome = .success(ConnectionList(mcpUrl: "https://grep.example/mcp", connections: []))
        endConnection.outcome = .notFound
    }

    /// 서버에 묻는 UseCase가 불린 횟수. 요청이 더 나가지 않았는지 본다.
    public var requestCount: Int {
        let saves = saveItem.received.count + saveDroppedFiles.received.count + startImport.received.count
            + fetchImportStatus.received.count + saveSamples.received.count
        let lookups = fetchRecentItems.received.count + searchItems.received.count + fetchItemStatuses.received.count
            + fetchItemDetail.received.count + fetchSavedSearches.received.count + saveSearch.received.count
            + deleteSavedSearch.received.count
        let handoffs = composeHandoff.received.count + composeBundleHandoff.received.count
            + reportHandoffCopied.received.count
        let trashes = trashItems.received.count + restoreItems.received.count + fetchTrash.received.count
            + emptyTrash.received.count
        let bundles = fetchBundles.received.count + fetchBundlePage.received.count + deleteBundle.received.count
            + addItemsToBundle.received.count + removeItemsFromBundle.received.count + reviseItem.received.count
        let connections = fetchConnections.received.count + endConnection.received.count
        return saves + lookups + handoffs + trashes + bundles + connections + reachability.checkCount
    }

    private var waitForPoll: any WaitForPollUseCase { WaitForPollUseCaseImpl(timer: pollTimer) }
}
