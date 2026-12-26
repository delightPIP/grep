import AuthDomain
import CommonTesting

// 로그인·세션 UseCase 대역. 화면 테스트와 Example이 쓴다.

public final class SignInUseCaseStub: UseCaseStub<AuthProvider, SignInResult>, SignInUseCase {
    public init(outcome: SignInResult? = nil) {
        super.init(outcome: outcome, cancelled: .cancelled)
    }

    public func execute(_ provider: AuthProvider) async -> SignInResult {
        await answer(provider)
    }
}

public final class SignOutUseCaseStub: UseCaseStub<Void, Void>, SignOutUseCase {
    public init(outcome: Void? = ()) {
        super.init(outcome: outcome, cancelled: ())
    }

    public func execute() async {
        await answer(())
    }
}

public final class FetchSessionUseCaseStub: UseCaseStub<Void, SignedInSession?>, FetchSessionUseCase {
    public init(outcome: SignedInSession?? = SignedInSession(subject: "user-a")) {
        super.init(outcome: outcome, cancelled: nil)
    }

    public func execute() async -> SignedInSession? {
        await answer(())
    }
}
