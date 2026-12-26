import AuthDomain

/// 정해 둔 세션을 가진 `AuthSession`. 받은 호출을 남긴다.
@MainActor
public final class FakeAuthSession: AuthSession {
    public var signInResult: SignInResult = .cancelled
    /// false면 모든 기기 로그아웃이 실패하고 세션이 남는다.
    public var canSignOutEverywhere = true
    public private(set) var signInProviders: [AuthProvider] = []
    public private(set) var signOutCount = 0
    public private(set) var signOutEverywhereCount = 0
    public private(set) var clearExpiredSessionCount = 0
    private var session: SignedInSession?

    public init(current: SignedInSession? = nil) {
        session = current
    }

    public func signIn(_ provider: AuthProvider) async -> SignInResult {
        signInProviders.append(provider)
        return signInResult
    }

    public func signOut() async {
        signOutCount += 1
        session = nil
    }

    public func signOutEverywhere() async -> Bool {
        signOutEverywhereCount += 1
        if canSignOutEverywhere { session = nil }
        return canSignOutEverywhere
    }

    public func clearExpiredSession() async {
        clearExpiredSessionCount += 1
        session = nil
    }

    public func current() async -> SignedInSession? { session }
}
