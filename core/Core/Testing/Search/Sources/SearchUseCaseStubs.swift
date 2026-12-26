import CommonTesting
import SearchDomain

// 최근·찾기·찾아두기 UseCase 대역. 화면 테스트와 Example이 쓴다.

/// `FetchRecentItemsUseCase`가 받은 값.
public struct FetchRecentItemsCall: Equatable, Sendable {
    public let limit: Int
    public let cursor: String?
    public let period: Period?

    public init(limit: Int, cursor: String?, period: Period?) {
        self.limit = limit
        self.cursor = cursor
        self.period = period
    }
}

public final class FetchRecentItemsUseCaseStub: UseCaseStub<FetchRecentItemsCall, ItemPageOutcome>, FetchRecentItemsUseCase {
    public init(outcome: ItemPageOutcome? = nil) {
        super.init(outcome: outcome, cancelled: .cancelled)
    }

    public func execute(limit: Int, cursor: String?, period: Period?) async -> ItemPageOutcome {
        await answer(FetchRecentItemsCall(limit: limit, cursor: cursor, period: period))
    }
}

/// `SearchItemsUseCase`가 받은 값.
public struct SearchItemsCall: Equatable, Sendable {
    public let query: SearchQuery
    public let limit: Int
    public let cursor: String?
    public let period: Period?

    public init(query: SearchQuery, limit: Int, cursor: String?, period: Period?) {
        self.query = query
        self.limit = limit
        self.cursor = cursor
        self.period = period
    }
}

public final class SearchItemsUseCaseStub: UseCaseStub<SearchItemsCall, SearchPageOutcome>, SearchItemsUseCase {
    public init(outcome: SearchPageOutcome? = nil) {
        super.init(outcome: outcome, cancelled: .cancelled)
    }

    public func execute(_ query: SearchQuery, limit: Int, cursor: String?, period: Period?) async -> SearchPageOutcome {
        await answer(SearchItemsCall(query: query, limit: limit, cursor: cursor, period: period))
    }
}

public final class FetchItemStatusesUseCaseStub: UseCaseStub<[Int], ItemLookupOutcome>, FetchItemStatusesUseCase {
    public init(outcome: ItemLookupOutcome? = nil) {
        super.init(outcome: outcome, cancelled: .cancelled)
    }

    public func execute(numbers: [Int]) async -> ItemLookupOutcome {
        await answer(numbers)
    }
}

public final class FetchSavedSearchesUseCaseStub: UseCaseStub<Void, SavedSearchOutcome<[SavedSearchEntry]>>, FetchSavedSearchesUseCase {
    public init(outcome: SavedSearchOutcome<[SavedSearchEntry]>? = nil) {
        super.init(outcome: outcome, cancelled: .cancelled)
    }

    public func execute() async -> SavedSearchOutcome<[SavedSearchEntry]> {
        await answer(())
    }
}

public final class SaveSearchUseCaseStub: UseCaseStub<String, SavedSearchOutcome<SavedSearch>>, SaveSearchUseCase {
    public init(outcome: SavedSearchOutcome<SavedSearch>? = nil) {
        super.init(outcome: outcome, cancelled: .cancelled)
    }

    public func execute(query: String) async -> SavedSearchOutcome<SavedSearch> {
        await answer(query)
    }
}

public final class DeleteSavedSearchUseCaseStub: UseCaseStub<String, SavedSearchOutcome<Bool>>, DeleteSavedSearchUseCase {
    public init(outcome: SavedSearchOutcome<Bool>? = nil) {
        super.init(outcome: outcome, cancelled: .cancelled)
    }

    public func execute(query: String) async -> SavedSearchOutcome<Bool> {
        await answer(query)
    }
}
