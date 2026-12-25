import GrepData
import ItemDomain
import NetworkInfrastructure

/// `TrashRepository`를 서버 API로 채운다.
@MainActor
public final class TrashRepositoryImpl: TrashRepository {
    private let httpTransport: any HTTPTransport

    public init(httpTransport: any HTTPTransport) {
        self.httpTransport = httpTransport
    }

    public func trash(numbers: [Int], accessToken: String) async -> TrashMoveOutcome {
        await TrashAPI.trash(numbers: numbers, transport: httpTransport, accessToken: accessToken).domain
    }

    public func restore(numbers: [Int], accessToken: String) async -> TrashMoveOutcome {
        await TrashAPI.restore(numbers: numbers, transport: httpTransport, accessToken: accessToken).domain
    }

    public func list(limit: Int, cursor: String?, accessToken: String) async -> TrashPageOutcome {
        switch await TrashAPI.list(limit: limit, cursor: cursor, transport: httpTransport, accessToken: accessToken) {
        case .page(let total, let items, let nextCursor): .page(total: total, items: items, nextCursor: nextCursor)
        case .sessionExpired: .sessionExpired
        case .failed(let reason): .failed(reason)
        case .cancelled: .cancelled
        }
    }

    public func empty(accessToken: String) async -> TrashEmptyOutcome {
        switch await TrashAPI.empty(transport: httpTransport, accessToken: accessToken) {
        case .emptied(let count): .emptied(count: count)
        case .sessionExpired: .sessionExpired
        case .failed(let reason): .failed(reason)
        case .cancelled: .cancelled
        }
    }
}

private extension TrashAPI.MoveOutcome {
    var domain: TrashMoveOutcome {
        switch self {
        case .moved(let items): .moved(items)
        case .notFound(let numbers): .notFound(numbers: numbers)
        case .sessionExpired: .sessionExpired
        case .failed(let reason): .failed(reason)
        case .cancelled: .cancelled
        }
    }
}
