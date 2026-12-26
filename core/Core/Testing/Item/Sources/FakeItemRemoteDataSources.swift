import CommonData
import CommonTesting
import ItemData

/// `ItemRemoteDataSource` 대역.
@MainActor
public final class FakeItemRemoteDataSource: ItemRemoteDataSource {
    public struct Revision: Equatable {
        public let number: Int
        public let body: ItemRevisionDTO
    }

    public let details = RemoteStub<Int, ItemDetailDTO>()
    public let revisions = RemoteStub<Revision, ItemSummaryDTO>()

    public init() {}

    public func detail(number: Int) async throws(RemoteDataSourceError) -> ItemDetailDTO {
        try details.reply(to: number)
    }

    public func revise(number: Int, _ revision: ItemRevisionDTO) async throws(RemoteDataSourceError) -> ItemSummaryDTO {
        try revisions.reply(to: Revision(number: number, body: revision))
    }
}

/// `TrashRemoteDataSource` 대역.
@MainActor
public final class FakeTrashRemoteDataSource: TrashRemoteDataSource {
    public struct Page: Equatable {
        public let limit: Int
        public let cursor: String?
    }

    public let trashes = RemoteStub<NumbersDTO, MovedItemsDTO>()
    public let restores = RemoteStub<NumbersDTO, MovedItemsDTO>()
    public let pages = RemoteStub<Page, TrashPageDTO>()
    public let empties = RemoteStub<Void, CountDTO>()

    public init() {}

    public func trash(_ numbers: NumbersDTO) async throws(RemoteDataSourceError) -> MovedItemsDTO {
        try trashes.reply(to: numbers)
    }

    public func restore(_ numbers: NumbersDTO) async throws(RemoteDataSourceError) -> MovedItemsDTO {
        try restores.reply(to: numbers)
    }

    public func list(limit: Int, cursor: String?) async throws(RemoteDataSourceError) -> TrashPageDTO {
        try pages.reply(to: Page(limit: limit, cursor: cursor))
    }

    public func empty() async throws(RemoteDataSourceError) -> CountDTO {
        try empties.reply(to: ())
    }
}

/// `ImportRemoteDataSource` 대역.
@MainActor
public final class FakeImportRemoteDataSource: ImportRemoteDataSource {
    public let starts = RemoteStub<ImportStartDTO, ImportStatusDTO>()
    public let statuses = RemoteStub<String, ImportStatusDTO>()

    public init() {}

    public func start(_ request: ImportStartDTO) async throws(RemoteDataSourceError) -> ImportStatusDTO {
        try starts.reply(to: request)
    }

    public func status(id: String) async throws(RemoteDataSourceError) -> ImportStatusDTO {
        try statuses.reply(to: id)
    }
}

/// `SampleRemoteDataSource` 대역.
@MainActor
public final class FakeSampleRemoteDataSource: SampleRemoteDataSource {
    public let saves = RemoteStub<Void, CreatedDTO<SampleRangeDTO>>()

    public init() {}

    public func save() async throws(RemoteDataSourceError) -> CreatedDTO<SampleRangeDTO> {
        try saves.reply(to: ())
    }
}

/// `SaveRemoteDataSource` 대역.
@MainActor
public final class FakeSaveRemoteDataSource: SaveRemoteDataSource {
    public struct Save: Equatable {
        public let request: SaveRequestDTO
        public let idempotencyKey: String
    }

    public let pins = RemoteStub<Void, any SaveRemoteDataSource>()
    public let saves = RemoteStub<Save, SaveResultDTO>()
    public let uploads = RemoteStub<UploadRequestDTO, UploadSlotDTO>()

    public init() {}

    public func pinnedToCurrentAccount() async throws(RemoteDataSourceError) -> any SaveRemoteDataSource {
        try pins.reply(to: ())
    }

    public func save(
        _ request: SaveRequestDTO, idempotencyKey: String
    ) async throws(RemoteDataSourceError) -> SaveResultDTO {
        try saves.reply(to: Save(request: request, idempotencyKey: idempotencyKey))
    }

    public func createUpload(_ request: UploadRequestDTO) async throws(RemoteDataSourceError) -> UploadSlotDTO {
        try uploads.reply(to: request)
    }
}
