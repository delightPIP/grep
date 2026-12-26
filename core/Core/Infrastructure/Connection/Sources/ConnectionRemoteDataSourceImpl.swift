import CommonData
import ConnectionData
import NetworkInfrastructure

@MainActor
public struct ConnectionRemoteDataSourceImpl: ConnectionRemoteDataSource {
    private static let path = "/connections"

    private let api: RemoteAPI

    public init(api: RemoteAPI) {
        self.api = api
    }

    public func pinnedToCurrentAccount() async throws(RemoteDataSourceError) -> any ConnectionRemoteDataSource {
        ConnectionRemoteDataSourceImpl(api: try await api.pinnedToCurrentAccount())
    }

    public func list() async throws(RemoteDataSourceError) -> ConnectionListDTO {
        try await api.fetch(Self.path)
    }

    public func end(number: Int) async throws(RemoteDataSourceError) -> ConnectionEndDTO {
        try await api.send(.delete, "\(Self.path)/\(number)").decoded()
    }

    public func endAll() async throws(RemoteDataSourceError) -> CountDTO {
        try await api.send(.post, "\(Self.path)/revoke-all").decoded()
    }

    public func notices(_ seen: SeenNoticesDTO) async throws(RemoteDataSourceError) -> ConnectionNoticesDTO {
        try await api.send(.post, "\(Self.path)/notices", body: seen).decoded()
    }
}
