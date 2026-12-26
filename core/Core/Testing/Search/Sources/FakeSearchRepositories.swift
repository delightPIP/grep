import SearchDomain

/// `SearchRepository` 대역. 정해 둔 결과를 돌려주고 받은 찾기 조건을 남긴다.
@MainActor
public final class FakeSearchRepository: SearchRepository {
    public struct RecentRequest: Equatable {
        public let limit: Int
        public let cursor: String?
        public let period: Period?

        public init(limit: Int, cursor: String?, period: Period?) {
            self.limit = limit
            self.cursor = cursor
            self.period = period
        }
    }

    public struct SearchRequest: Equatable {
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

    public var recentOutcome: ItemPageOutcome = .page(items: [], total: nil, nextCursor: nil)
    public var searchOutcome: SearchPageOutcome = .page(items: [], total: 0, nextCursor: nil, isSavedSearch: nil, related: [])
    public var lookupOutcome: ItemLookupOutcome = .found(items: [], missing: [])
    public private(set) var recentRequests: [RecentRequest] = []
    public private(set) var searchRequests: [SearchRequest] = []
    public private(set) var lookedUpNumbers: [[Int]] = []

    public init() {}

    public func recent(limit: Int, cursor: String?, period: Period?) async -> ItemPageOutcome {
        recentRequests.append(RecentRequest(limit: limit, cursor: cursor, period: period))
        return recentOutcome
    }

    public func search(
        _ query: SearchQuery, limit: Int, cursor: String?, period: Period?
    ) async -> SearchPageOutcome {
        searchRequests.append(SearchRequest(query: query, limit: limit, cursor: cursor, period: period))
        return searchOutcome
    }

    public func statuses(of numbers: [Int]) async -> ItemLookupOutcome {
        lookedUpNumbers.append(numbers)
        return lookupOutcome
    }
}

/// `SavedSearchRepository` 대역.
@MainActor
public final class FakeSavedSearchRepository: SavedSearchRepository {
    public var listOutcome: SavedSearchOutcome<[SavedSearchEntry]> = .success([])
    public var saveOutcome: SavedSearchOutcome<SavedSearch> = .rejected
    public var deleteOutcome: SavedSearchOutcome<Bool> = .success(true)
    public private(set) var savedQueries: [String] = []
    public private(set) var deletedQueries: [String] = []

    public init() {}

    public func list() async -> SavedSearchOutcome<[SavedSearchEntry]> { listOutcome }

    public func save(query: String) async -> SavedSearchOutcome<SavedSearch> {
        savedQueries.append(query)
        return saveOutcome
    }

    public func delete(query: String) async -> SavedSearchOutcome<Bool> {
        deletedQueries.append(query)
        return deleteOutcome
    }
}
