import CommonData

/// 보관함 요청(api/openapi.yaml `listAutoGroups`, 조건을 건 `listRecentItems`).
@MainActor
public protocol ArchiveRemoteDataSource {
    /// [conditions]를 모두 만족하는 자료 한 쪽. [cursor]는 앞 응답의 `nextCursor`다.
    func items(
        _ conditions: [ArchiveCondition], limit: Int, cursor: String?
    ) async throws(RemoteDataSourceError) -> ItemPageDTO
    /// 날짜 묶음은 [timeZoneID](IANA)의 0시로 나눈다.
    func autoGroups(timeZoneID: String) async throws(RemoteDataSourceError) -> AutoGroupsDTO
}

/// 보관함 목록에 거는 조건 하나.
public enum ArchiveCondition: Equatable, Sendable {
    case kind(String)
    case source(String)
    case tag(String)
    /// 이 때부터(RFC 3339).
    case from(String)
    /// 이 때 전까지(RFC 3339).
    case to(String)
}
