import ConnectionDomain
import GrepData
import NetworkInfrastructure

/// `ConnectionRepository`를 서버 API로 채운다.
@MainActor
public final class ConnectionRepositoryImpl: ConnectionRepository {
    private let httpTransport: any HTTPTransport

    public init(httpTransport: any HTTPTransport) {
        self.httpTransport = httpTransport
    }

    public func list(accessToken: String) async -> ConnectionOutcome<ConnectionList> {
        await ConnectionsAPI.list(transport: httpTransport, accessToken: accessToken).outcome {
            ConnectionList(mcpUrl: $0.mcpUrl, connections: $0.connections)
        }
    }

    public func end(number: Int, accessToken: String) async -> ConnectionOutcome<EndedConnection> {
        await ConnectionsAPI.end(number: number, transport: httpTransport, accessToken: accessToken).outcome {
            EndedConnection(client: $0.client, already: $0.already)
        }
    }

    public func takeNotices(accessToken: String) async -> [ConnectionNotice] {
        await ConnectionNoticesAPI.take(transport: httpTransport, accessToken: accessToken)
    }

    public func revokeAll(accessToken: String) async -> ConnectionOutcome<Int> {
        await ConnectionsAPI.revokeAll(transport: httpTransport, accessToken: accessToken).outcome { $0 }
    }
}

private extension ConnectionsAPI.Outcome {
    func outcome<Other: Equatable>(_ transform: (Value) -> Other) -> ConnectionOutcome<Other> {
        switch self {
        case .success(let value): .success(transform(value))
        case .notFound: .notFound
        case .sessionExpired: .sessionExpired
        case .failed(let reason): .failed(reason)
        case .cancelled: .cancelled
        }
    }
}
