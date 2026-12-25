import AccountDomain
import CommonDomain
import GrepData
import NetworkInfrastructure

/// `AccountRepository`를 서버 API로 채운다.
@MainActor
public final class AccountRepositoryImpl: AccountRepository {
    private let httpTransport: any HTTPTransport

    public init(httpTransport: any HTTPTransport) {
        self.httpTransport = httpTransport
    }

    public func loadItemCount(accessToken: String) async -> FetchOutcome<Int> {
        switch await MeAPI.load(transport: httpTransport, accessToken: accessToken) {
        case .loaded(let itemCount): .success(itemCount)
        case .sessionExpired: .sessionExpired
        case .failed: .failed
        case .cancelled: .cancelled
        }
    }
}
