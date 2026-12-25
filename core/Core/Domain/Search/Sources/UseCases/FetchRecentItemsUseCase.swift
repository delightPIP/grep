/// 최근 저장 순으로 한 쪽을 받는다(COM-008). `cursor`는 앞 응답의 `nextCursor`다.
@MainActor
public protocol FetchRecentItemsUseCase {
    func execute(limit: Int, cursor: String?, period: Period?) async -> ItemPageOutcome
}

public struct FetchRecentItemsUseCaseImpl: FetchRecentItemsUseCase {
    private let repository: any SearchRepository

    public init(repository: any SearchRepository) {
        self.repository = repository
    }

    public func execute(limit: Int, cursor: String?, period: Period?) async -> ItemPageOutcome {
        await repository.recent(limit: limit, cursor: cursor, period: period)
    }
}
