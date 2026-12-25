import AccountData
import AccountDomain
import AuthInfrastructure
import BundleData
import BundleDomain
import ClipboardInfrastructure
import ConnectionData
import ConnectionDomain
import FeatureArchiveInterface
import FeatureLoggedIn
import FeatureLoggedInInterface
import FeatureLoggedOut
import FeatureLoggedOutInterface
import FeatureSettingsInterface
import FeatureTerminal
import FeatureTerminalInterface
import FileInfrastructure
import HandoffData
import HandoffDomain
import HistoryInfrastructure
import ItemData
import ItemDomain
import ItemInfrastructure
import NetworkInfrastructure
import RIBs
import SearchData
import SearchDomain
import TimeInfrastructure

/// 피처 Dependency를 모두 채운다.
final class RootComponent: EmptyComponent, LoggedOutDependency, LoggedInDependency, TerminalDependency,
    ArchiveDependency, SettingsDependency {
    let authService: any AuthService
    let httpTransport: any HTTPTransport
    let clipboard: any ClipboardPort
    let files: any FilePort
    let historyStore: any HistoryStore
    let sleeper: any Sleeper
    let deviceTime: DeviceTime
    let shareFailures: any ShareFailureInbox
    let archiveRepository: any ArchiveRepository
    let settingsRepository: any SettingsRepository
    let accountRepository: any AccountRepository
    let connectionRepository: any ConnectionRepository
    let trashRepository: any TrashRepository
    let handoffRepository: any HandoffRepository
    let saveRepository: any SaveRepository
    let sampleRepository: any SampleRepository
    let importRepository: any ImportRepository
    let itemRepository: any ItemRepository
    let savedSearchRepository: any SavedSearchRepository
    let searchRepository: any SearchRepository
    let bundleRepository: any BundleRepository
    let reachability: any ReachabilitySource

    init(platform: PlatformServices) {
        authService = platform.authService
        httpTransport = platform.httpTransport
        clipboard = platform.clipboard
        files = platform.files
        historyStore = platform.historyStore
        sleeper = platform.sleeper
        deviceTime = platform.deviceTime
        shareFailures = platform.shareFailures
        archiveRepository = ArchiveRepositoryImpl(
            authService: platform.authService, httpTransport: platform.httpTransport, deviceTime: platform.deviceTime
        )
        settingsRepository = SettingsRepositoryImpl(authService: platform.authService, httpTransport: platform.httpTransport)
        let observed = platform.observedTransport
        accountRepository = AccountRepositoryImpl(httpTransport: observed)
        connectionRepository = ConnectionRepositoryImpl(httpTransport: observed)
        trashRepository = TrashRepositoryImpl(httpTransport: observed)
        handoffRepository = HandoffRepositoryImpl(httpTransport: observed, eventTransport: platform.httpTransport)
        saveRepository = SaveRepositoryImpl(httpTransport: observed)
        sampleRepository = SampleRepositoryImpl(httpTransport: observed)
        importRepository = ImportRepositoryImpl(httpTransport: observed)
        itemRepository = ItemRepositoryImpl(httpTransport: observed)
        savedSearchRepository = SavedSearchRepositoryImpl(httpTransport: observed)
        searchRepository = SearchRepositoryImpl(httpTransport: observed)
        bundleRepository = BundleRepositoryImpl(httpTransport: observed)
        reachability = observed
        super.init()
    }
}
