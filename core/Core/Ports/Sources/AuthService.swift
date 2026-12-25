import AuthDomain

import protocol RIBsChannel.ShellCallError
import protocol RIBsChannel.ShellProvided

/// 외부 로그인 실패 이유. ACC-001 사용자 문구 `✗ 로그인 실패: <이유>`의 세 가지.
public enum SignInFailureReason: Equatable, Sendable {
    /// `연결 끊김`
    case disconnected
    /// `응답 없음`
    case timedOut
    /// `권한 거부`
    case denied
}

public enum SignInResult: Equatable, Sendable {
    case success
    /// 사용자가 로그인 창을 닫았다(ACC-001 규칙 8).
    case cancelled
    case failed(reason: SignInFailureReason)
}

/// 로그인 모듈을 부르지 못했다(셸 오류, 호출 취소). 로그인 결과가 아니다.
/// 코어는 `signIn`에서는 `연결 끊김` 실패로, `accessToken`에서는 세션 없음으로 본다.
public enum AuthServiceError: ShellCallError, Equatable, Sendable {
    case cancelled
    case unreachable

    public static func transport(_ message: String) -> AuthServiceError { .unreachable }
}

/// 로그인. 플랫폼이 구현한다(웹: supabase-js, ADR-BCK-006 결정 2·7). 코어는 Supabase를 모른다.
@MainActor
public protocol AuthService: AnyObject, ShellProvided {
    /// 외부 로그인 창을 연다. 끝날 때까지 기다린다.
    func signIn(_ provider: AuthProvider) async throws(AuthServiceError) -> SignInResult
    /// 이 기기의 세션을 끝낸다.
    func signOut() async throws(AuthServiceError)
    /// 계정의 모든 기기 세션을 끝낸다(ACC-002 규칙 4).
    func signOutEverywhere() async throws(AuthServiceError)
    /// 서버가 거부해 끝난 세션을 이 기기에서 지운다(ACC-001 규칙 7). 사용자가 로그아웃한 것이 아니다.
    /// 로그아웃할 때 함께 지우는 것(공유 대기열·받아 둔 파일·실패 알림)은 남긴다(MOB-003 규칙 9).
    func clearExpiredSession() async throws(AuthServiceError)
    /// 유효한 접근 토큰. 만료됐으면 갱신 토큰으로 조용히 새로 받는다(ACC-001 규칙 6).
    /// 세션이 없거나 서버가 갱신 토큰을 거절하면 nil이다. 코어는 이를 로그인 만료로 본다.
    /// 일시적으로 갱신하지 못한 것이면(연결 끊김, 5xx, 429·408) 세션을 남기고 마지막 토큰을 돌려준다.
    func accessToken() async throws(AuthServiceError) -> String?
}

public extension AuthService {
    func signOutEverywhere() async throws(AuthServiceError) {
        try await signOut()
    }
}
