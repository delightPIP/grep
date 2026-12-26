import BundleDomain
import CommonData
import CommonDomain
import SearchDomain

/// `ArchiveRepository`를 채운다. 묶음은 묶음 영역의 Repository에서 받는다.
/// 날짜 묶음 경계는 기기 시간대로 나눈다(ARC-007 값).
@MainActor
public final class ArchiveRepositoryImpl: ArchiveRepository {
    private static let pageSize = 20

    private let remote: any ArchiveRemoteDataSource
    private let search: any SearchRemoteDataSource
    private let savedSearch: any SavedSearchRemoteDataSource
    private let bundleRepository: any BundleRepository
    private let calendar: any DeviceCalendar

    public init(
        remote: any ArchiveRemoteDataSource,
        search: any SearchRemoteDataSource,
        savedSearch: any SavedSearchRemoteDataSource,
        bundleRepository: any BundleRepository,
        calendar: any DeviceCalendar
    ) {
        self.remote = remote
        self.search = search
        self.savedSearch = savedSearch
        self.bundleRepository = bundleRepository
        self.calendar = calendar
    }

    public func page(filter: ArchiveFilter, period: String?, cursor: String?) async -> FetchOutcome<ArchivePage> {
        guard let request = ArchiveQuery.request(for: filter, period: period, calendar: calendar) else { return .failed }
        do {
            switch request {
            case .items(let conditions):
                let page = try await remote.items(conditions, limit: Self.pageSize, cursor: cursor)
                return .success(ArchivePage(
                    items: page.items.map { $0.toDomain() }, nextCursor: page.nextCursor, total: page.total
                ))
            case .bundle(let name):
                return await bundleRepository.page(name: name, limit: Self.pageSize, cursor: cursor).fetchOutcome {
                    ArchivePage(items: $0.items, nextCursor: $0.nextCursor, total: $0.total)
                }
            case .search(let query, let period):
                let page = try await search.search(query, limit: Self.pageSize, cursor: cursor, period: period)
                return .success(ArchivePage(
                    items: page.items.map { $0.toDomain() }, nextCursor: page.nextCursor, total: page.total
                ))
            }
        } catch {
            return error.fetchOutcome()
        }
    }

    public func autoGroups() async -> FetchOutcome<[AutoGroupEntry]> {
        do {
            return .success(try await remote.autoGroups(timeZoneID: calendar.timeZoneID).toDomain())
        } catch {
            return error.fetchOutcome()
        }
    }

    public func bundles() async -> FetchOutcome<[BundleEntry]> {
        await bundleRepository.list().fetchOutcome { $0 }
    }

    public func savedSearches() async -> FetchOutcome<[SavedSearchEntry]> {
        do {
            return .success(try await savedSearch.list().toDomain().filter { $0.count > 0 })
        } catch {
            return error.fetchOutcome()
        }
    }
}

private extension BundleOutcome {
    /// 보관함은 실패 이유를 나누어 보이지 않는다.
    func fetchOutcome<Other>(_ transform: (Value) -> Other) -> FetchOutcome<Other> {
        switch self {
        case .success(let value): .success(transform(value))
        case .sessionExpired: .sessionExpired
        case .rejected, .failed: .failed
        case .cancelled: .cancelled
        }
    }
}
