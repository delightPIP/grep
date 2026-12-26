import CommonData
import ItemData
import NetworkInfrastructure

@MainActor
public struct ImportRemoteDataSourceImpl: ImportRemoteDataSource {
    private static let path = "/imports"

    private let api: RemoteAPI

    public init(api: RemoteAPI) {
        self.api = api
    }

    public func start(_ request: ImportStartDTO) async throws(RemoteDataSourceError) -> ImportStatusDTO {
        try await api.send(.post, Self.path, body: request).decoded()
    }

    public func status(id: String) async throws(RemoteDataSourceError) -> ImportStatusDTO {
        try await api.fetch("\(Self.path)/\(id.percentEncoded)")
    }
}
