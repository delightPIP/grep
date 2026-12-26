import CommonData
import ItemData
import NetworkInfrastructure

@MainActor
public struct ItemRemoteDataSourceImpl: ItemRemoteDataSource {
    private let api: RemoteAPI

    public init(api: RemoteAPI) {
        self.api = api
    }

    public func detail(number: Int) async throws(RemoteDataSourceError) -> ItemDetailDTO {
        try await api.fetch("/items/\(number)")
    }

    public func revise(number: Int, _ revision: ItemRevisionDTO) async throws(RemoteDataSourceError) -> ItemSummaryDTO {
        try await api.send(.patch, "/items/\(number)", body: revision).decoded()
    }
}
