@_exported import AccountDomain
import ConnectionDomain

public enum SettingsStatus: String, Equatable, Sendable {
    case idle
    case loading
    case error
}

/// 설정 탭의 상태(#168). 설정을 처음 열 때 채운다.
public struct SettingsState: Equatable, Sendable {
    public let account: SettingsAccount?
    public let connections: [ConnectionEntry]
    public let status: SettingsStatus

    public init(
        account: SettingsAccount? = nil,
        connections: [ConnectionEntry] = [],
        status: SettingsStatus = .idle
    ) {
        self.account = account
        self.connections = connections
        self.status = status
    }
}
