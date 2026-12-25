/// 자료 한 건을 자세히 본다(ARC-011).
@MainActor
public protocol FetchItemDetailUseCase {
    func execute(number: Int) async -> ItemDetailOutcome
}

public struct FetchItemDetailUseCaseImpl: FetchItemDetailUseCase {
    private let repository: any ItemRepository

    public init(repository: any ItemRepository) {
        self.repository = repository
    }

    public func execute(number: Int) async -> ItemDetailOutcome {
        await repository.detail(number: number)
    }
}
