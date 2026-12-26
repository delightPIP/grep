import CommonData
import NetworkInfrastructure
import SearchData

@MainActor
public struct ArchiveRemoteDataSourceImpl: ArchiveRemoteDataSource {
    private let api: RemoteAPI

    public init(api: RemoteAPI) {
        self.api = api
    }

    public func items(
        _ conditions: [ArchiveCondition], limit: Int, cursor: String?
    ) async throws(RemoteDataSourceError) -> ItemPageDTO {
        let query = conditions.map(\.queryItem)
            + ["limit=\(limit)"]
            + (cursor.map { ["cursor=\($0.percentEncoded)"] } ?? [])
        return try await api.fetch("/items?" + query.joined(separator: "&"))
    }

    public func autoGroups(timeZoneID: String) async throws(RemoteDataSourceError) -> AutoGroupsDTO {
        try await api.fetch("/groups?tz=\(timeZoneID.percentEncoded)")
    }
}

private extension ArchiveCondition {
    /// 퍼센트 인코딩한 `이름=값`.
    var queryItem: String {
        switch self {
        case .kind(let value): "kind=\(value.percentEncoded)"
        case .source(let value): "source=\(value.percentEncoded)"
        case .tag(let value): "tag=\(value.percentEncoded)"
        case .from(let value): "from=\(value.percentEncoded)"
        case .to(let value): "to=\(value.percentEncoded)"
        }
    }
}
