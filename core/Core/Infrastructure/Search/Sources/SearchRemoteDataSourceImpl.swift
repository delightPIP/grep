import CommonData
import NetworkInfrastructure
import SearchData
import SearchDomain

@MainActor
public struct SearchRemoteDataSourceImpl: SearchRemoteDataSource {
    private let api: RemoteAPI

    public init(api: RemoteAPI) {
        self.api = api
    }

    public func recent(
        limit: Int, cursor: String?, period: Period?
    ) async throws(RemoteDataSourceError) -> ItemPageDTO {
        try await api.fetch("/items?" + Self.query(Self.page(limit: limit, cursor: cursor, period: period)))
    }

    /// `tag`는 조건마다 한 번씩 준다(ARC-002 규칙 5~7).
    public func search(
        _ query: SearchQuery, limit: Int, cursor: String?, period: Period?
    ) async throws(RemoteDataSourceError) -> SearchPageDTO {
        let conditions = (query.words.isEmpty ? [] : [("q", query.words)]) + query.tags.map { ("tag", $0) }
        let page = Self.page(limit: limit, cursor: cursor, period: period)
        return try await api.fetch("/items/search?" + Self.query(conditions + page))
    }

    public func statuses(of numbers: [Int]) async throws(RemoteDataSourceError) -> ItemLookupDTO {
        // 계약(openapi `getItemStatuses`)이 쉼표로 나눈 목록이라 쉼표는 인코딩하지 않는다.
        try await api.fetch("/items/status?numbers=\(numbers.map(String.init).joined(separator: ","))")
    }

    private static func page(limit: Int, cursor: String?, period: Period?) -> [(String, String)] {
        [("limit", String(limit))]
            + (cursor.map { [("cursor", $0)] } ?? [])
            + (period.map { [("from", $0.from), ("to", $0.to)] } ?? [])
    }

    private static func query(_ items: [(name: String, value: String)]) -> String {
        items.map { "\($0.name)=\($0.value.percentEncoded)" }.joined(separator: "&")
    }
}
