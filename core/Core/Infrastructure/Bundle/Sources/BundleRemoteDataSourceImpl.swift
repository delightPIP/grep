import BundleData
import CommonData
import NetworkInfrastructure

@MainActor
public struct BundleRemoteDataSourceImpl: BundleRemoteDataSource {
    private static let bundlesPath = "/bundles"

    private let api: RemoteAPI

    public init(api: RemoteAPI) {
        self.api = api
    }

    public func list() async throws(RemoteDataSourceError) -> BundleListDTO {
        try await api.fetch(Self.bundlesPath)
    }

    public func page(
        name: String, limit: Int, cursor: String?
    ) async throws(RemoteDataSourceError) -> BundlePageDTO {
        let query = "limit=\(limit)" + (cursor.map { "&cursor=\($0.percentEncoded)" } ?? "")
        return try await api.fetch("\(Self.path(of: name))?\(query)")
    }

    public func delete(name: String) async throws(RemoteDataSourceError) {
        _ = try await api.send(.delete, Self.path(of: name))
    }

    public func add(name: String, _ numbers: NumbersDTO) async throws(RemoteDataSourceError) -> BundleAddedDTO {
        try await api.send(.post, "\(Self.path(of: name))/items", body: numbers).decoded()
    }

    public func remove(name: String, _ numbers: NumbersDTO) async throws(RemoteDataSourceError) -> CountDTO {
        try await api.send(.post, "\(Self.path(of: name))/items/remove", body: numbers).decoded()
    }

    private static func path(of name: String) -> String {
        "\(bundlesPath)/\(name.percentEncoded)"
    }
}
