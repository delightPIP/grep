import BundleDomain
import GrepData
import NetworkInfrastructure

/// `BundleRepository`를 서버 API로 채운다.
@MainActor
public final class BundleRepositoryImpl: BundleRepository {
    private let httpTransport: any HTTPTransport

    public init(httpTransport: any HTTPTransport) {
        self.httpTransport = httpTransport
    }

    public func list(accessToken: String) async -> BundleOutcome<[BundleEntry]> {
        await BundleAPI.list(transport: httpTransport, accessToken: accessToken).domain { $0 }
    }

    public func page(name: String, limit: Int, cursor: String?, accessToken: String) async -> BundleOutcome<BundlePage> {
        await BundleAPI.page(name: name, limit: limit, cursor: cursor, transport: httpTransport, accessToken: accessToken)
            .domain { BundlePage(name: $0.name, total: $0.total, items: $0.items, nextCursor: $0.nextCursor) }
    }

    public func delete(name: String, accessToken: String) async -> BundleOutcome<Bool> {
        await BundleAPI.delete(name: name, transport: httpTransport, accessToken: accessToken).domain { $0 }
    }

    public func add(name: String, numbers: [Int], accessToken: String) async -> BundleOutcome<BundleAdded> {
        await BundleAPI.add(name: name, numbers: numbers, transport: httpTransport, accessToken: accessToken)
            .domain { BundleAdded(name: $0.name, count: $0.count, alreadyCount: $0.alreadyCount) }
    }

    public func remove(name: String, numbers: [Int], accessToken: String) async -> BundleOutcome<Int> {
        await BundleAPI.remove(name: name, numbers: numbers, transport: httpTransport, accessToken: accessToken).domain { $0 }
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
