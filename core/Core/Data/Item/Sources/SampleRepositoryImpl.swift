import GrepData
import ItemDomain
import NetworkInfrastructure

/// `SampleRepository`를 서버 API로 채운다.
@MainActor
public final class SampleRepositoryImpl: SampleRepository {
    private let httpTransport: any HTTPTransport
    private let tokenProvider: any AccessTokenProvider

    public init(httpTransport: any HTTPTransport, tokenProvider: any AccessTokenProvider) {
        self.httpTransport = httpTransport
        self.tokenProvider = tokenProvider
    }

    public func save() async -> SampleSaveOutcome {
        await tokenProvider.withToken(expired: .sessionExpired, cancelled: .cancelled) { token in
            switch await SamplesAPI.save(transport: httpTransport, accessToken: token) {
            case .saved(let first, let last, let created): .saved(firstNumber: first, lastNumber: last, created: created)
            case .sessionExpired: .sessionExpired
            case .failed(let reason): .failed(reason)
            case .cancelled: .cancelled
            }
        }
    }
}
