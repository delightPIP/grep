/// 조건에 맞는 자료 한 쪽을 찾는다(ARC-002).
@MainActor
public protocol SearchItemsUseCase {
    func execute(_ query: SearchQuery, limit: Int, cursor: String?, period: Period?) async -> SearchPageOutcome
}

public struct SearchItemsUseCaseImpl: SearchItemsUseCase {
    private let repository: any SearchRepository

    public init(repository: any SearchRepository) {
        self.repository = repository
    }

    public func execute(_ query: SearchQuery, limit: Int, cursor: String?, period: Period?) async -> SearchPageOutcome {
        await repository.search(query, limit: limit, cursor: cursor, period: period)
    }
}
