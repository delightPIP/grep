/// 휴지통을 비운다(ARC-008).
@MainActor
public protocol EmptyTrashUseCase {
    func execute() async -> TrashEmptyOutcome
}

public struct EmptyTrashUseCaseImpl: EmptyTrashUseCase {
    private let repository: any TrashRepository

    public init(repository: any TrashRepository) {
        self.repository = repository
    }

    public func execute() async -> TrashEmptyOutcome {
        await repository.empty()
    }
}
