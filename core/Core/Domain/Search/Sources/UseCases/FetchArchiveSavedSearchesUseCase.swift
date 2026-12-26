import CommonDomain

/// 보관함의 찾아둔 검색을 받는다(ARC-012). 0건은 빠져 있다.
@MainActor
public protocol FetchArchiveSavedSearchesUseCase {
    func execute() async -> FetchOutcome<[SavedSearchEntry]>
}

public struct FetchArchiveSavedSearchesUseCaseImpl: FetchArchiveSavedSearchesUseCase {
    private let repository: any ArchiveRepository

    public init(repository: any ArchiveRepository) {
        self.repository = repository
    }

    public func execute() async -> FetchOutcome<[SavedSearchEntry]> {
        await repository.savedSearches()
    }
}
