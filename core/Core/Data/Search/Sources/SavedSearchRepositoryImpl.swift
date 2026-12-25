import GrepData
import NetworkInfrastructure
import SearchDomain

/// `SavedSearchRepository`를 서버 API로 채운다.
@MainActor
public final class SavedSearchRepositoryImpl: SavedSearchRepository {
    private let httpTransport: any HTTPTransport

    public init(httpTransport: any HTTPTransport) {
        self.httpTransport = httpTransport
    }

    public func list(accessToken: String) async -> SavedSearchOutcome<[SavedSearchEntry]> {
        await SavedSearchAPI.list(transport: httpTransport, accessToken: accessToken).domain { $0 }
    }

    public func save(query: String, accessToken: String) async -> SavedSearchOutcome<SavedSearch> {
        await SavedSearchAPI.save(query: query, transport: httpTransport, accessToken: accessToken).domain {
            SavedSearch(query: $0.query, count: $0.count, already: $0.already)
        }
    }

    public func delete(query: String, accessToken: String) async -> SavedSearchOutcome<Bool> {
        await SavedSearchAPI.delete(query: query, transport: httpTransport, accessToken: accessToken).domain { $0 }
    }
}

private extension SavedSearchAPI.Outcome {
    func domain<Other: Equatable>(_ transform: (Value) -> Other) -> SavedSearchOutcome<Other> {
        switch self {
        case .success(let value): .success(transform(value))
        case .notFound: .notFound
        case .rejected: .rejected
        case .sessionExpired: .sessionExpired
        case .failed(let reason): .failed(reason)
        case .cancelled: .cancelled
        }
    }
}
