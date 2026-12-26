import GrepData
import NetworkInfrastructure
import SearchDomain

/// `SearchRepository`를 서버 API로 채운다.
@MainActor
public final class SearchRepositoryImpl: SearchRepository {
    private let httpTransport: any HTTPTransport
    private let tokenProvider: any AccessTokenProvider

    public init(httpTransport: any HTTPTransport, tokenProvider: any AccessTokenProvider) {
        self.httpTransport = httpTransport
        self.tokenProvider = tokenProvider
    }

    public func recent(limit: Int, cursor: String?, period: Period?) async -> ItemPageOutcome {
        await tokenProvider.withToken(expired: .sessionExpired, cancelled: .cancelled) { token in
            switch await BrowseAPI.recent(
                limit: limit, cursor: cursor, period: period, transport: httpTransport, accessToken: token
            ) {
            case .page(let items, let total, let nextCursor): .page(items: items, total: total, nextCursor: nextCursor)
            case .sessionExpired: .sessionExpired
            case .failed(let reason): .failed(reason)
            case .cancelled: .cancelled
            }
        }
    }

    public func search(_ query: SearchQuery, limit: Int, cursor: String?, period: Period?) async -> SearchPageOutcome {
        await tokenProvider.withToken(expired: .sessionExpired, cancelled: .cancelled) { token in
            switch await BrowseAPI.search(
                query, limit: limit, cursor: cursor, period: period, transport: httpTransport, accessToken: token
            ) {
            case .page(let items, let total, let nextCursor, let isSavedSearch, let related):
                .page(items: items, total: total, nextCursor: nextCursor, isSavedSearch: isSavedSearch, related: related)
            case .sessionExpired: .sessionExpired
            case .failed(let reason): .failed(reason)
            case .cancelled: .cancelled
            }
        }
    }

    public func statuses(of numbers: [Int]) async -> ItemLookupOutcome {
        await tokenProvider.withToken(expired: .sessionExpired, cancelled: .cancelled) { token in
            switch await BrowseAPI.statuses(of: numbers, transport: httpTransport, accessToken: token) {
            case .found(let items, let missing): .found(items: items, missing: missing)
            case .sessionExpired: .sessionExpired
            case .unauthorized: .unauthorized
            case .failed(let reason): .failed(reason)
            case .cancelled: .cancelled
            }
        }
    }
}
