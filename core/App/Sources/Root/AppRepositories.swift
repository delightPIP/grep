import AccountData
import AccountDomain
import AccountInfrastructure
import BundleData
import BundleDomain
import BundleInfrastructure
import ConnectionData
import ConnectionDomain
import ConnectionInfrastructure
import HandoffData
import HandoffDomain
import HandoffInfrastructure
import ItemData
import ItemDomain
import ItemInfrastructure
import NetworkInfrastructure
import SearchData
import SearchDomain
import SearchInfrastructure
import TimeInfrastructure

/// 앱 트리가 쓰는 Repository 구현 전부. 전송과 로그인 세션을 `RemoteAPI`로 묶어 DataSource 구현에 넣고,
/// 그것으로 Repository를 만든다(ADR-0036).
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
        let api = platform.api
        account = AccountRepositoryImpl(remote: AccountRemoteDataSourceImpl(api: api))
        bundle = BundleRepositoryImpl(remote: BundleRemoteDataSourceImpl(api: api))
        connection = ConnectionRepositoryImpl(remote: ConnectionRemoteDataSourceImpl(api: api))
        handoff = HandoffRepositoryImpl(remote: HandoffRemoteDataSourceImpl(api: api, eventAPI: platform.unobservedAPI))
        importing = ImportRepositoryImpl(remote: ImportRemoteDataSourceImpl(api: api))
        item = ItemRepositoryImpl(remote: ItemRemoteDataSourceImpl(api: api))
        sample = SampleRepositoryImpl(remote: SampleRemoteDataSourceImpl(api: api))
        save = SaveRepositoryImpl(remote: SaveRemoteDataSourceImpl(api: api), keys: SaveKeySourceImpl())
        savedSearch = SavedSearchRepositoryImpl(remote: SavedSearchRemoteDataSourceImpl(api: api))
        search = SearchRepositoryImpl(remote: SearchRemoteDataSourceImpl(api: api))
        trash = TrashRepositoryImpl(remote: TrashRemoteDataSourceImpl(api: api))
        archive = Self.makeArchive(api: platform.unobservedAPI, deviceTime: platform.deviceTime)
        settings = Self.makeSettings(api: platform.unobservedAPI)
    }

    // 보관함·설정은 받지 못한 것을 자기 화면에 그린다. 터미널의 연결 끊김 표시에 넣지 않으려고
    // 함께 쓰는 묶음·연결 Repository도 관찰하지 않는 전송으로 따로 만든다.

    private static func makeArchive(api: RemoteAPI, deviceTime: DeviceTime) -> any ArchiveRepository {
        ArchiveRepositoryImpl(
            remote: ArchiveRemoteDataSourceImpl(api: api),
            search: SearchRemoteDataSourceImpl(api: api),
            savedSearch: SavedSearchRemoteDataSourceImpl(api: api),
            bundleRepository: BundleRepositoryImpl(remote: BundleRemoteDataSourceImpl(api: api)),
            calendar: DeviceCalendarImpl(deviceTime: deviceTime)
        )
    }

    private static func makeSettings(api: RemoteAPI) -> any SettingsRepository {
        SettingsRepositoryImpl(
            remote: AccountRemoteDataSourceImpl(api: api),
            connectionRepository: ConnectionRepositoryImpl(remote: ConnectionRemoteDataSourceImpl(api: api))
        )
    }
}
