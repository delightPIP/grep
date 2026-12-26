import CommonData
import ItemDomain

/// `TrashRepository`를 서버 자료로 채운다.
@MainActor
public final class TrashRepositoryImpl: TrashRepository {
    private let remote: any TrashRemoteDataSource

    public init(remote: any TrashRemoteDataSource) {
        self.remote = remote
    }

    public func trash(numbers: [Int]) async -> TrashMoveOutcome {
        do {
            return .moved(try await remote.trash(NumbersDTO(numbers: numbers)).toDomain())
        } catch {
            return TrashMoveOutcome(error)
        }
    }

    public func restore(numbers: [Int]) async -> TrashMoveOutcome {
        do {
            return .moved(try await remote.restore(NumbersDTO(numbers: numbers)).toDomain())
        } catch {
            return TrashMoveOutcome(error)
        }
    }

    public func list(limit: Int, cursor: String?) async -> TrashPageOutcome {
        do {
            let page = try await remote.list(limit: limit, cursor: cursor)
            return .page(total: page.total, items: page.items.map { $0.toDomain() }, nextCursor: page.nextCursor)
        } catch {
            return error.outcome(expired: .sessionExpired, cancelled: .cancelled) { .failed($0) }
        }
    }

    public func empty() async -> TrashEmptyOutcome {
        do {
            return .emptied(count: try await remote.empty().count)
        } catch {
            return error.outcome(expired: .sessionExpired, cancelled: .cancelled) { .failed($0) }
        }
    }
}

private extension TrashMoveOutcome {
    init(_ error: RemoteDataSourceError) {
        if case .rejected(.notFound, let body) = error, let numbers = body.numbers, !numbers.isEmpty {
            self = .notFound(numbers: numbers)
        } else {
            self = error.outcome(expired: .sessionExpired, cancelled: .cancelled) { .failed($0) }
        }
    }
}
