import CommonData

/// 넘기기 요청(api/openapi.yaml `createHandoff`·`recordEvent`).
@MainActor
public protocol HandoffRemoteDataSource {
    func compose(_ request: HandoffRequestDTO) async throws(RemoteDataSourceError) -> HandoffDTO
    /// 측정 이벤트를 보낸다. 실패해도 서버 도달 신호(COM-010)를 바꾸지 않는다.
    func reportCopied(_ event: HandoffCopiedDTO) async throws(RemoteDataSourceError)
}
