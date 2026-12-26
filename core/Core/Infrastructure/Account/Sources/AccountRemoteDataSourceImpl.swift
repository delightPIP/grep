import AccountData
import CommonData
import NetworkInfrastructure

@MainActor
public struct AccountRemoteDataSourceImpl: AccountRemoteDataSource {
    private let api: RemoteAPI

    public init(api: RemoteAPI) {
        self.api = api
    }

    public func me() async throws(RemoteDataSourceError) -> MeDTO {
        try await api.fetch("/me")
    }
}
