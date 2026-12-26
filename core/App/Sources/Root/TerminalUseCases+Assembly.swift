import AuthDomain
import BundleDomain
import ConnectionDomain
import FeatureTerminalInterface
import HandoffDomain
import HandoffInfrastructure
import ItemDomain
import ItemInfrastructure
import SearchDomain
import SearchInfrastructure
import TerminalDomain
import TerminalInfrastructure

/// 터미널이 쓰는 UseCase 조립. 여러 명령이 함께 쓰는 UseCase도 상태가 없어 묶음마다 새로 만든다.
extension TerminalUseCases {
    init(platform: PlatformServices, repositories: AppRepositories) {
        self.init(
            save: .init(platform: platform, repositories: repositories),
            browse: .init(platform: platform, repositories: repositories),
            handoff: .init(platform: platform, repositories: repositories),
            collections: .init(repositories: repositories),
            connections: .init(
                fetchConnections: FetchConnectionsUseCaseImpl(repository: repositories.connection),
                endConnection: EndConnectionUseCaseImpl(repository: repositories.connection)
            ),
            screen: .init(platform: platform, repositories: repositories)
        )
    }
}

private extension TerminalSaveUseCases {
    init(platform: PlatformServices, repositories: AppRepositories) {
        let files = DroppedFileStoreImpl(files: platform.files)
        self.init(
            saveItem: SaveItemUseCaseImpl(repository: repositories.save),
            issueSaveKey: IssueSaveKeyUseCaseImpl(keys: SaveKeySourceImpl()),
            saveDroppedFiles: SaveDroppedFilesUseCaseImpl(repository: repositories.save, files: files),
            releaseDroppedFiles: ReleaseDroppedFilesUseCaseImpl(files: files),
            startImport: StartImportUseCaseImpl(repository: repositories.importing, files: files),
            fetchImportStatus: FetchImportStatusUseCaseImpl(repository: repositories.importing),
            saveSamples: SaveSamplesUseCaseImpl(repository: repositories.sample),
            fetchRecentItems: FetchRecentItemsUseCaseImpl(repository: repositories.search),
            waitForPoll: WaitForPollUseCaseImpl(timer: PollTimerImpl(sleeper: platform.sleeper))
        )
    }
}

private extension TerminalBrowseUseCases {
    init(platform: PlatformServices, repositories: AppRepositories) {
        self.init(
            fetchRecentItems: FetchRecentItemsUseCaseImpl(repository: repositories.search),
            searchItems: SearchItemsUseCaseImpl(repository: repositories.search),
            fetchItemDetail: FetchItemDetailUseCaseImpl(repository: repositories.item),
            fetchSavedSearches: FetchSavedSearchesUseCaseImpl(repository: repositories.savedSearch),
            saveSearch: SaveSearchUseCaseImpl(repository: repositories.savedSearch),
            deleteSavedSearch: DeleteSavedSearchUseCaseImpl(repository: repositories.savedSearch),
            parsePeriod: ParsePeriodUseCaseImpl(calendar: DeviceCalendarImpl(deviceTime: platform.deviceTime))
        )
    }
}

private extension TerminalHandoffUseCases {
    init(platform: PlatformServices, repositories: AppRepositories) {
        self.init(
            fetchItemStatuses: FetchItemStatusesUseCaseImpl(repository: repositories.search),
            searchItems: SearchItemsUseCaseImpl(repository: repositories.search),
            composeHandoff: ComposeHandoffUseCaseImpl(repository: repositories.handoff),
            composeBundleHandoff: ComposeBundleHandoffUseCaseImpl(repository: repositories.handoff),
            copyHandoffText: CopyHandoffTextUseCaseImpl(clipboard: HandoffClipboardImpl(clipboard: platform.clipboard)),
            reportHandoffCopied: ReportHandoffCopiedUseCaseImpl(repository: repositories.handoff),
            parsePeriod: ParsePeriodUseCaseImpl(calendar: DeviceCalendarImpl(deviceTime: platform.deviceTime))
        )
    }
}

private extension TerminalCollectionUseCases {
    init(repositories: AppRepositories) {
        self.init(
            trashItems: TrashItemsUseCaseImpl(repository: repositories.trash),
            restoreItems: RestoreItemsUseCaseImpl(repository: repositories.trash),
            fetchTrash: FetchTrashUseCaseImpl(repository: repositories.trash),
            emptyTrash: EmptyTrashUseCaseImpl(repository: repositories.trash),
            fetchBundles: FetchBundlesUseCaseImpl(repository: repositories.bundle),
            fetchBundlePage: FetchBundlePageUseCaseImpl(repository: repositories.bundle),
            deleteBundle: DeleteBundleUseCaseImpl(repository: repositories.bundle),
            addItemsToBundle: AddItemsToBundleUseCaseImpl(repository: repositories.bundle),
            removeItemsFromBundle: RemoveItemsFromBundleUseCaseImpl(repository: repositories.bundle),
            fetchItemStatuses: FetchItemStatusesUseCaseImpl(repository: repositories.search),
            reviseItem: ReviseItemUseCaseImpl(repository: repositories.item)
        )
    }
}

private extension TerminalScreenUseCases {
    init(platform: PlatformServices, repositories: AppRepositories) {
        let history = TerminalHistoryStorageImpl(store: platform.historyStore)
        let reachability = ServerReachabilityImpl(source: platform.observedTransport)
        self.init(
            fetchSession: FetchSessionUseCaseImpl(session: platform.session),
            loadHistory: LoadTerminalHistoryUseCaseImpl(storage: history),
            saveHistory: SaveTerminalHistoryUseCaseImpl(storage: history),
            clearHistory: ClearTerminalHistoryUseCaseImpl(storage: history),
            takeShareFailures: TakeShareFailuresUseCaseImpl(
                source: ShareFailureSourceImpl(inbox: platform.shareFailures)
            ),
            fetchItemStatuses: FetchItemStatusesUseCaseImpl(repository: repositories.search),
            waitForPoll: WaitForPollUseCaseImpl(timer: PollTimerImpl(sleeper: platform.sleeper)),
            observeReachability: ObserveReachabilityUseCaseImpl(reachability: reachability),
            checkReachability: CheckReachabilityUseCaseImpl(reachability: reachability)
        )
    }
}
