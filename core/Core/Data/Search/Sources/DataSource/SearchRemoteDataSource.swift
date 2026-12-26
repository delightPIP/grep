import CommonData
import SearchDomain

/// 자료 목록 요청(api/openapi.yaml `listRecentItems`·`searchItems`·`getItemStatuses`).
@MainActor
public protocol SearchRemoteDataSource {
    /// 최근 저장 순 한 쪽. [cursor]는 앞 응답의 `nextCursor`다.
    func recent(limit: Int, cursor: String?, period: Period?) async throws(RemoteDataSourceError) -> ItemPageDTO
    func search(
        _ query: SearchQuery, limit: Int, cursor: String?, period: Period?
    ) async throws(RemoteDataSourceError) -> SearchPageDTO
    func statuses(of numbers: [Int]) async throws(RemoteDataSourceError) -> ItemLookupDTO
}

/// 찾아두기 요청(api/openapi.yaml `listSavedSearches`·`saveSearch`·`deleteSavedSearch`).
@MainActor
public protocol SavedSearchRemoteDataSource {
    func list() async throws(RemoteDataSourceError) -> SavedSearchListDTO
    func save(_ request: SavedSearchRequestDTO) async throws(RemoteDataSourceError) -> CreatedDTO<SavedSearchDTO>
    func delete(query: String) async throws(RemoteDataSourceError)
}
