import CommonData

/// 저장 요청(api/openapi.yaml `saveItem`·`createUpload`).
@MainActor
public protocol SaveRemoteDataSource {
    /// 지금 로그인한 계정에 고정한 DataSource. 여러 건을 보내는 사이 계정이 바뀌어도 처음 계정으로 보낸다.
    func pinnedToCurrentAccount() async throws(RemoteDataSourceError) -> any SaveRemoteDataSource
    func save(_ request: SaveRequestDTO, idempotencyKey: String) async throws(RemoteDataSourceError) -> SaveResultDTO
    func createUpload(_ request: UploadRequestDTO) async throws(RemoteDataSourceError) -> UploadSlotDTO
}
