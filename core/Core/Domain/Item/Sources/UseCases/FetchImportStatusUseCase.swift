/// 북마크 가져오기의 진행을 묻는다(#127).
@MainActor
public protocol FetchImportStatusUseCase {
    func execute(id: String) async -> ImportOutcome
}

public struct FetchImportStatusUseCaseImpl: FetchImportStatusUseCase {
    private let repository: any ImportRepository

    public init(repository: any ImportRepository) {
        self.repository = repository
    }

    public func execute(id: String) async -> ImportOutcome {
        await repository.status(id: id)
    }
}
