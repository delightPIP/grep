/// 찾아둔 검색을 모두 받는다(ARC-012).
@MainActor
public protocol FetchSavedSearchesUseCase {
    func execute() async -> SavedSearchOutcome<[SavedSearchEntry]>
}

public struct FetchSavedSearchesUseCaseImpl: FetchSavedSearchesUseCase {
    private let repository: any SavedSearchRepository

    public init(repository: any SavedSearchRepository) {
        self.repository = repository
    }

    public func execute() async -> SavedSearchOutcome<[SavedSearchEntry]> {
        await repository.list()
    }
}
