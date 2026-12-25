import GrepData
import NetworkInfrastructure
import SearchDomain

/// `SearchRepository`를 서버 API로 채운다.
@MainActor
public final class SearchRepositoryImpl: SearchRepository {
    private let httpTransport: any HTTPTransport

    public init(httpTransport: any HTTPTransport) {
        self.httpTransport = httpTransport
    }

    public func recent(limit: Int, cursor: String?, period: Period?, accessToken: String) async -> ItemPageOutcome {
        switch await BrowseAPI.recent(
            limit: limit, cursor: cursor, period: period, transport: httpTransport, accessToken: accessToken
        ) {
        case .page(let items, let total, let nextCursor): .page(items: items, total: total, nextCursor: nextCursor)
        case .sessionExpired: .sessionExpired
        case .failed(let reason): .failed(reason)
        case .cancelled: .cancelled
        }
    }

    public func search(
        _ query: SearchQuery, limit: Int, cursor: String?, period: Period?, accessToken: String
    ) async -> SearchPageOutcome {
        switch await BrowseAPI.search(
            query, limit: limit, cursor: cursor, period: period, transport: httpTransport, accessToken: accessToken
        ) {
        case .page(let items, let total, let nextCursor, let isSavedSearch, let related):
            .page(items: items, total: total, nextCursor: nextCursor, isSavedSearch: isSavedSearch, related: related)
        case .sessionExpired: .sessionExpired
        case .failed(let reason): .failed(reason)
        case .cancelled: .cancelled
        }
    }

    public func statuses(of numbers: [Int], accessToken: String) async -> ItemLookupOutcome {
        switch await BrowseAPI.statuses(of: numbers, transport: httpTransport, accessToken: accessToken) {
        case .found(let items, let missing): .found(items: items, missing: missing)
        case .sessionExpired: .sessionExpired
        case .unauthorized: .unauthorized
        case .failed(let reason): .failed(reason)
        case .cancelled: .cancelled
        }
    }
}
