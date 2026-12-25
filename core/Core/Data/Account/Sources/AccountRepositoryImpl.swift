import AccountDomain
import CommonDomain
import GrepData
import NetworkInfrastructure

/// `AccountRepository`를 서버 API로 채운다.
@MainActor
public final class AccountRepositoryImpl: AccountRepository {
    private let httpTransport: any HTTPTransport
    private let tokenProvider: any AccessTokenProvider

    public init(httpTransport: any HTTPTransport, tokenProvider: any AccessTokenProvider) {
        self.httpTransport = httpTransport
        self.tokenProvider = tokenProvider
    }

    public func loadItemCount() async -> FetchOutcome<Int> {
        await tokenProvider.withToken(expired: .sessionExpired, cancelled: .cancelled) { token in
            switch await MeAPI.load(transport: httpTransport, accessToken: token) {
            case .loaded(let itemCount): .success(itemCount)
            case .sessionExpired: .sessionExpired
            case .failed: .failed
            case .cancelled: .cancelled
            }
        }
    }
}
