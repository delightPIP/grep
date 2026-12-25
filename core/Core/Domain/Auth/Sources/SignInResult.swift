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
