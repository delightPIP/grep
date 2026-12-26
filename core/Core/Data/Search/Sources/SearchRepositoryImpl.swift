import CommonData
import SearchDomain

/// `SearchRepository`를 서버 자료로 채운다.
@MainActor
public final class SearchRepositoryImpl: SearchRepository {
    private let remote: any SearchRemoteDataSource

    public init(remote: any SearchRemoteDataSource) {
        self.remote = remote
    }

    public func recent(limit: Int, cursor: String?, period: Period?) async -> ItemPageOutcome {
        do {
            let page = try await remote.recent(limit: limit, cursor: cursor, period: period)
            return .page(items: page.items.map { $0.toDomain() }, total: page.total, nextCursor: page.nextCursor)
        } catch {
            return error.outcome(expired: .sessionExpired, cancelled: .cancelled) { .failed($0) }
        }
    }

    public func search(_ query: SearchQuery, limit: Int, cursor: String?, period: Period?) async -> SearchPageOutcome {
        do {
            let page = try await remote.search(query, limit: limit, cursor: cursor, period: period)
            return .page(
                items: page.items.map { $0.toDomain() }, total: page.total, nextCursor: page.nextCursor,
                isSavedSearch: page.isSavedSearch, related: page.related?.map { $0.toDomain() } ?? []
            )
        } catch {
            return error.outcome(expired: .sessionExpired, cancelled: .cancelled) { .failed($0) }
        }
    }

    public func statuses(of numbers: [Int]) async -> ItemLookupOutcome {
        do {
            let lookup = try await remote.statuses(of: numbers)
            return .found(items: lookup.items.map { $0.toDomain() }, missing: lookup.missing)
        } catch {
            if case .rejected(.unauthorized, _) = error { return .unauthorized }
            return error.outcome(expired: .sessionExpired, cancelled: .cancelled) { .failed($0) }
        }
    }
}
