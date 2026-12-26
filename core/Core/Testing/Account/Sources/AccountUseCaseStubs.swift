import AccountDomain
import CommonDomain
import CommonTesting
import ConnectionDomain

// 계정·설정 UseCase 대역. 화면 테스트와 Example이 쓴다.

public final class FetchItemCountUseCaseStub: UseCaseStub<Void, FetchOutcome<Int>>, FetchItemCountUseCase {
    public init(outcome: FetchOutcome<Int>? = nil) {
        super.init(outcome: outcome, cancelled: .cancelled)
    }

    public func execute() async -> FetchOutcome<Int> {
        await answer(())
    }
}

public final class SignOutEverywhereUseCaseStub: UseCaseStub<Void, SignOutEverywhereOutcome>, SignOutEverywhereUseCase {
    public init(outcome: SignOutEverywhereOutcome? = nil) {
        super.init(outcome: outcome, cancelled: .cancelled)
    }

    public func execute() async -> SignOutEverywhereOutcome {
        await answer(())
    }
}

public final class FetchSettingsAccountUseCaseStub: UseCaseStub<Void, FetchOutcome<SettingsAccount>>, FetchSettingsAccountUseCase {
    public init(outcome: FetchOutcome<SettingsAccount>? = nil) {
        super.init(outcome: outcome, cancelled: .cancelled)
    }

    public func execute() async -> FetchOutcome<SettingsAccount> {
        await answer(())
    }
}

public final class FetchSettingsConnectionsUseCaseStub: UseCaseStub<Void, FetchOutcome<[ConnectionEntry]>>, FetchSettingsConnectionsUseCase {
    public init(outcome: FetchOutcome<[ConnectionEntry]>? = nil) {
        super.init(outcome: outcome, cancelled: .cancelled)
    }

    public func execute() async -> FetchOutcome<[ConnectionEntry]> {
        await answer(())
    }
}
