import AccountDomain
import AuthDomain
import ConnectionDomain
import FeatureArchiveInterface
import FeatureLoggedInInterface
import FeatureLoggedOutInterface
import FeatureSettingsInterface
import FeatureTerminalInterface
import RIBs
import SearchDomain

/// 피처 Dependency를 모두 채운다. 플랫폼 구현 → RepositoryImpl → UseCaseImpl 순서로 만들어 UseCase만 화면에 넘긴다.
final class RootComponent: EmptyComponent, LoggedOutDependency, LoggedInDependency, TerminalDependency,
    ArchiveDependency, SettingsDependency {
    let signInUseCase: any SignInUseCase
    let signOutUseCase: any SignOutUseCase
    let signOutEverywhereUseCase: any SignOutEverywhereUseCase
    let fetchSessionUseCase: any FetchSessionUseCase
    let clearExpiredSessionUseCase: any ClearExpiredSessionUseCase
    let fetchItemCountUseCase: any FetchItemCountUseCase
    let takeConnectionNoticesUseCase: any TakeConnectionNoticesUseCase
    let terminalUseCases: TerminalUseCases
    let fetchArchivePageUseCase: any FetchArchivePageUseCase
    let fetchAutoGroupsUseCase: any FetchAutoGroupsUseCase
    let fetchArchiveBundlesUseCase: any FetchArchiveBundlesUseCase
    let fetchArchiveSavedSearchesUseCase: any FetchArchiveSavedSearchesUseCase
    let fetchSettingsAccountUseCase: any FetchSettingsAccountUseCase
    let fetchSettingsConnectionsUseCase: any FetchSettingsConnectionsUseCase

    init(platform: PlatformServices) {
        let session = platform.session
        let repositories = AppRepositories(platform: platform)
        signInUseCase = SignInUseCaseImpl(session: session)
        signOutUseCase = SignOutUseCaseImpl(session: session)
        signOutEverywhereUseCase = SignOutEverywhereUseCaseImpl(connections: repositories.connection, session: session)
        fetchSessionUseCase = FetchSessionUseCaseImpl(session: session)
        clearExpiredSessionUseCase = ClearExpiredSessionUseCaseImpl(session: session)
        fetchItemCountUseCase = FetchItemCountUseCaseImpl(repository: repositories.account)
        takeConnectionNoticesUseCase = TakeConnectionNoticesUseCaseImpl(repository: repositories.connection)
        terminalUseCases = TerminalUseCases(platform: platform, repositories: repositories)
        fetchArchivePageUseCase = FetchArchivePageUseCaseImpl(repository: repositories.archive)
        fetchAutoGroupsUseCase = FetchAutoGroupsUseCaseImpl(repository: repositories.archive)
        fetchArchiveBundlesUseCase = FetchArchiveBundlesUseCaseImpl(repository: repositories.archive)
        fetchArchiveSavedSearchesUseCase = FetchArchiveSavedSearchesUseCaseImpl(repository: repositories.archive)
        fetchSettingsAccountUseCase = FetchSettingsAccountUseCaseImpl(repository: repositories.settings)
        fetchSettingsConnectionsUseCase = FetchSettingsConnectionsUseCaseImpl(repository: repositories.settings)
        super.init()
    }
}
