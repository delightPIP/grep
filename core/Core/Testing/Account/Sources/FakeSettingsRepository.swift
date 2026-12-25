import AccountDomain
import CommonDomain
import ConnectionDomain

/// 정한 결과를 돌려주고 부른 횟수를 세는 `SettingsRepository`.
@MainActor
public final class FakeSettingsRepository: SettingsRepository {
    public var accountOutcome: FetchOutcome<SettingsAccount> = .failed
    public var connectionsOutcome: FetchOutcome<[ConnectionEntry]> = .success([])
    public private(set) var accountRequestCount = 0
    public private(set) var connectionsRequestCount = 0

    public init() {}

    public func account() async -> FetchOutcome<SettingsAccount> {
        accountRequestCount += 1
        return accountOutcome
    }

    public func connections() async -> FetchOutcome<[ConnectionEntry]> {
        connectionsRequestCount += 1
        return connectionsOutcome
    }
}
