/// 자료를 휴지통으로 옮긴다(ARC-008). 없는 번호가 있으면 하나도 옮기지 않는다.
@MainActor
public protocol TrashItemsUseCase {
    func execute(numbers: [Int]) async -> TrashMoveOutcome
}

public struct TrashItemsUseCaseImpl: TrashItemsUseCase {
    private let repository: any TrashRepository

    public init(repository: any TrashRepository) {
        self.repository = repository
    }

    public func execute(numbers: [Int]) async -> TrashMoveOutcome {
        await repository.trash(numbers: numbers)
    }
}
