import CommonData
import NetworkInfrastructure
import SearchData

@MainActor
public struct SavedSearchRemoteDataSourceImpl: SavedSearchRemoteDataSource {
    private static let path = "/saved-searches"

    private let api: RemoteAPI

    public init(api: RemoteAPI) {
        self.api = api
    }

    public func list() async throws(RemoteDataSourceError) -> SavedSearchListDTO {
        try await api.fetch(Self.path)
    }

    public func save(
        _ request: SavedSearchRequestDTO
    ) async throws(RemoteDataSourceError) -> CreatedDTO<SavedSearchDTO> {
        let response = try await api.send(.put, Self.path, body: request)
        return CreatedDTO(body: try response.decoded(), isNew: response.isCreated)
    }

    public func delete(query: String) async throws(RemoteDataSourceError) {
        _ = try await api.send(.delete, "\(Self.path)?query=\(query.percentEncoded)")
    }
}
