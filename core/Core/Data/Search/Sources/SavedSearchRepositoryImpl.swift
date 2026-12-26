import GrepData
import NetworkInfrastructure
import SearchDomain

/// `SavedSearchRepository`를 서버 API로 채운다.
@MainActor
public final class SavedSearchRepositoryImpl: SavedSearchRepository {
    private let httpTransport: any HTTPTransport
    private let tokenProvider: any AccessTokenProvider

    public init(httpTransport: any HTTPTransport, tokenProvider: any AccessTokenProvider) {
        self.httpTransport = httpTransport
        self.tokenProvider = tokenProvider
    }

    public func list() async -> SavedSearchOutcome<[SavedSearchEntry]> {
        await tokenProvider.withToken(expired: .sessionExpired, cancelled: .cancelled) { token in
            await SavedSearchAPI.list(transport: httpTransport, accessToken: token).domain { $0 }
        }
    }

    public func save(query: String) async -> SavedSearchOutcome<SavedSearch> {
        await tokenProvider.withToken(expired: .sessionExpired, cancelled: .cancelled) { token in
            await SavedSearchAPI.save(query: query, transport: httpTransport, accessToken: token).domain {
                SavedSearch(query: $0.query, count: $0.count, already: $0.already)
            }
        }
    }

    public func delete(query: String) async -> SavedSearchOutcome<Bool> {
        await tokenProvider.withToken(expired: .sessionExpired, cancelled: .cancelled) { token in
            await SavedSearchAPI.delete(query: query, transport: httpTransport, accessToken: token).domain { $0 }
        }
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
