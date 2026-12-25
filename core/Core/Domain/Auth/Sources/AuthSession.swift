/// 지금 로그인한 세션.
public struct SignedInSession: Equatable, Sendable {
    /// 계정(접근 토큰의 `sub`). 읽지 못하면 nil이다. 만료 전과 같은 계정인지 비교하는 데만 쓴다(COM-009 규칙 3·4).
    public let subject: String?

    public init(subject: String?) {
        self.subject = subject
    }
}

/// 이 기기의 로그인 세션(ACC-001). `AuthInfrastructure`가 플랫폼 로그인 모듈로 구현한다.
@MainActor
public protocol AuthSession: AnyObject {
    /// 외부 로그인 창을 연다. 로그인 모듈을 부르지 못하면 `연결 끊김` 실패다.
    func signIn(_ provider: AuthProvider) async -> SignInResult
    /// 이 기기의 세션을 끝낸다. 끝내지 못해도 알리지 않는다.
    func signOut() async
    /// 계정의 모든 기기 세션을 끝낸다(ACC-002 규칙 4). 끝내지 못하면 false이고 세션이 남는다.
    func signOutEverywhere() async -> Bool
    /// 서버가 거부해 끝난 세션을 이 기기에서 지운다(ACC-001 규칙 7).
    func clearExpiredSession() async
    /// 세션이 없거나 받지 못하면 nil이다.
    func current() async -> SignedInSession?
}
