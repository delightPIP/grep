import CommonDomain

/// 설정의 계정 칸을 받는다(#168).
@MainActor
public protocol FetchSettingsAccountUseCase {
    func execute() async -> FetchOutcome<SettingsAccount>
}

public struct FetchSettingsAccountUseCaseImpl: FetchSettingsAccountUseCase {
    private let repository: any SettingsRepository

    public init(repository: any SettingsRepository) {
        self.repository = repository
    }

    public func execute() async -> FetchOutcome<SettingsAccount> {
        await repository.account()
    }
}
