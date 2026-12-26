import CommonData
import ItemData
import NetworkInfrastructure

@MainActor
public struct SampleRemoteDataSourceImpl: SampleRemoteDataSource {
    private let api: RemoteAPI

    public init(api: RemoteAPI) {
        self.api = api
    }

    public func save() async throws(RemoteDataSourceError) -> CreatedDTO<SampleRangeDTO> {
        let response = try await api.send(.post, "/samples")
        return CreatedDTO(body: try response.decoded(), isNew: response.isCreated)
    }
}
