import BundleDomain
import GrepData
import NetworkInfrastructure

/// `BundleRepository`를 서버 API로 채운다.
@MainActor
public final class BundleRepositoryImpl: BundleRepository {
    private let httpTransport: any HTTPTransport
    private let tokenProvider: any AccessTokenProvider

    public init(httpTransport: any HTTPTransport, tokenProvider: any AccessTokenProvider) {
        self.httpTransport = httpTransport
        self.tokenProvider = tokenProvider
    }

    public func list() async -> BundleOutcome<[BundleEntry]> {
        await tokenProvider.withToken(expired: .sessionExpired, cancelled: .cancelled) { token in
            await BundleAPI.list(transport: httpTransport, accessToken: token).domain { $0 }
        }
    }

    public func page(name: String, limit: Int, cursor: String?) async -> BundleOutcome<BundlePage> {
        await tokenProvider.withToken(expired: .sessionExpired, cancelled: .cancelled) { token in
            await BundleAPI.page(name: name, limit: limit, cursor: cursor, transport: httpTransport, accessToken: token)
                .domain { BundlePage(name: $0.name, total: $0.total, items: $0.items, nextCursor: $0.nextCursor) }
        }
    }

    public func delete(name: String) async -> BundleOutcome<Bool> {
        await tokenProvider.withToken(expired: .sessionExpired, cancelled: .cancelled) { token in
            await BundleAPI.delete(name: name, transport: httpTransport, accessToken: token).domain { $0 }
        }
    }

    public func add(name: String, numbers: [Int]) async -> BundleOutcome<BundleAdded> {
        await tokenProvider.withToken(expired: .sessionExpired, cancelled: .cancelled) { token in
            await BundleAPI.add(name: name, numbers: numbers, transport: httpTransport, accessToken: token)
                .domain { BundleAdded(name: $0.name, count: $0.count, alreadyCount: $0.alreadyCount) }
        }
    }

    public func remove(name: String, numbers: [Int]) async -> BundleOutcome<Int> {
        await tokenProvider.withToken(expired: .sessionExpired, cancelled: .cancelled) { token in
            await BundleAPI.remove(name: name, numbers: numbers, transport: httpTransport, accessToken: token).domain { $0 }
        }
    }
}

private extension BundleAPI.Outcome {
    func domain<Other: Equatable>(_ transform: (Value) -> Other) -> BundleOutcome<Other> {
        switch self {
        case .success(let value): .success(transform(value))
        case .rejected(let rejection): .rejected(rejection.domain)
        case .sessionExpired: .sessionExpired
        case .failed(let reason): .failed(reason)
        case .cancelled: .cancelled
        }
    }
}

private extension BundleAPI.Rejection {
    var domain: BundleRejection {
        switch self {
        case .bundleNotFound: .bundleNotFound
        case .notFound(let numbers): .notFound(numbers: numbers)
        case .invalidName(let problem): .invalidName(problem)
        case .notInBundle(let numbers): .notInBundle(numbers: numbers)
        }
    }
}
