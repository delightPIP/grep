import CommonDomain

/// 로그인한 계정의 값(ACC-001).
@MainActor
public protocol AccountRepository: AnyObject {
    /// `GET /me`의 저장한 자료 수. 401 `session_expired`면 `sessionExpired`.
    func loadItemCount(accessToken: String) async -> FetchOutcome<Int>
}
