import AccountDomain
import AuthDomain
import CommonData
import CommonDomain
import ConnectionDomain

/// `SettingsRepository`를 채운다. 계정 칸은 서버에서, 연결은 연결 영역의 Repository에서 받는다.
@MainActor
public final class SettingsRepositoryImpl: SettingsRepository {
    private let remote: any AccountRemoteDataSource
    private let connectionRepository: any ConnectionRepository

    public init(remote: any AccountRemoteDataSource, connectionRepository: any ConnectionRepository) {
        self.remote = remote
        self.connectionRepository = connectionRepository
    }

    public func account() async -> FetchOutcome<SettingsAccount> {
        do {
            let me = try await remote.me()
            guard let provider = me.authProvider.flatMap(AuthProvider.init(rawValue:)) else { return .failed }
            return .success(SettingsAccount(authProvider: provider, itemCount: me.itemCount))
        } catch {
            return error.fetchOutcome()
        }
    }

    public func connections() async -> FetchOutcome<[ConnectionEntry]> {
        switch await connectionRepository.list() {
        case .success(let list): .success(list.connections)
        case .sessionExpired: .sessionExpired
        case .notFound, .failed: .failed
        case .cancelled: .cancelled
        }
    }
}
