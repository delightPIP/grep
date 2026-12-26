import AuthDomain
import BundleDomain
import ConnectionDomain
import HandoffDomain
import ItemDomain
import SearchDomain
import TerminalDomain

/// 터미널 화면이 쓰는 UseCase 전부. 조립(App)이 만들고, 명령 모듈은 자기 묶음만 받는다.
@MainActor
public struct TerminalUseCases {
    public let save: TerminalSaveUseCases
    public let browse: TerminalBrowseUseCases
    public let handoff: TerminalHandoffUseCases
    public let collections: TerminalCollectionUseCases
    public let connections: TerminalConnectionUseCases
    public let screen: TerminalScreenUseCases

    public init(
        save: TerminalSaveUseCases,
        browse: TerminalBrowseUseCases,
        handoff: TerminalHandoffUseCases,
        collections: TerminalCollectionUseCases,
        connections: TerminalConnectionUseCases,
        screen: TerminalScreenUseCases
    ) {
        self.save = save
        self.browse = browse
        self.handoff = handoff
        self.collections = collections
        self.connections = connections
        self.screen = screen
    }
}

/// `담기`·붙여 넣기·끌어다 놓기·`가져오기`·샘플(ARC-005, COM-004, ARC-010).
@MainActor
public struct TerminalSaveUseCases {
    public let saveItem: any SaveItemUseCase
    /// 한 건 저장마다 붙일 멱등성 키.
    public let issueSaveKey: any IssueSaveKeyUseCase
    public let saveDroppedFiles: any SaveDroppedFilesUseCase
    public let releaseDroppedFiles: any ReleaseDroppedFilesUseCase
    public let startImport: any StartImportUseCase
    public let fetchImportStatus: any FetchImportStatusUseCase
    public let saveSamples: any SaveSamplesUseCase
    /// 저장한 샘플을 목록으로 보인다.
    public let fetchRecentItems: any FetchRecentItemsUseCase
    public let waitForPoll: any WaitForPollUseCase

    public init(
        saveItem: any SaveItemUseCase,
        issueSaveKey: any IssueSaveKeyUseCase,
        saveDroppedFiles: any SaveDroppedFilesUseCase,
        releaseDroppedFiles: any ReleaseDroppedFilesUseCase,
        startImport: any StartImportUseCase,
        fetchImportStatus: any FetchImportStatusUseCase,
        saveSamples: any SaveSamplesUseCase,
        fetchRecentItems: any FetchRecentItemsUseCase,
        waitForPoll: any WaitForPollUseCase
    ) {
        self.saveItem = saveItem
        self.issueSaveKey = issueSaveKey
        self.saveDroppedFiles = saveDroppedFiles
        self.releaseDroppedFiles = releaseDroppedFiles
        self.startImport = startImport
        self.fetchImportStatus = fetchImportStatus
        self.saveSamples = saveSamples
        self.fetchRecentItems = fetchRecentItems
        self.waitForPoll = waitForPoll
    }
}

/// `최근`·`찾기`·`열기`·`찾아두기`(commands 3·6절, ARC-011, ARC-012).
@MainActor
public struct TerminalBrowseUseCases {
    public let fetchRecentItems: any FetchRecentItemsUseCase
    public let searchItems: any SearchItemsUseCase
    public let fetchItemDetail: any FetchItemDetailUseCase
    public let fetchSavedSearches: any FetchSavedSearchesUseCase
    public let saveSearch: any SaveSearchUseCase
    public let deleteSavedSearch: any DeleteSavedSearchUseCase
    /// `최근`·`찾기`·`찾아두기`에 친 시점 낱말을 읽는다.
    public let parsePeriod: any ParsePeriodUseCase

    public init(
        fetchRecentItems: any FetchRecentItemsUseCase,
        searchItems: any SearchItemsUseCase,
        fetchItemDetail: any FetchItemDetailUseCase,
        fetchSavedSearches: any FetchSavedSearchesUseCase,
        saveSearch: any SaveSearchUseCase,
        deleteSavedSearch: any DeleteSavedSearchUseCase,
        parsePeriod: any ParsePeriodUseCase
    ) {
        self.fetchRecentItems = fetchRecentItems
        self.searchItems = searchItems
        self.fetchItemDetail = fetchItemDetail
        self.fetchSavedSearches = fetchSavedSearches
        self.saveSearch = saveSearch
        self.deleteSavedSearch = deleteSavedSearch
        self.parsePeriod = parsePeriod
    }
}

/// `고르기`·`넘기기`·`찾기 … | 넘기기`(COM-008).
@MainActor
public struct TerminalHandoffUseCases {
    public let fetchItemStatuses: any FetchItemStatusesUseCase
    public let searchItems: any SearchItemsUseCase
    public let composeHandoff: any ComposeHandoffUseCase
    public let composeBundleHandoff: any ComposeBundleHandoffUseCase
    public let copyHandoffText: any CopyHandoffTextUseCase
    public let reportHandoffCopied: any ReportHandoffCopiedUseCase
    /// 이어 쓰기 앞의 `찾기`에 친 시점 낱말을 읽는다.
    public let parsePeriod: any ParsePeriodUseCase

