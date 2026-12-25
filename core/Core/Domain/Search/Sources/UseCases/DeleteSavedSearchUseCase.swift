/// 찾아둔 검색을 지운다(ARC-012 규칙 7).
@MainActor
public protocol DeleteSavedSearchUseCase {
    func execute(query: String) async -> SavedSearchOutcome<Bool>
}

public struct DeleteSavedSearchUseCaseImpl: DeleteSavedSearchUseCase {
    private let repository: any SavedSearchRepository

    public init(repository: any SavedSearchRepository) {
        self.repository = repository
    }

    public func execute(query: String) async -> SavedSearchOutcome<Bool> {
        await repository.delete(query: query)
    }
}
