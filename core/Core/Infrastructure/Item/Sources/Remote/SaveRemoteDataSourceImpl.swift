import CommonData
import ItemData
import NetworkInfrastructure

@MainActor
public struct SaveRemoteDataSourceImpl: SaveRemoteDataSource {
    private let api: RemoteAPI

    public init(api: RemoteAPI) {
        self.api = api
    }

    public func pinnedToCurrentAccount() async throws(RemoteDataSourceError) -> any SaveRemoteDataSource {
        SaveRemoteDataSourceImpl(api: try await api.pinnedToCurrentAccount())
    }

    public func save(
        _ request: SaveRequestDTO, idempotencyKey: String
    ) async throws(RemoteDataSourceError) -> SaveResultDTO {
        // 셸마다 UUID 대소문자가 달라 소문자로 맞춘다.
        let headers = ["Idempotency-Key": idempotencyKey.lowercased()]
        return try await api.send(.post, "/items", body: request, headers: headers).decoded()
    }

    public func createUpload(_ request: UploadRequestDTO) async throws(RemoteDataSourceError) -> UploadSlotDTO {
        try await api.send(.post, "/uploads", body: request).decoded()
    }
}
