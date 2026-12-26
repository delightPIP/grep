import CommonData
import SearchDomain

/// `SavedSearchRepository`를 서버 자료로 채운다.
@MainActor
public final class SavedSearchRepositoryImpl: SavedSearchRepository {
    private let remote: any SavedSearchRemoteDataSource

    public init(remote: any SavedSearchRemoteDataSource) {
        self.remote = remote
    }

    public func list() async -> SavedSearchOutcome<[SavedSearchEntry]> {
        do {
            return .success(try await remote.list().toDomain())
        } catch {
            return SavedSearchOutcome(error)
        }
    }

    public func save(query: String) async -> SavedSearchOutcome<SavedSearch> {
        do {
            let saved = try await remote.save(SavedSearchRequestDTO(query: query))
            return .success(SavedSearch(query: saved.body.query, count: saved.body.count, already: !saved.isNew))
        } catch {
            return SavedSearchOutcome(error)
        }
    }

    public func delete(query: String) async -> SavedSearchOutcome<Bool> {
        do {
            try await remote.delete(query: query)
            return .success(true)
        } catch {
            return SavedSearchOutcome(error)
        }
    }
}

private extension SavedSearchOutcome {
    init(_ error: RemoteDataSourceError) {
        switch error {
        case .rejected(.notFound, _): self = .notFound
        case .rejected(.badRequest, _): self = .rejected
        default: self = error.outcome(expired: .sessionExpired, cancelled: .cancelled) { .failed($0) }
        }
    }
}
