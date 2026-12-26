import CommonData
import CommonTesting
import SearchData
import SearchDomain

/// `SearchRemoteDataSource` 대역.
@MainActor
public final class FakeSearchRemoteDataSource: SearchRemoteDataSource {
    public let recents = RemoteStub<FetchRecentItemsCall, ItemPageDTO>()
    public let searches = RemoteStub<SearchItemsCall, SearchPageDTO>()
    public let lookups = RemoteStub<[Int], ItemLookupDTO>()

    public init() {}

    public func recent(
        limit: Int, cursor: String?, period: Period?
    ) async throws(RemoteDataSourceError) -> ItemPageDTO {
        try recents.reply(to: FetchRecentItemsCall(limit: limit, cursor: cursor, period: period))
    }

    public func search(
        _ query: SearchQuery, limit: Int, cursor: String?, period: Period?
    ) async throws(RemoteDataSourceError) -> SearchPageDTO {
        try searches.reply(to: SearchItemsCall(query: query, limit: limit, cursor: cursor, period: period))
    }

    public func statuses(of numbers: [Int]) async throws(RemoteDataSourceError) -> ItemLookupDTO {
        try lookups.reply(to: numbers)
    }
}

/// `SavedSearchRemoteDataSource` 대역.
@MainActor
public final class FakeSavedSearchRemoteDataSource: SavedSearchRemoteDataSource {
    public let lists = RemoteStub<Void, SavedSearchListDTO>()
    public let saves = RemoteStub<SavedSearchRequestDTO, CreatedDTO<SavedSearchDTO>>()
    public let deletes = RemoteStub<String, Void>()

    public init() {}

    public func list() async throws(RemoteDataSourceError) -> SavedSearchListDTO {
        try lists.reply(to: ())
    }

    public func save(
        _ request: SavedSearchRequestDTO
    ) async throws(RemoteDataSourceError) -> CreatedDTO<SavedSearchDTO> {
        try saves.reply(to: request)
    }

    public func delete(query: String) async throws(RemoteDataSourceError) {
        try deletes.reply(to: query)
    }
}

/// `ArchiveRemoteDataSource` 대역.
@MainActor
public final class FakeArchiveRemoteDataSource: ArchiveRemoteDataSource {
    public struct Items: Equatable {
        public let conditions: [ArchiveCondition]
        public let limit: Int
        public let cursor: String?
    }

    public let pages = RemoteStub<Items, ItemPageDTO>()
    /// 받은 시간대 이름마다 답한다.
    public let groups = RemoteStub<String, AutoGroupsDTO>()

    public init() {}

    public func items(
        _ conditions: [ArchiveCondition], limit: Int, cursor: String?
    ) async throws(RemoteDataSourceError) -> ItemPageDTO {
        try pages.reply(to: Items(conditions: conditions, limit: limit, cursor: cursor))
    }

    public func autoGroups(timeZoneID: String) async throws(RemoteDataSourceError) -> AutoGroupsDTO {
        try groups.reply(to: timeZoneID)
    }
}