    public init(
        fetchItemStatuses: any FetchItemStatusesUseCase,
        searchItems: any SearchItemsUseCase,
        composeHandoff: any ComposeHandoffUseCase,
        composeBundleHandoff: any ComposeBundleHandoffUseCase,
        copyHandoffText: any CopyHandoffTextUseCase,
        reportHandoffCopied: any ReportHandoffCopiedUseCase,
        parsePeriod: any ParsePeriodUseCase
    ) {
        self.fetchItemStatuses = fetchItemStatuses
        self.searchItems = searchItems
        self.composeHandoff = composeHandoff
        self.composeBundleHandoff = composeBundleHandoff
        self.copyHandoffText = copyHandoffText
        self.reportHandoffCopied = reportHandoffCopied
        self.parsePeriod = parsePeriod
    }
}

/// `묶음`·`버리기`·`되살리기`·`휴지통`·`고치기`(ARC-003, ARC-008, ARC-004).
@MainActor
public struct TerminalCollectionUseCases {
    public let trashItems: any TrashItemsUseCase
    public let restoreItems: any RestoreItemsUseCase
    public let fetchTrash: any FetchTrashUseCase
    public let emptyTrash: any EmptyTrashUseCase
    public let fetchBundles: any FetchBundlesUseCase
    public let fetchBundlePage: any FetchBundlePageUseCase
    public let deleteBundle: any DeleteBundleUseCase
    public let addItemsToBundle: any AddItemsToBundleUseCase
    public let removeItemsFromBundle: any RemoveItemsFromBundleUseCase
    /// 고칠 자료의 지금 값을 확인한다.
    public let fetchItemStatuses: any FetchItemStatusesUseCase
    public let reviseItem: any ReviseItemUseCase

    public init(
        trashItems: any TrashItemsUseCase,
        restoreItems: any RestoreItemsUseCase,
        fetchTrash: any FetchTrashUseCase,
        emptyTrash: any EmptyTrashUseCase,
        fetchBundles: any FetchBundlesUseCase,
        fetchBundlePage: any FetchBundlePageUseCase,
        deleteBundle: any DeleteBundleUseCase,
        addItemsToBundle: any AddItemsToBundleUseCase,
        removeItemsFromBundle: any RemoveItemsFromBundleUseCase,
        fetchItemStatuses: any FetchItemStatusesUseCase,
        reviseItem: any ReviseItemUseCase
    ) {
        self.trashItems = trashItems
        self.restoreItems = restoreItems
        self.fetchTrash = fetchTrash
        self.emptyTrash = emptyTrash
        self.fetchBundles = fetchBundles
        self.fetchBundlePage = fetchBundlePage
        self.deleteBundle = deleteBundle
        self.addItemsToBundle = addItemsToBundle
        self.removeItemsFromBundle = removeItemsFromBundle
        self.fetchItemStatuses = fetchItemStatuses
        self.reviseItem = reviseItem
    }
}

/// `연결`·`연결 끊기`(ACC-002).
@MainActor
public struct TerminalConnectionUseCases {
    public let fetchConnections: any FetchConnectionsUseCase
    public let endConnection: any EndConnectionUseCase

    public init(
        fetchConnections: any FetchConnectionsUseCase,
        endConnection: any EndConnectionUseCase
    ) {
        self.fetchConnections = fetchConnections
        self.endConnection = endConnection
    }
}

/// 명령 없이 터미널이 스스로 하는 일: 기록(COM-009), 처리 중 자료 폴링(ARC-005 규칙 10), 연결 끊김(COM-010), 공유 실패 알림(MOB-003 규칙 6).
@MainActor
public struct TerminalScreenUseCases {
    /// 기록을 남길 계정을 안다.
    public let fetchSession: any FetchSessionUseCase
    public let loadHistory: any LoadTerminalHistoryUseCase
    public let saveHistory: any SaveTerminalHistoryUseCase
    public let clearHistory: any ClearTerminalHistoryUseCase
    /// 열 때 한 번 가져가 알린다.
    public let takeShareFailures: any TakeShareFailuresUseCase
    public let fetchItemStatuses: any FetchItemStatusesUseCase
    public let waitForPoll: any WaitForPollUseCase
    public let observeReachability: any ObserveReachabilityUseCase
    public let checkReachability: any CheckReachabilityUseCase

    public init(
        fetchSession: any FetchSessionUseCase,
        loadHistory: any LoadTerminalHistoryUseCase,
        saveHistory: any SaveTerminalHistoryUseCase,
        clearHistory: any ClearTerminalHistoryUseCase,
        takeShareFailures: any TakeShareFailuresUseCase,
        fetchItemStatuses: any FetchItemStatusesUseCase,
        waitForPoll: any WaitForPollUseCase,
        observeReachability: any ObserveReachabilityUseCase,
        checkReachability: any CheckReachabilityUseCase
    ) {
        self.fetchSession = fetchSession
        self.loadHistory = loadHistory
        self.saveHistory = saveHistory
        self.clearHistory = clearHistory
        self.takeShareFailures = takeShareFailures
        self.fetchItemStatuses = fetchItemStatuses
        self.waitForPoll = waitForPoll
        self.observeReachability = observeReachability
        self.checkReachability = checkReachability
    }
}
