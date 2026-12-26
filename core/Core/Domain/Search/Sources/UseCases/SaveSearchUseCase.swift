/// 검색어를 찾아둔다(ARC-012).
@MainActor
public protocol SaveSearchUseCase {
    func execute(query: String) async -> SavedSearchOutcome<SavedSearch>
}

public struct SaveSearchUseCaseImpl: SaveSearchUseCase {
    private let repository: any SavedSearchRepository

    public init(repository: any SavedSearchRepository) {
        self.repository = repository
    }

    public func execute(query: String) async -> SavedSearchOutcome<SavedSearch> {
        await repository.save(query: query)
    }
}
