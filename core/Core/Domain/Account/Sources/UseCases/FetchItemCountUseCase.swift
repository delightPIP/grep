import CommonDomain

/// 저장한 자료 수를 받는다(ACC-001).
@MainActor
public protocol FetchItemCountUseCase {
    func execute() async -> FetchOutcome<Int>
}

public struct FetchItemCountUseCaseImpl: FetchItemCountUseCase {
    private let repository: any AccountRepository

    public init(repository: any AccountRepository) {
        self.repository = repository
    }

    public func execute() async -> FetchOutcome<Int> {
        await repository.loadItemCount()
    }
}
