import AccountData
import CommonData
import CommonTesting

/// `AccountRemoteDataSource` 대역.
@MainActor
public final class FakeAccountRemoteDataSource: AccountRemoteDataSource {
    public let mes = RemoteStub<Void, MeDTO>()

    public init() {}

    public func me() async throws(RemoteDataSourceError) -> MeDTO {
        try mes.reply(to: ())
    }
}
