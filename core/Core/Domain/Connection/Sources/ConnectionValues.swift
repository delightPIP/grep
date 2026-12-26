import CommonDomain

/// 연결 조회·끊기 결과(ACC-002).
public enum ConnectionOutcome<Value: Equatable>: Equatable {
    case success(Value)
    /// 그 번호의 연결이 없다.
    case notFound
    case sessionExpired
    case failed(CommandFailure)
    case cancelled
}

extension ConnectionOutcome: Sendable where Value: Sendable {}

/// `연결` 목록. `mcpUrl`은 AI 도구에 넣을 주소다.
public struct ConnectionList: Equatable, Sendable {
    public let mcpUrl: String
    public let connections: [ConnectionEntry]

    public init(mcpUrl: String, connections: [ConnectionEntry]) {
        self.mcpUrl = mcpUrl
        self.connections = connections
    }
}

/// 끊은 연결.
public struct EndedConnection: Equatable, Sendable {
    public let client: String
    /// 이미 끊긴 연결이었다(규칙 9).
    public let already: Bool

    public init(client: String, already: Bool) {
        self.client = client
        self.already = already
    }
}
