import ConnectionDomain

/// AI 도구 연결 목록(api/openapi.yaml `listConnections`).
public struct ConnectionListDTO: Decodable, Equatable, Sendable {
    struct Entry: Decodable, Equatable, Sendable {
        let number: Int
        let client: String
        let connectedAt: String
        let lastReadAt: String?
    }

    let mcpUrl: String
    let connections: [Entry]

    func toDomain() -> ConnectionList {
        ConnectionList(mcpUrl: mcpUrl, connections: connections.map {
            ConnectionEntry(number: $0.number, client: $0.client, connectedAt: $0.connectedAt, lastReadAt: $0.lastReadAt)
        })
    }
}

/// 연결 끊기 결과(api/openapi.yaml `endConnection`).
public struct ConnectionEndDTO: Decodable, Equatable, Sendable {
    /// 이미 끊긴 연결이었다(ACC-002 규칙 9).
    private static let alreadyEnded = "alreadyEnded"

    let result: String
    let client: String

    func toDomain() -> EndedConnection {
        EndedConnection(client: client, already: result == Self.alreadyEnded)
    }
}

/// 이미 읽은 알림의 연결 번호. 서버는 여기 적힌 것만 본 것으로 표시한다(ADR-0030).
public struct SeenNoticesDTO: Encodable, Equatable, Sendable {
    let seen: [Int]
}

/// 알릴 끊긴 연결(api/openapi.yaml `takeConnectionNotices`).
public struct ConnectionNoticesDTO: Decodable, Equatable, Sendable {
    struct Ended: Decodable, Equatable, Sendable {
        enum Reason: String, Decodable, Sendable {
            case expired
            case revoked
        }

        /// 번호를 주지 않는 옛 서버는 돌려주면서 본 것으로 표시하므로 확인을 보낼 것이 없다.
        let number: Int?
        let client: String
        let reason: Reason
    }

    let ended: [Ended]

    func toDomain() -> [ConnectionNotice] {
        ended.map { ConnectionNotice(client: $0.client, reason: $0.reason.toDomain()) }
    }
}

private extension ConnectionNoticesDTO.Ended.Reason {
    func toDomain() -> ConnectionEndReason {
        switch self {
        case .expired: .expired
        case .revoked: .revoked
        }
    }
}
