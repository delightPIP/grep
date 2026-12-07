import GrepDomain
import SearchDomain

/// `SearchRepository` 대역. 정해 둔 결과를 돌려주고 받은 찾기 조건을 남긴다.
@MainActor
public final class FakeSearchRepository: SearchRepository {
    public var recentOutcome: ItemPageOutcome = .page(items: [], total: nil, nextCursor: nil)
    public var searchOutcome: SearchPageOutcome = .page(items: [], total: 0, nextCursor: nil, isSavedSearch: nil, related: [])
    public var lookupOutcome: ItemLookupOutcome = .found(items: [], missing: [])
    public private(set) var searchedQueries: [SearchQuery] = []
    public private(set) var lookedUpNumbers: [[Int]] = []

    public init() {}

    public func recent(limit: Int, cursor: String?, period: Period?, accessToken: String) async -> ItemPageOutcome {
        recentOutcome
    }

    public func search(
        _ query: SearchQuery, limit: Int, cursor: String?, period: Period?, accessToken: String
    ) async -> SearchPageOutcome {
        searchedQueries.append(query)
        return searchOutcome
    }

    public func statuses(of numbers: [Int], accessToken: String) async -> ItemLookupOutcome {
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

    public func list(accessToken: String) async -> SavedSearchOutcome<[SavedSearchEntry]> { listOutcome }

    public func save(query: String, accessToken: String) async -> SavedSearchOutcome<SavedSearch> {
        savedQueries.append(query)
        return saveOutcome
    }

    public func delete(query: String, accessToken: String) async -> SavedSearchOutcome<Bool> {
        deletedQueries.append(query)
        return deleteOutcome
    }
}
