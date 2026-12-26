import CommonData
import CommonTesting
import ConnectionData

/// `ConnectionRemoteDataSource` 대역.
@MainActor
public final class FakeConnectionRemoteDataSource: ConnectionRemoteDataSource {
    public let pins = RemoteStub<Void, any ConnectionRemoteDataSource>()
    public let lists = RemoteStub<Void, ConnectionListDTO>()
    public let ends = RemoteStub<Int, ConnectionEndDTO>()
    public let endAlls = RemoteStub<Void, CountDTO>()
    public let noticeRequests = RemoteStub<SeenNoticesDTO, ConnectionNoticesDTO>()

    public init() {}

    public func pinnedToCurrentAccount() async throws(RemoteDataSourceError) -> any ConnectionRemoteDataSource {
        try pins.reply(to: ())
    }

    public func list() async throws(RemoteDataSourceError) -> ConnectionListDTO {
        try lists.reply(to: ())
    }

    public func end(number: Int) async throws(RemoteDataSourceError) -> ConnectionEndDTO {
        try ends.reply(to: number)
    }

    public func endAll() async throws(RemoteDataSourceError) -> CountDTO {
        try endAlls.reply(to: ())
    }

    public func notices(_ seen: SeenNoticesDTO) async throws(RemoteDataSourceError) -> ConnectionNoticesDTO {
        try noticeRequests.reply(to: seen)
    }
}
