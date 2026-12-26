import AccountDomain
import CommonDomain
import ConnectionDomain
import GrepData
import NetworkInfrastructure

/// `SettingsRepository`를 서버 API로 채운다.
@MainActor
public final class SettingsRepositoryImpl: SettingsRepository {
    private let httpTransport: any HTTPTransport
    private let tokenProvider: any AccessTokenProvider

    public init(httpTransport: any HTTPTransport, tokenProvider: any AccessTokenProvider) {
        self.httpTransport = httpTransport
        self.tokenProvider = tokenProvider
    }

    public func account() async -> FetchOutcome<SettingsAccount> {
        await tokenProvider.withToken(expired: .sessionExpired, cancelled: .cancelled) { token in
            await SettingsAPI.account(transport: httpTransport, accessToken: token)
        }
    }

    public func connections() async -> FetchOutcome<[ConnectionEntry]> {
        await tokenProvider.withToken(expired: .sessionExpired, cancelled: .cancelled) { token in
            await ConnectionsAPI.list(transport: httpTransport, accessToken: token).fetchOutcome.map(\.connections)
        }
    }
}
