import CommonDomain

/// 원격 DataSource가 던지는 오류. 어떤 화면 결과로 바꿀지는 각 영역의 Repository 구현이 정한다.
public enum RemoteDataSourceError: Error, Equatable, Sendable {
    /// 부른 쪽이 취소했다. 요청을 보내지 않았거나 응답을 버렸다.
    case cancelled
    /// 로그인 모듈을 부르지 못해 토큰을 받지 못했다. 세션이 끝난 것인지 알 수 없다.
    case loginUnavailable
    /// 토큰이 없거나 서버가 401 `session_expired`로 답했다(ACC-001 규칙 7).
    case sessionExpired
    /// 응답을 받지 못했다(COM-010 `연결 끊김`).
    case unreachable
    /// 정한 시간 안에 응답이 없다(COM-010 `응답 없음`).
    case timedOut
    /// 서버가 2xx 밖으로 답했다.
    case rejected(RemoteRejection, ErrorDTO)
    /// 2xx인데 본문이 계약과 다르다.
    case invalidResponse
}

/// 서버가 거절한 갈래. 상태 코드 숫자는 Infrastructure만 안다.
public enum RemoteRejection: Equatable, Sendable {
    case badRequest
    /// 세션 만료가 아닌 401.
    case unauthorized
    case notFound
    case tooLarge
    case unsupportedFormat
    case other
}

public extension RemoteDataSourceError {
    /// 어느 요청에나 있는 실패를 도메인 결과로 바꾼다. 요청마다 뜻이 다른 거절은 부르기 전에 거른다.
    /// 토큰을 받지 못한 것은 세션 만료로 다룬다(ACC-001 규칙 7).
    func outcome<Outcome>(
        expired: Outcome,
        cancelled: Outcome,
        failed: (CommandFailure) -> Outcome
    ) -> Outcome {
        switch self {
        case .cancelled: cancelled
        case .loginUnavailable, .sessionExpired: expired
        case .unreachable: failed(.disconnected)
        case .timedOut: failed(.timedOut)
        case .rejected, .invalidResponse: failed(.serverError)
        }
    }

    /// 실패 이유를 나누어 보이지 않는 곳(보관함·설정)의 결과.
    func fetchOutcome<Value>() -> FetchOutcome<Value> {
        outcome(expired: .sessionExpired, cancelled: .cancelled) { _ in .failed }
    }
}
