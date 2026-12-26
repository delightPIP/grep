import CommonData

/// AI 도구 연결 요청(api/openapi.yaml `listConnections`·`endConnection`·`endAllConnections`·`takeConnectionNotices`).
@MainActor
public protocol ConnectionRemoteDataSource {
    /// 지금 로그인한 계정에 고정한 DataSource. 이어지는 요청을 처음 계정으로 보낸다.
    func pinnedToCurrentAccount() async throws(RemoteDataSourceError) -> any ConnectionRemoteDataSource
    func list() async throws(RemoteDataSourceError) -> ConnectionListDTO
    func end(number: Int) async throws(RemoteDataSourceError) -> ConnectionEndDTO
    /// 모든 연결을 끊고 끊은 수를 돌려준다(ACC-002 규칙 4).
    func endAll() async throws(RemoteDataSourceError) -> CountDTO
    /// [seen]을 본 것으로 표시하고 아직 보지 않은 끊긴 연결을 받는다.
    func notices(_ seen: SeenNoticesDTO) async throws(RemoteDataSourceError) -> ConnectionNoticesDTO
}
