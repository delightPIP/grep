import BundleData
import CommonData
import CommonTesting

/// `BundleRemoteDataSource` 대역.
@MainActor
public final class FakeBundleRemoteDataSource: BundleRemoteDataSource {
    public struct Page: Equatable {
        public let name: String
        public let limit: Int
        public let cursor: String?
    }

    public struct Change: Equatable {
        public let name: String
        public let numbers: NumbersDTO
    }

    public let lists = RemoteStub<Void, BundleListDTO>()
    public let pages = RemoteStub<Page, BundlePageDTO>()
    public let deletes = RemoteStub<String, Void>()
    public let adds = RemoteStub<Change, BundleAddedDTO>()
    public let removes = RemoteStub<Change, CountDTO>()

    public init() {}

    public func list() async throws(RemoteDataSourceError) -> BundleListDTO {
        try lists.reply(to: ())
    }

    public func page(
        name: String, limit: Int, cursor: String?
    ) async throws(RemoteDataSourceError) -> BundlePageDTO {
        try pages.reply(to: Page(name: name, limit: limit, cursor: cursor))
    }

    public func delete(name: String) async throws(RemoteDataSourceError) {
        try deletes.reply(to: name)
    }

    public func add(name: String, _ numbers: NumbersDTO) async throws(RemoteDataSourceError) -> BundleAddedDTO {
        try adds.reply(to: Change(name: name, numbers: numbers))
    }

    public func remove(name: String, _ numbers: NumbersDTO) async throws(RemoteDataSourceError) -> CountDTO {
        try removes.reply(to: Change(name: name, numbers: numbers))
    }
}
