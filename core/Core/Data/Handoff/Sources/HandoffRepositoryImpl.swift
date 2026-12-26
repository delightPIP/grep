import GrepData
import HandoffDomain
import NetworkInfrastructure

/// `HandoffRepository`를 서버 API로 채운다.
@MainActor
public final class HandoffRepositoryImpl: HandoffRepository {
    private let httpTransport: any HTTPTransport
    private let eventTransport: any HTTPTransport
    private let tokenProvider: any AccessTokenProvider

    /// [eventTransport]는 측정 이벤트용이다. 도달 신호를 알리지 않는 전송을 넘긴다.
    public init(httpTransport: any HTTPTransport, eventTransport: any HTTPTransport, tokenProvider: any AccessTokenProvider) {
        self.httpTransport = httpTransport
        self.eventTransport = eventTransport
        self.tokenProvider = tokenProvider
    }

    public func compose(numbers: [Int]) async -> HandoffOutcome {
        await tokenProvider.withToken(expired: .sessionExpired, cancelled: .cancelled) { token in
            await HandoffAPI.compose(numbers: numbers, transport: httpTransport, accessToken: token).domain
        }
    }

    public func compose(bundle: String) async -> HandoffOutcome {
        await tokenProvider.withToken(expired: .sessionExpired, cancelled: .cancelled) { token in
            await HandoffAPI.compose(bundle: bundle, transport: httpTransport, accessToken: token).domain
        }
    }

    public func reportCopied(numbers: [Int], method: HandoffMethod) async {
        let eventMethod: EventsAPI.Method = switch method {
        case .pick: .pick
        case .pipe: .pipe
        case .bundle: .bundle
        }
        await tokenProvider.withToken(expired: (), cancelled: ()) { token in
            await EventsAPI.reportHandoffCopied(
                numbers: numbers, method: eventMethod, transport: eventTransport, accessToken: token
            )
        }
    }
}

private extension HandoffAPI.Outcome {
    var domain: HandoffOutcome {
        switch self {
        case .composed(let result): .composed(result)
        case .notFound(let numbers): .notFound(numbers: numbers)
        case .bundleNotFound: .bundleNotFound
        case .sessionExpired: .sessionExpired
        case .failed(let reason): .failed(reason)
        case .cancelled: .cancelled
        }
    }
}
