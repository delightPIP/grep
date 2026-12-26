/// 휴지통의 자료를 되살린다(ARC-008).
@MainActor
public protocol RestoreItemsUseCase {
    func execute(numbers: [Int]) async -> TrashMoveOutcome
}

public struct RestoreItemsUseCaseImpl: RestoreItemsUseCase {
    private let repository: any TrashRepository

    public init(repository: any TrashRepository) {
        self.repository = repository
    }

    public func execute(numbers: [Int]) async -> TrashMoveOutcome {
        await repository.restore(numbers: numbers)
    }
}
