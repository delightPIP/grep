/// 요청에 붙일 접근 토큰을 주는 곳(ACC-001 규칙 6). App이 로그인 세션에 연결한다.
/// Repository만 쓴다. 화면과 UseCase는 토큰을 모른다(ADR-0029).
@MainActor
public protocol AccessTokenProvider: AnyObject {
    /// 유효한 접근 토큰. 세션이 없으면 nil이다.
    func accessToken() async throws(AccessTokenError) -> String?
}

public enum AccessTokenError: Error, Equatable, Sendable {
    /// 로그인 모듈을 부르지 못했다. 세션이 끝난 것인지 알 수 없다.
    case unavailable
}

public extension AccessTokenProvider {
    /// 토큰을 받아 [request]를 부른다. 토큰이 없거나 받지 못하면 요청하지 않고 [expired]를 돌려준다(ACC-001 규칙 7).
    /// 토큰을 받는 사이 부른 쪽이 취소했으면 [cancelled]다. 뗀 화면에 만료를 알리지 않는다.
    func withToken<Outcome>(
        expired: Outcome,
        cancelled: Outcome,
        _ request: @MainActor (_ accessToken: String) async -> Outcome
    ) async -> Outcome {
        let token = try? await accessToken()
        guard !Task.isCancelled else { return cancelled }
        guard let token else { return expired }
        return await request(token)
    }
}
