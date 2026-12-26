import CommonData

/// 자료 한 건 보기·고치기 요청(api/openapi.yaml `getItemDetail`·`reviseItem`).
@MainActor
public protocol ItemRemoteDataSource {
    func detail(number: Int) async throws(RemoteDataSourceError) -> ItemDetailDTO
    func revise(number: Int, _ revision: ItemRevisionDTO) async throws(RemoteDataSourceError) -> ItemSummaryDTO
}

/// 휴지통 요청(api/openapi.yaml `trashItems`·`restoreItems`·`listTrash`·`emptyTrash`).
@MainActor
public protocol TrashRemoteDataSource {
    func trash(_ numbers: NumbersDTO) async throws(RemoteDataSourceError) -> MovedItemsDTO
    func restore(_ numbers: NumbersDTO) async throws(RemoteDataSourceError) -> MovedItemsDTO
    func list(limit: Int, cursor: String?) async throws(RemoteDataSourceError) -> TrashPageDTO
    func empty() async throws(RemoteDataSourceError) -> CountDTO
}

/// 북마크 가져오기 요청(api/openapi.yaml `startImport`·`getImport`).
@MainActor
public protocol ImportRemoteDataSource {
    func start(_ request: ImportStartDTO) async throws(RemoteDataSourceError) -> ImportStatusDTO
    func status(id: String) async throws(RemoteDataSourceError) -> ImportStatusDTO
}

/// 샘플 저장 요청(api/openapi.yaml `saveSamples`).
@MainActor
public protocol SampleRemoteDataSource {
    func save() async throws(RemoteDataSourceError) -> CreatedDTO<SampleRangeDTO>
}
