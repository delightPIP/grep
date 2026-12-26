import GrepData
import ItemDomain
import NetworkInfrastructure

/// `ItemRepository`를 서버 API로 채운다.
@MainActor
public final class ItemRepositoryImpl: ItemRepository {
    private let httpTransport: any HTTPTransport
    private let tokenProvider: any AccessTokenProvider

    public init(httpTransport: any HTTPTransport, tokenProvider: any AccessTokenProvider) {
        self.httpTransport = httpTransport
        self.tokenProvider = tokenProvider
    }

    public func detail(number: Int) async -> ItemDetailOutcome {
        await tokenProvider.withToken(expired: .sessionExpired, cancelled: .cancelled) { token in
            await ItemDetailAPI.fetch(number: number, transport: httpTransport, accessToken: token).domain
        }
    }

    public func revise(
        number: Int, title: String?, summary: String?, removeTags: [String]?
    ) async -> ItemReviseOutcome {
        await tokenProvider.withToken(expired: .sessionExpired, cancelled: .cancelled) { token in
            await ReviseAPI.revise(
                number: number, title: title, summary: summary, removeTags: removeTags,
                transport: httpTransport, accessToken: token
            ).domain
        }
    }
}

private extension ItemDetailAPI.Outcome {
    var domain: ItemDetailOutcome {
        switch self {
        case .detail(let detail): .detail(detail)
        case .notFound(let numbers): .notFound(numbers: numbers)
        case .sessionExpired: .sessionExpired
        case .failed(let reason): .failed(reason)
        case .cancelled: .cancelled
        }
    }
}

private extension ReviseAPI.Outcome {
    var domain: ItemReviseOutcome {
        switch self {
        case .revised(let item): .revised(item)
        case .notFound: .notFound
        case .sessionExpired: .sessionExpired
        case .failed(let reason): .failed(reason)
        case .cancelled: .cancelled
        }
    }
}
