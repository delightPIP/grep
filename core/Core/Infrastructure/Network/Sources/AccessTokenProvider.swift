/// 요청에 붙일 접근 토큰을 주는 곳(ACC-001 규칙 6). App이 로그인 세션에 연결한다.
/// `RemoteAPI`만 묻는다. 화면·UseCase·Repository는 토큰을 모른다(ADR-0036).
@MainActor
public protocol AccessTokenProvider: AnyObject {
    /// 유효한 접근 토큰. 세션이 없으면 nil이다.
    func accessToken() async throws(AccessTokenError) -> String?
}

public enum AccessTokenError: Error, Equatable, Sendable {
    /// 로그인 모듈을 부르지 못했다. 세션이 끝난 것인지 알 수 없다.
    case unavailable
}

/// 이미 받은 토큰 하나를 주는 곳. 여러 요청을 한 계정으로 묶거나, 앱 밖(공유 확장)에서 받은 토큰을 쓴다.
@MainActor
public final class FixedAccessTokenProvider: AccessTokenProvider {
    private let token: String

    public init(token: String) {
        self.token = token
    }

    public func accessToken() async throws(AccessTokenError) -> String? { token }
}
