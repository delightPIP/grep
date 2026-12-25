import AccountData
import AccountDomain
import BundleData
import BundleDomain
import ConnectionData
import ConnectionDomain
import HandoffData
import HandoffDomain
import ItemData
import ItemDomain
import SearchData
import SearchDomain

/// 앱 트리가 쓰는 Repository 구현 전부. 토큰은 여기서 로그인 세션에 연결한다(ADR-0029).
@MainActor
struct AppRepositories {
    let account: any AccountRepository
    let archive: any ArchiveRepository
    let bundle: any BundleRepository
    let connection: any ConnectionRepository
    let handoff: any HandoffRepository
    let importing: any ImportRepository
    let item: any ItemRepository
    let sample: any SampleRepository
    let save: any SaveRepository
    let savedSearch: any SavedSearchRepository
    let search: any SearchRepository
    let settings: any SettingsRepository
    let trash: any TrashRepository

    init(platform: PlatformServices) {
        let tokens = platform.session
        // 보관함·설정은 받지 못한 것을 자기 화면에 그린다. 터미널의 연결 끊김 표시에 넣지 않는다.
        let direct = platform.httpTransport
        archive = ArchiveRepositoryImpl(httpTransport: direct, tokenProvider: tokens, deviceTime: platform.deviceTime)
        settings = SettingsRepositoryImpl(httpTransport: direct, tokenProvider: tokens)

        let observed = platform.observedTransport
        account = AccountRepositoryImpl(httpTransport: observed, tokenProvider: tokens)
        bundle = BundleRepositoryImpl(httpTransport: observed, tokenProvider: tokens)
        connection = ConnectionRepositoryImpl(httpTransport: observed, tokenProvider: tokens)
        handoff = HandoffRepositoryImpl(httpTransport: observed, eventTransport: direct, tokenProvider: tokens)
        importing = ImportRepositoryImpl(httpTransport: observed, tokenProvider: tokens)
        item = ItemRepositoryImpl(httpTransport: observed, tokenProvider: tokens)
        sample = SampleRepositoryImpl(httpTransport: observed, tokenProvider: tokens)
        save = SaveRepositoryImpl(httpTransport: observed, tokenProvider: tokens)
        savedSearch = SavedSearchRepositoryImpl(httpTransport: observed, tokenProvider: tokens)
        search = SearchRepositoryImpl(httpTransport: observed, tokenProvider: tokens)
        trash = TrashRepositoryImpl(httpTransport: observed, tokenProvider: tokens)
    }
}
