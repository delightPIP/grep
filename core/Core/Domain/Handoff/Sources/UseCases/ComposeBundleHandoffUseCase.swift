/// 묶음의 자료로 넘길 글을 받는다(ARC-003).
@MainActor
public protocol ComposeBundleHandoffUseCase {
    func execute(bundle: String) async -> HandoffOutcome
}

public struct ComposeBundleHandoffUseCaseImpl: ComposeBundleHandoffUseCase {
    private let repository: any HandoffRepository

    public init(repository: any HandoffRepository) {
        self.repository = repository
    }

    public func execute(bundle: String) async -> HandoffOutcome {
        await repository.compose(bundle: bundle)
    }
}
