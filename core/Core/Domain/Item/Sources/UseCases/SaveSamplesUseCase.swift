/// 샘플 8건을 저장한다(ARC-010).
@MainActor
public protocol SaveSamplesUseCase {
    func execute() async -> SampleSaveOutcome
}

public struct SaveSamplesUseCaseImpl: SaveSamplesUseCase {
    private let repository: any SampleRepository

    public init(repository: any SampleRepository) {
        self.repository = repository
    }

    public func execute() async -> SampleSaveOutcome {
        await repository.save()
    }
}
