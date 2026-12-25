import GrepData
import ItemDomain
import NetworkInfrastructure

/// `ItemRepository`를 서버 API로 채운다.
@MainActor
public final class ItemRepositoryImpl: ItemRepository {
    private let httpTransport: any HTTPTransport

    public init(httpTransport: any HTTPTransport) {
        self.httpTransport = httpTransport
    }

    public func detail(number: Int, accessToken: String) async -> ItemDetailOutcome {
        switch await ItemDetailAPI.fetch(number: number, transport: httpTransport, accessToken: accessToken) {
        case .detail(let detail): .detail(detail)
        case .notFound(let numbers): .notFound(numbers: numbers)
        case .sessionExpired: .sessionExpired
        case .failed(let reason): .failed(reason)
        case .cancelled: .cancelled
        }
    }

    public func revise(
        number: Int, title: String?, summary: String?, removeTags: [String]?, accessToken: String
    ) async -> ItemReviseOutcome {
        let outcome = await ReviseAPI.revise(
            number: number, title: title, summary: summary, removeTags: removeTags,
            transport: httpTransport, accessToken: accessToken
        )
        switch outcome {
        case .revised(let item): return .revised(item)
        case .notFound: return .notFound
        case .sessionExpired: return .sessionExpired
        case .failed(let reason): return .failed(reason)
        case .cancelled: return .cancelled
        }
    }
}
