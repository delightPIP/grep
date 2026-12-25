/// 번호 순서대로 넘길 글을 받는다(COM-008).
@MainActor
public protocol ComposeHandoffUseCase {
    func execute(numbers: [Int]) async -> HandoffOutcome
}

public struct ComposeHandoffUseCaseImpl: ComposeHandoffUseCase {
    private let repository: any HandoffRepository

    public init(repository: any HandoffRepository) {
        self.repository = repository
    }

    public func execute(numbers: [Int]) async -> HandoffOutcome {
        await repository.compose(numbers: numbers)
    }
}
