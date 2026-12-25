import GrepData
import ItemDomain
import NetworkInfrastructure

/// `SampleRepository`를 서버 API로 채운다.
@MainActor
public final class SampleRepositoryImpl: SampleRepository {
    private let httpTransport: any HTTPTransport

    public init(httpTransport: any HTTPTransport) {
        self.httpTransport = httpTransport
    }

    public func save(accessToken: String) async -> SampleSaveOutcome {
        switch await SamplesAPI.save(transport: httpTransport, accessToken: accessToken) {
        case .saved(let first, let last, let created): .saved(firstNumber: first, lastNumber: last, created: created)
        case .sessionExpired: .sessionExpired
        case .failed(let reason): .failed(reason)
        case .cancelled: .cancelled
        }
    }
}
