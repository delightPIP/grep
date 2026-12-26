#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif
import AuthDomain
import AuthInfrastructure

/// `sub`만 든 JWT 모양의 접근 토큰. 서명은 가짜다(코어는 서명을 보지 않는다).
public func fakeAccessToken(subject: String) -> String {
    let json = #"{"sub":"\#(subject)"}"#
    let payload = Data(json.utf8).base64EncodedString()
        .replacing("+", with: "-")
        .replacing("/", with: "_")
        .replacing("=", with: "")
    return "eyJhbGciOiJFUzI1NiJ9.\(payload).c2ln"
}

/// 로그인 창이 닫히는 시점과 결과를 테스트가 정하는 인증 서비스.
@MainActor
public final class FakeAuthService: AuthService {
    public private(set) var signInRequests: [AuthProvider] = []
    public private(set) var signOutCount = 0
    public private(set) var clearExpiredSessionCount = 0
    /// `accessToken()`이 돌려줄 값. nil이면 세션이 없거나 갱신에 실패한 것이다.
    public var token: String?
    /// 주면 로그아웃이 이 오류로 실패하고 세션이 남는다.
    public var signOutError: AuthServiceError?
    /// 주면 로그인 창을 열지 않고 이 오류로 실패한다.
    public var signInError: AuthServiceError?
    /// 주면 토큰을 주지 않고 이 오류로 실패한다.
    public var accessTokenError: AuthServiceError?
    private var pending: CheckedContinuation<SignInResult, Never>?

    public init(token: String? = nil) {
        self.token = token
    }

    public func signIn(_ provider: AuthProvider) async throws(AuthServiceError) -> SignInResult {
        signInRequests.append(provider)
        if let signInError { throw signInError }
        return await withTaskCancellationHandler {
            await withCheckedContinuation { pending = $0 }
        } onCancel: {
            Task { @MainActor in self.respond(.cancelled) }
        }
    }

    /// 열려 있는 로그인 창을 `result`로 끝낸다. 성공이면 토큰이 생긴다.
    public func respond(_ result: SignInResult, token: String = fakeAccessToken(subject: "user-a")) {
        guard let continuation = pending else { return }
        pending = nil
        if result == .success { self.token = token }
        continuation.resume(returning: result)
    }

    public func signOut() async throws(AuthServiceError) {
        if let signOutError { throw signOutError }
        signOutCount += 1
        token = nil
    }

    public func clearExpiredSession() async throws(AuthServiceError) {
        clearExpiredSessionCount += 1
        token = nil
    }

    public func accessToken() async throws(AuthServiceError) -> String? {
        if let accessTokenError { throw accessTokenError }
        return token
    }
}
