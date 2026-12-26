import CommonData
import ItemData
import NetworkInfrastructure

@MainActor
public struct TrashRemoteDataSourceImpl: TrashRemoteDataSource {
    private static let trashPath = "/items/trash"
    private static let restorePath = "/items/restore"

    private let api: RemoteAPI

    public init(api: RemoteAPI) {
        self.api = api
    }

    public func trash(_ numbers: NumbersDTO) async throws(RemoteDataSourceError) -> MovedItemsDTO {
        try await api.send(.post, Self.trashPath, body: numbers).decoded()
    }

    public func restore(_ numbers: NumbersDTO) async throws(RemoteDataSourceError) -> MovedItemsDTO {
        try await api.send(.post, Self.restorePath, body: numbers).decoded()
    }

    public func list(limit: Int, cursor: String?) async throws(RemoteDataSourceError) -> TrashPageDTO {
        let query = "limit=\(limit)" + (cursor.map { "&cursor=\($0.percentEncoded)" } ?? "")
        return try await api.fetch("\(Self.trashPath)?\(query)")
    }

    public func empty() async throws(RemoteDataSourceError) -> CountDTO {
        try await api.send(.delete, Self.trashPath).decoded()
    }
}
