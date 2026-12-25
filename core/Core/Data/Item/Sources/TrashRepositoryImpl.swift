import GrepData
import ItemDomain
import NetworkInfrastructure

/// `TrashRepository`를 서버 API로 채운다.
@MainActor
public final class TrashRepositoryImpl: TrashRepository {
    private let httpTransport: any HTTPTransport
    private let tokenProvider: any AccessTokenProvider

    public init(httpTransport: any HTTPTransport, tokenProvider: any AccessTokenProvider) {
        self.httpTransport = httpTransport
        self.tokenProvider = tokenProvider
    }

    public func trash(numbers: [Int]) async -> TrashMoveOutcome {
        await tokenProvider.withToken(expired: .sessionExpired, cancelled: .cancelled) { token in
            await TrashAPI.trash(numbers: numbers, transport: httpTransport, accessToken: token).domain
        }
    }

    public func restore(numbers: [Int]) async -> TrashMoveOutcome {
        await tokenProvider.withToken(expired: .sessionExpired, cancelled: .cancelled) { token in
            await TrashAPI.restore(numbers: numbers, transport: httpTransport, accessToken: token).domain
        }
    }

    public func list(limit: Int, cursor: String?) async -> TrashPageOutcome {
        await tokenProvider.withToken(expired: .sessionExpired, cancelled: .cancelled) { token in
            switch await TrashAPI.list(limit: limit, cursor: cursor, transport: httpTransport, accessToken: token) {
            case .page(let total, let items, let nextCursor): .page(total: total, items: items, nextCursor: nextCursor)
            case .sessionExpired: .sessionExpired
            case .failed(let reason): .failed(reason)
            case .cancelled: .cancelled
            }
        }
    }

    public func empty() async -> TrashEmptyOutcome {
        await tokenProvider.withToken(expired: .sessionExpired, cancelled: .cancelled) { token in
            switch await TrashAPI.empty(transport: httpTransport, accessToken: token) {
            case .emptied(let count): .emptied(count: count)
            case .sessionExpired: .sessionExpired
            case .failed(let reason): .failed(reason)
            case .cancelled: .cancelled
            }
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
