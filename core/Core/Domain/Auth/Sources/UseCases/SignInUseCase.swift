/// 외부 로그인 창으로 로그인한다(ACC-001). 끝날 때까지 기다린다.
@MainActor
public protocol SignInUseCase {
    func execute(_ provider: AuthProvider) async -> SignInResult
}

public struct SignInUseCaseImpl: SignInUseCase {
    private let session: any AuthSession

    public init(session: any AuthSession) {
        self.session = session
    }

    public func execute(_ provider: AuthProvider) async -> SignInResult {
        await session.signIn(provider)
    }
}
