import NetworkInfrastructure

/// 정해 둔 접근 토큰을 주는 `AccessTokenProvider`. `failure`가 있으면 그 오류로 실패한다.
@MainActor
public final class FakeAccessTokenProvider: AccessTokenProvider {
    /// nil이면 로그인하지 않은 것이다.
    public var token: String?
    public var failure: AccessTokenError?
    /// 토큰을 물은 횟수.
    public private(set) var requestCount = 0
    /// 토큰을 물을 때마다 답하기 전에 부른다. 토큰을 받는 사이에 끼어드는 일을 만든다.
    public var onRequest: (() -> Void)?

    public init(token: String? = nil) {
        self.token = token
    }

    public func accessToken() async throws(AccessTokenError) -> String? {
        requestCount += 1
        onRequest?()
        if let failure { throw failure }
        return token
    }
}
